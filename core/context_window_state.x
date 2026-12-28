mod core

import allocator as ac
import cpui.render as render

// Context's window settings of crates/cpui/src/context/settings.rs and the window state of
// context.rs that window.rs reads and asks for: the insets the root keeps clear (set_insets), where
// the window buttons of an integrated title bar are (set_title_bar_insets), where the window is
// (set_window_position, position_read), whether it is maximized, the window this interface builds
// and the windows open (set_windows), the windows asked to open this frame (open_windows), the
// screens (monitors), and the file dialog asked for (file_dialog). Context::window_focused is kept
// beside the text inputs' caret state (ui_text_input.x).

// FrameOutput::open_windows' (Window, Options).
pub type window_open_t = struct {
    window_t window
    options_t options
}

pub type context_window_state_t = struct {
    // Context::insets: window edge insets (such as the iOS safe area), the root's padding.
    edges_t insets
    // Context::title_bar_insets: integrated title-bar safe-area insets.
    title_bar_insets_t title_bar_insets
    // Context::window_position: where the window is on the screen, if the host tells.
    bool has_window_position
    f32 window_position_x
    f32 window_position_y
    bool window_maximized
    // Context::position_read: whether the app read the window's position since the frame began, so
    // that the host redraws when the window moves.
    bool position_read
    // Context::window and windows: the window being built and the application's open windows.
    window_t window
    vec<window_t> windows
    // Context::open_windows: the windows Ui::open_window asked for this frame.
    vec<window_open_t> open_windows
    // Context::monitors: the screens and their bounds in physical pixels, read once until they
    // change (a OnceCell in Rust); current_monitor is the screen the window is on, in physical
    // pixels. Without a native window both stay unset.
    bool has_native
    bool monitors_read
    vec<monitor_t> monitors
    vec<render.rect_t> monitor_bounds
    bool has_current_monitor
    render.rect_t current_monitor
    // Context::native: the system window while a frame of it is drawn, from which Ui::monitors and
    // window_monitor read the screens.
    bool has_native_window
    platform_native_handle_t native_window
    // Context::file_dialog: the file dialog Ui::show_file_dialog asked for this frame.
    file_dialog_pending_t file_dialog
}

pub fn context_window_state_new():context_window_state_t {
    var windows = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    windows.push(window_main())
    return context_window_state_t{
        window: window_main(),
        windows: windows,
        open_windows: vec<window_open_t>.alloc(&ac.heap, window_open_t{}, 0),
        monitors: vec<monitor_t>.alloc(&ac.heap, monitor_t{}, 0),
        monitor_bounds: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
    }
}

pub fn context_window_state_t.set_insets(*self, edges_t insets):void { self.insets = insets }
pub fn context_window_state_t.set_title_bar_insets(*self, title_bar_insets_t insets):void { self.title_bar_insets = insets }
pub fn context_window_state_t.set_window_position(*self, bool has, f32 x, f32 y):void {
    self.has_window_position = has
    self.window_position_x = x
    self.window_position_y = y
}
pub fn context_window_state_t.window_position(self):(bool, f32, f32) {
    return (self.has_window_position, self.window_position_x, self.window_position_y)
}
pub fn context_window_state_t.set_window_maximized(*self, bool maximized):void { self.window_maximized = maximized }

// Context::set_windows' part: the window built and the windows open.
pub fn context_window_state_t.set_windows(*self, window_t window, vec<window_t> open):void {
    self.window = window
    frame_vec_clear(&self.windows)
    var i = 0
    for i < open.len() {
        self.windows.push(open[i])
        i += 1
    }
}

pub fn context_window_state_t.is_open(*self, window_t window):bool {
    var i = 0
    for i < self.windows.len() {
        if self.windows[i].id == window.id { return true }
        i += 1
    }
    return false
}

// Context::finish_output's part for these: the windows asked to open and the file dialog, taken.
pub fn context_window_state_t.take_into(*self, ptr<frame_output_t> out):void {
    if self.open_windows.len() > 0 {
        // std::mem::take: the output keeps this frame's list, the context starts a new one.
        out.open_windows = self.open_windows
        self.open_windows = vec<window_open_t>.alloc(&ac.heap, window_open_t{}, 0)
    }
    if self.file_dialog.has {
        out.has_file_dialog = true
        out.file_dialog_id = self.file_dialog.id
        out.file_dialog = self.file_dialog.dialog
        self.file_dialog = file_dialog_pending_t{}
    }
}

// ---- impl Context (context/settings.rs) ----

// Context::set_insets: the edges the root keeps clear, such as the iOS safe area or the part of
// the window a keyboard covers. A change brings the focused widget back into view.
pub fn context_core_t.set_insets(*self, edges_t insets):void {
    var was = self.window_state.insets
    var changed = was.left != insets.left || was.right != insets.right || was.top != insets.top || was.bottom != insets.bottom
    if changed && self.focus.focus_set { self.focus.reveal_focus = true }
    self.window_state.set_insets(insets)
}

// Context::set_title_bar_insets: where the window buttons of an integrated title bar are, in
// logical pixels, for Ui::title_bar_insets. Update it when the window resizes or enters full
// screen.
pub fn context_core_t.set_title_bar_insets(*self, title_bar_insets_t insets):void {
    self.window_state.set_title_bar_insets(insets)
}

// Context::set_window_position: where the window is on the screen, which Ui::window_position
// returns: its top left corner in logical pixels, or `has` false if unknown. A host sets it when
// the window opens and whenever it moves.
pub fn context_core_t.set_window_position(*self, bool has, f32 x, f32 y):void {
    self.window_state.set_window_position(has, x, y)
}

// Context::set_window_maximized: whether the window is maximized, which Ui::window_maximized
// returns; false until set. A host sets it when the window opens and whenever it resizes.
pub fn context_core_t.set_window_maximized(*self, bool maximized):void {
    self.window_state.set_window_maximized(maximized)
}

// Context::set_windows: the window of this interface and the application's open windows. New
// interface state belongs to window_main(), the only window open.
pub fn context_core_t.set_windows(*self, window_t window, vec<window_t> open):void {
    self.window_state.set_windows(window, open)
}

// Context::set_monitors: the native window's screens, as platform::monitors reads them, and the
// one the window is on (current_monitor), in physical pixels. The host sets them while a frame of
// a native window is drawn (Context::native), and clears them when the screens change
// (monitors.take()); Ui::monitors is empty without.
pub fn context_core_t.set_monitors(*self, vec<monitor_t> monitors, vec<render.rect_t> physical, bool has_current, render.rect_t current):void {
    var s = &self.window_state
    s.has_native = true
    s.monitors_read = true
    frame_vec_clear(&s.monitors)
    frame_vec_clear(&s.monitor_bounds)
    var i = 0
    for i < monitors.len() {
        s.monitors.push(monitors[i])
        s.monitor_bounds.push(physical[i])
        i += 1
    }
    s.has_current_monitor = has_current
    s.current_monitor = current
}

// Context::native: the system window of the frame being drawn, or none after it.
pub fn context_core_t.set_native_window(*self, bool has, platform_native_handle_t handle):void {
    self.window_state.has_native_window = has && platform_native_handle_valid(handle)
    self.window_state.native_window = handle
}

// window.rs Ui::screens: the screens and their bounds in physical pixels, read from the native
// window once until they change (Context::monitors' get_or_init). False without a window.
pub fn context_window_state_t.screens(*self):bool {
    if self.monitors_read { return self.has_native || self.has_native_window }
    if !self.has_native_window { return false }
    var read = platform_monitors(self.native_window)
    frame_vec_clear(&self.monitors)
    frame_vec_clear(&self.monitor_bounds)
    var found = read[0]
    var bounds = read[1]
    var i = 0
    for i < found.len() {
        self.monitors.push(found[i])
        self.monitor_bounds.push(bounds[i])
        i += 1
    }
    self.monitors_read = true
    return true
}

// Context::monitors.take(): the screens changed, and are read again when next asked for.
pub fn context_core_t.forget_monitors(*self):void {
    self.window_state.monitors_read = false
    frame_vec_clear(&self.window_state.monitors)
    frame_vec_clear(&self.window_state.monitor_bounds)
}

// Context::title_bar_insets and window_position, read by hosts.
pub fn context_core_t.title_bar_insets(*self):title_bar_insets_t {
    return self.window_state.title_bar_insets
}

pub fn context_core_t.insets(*self):edges_t {
    return self.window_state.insets
}

// Context::position_read: whether the interface read the window's position this frame.
pub fn context_core_t.position_read(*self):bool {
    return self.window_state.position_read
}
