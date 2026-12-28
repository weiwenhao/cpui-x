mod core

import cpui.render as render

// Port of the pure state/style/metrics/algorithms of
// crates/cpui/src/ui/{combobox,select,tabs,pagination}.rs.
// Value types are ints (option values / indices); -1 stands for Option::None.

// ---------------- Shared choice navigation ----------------

// ---------------- Tabs ----------------

pub fn ui_tabs_line():f32 { return 2.0 }
pub fn ui_tabs_close_size():f32 { return 18.0 }
pub fn ui_tabs_close_gap():f32 { return 3.0 }

pub fn ui_tabs_pad(bool line):f32 {
    if line { return 0.0 }
    return 3.0
}

pub fn ui_tabs_inset(theme_t t, bool line):f32 {
    if line { return t.spacing * 1.5 }
    return 0.0
}

pub fn ui_tabs_strip_style(theme_t t, bool line, f32 ring, bool disabled):style_t {
    var s = style_stack().h_px(t.control_height)
    if line {
        s = s.rounded(t.radius_sm)
    } else {
        s = s.bg(t.muted).rounded(t.radius)
    }
    return s.focus_ring(t, ring).dimmed(t, disabled)
}

pub fn ui_tabs_view_style(theme_t t, bool line, bool overflows):style_t {
    var s = style_column().w_fill().h_fill().p(ui_tabs_pad(line)).items_start()
    if line {
        s = s.rounded(t.radius_sm)
    } else {
        s = s.rounded(t.radius)
    }
    s.clip = overflows
    return s
}

pub fn ui_tabs_tab_style(theme_t t, f32 on, f32 hover, bool line, bool slides, bool closable, bool dim):style_t {
    var s = style_row().px(t.spacing * 1.5).center().with_gap(ui_tabs_close_gap())
    if line {
        s = style_column().px(t.spacing * 1.5).pt(ui_tabs_line()).items_center()
    } else if !slides {
        s = s.rounded(t.radius_sm).bg(t.surface.alpha(on))
        if on > 0.0 {
            s = s.with_shadow(4.0, 1.0, t.shadow.alpha(t.shadow.a * on))
        }
    }
    if closable { s = s.pr(5.0) }
    return s.dimmed(t, dim)
}

pub fn ui_tabs_tab_color(theme_t t, f32 on, f32 hover):render.color_t {
    var hovered = t.muted_foreground.mix(t.foreground, hover)
    return hovered.mix(t.foreground, on)
}

pub fn ui_tabs_card_style(theme_t t):style_t {
    return style_default().bg(t.surface).rounded(t.radius_sm).with_shadow(4.0, 1.0, t.shadow)
}

pub fn ui_tabs_line_mark_style(theme_t t, f32 shown):style_t {
    var line = ui_tabs_line()
    return style_default().w_fill().h_px(line).bg(t.foreground.alpha(shown)).rounded(line / 2.0)
}

pub fn ui_tabs_card_mark_style(theme_t t, f32 w, f32 h):style_t {
    return ui_tabs_card_style(t).w_px(w).h_px(h)
}

pub fn ui_tabs_close_style(theme_t t, f32 hover):style_t {
    var size = ui_tabs_close_size()
    return style_row().w_px(size).h_px(size).center().rounded(t.radius_sm).bg(t.foreground.alpha(0.08 * hover))
}

pub fn ui_tabs_close_color(theme_t t, f32 hover):render.color_t {
    return t.muted_foreground.mix(t.foreground, hover)
}

pub fn ui_tabs_close_icon_size(theme_t t):f32 { return t.font_size - 2.0 }

// How far the tab bar scrolls to show the selected tab: once moved or resized
// it stays where the user scrolled it. `by` is added to the offset, clamped at 0.
pub fn ui_tabs_scroll_by(f32 bar_x, f32 bar_w, f32 item_x, f32 item_w, f32 pad):f32 {
    var left = bar_x + pad
    var right = bar_x + bar_w - pad
    var by = item_x + item_w - right
    if by < 0.0 { by = 0.0 }
    var most = item_x - left
    if by > most { by = most }
    return by
}

pub fn ui_tabs_scroll_offset(f32 offset, f32 by):f32 {
    var next = offset + by
    if next < 0.0 { return 0.0 }
    return next
}

// ---------------- Pagination ----------------
