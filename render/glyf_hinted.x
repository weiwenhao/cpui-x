mod render

import allocator as ac

// Hinted TrueType outlines: read-fonts 0.47's glyf outline load pass with its Hinter hook
// (outline/load.rs, Scale26Dot6 in outline/scale.rs), and skrifa 0.50's TrueTypeHinter
// (scaler/truetype.rs), which configures the interpreter for a size and hints each glyph.

// The interpreter for one font at one size.
pub type tth_hinter_t = struct {
    tth_instance_t instance
    tth_tables_t tables
    bool has_scale
    // Scale26Dot6: font units to 26.6, in 16.16.
    int scale
    // The size hinted at, rounded for a font that asks for whole pixel sizes.
    f32 ppem
    bool pedantic
    tth_scratch_t scratch
}

pub fn tth_hinter_t.release(*self) {
    self.instance.release()
    self.scratch.release()
}

// F26Dot6::from_f64(ppem).round().to_f32().
fn tth_round_ppem(f32 ppem):f32 {
    var x = (ppem as f64) * 64.0
    var frac = -0.5
    if x >= 0.0 { frac = 0.5 }
    var bits = (x + frac) as int
    return (tth_round(bits) as f32) / (64.0 as f32)
}

// Scale26Dot6::new(Some(ppem), units_per_em).
pub fn tth_scale_of(f32 ppem, int units_per_em):int {
    if units_per_em <= 0 { return 65536 }
    return cff_div((ppem * (64.0 as f32)) as int, units_per_em)
}

// TrueTypeHinter::reconfigure: runs the font and control value programs for `f` at `coords`
// and `ppem`. Returns false when they fail (State::Failed).
pub fn tth_hinter_t.reconfigure(*self, font_sfnt_t f, font_coords_t coords, f32 ppem_in, tth_target_t target, bool classic_cleartype, bool pedantic):bool {
    self.has_scale = false
    self.tables = tth_tables_of(f)
    var units_per_em = f.units_per_em
    // Bit 3 of head.flags asks for whole pixel sizes.
    var head_flags = 0
    if f.head_off > 0 { head_flags = font_sfnt_u16(f.data, f.len, f.head_off + 16) }
    var ppem = ppem_in
    if head_flags >= 0 && (head_flags & 8) != 0 { ppem = tth_round_ppem(ppem_in) }
    var scale = tth_scale_of(ppem, units_per_em)
    var rounded_ppem = (cff_mul(scale, units_per_em) + 32) >> 6
    var policy_ppem = rounded_ppem
    if policy_ppem < 0 { policy_ppem = 0 }
    if policy_ppem > 0xFFFF { policy_ppem = 0xFFFF }
    var policy = tth_raster_policy(f, policy_ppem)
    var cleartype = tth_cleartype_new(!classic_cleartype, tth_is_hint_reliant(f), policy)
    if !self.instance.reconfigure(f, self.tables, scale, rounded_ppem, target, coords, cleartype) { return false }
    self.has_scale = true
    self.scale = scale
    self.ppem = ppem
    self.pedantic = pedantic
    self.scratch.release()
    self.scratch = tth_scratch_for(&self.instance)
    return true
}

pub fn tth_hinter_t.is_enabled(*self):bool { return self.has_scale && self.instance.is_enabled() }

// program_unhinted_ppem: the interpreter's size when the control value program turned hinting
// off; 0 otherwise.
pub fn tth_hinter_t.program_unhinted_ppem(*self):f32 {
    if self.has_scale && self.instance.is_disabled_by_program() { return self.ppem }
    return 0.0 as f32
}

// ---------------------------------------------------------------------------
// The load pass (outline/load.rs) at Scale26Dot6, with the hinter attached.
// ---------------------------------------------------------------------------

type tth_loader_t = struct {
    font_sfnt_t f
    font_coords_t coords
    fv26_scale_t s
    bool varies
    vec<tth_point_t> points
    vec<u8> flags
    vec<int> contours
    vec<tth_point_t> unscaled
    int point_count
    int contour_count
    // The four phantom points: x, y of each.
    [int; 8] phantom
    ptr<tth_hinter_t> hinter
    bool is_hinted
    int line_ascent
    int line_descent
    int vmtx_at
    int vmetrics
    int vmtx_len
}

fn tth_point_vec_room(ptr<vec<tth_point_t>> v, int n) {
    for (*v).len() < n {
        (*v).push(tth_point_t{})
    }
}

fn tth_loader_t.room(*self, int points, int contours, int unscaled) {
    tth_point_vec_room(&self.points, points)
    for self.flags.len() < points {
        self.flags.push(0 as u8)
    }
    for self.contours.len() < contours {
        self.contours.push(0)
    }
    tth_point_vec_room(&self.unscaled, unscaled)
}

// OutlineContext::v_metrics: vmtx's top side bearing and advance, when the font has them.
fn tth_loader_t.v_metrics(*self, int gid):(bool, int, int) {
    if self.vmtx_at <= 0 || self.vmetrics <= 0 { return (false, 0, 0) }
    var f = self.f
    var n = self.vmetrics
    var advance = 0
    var tsb = 0
    if gid < n {
        advance = fv_u16(f, self.vmtx_at + 4 * gid)
        tsb = fv_i16(f, self.vmtx_at + 4 * gid + 2)
    } else {
        advance = fv_u16(f, self.vmtx_at + 4 * (n - 1))
        var at = self.vmtx_at + 4 * n + 2 * (gid - n)
        if at + 2 <= self.vmtx_at + self.vmtx_len { tsb = fv_i16(f, at) }
    }
    if advance < 0 { advance = 0 }
    return (true, tsb, advance)
}

// setup_phantom_points: the metrics of the glyph as four points, in font units until scaled.
fn tth_loader_t.setup_phantom(*self, int gid, bool has_glyph, int x_min, int y_max) {
    var lsb = fv_lsb(self.f, gid)
    var advance = font_sfnt_advance(self.f, gid as u16)
    var v = self.v_metrics(gid)
    var tsb = v[1]
    var vadvance = v[2]
    if !v[0] {
        tsb = self.line_ascent - y_max
        vadvance = self.line_ascent - self.line_descent
    }
    self.phantom[0] = cff_wrap(x_min - lsb)
    self.phantom[1] = 0
    self.phantom[2] = cff_wrap(x_min - lsb + advance)
    self.phantom[3] = 0
    self.phantom[4] = 0
    self.phantom[5] = cff_wrap(y_max + tsb)
    self.phantom[6] = 0
    self.phantom[7] = cff_wrap(y_max + tsb - vadvance)
}

fn tth_loader_t.load(*self, int gid, int depth):bool {
    if depth > 64 || gid < 0 || gid >= self.f.num_glyphs { return false }
    var f = self.f
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || b < a || f.glyf_off + b > f.len { return false }
    if a == b {
        self.setup_phantom(gid, false, 0, 0)
        return self.load_empty(gid)
    }
    if b - a < 10 { return false }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    var x_min = font_sfnt_i16(f.data, f.len, base + 2)
    var y_max = font_sfnt_i16(f.data, f.len, base + 8)
    self.setup_phantom(gid, true, x_min, y_max)
    if ncont >= 0 { return self.load_simple(gid, base, limit, ncont) }
    return self.load_composite(gid, base, limit, depth)
}

// Scale26Dot6::load_empty_phantom: whole-unit deltas on the horizontal pair, then scaled.
fn tth_loader_t.load_empty(*self, int gid):bool {
    if self.varies {
        var ex = vec<int>.alloc(&ac.heap, 0, 4)
        var ey = vec<int>.alloc(&ac.heap, 0, 4)
        var none = font_sfnt_points_t{}
        if fv_glyph_deltas(self.f, gid, self.coords, 4, &none, ex, ey) {
            self.phantom[0] = cff_wrap(self.phantom[0] + fv_fixed_round(ex[0]))
            self.phantom[1] = cff_wrap(self.phantom[1] + fv_fixed_round(ey[0]))
            self.phantom[2] = cff_wrap(self.phantom[2] + fv_fixed_round(ex[1]))
            self.phantom[3] = cff_wrap(self.phantom[3] + fv_fixed_round(ey[1]))
        }
        ex.deinit()
        ey.deinit()
    }
    var i = 0
    for i < 8 {
        self.phantom[i] = fv26_mul(self.s, self.phantom[i])
        i += 1
    }
    return true
}

fn tth_loader_t.load_simple(*self, int gid, int base, int limit, int ncont):bool {
    var f = self.f
    var p = font_sfnt_simple_points(f, base, limit, ncont)
    if !p.ok {
        p.release()
        return false
    }
    var n = p.xs.len()
    var points_start = self.point_count
    var contours_start = self.contour_count
    self.room(points_start + n + 4, contours_start + p.ends.len(), n + 4)
    // Contour end points, relative to this glyph until its points are loaded.
    var c = 0
    for c < p.ends.len() {
        self.contours[contours_start + c] = p.ends[c]
        c += 1
    }
    // read_points_and_phantom: font units, then the phantom points still in font units.
    var i = 0
    for i < n {
        self.unscaled[i] = tth_point_t{x: p.xs[i] as int, y: p.ys[i] as int}
        self.flags[points_start + i] = ((p.flags[i] as int) & 0x81) as u8
        i += 1
    }
    i = 0
    for i < 4 {
        self.unscaled[n + i] = tth_point_t{x: self.phantom[2 * i], y: self.phantom[2 * i + 1]}
        self.flags[points_start + n + i] = 0 as u8
        i += 1
    }
    var have = false
    var dx = vec<int>.alloc(&ac.heap, 0, n + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, n + 4)
    if self.varies {
        var span = fv_gvar_glyph(f, gid)
        if span[0] < 0 {
            have = true
        } else {
            have = fv_glyph_deltas(f, gid, self.coords, n + 4, &p, dx, dy)
        }
    }
    i = 0
    for i < n + 4 {
        var u = self.unscaled[i]
        if have {
            self.points[points_start + i] = tth_point_t{x: fv26_mul_delta(self.s, u.x, fv26_from_fixed(dx[i])), y: fv26_mul_delta(self.s, u.y, fv26_from_fixed(dy[i]))}
        } else {
            self.points[points_start + i] = tth_point_t{x: fv26_mul(self.s, u.x), y: fv26_mul(self.s, u.y)}
        }
        i += 1
    }
    if have {
        if self.s.has_hvar {
            i = n
            for i < n + 4 {
                var u = self.unscaled[i]
                self.points[points_start + i] = tth_point_t{x: fv26_mul_delta(self.s, u.x, fv_fixed_round(dx[i]) << 6), y: fv26_mul_delta(self.s, u.y, fv_fixed_round(dy[i]) << 6)}
                i += 1
            }
        }
        if self.is_hinted {
            // Hinting reads the font unit points, so they take the deltas too.
            i = 0
            for i < n + 4 {
                self.unscaled[i] = tth_point_t{x: cff_wrap(self.unscaled[i].x + fv_fixed_round(dx[i])), y: cff_wrap(self.unscaled[i].y + fv_fixed_round(dy[i]))}
                i += 1
            }
        }
    }
    i = 0
    for i < 4 {
        self.phantom[2 * i] = self.points[points_start + n + i].x
        self.phantom[2 * i + 1] = self.points[points_start + n + i].y
        i += 1
    }
    dx.deinit()
    dy.deinit()
    self.point_count += n
    self.contour_count += p.ends.len()
    var ok = true
    if self.is_hinted {
        // The glyph's instructions follow its contour end points.
        var ilen = font_sfnt_u16(f.data, f.len, base + 10 + 2 * ncont)
        var code = (f.data as int + base + 12 + 2 * ncont) as anyptr
        if ilen < 0 || base + 12 + 2 * ncont + ilen > limit { ilen = 0 }
        ok = self.hint_glyph(code, ilen, points_start, contours_start, self.contour_count, n, gid, false)
    }
    if points_start != 0 {
        c = contours_start
        for c < self.contour_count {
            self.contours[c] = self.contours[c] + points_start
            c += 1
        }
    }
    p.release()
    return ok
}

// Pass::hint_glyph: runs the hinter over the points just loaded, from `points_start` to the
// phantom points after them, which begin at `phantom_offset` within.
fn tth_loader_t.hint_glyph(*self, anyptr code, int code_len, int points_start, int contours_from, int contours_to, int phantom_offset, int gid, bool is_composite):bool {
    if !self.is_hinted || self.hinter == null { return true }
    var hinter = self.hinter
    var len = self.point_count + 4 - points_start
    if code_len == 0 {
        // Even without instructions FreeType rounds the phantom points when hinting outside
        // backward compatibility mode, never for a composite.
        if !is_composite && !hinter.instance.backward_compatibility() {
            var i = 0
            for i < 4 {
                var q = self.points[points_start + phantom_offset + i]
                self.phantom[2 * i] = tth_round(q.x)
                self.phantom[2 * i + 1] = tth_round(q.y)
                i += 1
            }
        }
        return true
    }
    self.room(points_start + len, self.contour_count, len)
    if is_composite {
        // A composite has no font unit points of its own: the hinter gets the loaded ones, its
        // phantom points appended and the components' touched markers cleared.
        var i = 0
        for i < 4 {
            self.points[points_start + phantom_offset + i] = tth_point_t{x: self.phantom[2 * i], y: self.phantom[2 * i + 1]}
            self.flags[points_start + phantom_offset + i] = 0 as u8
            i += 1
        }
        i = 0
        for i < len {
            self.unscaled[i] = self.points[points_start + i]
            self.flags[points_start + i] = ((self.flags[points_start + i] as int) & ~TTH_TOUCHED) as u8
            i += 1
        }
    }
    // Hinting rounds the phantom points.
    var k = phantom_offset
    for k < len {
        var q = self.points[points_start + k]
        self.points[points_start + k] = tth_point_t{x: tth_round(q.x), y: tth_round(q.y)}
        k += 1
    }
    // The zone: this glyph's points, contour ends relative to it.
    var zone = tth_zone_t{
        unscaled: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, len),
        original: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, len),
        points: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, len),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, len),
        contours: vec<int>.alloc(&ac.heap, 0, contours_to - contours_from),
    }
    var rebase = 0
    if is_composite { rebase = points_start }
    k = 0
    for k < len {
        zone.unscaled[k] = self.unscaled[k]
        zone.points[k] = self.points[points_start + k]
        zone.original[k] = zone.points[k]
        zone.flags[k] = self.flags[points_start + k]
        k += 1
    }
    // The originals keep the phantom points unrounded.
    k = 0
    for k < 4 {
        zone.original[len - 4 + k] = tth_point_t{x: self.phantom[2 * k], y: self.phantom[2 * k + 1]}
        k += 1
    }
    k = contours_from
    for k < contours_to {
        zone.contours[k - contours_from] = self.contours[k] - rebase
        k += 1
    }
    var ok = hinter.instance.hint(hinter.tables, &hinter.scratch, zone, code, code_len, is_composite, self.coords, hinter.pedantic, &self.phantom)
    k = 0
    for k < len {
        self.points[points_start + k] = zone.points[k]
        self.flags[points_start + k] = zone.flags[k]
        k += 1
    }
    zone.unscaled.deinit()
    zone.original.deinit()
    zone.points.deinit()
    zone.flags.deinit()
    zone.contours.deinit()
    return ok
}

fn tth_loader_t.load_composite(*self, int gid, int base, int limit, int depth):bool {
    var f = self.f
    var point_base = self.point_count
    var contour_base = self.contour_count
    // Count the components, finding the instructions after the last.
    var count = 0
    var pos = base + 10
    var more = true
    var has_instructions = false
    for more {
        if pos + 4 > limit { return false }
        var flags = fv_u16(f, pos)
        pos += 4
        if (flags & 1) != 0 { pos += 4 } else { pos += 2 }
        if (flags & 8) != 0 { pos += 2 } else if (flags & 0x40) != 0 { pos += 4 } else if (flags & 0x80) != 0 { pos += 8 }
        if (flags & 0x100) != 0 { has_instructions = true }
        count += 1
        if (flags & 0x20) == 0 { more = false }
    }
    var code = null as anyptr
    var code_len = 0
    if has_instructions && pos + 2 <= limit {
        var ilen = fv_u16(f, pos)
        if ilen >= 0 && pos + 2 + ilen <= limit {
            code = (f.data as int + pos + 2) as anyptr
            code_len = ilen
        }
    }
    var dx = vec<int>.alloc(&ac.heap, 0, count + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, count + 4)
    var have = false
    if self.varies {
        var none = font_sfnt_points_t{}
        have = fv_glyph_deltas(f, gid, self.coords, count + 4, &none, dx, dy)
        if have {
            // add_phantom_delta: FreeType rounds off a composite's fractional deltas.
            var i = 0
            for i < 4 {
                self.phantom[2 * i] = cff_wrap(self.phantom[2 * i] + fv_fixed_round(dx[count + i]))
                self.phantom[2 * i + 1] = cff_wrap(self.phantom[2 * i + 1] + fv_fixed_round(dy[count + i]))
                i += 1
            }
        }
    }
    var i = 0
    for i < 8 {
        self.phantom[i] = fv26_mul(self.s, self.phantom[i])
        i += 1
    }
    pos = base + 10
    var ci = 0
    for ci < count {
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
        // Loading a component overwrites the phantom points: kept unless it gives its metrics.
        var saved = self.phantom
        var start = self.point_count
        if !self.load(child, depth + 1) {
            dx.deinit()
            dy.deinit()
            return false
        }
        var end = self.point_count
        if (flags & 0x200) == 0 { self.phantom = saved }
        if have_xform {
            var k = start
            for k < end {
                var q = self.points[k]
                self.points[k] = tth_point_t{x: cff_wrap(cff_mul(q.x, xx) + cff_mul(q.y, xy)), y: cff_wrap(cff_mul(q.x, yx) + cff_mul(q.y, yy))}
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
                x2 += fv_fixed_round(dx[ci])
                y2 += fv_fixed_round(dy[ci])
            }
            ox = fv26_mul(self.s, x2)
            oy = fv26_mul(self.s, y2)
            // Only a hinted outline lands on the grid; the hinter says whether x does.
            if self.is_hinted && (flags & 4) != 0 {
                if self.hinter != null && self.hinter.instance.round_composite_x_offset() { ox = tth_round(ox) }
                oy = tth_round(oy)
            }
        } else {
            var bp = point_base + arg1
            var cp = start + arg2
            if bp >= self.points.len() || cp >= self.points.len() || bp < 0 || cp < 0 {
                dx.deinit()
                dy.deinit()
                return false
            }
            ox = cff_wrap(self.points[bp].x - self.points[cp].x)
            oy = cff_wrap(self.points[bp].y - self.points[cp].y)
        }
        if ox != 0 || oy != 0 {
            var k2 = start
            for k2 < end {
                var q = self.points[k2]
                self.points[k2] = tth_point_t{x: cff_wrap(q.x + ox), y: cff_wrap(q.y + oy)}
                k2 += 1
            }
        }
        ci += 1
    }
    dx.deinit()
    dy.deinit()
    if self.is_hinted {
        return self.hint_glyph(code, code_len, point_base, contour_base, self.contour_count, self.point_count - point_base, gid, true)
    }
    return true
}

// Loads `glyph` at the hinter's scale and hints it; the outline in pixels, y down, moved by its
// first phantom point (Pass::finish) and drawn as to_path does with ScanBackward.
pub fn tth_hinter_t.outline_px(*self, font_sfnt_t f, u16 glyph, font_coords_t coords):outline_glyph_option_t {
    if !self.has_scale || !f.ok || f.glyf_off <= 0 || f.loca_off <= 0 { return outline_glyph_option_t{} }
    var l = tth_loader_t{
        f: f,
        coords: coords,
        s: fv26_scale_t{scale: self.scale, varies: f.gvar_off > 0 && coords.count > 0, has_hvar: f.hvar_off > 0},
        points: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, 0),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        contours: vec<int>.alloc(&ac.heap, 0, 0),
        unscaled: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, 0),
        hinter: self,
        is_hinted: true,
    }
    l.varies = l.s.varies
    var metrics = font_face_metrics_read(f)
    l.line_ascent = metrics.ascender as int
    l.line_descent = metrics.descender as int
    var vhea = font_sfnt_table_at(f, 'vhea')
    var vmtx = font_sfnt_table_at(f, 'vmtx')
    if vhea[1] >= 36 && vmtx[1] > 0 {
        l.vmtx_at = vmtx[0]
        l.vmtx_len = vmtx[1]
        l.vmetrics = fv_u16(f, vhea[0] + 34)
    }
    var ok = l.load(glyph as int, 0)
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    if ok {
        var o = fv26_outline_t{
            xs: vec<int>.alloc(&ac.heap, 0, l.point_count),
            ys: vec<int>.alloc(&ac.heap, 0, l.point_count),
            flags: vec<u8>.alloc(&ac.heap, 0 as u8, l.point_count),
            ends: vec<int>.alloc(&ac.heap, 0, 0),
        }
        var x_shift = l.phantom[0]
        var i = 0
        for i < l.point_count {
            o.xs[i] = cff_wrap(l.points[i].x - x_shift)
            o.ys[i] = l.points[i].y
            o.flags[i] = l.flags[i]
            i += 1
        }
        var first = 0
        var c = 0
        for c < l.contour_count && ok {
            var end = l.contours[c]
            if end < first || end >= l.point_count {
                ok = false
            } else {
                ok = fv26_contour(o, first, end, &cmds)
            }
            first = end + 1
            c += 1
        }
        o.xs.deinit()
        o.ys.deinit()
        o.flags.deinit()
        o.ends.deinit()
    }
    l.points.deinit()
    l.flags.deinit()
    l.contours.deinit()
    l.unscaled.deinit()
    if !ok {
        cmds.deinit()
        return outline_glyph_option_t{}
    }
    var advance = 0.0 as f32
    if f.units_per_em > 0 { advance = font_var_advance(f, glyph, coords) / (f.units_per_em as f32) }
    return outline_glyph_option_t{ok: true, value: outline_glyph_t{outline: cmds, advance: advance, pixels: true}}
}
