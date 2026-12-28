mod core

import cpui.render as render

// Port of crates/cpui/src/layout.rs: Place/Side public types and the floating
// placement helpers (float_origin/beside). The Node/Tree flex algorithm follows.

pub const SIDE_TOP = 0
pub const SIDE_RIGHT = 1
pub const SIDE_BOTTOM = 2
pub const SIDE_LEFT = 3

pub const PLACE_BELOW = 0
pub const PLACE_ANCHORED = 1
pub const PLACE_AT = 2
pub const PLACE_CENTER = 3
pub const PLACE_FILL = 4
pub const PLACE_EDGE = 5

pub type place_t = struct {
    render.rect_t anchor
    f32 x
    f32 y
    u8 kind
    u8 side
    u8 align
    // Node::at_pointer: a PLACE_AT that is a point such as the pointer, which the float opens
    // away from when down or right runs short (Tree::open_pointer_float).
    bool pointer
}
pub fn place_below(render.rect_t anchor):place_t { return place_t{kind: PLACE_BELOW, anchor: anchor} }
pub fn place_anchored(render.rect_t anchor, int side, int align):place_t {
    return place_t{kind: PLACE_ANCHORED, anchor: anchor, side: side as u8, align: align as u8}
}
pub fn place_at(f32 x, f32 y):place_t { return place_t{kind: PLACE_AT, x: x, y: y} }
pub fn place_center():place_t { return place_t{kind: PLACE_CENTER} }
pub fn place_fill():place_t { return place_t{kind: PLACE_FILL} }
pub fn place_edge(int side):place_t { return place_t{kind: PLACE_EDGE, side: side as u8} }

pub type layout_point_t = struct {
    f32 x
    f32 y
}

fn layout_float_gap():f32 { return 4.0 }

// layout.rs beside: origin of a float (w, h) on `side` of `anchor`, or on the opposite side when
// only that one has room in `window`. Neither side holding it, the roomier one, which the clamp
// then presses inside.
fn layout_beside(render.rect_t anchor, int side, int align, f32 w, f32 h, render.rect_t window):layout_point_t {
    var along_x = anchor.x
    if align == ALIGN_CENTER { along_x = anchor.x + (anchor.w - w) / 2.0 } else if align == ALIGN_END { along_x = anchor.x + anchor.w - w }
    var along_y = anchor.y
    if align == ALIGN_CENTER { along_y = anchor.y + (anchor.h - h) / 2.0 } else if align == ALIGN_END { along_y = anchor.y + anchor.h - h }
    if side == SIDE_TOP || side == SIDE_BOTTOM {
        var y = layout_across(anchor.y, anchor.bottom(), h, window.y, window.bottom(), side == SIDE_TOP)
        return layout_point_t{x: along_x, y: y}
    }
    var x = layout_across(anchor.x, anchor.right(), w, window.x, window.right(), side == SIDE_LEFT)
    return layout_point_t{x: x, y: along_y}
}

// beside's `across`: `before` the anchor's start if asked and there is room, or after its end.
fn layout_across(f32 start, f32 end, f32 size, f32 low, f32 high, bool before):f32 {
    var room_ahead = start - low
    var room_behind = high - end
    var needed = size + 2.0 * layout_float_gap()
    var fits_ahead = room_ahead >= needed
    var fits_behind = room_behind >= needed
    var ahead = room_ahead > room_behind
    if fits_ahead && fits_behind { ahead = before } else if fits_ahead { ahead = true } else if fits_behind { ahead = false }
    if ahead { return start - layout_float_gap() - size }
    return end + layout_float_gap()
}

// layout.rs float_room: the room a float on `place` may take before it is sized: the taller side
// of its anchor, or the whole window where the place names no side.
pub fn layout_float_room(place_t place, render.rect_t window):f32 {
    var vertical = place.kind == PLACE_BELOW || (place.kind == PLACE_ANCHORED && (place.side == SIDE_TOP || place.side == SIDE_BOTTOM))
    if !vertical { return window.h }
    var above = place.anchor.y - window.y
    var below = window.bottom() - place.anchor.bottom()
    if above > below { return above }
    return below
}

// A menu opens away from its point, up or left when down or right runs short, so the pointer
// stays on the corner it was opened from.
fn layout_flip_at(f32 v, f32 len, f32 start, f32 size):f32 {
    if v + len > start + size - layout_float_gap() && v - len >= start + layout_float_gap() { return v - len }
    return v
}

fn layout_clamp_float(f32 v, f32 len, f32 start, f32 size):f32 {
    var hi = start + size - layout_float_gap() - len
    var vv = v
    if vv > hi { vv = hi }
    var lo = start + layout_float_gap()
    if vv < lo { vv = lo }
    return vv
}

pub fn layout_float_origin(place_t place, render.rect_t rect, f32 dx, f32 dy, render.rect_t window):layout_point_t {
    f32 x = 0.0
    f32 y = 0.0
    if place.kind == PLACE_FILL { return layout_point_t{x: window.x + dx, y: window.y + dy} }
    if place.kind == PLACE_EDGE {
        if place.side == SIDE_RIGHT { x = window.x + window.w - rect.w; y = window.y } else if place.side == SIDE_BOTTOM { x = window.x; y = window.y + window.h - rect.h } else { x = window.x; y = window.y }
        return layout_point_t{x: x + dx, y: y + dy}
    }
    if place.kind == PLACE_AT && place.pointer {
        x = layout_flip_at(place.x, rect.w, window.x, window.w)
        y = layout_flip_at(place.y, rect.h, window.y, window.h)
    } else if place.kind == PLACE_AT { x = place.x; y = place.y } else if place.kind == PLACE_CENTER {
        x = window.x + (window.w - rect.w) / 2.0
        y = window.y + (window.h - rect.h) / 2.0
    } else if place.kind == PLACE_BELOW {
        var p = layout_beside(place.anchor, SIDE_BOTTOM, ALIGN_START, rect.w, rect.h, window)
        x = p.x; y = p.y
    } else {
        var p2 = layout_beside(place.anchor, place.side as int, place.align as int, rect.w, rect.h, window)
        x = p2.x; y = p2.y
    }
    x = layout_clamp_float(x, rect.w, window.x, window.w)
    y = layout_clamp_float(y, rect.h, window.y, window.h)
    return layout_point_t{x: x + dx, y: y + dy}
}
