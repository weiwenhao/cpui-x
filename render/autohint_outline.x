mod render

import allocator as ac

// skrifa 0.50's outline/autohint/outline.rs: the outline the automatic
// hinter analyzes, with the direction of each point and the weak points
// marked, then scales and hints.

// Direction (repr i8).
pub const AH_DIR_NONE = 4
pub const AH_DIR_RIGHT = 1
pub const AH_DIR_LEFT = -1
pub const AH_DIR_UP = 2
pub const AH_DIR_DOWN = -2

// PointMarker bits used by the automatic hinter.
pub const AH_WEAK_INTERPOLATION = 2
pub const AH_NEAR = 8
pub const AH_TOUCHED_X = 16
pub const AH_TOUCHED_Y = 32

// Orientation: none, Clockwise, CounterClockwise.
pub const AH_ORIENT_NONE = 0
pub const AH_ORIENT_CW = 1
pub const AH_ORIENT_CCW = 2

// MAX_OUTLINE_POINTS (read-fonts limits).
const AH_MAX_OUTLINE_POINTS = 65535

pub fn ah_direction_new(int dx, int dy):int {
    var dir = AH_DIR_NONE
    var long_arm = 0
    var short_arm = 0
    if dy >= dx {
        if dy >= -dx {
            dir = AH_DIR_UP
            long_arm = dy
            short_arm = dx
        } else {
            dir = AH_DIR_LEFT
            long_arm = -dx
            short_arm = dy
        }
    } else if dy >= -dx {
        dir = AH_DIR_RIGHT
        long_arm = dx
        short_arm = dy
    } else {
        dir = AH_DIR_DOWN
        long_arm = -dy
        short_arm = dx
    }
    if short_arm < 0 { short_arm = -short_arm }
    if long_arm <= 14 * short_arm { return AH_DIR_NONE }
    return dir
}

pub fn ah_dir_is_opposite(int a, int b):bool { return a + b == 0 }

pub fn ah_dir_is_same_axis(int a, int b):bool {
    var x = a
    if x < 0 { x = -x }
    var y = b
    if y < 0 { y = -y }
    return x == y
}

pub fn ah_dir_normalize(int d):int {
    if d == AH_DIR_LEFT { return AH_DIR_RIGHT }
    if d == AH_DIR_DOWN { return AH_DIR_UP }
    return d
}

pub type ah_point_t = struct {
    int flags
    int fx
    int fy
    int ox
    int oy
    int x
    int y
    int in_dir
    int out_dir
    int u
    int v
    int next_ix
    int prev_ix
}

pub type ah_outline_t = struct {
    int units_per_em
    int orientation
    vec<ah_point_t> points
    // Contour: first and last point index.
    vec<int> contour_first
    vec<int> contour_last
    int advance
}

pub fn ah_outline_new():ah_outline_t {
    return ah_outline_t{
        points: vec<ah_point_t>.alloc(&ac.heap, ah_point_t{}, 0),
        contour_first: vec<int>.alloc(&ac.heap, 0, 0),
        contour_last: vec<int>.alloc(&ac.heap, 0, 0),
    }
}

pub fn ah_outline_t.release(*self) {
    self.points.deinit()
    self.contour_first.deinit()
    self.contour_last.deinit()
}

// Outline::clear: emptied, keeping the memory for the next glyph.
pub fn ah_outline_t.clear(*self) {
    frame_vec_truncate_ot(&self.points, 0)
    frame_vec_truncate_ot(&self.contour_first, 0)
    frame_vec_truncate_ot(&self.contour_last, 0)
    self.units_per_em = 0
    self.advance = 0
    self.orientation = AH_ORIENT_NONE
}

// Contour::next and Contour::prev.
fn ah_contour_next(int first, int last, int index):int {
    if index >= last { return first }
    return index + 1
}

fn ah_contour_prev(int first, int last, int index):int {
    if index <= first { return last }
    return index - 1
}

// The UnscaledOutlineSink calls of a drawn glyf outline (start_contour,
// point, end_contour).
fn ah_outline_t.fill_points(*self, ah_glyf_t g) {
    var start = 0
    var c = 0
    for c < g.ends.len() {
        var end = g.ends[c]
        if end >= start {
            self.contour_first.push(self.points.len())
            self.contour_last.push(self.points.len() + end - start)
            var i = start
            for i <= end {
                self.points.push(ah_point_t{flags: g.flags[i] as int, in_dir: AH_DIR_NONE, out_dir: AH_DIR_NONE, fx: ah_clamp_coord(g.xs[i]), fy: ah_clamp_coord(g.ys[i])})
                i += 1
            }
        }
        start = end + 1
        c += 1
    }
}

// Outline::fill_with after the draw: analyze_and_validate. False for too
// many points (DrawError::TooManyPoints).
pub fn ah_outline_t.analyze_and_validate(*self):bool {
    if self.points.len() > AH_MAX_OUTLINE_POINTS || self.contour_first.len() > AH_MAX_OUTLINE_POINTS { return false }
    var near_limit = 20 * self.units_per_em / 2048
    self.link_points()
    self.mark_near_points(near_limit)
    self.compute_directions(near_limit)
    self.simplify_topology()
    self.check_remaining_weak_points()
    self.compute_orientation()
    return true
}

// Outline::scale.
pub fn ah_outline_t.scale(*self, ah_scale_t scale) {
    var pts = self.points
    var i = 0
    for i < pts.len() {
        var p = &pts[i]
        var x = cff_wrap(ah_fixed_mul(p.fx, scale.x_scale) + scale.x_delta)
        var y = cff_wrap(ah_fixed_mul(p.fy, scale.y_scale) + scale.y_delta)
        p.ox = x
        p.x = x
        p.oy = y
        p.y = y
        i += 1
    }
}

fn ah_outline_t.link_points(*self) {
    var pts = self.points
    var c = 0
    for c < self.contour_first.len() {
        var first = self.contour_first[c]
        var last = self.contour_last[c]
        var prev_ix = last
        var ix = first
        for ix <= last {
            var p = &pts[ix]
            p.prev_ix = prev_ix
            prev_ix = ix
            p.next_ix = (ix + 1) & 0xFFFF
            ix += 1
        }
        pts[last].next_ix = first
        c += 1
    }
}

fn ah_outline_t.mark_near_points(*self, int near_limit) {
    var pts = self.points
    var c = 0
    for c < self.contour_first.len() {
        var first = self.contour_first[c]
        var last = self.contour_last[c]
        var prev_ix = last
        var ix = first
        for ix <= last {
            var point = pts[ix]
            var prev = &pts[prev_ix]
            var out_x = point.fx - prev.fx
            var out_y = point.fy - prev.fy
            if out_x < 0 { out_x = -out_x }
            if out_y < 0 { out_y = -out_y }
            if out_x + out_y < near_limit { prev.flags = prev.flags | AH_NEAR }
            prev_ix = ix
            ix += 1
        }
        c += 1
    }
}

fn ah_abs(int v):int {
    if v < 0 { return -v }
    return v
}

fn ah_outline_t.compute_directions(*self, int near_limit) {
    var near_limit2 = 2 * near_limit - 1
    var pts = self.points
    var c = 0
    for c < self.contour_first.len() {
        var cf = self.contour_first[c]
        var cl = self.contour_last[c]
        var first_ix = cf
        var ix = first_ix
        var prev_ix = ah_contour_prev(cf, cl, first_ix)
        var point = pts[first_ix]
        for prev_ix != first_ix {
            var prev = pts[prev_ix]
            var ox = point.fx - prev.fx
            var oy = point.fy - prev.fy
            if ah_abs(ox) + ah_abs(oy) >= near_limit2 { break }
            point = prev
            ix = prev_ix
            prev_ix = ah_contour_prev(cf, cl, prev_ix)
        }
        first_ix = ix
        pts[first_ix].u = first_ix
        pts[first_ix].v = first_ix
        var next_ix = first_ix
        ix = first_ix
        var out_x = 0
        var out_y = 0
        for true {
            var point_ix = next_ix
            next_ix = ah_contour_next(cf, cl, point_ix)
            var pt = pts[point_ix]
            var next = &pts[next_ix]
            out_x += next.fx - pt.fx
            out_y += next.fy - pt.fy
            if ah_abs(out_x) + ah_abs(out_y) < near_limit {
                next.flags = next.flags | AH_WEAK_INTERPOLATION
                if next_ix == first_ix { break }
                continue
            }
            var out_dir = ah_direction_new(out_x, out_y)
            next.in_dir = out_dir
            next.v = ix
            var cur = &pts[ix]
            cur.u = next_ix
            cur.out_dir = out_dir
            var inter_ix = ah_contour_next(cf, cl, ix)
            for inter_ix != next_ix {
                var ip = &pts[inter_ix]
                ip.in_dir = out_dir
                ip.out_dir = out_dir
                inter_ix = ah_contour_next(cf, cl, inter_ix)
            }
            ix = next_ix
            pts[ix].u = first_ix
            pts[first_ix].v = ix
            out_x = 0
            out_y = 0
            if next_ix == first_ix { break }
        }
        c += 1
    }
}

fn ah_outline_t.simplify_topology(*self) {
    var pts = self.points
    var i = 0
    for i < pts.len() {
        var point = pts[i]
        if (point.flags & AH_WEAK_INTERPOLATION) == 0 && point.in_dir == AH_DIR_NONE && point.out_dir == AH_DIR_NONE {
            var u_index = point.u
            var v_index = point.v
            var next_u = pts[u_index]
            var prev_v = pts[v_index]
            var in_x = point.fx - prev_v.fx
            var in_y = point.fy - prev_v.fy
            var out_x = next_u.fx - point.fx
            var out_y = next_u.fy - point.fy
            if (in_x ^ out_x) >= 0 && (in_y ^ out_y) >= 0 {
                pts[i].flags = pts[i].flags | AH_WEAK_INTERPOLATION
                pts[v_index].u = u_index
                pts[u_index].v = v_index
            }
        }
        i += 1
    }
}

// hypot of is_corner_flat_jit.
fn ah_hypot_jit(int x0, int y0):int {
    var x = ah_abs(x0)
    var y = ah_abs(y0)
    if x > y { return x + ((3 * y) >> 3) }
    return y + ((3 * x) >> 3)
}

fn ah_is_corner_flat_jit(int in_x, int in_y, int out_x, int out_y):bool {
    var ax = in_x + out_x
    var ay = in_y + out_y
    var d_in = ah_hypot_jit(in_x, in_y)
    var d_out = ah_hypot_jit(out_x, out_y)
    var d_hypot = ah_hypot_jit(ax, ay)
    return (d_in + d_out - d_hypot) < (d_hypot >> 4)
}

// check_remaining_weak_points with QuirksMode::Jit (is_corner_flat_jit).
fn ah_outline_t.check_remaining_weak_points(*self) {
    var pts = self.points
    var i = 0
    for i < pts.len() {
        var point = pts[i]
        if (point.flags & AH_WEAK_INTERPOLATION) == 0 {
            var make_weak = false
            if (point.flags & 1) == 0 {
                make_weak = true
            } else if point.out_dir == point.in_dir {
                if point.out_dir != AH_DIR_NONE {
                    make_weak = true
                } else {
                    var u_index = point.u
                    var v_index = point.v
                    var next_u = pts[u_index]
                    var prev_v = pts[v_index]
                    if ah_is_corner_flat_jit(point.fx - prev_v.fx, point.fy - prev_v.fy, next_u.fx - point.fx, next_u.fy - point.fy) {
                        make_weak = true
                        pts[v_index].u = u_index
                        pts[u_index].v = v_index
                    }
                }
            } else if ah_dir_is_opposite(point.in_dir, point.out_dir) {
                make_weak = true
            }
            if make_weak { pts[i].flags = pts[i].flags | AH_WEAK_INTERPOLATION }
        }
        i += 1
    }
}

fn ah_outline_t.compute_orientation(*self) {
    self.orientation = AH_ORIENT_NONE
    var pts = self.points
    if pts.len() == 0 { return }
    var area = 0
    var c = 0
    for c < self.contour_first.len() {
        var first = self.contour_first[c]
        var last = self.contour_last[c]
        var prev_x = pts[last].fx
        var prev_y = pts[last].fy
        var ix = first
        for ix <= last {
            var x = pts[ix].fx
            var y = pts[ix].fy
            area += (y - prev_y) * (x + prev_x)
            prev_x = x
            prev_y = y
            ix += 1
        }
        c += 1
    }
    if area < 0 {
        self.orientation = AH_ORIENT_CCW
    } else if area > 0 {
        self.orientation = AH_ORIENT_CW
    }
}

// Outline::to_path with PathStyle::FreeType: pixel commands, y down.
pub fn ah_outline_t.to_path(*self, ptr<vec<outline_command_t>> cmds):bool {
    var n = self.points.len()
    var o = fv26_outline_t{
        xs: vec<int>.alloc(&ac.heap, 0, n),
        ys: vec<int>.alloc(&ac.heap, 0, n),
        flags: vec<u8>.alloc(&ac.heap, 0 as u8, n),
        ends: vec<int>.alloc(&ac.heap, 0, 0),
    }
    var i = 0
    for i < n {
        var p = self.points[i]
        o.xs[i] = p.x
        o.ys[i] = p.y
        o.flags[i] = (p.flags & 0xFF) as u8
        i += 1
    }
    var ok = true
    var c = 0
    for c < self.contour_first.len() && ok {
        var first = self.contour_first[c]
        var last = self.contour_last[c]
        if first >= 0 && last < n && first <= last { ok = fv26_contour(o, first, last, cmds) }
        c += 1
    }
    o.xs.deinit()
    o.ys.deinit()
    o.flags.deinit()
    o.ends.deinit()
    return ok
}
