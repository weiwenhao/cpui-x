mod core

import cpui.render as render

// Port of style.rs blend_color / blend_line / blend_shadow transition helpers.
// Look diff/blend itself (needs optional fields for every style property) follows.

pub type blend_color_t = struct {
    bool has
    render.color_t value
}
pub fn style_blend_color(bool from_has, render.color_t from, bool to_has, render.color_t to, f32 t):blend_color_t {
    if !from_has && !to_has { return blend_color_t{} }
    if from_has && to_has { return blend_color_t{has: true, value: from.mix(to, t)} }
    if !from_has { return blend_color_t{has: true, value: to.alpha(to.a * t)} }
    return blend_color_t{has: true, value: from.alpha(from.a * ((1.0 as f32) - t))}
}

pub type blend_line_t = struct {
    bool has
    f32 width
    render.color_t color
}
pub fn style_blend_line(bool from_has, f32 from_w, render.color_t from_c, bool to_has, f32 to_w, render.color_t to_c, f32 t):blend_line_t {
    if !from_has && !to_has { return blend_line_t{} }
    var a = to_w
    if from_has { a = from_w }
    var b = a
    if to_has { b = to_w }
    var c = style_blend_color(from_has, from_c, to_has, to_c, t)
    if !c.has { return blend_line_t{} }
    return blend_line_t{has: true, width: a + (b - a) * t, color: c.value}
}

pub type blend_shadow_option_t = struct {
    bool has
    box_shadow_t value
}
pub fn style_blend_shadow(bool from_has, box_shadow_t from, bool to_has, box_shadow_t to, f32 t):blend_shadow_option_t {
    if t >= (1.0 as f32) { if to_has { return blend_shadow_option_t{has: true, value: to} }; return blend_shadow_option_t{} }
    if from_has && to_has {
        return blend_shadow_option_t{has: true, value: box_shadow_t{blur: from.blur + (to.blur - from.blur) * t, offset_x: from.offset_x + (to.offset_x - from.offset_x) * t, offset_y: from.offset_y + (to.offset_y - from.offset_y) * t, spread: from.spread + (to.spread - from.spread) * t, color: from.color.mix(to.color, t)}}
    }
    if !from_has && !to_has { return blend_shadow_option_t{} }
    var s = from
    var k = (1.0 as f32) - t
    if !from_has { s = to; k = t }
    s.color.a = s.color.a * k
    return blend_shadow_option_t{has: true, value: s}
}
