mod core

import allocator as ac
import cpui.render as render

// Native-window backend boundary, fallback variant for targets without a real
// Nax FFI binding. The Windows implementation is the target variant
// `platform_native.windows.x` and exposes the same core.platform_native_* API.
// (Nax picks `name.<os>.x` / `name.<os>_<arch>.x` variants automatically.)
//
// Everything here is pure state: no OS window is created, and callers can use
// platform_native_available() to know whether a real backend is linked.
//
// macOS remains at this boundary. Nax x-mode can reach AppKit without winit:
//   #linkid dlopen / #linkid dlsym (libSystem, linked by default), or
//   #linkid objc_msgSend with `--ldflags '-framework AppKit -framework CoreGraphics'`.
// A dlsym pointer is wrapped as a two-word Nax function value
// (struct { anyptr env; anyptr addr }) and cast to fn(...):... before calling.
// Needed pieces: NSApplication.sharedApplication / NSWindow
// initWithContentRect:styleMask:backing:defer:, nextEventMatchingMask:, and a
// CoreGraphics/CVDisplayLink present hook. No macOS GUI is opened by this port.

pub const PLATFORM_NATIVE_EVENT_NONE = 0
pub const PLATFORM_NATIVE_EVENT_CLOSE = 1
pub const PLATFORM_NATIVE_EVENT_DESTROY = 2
pub const PLATFORM_NATIVE_EVENT_RESIZE = 3
pub const PLATFORM_NATIVE_EVENT_PAINT = 4
pub const PLATFORM_NATIVE_EVENT_FOCUS = 5
pub const PLATFORM_NATIVE_EVENT_BLUR = 6
pub const PLATFORM_NATIVE_EVENT_KEY_DOWN = 7
pub const PLATFORM_NATIVE_EVENT_KEY_UP = 8
pub const PLATFORM_NATIVE_EVENT_CHAR = 9
pub const PLATFORM_NATIVE_EVENT_MOUSE_MOVE = 10
pub const PLATFORM_NATIVE_EVENT_MOUSE_DOWN = 11
pub const PLATFORM_NATIVE_EVENT_MOUSE_UP = 12
pub const PLATFORM_NATIVE_EVENT_WHEEL = 13
pub const PLATFORM_NATIVE_EVENT_DPI_CHANGED = 14
pub const PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN = 15
pub const PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP = 16
pub const PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN = 17
pub const PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP = 18
pub const PLATFORM_NATIVE_EVENT_MOUSE_BACK = 19
pub const PLATFORM_NATIVE_EVENT_MOUSE_FORWARD = 20
pub const PLATFORM_NATIVE_EVENT_WHEEL_X = 21
pub const PLATFORM_NATIVE_EVENT_MOUSE_LEAVE = 22
// A file dialog closed (view.rs Event::FileDialog): a = 1 with its paths (none if cancelled), 0 if it
// could not be shown; wparam = the request it answers. The paths are taken with
// platform_native_file_dialog_paths.
pub const PLATFORM_NATIVE_EVENT_FILE_DIALOG = 23
// The screens were connected, removed or rearranged, or their work areas changed (Event::Screens),
// once platform_native_watch_screens asked.
pub const PLATFORM_NATIVE_EVENT_SCREENS = 24
// A key pressed with the modifier keys held (view.rs key: Input::push_shortcut): a = the key, a
// KEY_* when b = 1 (a named key), else the character's code point; wparam = the modifiers
// (PLATFORM_MOD_*).
pub const PLATFORM_NATIVE_EVENT_SHORTCUT = 25
// A trackpad pinch (WindowEvent::PinchGesture): lparam = the bits of the f64 delta.
pub const PLATFORM_NATIVE_EVENT_PINCH = 26
// The input method's composition changed (Ime::Preedit): read it with platform_native_preedit.
pub const PLATFORM_NATIVE_EVENT_PREEDIT = 27
// The window moved (WindowEvent::Moved).
pub const PLATFORM_NATIVE_EVENT_MOVED = 28
// The window became fully invisible or visible again (WindowEvent::Occluded): a = 1 if occluded.
pub const PLATFORM_NATIVE_EVENT_OCCLUDED = 29
// The user quit the application (runner.rs Event::Quit).
pub const PLATFORM_NATIVE_EVENT_QUIT = 30
// The user opened the application again while it runs (Event::Reopen).
pub const PLATFORM_NATIVE_EVENT_REOPEN = 31
pub const PLATFORM_MOD_CMD = 1
pub const PLATFORM_MOD_CTRL = 2
pub const PLATFORM_MOD_ALT = 4
pub const PLATFORM_MOD_SHIFT = 8
// The shortcut's Command is Apple's (platform::apple_keys).
pub const PLATFORM_MOD_APPLE = 16

// One queued window event, flattened from the WndProc message:
//   RESIZE: a = client width, b = client height
//   DPI_CHANGED: a = new dpi
//   MOUSE_*: a = x, b = y
//   WHEEL: a = signed wheel delta
//   KEY_*/CHAR: a = virtual key / code unit, b = repeat count
pub type platform_native_event_t = struct {
    int kind
    i32 a
    i32 b
    u64 wparam
    i64 lparam
    // The window the event is for (the handle's id), 0 for the application or unknown.
    u64 window
}

pub type platform_native_window_info_t = struct {
    i32 width
    i32 height
    i32 x
    i32 y
    bool visible
}

pub type platform_native_surface_t = struct {
    bool ok
    anyptr dc
    i32 x
    i32 y
    i32 width
    i32 height
}

pub fn platform_native_available():bool { return false }
pub fn platform_native_backend_name():string { return 'none' }

// The phase bits of a WHEEL event's wparam, above Win32's key-state bits: winit's TouchPhase Started, Ended and Cancelled.
pub const PLATFORM_WHEEL_STARTED = 0x100000000
pub const PLATFORM_WHEEL_ENDED = 0x200000000
pub const PLATFORM_WHEEL_CANCELLED = 0x400000000

// platform.rs wheel_step elsewhere: three lines a notch.
pub fn platform_native_wheel_step(f32 char, f32 line, f32 page_x, f32 page_y):(f32, f32) {
    return platform_wheel_step(PLATFORM_LINUX, char, line, page_x, page_y, false, 0.0, false, 0.0, false, 0.0)
}

// platform.rs wheel_notches: a notch is a whole line; parts of one scroll as they come.
pub fn platform_native_wheel_notches(f32 x, f32 y):bool {
    return platform_wheel_notches(PLATFORM_LINUX, x, y)
}

pub fn platform_native_window_create(i32 width, i32 height, bool visible):platform_native_window_t {
    return platform_native_window_t{status: PLATFORM_NATIVE_UNAVAILABLE, handle: platform_native_handle_none()}
}

// The window takes its style after it is made.
pub fn platform_native_window_create_styled(i32 width, i32 height, bool visible, bool decorations, bool resizable):platform_native_window_t {
    return platform_native_window_create(width, height, visible)
}

pub fn platform_native_window_destroy(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_valid(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_show(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_hide(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_title(platform_native_handle_t h, string title):bool { return false }
pub fn platform_native_window_set_position(platform_native_handle_t h, i32 x, i32 y):bool { return false }
pub fn platform_native_window_resize(platform_native_handle_t h, i32 width, i32 height):bool { return false }
pub fn platform_native_window_invalidate(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_post(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):bool { return false }
pub fn platform_native_window_send(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):i64 { return 0 }

pub fn platform_native_window_rect(platform_native_handle_t h):platform_native_window_info_t {
    return platform_native_window_info_t{}
}

pub fn platform_native_pump():int { return 0 }
pub fn platform_native_events_pending():int { return 0 }
pub fn platform_native_poll_event():platform_native_event_t {
    return platform_native_event_t{}
}

pub fn platform_native_surface_acquire(platform_native_handle_t h):platform_native_surface_t {
    return platform_native_surface_t{}
}

pub fn platform_native_surface_release(platform_native_handle_t h, platform_native_surface_t surface):bool {
    return false
}

pub fn platform_native_surface_present_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):bool {
    return false
}

pub type platform_native_canvas_t = struct {
    bool ok
    int index
    anyptr base
    int stride
    bool kept
}

// Frames are drawn into the renderer's own pixels here and presented with platform_native_surface_present_bgra.
pub const PLATFORM_NATIVE_LENDS = false

pub fn platform_native_present_begin(platform_native_handle_t h, i32 width, i32 height):platform_native_canvas_t {
    return platform_native_canvas_t{}
}

pub fn platform_native_present_end(platform_native_handle_t h, int index):bool {
    return false
}

pub fn platform_native_surface_read_pixel(platform_native_handle_t h, i32 x, i32 y):u32 {
    return 0 as u32
}

pub fn platform_native_surface_present_memory_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):u32 {
    return 0xFFFFFFFF as u32
}

pub fn platform_native_test_post_mouse_move(i32 x, i32 y):bool { return false }
pub fn platform_native_test_post_key(i32 keycode, i32 flags, string chars):bool { return false }
pub fn platform_native_test_post_keycode(i32 keycode, i32 key_down):bool { return false }

pub fn platform_native_wait_events(i32 timeout_ms):int { return 0 }

pub fn platform_native_clipboard_text():(bool, string) {
    return (false, '')
}

pub fn platform_native_set_clipboard_text(string text):bool { return false }

pub fn platform_native_clipboard_image():clipboard_image_result_t {
    return clipboard_image_result_t{image: clipboard_image_empty()}
}

pub fn platform_native_set_clipboard_image(clipboard_image_t image):bool { return false }

pub fn platform_native_window_set_resizable(platform_native_handle_t h, bool resizable):bool { return false }
pub fn platform_native_window_set_decorations(platform_native_handle_t h, bool decorations):bool { return false }
pub fn platform_native_window_flags(platform_native_handle_t h):int { return 0 }
pub fn platform_native_window_set_min_size(platform_native_handle_t h, i32 width, i32 height):bool { return false }
pub fn platform_native_window_set_max_size(platform_native_handle_t h, i32 width, i32 height):bool { return false }
pub fn platform_native_window_size_limits(platform_native_handle_t h):(i32, i32, i32, i32) { return (0, 0, 0, 0) }
pub fn platform_native_window_set_maximized(platform_native_handle_t h, bool maximized):bool { return false }
pub fn platform_native_window_is_maximized(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_minimized(platform_native_handle_t h, bool minimized):bool { return false }
pub fn platform_native_window_is_minimized(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_fullscreen(platform_native_handle_t h, bool fullscreen):bool { return false }
pub fn platform_native_window_is_fullscreen(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_always_on_top(platform_native_handle_t h, bool top):bool { return false }
pub fn platform_native_window_is_always_on_top(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_click_through(platform_native_handle_t h, bool through):bool { return false }
pub fn platform_native_window_is_click_through(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_title_visible(platform_native_handle_t h, bool visible):bool { return false }
pub fn platform_native_window_title_visible(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_titlebar_transparent(platform_native_handle_t h, bool transparent):bool { return false }
pub fn platform_native_window_titlebar_transparent(platform_native_handle_t h):bool { return false }

// The calls of View::frame and Runner::create beyond size and state (cursor, attention, badge,
// window drag, title bar double click, window menu, attributes, appearance, screens, file
// dialogs): no window here, so nothing to do, and no screens.
pub fn platform_native_window_set_cursor(platform_native_handle_t h, int icon):bool { return false }
pub fn platform_native_window_cursor(platform_native_handle_t h):int { return CURSOR_DEFAULT }
pub fn platform_native_test_reset_cursor_rects(platform_native_handle_t h):bool { return false }
pub fn platform_native_test_cursor_is(platform_native_handle_t h, int icon):bool { return false }
pub fn platform_native_request_attention(platform_native_handle_t h, bool has, int attention):bool { return false }
pub fn platform_native_attention_calls():int { return 0 }
pub fn platform_native_set_badge(bool has, string text, render.color_t fill, render.color_t ink):bool { return false }
pub fn platform_native_badge():(bool, string) { return (false, '') }
pub fn platform_native_window_drag(platform_native_handle_t h):bool { return false }
pub fn platform_native_title_bar_double_click_action():int { return PLATFORM_DOUBLE_CLICK_ZOOM }
pub fn platform_native_window_show_menu(platform_native_handle_t h, i32 x, i32 y):bool { return false }
pub fn platform_native_window_title(platform_native_handle_t h):string { return '' }
pub fn platform_native_window_outer_rect(platform_native_handle_t h):platform_native_window_info_t {
    return platform_native_window_info_t{}
}
pub fn platform_native_window_center(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_transparent(platform_native_handle_t h, bool transparent):bool { return false }
pub fn platform_native_window_is_opaque(platform_native_handle_t h):bool { return true }
pub fn platform_native_window_set_has_shadow(platform_native_handle_t h, bool shadow):bool { return false }
pub fn platform_native_window_has_shadow(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_fullsize_content(platform_native_handle_t h, bool fullsize):bool { return false }
pub fn platform_native_window_fullsize_content(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_theme(platform_native_handle_t h, int appearance):bool { return false }
pub fn platform_native_system_dark(platform_native_handle_t h):bool { return false }
pub fn platform_native_text_scale(platform_native_handle_t h):f32 { return 1.0 }
pub fn platform_native_window_scale(platform_native_handle_t h):f32 { return 0.0 }
pub fn platform_native_window_has_focus(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_show_focused(platform_native_handle_t h, bool focused):bool { return false }
pub fn platform_native_window_set_skip_taskbar(platform_native_handle_t h, bool skip):bool { return false }
pub fn platform_native_set_app_id(string id):bool { return false }
pub fn platform_native_window_set_icon(platform_native_handle_t h, bitmap_t icon):bool { return false }

pub fn platform_native_monitors(platform_native_handle_t h):vec<platform_native_monitor_t> {
    return vec<platform_native_monitor_t>.alloc(&ac.heap, platform_native_monitor_t{}, 0)
}

pub fn platform_native_window_current_monitor(platform_native_handle_t h):(bool, render.rect_t) {
    return (false, render.rect_t{})
}

// Without a backend a file dialog cannot be shown; there is no window to ask for one either.
pub fn platform_native_show_file_dialog(platform_native_handle_t h, u64 request, file_dialog_t dialog):bool { return false }
pub fn platform_native_file_dialog_paths(u64 request):vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}
pub fn platform_native_test_file_dialog_answer(bool ok, vec<string> paths):void {
}
pub fn platform_native_test_file_dialog_panel(file_dialog_t dialog):platform_native_panel_info_t {
    return platform_native_panel_info_t{}
}

pub fn platform_native_watch_screens():bool { return false }
pub fn platform_native_test_post_screens_changed():bool { return false }

// DropTarget (Windows and macOS): no window here, so no drops.
pub fn platform_native_attach_drops(platform_native_handle_t h):bool { return false }
pub fn platform_native_take_drops(platform_native_handle_t h):(bool, platform_drops_t) { return (false, platform_drops_new()) }
pub fn platform_native_detach_drops(platform_native_handle_t h):void {}

// Window::set_ime_allowed and set_ime_cursor_area; the macOS backend implements them.
pub fn platform_native_set_ime(platform_native_handle_t h, bool allowed, bool has_area, render.rect_t area):bool { return false }
// The input method's composition (Ime::Preedit); none here.
pub fn platform_native_preedit():(string, bool, int, int) { return ('', false, 0, 0) }

// Renderer purgeability: Apple platforms only.
pub fn platform_native_present_purgeable_at(platform_native_handle_t h):(bool, f64) { return (false, 0.0) }
pub fn platform_native_present_make_idle_purgeable(platform_native_handle_t h):void {
}
pub fn platform_native_present_set_foreground(platform_native_handle_t h, bool foreground):void {
}
pub fn platform_native_present_set_occluded(platform_native_handle_t h, bool occluded):bool { return false }
pub fn platform_native_present_take_reclaimed(platform_native_handle_t h):u32 { return 0 as u32 }

// Child windows, minimizing and the application's events: macOS only.
pub fn platform_native_window_add_child(platform_native_handle_t parent, platform_native_handle_t child):bool { return false }
pub fn platform_native_window_remove_from_parent(platform_native_handle_t h):void {
}
pub fn platform_native_window_without_minimize(platform_native_handle_t h):void {
}
pub fn platform_native_window_minimize(platform_native_handle_t h):bool { return platform_native_window_set_minimized(h, true) }
pub fn platform_native_handle_app_events():void {
}
pub fn platform_native_test_quit_requested():bool { return false }
pub fn platform_native_test_reopen():void {
}
pub fn platform_native_test_close_button(platform_native_handle_t h):bool { return false }
