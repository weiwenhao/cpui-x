mod render

import allocator as ac

// skrifa 0.50's outline/unscaled.rs (clamp_coord, UnscaledOutlineBuf and its
// find_last_contour) and the glyf outline in font units it is filled from:
// read-fonts 0.47's draw_unscaled with the Unscaled scale (outline/scale.rs),
// which is Scale26Dot6 at no size without the round trip through 26.6.

// MAX_COORD: the largest coordinate magnitude the autohinter takes.
const AH_MAX_COORD = 16777216

pub fn ah_clamp_coord(int value):int {
    if value < -AH_MAX_COORD { return -AH_MAX_COORD }
    if value > AH_MAX_COORD { return AH_MAX_COORD }
    return value
}

// A glyf outline in font units: its points, their curve flags (on-curve and
// cubic bits only, as without_markers leaves them), the contour end points
// and the x of the first two phantom points.
pub type ah_glyf_t = struct {
    vec<int> xs
    vec<int> ys
    vec<u8> flags
    vec<int> ends
    int p0
    int p1
}

pub fn ah_glyf_new():ah_glyf_t {
    return ah_glyf_t{
        xs: vec<int>.alloc(&ac.heap, 0, 0),
        ys: vec<int>.alloc(&ac.heap, 0, 0),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        ends: vec<int>.alloc(&ac.heap, 0, 0),
    }
}

pub fn ah_glyf_t.release(*self) {
    self.xs.deinit()
    self.ys.deinit()
    self.flags.deinit()
    self.ends.deinit()
}

fn ah_glyf_t.clear(*self) {
    self.xs.deinit()
    self.ys.deinit()
    self.flags.deinit()
    self.ends.deinit()
    self.xs = vec<int>.alloc(&ac.heap, 0, 0)
    self.ys = vec<int>.alloc(&ac.heap, 0, 0)
    self.flags = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    self.ends = vec<int>.alloc(&ac.heap, 0, 0)
    self.p0 = 0
    self.p1 = 0
}

// The load pass at Unscaled: deltas round to whole units, components are
// transformed as raw 16.16, offsets stay in font units.
fn ah_glyf_load(font_sfnt_t f, font_coords_t coords, bool varies, int gid, int depth, ptr<ah_glyf_t> out):bool {
    if depth > 16 || gid < 0 || gid >= f.num_glyphs { return false }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || b < a || f.glyf_off + b > f.len { return false }
    var lsb = fv_lsb(f, gid)
    var advance = font_sfnt_advance(f, gid as u16)
    if a == b {
        // load_empty_phantom: whole-unit deltas on the horizontal pair.
        var u0 = -lsb
        var u1 = -lsb + advance
        if varies {
            var ex = vec<int>.alloc(&ac.heap, 0, 4)
            var ey = vec<int>.alloc(&ac.heap, 0, 4)
            var none = font_sfnt_points_t{}
            if fv_glyph_deltas(f, gid, coords, 4, &none, ex, ey) {
                u0 += fv_fixed_round(ex[0])
                u1 += fv_fixed_round(ex[1])
            }
            ex.deinit()
            ey.deinit()
        }
        out.p0 = cff_wrap(u0)
        out.p1 = cff_wrap(u1)
        return true
    }
    if b - a < 10 { return false }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    var x_min = font_sfnt_i16(f.data, f.len, base + 2)
    if ncont >= 0 { return ah_glyf_load_simple(f, coords, varies, gid, base, limit, ncont, x_min - lsb, advance, out) }
    if ncont != -1 { return false }
    return ah_glyf_load_composite(f, coords, varies, gid, base, limit, depth, x_min - lsb, advance, out)
}

fn ah_glyf_load_simple(font_sfnt_t f, font_coords_t coords, bool varies, int gid, int base, int limit, int ncont, int phantom_units, int advance, ptr<ah_glyf_t> out):bool {
    var p = font_sfnt_simple_points(f, base, limit, ncont)
    if !p.ok {
        p.release()
        return false
    }
    var n = p.xs.len()
    var dx = vec<int>.alloc(&ac.heap, 0, n + 4)
    var dy = vec<int>.alloc(&ac.heap, 0, n + 4)
    // A varying font takes the delta path even for a glyph with no variation
    // data of its own, on zero deltas.
    var have = false
    if varies {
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
            // fold_deltas_into_font_units.
            ux = cff_wrap(ux + fv_fixed_round(dx[i]))
            uy = cff_wrap(uy + fv_fixed_round(dy[i]))
        }
        out.xs.push(ux)
        out.ys.push(uy)
        out.flags.push(((p.flags[i] as int) & 0x81) as u8)
        i += 1
    }
    var p0 = phantom_units
    var p1 = phantom_units + advance
    if have {
        p0 = p0 + fv_fixed_round(dx[n])
        p1 = p1 + fv_fixed_round(dx[n + 1])
    }
    out.p0 = cff_wrap(p0)
    out.p1 = cff_wrap(p1)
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

fn ah_glyf_load_composite(font_sfnt_t f, font_coords_t coords, bool varies, int gid, int base, int limit, int depth, int phantom_units, int advance, ptr<ah_glyf_t> out):bool {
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
    var u0 = phantom_units
    var u1 = phantom_units + advance
    if varies {
        var none = font_sfnt_points_t{}
        have = fv_glyph_deltas(f, gid, coords, count + 4, &none, dx, dy)
        // add_phantom_delta: whole units.
        if have {
            u0 += fv_fixed_round(dx[count])
            u1 += fv_fixed_round(dx[count + 1])
        }
    }
    out.p0 = cff_wrap(u0)
    out.p1 = cff_wrap(u1)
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
        var saved0 = out.p0
        var saved1 = out.p1
        var start = out.xs.len()
        if !ah_glyf_load(f, coords, varies, child, depth + 1, out) {
            dx.deinit()
            dy.deinit()
            return false
        }
        var end = out.xs.len()
        if (flags & 0x200) == 0 {
            out.p0 = saved0
            out.p1 = saved1
        }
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
            ox = cff_wrap(x2)
            oy = cff_wrap(y2)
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

// OutlineGlyph::draw_unscaled for a glyf glyph: the outline in font units,
// placed by its first phantom point. Returns the adjusted advance width.
pub fn ah_glyf_draw_unscaled(font_sfnt_t f, font_coords_t coords, int gid, ptr<ah_glyf_t> out):(bool, int) {
    out.clear()
    if !f.ok || f.glyf_off <= 0 || f.loca_off <= 0 { return (false, 0) }
    var varies = f.gvar_off > 0 && coords.count > 0
    if !ah_glyf_load(f, coords, varies, gid, 0, out) { return (false, 0) }
    // Pass::finish: positioned relative to the left side bearing.
    if out.p0 != 0 {
        var i = 0
        for i < out.xs.len() {
            out.xs[i] = cff_wrap(out.xs[i] - out.p0)
            i += 1
        }
    }
    // The contour end points must cover the points in order.
    var start = 0
    var c = 0
    for c < out.ends.len() {
        var end = out.ends[c]
        if end < start || end >= out.xs.len() { return (false, 0) }
        start = end + 1
        c += 1
    }
    return (true, cff_wrap(out.p1 - out.p0))
}

// ---------------------------------------------------------------------------
// UnscaledOutlineBuf: points in font units with a contour start flag.
// ---------------------------------------------------------------------------

pub type ah_unscaled_buf_t = struct {
    vec<int> xs
    vec<int> ys
    vec<u8> flags
    vec<bool> starts
}

pub fn ah_unscaled_buf_new():ah_unscaled_buf_t {
    return ah_unscaled_buf_t{
        xs: vec<int>.alloc(&ac.heap, 0, 0),
        ys: vec<int>.alloc(&ac.heap, 0, 0),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        starts: vec<bool>.alloc(&ac.heap, false, 0),
    }
}

pub fn ah_unscaled_buf_t.release(*self) {
    self.xs.deinit()
    self.ys.deinit()
    self.flags.deinit()
    self.starts.deinit()
}

pub fn ah_unscaled_buf_t.clear(*self) {
    self.release()
    var fresh = ah_unscaled_buf_new()
    self.xs = fresh.xs
    self.ys = fresh.ys
    self.flags = fresh.flags
    self.starts = fresh.starts
}

pub fn ah_unscaled_buf_t.len(*self):int { return self.xs.len() }

// The UnscaledOutlineSink calls of a drawn glyf outline.
fn ah_unscaled_buf_t.fill_from(*self, ah_glyf_t g) {
    var start = 0
    var c = 0
    for c < g.ends.len() {
        var end = g.ends[c]
        var i = start
        for i <= end {
            self.xs.push(ah_clamp_coord(g.xs[i]))
            self.ys.push(ah_clamp_coord(g.ys[i]))
            self.flags.push(g.flags[i])
            self.starts.push(i == start)
            i += 1
        }
        start = end + 1
        c += 1
    }
}

// The closure state of the blue scan's find_last_contour: the best y so far
// and the ascender and descender it widens.
pub type ah_blue_scan_t = struct {
    bool has_best
    int best_y
    int ascender
    int descender
    int y_offset
}

// The closures compute_default_blues passes to find_last_contour: a point is
// the best so far when it is higher (top-like zones) or lower than the best.
fn ah_blue_scan_t.visit(*self, int y, bool top_like):bool {
    if top_like {
        if !self.has_best || y > self.best_y {
            self.has_best = true
            self.best_y = y
            if y + self.y_offset > self.ascender { self.ascender = y + self.y_offset }
            return true
        }
        if y + self.y_offset < self.descender { self.descender = y + self.y_offset }
        return false
    }
    if !self.has_best || y < self.best_y {
        self.has_best = true
        self.best_y = y
        if y + self.y_offset < self.descender { self.descender = y + self.y_offset }
        return true
    }
    if y + self.y_offset > self.ascender { self.ascender = y + self.y_offset }
    return false
}

// UnscaledOutlineRef::find_last_contour: the range [start, end) of the last
// contour holding a point the scan took, and that point's index within it.
pub fn ah_unscaled_buf_t.find_last_contour(*self, bool top_like, ptr<ah_blue_scan_t> scan):(bool, int, int, int) {
    var n = self.xs.len()
    if n == 0 { return (false, 0, 0, 0) }
    var best_start = 0
    var best_end = 0
    var best_point = 0
    var cur_start = 0
    var cur_end = 0
    var found = false
    var ix = 0
    for ix < n {
        var skip = false
        if self.starts[ix] {
            if found {
                best_start = cur_start
                best_end = cur_end
            }
            cur_start = ix
            cur_end = ix
            found = false
            if ix + 1 >= n || self.starts[ix + 1] { skip = true }
        }
        if !skip {
            cur_end += 1
            if scan.visit(self.ys[ix], top_like) {
                best_point = ix - cur_start
                found = true
            }
        }
        ix += 1
    }
    if found {
        best_start = cur_start
        best_end = cur_end
    }
    if best_end > best_start { return (true, best_start, best_end, best_point) }
    return (false, 0, 0, 0)
}
