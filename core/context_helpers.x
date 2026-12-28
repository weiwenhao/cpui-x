mod core

import libc
import cpui.render as render

// Port of context.rs bottom helpers: exact_scale, across, scroll_px.
pub fn context_exact_scale(f32 scale):bool {
    if scale <= (0.0 as f32) { return false }
    var e = libc.roundf(libc.log2f(scale))
    var p = libc.powf(2.0 as f32, e)
    return scale == p
}

// Id::with("across"): Rust str Hash writes the bytes and the 0xff terminator.
pub fn context_across(u64 id):u64 {
    [u8; 7] buf = [97, 99, 114, 111, 115, 115, 255]
    return id_with_bytes(id, &buf[0] as anyptr, 7)
}

// ui/scroll.rs::thumb_id: Id::with("thumb"), the scrollbar thumb of scroll area `id`.
pub fn context_scroll_thumb(u64 id):u64 {
    [u8; 6] buf = [116, 104, 117, 109, 98, 255]
    return id_with_bytes(id, &buf[0] as anyptr, 6)
}

pub fn context_scroll_px(f32 offset, f32 scale):i32 {
    return paint_round_half_up(offset * scale) as i32
}

pub type hit_t = struct {
    u64 id
    render.rect_t rect
    u16 layer
}
pub type hit_option_t = struct {
    bool ok
    u64 id
    u16 layer
}

// context/pointer.rs::topmost_at — hit at (x,y): higher layer wins, later declaration ties.
pub fn context_topmost_at(vec<hit_t> hits, f32 x, f32 y):hit_option_t {
    var best = hit_option_t{}
    var i = 0
    for i < hits.len() {
        var h = &hits[i]
        if h.rect.contains(x, y) && (!best.ok || h.layer >= best.layer) {
            best = hit_option_t{ok: true, id: h.id, layer: h.layer}
        }
        i += 1
    }
    return best
}
