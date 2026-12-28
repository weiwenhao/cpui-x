mod core

import libc
import cpui.render as render

// Port of the pure widget state and style resolution in
// crates/cpui/src/ui/{button,checkbox,switch,toggle}.rs plus the
// ui.rs separator rules and shared container style recipes.

// ---------------- Button ----------------

pub const BUTTON_PRIMARY = 0
pub const BUTTON_SECONDARY = 1
pub const BUTTON_OUTLINE = 2
pub const BUTTON_GHOST = 3
pub const BUTTON_DANGER = 4
pub const BUTTON_LINK = 5

pub type button_state_t = struct {
    int variant
    int size
    sizing_t width
    bool has_icon
    bool has_icon_end
    bool icon_only
    bool loading
    bool disabled
    bool disabled_by_parent
    bool focusable_when_disabled
}

pub fn button_state_new():button_state_t {
    return button_state_t{variant: BUTTON_SECONDARY, size: UI_SIZE_MEDIUM, width: sizing_fit()}
}

pub fn ui_button_focus_only(button_state_t b):bool {
    return b.disabled && !b.disabled_by_parent && b.focusable_when_disabled
}

pub type button_colors_t = struct {
    render.color_t bg
    render.color_t over
    render.color_t down
    render.color_t text
    bool has_border
    render.color_t border
}

fn ui_button_colors_ref(int variant, ptr<theme_t> t, f32 hover):button_colors_t {
    if variant == BUTTON_PRIMARY {
        return button_colors_t{bg: t.accent, over: t.accent_hover, down: t.accent_active, text: t.accent_foreground}
    }
    if variant == BUTTON_DANGER {
        return button_colors_t{bg: t.danger, over: t.danger_hover, down: t.danger_active, text: t.danger_foreground}
    }
    if variant == BUTTON_SECONDARY {
        return button_colors_t{bg: t.secondary, over: t.secondary.mix(t.secondary_foreground, 0.05), down: t.secondary.mix(t.secondary_foreground, 0.1), text: t.secondary_foreground}
    }
    if variant == BUTTON_OUTLINE {
        return button_colors_t{bg: t.surface, over: t.muted, down: t.muted.mix(t.foreground, 0.06), text: t.foreground, has_border: true, border: t.border_strong}
    }
    if variant == BUTTON_GHOST {
        return button_colors_t{bg: t.muted.alpha(0.0), over: t.muted, down: t.muted.mix(t.foreground, 0.06), text: t.foreground}
    }
    return button_colors_t{bg: t.muted.alpha(0.0), over: t.muted.alpha(0.0), down: t.muted.alpha(0.0), text: t.accent.mix(t.accent_hover, hover)}
}

fn ui_button_fill_style(ptr<style_t> s, ptr<button_state_t> b, ptr<theme_t> t, ptr<button_colors_t> colors, bool pressed, f32 hover, f32 ring):void {
    var background = colors.bg
    if pressed { background = colors.down } else if hover > 0.0 as f32 { background = colors.bg.mix(colors.over, hover) }
    var height = t.control_height_lg
    var px = t.spacing * (2.25 as f32)
    if b.size == UI_SIZE_SMALL {
        height = t.control_height_sm
        px = t.spacing * (1.25 as f32)
    } else if b.size == UI_SIZE_MEDIUM {
        height = t.control_height
        px = t.spacing * (1.75 as f32)
    }
    if b.variant == BUTTON_LINK { px = 2.0 as f32 }
    s.direction = DIRECTION_ROW
    s.cross = ALIGN_CENTER
    s.width = b.width
    s.height = sizing_t{kind: SIZING_FIXED, value: height}
    s.padding.left = px
    s.padding.right = px
    s.radius = render.corners_t{top_left: t.radius, top_right: t.radius, bottom_right: t.radius, bottom_left: t.radius}
    s.has_background = true
    s.background = background
    s.main = ALIGN_CENTER
    if colors.has_border {
        s.has_border = true
        s.border_width = 1.0 as f32
        s.border_color = colors.border
    }
    if b.disabled && !b.loading {
        var o = t.disabled_opacity
        if o < 0.0 as f32 { o = 0.0 as f32 }
        if o > 1.0 as f32 { o = 1.0 as f32 }
        s.opacity = o
    }
    if ring > 0.0 as f32 {
        s.has_ring = true
        s.ring_width = 3.0 as f32
        s.ring_color = render.color_t{r: t.ring.r, g: t.ring.g, b: t.ring.b, a: t.ring.a * ring}
    }
    // button.rs: icon_only once it has an icon or a spinner.
    if b.icon_only && (b.has_icon || b.loading) {
        s.width = sizing_t{kind: SIZING_FIXED, value: height}
        s.padding = edges_t{}
    } else if b.loading || b.has_icon || b.has_icon_end {
        s.gap = t.spacing * (0.75 as f32)
    }
}

// ---------------- Checkbox ----------------

pub type checkbox_state_t = struct {
    bool checked
    bool indeterminate
}

pub type checkbox_frame_t = struct {
    bool checked
    bool changed
    bool mixed
    bool filled
}

// clicked/activated is one bool: both take the same toggle branch in show().
pub fn ui_checkbox_interact(checkbox_state_t s, bool activated):checkbox_frame_t {
    var checked = s.checked
    var changed = false
    if activated {
        checked = s.indeterminate || !s.checked
        changed = true
    }
    var mixed = s.indeterminate && !changed
    return checkbox_frame_t{checked: checked, changed: changed, mixed: mixed, filled: checked || mixed}
}

// ---------------- Switch ----------------

pub fn ui_switch_track_width():f32 { return 36.0 }
pub fn ui_switch_track_height():f32 { return 20.0 }
pub fn ui_switch_label_gap():f32 { return 8.0 }

// target_min(): non-finite and negative lengths remove the minimum.
pub fn ui_switch_target_min(f32 px):f32 {
    if !float_finite(px) { return 0.0 }
    if px < 0.0 { return 0.0 }
    return px
}

pub fn ui_switch_thumb_color(theme_t t, f32 on):render.color_t {
    if on >= 1.0 { return t.accent_foreground }
    return t.switch_thumb_off.mix(t.accent_foreground, on)
}

pub fn ui_switch_style(theme_t t, f32 min_width, f32 min_height, bool has_label, bool disabled):style_t {
    var s = style_row().with_gap(ui_switch_label_gap()).min_w(min_width).min_h(min_height).dimmed(t, disabled)
    // The empty label's usual gap must not offset the track in a wider target.
    if !has_label && min_width > ui_switch_track_width() + ui_switch_label_gap() {
        s = s.with_gap(0.0).justify_center()
    }
    return s
}

// A positive min target redirects the focus ring from the row to the track.
pub fn ui_switch_focus_on_track(f32 min_width, f32 min_height):bool {
    return min_width > 0.0 || min_height > 0.0
}

// ---------------- Toggle ----------------

pub fn ui_toggle_inset():f32 { return 3.0 }

pub type toggle_state_t = struct {
    int size
    bool outline
    bool has_icon
    bool icon_only
    bool inside
}

pub fn toggle_state_new():toggle_state_t {
    return toggle_state_t{size: UI_SIZE_MEDIUM}
}

pub fn ui_toggle_icon_only(toggle_state_t s):bool {
    return s.icon_only && s.has_icon
}

pub fn ui_toggle_background(theme_t t, bool pressed, f32 hover):render.color_t {
    var rest = t.muted.alpha(hover)
    if pressed { return rest.mix(t.secondary, 1.0) }
    return rest
}

pub fn ui_toggle_style(toggle_state_t s, theme_t t, bool pressed, f32 hover, f32 ring, bool disabled):style_t {
    var background = ui_toggle_background(t, pressed, hover)
    var height = ui_size_height(s.size, t)
    var px = ui_size_padding(s.size, t) * 10.0 / 14.0
    var out = style_row().px(px).with_gap(t.spacing * 0.75).bg(background).center()
    if s.inside {
        out = out.h_fill().rounded(t.radius_sm)
    } else {
        out = out.h_px(height).rounded(t.radius)
    }
    if ui_toggle_icon_only(s) {
        var side = height
        if s.inside { side = height - 2.0 * ui_toggle_inset() }
        out = out.w_px(side).p(0.0)
    }
    if s.outline && !s.inside { out = out.border(1.0, t.border_strong) }
    out = out.focus_ring(t, ring).dimmed(t, disabled)
    return out
}

// ---------------- Separator ----------------

// ---------------- Shared container styles ----------------

pub fn ui_card_style(theme_t t):style_t {
    return style_column().w_fill().p(t.spacing * 2.0).with_gap(t.spacing * 1.5).bg(t.surface).border(1.0, t.border).rounded(t.radius_lg).with_shadow(12.0, 2.0, t.shadow)
}

pub fn ui_skeleton_strength(theme_t t, f32 elapsed):f32 {
    if t.motion_enabled(MOTION_EFFECT_FEEDBACK) { return 0.75 + 0.25 * libc.cosf(elapsed * (3.1415927 as f32)) }
    return 1.0
}

pub fn ui_skeleton_style(theme_t t, f32 strength, f32 line):style_t {
    var color = t.secondary.alpha(t.secondary.a * strength)
    return style_default().w_fill().h_px(line).rounded(t.radius).bg(color)
}
