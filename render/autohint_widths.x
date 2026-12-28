mod render

import allocator as ac

// skrifa 0.50's outline/autohint/metrics/widths.rs: the stem widths of a
// style, measured on its standard character.

// compute_widths: fills the width metrics and widths of `h` and `v`.
pub fn ah_compute_widths(ptr<ah_shaper_t> shaper, int style, ptr<ah_unscaled_axis_t> h, ptr<ah_unscaled_axis_t> v) {
    var ctx = shaper.ctx
    var units_per_em = ctx.units_per_em
    var outline = ah_outline_new()
    var axis = ah_axis_new()
    var cluster_shaper = shaper.cluster_shaper(style)
    var shaped = vec<int>.alloc(&ac.heap, 0, 0)
    var script = ah_style_script[style] as int
    var at = ah_script_std_off[script] as int
    var end = at + (ah_script_std_len[script] as int)
    // std_chars.split(' ').find_map: the first cluster that shapes to one
    // glyph other than 0 and is in the font.
    var filled = 0
    var start = at
    var i = at
    for i <= end && filled == 0 {
        if i == end || ah_chars[i] == 32 {
            cluster_shaper.shape(start, i - start, &shaped)
            if shaped.len() == 1 && shaped[0] != 0 {
                if ctx.fill_outline(shaped[0], &outline) {
                    filled = 1
                } else if shaped[0] < ctx.f.num_glyphs {
                    // The glyph exists and failed to draw: find_map stops on Some(Err).
                    filled = 2
                }
            }
            start = i + 1
        }
        i += 1
    }
    if filled == 1 && outline.points.len() > 0 {
        var dim = 0
        for dim < 2 {
            var widths = &h.widths
            if dim == 1 { widths = &v.widths }
            axis.reset(dim, outline.orientation)
            ah_compute_segments(&outline, &axis, AH_GROUP_DEFAULT)
            ah_link_segments(&outline, &axis, 0, AH_GROUP_DEFAULT, false, 0)
            var segments = axis.segments
            var segment_ix = 0
            for segment_ix < segments.len() {
                var segment = segments[segment_ix]
                var link_ix = segment.link_ix
                if link_ix >= 0 {
                    var link = segments[link_ix]
                    if link_ix > segment_ix && link.link_ix == segment_ix {
                        var dist = ah_abs(segment.pos - link.pos)
                        if (*widths).len() < AH_MAX_WIDTHS {
                            (*widths).push(dist)
                        } else {
                            break
                        }
                    }
                }
                segment_ix += 1
            }
            if (*widths).len() == 0 { (*widths).push(0) }
            ah_sort_and_quantize_widths(widths, units_per_em / 100)
            dim += 1
        }
    }
    var d = 0
    for d < 2 {
        var axis_metrics = h
        if d == 1 { axis_metrics = v }
        var stdw = ah_derived_constant(units_per_em, 50)
        if axis_metrics.widths.len() > 0 { stdw = axis_metrics.widths[0] }
        axis_metrics.width_metrics.edge_distance_threshold = stdw / 5
        axis_metrics.width_metrics.standard_width = stdw
        axis_metrics.width_metrics.is_extra_light = false
        d += 1
    }
    shaped.deinit()
    cluster_shaper.release()
    axis.release()
    outline.release()
}
