mod core

import cpui.render as render

// Port of style.rs BoxShadow::caster / caster_radii (pure shadow geometry).
pub fn box_shadow_caster(box_shadow_t s, render.rect_t rect):(bool, render.rect_t) {
    var x = rect.x - s.spread
    var y = rect.y - s.spread
    var w = rect.w + s.spread * (2.0 as f32)
    var h = rect.h + s.spread * (2.0 as f32)
    x += s.offset_x
    y += s.offset_y
    var x0 = x - s.blur
    var y0 = y - s.blur
    var x1 = x + w + s.blur
    var y1 = y + h + s.blur
    if w <= (0.0 as f32) || h <= (0.0 as f32) { return (false, render.rect_t{}) }
    if !float_finite(x0) || !float_finite(y0) || !float_finite(x1) || !float_finite(y1) { return (false, render.rect_t{}) }
    return (true, render.rect_new(x, y, w, h))
}
fn box_shadow_radius_one(f32 r, f32 spread, f32 limit):f32 {
    var rr = r
    if rr > limit { rr = limit }
    if rr < (0.0 as f32) { rr = 0.0 as f32 }
    var added = spread
    if rr < spread {
        var q = rr / spread - (1.0 as f32)
        added = spread * ((1.0 as f32) + q * q * q)
    }
    var out = rr + added
    if out < (0.0 as f32) { out = 0.0 as f32 }
    return out
}
pub fn box_shadow_caster_radii(box_shadow_t s, render.rect_t rect, render.corners_t radii):render.corners_t {
    if s.spread == (0.0 as f32) { return radii }
    var limit = rect.w
    if rect.h < limit { limit = rect.h }
    limit = limit / (2.0 as f32)
    return render.corners_from(box_shadow_radius_one(radii.top_left, s.spread, limit), box_shadow_radius_one(radii.top_right, s.spread, limit), box_shadow_radius_one(radii.bottom_right, s.spread, limit), box_shadow_radius_one(radii.bottom_left, s.spread, limit))
}
