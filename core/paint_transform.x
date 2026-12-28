mod core

import cpui.render as render

// Port of paint.rs in_place's transformed branch, ring_inside's transformed bounds and
// cpui-render Frame::transformed, for nodes under a Container::scale / translate.

// What Frame::transformed puts back after `paint`.
pub type paint_transform_saved_t = struct {
    f32 scale
    render.rect_t bounds
    render.irect_t limit
    i32 shift_x
    i32 shift_y
}

// in_place for node `i` under a transform: the frame draws at the window scale times the node's,
// moved by the whole physical pixels of the translation and the scroll shift and limited to the
// node's physical clip; `rect` becomes the node's local rect, moved by the fraction of a pixel the
// whole pixels leave, and `clip` the physical clip in local logical pixels.
pub fn paint_transform_enter(ptr<ui_core_t> ui, ptr<render.frame_t> f, int i, ptr<render.rect_t> rect, ptr<render.rect_t> clip):paint_transform_saved_t {
    var saved = paint_transform_saved_t{scale: f.scale, bounds: f.bounds, limit: f.limit, shift_x: f.shift_x, shift_y: f.shift_y}
    var t = (*ui).tree.transforms[i]
    var d = (*ui).tree.drawn[i]
    var w_scale = f.scale
    var eff_scale = w_scale * t.scale
    var tx_px = t.x * w_scale + (d.shift_x as f32)
    var ty_px = t.y * w_scale + (d.shift_y as f32)
    var shift_x = paint_round_half_up(tx_px) as i32
    var shift_y = paint_round_half_up(ty_px) as i32
    var rem_x = (tx_px - (shift_x as f32)) / eff_scale
    var rem_y = (ty_px - (shift_y as f32)) / eff_scale
    var px = (*ui).layout_clips_px[i]
    var node = &(*ui).tree.nodes[i]
    *rect = render.rect_new(d.x + rem_x, d.y + rem_y, node.rect.w, node.rect.h)
    *clip = render.rect_new(((px.x0 - shift_x) as f32) / eff_scale, ((px.y0 - shift_y) as f32) / eff_scale, ((px.x1 - px.x0) as f32) / eff_scale, ((px.y1 - px.y0) as f32) / eff_scale)
    // Frame::transformed
    f.limit = saved.limit.intersect(px)
    f.scale = eff_scale
    f.shift_x = saved.shift_x + shift_x
    f.shift_y = saved.shift_y + shift_y
    f.bounds = render.rect_new(-(f.shift_x as f32) / eff_scale, -(f.shift_y as f32) / eff_scale, (f.canvas.width as f32) / eff_scale, (f.canvas.height as f32) / eff_scale)
    return saved
}

pub fn paint_transform_leave(ptr<render.frame_t> f, paint_transform_saved_t saved):void {
    f.scale = saved.scale
    f.bounds = saved.bounds
    f.limit = saved.limit
    f.shift_x = saved.shift_x
    f.shift_y = saved.shift_y
}

// ring_inside for a node under a transform: where it is laid out and its ring width, in window
// pixels.
pub fn paint_transform_ring_inside(ptr<ui_core_t> ui, int i, render.rect_t window, bool has_parent, render.rect_t parent_clip):bool {
    var node = &(*ui).tree.nodes[i]
    var t = (*ui).tree.transform_of(i)
    var style = node.style
    style.ring_width = style.ring_width * t.scale
    return paint_ring_inside(style, t.rect(node.rect), window, has_parent, parent_clip, node.has_float)
}

// paint_range's walk for a tree with transforms: the next node from `from` on the scan's layer
// that is not transparent, its reach left to context_damage_reach_slow, which maps it to the
// window.
pub fn paint_scan_next_transformed(ptr<ui_core_t> ui, ptr<paint_scan_t> s, ptr<vec<u32>> layers, ptr<vec<f32>> opac, int from):int {
    var i = from
    var n = s.count
    for i < n {
        if (*layers)[i] != s.layer {
            i += 1
            continue
        }
        if (*opac)[i] <= 0.0 {
            if s.skip_subtree != 0 {
                i = (*ui).tree.nodes[i].end as int
            } else {
                i += 1
            }
            continue
        }
        s.slow = 1
        return i
    }
    return n
}
