mod core

import allocator as ac
import cpui.render as render

// Port of crates/cpui/src/window.rs: TitleBarInsets, Monitor, Window, Attention and the Ui
// methods for windows. Ui::close_window, request_close, hide_window, minimize_window and
// focus_window are in app_runner.x; the one-frame window requests (position, size, maximize,
// decorations, click through, attention, badge) in context_window_requests.x; what they read in
// context_window_state.x.

pub type title_bar_insets_t = struct {
    f32 left
    f32 right
    f32 height
}
pub fn title_bar_insets_new(f32 left, f32 right, f32 height):title_bar_insets_t {
    return title_bar_insets_t{left: left, right: right, height: height}
}

pub type monitor_t = struct {
    render.rect_t bounds
    render.rect_t work_area
    f32 scale
    bool primary
}

pub type window_t = struct { u64 id }
pub fn window_main():window_t { return window_t{id: id_root()} }
// Window::named: the window named `key`; the same name is always the same window. Id::ROOT.with
// (("window", key)): each str hashes its bytes, then 0xff.
pub fn window_named(string key):window_t {
    var hasher = render.fx_hasher_t{hash: id_root()}
    var tag = 'window'
    hasher.write(tag.ref(), tag.len())
    hasher.write_u8(255)
    if key.len() > 0 { hasher.write(key.ref(), key.len()) }
    hasher.write_u8(255)
    return window_t{id: hasher.finish()}
}

// Window::named((key, n)): several windows of one kind told apart by number, as
// Window::named(("document", 1)). A tuple hashes its fields in turn: ("window", (key, n)) is the
// str "window", the str `key`, then the number. Every Rust integer type writes a non-negative n as
// the one word n (FxHasher::write_u64, write_u32 and write_usize all add it as a u64); a negative
// one is written as an i64 or isize writes it.
pub fn window_named_n(string key, int n):window_t {
    var hasher = render.fx_hasher_t{hash: id_root()}
    var tag = 'window'
    hasher.write(tag.ref(), tag.len())
    hasher.write_u8(255)
    if key.len() > 0 { hasher.write(key.ref(), key.len()) }
    hasher.write_u8(255)
    hasher.write_u64(n as u64)
    return window_t{id: hasher.finish()}
}

// Window::named(n) for a number alone: ("window", n).
pub fn window_named_int(int n):window_t {
    var hasher = render.fx_hasher_t{hash: id_root()}
    var tag = 'window'
    hasher.write(tag.ref(), tag.len())
    hasher.write_u8(255)
    hasher.write_u64(n as u64)
    return window_t{id: hasher.finish()}
}

// Window's PartialEq.
pub fn window_t.same(self, window_t other):bool {
    return self.id == other.id
}

pub const ATTENTION_INFORMATIONAL = 0
pub const ATTENTION_CRITICAL = 1

// Ui::drag_window: moves the window with the press that is held, once the pointer is further from
// where the press began than a click moves: until then the press is still a click, and from then
// it ends in none. Call it while a widget is pressed. Container::drag_window makes a title bar.
pub fn ui_core_t.drag_window(*self):void {
    self.ctx.move_window_with_press()
}

// ---- impl Ui (window.rs) ----

// Ui::window: the window being built.
pub fn ui_core_t.window(*self):window_t {
    return self.ctx.window_state.window
}

// Ui::open_window: opens `window` after this frame, or raises it if open, showing it if hidden.
// The settings of the window itself in `options` apply to the new window, such as its title, size,
// position and decorations; the theme, appearance, fonts, keymap and locale are shared.
pub fn ui_core_t.open_window(*self, window_t window, options_t options):void {
    self.ctx.window_state.open_windows.push(window_open_t{window: window, options: options})
}

// Ui::is_window_open: whether the window `window` is open.
pub fn ui_core_t.is_window_open(*self, window_t window):bool {
    return self.ctx.window_state.is_open(window)
}

// Ui::title_bar_insets: where the window buttons of an integrated title bar are. All are zero with
// the system title bar and in full screen.
pub fn ui_core_t.title_bar_insets(*self):title_bar_insets_t {
    return self.ctx.window_state.title_bar_insets
}

// Ui::window_position: where the window is on the screen, its top left corner with the title bar,
// in logical pixels; false where the system does not tell (Wayland, the web, mobile, no window).
pub fn ui_core_t.window_position(*self):(bool, f32, f32) {
    self.ctx.window_state.position_read = true
    return self.ctx.window_state.window_position()
}

// Ui::monitors: the screens, the main one among them, read when first asked for and again when
// screens change. Empty where the system does not tell, and without a window.
pub fn ui_core_t.monitors(*self):vec<monitor_t> {
    var s = &self.ctx.window_state
    if !s.screens() { return vec<monitor_t>.alloc(&ac.heap, monitor_t{}, 0) }
    return s.monitors
}

// Ui::window_monitor: the screen the window is on, the one with most of it; false where
// monitors() is empty.
pub fn ui_core_t.window_monitor(*self):(bool, monitor_t) {
    var s = &self.ctx.window_state
    // native.current_monitor(): asked of the window each time.
    if s.has_native_window {
        var current = platform_native_window_current_monitor(s.native_window)
        s.has_current_monitor = current[0]
        s.current_monitor = current[1]
    } else if !s.has_native {
        return (false, monitor_t{})
    }
    if !s.has_current_monitor { return (false, monitor_t{}) }
    if !s.screens() { return (false, monitor_t{}) }
    var bounds = s.current_monitor
    var i = 0
    for i < s.monitor_bounds.len() {
        var b = s.monitor_bounds[i]
        if b.x == bounds.x && b.y == bounds.y && b.w == bounds.w && b.h == bounds.h {
            if i < s.monitors.len() { return (true, s.monitors[i]) }
            return (false, monitor_t{})
        }
        i += 1
    }
    return (false, monitor_t{})
}

// Ui::window_maximized: whether the window is maximized, or on macOS zoomed, so that a title bar of
// the app's own shows its maximize button as a restore button.
pub fn ui_core_t.window_maximized(*self):bool {
    return self.ctx.window_state.window_maximized
}

// Ui::window_focused: whether this window has the keyboard, that is, is the active window.
pub fn ui_core_t.window_focused(*self):bool {
    return self.ctx.window_focused()
}

// Ui::show_window_menu: shows the window's system menu after the frame, its top left corner at
// (x, y) in the window, in logical pixels. Ignored elsewhere than on Windows.
pub fn ui_core_t.show_window_menu(*self, f32 x, f32 y):void {
    self.ctx.has_window_menu = true
    self.ctx.window_menu_x = x
    self.ctx.window_menu_y = y
}
