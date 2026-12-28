mod core

// Constants of crates/cpui/src/ui/menu.rs, and the top-level menu cycling of menu_bar.rs that
// skips disabled titles (MenuBar::children's `next`), used by core/ui_menu.x and
// core/ui_menu_bar.x.

pub const UI_MENU_MIN_WIDTH = 192.0
pub const UI_MENU_SHORTCUT_GAP = 16.0
pub const UI_MENU_CHECK_W = 10.0
pub const UI_MENU_CHECK_H = 8.0
pub const UI_MENU_SWITCH_DELAY = 0.3

// ---------------- Menu bar ----------------

// MenuBar::children Left/Right cycling: the nearest enabled top-level menu in
// that direction, using the disabled bit mask of titles; stays put if none.
pub fn ui_menu_bar_next(int from, int count, bool back, u64 disabled):int {
    if count <= 1 { return from }
    var n = 1
    for n < count {
        var i = (from + n) % count
        if back { i = (from + count - n) % count }
        var enabled = true
        if i < 64 && ((disabled >> (i as u64)) & 1) != 0 { enabled = false }
        if enabled { return i }
        n += 1
    }
    return from
}

// scope.open is only kept when it names a menu that was declared this pass.
pub fn ui_menu_bar_finish_open(int open, int count):int {
    if open < 0 || open >= count { return -1 }
    return open
}
