mod render

// skrifa 0.50's outline/autohint/hint/mod.rs: hint_outline, which scales an
// analyzed outline and fits it to the grid one axis at a time. The hints
// recorder (HintPlan) is not ported; the draw path runs without it.

pub type ah_edge_metrics_t = struct {
    int left_opos
    int left_pos
    int right_opos
    int right_pos
}

pub type ah_hinted_metrics_t = struct {
    int x_scale
    bool has_edge_metrics
    ah_edge_metrics_t edge_metrics
}

// hint_outline: `glyph_style` is the glyph's GlyphStyle, -1 for none.
pub fn ah_hint_outline(ptr<ah_outline_t> outline, ptr<ah_style_metrics_t> metrics, ah_scale_t scale_in, int glyph_style):ah_hinted_metrics_t {
    var scaled_metrics = ah_scale_style_metrics(metrics, scale_in)
    var scale = scaled_metrics.scale
    var axis = ah_axis_new()
    var script = metrics.script()
    var hint_top_to_bottom = ah_script_top_to_bottom[script] != 0
    outline.scale(scale)
    var hinted = ah_hinted_metrics_t{x_scale: scale.x_scale}
    var group = ah_script_group[script] as int
    if group == AH_GROUP_DEFAULT && scaled_metrics.v.blues.len() == 0 {
        axis.release()
        scaled_metrics.release()
        return hinted
    }
    var dim = 0
    for dim < 2 {
        var skip = (dim == AH_DIM_HORIZONTAL && (scale.flags & AH_SCALE_NO_HORIZONTAL) != 0) || (dim == AH_DIM_VERTICAL && (scale.flags & AH_SCALE_NO_VERTICAL) != 0)
        if !skip {
            var scaled_axis = scaled_metrics.axis(dim)
            var unscaled_axis = metrics.axis(dim)
            axis.reset(dim, outline.orientation)
            ah_compute_segments(outline, &axis, group)
            var mw = unscaled_axis.max_width()
            ah_link_segments(outline, &axis, scaled_axis.scale, group, mw[0], mw[1])
            ah_compute_edges(&axis, scaled_axis, hint_top_to_bottom, scaled_metrics.scale.y_scale, group)
            if dim == AH_DIM_VERTICAL {
                if group != AH_GROUP_DEFAULT || glyph_style < 0 || !ah_glyph_style_is_non_base(glyph_style) {
                    ah_compute_blue_edges(&axis, scale, &unscaled_axis.blues, &scaled_axis.blues, group)
                }
            } else {
                hinted.x_scale = scaled_metrics.h.scale
            }
            ah_hint_edges(&axis, scaled_axis, group, scale, hint_top_to_bottom)
            ah_align_edge_points(outline, &axis, group, scale)
            ah_align_strong_points(outline, &axis)
            ah_align_weak_points(outline, dim)
            if dim == AH_DIM_HORIZONTAL && axis.edges.len() > 1 {
                var left = axis.edges[0]
                var right = axis.edges[axis.edges.len() - 1]
                hinted.has_edge_metrics = true
                hinted.edge_metrics = ah_edge_metrics_t{left_pos: left.pos, left_opos: left.opos, right_pos: right.pos, right_opos: right.opos}
            }
        }
        dim += 1
    }
    axis.release()
    scaled_metrics.release()
    return hinted
}

