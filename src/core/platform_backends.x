mod core

import allocator as ac
import libc
import cpui.src.render

// What platform.rs, platform/apple.rs and platform/windows.rs decide without asking the system: work areas, text scale,
// the wheel's settings, frame and rescale geometry, newlines. The windows themselves are core/platform_native.*.x.

pub const PLATFORM_MACOS = 0
pub const PLATFORM_WINDOWS = 1
pub const PLATFORM_LINUX = 2
pub const PLATFORM_IOS = 4
pub const PLATFORM_WEB = 5

// platform.rs wheel_notches: on Windows and Linux a notch is a whole line, and
// a precision touchpad or finer wheel sends parts of one.
pub fn platform_wheel_whole_notches(int platform):bool {
    return platform == PLATFORM_WINDOWS || platform == PLATFORM_LINUX
}

// Native handle tags standing in for winit's raw_window_handle.
pub const PLATFORM_HANDLE_NONE = 0
pub const PLATFORM_HANDLE_WIN32_HWND = 2
pub const PLATFORM_HANDLE_APPKIT_WINDOW = 3
pub const PLATFORM_HANDLE_WAYLAND = 4

pub type platform_native_handle_t = struct {
    int kind
    u64 id
}

pub fn platform_native_handle_none():platform_native_handle_t {
    return platform_native_handle_t{kind: PLATFORM_HANDLE_NONE}
}

pub fn platform_native_handle_valid(platform_native_handle_t h):bool {
    return h.kind != PLATFORM_HANDLE_NONE && h.id != 0
}

// FFI boundary result codes.
pub const PLATFORM_NATIVE_OK = 0
// No OS binding is linked in this Nax logic port.
pub const PLATFORM_NATIVE_UNAVAILABLE = 1

pub type platform_native_window_t = struct {
    int status
    platform_native_handle_t handle
}

// ---------------------------------------------------------------------------
// Apple pure conversions (platform/apple.rs and platform.rs helpers)

// platform/apple.rs work_area: the part of a monitor windows go in, without the
// menu bar and the Dock. The AppKit frame/visibleFrame rects are in points with
// y running up; the monitor is in physical pixels; `scale` is pixels per point.
// Returns the work area in physical pixels.
// The inputs are passed as one struct: Nax x-mode corrupts a third rect_t
// argument passed by value alongside a float, so callers build this literal.
pub type platform_work_area_args_t = struct {
    render.rect_t frame
    render.rect_t visible
    render.rect_t monitor
    f32 scale
}

pub fn platform_apple_work_area(platform_work_area_args_t a):render.rect_t {
    var left = a.visible.x - a.frame.x
    var right = a.frame.x + a.frame.w - (a.visible.x + a.visible.w)
    var bottom = a.visible.y - a.frame.y
    var top = a.frame.y + a.frame.h - (a.visible.y + a.visible.h)
    return render.rect_new(a.monitor.x + left * a.scale, a.monitor.y + top * a.scale, a.monitor.w - (left + right) * a.scale, a.monitor.h - (top + bottom) * a.scale)
}

// ---------------------------------------------------------------------------
// Windows pure conversions (platform/windows.rs and children)

// platform.rs wheel_notches: whether a wheel delta of x and y lines is whole
// notches of a mouse wheel, which glide. On Windows and Linux a notch is a whole
// line; macOS and browsers also count a wheel in parts.
fn platform_float_fract(f32 v):f32 {
    return v - libc.truncf(v)
}

pub fn platform_wheel_notches(int platform, f32 x, f32 y):bool {
    if !platform_wheel_whole_notches(platform) { return true }
    return platform_float_fract(x) == 0.0 && platform_float_fract(y) == 0.0
}

// platform.rs wheel_step: logical pixels a wheel delta of one scrolls across and
// down, given the width of a character, the height of a line and a page. On
// Windows the user's line/character counts or a page; on macOS the system wheel
// line; three lines a notch elsewhere, one on mobile and the web.
pub fn platform_wheel_step(int platform, f32 char_w, f32 line_h, f32 page_w, f32 page_h, bool has_across, f32 across, bool has_down, f32 down, bool has_line, f32 wheel_line):(f32, f32) {
    if platform == PLATFORM_WINDOWS {
        var dx = page_w
        if has_across { dx = across * char_w }
        var dy = page_h
        if has_down { dy = down * line_h }
        return (dx, dy)
    }
    if platform == PLATFORM_MACOS {
        f32 line = 10.0
        if has_line { line = wheel_line }
        return (line, line)
    }
    f32 lines = 3.0
    if platform == PLATFORM_IOS || platform == PLATFORM_WEB { lines = 1.0 }
    return (lines * line_h, lines * line_h)
}

// ---------------------------------------------------------------------------
// Clipboard newline normalisation (platform.rs clipboard_text /
// set_clipboard_text): clipboard text has \n newlines; Windows writes \r\n.

fn platform_text_contains(string text, u8 ch):bool {
    for var i = 0; i < text.len(); i += 1 {
        if text[i] == ch { return true }
    }
    return false
}

// Clipboard text with \n newlines; a pasted \r would stay invisible in inputs.
pub fn platform_unix_newlines(string text):string {
    u8 cr = 13
    if !platform_text_contains(text, cr) { return text }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    defer out.deinit()
    for var i = 0; i < text.len(); i += 1 {
        var c = text[i]
        if c == 13 {
            if i + 1 < text.len() && text[i + 1] == 10 { i += 1 }
            out.push(10 as u8)
        } else {
            out.push(c)
        }
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// Writes \r\n newlines on Windows.
pub fn platform_windows_newlines(string text):string {
    var unix = platform_unix_newlines(text)
    u8 lf = 10
    if !platform_text_contains(unix, lf) { return unix }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    defer out.deinit()
    for var i = 0; i < unix.len(); i += 1 {
        var c = unix[i]
        if c == 10 { out.push(13 as u8) }
        out.push(c)
    }
    if unix.ref() != text.ref() { unix.deinit() }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// ---------------------------------------------------------------------------
// Shortcut keys on layouts whose letters are not Latin (platform.rs shortcut_char).
