mod font

import allocator as ac
import libc

// Face metrics as glyphs.rs `compute_metrics` and `heights` read them through
// read-fonts (0.47):
//
//  - the line is Metrics::h_line (model/metrics/global.rs): the OS/2 typo
//    line when USE_TYPO_METRICS is set, else hhea when either end is nonzero,
//    else the typo line when either end is, else the OS/2 win line; each end
//    taken by its size, the MVAR delta (hasc/hdsc, hcla/hcld) added first;
//  - x-height and cap height are OS/2 sxHeight/sCapHeight (version 2 on)
//    plus their MVAR deltas when positive, else the ink top of 'x'/'H':
//    GlyphMetrics::extents(glyph).y_bearing (model/metrics/glyph.rs). That is
//    the glyf header yMax at the default location, the control box of the
//    outline loaded as ScaleF32 loads it (f32 points and deltas, no rounding)
//    at any other, and the control box of a CFF2 or CFF charstring;
//  - the '0' advance with HVAR, else with the gvar phantom points.
//
// Not measured as read-fonts measures them: glyphs of fonts with sbix, CBDT,
// COLR or VARC tables (read from those first there).

// a * b in f32, rounded once. The product of two f32 is exact in f64, and
// the conversion keeps nax from fusing it with a following add into one
// fmadd, which rounds once where Rust rounds twice.
fn fb_mul(f32 a, f32 b):f32 { return ((a as f64) * (b as f64)) as f32 }

// Fixed::to_f32.
fn fb_fixed_f32(int bits):f32 { return (bits as f32) * ((1.0 / 65536.0) as f32) }

// F48Dot16::to_f32.
fn fb_f48_f32(int bits):f32 { return ((bits as f64) / 65536.0) as f32 }

// F48Dot16::from_f64: to the nearest 1/65536, halves away from zero.
fn fb_f48_from(f64 x):int {
    var frac = 0.5
    if x < 0.0 { frac = -0.5 }
    return (x * 65536.0 + frac) as int
}

fn fb_abs(int v):int {
    if v < 0 { return -v }
    return v
}

// ---------------------------------------------------------------------------
// Line and stated heights (Metrics::from_sfnt, Metrics::h_line)
// ---------------------------------------------------------------------------

// read-fonts units_per_em: the head value when it is 16..=16384, else 1000.
fn fb_units_per_em(int stated):int {
    if stated >= 16 && stated <= 16384 { return stated }
    return 1000
}

// Metrics::h_line with these MVAR deltas (48.16): the ends as 48.16 values,
// (0, 0) when the font states no line (unwrap_or_default).
fn fb_h_line(font_system_face_metrics_t face, int hasc, int hdsc, int hcla, int hcld):(int, int) {
    // line_box: the ascender above the baseline and the descender below it.
    var ha = fb_abs((face.hhea_ascender << 16) + hasc)
    var hd = -fb_abs((face.hhea_descender << 16) + hdsc)
    var ta = fb_abs((face.typo_ascender << 16) + hasc)
    var td = -fb_abs((face.typo_descender << 16) + hdsc)
    if face.has_os2 && face.use_typo { return (ta, td) }
    if face.has_hhea && (ha != 0 || hd != 0) { return (ha, hd) }
    if face.has_os2 && (ta != 0 || td != 0) { return (ta, td) }
    // The OS/2 clipping line, kept as stated.
    if face.has_os2 { return ((face.win_ascent << 16) + hcla, -((face.win_descent << 16) + hcld)) }
    if face.has_hhea { return (ha, hd) }
    return (0, 0)
}

// The face-wide values Metrics::from_sfnt reads at the default location:
// units per em, the hhea and OS/2 lines and the line h_line picks, and the
// stated heights (present from OS/2 version 2, whatever their sign). The '0'
// advance and the ink tops are left to the caller.
pub fn font_face_metrics_read(font_sfnt_t f):font_system_face_metrics_t {
    var face = font_system_face_metrics_t{}
    if !f.ok { return face }
    face.units_per_em = fb_units_per_em(f.units_per_em) as f32
    if f.hhea_off > 0 {
        face.has_hhea = true
        face.hhea_ascender = font_sfnt_i16(f.data, f.len, f.hhea_off + 4)
        face.hhea_descender = font_sfnt_i16(f.data, f.len, f.hhea_off + 6)
    }
    // Os2::MIN_SIZE is the 78 bytes of version 0; later fields count only
    // when the version has them and the table holds them.
    var os2 = f.os2_off
    if os2 > 0 && f.os2_len >= 78 {
        face.has_os2 = true
        var version = font_sfnt_u16(f.data, f.len, os2)
        face.use_typo = (font_sfnt_u16(f.data, f.len, os2 + 62) & 0x80) != 0
        face.typo_ascender = font_sfnt_i16(f.data, f.len, os2 + 68)
        face.typo_descender = font_sfnt_i16(f.data, f.len, os2 + 70)
        face.win_ascent = font_sfnt_u16(f.data, f.len, os2 + 74)
        face.win_descent = font_sfnt_u16(f.data, f.len, os2 + 76)
        if version >= 2 && f.os2_len >= 88 {
            face.has_x_height = true
            face.x_height = font_sfnt_i16(f.data, f.len, os2 + 86) as f32
        }
        if version >= 2 && f.os2_len >= 90 {
            face.has_cap_height = true
            face.cap_height = font_sfnt_i16(f.data, f.len, os2 + 88) as f32
        }
    }
    var line = fb_h_line(face, 0, 0, 0, 0)
    face.ascender = fb_f48_f32(line[0])
    face.descender = fb_f48_f32(line[1])
    return face
}

// The face metrics of `face` (read by font_sfnt_face_metrics at the default
// location) at `coords`: the line and stated heights with their MVAR deltas,
// the '0' advance there, and the ink tops there where no positive height is
// stated.
pub fn font_face_metrics_at(font_sfnt_t f, font_system_face_metrics_t face, font_coords_t coords):font_system_face_metrics_t {
    if coords.count == 0 { return face }
    var out = face
    var line = fb_h_line(face, font_var_metric_delta(f, 'hasc', coords), font_var_metric_delta(f, 'hdsc', coords), font_var_metric_delta(f, 'hcla', coords), font_var_metric_delta(f, 'hcld', coords))
    out.ascender = fb_f48_f32(line[0])
    out.descender = fb_f48_f32(line[1])
    if face.has_x_height {
        out.x_height = fb_f48_f32(((face.x_height as int) << 16) + font_var_metric_delta(f, 'xhgt', coords))
    }
    if face.has_cap_height {
        out.cap_height = fb_f48_f32(((face.cap_height as int) << 16) + font_var_metric_delta(f, 'cpht', coords))
    }
    out.zero_advance = font_bounds_advance(f, font_sfnt_glyph(f, 48), coords)
    out.has_x_ink = false
    out.x_ink_top = 0.0
    if !(out.has_x_height && out.x_height > 0.0) {
        out.has_x_ink = true
        out.x_ink_top = font_bounds_top(f, font_sfnt_glyph(f, 120), coords)
    }
    out.has_cap_ink = false
    out.cap_ink_top = 0.0
    if !(out.has_cap_height && out.cap_height > 0.0) {
        out.has_cap_ink = true
        out.cap_ink_top = font_bounds_top(f, font_sfnt_glyph(f, 72), coords)
    }
    return out
}

// ---------------------------------------------------------------------------
// Advance at a location (GlyphMetrics::h_advance_batched_varied)
// ---------------------------------------------------------------------------

// find_glyph_and_point_count: the glyph whose phantom points carry the
// metrics of `gid` (the last USE_MY_METRICS component, recursively) and its
// point count (components for a composite); (-1, 0) when unreadable.
fn fb_metrics_glyph(font_sfnt_t f, int gid, int depth):(int, int) {
    if depth > 64 || gid < 0 || gid >= f.num_glyphs { return (-1, 0) }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 { return (-1, 0) }
    if a == b { return (gid, 0) }
    if b < a || (f.glyf_len > 0 && b > f.glyf_len) || b - a < 10 { return (-1, 0) }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    if ncont >= 0 {
        if ncont == 0 { return (gid, 0) }
        var last = font_sfnt_u16(f.data, f.len, base + 10 + 2 * (ncont - 1))
        if last < 0 || base + 10 + 2 * ncont > limit { return (-1, 0) }
        return (gid, last + 1)
    }
    var count = 0
    var inherit = -1
    var pos = base + 10
    var more = true
    for more {
        if pos + 4 > limit { return (-1, 0) }
        var flags = fv_u16(f, pos)
        if (flags & 0x200) != 0 { inherit = fv_u16(f, pos + 2) }
        pos += 4
        if (flags & 1) != 0 { pos += 4 } else { pos += 2 }
        if (flags & 8) != 0 { pos += 2 } else if (flags & 0x40) != 0 { pos += 4 } else if (flags & 0x80) != 0 { pos += 8 }
        count += 1
        if (flags & 0x20) == 0 { more = false }
    }
    if inherit >= 0 { return fb_metrics_glyph(f, inherit, depth + 1) }
    return (gid, count)
}

// The advance of `glyph` at `coords` in font units: hmtx plus the HVAR delta;
// without HVAR, plus the change in span of the gvar phantom points; never
// below zero.
pub fn font_bounds_advance(font_sfnt_t f, u16 glyph, font_coords_t coords):f32 {
    if coords.count == 0 || f.hvar_off > 0 || f.gvar_off <= 0 || f.glyf_off <= 0 || f.loca_off <= 0 {
        return font_var_advance(f, glyph, coords)
    }
    var gid = glyph as int
    if !f.ok || gid >= f.num_glyphs { return 0.0 }
    var advance = font_sfnt_advance(f, glyph) << 16
    var target = fb_metrics_glyph(f, gid, 0)
    if target[0] >= 0 {
        var n = target[1] + 4
        var dx = vec<int>.alloc(&ac.heap, 0, n)
        var dy = vec<int>.alloc(&ac.heap, 0, n)
        var none = font_sfnt_points_t{}
        // Phantom points belong to no contour: the deltas as tuples state them.
        if fv_glyph_deltas(f, target[0], coords, n, &none, dx, dy) {
            advance += fb_wrap32(dx[target[1] + 1] - dx[target[1]])
        }
        dx.deinit()
        dy.deinit()
    }
    if advance < 0 { advance = 0 }
    return fb_f48_f32(advance)
}

// A 32 bit wrapping result, as Fixed arithmetic leaves it.
fn fb_wrap32(int v):int {
    var w = v & 0xFFFFFFFF
    if w >= 0x80000000 { w -= 0x100000000 }
    return w
}

// ---------------------------------------------------------------------------
// Ink top (GlyphMetrics::extents(glyph).y_bearing)
// ---------------------------------------------------------------------------

// The top of the ink of `glyph` at `coords` in font units; 0 for a glyph that
// draws nothing or cannot be read.
pub fn font_bounds_top(font_sfnt_t f, u16 glyph, font_coords_t coords):f32 {
    if !f.ok { return 0.0 }
    var gid = glyph as int
    if f.glyf_off > 0 && f.loca_off > 0 {
        if gid >= f.num_glyphs { return 0.0 }
        if coords.count == 0 { return fb_stated_top(f, gid) }
        return fb_varied_top(f, gid, coords)
    }
    // CFF2 (blended at `coords`) before CFF, as font_cff.x picks them.
    if f.cff2_off > 0 || f.cff_off > 0 { return fb_commands_top(font_cff_commands_at(f, glyph, 0.0 as f32, coords)) }
    if f.hvgl_off > 0 { return fb_commands_top(font_hvgl_commands(f, glyph, coords)) }
    return 0.0
}

// stated_glyf_extents: the yMax of the glyph's header; 0 for an empty glyph or
// one with no contours.
fn fb_stated_top(font_sfnt_t f, int gid):f32 {
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || a == b { return 0.0 }
    if b < a || (f.glyf_len > 0 && b > f.glyf_len) || b - a < 10 { return 0.0 }
    var base = f.glyf_off + a
    if font_sfnt_i16(f.data, f.len, base) == 0 { return 0.0 }
    return font_sfnt_i16(f.data, f.len, base + 8) as f32
}

// cff_extents: the top of the control box of a CFF, CFF2 or hvgl outline
// drawn without a size (font_cff_commands_at with no ppem keeps those
// points exactly).
fn fb_commands_top(font_sfnt_outline_units_t got):f32 {
    var top = 0.0 as f32
    var seen = false
    if got.ok {
        var i = 0
        for i < got.commands.len() {
            var c = got.commands[i]
            var n = 0
            if c.kind == OUTLINE_CMD_MOVE || c.kind == OUTLINE_CMD_LINE { n = 1 }
            if c.kind == OUTLINE_CMD_QUAD { n = 2 }
            if c.kind == OUTLINE_CMD_CUBIC { n = 3 }
            if n > 0 {
                if !seen || c.y0 > top { top = c.y0 }
                seen = true
            }
            if n > 1 && c.y1 > top { top = c.y1 }
            if n > 2 && c.y2 > top { top = c.y2 }
            i += 1
        }
    }
    got.commands.deinit()
    if !seen { return 0.0 }
    return fb_f48_f32(fb_f48_from(top as f64))
}

// varied_control_box: the outline loaded at `coords`, the top of its points.
fn fb_varied_top(font_sfnt_t f, int gid, font_coords_t coords):f32 {
    var o = fb_outline_t{
        xs: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        ys: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
    }
    var varies = f.gvar_off > 0
    var ok = fb_load(f, coords, varies, gid, 0, &o)
    var top = 0.0 as f32
    var seen = false
    if ok {
        var i = 0
        for i < o.ys.len() {
            if !seen || o.ys[i] > top { top = o.ys[i] }
            seen = true
            i += 1
        }
    }
    o.xs.deinit()
    o.ys.deinit()
    if !seen { return 0.0 }
    return fb_f48_f32(fb_f48_from(top as f64))
}

// ---------------------------------------------------------------------------
// glyf at a location as ScaleF32 loads it (tables/glyf/outline/scale.rs,
// load.rs) without a size: points and deltas in f32 font units, nothing
// rounded. Only the points are kept; the phantom points place the outline
// horizontally, which no top depends on.
// ---------------------------------------------------------------------------

type fb_outline_t = struct {
    vec<f32> xs
    vec<f32> ys
}

// IUP over one contour [s, e] in f32 (gvar/deltas.rs interpolate_untouched).
fn fb_iup_contour(vec<f32> px, vec<f32> py, vec<f32> ox, vec<f32> oy, vec<u8> marked, int s, int e):void {
    var first = -1
    var last = -1
    var i = s
    for i <= e {
        if marked[i] != 0 {
            if first < 0 {
                first = i
            } else {
                fb_iup_range(px, ox, last + 1, i, last, i)
                fb_iup_range(py, oy, last + 1, i, last, i)
            }
            last = i
        }
        i += 1
    }
    if first < 0 { return }
    if last == first {
        // Contour::shift: every other point moves with the one reference.
        var dx = ox[first] - px[first]
        var dy = oy[first] - py[first]
        if dx == 0.0 && dy == 0.0 { return }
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
    fb_iup_range(px, ox, last + 1, e + 1, last, first)
    fb_iup_range(py, oy, last + 1, e + 1, last, first)
    fb_iup_range(px, ox, s, first, last, first)
    fb_iup_range(py, oy, s, first, last, first)
}

// Contour::interpolate for one axis: points [from, to) between the
// references `ref1` and `ref2`.
fn fb_iup_range(vec<f32> p, vec<f32> o, int from, int to, int ref1, int ref2):void {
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
    var scale = 0.0 as f32
    if in1 != in2 { scale = (out2 - out1) / (in2 - in1) }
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
            o[i] = out1 + fb_mul(c - in1, scale)
        }
        i += 1
    }
}

// Glyph deltas in f32 for `n` targets, accumulated as read-fonts accumulates
// them for ScaleF32: each tuple's 16.16 product taken to f32 and added; a
// sparse tuple of a simple glyph (`points` given, `n` its points plus four)
// completed by IUP and added as its moved points less the points; a sparse
// tuple of a composite (`points` empty) as each delta times the scalar in
// f32. Returns whether the glyph has variation data.
fn fb_glyph_deltas(font_sfnt_t f, int gid, font_coords_t coords, int n, ptr<font_sfnt_points_t> points, vec<f32> dx, vec<f32> dy):bool {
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
    var np = 0
    if points.ok { np = points.xs.len() }
    var simple = points.ok && np + 4 == n
    var room = 0
    if simple { room = n }
    var px = vec<f32>.alloc(&ac.heap, 0.0 as f32, room)
    var py = vec<f32>.alloc(&ac.heap, 0.0 as f32, room)
    var ox = vec<f32>.alloc(&ac.heap, 0.0 as f32, room)
    var oy = vec<f32>.alloc(&ac.heap, 0.0 as f32, room)
    var marked = vec<u8>.alloc(&ac.heap, 0 as u8, room)
    if simple {
        var k = 0
        for k < np {
            px[k] = points.xs[k]
            py[k] = points.ys[k]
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
            // accumulate_dense_deltas
            fv_packed_deltas(f, at, n * 2, &values)
            var k = 0
            for k < n {
                if k < values.len() { dx[k] = dx[k] + fb_fixed_f32(fv_scaled(values[k], scalar)) }
                if n + k < values.len() { dy[k] = dy[k] + fb_fixed_f32(fv_scaled(values[n + k], scalar)) }
                k += 1
            }
            continue
        }
        fv_packed_deltas(f, at, listed.len() * 2, &values)
        var m = listed.len()
        if !simple {
            // GlyphDelta::apply_scalar in f32.
            var s = fb_fixed_f32(scalar)
            var k = 0
            for k < m {
                var ix = listed[k]
                if ix < n {
                    if k < values.len() { dx[ix] = dx[ix] + fb_mul(values[k] as f32, s) }
                    if m + k < values.len() { dy[ix] = dy[ix] + fb_mul(values[m + k] as f32, s) }
                }
                k += 1
            }
            continue
        }
        // accumulate_sparse_deltas onto the points, then IUP.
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
                if k < values.len() { ox[ix] = ox[ix] + fb_fixed_f32(fv_scaled(values[k], scalar)) }
                marked[ix] = 1 as u8
                if m + k < values.len() { oy[ix] = oy[ix] + fb_fixed_f32(fv_scaled(values[m + k], scalar)) }
            }
            k += 1
        }
        var s = 0
        var c = 0
        for c < points.ends.len() {
            var e = points.ends[c]
            if e >= s {
                fb_iup_contour(px, py, ox, oy, marked, s, e)
                s = e + 1
            }
            c += 1
        }
        k = 0
        for k < n {
            dx[k] = dx[k] + (ox[k] - px[k])
            dy[k] = dy[k] + (oy[k] - py[k])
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

fn fb_load(font_sfnt_t f, font_coords_t coords, bool varies, int gid, int depth, ptr<fb_outline_t> out):bool {
    if depth > 64 || gid < 0 || gid >= f.num_glyphs { return false }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 { return false }
    if a == b { return true }
    if b < a || (f.glyf_len > 0 && b > f.glyf_len) || b - a < 10 { return false }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    if ncont >= 0 { return fb_load_simple(f, coords, varies, gid, base, limit, ncont, out) }
    return fb_load_composite(f, coords, varies, gid, base, limit, depth, out)
}

fn fb_load_simple(font_sfnt_t f, font_coords_t coords, bool varies, int gid, int base, int limit, int ncont, ptr<fb_outline_t> out):bool {
    var p = font_sfnt_simple_points(f, base, limit, ncont)
    if !p.ok {
        p.release()
        return false
    }
    var n = p.xs.len()
    var dx = vec<f32>.alloc(&ac.heap, 0.0 as f32, n + 4)
    var dy = vec<f32>.alloc(&ac.heap, 0.0 as f32, n + 4)
    if varies { fb_glyph_deltas(f, gid, coords, n + 4, &p, dx, dy) }
    var i = 0
    for i < n {
        out.xs.push(p.xs[i] + dx[i])
        out.ys.push(p.ys[i] + dy[i])
        i += 1
    }
    p.release()
    dx.deinit()
    dy.deinit()
    return true
}

fn fb_load_composite(font_sfnt_t f, font_coords_t coords, bool varies, int gid, int base, int limit, int depth, ptr<fb_outline_t> out):bool {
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
        if (flags & 0x20) == 0 { more = false }
    }
    if pos > limit { return false }
    var dx = vec<f32>.alloc(&ac.heap, 0.0 as f32, count + 4)
    var dy = vec<f32>.alloc(&ac.heap, 0.0 as f32, count + 4)
    var have = false
    if varies {
        var none = font_sfnt_points_t{}
        have = fb_glyph_deltas(f, gid, coords, count + 4, &none, dx, dy)
    }
    var point_base = out.xs.len()
    var ok = true
    pos = base + 10
    var i = 0
    for i < count && ok {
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
        var yx = 0.0 as f32
        var xy = 0.0 as f32
        var yy = 1.0 as f32
        var have_xform = true
        if (flags & 8) != 0 {
            xx = fv_f2dot14(f, pos)
            yy = xx
            pos += 2
        } else if (flags & 0x40) != 0 {
            xx = fv_f2dot14(f, pos)
            yy = fv_f2dot14(f, pos + 2)
            pos += 4
        } else if (flags & 0x80) != 0 {
            xx = fv_f2dot14(f, pos)
            yx = fv_f2dot14(f, pos + 2)
            xy = fv_f2dot14(f, pos + 4)
            yy = fv_f2dot14(f, pos + 6)
            pos += 8
        } else {
            have_xform = false
        }
        var start = out.xs.len()
        if !fb_load(f, coords, varies, child, depth + 1, out) {
            ok = false
            break
        }
        var end = out.xs.len()
        if have_xform {
            var k = start
            for k < end {
                var x = out.xs[k]
                var y = out.ys[k]
                out.xs[k] = fb_mul(x, xx) + fb_mul(y, xy)
                out.ys[k] = fb_mul(x, yx) + fb_mul(y, yy)
                k += 1
            }
        }
        var ox = 0.0 as f32
        var oy = 0.0 as f32
        if (flags & 2) != 0 {
            ox = arg1 as f32
            oy = arg2 as f32
            // SCALED_COMPONENT_OFFSET without UNSCALED_COMPONENT_OFFSET.
            if have_xform && (flags & 0x1800) == 0x800 {
                ox = fb_mul(ox, libc.hypotf(xx, xy))
                oy = fb_mul(oy, libc.hypotf(yx, yy))
            }
            if have {
                ox = ox + dx[i]
                oy = oy + dy[i]
            }
        } else {
            var bp = point_base + arg1
            var cp = start + arg2
            if bp >= out.xs.len() || cp >= out.xs.len() {
                ok = false
                break
            }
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
    return ok
}
