mod core

// Port of crates/cpui/src/ui/popup.rs constants and the dialog/sheet geometry and drawer drag
// that core/ui_dialog.x builds on, and
// popup_button.rs/frame state plus toast.rs timers, stack placement and
// layout. Painting and focus-tree side effects remain with the UI layer.

pub const UI_TOOLTIP_DELAY = 0.1
pub const UI_TOOLTIP_WIDTH = 320.0
pub const UI_TOOLTIP_WARM = 0.5
pub const UI_HOVER_CARD_OPEN = 0.5
pub const UI_HOVER_CARD_CLOSE = 0.3
pub const UI_DIALOG_WIDTH = 512.0
pub const UI_ALERT_WIDTH = 420.0
pub const UI_DIALOG_MARGIN = 16.0
pub const UI_SHEET_W = 384.0
pub const UI_SHEET_H = 320.0
pub const UI_SHEET_GAP = 8.0
pub const UI_SHEET_MARGIN = 48.0
pub const UI_DRAWER_WIDTH = 480.0
pub const UI_DRAWER_HANDLE_W = 36.0
pub const UI_DRAWER_HANDLE_H = 4.0
pub const UI_DRAWER_GRIP = 20.0
pub const UI_DRAWER_DISMISS = 120.0
pub const UI_DIALOG_RISE = 8.0

// Tooltip timing, popup dismissal and toggles, menu_toggle and popup_button are ported in full at
// the Ui level (core/ui_popup.x, core/ui_popup_button.x); the hover card in core/ui_popover.x,
// the dialogs below build on in core/ui_dialog.x.

// ---------------- Dialog / sheet / drawer geometry ----------------

pub fn ui_dialog_panel_width(f32 width, f32 window_w):f32 {
    var w = window_w - (2.0 as f32) * (UI_DIALOG_MARGIN as f32)
    if width < w { w = width }
    if w < (0.0 as f32) { w = 0.0 as f32 }
    return w
}

pub fn ui_dialog_rise_offset(f32 shown):f32 {
    return ((1.0 as f32) - shown) * (UI_DIALOG_RISE as f32)
}

pub fn ui_modal_shadow_alpha(f32 shadow_alpha):f32 {
    var a = shadow_alpha * (2.5 as f32)
    if a > (1.0 as f32) { a = 1.0 as f32 }
    return a
}

pub type ui_sheet_geometry_t = struct {
    f32 w
    f32 h
    f32 offset_x
    f32 offset_y
}

// sheet_panel(): a card floating SHEET_GAP off the edges, sliding in from
// beyond its own edge with shown.
pub fn ui_sheet_geometry(int side, f32 size, f32 window_w, f32 window_h, f32 shown):ui_sheet_geometry_t {
    var away = (1.0 as f32) - shown
    var gap = UI_SHEET_GAP as f32
    if side == SIDE_LEFT || side == SIDE_RIGHT {
        var w = window_w - (UI_SHEET_MARGIN as f32)
        var sz = size
        if sz > w { sz = w }
        if sz < (0.0 as f32) { sz = 0.0 as f32 }
        var x = gap - away * (sz + gap)
        if side != SIDE_LEFT { x = -x }
        var h = window_h - (2.0 as f32) * gap
        if h < (0.0 as f32) { h = 0.0 as f32 }
        return ui_sheet_geometry_t{w: sz, h: h, offset_x: x, offset_y: gap}
    }
    var deep = window_h - (UI_SHEET_MARGIN as f32)
    var sz2 = size
    if sz2 > deep { sz2 = deep }
    if sz2 < (0.0 as f32) { sz2 = 0.0 as f32 }
    var y = gap - away * (sz2 + gap)
    if side != SIDE_TOP { y = -y }
    var w2 = window_w - (2.0 as f32) * gap
    if w2 < (0.0 as f32) { w2 = 0.0 as f32 }
    return ui_sheet_geometry_t{w: w2, h: sz2, offset_x: gap, offset_y: y}
}

pub type ui_drawer_drag_t = struct {
    bool has_from
    f32 from
    f32 down
    f32 height
}

pub type ui_drawer_drag_result_t = struct {
    ui_drawer_drag_t drag
    bool dismissed
    bool settling
}

pub fn ui_drawer_dismiss_threshold(f32 height):f32 {
    var third = height / (3.0 as f32)
    if third < (UI_DRAWER_DISMISS as f32) { return third }
    return UI_DRAWER_DISMISS as f32
}

// Drawer grip drag state: follows the pointer down, clamped at zero; on
// release past min(120, height/3) it closes, otherwise it animates back.
pub fn ui_drawer_drag_step(ui_drawer_drag_t drag, bool open, bool pressed, bool has_y, f32 y, bool released, bool cancel, f32 height):ui_drawer_drag_result_t {
    var d = drag
    if height > (0.0 as f32) { d.height = height }
    var out = ui_drawer_drag_result_t{drag: d}
    if pressed && open {
        if has_y {
            if !d.has_from {
                d.has_from = true
                d.from = y - d.down
            }
            d.down = y - d.from
            if d.down < (0.0 as f32) { d.down = 0.0 as f32 }
        }
        out.drag = d
        return out
    }
    var was_dragging = d.has_from
    d.has_from = false
    var is_released = was_dragging && released && !cancel
    if open && is_released && d.down > ui_drawer_dismiss_threshold(d.height) {
        out.dismissed = true
    } else if open && d.down > (0.0 as f32) {
        out.settling = true
    }
    out.drag = d
    return out
}

// away: how far below its resting place a drawer is, measured from the
// window bottom when it is not measured yet.
pub fn ui_drawer_away(f32 shown, f32 height, f32 down, f32 depth):f32 {
    if height > (0.0 as f32) {
        var rest = height - down
        if rest < (0.0 as f32) { rest = 0.0 as f32 }
        return ((1.0 as f32) - shown) * rest + down
    }
    return depth
}

pub fn ui_drawer_dim(f32 shown, f32 down, f32 height):f32 {
    var h = height
    if h < (1.0 as f32) { h = 1.0 as f32 }
    var fraction = down / h
    if fraction > (1.0 as f32) { fraction = 1.0 as f32 }
    return shown * ((1.0 as f32) - fraction)
}

pub fn ui_drawer_panel_width(f32 width, f32 window_w, f32 pad):f32 {
    var w = window_w - (2.0 as f32) * pad
    if width < w { w = width }
    if w < (0.0 as f32) { w = 0.0 as f32 }
    return w
}
