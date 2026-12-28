mod core

import cpui.render as render

// Port of context/damage.rs::visible/contains and context/text.rs::union.
pub fn damage_visible(render.rect_t rect):bool { return rect.w > 0.0 && rect.h > 0.0 }

pub fn damage_contains(render.rect_t outer, render.rect_t inner):bool {
    return inner.x >= outer.x && inner.y >= outer.y && inner.right() <= outer.right() && inner.bottom() <= outer.bottom()
}

pub fn context_rect_union(render.rect_t a, render.rect_t b):render.rect_t {
    var x = a.x
    if b.x < x { x = b.x }
    var y = a.y
    if b.y < y { y = b.y }
    var r = a.right()
    if b.right() > r { r = b.right() }
    var bt = a.bottom()
    if b.bottom() > bt { bt = b.bottom() }
    return render.rect_new(x, y, r - x, bt - y)
}

// context/images.rs::drawn_size: physical size of a bitmap drawn in rect at scale.
pub fn image_drawn_size(render.rect_t rect, f32 scale):(u32, u32) {
    var a = paint_round_half_up(rect.right() * scale) - paint_round_half_up(rect.x * scale)
    if a < 0.0 { a = 0.0 }
    var b = paint_round_half_up(rect.bottom() * scale) - paint_round_half_up(rect.y * scale)
    if b < 0.0 { b = 0.0 }
    return (a as u32, b as u32)
}
