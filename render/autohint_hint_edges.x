mod render

// skrifa 0.50's outline/autohint/hint/edges.rs: fits the edges of an axis to
// the pixel grid: blue edges first, then stems, then the rest.

// hint_edges.
pub fn ah_hint_edges(ptr<ah_axis_t> axis, ptr<ah_scaled_axis_t> metrics, int group, ah_scale_t scale, bool top_to_bottom_in) {
    var top_to_bottom_hinting = top_to_bottom_in
    if axis.dim != AH_DIM_VERTICAL { top_to_bottom_hinting = false }
    var anchor_ix = ah_align_edges_to_blues(axis, metrics, group, scale)
    var stems = ah_align_stem_edges(axis, metrics, group, scale, top_to_bottom_hinting, anchor_ix)
    var serif_count = stems[0]
    anchor_ix = stems[1]
    var n = axis.edges.len()
    if axis.dim == AH_DIM_HORIZONTAL && (n == 6 || n == 12) { ah_hint_lowercase_m(axis.edges, group) }
    if serif_count > 0 || anchor_ix < 0 { ah_align_remaining_edges(axis, group, top_to_bottom_hinting, serif_count, anchor_ix) }
}

fn ah_align_edges_to_blues(ptr<ah_axis_t> axis, ptr<ah_scaled_axis_t> metrics, int group, ah_scale_t scale):int {
    var anchor_ix = -1
    if group == AH_GROUP_DEFAULT && axis.dim != AH_DIM_VERTICAL { return anchor_ix }
    var edge_ix = 0
    for edge_ix < axis.edges.len() {
        var edges = axis.edges
        var link_a = -1
        var link_b = -1
        var skip = (edges[edge_ix].flags & AH_TOPO_DONE) != 0
        if !skip {
            var edge = edges[edge_ix]
            var edge2_ix = edge.link_ix
            if edge.has_blue && edge2_ix >= 0 && edge2_ix < edges.len() {
                if edges[edge2_ix].has_blue {
                    var skip_ix = -1
                    if (edges[edge2_ix].flags & AH_TOPO_NEUTRAL) != 0 {
                        skip_ix = edge2_ix
                    } else if (edge.flags & AH_TOPO_NEUTRAL) != 0 {
                        skip_ix = edge_ix
                    }
                    if skip_ix >= 0 {
                        edges[skip_ix].has_blue = false
                        edges[skip_ix].flags = edges[skip_ix].flags & ~AH_TOPO_NEUTRAL
                    }
                }
            }
            if edge2_ix >= edges.len() { edge2_ix = -1 }
            var blue = ah_scaled_width_t{}
            var edge1_ix = -1
            var other_ix = -1
            if edges[edge_ix].has_blue {
                blue = edges[edge_ix].blue_edge
                edge1_ix = edge_ix
                other_ix = edge2_ix
            } else if edge2_ix >= 0 && edges[edge2_ix].has_blue {
                blue = edges[edge2_ix].blue_edge
                edge1_ix = edge2_ix
                other_ix = edge_ix
            }
            if edge1_ix < 0 {
                skip = true
            } else {
                edges[edge1_ix].pos = blue.fitted
                edges[edge1_ix].flags = edges[edge1_ix].flags | AH_TOPO_DONE
                if other_ix >= 0 && !edges[other_ix].has_blue {
                    edges[other_ix].flags = edges[other_ix].flags | AH_TOPO_DONE
                    link_a = edge1_ix
                    link_b = other_ix
                }
            }
        }
        if !skip {
            if link_a >= 0 { ah_align_linked_edge(axis, metrics, group, scale, link_a, link_b) }
            if anchor_ix < 0 { anchor_ix = edge_ix }
        }
        edge_ix += 1
    }
    return anchor_ix
}

fn ah_align_stem_edges(ptr<ah_axis_t> axis, ptr<ah_scaled_axis_t> metrics, int group, ah_scale_t scale, bool top_to_bottom_hinting, int anchor_in):(int, int) {
    var anchor_ix = anchor_in
    var serif_count = 0
    var has_last_stem = false
    var last_stem_pos = 0
    var delta = 0
    var edge_ix = 0
    for edge_ix < axis.edges.len() {
        var edges = axis.edges
        var edge = edges[edge_ix]
        var edge2_ix = edge.link_ix
        var edge2_pos = 0
        var edge2_has_blue = false
        if edge2_ix >= 0 {
            edge2_pos = edges[edge2_ix].pos
            edge2_has_blue = edges[edge2_ix].has_blue
        }
        if (edge.flags & AH_TOPO_DONE) != 0 {
            edge_ix += 1
            continue
        }
        if edge2_ix < 0 {
            serif_count += 1
            edge_ix += 1
            continue
        }
        if group != AH_GROUP_DEFAULT && has_last_stem {
            if edge.pos < last_stem_pos + 64 || edge2_pos < last_stem_pos + 64 {
                serif_count += 1
                edge_ix += 1
                continue
            }
        }
        if edge2_has_blue {
            ah_align_linked_edge(axis, metrics, group, scale, edge2_ix, edge_ix)
            edges[edge_ix].flags = edges[edge_ix].flags | AH_TOPO_DONE
            edge_ix += 1
            continue
        }
        if group == AH_GROUP_DEFAULT {
            if anchor_ix >= 0 {
                var anchor = edges[anchor_ix]
                var edge2 = edges[edge2_ix]
                var original_pos = anchor.pos + (edge.opos - anchor.opos)
                var original_len = edge2.opos - edge.opos
                var original_center = original_pos + (original_len >> 1)
                var cur_len = ah_stem_width(metrics, group, scale, original_len, 0, edge.flags, edge2.flags)
                if (edge2.flags & AH_TOPO_DONE) != 0 {
                    edges[edge_ix].pos = edge2.pos - cur_len
                } else if cur_len < 96 {
                    var cur_pos1 = ah_pix_round(original_center)
                    var u_off = 38
                    var d_off = 26
                    if cur_len <= 64 {
                        u_off = 32
                        d_off = 32
                    }
                    var delta1 = ah_abs(original_center - (cur_pos1 - u_off))
                    var delta2 = ah_abs(original_center - (cur_pos1 + d_off))
                    if delta1 < delta2 { cur_pos1 = cur_pos1 - u_off } else { cur_pos1 = cur_pos1 + d_off }
                    edges[edge_ix].pos = cur_pos1 - cur_len / 2
                    edges[edge2_ix].pos = cur_pos1 + cur_len / 2
                } else {
                    var cur_pos1 = ah_pix_round(original_pos)
                    var delta1 = ah_abs(cur_pos1 + (cur_len >> 1) - original_center)
                    var cur_pos2 = ah_pix_round(original_pos + original_len) - cur_len
                    var delta2 = ah_abs(cur_pos2 + (cur_len >> 1) - original_center)
                    var new_pos = cur_pos2
                    if delta1 < delta2 { new_pos = cur_pos1 }
                    edges[edge_ix].pos = new_pos
                    edges[edge2_ix].pos = new_pos + cur_len
                }
                edges[edge_ix].flags = edges[edge_ix].flags | AH_TOPO_DONE
                edges[edge2_ix].flags = edges[edge2_ix].flags | AH_TOPO_DONE
                if edge_ix > 0 { ah_adjust_link(edges, edge_ix, false, top_to_bottom_hinting) }
            } else {
                var edge2 = edges[edge2_ix]
                var original_len = edge2.opos - edge.opos
                var cur_len = ah_stem_width(metrics, group, scale, original_len, 0, edge.flags, edge2.flags)
                var u_off = 38
                var d_off = 26
                if cur_len <= 64 {
                    u_off = 32
                    d_off = 32
                }
                if cur_len < 96 {
                    var original_center = edge.opos + (original_len >> 1)
                    var cur_pos1 = ah_pix_round(original_center)
                    var error1 = ah_abs(original_center - (cur_pos1 - u_off))
                    var error2 = ah_abs(original_center - (cur_pos1 + d_off))
                    if error1 < error2 { cur_pos1 -= u_off } else { cur_pos1 += d_off }
                    var edge_pos = cur_pos1 - cur_len / 2
                    edges[edge_ix].pos = edge_pos
                    edges[edge2_ix].pos = edge_pos + cur_len
                } else {
                    edges[edge_ix].pos = ah_pix_round(edge.opos)
                }
                edges[edge_ix].flags = edges[edge_ix].flags | AH_TOPO_DONE
                ah_align_linked_edge(axis, metrics, group, scale, edge_ix, edge2_ix)
                anchor_ix = edge_ix
            }
        } else {
            if edge2_ix < edge_ix {
                has_last_stem = true
                last_stem_pos = edge.pos
                edges[edge_ix].flags = edges[edge_ix].flags | AH_TOPO_DONE
                ah_align_linked_edge(axis, metrics, group, scale, edge2_ix, edge_ix)
                edge_ix += 1
                continue
            }
            if axis.dim != AH_DIM_VERTICAL && anchor_ix < 0 {
                delta = ah_hint_normal_stem_cjk(axis, metrics, group, scale, edge_ix, edge2_ix, delta)
            } else {
                ah_hint_normal_stem_cjk(axis, metrics, group, scale, edge_ix, edge2_ix, delta)
            }
            anchor_ix = edge_ix
            var e2 = axis.edges
            e2[edge_ix].flags = e2[edge_ix].flags | AH_TOPO_DONE
            e2[edge2_ix].flags = e2[edge2_ix].flags | AH_TOPO_DONE
            has_last_stem = true
            last_stem_pos = e2[edge2_ix].pos
        }
        edge_ix += 1
    }
    return (serif_count, anchor_ix)
}

fn ah_hint_lowercase_m(vec<ah_edge_t> edges, int group) {
    var edge1_ix = 1
    var edge2_ix = 5
    var edge3_ix = 9
    if edges.len() == 6 {
        edge1_ix = 0
        edge2_ix = 2
        edge3_ix = 4
    }
    var edge1 = edges[edge1_ix]
    var edge2 = edges[edge2_ix]
    var edge3 = edges[edge3_ix]
    var dist1 = edge2.opos - edge1.opos
    var dist2 = edge3.opos - edge2.opos
    var span = ah_abs(dist1 - dist2)
    if group != AH_GROUP_DEFAULT {
        if edge1.link_ix != edge1_ix + 1 || edge2.link_ix != edge2_ix + 1 || edge3.link_ix != edge3_ix + 1 { return }
    }
    if span < 8 {
        var delta = edge3.pos - (2 * edge2.pos - edge1.pos)
        var link_ix = edge3.link_ix
        edges[edge3_ix].pos = edges[edge3_ix].pos - delta
        edges[edge3_ix].flags = edges[edge3_ix].flags | AH_TOPO_DONE
        if link_ix >= 0 {
            edges[link_ix].pos = edges[link_ix].pos - delta
            edges[link_ix].flags = edges[link_ix].flags | AH_TOPO_DONE
        }
        if edges.len() == 12 {
            edges[8].pos = edges[8].pos - delta
            edges[11].pos = edges[11].pos - delta
        }
    }
}

// find_bounding_completed_edges: the nearest done edges before and after.
fn ah_find_bounding_completed_edges(vec<ah_edge_t> edges, int ix):(int, int) {
    var before_ix = -1
    var k = ix - 1
    if k >= edges.len() { k = edges.len() - 1 }
    for k >= 0 {
        if (edges[k].flags & AH_TOPO_DONE) != 0 {
            before_ix = k
            break
        }
        k -= 1
    }
    var after_ix = -1
    k = ix + 1
    for k < edges.len() {
        if (edges[k].flags & AH_TOPO_DONE) != 0 {
            after_ix = k
            break
        }
        k += 1
    }
    return (before_ix, after_ix)
}

fn ah_align_remaining_edges(ptr<ah_axis_t> axis, int group, bool top_to_bottom_hinting, int serif_count_in, int anchor_in) {
    var serif_count = serif_count_in
    var anchor_ix = anchor_in
    if group == AH_GROUP_DEFAULT {
        var edge_ix = 0
        for edge_ix < axis.edges.len() {
            var edges = axis.edges
            var edge = edges[edge_ix]
            if (edge.flags & AH_TOPO_DONE) != 0 {
                edge_ix += 1
                continue
            }
            var delta = 1000
            if edge.serif_ix >= 0 && edge.serif_ix < edges.len() { delta = ah_abs(edges[edge.serif_ix].opos - edge.opos) }
            if delta < 64 + 16 {
                ah_align_serif_edge(axis, edge.serif_ix, edge_ix)
            } else if anchor_ix >= 0 {
                var bounds = ah_find_bounding_completed_edges(edges, edge_ix)
                if bounds[0] >= 0 && bounds[1] >= 0 {
                    var before = edges[bounds[0]]
                    var after = edges[bounds[1]]
                    var new_pos = before.pos
                    if after.opos != before.opos { new_pos = before.pos + ah_fixed_mul_div(edge.opos - before.opos, after.pos - before.pos, after.opos - before.opos) }
                    edges[edge_ix].pos = new_pos
                } else {
                    var anchor = edges[anchor_ix]
                    edges[edge_ix].pos = anchor.pos + ((edge.opos - anchor.opos + 16) & ~31)
                }
            } else {
                anchor_ix = edge_ix
                edges[edge_ix].pos = ah_pix_round(edge.opos)
            }
            edges = axis.edges
            edges[edge_ix].flags = edges[edge_ix].flags | AH_TOPO_DONE
            ah_adjust_link(edges, edge_ix, false, top_to_bottom_hinting)
            ah_adjust_link(edges, edge_ix, true, top_to_bottom_hinting)
            edge_ix += 1
        }
    } else {
        var edges = axis.edges
        var edge_ix = 0
        for edge_ix < edges.len() {
            if (edges[edge_ix].flags & AH_TOPO_DONE) == 0 {
                var serif_ix = edges[edge_ix].serif_ix
                if serif_ix >= 0 {
                    edges[edge_ix].flags = edges[edge_ix].flags | AH_TOPO_DONE
                    ah_align_serif_edge(axis, serif_ix, edge_ix)
                    if serif_count > 0 { serif_count -= 1 }
                }
            }
            edge_ix += 1
        }
        if serif_count == 0 { return }
        edge_ix = 0
        for edge_ix < edges.len() {
            var edge = edges[edge_ix]
            if (edge.flags & AH_TOPO_DONE) == 0 {
                var bounds = ah_find_bounding_completed_edges(edges, edge_ix)
                if bounds[0] >= 0 && bounds[1] < 0 {
                    ah_align_serif_edge(axis, bounds[0], edge_ix)
                } else if bounds[0] < 0 && bounds[1] >= 0 {
                    ah_align_serif_edge(axis, bounds[1], edge_ix)
                } else if bounds[0] >= 0 && bounds[1] >= 0 {
                    var before = edges[bounds[0]]
                    var after = edges[bounds[1]]
                    if after.fpos == before.fpos {
                        edges[edge_ix].pos = before.pos
                    } else {
                        edges[edge_ix].pos = before.pos + ah_fixed_mul_div(edge.fpos - before.fpos, after.pos - before.pos, after.fpos - before.fpos)
                    }
                }
            }
            edge_ix += 1
        }
    }
}

// adjust_link: `next` for LinkDir::Next.
fn ah_adjust_link(vec<ah_edge_t> edges, int edge_ix, bool next, bool top_to_bottom_hinting) {
    var n = edges.len()
    var edge = edges[edge_ix]
    var edge2 = ah_edge_new()
    var prev_edge = ah_edge_new()
    if next {
        if edge_ix + 1 >= n { return }
        edge2 = edges[edge_ix + 1]
        if (edge2.flags & AH_TOPO_DONE) == 0 { return }
        if edge_ix < 1 { return }
        prev_edge = edges[edge_ix - 1]
    } else {
        if edge_ix < 1 { return }
        edge2 = edges[edge_ix - 1]
        prev_edge = edge2
    }
    var pos1 = edge.pos
    var pos2 = edge2.pos
    var order_check = pos1 < pos2
    if (!next && top_to_bottom_hinting) || (next && !top_to_bottom_hinting) { order_check = pos1 > pos2 }
    if !order_check { return }
    if edge.link_ix < 0 || edge.link_ix >= n { return }
    var link = edges[edge.link_ix]
    if ah_abs(link.pos - prev_edge.pos) > 16 { edges[edge_ix].pos = edge2.pos }
}

fn ah_snap_width(vec<ah_scaled_width_t> widths, int width):int {
    var best_dist = 64 + 32 + 2
    var ref_width = width
    var i = 0
    for i < widths.len() {
        var dist = ah_abs(width - widths[i].scaled)
        if dist < best_dist {
            best_dist = dist
            ref_width = widths[i].scaled
        }
        i += 1
    }
    var scaled = ah_pix_round(ref_width)
    if width >= ref_width {
        if width < scaled + 48 { return ref_width }
        return width
    }
    if width > scaled - 48 { return ref_width }
    return width
}

fn ah_stem_width(ptr<ah_scaled_axis_t> metrics, int group, ah_scale_t scale, int width, int base_delta, int base_flags, int stem_flags):int {
    if (scale.flags & AH_SCALE_STEM_ADJUST) == 0 || (group == AH_GROUP_DEFAULT && metrics.width_metrics.is_extra_light) { return width }
    var is_vertical = metrics.dim == AH_DIM_VERTICAL
    var sign = 1
    if width < 0 { sign = -1 }
    var dist = ah_abs(width)
    if (is_vertical && (scale.flags & AH_SCALE_VERTICAL_SNAP) == 0) || (!is_vertical && (scale.flags & AH_SCALE_HORIZONTAL_SNAP) == 0) {
        if group == AH_GROUP_DEFAULT {
            if (stem_flags & AH_TOPO_SERIF) != 0 && is_vertical && (dist < 3 * 64) {
                return dist * sign
            } else if (base_flags & AH_TOPO_ROUND) != 0 {
                if dist < 80 { dist = 64 }
            } else if dist < 56 {
                dist = 56
            }
        }
        if metrics.widths.len() > 0 {
            var min_width = metrics.widths[0].scaled
            var delta = ah_abs(dist - min_width)
            if delta < 40 {
                dist = min_width
                if dist < 48 { dist = 48 }
                return dist * sign
            }
            if group == AH_GROUP_DEFAULT {
                if dist < 3 * 64 {
                    var d = dist & 63
                    dist = dist & -64
                    if d < 10 {
                        dist += d
                    } else if d < 32 {
                        dist += 10
                    } else if d < 54 {
                        dist += 54
                    } else {
                        dist += d
                    }
                } else {
                    var new_base_delta = 0
                    if (width > 0 && base_delta > 0) || (width < 0 && base_delta < 0) {
                        if scale.size < (10.0 as f32) {
                            new_base_delta = base_delta
                        } else if scale.size < (30.0 as f32) {
                            new_base_delta = (base_delta * (((30.0 as f32) - scale.size) as int)) / 20
                        }
                    }
                    dist = (dist - ah_abs(new_base_delta) + 32) & -64
                }
            }
        }
        if group != AH_GROUP_DEFAULT {
            if dist < 54 {
                dist += (54 - dist) / 2
            } else if dist < 3 * 64 {
                var d = dist & 63
                dist = dist & -64
                if d < 10 {
                    dist += d
                } else if d < 22 {
                    dist += 10
                } else if d < 42 {
                    dist += d
                } else if d < 54 {
                    dist += 54
                } else {
                    dist += d
                }
            }
        }
    } else {
        var original_dist = dist
        dist = ah_snap_width(metrics.widths, dist)
        if is_vertical {
            if dist >= 64 {
                dist = (dist + 16) & -64
            } else {
                dist = 64
            }
        } else if (scale.flags & AH_SCALE_MONO) != 0 {
            if dist < 64 {
                dist = 64
            } else {
                dist = (dist + 32) & -64
            }
        } else {
            if dist < 48 {
                dist = (dist + 64) >> 1
            } else if dist < 128 {
                dist = (dist + 22) & -64
                if group == AH_GROUP_DEFAULT {
                    var d = ah_abs(dist - original_dist)
                    if d >= 16 {
                        dist = original_dist
                        if dist < 48 { dist = (dist + 64) >> 1 }
                    }
                }
            } else {
                dist = (dist + 32) & -64
            }
        }
    }
    return dist * sign
}

fn ah_align_linked_edge(ptr<ah_axis_t> axis, ptr<ah_scaled_axis_t> metrics, int group, ah_scale_t scale, int base_edge_ix, int stem_edge_ix) {
    var edges = axis.edges
    var base_edge = edges[base_edge_ix]
    var stem_edge = edges[stem_edge_ix]
    var width = stem_edge.opos - base_edge.opos
    var base_delta = base_edge.pos - base_edge.opos
    var fitted_width = ah_stem_width(metrics, group, scale, width, base_delta, base_edge.flags, stem_edge.flags)
    edges[stem_edge_ix].pos = base_edge.pos + fitted_width
}

fn ah_align_serif_edge(ptr<ah_axis_t> axis, int base_edge_ix, int serif_edge_ix) {
    var edges = axis.edges
    var base_edge = edges[base_edge_ix]
    var serif_edge = edges[serif_edge_ix]
    edges[serif_edge_ix].pos = base_edge.pos + (serif_edge.opos - base_edge.opos)
}

const AH_MAX_HORIZONTAL_GAP = 9
const AH_MAX_VERTICAL_GAP = 15
const AH_MAX_DELTA_ABS = 14

// The `finish` closure of hint_normal_stem_cjk.
fn ah_cjk_finish(ptr<ah_axis_t> axis, bool do_stem_adjust, ah_edge_t edge, ah_edge_t edge2, int edge_ix, int edge2_ix, int cur_pos1, int cur_len, int delta_in):int {
    var delta = delta_in
    if !do_stem_adjust {
        if delta < -AH_MAX_DELTA_ABS { delta = -AH_MAX_DELTA_ABS }
        if delta > AH_MAX_DELTA_ABS { delta = AH_MAX_DELTA_ABS }
    }
    var adjustment = cur_pos1 + delta
    var edges = axis.edges
    if edge.opos < edge2.opos {
        edges[edge_ix].pos = adjustment
        edges[edge2_ix].pos = adjustment + cur_len
    } else {
        edges[edge2_ix].pos = adjustment
        edges[edge_ix].pos = adjustment + cur_len
    }
    return delta
}

fn ah_hint_normal_stem_cjk(ptr<ah_axis_t> axis, ptr<ah_scaled_axis_t> metrics, int group, ah_scale_t scale, int edge_ix, int edge2_ix, int anchor):int {
    var edge = axis.edges[edge_ix]
    var edge2 = axis.edges[edge2_ix]
    var do_stem_adjust = (scale.flags & AH_SCALE_STEM_ADJUST) != 0
    var threshold_delta = 0
    if !do_stem_adjust {
        var d = AH_MAX_VERTICAL_GAP
        if axis.dim == AH_DIM_VERTICAL { d = AH_MAX_HORIZONTAL_GAP }
        if (edge.flags & AH_TOPO_ROUND) != 0 && (edge2.flags & AH_TOPO_ROUND) != 0 {
            threshold_delta = d
        } else {
            threshold_delta = d / 3
        }
    }
    var threshold = 64 - threshold_delta
    var original_len = edge2.opos - edge.opos
    var cur_len = ah_stem_width(metrics, group, scale, original_len, 0, edge.flags, edge2.flags)
    var original_center = (edge.opos + edge2.opos) / 2 + anchor
    var cur_pos1 = original_center - cur_len / 2
    var cur_pos2 = cur_pos1 + cur_len
    var d_off1 = cur_pos1 - ah_pix_floor(cur_pos1)
    var d_off2 = cur_pos2 - ah_pix_floor(cur_pos2)
    var delta = 0
    if d_off1 == 0 || d_off2 == 0 { return ah_cjk_finish(axis, do_stem_adjust, edge, edge2, edge_ix, edge2_ix, cur_pos1, cur_len, delta) }
    var u_off1 = 64 - d_off1
    var u_off2 = 64 - d_off2
    if cur_len <= threshold {
        if d_off2 < cur_len {
            if u_off1 <= d_off2 { delta = u_off1 } else { delta = -d_off2 }
        }
        return ah_cjk_finish(axis, do_stem_adjust, edge, edge2, edge_ix, edge2_ix, cur_pos1, cur_len, delta)
    }
    if threshold < 64 && (d_off1 >= threshold || u_off1 >= threshold || d_off2 >= threshold || u_off2 >= threshold) {
        return ah_cjk_finish(axis, do_stem_adjust, edge, edge2, edge_ix, edge2_ix, cur_pos1, cur_len, delta)
    }
    var offset = cur_len & 63
    if offset < 32 {
        if u_off1 <= offset || d_off2 <= offset { return ah_cjk_finish(axis, do_stem_adjust, edge, edge2, edge_ix, edge2_ix, cur_pos1, cur_len, delta) }
    } else {
        offset = 64 - threshold
    }
    d_off1 = threshold - u_off1
    u_off1 = u_off1 - offset
    u_off2 = threshold - d_off2
    d_off2 = d_off2 - offset
    if d_off1 <= u_off1 { u_off1 = -d_off1 }
    if d_off2 <= u_off2 { u_off2 = -d_off2 }
    if ah_abs(u_off1) <= ah_abs(u_off2) { delta = u_off1 } else { delta = u_off2 }
    return ah_cjk_finish(axis, do_stem_adjust, edge, edge2, edge_ix, edge2_ix, cur_pos1, cur_len, delta)
}
