mod core

// What the windows of every system tell and are told in: the events, the modifier keys, the types of the calls
// platform_native_*.

// For platform_native_window_set_position on Wayland: in the middle of the screen, across or down.
pub const PLATFORM_CENTERED = -2147483648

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
// Another program copied something, once platform_native_watch_clipboard asked. Linux only.
pub const PLATFORM_NATIVE_EVENT_CLIPBOARD = 32
// A window of another program came, went or got the keyboard, once platform_native_watch_toplevels asked. Linux only.
pub const PLATFORM_NATIVE_EVENT_TOPLEVELS = 33
// The desktop became dark or light, or its text size changed (WindowEvent::ThemeChanged). Linux only.
pub const PLATFORM_NATIVE_EVENT_SETTINGS = 34
// The screen can take the next frame of an animation (view.rs request_tick), once platform_native_window_set_animating asked.
pub const PLATFORM_NATIVE_EVENT_FRAME = 35

// What is called instead while the program waits for events, with its state and the window: platform_native_on_refresh. Returns
// whether the wait has to end.
pub type platform_native_refresh_fn_t = fn(anyptr, u64):bool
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
