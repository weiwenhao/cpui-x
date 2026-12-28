mod render

// skrifa 0.50's outline/autohint/topo/segments.rs: segments are runs of
// points heading along an axis' major direction, linked into stems.

const AH_MAX_SCORE = 32000
const AH_MIN_SCORE = -32000

// compute_segments.
pub fn ah_compute_segments(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis, int group):bool {
    ah_assign_point_uvs(outline, axis.dim)
    if !ah_build_segments(outline, axis) { return false }
    ah_adjust_segment_heights(outline, axis)
    return true
}

// link_segments.
pub fn ah_link_segments(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis, int scale, int group, bool has_max_width, int max_width) {
    if group == AH_GROUP_DEFAULT {
        var mw = 0
        if has_max_width { mw = max_width }
        ah_link_segments_default(outline, axis, mw)
    } else {
        ah_link_segments_cjk(outline, axis, scale)
    }
}

fn ah_link_segments_default(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis, int max_width) {
    var len_threshold = ah_derived_constant(outline.units_per_em, 8)
    if len_threshold < 1 { len_threshold = 1 }
    var len_score = ah_derived_constant(outline.units_per_em, 6000)
    var dist_score = 3000
    var segments = axis.segments
    var n = segments.len()
    var ix1 = 0
    for ix1 < n {
        if segments[ix1].dir == axis.major_dir {
            var pos1 = segments[ix1].pos
            var ix2 = 0
            for ix2 < n {
                var seg1 = segments[ix1]
                var seg2 = segments[ix2]
                var pos2 = seg2.pos
                if ah_dir_is_opposite(seg1.dir, seg2.dir) && pos2 > pos1 {
                    var min = seg1.min_coord
                    if seg2.min_coord > min { min = seg2.min_coord }
                    var max = seg1.max_coord
                    if seg2.max_coord < max { max = seg2.max_coord }
                    var len = max - min
                    if len >= len_threshold {
                        var dist = pos2 - pos1
                        var dist_demerit = dist
                        if max_width != 0 {
                            var delta = cff_wrap(dist << 10) / max_width - (1 << 10)
                            if delta > 10000 {
                                dist_demerit = AH_MAX_SCORE
                            } else if delta > 0 {
                                dist_demerit = cff_wrap(delta * delta) / dist_score
                            } else {
                                dist_demerit = 0
                            }
                        }
                        var score = dist_demerit + len_score / len
                        if score < seg1.score {
                            segments[ix1].score = score
                            segments[ix1].link_ix = ix2
                        }
                        if score < seg2.score {
                            segments[ix2].score = score
                            segments[ix2].link_ix = ix1
                        }
                    }
                }
                ix2 += 1
            }
        }
        ix1 += 1
    }
    ix1 = 0
    for ix1 < n {
        var ix2 = segments[ix1].link_ix
        if ix2 >= 0 {
            var seg2_link = segments[ix2].link_ix
            if seg2_link != ix1 {
                segments[ix1].link_ix = -1
                segments[ix1].serif_ix = seg2_link
            }
        }
        ix1 += 1
    }
}

fn ah_cjk_check_seg(ah_segment_t seg, int dist, int len):bool {
    return (dist * 8 < seg.score * 9) && (dist * 8 < seg.score * 7 || seg.len < len)
}

fn ah_link_segments_cjk(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis, int scale) {
    var len_threshold = ah_derived_constant(outline.units_per_em, 8)
    var dist_threshold = ah_fixed_div(64 * 3, scale)
    var segments = axis.segments
    var n = segments.len()
    var ix1 = 0
    for ix1 < n {
        if segments[ix1].dir == axis.major_dir {
            var pos1 = segments[ix1].pos
            var ix2 = 0
            for ix2 < n {
                var seg1 = segments[ix1]
                var seg2 = segments[ix2]
                if ix1 != ix2 && ah_dir_is_opposite(seg1.dir, seg2.dir) {
                    var dist = seg2.pos - pos1
                    if dist >= 0 {
                        var min = seg1.min_coord
                        if seg2.min_coord > min { min = seg2.min_coord }
                        var max = seg1.max_coord
                        if seg2.max_coord < max { max = seg2.max_coord }
                        var len = max - min
                        if len >= len_threshold {
                            if ah_cjk_check_seg(seg1, dist, len) {
                                segments[ix1].score = dist
                                segments[ix1].len = len
                                segments[ix1].link_ix = ix2
                            }
                            if ah_cjk_check_seg(seg2, dist, len) {
                                segments[ix2].score = dist
                                segments[ix2].len = len
                                segments[ix2].link_ix = ix1
                            }
                        }
                    }
                }
                ix2 += 1
            }
        }
        ix1 += 1
    }
    ix1 = 0
    for ix1 < n {
        var seg1 = segments[ix1]
        var link1_ix = seg1.link_ix
        if seg1.score < dist_threshold && link1_ix >= 0 && link1_ix < n {
            var link1 = segments[link1_ix]
            if link1.link_ix == ix1 && link1.pos > seg1.pos {
                var ix2 = 0
                for ix2 < n {
                    var seg2 = segments[ix2]
                    var skip = seg2.pos > seg1.pos || ix1 == ix2
                    var link2 = ah_segment_new()
                    if !skip {
                        if seg2.link_ix < 0 || seg2.link_ix >= n {
                            skip = true
                        } else {
                            link2 = segments[seg2.link_ix]
                        }
                    }
                    if !skip && (link2.link_ix != ix2 || link2.pos < link1.pos) { skip = true }
                    if !skip && seg1.pos == seg2.pos && link1.pos == link2.pos { skip = true }
                    if !skip && (seg2.score <= seg1.score || seg1.score * 4 <= seg2.score) { skip = true }
                    if !skip {
                        if seg1.len >= seg2.len * 3 {
                            var link2_ix = seg2.link_ix
                            var k = 0
                            for k < n {
                                var link_ix = segments[k].link_ix
                                if link_ix == ix2 {
                                    segments[k].link_ix = -1
                                    segments[k].serif_ix = link1_ix
                                } else if link_ix == link2_ix {
                                    segments[k].link_ix = -1
                                    segments[k].serif_ix = ix1
                                }
                                k += 1
                            }
                        } else {
                            segments[ix1].link_ix = -1
                            segments[link1_ix].link_ix = -1
                            break
                        }
                    }
                    ix2 += 1
                }
            }
        }
        ix1 += 1
    }
    ix1 = 0
    for ix1 < n {
        var seg1 = segments[ix1]
        if seg1.link_ix >= 0 && seg1.link_ix < n {
            var seg2 = segments[seg1.link_ix]
            if seg2.link_ix != ix1 {
                segments[ix1].link_ix = -1
                if seg2.score < dist_threshold || seg1.score < seg2.score * 4 { segments[ix1].serif_ix = seg2.link_ix }
            }
        }
        ix1 += 1
    }
}

fn ah_assign_point_uvs(ptr<ah_outline_t> outline, int dim) {
    var pts = outline.points
    var i = 0
    for i < pts.len() {
        var p = &pts[i]
        if dim == AH_DIM_HORIZONTAL {
            p.u = p.fx
            p.v = p.fy
        } else {
            p.u = p.fy
            p.v = p.fx
        }
        i += 1
    }
}

// The state of the segment being built.
type ah_seg_state_t = struct {
    int min_pos
    int max_pos
    int min_coord
    int max_coord
    int min_flags
    int max_flags
    int min_on_coord
    int max_on_coord
}

fn ah_seg_state_default():ah_seg_state_t {
    return ah_seg_state_t{min_pos: AH_MAX_SCORE, max_pos: AH_MIN_SCORE, min_coord: AH_MAX_SCORE, max_coord: AH_MIN_SCORE, min_on_coord: AH_MAX_SCORE, max_on_coord: AH_MIN_SCORE}
}

fn ah_compute_mid_pos(int min, int max):int { return ah_i16(cff_wrap(min + max) >> 1) }
fn ah_compute_mid_delta(int min, int max):int { return ah_i16(cff_wrap(max - min) >> 1) }

// State::apply_to_segment.
fn ah_seg_state_t.apply_to_segment(*self, ptr<ah_segment_t> segment, int flat_threshold) {
    segment.pos = ah_compute_mid_pos(self.min_pos, self.max_pos)
    segment.delta = ah_compute_mid_delta(self.min_pos, self.max_pos)
    if ((self.min_flags & 1) == 0 || (self.max_flags & 1) == 0) && cff_wrap(self.max_on_coord - self.min_on_coord) < flat_threshold {
        segment.flags = segment.flags | AH_TOPO_ROUND
    }
    segment.min_coord = ah_i16(self.min_coord)
    segment.max_coord = ah_i16(self.max_coord)
    segment.height = ah_i16(cff_wrap(self.max_coord - self.min_coord))
}

fn ah_build_segments(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis):bool {
    var flat_threshold = outline.units_per_em / 14
    frame_vec_truncate_ot(&axis.segments, 0)
    var major_dir = ah_dir_normalize(axis.major_dir)
    var segment_dir = major_dir
    var points = outline.points
    var c = 0
    for c < outline.contour_first.len() {
        var cf = outline.contour_first[c]
        var cl = outline.contour_last[c]
        var is_single_point_contour = cf == cl
        var point_ix = cf
        var last_ix = ah_contour_prev(cf, cl, point_ix)
        var state = ah_seg_state_default()
        var prev_state = state
        var prev_segment_ix = -1
        var segment_ix = 0
        if ah_dir_is_same_axis(points[point_ix].out_dir, major_dir) && ah_dir_is_same_axis(points[last_ix].out_dir, major_dir) {
            last_ix = point_ix
            for true {
                point_ix = ah_contour_prev(cf, cl, point_ix)
                if !ah_dir_is_same_axis(points[point_ix].out_dir, major_dir) {
                    point_ix = ah_contour_next(cf, cl, point_ix)
                    break
                }
                if point_ix == last_ix { break }
            }
        }
        last_ix = point_ix
        var on_edge = false
        var passed = false
        for true {
            if on_edge {
                var point = points[point_ix]
                if point.u < state.min_pos { state.min_pos = point.u }
                if point.u > state.max_pos { state.max_pos = point.u }
                var v = point.v
                if v < state.min_coord {
                    state.min_coord = v
                    state.min_flags = point.flags
                }
                if v > state.max_coord {
                    state.max_coord = v
                    state.max_flags = point.flags
                }
                if (point.flags & 1) != 0 {
                    if point.v < state.min_on_coord { state.min_on_coord = point.v }
                    if point.v > state.max_on_coord { state.max_on_coord = point.v }
                }
                if point.out_dir != segment_dir || point_ix == last_ix {
                    var segments = axis.segments
                    if prev_segment_ix >= 0 && segments[segment_ix].first_ix != segments[prev_segment_ix].last_ix { prev_segment_ix = -1 }
                    if prev_segment_ix >= 0 {
                        var prev_segment = &segments[prev_segment_ix]
                        if points[prev_segment.last_ix].in_dir == point.in_dir {
                            if prev_state.min_pos < state.min_pos { state.min_pos = prev_state.min_pos }
                            if prev_state.max_pos > state.max_pos { state.max_pos = prev_state.max_pos }
                            if prev_state.min_coord < state.min_coord {
                                state.min_coord = prev_state.min_coord
                                state.min_flags = prev_state.min_flags
                            }
                            if prev_state.max_coord > state.max_coord {
                                state.max_coord = prev_state.max_coord
                                state.max_flags = prev_state.max_flags
                            }
                            if prev_state.min_on_coord < state.min_on_coord { state.min_on_coord = prev_state.min_on_coord }
                            if prev_state.max_on_coord > state.max_on_coord { state.max_on_coord = prev_state.max_on_coord }
                            prev_segment.last_ix = point_ix
                            state.apply_to_segment(prev_segment, flat_threshold)
                        } else {
                            if ah_abs(prev_state.max_coord - prev_state.min_coord) > ah_abs(state.max_coord - state.min_coord) {
                                if state.min_pos < prev_state.min_pos { prev_state.min_pos = state.min_pos }
                                if state.max_pos > prev_state.max_pos { prev_state.max_pos = state.max_pos }
                                prev_segment.last_ix = point_ix
                                prev_segment.pos = ah_compute_mid_pos(prev_state.min_pos, prev_state.max_pos)
                                prev_segment.delta = ah_compute_mid_delta(prev_state.min_pos, prev_state.max_pos)
                            } else {
                                if prev_state.min_pos < state.min_pos { state.min_pos = prev_state.min_pos }
                                if prev_state.max_pos > state.max_pos { state.max_pos = prev_state.max_pos }
                                var segment = segments[segment_ix]
                                segment.last_ix = point_ix
                                state.apply_to_segment(&segment, flat_threshold)
                                segments[prev_segment_ix] = segment
                                prev_state = state
                            }
                        }
                        frame_vec_truncate_ot(&axis.segments, axis.segments.len() - 1)
                    } else {
                        var segment = &segments[segment_ix]
                        segment.last_ix = point_ix
                        state.apply_to_segment(segment, flat_threshold)
                        prev_segment_ix = segment_ix
                        prev_state = state
                    }
                    on_edge = false
                }
            }
            if point_ix == last_ix {
                if passed { break }
                passed = true
            }
            var pt = points[point_ix]
            if !on_edge && (ah_dir_is_same_axis(pt.out_dir, major_dir) || is_single_point_contour) {
                if axis.segments.len() > 1000 {
                    frame_vec_truncate_ot(&axis.segments, 0)
                    return false
                }
                segment_ix = axis.segments.len()
                segment_dir = pt.out_dir
                var segment = ah_segment_new()
                segment.dir = segment_dir
                segment.first_ix = point_ix
                segment.last_ix = point_ix
                segment.score = AH_MAX_SCORE
                state.min_pos = pt.u
                state.max_pos = pt.u
                state.min_coord = pt.v
                state.max_coord = pt.v
                state.min_flags = pt.flags
                state.max_flags = pt.flags
                if (pt.flags & 1) == 0 {
                    state.min_on_coord = AH_MAX_SCORE
                    state.max_on_coord = AH_MIN_SCORE
                } else {
                    state.min_on_coord = pt.v
                    state.max_on_coord = pt.v
                }
                on_edge = true
                if is_single_point_contour {
                    segment.pos = ah_i16(state.min_pos)
                    if (pt.flags & 1) == 0 { segment.flags = segment.flags | AH_TOPO_ROUND }
                    segment.min_coord = ah_i16(pt.v)
                    segment.max_coord = ah_i16(pt.v)
                    segment.height = 0
                    on_edge = false
                }
                axis.segments.push(segment)
            }
            point_ix = ah_contour_next(cf, cl, point_ix)
        }
        c += 1
    }
    return true
}

fn ah_adjust_height(ptr<ah_segment_t> segment, int v1, int v2) {
    segment.height = ah_i16(segment.height + (cff_wrap(v1 - v2) >> 1))
}

fn ah_adjust_segment_heights(ptr<ah_outline_t> outline, ptr<ah_axis_t> axis) {
    var points = outline.points
    var segments = axis.segments
    var i = 0
    for i < segments.len() {
        var segment = &segments[i]
        var first = points[segment.first_ix]
        var last = points[segment.last_ix]
        var prev = points[first.prev_ix]
        var next = points[last.next_ix]
        if first.v < last.v {
            if prev.v < first.v { ah_adjust_height(segment, first.v, prev.v) }
            if next.v > last.v { ah_adjust_height(segment, next.v, last.v) }
        } else {
            if prev.v > first.v { ah_adjust_height(segment, prev.v, first.v) }
            if next.v < last.v { ah_adjust_height(segment, last.v, next.v) }
        }
        i += 1
    }
}
