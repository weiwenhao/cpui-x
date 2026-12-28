mod render

import allocator as ac
import libc

// Port of zeno 0.3.3 stroking: geometry.rs Vector/Transform subset,
// segment.rs Segment/Curve/Segments (curves split with simplify_curves),
// stroke.rs Stroker/OffsetSegment/Dasher/validate_dashes, and the arc builder
// from path_builder.rs. The stroker emits an outline path in device pixels;
// render/zeno_raster.x then rasterizes it with the zeno fill algorithm.
//
// Numeric operations follow the zeno source (f32 order of operations, fixed
// split thresholds, dash rules and the same arc/cap/join construction).

const ZS_EPSILON = 1.1920929e-7
const ZS_MERGE_EPSILON = 0.01
const ZS_PI = 3.1415927
const ZS_TAU = 6.2831855
const ZS_FRAC_PI_2 = 1.5707964
const ZS_SQRT2_OVER2_PLUS_01 = 0.80710678

// Same discriminant values as CPUI LineJoin / LineCap (semantic mapping to
// zeno's enums happens inside the port).
const ZS_JOIN_MITER = 0
const ZS_JOIN_ROUND = 1
const ZS_JOIN_BEVEL = 2
const ZS_CAP_BUTT = 0
const ZS_CAP_ROUND = 1
const ZS_CAP_SQUARE = 2

pub type zs_v_t = struct {
    f32 x
    f32 y
}

pub fn zs_v(f32 x, f32 y):zs_v_t {
    var v = zs_v_t{}
    v.x = x
    v.y = y
    return v
}
fn zs_add(zs_v_t a, zs_v_t b):zs_v_t { return zs_v(a.x + b.x, a.y + b.y) }
fn zs_sub(zs_v_t a, zs_v_t b):zs_v_t { return zs_v(a.x - b.x, a.y - b.y) }
fn zs_scale(zs_v_t a, f32 s):zs_v_t { return zs_v(a.x * s, a.y * s) }
fn zs_len(zs_v_t a):f32 { return libc.sqrtf(a.x * a.x + a.y * a.y) }
fn zs_dot(zs_v_t a, zs_v_t b):f32 { return a.x * b.x + a.y * b.y }
fn zs_normalize(zs_v_t a):zs_v_t {
    var l = zs_len(a)
    if l == 0.0 as f32 { return zs_v(0.0 as f32, 0.0 as f32) }
    var inv = (1.0 as f32) / l
    return zs_v(a.x * inv, a.y * inv)
}
fn zs_nearly_by(zs_v_t a, zs_v_t b, f32 eps):bool {
    return zs_absf(a.x - b.x) < eps && zs_absf(a.y - b.y) < eps
}
fn zs_nearly(zs_v_t a, zs_v_t b):bool { return zs_nearly_by(a, b, ZS_EPSILON) }
fn zs_absf(f32 v):f32 { if v < 0.0 as f32 { return -v }; return v }
fn zs_f32_set(ptr<f32> p, int i, f32 v) {
    var q = (p as anyptr as int + i * 4) as anyptr as ptr<f32>
    *q = v
}
fn zs_normal(zs_v_t start, zs_v_t end):zs_v_t {
    return zs_normalize(zs_v(end.y - start.y, -(end.x - start.x)))
}
fn zs_from_vec(vpoint_t p):zs_v_t { return zs_v(p.x, p.y) }

pub type zs_curve_t = struct { zs_v_t a; zs_v_t b; zs_v_t c; zs_v_t d }

fn zs_curve_new(zs_v_t a, zs_v_t b, zs_v_t c, zs_v_t d):zs_curve_t {
    var q = zs_curve_t{}
    q.a = a
    q.b = b
    q.c = c
    q.d = d
    return q
}
fn zs_curve_evaluate(zs_curve_t zc, f32 t):zs_v_t {
    var t0 = (1.0 as f32) - t
    var a = t0 * t0 * t0
    var b = (3.0 as f32) * t0 * t0 * t
    var c = (3.0 as f32) * t0 * t * t
    var d = t * t * t
    return zs_v(zc.a.x * a + zc.b.x * b + zc.c.x * c + zc.d.x * d,
                zc.a.y * a + zc.b.y * b + zc.c.y * c + zc.d.y * d)
}
fn zs_curve_length(zs_curve_t zc):f32 {
    var len = 0.0 as f32
    var prev = zc.a
    var steps = 64
    var step = (1.0 as f32) / (steps as f32)
    var t = 0.0 as f32
    var i = 0
    for i <= steps {
        t += step
        var next = zs_curve_evaluate(zc, t)
        len += zs_len(zs_sub(next, prev))
        prev = next
        i += 1
    }
    return len
}
fn zs_curve_from_quadratic(zs_v_t a, zs_v_t b, zs_v_t c):zs_curve_t {
    return zs_curve_new(a,
        zs_v(a.x + (2.0 as f32) / (3.0 as f32) * (b.x - a.x), a.y + (2.0 as f32) / (3.0 as f32) * (b.y - a.y)),
        zs_v(c.x + (2.0 as f32) / (3.0 as f32) * (b.x - c.x), c.y + (2.0 as f32) / (3.0 as f32) * (b.y - c.y)), c)
}
fn zs_curve_slice(zs_curve_t zc, f32 t0, f32 t1):zs_curve_t {
    var u0 = (1.0 as f32) - t0
    var u1 = (1.0 as f32) - t1
    var v0 = zc.a
    var v1 = zc.b
    var v2 = zc.c
    var v3 = zc.d
    var w0 = u0 * u0 * u0
    var w1 = t0 * u0 * u0 + u0 * t0 * u0 + u0 * u0 * t0
    var w2 = t0 * t0 * u0 + u0 * t0 * t0 + t0 * u0 * t0
    var w3 = t0 * t0 * t0
    var q0 = zs_add(zs_add(zs_add(zs_scale(v0, w0), zs_scale(v1, w1)), zs_scale(v2, w2)), zs_scale(v3, w3))
    var z0 = u0 * u0 * u1
    var z1 = t0 * u0 * u1 + u0 * t0 * u1 + u0 * u0 * t1
    var z2 = t0 * t0 * u1 + u0 * t0 * t1 + t0 * u0 * t1
    var z3 = t0 * t0 * t1
    var q1 = zs_add(zs_add(zs_add(zs_scale(v0, z0), zs_scale(v1, z1)), zs_scale(v2, z2)), zs_scale(v3, z3))
    var y0 = u0 * u1 * u1
    var y1 = t0 * u1 * u1 + u0 * t1 * u1 + u0 * u1 * t1
    var y2 = t0 * t1 * u1 + u0 * t1 * t1 + t0 * u1 * t1
    var y3 = t0 * t1 * t1
    var q2 = zs_add(zs_add(zs_add(zs_scale(v0, y0), zs_scale(v1, y1)), zs_scale(v2, y2)), zs_scale(v3, y3))
    var x0 = u1 * u1 * u1
    var x1 = t1 * u1 * u1 + u1 * t1 * u1 + u1 * u1 * t1
    var x2 = t1 * t1 * u1 + u1 * t1 * t1 + t1 * u1 * t1
    var x3 = t1 * t1 * t1
    var q3 = zs_add(zs_add(zs_add(zs_scale(v0, x0), zs_scale(v1, x1)), zs_scale(v2, x2)), zs_scale(v3, x3))
    return zs_curve_new(q0, q1, q2, q3)
}
fn zs_curve_reverse(zs_curve_t zc):zs_curve_t {
    return zs_curve_new(zc.d, zc.c, zc.b, zc.a)
}
fn zs_curve_is_line(zs_curve_t zc, f32 tolerance):bool {
    var ab = zs_nearly_by(zc.a, zc.b, tolerance)
    var bc = zs_nearly_by(zc.b, zc.c, tolerance)
    var cd = zs_nearly_by(zc.c, zc.d, tolerance)
    var n = 0
    if ab { n += 1 }
    if bc { n += 1 }
    if cd { n += 1 }
    return n >= 2
}
fn zs_satf32(f32 x):f32 {
    if x < 0.0 as f32 { return 0.0 as f32 }
    if x > 1.0 as f32 { return 1.0 as f32 }
    return x
}

pub type zs_curve_pair_t = struct { zs_curve_t a; zs_curve_t b }

fn zs_curve_too_curvy(zs_curve_t zc, f32 tolerance):bool {
    if zs_absf((2.0 as f32) * zc.d.x - (3.0 as f32) * zc.c.x + zc.a.x) > tolerance { return true }
    if zs_absf((2.0 as f32) * zc.d.y - (3.0 as f32) * zc.c.y + zc.a.y) > tolerance { return true }
    if zs_absf(zc.d.x - (3.0 as f32) * zc.b.x + (2.0 as f32) * zc.a.x) > tolerance { return true }
    if zs_absf(zc.d.y - (3.0 as f32) * zc.b.y + (2.0 as f32) * zc.a.y) > tolerance { return true }
    return false
}

pub type zs_f32_pair_t = struct { f32 a; f32 b }

// curve.time_impl: recursive flattening approximation used by zeno's dashing.
fn zs_curve_time_impl(zs_curve_t zc, f32 distance, f32 tolerance, f32 t, u8 level):zs_f32_pair_t {
    var out = zs_f32_pair_t{}
    if level < 5 && zs_curve_too_curvy(zc, tolerance) {
        var c0 = zs_curve_slice(zc, 0.0 as f32, 0.5 as f32)
        var r0 = zs_curve_time_impl(c0, distance, tolerance, t * (0.5 as f32), level + 1)
        var dist0 = r0.a
        var t0 = r0.b
        if dist0 < distance {
            var c1 = zs_curve_slice(zc, 0.5 as f32, 1.0 as f32)
            var r1 = zs_curve_time_impl(c1, distance - dist0, tolerance, t * (0.5 as f32), level + 1)
            out.a = dist0 + r1.a
            out.b = t0 + r1.b
            return out
        }
        out.a = dist0
        out.b = t0
        return out
    }
    var dist = zs_len(zs_sub(zc.d, zc.a))
    if dist >= distance {
        var s = distance / dist
        out.a = distance
        out.b = t * s
        return out
    }
    out.a = dist
    out.b = t
    return out
}
fn zs_curve_time(zs_curve_t zc, f32 distance, f32 tolerance):(f32, f32) {
    var r = zs_curve_time_impl(zc, distance, tolerance, 1.0 as f32, 0 as u8)
    return (r.a, r.b)
}
fn zs_curve_needs_split(zs_curve_t zc):bool {
    if zs_nearly_by(zc.b, zc.c, ZS_MERGE_EPSILON) { return true }
    var ab = zs_normal(zc.a, zc.b)
    var bc = zs_normal(zc.b, zc.c)
    var cd = zs_normal(zc.c, zc.d)
    if zs_dot(ab, bc) <= ZS_SQRT2_OVER2_PLUS_01 { return true }
    if zs_dot(bc, cd) <= ZS_SQRT2_OVER2_PLUS_01 { return true }
    return false
}
fn zs_curve_split_at(zs_curve_t zc, f32 t):zs_curve_pair_t {
    var p = zs_curve_pair_t{}
    p.a = zs_curve_slice(zc, 0.0 as f32, t)
    p.b = zs_curve_slice(zc, t, 1.0 as f32)
    return p
}

// solve cubic for curvature extrema (curve.max_curvature / solve).
fn zs_curve_solve(f32 c0, f32 c1, f32 c2, f32 c3, ptr<f32> ts):int {
    var i = (1.0 as f32) / c0
    var a = c1 * i
    var b = c2 * i
    var c = c3 * i
    var q = (a * a - b * (3.0 as f32)) / (9.0 as f32)
    var r1 = (2.0 as f32) * a
    r1 = r1 * a
    r1 = r1 * a
    var r2 = (9.0 as f32) * a
    r2 = r2 * b
    var r3 = (27.0 as f32) * c
    var rn = r1 - r2
    rn = rn + r3
    var r = rn / (54.0 as f32)
    var q3 = q * q * q
    var r2_sub_q3 = r * r - q3
    var adiv3 = a / (3.0 as f32)
    if r2_sub_q3 < 0.0 as f32 {
        var theta = libc.acosf(zs_satf32(r / libc.sqrtf(q3)))
        var neg2_root_q = -(2.0 as f32) * libc.sqrtf(q)
        var t0 = zs_satf32(neg2_root_q * libc.cosf(theta / (3.0 as f32)) - adiv3)
        var t1 = zs_satf32(neg2_root_q * libc.cosf((theta + (2.0 as f32) * ZS_PI) / (3.0 as f32)) - adiv3)
        var t2 = zs_satf32(neg2_root_q * libc.cosf((theta - (2.0 as f32) * ZS_PI) / (3.0 as f32)) - adiv3)
        var a0 = t0
        var a1 = t1
        var a2 = t2
        if a0 > a1 { var tmp = a0; a0 = a1; a1 = tmp }
        if a1 > a2 { var tmp2 = a1; a1 = a2; a2 = tmp2 }
        if a0 > a1 { var tmp3 = a0; a0 = a1; a1 = tmp3 }
        var count = 3
        if a0 == a1 { a1 = a2; count -= 1 }
        if a1 == a2 { count -= 1 }
        zs_f32_set(ts, 0, a0)
        zs_f32_set(ts, 1, a1)
        zs_f32_set(ts, 2, a2)
        return count
    }
    var aa0 = zs_absf(r) + libc.sqrtf(r2_sub_q3)
    var aa = libc.powf(aa0, 0.3333333 as f32)
    if r > 0.0 as f32 { aa = -aa }
    if aa != 0.0 as f32 { aa += q / aa }
    zs_f32_set(ts, 0, zs_satf32(aa - adiv3))
    return 1
}
fn zs_curve_split_at_max(zs_curve_t zc, ptr<vec<zs_curve_t>> splits):int {
    [f32; 3] ts = [0.0 as f32, 0.0, 0.0]
    // get_coeffs for x and y then sum (port of max_curvature)
    var x0 = zc.b.x - zc.a.x
    var xb = zc.c.x - (2.0 as f32) * zc.b.x + zc.a.x
    var xc = zc.d.x + (3.0 as f32) * (zc.b.x - zc.c.x) - zc.a.x
    var y0 = zc.b.y - zc.a.y
    var yb = zc.c.y - (2.0 as f32) * zc.b.y + zc.a.y
    var yc = zc.d.y + (3.0 as f32) * (zc.b.y - zc.c.y) - zc.a.y
    var c0 = xc * xc + yc * yc
    var c1 = (3.0 as f32) * xb * xc + (3.0 as f32) * yb * yc
    // Each axis's coefficient first, then the two summed (get_coeffs, then coeffs[i] += coeffs_y[i]).
    var c2 = ((2.0 as f32) * xb * xb + xc * x0) + ((2.0 as f32) * yb * yb + yc * y0)
    var c3 = x0 * xb + y0 * yb
    var count1 = zs_curve_solve(c0, c1, c2, c3, &ts[0])
    [f32; 4] ts4 = [0.0 as f32, 0.0, 0.0, 0.0]
    var count = 0
    var i = 0
    for i < count1 {
        if ts[i] > 0.0 as f32 && ts[i] < 1.0 as f32 {
            ts4[count] = ts[i]
            count += 1
        }
        i += 1
    }
    if count == 0 {
        (*splits)[0] = zc
    } else {
        var last_t = 0.0 as f32
        var j = 0
        for j < count {
            (*splits)[j] = zs_curve_slice(zc, last_t, ts4[j])
            last_t = ts4[j]
            j += 1
        }
        (*splits)[count] = zs_curve_slice(zc, last_t, 1.0 as f32)
    }
    return count + 1
}

pub type zs_segment_t = struct {
    int kind       // 0 = line, 1 = curve, 2 = end
    u8 id
    bool closed
    zs_curve_t curve // line uses a,b
}

fn zs_seg_line(u8 id, zs_v_t a, zs_v_t b):zs_segment_t {
    var s = zs_segment_t{}
    s.kind = 0
    s.id = id
    s.curve = zs_curve_new(a, b, b, b)
    return s
}
fn zs_seg_curve(u8 id, zs_curve_t c):zs_segment_t {
    var s = zs_segment_t{}
    s.kind = 1
    s.id = id
    s.curve = c
    return s
}
fn zs_seg_end(bool closed):zs_segment_t {
    var s = zs_segment_t{}
    s.kind = 2
    s.closed = closed
    return s
}
fn zs_seg_invalid():zs_segment_t {
    var s = zs_segment_t{}
    s.kind = -1
    return s
}
fn zs_seg_length(zs_segment_t s):f32 {
    if s.kind == 0 { return zs_len(zs_sub(s.curve.b, s.curve.a)) }
    if s.kind == 1 { return zs_curve_length(s.curve) }
    return 0.0 as f32
}
fn zs_seg_time(zs_segment_t s, f32 distance, f32 tolerance):(f32, f32) {
    if s.kind == 0 {
        var len = zs_len(zs_sub(s.curve.b, s.curve.a))
        if distance > len { return (len, 1.0 as f32) }
        return (distance, distance / len)
    }
    if s.kind == 1 { return zs_curve_time(s.curve, distance, tolerance) }
    return (0.0 as f32, 0.0 as f32)
}
fn zs_seg_slice(zs_segment_t s, f32 t0, f32 t1):zs_segment_t {
    if s.kind == 0 {
        var dir = zs_sub(s.curve.b, s.curve.a)
        return zs_seg_line(s.id, zs_add(s.curve.a, zs_scale(dir, t0)), zs_add(s.curve.a, zs_scale(dir, t1)))
    }
    if s.kind == 1 { return zs_seg_curve(s.id, zs_curve_slice(s.curve, t0, t1)) }
    return s
}
fn zs_seg_reverse(zs_segment_t s):zs_segment_t {
    if s.kind == 0 { return zs_seg_line(s.id, s.curve.b, s.curve.a) }
    if s.kind == 1 { return zs_seg_curve(s.id, zs_curve_reverse(s.curve)) }
    return s
}
fn zs_seg_start(zs_segment_t s):zs_v_t {
    if s.kind == 2 { return zs_v(0.0 as f32, 0.0 as f32) }
    return s.curve.a
}
fn zs_seg_end_point(zs_segment_t s):zs_v_t {
    if s.kind == 0 { return s.curve.b }
    if s.kind == 1 { return s.curve.d }
    return zs_v(0.0 as f32, 0.0 as f32)
}

fn zs_curve_to_seg(u8 id, zs_curve_t c):zs_segment_t {
    if zs_curve_is_line(c, ZS_MERGE_EPSILON) {
        if zs_nearly_by(c.a, c.d, ZS_MERGE_EPSILON) { return zs_seg_invalid() }
        return zs_seg_line(id, c.a, c.d)
    }
    return zs_seg_curve(id, c)
}

// Splits a curve as Segments::split_curve does: writes up to 16 simplified
// curves into `out`, returns the first resulting segment via `count/index`.
// The curves go to `out`, emptied first; `curves` is a buffer of at least 4 for the pieces split at
// the points of greatest curvature.
pub type zs_split_result_t = struct {
    zs_segment_t first
    int count
    int index
}
fn zs_split_curve(u8 id, zs_curve_t c, ptr<vec<zs_curve_t>> out, ptr<vec<zs_curve_t>> curves):zs_split_result_t {
    var res = zs_split_result_t{}
    vector_vec_empty(out as anyptr)
    res.count = 0
    res.index = 0
    res.first = zs_seg_invalid()
    if zs_curve_is_line(c, ZS_MERGE_EPSILON) {
        if zs_nearly_by(c.a, c.d, ZS_MERGE_EPSILON) { return res }
        res.first = zs_seg_line(id, c.a, c.d)
        return res
    }
    var count = zs_curve_split_at_max(c, curves)
    var j = 0
    for j < count {
        var curve = (*curves)[j]
        if zs_curve_needs_split(curve) {
            var p = zs_curve_split_at(curve, 0.5 as f32)
            if zs_curve_needs_split(p.a) {
                var p2 = zs_curve_split_at(p.a, 0.5 as f32)
                out.push(p2.a)
                out.push(p2.b)
            } else {
                out.push(p.a)
            }
            if zs_curve_needs_split(p.b) {
                var p3 = zs_curve_split_at(p.b, 0.5 as f32)
                out.push(p3.a)
                out.push(p3.b)
            } else {
                out.push(p.b)
            }
        } else {
            out.push(curve)
        }
        j += 1
    }
    res.count = out.len()
    res.index = 1
    if res.count > 0 {
        var first = zs_curve_to_seg(id, (*out)[0])
        res.first = first
    }
    return res
}

fn zs_inc_id(u8 id):u8 {
    if id == 254 { return 0 as u8 }
    return (id as int + 1) as u8
}

// Builds the same simplified Segment stream as zeno::segment::segments(data, true) into `out`,
// emptied first. `split_list` and `curves` are the buffers of zs_split_curve.
fn zs_build_segments(path_t path, ptr<vec<zs_segment_t>> out, ptr<vec<zs_curve_t>> split_list, ptr<vec<zs_curve_t>> curves) {
    vector_vec_empty(out as anyptr)
    var verbs = path.verbs
    var points = path.points
    var start = zs_v(0.0 as f32, 0.0 as f32)
    var prev = start
    var close_pending = false
    var last_was_end = true
    var id = 0 as u8
    var count = 0
    var split_count = 0
    var split_index = 0
    var pi = 0
    var vi = 0
    var build_guard = 0
    for build_guard < 1000000 {
        if close_pending {
            close_pending = false
            last_was_end = true
            out.push(zs_seg_end(true))
            continue
        }
        if split_index < split_count {
            var sc = (*split_list)[split_index]
            split_index += 1
            var sseg = zs_curve_to_seg(id, sc)
            if sseg.kind >= 0 {
                count += 1
                last_was_end = false
                prev = sc.d
                out.push(sseg)
            }
            continue
        }
        if vi >= verbs.len() { break }
        id = zs_inc_id(id)
        var from = prev
        var verb = verbs[vi]
        vi += 1
        if verb == PATH_VERB_MOVE_TO {
            if pi >= points.len() { continue }
            var to = zs_from_vec(points[pi])
            pi += 1
            start = to
            prev = to
            count = 0
            if !last_was_end {
                last_was_end = true
                out.push(zs_seg_end(false))
            }
        } else if verb == PATH_VERB_LINE_TO {
            if pi >= points.len() { continue }
            var to2 = zs_from_vec(points[pi])
            pi += 1
            if !zs_nearly_by(from, to2, ZS_MERGE_EPSILON) {
                count += 1
                prev = to2
                last_was_end = false
                out.push(zs_seg_line(id, from, to2))
            }
        } else if verb == PATH_VERB_QUAD_TO {
            if pi + 1 >= points.len() { continue }
            var qc = zs_from_vec(points[pi])
            var qt = zs_from_vec(points[pi + 1])
            pi += 2
            var qcurve = zs_curve_from_quadratic(from, qc, qt)
            var qr = zs_split_curve(id, qcurve, split_list, curves)
            split_count = qr.count
            split_index = qr.index
            if qr.first.kind >= 0 {
                count += 1
                prev = qt
                last_was_end = false
                out.push(qr.first)
            }
        } else if verb == PATH_VERB_CURVE_TO {
            if pi + 2 >= points.len() { continue }
            var c1 = zs_from_vec(points[pi])
            var c2 = zs_from_vec(points[pi + 1])
            var ct = zs_from_vec(points[pi + 2])
            pi += 3
            var curve = zs_curve_new(from, c1, c2, ct)
            var cr = zs_split_curve(id, curve, split_list, curves)
            split_count = cr.count
            split_index = cr.index
            if cr.first.kind >= 0 {
                count += 1
                prev = ct
                last_was_end = false
                out.push(cr.first)
            }
        } else if verb == PATH_VERB_CLOSE {
            prev = start
            if count == 0 || !zs_nearly_by(from, start, ZS_MERGE_EPSILON) {
                close_pending = true
                out.push(zs_seg_line(id, from, start))
            } else {
                count = 0
                last_was_end = true
                out.push(zs_seg_end(true))
            }
        }
    }
}

// --- Sink: an output outline path (device pixels) -------------------------

fn zs_sink_move(ptr<path_t> sink, zs_v_t p) { (*sink).move_to(p.x, p.y) }
fn zs_sink_line(ptr<path_t> sink, zs_v_t p) { (*sink).line_to(p.x, p.y) }
fn zs_sink_curve(ptr<path_t> sink, zs_v_t c1, zs_v_t c2, zs_v_t p) {
    (*sink).cubic_to(c1.x, c1.y, c2.x, c2.y, p.x, p.y)
}
fn zs_sink_close(ptr<path_t> sink) { (*sink).close() }

// zeno::path_builder::arc, used by round joins and caps.
fn zs_arc(ptr<path_t> sink, zs_v_t from, f32 rx_in, f32 ry_in, f32 angle, int large_arc, int positive_sweep, zs_v_t to) {
    var p = from
    var px = p.x
    var py = p.y
    var scphi = sin_cos(angle)
    var sinphi = scphi[0]
    var cosphi = scphi[1]
    var pxp = cosphi * (px - to.x) / (2.0 as f32) + sinphi * (py - to.y) / (2.0 as f32)
    var pyp = -sinphi * (px - to.x) / (2.0 as f32) + cosphi * (py - to.y) / (2.0 as f32)
    if pxp == 0.0 as f32 && pyp == 0.0 as f32 { return }
    var rx = zs_absf(rx_in)
    var ry = zs_absf(ry_in)
    var lambda = pxp * pxp / (rx * rx) + pyp * pyp / (ry * ry)
    if lambda > 1.0 as f32 {
        var s = libc.sqrtf(lambda)
        rx *= s
        ry *= s
    }
    var sweep = positive_sweep != 0
    var rxsq = rx * rx
    var rysq = ry * ry
    var pxpsq = pxp * pxp
    var pypsq = pyp * pyp
    var radicant = rxsq * rysq - rxsq * pypsq - rysq * pxpsq
    if radicant < 0.0 as f32 { radicant = 0.0 as f32 }
    radicant /= rxsq * pypsq + rysq * pxpsq
    radicant = libc.sqrtf(radicant)
    if (large_arc != 0) == sweep { radicant = -radicant }
    var cxp = radicant * rx / ry * pyp
    var cyp = radicant * (-ry) / rx * pxp
    var cx = cosphi * cxp - sinphi * cyp + (px + to.x) / (2.0 as f32)
    var cy = sinphi * cxp + cosphi * cyp + (py + to.y) / (2.0 as f32)
    var vx1 = (pxp - cxp) / rx
    var vy1 = (pyp - cyp) / ry
    var vx2 = (-pxp - cxp) / rx
    var vy2 = (-pyp - cyp) / ry
    // vec_angle
    var cross1 = (1.0 as f32) * vy1 - (0.0 as f32) * vx1
    var sign1 = 1.0 as f32
    if cross1 < 0.0 as f32 { sign1 = -1.0 as f32 }
    var dot1 = (1.0 as f32) * vx1 + (0.0 as f32) * vy1
    if dot1 < -1.0 as f32 { dot1 = -1.0 as f32 }
    if dot1 > 1.0 as f32 { dot1 = 1.0 as f32 }
    var ang1 = sign1 * libc.acosf(dot1)
    // vec_angle(vx1, vy1, vx2, vy2) in f32, as zeno: each product rounded, then the sum
    // (nax never fuses a float multiply and add).
    var cross2 = vx1 * vy2 - vy1 * vx2
    var sign2 = 1.0 as f32
    if cross2 < 0.0 as f32 { sign2 = -1.0 as f32 }
    var dot2 = vx1 * vx2 + vy1 * vy2
    if dot2 < -1.0 as f32 { dot2 = -1.0 as f32 }
    if dot2 > 1.0 as f32 { dot2 = 1.0 as f32 }
    var ang2 = sign2 * libc.acosf(dot2)
    if !sweep && ang2 > 0.0 as f32 { ang2 -= ZS_TAU }
    if sweep && ang2 < 0.0 as f32 { ang2 += ZS_TAU }
    var ratio = zs_absf(ang2) / (ZS_TAU / (4.0 as f32))
    if zs_absf((1.0 as f32) - ratio) < 0.0000001 as f32 { ratio = 1.0 as f32 }
    var segments_f = libc.ceilf(ratio)
    if segments_f < 1.0 as f32 { segments_f = 1.0 as f32 }
    ang2 /= segments_f
    var a = (4.0 as f32) / (3.0 as f32) * libc.tanf(ang2 / (4.0 as f32))
    if ang2 == ZS_FRAC_PI_2 { a = 0.551915024494 as f32 } else if ang2 == -ZS_FRAC_PI_2 { a = -0.551915024494 as f32 }
    var k = 0
    var segcount = segments_f as int
    for k < segcount {
        // (y1, x1) = ang1.sin_cos(), (y2, x2) = (ang1 + ang2).sin_cos(): one sincos call each, as
        // Rust compiles them (see sin_cos_darwin.x).
        var sc1 = sin_cos(ang1)
        var y1 = sc1[0]
        var x1 = sc1[1]
        var sc2 = sin_cos(ang1 + ang2)
        var y2 = sc2[0]
        var x2 = sc2[1]
        var c1 = zs_v((x1 - y1 * a) * rx, (y1 + x1 * a) * ry)
        var c1r = zs_v(cx + (cosphi * c1.x - sinphi * c1.y), cy + (sinphi * c1.x + cosphi * c1.y))
        var c2 = zs_v((x2 + y2 * a) * rx, (y2 - x2 * a) * ry)
        var c2r = zs_v(cx + (cosphi * c2.x - sinphi * c2.y), cy + (sinphi * c2.x + cosphi * c2.y))
        var ep = zs_v(x2 * rx, y2 * ry)
        var epr = zs_v(cx + (cosphi * ep.x - sinphi * ep.y), cy + (sinphi * ep.x + cosphi * ep.y))
        zs_sink_curve(sink, c1r, c2r, epr)
        ang1 += ang2
        k += 1
    }
}

// --- OffsetSegment ---------------------------------------------------------

pub type zs_offset_t = struct {
    zs_segment_t segment
    u8 id
    zs_v_t start
    zs_v_t end
    zs_v_t start_normal
    zs_v_t end_normal
    zs_v_t end_pivot
}

fn zs_offset_segment(zs_segment_t seg, f32 radius):zs_offset_t {
    var out = zs_offset_t{}
    if seg.kind == 0 {
        var a = zs_seg_start(seg)
        var b = zs_seg_end_point(seg)
        var n = zs_normal(a, b)
        var nr = zs_scale(n, radius)
        var s = zs_add(a, nr)
        var e = zs_add(b, nr)
        out.segment = zs_seg_line(seg.id, s, e)
        out.id = seg.id
        out.start = s
        out.end = e
        out.start_normal = n
        out.end_normal = n
        out.end_pivot = b
        return out
    }
    if seg.kind == 1 {
        var c = seg.curve
        var eps = 0.5 as f32
        var normal_ab = zs_normal(c.a, c.b)
        if zs_nearly_by(c.a, c.b, eps) {
            if zs_nearly_by(c.a, c.c, eps) { normal_ab = zs_normal(c.a, c.d) } else { normal_ab = zs_normal(c.a, c.c) }
        }
        var normal_bc = zs_normal(c.b, c.c)
        if zs_nearly_by(c.b, c.c, eps) {
            if zs_nearly_by(c.b, c.d, eps) { normal_bc = zs_normal(c.a, c.d) } else { normal_bc = zs_normal(c.b, c.d) }
        }
        var normal_cd = zs_normal(c.c, c.d)
        if zs_nearly_by(c.c, c.d, eps) {
            if zs_nearly_by(c.b, c.d, eps) { normal_cd = zs_normal(c.a, c.d) } else { normal_cd = zs_normal(c.b, c.d) }
        }
        var normal_b = zs_add(normal_ab, normal_bc)
        var normal_c = zs_add(normal_cd, normal_bc)
        var dot = zs_dot(normal_ab, normal_bc)
        var factor = radius / libc.sqrtf(((1.0 as f32) + dot) * (0.5 as f32))
        normal_b = zs_scale(zs_normalize(normal_b), factor)
        dot = zs_dot(normal_cd, normal_bc)
        factor = radius / libc.sqrtf(((1.0 as f32) + dot) * (0.5 as f32))
        normal_c = zs_scale(zs_normalize(normal_c), factor)
        var start = zs_add(c.a, zs_scale(normal_ab, radius))
        var end = zs_add(c.d, zs_scale(normal_cd, radius))
        out.segment = zs_seg_curve(seg.id, zs_curve_new(start, zs_add(c.b, normal_b), zs_add(c.c, normal_c), end))
        out.id = seg.id
        out.start = start
        out.end = end
        out.start_normal = normal_ab
        out.end_normal = normal_cd
        out.end_pivot = c.d
        return out
    }
    out.segment = seg
    out.id = 0 as u8
    out.start = zs_v(0.0 as f32, 0.0 as f32)
    out.end = out.start
    out.start_normal = out.start
    out.end_normal = out.start
    out.end_pivot = out.start
    return out
}

// --- Stroker ---------------------------------------------------------------

pub type zs_stroker_t = struct {
    ptr<path_t> sink
    f32 radius
    f32 radius_abs
    int join
    f32 inv_miter_limit
    int start_cap
    int end_cap
}

fn zs_is_clockwise(zs_v_t a, zs_v_t b):bool { return a.x * b.y > a.y * b.x }

fn zs_stroker_new(ptr<path_t> sink, f32 width, int join, f32 miter_limit, int start_cap, int end_cap):zs_stroker_t {
    var s = zs_stroker_t{}
    s.sink = sink
    var w = width
    if w < 0.01 as f32 { w = 0.01 as f32 }
    s.radius = w * (0.5 as f32)
    s.radius_abs = zs_absf(s.radius)
    s.join = join
    if miter_limit >= 1.0 as f32 { s.inv_miter_limit = (1.0 as f32) / miter_limit } else { s.inv_miter_limit = 1.0 as f32 }
    s.start_cap = start_cap
    s.end_cap = end_cap
    return s
}

fn zs_stroker_emit(ptr<zs_stroker_t> st, zs_segment_t seg):zs_v_t {
    if seg.kind == 0 {
        var b = zs_seg_end_point(seg)
        zs_sink_line((*st).sink, b)
        return b
    }
    if seg.kind == 1 {
        var c = seg.curve
        zs_sink_curve((*st).sink, c.b, c.c, c.d)
        return c.d
    }
    return zs_v(0.0 as f32, 0.0 as f32)
}

fn zs_stroker_add_join(ptr<zs_stroker_t> st, zs_v_t from, zs_v_t to, zs_v_t pivot, zs_v_t from_normal, zs_v_t to_normal):zs_v_t {
    if zs_nearly(from, to) { return from }
    if !zs_is_clockwise(from_normal, to_normal) {
        zs_sink_line((*st).sink, pivot)
        zs_sink_line((*st).sink, to)
        return to
    }
    if (*st).join == ZS_JOIN_BEVEL {
        zs_sink_line((*st).sink, to)
        return to
    }
    if (*st).join == ZS_JOIN_ROUND {
        var r = (*st).radius_abs
        zs_arc((*st).sink, from, r, r, 0.0 as f32, 0, 1, to)
        return to
    }
    // Miter (including the fallback when the limit is exceeded).
    var inv_limit = (*st).inv_miter_limit
    var dot = zs_dot(from_normal, to_normal)
    var sin_half = libc.sqrtf(((1.0 as f32) + dot) * (0.5 as f32))
    if dot < 0.0 as f32 || sin_half < inv_limit {
        zs_sink_line((*st).sink, to)
        return to
    }
    var mid = zs_scale(zs_normalize(zs_add(from_normal, to_normal)), (*st).radius / sin_half)
    var p = zs_add(pivot, mid)
    zs_sink_line((*st).sink, p)
    zs_sink_line((*st).sink, to)
    return to
}

fn zs_stroker_add_split_join(ptr<zs_stroker_t> st, zs_v_t from, zs_v_t to, zs_v_t pivot, zs_v_t from_normal, zs_v_t to_normal):zs_v_t {
    if zs_nearly(from, to) { return from }
    if !zs_is_clockwise(from_normal, to_normal) {
        zs_sink_line((*st).sink, pivot)
        zs_sink_line((*st).sink, to)
        return to
    }
    var r = (*st).radius_abs
    zs_arc((*st).sink, from, r, r, 0.0 as f32, 0, 1, to)
    return to
}

fn zs_stroker_add_cap(ptr<zs_stroker_t> st, zs_v_t from, zs_v_t to, zs_v_t dir, int cap) {
    if cap == ZS_CAP_BUTT {
        zs_sink_line((*st).sink, to)
    } else if cap == ZS_CAP_SQUARE {
        var d = zs_v(-dir.y, dir.x)
        zs_sink_line((*st).sink, zs_add(from, zs_scale(d, (*st).radius_abs)))
        zs_sink_line((*st).sink, zs_add(to, zs_scale(d, (*st).radius_abs)))
        zs_sink_line((*st).sink, to)
    } else if cap == ZS_CAP_ROUND {
        var r = (*st).radius_abs
        zs_arc((*st).sink, from, r, r, 0.0 as f32, 0, 1, to)
    } else {
        zs_sink_line((*st).sink, to)
    }
}

fn zs_stroker_stroke_segments(ptr<zs_stroker_t> st, ptr<vec<zs_segment_t>> segs, bool is_closed) {
    var len = (*segs).len()
    if len == 0 { return }
    if len == 1 && zs_seg_length((*segs)[0]) == 0.0 as f32 && ((*st).start_cap != ZS_CAP_BUTT || (*st).end_cap != ZS_CAP_BUTT) {
        var segment = (*segs)[0]
        var from = zs_seg_start(segment)
        var n = zs_v(0.0 as f32, 1.0 as f32)
        var nr = zs_scale(n, (*st).radius)
        var start = zs_add(from, nr)
        var rstart = zs_sub(from, nr)
        zs_sink_move((*st).sink, start)
        zs_stroker_add_cap(st, start, rstart, n, (*st).end_cap)
        zs_stroker_add_cap(st, rstart, start, zs_scale(n, -1.0 as f32), (*st).start_cap)
        return
    }
    var radius = (*st).radius
    var last_dir = zs_v(0.0 as f32, 0.0 as f32)
    var first_point = last_dir
    var last_point = last_dir
    var pivot = last_dir
    var last_id = 0xFF as u8
    if is_closed {
        var oseg = zs_offset_segment((*segs)[len - 1], radius)
        var end_point = oseg.end
        var out_dir = oseg.end_normal
        pivot = oseg.end_pivot
        last_dir = out_dir
        last_point = end_point
        first_point = end_point
        zs_sink_move((*st).sink, last_point)
    }
    var is_first = !is_closed
    var i = 0
    for i < len {
        var o = zs_offset_segment((*segs)[i], radius)
        var id = o.id
        var start = o.start
        if is_first {
            zs_sink_move((*st).sink, start)
            first_point = start
            is_first = false
        } else {
            zs_stroker_add_join(st, last_point, start, pivot, last_dir, o.start_normal)
        }
        last_id = id
        last_dir = o.end_normal
        pivot = o.end_pivot
        last_point = zs_stroker_emit(st, o.segment)
        i += 1
    }
    is_first = true
    var j = len - 1
    for j >= 0 {
        var rev = zs_seg_reverse((*segs)[j])
        var o2 = zs_offset_segment(rev, radius)
        var id2 = o2.id
        var start2 = o2.start
        if is_first {
            if is_closed {
                var init = zs_offset_segment(zs_seg_reverse((*segs)[0]), (*st).radius)
                last_point = init.end
                last_dir = init.end_normal
                pivot = init.end_pivot
                zs_sink_line((*st).sink, init.end)
                zs_stroker_add_join(st, last_point, start2, pivot, last_dir, o2.start_normal)
            } else {
                zs_stroker_add_cap(st, last_point, start2, last_dir, (*st).end_cap)
            }
            is_first = false
        } else if id2 != last_id {
            zs_stroker_add_join(st, last_point, start2, pivot, last_dir, o2.start_normal)
        } else {
            zs_stroker_add_split_join(st, last_point, start2, pivot, last_dir, o2.start_normal)
        }
        last_id = id2
        last_dir = o2.end_normal
        pivot = o2.end_pivot
        last_point = zs_stroker_emit(st, o2.segment)
        j -= 1
    }
    if !is_closed {
        zs_stroker_add_cap(st, last_point, first_point, last_dir, (*st).start_cap)
    }
    zs_sink_close((*st).sink)
}

// --- Dasher ----------------------------------------------------------------

fn zs_dash_at(ptr<f32> dashes, int i):f32 {
    var p = (dashes as anyptr as int + i * @sizeof(f32)) as anyptr as ptr<f32>
    return *p
}

fn zs_validate_dashes(ptr<f32> dashes, int count, f32 offset, ptr<f32> out_offset):(bool, bool) {
    var active = false
    var empty_gaps = false
    *out_offset = 0.0 as f32
    if count > 0 {
        var small_count = 0
        var gap_sum = 0.0 as f32
        var is_odd = (count & 1) != 0
        var i = 0
        for i < count {
            var dash = zs_dash_at(dashes, i)
            var is_gap = (i & 1) == 1
            if dash < 1.0 as f32 {
                small_count += 1
                if dash < 0.0 as f32 { return (false, false) }
                if dash == 0.0 as f32 && (is_gap || is_odd) { empty_gaps = true }
            } else if is_gap {
                gap_sum += dash
            }
            i += 1
        }
        if count == 1 { gap_sum = 1.0 as f32 }
        if small_count < count && gap_sum > 0.0 as f32 {
            active = true
            var off = 0.0 as f32
            if offset != 0.0 as f32 {
                var s = 0.0 as f32
                var k = 0
                for k < count {
                    s += zs_dash_at(dashes, k)
                    k += 1
                }
                if is_odd { s *= 2.0 as f32 }
                if offset < 0.0 as f32 {
                    var abs_off = -offset
                    off = s - libc.fmodf(abs_off, s)
                } else {
                    off = libc.fmodf(offset, s)
                }
            }
            *out_offset = off
        }
    }
    return (active, empty_gaps)
}

pub type zs_dasher_t = struct {
    bool done
    bool is_closed
    bool empty_gaps
    bool on
    int cur
    f32 t0
    f32 t0_offset
    int index
    bool is_first
    bool first_on
    f32 first_dash
    int range_start
    int range_end
    f32 trange0
    f32 trange1
}

fn zs_dasher_init(ptr<zs_dasher_t> d, bool is_closed, ptr<f32> dashes, int count, f32 offset) {
    (*d).done = false
    (*d).is_closed = is_closed
    (*d).on = true
    (*d).cur = 0
    (*d).t0 = 0.0 as f32
    (*d).t0_offset = 0.0 as f32
    (*d).index = 0
    (*d).is_first = true
    (*d).first_on = true
    var first_dash = zs_dasher_next_dash(d, dashes, count)
    if offset > 0.0 as f32 {
        var accum = first_dash
        var guard = 0
        for guard < 1000000 {
            if accum >= offset { break }
            (*d).on = !(*d).on
            accum += zs_dasher_next_dash(d, dashes, count)
            guard += 1
        }
        (*d).first_on = (*d).on
        first_dash = accum - offset
    }
    (*d).first_dash = first_dash
}

fn zs_dasher_next_dash(ptr<zs_dasher_t> d, ptr<f32> dashes, int count):f32 {
    var dash = zs_dash_at(dashes, (*d).index % count)
    if (*d).on && (*d).empty_gaps {
        var guard = 0
        for guard < 1000000 {
            var next_dash = zs_dash_at(dashes, ((*d).index + 1) % count)
            if next_dash != 0.0 as f32 { break }
            (*d).index += 2
            dash += zs_dash_at(dashes, (*d).index % count)
            guard += 1
        }
    }
    (*d).index += 1
    return dash
}

fn zs_seg_get(ptr<vec<zs_segment_t>> segs, int index):zs_segment_t {
    var i = index
    if i < 0 { i = (*segs).len() + i }
    return (*segs)[i]
}

// Dasher::next_segments returns (cont, end, end_offset, t1).
pub type zs_dash_next_seg_t = struct { bool cont; int end; f32 end_offset; f32 t1 }

fn zs_dasher_next_segments(f32 dash, ptr<vec<zs_segment_t>> segs, int limit, int start, f32 start_offset):zs_dash_next_seg_t {
    var out = zs_dash_next_seg_t{}
    var cur = start
    var goal = dash + start_offset
    var segment = zs_seg_get(segs, cur)
    var guard = 0
    for guard < 1000000 {
        var td = zs_seg_time(segment, goal, 1.0 as f32)
        var dist = td[0]
        var t2 = td[1]
        goal -= dist
        if goal <= 0.0 as f32 {
            out.cont = true
            out.end = cur
            out.end_offset = dist
            out.t1 = t2
            return out
        }
        if cur + 1 >= limit {
            out.cont = false
            out.end = cur
            out.end_offset = dist
            out.t1 = t2
            return out
        }
        cur += 1
        segment = zs_seg_get(segs, cur)
        guard += 1
    }
    return out
}

const ZS_DASH_DONE = 0
const ZS_DASH_CONTINUE = 1
const ZS_DASH_EMIT = 2
const ZS_DASH_STROKE = 3

fn zs_dasher_next(ptr<zs_dasher_t> d, ptr<vec<zs_segment_t>> segs, ptr<f32> dashes, int count):int {
    if (*d).done { return ZS_DASH_DONE }
    var first = (*d).is_first
    var first_and_closed = first && (*d).is_closed
    var dash = (*d).first_dash
    if !first { dash = zs_dasher_next_dash(d, dashes, count) }
    var on = (*d).on
    var start = (*d).cur
    var limit = (*segs).len()
    if (*d).t0 == 1.0 as f32 && start < limit - 1 {
        start += 1
        (*d).t0 = 0.0 as f32
        (*d).t0_offset = 0.0 as f32
        (*d).cur = start
    }
    var cont = true
    var end = start
    var t1_offset = (*d).t0_offset
    var t1 = (*d).t0
    if dash != 0.0 as f32 {
        var ns = zs_dasher_next_segments(dash, segs, limit, start, (*d).t0_offset)
        cont = ns.cont
        end = ns.end
        t1_offset = ns.end_offset
        t1 = ns.t1
    }
    if !cont { (*d).done = true }
    if (*d).done && (*d).is_closed {
        if on {
            if first_and_closed { return ZS_DASH_STROKE }
            if (*d).first_on {
                (*d).cur = start - limit
                start = (*d).cur
                var ns2 = zs_dasher_next_segments((*d).first_dash, segs, limit, 0, 0.0 as f32)
                end = ns2.end
                t1_offset = ns2.end_offset
                t1 = ns2.t1
            }
        } else {
            if !(*d).first_on { return ZS_DASH_DONE }
            dash = (*d).first_dash
            (*d).cur = 0
            (*d).t0 = 0.0 as f32
            (*d).t0_offset = 0.0 as f32
            (*d).on = true
            on = true
            start = (*d).cur
            var ns3 = zs_dasher_next_segments((*d).first_dash, segs, limit, 0, 0.0 as f32)
            end = ns3.end
            t1_offset = ns3.end_offset
            t1 = ns3.t1
        }
    } else if (*d).done && !on {
        return ZS_DASH_DONE
    }
    var t0 = (*d).t0
    (*d).is_first = false
    (*d).cur = end
    (*d).t0 = t1
    (*d).t0_offset = t1_offset
    (*d).on = !(*d).on
    if on && !first_and_closed {
        (*d).range_start = start
        (*d).range_end = end
        (*d).trange0 = t0
        (*d).trange1 = t1
        return ZS_DASH_EMIT
    }
    return ZS_DASH_CONTINUE
}

fn zs_stroker_dash_segments(ptr<zs_stroker_t> st, ptr<vec<zs_segment_t>> segs, int start, int end, f32 t0, f32 t1) {
    var radius = (*st).radius
    if t0 == t1 && start == end {
        if (*st).start_cap == ZS_CAP_BUTT && (*st).end_cap == ZS_CAP_BUTT { return }
        var dt0 = t0
        var dt1 = t1
        if t0 >= 1.0 as f32 { dt0 = t0 - 0.001 as f32; dt1 = t0 } else { dt0 = t0; dt1 = t0 + 0.001 as f32 }
        var seg = zs_offset_segment(zs_seg_slice(zs_seg_get(segs, start), dt0, dt1), radius)
        var stp = seg.start
        var rstart = zs_sub(seg.start, zs_scale(seg.start_normal, (2.0 as f32) * radius))
        zs_sink_move((*st).sink, stp)
        zs_stroker_add_cap(st, stp, rstart, seg.start_normal, (*st).end_cap)
        zs_stroker_add_cap(st, rstart, stp, zs_scale(seg.start_normal, -1.0 as f32), (*st).start_cap)
        zs_sink_close((*st).sink)
        return
    }
    var last_dir = zs_v(0.0 as f32, 0.0 as f32)
    var first_point = last_dir
    var last_point = last_dir
    var pivot = last_dir
    var is_first = true
    var last_id = 0xFF as u8
    var i = start
    for i <= end {
        var a0 = 0.0 as f32
        if i == start { a0 = t0 }
        var a1 = 1.0 as f32
        if i == end { a1 = t1 }
        if a0 >= 1.0 as f32 { i += 1; continue }
        var o = zs_offset_segment(zs_seg_slice(zs_seg_get(segs, i), a0, a1), radius)
        var id = o.id
        var startp = o.start
        if is_first {
            zs_sink_move((*st).sink, startp)
            first_point = startp
            is_first = false
        } else if id != last_id {
            zs_stroker_add_join(st, last_point, startp, pivot, last_dir, o.start_normal)
        } else {
            zs_stroker_add_split_join(st, last_point, startp, pivot, last_dir, o.start_normal)
        }
        last_id = id
        pivot = o.end_pivot
        last_dir = o.end_normal
        last_point = zs_stroker_emit(st, o.segment)
        i += 1
    }
    is_first = true
    last_id = 0xFF as u8
    var k = end
    for k >= start {
        var b0 = 0.0 as f32
        if k == start { b0 = t0 }
        var b1 = 1.0 as f32
        if k == end { b1 = t1 }
        if b0 >= 1.0 as f32 { k -= 1; continue }
        var o2 = zs_offset_segment(zs_seg_reverse(zs_seg_slice(zs_seg_get(segs, k), b0, b1)), radius)
        var id2 = o2.id
        var start2 = o2.start
        if is_first {
            zs_stroker_add_cap(st, last_point, start2, last_dir, (*st).end_cap)
            is_first = false
        } else if id2 != last_id {
            zs_stroker_add_join(st, last_point, start2, pivot, last_dir, o2.start_normal)
        } else {
            zs_stroker_add_split_join(st, last_point, start2, pivot, last_dir, o2.start_normal)
        }
        last_id = id2
        pivot = o2.end_pivot
        last_dir = o2.end_normal
        last_point = zs_stroker_emit(st, o2.segment)
        k -= 1
    }
    zs_stroker_add_cap(st, last_point, first_point, last_dir, (*st).start_cap)
    zs_sink_close((*st).sink)
}

// --- Whole-path stroke -----------------------------------------------------

fn zs_stroke_one_group(ptr<zs_stroker_t> st, ptr<vec<zs_segment_t>> segs, bool is_closed, bool dashed, ptr<f32> dashes, int count, f32 dash_offset, bool empty_gaps) {
    if !dashed {
        zs_stroker_stroke_segments(st, segs, is_closed)
        return
    }
    var dasher = zs_dasher_t{}
    dasher.empty_gaps = empty_gaps
    zs_dasher_init(&dasher, is_closed, dashes, count, dash_offset)
    var guard = 0
    for guard < 1000000 {
        var op = zs_dasher_next(&dasher, segs, dashes, count)
        if op == ZS_DASH_DONE { break }
        if op == ZS_DASH_EMIT {
            zs_stroker_dash_segments(st, segs, dasher.range_start, dasher.range_end, dasher.trange0, dasher.trange1)
        } else if op == ZS_DASH_STROKE {
            zs_stroker_stroke_segments(st, segs, true)
            break
        }
        guard += 1
    }
}

// The buffers zeno_stroke_outline_with reuses (zeno::Scratch's segment and stroker buffers).
pub type zeno_stroke_scratch_t = struct {
    vec<zs_segment_t> segments
    vec<zs_segment_t> group
    vec<zs_curve_t> splits
    vec<zs_curve_t> curves
}

pub fn zeno_stroke_scratch_new():zeno_stroke_scratch_t {
    return zeno_stroke_scratch_t{
        segments: vec<zs_segment_t>.alloc(&ac.heap, zs_segment_t{}, 0),
        group: vec<zs_segment_t>.alloc(&ac.heap, zs_segment_t{}, 0),
        splits: vec<zs_curve_t>.alloc(&ac.heap, zs_curve_t{}, 0),
        curves: vec<zs_curve_t>.alloc(&ac.heap, zs_curve_t{}, 4),
    }
}

pub fn zeno_stroke_scratch_t.free(*self) {
    self.segments.deinit()
    self.group.deinit()
    self.splits.deinit()
    self.curves.deinit()
}

// Builds the stroked outline of `path` in its own (already device) coordinate
// system. width/cap/join/miter and dashes/offset are in the same coordinates.
// Returns a path_t whose fill rule is NonZero (zeno Style::Stroke -> NonZero).
pub fn zeno_stroke_outline(path_t path, f32 width, int cap, int join, f32 miter_limit, ptr<f32> dashes, int dash_count, f32 dash_offset):path_t {
    var out = path_new()
    var z = zeno_stroke_scratch_new()
    zeno_stroke_outline_with(&z, path, width, cap, join, miter_limit, dashes, dash_count, dash_offset, &out)
    z.free()
    return out
}

// zeno_stroke_outline into `out`, emptied first, with the buffers of `z`.
pub fn zeno_stroke_outline_with(ptr<zeno_stroke_scratch_t> z, path_t path, f32 width, int cap, int join, f32 miter_limit, ptr<f32> dashes, int dash_count, f32 dash_offset, ptr<path_t> out) {
    out.clear()
    var segs_all = &z.segments
    zs_build_segments(path, segs_all, &z.splits, &z.curves)
    if segs_all.len() == 0 { return }
    var dash_off = 0.0 as f32
    var vres = zs_validate_dashes(dashes, dash_count, dash_offset, &dash_off)
    var dashed = vres[0]
    var empty_gaps = vres[1]
    var st = zs_stroker_new(out, width, join, miter_limit, cap, cap)
    var group = &z.group
    var i = 0
    var done = false
    var outer_guard = 0
    for outer_guard < 1000000 {
        if i >= segs_all.len() { break }
        vector_vec_empty(group as anyptr)
        var is_closed = false
        var hit_end = false
        var inner_guard = 0
        for inner_guard < 1000000 {
            if i >= segs_all.len() { break }
            var sg = (*segs_all)[i]
            i += 1
            if sg.kind == 2 {
                is_closed = sg.closed
                hit_end = true
                break
            }
            group.push(sg)
        }
        if group.len() > 0 || is_closed {
            zs_stroke_one_group(&st, group, is_closed, dashed, dashes, dash_count, dash_off, empty_gaps)
        }
        if !hit_end && i >= segs_all.len() { done = true }
    }
}
