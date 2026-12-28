mod render

import libc
import allocator as ac

// Port of cpui-render/src/text/color/gradient.rs: position on a color-glyph
// gradient (linear/radial/sweep), Extend wrapping and premultiplied color stops.
// Matrix<f32> is represented by its six fields; apply() matches paint.rs.

pub type cg_point_t = struct {
    f32 x
    f32 y
}
pub type cg_stop_t = struct {
    f32 t
    rgba4_t c
}
pub type cg_matrix_t = struct {
    f32 xx
    f32 xy
    f32 yx
    f32 yy
    f32 dx
    f32 dy
}

pub const CG_LINEAR = 0
pub const CG_RADIAL = 1
pub const CG_SWEEP = 2
pub const CG_EXTEND_PAD = 0
pub const CG_EXTEND_REPEAT = 1
pub const CG_EXTEND_REFLECT = 2

pub type cg_gradient_t = struct {
    int kind
    cg_point_t from
    cg_point_t to
    cg_point_t c0
    cg_point_t c1
    f32 r0
    f32 r1
    cg_point_t center
    f32 start
    f32 end
    vec<cg_stop_t> stops
    int extend
    cg_matrix_t inverse
}

pub type cg_position_t = struct {
    bool has
    f32 t
}

fn cg_fabs(f32 v):f32 { if v < 0.0 { return -v }; return v }
fn cg_fmax(f32 a, f32 b):f32 { if a > b { return a }; return b }
fn cg_fmin(f32 a, f32 b):f32 { if a < b { return a }; return b }

fn cg_apply(cg_matrix_t m, f32 x, f32 y):(f32, f32) {
    return (m.xx * x + m.xy * y + m.dx, m.yx * x + m.yy * y + m.dy)
}

fn cg_position(cg_gradient_t g, f32 x, f32 y):cg_position_t {
    var out = cg_position_t{}
    if g.kind == CG_LINEAR {
        var dx = g.to.x - g.from.x
        var dy = g.to.y - g.from.y
        var len = dx * dx + dy * dy
        if len > 0.0 {
            out.has = true
            out.t = ((x - g.from.x) * dx + (y - g.from.y) * dy) / len
        }
        return out
    }
    if g.kind == CG_RADIAL {
        var px = x - g.c0.x
        var py = y - g.c0.y
        var cx = g.c1.x - g.c0.x
        var cy = g.c1.y - g.c0.y
        var dr = g.r1 - g.r0
        var a = cx * cx + cy * cy - dr * dr
        var b = px * cx + py * cy + g.r0 * dr
        var c = px * px + py * py - g.r0 * g.r0
        if cg_fabs(a) < 0.000001 {
            if b == 0.0 { return out }
            var t1 = c / (2.0 * b)
            if g.r0 + t1 * dr >= 0.0 { out.has = true; out.t = t1 }
            return out
        }
        var disc = b * b - a * c
        if disc < 0.0 { return out }
        var root = libc.sqrtf(disc)
        var t0 = (b + root) / a
        var t1b = (b - root) / a
        var hi = cg_fmax(t0, t1b)
        var lo = cg_fmin(t0, t1b)
        if g.r0 + hi * dr >= 0.0 { out.has = true; out.t = hi; return out }
        if g.r0 + lo * dr >= 0.0 { out.has = true; out.t = lo; return out }
        return out
    }
    // Sweep
    if g.end == g.start { return out }
    // f32::to_degrees multiplies by 180 / PI as an f32; rem_euclid is fmod made positive.
    f32 deg = libc.atan2f(y - g.center.y, x - g.center.x) * (57.29577951308232 as f32)
    f32 angle = libc.fmodf(360.0 - deg, 360.0)
    if angle < 0.0 { angle += 360.0 }
    var chosen = angle
    var cand = 0
    for cand < 3 {
        var a2 = angle
        if cand == 1 { a2 = angle - 360.0 }
        if cand == 2 { a2 = angle + 360.0 }
        if a2 >= g.start && a2 <= g.end { chosen = a2; break }
        cand += 1
    }
    out.has = true
    out.t = (chosen - g.start) / (g.end - g.start)
    return out
}

fn cg_wrap(cg_gradient_t g, f32 t):f32 {
    if g.extend == CG_EXTEND_REPEAT { return t - libc.floorf(t) }
    if g.extend == CG_EXTEND_REFLECT {
        var u = libc.fmodf(t, 2.0)
        if u < 0.0 { u += 2.0 }
        if u > 1.0 { return 2.0 - u }
        return u
    }
    if t < 0.0 { return 0.0 }
    if t > 1.0 { return 1.0 }
    return t
}

fn cg_color(cg_gradient_t g, f32 t):rgba4_t {
    if g.stops.len() == 0 { return rgba4_t{} }
    if t <= g.stops[0].t { return g.stops[0].c }
    var i = 0
    for i + 1 < g.stops.len() {
        var t0 = g.stops[i].t
        var t1 = g.stops[i + 1].t
        if t <= t1 {
            f32 f = 1.0
            if t1 > t0 { f = (t - t0) / (t1 - t0) }
            var c0 = g.stops[i].c
            var c1 = g.stops[i + 1].c
            return rgba4_t{r: c0.r + (c1.r - c0.r) * f, g: c0.g + (c1.g - c0.g) * f, b: c0.b + (c1.b - c0.b) * f, a: c0.a + (c1.a - c0.a) * f}
        }
        i += 1
    }
    return g.stops[g.stops.len() - 1].c
}

// The color at the pixel centered on (x,y), premultiplied.
pub fn cg_at(cg_gradient_t g, f32 x, f32 y):rgba4_t {
    var m = cg_apply(g.inverse, x, y)
    var pos = cg_position(g, m[0], m[1])
    if !pos.has { return rgba4_t{} }
    return cg_color(g, cg_wrap(g, pos.t))
}

pub fn cg_gradient_new(int kind):cg_gradient_t {
    return cg_gradient_t{kind: kind, stops: vec<cg_stop_t>.alloc(&ac.heap, cg_stop_t{}, 0)}
}
pub fn cg_gradient_t.add_stop(*self, f32 t, rgba4_t c) {
    self.stops.push(cg_stop_t{t: t, c: c})
}
