mod core

import libc
import allocator as ac
import cpui.render as render

// macOS native-window backend (Nax darwin target variant).
//
// Uses only libSystem's dlopen/dlsym (linked by default; no --ldflags needed)
// to load AppKit and reach the Objective-C runtime. Objective-C calls go
// through objc_msgSend; Nax function values are {env, addr} closures, so a
// resolved dlsym pointer is wrapped in that struct and cast to an fn type.
// NSWindow is created hidden (not ordered on screen) unless `visible` is set.
//
// Frames are presented as present/apple.rs does: an IOSurface shown by a CALayer sublayer.

#linkid dlopen
fn mac_dlopen(anyptr path, i32 mode):anyptr

#linkid dlsym
fn mac_dlsym(anyptr handle, anyptr name):anyptr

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
// The user quit the application (runner.rs Event::Quit, from the Dock or the system).
pub const PLATFORM_NATIVE_EVENT_QUIT = 30
// The user opened the application again while it runs (Event::Reopen, the Dock icon clicked).
pub const PLATFORM_NATIVE_EVENT_REOPEN = 31
pub const PLATFORM_MOD_CMD = 1
pub const PLATFORM_MOD_CTRL = 2
pub const PLATFORM_MOD_ALT = 4
pub const PLATFORM_MOD_SHIFT = 8
// The shortcut's Command is Apple's (platform::apple_keys).
pub const PLATFORM_MOD_APPLE = 16

pub type platform_native_event_t = struct {
    int kind
    i32 a
    i32 b
    u64 wparam
    i64 lparam
    // The window the event is for (winit's WindowId: the handle's id), 0 for the application.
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

// A function value as nax lays it out (n_fn_t): the code address first, then
// the captures, of which these calls have none.
type mac_closure_t = struct {
    anyptr addr
    anyptr env
}

// The pixels of a frame of a window to be drawn, 0xAARRGGBB, `stride` a row: the memory of its surface `index`, which `kept`
// what was drawn there last.
pub type platform_native_canvas_t = struct {
    bool ok
    int index
    anyptr base
    int stride
    bool kept
}

type mac_rect_t = struct {
    f64 x
    f64 y
    f64 w
    f64 h
}

type mac_point_t = struct {
    f64 x
    f64 y
}

type mac_get_class_fn_t = fn(anyptr):anyptr
type mac_sel_fn_t = fn(anyptr):anyptr
type mac_send_obj_fn_t = fn(anyptr, anyptr):anyptr
type mac_send_u64_fn_t = fn(anyptr, anyptr):u64
type mac_send_void0_fn_t = fn(anyptr, anyptr):void
type mac_send_obj1_fn_t = fn(anyptr, anyptr, anyptr):anyptr
type mac_send_void1_fn_t = fn(anyptr, anyptr, anyptr):void
type mac_send_init_fn_t = fn(anyptr, anyptr, f64, f64, f64, f64, u64, u64, i32):anyptr
type mac_send_size_fn_t = fn(anyptr, anyptr, f64, f64):void
type mac_send_rect_fn_t = fn(anyptr, anyptr):mac_rect_t
type mac_send_bool_fn_t = fn(anyptr, anyptr, i32):void
type mac_send_point_fn_t = fn(anyptr, anyptr):mac_point_t
type mac_send_f64_fn_t = fn(anyptr, anyptr):f64
type mac_send_index_fn_t = fn(anyptr, anyptr, u64):u64
type mac_send_next_fn_t = fn(anyptr, anyptr, u64, anyptr, anyptr, i32):anyptr
type mac_send_post_fn_t = fn(anyptr, anyptr, anyptr, i32):void
type mac_send_mouse_fn_t = fn(anyptr, anyptr, u64, f64, f64, u64, f64, i64, anyptr, i64, i64, f32):anyptr
type mac_send_key_fn_t = fn(anyptr, anyptr, u64, f64, f64, u64, f64, i64, anyptr, anyptr, anyptr, i32, i32):anyptr
type mac_send_other_fn_t = fn(anyptr, anyptr, u64, f64, f64, u64, f64, i64, anyptr, i32, i64, i64):anyptr
type mac_cg_key_fn_t = fn(anyptr, u16, i32):anyptr
type mac_send_date_fn_t = fn(anyptr, anyptr, f64):anyptr
type mac_send_obj2_bool_fn_t = fn(anyptr, anyptr, anyptr, anyptr):i32
type mac_send_obj_index_void_fn_t = fn(anyptr, anyptr, anyptr, i64):void
type mac_send_obj1_bool_fn_t = fn(anyptr, anyptr, anyptr):i32
type mac_send_data_fn_t = fn(anyptr, anyptr, anyptr, u64):anyptr
type mac_send_type_props_fn_t = fn(anyptr, anyptr, u64, anyptr):anyptr
type mac_send_u64_void_fn_t = fn(anyptr, anyptr, u64):void
type mac_send_size_get_fn_t = fn(anyptr, anyptr):mac_size_t

type mac_size_t = struct {
    f64 w
    f64 h
}

u64 g_mac_appkit_raw = 0
u64 g_mac_get_class_raw = 0
u64 g_mac_sel_register_raw = 0
u64 g_mac_msg_send_raw = 0
u64 g_mac_cg_key_raw = 0
int g_mac_init_state = 0

u64 g_mac_nsapp_raw = 0

[u64; 32] g_mac_live_windows = []
int g_mac_live_count = 0
// What mac_check_window last told of each live window: whether key (-1 unknown) and its scale.
[int; 32] g_mac_live_key = []
[f32; 32] g_mac_live_scale = []
// The window the events being pushed are for.
u64 g_mac_event_window = 0
[u64; 128] g_mac_q_window = []

[u32; 128] g_mac_q_kind = []
[u64; 128] g_mac_q_wparam = []
[i64; 128] g_mac_q_lparam = []
[i32; 128] g_mac_q_a = []
[i32; 128] g_mac_q_b = []
int g_mac_q_head = 0
int g_mac_q_tail = 0
int g_mac_q_count = 0
// The loop is in nextEventMatchingMask, waiting for an event of the system.
bool g_mac_waiting = false

fn mac_cstr(string s):anyptr {
    var c = s.to_cstr()
    return c as anyptr
}

fn mac_init():bool {
    if g_mac_init_state == 1 { return true }
    if g_mac_init_state == -1 { return false }
    var appkit = mac_dlopen(mac_cstr('/System/Library/Frameworks/AppKit.framework/AppKit'), 2)
    if appkit == (0 as anyptr) {
        g_mac_init_state = -1
        return false
    }
    g_mac_appkit_raw = appkit as u64
    var gc = mac_dlsym(-2 as anyptr, mac_cstr('objc_getClass'))
    var sr = mac_dlsym(-2 as anyptr, mac_cstr('sel_registerName'))
    var ms = mac_dlsym(-2 as anyptr, mac_cstr('objc_msgSend'))
    if gc == (0 as anyptr) || sr == (0 as anyptr) || ms == (0 as anyptr) {
        g_mac_init_state = -1
        return false
    }
    g_mac_get_class_raw = gc as u64
    g_mac_sel_register_raw = sr as u64
    g_mac_msg_send_raw = ms as u64
    var cgk = mac_dlsym(-2 as anyptr, mac_cstr('CGEventCreateKeyboardEvent'))
    if cgk != (0 as anyptr) { g_mac_cg_key_raw = cgk as u64 }
    g_mac_init_state = 1
    return true
}

fn mac_get_class(string name):anyptr {
    var c = mac_closure_t{addr: g_mac_get_class_raw as anyptr}
    var f = (&c as anyptr) as mac_get_class_fn_t
    return f(mac_cstr(name))
}

fn mac_sel(string name):anyptr {
    var c = mac_closure_t{addr: g_mac_sel_register_raw as anyptr}
    var f = (&c as anyptr) as mac_sel_fn_t
    return f(mac_cstr(name))
}

fn mac_send_obj(anyptr obj, anyptr sel):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_obj_fn_t
    return f(obj, sel)
}

fn mac_send_u64(anyptr obj, anyptr sel):u64 {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_u64_fn_t
    return f(obj, sel)
}

fn mac_send_void0(anyptr obj, anyptr sel):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_void0_fn_t
    f(obj, sel)
}

fn mac_send_obj1(anyptr obj, anyptr sel, anyptr arg):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_obj1_fn_t
    return f(obj, sel, arg)
}

fn mac_send_void1(anyptr obj, anyptr sel, anyptr arg):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_void1_fn_t
    f(obj, sel, arg)
}

fn mac_send_init_window(anyptr obj, anyptr sel, f64 x, f64 y, f64 w, f64 h, u64 style, u64 backing, i32 deferred):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_init_fn_t
    return f(obj, sel, x, y, w, h, style, backing, deferred)
}

fn mac_send_size_void(anyptr obj, anyptr sel, f64 w, f64 h):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_size_fn_t
    f(obj, sel, w, h)
}

fn mac_send_rect(anyptr obj, anyptr sel):mac_rect_t {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_rect_fn_t
    return f(obj, sel)
}

fn mac_send_bool_void(anyptr obj, anyptr sel, i32 value):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_bool_fn_t
    f(obj, sel, value)
}

fn mac_send_point(anyptr obj, anyptr sel):mac_point_t {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_point_fn_t
    return f(obj, sel)
}

fn mac_send_f64(anyptr obj, anyptr sel):f64 {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_f64_fn_t
    return f(obj, sel)
}

fn mac_send_index_u64(anyptr obj, anyptr sel, u64 index):u64 {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_index_fn_t
    return f(obj, sel, index)
}

fn mac_send_next_event(anyptr obj, anyptr sel, u64 mask, anyptr until_date, anyptr mode, i32 dequeue):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_next_fn_t
    return f(obj, sel, mask, until_date, mode, dequeue)
}

fn mac_send_post_event(anyptr obj, anyptr sel, anyptr event, i32 at_start):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_post_fn_t
    f(obj, sel, event, at_start)
}

fn mac_send_mouse_event(anyptr obj, anyptr sel, u64 kind, f64 x, f64 y, u64 flags, f64 time, i64 window_number, anyptr context, i64 event_number, i64 click_count, f32 pressure):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_mouse_fn_t
    return f(obj, sel, kind, x, y, flags, time, window_number, context, event_number, click_count, pressure)
}

fn mac_send_key_event(anyptr obj, anyptr sel, u64 kind, f64 x, f64 y, u64 flags, f64 time, i64 window_number, anyptr context, anyptr chars, anyptr chars_ignoring, i32 is_repeat, i32 key_code):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_key_fn_t
    return f(obj, sel, kind, x, y, flags, time, window_number, context, chars, chars_ignoring, is_repeat, key_code)
}

fn mac_send_date(anyptr obj, anyptr sel, f64 seconds):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_date_fn_t
    return f(obj, sel, seconds)
}

fn mac_send_obj2_bool(anyptr obj, anyptr sel, anyptr a, anyptr b):i32 {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_obj2_bool_fn_t
    return f(obj, sel, a, b)
}

fn mac_send_obj1_bool(anyptr obj, anyptr sel, anyptr a):i32 {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_obj1_bool_fn_t
    return f(obj, sel, a)
}

fn mac_send_data(anyptr obj, anyptr sel, anyptr bytes, u64 length):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_data_fn_t
    return f(obj, sel, bytes, length)
}

fn mac_send_type_props(anyptr obj, anyptr sel, u64 image_type, anyptr props):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_type_props_fn_t
    return f(obj, sel, image_type, props)
}

fn mac_send_u64_void(anyptr obj, anyptr sel, u64 value):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_u64_void_fn_t
    f(obj, sel, value)
}

fn mac_send_size_get(anyptr obj, anyptr sel):mac_size_t {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_size_get_fn_t
    return f(obj, sel)
}

fn mac_register_window(u64 id):bool {
    var i = 0
    for i < g_mac_live_count {
        if g_mac_live_windows[i] == id { return true }
        i += 1
    }
    if g_mac_live_count >= 32 { return false }
    g_mac_live_windows[g_mac_live_count] = id
    g_mac_live_key[g_mac_live_count] = -1
    g_mac_live_scale[g_mac_live_count] = 0.0
    g_mac_live_count += 1
    return true
}

fn mac_unregister_window(u64 id):bool {
    var i = 0
    for i < g_mac_live_count {
        if g_mac_live_windows[i] == id {
            var j = i
            for j < g_mac_live_count - 1 {
                g_mac_live_windows[j] = g_mac_live_windows[j + 1]
                g_mac_live_key[j] = g_mac_live_key[j + 1]
                g_mac_live_scale[j] = g_mac_live_scale[j + 1]
                j += 1
            }
            g_mac_live_count -= 1
            return true
        }
        i += 1
    }
    return false
}

fn mac_window_registered(u64 id):bool {
    if id == 0 { return false }
    var i = 0
    for i < g_mac_live_count {
        if g_mac_live_windows[i] == id { return true }
        i += 1
    }
    return false
}

fn mac_nswindow(platform_native_handle_t h):anyptr {
    if h.kind != PLATFORM_HANDLE_APPKIT_WINDOW || h.id == 0 { return 0 as anyptr }
    if !mac_window_registered(h.id) { return 0 as anyptr }
    return h.id as anyptr
}

fn mac_main_screen_height():f64 {
    var screen_cls = mac_get_class('NSScreen')
    if screen_cls == (0 as anyptr) { return 0.0 }
    var screen = mac_send_obj(screen_cls, mac_sel('mainScreen'))
    if screen == (0 as anyptr) { return 0.0 }
    var r = mac_send_rect(screen, mac_sel('frame'))
    return r.h
}

fn mac_shared_app():anyptr {
    if g_mac_nsapp_raw != 0 { return g_mac_nsapp_raw as anyptr }
    if !mac_init() { return 0 as anyptr }
    var cls = mac_get_class('NSApplication')
    if cls == (0 as anyptr) { return 0 as anyptr }
    var app = mac_send_obj(cls, mac_sel('sharedApplication'))
    if app == (0 as anyptr) { return 0 as anyptr }
    g_mac_nsapp_raw = app as u64
    return app
}

fn mac_window_for_number(i64 number):anyptr {
    if number == 0 { return 0 as anyptr }
    var i = 0
    for i < g_mac_live_count {
        var w = g_mac_live_windows[i] as anyptr
        var n = mac_send_u64(w, mac_sel('windowNumber')) as i64
        if n == number { return w }
        i += 1
    }
    return 0 as anyptr
}

fn mac_push_event(int kind, i32 a, i32 b, u64 wparam, i64 lparam):void {
    if g_mac_q_count >= 128 { return }
    var idx = g_mac_q_tail
    g_mac_q_kind[idx] = kind as u32
    g_mac_q_a[idx] = a
    g_mac_q_b[idx] = b
    g_mac_q_wparam[idx] = wparam
    g_mac_q_lparam[idx] = lparam
    g_mac_q_window[idx] = g_mac_event_window
    g_mac_q_tail = (idx + 1) % 128
    g_mac_q_count += 1
    if g_mac_waiting {
        g_mac_waiting = false
        mac_end_wait()
    }
}

// What AppKit tells while the loop waits (text an input method gives by itself, a notification) is no event that ends the wait. As winit
// does to wake its loop, an event that means nothing (NSEventTypeApplicationDefined) is posted.
fn mac_end_wait():void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var make = (&c as anyptr) as mac_send_other_fn_t
    var ev = make(mac_get_class('NSEvent'), mac_sel('otherEventWithType:location:modifierFlags:timestamp:windowNumber:context:subtype:data1:data2:'), 15, 0.0, 0.0, 0, 0.0, 0, 0 as anyptr, 0, 0, 0)
    if ev != (0 as anyptr) { mac_send_post_event(mac_shared_app(), mac_sel('postEvent:atStart:'), ev, 0) }
}

// winit's keyboard.rs: the NamedKey of a macOS virtual key code, as view.rs named_key maps it to
// a KEY_*, or -1 for a key that types a character. Help (114) is Insert, keypad Enter (76) Enter.
fn mac_named_key(i64 code):int {
    if code == 51 { return KEY_BACKSPACE }
    if code == 117 { return KEY_DELETE }
    if code == 114 { return KEY_INSERT }
    if code == 123 { return KEY_LEFT }
    if code == 124 { return KEY_RIGHT }
    if code == 125 { return KEY_DOWN }
    if code == 126 { return KEY_UP }
    if code == 115 { return KEY_HOME }
    if code == 119 { return KEY_END }
    if code == 36 || code == 76 { return KEY_ENTER }
    if code == 48 { return KEY_TAB }
    if code == 49 { return KEY_SPACE }
    if code == 53 { return KEY_ESCAPE }
    if code == 116 { return KEY_PAGE_UP }
    if code == 121 { return KEY_PAGE_DOWN }
    if code == 122 { return KEY_F1 }
    if code == 120 { return KEY_F2 }
    if code == 99 { return KEY_F3 }
    if code == 118 { return KEY_F4 }
    if code == 96 { return KEY_F5 }
    if code == 97 { return KEY_F6 }
    if code == 98 { return KEY_F7 }
    if code == 100 { return KEY_F8 }
    if code == 101 { return KEY_F9 }
    if code == 109 { return KEY_F10 }
    if code == 103 { return KEY_F11 }
    if code == 111 { return KEY_F12 }
    return -1
}

// platform.rs shortcut_char: with Control or Command, a key whose character is not ASCII (a
// Cyrillic or Greek layout) names the Latin letter or digit at its place on a US layout.
fn mac_us_key_char(i64 code):int {
    // kVK_ANSI_*: a s d f h g z x c v _ b q w e r y t 1 2 3 4 6 5 = 9 7 - 8 0 ] o u [ i p _ l j ' k ; \ , / n m
    [i32; 47] us = [97, 115, 100, 102, 104, 103, 122, 120, 99, 118, 0, 98, 113, 119, 101, 114, 121, 116, 49, 50, 51, 52, 54, 53, 0, 57, 55, 0, 56, 48, 0, 111, 117, 0, 105, 112, 0, 108, 106, 0, 107, 0, 0, 0, 0, 110, 109]
    if code < 0 || code >= 47 { return 0 }
    return us[code as int] as int
}

// The modifiers of an NSEvent's modifierFlags: Shift (1 << 17), Control (1 << 18), Option (1 << 19)
// and Command (1 << 20), as winit's ModifiersState and platform::mods read them.
fn mac_mods(u64 flags):u64 {
    u64 m = PLATFORM_MOD_APPLE as u64
    if (flags & 0x100000) != 0 { m = m | (PLATFORM_MOD_CMD as u64) }
    if (flags & 0x40000) != 0 { m = m | (PLATFORM_MOD_CTRL as u64) }
    if (flags & 0x80000) != 0 { m = m | (PLATFORM_MOD_ALT as u64) }
    if (flags & 0x20000) != 0 { m = m | (PLATFORM_MOD_SHIFT as u64) }
    return m
}

// The first UTF-16 code unit of an NSString, 0 when it is empty (a dead key).
fn mac_first_unit(anyptr ns):int {
    if ns == (0 as anyptr) { return 0 }
    if mac_send_u64(ns, mac_sel('length')) == 0 { return 0 }
    return (mac_send_index_u64(ns, mac_sel('characterAtIndex:'), 0 as u64) & 0xFFFF) as int
}

// view.rs key for a keyDown: a named key is a shortcut with the modifiers held; a character key
// is one too, as its character without modifiers (platform::shortcut_key, lowercased), and types
// its text unless Control or Command is held, the shortcut edits or pastes, or the text holds a
// control character. AppKit's function-key characters (U+F700-U+F8FF) are no text.
fn mac_key_down(anyptr ev, u64 flags):void {
    // winit's keyDown: with the IME allowed the event goes to the input method first
    // (interpretKeyEvents); what it composes or commits is the IME's, not the key's.
    var inserted = ''
    var has_inserted = false
    if g_mac_ime_allowed {
        var r = mac_ime_handle(ev)
        if r.taken { return }
        inserted = r.inserted
        has_inserted = r.has_inserted
    }
    var mods = mac_mods(flags)
    var kc = mac_send_u64(ev, mac_sel('keyCode')) as i64
    var named = mac_named_key(kc)
    if named >= 0 {
        mac_push_event(PLATFORM_NATIVE_EVENT_SHORTCUT, named as i32, 1, mods, 0 as i64)
        return
    }
    var command = (mods & ((PLATFORM_MOD_CMD | PLATFORM_MOD_CTRL) as u64)) != 0
    var bare = mac_first_unit(mac_send_obj(ev, mac_sel('charactersIgnoringModifiers')))
    var key = bare
    if key >= 65 && key <= 90 { key += 32 }
    if key >= 0xF700 && key <= 0xF8FF { key = 0 }
    if key > 127 && command {
        var us = mac_us_key_char(kc)
        if us != 0 { key = us }
    }
    if key > 0 {
        mac_push_event(PLATFORM_NATIVE_EVENT_SHORTCUT, key as i32, 0, mods, 0 as i64)
        var m = mods_t{cmd: (mods & (PLATFORM_MOD_CMD as u64)) != 0, ctrl: (mods & (PLATFORM_MOD_CTRL as u64)) != 0, alt: (mods & (PLATFORM_MOD_ALT as u64)) != 0, shift: (mods & (PLATFORM_MOD_SHIFT as u64)) != 0}
        var shortcut = shortcut_t{mods: m, key: keycode_char(key)}
        if shortcut.pastes(true) || shortcut.editing(true) >= 0 { return }
    }
    if command { return }
    // inserted.rs with_inserted_text: the text the input method inserted on the key press (such as
    // Chinese punctuation or full-width letters) replaces the event's, unless it holds a control
    // character.
    if has_inserted && inserted.len() > 0 && !mac_has_control(inserted) {
        mac_push_text_units(mac_ns(inserted))
        return
    }
    var chars = mac_send_obj(ev, mac_sel('characters'))
    if chars == (0 as anyptr) { return }
    var len = mac_send_u64(chars, mac_sel('length'))
    u64 i = 0
    for i < len {
        var cu = (mac_send_index_u64(chars, mac_sel('characterAtIndex:'), i) & 0xFFFF) as i32
        if cu < 32 || cu == 127 || (cu >= 0x80 && cu < 0xA0) || (cu >= 0xF700 && cu <= 0xF8FF) { return }
        i += 1
    }
    i = 0
    for i < len {
        var cu2 = (mac_send_index_u64(chars, mac_sel('characterAtIndex:'), i) & 0xFFFF) as i32
        mac_push_event(PLATFORM_NATIVE_EVENT_CHAR, cu2, 0, 0 as u64, 0 as i64)
        i += 1
    }
}

// ---- The input method (winit appkit view.rs NSTextInputClient, platform/apple/inserted.rs) ----

type mac_ns_range_t = struct {
    u64 location
    u64 length
}

u64 MAC_NS_NOT_FOUND = 0x7fffffffffffffff

// Whether the window takes text (Window::set_ime_allowed), and where the text being composed is,
// in logical pixels from the top left of the content (Window::set_ime_cursor_area).
bool g_mac_ime_allowed = false
bool g_mac_ime_has_area = false
f64 g_mac_ime_x = 0.0
f64 g_mac_ime_y = 0.0
f64 g_mac_ime_w = 0.0
f64 g_mac_ime_h = 0.0
// The marked (composed) text and its selection in UTF-16 units, as setMarkedText: gave them.
bool g_mac_ime_marked = false
u64 g_mac_ime_marked_units = 0
// What the input method did during the key event being handled.
bool g_mac_ime_in_key = false
bool g_mac_ime_composed = false
bool g_mac_ime_has_inserted = false
string g_mac_ime_inserted = ''
// The latest preedit for the event map (Ime::Preedit): text, and the selection as byte offsets.
string g_mac_ime_preedit = ''
bool g_mac_ime_preedit_cursor = false
int g_mac_ime_preedit_start = 0
int g_mac_ime_preedit_end = 0

fn mac_has_control(string s):bool {
    var i = 0
    for i < s.len() {
        var b = s[i] as int
        if b < 32 || b == 127 { return true }
        // U+0080-U+009F in UTF-8: C2 80 .. C2 9F
        if b == 0xC2 && i + 1 < s.len() && (s[i + 1] as int) < 0xA0 { return true }
        i += 1
    }
    return false
}

// Queues the UTF-16 code units of an NSString as CHAR events.
fn mac_push_text_units(anyptr ns):void {
    if ns == (0 as anyptr) { return }
    var len = mac_send_u64(ns, mac_sel('length'))
    u64 i = 0
    for i < len {
        var cu = (mac_send_index_u64(ns, mac_sel('characterAtIndex:'), i) & 0xFFFF) as i32
        mac_push_event(PLATFORM_NATIVE_EVENT_CHAR, cu, 0, 0 as u64, 0 as i64)
        i += 1
    }
}

// The NSString of an NSString or NSAttributedString argument.
fn mac_ime_plain(anyptr text):anyptr {
    if text == (0 as anyptr) { return text }
    var attributed_cls = mac_get_class('NSAttributedString')
    if attributed_cls != (0 as anyptr) && mac_bool(mac_send_obj1_bool(text, mac_sel('isKindOfClass:'), attributed_cls)) {
        return mac_send_obj(text, mac_sel('string'))
    }
    return text
}

// The UTF-8 byte offset of UTF-16 unit `units` of `ns`.
fn mac_utf8_offset(anyptr ns, u64 units):int {
    var len = mac_send_u64(ns, mac_sel('length'))
    var bytes = 0
    u64 i = 0
    for i < units && i < len {
        var cu = (mac_send_index_u64(ns, mac_sel('characterAtIndex:'), i) & 0xFFFF) as int
        if cu < 0x80 {
            bytes += 1
        } else if cu < 0x800 {
            bytes += 2
        } else if cu >= 0xD800 && cu <= 0xDBFF {
            // A surrogate pair is one four-byte character.
            bytes += 4
            i += 1
        } else {
            bytes += 3
        }
        i += 1
    }
    return bytes
}

fn mac_ime_has_marked_text(anyptr view, anyptr cmd):i8 {
    if g_mac_ime_marked { return 1 as i8 }
    return 0 as i8
}

fn mac_ime_marked_range(anyptr view, anyptr cmd):mac_ns_range_t {
    if g_mac_ime_marked { return mac_ns_range_t{location: 0, length: g_mac_ime_marked_units} }
    return mac_ns_range_t{location: MAC_NS_NOT_FOUND, length: 0}
}

fn mac_ime_selected_range(anyptr view, anyptr cmd):mac_ns_range_t {
    return mac_ns_range_t{location: MAC_NS_NOT_FOUND, length: 0}
}

// setMarkedText:selectedRange:replacementRange: Ime::Preedit, the selection made byte offsets;
// empty text ends the composition (Ime::Preedit of nothing).
// The events of a view's callbacks are for its window.
fn mac_events_of_view(anyptr view):void {
    if view == (0 as anyptr) { return }
    g_mac_event_window = mac_send_obj(view, mac_sel('window')) as u64
}

fn mac_ime_set_marked_text(anyptr view, anyptr cmd, anyptr text, mac_ns_range_t selected, mac_ns_range_t replacement):void {
    mac_events_of_view(view)
    var plain = mac_ime_plain(text)
    var units = 0 as u64
    if plain != (0 as anyptr) { units = mac_send_u64(plain, mac_sel('length')) }
    g_mac_ime_marked = units > 0
    g_mac_ime_marked_units = units
    g_mac_ime_composed = true
    g_mac_ime_preedit = mac_rust_string(plain)
    g_mac_ime_preedit_cursor = false
    if plain != (0 as anyptr) && selected.location != MAC_NS_NOT_FOUND {
        g_mac_ime_preedit_cursor = true
        g_mac_ime_preedit_start = mac_utf8_offset(plain, selected.location)
        g_mac_ime_preedit_end = mac_utf8_offset(plain, selected.location + selected.length)
    }
    mac_push_event(PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0 as u64, 0 as i64)
}

// unmarkText: the composition is accepted as it stands (Ime::Commit of the marked text).
fn mac_ime_unmark_text(anyptr view, anyptr cmd):void {
    mac_events_of_view(view)
    if !g_mac_ime_marked { return }
    g_mac_ime_marked = false
    g_mac_ime_marked_units = 0
    var text = g_mac_ime_preedit
    g_mac_ime_preedit = ''
    g_mac_ime_preedit_cursor = false
    mac_push_event(PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0 as u64, 0 as i64)
    mac_push_text_units(mac_ns(text))
}

fn mac_ime_valid_attributes(anyptr view, anyptr cmd):anyptr {
    var cls = mac_get_class('NSArray')
    if cls == (0 as anyptr) { return 0 as anyptr }
    return mac_send_obj(cls, mac_sel('array'))
}

fn mac_ime_attributed_substring(anyptr view, anyptr cmd, mac_ns_range_t range, anyptr actual):anyptr {
    return 0 as anyptr
}

fn mac_ime_character_index(anyptr view, anyptr cmd, f64 x, f64 y):u64 {
    return MAC_NS_NOT_FOUND
}

type mac_send_rect_rect_fn_t = fn(anyptr, anyptr, f64, f64, f64, f64):mac_rect_t

// firstRectForCharacterRange:actualRange: where the candidates go: the area set by
// set_ime_cursor_area, in screen points (bottom-left origin).
fn mac_ime_first_rect(anyptr view, anyptr cmd, mac_ns_range_t range, anyptr actual):mac_rect_t {
    var win = mac_send_obj(view, mac_sel('window'))
    if win == (0 as anyptr) { return mac_rect_t{} }
    var bounds = mac_send_rect(view, mac_sel('bounds'))
    var r = mac_rect_t{x: 0.0, y: bounds.h, w: 0.0, h: 0.0}
    if g_mac_ime_has_area {
        r = mac_rect_t{x: g_mac_ime_x, y: bounds.h - g_mac_ime_y - g_mac_ime_h, w: g_mac_ime_w, h: g_mac_ime_h}
    }
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_rect_rect_fn_t
    return f(win, mac_sel('convertRectToScreen:'), r.x, r.y, r.w, r.h)
}

// insertText:replacementRange: ending a composition, Ime::Commit; inserted without one during a
// key press, the key's text (inserted.rs).
fn mac_ime_insert_text(anyptr view, anyptr cmd, anyptr text, mac_ns_range_t replacement):void {
    mac_events_of_view(view)
    var plain = mac_ime_plain(text)
    if g_mac_ime_marked || !g_mac_ime_in_key {
        g_mac_ime_marked = false
        g_mac_ime_marked_units = 0
        g_mac_ime_preedit = ''
        g_mac_ime_preedit_cursor = false
        g_mac_ime_composed = true
        mac_push_event(PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0 as u64, 0 as i64)
        mac_push_text_units(plain)
        return
    }
    g_mac_ime_has_inserted = true
    g_mac_ime_inserted = mac_rust_string(plain)
}

// doCommandBySelector: the key's own action follows from its event (moveLeft:, insertNewline:);
// NSResponder's would beep.
fn mac_ime_do_command(anyptr view, anyptr cmd, anyptr selector):void {
}

fn mac_ime_add_methods(anyptr cls, mac_add_method_fn_t add_fn):void {
    add_fn(cls, mac_sel('hasMarkedText'), libc.to_cfn(mac_ime_has_marked_text as anyptr), mac_cstr('c@:'))
    add_fn(cls, mac_sel('markedRange'), libc.to_cfn(mac_ime_marked_range as anyptr), mac_cstr('{_NSRange=QQ}@:'))
    add_fn(cls, mac_sel('selectedRange'), libc.to_cfn(mac_ime_selected_range as anyptr), mac_cstr('{_NSRange=QQ}@:'))
    add_fn(cls, mac_sel('setMarkedText:selectedRange:replacementRange:'), libc.to_cfn(mac_ime_set_marked_text as anyptr), mac_cstr('v@:@{_NSRange=QQ}{_NSRange=QQ}'))
    add_fn(cls, mac_sel('unmarkText'), libc.to_cfn(mac_ime_unmark_text as anyptr), mac_cstr('v@:'))
    add_fn(cls, mac_sel('validAttributesForMarkedText'), libc.to_cfn(mac_ime_valid_attributes as anyptr), mac_cstr('@@:'))
    add_fn(cls, mac_sel('attributedSubstringForProposedRange:actualRange:'), libc.to_cfn(mac_ime_attributed_substring as anyptr), mac_cstr('@@:{_NSRange=QQ}^{_NSRange=QQ}'))
    add_fn(cls, mac_sel('insertText:replacementRange:'), libc.to_cfn(mac_ime_insert_text as anyptr), mac_cstr('v@:@{_NSRange=QQ}'))
    add_fn(cls, mac_sel('characterIndexForPoint:'), libc.to_cfn(mac_ime_character_index as anyptr), mac_cstr('Q@:{CGPoint=dd}'))
    add_fn(cls, mac_sel('firstRectForCharacterRange:actualRange:'), libc.to_cfn(mac_ime_first_rect as anyptr), mac_cstr('{CGRect={CGPoint=dd}{CGSize=dd}}@:{_NSRange=QQ}^{_NSRange=QQ}'))
    add_fn(cls, mac_sel('doCommandBySelector:'), libc.to_cfn(mac_ime_do_command as anyptr), mac_cstr('v@::'))
    add_fn(cls, mac_sel('acceptsFirstResponder'), libc.to_cfn(mac_yes as anyptr), mac_cstr('c@:'))
    var get_protocol = mac_sym('objc_getProtocol')
    var add_protocol = mac_sym('class_addProtocol')
    if get_protocol == (0 as anyptr) || add_protocol == (0 as anyptr) { return }
    var gp = mac_closure_t{addr: get_protocol}
    var gp_fn = (&gp as anyptr) as mac_get_class_fn_t
    var protocol = gp_fn(mac_cstr('NSTextInputClient'))
    if protocol == (0 as anyptr) { return }
    var ap = mac_closure_t{addr: add_protocol}
    var ap_fn = (&ap as anyptr) as mac_send_obj2_bool_fn_t
    ap_fn(cls, protocol, 0 as anyptr, 0 as anyptr)
}

type mac_ime_result_t = struct {
    bool taken
    bool has_inserted
    string inserted
}

// winit's keyDown with the IME allowed: the key goes to the input context of the window's content
// view (interpretKeyEvents). It is the IME's when it composed or committed text, or text was being
// composed already; otherwise the key acts, with the text the IME inserted, if any.
fn mac_ime_handle(anyptr ev):mac_ime_result_t {
    var out = mac_ime_result_t{inserted: ''}
    var app = mac_shared_app()
    if app == (0 as anyptr) { return out }
    var wn = mac_send_u64(ev, mac_sel('windowNumber')) as i64
    var win = mac_window_for_number(wn)
    if win == (0 as anyptr) { return out }
    var view = mac_send_obj(win, mac_sel('contentView'))
    if view == (0 as anyptr) { return out }
    var context = mac_send_obj(view, mac_sel('inputContext'))
    if context == (0 as anyptr) { return out }
    var was_marked = g_mac_ime_marked
    g_mac_ime_in_key = true
    g_mac_ime_composed = false
    g_mac_ime_has_inserted = false
    mac_send_obj1_bool(context, mac_sel('handleEvent:'), ev)
    g_mac_ime_in_key = false
    out.taken = was_marked || g_mac_ime_composed
    out.has_inserted = g_mac_ime_has_inserted
    out.inserted = g_mac_ime_inserted
    return out
}

// Window::set_ime_allowed and set_ime_cursor_area: whether the window takes text and where it is
// composed, in logical pixels of the content; disallowed, a composition is dropped
// (discardMarkedText).
pub fn platform_native_set_ime(platform_native_handle_t h, bool allowed, bool has_area, render.rect_t area):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if !allowed && g_mac_ime_allowed && g_mac_ime_marked {
        var view = mac_send_obj(win, mac_sel('contentView'))
        if view != (0 as anyptr) {
            var context = mac_send_obj(view, mac_sel('inputContext'))
            if context != (0 as anyptr) { mac_send_void0(context, mac_sel('discardMarkedText')) }
        }
        g_mac_ime_marked = false
        g_mac_ime_marked_units = 0
        g_mac_ime_preedit = ''
    }
    if allowed && !g_mac_ime_allowed {
        // The content view takes the keys, so that its input context is the active one.
        var cv = mac_send_obj(win, mac_sel('contentView'))
        if cv != (0 as anyptr) { mac_send_obj1(win, mac_sel('makeFirstResponder:'), cv) }
    }
    g_mac_ime_allowed = allowed
    g_mac_ime_has_area = has_area
    if has_area {
        g_mac_ime_x = area.x as f64
        g_mac_ime_y = area.y as f64
        g_mac_ime_w = area.w as f64
        g_mac_ime_h = area.h as f64
    }
    return true
}

// The composition the IME shows (Ime::Preedit): its text, and the selection in it as byte offsets
// when it has one.
pub fn platform_native_preedit():(string, bool, int, int) {
    return (g_mac_ime_preedit, g_mac_ime_preedit_cursor, g_mac_ime_preedit_start, g_mac_ime_preedit_end)
}

// One NSEvent: mapped into the queue, then given to the application as its run loop would
// ([NSApp run] sends each), which activates the app and makes the window key on a click, keeps
// currentEvent for performWindowDragWithEvent: and handles the system's own events. Key events
// are not sent on: the view takes no keys, and the responder chain would beep for each.
fn mac_take_ns_event(anyptr app, anyptr ev):void {
    var t = mac_send_u64(ev, mac_sel('type'))
    mac_handle_ns_event(ev)
    if t != 10 && t != 11 && t != 12 { mac_send_void1(app, mac_sel('sendEvent:'), ev) }
}

fn mac_handle_ns_event(anyptr ev):void {
    var t = mac_send_u64(ev, mac_sel('type')) as i64
    var loc = mac_send_point(ev, mac_sel('locationInWindow'))
    var lx = loc.x as i32
    var ly = loc.y as i32
    var flags = mac_send_u64(ev, mac_sel('modifierFlags'))
    var wn = mac_send_u64(ev, mac_sel('windowNumber')) as i64
    g_mac_event_window = 0
    if wn != 0 {
        var w = mac_window_for_number(wn)
        g_mac_event_window = w as u64
        if w != (0 as anyptr) {
            var cv = mac_send_obj(w, mac_sel('contentView'))
            if cv != (0 as anyptr) {
                var b = mac_send_rect(cv, mac_sel('bounds'))
                ly = (b.h as i32) - ly
            }
        }
    }

    if t == 1 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_DOWN, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == 2 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_UP, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == 3 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == 4 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == 5 || t == 6 || t == 7 || t == 27 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_MOVE, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == 8 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_MOVE, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == 9 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_LEAVE, 0, 0, 0 as u64, 0 as i64)
        return
    }
    if t == 10 {
        mac_key_down(ev, flags)
        return
    }
    // view.rs: releases are not acted on (only Pressed reaches View::key).
    if t == 11 { return }
    if t == 12 {
        var shift_down = false
        if (flags & 0x20000) != 0 { shift_down = true }
        if shift_down {
            mac_push_event(PLATFORM_NATIVE_EVENT_KEY_DOWN, 16, 0, 0 as u64, 0 as i64)
        } else {
            mac_push_event(PLATFORM_NATIVE_EVENT_KEY_UP, 16, 0, 0 as u64, 0 as i64)
        }
        var cmd_down = false
        if (flags & 0x100000) != 0 { cmd_down = true }
        if cmd_down {
            mac_push_event(PLATFORM_NATIVE_EVENT_KEY_DOWN, 17, 0, 0 as u64, 0 as i64)
        } else {
            mac_push_event(PLATFORM_NATIVE_EVENT_KEY_UP, 17, 0, 0 as u64, 0 as i64)
        }
        return
    }
    if t == 22 {
        var precise = false
        if mac_send_u64(ev, mac_sel('hasPreciseScrollingDeltas')) != 0 { precise = true }
        var dy = mac_send_f64(ev, mac_sel('scrollingDeltaY'))
        var dx = mac_send_f64(ev, mac_sel('scrollingDeltaX'))
        i32 ay = 0
        i32 ax = 0
        if precise {
            ay = (dy * 2.0) as i32
            // WHEEL_X carries a as WM_MOUSEHWHEEL does: right is positive, against winit's x.
            ax = (-dx * 2.0) as i32
        } else {
            var ldy = mac_send_f64(ev, mac_sel('deltaY'))
            var ldx = mac_send_f64(ev, mac_sel('deltaX'))
            ay = (ldy * 120.0) as i32
            ax = (-ldx * 120.0) as i32
        }
        u64 wp = 0
        if (flags & 0x40000) != 0 { wp = 8 }
        // A trackpad's pixels (MouseScrollDelta::PixelDelta) are no wheel notches.
        if precise { wp = wp | 16 }
        // winit's TouchPhase of the event: its momentum phase, else its own (NSEventPhase:
        // Began 1, Ended 8, Cancelled 16, MayBegin 32).
        var phase = mac_send_u64(ev, mac_sel('momentumPhase'))
        if phase == 0 { phase = mac_send_u64(ev, mac_sel('phase')) }
        if (phase & 33) != 0 {
            wp = wp | (PLATFORM_WHEEL_STARTED as u64)
        } else if (phase & 8) != 0 {
            wp = wp | (PLATFORM_WHEEL_ENDED as u64)
        } else if (phase & 16) != 0 {
            wp = wp | (PLATFORM_WHEEL_CANCELLED as u64)
        }
        // One MouseWheel event: the vertical part carries its phase, even with no movement.
        if ay != 0 || ax == 0 { mac_push_event(PLATFORM_NATIVE_EVENT_WHEEL, ay, 0, wp, 0 as i64) }
        if ax != 0 {
            var wpx = wp
            if ay != 0 { wpx = wp & (24 as u64) }
            mac_push_event(PLATFORM_NATIVE_EVENT_WHEEL_X, ax, 0, wpx, 0 as i64)
        }
        return
    }
    // NSEventTypeMagnify: winit's PinchGesture, its delta the event's magnification.
    if t == 30 {
        var delta = mac_send_f64(ev, mac_sel('magnification'))
        var bits = *(&delta as anyptr as ptr<i64>)
        mac_push_event(PLATFORM_NATIVE_EVENT_PINCH, 0, 0, 0 as u64, bits)
        return
    }
    if t == 25 {
        var bn = mac_send_u64(ev, mac_sel('buttonNumber')) as i64
        if bn == 3 {
            mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_BACK, lx, ly, 0 as u64, 0 as i64)
        } else if bn == 4 {
            mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_FORWARD, lx, ly, 0 as u64, 0 as i64)
        } else {
            mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN, lx, ly, 0 as u64, 0 as i64)
        }
        return
    }
    if t == 26 {
        var bn2 = mac_send_u64(ev, mac_sel('buttonNumber')) as i64
        if bn2 == 2 {
            mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP, lx, ly, 0 as u64, 0 as i64)
        }
        return
    }
}

pub fn platform_native_available():bool { return mac_init() }
pub fn platform_native_backend_name():string { return 'appkit-dynamic' }

// The phase bits of a WHEEL event's wparam, above Win32's key-state bits: winit's TouchPhase Started, Ended and Cancelled.
pub const PLATFORM_WHEEL_STARTED = 0x100000000
pub const PLATFORM_WHEEL_ENDED = 0x200000000
pub const PLATFORM_WHEEL_CANCELLED = 0x400000000

type mac_cg_source_create_fn_t = fn(i32):anyptr
type mac_cg_pixels_per_line_fn_t = fn(anyptr):f64
type mac_cf_release_fn_t = fn(anyptr):void

f32 g_mac_wheel_line = 0.0

// platform/apple.rs wheel_line: the points a wheel line scrolls, as the system's scroll views do:
// what the system gives a line of a wheel event, 10 by default. Read once.
pub fn platform_wheel_line():f32 {
    if g_mac_wheel_line > 0.0 { return g_mac_wheel_line }
    g_mac_wheel_line = 10.0
    var create = mac_dlsym(-2 as anyptr, mac_cstr('CGEventSourceCreate'))
    var per_line = mac_dlsym(-2 as anyptr, mac_cstr('CGEventSourceGetPixelsPerLine'))
    var release = mac_dlsym(-2 as anyptr, mac_cstr('CFRelease'))
    if create == (0 as anyptr) || per_line == (0 as anyptr) || release == (0 as anyptr) { return g_mac_wheel_line }
    var cc = mac_closure_t{addr: create}
    var create_fn = (&cc as anyptr) as mac_cg_source_create_fn_t
    // kCGEventSourceStateHIDSystemState
    var source = create_fn(1)
    if source == (0 as anyptr) { return g_mac_wheel_line }
    var pc = mac_closure_t{addr: per_line}
    var per_line_fn = (&pc as anyptr) as mac_cg_pixels_per_line_fn_t
    var line = per_line_fn(source)
    var rc = mac_closure_t{addr: release}
    var release_fn = (&rc as anyptr) as mac_cf_release_fn_t
    release_fn(source)
    if line > 0.0 { g_mac_wheel_line = line as f32 }
    return g_mac_wheel_line
}

// platform.rs wheel_step on macOS: the lines macOS counts, already sped up as the wheel turns
// faster, as tall as its own scroll views make them.
pub fn platform_native_wheel_step(f32 char, f32 line, f32 page_x, f32 page_y):(f32, f32) {
    return platform_wheel_step(PLATFORM_MACOS, char, line, page_x, page_y, false, 0.0, false, 0.0, true, platform_wheel_line())
}

// platform.rs wheel_notches: macOS counts a wheel in parts, which glide too.
pub fn platform_native_wheel_notches(f32 x, f32 y):bool {
    return platform_wheel_notches(PLATFORM_MACOS, x, y)
}

pub fn platform_native_window_create(i32 width, i32 height, bool visible):platform_native_window_t {
    return platform_native_window_create_styled(width, height, visible, true, true)
}

// Made with its style, as winit's window is: a title bar with its buttons takes AppKit 15 ms or more,
// also when it is taken away right after.
pub fn platform_native_window_create_styled(i32 width, i32 height, bool visible, bool decorations, bool resizable):platform_native_window_t {
    var result = platform_native_window_t{status: PLATFORM_NATIVE_UNAVAILABLE, handle: platform_native_handle_none()}
    if !mac_init() { return result }
    var app_cls = mac_get_class('NSApplication')
    if app_cls != (0 as anyptr) {
        mac_send_obj(app_cls, mac_sel('sharedApplication'))
    }
    var cls = mac_window_class()
    if cls == (0 as anyptr) { return result }
    var win = mac_send_obj(cls, mac_sel('alloc'))
    if win == (0 as anyptr) { return result }
    u64 style = 0
    if decorations { style = 7 }
    if resizable { style = style | (8 as u64) }
    var created = mac_send_init_window(win, mac_sel('initWithContentRect:styleMask:backing:defer:'), 100.0, 100.0, width as f64, height as f64, style, 2 as u64, 0)
    if created == (0 as anyptr) { return result }
    mac_track_mouse(created)
    // winit's window delegate: the close button asks, and resizes, moves and visibility are told.
    var delegate = mac_window_delegate()
    if delegate != (0 as anyptr) { mac_send_void1(created, mac_sel('setDelegate:'), delegate) }
    // winit's view: the content view takes the keyboard and is the input method's client.
    mac_install_view_class(created)
    if visible {
        mac_launch_app()
        mac_send_void1(created, mac_sel('orderFront:'), 0 as anyptr)
    }
    mac_register_window(created as u64)
    result.status = PLATFORM_NATIVE_OK
    result.handle = platform_native_handle_t{kind: PLATFORM_HANDLE_APPKIT_WINDOW, id: created as u64}
    return result
}

type mac_send_tracking_fn_t = fn(anyptr, anyptr, f64, f64, f64, f64, u64, anyptr, anyptr):anyptr

// winit's window and view: the window reports the pointer moving over it (CursorMoved without a
// button held: setAcceptsMouseMovedEvents), and a tracking area over the content view, kept to its
// visible rect, reports it entering and leaving (CursorEntered, CursorLeft): MouseEnteredAndExited
// (0x1) | ActiveAlways (0x80) | InVisibleRect (0x200).
fn mac_track_mouse(anyptr win):void {
    mac_send_bool_void(win, mac_sel('setAcceptsMouseMovedEvents:'), 1)
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv == (0 as anyptr) { return }
    var cls = mac_get_class('NSTrackingArea')
    if cls == (0 as anyptr) { return }
    var area = mac_send_obj(cls, mac_sel('alloc'))
    if area == (0 as anyptr) { return }
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_tracking_fn_t
    area = f(area, mac_sel('initWithRect:options:owner:userInfo:'), 0.0, 0.0, 0.0, 0.0, 0x281 as u64, cv, 0 as anyptr)
    if area == (0 as anyptr) { return }
    mac_send_void1(cv, mac_sel('addTrackingArea:'), area)
}

pub fn platform_native_window_destroy(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_presenter_forget(h.id)
    mac_send_void0(win, mac_sel('close'))
    mac_unregister_window(h.id)
    mac_forget_cursor(h.id)
    return true
}

pub fn platform_native_window_valid(platform_native_handle_t h):bool {
    if h.kind != PLATFORM_HANDLE_APPKIT_WINDOW { return false }
    if mac_window_registered(h.id) { return true }
    return false
}

pub fn platform_native_window_show(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_launch_app()
    mac_send_void1(win, mac_sel('orderFront:'), 0 as anyptr)
    return true
}

pub fn platform_native_window_hide(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_send_void1(win, mac_sel('orderOut:'), 0 as anyptr)
    return true
}

pub fn platform_native_window_set_title(platform_native_handle_t h, string title):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var str_cls = mac_get_class('NSString')
    if str_cls == (0 as anyptr) { return false }
    var nsstr = mac_send_obj1(str_cls, mac_sel('stringWithUTF8String:'), mac_cstr(title))
    if nsstr == (0 as anyptr) { return false }
    mac_send_void1(win, mac_sel('setTitle:'), nsstr)
    return true
}

pub fn platform_native_window_set_position(platform_native_handle_t h, i32 x, i32 y):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var fr = mac_send_rect(win, mac_sel('frame'))
    f64 top = y as f64
    var screen_h = mac_main_screen_height()
    if screen_h > 0.0 { top = screen_h - (y as f64) - fr.h }
    mac_send_size_void(win, mac_sel('setFrameOrigin:'), x as f64, top)
    return true
}

pub fn platform_native_window_resize(platform_native_handle_t h, i32 width, i32 height):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_send_size_void(win, mac_sel('setContentSize:'), width as f64, height as f64)
    return true
}

pub fn platform_native_window_invalidate(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv == (0 as anyptr) { return false }
    mac_send_bool_void(cv, mac_sel('setNeedsDisplay:'), 1)
    return true
}

pub fn platform_native_window_rect(platform_native_handle_t h):platform_native_window_info_t {
    var out = platform_native_window_info_t{}
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return out }
    var vis = mac_send_u64(win, mac_sel('isVisible'))
    var visible = false
    if vis != 0 { visible = true }
    out.visible = visible
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv != (0 as anyptr) {
        var b = mac_send_rect(cv, mac_sel('bounds'))
        out.width = b.w as i32
        out.height = b.h as i32
    }
    var fr = mac_send_rect(win, mac_sel('frame'))
    var screen_h = mac_main_screen_height()
    out.x = fr.x as i32
    f64 top_y = fr.y
    if screen_h > 0.0 { top_y = screen_h - (fr.y + fr.h) }
    out.y = top_y as i32
    return out
}

pub fn platform_native_window_post(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):bool {
    return false
}

pub fn platform_native_window_send(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):i64 {
    return 0
}

pub fn platform_native_events_pending():int { return g_mac_q_count }

pub fn platform_native_poll_event():platform_native_event_t {
    var out = platform_native_event_t{}
    if g_mac_q_count == 0 { return out }
    var idx = g_mac_q_head
    out.kind = g_mac_q_kind[idx] as int
    out.a = g_mac_q_a[idx]
    out.b = g_mac_q_b[idx]
    out.wparam = g_mac_q_wparam[idx]
    out.lparam = g_mac_q_lparam[idx]
    out.window = g_mac_q_window[idx]
    g_mac_q_head = (idx + 1) % 128
    g_mac_q_count -= 1
    return out
}

// Drain the application's NSEvent queue without blocking (untilDate is
// distantPast, default run-loop mode) and map each event into the normalized
// event queue. Returns how many NSEvents were dequeued.
pub fn platform_native_pump():int {
    if !mac_init() { return 0 }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return 0 }
    mac_file_dialog_pump()
    var date_cls = mac_get_class('NSDate')
    if date_cls == (0 as anyptr) { return 0 }
    var past = mac_send_obj(date_cls, mac_sel('distantPast'))
    if past == (0 as anyptr) { return 0 }
    var str_cls = mac_get_class('NSString')
    if str_cls == (0 as anyptr) { return 0 }
    // NSDefaultRunLoopMode's value: a mode named after the constant has no sources, and the window
    // server never gets the windows.
    var mode = mac_send_obj1(str_cls, mac_sel('stringWithUTF8String:'), mac_cstr('kCFRunLoopDefaultMode'))
    if mode == (0 as anyptr) { return 0 }
    u64 mask = 0
    mask = mask - 1
    var count = 0
    for count < 256 {
        var ev = mac_send_next_event(app, mac_sel('nextEventMatchingMask:untilDate:inMode:dequeue:'), mask, past, mode, 1)
        if ev == (0 as anyptr) { break }
        mac_take_ns_event(app, ev)
        count += 1
    }
    mac_check_window()
    return count
}

pub fn platform_native_surface_acquire(platform_native_handle_t h):platform_native_surface_t {
    return platform_native_surface_t{}
}

pub fn platform_native_surface_release(platform_native_handle_t h, platform_native_surface_t surface):bool {
    return false
}

// Port of cpui-render/src/present/apple.rs: the frame goes into an IOSurface shown by a CALayer
// sublayer of the content view. The renderer draws into the surface itself (0xAARRGGBB, BGRA bytes).

// kCVPixelFormatType_32BGRA, matching a little-endian 0xAARRGGBB.
const MAC_PIXEL_FORMAT_BGRA = 0x42475241
// The compositor may hold the displayed and the queued surface; the third is drawn.
const MAC_MAX_SURFACES = 3
const MAC_MAX_PRESENTERS = 16

type mac_ios_create_fn_t = fn(anyptr):anyptr
type mac_ios_lock_fn_t = fn(anyptr, u32, anyptr):i32
type mac_ios_ptr_fn_t = fn(anyptr):anyptr
type mac_ios_u64_fn_t = fn(anyptr):u64
type mac_ios_set_value_fn_t = fn(anyptr, anyptr, anyptr):void
type mac_ios_purge_fn_t = fn(anyptr, u32, ptr<u32>):i32
type mac_send_i32_obj_fn_t = fn(anyptr, anyptr, i32):anyptr
type mac_send_dict_fn_t = fn(anyptr, anyptr, anyptr, anyptr, u64):anyptr
type mac_send_frame_fn_t = fn(anyptr, anyptr, f64, f64, f64, f64):void
type mac_send_f64_void_fn_t = fn(anyptr, anyptr, f64):void

#linkid usleep
fn mac_usleep(u32 micros):i32

int g_mac_ios_state = 0
u64 g_mac_ios_create = 0
u64 g_mac_ios_lock = 0
u64 g_mac_ios_unlock = 0
u64 g_mac_ios_base = 0
u64 g_mac_ios_row_bytes = 0
u64 g_mac_ios_in_use = 0
u64 g_mac_ios_set_value = 0
u64 g_mac_cf_release = 0
u64 g_mac_ios_set_purgeable = 0

// IOSurfacePurgeabilityState: NonVolatile, Volatile, Empty.
const MAC_PURGEABLE_NON_VOLATILE = 0
const MAC_PURGEABLE_VOLATILE = 1
const MAC_PURGEABLE_EMPTY = 2
// PURGEABLE_IDLE: idle time before surfaces off screen become purgeable, longer than a frame and
// shorter than the caret blink. In Rust the spare has two seconds (SPARE_IDLE), because one that was purged costs a
// frame drawn in full. Only a system short of memory purges, and then one such frame for each blink is little.
const MAC_PURGEABLE_IDLE = 0.1

// Presenter per window: Presenter { layer, surfaces, next, width, height, shown, spare, serial }.
[u64; 16] g_mac_pr_win = []
[u64; 16] g_mac_pr_layer = []
[i32; 16] g_mac_pr_width = []
[i32; 16] g_mac_pr_height = []
[f64; 16] g_mac_pr_scale = []
[int; 16] g_mac_pr_count = []
[int; 16] g_mac_pr_next = []
[int; 16] g_mac_pr_shown = []
[int; 16] g_mac_pr_spare = []
[u64; 16] g_mac_pr_serial = []
// Presenter::idle_since (seconds of monotonic_now_ns; None when not has_idle) and reclaimed.
[bool; 16] g_mac_pr_has_idle = []
[f64; 16] g_mac_pr_idle = []
[u32; 16] g_mac_pr_reclaimed = []
// Presenter::unseen: out of sight since the last frame. The window server then keeps what it had until it shows the window again,
// though of all that only the displayed surface can come on the screen.
[bool; 16] g_mac_pr_unseen = []
int g_mac_pr_n = 0
// Surface k of presenter p at p * MAC_MAX_SURFACES + k: Surface { surface, stride, drawn }.
[u64; 48] g_mac_sf_ref = []
[int; 48] g_mac_sf_stride = []
[u64; 48] g_mac_sf_drawn = []
// Whether it holds what was drawn into it last.
[bool; 48] g_mac_sf_kept = []
[bool; 48] g_mac_sf_purgeable = []

fn mac_ios_init():bool {
    if g_mac_ios_state == 1 { return true }
    if g_mac_ios_state == -1 { return false }
    g_mac_ios_state = -1
    if !mac_init() { return false }
    mac_dlopen(mac_cstr('/System/Library/Frameworks/IOSurface.framework/IOSurface'), 2)
    mac_dlopen(mac_cstr('/System/Library/Frameworks/QuartzCore.framework/QuartzCore'), 2)
    g_mac_ios_create = mac_sym('IOSurfaceCreate') as u64
    g_mac_ios_lock = mac_sym('IOSurfaceLock') as u64
    g_mac_ios_unlock = mac_sym('IOSurfaceUnlock') as u64
    g_mac_ios_base = mac_sym('IOSurfaceGetBaseAddress') as u64
    g_mac_ios_row_bytes = mac_sym('IOSurfaceGetBytesPerRow') as u64
    g_mac_ios_in_use = mac_sym('IOSurfaceIsInUse') as u64
    g_mac_ios_set_value = mac_sym('IOSurfaceSetValue') as u64
    g_mac_cf_release = mac_sym('CFRelease') as u64
    g_mac_ios_set_purgeable = mac_sym('IOSurfaceSetPurgeable') as u64
    if g_mac_ios_create == 0 || g_mac_ios_lock == 0 || g_mac_ios_unlock == 0 || g_mac_ios_base == 0 { return false }
    if g_mac_ios_row_bytes == 0 || g_mac_ios_in_use == 0 || g_mac_ios_set_value == 0 || g_mac_cf_release == 0 { return false }
    if g_mac_ios_set_purgeable == 0 { return false }
    g_mac_ios_state = 1
    return true
}

// A framework's constant object (a CFStringRef global); null when missing.
fn mac_const(string name):anyptr {
    var at = mac_sym(name)
    if at == (0 as anyptr) { return 0 as anyptr }
    return *(at as ptr<anyptr>)
}

fn mac_cf_release(anyptr obj):void {
    if obj == (0 as anyptr) { return }
    var c = mac_closure_t{addr: g_mac_cf_release as anyptr}
    var f = (&c as anyptr) as mac_cf_release_fn_t
    f(obj)
}

fn mac_ios_in_use(anyptr s):bool {
    var c = mac_closure_t{addr: g_mac_ios_in_use as anyptr}
    var f = (&c as anyptr) as mac_ios_u64_fn_t
    return (f(s) & 0xff) != 0
}

fn mac_ios_lock_call(u64 at, anyptr s):i32 {
    var c = mac_closure_t{addr: at as anyptr}
    var f = (&c as anyptr) as mac_ios_lock_fn_t
    return f(s, 0 as u32, 0 as anyptr)
}

// Surface::new: width, height, 4 bytes per element and BGRA, tagged sRGB or wide-gamut displays
// oversaturate it; null if the system cannot allocate it.
fn mac_surface_new(i32 width, i32 height):anyptr {
    var num = mac_get_class('NSNumber')
    var dict_cls = mac_get_class('NSDictionary')
    if num == (0 as anyptr) || dict_cls == (0 as anyptr) { return 0 as anyptr }
    var nc = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var number = (&nc as anyptr) as mac_send_i32_obj_fn_t
    [u64; 4] keys = []
    [u64; 4] values = []
    keys[0] = mac_const('kIOSurfaceWidth') as u64
    keys[1] = mac_const('kIOSurfaceHeight') as u64
    keys[2] = mac_const('kIOSurfaceBytesPerElement') as u64
    keys[3] = mac_const('kIOSurfacePixelFormat') as u64
    var sel = mac_sel('numberWithInt:')
    values[0] = number(num, sel, width) as u64
    values[1] = number(num, sel, height) as u64
    values[2] = number(num, sel, 4) as u64
    values[3] = number(num, sel, MAC_PIXEL_FORMAT_BGRA as i32) as u64
    var i = 0
    for i < 4 {
        if keys[i] == 0 || values[i] == 0 { return 0 as anyptr }
        i += 1
    }
    var dc = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var dict_fn = (&dc as anyptr) as mac_send_dict_fn_t
    var props = dict_fn(dict_cls, mac_sel('dictionaryWithObjects:forKeys:count:'), &values[0] as anyptr, &keys[0] as anyptr, 4 as u64)
    if props == (0 as anyptr) { return 0 as anyptr }
    var cc = mac_closure_t{addr: g_mac_ios_create as anyptr}
    var create = (&cc as anyptr) as mac_ios_create_fn_t
    var surface = create(props)
    if surface == (0 as anyptr) { return 0 as anyptr }
    var space_key = mac_const('kIOSurfaceColorSpace')
    var srgb = mac_const('kCGColorSpaceSRGB')
    if space_key != (0 as anyptr) && srgb != (0 as anyptr) {
        var vc = mac_closure_t{addr: g_mac_ios_set_value as anyptr}
        var set_value = (&vc as anyptr) as mac_ios_set_value_fn_t
        set_value(surface, space_key, srgb)
    }
    return surface
}

fn mac_presenter_find(u64 win):int {
    var p = 0
    for p < g_mac_pr_n {
        if g_mac_pr_win[p] == win { return p }
        p += 1
    }
    return -1
}

fn mac_transaction_begin():void {
    var cls = mac_get_class('CATransaction')
    mac_send_void0(cls, mac_sel('begin'))
    // Disable implicit animations.
    mac_send_bool_void(cls, mac_sel('setDisableActions:'), 1)
}

fn mac_transaction_commit():void {
    mac_send_void0(mac_get_class('CATransaction'), mac_sel('commit'))
}

// Presenter::new: a dedicated sublayer of the view's layer, anchored at the origin, flipped (macOS
// layers have a bottom-left origin), its contents at the top left, opaque unless the window is not.
fn mac_presenter_new(anyptr win):int {
    if g_mac_pr_n >= MAC_MAX_PRESENTERS { return -1 }
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv == (0 as anyptr) { return -1 }
    mac_send_bool_void(cv, mac_sel('setWantsLayer:'), 1)
    var root = mac_send_obj(cv, mac_sel('layer'))
    if root == (0 as anyptr) { return -1 }
    var layer_cls = mac_get_class('CALayer')
    if layer_cls == (0 as anyptr) { return -1 }
    var layer = mac_send_obj(mac_send_obj(layer_cls, mac_sel('alloc')), mac_sel('init'))
    if layer == (0 as anyptr) { return -1 }
    mac_send_size_void(layer, mac_sel('setAnchorPoint:'), 0.0, 0.0)
    mac_send_bool_void(layer, mac_sel('setGeometryFlipped:'), 1)
    var gravity = mac_const('kCAGravityTopLeft')
    if gravity != (0 as anyptr) { mac_send_void1(layer, mac_sel('setContentsGravity:'), gravity) }
    mac_send_bool_void(layer, mac_sel('setOpaque:'), mac_send_u64(win, mac_sel('isOpaque')) as i32 & 0xff)
    mac_send_void1(root, mac_sel('addSublayer:'), layer)
    var p = g_mac_pr_n
    g_mac_pr_n += 1
    g_mac_pr_win[p] = win as u64
    g_mac_pr_layer[p] = layer as u64
    g_mac_pr_width[p] = 0
    g_mac_pr_height[p] = 0
    g_mac_pr_scale[p] = 0.0
    g_mac_pr_count[p] = 0
    g_mac_pr_next[p] = 0
    g_mac_pr_shown[p] = -1
    g_mac_pr_spare[p] = -1
    g_mac_pr_serial[p] = 0
    g_mac_pr_has_idle[p] = false
    g_mac_pr_idle[p] = 0.0
    g_mac_pr_reclaimed[p] = 0
    return p
}

fn mac_now_s():f64 {
    return (monotonic_now_ns() as f64) / 1000000000.0
}

// Surface::set_purgeable: returns whether the content was lost when becoming non-purgeable.
fn mac_surface_set_purgeable(int at, bool purgeable):bool {
    if g_mac_sf_purgeable[at] == purgeable { return false }
    u32 state = MAC_PURGEABLE_NON_VOLATILE as u32
    if purgeable { state = MAC_PURGEABLE_VOLATILE as u32 }
    u32 old = 0
    var c = mac_closure_t{addr: g_mac_ios_set_purgeable as anyptr}
    var f = (&c as anyptr) as mac_ios_purge_fn_t
    f(g_mac_sf_ref[at] as anyptr, state, &old)
    g_mac_sf_purgeable[at] = purgeable
    var lost = !purgeable && old == (MAC_PURGEABLE_EMPTY as u32)
    if lost { g_mac_sf_kept[at] = false }
    return lost
}

fn mac_presenter_clear_surfaces(int p):void {
    var k = 0
    for k < g_mac_pr_count[p] {
        mac_cf_release(g_mac_sf_ref[p * MAC_MAX_SURFACES + k] as anyptr)
        g_mac_sf_ref[p * MAC_MAX_SURFACES + k] = 0
        k += 1
    }
    g_mac_pr_count[p] = 0
    g_mac_pr_next[p] = 0
    g_mac_pr_shown[p] = -1
    g_mac_pr_spare[p] = -1
}

// Presenter::resize: matches the sublayer to the root; a new size discards the surfaces.
fn mac_presenter_resize(int p, i32 width, i32 height, f64 scale):void {
    var layer = g_mac_pr_layer[p] as anyptr
    var w = width
    var h = height
    if w < 1 { w = 1 }
    if h < 1 { h = 1 }
    if w == g_mac_pr_width[p] && h == g_mac_pr_height[p] && scale == g_mac_pr_scale[p] { return }
    mac_transaction_begin()
    var root = mac_send_obj(layer, mac_sel('superlayer'))
    if root != (0 as anyptr) {
        var bounds = mac_send_rect(root, mac_sel('bounds'))
        var fc = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
        var set_frame = (&fc as anyptr) as mac_send_frame_fn_t
        set_frame(layer, mac_sel('setFrame:'), 0.0, 0.0, bounds.w, bounds.h)
    }
    var sc = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var set_scale = (&sc as anyptr) as mac_send_f64_void_fn_t
    set_scale(layer, mac_sel('setContentsScale:'), scale)
    mac_transaction_commit()
    g_mac_pr_scale[p] = scale
    if w != g_mac_pr_width[p] || h != g_mac_pr_height[p] {
        g_mac_pr_width[p] = w
        g_mac_pr_height[p] = h
        mac_presenter_clear_surfaces(p)
    }
}

// Presenter::is_free.
fn mac_presenter_is_free(int p, int k):bool {
    return (g_mac_pr_unseen[p] && g_mac_pr_shown[p] != k) || !mac_ios_in_use(g_mac_sf_ref[p * MAC_MAX_SURFACES + k] as anyptr)
}

fn mac_presenter_all_in_use(int p):bool {
    var k = 0
    for k < g_mac_pr_count[p] {
        if mac_presenter_is_free(p, k) { return false }
        k += 1
    }
    return true
}

// wait_for_free: up to SURFACE_WAIT (4 ms) in steps of 100 µs.
fn mac_presenter_wait_for_free(int p):void {
    var tries = 0
    for tries < 40 && mac_presenter_all_in_use(p) {
        mac_usleep(100 as u32)
        tries += 1
    }
}

// Presenter::acquire: picks a surface, creating or waiting for one; -1 if none can be had. The
// previously displayed one is preferred.
fn mac_presenter_acquire(int p):int {
    if mac_presenter_all_in_use(p) {
        if g_mac_pr_count[p] < MAC_MAX_SURFACES {
            // If allocation fails, wait for an existing surface.
            var s = mac_surface_new(g_mac_pr_width[p], g_mac_pr_height[p])
            if s != (0 as anyptr) {
                var at = p * MAC_MAX_SURFACES + g_mac_pr_count[p]
                g_mac_sf_ref[at] = s as u64
                var rc = mac_closure_t{addr: g_mac_ios_row_bytes as anyptr}
                var row_bytes = (&rc as anyptr) as mac_ios_u64_fn_t
                g_mac_sf_stride[at] = (row_bytes(s) / 4) as int
                g_mac_sf_drawn[at] = 0
                g_mac_sf_kept[at] = false
                g_mac_sf_purgeable[at] = false
                g_mac_pr_count[p] += 1
            } else if g_mac_pr_count[p] == 0 {
                return -1
            } else {
                mac_presenter_wait_for_free(p)
            }
        } else {
            mac_presenter_wait_for_free(p)
        }
    }
    var count = g_mac_pr_count[p]
    var spare = g_mac_pr_spare[p]
    var index = -1
    if spare >= 0 && spare < count && mac_presenter_is_free(p, spare) {
        index = spare
    } else {
        var k = 0
        for k < count {
            var at = (g_mac_pr_next[p] + k) % count
            if mac_presenter_is_free(p, at) {
                index = at
                break
            }
            k += 1
        }
    }
    if index < 0 { return -1 }
    g_mac_pr_next[p] = (index + 1) % count
    return index
}

// A surface whose base address is unusable is dropped; shown and spare follow the indices.
fn mac_presenter_remove(int p, int index):void {
    var base = p * MAC_MAX_SURFACES
    mac_cf_release(g_mac_sf_ref[base + index] as anyptr)
    var k = index
    for k + 1 < g_mac_pr_count[p] {
        g_mac_sf_ref[base + k] = g_mac_sf_ref[base + k + 1]
        g_mac_sf_stride[base + k] = g_mac_sf_stride[base + k + 1]
        g_mac_sf_drawn[base + k] = g_mac_sf_drawn[base + k + 1]
        g_mac_sf_kept[base + k] = g_mac_sf_kept[base + k + 1]
        g_mac_sf_purgeable[base + k] = g_mac_sf_purgeable[base + k + 1]
        k += 1
    }
    g_mac_pr_count[p] -= 1
    var shown = g_mac_pr_shown[p]
    if shown == index { shown = -1 } else if shown > index { shown -= 1 }
    var spare = g_mac_pr_spare[p]
    if spare == index { spare = -1 } else if spare > index { spare -= 1 }
    g_mac_pr_shown[p] = shown
    g_mac_pr_spare[p] = spare
    g_mac_pr_next[p] = 0
}

// Presenter::frame up to `paint`: a free surface, locked until mac_presenter_show shows it; not ok when none can be had
// (all busy, or allocation or locking fails), to retry at the next refresh.
fn mac_presenter_open(int p):platform_native_canvas_t {
    var index = mac_presenter_acquire(p)
    if index < 0 { return platform_native_canvas_t{} }
    var at = p * MAC_MAX_SURFACES + index
    var lost = mac_surface_set_purgeable(at, false)
    if lost { g_mac_pr_reclaimed[p] += 1 }
    var surface = g_mac_sf_ref[at] as anyptr
    // From <mach/kern_return.h>: KERN_SUCCESS is 0.
    if mac_ios_lock_call(g_mac_ios_lock, surface) != 0 {
        mac_presenter_remove(p, index)
        return platform_native_canvas_t{}
    }
    var bc = mac_closure_t{addr: g_mac_ios_base as anyptr}
    var base_fn = (&bc as anyptr) as mac_ios_ptr_fn_t
    return platform_native_canvas_t{ok: true, index: index, base: base_fn(surface), stride: g_mac_sf_stride[at], kept: g_mac_sf_kept[at]}
}

// The rest of Presenter::frame: shows the surface that mac_presenter_open gave.
fn mac_presenter_show(int p, int index):void {
    var at = p * MAC_MAX_SURFACES + index
    var surface = g_mac_sf_ref[at] as anyptr
    mac_ios_lock_call(g_mac_ios_unlock, surface)
    mac_transaction_begin()
    // Setting the same contents object does not refresh, so clear it first.
    var layer = g_mac_pr_layer[p] as anyptr
    mac_send_void1(layer, mac_sel('setContents:'), 0 as anyptr)
    mac_send_void1(layer, mac_sel('setContents:'), surface)
    mac_transaction_commit()
    g_mac_pr_serial[p] += 1
    g_mac_sf_drawn[at] = g_mac_pr_serial[p]
    var shown = g_mac_pr_shown[p]
    if shown == index { shown = -1 }
    g_mac_pr_spare[p] = shown
    g_mac_pr_shown[p] = index
    g_mac_pr_unseen[p] = false
    g_mac_pr_has_idle[p] = true
    g_mac_pr_idle[p] = mac_now_s()
}

// Presenter::set_foreground: going to the background marks idle surfaces purgeable at once.
fn mac_presenter_set_foreground(int p, bool foreground):void {
    if !foreground {
        g_mac_pr_has_idle[p] = false
        mac_presenter_make_idle_purgeable(p)
    }
}

// Presenter::set_occluded: while invisible, the displayed surface is purgeable too; redraw once
// visible. Returns whether its content was lost. Unlike in Rust so are those the window server still
// holds: it can hold the one before the last for as long as the window stays hidden.
fn mac_presenter_set_occluded(int p, bool occluded):bool {
    if occluded {
        g_mac_pr_unseen[p] = true
        g_mac_pr_has_idle[p] = false
        var k = 0
        for k < g_mac_pr_count[p] {
            mac_surface_set_purgeable(p * MAC_MAX_SURFACES + k, true)
            k += 1
        }
        return false
    }
    var shown = g_mac_pr_shown[p]
    if shown < 0 || shown >= g_mac_pr_count[p] { return false }
    return mac_surface_set_purgeable(p * MAC_MAX_SURFACES + shown, false)
}

fn mac_presenter_pending(int p, int k):bool {
    return k != g_mac_pr_shown[p] && !g_mac_sf_purgeable[p * MAC_MAX_SURFACES + k]
}

// Presenter::purgeable_at: when to mark idle surfaces purgeable; (false, _) once all are.
fn mac_presenter_purgeable_at(int p):(bool, f64) {
    var pending = false
    var k = 0
    for k < g_mac_pr_count[p] {
        if mac_presenter_pending(p, k) { pending = true }
        k += 1
    }
    if !pending { return (false, 0.0) }
    if !g_mac_pr_has_idle[p] { return (true, mac_now_s()) }
    return (true, g_mac_pr_idle[p] + MAC_PURGEABLE_IDLE)
}

// Presenter::make_idle_purgeable: marks idle surfaces purgeable after PURGEABLE_IDLE, at once without
// an idle start. Busy ones are retried.
fn mac_presenter_make_idle_purgeable(int p):void {
    var now = mac_now_s()
    if g_mac_pr_has_idle[p] && now - g_mac_pr_idle[p] < MAC_PURGEABLE_IDLE { return }
    g_mac_pr_has_idle[p] = false
    var k = 0
    for k < g_mac_pr_count[p] {
        if mac_presenter_pending(p, k) {
            var at = p * MAC_MAX_SURFACES + k
            if mac_ios_in_use(g_mac_sf_ref[at] as anyptr) {
                g_mac_pr_has_idle[p] = true
                g_mac_pr_idle[p] = now
            } else {
                mac_surface_set_purgeable(at, true)
            }
        }
        k += 1
    }
}

// Presenter::set_transparent: shows the alpha of the frames or covers what is behind the layer.
fn mac_presenter_set_opaque(u64 win, bool opaque):void {
    var p = mac_presenter_find(win)
    if p < 0 { return }
    i32 flag = 0
    if opaque { flag = 1 }
    mac_send_bool_void(g_mac_pr_layer[p] as anyptr, mac_sel('setOpaque:'), flag)
}

// Dropping the Presenter with its window: the surfaces and the sublayer go.
fn mac_presenter_forget(u64 win):void {
    var p = mac_presenter_find(win)
    if p < 0 { return }
    mac_presenter_clear_surfaces(p)
    var layer = g_mac_pr_layer[p] as anyptr
    mac_send_void0(layer, mac_sel('removeFromSuperlayer'))
    mac_send_void0(layer, mac_sel('release'))
    var last = g_mac_pr_n - 1
    if p != last {
        g_mac_pr_win[p] = g_mac_pr_win[last]
        g_mac_pr_layer[p] = g_mac_pr_layer[last]
        g_mac_pr_width[p] = g_mac_pr_width[last]
        g_mac_pr_height[p] = g_mac_pr_height[last]
        g_mac_pr_scale[p] = g_mac_pr_scale[last]
        g_mac_pr_count[p] = g_mac_pr_count[last]
        g_mac_pr_next[p] = g_mac_pr_next[last]
        g_mac_pr_shown[p] = g_mac_pr_shown[last]
        g_mac_pr_spare[p] = g_mac_pr_spare[last]
        g_mac_pr_serial[p] = g_mac_pr_serial[last]
        g_mac_pr_has_idle[p] = g_mac_pr_has_idle[last]
        g_mac_pr_idle[p] = g_mac_pr_idle[last]
        g_mac_pr_reclaimed[p] = g_mac_pr_reclaimed[last]
        g_mac_pr_unseen[p] = g_mac_pr_unseen[last]
        var k = 0
        for k < MAC_MAX_SURFACES {
            g_mac_sf_ref[p * MAC_MAX_SURFACES + k] = g_mac_sf_ref[last * MAC_MAX_SURFACES + k]
            g_mac_sf_stride[p * MAC_MAX_SURFACES + k] = g_mac_sf_stride[last * MAC_MAX_SURFACES + k]
            g_mac_sf_drawn[p * MAC_MAX_SURFACES + k] = g_mac_sf_drawn[last * MAC_MAX_SURFACES + k]
            g_mac_sf_kept[p * MAC_MAX_SURFACES + k] = g_mac_sf_kept[last * MAC_MAX_SURFACES + k]
            g_mac_sf_purgeable[p * MAC_MAX_SURFACES + k] = g_mac_sf_purgeable[last * MAC_MAX_SURFACES + k]
            k += 1
        }
    }
    g_mac_pr_n -= 1
}

// The window's presenter for frames of that size; -1 without one.
fn mac_presenter_for(platform_native_handle_t h, i32 width, i32 height):int {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) || width <= 0 || height <= 0 || !mac_ios_init() { return -1 }
    var p = mac_presenter_find(win as u64)
    if p < 0 { p = mac_presenter_new(win) }
    if p < 0 { return -1 }
    var scale = mac_send_f64(win, mac_sel('backingScaleFactor'))
    if scale <= 0.0 { scale = 1.0 }
    mac_presenter_resize(p, width, height, scale)
    return p
}

// Whether a window's frames are drawn into its own surfaces, with the two that follow.
pub const PLATFORM_NATIVE_LENDS = true

// Where the next frame of the window is to be drawn; not ok when there is no such place now.
pub fn platform_native_present_begin(platform_native_handle_t h, i32 width, i32 height):platform_native_canvas_t {
    var p = mac_presenter_for(h, width, height)
    if p < 0 { return platform_native_canvas_t{} }
    return mac_presenter_open(p)
}

// Shows what was drawn there.
pub fn platform_native_present_end(platform_native_handle_t h, int index):bool {
    var p = mac_presenter_of(h)
    if p < 0 { return false }
    g_mac_sf_kept[p * MAC_MAX_SURFACES + index] = true
    mac_presenter_show(p, index)
    return true
}

// Presents pixels of the renderer's own (0xAARRGGBB words, BGRA bytes) through the window's presenter.
pub fn platform_native_surface_present_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):bool {
    if bgra == (0 as anyptr) { return false }
    var p = mac_presenter_for(h, width, height)
    if p < 0 { return false }
    var to = mac_presenter_open(p)
    if !to.ok { return false }
    g_mac_sf_kept[p * MAC_MAX_SURFACES + to.index] = false
    var y = 0
    for y < height as int {
        libc.memmove((to.base as int + y * to.stride * 4) as anyptr, (bgra as int + y * (width as int) * 4) as anyptr, ((width as int) * 4) as u64)
        y += 1
    }
    mac_presenter_show(p, to.index)
    return true
}

fn mac_presenter_of(platform_native_handle_t h):int {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return -1 }
    return mac_presenter_find(win as u64)
}

// Renderer::purgeable_at: when to call platform_native_present_make_idle_purgeable; (false, _)
// once done or without a presenter. Seconds of monotonic_now_ns.
pub fn platform_native_present_purgeable_at(platform_native_handle_t h):(bool, f64) {
    var p = mac_presenter_of(h)
    if p < 0 { return (false, 0.0) }
    return mac_presenter_purgeable_at(p)
}

// Renderer::make_idle_purgeable's presenter part: all but the displayed surface purgeable once
// idle long enough.
pub fn platform_native_present_make_idle_purgeable(platform_native_handle_t h):void {
    var p = mac_presenter_of(h)
    if p >= 0 { mac_presenter_make_idle_purgeable(p) }
}

// Renderer::set_foreground: the window focused and not fully covered, or not.
pub fn platform_native_present_set_foreground(platform_native_handle_t h, bool foreground):void {
    var p = mac_presenter_of(h)
    if p >= 0 { mac_presenter_set_foreground(p, foreground) }
}

// Renderer::set_occluded's presenter part: returns whether the displayed content was lost, which
// makes the renderer draw all of the next frame.
pub fn platform_native_present_set_occluded(platform_native_handle_t h, bool occluded):bool {
    var p = mac_presenter_of(h)
    if p < 0 { return false }
    return mac_presenter_set_occluded(p, occluded)
}

// Renderer::take_reclaimed: surfaces whose content the system reclaimed while purgeable.
pub fn platform_native_present_take_reclaimed(platform_native_handle_t h):u32 {
    var p = mac_presenter_of(h)
    if p < 0 { return 0 as u32 }
    var n = g_mac_pr_reclaimed[p]
    g_mac_pr_reclaimed[p] = 0
    return n
}

// A pixel of the frame that is shown, 0xAARRGGBB; 0 outside of it.
pub fn platform_native_surface_read_pixel(platform_native_handle_t h, i32 x, i32 y):u32 {
    var p = mac_presenter_of(h)
    if p < 0 || g_mac_pr_shown[p] < 0 || x < 0 || y < 0 || x >= g_mac_pr_width[p] || y >= g_mac_pr_height[p] { return 0 as u32 }
    var at = p * MAC_MAX_SURFACES + g_mac_pr_shown[p]
    var surface = g_mac_sf_ref[at] as anyptr
    if mac_ios_lock_call(g_mac_ios_lock, surface) != 0 { return 0 as u32 }
    var bc = mac_closure_t{addr: g_mac_ios_base as anyptr}
    var base_fn = (&bc as anyptr) as mac_ios_ptr_fn_t
    var base = base_fn(surface)
    u32 color = 0
    if base != (0 as anyptr) { color = *((base as int + ((y as int) * g_mac_sf_stride[at] + (x as int)) * 4) as anyptr as ptr<u32>) }
    mac_ios_lock_call(g_mac_ios_unlock, surface)
    return color
}

pub fn platform_native_surface_present_memory_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):u32 {
    return 0xFFFFFFFF as u32
}

// Headless test hook (macOS): synthesize a mouse-moved NSEvent and post it to
// the application's event queue with atStart. No window is shown.
pub fn platform_native_test_post_mouse_move(i32 x, i32 y):bool {
    if !mac_init() { return false }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    var ev_cls = mac_get_class('NSEvent')
    if ev_cls == (0 as anyptr) { return false }
    var ev = mac_send_mouse_event(ev_cls, mac_sel('mouseEventWithType:location:modifierFlags:timestamp:windowNumber:context:eventNumber:clickCount:pressure:'), 5 as u64, x as f64, y as f64, 0 as u64, 0.0, 0, 0 as anyptr, 0, 0, 0.0 as f32)
    if ev == (0 as anyptr) { return false }
    mac_send_post_event(app, mac_sel('postEvent:atStart:'), ev, 1)
    return true
}

// Headless test hook (macOS): synthesize a keyDown NSEvent with the given
// keyCode/characters and post it at the front of the application queue.
pub fn platform_native_test_post_key(i32 keycode, i32 flags, string chars):bool {
    if !mac_init() { return false }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    var ev_cls = mac_get_class('NSEvent')
    if ev_cls == (0 as anyptr) { return false }
    var str_cls = mac_get_class('NSString')
    if str_cls == (0 as anyptr) { return false }
    var ns = mac_send_obj1(str_cls, mac_sel('stringWithUTF8String:'), mac_cstr(chars))
    if ns == (0 as anyptr) { return false }
    var ev = mac_send_key_event(ev_cls, mac_sel('keyEventWithType:location:modifierFlags:timestamp:windowNumber:context:characters:charactersIgnoringModifiers:isARepeat:keyCode:'), 10 as u64, 0.0, 0.0, flags as u64, 0.0, 0, 0 as anyptr, ns, ns, 0, keycode)
    if ev == (0 as anyptr) { return false }
    mac_send_post_event(app, mac_sel('postEvent:atStart:'), ev, 1)
    return true
}

// Headless test hook (macOS): synthesize a keyDown/keyUp NSEvent through
// CoreGraphics CGEventCreateKeyboardEvent so the real keyCode is preserved.
pub fn platform_native_test_post_keycode(i32 keycode, i32 key_down):bool {
    if !mac_init() { return false }
    if g_mac_cg_key_raw == 0 { return false }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    var c = mac_closure_t{addr: g_mac_cg_key_raw as anyptr}
    var cgf = (&c as anyptr) as mac_cg_key_fn_t
    var cg = cgf(0 as anyptr, keycode as u16, key_down)
    if cg == (0 as anyptr) { return false }
    var ev_cls = mac_get_class('NSEvent')
    if ev_cls == (0 as anyptr) { return false }
    var ev = mac_send_obj1(ev_cls, mac_sel('eventWithCGEvent:'), cg)
    if ev == (0 as anyptr) { return false }
    mac_send_post_event(app, mac_sel('postEvent:atStart:'), ev, 1)
    return true
}

// Block up to timeout_ms for one NSEvent (nextEventMatchingMask with
// NSDate.dateWithTimeIntervalSinceNow:), dequeue and map it. Returns 1 when an
// event was handled, 0 on timeout / already-normalized events pending, -1 when
// the event loop is unavailable.
pub fn platform_native_wait_events(i32 timeout_ms):int {
    if g_mac_q_count > 0 { return 0 }
    if !mac_init() { return -1 }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return -1 }
    var date_cls = mac_get_class('NSDate')
    if date_cls == (0 as anyptr) { return -1 }
    var until = 0 as anyptr
    if timeout_ms <= 0 {
        until = mac_send_obj(date_cls, mac_sel('distantPast'))
    } else {
        var seconds = (timeout_ms as f64) / 1000.0
        until = mac_send_date(date_cls, mac_sel('dateWithTimeIntervalSinceNow:'), seconds)
    }
    if until == (0 as anyptr) { return -1 }
    var str_cls = mac_get_class('NSString')
    if str_cls == (0 as anyptr) { return -1 }
    // NSDefaultRunLoopMode's value: a mode named after the constant has no sources, and the window
    // server never gets the windows.
    var mode = mac_send_obj1(str_cls, mac_sel('stringWithUTF8String:'), mac_cstr('kCFRunLoopDefaultMode'))
    if mode == (0 as anyptr) { return -1 }
    u64 mask = 0
    mask = mask - 1
    g_mac_waiting = true
    var ev = mac_send_next_event(app, mac_sel('nextEventMatchingMask:untilDate:inMode:dequeue:'), mask, until, mode, 1)
    g_mac_waiting = false
    if ev == (0 as anyptr) {
        mac_check_window()
        return 0
    }
    mac_take_ns_event(app, ev)
    mac_check_window()
    return 1
}

fn mac_cstr_len(anyptr p):int {
    var n = 0
    for n < 1073741824 {
        var b = *((p as int + n) as anyptr as ptr<u8>)
        if b == 0 { break }
        n += 1
    }
    return n
}

fn mac_pasteboard_type(string name):anyptr {
    var sym = mac_dlsym(g_mac_appkit_raw as anyptr, mac_cstr(name))
    if sym == (0 as anyptr) { return 0 as anyptr }
    return *((sym as int) as anyptr as ptr<anyptr>)
}

// NSPasteboard text via NSPasteboardTypeString, newlines normalized to \n.
pub fn platform_native_clipboard_text():(bool, string) {
    if !mac_init() { return (false, '') }
    var pb_cls = mac_get_class('NSPasteboard')
    if pb_cls == (0 as anyptr) { return (false, '') }
    var board = mac_send_obj(pb_cls, mac_sel('generalPasteboard'))
    if board == (0 as anyptr) { return (false, '') }
    var typ = mac_pasteboard_type('NSPasteboardTypeString')
    if typ == (0 as anyptr) { return (false, '') }
    var ns = mac_send_obj1(board, mac_sel('stringForType:'), typ)
    if ns == (0 as anyptr) { return (false, '') }
    var utf8 = mac_send_obj(ns, mac_sel('UTF8String'))
    if utf8 == (0 as anyptr) { return (true, '') }
    var n = mac_cstr_len(utf8)
    var s = string.alloc(&ac.heap, utf8, n)
    var norm = platform_unix_newlines(s)
    if norm.ref() != s.ref() { s.deinit() }
    return (true, norm)
}

// NSPasteboard text via NSPasteboardTypeString (clearContents then
// setString:forType:).
pub fn platform_native_set_clipboard_text(string text):bool {
    if !mac_init() { return false }
    var pb_cls = mac_get_class('NSPasteboard')
    if pb_cls == (0 as anyptr) { return false }
    var board = mac_send_obj(pb_cls, mac_sel('generalPasteboard'))
    if board == (0 as anyptr) { return false }
    var typ = mac_pasteboard_type('NSPasteboardTypeString')
    if typ == (0 as anyptr) { return false }
    var str_cls = mac_get_class('NSString')
    if str_cls == (0 as anyptr) { return false }
    var ns = mac_send_obj1(str_cls, mac_sel('stringWithUTF8String:'), mac_cstr(text))
    if ns == (0 as anyptr) { return false }
    mac_send_u64(board, mac_sel('clearContents'))
    var ok = false
    if mac_send_obj2_bool(board, mac_sel('setString:forType:'), ns, typ) != 0 { ok = true }
    return ok
}

fn mac_nsdata_to_clipboard_image(anyptr nsdata):clipboard_image_result_t {
    var none = clipboard_image_result_t{image: clipboard_image_empty()}
    if nsdata == (0 as anyptr) { return none }
    var length = mac_send_u64(nsdata, mac_sel('length'))
    var bytes = mac_send_obj(nsdata, mac_sel('bytes'))
    if bytes == (0 as anyptr) || length == 0 { return none }
    var data = vec<u8>.alloc(&ac.heap, 0, length as int)
    libc.memmove(&data[0] as anyptr, bytes, length)
    return clipboard_image_from_png(data)
}

// The pasteboard's image data, PNG: as is, or the TIFF made PNG; null without one.
fn mac_clipboard_image_data():anyptr {
    if !mac_init() { return 0 as anyptr }
    var pb_cls = mac_get_class('NSPasteboard')
    if pb_cls == (0 as anyptr) { return 0 as anyptr }
    var board = mac_send_obj(pb_cls, mac_sel('generalPasteboard'))
    if board == (0 as anyptr) { return 0 as anyptr }
    var png_type = mac_pasteboard_type('NSPasteboardTypePNG')
    if png_type != (0 as anyptr) {
        var png = mac_send_obj1(board, mac_sel('dataForType:'), png_type)
        if png != (0 as anyptr) { return png }
    }
    var tiff_type = mac_pasteboard_type('NSPasteboardTypeTIFF')
    if tiff_type == (0 as anyptr) { return 0 as anyptr }
    var file_type = mac_pasteboard_type('NSPasteboardTypeFileURL')
    if file_type != (0 as anyptr) {
        var types = mac_send_obj(board, mac_sel('types'))
        if types != (0 as anyptr) {
            if mac_send_obj1_bool(types, mac_sel('containsObject:'), file_type) != 0 { return 0 as anyptr }
        }
    }
    var tiff = mac_send_obj1(board, mac_sel('dataForType:'), tiff_type)
    if tiff == (0 as anyptr) { return 0 as anyptr }
    var rep_cls = mac_get_class('NSBitmapImageRep')
    if rep_cls == (0 as anyptr) { return 0 as anyptr }
    var rep = mac_send_obj1(rep_cls, mac_sel('imageRepWithData:'), tiff)
    if rep == (0 as anyptr) { return 0 as anyptr }
    var dict_cls = mac_get_class('NSDictionary')
    if dict_cls == (0 as anyptr) { return 0 as anyptr }
    var dict = mac_send_obj(dict_cls, mac_sel('dictionary'))
    return mac_send_type_props(rep, mac_sel('representationUsingType:properties:'), 4 as u64, dict)
}

// NSPasteboard image as CPUI apple/clipboard.rs: PNG data as is, else TIFF
// (unless the pasteboard carries a file URL) -> NSBitmapImageRep -> PNG.
// Split in two: the frozen compiler's register allocator asserted ("has no interval") on the
// single function returning the result struct from many places (see align_rest/progress.md).
pub fn platform_native_clipboard_image():clipboard_image_result_t {
    return mac_nsdata_to_clipboard_image(mac_clipboard_image_data())
}

// Writes PNG data and its TIFF representation (via NSBitmapImageRep) to the
// general pasteboard, like CPUI apple/clipboard.rs set_image.
pub fn platform_native_set_clipboard_image(clipboard_image_t image):bool {
    if image.png_data.len() == 0 { return false }
    if !mac_init() { return false }
    var pb_cls = mac_get_class('NSPasteboard')
    if pb_cls == (0 as anyptr) { return false }
    var board = mac_send_obj(pb_cls, mac_sel('generalPasteboard'))
    if board == (0 as anyptr) { return false }
    var png_type = mac_pasteboard_type('NSPasteboardTypePNG')
    if png_type == (0 as anyptr) { return false }
    var data_cls = mac_get_class('NSData')
    if data_cls == (0 as anyptr) { return false }
    var data = mac_send_data(data_cls, mac_sel('dataWithBytes:length:'), &image.png_data[0] as anyptr, image.png_data.len() as u64)
    if data == (0 as anyptr) { return false }
    mac_send_u64(board, mac_sel('clearContents'))
    var ok = false
    if mac_send_obj2_bool(board, mac_sel('setData:forType:'), data, png_type) != 0 { ok = true }
    var rep_cls = mac_get_class('NSBitmapImageRep')
    if rep_cls != (0 as anyptr) {
        var rep = mac_send_obj1(rep_cls, mac_sel('imageRepWithData:'), data)
        if rep != (0 as anyptr) {
            var tiff = mac_send_obj(rep, mac_sel('TIFFRepresentation'))
            if tiff != (0 as anyptr) {
                var tiff_type = mac_pasteboard_type('NSPasteboardTypeTIFF')
                if tiff_type != (0 as anyptr) {
                    if mac_send_obj2_bool(board, mac_sel('setData:forType:'), tiff, tiff_type) != 0 { ok = true }
                }
            }
        }
    }
    return ok
}

fn mac_style_mask(anyptr win):u64 {
    return mac_send_u64(win, mac_sel('styleMask'))
}

fn mac_set_style_mask(anyptr win, u64 style):void {
    mac_send_u64_void(win, mac_sel('setStyleMask:'), style)
}

pub fn platform_native_window_set_resizable(platform_native_handle_t h, bool resizable):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var style = mac_style_mask(win)
    if resizable {
        style = style | (8 as u64)
    } else {
        if (style & (8 as u64)) != 0 { style = style ^ (8 as u64) }
    }
    mac_set_style_mask(win, style)
    return true
}

pub fn platform_native_window_set_decorations(platform_native_handle_t h, bool decorations):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var style = mac_style_mask(win)
    if decorations {
        style = style | (7 as u64)
    } else {
        if (style & (7 as u64)) != 0 { style = style ^ (style & (7 as u64)) }
    }
    mac_set_style_mask(win, style)
    return true
}

pub fn platform_native_window_flags(platform_native_handle_t h):int {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return 0 }
    var style = mac_style_mask(win)
    var flags = 0
    if (style & (8 as u64)) != 0 { flags = flags | 1 }
    if (style & (1 as u64)) != 0 { flags = flags | 2 }
    return flags
}

pub fn platform_native_window_set_min_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) || width < 0 || height < 0 { return false }
    mac_send_size_void(win, mac_sel('setContentMinSize:'), width as f64, height as f64)
    return true
}

pub fn platform_native_window_set_max_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) || width < 0 || height < 0 { return false }
    f64 mw = width as f64
    f64 mh = height as f64
    if width <= 0 { mw = 1000000000.0 }
    if height <= 0 { mh = 1000000000.0 }
    mac_send_size_void(win, mac_sel('setContentMaxSize:'), mw, mh)
    return true
}

pub fn platform_native_window_size_limits(platform_native_handle_t h):(i32, i32, i32, i32) {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return (0, 0, 0, 0) }
    var mn = mac_send_size_get(win, mac_sel('contentMinSize'))
    var mx = mac_send_size_get(win, mac_sel('contentMaxSize'))
    var mw = mx.w as i32
    var mh = mx.h as i32
    if mx.w > 1000000000.0 { mw = 0 }
    if mx.h > 1000000000.0 { mh = 0 }
    return (mn.w as i32, mn.h as i32, mw, mh)
}

pub fn platform_native_window_set_maximized(platform_native_handle_t h, bool maximized):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var zoomed = mac_send_u64(win, mac_sel('isZoomed'))
    if maximized {
        if zoomed == 0 { mac_send_void1(win, mac_sel('zoom:'), 0 as anyptr) }
    } else {
        if zoomed != 0 { mac_send_void1(win, mac_sel('zoom:'), 0 as anyptr) }
    }
    return true
}

pub fn platform_native_window_is_maximized(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if mac_send_u64(win, mac_sel('isZoomed')) != 0 { return true }
    return false
}

pub fn platform_native_window_set_minimized(platform_native_handle_t h, bool minimized):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var mini = mac_send_u64(win, mac_sel('isMiniaturized'))
    if minimized {
        if mini == 0 { mac_send_void1(win, mac_sel('miniaturize:'), 0 as anyptr) }
    } else {
        if mini != 0 { mac_send_void1(win, mac_sel('deminiaturize:'), 0 as anyptr) }
    }
    return true
}

pub fn platform_native_window_is_minimized(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if mac_send_u64(win, mac_sel('isMiniaturized')) != 0 { return true }
    return false
}

pub fn platform_native_window_set_fullscreen(platform_native_handle_t h, bool fullscreen):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var style = mac_style_mask(win)
    var is_fs = false
    if (style & (16384 as u64)) != 0 { is_fs = true }
    if fullscreen != is_fs {
        mac_send_void1(win, mac_sel('toggleFullScreen:'), 0 as anyptr)
    }
    return true
}

pub fn platform_native_window_is_fullscreen(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var style = mac_style_mask(win)
    if (style & (16384 as u64)) != 0 { return true }
    return false
}

pub fn platform_native_window_set_always_on_top(platform_native_handle_t h, bool top):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    u64 level = 0
    if top { level = 3 }
    mac_send_u64_void(win, mac_sel('setLevel:'), level)
    return true
}

pub fn platform_native_window_is_always_on_top(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if mac_send_u64(win, mac_sel('level')) != 0 { return true }
    return false
}

pub fn platform_native_window_set_click_through(platform_native_handle_t h, bool through):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    i32 flag = 0
    if through { flag = 1 }
    mac_send_bool_void(win, mac_sel('setIgnoresMouseEvents:'), flag)
    return true
}

pub fn platform_native_window_is_click_through(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if mac_send_u64(win, mac_sel('ignoresMouseEvents')) != 0 { return true }
    return false
}

pub fn platform_native_window_set_title_visible(platform_native_handle_t h, bool visible):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    u64 value = 1
    if visible { value = 0 }
    mac_send_u64_void(win, mac_sel('setTitleVisibility:'), value)
    return true
}

pub fn platform_native_window_title_visible(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if mac_send_u64(win, mac_sel('titleVisibility')) == 0 { return true }
    return false
}

pub fn platform_native_window_set_titlebar_transparent(platform_native_handle_t h, bool transparent):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    i32 flag = 0
    if transparent { flag = 1 }
    mac_send_bool_void(win, mac_sel('setTitlebarAppearsTransparent:'), flag)
    return true
}

pub fn platform_native_window_titlebar_transparent(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if mac_send_u64(win, mac_sel('titlebarAppearsTransparent')) != 0 { return true }
    return false
}

// ---------------------------------------------------------------------------
// What View::frame and Runner::create ask of the window beyond its size and state
// (app/view.rs, platform.rs, platform/apple.rs, platform/apple/dock.rs, title_bar.rs,
// file_dialog.rs and winit's appkit window): the cursor, attention, the Dock badge, the system's
// window drag, the title bar's double click, the screens, the appearance and file dialogs.
// ---------------------------------------------------------------------------

type mac_send_rect_obj_fn_t = fn(anyptr, anyptr, f64, f64, f64, f64, anyptr):void
type mac_send_init_cursor_fn_t = fn(anyptr, anyptr, anyptr, f64, f64):anyptr
type mac_send_url_fn_t = fn(anyptr, anyptr, anyptr, i32):anyptr
type mac_send_index_obj_fn_t = fn(anyptr, anyptr, u64):anyptr
type mac_alloc_class_fn_t = fn(anyptr, anyptr, u64):anyptr
type mac_add_method_fn_t = fn(anyptr, anyptr, anyptr, anyptr):i32
type mac_obj_fn_t = fn(anyptr):anyptr
type mac_set_class_fn_t = fn(anyptr, anyptr):anyptr
type mac_void_obj_fn_t = fn(anyptr):void
type mac_display_list_fn_t = fn(u32, anyptr, anyptr):i32
type mac_display_bounds_fn_t = fn(u32):mac_rect_t
type mac_main_display_fn_t = fn():u32
type mac_now_fn_t = fn():f64
type mac_timer_create_fn_t = fn(anyptr, f64, f64, u64, i64, anyptr, anyptr):anyptr
type mac_add_timer_fn_t = fn(anyptr, anyptr, anyptr):void
type mac_run_loop_fn_t = fn():anyptr
type mac_run_in_mode_fn_t = fn(anyptr, f64, u8):i32

fn mac_sym(string name):anyptr {
    if !mac_init() { return 0 as anyptr }
    return mac_dlsym(-2 as anyptr, mac_cstr(name))
}

fn mac_bool(i32 v):bool {
    return (v & 255) != 0
}

fn mac_ns(string s):anyptr {
    var str_cls = mac_get_class('NSString')
    if str_cls == (0 as anyptr) { return 0 as anyptr }
    return mac_send_obj1(str_cls, mac_sel('stringWithUTF8String:'), mac_cstr(s))
}

// apple.rs rust_string: an NSString's text; empty for nil.
fn mac_rust_string(anyptr ns):string {
    if ns == (0 as anyptr) { return '' }
    var utf8 = mac_send_obj(ns, mac_sel('UTF8String'))
    if utf8 == (0 as anyptr) { return '' }
    var n = mac_cstr_len(utf8)
    return string.alloc(&ac.heap, utf8, n)
}

fn mac_send_rect_obj(anyptr obj, anyptr sel, mac_rect_t r, anyptr arg):void {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_rect_obj_fn_t
    f(obj, sel, r.x, r.y, r.w, r.h, arg)
}

fn mac_send_index_obj(anyptr obj, anyptr sel, u64 index):anyptr {
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_index_obj_fn_t
    return f(obj, sel, index)
}

// ---- The cursor (winit appkit cursor.rs, view.rs resetCursorRects, window_delegate set_cursor) ----

// The cursor each window's view shows over its bounds, by window; the content view's
// resetCursorRects adds it, as winit's view does.
[u64; 32] g_mac_cursor_window = []
[u64; 32] g_mac_cursor_object = []
[int; 32] g_mac_cursor_icon = []
int g_mac_cursor_count = 0
int g_mac_cursor_rects = 0
u64 g_mac_view_class = 0
u64 g_mac_move_cursor = 0
u64 g_mac_cell_cursor = 0

fn mac_cursor_slot(u64 window, bool create):int {
    var i = 0
    for i < g_mac_cursor_count {
        if g_mac_cursor_window[i] == window { return i }
        i += 1
    }
    if !create || g_mac_cursor_count >= 32 { return -1 }
    var slot = g_mac_cursor_count
    g_mac_cursor_window[slot] = window
    g_mac_cursor_object[slot] = 0
    g_mac_cursor_icon[slot] = CURSOR_DEFAULT
    g_mac_cursor_count += 1
    return slot
}

fn mac_forget_cursor(u64 window):void {
    var i = 0
    for i < g_mac_cursor_count {
        if g_mac_cursor_window[i] == window {
            var j = i
            for j < g_mac_cursor_count - 1 {
                g_mac_cursor_window[j] = g_mac_cursor_window[j + 1]
                g_mac_cursor_object[j] = g_mac_cursor_object[j + 1]
                g_mac_cursor_icon[j] = g_mac_cursor_icon[j + 1]
                j += 1
            }
            g_mac_cursor_count -= 1
            return
        }
        i += 1
    }
}

fn mac_default_cursor():anyptr {
    return mac_send_obj(mac_get_class('NSCursor'), mac_sel('arrowCursor'))
}

fn mac_cursor_named(string name):anyptr {
    return mac_send_obj(mac_get_class('NSCursor'), mac_sel(name))
}

// cursor.rs try_cursor_from_selector: an undocumented NSCursor class method, or the arrow.
fn mac_undocumented_cursor(string name):anyptr {
    var cls = mac_get_class('NSCursor')
    var sel = mac_sel(name)
    if mac_bool(mac_send_obj1_bool(cls, mac_sel('respondsToSelector:'), sel)) {
        var cursor = mac_send_obj1(cls, mac_sel('performSelector:'), sel)
        if cursor != (0 as anyptr) { return cursor }
    }
    return mac_default_cursor()
}

// cursor.rs load_webkit_cursor: a cursor from WebKit's, which fit the style of the native ones.
// The hot spot's y reads "hotx" too, as winit's does.
fn mac_webkit_cursor(string name):anyptr {
    var root = mac_ns('/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Resources/cursors')
    if root == (0 as anyptr) { return mac_default_cursor() }
    var path = mac_send_obj1(root, mac_sel('stringByAppendingPathComponent:'), mac_ns(name))
    var pdf = mac_send_obj1(path, mac_sel('stringByAppendingPathComponent:'), mac_ns('cursor.pdf'))
    var image = mac_send_obj1(mac_send_obj(mac_get_class('NSImage'), mac_sel('alloc')), mac_sel('initByReferencingFile:'), pdf)
    if image == (0 as anyptr) { return mac_default_cursor() }
    var info_path = mac_send_obj1(path, mac_sel('stringByAppendingPathComponent:'), mac_ns('info.plist'))
    var info = mac_send_obj1(mac_get_class('NSDictionary'), mac_sel('dictionaryWithContentsOfFile:'), info_path)
    f64 x = 0.0
    f64 y = 0.0
    if info != (0 as anyptr) {
        var number_cls = mac_get_class('NSNumber')
        var hotx = mac_send_obj1(info, mac_sel('objectForKey:'), mac_ns('hotx'))
        if hotx != (0 as anyptr) && mac_bool(mac_send_obj1_bool(hotx, mac_sel('isKindOfClass:'), number_cls)) {
            x = mac_send_f64(hotx, mac_sel('doubleValue'))
            y = x
        }
    }
    var cursor = mac_send_obj(mac_get_class('NSCursor'), mac_sel('alloc'))
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_send_init_cursor_fn_t
    var made = f(cursor, mac_sel('initWithImage:hotSpot:'), image, x, y)
    if made == (0 as anyptr) { return mac_default_cursor() }
    return made
}

// cursor.rs cursor_from_icon.
fn mac_cursor_for(int icon):anyptr {
    if icon == CURSOR_POINTER { return mac_cursor_named('pointingHandCursor') }
    if icon == CURSOR_GRAB { return mac_cursor_named('openHandCursor') }
    if icon == CURSOR_GRABBING { return mac_cursor_named('closedHandCursor') }
    if icon == CURSOR_TEXT { return mac_cursor_named('IBeamCursor') }
    if icon == CURSOR_VERTICAL_TEXT { return mac_cursor_named('IBeamCursorForVerticalLayout') }
    if icon == CURSOR_COPY { return mac_cursor_named('dragCopyCursor') }
    if icon == CURSOR_ALIAS { return mac_cursor_named('dragLinkCursor') }
    if icon == CURSOR_NOT_ALLOWED { return mac_cursor_named('operationNotAllowedCursor') }
    if icon == CURSOR_CONTEXT_MENU { return mac_cursor_named('contextualMenuCursor') }
    if icon == CURSOR_CROSSHAIR { return mac_cursor_named('crosshairCursor') }
    if icon == CURSOR_RESIZE_HORIZONTAL || icon == CURSOR_RESIZE_COLUMN { return mac_cursor_named('resizeLeftRightCursor') }
    if icon == CURSOR_RESIZE_VERTICAL || icon == CURSOR_RESIZE_ROW { return mac_cursor_named('resizeUpDownCursor') }
    if icon == CURSOR_HELP { return mac_undocumented_cursor('_helpCursor') }
    if icon == CURSOR_ZOOM_IN { return mac_undocumented_cursor('_zoomInCursor') }
    if icon == CURSOR_ZOOM_OUT { return mac_undocumented_cursor('_zoomOutCursor') }
    if icon == CURSOR_RESIZE_NESW { return mac_undocumented_cursor('_windowResizeNorthEastSouthWestCursor') }
    if icon == CURSOR_RESIZE_NWSE { return mac_undocumented_cursor('_windowResizeNorthWestSouthEastCursor') }
    // The wrong meaning for Wait, but what Safari and Chrome show.
    if icon == CURSOR_WAIT || icon == CURSOR_PROGRESS { return mac_undocumented_cursor('busyButClickableCursor') }
    // Loaded once: each load makes a new cursor, and the view keeps the one it shows.
    if icon == CURSOR_MOVE || icon == CURSOR_ALL_SCROLL {
        if g_mac_move_cursor == 0 { g_mac_move_cursor = mac_webkit_cursor('move') as u64 }
        return g_mac_move_cursor as anyptr
    }
    if icon == CURSOR_CELL {
        if g_mac_cell_cursor == 0 { g_mac_cell_cursor = mac_webkit_cursor('cell') as u64 }
        return g_mac_cell_cursor as anyptr
    }
    return mac_default_cursor()
}

// winit view.rs resetCursorRects: the view's bounds show its window's cursor.
fn mac_reset_cursor_rects(anyptr view, anyptr cmd):void {
    var win = mac_send_obj(view, mac_sel('window'))
    var cursor = 0 as anyptr
    var slot = mac_cursor_slot(win as u64, false)
    if slot >= 0 { cursor = g_mac_cursor_object[slot] as anyptr }
    if cursor == (0 as anyptr) { cursor = mac_default_cursor() }
    var bounds = mac_send_rect(view, mac_sel('bounds'))
    mac_send_rect_obj(view, mac_sel('addCursorRect:cursor:'), bounds, cursor)
    g_mac_cursor_rects += 1
}

u64 g_mac_window_class = 0
bool g_mac_launched = false

fn mac_yes(anyptr obj, anyptr cmd):i8 {
    return 1 as i8
}

// winit's WinitWindow: an NSWindow that can become key and main even without a title bar, so that
// a window without decorations takes the keyboard. A subclass made once; windows are made of it
// (changing the class of a made window breaks the title bar's observers).
fn mac_window_class():anyptr {
    if g_mac_window_class != 0 { return g_mac_window_class as anyptr }
    var base = mac_get_class('NSWindow')
    var existing = mac_get_class('CPUIWindow')
    if existing != (0 as anyptr) {
        g_mac_window_class = existing as u64
        return existing
    }
    var alloc_pair = mac_sym('objc_allocateClassPair')
    var add_method = mac_sym('class_addMethod')
    var register = mac_sym('objc_registerClassPair')
    if alloc_pair == (0 as anyptr) || add_method == (0 as anyptr) || register == (0 as anyptr) { return base }
    var ac_c = mac_closure_t{addr: alloc_pair}
    var alloc_fn = (&ac_c as anyptr) as mac_alloc_class_fn_t
    var cls = alloc_fn(base, mac_cstr('CPUIWindow'), 0 as u64)
    if cls == (0 as anyptr) { return base }
    var am = mac_closure_t{addr: add_method}
    var add_fn = (&am as anyptr) as mac_add_method_fn_t
    add_fn(cls, mac_sel('canBecomeKeyWindow'), libc.to_cfn(mac_yes as anyptr), mac_cstr('c@:'))
    add_fn(cls, mac_sel('canBecomeMainWindow'), libc.to_cfn(mac_yes as anyptr), mac_cstr('c@:'))
    var rc = mac_closure_t{addr: register}
    var register_fn = (&rc as anyptr) as mac_void_obj_fn_t
    register_fn(cls)
    g_mac_window_class = cls as u64
    return cls
}

// winit's application launch, once, when a window first shows: a regular app (in the Dock, with
// key windows), finished launching, and brought to the front.
fn mac_launch_app():void {
    if g_mac_launched { return }
    g_mac_launched = true
    var app = mac_shared_app()
    if app == (0 as anyptr) { return }
    mac_send_u64_void(app, mac_sel('setActivationPolicy:'), 0 as u64)
    mac_send_void0(app, mac_sel('finishLaunching'))
    // dock.rs activate: `activate` replaces activateIgnoringOtherApps: from macOS 14.
    if mac_bool(mac_send_obj1_bool(app, mac_sel('respondsToSelector:'), mac_sel('activate'))) {
        mac_send_void0(app, mac_sel('activate'))
    } else {
        mac_send_bool_void(app, mac_sel('activateIgnoringOtherApps:'), 1)
    }
}

// Gives the content view of `win` winit's resetCursorRects: a subclass of its class, made once,
// with that one method, set as the view's class.
fn mac_install_view_class(anyptr win):bool {
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv == (0 as anyptr) { return false }
    var get_class = mac_sym('object_getClass')
    var set_class = mac_sym('object_setClass')
    if get_class == (0 as anyptr) || set_class == (0 as anyptr) { return false }
    var gc = mac_closure_t{addr: get_class}
    var get_fn = (&gc as anyptr) as mac_obj_fn_t
    var current = get_fn(cv)
    if current == (g_mac_view_class as anyptr) { return true }
    if g_mac_view_class == 0 {
        var alloc_pair = mac_sym('objc_allocateClassPair')
        var add_method = mac_sym('class_addMethod')
        var register = mac_sym('objc_registerClassPair')
        if alloc_pair == (0 as anyptr) || add_method == (0 as anyptr) || register == (0 as anyptr) { return false }
        var existing = mac_get_class('CPUIContentView')
        if existing != (0 as anyptr) {
            g_mac_view_class = existing as u64
        } else {
            var ac_c = mac_closure_t{addr: alloc_pair}
            var alloc_fn = (&ac_c as anyptr) as mac_alloc_class_fn_t
            var cls = alloc_fn(current, mac_cstr('CPUIContentView'), 0 as u64)
            if cls == (0 as anyptr) { return false }
            var am = mac_closure_t{addr: add_method}
            var add_fn = (&am as anyptr) as mac_add_method_fn_t
            add_fn(cls, mac_sel('resetCursorRects'), libc.to_cfn(mac_reset_cursor_rects as anyptr), mac_cstr('v@:'))
            mac_ime_add_methods(cls, add_fn)
            var rc = mac_closure_t{addr: register}
            var register_fn = (&rc as anyptr) as mac_void_obj_fn_t
            register_fn(cls)
            g_mac_view_class = cls as u64
        }
    }
    var sc = mac_closure_t{addr: set_class}
    var set_fn = (&sc as anyptr) as mac_set_class_fn_t
    set_fn(cv, g_mac_view_class as anyptr)
    return true
}

// Window::set_cursor (winit window_delegate.rs): the view's cursor, if it changed, and its cursor
// rects again.
pub fn platform_native_window_set_cursor(platform_native_handle_t h, int icon):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var cursor = mac_cursor_for(icon)
    if cursor == (0 as anyptr) { return false }
    var slot = mac_cursor_slot(h.id, true)
    if slot < 0 { return false }
    if g_mac_cursor_object[slot] == cursor as u64 { return true }
    g_mac_cursor_object[slot] = cursor as u64
    g_mac_cursor_icon[slot] = icon
    if !mac_install_view_class(win) { return false }
    var cv = mac_send_obj(win, mac_sel('contentView'))
    mac_send_void1(win, mac_sel('invalidateCursorRectsForView:'), cv)
    return true
}

// The cursor last set on the window (a CURSOR_*), CURSOR_DEFAULT before any.
pub fn platform_native_window_cursor(platform_native_handle_t h):int {
    var slot = mac_cursor_slot(h.id, false)
    if slot < 0 { return CURSOR_DEFAULT }
    return g_mac_cursor_icon[slot]
}

// Test hook: runs the content view's resetCursorRects, as AppKit does when the cursor rects were
// invalidated, and returns whether it added the window's cursor over the view.
pub fn platform_native_test_reset_cursor_rects(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv == (0 as anyptr) { return false }
    var before = g_mac_cursor_rects
    mac_send_void0(cv, mac_sel('resetCursorRects'))
    return g_mac_cursor_rects == before + 1
}

// Test hook: whether the NSCursor the window shows is the one cursor_from_icon gives `icon`.
pub fn platform_native_test_cursor_is(platform_native_handle_t h, int icon):bool {
    var slot = mac_cursor_slot(h.id, false)
    if slot < 0 { return false }
    return g_mac_cursor_object[slot] == mac_cursor_for(icon) as u64
}

// ---- Attention and the badge (platform/apple/dock.rs) ----

// The pending attention request, to cancel it.
i64 g_mac_attention_request = 0
int g_mac_attention_calls = 0

// dock.rs request_attention: bounces the Dock icon, or stops; a new request replaces the pending
// one. `has` false stops.
pub fn platform_native_request_attention(platform_native_handle_t h, bool has, int attention):bool {
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    g_mac_attention_calls += 1
    if g_mac_attention_request != 0 {
        mac_send_u64_void(app, mac_sel('cancelUserAttentionRequest:'), g_mac_attention_request as u64)
        g_mac_attention_request = 0
    }
    if !has { return true }
    // NSRequestUserAttentionType: NSCriticalRequest 0, NSInformationalRequest 10.
    u64 kind = 10
    if attention == ATTENTION_CRITICAL { kind = 0 }
    var request = mac_send_index_u64(app, mac_sel('requestUserAttention:'), kind) as i64
    // Zero while the application is active: nothing to cancel.
    if request != 0 { g_mac_attention_request = request }
    return true
}

// Test hook: how many times the window asked the system for attention, or stopped asking.
pub fn platform_native_attention_calls():int {
    return g_mac_attention_calls
}

// dock.rs set_badge: shows `text` on the Dock icon, or with `has` false removes the badge. The
// colors are for systems where CPUI draws the badge (Windows).
pub fn platform_native_set_badge(bool has, string text, render.color_t fill, render.color_t ink):bool {
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    var tile = mac_send_obj(app, mac_sel('dockTile'))
    if tile == (0 as anyptr) { return false }
    var label = 0 as anyptr
    if has { label = mac_ns(text) }
    mac_send_void1(tile, mac_sel('setBadgeLabel:'), label)
    return true
}

// The badge on the Dock icon, read back: (shown, text).
pub fn platform_native_badge():(bool, string) {
    var app = mac_shared_app()
    if app == (0 as anyptr) { return (false, '') }
    var tile = mac_send_obj(app, mac_sel('dockTile'))
    if tile == (0 as anyptr) { return (false, '') }
    var label = mac_send_obj(tile, mac_sel('badgeLabel'))
    if label == (0 as anyptr) { return (false, '') }
    return (true, mac_rust_string(label))
}

// ---- Moving the window, its title bar and its menu ----

// Window::drag_window (winit window_delegate.rs): the system moves the window with the event
// being handled; ignored without one.
pub fn platform_native_window_drag(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    var event = mac_send_obj(app, mac_sel('currentEvent'))
    if event == (0 as anyptr) { return false }
    mac_send_void1(win, mac_sel('performWindowDragWithEvent:'), event)
    return true
}

// apple/title_bar.rs double_click: what System Settings choose for a double click on a title bar.
pub fn platform_native_title_bar_double_click_action():int {
    if !mac_init() { return PLATFORM_DOUBLE_CLICK_ZOOM }
    var defaults = mac_send_obj(mac_get_class('NSUserDefaults'), mac_sel('standardUserDefaults'))
    if defaults == (0 as anyptr) { return PLATFORM_DOUBLE_CLICK_ZOOM }
    var key = mac_ns('AppleActionOnDoubleClick')
    if key == (0 as anyptr) { return PLATFORM_DOUBLE_CLICK_ZOOM }
    var action = mac_send_obj1(defaults, mac_sel('stringForKey:'), key)
    return platform_double_click_of(mac_rust_string(action))
}

// platform::show_window_menu: winit shows the window menu only on Windows.
pub fn platform_native_window_show_menu(platform_native_handle_t h, i32 x, i32 y):bool {
    return false
}

// ---- Window attributes (View::attributes, winit appkit window creation) ----

// The window's title, read back.
pub fn platform_native_window_title(platform_native_handle_t h):string {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return '' }
    return mac_rust_string(mac_send_obj(win, mac_sel('title')))
}

// The window's frame, with its title bar and border: x and y of its top left corner on the
// screen, and its size, in logical pixels.
pub fn platform_native_window_outer_rect(platform_native_handle_t h):platform_native_window_info_t {
    var out = platform_native_window_info_t{}
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return out }
    var fr = mac_send_rect(win, mac_sel('frame'))
    out.x = fr.x as i32
    f64 top_y = fr.y
    var screen_h = mac_main_screen_height()
    if screen_h > 0.0 { top_y = screen_h - (fr.y + fr.h) }
    out.y = top_y as i32
    out.width = fr.w as i32
    out.height = fr.h as i32
    if mac_send_u64(win, mac_sel('isVisible')) != 0 { out.visible = true }
    return out
}

// NSWindow center, where winit places a window created without a position.
pub fn platform_native_window_center(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_send_void0(win, mac_sel('center'))
    return true
}

// winit set_transparent: not opaque, and drawn over a clear background so that what is behind
// shows where the content keeps alpha.
pub fn platform_native_window_set_transparent(platform_native_handle_t h, bool transparent):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    i32 opaque = 1
    if transparent { opaque = 0 }
    mac_send_bool_void(win, mac_sel('setOpaque:'), opaque)
    mac_presenter_set_opaque(h.id, !transparent)
    var color_cls = mac_get_class('NSColor')
    var color = 0 as anyptr
    if transparent {
        color = mac_send_obj(color_cls, mac_sel('clearColor'))
    } else {
        color = mac_send_obj(color_cls, mac_sel('windowBackgroundColor'))
    }
    mac_send_void1(win, mac_sel('setBackgroundColor:'), color)
    return true
}

pub fn platform_native_window_is_opaque(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return true }
    return mac_bool(mac_send_u64(win, mac_sel('isOpaque')) as i32)
}

// WindowAttributesExtMacOS::with_has_shadow.
pub fn platform_native_window_set_has_shadow(platform_native_handle_t h, bool shadow):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    i32 flag = 0
    if shadow { flag = 1 }
    mac_send_bool_void(win, mac_sel('setHasShadow:'), flag)
    return true
}

// NSWindow windowNumber: the window server's number for the window (a CGWindowID), 0 without one.
pub fn platform_native_window_number(platform_native_handle_t h):u64 {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return 0 as u64 }
    return mac_send_u64(win, mac_sel('windowNumber'))
}

pub fn platform_native_window_has_shadow(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    return mac_bool(mac_send_u64(win, mac_sel('hasShadow')) as i32)
}

// WindowAttributesExtMacOS::with_fullsize_content_view: the content under the title bar
// (NSWindowStyleMaskFullSizeContentView).
pub fn platform_native_window_set_fullsize_content(platform_native_handle_t h, bool fullsize):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var style = mac_style_mask(win)
    u64 bit = 32768
    if fullsize {
        style = style | bit
    } else if (style & bit) != 0 {
        style = style ^ bit
    }
    mac_set_style_mask(win, style)
    return true
}

pub fn platform_native_window_fullsize_content(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    return (mac_style_mask(win) & (32768 as u64)) != 0
}

fn mac_appearance_named(string name):anyptr {
    var constant = mac_pasteboard_type(name)
    if constant == (0 as anyptr) { return 0 as anyptr }
    return mac_send_obj1(mac_get_class('NSAppearance'), mac_sel('appearanceNamed:'), constant)
}

// Window::set_theme (winit theme_to_appearance): the window's appearance, Aqua or Dark Aqua, or
// none to follow the application's. APPEARANCE_SYSTEM is none (view.rs window_theme: macOS knows
// the system's).
pub fn platform_native_window_set_theme(platform_native_handle_t h, int appearance):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var named = 0 as anyptr
    if appearance == APPEARANCE_LIGHT { named = mac_appearance_named('NSAppearanceNameAqua') }
    if appearance == APPEARANCE_DARK { named = mac_appearance_named('NSAppearanceNameDarkAqua') }
    mac_send_void1(win, mac_sel('setAppearance:'), named)
    return true
}

// winit appearance_to_theme: whether an appearance is closer to Dark Aqua than to Aqua.
fn mac_appearance_dark(anyptr appearance):bool {
    var aqua = mac_pasteboard_type('NSAppearanceNameAqua')
    var dark = mac_pasteboard_type('NSAppearanceNameDarkAqua')
    if aqua == (0 as anyptr) || dark == (0 as anyptr) { return false }
    var names = vec<u64>.alloc(&ac.heap, 0, 0)
    names.push(aqua as u64)
    names.push(dark as u64)
    var array = mac_send_data(mac_get_class('NSArray'), mac_sel('arrayWithObjects:count:'), &names[0] as anyptr, 2 as u64)
    if array == (0 as anyptr) { return false }
    var best = mac_send_obj1(appearance, mac_sel('bestMatchFromAppearancesWithNames:'), array)
    if best == (0 as anyptr) { return false }
    return mac_bool(mac_send_obj1_bool(best, mac_sel('isEqualToString:'), dark))
}

// platform::system_dark on macOS: winit's Window::theme() is Dark: the window's appearance if it
// has one, else the application's effective appearance.
pub fn platform_native_system_dark(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win != (0 as anyptr) {
        var own = mac_send_obj(win, mac_sel('appearance'))
        if own != (0 as anyptr) { return mac_appearance_dark(own) }
    }
    var app = mac_shared_app()
    if app == (0 as anyptr) { return false }
    if !mac_bool(mac_send_obj1_bool(app, mac_sel('respondsToSelector:'), mac_sel('effectiveAppearance'))) { return false }
    var effective = mac_send_obj(app, mac_sel('effectiveAppearance'))
    if effective == (0 as anyptr) { return false }
    return mac_appearance_dark(effective)
}

// platform::text_scale: macOS has no text size setting.
pub fn platform_native_text_scale(platform_native_handle_t h):f32 {
    return 1.0
}

// Window::scale_factor: the backing store's pixels per point, 0 if there is no window.
pub fn platform_native_window_scale(platform_native_handle_t h):f32 {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return 0.0 }
    return mac_send_f64(win, mac_sel('backingScaleFactor')) as f32
}

// What the runner was last told of the window: one that moves to a screen of another scale gets
// DPI_CHANGED (a = 96 dots per inch at 1), as viewDidChangeBackingProperties tells Rust's view,
// and one that becomes or stops being the key window FOCUS or BLUR (windowDidBecomeKey,
// windowDidResignKey).

fn mac_check_window():void {
    var i = 0
    for i < g_mac_live_count {
        var id = g_mac_live_windows[i]
        g_mac_event_window = id
        var h = platform_native_handle_t{kind: PLATFORM_HANDLE_APPKIT_WINDOW, id: id}
        var key = 0
        if platform_native_window_has_focus(h) { key = 1 }
        if key != g_mac_live_key[i] {
            g_mac_live_key[i] = key
            if key == 1 {
                mac_push_event(PLATFORM_NATIVE_EVENT_FOCUS, 0, 0, 0, 0)
            } else {
                mac_push_event(PLATFORM_NATIVE_EVENT_BLUR, 0, 0, 0, 0)
            }
        }
        var scale = platform_native_window_scale(h)
        if scale > 0.0 as f32 && scale != g_mac_live_scale[i] {
            var first_scale = g_mac_live_scale[i] == 0.0 as f32
            g_mac_live_scale[i] = scale
            if !first_scale {
                mac_push_event(PLATFORM_NATIVE_EVENT_DPI_CHANGED, (scale * 96.0 as f32) as i32, 0, 0, 0)
            }
        }
        i += 1
    }
    g_mac_event_window = 0
}

// Window::has_focus: the key window.
pub fn platform_native_window_has_focus(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    return mac_bool(mac_send_u64(win, mac_sel('isKeyWindow')) as i32)
}

// platform::show_window on macOS: a window that takes the keyboard shows as winit's set_visible
// does (makeKeyAndOrderFront), one that does not comes to the front without becoming key.
pub fn platform_native_window_show_focused(platform_native_handle_t h, bool focused):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_launch_app()
    if focused {
        mac_send_void1(win, mac_sel('makeKeyAndOrderFront:'), 0 as anyptr)
    } else {
        mac_send_void1(win, mac_sel('orderFront:'), 0 as anyptr)
    }
    // AppKit keeps the window back until its next look for events. One that has its frame goes to
    // the screen now, with it.
    if mac_presenter_find(win as u64) >= 0 { mac_send_void0(mac_get_class('CATransaction'), mac_sel('flush')) }
    return true
}

// WindowAttributesExtWindows::with_skip_taskbar: Windows only.
pub fn platform_native_window_set_skip_taskbar(platform_native_handle_t h, bool skip):bool {
    return false
}

// platform::set_app_id: Windows' AppUserModelID; macOS knows the app by its bundle.
pub fn platform_native_set_app_id(string id):bool {
    return false
}

// WindowAttributes::with_window_icon: the icon of Windows and X11 windows; a macOS window has
// none of its own (winit ignores it there), the Dock shows the app's.
pub fn platform_native_window_set_icon(platform_native_handle_t h, bitmap_t icon):bool {
    return false
}

// ---- Screens (winit appkit monitor.rs, platform/apple.rs work_area) ----

fn mac_screen_number(anyptr screen):u32 {
    var device = mac_send_obj(screen, mac_sel('deviceDescription'))
    if device == (0 as anyptr) { return 0 as u32 }
    var number = mac_send_obj1(device, mac_sel('objectForKey:'), mac_ns('NSScreenNumber'))
    if number == (0 as anyptr) { return 0 as u32 }
    return (mac_send_u64(number, mac_sel('unsignedIntValue')) & 0xFFFFFFFF) as u32
}

// winit's MonitorHandle::ns_screen: the NSScreen of a display.
fn mac_screen_of(u32 display):anyptr {
    var screens = mac_send_obj(mac_get_class('NSScreen'), mac_sel('screens'))
    if screens == (0 as anyptr) { return 0 as anyptr }
    var count = mac_send_u64(screens, mac_sel('count'))
    u64 i = 0
    for i < count {
        var screen = mac_send_index_obj(screens, mac_sel('objectAtIndex:'), i)
        if screen != (0 as anyptr) && mac_screen_number(screen) == display { return screen }
        i += 1
    }
    return 0 as anyptr
}

// One display as winit's MonitorHandle gives it: CGDisplayBounds in points times the screen's
// backing scale, with the work area of apple.rs work_area.
fn mac_monitor(u32 display, u32 main):platform_native_monitor_t {
    var out = platform_native_monitor_t{scale: 1.0}
    var bounds_sym = mac_sym('CGDisplayBounds')
    if bounds_sym == (0 as anyptr) { return out }
    var bc = mac_closure_t{addr: bounds_sym}
    var bounds_fn = (&bc as anyptr) as mac_display_bounds_fn_t
    var b = bounds_fn(display)
    var screen = mac_screen_of(display)
    f64 scale = 1.0
    if screen != (0 as anyptr) {
        scale = mac_send_f64(screen, mac_sel('backingScaleFactor'))
        if scale <= 0.0 { scale = 1.0 }
    }
    out.scale = scale as f32
    out.primary = display == main
    out.physical = render.rect_new(libc.round(b.x * scale) as f32, libc.round(b.y * scale) as f32, libc.round(b.w * scale) as f32, libc.round(b.h * scale) as f32)
    if screen != (0 as anyptr) {
        var frame = mac_send_rect(screen, mac_sel('frame'))
        var visible = mac_send_rect(screen, mac_sel('visibleFrame'))
        out.has_work = true
        out.work = platform_apple_work_area(platform_work_area_args_t{
            frame: render.rect_new(frame.x as f32, frame.y as f32, frame.w as f32, frame.h as f32),
            visible: render.rect_new(visible.x as f32, visible.y as f32, visible.w as f32, visible.h as f32),
            monitor: out.physical,
            scale: scale as f32,
        })
    }
    return out
}

fn mac_main_display():u32 {
    var main_sym = mac_sym('CGMainDisplayID')
    if main_sym == (0 as anyptr) { return 0 as u32 }
    var mc = mac_closure_t{addr: main_sym}
    var main_fn = (&mc as anyptr) as mac_main_display_fn_t
    return main_fn()
}

// Window::available_monitors (winit monitor.rs): the active displays in CGGetActiveDisplayList's
// order, each with its scale and work area. None without a window.
pub fn platform_native_monitors(platform_native_handle_t h):vec<platform_native_monitor_t> {
    var out = vec<platform_native_monitor_t>.alloc(&ac.heap, platform_native_monitor_t{}, 0)
    if mac_nswindow(h) == (0 as anyptr) { return out }
    var list_sym = mac_sym('CGGetActiveDisplayList')
    if list_sym == (0 as anyptr) { return out }
    var lc = mac_closure_t{addr: list_sym}
    var list_fn = (&lc as anyptr) as mac_display_list_fn_t
    var displays = vec<u32>.alloc(&ac.heap, 0, 32)
    u32 count = 0
    if list_fn(32 as u32, &displays[0] as anyptr, &count as anyptr) != 0 { return out }
    var main = mac_main_display()
    var i = 0
    for i < (count as int) {
        out.push(mac_monitor(displays[i], main))
        i += 1
    }
    return out
}

// Window::current_monitor (winit window_delegate.rs): the display of the window's screen, by its
// bounds in physical pixels (screens::bounds). False off every screen.
pub fn platform_native_window_current_monitor(platform_native_handle_t h):(bool, render.rect_t) {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return (false, render.rect_t{}) }
    var screen = mac_send_obj(win, mac_sel('screen'))
    if screen == (0 as anyptr) { return (false, render.rect_t{}) }
    var display = mac_screen_number(screen)
    if display == 0 { return (false, render.rect_t{}) }
    var monitor = mac_monitor(display, mac_main_display())
    return (true, monitor.physical)
}

// ---- File dialogs (platform/apple/file_dialog.rs) ----

// The dialog waiting for the run loop's timer, and the paths of the one that closed.
type mac_dialog_job_t = struct {
    bool pending
    // The window that showed the dialog, whose answer the event carries.
    u64 window
    u64 request
    file_dialog_t dialog
    bool has_answer
    bool answer_ok
    vec<string> answer
    bool has_result
    u64 result_request
    vec<string> result
}

mac_dialog_job_t g_mac_dialog = mac_dialog_job_t{}

fn mac_empty_paths():vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

// The panel of present, set as `dialog` asks: an NSSavePanel or NSOpenPanel.
fn mac_file_dialog_panel(file_dialog_t dialog):anyptr {
    var save = dialog.kind == FILE_DIALOG_SAVE_FILE
    var panel = 0 as anyptr
    if save {
        panel = mac_send_obj(mac_get_class('NSSavePanel'), mac_sel('savePanel'))
    } else {
        panel = mac_send_obj(mac_get_class('NSOpenPanel'), mac_sel('openPanel'))
    }
    if panel == (0 as anyptr) { return panel }
    if save {
        mac_send_bool_void(panel, mac_sel('setCanCreateDirectories:'), 1)
        if dialog.has_file_name {
            var name = mac_ns(dialog.file_name)
            if name != (0 as anyptr) { mac_send_void1(panel, mac_sel('setNameFieldStringValue:'), name) }
        }
    } else {
        var folder = dialog.kind == FILE_DIALOG_OPEN_FOLDER
        var many = dialog.kind == FILE_DIALOG_OPEN_FILES
        i32 files = 1
        if folder { files = 0 }
        i32 dirs = 0
        if folder { dirs = 1 }
        i32 multiple = 0
        if many { multiple = 1 }
        mac_send_bool_void(panel, mac_sel('setCanChooseFiles:'), files)
        mac_send_bool_void(panel, mac_sel('setCanChooseDirectories:'), dirs)
        mac_send_bool_void(panel, mac_sel('setAllowsMultipleSelection:'), multiple)
    }
    if dialog.has_title {
        var title = mac_ns(dialog.title)
        if title != (0 as anyptr) { mac_send_void1(panel, mac_sel('setMessage:'), title) }
    }
    if dialog.has_directory {
        var directory = mac_ns(dialog.directory)
        if directory != (0 as anyptr) {
            var uc = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
            var url_fn = (&uc as anyptr) as mac_send_url_fn_t
            var url = url_fn(mac_get_class('NSURL'), mac_sel('fileURLWithPath:isDirectory:'), directory, 1)
            if url != (0 as anyptr) { mac_send_void1(panel, mac_sel('setDirectoryURL:'), url) }
        }
    }
    if dialog.filters.len() > 0 {
        // Linked by the framework so that UTType exists.
        mac_dlopen(mac_cstr('/System/Library/Frameworks/UniformTypeIdentifiers.framework/UniformTypeIdentifiers'), 2)
        var uttype = mac_get_class('UTType')
        var types = mac_send_obj(mac_get_class('NSMutableArray'), mac_sel('array'))
        if uttype != (0 as anyptr) && types != (0 as anyptr) {
            var i = 0
            for i < dialog.filters.len() {
                var j = 0
                for j < dialog.filters[i].extensions.len() {
                    var extension = mac_ns(dialog.filters[i].extensions[j])
                    if extension != (0 as anyptr) {
                        var kind = mac_send_obj1(uttype, mac_sel('typeWithFilenameExtension:'), extension)
                        if kind != (0 as anyptr) { mac_send_void1(types, mac_sel('addObject:'), kind) }
                    }
                    j += 1
                }
                i += 1
            }
            mac_send_void1(panel, mac_sel('setAllowedContentTypes:'), types)
        }
    }
    return panel
}

fn mac_url_path(anyptr url):string {
    return mac_rust_string(mac_send_obj(url, mac_sel('path')))
}

// file_dialog.rs present: runs the dialog; (true, paths) once chosen, (false, _) if cancelled.
fn mac_file_dialog_present(file_dialog_t dialog):(bool, vec<string>) {
    var panel = mac_file_dialog_panel(dialog)
    if panel == (0 as anyptr) { return (false, mac_empty_paths()) }
    if g_mac_dialog.has_answer {
        // Test hook: the user's answer, in place of running the panel.
        g_mac_dialog.has_answer = false
        return (g_mac_dialog.answer_ok && g_mac_dialog.answer.len() > 0, g_mac_dialog.answer)
    }
    var response = mac_send_u64(panel, mac_sel('runModal')) as i64
    if response != 1 { return (false, mac_empty_paths()) }
    var paths = mac_empty_paths()
    if dialog.kind == FILE_DIALOG_SAVE_FILE {
        var url = mac_send_obj(panel, mac_sel('URL'))
        if url == (0 as anyptr) { return (false, paths) }
        paths.push(mac_url_path(url))
        return (true, paths)
    }
    var urls = mac_send_obj(panel, mac_sel('URLs'))
    if urls == (0 as anyptr) { return (false, paths) }
    var count = mac_send_u64(urls, mac_sel('count'))
    u64 i = 0
    for i < count {
        paths.push(mac_url_path(mac_send_index_obj(urls, mac_sel('objectAtIndex:'), i)))
        i += 1
    }
    return (paths.len() > 0, paths)
}

// The request's answer, for the runner to take (Event::FileDialog through the proxy).
fn mac_file_dialog_done(u64 request, bool shown, vec<string> paths):void {
    g_mac_dialog.has_result = true
    g_mac_dialog.result_request = request
    g_mac_dialog.result = paths
    i32 a = 0
    if shown { a = 1 }
    g_mac_event_window = g_mac_dialog.window
    mac_push_event(PLATFORM_NATIVE_EVENT_FILE_DIALOG, a, 0, request, 0 as i64)
}

// file_dialog.rs run: the timer fired; runs the dialog and hands over what was chosen, empty if
// cancelled.
fn mac_file_dialog_fire(anyptr timer, anyptr info):void {
    if !g_mac_dialog.pending { return }
    g_mac_dialog.pending = false
    var outcome = mac_file_dialog_present(g_mac_dialog.dialog)
    var paths = outcome[1]
    if !outcome[0] { paths = mac_empty_paths() }
    mac_file_dialog_done(g_mac_dialog.request, true, paths)
}

// platform::show_file_dialog (file_dialog.rs show): opens `dialog` from a one-shot timer on the
// main run loop, outside event handling, and answers `request` with a FILE_DIALOG event. A timer
// that cannot be made answers at once that the dialog could not be shown.
pub fn platform_native_show_file_dialog(platform_native_handle_t h, u64 request, file_dialog_t dialog):bool {
    g_mac_dialog.window = h.id
    var now_sym = mac_sym('CFAbsoluteTimeGetCurrent')
    var create_sym = mac_sym('CFRunLoopTimerCreate')
    var main_sym = mac_sym('CFRunLoopGetMain')
    var add_sym = mac_sym('CFRunLoopAddTimer')
    var release_sym = mac_sym('CFRelease')
    var mode_sym = mac_sym('kCFRunLoopDefaultMode')
    if now_sym == (0 as anyptr) || create_sym == (0 as anyptr) || main_sym == (0 as anyptr) || add_sym == (0 as anyptr) || release_sym == (0 as anyptr) || mode_sym == (0 as anyptr) {
        mac_file_dialog_done(request, false, mac_empty_paths())
        return false
    }
    g_mac_dialog.pending = true
    g_mac_dialog.request = request
    g_mac_dialog.dialog = dialog
    var nc = mac_closure_t{addr: now_sym}
    var now_fn = (&nc as anyptr) as mac_now_fn_t
    var tc = mac_closure_t{addr: create_sym}
    var create_fn = (&tc as anyptr) as mac_timer_create_fn_t
    var timer = create_fn(0 as anyptr, now_fn(), 0.0, 0 as u64, 0 as i64, libc.to_cfn(mac_file_dialog_fire as anyptr), 0 as anyptr)
    if timer == (0 as anyptr) {
        g_mac_dialog.pending = false
        mac_file_dialog_done(request, false, mac_empty_paths())
        return false
    }
    var mc = mac_closure_t{addr: main_sym}
    var main_fn = (&mc as anyptr) as mac_run_loop_fn_t
    var ac_c = mac_closure_t{addr: add_sym}
    var add_fn = (&ac_c as anyptr) as mac_add_timer_fn_t
    var mode = *((mode_sym as int) as anyptr as ptr<anyptr>)
    add_fn(main_fn(), timer, mode)
    var rc = mac_closure_t{addr: release_sym}
    var release_fn = (&rc as anyptr) as mac_cf_release_fn_t
    release_fn(timer)
    return true
}

// A pump that does not wait leaves the main run loop's timers due: the dialog's timer fires here,
// as it would in the event loop's wait.
fn mac_file_dialog_pump():void {
    if !g_mac_dialog.pending { return }
    var run_sym = mac_sym('CFRunLoopRunInMode')
    var mode_sym = mac_sym('kCFRunLoopDefaultMode')
    if run_sym == (0 as anyptr) || mode_sym == (0 as anyptr) { return }
    var c = mac_closure_t{addr: run_sym}
    var run_fn = (&c as anyptr) as mac_run_in_mode_fn_t
    var mode = *((mode_sym as int) as anyptr as ptr<anyptr>)
    run_fn(mode, 0.0, 1 as u8)
}

// The paths of the dialog that answered `request`, taken.
pub fn platform_native_file_dialog_paths(u64 request):vec<string> {
    if !g_mac_dialog.has_result || g_mac_dialog.result_request != request { return mac_empty_paths() }
    g_mac_dialog.has_result = false
    return g_mac_dialog.result
}

// Test hook: the next dialog closes with `paths` chosen (`ok`), or cancelled, instead of running
// its panel.
pub fn platform_native_test_file_dialog_answer(bool ok, vec<string> paths):void {
    g_mac_dialog.has_answer = true
    g_mac_dialog.answer_ok = ok
    g_mac_dialog.answer = paths
}

// Test hook: what present sets the panel of `dialog` to, read back without running it.
pub fn platform_native_test_file_dialog_panel(file_dialog_t dialog):platform_native_panel_info_t {
    var out = platform_native_panel_info_t{}
    if !mac_init() { return out }
    var panel = mac_file_dialog_panel(dialog)
    if panel == (0 as anyptr) { return out }
    out.ok = true
    out.save = dialog.kind == FILE_DIALOG_SAVE_FILE
    if !out.save {
        out.can_choose_files = mac_bool(mac_send_u64(panel, mac_sel('canChooseFiles')) as i32)
        out.can_choose_directories = mac_bool(mac_send_u64(panel, mac_sel('canChooseDirectories')) as i32)
        out.multiple = mac_bool(mac_send_u64(panel, mac_sel('allowsMultipleSelection')) as i32)
    }
    out.can_create_directories = mac_bool(mac_send_u64(panel, mac_sel('canCreateDirectories')) as i32)
    out.message = mac_rust_string(mac_send_obj(panel, mac_sel('message')))
    out.name = mac_rust_string(mac_send_obj(panel, mac_sel('nameFieldStringValue')))
    var url = mac_send_obj(panel, mac_sel('directoryURL'))
    if url != (0 as anyptr) { out.directory = mac_url_path(url) }
    var types = mac_send_obj(panel, mac_sel('allowedContentTypes'))
    if types != (0 as anyptr) { out.content_types = mac_send_u64(types, mac_sel('count')) as int }
    return out
}

// ---- Watching the screens (platform/apple/delegate.rs watch_screens) ----

type mac_add_observer_fn_t = fn(anyptr, anyptr, anyptr, anyptr, anyptr, anyptr):void
type mac_post_note_fn_t = fn(anyptr, anyptr, anyptr, anyptr):void

u64 g_mac_screen_observer = 0

// applicationDidChangeScreenParameters: the screens changed.
fn mac_screens_changed(anyptr observer, anyptr cmd, anyptr note):void {
    g_mac_event_window = 0
    mac_push_event(PLATFORM_NATIVE_EVENT_SCREENS, 0, 0, 0 as u64, 0 as i64)
}

// platform::watch_screens: a SCREENS event whenever screens are connected, removed or rearranged,
// or their work areas change. Rust adds the method to winit's application delegate; this backend
// has none, so an object of its own observes the same notification. Once.
pub fn platform_native_watch_screens():bool {
    if g_mac_screen_observer != 0 { return true }
    if !mac_init() { return false }
    var alloc_pair = mac_sym('objc_allocateClassPair')
    var add_method = mac_sym('class_addMethod')
    var register = mac_sym('objc_registerClassPair')
    if alloc_pair == (0 as anyptr) || add_method == (0 as anyptr) || register == (0 as anyptr) { return false }
    var cls = mac_get_class('CPUIScreenObserver')
    if cls == (0 as anyptr) {
        var ac_c = mac_closure_t{addr: alloc_pair}
        var alloc_fn = (&ac_c as anyptr) as mac_alloc_class_fn_t
        cls = alloc_fn(mac_get_class('NSObject'), mac_cstr('CPUIScreenObserver'), 0 as u64)
        if cls == (0 as anyptr) { return false }
        var am = mac_closure_t{addr: add_method}
        var add_fn = (&am as anyptr) as mac_add_method_fn_t
        add_fn(cls, mac_sel('screensChanged:'), libc.to_cfn(mac_screens_changed as anyptr), mac_cstr('v@:@'))
        var rc = mac_closure_t{addr: register}
        var register_fn = (&rc as anyptr) as mac_void_obj_fn_t
        register_fn(cls)
    }
    var observer = mac_send_obj(mac_send_obj(cls, mac_sel('alloc')), mac_sel('init'))
    if observer == (0 as anyptr) { return false }
    var name = mac_pasteboard_type('NSApplicationDidChangeScreenParametersNotification')
    var center = mac_send_obj(mac_get_class('NSNotificationCenter'), mac_sel('defaultCenter'))
    if name == (0 as anyptr) || center == (0 as anyptr) { return false }
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_add_observer_fn_t
    f(center, mac_sel('addObserver:selector:name:object:'), observer, mac_sel('screensChanged:'), name, 0 as anyptr)
    g_mac_screen_observer = observer as u64
    return true
}

// Test hook: posts the notification AppKit posts when the screens change.
pub fn platform_native_test_post_screens_changed():bool {
    if g_mac_screen_observer == 0 { return false }
    var name = mac_pasteboard_type('NSApplicationDidChangeScreenParametersNotification')
    var center = mac_send_obj(mac_get_class('NSNotificationCenter'), mac_sel('defaultCenter'))
    if name == (0 as anyptr) || center == (0 as anyptr) { return false }
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&c as anyptr) as mac_post_note_fn_t
    f(center, mac_sel('postNotificationName:object:'), name, 0 as anyptr)
    return true
}

// ---- What other programs drag over a window (platform/apple/drop.rs) ----
//
// Files, text and links, through the drag destination of the window's view, which also reports
// where the pointer is. The view is registered for them, and its class given the destination
// methods where it has none.

// NSDragOperationNone, Copy and Generic: what the window answers, as it takes a copy of what is
// dragged and never moves it away from its source.
const MAC_DRAG_NONE = 0
const MAC_DRAG_COPY = 1
const MAC_DRAG_GENERIC = 4

type mac_send_obj2_fn_t = fn(anyptr, anyptr, anyptr, anyptr):anyptr
type mac_send_convert_fn_t = fn(anyptr, anyptr, f64, f64, anyptr):mac_point_t
type mac_send_bool_obj_fn_t = fn(anyptr, anyptr, i32):anyptr

// TARGETS: the drop target of each view that has one, by the view's address.
[u64; 32] g_mac_drop_views = []
bool g_mac_drop_ready = false
type mac_drop_table_t = struct {
    vec<platform_drop_state_t> states
}
var g_mac_drop_table = mac_drop_table_t{}
int g_mac_drop_count = 0

fn mac_drop_state(int slot):ptr<platform_drop_state_t> {
    return &g_mac_drop_table.states[slot]
}

fn mac_drop_slot(u64 view):int {
    var i = 0
    for i < g_mac_drop_count {
        if g_mac_drop_views[i] == view { return i }
        i += 1
    }
    return -1
}

// register: makes `view` take what it is sent: files, text and links.
fn mac_drop_register(anyptr view):bool {
    if view == (0 as anyptr) { return false }
    if !g_mac_drop_ready {
        g_mac_drop_table.states = vec<platform_drop_state_t>.alloc(&ac.heap, platform_drop_state_t{}, 0)
        g_mac_drop_ready = true
    }
    var slot = mac_drop_slot(view as u64)
    if slot < 0 {
        if g_mac_drop_count >= 32 { return false }
        slot = g_mac_drop_count
        g_mac_drop_views[slot] = view as u64
        g_mac_drop_count += 1
        if slot < g_mac_drop_table.states.len() {
            g_mac_drop_table.states[slot] = platform_drop_state_new()
        } else {
            g_mac_drop_table.states.push(platform_drop_state_new())
        }
    }
    // The older name of files too, which some programs still write.
    var types = mac_send_obj(mac_get_class('NSMutableArray'), mac_sel('array'))
    if types == (0 as anyptr) { return false }
    mac_send_void1(types, mac_sel('addObject:'), mac_pasteboard_type('NSPasteboardTypeFileURL'))
    mac_send_void1(types, mac_sel('addObject:'), mac_ns('NSFilenamesPboardType'))
    mac_send_void1(types, mac_sel('addObject:'), mac_pasteboard_type('NSPasteboardTypeString'))
    mac_send_void1(types, mac_sel('addObject:'), mac_pasteboard_type('NSPasteboardTypeURL'))
    mac_send_void1(view, mac_sel('registerForDraggedTypes:'), types)
    return true
}

// DropTarget::drop: forgets the view's target and unregisters it.
fn mac_drop_forget(anyptr view):void {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return }
    var last = g_mac_drop_count - 1
    g_mac_drop_views[slot] = g_mac_drop_views[last]
    g_mac_drop_table.states[slot] = g_mac_drop_table.states[last]
    g_mac_drop_views[last] = 0
    g_mac_drop_count = last
    mac_send_void0(view, mac_sel('unregisterDraggedTypes'))
}

// add_methods: the drag destination methods on `cls`, the view's. class_addMethod adds only where
// the class has no such method itself, so a class gets them once and NSView is unchanged.
fn mac_drop_add_methods(anyptr cls):bool {
    var add_method = mac_sym('class_addMethod')
    if add_method == (0 as anyptr) || cls == (0 as anyptr) { return false }
    var am = mac_closure_t{addr: add_method}
    var add_fn = (&am as anyptr) as mac_add_method_fn_t
    var entered = libc.to_cfn(mac_drop_dragging as anyptr)
    add_fn(cls, mac_sel('draggingEntered:'), entered, mac_cstr('Q@:@'))
    add_fn(cls, mac_sel('draggingUpdated:'), entered, mac_cstr('Q@:@'))
    add_fn(cls, mac_sel('draggingExited:'), libc.to_cfn(mac_drop_dragging_exited as anyptr), mac_cstr('v@:@'))
    add_fn(cls, mac_sel('performDragOperation:'), libc.to_cfn(mac_drop_perform_drag as anyptr), mac_cstr('B@:@'))
    return true
}

// file_query: the classes a pasteboard is read as to get files: NSURL, of file URLs only. It reads
// what is written as file URLs and as the older list of paths alike.
fn mac_drop_file_query():(anyptr, anyptr) {
    var classes = mac_send_obj1(mac_get_class('NSArray'), mac_sel('arrayWithObject:'), mac_get_class('NSURL'))
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var number = (&c as anyptr) as mac_send_bool_obj_fn_t
    var yes = number(mac_get_class('NSNumber'), mac_sel('numberWithBool:'), 1)
    var key = mac_pasteboard_type('NSPasteboardURLReadingFileURLsOnlyKey')
    var two = (&c as anyptr) as mac_send_obj2_fn_t
    var options = two(mac_get_class('NSDictionary'), mac_sel('dictionaryWithObject:forKey:'), yes, key)
    return (classes, options)
}

fn mac_drop_has_type(anyptr board, anyptr name):bool {
    if name == (0 as anyptr) { return false }
    var types = mac_send_obj1(mac_get_class('NSArray'), mac_sel('arrayWithObject:'), name)
    var found = mac_send_obj1(board, mac_sel('availableTypeFromArray:'), types)
    return found != (0 as anyptr)
}

// kinds: what a drag carries that the window takes. A drag of files may carry their names as text
// too, which is not text to insert: files are not also text.
fn mac_drop_kinds(anyptr board):platform_drop_kinds_t {
    var query = mac_drop_file_query()
    var files = mac_bool(mac_send_obj2_bool(board, mac_sel('canReadObjectForClasses:options:'), query[0], query[1]))
    var text = mac_drop_has_type(board, mac_pasteboard_type('NSPasteboardTypeString')) || mac_drop_has_type(board, mac_pasteboard_type('NSPasteboardTypeURL'))
    return platform_drop_kinds_new(files, text && !files)
}

// files: the files of a drag, by their paths.
fn mac_drop_files(anyptr board):vec<string> {
    var paths = vec<string>.alloc(&ac.heap, '', 0)
    var query = mac_drop_file_query()
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var two = (&c as anyptr) as mac_send_obj2_fn_t
    var list = two(board, mac_sel('readObjectsForClasses:options:'), query[0], query[1])
    if list == (0 as anyptr) { return paths }
    var count = mac_send_u64(list, mac_sel('count'))
    u64 i = 0
    for i < count {
        var url = mac_send_index_obj(list, mac_sel('objectAtIndex:'), i)
        paths.push(mac_url_path(url))
        i += 1
    }
    return paths
}

// text: the text of a drag, or the address of a link, with \n for line breaks; (false, _) for none.
fn mac_drop_text(anyptr board):(bool, string) {
    var text = mac_send_obj1(board, mac_sel('stringForType:'), mac_pasteboard_type('NSPasteboardTypeString'))
    if text == (0 as anyptr) {
        text = mac_send_obj1(board, mac_sel('stringForType:'), mac_pasteboard_type('NSPasteboardTypeURL'))
    }
    var s = mac_drop_crlf(mac_rust_string(text))
    return (s.len() > 0, s)
}

// str::replace("\r\n", "\n"): a lone \r stays.
fn mac_drop_crlf(string s):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var changed = false
    var i = 0
    for i < s.len() {
        if s[i] == 13 && i + 1 < s.len() && s[i + 1] == 10 {
            changed = true
        } else {
            out.push(s[i])
        }
        i += 1
    }
    if !changed || out.len() == 0 { return s }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// place: where the drag is in `view`, in logical pixels from its top left.
fn mac_drop_place(anyptr view, anyptr info):(f32, f32) {
    var in_window = mac_send_point(info, mac_sel('draggingLocation'))
    var c = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var convert = (&c as anyptr) as mac_send_convert_fn_t
    var at = convert(view, mac_sel('convertPoint:fromView:'), in_window.x, in_window.y, 0 as anyptr)
    var y = at.y
    if !mac_bool(mac_send_u64(view, mac_sel('isFlipped')) as i32) {
        var bounds = mac_send_rect(view, mac_sel('bounds'))
        y = bounds.h - at.y
    }
    return (at.x as f32, y as f32)
}

// operation: what the window answers a drag whose source allows `mask`: a copy, or what the
// source leaves to the destination. Moving or linking is left to the source's other destinations.
fn mac_drop_operation(anyptr info):u64 {
    var mask = mac_send_u64(info, mac_sel('draggingSourceOperationMask'))
    if (mask & (MAC_DRAG_COPY as u64)) != 0 { return MAC_DRAG_COPY as u64 }
    if (mask & (MAC_DRAG_GENERIC as u64)) != 0 { return MAC_DRAG_GENERIC as u64 }
    return MAC_DRAG_NONE as u64
}

// dragging: the drag in `info` has entered the view or moved in it.
fn mac_drop_dragging(anyptr view, anyptr cmd, anyptr info):u64 {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return MAC_DRAG_NONE as u64 }
    var board = mac_send_obj(info, mac_sel('draggingPasteboard'))
    var kinds = mac_drop_kinds(board)
    var operation = mac_drop_operation(info)
    if !platform_drop_kinds_any(kinds) || operation == (MAC_DRAG_NONE as u64) {
        mac_drop_state(slot).left()
        mac_drop_redraw(view)
        return MAC_DRAG_NONE as u64
    }
    var at = mac_drop_place(view, info)
    mac_drop_state(slot).over(kinds, at[0], at[1])
    mac_drop_redraw(view)
    return operation
}

fn mac_drop_dragging_exited(anyptr view, anyptr cmd, anyptr info):void {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return }
    mac_drop_state(slot).left()
    mac_drop_redraw(view)
}

fn mac_drop_perform_drag(anyptr view, anyptr cmd, anyptr info):i32 {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return 0 }
    var board = mac_send_obj(info, mac_sel('draggingPasteboard'))
    var kinds = mac_drop_kinds(board)
    var files = vec<string>.alloc(&ac.heap, '', 0)
    if kinds.files { files = mac_drop_files(board) }
    var text = (false, '')
    if kinds.text { text = mac_drop_text(board) }
    var taken = files.len() > 0 || text[0]
    if taken {
        var at = mac_drop_place(view, info)
        mac_drop_state(slot).dropped(files, text[0], text[1], at[0], at[1])
    } else {
        mac_drop_state(slot).left()
    }
    mac_drop_redraw(view)
    if taken { return 1 }
    return 0
}

// Shared::redraw: asks the window for a frame (request_redraw).
fn mac_drop_redraw(anyptr view):void {
    var win = mac_send_obj(view, mac_sel('window'))
    if win == (0 as anyptr) { return }
    g_mac_event_window = win as u64
    mac_push_event(PLATFORM_NATIVE_EVENT_PAINT, 0, 0, 0 as u64, 0 as i64)
}

// DropTarget::attach: the window's view takes drops; false where the window has no view.
pub fn platform_native_attach_drops(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    var view = mac_send_obj(win, mac_sel('contentView'))
    if view == (0 as anyptr) { return false }
    var gc = mac_closure_t{addr: mac_sym('object_getClass')}
    if gc.addr == (0 as anyptr) { return false }
    var get_fn = (&gc as anyptr) as mac_obj_fn_t
    mac_drop_add_methods(get_fn(view))
    return mac_drop_register(view)
}

// DropTarget::take: what was dragged over the window or dropped on it since the last call.
pub fn platform_native_take_drops(platform_native_handle_t h):(bool, platform_drops_t) {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return (false, platform_drops_new()) }
    return platform_native_drop_take(mac_send_obj(win, mac_sel('contentView')))
}

// DropTarget's Drop: the view takes no more drops.
pub fn platform_native_detach_drops(platform_native_handle_t h):void {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return }
    mac_drop_forget(mac_send_obj(win, mac_sel('contentView')))
}

// For tests, as drop/tests.rs reaches them: register, the destination methods called as the
// system calls them, and the view's state.
pub fn platform_native_drop_register(anyptr view):bool {
    if !mac_init() { return false }
    return mac_drop_register(view)
}
pub fn platform_native_drop_forget(anyptr view):void { mac_drop_forget(view) }
pub fn platform_native_drop_dragging(anyptr view, anyptr info):u64 {
    return mac_drop_dragging(view, mac_sel('draggingEntered:'), info)
}
pub fn platform_native_drop_perform(anyptr view, anyptr info):bool {
    return mac_drop_perform_drag(view, mac_sel('performDragOperation:'), info) != 0
}
pub fn platform_native_drop_take(anyptr view):(bool, platform_drops_t) {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return (false, platform_drops_new()) }
    return mac_drop_state(slot).take()
}

// ---- Window delegate (winit's window_delegate.rs) ----
//
// One delegate for every window: the close button asks (WindowEvent::CloseRequested) and the window
// stays open until the runner closes it; a resize, a move and a change of visibility are told to
// the window's runner (Resized, Moved, Occluded).

u64 g_mac_window_delegate = 0

fn mac_delegate_should_close(anyptr delegate, anyptr cmd, anyptr sender):i8 {
    g_mac_event_window = sender as u64
    mac_push_event(PLATFORM_NATIVE_EVENT_CLOSE, 0, 0, 0 as u64, 0 as i64)
    g_mac_event_window = 0
    return 0 as i8
}

fn mac_note_window(anyptr note):anyptr {
    if note == (0 as anyptr) { return 0 as anyptr }
    var win = mac_send_obj(note, mac_sel('object'))
    if !mac_window_registered(win as u64) { return 0 as anyptr }
    return win
}

// windowDidResize: Resized, the content's new size in logical pixels.
fn mac_delegate_did_resize(anyptr delegate, anyptr cmd, anyptr note):void {
    var win = mac_note_window(note)
    if win == (0 as anyptr) { return }
    var cv = mac_send_obj(win, mac_sel('contentView'))
    if cv == (0 as anyptr) { return }
    var b = mac_send_rect(cv, mac_sel('bounds'))
    g_mac_event_window = win as u64
    mac_push_event(PLATFORM_NATIVE_EVENT_RESIZE, b.w as i32, b.h as i32, 0 as u64, 0 as i64)
    g_mac_event_window = 0
}

fn mac_delegate_did_move(anyptr delegate, anyptr cmd, anyptr note):void {
    var win = mac_note_window(note)
    if win == (0 as anyptr) { return }
    g_mac_event_window = win as u64
    mac_push_event(PLATFORM_NATIVE_EVENT_MOVED, 0, 0, 0 as u64, 0 as i64)
    g_mac_event_window = 0
}

// windowDidChangeOcclusionState: Occluded, when no part of the window is visible
// (NSWindowOcclusionStateVisible is 1 << 1).
fn mac_delegate_did_change_occlusion(anyptr delegate, anyptr cmd, anyptr note):void {
    var win = mac_note_window(note)
    if win == (0 as anyptr) { return }
    var state = mac_send_u64(win, mac_sel('occlusionState'))
    i32 occluded = 1
    if (state & 2) != 0 { occluded = 0 }
    g_mac_event_window = win as u64
    mac_push_event(PLATFORM_NATIVE_EVENT_OCCLUDED, occluded, 0, 0 as u64, 0 as i64)
    g_mac_event_window = 0
}

// A class of NSObject named `name` with no methods yet, made once; null if it cannot be.
fn mac_object_class(string name):anyptr {
    var existing = mac_get_class(name)
    if existing != (0 as anyptr) { return existing }
    var alloc_pair = mac_sym('objc_allocateClassPair')
    if alloc_pair == (0 as anyptr) { return 0 as anyptr }
    var ac_c = mac_closure_t{addr: alloc_pair}
    var alloc_fn = (&ac_c as anyptr) as mac_alloc_class_fn_t
    return alloc_fn(mac_get_class('NSObject'), mac_cstr(name), 0 as u64)
}

fn mac_register_class(anyptr cls):void {
    var register = mac_sym('objc_registerClassPair')
    if register == (0 as anyptr) { return }
    var rc = mac_closure_t{addr: register}
    var register_fn = (&rc as anyptr) as mac_void_obj_fn_t
    register_fn(cls)
}

fn mac_window_delegate():anyptr {
    if g_mac_window_delegate != 0 { return g_mac_window_delegate as anyptr }
    var made = mac_get_class('CPUIWindowDelegate') != (0 as anyptr)
    var cls = mac_object_class('CPUIWindowDelegate')
    if cls == (0 as anyptr) { return 0 as anyptr }
    if !made {
        var add_method = mac_sym('class_addMethod')
        if add_method == (0 as anyptr) { return 0 as anyptr }
        var am = mac_closure_t{addr: add_method}
        var add_fn = (&am as anyptr) as mac_add_method_fn_t
        add_fn(cls, mac_sel('windowShouldClose:'), libc.to_cfn(mac_delegate_should_close as anyptr), mac_cstr('c@:@'))
        add_fn(cls, mac_sel('windowDidResize:'), libc.to_cfn(mac_delegate_did_resize as anyptr), mac_cstr('v@:@'))
        add_fn(cls, mac_sel('windowDidMove:'), libc.to_cfn(mac_delegate_did_move as anyptr), mac_cstr('v@:@'))
        add_fn(cls, mac_sel('windowDidChangeOcclusionState:'), libc.to_cfn(mac_delegate_did_change_occlusion as anyptr), mac_cstr('v@:@'))
        mac_register_class(cls)
    }
    var delegate = mac_send_obj(mac_send_obj(cls, mac_sel('alloc')), mac_sel('init'))
    g_mac_window_delegate = delegate as u64
    return delegate
}

// ---- Child windows (platform/apple.rs add_child, remove_from_parent) ----

// add_child: `child` stays over `parent` (NSWindowAbove), shown as soon as it is added.
pub fn platform_native_window_add_child(platform_native_handle_t parent, platform_native_handle_t child):bool {
    var p = mac_nswindow(parent)
    var c = mac_nswindow(child)
    if p == (0 as anyptr) || c == (0 as anyptr) { return false }
    var cc = mac_closure_t{addr: g_mac_msg_send_raw as anyptr}
    var f = (&cc as anyptr) as mac_send_obj_index_void_fn_t
    f(p, mac_sel('addChildWindow:ordered:'), c, 1 as i64)
    return true
}

// remove_from_parent: a child window leaves its parent, so that it stays hidden when the parent is
// ordered in.
pub fn platform_native_window_remove_from_parent(platform_native_handle_t h):void {
    var c = mac_nswindow(h)
    if c == (0 as anyptr) { return }
    var parent = mac_send_obj(c, mac_sel('parentWindow'))
    if parent != (0 as anyptr) { mac_send_void1(parent, mac_sel('removeChildWindow:'), c) }
}

// platform::parent_attributes: a window over another has no minimize button, as it minimizes with
// it (NSWindowStyleMaskMiniaturizable is 1 << 2).
pub fn platform_native_window_without_minimize(platform_native_handle_t h):void {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return }
    mac_set_style_mask(win, mac_style_mask(win) & ~(4 as u64))
}

// platform::minimize: minimizes the window unless it minimizes only with its parent.
pub fn platform_native_window_minimize(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    if (mac_style_mask(win) & (4 as u64)) == 0 { return true }
    mac_send_void1(win, mac_sel('miniaturize:'), 0 as anyptr)
    return true
}

// ---- Application events (platform/apple/delegate.rs) ----
//
// The user quitting (from the Dock, or the system asking) is a request the runner answers by
// asking each window: terminate is cancelled and QUIT pushed, unless the session ends, which waits
// for no one. Opening the running application again pushes REOPEN.

bool g_mac_app_events = false
u64 g_mac_app_delegate = 0

// The kAEQuitReason of the quit event being handled: logging out, restarting or shutting down.
fn mac_quit_reason():u32 {
    var manager = mac_send_obj(mac_get_class('NSAppleEventManager'), mac_sel('sharedAppleEventManager'))
    if manager == (0 as anyptr) { return 0 as u32 }
    var event = mac_send_obj(manager, mac_sel('currentAppleEvent'))
    if event == (0 as anyptr) { return 0 as u32 }
    var class = (mac_send_u64(event, mac_sel('eventClass')) & 0xffffffff) as u32
    var id = (mac_send_u64(event, mac_sel('eventID')) & 0xffffffff) as u32
    // 'aevt' 'quit'
    if class != (0x61657674 as u32) || id != (0x71756974 as u32) { return 0 as u32 }
    // 'why?'
    var reason = mac_send_index_obj(event, mac_sel('attributeDescriptorForKeyword:'), 0x7768793f as u64)
    if reason == (0 as anyptr) { reason = mac_send_index_obj(event, mac_sel('paramDescriptorForKeyword:'), 0x7768793f as u64) }
    if reason == (0 as anyptr) { return 0 as u32 }
    var code = (mac_send_u64(reason, mac_sel('typeCodeValue')) & 0xffffffff) as u32
    if code == 0 { code = (mac_send_u64(reason, mac_sel('enumCodeValue')) & 0xffffffff) as u32 }
    return code
}

fn mac_session_ends(u32 reason):bool {
    // logo rlgo rrst rest rsdn shut quia
    [u32; 7] ends = [0x6c6f676f, 0x726c676f, 0x72727374, 0x72657374, 0x7273646e, 0x73687574, 0x71756961]
    var i = 0
    for i < 7 {
        if ends[i] == reason { return true }
        i += 1
    }
    return false
}

fn mac_app_should_terminate(anyptr delegate, anyptr cmd, anyptr sender):u64 {
    if mac_session_ends(mac_quit_reason()) { return 1 as u64 }
    g_mac_event_window = 0
    mac_push_event(PLATFORM_NATIVE_EVENT_QUIT, 0, 0, 0 as u64, 0 as i64)
    return 0 as u64
}

fn mac_app_should_reopen(anyptr delegate, anyptr cmd, anyptr sender, i8 visible):i8 {
    g_mac_event_window = 0
    mac_push_event(PLATFORM_NATIVE_EVENT_REOPEN, 0, 0, 0 as u64, 0 as i64)
    return 1 as i8
}

// platform::handle_app_events: from now on QUIT and REOPEN are pushed. The application's delegate
// takes the methods; one is made if it has none.
pub fn platform_native_handle_app_events():void {
    if g_mac_app_events { return }
    g_mac_app_events = true
    var app = mac_shared_app()
    if app == (0 as anyptr) { return }
    var delegate = mac_send_obj(app, mac_sel('delegate'))
    var cls = 0 as anyptr
    if delegate == (0 as anyptr) {
        cls = mac_object_class('CPUIAppDelegate')
        if cls == (0 as anyptr) { return }
    } else {
        var get_class = mac_sym('object_getClass')
        if get_class == (0 as anyptr) { return }
        var gc = mac_closure_t{addr: get_class}
        var get_fn = (&gc as anyptr) as mac_obj_fn_t
        cls = get_fn(delegate)
    }
    var add_method = mac_sym('class_addMethod')
    if add_method == (0 as anyptr) { return }
    var am = mac_closure_t{addr: add_method}
    var add_fn = (&am as anyptr) as mac_add_method_fn_t
    add_fn(cls, mac_sel('applicationShouldTerminate:'), libc.to_cfn(mac_app_should_terminate as anyptr), mac_cstr('Q@:@'))
    add_fn(cls, mac_sel('applicationShouldHandleReopen:hasVisibleWindows:'), libc.to_cfn(mac_app_should_reopen as anyptr), mac_cstr('c@:@c'))
    if delegate == (0 as anyptr) {
        mac_register_class(cls)
        delegate = mac_send_obj(mac_send_obj(cls, mac_sel('alloc')), mac_sel('init'))
        g_mac_app_delegate = delegate as u64
        mac_send_void1(app, mac_sel('setDelegate:'), delegate)
    }
}

// Test hooks: what the application delegate does when the user quits or opens the app again.
pub fn platform_native_test_quit_requested():bool {
    return mac_app_should_terminate(0 as anyptr, 0 as anyptr, 0 as anyptr) == 0
}
pub fn platform_native_test_reopen():void {
    mac_app_should_reopen(0 as anyptr, 0 as anyptr, 0 as anyptr, 1 as i8)
}
// Test hook: the close button of the window pressed (performClose: asks the delegate).
pub fn platform_native_test_close_button(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == (0 as anyptr) { return false }
    mac_send_void1(win, mac_sel('performClose:'), 0 as anyptr)
    return true
}
