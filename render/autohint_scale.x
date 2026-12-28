mod render

// skrifa 0.50's outline/autohint/metrics/scale.rs: the unscaled metrics of a
// style, and those metrics at a scale.

// compute_unscaled_style_metrics.
pub fn ah_compute_unscaled_style_metrics(ptr<ah_shaper_t> shaper, int style):ah_style_metrics_t {
    var m = ah_style_metrics_t{class_ix: style, h: ah_unscaled_axis_new(AH_DIM_HORIZONTAL), v: ah_unscaled_axis_new(AH_DIM_VERTICAL)}
    var ctx = shaper.ctx
    if ctx.is_symbol() { return m }
    ah_compute_widths(shaper, style, &m.h, &m.v)
    ah_compute_unscaled_blues(shaper, style, &m.h.blues, &m.v.blues)
    var has_digit = false
    var digit_advance = 0.0 as f32
    var same = true
    var d = 48
    for d <= 57 {
        var gid = ctx.map(d)
        if gid != 0 {
            var adv = ctx.advance_width(gid)
            if adv[0] {
                if has_digit && digit_advance != adv[1] {
                    same = false
                    break
                }
                has_digit = true
                digit_advance = adv[1]
            }
        }
        d += 1
    }
    m.digits_have_same_width = same
    return m
}

// scale_style_metrics (QuirksMode::Jit).
pub fn ah_scale_style_metrics(ptr<ah_style_metrics_t> unscaled, ah_scale_t scale_in):ah_scaled_style_metrics_t {
    var scale = scale_in
    var group = ah_script_group[unscaled.script()] as int
    var h = ah_scaled_axis_new(AH_DIM_HORIZONTAL)
    var v = ah_scaled_axis_new(AH_DIM_VERTICAL)
    if group == AH_GROUP_DEFAULT {
        ah_scale_default_axis_metrics(&unscaled.h, &scale, &h)
        ah_scale_default_axis_metrics(&unscaled.v, &scale, &v)
    } else {
        ah_scale_cjk_axis_metrics(&unscaled.h, &scale, &h)
        ah_scale_cjk_axis_metrics(&unscaled.v, &scale, &v)
    }
    return ah_scaled_style_metrics_t{scale: scale, h: h, v: v}
}

fn ah_scale_default_axis_metrics(ptr<ah_unscaled_axis_t> unscaled, ptr<ah_scale_t> scale, ptr<ah_scaled_axis_t> axis) {
    var dim = unscaled.dim
    var blues = unscaled.blues
    if dim == AH_DIM_HORIZONTAL {
        axis.scale = scale.x_scale
        axis.delta = scale.x_delta
    } else {
        axis.scale = scale.y_scale
        axis.delta = scale.y_delta
    }
    var bi = 0
    var found = -1
    for bi < blues.len() && found < 0 {
        if (blues[bi].zones & AH_BLUE_ADJUSTMENT) != 0 { found = bi }
        bi += 1
    }
    if found >= 0 {
        var unscaled_blue = blues[found]
        var scaled = ah_fixed_mul(axis.scale, unscaled_blue.overshoot)
        var fitted = cff_wrap(scaled + 40) & -64
        if scaled != fitted && dim == AH_DIM_VERTICAL {
            var new_scale = ah_fixed_mul_div(axis.scale, fitted, scaled)
            var max_height = scale.units_per_em
            var k = 0
            for k < blues.len() {
                if blues[k].ascender > max_height { max_height = blues[k].ascender }
                if -blues[k].descender > max_height { max_height = -blues[k].descender }
                k += 1
            }
            var dist = ah_abs(ah_fixed_mul(max_height, new_scale - axis.scale))
            dist = dist & ~127
            if dist == 0 {
                axis.scale = new_scale
                scale.y_scale = new_scale
            }
        }
    }
    axis.width_metrics = unscaled.width_metrics
    var w = 0
    for w < unscaled.widths.len() {
        var s = ah_fixed_mul(axis.scale, unscaled.widths[w])
        axis.widths.push(ah_scaled_width_t{scaled: s, fitted: s})
        w += 1
    }
    axis.width_metrics.is_extra_light = ah_fixed_mul(axis.width_metrics.standard_width, axis.scale) < (32 + 8)
    if dim == AH_DIM_VERTICAL {
        bi = 0
        for bi < blues.len() {
            var unscaled_blue = blues[bi]
            var scaled_position = cff_wrap(ah_fixed_mul(axis.scale, unscaled_blue.position) + axis.delta)
            var scaled_overshoot = cff_wrap(ah_fixed_mul(axis.scale, unscaled_blue.overshoot) + axis.delta)
            var blue = ah_scaled_blue_t{
                position: ah_scaled_width_t{scaled: scaled_position, fitted: scaled_position},
                overshoot: ah_scaled_width_t{scaled: scaled_overshoot, fitted: scaled_overshoot},
                zones: unscaled_blue.zones,
            }
            var dist = ah_fixed_mul(unscaled_blue.position - unscaled_blue.overshoot, axis.scale)
            if dist >= -48 && dist <= 48 {
                var delta = ah_abs(dist)
                if delta < 32 {
                    delta = 0
                } else if delta < 48 {
                    delta = 32
                } else {
                    delta = 64
                }
                if dist < 0 { delta = -delta }
                blue.position.fitted = ah_pix_round(blue.position.scaled)
                blue.overshoot.fitted = blue.position.fitted - delta
                blue.is_active = true
            }
            axis.blues.push(blue)
            bi += 1
        }
        var sblues = axis.blues
        var blue_ix = 0
        for blue_ix < sblues.len() {
            var blue = sblues[blue_ix]
            if (blue.zones & AH_BLUE_SUB_TOP) != 0 && blue.is_active {
                var k = 0
                for k < sblues.len() {
                    var blue2 = sblues[k]
                    if (blue2.zones & AH_BLUE_SUB_TOP) == 0 && blue2.is_active {
                        if blue2.position.fitted <= blue.overshoot.fitted && blue2.overshoot.fitted >= blue.position.fitted {
                            sblues[blue_ix].is_active = false
                            break
                        }
                    }
                    k += 1
                }
            }
            blue_ix += 1
        }
    }
}

fn ah_scale_cjk_axis_metrics(ptr<ah_unscaled_axis_t> unscaled, ptr<ah_scale_t> scale_ptr, ptr<ah_scaled_axis_t> axis) {
    var dim = unscaled.dim
    var blues = unscaled.blues
    if dim == AH_DIM_HORIZONTAL {
        axis.scale = scale_ptr.x_scale
        axis.delta = scale_ptr.x_delta
    } else {
        axis.scale = scale_ptr.y_scale
        axis.delta = scale_ptr.y_delta
    }
    var scale = axis.scale
    var bi = 0
    for bi < blues.len() {
        var unscaled_blue = blues[bi]
        var position = cff_wrap(ah_fixed_mul(unscaled_blue.position, scale) + axis.delta)
        var overshoot = cff_wrap(ah_fixed_mul(unscaled_blue.overshoot, scale) + axis.delta)
        var blue = ah_scaled_blue_t{
            position: ah_scaled_width_t{scaled: position, fitted: position},
            overshoot: ah_scaled_width_t{scaled: overshoot, fitted: overshoot},
            zones: unscaled_blue.zones,
        }
        var dist = ah_fixed_mul(unscaled_blue.position - unscaled_blue.overshoot, scale)
        if dist >= -48 && dist <= 48 {
            blue.position.fitted = ah_pix_round(blue.position.scaled)
            var delta1 = ah_fixed_div(blue.position.fitted, scale) - unscaled_blue.overshoot
            var delta2 = ah_fixed_mul(ah_abs(delta1), scale)
            if delta2 < 32 {
                delta2 = 0
            } else {
                delta2 = ah_pix_round(delta2)
            }
            if delta1 < 0 { delta2 = -delta2 }
            blue.overshoot.fitted = blue.position.fitted - delta2
            blue.is_active = true
        }
        axis.blues.push(blue)
        bi += 1
    }
    var w = 0
    for w < unscaled.widths.len() {
        axis.widths.push(ah_scaled_width_t{})
        w += 1
    }
    axis.width_metrics = unscaled.width_metrics
}
