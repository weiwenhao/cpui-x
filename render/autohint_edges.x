mod render

// skrifa 0.50's outline/autohint/topo/edges.rs: segments at nearly the same
// position merge into edges, and edges near a blue zone take it.

const AH_EDGE_DISTANCE_THRESHOLD_MAX = 16

// compute_edges.
pub fn ah_compute_edges(ptr<ah_axis_t> axis, ptr<ah_scaled_axis_t> metrics, bool top_to_bottom_in, int y_scale, int group) {
    frame_vec_truncate_ot(&axis.edges, 0)
    var scale = metrics.scale
    var top_to_bottom_hinting = top_to_bottom_in
    if axis.dim == AH_DIM_HORIZONTAL || group != AH_GROUP_DEFAULT { top_to_bottom_hinting = false }
    var segment_length_threshold = 0
    if axis.dim == AH_DIM_HORIZONTAL { segment_length_threshold = ah_fixed_div(64, y_scale) }
    var segment_width_threshold = ah_fixed_div(32, scale)
    var initial_threshold = metrics.width_metrics.edge_distance_threshold
    var edge_distance_threshold = 0
    if group == AH_GROUP_DEFAULT {
        var t = ah_fixed_mul(initial_threshold, scale)
        if t > AH_EDGE_DISTANCE_THRESHOLD_MAX { t = AH_EDGE_DISTANCE_THRESHOLD_MAX }
        edge_distance_threshold = ah_fixed_div(t, scale)
    } else {
        var threshold = ah_fixed_mul(initial_threshold, scale)
        if threshold > AH_EDGE_DISTANCE_THRESHOLD_MAX {
            edge_distance_threshold = ah_fixed_div(AH_EDGE_DISTANCE_THRESHOLD_MAX, scale)
        } else {
            edge_distance_threshold = initial_threshold
        }
    }
    var nseg = axis.segments.len()
    var segment_ix = 0
    for segment_ix < nseg {
        var segments = axis.segments
        var segment = segments[segment_ix]
        var skip = false
        if group == AH_GROUP_DEFAULT {
            if segment.height < segment_length_threshold || segment.delta > segment_width_threshold || segment.dir == AH_DIR_NONE {
                skip = true
            } else if segment.serif_ix >= 0 && (2 * segment.height) < (3 * segment_length_threshold) {
                skip = true
            }
        }
        if !skip {
            var best_dist = 0x7FFFFFFF
            var best_edge_ix = -1
            var edges = axis.edges
            var edge_ix = 0
            for edge_ix < edges.len() {
                var edge = edges[edge_ix]
                var dist = ah_abs(segment.pos - edge.fpos)
                if dist < edge_distance_threshold && edge.dir == segment.dir && dist < best_dist {
                    if group == AH_GROUP_DEFAULT {
                        best_edge_ix = edge_ix
                        break
                    }
                    var rejected = false
                    if segment.link_ix >= 0 && segment.link_ix < nseg {
                        var link = segments[segment.link_ix]
                        var first_ix = edge.first_ix
                        var seg1 = segments[first_ix]
                        var dist2 = 0
                        for true {
                            if seg1.link_ix >= 0 && seg1.link_ix < nseg {
                                var link1 = segments[seg1.link_ix]
                                dist2 = ah_abs(link.pos - link1.pos)
                                if dist2 >= edge_distance_threshold { break }
                            }
                            if seg1.edge_next_ix == first_ix { break }
                            if seg1.edge_next_ix >= 0 && seg1.edge_next_ix < nseg {
                                seg1 = segments[seg1.edge_next_ix]
                            } else {
                                break
                            }
                        }
                        if dist2 >= edge_distance_threshold { rejected = true }
                    }
                    if !rejected {
                        best_dist = dist
                        best_edge_ix = edge_ix
                    }
                }
                edge_ix += 1
            }
            if best_edge_ix >= 0 {
                axis.append_segment_to_edge(segment_ix, best_edge_ix)
            } else {
                var opos = ah_fixed_mul(segment.pos, scale)
                var edge = ah_edge_new()
                edge.fpos = segment.pos
                edge.opos = opos
                edge.pos = opos
                edge.dir = segment.dir
                edge.first_ix = segment_ix
                edge.last_ix = segment_ix
                axis.insert_edge(edge, top_to_bottom_hinting)
                var segs = axis.segments
                segs[segment_ix].edge_next_ix = segment_ix
            }
        }
        segment_ix += 1
    }
    if group == AH_GROUP_DEFAULT {
        segment_ix = 0
        for segment_ix < nseg {
            var segment = axis.segments[segment_ix]
            if segment.dir == AH_DIR_NONE {
                var edges = axis.edges
                var found = -1
                var e = 0
                for e < edges.len() && found < 0 {
                    if ah_abs(segment.pos - edges[e].fpos) < edge_distance_threshold { found = e }
                    e += 1
                }
                if found >= 0 { axis.append_segment_to_edge(segment_ix, found) }
            }
            segment_ix += 1
        }
    }
    ah_link_segments_to_edges(axis)
    ah_compute_edge_properties(axis)
}

fn ah_link_segments_to_edges(ptr<ah_axis_t> axis) {
    var segments = axis.segments
    var edges = axis.edges
    var edge_ix = 0
    for edge_ix < edges.len() {
        var ix = edges[edge_ix].first_ix
        var last_ix = edges[edge_ix].last_ix
        for true {
            segments[ix].edge_ix = edge_ix
            if ix == last_ix { break }
            var next = segments[ix].edge_next_ix
            if next >= 0 { ix = next } else { ix = last_ix }
        }
        edge_ix += 1
    }
}

fn ah_compute_edge_properties(ptr<ah_axis_t> axis) {
    var edges = axis.edges
    var segments = axis.segments
    var nedges = edges.len()
    var edge_ix = 0
    for edge_ix < nedges {
        var roundness = 0
        var straightness = 0
        var segment_ix = edges[edge_ix].first_ix
        var last_segment_ix = edges[edge_ix].last_ix
        for true {
            var edge = edges[edge_ix]
            var segment = segments[segment_ix]
            var next_segment_ix = segment.edge_next_ix
            if (segment.flags & AH_TOPO_ROUND) != 0 {
                roundness += 1
            } else {
                straightness += 1
            }
            var is_serif = false
            if segment.serif_ix >= 0 {
                var serif = segments[segment.serif_ix]
                is_serif = serif.edge_ix >= 0 && serif.edge_ix != edge_ix
            }
            if is_serif || (segment.link_ix >= 0 && segments[segment.link_ix].edge_ix >= 0) {
                var edge2_ix = edge.link_ix
                var segment2_ix = segment.link_ix
                if is_serif {
                    edge2_ix = edge.serif_ix
                    segment2_ix = segment.serif_ix
                }
                if edge2_ix >= 0 && segment2_ix >= 0 {
                    var edge2 = edges[edge2_ix]
                    var edge_delta = ah_abs(edge.fpos - edge2.fpos)
                    var segment2 = segments[segment2_ix]
                    var segment_delta = ah_abs(segment.pos - segment2.pos)
                    if segment_delta < edge_delta { edge2_ix = segment2.edge_ix }
                } else if segment2_ix >= 0 {
                    edge2_ix = segments[segment2_ix].edge_ix
                }
                if is_serif {
                    edges[edge_ix].serif_ix = edge2_ix
                    edges[edge2_ix].flags = edges[edge2_ix].flags | AH_TOPO_SERIF
                } else {
                    edges[edge_ix].link_ix = edge2_ix
                }
            }
            if segment_ix == last_segment_ix { break }
            if next_segment_ix >= 0 { segment_ix = next_segment_ix } else { segment_ix = last_segment_ix }
        }
        var e = &edges[edge_ix]
        e.flags = 0
        if roundness > 0 && roundness >= straightness { e.flags = e.flags | AH_TOPO_ROUND }
        if e.serif_ix >= 0 && e.link_ix >= 0 { e.serif_ix = -1 }
        edge_ix += 1
    }
}

// compute_blue_edges.
pub fn ah_compute_blue_edges(ptr<ah_axis_t> axis, ah_scale_t scale, ptr<vec<ah_blue_t>> unscaled_blues_ptr, ptr<vec<ah_scaled_blue_t>> blues_ptr, int group) {
    if axis.dim != AH_DIM_VERTICAL && group == AH_GROUP_DEFAULT { return }
    var axis_scale = scale.y_scale
    if axis.dim == AH_DIM_HORIZONTAL { axis_scale = scale.x_scale }
    var initial_best_dest = ah_fixed_mul(scale.units_per_em / 40, axis_scale)
    if initial_best_dest > 32 { initial_best_dest = 32 }
    var unscaled_blues = *unscaled_blues_ptr
    var blues = *blues_ptr
    var nblues = unscaled_blues.len()
    if blues.len() < nblues { nblues = blues.len() }
    var edges = axis.edges
    var ei = 0
    for ei < edges.len() {
        var edge = &edges[ei]
        var has_best = false
        var best_blue = ah_scaled_width_t{}
        var best_is_neutral = false
        var best_dist = initial_best_dest
        var blue_ix = 0
        for blue_ix < nblues {
            var unscaled_blue = unscaled_blues[blue_ix]
            var blue = blues[blue_ix]
            if blue.is_active {
                var is_top = (blue.zones & (AH_BLUE_TOP | AH_BLUE_SUB_TOP)) != 0
                var is_neutral = (blue.zones & AH_BLUE_NEUTRAL) != 0
                var is_major_dir = edge.dir == axis.major_dir
                if is_top != is_major_dir || is_neutral {
                    var ref_pos = unscaled_blue.position
                    var matching_blue = blue.position
                    if group != AH_GROUP_DEFAULT {
                        if ah_abs(edge.fpos - unscaled_blue.position) > ah_abs(edge.fpos - unscaled_blue.overshoot) {
                            ref_pos = unscaled_blue.overshoot
                            matching_blue = blue.overshoot
                        }
                    }
                    var dist = ah_fixed_mul(ah_abs(edge.fpos - ref_pos), axis_scale)
                    if dist < best_dist {
                        best_dist = dist
                        has_best = true
                        best_blue = matching_blue
                        best_is_neutral = is_neutral
                    }
                    if group == AH_GROUP_DEFAULT {
                        if (edge.flags & AH_TOPO_ROUND) != 0 && dist != 0 && !is_neutral {
                            var is_under_ref = edge.fpos < unscaled_blue.position
                            if is_top != is_under_ref {
                                var dist2 = ah_fixed_mul(ah_abs(edge.fpos - unscaled_blue.overshoot), axis_scale)
                                if dist2 < best_dist {
                                    best_dist = dist2
                                    has_best = true
                                    best_blue = blue.overshoot
                                    best_is_neutral = is_neutral
                                }
                            }
                        }
                    }
                }
            }
            blue_ix += 1
        }
        if has_best {
            edge.has_blue = true
            edge.blue_edge = best_blue
            if best_is_neutral { edge.flags = edge.flags | AH_TOPO_NEUTRAL }
        }
        ei += 1
    }
}
