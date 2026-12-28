mod core

import allocator as ac

// Maps the normalized platform_native_event_t stream (produced by the Win32
// backend's WndProc, and usable by any other native backend) into the ported
// Input frame state (core/input_frame.x). Coordinate values are in physical
// window pixels here; the UI layer applies its logical scale.
//
// This file is target-neutral: the platform_native_event_t type and event
// constants come from the active core/platform_native variant.

fn platform_event_set_pointer(ptr<input_frame_t> input, i32 x, i32 y):void {
    (*input).has_pointer = true
    (*input).pointer_x = x as f32
    (*input).pointer_y = y as f32
    (*input).touch = false
}

// Win32 virtual-key code -> core.input KEY_* tag, or -1 when not an editing key.
pub fn platform_native_key_from_vk(int vk):int {
    if vk == 8 { return KEY_BACKSPACE }
    if vk == 46 { return KEY_DELETE }
    if vk == 45 { return KEY_INSERT }
    if vk == 37 { return KEY_LEFT }
    if vk == 38 { return KEY_UP }
    if vk == 39 { return KEY_RIGHT }
    if vk == 40 { return KEY_DOWN }
    if vk == 36 { return KEY_HOME }
    if vk == 35 { return KEY_END }
    if vk == 13 { return KEY_ENTER }
    if vk == 9 { return KEY_TAB }
    if vk == 32 { return KEY_SPACE }
    if vk == 27 { return KEY_ESCAPE }
    if vk == 33 { return KEY_PAGE_UP }
    if vk == 34 { return KEY_PAGE_DOWN }
    if vk >= 112 && vk <= 123 { return KEY_F1 + (vk - 112) }
    return -1
}

fn platform_event_push_codepoint(ptr<input_frame_t> input, u32 cp):void {
    [u8; 4] buf = [0, 0, 0, 0]
    var n = 0
    u32 mask6 = 0x3F
    if cp < (0x80 as u32) {
        buf[0] = cp as u8
        n = 1
    } else if cp < (0x800 as u32) {
        buf[0] = ((0xC0 as u32) | (cp >> 6)) as u8
        buf[1] = ((0x80 as u32) | (cp & mask6)) as u8
        n = 2
    } else if cp < (0x10000 as u32) {
        buf[0] = ((0xE0 as u32) | (cp >> 12)) as u8
        buf[1] = ((0x80 as u32) | ((cp >> 6) & mask6)) as u8
        buf[2] = ((0x80 as u32) | (cp & mask6)) as u8
        n = 3
    } else if cp <= (0x10FFFF as u32) {
        buf[0] = ((0xF0 as u32) | (cp >> 18)) as u8
        buf[1] = ((0x80 as u32) | ((cp >> 12) & mask6)) as u8
        buf[2] = ((0x80 as u32) | ((cp >> 6) & mask6)) as u8
        buf[3] = ((0x80 as u32) | (cp & mask6)) as u8
        n = 4
    }
    if n > 0 {
        var s = string.alloc(&ac.heap, &buf[0] as anyptr, n)
        (*input).push_text(s)
        s.deinit()
    }
}

u32 g_platform_native_pending_high_surrogate = 0

// What view.rs's WindowEvent::MouseWheel reads beside Input: the window's logical size (a page
// keeps an eighth of the last in view), View::text_unit (a character's width and a line's
// advance, already at the text scale), Instant::now() of the event, and View::wheel_ended, when
// the last trackpad gesture ended, to tell its momentum from a new gesture.
pub type platform_wheel_view_t = struct {
    f32 width
    f32 height
    f32 char
    f32 line
    f64 now
    bool has_wheel_ended
    f64 wheel_ended
}

// view.rs text_unit where no surface measures the interface's font: half its size across and a
// line of its size down.
pub fn platform_wheel_text_unit_unmeasured(f32 font_size):(f32, f32) {
    return (font_size / 2.0, line_advance(font_size, font_size))
}

// A view of `width` by `height` logical pixels whose text unit is not measured.
pub fn platform_wheel_view_new(f32 width, f32 height, f32 font_size):platform_wheel_view_t {
    var unit = platform_wheel_text_unit_unmeasured(font_size)
    return platform_wheel_view_t{width: width, height: height, char: unit[0], line: unit[1]}
}

// Whether a WHEEL or WHEEL_X event is a trackpad's PixelDelta (wparam bit 16), whose step needs
// no text unit; else a LineDelta.
pub fn platform_wheel_pixels(platform_native_event_t ev):bool {
    return (ev.wparam & (16 as u64)) != 0
}

// view.rs WindowEvent::MouseWheel. A WHEEL event's a is winit's y, a WHEEL_X event's a its x
// turned (right positive), in 120ths of a line, or in half points with the pixels bit (16): a
// trackpad's PixelDelta. Its wparam carries Control (8) and the gesture's phase
// (PLATFORM_WHEEL_STARTED, _ENDED, _CANCELLED).
pub fn platform_native_mouse_wheel(ptr<input_frame_t> input, platform_native_event_t ev, ptr<platform_wheel_view_t> view):void {
    var vertical = ev.kind == PLATFORM_NATIVE_EVENT_WHEEL
    var pixels = platform_wheel_pixels(ev)
    // winit's delta: its x and y.
    f32 wx = 0.0
    f32 wy = 0.0
    f32 unit = 120.0
    if pixels { unit = 2.0 }
    if vertical {
        wy = (ev.a as f32) / unit
    } else {
        wx = -(ev.a as f32) / unit
    }
    f32 x = 0.0
    f32 y = 0.0
    if pixels {
        x = -wx
        y = -wy
    } else {
        // A page keeps an eighth of the last in view, as browsers do.
        var page_x = view.width * 0.875
        var page_y = view.height * 0.875
        var step = platform_native_wheel_step(view.char, view.line, page_x, page_y)
        x = -wx * step[0]
        y = -wy * step[1]
    }
    // turned: Shift turns a vertical wheel across.
    if input.shift && x == 0.0 {
        x = y
        y = 0.0
    }
    // A finger touching a trackpad starts a gesture, where the platform tells; the momentum that
    // starts as it lifts goes on with it.
    var now = view.now
    var started = (ev.wparam & (PLATFORM_WHEEL_STARTED as u64)) != 0
    var ended = (ev.wparam & (PLATFORM_WHEEL_ENDED as u64)) != 0
    var cancelled = (ev.wparam & (PLATFORM_WHEEL_CANCELLED as u64)) != 0
    // Instant::saturating_duration_since: an end later than now counts as no time since.
    var since = now - view.wheel_ended
    if since < 0.0 { since = 0.0 }
    var handoff = started && view.has_wheel_ended && since < context_core_momentum_handoff()
    if started && !handoff { input.scroll_began = true }
    if ended || cancelled { input.scroll_ended = true }
    if ended {
        view.has_wheel_ended = true
        view.wheel_ended = now
    }
    if !input.has_scroll_at {
        input.has_scroll_at = true
        input.scroll_at = now
    }
    input.scroll_x = input.scroll_x + x
    input.scroll = input.scroll + y
    if !pixels && platform_native_wheel_notches(wx, wy) { input.scroll_notches = true }
    if (ev.wparam & (8 as u64)) != 0 { input.wheel_control = true }
}

// Apply one normalized event to `input`; returns whether the input state changed. A wheel reads
// and updates `view` as view.rs's MouseWheel does.
// RESIZE/PAINT/FOCUS/BLUR/CLOSE/DESTROY/DPI_CHANGED are window-level events for
// the runner and do not change Input state here.
pub fn platform_native_apply_event(ptr<input_frame_t> input, platform_native_event_t e, ptr<platform_wheel_view_t> view):bool {
    var kind = e.kind
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_MOVE {
        platform_event_set_pointer(input, e.a, e.b)
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_DOWN {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).pressed = true
        (*input).down = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_UP {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).released = true
        (*input).down = false
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).secondary = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP {
        platform_event_set_pointer(input, e.a, e.b)
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).middle_pressed = true
        (*input).middle_down = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).middle_released = true
        (*input).middle_down = false
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_BACK {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).back = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_FORWARD {
        platform_event_set_pointer(input, e.a, e.b)
        (*input).forward = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_LEAVE {
        (*input).has_pointer = false
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_WHEEL || kind == PLATFORM_NATIVE_EVENT_WHEEL_X {
        platform_native_mouse_wheel(input, e, view)
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_KEY_DOWN {
        var vk = e.a as int
        if vk == 16 || vk == 160 || vk == 161 {
            (*input).shift = true
            return true
        }
        if vk == 17 || vk == 162 || vk == 163 {
            (*input).command = true
            return true
        }
        var key = platform_native_key_from_vk(vk)
        if key >= 0 {
            (*input).push_key(key)
            return true
        }
        return false
    }
    if kind == PLATFORM_NATIVE_EVENT_KEY_UP {
        var vk2 = e.a as int
        if vk2 == 16 || vk2 == 160 || vk2 == 161 {
            (*input).shift = false
            return true
        }
        if vk2 == 17 || vk2 == 162 || vk2 == 163 {
            (*input).command = false
            return true
        }
        return false
    }
    // view.rs key: a key with the modifiers held is a shortcut; Paste brings the clipboard's text
    // with it (platform::clipboard_text, newlines made \n).
    if kind == PLATFORM_NATIVE_EVENT_SHORTCUT {
        var mods = e.wparam
        var is_apple = (mods & (PLATFORM_MOD_APPLE as u64)) != 0
        var m = mods_t{
            cmd: (mods & (PLATFORM_MOD_CMD as u64)) != 0,
            ctrl: (mods & (PLATFORM_MOD_CTRL as u64)) != 0,
            alt: (mods & (PLATFORM_MOD_ALT as u64)) != 0,
            shift: (mods & (PLATFORM_MOD_SHIFT as u64)) != 0,
        }
        var code = keycode_char(e.a as int)
        if e.b == 1 { code = keycode_named(e.a as int) }
        var shortcut = shortcut_t{mods: m, key: code}
        (*input).push_shortcut(shortcut, is_apple)
        if shortcut.pastes(is_apple) {
            var (ok, text) = platform_native_clipboard_text()
            if ok && text.len() > 0 { (*input).push_text(text) }
        }
        return true
    }
    // view.rs WindowEvent::PinchGesture: macOS trackpads report it; it zooms about the pointer.
    if kind == PLATFORM_NATIVE_EVENT_PINCH {
        if !(*input).has_pointer { return false }
        var bits = e.lparam
        var delta = *(&bits as anyptr as ptr<f64>)
        (*input).pinch_by((1.0 + delta) as f32, (*input).pointer_x, (*input).pointer_y)
        return true
    }
    // view.rs WindowEvent::Ime(Preedit): the composition and its selection, or none.
    if kind == PLATFORM_NATIVE_EVENT_PREEDIT {
        var (text, has_cursor, start, end) = platform_native_preedit()
        (*input).preedit = text
        (*input).has_preedit_cursor = has_cursor
        (*input).preedit_start = start
        (*input).preedit_end = end
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_CHAR {
        var cu = e.a as u32
        if cu >= (0xD800 as u32) && cu <= (0xDBFF as u32) {
            g_platform_native_pending_high_surrogate = cu
            return true
        }
        if cu >= (0xDC00 as u32) && cu <= (0xDFFF as u32) {
            if g_platform_native_pending_high_surrogate != 0 {
                var cp = (0x10000 as u32) + ((g_platform_native_pending_high_surrogate - (0xD800 as u32)) << 10) + (cu - (0xDC00 as u32))
                g_platform_native_pending_high_surrogate = 0
                platform_event_push_codepoint(input, cp)
                return true
            }
            return false
        }
        g_platform_native_pending_high_surrogate = 0
        if cu < (0x20 as u32) {
            if cu == (9 as u32) || cu == (10 as u32) || cu == (13 as u32) {
                platform_event_push_codepoint(input, cu)
                return true
            }
            return false
        }
        platform_event_push_codepoint(input, cu)
        return true
    }
    return false
}

// Pump the native message queue and fold every queued event into `input`, wheels through `view`.
// Returns the number of events that changed input state.
pub fn platform_native_pump_into_input(ptr<input_frame_t> input, ptr<platform_wheel_view_t> view):int {
    platform_native_pump()
    var changed = 0
    var i = 0
    for i < 256 {
        var e = platform_native_poll_event()
        if e.kind == PLATFORM_NATIVE_EVENT_NONE { break }
        if platform_native_apply_event(input, e, view) { changed += 1 }
        i += 1
    }
    return changed
}
