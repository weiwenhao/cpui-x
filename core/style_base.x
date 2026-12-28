mod core

import cpui.render as render

// Port of crates/cpui/src/style.rs primitive types (first batch). CPUI enums
// with payloads (Sizing) are tagged structs; field Options are explicit
// has_* flags / a bool.

pub const SIZING_FIT = 0
pub const SIZING_GROW = 1
pub const SIZING_FIXED = 2
pub const SIZING_PERCENT = 3
// No byte between the fields: a style is compared as bytes with the one before (same_inputs in ui_tree_reuse.x).
pub type sizing_t = struct {
    u32 kind
    f32 value
}
pub fn sizing_fit():sizing_t { return sizing_t{kind: SIZING_FIT} }
pub fn sizing_grow(f32 weight):sizing_t { return sizing_t{kind: SIZING_GROW, value: weight} }
pub fn sizing_fixed(f32 px):sizing_t { return sizing_t{kind: SIZING_FIXED, value: px} }
pub fn sizing_percent(f32 p):sizing_t { return sizing_t{kind: SIZING_PERCENT, value: p} }
pub fn sizing_fill():sizing_t { return sizing_grow(1.0) }

pub const DIRECTION_ROW = 0
pub const DIRECTION_COLUMN = 1
pub const DIRECTION_STACK = 2

pub const ALIGN_START = 0
pub const ALIGN_CENTER = 1
pub const ALIGN_END = 2
pub const ALIGN_BETWEEN = 3
pub const ALIGN_STRETCH = 4
pub const ALIGN_BASELINE = 5
pub const ALIGN_AROUND = 6
pub const ALIGN_EVENLY = 7

pub type edges_t = struct {
    f32 left
    f32 right
    f32 top
    f32 bottom
}
pub fn edges_all(f32 v):edges_t { return edges_t{left: v, right: v, top: v, bottom: v} }
pub fn edges_xy(f32 x, f32 y):edges_t { return edges_t{left: x, right: x, top: y, bottom: y} }

pub type inset_t = struct {
    f32 left
    f32 right
    f32 top
    f32 bottom
    bool has_left
    bool has_right
    bool has_top
    bool has_bottom
}

pub type shadow_t = struct {
    f32 blur
    f32 offset
    render.color_t color
}

pub type box_shadow_t = struct {
    f32 blur
    f32 offset_x
    f32 offset_y
    f32 spread
    render.color_t color
}
pub fn box_shadow_new(f32 blur, render.color_t color):box_shadow_t {
    return box_shadow_t{blur: blur, color: color}
}
pub fn box_shadow_t.with_offset(self, f32 x, f32 y):box_shadow_t {
    var b = self
    b.offset_x = x
    b.offset_y = y
    return b
}
pub fn box_shadow_t.with_spread(self, f32 distance):box_shadow_t {
    var b = self
    b.spread = distance
    return b
}

pub const BORDER_SOLID = 0
pub const BORDER_DASHED = 1
pub const BORDER_DOTTED = 2
