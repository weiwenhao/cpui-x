mod font

import allocator as ac
import libc

// Variable font instancing, as read-fonts (0.47) does it for cpui's skrifa
// faces: user axis values become normalized coordinates (fvar + avar), and an
// item variation store gives each varied value its delta at those coordinates
// (HVAR advances, MVAR metrics). The arithmetic is read-fonts' own 16.16 and
// 48.16 fixed point, so advances and metrics match cpui to the bit.

// At most this many axes are kept; further axes stay at their defaults.
pub const FONT_VAR_MAX_AXES = 16

// Normalized coordinates (2.14) in fvar axis order. `count` is 0 at the
// default location (read-fonts clears coordinates that are all zero).
pub type font_coords_t = struct {
    int count
    [i16; 16] v
}

fn fv_u16(font_sfnt_t f, int off):int { return font_sfnt_u16(f.data, f.len, off) }
fn fv_i16(font_sfnt_t f, int off):int { return font_sfnt_i16(f.data, f.len, off) }

fn fv_u32(font_sfnt_t f, int off):int { return font_sfnt_u32(f.data, f.len, off) }

// A 32 bit signed value (Fixed).
fn fv_i32(font_sfnt_t f, int off):int {
    var v = font_sfnt_u32(f.data, f.len, off)
    if v >= 0x80000000 { return v - 0x100000000 }
    return v
}

fn fv_i8(font_sfnt_t f, int off):int {
    var v = font_sfnt_u8(f.data, f.len, off)
    if v >= 128 { return v - 256 }
    return v
}

// Fixed / Fixed, rounded (font-types Div for Fixed).
fn fv_fixed_div(int a, int b):int {
    var negative = (a < 0) != (b < 0)
    var au = a
    if au < 0 { au = -au }
    var bu = b
    if bu < 0 { bu = -bu }
    var q = 0x7FFFFFFF
    if bu != 0 { q = (((au << 16) + (bu >> 1)) / bu) & 0xFFFFFFFF }
    var r = q
    if r >= 0x80000000 { r = r - 0x100000000 }
    if negative { r = -r }
    return r
}

// self * a / b with one rounding (font-types Fixed::mul_div).
fn fv_mul_div(int s, int a, int b):int {
    var sign = 1
    var su = s
    var au = a
    var bu = b
    if s < 0 { su = -s; sign = -1 }
    if a < 0 { au = -a; sign = -sign }
    if b < 0 { bu = -b; sign = -sign }
    var result = 0x7FFFFFFF
    if bu > 0 { result = (su * au + (bu >> 1)) / bu }
    result = result & 0xFFFFFFFF
    if result >= 0x80000000 { result = result - 0x100000000 }
    if sign < 0 { return -result }
    return result
}

// Fixed::from_f64: to the nearest 16.16 value, halves away from zero.
fn fv_fixed_from(f64 x):int {
    var frac = -0.5
    if x >= 0.0 { frac = 0.5 }
    return (x * 65536.0 + frac) as int
}

// Fixed::to_f2dot14.
fn fv_to_f2dot14(int fixed):int {
    var v = (fixed + 2) >> 2
    v = v & 0xFFFF
    if v >= 0x8000 { v = v - 0x10000 }
    return v
}

pub fn font_var_axis_count(font_sfnt_t f):int {
    if f.fvar_off <= 0 || f.fvar_len < 16 { return 0 }
    var count = fv_u16(f, f.fvar_off + 8)
    if count < 0 { return 0 }
    return count
}

fn fv_axis(font_sfnt_t f, int i):int {
    var axis_offset = fv_u16(f, f.fvar_off + 4)
    var axis_size = fv_u16(f, f.fvar_off + 10)
    if axis_offset <= 0 || axis_size < 20 { return -1 }
    var at = f.fvar_off + axis_offset + i * axis_size
    if at + 20 > f.fvar_off + f.fvar_len { return -1 }
    return at
}

// The fvar index of the axis `tag`; -1 without one.
pub fn font_var_axis_index(font_sfnt_t f, string tag):int {
    var count = font_var_axis_count(f)
    var i = 0
    for i < count {
        var at = fv_axis(f, i)
        if at < 0 { return -1 }
        if font_sfnt_tag_is(f.data, f.len, at, tag) { return i }
        i += 1
    }
    return -1
}

// The (min, max) user values of axis `axis`.
pub fn font_var_axis_range(font_sfnt_t f, int axis):(f32, f32) {
    var at = fv_axis(f, axis)
    if at < 0 { return (0.0 as f32, 0.0 as f32) }
    var min = ((fv_i32(f, at + 4) as f64) / 65536.0) as f32
    var max = ((fv_i32(f, at + 12) as f64) / 65536.0) as f32
    if max < min { max = min }
    return (min, max)
}

// ---------------------------------------------------------------------------
// Named instances (fvar InstanceRecord)
// ---------------------------------------------------------------------------

pub fn font_var_instance_count(font_sfnt_t f):int {
    if font_var_axis_count(f) <= 0 { return 0 }
    return fv_u16(f, f.fvar_off + 12)
}

// The offset of instance record `i`; -1 when out of the table.
fn fv_instance(font_sfnt_t f, int i):int {
    var axis_offset = fv_u16(f, f.fvar_off + 4)
    var count = fv_u16(f, f.fvar_off + 8)
    var axis_size = fv_u16(f, f.fvar_off + 10)
    var size = fv_u16(f, f.fvar_off + 14)
    if size < 4 + count * 4 { return -1 }
    var at = f.fvar_off + axis_offset + count * axis_size + i * size
    if at + size > f.fvar_off + f.fvar_len { return -1 }
    return at
}

// The user value of axis `axis` in instance `i`.
pub fn font_var_instance_value(font_sfnt_t f, int i, int axis):f32 {
    var at = fv_instance(f, i)
    if at < 0 { return 0.0 as f32 }
    return ((fv_i32(f, at + 4 + axis * 4) as f64) / 65536.0) as f32
}

// The name ID of the PostScript name of instance `i`; -1 without one.
pub fn font_var_instance_postscript_id(font_sfnt_t f, int i):int {
    var at = fv_instance(f, i)
    if at < 0 { return -1 }
    var count = fv_u16(f, f.fvar_off + 8)
    var size = fv_u16(f, f.fvar_off + 14)
    if size < count * 4 + 6 { return -1 }
    return fv_u16(f, at + 4 + count * 4)
}

// face.rs Instance::new: the normalized coordinates of instance `i`
// (fvar normalization, then avar, per axis).
pub fn font_var_instance_coords(font_sfnt_t f, int i):font_coords_t {
    var coords = font_coords_t{}
    var count = font_var_axis_count(f)
    if count > FONT_VAR_MAX_AXES { count = FONT_VAR_MAX_AXES }
    var axis = 0
    for axis < count {
        coords.v[axis] = font_var_normalized(f, axis, font_var_instance_value(f, i, axis))
        axis += 1
    }
    coords.count = count
    coords.settle()
    return coords
}

// VariationAxisRecord::normalize: the user value in 16.16 to -1..1 in 16.16.
fn fv_normalize(font_sfnt_t f, int at, int value):int {
    var min = fv_i32(f, at + 4)
    var def = fv_i32(f, at + 8)
    var max = fv_i32(f, at + 12)
    if max < min { max = min }
    var v = value
    if v < min { v = min }
    if v > max { v = max }
    var out = 0
    if v < def {
        out = -fv_fixed_div(def - v, def - min)
    } else if v > def {
        out = fv_fixed_div(v - def, max - def)
    }
    if out < -65536 { out = -65536 }
    if out > 65536 { out = 65536 }
    return out
}

// avar SegmentMaps::apply for the axis at `axis` (avar version 1).
fn fv_avar_apply(font_sfnt_t f, int axis, int coord):int {
    if f.avar_off <= 0 || f.avar_len < 8 { return coord }
    var axis_count = fv_u16(f, f.avar_off + 6)
    if axis >= axis_count { return coord }
    var at = f.avar_off + 8
    var i = 0
    for i < axis {
        var n = fv_u16(f, at)
        if n < 0 { return coord }
        at += 2 + n * 4
        i += 1
    }
    var len = fv_u16(f, at)
    if len < 0 { return coord }
    var maps = at + 2
    if len == 0 { return coord }
    if len == 1 { return coord - fv_i16(f, maps) * 4 + fv_i16(f, maps + 2) * 4 }
    var start = 0
    var end = len
    var neg1 = -65536
    var pos1 = 65536
    if fv_from(f, maps, start) == neg1 && fv_to(f, maps, start) == neg1 && fv_from(f, maps, start + 1) == neg1 { start += 1 }
    if fv_from(f, maps, end - 1) == pos1 && fv_to(f, maps, end - 1) == pos1 && fv_from(f, maps, end - 2) == pos1 { end -= 1 }
    var k = start
    for k < end {
        if coord == fv_from(f, maps, k) { break }
        k += 1
    }
    if k < end {
        var j = k
        for j + 1 < end {
            if coord != fv_from(f, maps, j + 1) { break }
            j += 1
        }
        if k == j { return fv_to(f, maps, k) }
        if k + 2 == j { return fv_to(f, maps, k + 1) }
        if coord < 0 { return fv_to(f, maps, j) }
        if coord > 0 { return fv_to(f, maps, k) }
        var ti = fv_to(f, maps, k)
        var tj = fv_to(f, maps, j)
        var ai = ti
        if ai < 0 { ai = -ai }
        var aj = tj
        if aj < 0 { aj = -aj }
        if ai < aj { return ti }
        return tj
    }
    k = start
    for k < end {
        if coord < fv_from(f, maps, k) { break }
        k += 1
    }
    if k == start { return coord - fv_from(f, maps, start) + fv_to(f, maps, start) }
    if k == end { return coord - fv_from(f, maps, end - 1) + fv_to(f, maps, end - 1) }
    var bf = fv_from(f, maps, k - 1)
    var bt = fv_to(f, maps, k - 1)
    var af = fv_from(f, maps, k)
    var at2 = fv_to(f, maps, k)
    return bt + fv_mul_div(at2 - bt, coord - bf, af - bf)
}

fn fv_from(font_sfnt_t f, int maps, int i):int { return fv_i16(f, maps + i * 4) * 4 }
fn fv_to(font_sfnt_t f, int maps, int i):int { return fv_i16(f, maps + i * 4 + 2) * 4 }

// The normalized coordinate of `value` on axis `axis` (fvar normalization,
// then avar), as Fvar::user_to_normalized gives it.
pub fn font_var_normalized(font_sfnt_t f, int axis, f32 value):i16 {
    var at = fv_axis(f, axis)
    if at < 0 { return 0 }
    var fixed = fv_normalize(f, at, fv_fixed_from(value as f64))
    fixed = fv_avar_apply(f, axis, fixed)
    return fv_to_f2dot14(fixed) as i16
}

// Clears coordinates that are all zero, the default location.
pub fn font_coords_t.settle(*self) {
    var i = 0
    for i < self.count {
        if self.v[i] != 0 { return }
        i += 1
    }
    self.count = 0
}

// Sets axis `axis` to `coord`, giving every axis a coordinate first.
pub fn font_coords_t.set(*self, font_sfnt_t f, int axis, i16 coord) {
    var count = font_var_axis_count(f)
    if count > FONT_VAR_MAX_AXES { count = FONT_VAR_MAX_AXES }
    if axis < 0 || axis >= count { return }
    if self.count < count {
        var i = self.count
        for i < count {
            self.v[i] = 0
            i += 1
        }
        self.count = count
    }
    self.v[axis] = coord
    self.settle()
}

// ---------------------------------------------------------------------------
// Item variation store
// ---------------------------------------------------------------------------

// VariationRegion::compute_scalar for region `region` of the list at `list`.
fn fv_region_scalar(font_sfnt_t f, int list, int region, font_coords_t coords):int {
    var axes = fv_u16(f, list)
    var at = list + 4 + region * axes * 6
    var scalar = 65536
    var i = 0
    for i < axes {
        var p = at + i * 6
        var peak_raw = fv_i16(f, p + 2)
        if peak_raw != 0 {
            var raw = 0
            if i < coords.count { raw = coords.v[i] as int }
            if raw != peak_raw {
                var peak = peak_raw * 4
                var start = fv_i16(f, p) * 4
                var end = fv_i16(f, p + 4) * 4
                if !(start > peak || peak > end || (start < 0 && end > 0)) {
                    var c = raw * 4
                    if c < start || c > end { return 0 }
                    if c < peak {
                        scalar = fv_mul_div(scalar, c - start, peak - start)
                    } else {
                        scalar = fv_mul_div(scalar, end - c, end - peak)
                    }
                }
            }
        }
        i += 1
    }
    return scalar
}

// How far the regions of a store are in effect at coordinates, which every glyph moved there asks for. FONT_REGIONS places:
// a font has a store for its advances and another for its kerning, and is drawn at the coordinates of a few sizes.
type font_regions_t = struct {
    [font_regions_at_t; 8] places
    int next
}

type font_regions_at_t = struct {
    int list
    font_coords_t coords
    // -1 for one not asked for yet.
    vec<i32> scalars
}

const FONT_REGIONS = 8

fn font_regions_t.release(*self) {
    for i in 0..FONT_REGIONS {
        if self.places[i].list != 0 { self.places[i].scalars.deinit() }
    }
    ac.free(self)
}

// The place for the regions of the list at `list`; null for a font without a layout.
fn fv_regions_at(font_sfnt_t f, int list, ptr<font_coords_t> coords):ptr<font_regions_at_t> {
    if f.layout == null { return null }
    if f.layout.regions == null { f.layout.regions = ac.new(font_regions_t{}) }
    var all = f.layout.regions
    for i in 0..FONT_REGIONS {
        var p = &all.places[i]
        if p.list == list && libc.memcmp(&p.coords as anyptr, coords as anyptr, @sizeof(font_coords_t) as u64) == 0 { return p }
    }
    var p = &all.places[all.next]
    all.next = (all.next + 1) % FONT_REGIONS
    if p.list != 0 { p.scalars.deinit() }
    p.list = list
    p.coords = *coords
    p.scalars = vec<i32>.alloc(&ac.heap, -1 as i32, fv_u16(f, list + 2) & 0x7FFF)
    return p
}

// ItemVariationStore::compute_delta: the 48.16 delta of (outer, inner) for
// the store at `store`; 0 at the default location.
pub fn font_var_store_delta(font_sfnt_t f, int store, int outer, int inner, font_coords_t coords):int {
    if coords.count == 0 || store <= 0 { return 0 }
    if outer == 0xFFFF && inner == 0xFFFF { return 0 }
    var data_count = fv_u16(f, store + 6)
    if outer >= data_count { return 0 }
    var data_off = fv_u32(f, store + 8 + outer * 4)
    if data_off <= 0 { return 0 }
    var data = store + data_off
    var list = store + fv_u32(f, store + 2)
    var item_count = fv_u16(f, data)
    if inner >= item_count { return 0 }
    var word_count = fv_u16(f, data + 2)
    var region_count = fv_u16(f, data + 4)
    var long_words = (word_count & 0x8000) != 0
    word_count = word_count & 0x7FFF
    var word_size = 2
    var small_size = 1
    if long_words {
        word_size = 4
        small_size = 2
    }
    var small_count = region_count - word_count
    if small_count < 0 { small_count = 0 }
    var row_len = word_count * word_size + small_count * small_size
    var indexes = data + 6
    var row = indexes + region_count * 2 + inner * row_len
    var accum = 0
    var pos = row
    var known = fv_regions_at(f, list, &coords)
    var r = 0
    for r < region_count {
        var delta = 0
        if r < word_count {
            if long_words { delta = fv_i32(f, pos) } else { delta = fv_i16(f, pos) }
            pos += word_size
        } else {
            if long_words { delta = fv_i16(f, pos) } else { delta = fv_i8(f, pos) }
            pos += small_size
        }
        if delta != 0 {
            var region = fv_u16(f, indexes + r * 2)
            var scalar = -1
            var keeps = known != null && region < known.scalars.len()
            if keeps { scalar = known.scalars[region] as int }
            if scalar < 0 {
                scalar = fv_region_scalar(f, list, region, coords)
                if keeps { known.scalars[region] = scalar as i32 }
            }
            accum += scalar * delta
        }
        r += 1
    }
    return accum
}

// DeltaSetIndexMap::get at `map` for `index`: outer << 16 | inner.
fn fv_index_map(font_sfnt_t f, int map, int index):int {
    var format = font_sfnt_u8(f.data, f.len, map)
    var entry_format = font_sfnt_u8(f.data, f.len, map + 1)
    var count = 0
    var entries = 0
    if format == 0 {
        count = fv_u16(f, map + 2)
        entries = map + 4
    } else {
        count = fv_u32(f, map + 2)
        entries = map + 6
    }
    if count == 0 { return index & 0xFFFFFFFF }
    var at = index
    if at > count - 1 { at = count - 1 }
    var size = ((entry_format & 0x30) >> 4) + 1
    var p = entries + at * size
    var entry = 0
    var b = 0
    for b < size {
        entry = (entry << 8) | font_sfnt_u8(f.data, f.len, p + b)
        b += 1
    }
    var bits = (entry_format & 0x0F) + 1
    var outer = entry >> bits
    var inner = entry & ((1 << bits) - 1)
    return (outer << 16) | inner
}

// The HVAR advance delta of `glyph` (48.16 font units).
fn fv_hvar_delta(font_sfnt_t f, u16 glyph, font_coords_t coords):int {
    if f.hvar_off <= 0 || coords.count == 0 { return 0 }
    var store = fv_u32(f, f.hvar_off + 4)
    var mapping = fv_u32(f, f.hvar_off + 8)
    var gid = glyph as int
    var ix = gid
    if mapping > 0 { ix = fv_index_map(f, f.hvar_off + mapping, gid) }
    return font_var_store_delta(f, f.hvar_off + store, ix >> 16, ix & 0xFFFF, coords)
}

// GlyphMetrics::h_advance_exact at `coords`: hmtx plus the HVAR delta, never
// below zero, in 48.16 font units.
pub fn font_var_advance_fixed(font_sfnt_t f, u16 glyph, font_coords_t coords):int {
    var gid = glyph as int
    if !f.ok || gid >= f.num_glyphs { return 0 }
    var advance = font_sfnt_advance(f, glyph) << 16
    if coords.count > 0 && f.hvar_off > 0 {
        advance += fv_hvar_delta(f, glyph, coords)
        if advance < 0 { advance = 0 }
    }
    return advance
}

// GlyphMetrics::h_advance at `coords`, in font units (not rounded).
pub fn font_var_advance(font_sfnt_t f, u16 glyph, font_coords_t coords):f32 {
    return ((font_var_advance_fixed(f, glyph, coords) as f64) / 65536.0) as f32
}

// The advance in 64ths of a unit as harfrust's shaper font gives it at a scale
// of 64 per unit: whole units exactly, fractions rounded once.
pub fn font_var_advance64(font_sfnt_t f, u16 glyph, font_coords_t coords):int {
    var fixed = font_var_advance_fixed(f, glyph, coords)
    if (fixed & 0xFFFF) == 0 { return (fixed >> 16) * 64 }
    return font_var_round64(((fixed as f64) / 65536.0) as f32)
}

// HarfBuzz's em_scalef at 64 per unit: `v * 64` in f32, then rounded half up
// in f64 (harfrust Scale::round).
pub fn font_var_round64(f32 v):int {
    var x = ((v * (64.0 as f32)) as f64) + 0.5
    var t = x as int
    if (t as f64) > x { t -= 1 }
    return t
}

// The item variation store of GDEF (version 1.3); 0 without one.
pub fn font_var_gdef_store(font_sfnt_t f):int {
    if f.gdef_off <= 0 || f.gdef_len < 18 { return 0 }
    if fv_u16(f, f.gdef_off) != 1 || fv_u16(f, f.gdef_off + 2) < 3 { return 0 }
    var store = fv_u32(f, f.gdef_off + 14)
    if store <= 0 { return 0 }
    return f.gdef_off + store
}

// The delta (font units, unrounded) of the device at `base + offset` when it
// is a VariationIndex (format 0x8000) into the GDEF store; hinting devices
// and a null offset give 0.
pub fn font_var_device_delta(font_sfnt_t f, int base, int offset, font_coords_t coords):f32 {
    if offset <= 0 || coords.count == 0 { return 0.0 }
    var at = base + offset
    if fv_u16(f, at + 4) != 0x8000 { return 0.0 }
    var store = font_var_gdef_store(f)
    if store <= 0 { return 0.0 }
    var delta = font_var_store_delta(f, store, fv_u16(f, at), fv_u16(f, at + 2), coords)
    return ((delta as f64) / 65536.0) as f32
}

// The MVAR delta (48.16 font units) of the metric `tag`; 0 if not varied.
pub fn font_var_metric_delta(font_sfnt_t f, string tag, font_coords_t coords):int {
    if f.mvar_off <= 0 || coords.count == 0 { return 0 }
    var size = fv_u16(f, f.mvar_off + 6)
    var count = fv_u16(f, f.mvar_off + 8)
    var store = fv_u16(f, f.mvar_off + 10)
    if store <= 0 || size < 8 { return 0 }
    var i = 0
    for i < count {
        var rec = f.mvar_off + 12 + i * size
        if font_sfnt_tag_is(f.data, f.len, rec, tag) {
            return font_var_store_delta(f, f.mvar_off + store, fv_u16(f, rec + 4), fv_u16(f, rec + 6), coords)
        }
        i += 1
    }
    return 0
}

// ---------------------------------------------------------------------------
// gvar: glyph outlines at a location
// ---------------------------------------------------------------------------
// read-fonts' glyf loader with gvar deltas (tables/gvar/deltas.rs,
// glyf/outline/load.rs): deltas in 16.16 as read-fonts accumulates them,
// sparse tuples completed by IUP, composites offset by whole-unit deltas and
// the outline moved by its first phantom point. Points stay in font units,
// as the default-instance outlines here do.

// Fixed * Fixed, rounded as font-types rounds it.
fn fv_fixed_mul(int a, int b):int {
    var ab = a * b
    var adjust = 0x8000
    if ab < 0 { adjust = 0x7FFF }
    return (ab + adjust) >> 16
}

// Fixed::to_i32: to the nearest whole unit, halves up.
fn fv_fixed_round(int v):int { return (v + 0x8000) >> 16 }

// The variation data of glyph `gid` as (start, end); start < 0 without.
fn fv_gvar_glyph(font_sfnt_t f, int gid):(int, int) {
    var g = f.gvar_off
    if g <= 0 || f.gvar_len < 20 { return (-1, -1) }
    var glyph_count = fv_u16(f, g + 12)
    if gid < 0 || gid >= glyph_count { return (-1, -1) }
    var long = (fv_u16(f, g + 14) & 1) != 0
    var array = g + fv_u32(f, g + 16)
    var a = 0
    var b = 0
    if long {
        a = fv_u32(f, g + 20 + gid * 4)
        b = fv_u32(f, g + 24 + gid * 4)
    } else {
        a = fv_u16(f, g + 20 + gid * 2) * 2
        b = fv_u16(f, g + 22 + gid * 2) * 2
    }
    if a < 0 || b <= a { return (-1, -1) }
    if array + b > g + f.gvar_len { return (-1, -1) }
    return (array + a, array + b)
}

// scalar_for: the 16.16 scalar of a tuple whose peak is at `peak` (and range
// at `start`/`end`, or -1) at `coords`; 0 where it does not apply.
fn fv_tuple_scalar(font_sfnt_t f, int axes, int peak_at, int start_at, int end_at, font_coords_t coords):int {
    var scalar = 65536
    var i = 0
    for i < axes {
        var peak = fv_i16(f, peak_at + i * 2)
        if peak != 0 {
            var coord = 0
            if i < coords.count { coord = coords.v[i] as int }
            if coord == 0 { return 0 }
            if peak != coord {
                if start_at >= 0 {
                    var start = fv_i16(f, start_at + i * 2)
                    var end = fv_i16(f, end_at + i * 2)
                    if !(start > peak || peak > end || (start < 0 && end > 0)) {
                        if coord <= start || coord >= end { return 0 }
                        if coord < peak {
                            scalar = fv_mul_div(scalar, (coord - start) * 4, (peak - start) * 4)
                        } else {
                            scalar = fv_mul_div(scalar, (end - coord) * 4, (end - peak) * 4)
                        }
                    }
                } else {
                    var lo = peak
                    if lo > 0 { lo = 0 }
                    var hi = peak
                    if hi < 0 { hi = 0 }
                    if coord < lo || coord > hi { return 0 }
                    scalar = fv_mul_div(scalar, coord * 4, peak * 4)
                }
            }
        }
        i += 1
    }
    return scalar
}

// Packed point numbers at `at`: their count (0 for all points) and the offset
// after them; the numbers go to `points`.
fn fv_packed_points(font_sfnt_t f, int at, ptr<vec<int>> points):(int, int) {
    var first = font_sfnt_u8(f.data, f.len, at)
    if first <= 0 { return (0, at + 1) }
    var count = first
    var pos = at + 1
    if first >= 128 {
        count = fv_u16(f, at) & 0x7FFF
        pos = at + 2
        if count == 0 { return (0, pos) }
    }
    var last = 0
    var seen = 0
    for seen < count {
        var control = font_sfnt_u8(f.data, f.len, pos)
        if control < 0 { return (seen, pos) }
        pos += 1
        var words = (control & 0x80) != 0
        var run = (control & 0x7F) + 1
        var r = 0
        for r < run {
            var v = 0
            if words {
                v = fv_u16(f, pos)
                pos += 2
            } else {
                v = font_sfnt_u8(f.data, f.len, pos)
                pos += 1
            }
            if seen < count {
                last += v
                (*points).push(last)
                seen += 1
            }
            r += 1
        }
    }
    return (count, pos)
}

// `n` packed deltas at `at` into `out`; returns the offset after them.
fn fv_packed_deltas(font_sfnt_t f, int at, int n, ptr<vec<int>> out):int {
    var pos = at
    var got = 0
    for got < n {
        var control = font_sfnt_u8(f.data, f.len, pos)
        if control < 0 { return pos }
        pos += 1
        var run = (control & 0x3F) + 1
        var size = 1
        if (control & 0xC0) == 0x80 { size = 0 }
        if (control & 0xC0) == 0x40 { size = 2 }
        if (control & 0xC0) == 0xC0 { size = 4 }
        var r = 0
        for r < run {
            var v = 0
            if size == 1 { v = fv_i8(f, pos) }
            if size == 2 { v = fv_i16(f, pos) }
            if size == 4 { v = fv_i32(f, pos) }
            pos += size
            if got < n {
                (*out).push(v)
                got += 1
            }
            r += 1
        }
    }
    return pos
}

// A delta in font units times `scalar`, in 16.16.
fn fv_scaled(int delta, int scalar):int {
    if scalar == 65536 { return delta << 16 }
    return fv_fixed_mul(delta << 16, scalar)
}

// IUP over one contour [s, e] (gvar deltas.rs interpolate_untouched): `px`,
// `py` the 16.16 points, `ox`, `oy` the moved ones, `marked` the referenced.
fn fv_iup_contour(vec<int> px, vec<int> py, vec<int> ox, vec<int> oy, vec<u8> marked, int s, int e):void {
    var first = -1
    var last = -1
    var i = s
    for i <= e {
        if marked[i] != 0 {
            if first < 0 {
                first = i
            } else {
                fv_iup_range(px, ox, last + 1, i, last, i)
                fv_iup_range(py, oy, last + 1, i, last, i)
            }
            last = i
        }
        i += 1
    }
    if first < 0 { return }
    if last == first {
        var dx = ox[first] - px[first]
        var dy = oy[first] - py[first]
        if dx == 0 && dy == 0 { return }
        i = s
        for i <= e {
            if i != first {
                ox[i] = ox[i] + dx
                oy[i] = oy[i] + dy
            }
            i += 1
        }
        return
    }
    fv_iup_range(px, ox, last + 1, e + 1, last, first)
    fv_iup_range(py, oy, last + 1, e + 1, last, first)
    fv_iup_range(px, ox, s, first, last, first)
    fv_iup_range(py, oy, s, first, last, first)
}

fn fv_iup_range(vec<int> p, vec<int> o, int from, int to, int ref1, int ref2):void {
    if from >= to { return }
    var lo = ref1
    var hi = ref2
    if p[ref1] > p[ref2] {
        lo = ref2
        hi = ref1
    }
    var in1 = p[lo]
    var in2 = p[hi]
    var out1 = o[lo]
    var out2 = o[hi]
    if in1 == in2 && out1 != out2 { return }
    var scale = 0
    if in1 != in2 { scale = fv_fixed_div(out2 - out1, in2 - in1) }
    var d1 = out1 - in1
    var d2 = out2 - in2
    var i = from
    for i < to {
        var c = p[i]
        if c <= in1 {
            o[i] = c + d1
        } else if c >= in2 {
            o[i] = c + d2
        } else {
            o[i] = out1 + fv_fixed_mul(c - in1, scale)
        }
        i += 1
    }
}

// Glyph deltas (16.16) for `n` targets: the points of a simple glyph plus its
// four phantom points (`points` given, IUP for sparse tuples), or a
// composite's components plus four (`points` empty, no IUP). Returns whether
// the glyph has variation data at all.
fn fv_glyph_deltas(font_sfnt_t f, int gid, font_coords_t coords, int n, ptr<font_sfnt_points_t> points, vec<int> dx, vec<int> dy):bool {
    var span = fv_gvar_glyph(f, gid)
    var gs = span[0]
    if gs < 0 { return false }
    var g = f.gvar_off
    var axes = fv_u16(f, g + 4)
    var shared_count = fv_u16(f, g + 6)
    var shared = g + fv_u32(f, g + 8)
    var count_word = fv_u16(f, gs)
    var tuples = count_word & 0x0FFF
    var header = gs + 4
    var data = gs + fv_u16(f, gs + 2)
    var shared_points = vec<int>.alloc(&ac.heap, 0, 0)
    var has_shared = (count_word & 0x8000) != 0
    var shared_n = 0
    if has_shared {
        var sp = fv_packed_points(f, data, &shared_points)
        shared_n = sp[0]
        data = sp[1]
    }
    var simple = points.ok && points.xs.len() + 4 == n
    var room = 0
    if simple { room = n }
    var px = vec<int>.alloc(&ac.heap, 0, room)
    var py = vec<int>.alloc(&ac.heap, 0, room)
    var ox = vec<int>.alloc(&ac.heap, 0, room)
    var oy = vec<int>.alloc(&ac.heap, 0, room)
    var marked = vec<u8>.alloc(&ac.heap, 0 as u8, room)
    if simple {
        var k = 0
        for k < points.xs.len() {
            px[k] = (points.xs[k] as int) << 16
            py[k] = (points.ys[k] as int) << 16
            k += 1
        }
    }
    var own = vec<int>.alloc(&ac.heap, 0, 0)
    var values = vec<int>.alloc(&ac.heap, 0, 0)
    var t = 0
    for t < tuples {
        var size = fv_u16(f, header)
        var index = fv_u16(f, header + 2)
        var hlen = 4
        var peak_at = -1
        if (index & 0x8000) != 0 {
            peak_at = header + 4
            hlen += axes * 2
        } else if (index & 0x0FFF) < shared_count {
            peak_at = shared + (index & 0x0FFF) * axes * 2
        }
        var start_at = -1
        var end_at = -1
        if (index & 0x4000) != 0 {
            start_at = header + hlen
            end_at = start_at + axes * 2
            hlen += axes * 4
        }
        var body = data
        data += size
        header += hlen
        t += 1
        if peak_at < 0 { continue }
        var scalar = fv_tuple_scalar(f, axes, peak_at, start_at, end_at, coords)
        if scalar == 0 { continue }
        var at = body
        var listed = shared_points
        var listed_n = shared_n
        var dense = has_shared && shared_n == 0
        if (index & 0x2000) != 0 {
            own.deinit()
            own = vec<int>.alloc(&ac.heap, 0, 0)
            var pp = fv_packed_points(f, body, &own)
            listed = own
            listed_n = pp[0]
            at = pp[1]
            dense = listed_n == 0
        } else if !has_shared {
            continue
        }
        values.deinit()
        values = vec<int>.alloc(&ac.heap, 0, 0)
        if dense {
            fv_packed_deltas(f, at, n * 2, &values)
            var k = 0
            for k < n {
                if k < values.len() { dx[k] = dx[k] + fv_scaled(values[k], scalar) }
                if n + k < values.len() { dy[k] = dy[k] + fv_scaled(values[n + k], scalar) }
                k += 1
            }
            continue
        }
        fv_packed_deltas(f, at, listed.len() * 2, &values)
        var m = listed.len()
        if !simple {
            var k = 0
            for k < m {
                var ix = listed[k]
                if ix < n {
                    if k < values.len() { dx[ix] = dx[ix] + fv_scaled(values[k], scalar) }
                    if m + k < values.len() { dy[ix] = dy[ix] + fv_scaled(values[m + k], scalar) }
                }
                k += 1
            }
            continue
        }
        // Sparse tuple of a simple glyph: move the listed points, infer the rest.
        var k = 0
        for k < n {
            ox[k] = px[k]
            oy[k] = py[k]
            marked[k] = 0 as u8
            k += 1
        }
        k = 0
        for k < m {
            var ix = listed[k]
            if ix < n {
                if k < values.len() { ox[ix] = ox[ix] + fv_scaled(values[k], scalar) }
                marked[ix] = 1 as u8
                if m + k < values.len() { oy[ix] = oy[ix] + fv_scaled(values[m + k], scalar) }
            }
            k += 1
        }
        var s = 0
        var c = 0
        for c < points.ends.len() {
            var e = points.ends[c]
            if e >= s {
                fv_iup_contour(px, py, ox, oy, marked, s, e)
                s = e + 1
            }
            c += 1
        }
        k = 0
        for k < n {
            dx[k] = dx[k] + ox[k] - px[k]
            dy[k] = dy[k] + oy[k] - py[k]
            k += 1
        }
    }
    shared_points.deinit()
    own.deinit()
    values.deinit()
    px.deinit()
    py.deinit()
    ox.deinit()
    oy.deinit()
    marked.deinit()
    return true
}

// An outline being loaded: points of every component so far, in font units.
type fv_outline_t = struct {
    vec<f32> xs
    vec<f32> ys
    vec<u8> flags
    vec<int> ends
    // x of the first phantom point (xMin - lsb plus its delta).
    f32 phantom
}

fn fv_lsb(font_sfnt_t f, int gid):int {
    if f.num_hmetrics <= 0 { return 0 }
    if gid < f.num_hmetrics { return fv_i16(f, f.hmtx_off + 4 * gid + 2) }
    return fv_i16(f, f.hmtx_off + 4 * f.num_hmetrics + 2 * (gid - f.num_hmetrics))
}

// The phantom x delta in font units: whole units when HVAR states the
// advances (Scale26Dot6 rounding), else exact.
fn fv_phantom_delta(font_sfnt_t f, int delta):f32 {
    if f.hvar_off > 0 { return fv_fixed_round(delta) as f32 }
    return ((delta as f64) / 65536.0) as f32
}

fn fv_load(font_sfnt_t f, font_coords_t coords, int gid, int depth, ptr<fv_outline_t> out):bool {
    if depth > 16 || gid < 0 || gid >= f.num_glyphs { return false }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || b < a || f.glyf_off + b > f.len { return false }
    var lsb = fv_lsb(f, gid)
    if a == b {
        out.phantom = (-lsb) as f32
        var ex = vec<int>.alloc(&ac.heap, 0, 4)
        var ey = vec<int>.alloc(&ac.heap, 0, 4)
        var none = font_sfnt_points_t{}
        if fv_glyph_deltas(f, gid, coords, 4, &none, ex, ey) { out.phantom = out.phantom + (fv_fixed_round(ex[0]) as f32) }
        return true
    }
    if b - a < 10 { return false }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    var x_min = font_sfnt_i16(f.data, f.len, base + 2)
    if ncont >= 0 { return fv_load_simple(f, coords, gid, base, limit, ncont, (x_min - lsb) as f32, out) }
    if ncont != -1 { return false }
    return fv_load_composite(f, coords, gid, base, limit, depth, (x_min - lsb) as f32, out)
}

fn fv_load_simple(font_sfnt_t f, font_coords_t coords, int gid, int base, int limit, int ncont, f32 phantom, ptr<fv_outline_t> out):bool {
    var p = font_sfnt_simple_points(f, base, limit, ncont)
    if !p.ok {
        p.release()
        return false
    }
    var n = p.xs.len()
    var dx = vec<int>.alloc(&ac.heap, 0, n + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, n + 4)
    out.phantom = phantom
    if fv_glyph_deltas(f, gid, coords, n + 4, &p, dx, dy) {
        out.phantom = phantom + fv_phantom_delta(f, dx[n])
    }
    var point_base = out.xs.len()
    var i = 0
    for i < n {
        out.xs.push(p.xs[i] + (((dx[i] as f64) / 65536.0) as f32))
        out.ys.push(p.ys[i] + (((dy[i] as f64) / 65536.0) as f32))
        out.flags.push(p.flags[i])
        i += 1
    }
    i = 0
    for i < p.ends.len() {
        out.ends.push(p.ends[i] + point_base)
        i += 1
    }
    p.release()
    dx.deinit()
    dy.deinit()
    return true
}

fn fv_f2dot14(font_sfnt_t f, int at):f32 { return (fv_i16(f, at) as f32) / (16384.0 as f32) }

// FreeType's estimate of a basis vector's length (hypot_fixed), in 2.14.
fn fv_hypot(font_sfnt_t f, int a_at, int b_at):f32 {
    var a = fv_i16(f, a_at) * 4
    var b = fv_i16(f, b_at) * 4
    if a < 0 { a = -a }
    if b < 0 { b = -b }
    var h = b + ((3 * a) >> 3)
    if a > b { h = a + ((3 * b) >> 3) }
    return ((h as f64) / 65536.0) as f32
}

fn fv_load_composite(font_sfnt_t f, font_coords_t coords, int gid, int base, int limit, int depth, f32 phantom, ptr<fv_outline_t> out):bool {
    // Count the components first: the deltas are one per component plus four.
    var count = 0
    var pos = base + 10
    var more = true
    for more {
        if pos + 4 > limit { return false }
        var flags = fv_u16(f, pos)
        pos += 4
        if (flags & 1) != 0 { pos += 4 } else { pos += 2 }
        if (flags & 8) != 0 { pos += 2 } else if (flags & 0x40) != 0 { pos += 4 } else if (flags & 0x80) != 0 { pos += 8 }
        count += 1
        if count > 64 { return false }
        if (flags & 0x20) == 0 { more = false }
    }
    var dx = vec<int>.alloc(&ac.heap, 0, count + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, count + 4)
    var none = font_sfnt_points_t{}
    var have = fv_glyph_deltas(f, gid, coords, count + 4, &none, dx, dy)
    out.phantom = phantom
    if have { out.phantom = phantom + (fv_fixed_round(dx[count]) as f32) }
    var point_base = out.xs.len()
    pos = base + 10
    var i = 0
    for i < count {
        var flags = fv_u16(f, pos)
        var child = fv_u16(f, pos + 2)
        pos += 4
        var arg1 = 0
        var arg2 = 0
        if (flags & 1) != 0 {
            if (flags & 2) != 0 {
                arg1 = fv_i16(f, pos)
                arg2 = fv_i16(f, pos + 2)
            } else {
                arg1 = fv_u16(f, pos)
                arg2 = fv_u16(f, pos + 2)
            }
            pos += 4
        } else {
            if (flags & 2) != 0 {
                arg1 = fv_i8(f, pos)
                arg2 = fv_i8(f, pos + 1)
            } else {
                arg1 = font_sfnt_u8(f.data, f.len, pos)
                arg2 = font_sfnt_u8(f.data, f.len, pos + 1)
            }
            pos += 2
        }
        var xx = 1.0 as f32
        var xy = 0.0 as f32
        var yx = 0.0 as f32
        var yy = 1.0 as f32
        var have_xform = true
        var hx = 1.0 as f32
        var hy = 1.0 as f32
        if (flags & 8) != 0 {
            xx = fv_f2dot14(f, pos)
            yy = xx
            hx = xx
            if hx < 0.0 { hx = -hx }
            hy = hx
            pos += 2
        } else if (flags & 0x40) != 0 {
            xx = fv_f2dot14(f, pos)
            yy = fv_f2dot14(f, pos + 2)
            hx = xx
            if hx < 0.0 { hx = -hx }
            hy = yy
            if hy < 0.0 { hy = -hy }
            pos += 4
        } else if (flags & 0x80) != 0 {
            xx = fv_f2dot14(f, pos)
            yx = fv_f2dot14(f, pos + 2)
            xy = fv_f2dot14(f, pos + 4)
            yy = fv_f2dot14(f, pos + 6)
            hx = fv_hypot(f, pos, pos + 4)
            hy = fv_hypot(f, pos + 6, pos + 2)
            pos += 8
        } else {
            have_xform = false
        }
        var saved = out.phantom
        var start = out.xs.len()
        if !fv_load(f, coords, child, depth + 1, out) { return false }
        var end = out.xs.len()
        if (flags & 0x200) == 0 { out.phantom = saved }
        if have_xform {
            var k = start
            for k < end {
                var x = out.xs[k]
                var y = out.ys[k]
                out.xs[k] = x * xx + y * xy
                out.ys[k] = x * yx + y * yy
                k += 1
            }
        }
        var ox = 0.0 as f32
        var oy = 0.0 as f32
        if (flags & 2) != 0 {
            var x = arg1 as f32
            var y = arg2 as f32
            if have_xform && (flags & 0x1800) == 0x800 {
                x = x * hx
                y = y * hy
            }
            if have {
                x = x + (fv_fixed_round(dx[i]) as f32)
                y = y + (fv_fixed_round(dy[i]) as f32)
            }
            ox = x
            oy = y
        } else {
            var bp = point_base + arg1
            var cp = start + arg2
            if bp >= out.xs.len() || cp >= out.xs.len() { return false }
            ox = out.xs[bp] - out.xs[cp]
            oy = out.ys[bp] - out.ys[cp]
        }
        if ox != 0.0 || oy != 0.0 {
            var k = start
            for k < end {
                out.xs[k] = out.xs[k] + ox
                out.ys[k] = out.ys[k] + oy
                k += 1
            }
        }
        i += 1
    }
    dx.deinit()
    dy.deinit()
    return true
}

// The outline of `glyph` at `coords` in font units (y up), placed by its
// first phantom point as read-fonts places it.
pub fn font_var_glyph_commands(font_sfnt_t f, u16 glyph, font_coords_t coords):font_sfnt_outline_units_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    var o = fv_outline_t{
        xs: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        ys: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        ends: vec<int>.alloc(&ac.heap, 0, 0),
    }
    var ok = f.ok && f.glyf_off > 0 && f.loca_off > 0 && fv_load(f, coords, glyph as int, 0, &o)
    if ok {
        if o.phantom != 0.0 {
            var i = 0
            for i < o.xs.len() {
                o.xs[i] = o.xs[i] - o.phantom
                i += 1
            }
        }
        ok = font_sfnt_emit_points(o.xs, o.ys, o.flags, o.ends, &cmds)
    }
    o.xs.deinit()
    o.ys.deinit()
    o.flags.deinit()
    o.ends.deinit()
    return font_sfnt_outline_units_t{ok: ok, commands: cmds}
}

// ---------------------------------------------------------------------------
// Outlines in 26.6 at a size, as read-fonts' Scale26Dot6 loads them for
// cpui's scalers: font units times the 16.16 scale into 26.6, variation
// deltas in 16.16 rounded as FreeType rounds them, composite transforms in
// 16.16, and the outline moved by its first phantom point.
// ---------------------------------------------------------------------------

type fv26_scale_t = struct {
    int scale
    bool varies
    bool has_hvar
}

type fv26_outline_t = struct {
    vec<int> xs
    vec<int> ys
    vec<u8> flags
    vec<int> ends
    // x of the first phantom point (26.6).
    int phantom
}

// Scale26Dot6::mul: font units (as 16.16 bits) times the scale, in 26.6.
fn fv26_mul(fv26_scale_t s, int units):int { return cff_mul(units, s.scale) }

// Scale26Dot6::mul_point_with_delta: font units plus a 26.6 delta, scaled
// and rounded back to 26.6.
fn fv26_mul_delta(fv26_scale_t s, int units, int delta26):int {
    var v = cff_wrap((units << 6) + delta26)
    return (cff_mul(v, s.scale) + 32) >> 6
}

// Fixed::to_f26dot6.
fn fv26_from_fixed(int v):int { return cff_wrap(v + 0x200) >> 10 }

// hypot_fixed over two F2Dot14 read as 16.16.
fn fv26_hypot(font_sfnt_t f, int a_at, int b_at):int {
    var a = fv_i16(f, a_at) * 4
    var b = fv_i16(f, b_at) * 4
    if a < 0 { a = -a }
    if b < 0 { b = -b }
    if a > b { return a + ((3 * b) >> 3) }
    return b + ((3 * a) >> 3)
}

fn fv26_load(font_sfnt_t f, font_coords_t coords, fv26_scale_t s, int gid, int depth, ptr<fv26_outline_t> out):bool {
    if depth > 16 || gid < 0 || gid >= f.num_glyphs { return false }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || b < a || f.glyf_off + b > f.len { return false }
    var lsb = fv_lsb(f, gid)
    if a == b {
        // load_empty: whole-unit phantom deltas, then scaled.
        var units = -lsb
        if s.varies {
            var ex = vec<int>.alloc(&ac.heap, 0, 4)
            var ey = vec<int>.alloc(&ac.heap, 0, 4)
            var none = font_sfnt_points_t{}
            if fv_glyph_deltas(f, gid, coords, 4, &none, ex, ey) { units += fv_fixed_round(ex[0]) }
            ex.deinit()
            ey.deinit()
        }
        out.phantom = fv26_mul(s, units)
        return true
    }
    if b - a < 10 { return false }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    var x_min = font_sfnt_i16(f.data, f.len, base + 2)
    if ncont >= 0 { return fv26_load_simple(f, coords, s, gid, base, limit, ncont, x_min - lsb, out) }
    if ncont != -1 { return false }
    return fv26_load_composite(f, coords, s, gid, base, limit, depth, x_min - lsb, out)
}

fn fv26_load_simple(font_sfnt_t f, font_coords_t coords, fv26_scale_t s, int gid, int base, int limit, int ncont, int phantom_units, ptr<fv26_outline_t> out):bool {
    var p = font_sfnt_simple_points(f, base, limit, ncont)
    if !p.ok {
        p.release()
        return false
    }
    var n = p.xs.len()
    var dx = vec<int>.alloc(&ac.heap, 0, n + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, n + 4)
    // A varying font takes the delta path even for a glyph with no
    // variation data of its own (zero deltas round differently).
    var have = false
    if s.varies {
        var span = fv_gvar_glyph(f, gid)
        if span[0] < 0 {
            have = true
        } else {
            have = fv_glyph_deltas(f, gid, coords, n + 4, &p, dx, dy)
        }
    }
    var point_base = out.xs.len()
    var i = 0
    for i < n {
        var ux = p.xs[i] as int
        var uy = p.ys[i] as int
        if have {
            out.xs.push(fv26_mul_delta(s, ux, fv26_from_fixed(dx[i])))
            out.ys.push(fv26_mul_delta(s, uy, fv26_from_fixed(dy[i])))
        } else {
            out.xs.push(fv26_mul(s, ux))
            out.ys.push(fv26_mul(s, uy))
        }
        out.flags.push(p.flags[i])
        i += 1
    }
    if have {
        if s.has_hvar {
            out.phantom = fv26_mul_delta(s, phantom_units, fv_fixed_round(dx[n]) << 6)
        } else {
            out.phantom = fv26_mul_delta(s, phantom_units, fv26_from_fixed(dx[n]))
        }
    } else {
        out.phantom = fv26_mul(s, phantom_units)
    }
    i = 0
    for i < p.ends.len() {
        out.ends.push(p.ends[i] + point_base)
        i += 1
    }
    p.release()
    dx.deinit()
    dy.deinit()
    return true
}

fn fv26_load_composite(font_sfnt_t f, font_coords_t coords, fv26_scale_t s, int gid, int base, int limit, int depth, int phantom_units, ptr<fv26_outline_t> out):bool {
    var count = 0
    var pos = base + 10
    var more = true
    for more {
        if pos + 4 > limit { return false }
        var flags = fv_u16(f, pos)
        pos += 4
        if (flags & 1) != 0 { pos += 4 } else { pos += 2 }
        if (flags & 8) != 0 { pos += 2 } else if (flags & 0x40) != 0 { pos += 4 } else if (flags & 0x80) != 0 { pos += 8 }
        count += 1
        if count > 64 { return false }
        if (flags & 0x20) == 0 { more = false }
    }
    var dx = vec<int>.alloc(&ac.heap, 0, count + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, count + 4)
    var have = false
    var units = phantom_units
    if s.varies {
        var none = font_sfnt_points_t{}
        have = fv_glyph_deltas(f, gid, coords, count + 4, &none, dx, dy)
        // add_phantom_delta: whole units.
        if have { units += fv_fixed_round(dx[count]) }
    }
    out.phantom = fv26_mul(s, units)
    var point_base = out.xs.len()
    pos = base + 10
    var i = 0
    for i < count {
        var flags = fv_u16(f, pos)
        var child = fv_u16(f, pos + 2)
        pos += 4
        var arg1 = 0
        var arg2 = 0
        if (flags & 1) != 0 {
            if (flags & 2) != 0 {
                arg1 = fv_i16(f, pos)
                arg2 = fv_i16(f, pos + 2)
            } else {
                arg1 = fv_u16(f, pos)
                arg2 = fv_u16(f, pos + 2)
            }
            pos += 4
        } else {
            if (flags & 2) != 0 {
                arg1 = fv_i8(f, pos)
                arg2 = fv_i8(f, pos + 1)
            } else {
                arg1 = font_sfnt_u8(f.data, f.len, pos)
                arg2 = font_sfnt_u8(f.data, f.len, pos + 1)
            }
            pos += 2
        }
        // FixedTransform: F2Dot14 widened to 16.16.
        var xx = 65536
        var xy = 0
        var yx = 0
        var yy = 65536
        var have_xform = true
        var hx = 65536
        var hy = 65536
        if (flags & 8) != 0 {
            xx = fv_i16(f, pos) * 4
            yy = xx
            hx = cff_abs(xx)
            hy = hx
            pos += 2
        } else if (flags & 0x40) != 0 {
            xx = fv_i16(f, pos) * 4
            yy = fv_i16(f, pos + 2) * 4
            hx = cff_abs(xx)
            hy = cff_abs(yy)
            pos += 4
        } else if (flags & 0x80) != 0 {
            xx = fv_i16(f, pos) * 4
            yx = fv_i16(f, pos + 2) * 4
            xy = fv_i16(f, pos + 4) * 4
            yy = fv_i16(f, pos + 6) * 4
            hx = fv26_hypot(f, pos, pos + 4)
            hy = fv26_hypot(f, pos + 6, pos + 2)
            pos += 8
        } else {
            have_xform = false
        }
        var saved = out.phantom
        var start = out.xs.len()
        if !fv26_load(f, coords, s, child, depth + 1, out) {
            dx.deinit()
            dy.deinit()
            return false
        }
        var end = out.xs.len()
        if (flags & 0x200) == 0 { out.phantom = saved }
        if have_xform {
            var k = start
            for k < end {
                var x = out.xs[k]
                var y = out.ys[k]
                out.xs[k] = cff_wrap(cff_mul(x, xx) + cff_mul(y, xy))
                out.ys[k] = cff_wrap(cff_mul(x, yx) + cff_mul(y, yy))
                k += 1
            }
        }
        var ox = 0
        var oy = 0
        if (flags & 2) != 0 {
            var x2 = arg1
            var y2 = arg2
            if have_xform && (flags & 0x1800) == 0x800 {
                x2 = cff_mul(x2, hx)
                y2 = cff_mul(y2, hy)
            }
            if have {
                x2 += fv_fixed_round(dx[i])
                y2 += fv_fixed_round(dy[i])
            }
            ox = fv26_mul(s, x2)
            oy = fv26_mul(s, y2)
        } else {
            var bp = point_base + arg1
            var cp = start + arg2
            if bp >= out.xs.len() || cp >= out.xs.len() {
                dx.deinit()
                dy.deinit()
                return false
            }
            ox = cff_wrap(out.xs[bp] - out.xs[cp])
            oy = cff_wrap(out.ys[bp] - out.ys[cp])
        }
        if ox != 0 || oy != 0 {
            var k2 = start
            for k2 < end {
                out.xs[k2] = cff_wrap(out.xs[k2] + ox)
                out.ys[k2] = cff_wrap(out.ys[k2] + oy)
                k2 += 1
            }
        }
        i += 1
    }
    dx.deinit()
    dy.deinit()
    return true
}

fn fv26_f32(int v):f32 { return (v as f32) * ((1.0 / 64.0) as f32) }

fn fv26_on(u8 flag):bool { return (flag & 1) != 0 }
fn fv26_cubic(u8 flag):bool { return (flag & 0x81) == 0x80 }
fn fv26_quad(u8 flag):bool { return (flag & 0x81) == 0 }

// Pixel commands, y down.
fn fv26_move(ptr<vec<outline_command_t>> out, int x, int y) { (*out).push(outline_move(fv26_f32(x), -fv26_f32(y))) }
fn fv26_line(ptr<vec<outline_command_t>> out, int x, int y) { (*out).push(outline_line(fv26_f32(x), -fv26_f32(y))) }
fn fv26_quad_to(ptr<vec<outline_command_t>> out, int cx, int cy, int x, int y) { (*out).push(outline_quad(fv26_f32(cx), -fv26_f32(cy), fv26_f32(x), -fv26_f32(y))) }
fn fv26_cubic_to(ptr<vec<outline_command_t>> out, int ax, int ay, int bx, int by, int x, int y) { (*out).push(outline_cubic(fv26_f32(ax), -fv26_f32(ay), fv26_f32(bx), -fv26_f32(by), fv26_f32(x), -fv26_f32(y))) }

// midpoint_i32: FreeType's integer midpoint.
fn fv26_mid(int a, int b):int { return cff_wrap(a + b) / 2 }

// PendingState::emit for point `k` (or the start point when k < 0).
type fv26_walk_t = struct {
    int state
    int ax
    int ay
    int bx
    int by
}

fn fv26_emit(ptr<fv26_walk_t> w, int x, int y, u8 flag, ptr<vec<outline_command_t>> out):bool {
    var st = (*w).state
    if st == 0 {
        if fv26_quad(flag) {
            (*w).state = 1
            (*w).ax = x
            (*w).ay = y
        } else if fv26_cubic(flag) {
            (*w).state = 2
            (*w).ax = x
            (*w).ay = y
        } else {
            fv26_line(out, x, y)
        }
        return true
    }
    if st == 1 {
        if fv26_quad(flag) {
            fv26_quad_to(out, (*w).ax, (*w).ay, fv26_mid((*w).ax, x), fv26_mid((*w).ay, y))
            (*w).ax = x
            (*w).ay = y
            return true
        }
        if fv26_cubic(flag) { return false }
        fv26_quad_to(out, (*w).ax, (*w).ay, x, y)
        (*w).state = 0
        return true
    }
    if st == 2 {
        if !fv26_cubic(flag) { return false }
        (*w).state = 3
        (*w).bx = x
        (*w).by = y
        return true
    }
    if fv26_quad(flag) { return false }
    if fv26_cubic(flag) {
        fv26_cubic_to(out, (*w).ax, (*w).ay, (*w).bx, (*w).by, fv26_mid((*w).bx, x), fv26_mid((*w).by, y))
        (*w).state = 2
        (*w).ax = x
        (*w).ay = y
        return true
    }
    fv26_cubic_to(out, (*w).ax, (*w).ay, (*w).bx, (*w).by, x, y)
    (*w).state = 0
    return true
}

// walk_contour with PathContourStart::ScanBackward over points [a, b].
fn fv26_contour(fv26_outline_t o, int a, int b, ptr<vec<outline_command_t>> out):bool {
    var len = b - a + 1
    if len <= 0 { return true }
    var fx = o.xs[a]
    var fy = o.ys[a]
    var ff = o.flags[a]
    var lx = o.xs[b]
    var ly = o.ys[b]
    var lf = o.flags[b]
    var sx = 0
    var sy = 0
    var start = 0
    var count = 0
    if fv26_on(ff) {
        sx = fx
        sy = fy
        start = 1
        count = len - 1
    } else if fv26_cubic(ff) {
        if fv26_on(lf) {
            sx = lx
            sy = ly
            count = len - 1
        } else if fv26_cubic(lf) {
            sx = fv26_mid(lx, fx)
            sy = fv26_mid(ly, fy)
            count = len
        } else {
            return false
        }
    } else {
        if fv26_on(lf) {
            sx = lx
            sy = ly
            count = len - 1
        } else if fv26_quad(lf) {
            sx = fv26_mid(lx, fx)
            sy = fv26_mid(ly, fy)
            count = len
        } else {
            return false
        }
    }
    fv26_move(out, sx, sy)
    var w = fv26_walk_t{}
    var k = 0
    for k < count {
        var idx = start + k
        if idx >= len { idx -= len }
        if !fv26_emit(&w, o.xs[a + idx], o.ys[a + idx], o.flags[a + idx], out) { return false }
        k += 1
    }
    if w.state != 0 {
        if !fv26_emit(&w, sx, sy, 1 as u8, out) { return false }
    }
    (*out).push(outline_close())
    return true
}

// The outline cpui draws for `glyph` at `coords` and `ppem` pixels per em:
// in pixels, y down (`pixels`).
pub fn font_var_outline_px(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 ppem):outline_glyph_option_t {
    if !f.ok || f.glyf_off <= 0 || f.loca_off <= 0 || f.units_per_em <= 0 || ppem <= (0.0 as f32) { return outline_glyph_option_t{} }
    var s = fv26_scale_t{
        scale: fv_fixed_div((ppem * (64.0 as f32)) as int, f.units_per_em),
        varies: f.gvar_off > 0 && coords.count > 0,
        has_hvar: f.hvar_off > 0,
    }
    var o = fv26_outline_t{
        xs: vec<int>.alloc(&ac.heap, 0, 0),
        ys: vec<int>.alloc(&ac.heap, 0, 0),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        ends: vec<int>.alloc(&ac.heap, 0, 0),
    }
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    var ok = fv26_load(f, coords, s, glyph as int, 0, &o)
    if ok {
        // Pass::finish: positioned by the first phantom point.
        if o.phantom != 0 {
            var i = 0
            for i < o.xs.len() {
                o.xs[i] = cff_wrap(o.xs[i] - o.phantom)
                i += 1
            }
        }
        var first = 0
        var c = 0
        for c < o.ends.len() && ok {
            var end = o.ends[c]
            if end < first || end >= o.xs.len() {
                ok = false
            } else {
                ok = fv26_contour(o, first, end, &cmds)
            }
            first = end + 1
            c += 1
        }
    }
    o.xs.deinit()
    o.ys.deinit()
    o.flags.deinit()
    o.ends.deinit()
    if !ok {
        cmds.deinit()
        return outline_glyph_option_t{}
    }
    var advance = font_var_advance(f, glyph, coords) / (f.units_per_em as f32)
    return outline_glyph_option_t{ok: true, value: outline_glyph_t{outline: cmds, advance: advance, pixels: true}}
}

// The outline of `glyph` at `coords` (em, y down, advance at `coords`): the
// default outline when the font does not vary or the location is the default.
pub fn font_var_outline(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 skew):outline_glyph_option_t {
    if coords.count == 0 || f.gvar_off <= 0 || f.glyf_off <= 0 { return font_sfnt_outline(f, glyph, skew) }
    if f.units_per_em <= 0 { return outline_glyph_option_t{} }
    var got = font_var_glyph_commands(f, glyph, coords)
    if !got.ok {
        got.commands.deinit()
        return outline_glyph_option_t{}
    }
    return outline_glyph_of_units(got.commands, font_var_advance(f, glyph, coords), f.units_per_em as f32, skew)
}
