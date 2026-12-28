mod render

// skrifa 0.50's outline/autohint/hint/outline.rs: moves the points onto
// their hinted edges, then the strong and weak points between them.

// align_edge_points: false where a segment leaves the points (the Option
// returning None).
pub fn ah_align_edge_points(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis, int group, ah_scale_t scale):bool {
    var edges = axis.edges
    var segments = axis.segments
    var points = outline.points
    var snap = group == AH_GROUP_DEFAULT || (axis.dim == AH_DIM_HORIZONTAL && (scale.flags & AH_SCALE_HORIZONTAL_SNAP) != 0) || (axis.dim == AH_DIM_VERTICAL && (scale.flags & AH_SCALE_VERTICAL_SNAP) != 0)
    var s = 0
    for s < segments.len() {
        var segment = segments[s]
        if segment.edge_ix >= 0 && segment.edge_ix < edges.len() {
            var edge = edges[segment.edge_ix]
            var delta = edge.pos - edge.opos
            var point_ix = segment.first_ix
            var last_ix = segment.last_ix
            for true {
                if point_ix < 0 || point_ix >= points.len() { return false }
                var point = &points[point_ix]
                if axis.dim == AH_DIM_HORIZONTAL {
                    if snap { point.x = edge.pos } else { point.x = cff_wrap(point.x + delta) }
                    point.flags = point.flags | AH_TOUCHED_X
                } else {
                    if snap { point.y = edge.pos } else { point.y = cff_wrap(point.y + delta) }
                    point.flags = point.flags | AH_TOUCHED_Y
                }
                if point_ix == last_ix { break }
                point_ix = point.next_ix
            }
        }
        s += 1
    }
    return true
}

fn ah_store_point(ptr<ah_point_t> point, int dim, int u) {
    if dim == AH_DIM_HORIZONTAL {
        point.x = u
        point.flags = point.flags | AH_TOUCHED_X
    } else {
        point.y = u
        point.flags = point.flags | AH_TOUCHED_Y
    }
}

// align_strong_points.
pub fn ah_align_strong_points(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis):bool {
    var edges = axis.edges
    var n = edges.len()
    if n == 0 { return true }
    var dim = axis.dim
    var touch_flag = AH_TOUCHED_Y
    if dim == AH_DIM_HORIZONTAL { touch_flag = AH_TOUCHED_X }
    var points = outline.points
    var point_ix = 0
    for point_ix < points.len() {
        var point = &points[point_ix]
        var handled = (point.flags & (touch_flag | AH_WEAK_INTERPOLATION)) != 0
        var u = point.fx
        var ou = point.ox
        if dim == AH_DIM_VERTICAL {
            u = point.fy
            ou = point.oy
        }
        if !handled {
            var edge = edges[0]
            if edge.fpos - u >= 0 {
                ah_store_point(point, dim, edge.pos - (edge.opos - ou))
                handled = true
            }
        }
        if !handled {
            var edge = edges[n - 1]
            if u - edge.fpos >= 0 {
                ah_store_point(point, dim, edge.pos + (ou - edge.opos))
                handled = true
            }
        }
        if !handled {
            var min_ix = 0
            if n <= 8 {
                var found = -1
                var e = 0
                for e < n && found < 0 {
                    if edges[e].fpos >= u { found = e }
                    e += 1
                }
                if found >= 0 {
                    if edges[found].fpos == u {
                        ah_store_point(point, dim, edges[found].pos)
                        handled = true
                    }
                    min_ix = found
                }
            } else {
                var max_ix = n
                for min_ix < max_ix && !handled {
                    var mid_ix = (min_ix + max_ix) >> 1
                    var fpos = edges[mid_ix].fpos
                    if u < fpos {
                        max_ix = mid_ix
                    } else if u > fpos {
                        min_ix = mid_ix + 1
                    } else {
                        ah_store_point(point, dim, edges[mid_ix].pos)
                        handled = true
                    }
                }
            }
            if !handled && min_ix >= 1 {
                var before_ix = min_ix - 1
                var edge_before = edges[before_ix]
                var before_pos = edge_before.pos
                var before_fpos = edge_before.fpos
                var scale = edge_before.scale
                if scale == 0 {
                    if min_ix >= n { return false }
                    var edge_after = edges[min_ix]
                    scale = ah_fixed_div(edge_after.pos - edge_before.pos, edge_after.fpos - before_fpos)
                    edges[before_ix].scale = scale
                }
                ah_store_point(point, dim, cff_wrap(before_pos + ah_fixed_mul(u - before_fpos, scale)))
            }
        }
        point_ix += 1
    }
    return true
}

// align_weak_points.
pub fn ah_align_weak_points(ptr<ah_outline_t> outline, int dim):bool {
    var points = outline.points
    var touch_marker = AH_TOUCHED_Y
    var i = 0
    if dim == AH_DIM_HORIZONTAL {
        touch_marker = AH_TOUCHED_X
        for i < points.len() {
            var p = &points[i]
            p.u = p.x
            p.v = p.ox
            i += 1
        }
    } else {
        for i < points.len() {
            var p = &points[i]
            p.u = p.y
            p.v = p.oy
            i += 1
        }
    }
    var c = 0
    for c < outline.contour_first.len() {
        var base = outline.contour_first[c]
        var clast = outline.contour_last[c]
        if base < 0 || clast >= points.len() || clast < base { return false }
        var first_touched_ix = -1
        var k = base
        for k <= clast && first_touched_ix < 0 {
            if (points[k].flags & touch_marker) != 0 { first_touched_ix = k - base }
            k += 1
        }
        if first_touched_ix >= 0 {
            var last_ix = clast - base
            var point_ix = first_touched_ix
            var last_touched_ix = 0
            var outer = true
            for outer {
                for point_ix < last_ix && (points[base + point_ix + 1].flags & touch_marker) != 0 {
                    point_ix += 1
                }
                last_touched_ix = point_ix
                point_ix += 1
                for true {
                    if point_ix > last_ix {
                        outer = false
                        break
                    }
                    if (points[base + point_ix].flags & touch_marker) != 0 { break }
                    point_ix += 1
                }
                if outer { ah_iup_interpolate(points, base, last_touched_ix + 1, point_ix - 1, last_touched_ix, point_ix) }
            }
            if last_touched_ix == first_touched_ix {
                ah_iup_shift(points, base, 0, last_ix, first_touched_ix)
            } else {
                if last_touched_ix < last_ix { ah_iup_interpolate(points, base, last_touched_ix + 1, last_ix, last_touched_ix, first_touched_ix) }
                if first_touched_ix > 0 { ah_iup_interpolate(points, base, 0, first_touched_ix - 1, last_touched_ix, first_touched_ix) }
            }
        }
        c += 1
    }
    i = 0
    for i < points.len() {
        var p = &points[i]
        if dim == AH_DIM_HORIZONTAL { p.x = p.u } else { p.y = p.u }
        i += 1
    }
    return true
}

fn ah_iup_shift(vec<ah_point_t> points, int base, int p1_ix, int p2_ix, int ref_ix) {
    var ref_point = points[base + ref_ix]
    var delta = ref_point.u - ref_point.v
    if delta == 0 { return }
    var i = p1_ix
    for i < ref_ix {
        var p = &points[base + i]
        p.u = p.v + delta
        i += 1
    }
    i = ref_ix + 1
    for i <= p2_ix {
        var p = &points[base + i]
        p.u = p.v + delta
        i += 1
    }
}

fn ah_iup_interpolate(vec<ah_point_t> points, int base, int p1_ix, int p2_ix, int ref1_ix, int ref2_ix) {
    if p1_ix > p2_ix { return }
    var ref_point1 = points[base + ref1_ix]
    var ref_point2 = points[base + ref2_ix]
    if ref_point1.v > ref_point2.v {
        var t = ref_point1
        ref_point1 = ref_point2
        ref_point2 = t
    }
    var u1 = ref_point1.u
    var v1 = ref_point1.v
    var u2 = ref_point2.u
    var v2 = ref_point2.v
    var d1 = u1 - v1
    var d2 = u2 - v2
    var i = p1_ix
    if u1 == u2 || v1 == v2 {
        for i <= p2_ix {
            var p = &points[base + i]
            if p.v <= v1 {
                p.u = p.v + d1
            } else if p.v >= v2 {
                p.u = p.v + d2
            } else {
                p.u = u1
            }
            i += 1
        }
    } else {
        var scale = ah_fixed_div(u2 - u1, v2 - v1)
        for i <= p2_ix {
            var p = &points[base + i]
            if p.v <= v1 {
                p.u = p.v + d1
            } else if p.v >= v2 {
                p.u = p.v + d2
            } else {
                p.u = u1 + ah_fixed_mul(p.v - v1, scale)
            }
            i += 1
        }
    }
}
