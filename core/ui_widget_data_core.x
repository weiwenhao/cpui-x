mod core

import libc
import allocator as ac
import cpui.render as render

// Port of the pure state/style/metrics and small string algorithms of
// crates/cpui/src/ui/{form,description_list,breadcrumb,steps,accordion,
// collapsible,sidebar}.rs. Checkbox state lives in ui_widget_controls.x.

// ---------------- Shared byte-string helpers ----------------
// Nax strings are immutable, so template fills and case folding build a byte
// vector and allocate the result. Case folding is ASCII (CPUI uses Unicode
// lowercase); bytes of other scripts are copied unchanged.

pub fn ui_data_int_text(int n):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 24)
    var v = n
    var neg = false
    if v < 0 { neg = true; v = -v }
    var at = 24
    if v == 0 {
        at = 23
        buf[23] = 48 as u8
    }
    for v > 0 {
        at -= 1
        buf[at] = (48 + (v % 10)) as u8
        v = v / 10
    }
    if neg {
        at -= 1
        buf[at] = 45 as u8
    }
    var nbytes = 24 - at
    var out = string.alloc(&ac.heap, &buf[at] as anyptr, nbytes)
    buf.deinit()
    return out
}

// ---------------- Shared metrics ----------------

pub fn ui_data_item_padding():f32 { return 8.0 }
pub fn ui_data_pi():f32 { return 3.1415927 }
pub fn ui_data_half_pi():f32 { return 1.5707964 }

// ---------------- Description list ----------------

pub fn ui_description_list_style(theme_t t):style_t {
    return style_column().w_fill().with_gap(t.spacing * 1.5)
}

pub fn ui_description_item_style(theme_t t):style_t {
    return style_column().w_fill().with_gap_x(t.spacing * 2.0).with_gap_y(t.spacing * 0.25)
}

pub fn ui_description_value_style():style_t {
    return style_column().w_fill()
}

// Labels can break long words, but keep an em for readable horizontal layout.
pub fn ui_description_term_min_width(f32 content_width, f32 size):f32 {
    if content_width < size { return content_width }
    return size
}

pub fn ui_description_label_color(theme_t t):render.color_t {
    return t.muted_foreground
}

// ---------------- Breadcrumb ----------------

pub fn ui_breadcrumb_part_style(theme_t t, f32 height):style_t {
    return style_row().h_px(height).px(2.0).with_gap(t.spacing * 0.75)
}

pub fn ui_breadcrumb_row_style(theme_t t):style_t {
    return style_row().flex_wrap().items_center().with_gap(t.spacing * 0.5)
}

pub fn ui_breadcrumb_part_height(theme_t t):f32 {
    return ui_size_height(UI_SIZE_SMALL, t)
}

pub fn ui_breadcrumb_link_style(theme_t t, f32 height, f32 ring, bool disabled):style_t {
    return ui_breadcrumb_part_style(t, height).rounded(t.radius_sm).focus_ring(t, ring).dimmed(t, disabled)
}

pub fn ui_breadcrumb_link_color(theme_t t, f32 hover):render.color_t {
    return t.muted_foreground.mix(t.foreground, hover)
}

pub fn ui_breadcrumb_current_color(theme_t t):render.color_t { return t.foreground }

// ---------------- Steps ----------------

pub const STEP_DONE = 0
pub const STEP_CURRENT = 1
pub const STEP_UPCOMING = 2

pub fn ui_step_line_gap():f32 { return 4.0 }

// Where a step stands against the current one (past the last: all done).
pub fn ui_step_state(int index, int current):int {
    if index < current { return STEP_DONE }
    if index == current { return STEP_CURRENT }
    return STEP_UPCOMING
}

pub type step_colors_t = struct {
    bool has_fill
    render.color_t fill
    render.color_t on_fill
    render.color_t name
}

pub fn ui_step_colors(theme_t t, int state, bool failed):step_colors_t {
    if failed {
        return step_colors_t{has_fill: true, fill: t.danger, on_fill: t.danger_foreground, name: t.danger}
    }
    if state == STEP_UPCOMING {
        return step_colors_t{has_fill: false, on_fill: t.muted_foreground, name: t.muted_foreground}
    }
    return step_colors_t{has_fill: true, fill: t.accent, on_fill: t.accent_foreground, name: t.foreground}
}

// The connector before a horizontal step (index > 0).
pub fn ui_step_connector_color(theme_t t, int state):render.color_t {
    if state == STEP_UPCOMING { return t.border }
    return t.accent
}

// The line down to the next step in a vertical list.
pub fn ui_step_vertical_color(theme_t t, int state):render.color_t {
    if state == STEP_DONE { return t.accent }
    return t.border
}

pub fn ui_step_slot_style(theme_t t):style_t {
    return style_row().w_fill().min_w(t.spacing * 2.0).h_px(t.control_height_sm).items_center()
}

pub fn ui_step_rule_style(theme_t t, render.color_t color):style_t {
    return style_default().w_fill().h_px(1.0).bg(color)
}

pub fn ui_step_vertical_rule_style(theme_t t, int state):style_t {
    var size = t.control_height_sm
    var inset = libc.floorf(size / 2.0)
    return style_default().set_absolute().left(inset).top(size + ui_step_line_gap()).bottom(ui_step_line_gap()).w_px(1.0).bg(ui_step_vertical_color(t, state))
}

pub fn ui_step_marker_style(theme_t t, int state, bool failed):style_t {
    var size = t.control_height_sm
    var marker = style_row().size(sizing_fixed(size), sizing_fixed(size)).center().rounded(size / 2.0)
    var colors = ui_step_colors(t, state, failed)
    if colors.has_fill { return marker.bg(colors.fill) }
    return marker.border(1.0, t.border)
}

pub fn ui_step_row_style(theme_t t, bool vertical):style_t {
    var s = style_row().items_start().with_gap(t.spacing)
    if vertical { return s.w_fill() }
    return s
}

pub fn ui_step_text_style(theme_t t, bool vertical):style_t {
    if vertical { return style_column().w_fill().pb(t.spacing * 2.0) }
    return style_column()
}

pub fn ui_step_name_row_style(theme_t t):style_t {
    return style_row().h_px(t.control_height_sm).items_center()
}

pub fn ui_step_glyph_size(theme_t t):f32 { return t.font_size_sm + 2.0 }

// ---------------- Accordion ----------------

pub fn ui_collapsible_reveal():f32 { return 5.0 / 3.0 }
pub fn ui_collapsible_arrow():f32 { return 10.0 }
pub fn ui_collapsible_arrow_gap():f32 { return 6.0 }

// Up/Down move between titles stopping at the ends; Home/End jump. A run of
// keys is applied in order.
pub fn ui_accordion_focus_move(int at, int count, int key):int {
    if count <= 0 { return -1 }
    if key == KEY_UP {
        if at <= 0 { return 0 }
        return at - 1
    }
    if key == KEY_DOWN {
        if at + 1 >= count { return count - 1 }
        return at + 1
    }
    if key == KEY_HOME { return 0 }
    if key == KEY_END { return count - 1 }
    return at
}

pub fn ui_accordion_focus_keys(vec<int> keys, int at, int count):int {
    var to = at
    var i = 0
    for i < keys.len() {
        to = ui_accordion_focus_move(to, count, keys[i])
        i += 1
    }
    return to
}

pub fn ui_accordion_header_outer_style():style_t {
    return style_column().w_fill().py(4.0)
}

pub fn ui_accordion_header_style(theme_t t, f32 hover, f32 ring, bool disabled):style_t {
    return style_item(t, hover).focus_ring(t, ring).dimmed(t, disabled)
}

// Arrow points down while closed and up while open.
pub fn ui_accordion_arrow_angle(f32 turn):f32 {
    return ui_data_half_pi() + turn * ui_data_pi()
}

pub fn ui_accordion_body_style(theme_t t):style_t {
    var e = edges_t{left: ui_data_item_padding(), right: ui_data_item_padding(), top: 0.0, bottom: 10.0}
    return style_column().w_fill().with_gap(t.spacing).with_padding_edges(e)
}

// ---------------- Collapsible ----------------

pub fn ui_collapsible_header_style(theme_t t, f32 hover, f32 ring, bool disabled):style_t {
    return style_item(t, hover).with_gap(ui_collapsible_arrow_gap()).focus_ring(t, ring).dimmed(t, disabled)
}

// Points right at 0 and down at 1.
pub fn ui_collapsible_arrow_angle(f32 turn):f32 {
    return turn * ui_data_half_pi()
}

pub fn ui_collapsible_clip_style(f32 full_height, f32 turn):style_t {
    return style_column().w_fill().h_px(full_height * turn).overflow_hidden()
}

// Body starts under the title, past the arrow.
pub fn ui_collapsible_body_style(theme_t t):style_t {
    return style_column().w_fill().with_gap(t.spacing).pl(ui_data_item_padding() + ui_collapsible_arrow() + ui_collapsible_arrow_gap())
}

// ---------------- Sidebar ----------------

// The lit amount of an item: selected at full, hover at half.
pub fn ui_sidebar_lit(f32 on, f32 hover):f32 {
    var half = hover * 0.5
    if on > half { return on }
    return half
}

pub fn ui_sidebar_item_style(theme_t t, f32 on, f32 hover, f32 ring, bool disabled):style_t {
    return style_item(t, ui_sidebar_lit(on, hover)).focus_ring(t, ring).dimmed(t, disabled)
}

pub fn ui_sidebar_icon_color(theme_t t, f32 on):render.color_t {
    return t.muted_foreground.mix(t.foreground, on)
}

pub fn ui_sidebar_icon_size(theme_t t):f32 { return t.font_size + 2.0 }

pub fn ui_sidebar_label_style():style_t {
    return style_row().w_fill().px(8.0).pt(8.0).pb(4.0)
}
