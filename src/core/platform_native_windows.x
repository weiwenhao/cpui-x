#!target windows
mod core

import libc
import allocator as ac
import cpui.src.render

// Real Win32 native-window backend (Nax windows_amd64 target variant).
//
// Nax x-mode FFI form used here:
//   #linkid CreateWindowExW
//   fn win32_create_window_ex_w(...):anyptr
// Binds the C symbol as an ordinary Nax extern function. kernel32/user32 are
// part of the Nax Windows sysroot and are linked by default (no --ldflags).
// A Nax function becomes a C callback with
//   libc.to_cfn(win32_wnd_proc as anyptr)
// (a Nax function value is a two-word closure {env, addr}; to_cfn returns addr).
//
// This file is selected automatically for target windows (Nax target variants),
// while core/platform_native.x is the fallback on other targets. Both expose
// the same platform_native_* API.

#linkid CreateWindowExW
fn win32_create_window_ex_w(u32 ex_style, anyptr class_name, anyptr window_name, u32 style, i32 x, i32 y, i32 w, i32 h, anyptr parent, anyptr menu, anyptr instance, anyptr param):anyptr

#linkid DestroyWindow
fn win32_destroy_window(anyptr hwnd):i32

#linkid RegisterClassExW
fn win32_register_class_ex_w(anyptr wc):u16

#linkid DefWindowProcW
fn win32_def_window_proc_w(anyptr hwnd, u32 msg, u64 wparam, i64 lparam):i64

#linkid ShowWindow
fn win32_show_window(anyptr hwnd, i32 cmd):i32

#linkid UpdateWindow
fn win32_update_window(anyptr hwnd):i32

#linkid SetWindowTextW
fn win32_set_window_text_w(anyptr hwnd, anyptr text):i32

#linkid GetClientRect
fn win32_get_client_rect(anyptr hwnd, anyptr rect):i32

#linkid GetWindowRect
fn win32_get_window_rect(anyptr hwnd, anyptr rect):i32

#linkid SystemParametersInfoW
fn win32_system_parameters_info_w(u32 action, u32 param, anyptr value, u32 win_ini):i32

#linkid IsWindow
fn win32_is_window(anyptr hwnd):i32

#linkid IsWindowVisible
fn win32_is_window_visible(anyptr hwnd):i32

#linkid SetWindowPos
fn win32_set_window_pos(anyptr hwnd, anyptr after, i32 x, i32 y, i32 cx, i32 cy, u32 flags):i32

#linkid AdjustWindowRectExForDpi
fn win32_adjust_window_rect_ex_for_dpi(anyptr rect, u32 style, i32 menu, u32 ex_style, u32 dpi):i32

#linkid SetProcessDpiAwarenessContext
fn win32_set_process_dpi_awareness_context(anyptr context):i32

#linkid GetDpiForWindow
fn win32_get_dpi_for_window(anyptr hwnd):u32

#linkid GetKeyState
fn win32_get_key_state(i32 vk):i16

#linkid MapVirtualKeyW
fn win32_map_virtual_key_w(u32 code, u32 how):u32

#linkid SetCapture
fn win32_set_capture(anyptr hwnd):anyptr

#linkid ReleaseCapture
fn win32_release_capture():i32

#linkid TrackMouseEvent
fn win32_track_mouse_event(anyptr what):i32

#linkid InvalidateRect
fn win32_invalidate_rect(anyptr hwnd, anyptr rect, i32 erase):i32

#linkid PostMessageW
fn win32_post_message_w(anyptr hwnd, u32 msg, u64 wparam, i64 lparam):i32

#linkid GetDC
fn win32_get_dc(anyptr hwnd):anyptr

#linkid ReleaseDC
fn win32_release_dc(anyptr hwnd, anyptr dc):i32

#linkid PeekMessageW
fn win32_peek_message_w(anyptr msg, anyptr hwnd, u32 min, u32 max, u32 remove):i32

#linkid TranslateMessage
fn win32_translate_message(anyptr msg):i32

#linkid DispatchMessageW
fn win32_dispatch_message_w(anyptr msg):i64

#linkid GetModuleHandleW
fn win32_get_module_handle_w(anyptr name):anyptr

#linkid MultiByteToWideChar
fn win32_multi_byte_to_wide_char(u32 code_page, u32 flags, anyptr src, i32 src_len, anyptr dst, i32 dst_len):i32

#linkid LoadLibraryA
fn win32_load_library_a(anyptr name):anyptr

#linkid GetProcAddress
fn win32_get_proc_address(anyptr module, anyptr name):anyptr

#linkid OpenClipboard
fn win32_open_clipboard(anyptr hwnd):i32

#linkid CloseClipboard
fn win32_close_clipboard():i32

#linkid EmptyClipboard
fn win32_empty_clipboard():i32

#linkid GetClipboardData
fn win32_get_clipboard_data(u32 format):anyptr

#linkid SetClipboardData
fn win32_set_clipboard_data(u32 format, anyptr memory):anyptr

#linkid GlobalAlloc
fn win32_global_alloc(u32 flags, u64 bytes):anyptr

#linkid GlobalLock
fn win32_global_lock(anyptr memory):anyptr

#linkid GlobalUnlock
fn win32_global_unlock(anyptr memory):i32

#linkid GlobalSize
fn win32_global_size(anyptr memory):u64

#linkid GlobalFree
fn win32_global_free(anyptr memory):anyptr

#linkid Sleep
fn win32_sleep(u32 ms):void

#linkid WideCharToMultiByte
fn win32_wide_char_to_multi_byte(u32 code_page, u32 flags, anyptr src, i32 src_len, anyptr dst, i32 dst_len, anyptr default_char, anyptr used_default):i32

#linkid CreateWaitableTimerExW
fn win32_create_waitable_timer_ex_w(anyptr attributes, anyptr name, u32 flags, u32 access):anyptr

#linkid SetWaitableTimer
fn win32_set_waitable_timer(anyptr timer, anyptr due, i32 period, anyptr done, anyptr arg, i32 resume):i32

#linkid EnumDisplaySettingsW
fn win32_enum_display_settings_w(anyptr device, u32 mode, anyptr out):i32

#linkid MsgWaitForMultipleObjects
fn win32_msg_wait_for_multiple_objects(u32 count, anyptr handles, i32 wait_all, u32 timeout_ms, u32 wake_mask):u32

#linkid RegisterClipboardFormatW
fn win32_register_clipboard_format_w(anyptr name):u32

#linkid GetWindowLongPtrW
fn win32_get_window_long_ptr_w(anyptr hwnd, i32 index):i64

#linkid SetWindowLongPtrW
fn win32_set_window_long_ptr_w(anyptr hwnd, i32 index, i64 value):i64

#linkid SendMessageW
fn win32_send_message_w(anyptr hwnd, u32 msg, u64 wparam, i64 lparam):i64

#linkid IsZoomed
fn win32_is_zoomed(anyptr hwnd):i32

#linkid IsIconic
fn win32_is_iconic(anyptr hwnd):i32

#linkid MonitorFromWindow
fn win32_monitor_from_window(anyptr hwnd, u32 flags):anyptr

#linkid GetMonitorInfoW
fn win32_get_monitor_info_w(anyptr monitor, anyptr info):i32

#linkid SetLayeredWindowAttributes
fn win32_set_layered_window_attributes(anyptr hwnd, u32 key, u8 alpha, u32 flags):i32

type win32_wndclassexw_t = struct {
    u32 cb_size
    u32 style
    anyptr wnd_proc
    i32 cls_extra
    i32 wnd_extra
    anyptr instance
    anyptr icon
    anyptr cursor
    anyptr background
    anyptr menu_name
    anyptr class_name
    anyptr icon_sm
}

type win32_msg_t = struct {
    anyptr hwnd
    u32 message
    u64 wparam
    i64 lparam
    u32 time
    i32 x
    i32 y
    u32 priv
}

type win32_rect_t = struct {
    i32 left
    i32 top
    i32 right
    i32 bottom
}

// A function value as nax lays it out (n_fn_t): the code address first, then
// the captures, of which these calls have none.
type win32_closure_t = struct {
    anyptr addr
    anyptr env
}

type win32_stretch_dib_bits_fn_t = fn(anyptr, i32, i32, i32, i32, i32, i32, i32, i32, anyptr, anyptr, u32, u32):i32
type win32_get_pixel_fn_t = fn(anyptr, i32, i32):u32
type win32_create_dc_fn_t = fn(anyptr):anyptr
type win32_create_bitmap_fn_t = fn(anyptr, i32, i32):anyptr
type win32_select_object_fn_t = fn(anyptr, anyptr):anyptr
type win32_delete_gdi_fn_t = fn(anyptr):i32
type win32_bitblt_fn_t = fn(anyptr, i32, i32, i32, i32, anyptr, i32, i32, u32):i32

type win32_bitmapinfoheader_t = struct {
    u32 size
    i32 width
    i32 height
    u16 planes
    u16 bit_count
    u32 compression
    u32 size_image
    i32 x_pels
    i32 y_pels
    u32 clr_used
    u32 clr_important
}

type win32_minmaxinfo_t = struct {
    i32 reserved_x
    i32 reserved_y
    i32 max_size_x
    i32 max_size_y
    i32 max_pos_x
    i32 max_pos_y
    i32 min_track_x
    i32 min_track_y
    i32 max_track_x
    i32 max_track_y
}

type win32_monitorinfo_t = struct {
    u32 cb_size
    i32 mon_left
    i32 mon_top
    i32 mon_right
    i32 mon_bottom
    i32 work_left
    i32 work_top
    i32 work_right
    i32 work_bottom
    u32 flags
}

// Window class name and default title as UTF-16 (CPUIWin32Window / CPUI).
[u16; 16] g_win32_class_name = [67, 80, 85, 73, 87, 105, 110, 51, 50, 87, 105, 110, 100, 111, 119, 0]
[u16; 5] g_win32_default_title = [67, 80, 85, 73, 0]
[u16; 512] g_win32_title_buffer = []
[u16; 4] g_win32_png_format_name = [80, 78, 71, 0]

// gdi32.dll is not in the default Nax Windows sysroot; resolve its functions at
// runtime with LoadLibraryA/GetProcAddress (kernel32, linked by default).
[u8; 10] g_win32_gdi32_dll = [103, 100, 105, 51, 50, 46, 100, 108, 108, 0]
[u8; 14] g_win32_stretch_dib_bits_name = [83, 116, 114, 101, 116, 99, 104, 68, 73, 66, 105, 116, 115, 0]
[u8; 9] g_win32_get_pixel_name = [71, 101, 116, 80, 105, 120, 101, 108, 0]
[u8; 19] g_win32_create_compatible_dc_name = [67, 114, 101, 97, 116, 101, 67, 111, 109, 112, 97, 116, 105, 98, 108, 101, 68, 67, 0]
[u8; 23] g_win32_create_compatible_bitmap_name = [67, 114, 101, 97, 116, 101, 67, 111, 109, 112, 97, 116, 105, 98, 108, 101, 66, 105, 116, 109, 97, 112, 0]
[u8; 13] g_win32_select_object_name = [83, 101, 108, 101, 99, 116, 79, 98, 106, 101, 99, 116, 0]
[u8; 13] g_win32_delete_object_name = [68, 101, 108, 101, 116, 101, 79, 98, 106, 101, 99, 116, 0]
[u8; 9] g_win32_delete_dc_name = [68, 101, 108, 101, 116, 101, 68, 67, 0]
[u8; 7] g_win32_bitblt_name = [66, 105, 116, 66, 108, 116, 0]
u64 g_win32_gdi_module_raw = 0
u64 g_win32_stretch_dib_raw = 0
u64 g_win32_get_pixel_raw = 0
u64 g_win32_create_dc_raw = 0
u64 g_win32_create_bitmap_raw = 0
u64 g_win32_select_object_raw = 0
u64 g_win32_delete_object_raw = 0
u64 g_win32_delete_dc_raw = 0
u64 g_win32_bitblt_raw = 0

// What is kept of each window, behind its GWLP_USERDATA. Sizes are logical, `saved` is the place of a window in full screen.
type win32_state_t = struct {
    i32 min_w
    i32 min_h
    i32 max_w
    i32 max_h
    int cursor
    bool fullscreen
    i64 saved_style
    win32_rect_t saved
    // The pointer is over it, which ends with WM_MOUSELEAVE, and its buttons held there.
    bool pointer_in
    int buttons
    bool transparent
    bool ime
    bool has_ime_area
    render.rect_t ime_area
}

int g_win32_class_atom = 0

// Fixed event queue filled by the window procedure and drained by
// platform_native_poll_event. Single-threaded: the queue is only touched from
// the thread that pumps and dispatches this thread's window messages.
const WIN32_EVENT_QUEUE = 256

[platform_native_event_t; 256] g_win32_q = []
int g_win32_q_head = 0
int g_win32_q_tail = 0
int g_win32_q_count = 0

fn win32_event_kind(u32 msg, u64 wparam):int {
    if msg == 0x0010 { return PLATFORM_NATIVE_EVENT_CLOSE }
    if msg == 0x0002 { return PLATFORM_NATIVE_EVENT_DESTROY }
    if msg == 0x0005 { return PLATFORM_NATIVE_EVENT_RESIZE }
    if msg == 0x000F { return PLATFORM_NATIVE_EVENT_PAINT }
    if msg == 0x0007 { return PLATFORM_NATIVE_EVENT_FOCUS }
    if msg == 0x0008 { return PLATFORM_NATIVE_EVENT_BLUR }
    if msg == 0x0102 { return PLATFORM_NATIVE_EVENT_CHAR }
    if msg == 0x0200 { return PLATFORM_NATIVE_EVENT_MOUSE_MOVE }
    if msg == 0x0201 { return PLATFORM_NATIVE_EVENT_MOUSE_DOWN }
    if msg == 0x0202 { return PLATFORM_NATIVE_EVENT_MOUSE_UP }
    if msg == 0x020A { return PLATFORM_NATIVE_EVENT_WHEEL }
    if msg == 0x0204 { return PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN }
    if msg == 0x0205 { return PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP }
    if msg == 0x0207 { return PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN }
    if msg == 0x0208 { return PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP }
    if msg == 0x020B {
        var button = (wparam >> 16) & 0xFFFF
        if button == 1 { return PLATFORM_NATIVE_EVENT_MOUSE_BACK }
        if button == 2 { return PLATFORM_NATIVE_EVENT_MOUSE_FORWARD }
        return PLATFORM_NATIVE_EVENT_NONE
    }
    if msg == 0x020E { return PLATFORM_NATIVE_EVENT_WHEEL_X }
    if msg == 0x02A3 { return PLATFORM_NATIVE_EVENT_MOUSE_LEAVE }
    if msg == 0x02E0 { return PLATFORM_NATIVE_EVENT_DPI_CHANGED }
    return PLATFORM_NATIVE_EVENT_NONE
}

fn win32_signed_low(i64 v):i32 {
    var x = (v & 0xFFFF) as i32
    if x >= 32768 { x -= 65536 }
    return x
}

fn win32_unsigned_low(i64 v):i32 {
    return (v & 0xFFFF) as i32
}

fn win32_unsigned_high(i64 v):i32 {
    return ((v >> 16) & 0xFFFF) as i32
}

// ---- Pixels: the process is aware of each monitor's DPI, as winit's, and the events and sizes of this backend are in
// logical pixels; the places of windows are the screen's own. ----

fn win32_dpi(anyptr hwnd):i32 {
    var dpi = win32_get_dpi_for_window(hwnd) as i32
    if dpi == 0 { return 96 }
    return dpi
}

// Down, so that win32_logical gives `v` again.
fn win32_physical(i32 v, i32 dpi):i32 { return v * dpi / 96 }

// Up: the surface made of it covers the window.
fn win32_logical(i32 v, i32 dpi):i32 { return (v * 96 + dpi - 1) / dpi }

fn win32_state(anyptr hwnd):ptr<win32_state_t> { return win32_get_window_long_ptr_w(hwnd, -21) as anyptr as ptr<win32_state_t> }

fn win32_key_held(i32 vk):bool { return win32_get_key_state(vk) < 0 }

fn win32_mods():int {
    var mods = 0
    if win32_key_held(0x10) { mods = mods | PLATFORM_MOD_SHIFT }
    if win32_key_held(0x5B) || win32_key_held(0x5C) { mods = mods | PLATFORM_MOD_CMD }
    // AltGr comes as the left Control with the right Alt, and types.
    if win32_key_held(0xA2) && win32_key_held(0xA5) { return mods }
    if win32_key_held(0x11) { mods = mods | PLATFORM_MOD_CTRL }
    if win32_key_held(0x12) { mods = mods | PLATFORM_MOD_ALT }
    return mods
}

// view.rs key, as mac_key_down: a named key is a shortcut with the modifiers held; a character is one too, as its key's
// plain character. What it types comes with WM_CHAR, a space as that key.
fn win32_key(anyptr hwnd, u32 vk):void {
    if vk == 0x10 || vk == 0x11 {
        win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_KEY_DOWN, vk as i32, 0, 0, 0)
        return
    }
    var mods = win32_mods()
    var named = platform_native_key_from_vk(vk as int)
    if named == KEY_SPACE && (mods & (PLATFORM_MOD_CTRL | PLATFORM_MOD_ALT | PLATFORM_MOD_CMD)) == 0 { return }
    if named >= 0 {
        win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_SHORTCUT, named as i32, 1, mods as u64, 0)
        return
    }
    // MAPVK_VK_TO_CHAR, without the bit of a dead key. The codes of letters are those of Latin ones in every layout.
    var plain = win32_map_virtual_key_w(vk, 2) & 0xFFFF
    if vk >= 65 && vk <= 90 { plain = vk + 32 }
    if plain > 32 && plain != 127 { win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_SHORTCUT, plain as i32, 0, mods as u64, 0) }
}

type win32_trackmouseevent_t = struct {
    u32 cb_size
    u32 flags
    anyptr hwnd
    u32 hover_time
}

// The pointer and its buttons: while one is held the window keeps the pointer, and it is told when the pointer leaves.
fn win32_pointer(anyptr hwnd, ptr<win32_state_t> state, int kind):void {
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_LEAVE { state.pointer_in = false }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_MOVE && !state.pointer_in {
        state.pointer_in = true
        // TME_LEAVE
        var track = win32_trackmouseevent_t{cb_size: @sizeof(win32_trackmouseevent_t) as u32, flags: 2, hwnd: hwnd}
        win32_track_mouse_event(&track as anyptr)
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_DOWN || kind == PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN || kind == PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN {
        if state.buttons == 0 { win32_set_capture(hwnd) }
        state.buttons += 1
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_UP || kind == PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP || kind == PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP {
        if state.buttons > 0 { state.buttons -= 1 }
        if state.buttons == 0 { win32_release_capture() }
    }
}

fn win32_queue(anyptr hwnd, ptr<win32_state_t> state, u32 msg, u64 wparam, i64 lparam):void {
    var kind = win32_event_kind(msg, wparam)
    if kind == PLATFORM_NATIVE_EVENT_NONE { return }
    i32 a = 0
    i32 b = 0
    if kind == PLATFORM_NATIVE_EVENT_RESIZE {
        var dpi = win32_dpi(hwnd)
        a = win32_logical(win32_unsigned_low(lparam), dpi)
        b = win32_logical(win32_unsigned_high(lparam), dpi)
    } else if kind == PLATFORM_NATIVE_EVENT_DPI_CHANGED {
        a = win32_unsigned_low(wparam as i64)
    } else if kind == PLATFORM_NATIVE_EVENT_WHEEL || kind == PLATFORM_NATIVE_EVENT_WHEEL_X {
        a = win32_signed_low(wparam as i64 >> 16)
        // Of the key states only Control (MK_CONTROL 8): MK_MBUTTON (16) is the pixels bit.
        wparam = wparam & (8 as u64)
    } else if kind == PLATFORM_NATIVE_EVENT_CHAR {
        a = win32_unsigned_low(wparam as i64)
        b = win32_unsigned_low(lparam)
        if a == 32 {
            win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_SHORTCUT, KEY_SPACE as i32, 1, win32_mods() as u64, 0)
            return
        }
        // Keys without a text have a control character.
        if a < 32 || a == 127 { return }
    } else if msg >= 0x0200 && msg <= 0x020B {
        var dpi = win32_dpi(hwnd)
        a = win32_signed_low(lparam) * 96 / dpi
        b = win32_signed_low(lparam >> 16) * 96 / dpi
    }
    if state != null { win32_pointer(hwnd, state, kind) }
    win32_push_to(hwnd, kind, a, b, wparam, lparam)
}

fn win32_wnd_proc(anyptr hwnd, u32 msg, u64 wparam, i64 lparam):i64 {
    var state = win32_state(hwnd)
    win32_queue(hwnd, state, msg, wparam, lparam)
    if g_win32_screens_watched != 0 && (msg == 0x007E || (msg == 0x001A && wparam == (0x002F as u64))) {
        // windows/screens.rs watch: WM_DISPLAYCHANGE, or WM_SETTINGCHANGE for SPI_SETWORKAREA.
        win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_SCREENS, 0, 0, 0 as u64, 0 as i64)
    }
    // WM_KEYDOWN, WM_SYSKEYDOWN. VK_PROCESSKEY: the input method has it.
    if (msg == 0x0100 || msg == 0x0104) && wparam != 0xE5 { win32_key(hwnd, wparam as u32) }
    if (msg == 0x0101 || msg == 0x0105) && (wparam == 0x10 || wparam == 0x11) { win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_KEY_UP, wparam as i32, 0, 0, 0) }
    // WM_MENUCHAR: Alt with a letter is a shortcut, for which there is no menu (MNC_CLOSE).
    if msg == 0x0120 { return 0x10000 }
    // WM_SYSCOMMAND, SC_KEYMENU: Alt alone would go to the system menu, and the next key with it.
    if msg == 0x0112 && (wparam & 0xFFF0) == 0xF100 && lparam == 0 { return 0 }
    if state != null && win32_ime_message(hwnd, state, msg, lparam) { return 0 }
    if msg == 0x0281 {
        // WM_IME_SETCONTEXT: the window shows the composition itself (ISC_SHOWUICOMPOSITIONWINDOW).
        return win32_def_window_proc_w(hwnd, msg, wparam, lparam & (0xFFFFFFFF - 0x80000000))
    }
    if msg == 0x0020 && state != null {
        // WM_SETCURSOR (winit event_loop.rs): over the client area the window's cursor, elsewhere
        // the system's (HTCLIENT is 1 in the low word of lparam).
        if (lparam & 0xFFFF) == 1 {
            win32_set_cursor_now(state.cursor)
            return 0
        }
    }
    if msg == 0x0010 {
        // WM_CLOSE: deliver CloseRequested and leave the window alive; cpui's
        // App::close_requested decides, then destroys/closes it explicitly.
        return 0
    }
    if msg == 0x02E0 {
        // WM_DPICHANGED: place/size the window at the system's suggested outer
        // rectangle for the new DPI (the DPI_CHANGED event was queued above).
        var raw_suggested = lparam as anyptr
        if raw_suggested != (0 as anyptr) {
            var suggested = raw_suggested as ptr<win32_rect_t>
            var sw = (*suggested).right - (*suggested).left
            var sh = (*suggested).bottom - (*suggested).top
            if sw > 0 && sh > 0 {
                u32 flags = 0x0014
                win32_set_window_pos(hwnd, 0 as anyptr, (*suggested).left, (*suggested).top, sw, sh, flags)
            }
        }
        return 0
    }
    if msg == 0x0024 && state != null {
        var result = win32_def_window_proc_w(hwnd, msg, wparam, lparam)
        var raw_mi = lparam as anyptr
        if raw_mi != (0 as anyptr) {
            var mi = raw_mi as ptr<win32_minmaxinfo_t>
            if state.min_w > 0 && state.min_h > 0 {
                var outer = win32_outer(hwnd, state.min_w, state.min_h)
                if (*mi).min_track_x < outer[0] { (*mi).min_track_x = outer[0] }
                if (*mi).min_track_y < outer[1] { (*mi).min_track_y = outer[1] }
            }
            if state.max_w > 0 && state.max_h > 0 {
                var outer2 = win32_outer(hwnd, state.max_w, state.max_h)
                if (*mi).max_track_x > outer2[0] { (*mi).max_track_x = outer2[0] }
                if (*mi).max_track_y > outer2[1] { (*mi).max_track_y = outer2[1] }
            }
        }
        return result
    }
    if msg == 0x0082 && state != null {
        // WM_NCDESTROY, the last one.
        win32_set_window_long_ptr_w(hwnd, -21, 0)
        ac.free(state)
    }
    return win32_def_window_proc_w(hwnd, msg, wparam, lparam)
}

fn win32_ensure_class():bool {
    if g_win32_class_atom != 0 { return true }
    win32_dpi_aware()
    var wc = win32_wndclassexw_t{}
    wc.cb_size = @sizeof(win32_wndclassexw_t) as u32
    wc.wnd_proc = libc.to_cfn(win32_wnd_proc as anyptr)
    wc.instance = win32_get_module_handle_w(0 as anyptr)
    wc.class_name = &g_win32_class_name[0] as anyptr
    var atom = win32_register_class_ex_w(&wc as anyptr)
    if atom == 0 { return false }
    g_win32_class_atom = atom as int
    return true
}

// winit's become_dpi_aware, before the first window. DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2; it stays what it was where the
// program's manifest has said it.
fn win32_dpi_aware():void { win32_set_process_dpi_awareness_context((0 - 4) as anyptr) }

// The outer size in physical pixels of a window with such a content.
fn win32_outer(anyptr hwnd, i32 width, i32 height):(i32, i32) {
    var dpi = win32_dpi(hwnd)
    var r = win32_rect_t{right: win32_physical(width, dpi), bottom: win32_physical(height, dpi)}
    win32_adjust_window_rect_ex_for_dpi(&r as anyptr, win32_style_of(hwnd) as u32, 0, win32_get_window_long_ptr_w(hwnd, -20) as u32, dpi as u32)
    return (r.right - r.left, r.bottom - r.top)
}

fn win32_hwnd(platform_native_handle_t h):anyptr {
    if h.kind != PLATFORM_HANDLE_WIN32_HWND || h.id == 0 { return 0 as anyptr }
    return h.id as anyptr
}

pub fn platform_native_available():bool { return true }
pub fn platform_native_backend_name():string { return 'win32-user32' }

// The phase bits of a WHEEL event's wparam, above Win32's key-state bits: winit's TouchPhase Started, Ended and Cancelled. A
// Windows wheel has none.
pub const PLATFORM_WHEEL_STARTED = 0x100000000
pub const PLATFORM_WHEEL_ENDED = 0x200000000
pub const PLATFORM_WHEEL_CANCELLED = 0x400000000

// platform/windows.rs wheel_scroll: the characters and lines a notch scrolls, as the user set
// them (3 by default); none where the setting is to scroll a page.
fn win32_wheel_setting(u32 action):(bool, f32) {
    // SPI_GETWHEELSCROLLCHARS 0x006C, SPI_GETWHEELSCROLLLINES 0x0068; a page is u32::MAX.
    u32 value = 3
    if win32_system_parameters_info_w(action, 0, &value as anyptr, 0) == 0 { value = 3 }
    if value == (0xFFFFFFFF as u32) { return (false, 0.0) }
    return (true, value as f32)
}

// platform.rs wheel_step on Windows: as many lines, or characters across, as the user sets for a
// notch, or a page.
pub fn platform_native_wheel_step(f32 char, f32 line, f32 page_x, f32 page_y):(f32, f32) {
    var across = win32_wheel_setting(0x006C as u32)
    var down = win32_wheel_setting(0x0068 as u32)
    return platform_wheel_step(PLATFORM_WINDOWS, char, line, page_x, page_y, across[0], across[1], down[0], down[1], false, 0.0)
}

// platform.rs wheel_notches: on Windows a notch is a whole line; a precision touchpad or a finer
// wheel sends parts of one, which scroll as they come.
pub fn platform_native_wheel_notches(f32 x, f32 y):bool {
    return platform_wheel_notches(PLATFORM_WINDOWS, x, y)
}

// As winit: where the system puts it, then sized for the DPI it has there.
pub fn platform_native_window_create(i32 width, i32 height, bool visible):platform_native_window_t {
    var result = platform_native_window_t{status: PLATFORM_NATIVE_UNAVAILABLE, handle: platform_native_handle_none()}
    if !win32_ensure_class() { return result }
    // WS_OVERLAPPEDWINDOW, CW_USEDEFAULT
    i32 anywhere = -2147483648
    var hwnd = win32_create_window_ex_w(0, &g_win32_class_name[0] as anyptr, &g_win32_default_title[0] as anyptr, 0x00CF0000, anywhere, anywhere, 320, 200, 0 as anyptr, 0 as anyptr, win32_get_module_handle_w(0 as anyptr), 0 as anyptr)
    if hwnd == (0 as anyptr) { return result }
    win32_set_window_long_ptr_w(hwnd, -21, ac.new(win32_state_t{}) as anyptr as i64)
    result.status = PLATFORM_NATIVE_OK
    result.handle = platform_native_handle_t{kind: PLATFORM_HANDLE_WIN32_HWND, id: hwnd as u64}
    platform_native_window_resize(result.handle, width, height)
    if visible { win32_show_window(hwnd, 5) }
    return result
}

pub fn platform_native_window_create_styled(i32 width, i32 height, bool visible, bool decorations, bool resizable):platform_native_window_t {
    var made = platform_native_window_create(width, height, false)
    if made.status != PLATFORM_NATIVE_OK { return made }
    if !resizable { platform_native_window_set_resizable(made.handle, false) }
    if !decorations { platform_native_window_set_decorations(made.handle, false) }
    if visible { win32_show_window(win32_hwnd(made.handle), 5) }
    return made
}

pub fn platform_native_window_destroy(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var r = win32_destroy_window(hwnd)
    return r != 0
}

pub fn platform_native_window_valid(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_is_window(hwnd) != 0
}

pub fn platform_native_window_show(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    win32_show_window(hwnd, 4)
    win32_update_window(hwnd)
    return true
}

pub fn platform_native_window_hide(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    win32_show_window(hwnd, 0)
    return true
}

pub fn platform_native_window_set_title(platform_native_handle_t h, string title):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var needed = win32_multi_byte_to_wide_char(65001, 0, title.ref(), title.len() as i32, &g_win32_title_buffer[0] as anyptr, 511)
    if needed <= 0 || needed >= 511 { return false }
    g_win32_title_buffer[needed] = 0
    return win32_set_window_text_w(hwnd, &g_win32_title_buffer[0] as anyptr) != 0
}

pub fn platform_native_window_set_position(platform_native_handle_t h, i32 x, i32 y):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    u32 flags = 0x0015
    return win32_set_window_pos(hwnd, 0 as anyptr, x, y, 0, 0, flags) != 0
}

pub fn platform_native_window_resize(platform_native_handle_t h, i32 width, i32 height):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var outer = win32_outer(hwnd, width, height)
    u32 flags = 0x0016
    return win32_set_window_pos(hwnd, 0 as anyptr, 0, 0, outer[0], outer[1], flags) != 0
}

pub fn platform_native_window_invalidate(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_invalidate_rect(hwnd, 0 as anyptr, 1) != 0
}

pub fn platform_native_window_post(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_post_message_w(hwnd, msg, wparam, lparam) != 0
}

pub fn platform_native_window_send(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):i64 {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return 0 }
    return win32_send_message_w(hwnd, msg, wparam, lparam)
}

// The size of its content, in logical pixels, and its place on the screen.
pub fn platform_native_window_rect(platform_native_handle_t h):platform_native_window_info_t {
    var out = platform_native_window_info_t{}
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return out }
    var client = win32_rect_t{}
    var outer = win32_rect_t{}
    if win32_get_client_rect(hwnd, &client as anyptr) != 0 {
        var dpi = win32_dpi(hwnd)
        out.width = win32_logical(client.right - client.left, dpi)
        out.height = win32_logical(client.bottom - client.top, dpi)
    }
    if win32_get_window_rect(hwnd, &outer as anyptr) != 0 {
        out.x = outer.left
        out.y = outer.top
    }
    var visible = win32_is_window_visible(hwnd) != 0
    out.visible = visible
    return out
}

pub fn platform_native_events_pending():int {
    return g_win32_q_count
}

pub fn platform_native_poll_event():platform_native_event_t {
    var out = platform_native_event_t{}
    if g_win32_q_count == 0 { return out }
    out = g_win32_q[g_win32_q_head]
    g_win32_q_head = (g_win32_q_head + 1) % WIN32_EVENT_QUEUE
    g_win32_q_count -= 1
    return out
}

pub fn platform_native_turn_begin():anyptr { return null }
pub fn platform_native_turn_end(anyptr turn):void {}
pub fn platform_native_pump():int {
    var msg = win32_msg_t{}
    var count = 0
    for count < 256 {
        if win32_peek_message_w(&msg as anyptr, 0 as anyptr, 0 as u32, 0 as u32, 1) == 0 { break }
        win32_translate_message(&msg as anyptr)
        win32_dispatch_message_w(&msg as anyptr)
        count += 1
    }
    return count
}

pub fn platform_native_surface_acquire(platform_native_handle_t h):platform_native_surface_t {
    var out = platform_native_surface_t{}
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return out }
    var dc = win32_get_dc(hwnd)
    if dc == (0 as anyptr) { return out }
    var rect = win32_rect_t{}
    if win32_get_client_rect(hwnd, &rect as anyptr) == 0 {
        win32_release_dc(hwnd, dc)
        return out
    }
    out.dc = dc
    out.x = 0
    out.y = 0
    out.width = rect.right - rect.left
    out.height = rect.bottom - rect.top
    var ok = true
    if out.width <= 0 || out.height <= 0 { ok = false }
    if !ok {
        win32_release_dc(hwnd, dc)
        out.dc = 0 as anyptr
        out.width = 0
        out.height = 0
    }
    out.ok = ok
    return out
}

pub fn platform_native_surface_release(platform_native_handle_t h, platform_native_surface_t surface):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    if surface.dc == (0 as anyptr) { return false }
    return win32_release_dc(hwnd, surface.dc) != 0
}

fn win32_resolve_gdi():bool {
    if g_win32_stretch_dib_raw != 0 && g_win32_get_pixel_raw != 0 && g_win32_create_dc_raw != 0 && g_win32_create_bitmap_raw != 0 && g_win32_select_object_raw != 0 && g_win32_delete_object_raw != 0 && g_win32_delete_dc_raw != 0 && g_win32_bitblt_raw != 0 { return true }
    var module = g_win32_gdi_module_raw as anyptr
    if module == (0 as anyptr) {
        module = win32_load_library_a(&g_win32_gdi32_dll[0] as anyptr)
        if module == (0 as anyptr) { return false }
        g_win32_gdi_module_raw = module as u64
    }
    if g_win32_stretch_dib_raw == 0 {
        var p = win32_get_proc_address(module, &g_win32_stretch_dib_bits_name[0] as anyptr)
        if p == (0 as anyptr) { return false }
        g_win32_stretch_dib_raw = p as u64
    }
    if g_win32_get_pixel_raw == 0 {
        var p2 = win32_get_proc_address(module, &g_win32_get_pixel_name[0] as anyptr)
        if p2 == (0 as anyptr) { return false }
        g_win32_get_pixel_raw = p2 as u64
    }
    if g_win32_create_dc_raw == 0 {
        var p3 = win32_get_proc_address(module, &g_win32_create_compatible_dc_name[0] as anyptr)
        if p3 == (0 as anyptr) { return false }
        g_win32_create_dc_raw = p3 as u64
    }
    if g_win32_create_bitmap_raw == 0 {
        var p4 = win32_get_proc_address(module, &g_win32_create_compatible_bitmap_name[0] as anyptr)
        if p4 == (0 as anyptr) { return false }
        g_win32_create_bitmap_raw = p4 as u64
    }
    if g_win32_select_object_raw == 0 {
        var p5 = win32_get_proc_address(module, &g_win32_select_object_name[0] as anyptr)
        if p5 == (0 as anyptr) { return false }
        g_win32_select_object_raw = p5 as u64
    }
    if g_win32_delete_object_raw == 0 {
        var p6 = win32_get_proc_address(module, &g_win32_delete_object_name[0] as anyptr)
        if p6 == (0 as anyptr) { return false }
        g_win32_delete_object_raw = p6 as u64
    }
    if g_win32_delete_dc_raw == 0 {
        var p7 = win32_get_proc_address(module, &g_win32_delete_dc_name[0] as anyptr)
        if p7 == (0 as anyptr) { return false }
        g_win32_delete_dc_raw = p7 as u64
    }
    if g_win32_bitblt_raw == 0 {
        var p8 = win32_get_proc_address(module, &g_win32_bitblt_name[0] as anyptr)
        if p8 == (0 as anyptr) { return false }
        g_win32_bitblt_raw = p8 as u64
    }
    return true
}

fn win32_gdi_stretch_dib_bits(anyptr hdc, i32 width, i32 height, anyptr bgra, anyptr bmi):i32 {
    var c = win32_closure_t{addr: g_win32_stretch_dib_raw as anyptr}
    var f = (&c as anyptr) as win32_stretch_dib_bits_fn_t
    return f(hdc, 0, 0, width, height, 0, 0, width, height, bgra, bmi, 0 as u32, 0x00CC0020 as u32)
}

// Blit a top-down 32bpp BGRA software pixel buffer to the window's HDC via
// StretchDIBits. Alpha is ignored by GDI; callers pass opaque or already
// blended pixels. Returns true when GDI copied at least one scan line.
pub fn platform_native_surface_present_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) || bgra == (0 as anyptr) || width <= 0 || height <= 0 { return false }
    if !win32_resolve_gdi() { return false }
    var bmi = win32_bitmapinfoheader_t{}
    bmi.size = @sizeof(win32_bitmapinfoheader_t) as u32
    bmi.width = width
    bmi.height = -height
    bmi.planes = 1 as u16
    bmi.bit_count = 32 as u16
    var dc = win32_get_dc(hwnd)
    if dc == (0 as anyptr) { return false }
    var lines = win32_gdi_stretch_dib_bits(dc, width, height, bgra, &bmi as anyptr)
    win32_release_dc(hwnd, dc)
    return lines > 0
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

// Read a pixel from the window's HDC (COLORREF 0x00BBGGRR). A hidden window
// has no backing surface, so Windows returns CLR_INVALID (0xFFFFFFFF) here.
pub fn platform_native_surface_read_pixel(platform_native_handle_t h, i32 x, i32 y):u32 {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return 0 as u32 }
    if !win32_resolve_gdi() { return 0 as u32 }
    var dc = win32_get_dc(hwnd)
    if dc == (0 as anyptr) { return 0 as u32 }
    var c = win32_closure_t{addr: g_win32_get_pixel_raw as anyptr}
    var f = (&c as anyptr) as win32_get_pixel_fn_t
    var color = f(dc, x, y)
    win32_release_dc(hwnd, dc)
    return color
}

fn win32_gdi_get_pixel(anyptr dc, i32 x, i32 y):u32 {
    var c = win32_closure_t{addr: g_win32_get_pixel_raw as anyptr}
    var f = (&c as anyptr) as win32_get_pixel_fn_t
    return f(dc, x, y)
}

fn win32_gdi_create_dc(anyptr compat):anyptr {
    var c = win32_closure_t{addr: g_win32_create_dc_raw as anyptr}
    var f = (&c as anyptr) as win32_create_dc_fn_t
    return f(compat)
}

fn win32_gdi_create_bitmap(anyptr dc, i32 width, i32 height):anyptr {
    var c = win32_closure_t{addr: g_win32_create_bitmap_raw as anyptr}
    var f = (&c as anyptr) as win32_create_bitmap_fn_t
    return f(dc, width, height)
}

fn win32_gdi_select_object(anyptr dc, anyptr obj):anyptr {
    var c = win32_closure_t{addr: g_win32_select_object_raw as anyptr}
    var f = (&c as anyptr) as win32_select_object_fn_t
    return f(dc, obj)
}

fn win32_gdi_delete_object(anyptr obj):i32 {
    var c = win32_closure_t{addr: g_win32_delete_object_raw as anyptr}
    var f = (&c as anyptr) as win32_delete_gdi_fn_t
    return f(obj)
}

fn win32_gdi_delete_dc(anyptr dc):i32 {
    var c = win32_closure_t{addr: g_win32_delete_dc_raw as anyptr}
    var f = (&c as anyptr) as win32_delete_gdi_fn_t
    return f(dc)
}

fn win32_gdi_bitblt(anyptr dst, i32 x, i32 y, i32 width, i32 height, anyptr src, i32 sx, i32 sy, u32 rop):i32 {
    var c = win32_closure_t{addr: g_win32_bitblt_raw as anyptr}
    var f = (&c as anyptr) as win32_bitblt_fn_t
    return f(dst, x, y, width, height, src, sx, sy, rop)
}

// Memory-DIB present path: copy the BGRA buffer into a compatible bitmap via
// StretchDIBits, BitBlt it onto the window HDC, and read a pixel back with
// GetPixel from the memory DC (COLORREF 0x00BBGGRR). Returns CLR_INVALID
// (0xFFFFFFFF) on failure. This proves pixel conversion/readback even though
// a hidden window's own HDC cannot be read back.
pub fn platform_native_surface_present_memory_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):u32 {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) || bgra == (0 as anyptr) || width <= 0 || height <= 0 { return 0xFFFFFFFF as u32 }
    if !win32_resolve_gdi() { return 0xFFFFFFFF as u32 }
    var win_dc = win32_get_dc(hwnd)
    if win_dc == (0 as anyptr) { return 0xFFFFFFFF as u32 }
    var mem_dc = win32_gdi_create_dc(0 as anyptr)
    if mem_dc == (0 as anyptr) {
        win32_release_dc(hwnd, win_dc)
        return 0xFFFFFFFF as u32
    }
    var bmp = win32_gdi_create_bitmap(win_dc, width, height)
    if bmp == (0 as anyptr) {
        win32_gdi_delete_dc(mem_dc)
        win32_release_dc(hwnd, win_dc)
        return 0xFFFFFFFF as u32
    }
    var old = win32_gdi_select_object(mem_dc, bmp)
    var bmi = win32_bitmapinfoheader_t{}
    bmi.size = @sizeof(win32_bitmapinfoheader_t) as u32
    bmi.width = width
    bmi.height = -height
    bmi.planes = 1 as u16
    bmi.bit_count = 32 as u16
    var lines = win32_gdi_stretch_dib_bits(mem_dc, width, height, bgra, &bmi as anyptr)
    u32 color = 0xFFFFFFFF
    if lines > 0 {
        win32_gdi_bitblt(win_dc, 0, 0, width, height, mem_dc, 0, 0, 0x00CC0020 as u32)
        color = win32_gdi_get_pixel(mem_dc, 0, 0)
    }
    win32_gdi_select_object(mem_dc, old)
    win32_gdi_delete_object(bmp)
    win32_gdi_delete_dc(mem_dc)
    win32_release_dc(hwnd, win_dc)
    return color
}

pub fn platform_native_test_post_mouse_move(i32 x, i32 y):bool { return false }
pub fn platform_native_test_post_key(i32 keycode, i32 flags, string chars):bool { return false }
pub fn platform_native_test_post_keycode(i32 keycode, i32 key_down):bool { return false }

fn win32_style_of(anyptr hwnd):i64 {
    return win32_get_window_long_ptr_w(hwnd, -16)
}

fn win32_apply_style(anyptr hwnd, i64 style):bool {
    win32_set_window_long_ptr_w(hwnd, -16, style)
    u32 flags = 0x0037
    var r = win32_set_window_pos(hwnd, 0 as anyptr, 0, 0, 0, 0, flags)
    return r != 0
}

pub fn platform_native_window_set_resizable(platform_native_handle_t h, bool resizable):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var style = win32_style_of(hwnd)
    if resizable {
        style = style | 0x00040000
    } else {
        if (style & 0x00040000) != 0 { style = style ^ 0x00040000 }
    }
    return win32_apply_style(hwnd, style)
}

// Without decorations it is a popup, which the system gives no title bar.
pub fn platform_native_window_set_decorations(platform_native_handle_t h, bool decorations):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    // WS_CAPTION, WS_POPUP; the content keeps its size.
    var info = platform_native_window_rect(h)
    i64 popup = 0x80000000
    var style = win32_style_of(hwnd) & (0xFFFFFFFF - 0x00C00000 - popup)
    if decorations { style = style | 0x00C00000 } else { style = style | popup }
    return win32_apply_style(hwnd, style) && platform_native_window_resize(h, info.width, info.height)
}

pub fn platform_native_window_flags(platform_native_handle_t h):int {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return 0 }
    var style = win32_style_of(hwnd)
    var flags = 0
    if (style & 0x00040000) != 0 { flags = flags | 1 }
    if (style & 0x00C00000) != 0 { flags = flags | 2 }
    return flags
}

pub fn platform_native_window_set_min_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) || width < 0 || height < 0 { return false }
    var state = win32_state(hwnd)
    state.min_w = width
    state.min_h = height
    return true
}

pub fn platform_native_window_set_max_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) || width < 0 || height < 0 { return false }
    var state = win32_state(hwnd)
    state.max_w = width
    state.max_h = height
    return true
}

pub fn platform_native_window_size_limits(platform_native_handle_t h):(i32, i32, i32, i32) {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return (0, 0, 0, 0) }
    var state = win32_state(hwnd)
    return (state.min_w, state.min_h, state.max_w, state.max_h)
}

pub fn platform_native_window_set_maximized(platform_native_handle_t h, bool maximized):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var was_visible = win32_is_window_visible(hwnd) != 0
    if maximized { win32_show_window(hwnd, 3) } else { win32_show_window(hwnd, 9) }
    if !was_visible { win32_show_window(hwnd, 0) }
    return true
}

pub fn platform_native_window_is_maximized(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_is_zoomed(hwnd) != 0
}

pub fn platform_native_window_set_minimized(platform_native_handle_t h, bool minimized):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var was_visible = win32_is_window_visible(hwnd) != 0
    if minimized { win32_show_window(hwnd, 6) } else { win32_show_window(hwnd, 9) }
    if !was_visible { win32_show_window(hwnd, 0) }
    return true
}

pub fn platform_native_window_is_minimized(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_is_iconic(hwnd) != 0
}

pub fn platform_native_window_set_fullscreen(platform_native_handle_t h, bool fullscreen):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var state = win32_state(hwnd)
    if fullscreen == state.fullscreen { return true }
    if fullscreen {
        var mon = win32_monitor_from_window(hwnd, 2 as u32)
        if mon == (0 as anyptr) { return false }
        var mi = win32_monitorinfo_t{}
        mi.cb_size = 40 as u32
        if win32_get_monitor_info_w(mon, &mi as anyptr) == 0 { return false }
        win32_get_window_rect(hwnd, &state.saved as anyptr)
        state.saved_style = win32_style_of(hwnd)
        i64 popup = 0x80000000 as i64
        var keep = state.saved_style & (0 - 1 - 0x00CF0000)
        win32_set_window_long_ptr_w(hwnd, -16, keep | popup)
        u32 flags = 0x0034
        var mw = mi.mon_right - mi.mon_left
        var mh = mi.mon_bottom - mi.mon_top
        win32_set_window_pos(hwnd, 0 as anyptr, mi.mon_left, mi.mon_top, mw, mh, flags)
        state.fullscreen = true
        return true
    }
    win32_set_window_long_ptr_w(hwnd, -16, state.saved_style)
    u32 flags2 = 0x0034
    win32_set_window_pos(hwnd, 0 as anyptr, state.saved.left, state.saved.top, state.saved.right - state.saved.left, state.saved.bottom - state.saved.top, flags2)
    state.fullscreen = false
    return true
}

pub fn platform_native_window_is_fullscreen(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_state(hwnd).fullscreen
}

pub fn platform_native_window_set_always_on_top(platform_native_handle_t h, bool top):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var after = (0 - 2) as anyptr
    if top { after = (0 - 1) as anyptr }
    u32 flags = 0x0013
    return win32_set_window_pos(hwnd, after, 0, 0, 0, 0, flags) != 0
}

pub fn platform_native_window_is_always_on_top(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var ex = win32_get_window_long_ptr_w(hwnd, -20)
    return (ex & 0x8) != 0
}

pub fn platform_native_window_set_click_through(platform_native_handle_t h, bool through):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var ex = win32_get_window_long_ptr_w(hwnd, -20)
    if through {
        ex = ex | 0x00080020
        win32_set_layered_window_attributes(hwnd, 0 as u32, 255 as u8, 2 as u32)
    } else {
        if (ex & 0x00080020) != 0 { ex = ex ^ (ex & 0x00080020) }
    }
    win32_set_window_long_ptr_w(hwnd, -20, ex)
    u32 flags = 0x0037
    win32_set_window_pos(hwnd, 0 as anyptr, 0, 0, 0, 0, flags)
    return true
}

pub fn platform_native_window_is_click_through(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var ex = win32_get_window_long_ptr_w(hwnd, -20)
    return (ex & 0x20) != 0
}

pub fn platform_native_window_set_title_visible(platform_native_handle_t h, bool visible):bool {
    return false
}

pub fn platform_native_window_title_visible(platform_native_handle_t h):bool {
    return true
}

pub fn platform_native_window_set_titlebar_transparent(platform_native_handle_t h, bool transparent):bool {
    return false
}

pub fn platform_native_window_titlebar_transparent(platform_native_handle_t h):bool {
    return false
}


anyptr g_win32_wait_timer = null

// winit's create_high_resolution_timer and set_high_resolution_timer: a wait goes by the system's clock, which ticks 64 times a
// second, where an animation needs finer. Null before Windows 10 1803.
fn win32_wait_timer(i32 timeout_ms):anyptr {
    if g_win32_wait_timer == null {
        // CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS.
        g_win32_wait_timer = win32_create_waitable_timer_ex_w(null, null, 0x2, 0x1F0003)
    }
    // From now on, in units of 100 ns.
    i64 due = -(timeout_ms as i64) * 10000
    if g_win32_wait_timer == null || win32_set_waitable_timer(g_win32_wait_timer, &due as anyptr, 0, null, null, 0) == 0 { return null }
    return g_win32_wait_timer
}

// Wait up to timeout_ms for input/messages with MsgWaitForMultipleObjects, then
// pump the message queue. Returns native messages processed (0 on timeout, -1
// on wait failure). If normalized events are already queued, returns 0 at once.
pub fn platform_native_wait_events(i32 timeout_ms):int {
    if g_win32_q_count > 0 { return 0 }
    if timeout_ms < 0 { timeout_ms = 0 }
    u32 wake_mask = 0x04FF
    anyptr timer = null
    if timeout_ms > 0 { timer = win32_wait_timer(timeout_ms) }
    u32 timers = 0
    var timeout = timeout_ms as u32
    if timer != null {
        timers = 1
        // INFINITE.
        timeout = 0xFFFFFFFF
    }
    var r = win32_msg_wait_for_multiple_objects(timers, &timer as anyptr, 0, timeout, wake_mask)
    if r == timers { return platform_native_pump() }
    if r == 0 || r == 258 { return 0 }
    return -1
}

// Clipboard text as CPUI platform/windows.rs: CF_UNICODETEXT, retry
// OpenClipboard 5 times 5 ms apart, newlines normalized to \n on read.
pub fn platform_native_clipboard_text():(bool, string) {
    var opened = false
    for var attempt = 0; attempt < 5; attempt += 1 {
        if win32_open_clipboard(0 as anyptr) != 0 {
            opened = true
            break
        }
        if attempt + 1 < 5 { win32_sleep(5) }
    }
    if !opened { return (false, '') }
    var out_has = false
    var out = ''
    var handle = win32_get_clipboard_data(13 as u32)
    if handle != (0 as anyptr) {
        var units = win32_global_size(handle) / (2 as u64)
        var raw = win32_global_lock(handle)
        if raw != (0 as anyptr) {
            out_has = true
            var limit = units as int
            var i = 0
            for i < limit {
                var unit = *((raw as int + i * 2) as anyptr as ptr<u16>)
                if unit == 0 { break }
                i += 1
            }
            if i > 0 {
                var needed = win32_wide_char_to_multi_byte(65001, 0, raw, i as i32, 0 as anyptr, 0, 0 as anyptr, 0 as anyptr)
                if needed > 0 {
                    var buf = libc.malloc(needed as u64)
                    if buf != (0 as anyptr) {
                        var wrote = win32_wide_char_to_multi_byte(65001, 0, raw, i as i32, buf, needed, 0 as anyptr, 0 as anyptr)
                        if wrote > 0 {
                            var s = string.alloc(&ac.heap, buf, wrote as int)
                            var norm = platform_unix_newlines(s)
                            if norm.ref() != s.ref() { s.deinit() }
                            out = norm
                        }
                        libc.free(buf)
                    }
                }
            }
            win32_global_unlock(handle)
        }
    }
    win32_close_clipboard()
    return (out_has, out)
}

// Clipboard text as CPUI platform/windows.rs: write CF_UNICODETEXT in movable
// global memory, CRLF newlines on Windows, retry OpenClipboard 5 times.
pub fn platform_native_set_clipboard_text(string text):bool {
    var wt = platform_windows_newlines(text)
    defer {
        if wt.ref() != text.ref() { wt.deinit() }
    }
    var needed = win32_multi_byte_to_wide_char(65001, 0, wt.ref(), wt.len() as i32, 0 as anyptr, 0)
    if needed <= 0 { return false }
    var units = needed + 1
    var wide = libc.malloc((units as u64) * 2)
    if wide == (0 as anyptr) { return false }
    var wrote = win32_multi_byte_to_wide_char(65001, 0, wt.ref(), wt.len() as i32, wide, needed)
    if wrote <= 0 {
        libc.free(wide)
        return false
    }
    *((wide as int + (needed as int) * 2) as anyptr as ptr<u16>) = 0 as u16
    var opened = false
    for var attempt = 0; attempt < 5; attempt += 1 {
        if win32_open_clipboard(0 as anyptr) != 0 {
            opened = true
            break
        }
        if attempt + 1 < 5 { win32_sleep(5) }
    }
    if !opened {
        libc.free(wide)
        return false
    }
    var ok = false
    win32_empty_clipboard()
    var memory = win32_global_alloc(2 as u32, (units as u64) * 2)
    if memory != (0 as anyptr) {
        var data = win32_global_lock(memory)
        if data != (0 as anyptr) {
            libc.memmove(data, wide, (units as u64) * 2)
            win32_global_unlock(memory)
            var taken = win32_set_clipboard_data(13 as u32, memory)
            if taken != (0 as anyptr) { ok = true } else { win32_global_free(memory) }
        } else {
            win32_global_free(memory)
        }
    }
    win32_close_clipboard()
    libc.free(wide)
    return ok
}

fn win32_clipboard_open_retry():bool {
    for var attempt = 0; attempt < 5; attempt += 1 {
        if win32_open_clipboard(0 as anyptr) != 0 { return true }
        if attempt + 1 < 5 { win32_sleep(5) }
    }
    return false
}

fn win32_clipboard_read_format(u32 format):vec<u8> {
    var empty = vec<u8>.alloc(&ac.heap, 0, 0)
    var handle = win32_get_clipboard_data(format)
    if handle == (0 as anyptr) { return empty }
    var size = win32_global_size(handle)
    if size == 0 { return empty }
    var raw = win32_global_lock(handle)
    if raw == (0 as anyptr) { return empty }
    var data = vec<u8>.alloc(&ac.heap, 0, size as int)
    libc.memmove(&data[0] as anyptr, raw, size)
    win32_global_unlock(handle)
    empty.deinit()
    return data
}

fn win32_clipboard_put_format(u32 format, anyptr bytes, u64 len):bool {
    var memory = win32_global_alloc(2 as u32, len)
    if memory == (0 as anyptr) { return false }
    var data = win32_global_lock(memory)
    if data == (0 as anyptr) {
        win32_global_free(memory)
        return false
    }
    libc.memmove(data, bytes, len)
    win32_global_unlock(memory)
    var taken = win32_set_clipboard_data(format, memory)
    if taken == (0 as anyptr) {
        win32_global_free(memory)
        return false
    }
    return true
}

fn win32_clipboard_image_from_dib(u32 format):clipboard_image_result_t {
    var none = clipboard_image_result_t{image: clipboard_image_empty()}
    var dib = win32_clipboard_read_format(format)
    if dib.len() == 0 {
        dib.deinit()
        return none
    }
    var rgba = clipboard_dib_rgba(&dib[0] as anyptr, dib.len())
    dib.deinit()
    if !rgba.ok {
        rgba.rgba.deinit()
        return none
    }
    var img = clipboard_image_from_rgba(rgba.width, rgba.height, &rgba.rgba[0] as anyptr, rgba.rgba.len())
    rgba.rgba.deinit()
    return img
}

// Clipboard image as CPUI platform/windows.rs: registered "PNG" format first,
// else CF_DIBV5 / CF_DIB converted to RGBA then PNG-encoded.
pub fn platform_native_clipboard_image():clipboard_image_result_t {
    var none = clipboard_image_result_t{image: clipboard_image_empty()}
    if !win32_clipboard_open_retry() { return none }
    var png_fmt = win32_register_clipboard_format_w(&g_win32_png_format_name[0] as anyptr)
    if png_fmt != 0 {
        var bytes = win32_clipboard_read_format(png_fmt)
        if bytes.len() > 0 {
            var res = clipboard_image_from_png(bytes)
            if res.ok {
                win32_close_clipboard()
                return res
            }
        } else {
            bytes.deinit()
        }
    }
    var img = win32_clipboard_image_from_dib(17 as u32)
    if img.ok {
        win32_close_clipboard()
        return img
    }
    var img2 = win32_clipboard_image_from_dib(8 as u32)
    if img2.ok {
        win32_close_clipboard()
        return img2
    }
    win32_close_clipboard()
    return none
}

// Copies a ClipboardImage as PNG and as CF_DIBV5 (decoded from its PNG), like
// CPUI windows.rs set_image.
pub fn platform_native_set_clipboard_image(clipboard_image_t image):bool {
    if image.png_data.len() == 0 { return false }
    var bmp = bitmap_from_png(&image.png_data[0] as anyptr, image.png_data.len())
    var dib = vec<u8>.alloc(&ac.heap, 0, 0)
    var has_dib = false
    if bmp.ok {
        if bmp.bitmap.width > 0 && bmp.bitmap.height > 0 && bmp.bitmap.rgba.len() > 0 {
            dib = clipboard_rgba_dib(bmp.bitmap.width, bmp.bitmap.height, &bmp.bitmap.rgba[0] as anyptr)
            if dib.len() > 0 { has_dib = true }
        }
        bmp.bitmap.rgba.deinit()
    }
    if !win32_clipboard_open_retry() {
        dib.deinit()
        return false
    }
    win32_empty_clipboard()
    var ok = false
    var png_fmt = win32_register_clipboard_format_w(&g_win32_png_format_name[0] as anyptr)
    if png_fmt != 0 {
        if win32_clipboard_put_format(png_fmt, &image.png_data[0] as anyptr, image.png_data.len() as u64) { ok = true }
    }
    if has_dib {
        if win32_clipboard_put_format(17 as u32, &dib[0] as anyptr, dib.len() as u64) { ok = true }
    }
    win32_close_clipboard()
    dib.deinit()
    return ok
}

// ---------------------------------------------------------------------------
// What View::frame and Runner::create ask of the window beyond its size and state
// (app/view.rs, platform.rs, platform/windows/appearance.rs and winit's Windows window): the
// cursor, attention, the window drag, the title bar's double click, the window menu, the screens
// and the appearance. user32's further calls, shcore, dwmapi and advapi32 are resolved at run time,
// as gdi32's are.
//
// Left out: the taskbar badge (windows/badge.rs draws an overlay icon for ITaskbarList3), the
// file dialog (windows/file_dialog.rs runs IFileOpenDialog/IFileSaveDialog on a thread of its own)
// and skip_taskbar (ITaskbarList::DeleteTab): COM objects and a dialog thread that this backend
// does not have yet. A file dialog answers that it could not be shown, as Rust does where it has
// none.
// ---------------------------------------------------------------------------

type win32_fn_load_cursor_t = fn(anyptr, anyptr):anyptr
type win32_fn_ptr_ptr_t = fn(anyptr):anyptr
type win32_fn_ptr_t = fn():anyptr
type win32_fn_i32_ptr_t = fn(anyptr):i32
type win32_fn_i32_t = fn():i32
type win32_fn_i32_ptr2_t = fn(anyptr, anyptr):i32
type win32_fn_menu_t = fn(anyptr, i32):anyptr
type win32_fn_menu_item_t = fn(anyptr, u32, u32):i32
type win32_fn_track_t = fn(anyptr, u32, i32, i32, i32, anyptr, anyptr):i32
type win32_fn_enum_t = fn(anyptr, anyptr, anyptr, i64):i32
type win32_fn_dpi_t = fn(anyptr, i32, anyptr, anyptr):i32
type win32_fn_dwm_t = fn(anyptr, u32, anyptr, u32):i32
type win32_fn_reg_t = fn(anyptr, anyptr, anyptr, u32, anyptr, anyptr, anyptr):i32
type win32_fn_text_t = fn(anyptr, anyptr, i32):i32

type win32_point_t = struct {
    i32 x
    i32 y
}

type win32_flashwinfo_t = struct {
    u32 cb_size
    anyptr hwnd
    u32 flags
    u32 count
    u32 timeout
}

fn win32_proc(string dll, string name):anyptr {
    var module = win32_load_library_a(dll.to_cstr() as anyptr)
    if module == (0 as anyptr) { return 0 as anyptr }
    return win32_get_proc_address(module, name.to_cstr() as anyptr)
}

fn win32_user32(string name):anyptr {
    return win32_proc('user32.dll', name)
}

// A null-terminated UTF-16 copy of `s`.
fn win32_wide(string s):vec<u16> {
    var out = vec<u16>.alloc(&ac.heap, 0, 0)
    if s.len() > 0 {
        var needed = win32_multi_byte_to_wide_char(65001, 0, s.ref(), s.len() as i32, 0 as anyptr, 0)
        if needed > 0 {
            out = vec<u16>.alloc(&ac.heap, 0, needed as int)
            win32_multi_byte_to_wide_char(65001, 0, s.ref(), s.len() as i32, &out[0] as anyptr, needed)
        }
    }
    out.push(0 as u16)
    return out
}

// ---- The cursor (winit util.rs to_windows_cursor, Window::set_cursor, WM_SETCURSOR) ----

fn win32_cursor_resource(int icon):u64 {
    // IDC_ARROW 32512, IBEAM 32513, WAIT 32514, CROSS 32515, SIZENWSE 32642, SIZENESW 32643,
    // SIZEWE 32644, SIZENS 32645, SIZEALL 32646, NO 32648, HAND 32649, APPSTARTING 32650,
    // HELP 32651.
    if icon == CURSOR_POINTER { return 32649 }
    if icon == CURSOR_CROSSHAIR { return 32515 }
    if icon == CURSOR_TEXT || icon == CURSOR_VERTICAL_TEXT { return 32513 }
    if icon == CURSOR_NOT_ALLOWED { return 32648 }
    if icon == CURSOR_GRAB || icon == CURSOR_GRABBING || icon == CURSOR_MOVE || icon == CURSOR_ALL_SCROLL { return 32646 }
    if icon == CURSOR_RESIZE_HORIZONTAL || icon == CURSOR_RESIZE_COLUMN { return 32644 }
    if icon == CURSOR_RESIZE_VERTICAL || icon == CURSOR_RESIZE_ROW { return 32645 }
    if icon == CURSOR_RESIZE_NESW { return 32643 }
    if icon == CURSOR_RESIZE_NWSE { return 32642 }
    if icon == CURSOR_WAIT { return 32514 }
    if icon == CURSOR_PROGRESS { return 32650 }
    if icon == CURSOR_HELP { return 32651 }
    // The arrow for the cursors Windows does not have.
    return 32512
}

fn win32_set_cursor_now(int icon):bool {
    var load = win32_user32('LoadCursorW')
    var set = win32_user32('SetCursor')
    if load == (0 as anyptr) || set == (0 as anyptr) { return false }
    var lc = win32_closure_t{addr: load}
    var load_fn = (&lc as anyptr) as win32_fn_load_cursor_t
    var cursor = load_fn(0 as anyptr, win32_cursor_resource(icon) as anyptr)
    var sc = win32_closure_t{addr: set}
    var set_fn = (&sc as anyptr) as win32_fn_ptr_ptr_t
    set_fn(cursor)
    return true
}

// Window::set_cursor: the cursor the window shows over its client area, at once and with each
// WM_SETCURSOR.
pub fn platform_native_window_set_cursor(platform_native_handle_t h, int icon):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    win32_state(hwnd).cursor = icon
    return win32_set_cursor_now(icon)
}

pub fn platform_native_window_cursor(platform_native_handle_t h):int {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return 0 }
    return win32_state(hwnd).cursor
}

pub fn platform_native_test_reset_cursor_rects(platform_native_handle_t h):bool { return false }

pub fn platform_native_test_cursor_is(platform_native_handle_t h, int icon):bool {
    return win32_cursor_resource(platform_native_window_cursor(h)) == win32_cursor_resource(icon)
}

// ---- Attention (winit Window::request_user_attention) and the badge ----

int g_win32_attention_calls = 0

fn win32_active_window():anyptr {
    var active = win32_user32('GetActiveWindow')
    if active == (0 as anyptr) { return 0 as anyptr }
    var ac_c = win32_closure_t{addr: active}
    var active_fn = (&ac_c as anyptr) as win32_fn_ptr_t
    return active_fn()
}

// Flashes the taskbar button, or stops; ignored for the active window.
pub fn platform_native_request_attention(platform_native_handle_t h, bool has, int attention):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    g_win32_attention_calls += 1
    if win32_active_window() == hwnd { return true }
    var flash = win32_user32('FlashWindowEx')
    if flash == (0 as anyptr) { return false }
    // FLASHW_STOP 0, FLASHW_TRAY 2, FLASHW_ALL 3, FLASHW_TIMERNOFG 12.
    u32 flags = 0
    u32 count = 0
    if has {
        if attention == ATTENTION_CRITICAL {
            flags = 15
            count = 0xFFFFFFFF as u32
        } else {
            flags = 14
        }
    }
    var info = win32_flashwinfo_t{hwnd: hwnd, flags: flags, count: count}
    info.cb_size = @sizeof(win32_flashwinfo_t) as u32
    var fc = win32_closure_t{addr: flash}
    var flash_fn = (&fc as anyptr) as win32_fn_i32_ptr_t
    flash_fn(&info as anyptr)
    return true
}

pub fn platform_native_attention_calls():int {
    return g_win32_attention_calls
}

// windows/badge.rs draws the badge into an overlay icon of ITaskbarList3: left out (COM).
pub fn platform_native_set_badge(bool has, string text, render.color_t fill, render.color_t ink):bool { return false }
pub fn platform_native_badge():(bool, string) { return (false, '') }

// ---- Moving the window, its title bar and its menu ----

// Window::drag_window (winit handle_os_dragging): the system moves the window as by a press on its
// caption at the pointer.
pub fn platform_native_window_drag(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var cursor_pos = win32_user32('GetCursorPos')
    if cursor_pos == (0 as anyptr) { return false }
    var at = win32_point_t{}
    var pc = win32_closure_t{addr: cursor_pos}
    var pos_fn = (&pc as anyptr) as win32_fn_i32_ptr_t
    pos_fn(&at as anyptr)
    win32_state(hwnd).buttons = 0
    win32_release_capture()
    // WM_NCLBUTTONDOWN with HTCAPTION, the pointer's POINTS in lparam.
    var points = ((at.x as i64) & 0xFFFF) | (((at.y as i64) & 0xFFFF) << 16)
    return win32_post_message_w(hwnd, 0x00A1 as u32, 2 as u64, points) != 0
}

// Windows has no setting for it: a double click on the title bar maximizes or restores.
pub fn platform_native_title_bar_double_click_action():int {
    return PLATFORM_DOUBLE_CLICK_ZOOM
}

fn win32_menu_state(bool enabled):u32 {
    // MF_BYCOMMAND with MFS_ENABLED 0 or MFS_DISABLED 3.
    if enabled { return 0 as u32 }
    return 3 as u32
}

// Window::show_window_menu (winit handle_showing_window_menu): the system menu at (x, y) in the
// client area, in physical pixels, its items as the window's state allows; the chosen command
// is posted to the window.
pub fn platform_native_window_show_menu(platform_native_handle_t h, i32 x, i32 y):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var to_screen = win32_user32('ClientToScreen')
    var system_menu = win32_user32('GetSystemMenu')
    var enable = win32_user32('EnableMenuItem')
    var default_item = win32_user32('SetMenuDefaultItem')
    var track = win32_user32('TrackPopupMenu')
    if to_screen == (0 as anyptr) || system_menu == (0 as anyptr) || enable == (0 as anyptr) || default_item == (0 as anyptr) || track == (0 as anyptr) { return false }
    var point = win32_point_t{x: x, y: y}
    var tc = win32_closure_t{addr: to_screen}
    var to_screen_fn = (&tc as anyptr) as win32_fn_i32_ptr2_t
    if to_screen_fn(hwnd, &point as anyptr) == 0 { return false }
    var mc = win32_closure_t{addr: system_menu}
    var menu_fn = (&mc as anyptr) as win32_fn_menu_t
    var menu = menu_fn(hwnd, 0)
    if menu == (0 as anyptr) { return true }
    var maximized = win32_is_zoomed(hwnd) != 0
    var resizable = (win32_get_window_long_ptr_w(hwnd, -16) & 0x00040000) != 0
    var ec = win32_closure_t{addr: enable}
    var enable_fn = (&ec as anyptr) as win32_fn_menu_item_t
    // SC_RESTORE, SC_MOVE, SC_SIZE, SC_MINIMIZE, SC_MAXIMIZE, SC_CLOSE.
    enable_fn(menu, 0xF120 as u32, win32_menu_state(maximized && resizable))
    enable_fn(menu, 0xF010 as u32, win32_menu_state(!maximized))
    enable_fn(menu, 0xF000 as u32, win32_menu_state(!maximized && resizable))
    enable_fn(menu, 0xF020 as u32, win32_menu_state(true))
    enable_fn(menu, 0xF030 as u32, win32_menu_state(!maximized && resizable))
    enable_fn(menu, 0xF060 as u32, win32_menu_state(true))
    var dc = win32_closure_t{addr: default_item}
    var default_fn = (&dc as anyptr) as win32_fn_menu_item_t
    default_fn(menu, 0xF060 as u32, 0 as u32)
    var kc = win32_closure_t{addr: track}
    var track_fn = (&kc as anyptr) as win32_fn_track_t
    // TPM_RETURNCMD | TPM_LEFTALIGN.
    var chosen = track_fn(menu, 0x0100 as u32, point.x, point.y, 0, hwnd, 0 as anyptr)
    if chosen == 0 { return true }
    win32_post_message_w(hwnd, 0x0112 as u32, chosen as u64, 0)
    return true
}

// ---- Window attributes ----

pub fn platform_native_window_title(platform_native_handle_t h):string {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return '' }
    var get_text = win32_user32('GetWindowTextW')
    if get_text == (0 as anyptr) { return '' }
    var buf = vec<u16>.alloc(&ac.heap, 0, 512)
    var gc = win32_closure_t{addr: get_text}
    var text_fn = (&gc as anyptr) as win32_fn_text_t
    var n = text_fn(hwnd, &buf[0] as anyptr, 512)
    if n <= 0 { return '' }
    var needed = win32_wide_char_to_multi_byte(65001, 0, &buf[0] as anyptr, n, 0 as anyptr, 0, 0 as anyptr, 0 as anyptr)
    if needed <= 0 { return '' }
    var bytes = vec<u8>.alloc(&ac.heap, 0, needed as int)
    win32_wide_char_to_multi_byte(65001, 0, &buf[0] as anyptr, n, &bytes[0] as anyptr, needed, 0 as anyptr, 0 as anyptr)
    return string.alloc(&ac.heap, &bytes[0] as anyptr, needed as int)
}

// The window with its title bar and border: its place on the screen, and its size in logical pixels.
pub fn platform_native_window_outer_rect(platform_native_handle_t h):platform_native_window_info_t {
    var out = platform_native_window_info_t{}
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return out }
    var outer = win32_rect_t{}
    if win32_get_window_rect(hwnd, &outer as anyptr) != 0 {
        out.x = outer.left
        out.y = outer.top
        var dpi = win32_dpi(hwnd)
        out.width = win32_logical(outer.right - outer.left, dpi)
        out.height = win32_logical(outer.bottom - outer.top, dpi)
    }
    out.visible = win32_is_window_visible(hwnd) != 0
    return out
}

// winit places a window created without a position where Windows does (CW_USEDEFAULT).
pub fn platform_native_window_center(platform_native_handle_t h):bool { return false }

type win32_fn_margins_t = fn(anyptr, anyptr):i32

// The system keeps the alpha of what is presented where its frame reaches: all over the window.
pub fn platform_native_window_set_transparent(platform_native_handle_t h, bool transparent):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    i32 reach = 0
    if transparent { reach = -1 }
    [i32; 4] margins = [0, 0, 0, 0]
    for i in 0..4 { margins[i] = reach }
    var ec = win32_closure_t{addr: win32_proc('dwmapi.dll', 'DwmExtendFrameIntoClientArea')}
    var extend_fn = (&ec as anyptr) as win32_fn_margins_t
    if extend_fn(hwnd, &margins[0] as anyptr) != 0 { return false }
    win32_state(hwnd).transparent = transparent
    return true
}

pub fn platform_native_window_is_opaque(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    return hwnd == (0 as anyptr) || !win32_state(hwnd).transparent
}

pub fn platform_native_window_set_has_shadow(platform_native_handle_t h, bool shadow):bool { return false }
pub fn platform_native_window_has_shadow(platform_native_handle_t h):bool { return true }
pub fn platform_native_window_set_fullsize_content(platform_native_handle_t h, bool fullsize):bool { return false }
pub fn platform_native_window_fullsize_content(platform_native_handle_t h):bool { return false }

// appearance.rs dword: a DWORD under HKEY_CURRENT_USER.
fn win32_registry_dword(string path, string name):(bool, u32) {
    var get = win32_proc('advapi32.dll', 'RegGetValueW')
    if get == (0 as anyptr) { return (false, 0 as u32) }
    var wpath = win32_wide(path)
    var wname = win32_wide(name)
    defer {
        wpath.deinit()
        wname.deinit()
    }
    u32 value = 0
    u32 size = 4
    var gc = win32_closure_t{addr: get}
    var get_fn = (&gc as anyptr) as win32_fn_reg_t
    // HKEY_CURRENT_USER, RRF_RT_REG_DWORD.
    var status = get_fn(0x80000001 as anyptr, &wpath[0] as anyptr, &wname[0] as anyptr, 0x10 as u32, 0 as anyptr, &value as anyptr, &size as anyptr)
    if status != 0 { return (false, 0 as u32) }
    return (true, value)
}

// appearance.rs dark: applications should be dark where AppsUseLightTheme is 0.
fn win32_registry_dark():bool {
    var value = win32_registry_dword('Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize', 'AppsUseLightTheme')
    return value[0] && value[1] == 0
}

// Window::set_theme (winit dark_mode.rs try_theme, its DWM part): a dark title bar or not. With
// APPEARANCE_SYSTEM the value read from the registry (view.rs window_theme).
pub fn platform_native_window_set_theme(platform_native_handle_t h, int appearance):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var dark = appearance == APPEARANCE_DARK
    if appearance == APPEARANCE_SYSTEM { dark = win32_registry_dark() }
    var set = win32_proc('dwmapi.dll', 'DwmSetWindowAttribute')
    if set == (0 as anyptr) { return false }
    i32 value = 0
    if dark { value = 1 }
    var sc = win32_closure_t{addr: set}
    var set_fn = (&sc as anyptr) as win32_fn_dwm_t
    // DWMWA_USE_IMMERSIVE_DARK_MODE.
    return set_fn(hwnd, 20 as u32, &value as anyptr, 4 as u32) == 0
}

// platform::system_dark on Windows: the registry, as winit's value goes stale once a theme is set.
pub fn platform_native_system_dark(platform_native_handle_t h):bool {
    return win32_registry_dark()
}

// appearance.rs text_scale: TextScaleFactor, a percentage from 100 to 225; 1 otherwise.
pub fn platform_native_window_scale(platform_native_handle_t h):f32 {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return 0.0 }
    return (win32_dpi(hwnd) as f32) / 96.0
}

pub fn platform_native_text_scale(platform_native_handle_t h):f32 {
    var value = win32_registry_dword('Software\\Microsoft\\Accessibility', 'TextScaleFactor')
    if value[0] && value[1] >= 100 && value[1] <= 225 { return (value[1] as f32) / 100.0 }
    return 1.0
}

pub fn platform_native_window_has_focus(platform_native_handle_t h):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    return win32_active_window() == hwnd
}

// Window::set_visible (winit window_state.rs): SW_SHOW, or SW_SHOWNOACTIVATE for a window that
// does not take the keyboard.
pub fn platform_native_window_show_focused(platform_native_handle_t h, bool focused):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    if focused { win32_show_window(hwnd, 5) } else { win32_show_window(hwnd, 4) }
    return true
}

// ITaskbarList::DeleteTab: left out (COM).
pub fn platform_native_window_set_skip_taskbar(platform_native_handle_t h, bool skip):bool { return false }
// platform::set_app_id (SetCurrentProcessExplicitAppUserModelID) and the window icon
// (WM_SETICON): not ported to this backend.
pub fn platform_native_set_app_id(string id):bool { return false }
pub fn platform_native_window_set_icon(platform_native_handle_t h, bitmap_t icon):bool { return false }

// ---- Screens (winit monitor.rs, platform/windows.rs work_area) ----

[u64; 16] g_win32_monitors = []
int g_win32_monitor_count = 0

fn win32_monitor_found(anyptr monitor, anyptr hdc, anyptr rect, i64 data):i32 {
    if g_win32_monitor_count < 16 {
        g_win32_monitors[g_win32_monitor_count] = monitor as u64
        g_win32_monitor_count += 1
    }
    return 1
}

fn win32_monitor_scale(anyptr monitor):f32 {
    var get_dpi = win32_proc('shcore.dll', 'GetDpiForMonitor')
    if get_dpi == (0 as anyptr) { return 1.0 }
    u32 dpi_x = 96
    u32 dpi_y = 96
    var dc = win32_closure_t{addr: get_dpi}
    var dpi_fn = (&dc as anyptr) as win32_fn_dpi_t
    // MDT_EFFECTIVE_DPI.
    if dpi_fn(monitor, 0, &dpi_x as anyptr, &dpi_y as anyptr) != 0 || dpi_x == 0 { return 1.0 }
    return (dpi_x as f32) / 96.0
}

fn win32_monitor(anyptr monitor):platform_native_monitor_t {
    var out = platform_native_monitor_t{scale: 1.0}
    var mi = win32_monitorinfo_t{}
    mi.cb_size = 40 as u32
    if win32_get_monitor_info_w(monitor, &mi as anyptr) == 0 { return out }
    out.physical = render.rect_new(mi.mon_left as f32, mi.mon_top as f32, (mi.mon_right - mi.mon_left) as f32, (mi.mon_bottom - mi.mon_top) as f32)
    out.has_work = true
    out.work = render.rect_new(mi.work_left as f32, mi.work_top as f32, (mi.work_right - mi.work_left) as f32, (mi.work_bottom - mi.work_top) as f32)
    // MONITORINFOF_PRIMARY.
    out.primary = (mi.flags & (1 as u32)) != 0
    out.scale = win32_monitor_scale(monitor)
    return out
}

// Window::available_monitors: EnumDisplayMonitors' order.
pub fn platform_native_monitors(platform_native_handle_t h):vec<platform_native_monitor_t> {
    var out = vec<platform_native_monitor_t>.alloc(&ac.heap, platform_native_monitor_t{}, 0)
    if win32_hwnd(h) == (0 as anyptr) { return out }
    var enumerate = win32_user32('EnumDisplayMonitors')
    if enumerate == (0 as anyptr) { return out }
    g_win32_monitor_count = 0
    var ec = win32_closure_t{addr: enumerate}
    var enum_fn = (&ec as anyptr) as win32_fn_enum_t
    enum_fn(0 as anyptr, 0 as anyptr, libc.to_cfn(win32_monitor_found as anyptr), 0)
    for var i = 0; i < g_win32_monitor_count; i += 1 {
        out.push(win32_monitor(g_win32_monitors[i] as anyptr))
    }
    return out
}

// Window::current_monitor: MonitorFromWindow's nearest screen, by its bounds in physical pixels.
pub fn platform_native_window_current_monitor(platform_native_handle_t h):(bool, render.rect_t) {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return (false, render.rect_t{}) }
    var monitor = win32_monitor_from_window(hwnd, 2 as u32)
    if monitor == (0 as anyptr) { return (false, render.rect_t{}) }
    var m = win32_monitor(monitor)
    return (true, m.physical)
}

// MONITORINFOEXW and, of DEVMODEW, its size and the refreshes a second.
type win32_monitorinfo_ex_t = struct {
    win32_monitorinfo_t info
    [u16; 32] device
}

type win32_devmode_t = struct {
    [u16; 34] names
    u16 size
    [u16; 57] print
    u32 frequency
    [u32; 8] rest
}

// The system tells of no refresh: the runner goes by the rate.
pub fn platform_native_window_set_animating(platform_native_handle_t h, bool animating):void {}
pub fn platform_native_window_has_frame_clock(platform_native_handle_t h):bool { return false }
pub fn platform_native_on_refresh(platform_native_refresh_fn_t code, anyptr state):void {}

// winit's refresh_rate_millihertz: refreshes a second of the window's screen, 0 when the screen does not say.
pub fn platform_native_window_refresh_rate(platform_native_handle_t h):f64 {
    var hwnd = win32_hwnd(h)
    if hwnd == null { return 0.0 }
    var screen = win32_monitorinfo_ex_t{}
    screen.info.cb_size = @sizeof(win32_monitorinfo_ex_t) as u32
    if win32_get_monitor_info_w(win32_monitor_from_window(hwnd, 2), &screen as anyptr) == 0 { return 0.0 }
    var mode = win32_devmode_t{size: @sizeof(win32_devmode_t) as u16}
    // ENUM_CURRENT_SETTINGS.
    if win32_enum_display_settings_w(&screen.device as anyptr, 0xFFFFFFFF, &mode as anyptr) == 0 { return 0.0 }
    return mode.frequency as f64
}

// ---- File dialogs: left out (see above); the request is answered as not shown ----

fn win32_push_to(anyptr hwnd, int kind, i32 a, i32 b, u64 wparam, i64 lparam):void {
    if g_win32_q_count >= WIN32_EVENT_QUEUE { return }
    g_win32_q[g_win32_q_tail] = platform_native_event_t{kind: kind, a: a, b: b, wparam: wparam, lparam: lparam, window: hwnd as u64}
    g_win32_q_tail = (g_win32_q_tail + 1) % WIN32_EVENT_QUEUE
    g_win32_q_count += 1
}

pub fn platform_native_show_file_dialog(platform_native_handle_t h, u64 request, file_dialog_t dialog):bool {
    win32_push_to(win32_hwnd(h), PLATFORM_NATIVE_EVENT_FILE_DIALOG, 0, 0, request, 0 as i64)
    return false
}

pub fn platform_native_file_dialog_paths(u64 request):vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

pub fn platform_native_test_file_dialog_answer(bool ok, vec<string> paths):void {
}

pub fn platform_native_test_file_dialog_panel(file_dialog_t dialog):platform_native_panel_info_t {
    return platform_native_panel_info_t{}
}

// ---- Watching the screens (platform/windows/screens.rs watch) ----

int g_win32_screens_watched = 0

// A SCREENS event when the displays or the work area change, as the window procedure sees them.
pub fn platform_native_watch_screens():bool {
    g_win32_screens_watched = 1
    return true
}

pub fn platform_native_test_post_screens_changed():bool { return false }

// DropTarget: Windows' IDropTarget is not ported to this backend.
pub fn platform_native_attach_drops(platform_native_handle_t h):bool { return false }
pub fn platform_native_take_drops(platform_native_handle_t h):(bool, platform_drops_t) { return (false, platform_drops_new()) }
pub fn platform_native_detach_drops(platform_native_handle_t h):void {}

// ---- The input method (winit ime.rs, platform/windows/ime.rs) ----

type win32_fn_ime_attach_t = fn(anyptr, anyptr, u32):i32
type win32_fn_ime_notify_t = fn(anyptr, u32, u32, u32):i32
type win32_fn_ime_string_t = fn(anyptr, u32, anyptr, u32):i32

type win32_form_t = struct {
    u32 style
    i32 x
    i32 y
    win32_rect_t area
}

type win32_candidateform_t = struct {
    u32 index
    u32 style
    i32 x
    i32 y
    win32_rect_t area
}

// The composition for the event map, and its selection in bytes.
string g_win32_preedit = ''
int g_win32_preedit_start = 0
int g_win32_preedit_end = 0

fn win32_imm(string name):win32_closure_t { return win32_closure_t{addr: win32_proc('imm32.dll', name)} }

fn win32_ime_context(anyptr hwnd):anyptr {
    var c = win32_imm('ImmGetContext')
    var get = (&c as anyptr) as win32_fn_ptr_ptr_t
    return get(hwnd)
}

fn win32_ime_release(anyptr hwnd, anyptr context):void {
    var c = win32_imm('ImmReleaseContext')
    var release = (&c as anyptr) as win32_fn_i32_ptr2_t
    release(hwnd, context)
}

// A part of the composition as UTF-16.
fn win32_ime_string(anyptr context, u32 part):vec<u16> {
    var c = win32_imm('ImmGetCompositionStringW')
    var get = (&c as anyptr) as win32_fn_ime_string_t
    var bytes = get(context, part, 0 as anyptr, 0)
    if bytes <= 0 { return vec<u16>.alloc(&ac.heap, 0, 0) }
    var out = vec<u16>.alloc(&ac.heap, 0, bytes as int / 2)
    get(context, part, &out[0] as anyptr, bytes as u32)
    return out
}

fn win32_utf8(ptr<vec<u16>> wide, int n):string {
    if n <= 0 { return '' }
    var needed = win32_wide_char_to_multi_byte(65001, 0, &(*wide)[0] as anyptr, n as i32, 0 as anyptr, 0, 0 as anyptr, 0 as anyptr)
    var bytes = vec<u8>.alloc(&ac.heap, 0, needed as int)
    defer bytes.deinit()
    win32_wide_char_to_multi_byte(65001, 0, &(*wide)[0] as anyptr, n as i32, &bytes[0] as anyptr, needed, 0 as anyptr, 0 as anyptr)
    return string.alloc(&ac.heap, &bytes[0] as anyptr, needed as int)
}

fn win32_set_preedit(anyptr hwnd, string text, int start, int end):void {
    g_win32_preedit.deinit()
    g_win32_preedit = text
    g_win32_preedit_start = start
    g_win32_preedit_end = end
    win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0, 0)
}

// The composition and its candidates at the text: the former at the upper left corner, as the input methods of Chinese and
// Japanese expect, the candidates clear of it.
fn win32_ime_place(anyptr hwnd, ptr<win32_state_t> state):void {
    if !state.has_ime_area { return }
    var context = win32_ime_context(hwnd)
    if context == (0 as anyptr) { return }
    var scale = (win32_dpi(hwnd) as f32) / 96.0
    var x = (state.ime_area.x * scale) as i32
    var y = (state.ime_area.y * scale) as i32
    var covered = win32_rect_t{left: x, top: y, right: ((state.ime_area.x + state.ime_area.w) * scale) as i32, bottom: ((state.ime_area.y + state.ime_area.h) * scale) as i32}
    // CFS_POINT, CFS_EXCLUDE
    var form = win32_form_t{style: 2, x: x, y: y}
    var cc = win32_imm('ImmSetCompositionWindow')
    var place = (&cc as anyptr) as win32_fn_i32_ptr2_t
    place(context, &form as anyptr)
    var list = win32_candidateform_t{style: 0x80, x: x, y: covered.bottom, area: covered}
    var lc = win32_imm('ImmSetCandidateWindow')
    var place_list = (&lc as anyptr) as win32_fn_i32_ptr2_t
    place_list(context, &list as anyptr)
    win32_ime_release(hwnd, context)
}

// Whether the message was the input method's, and is done.
fn win32_ime_message(anyptr hwnd, ptr<win32_state_t> state, u32 msg, i64 lparam):bool {
    // WM_IME_STARTCOMPOSITION, WM_IME_ENDCOMPOSITION
    if msg == 0x010D {
        win32_ime_place(hwnd, state)
        return true
    }
    if msg == 0x010E {
        if g_win32_preedit.len() > 0 { win32_set_preedit(hwnd, '', 0, 0) }
        return false
    }
    // WM_IME_COMPOSITION
    if msg != 0x010F { return false }
    var context = win32_ime_context(hwnd)
    if context == (0 as anyptr) { return false }
    // GCS_RESULTSTR: text that is done.
    if (lparam & 0x0800) != 0 {
        var done = win32_ime_string(context, 0x0800)
        if g_win32_preedit.len() > 0 { win32_set_preedit(hwnd, '', 0, 0) }
        for i in 0..done.len() { win32_push_to(hwnd, PLATFORM_NATIVE_EVENT_CHAR, done[i] as i32, 0, 0, 0) }
        done.deinit()
    }
    // GCS_COMPSTR, GCS_CURSORPOS
    if (lparam & 0x0008) != 0 {
        var now = win32_ime_string(context, 0x0008)
        var c = win32_imm('ImmGetCompositionStringW')
        var get = (&c as anyptr) as win32_fn_ime_string_t
        var at = get(context, 0x0080, 0 as anyptr, 0) as int
        if at < 0 || at > now.len() { at = now.len() }
        var before = win32_utf8(&now, at)
        var caret = before.len()
        before.deinit()
        win32_set_preedit(hwnd, win32_utf8(&now, now.len()), caret, caret)
        now.deinit()
    }
    win32_ime_release(hwnd, context)
    return true
}

// Window::set_ime_allowed and set_ime_cursor_area; what was being composed goes when it is not allowed any more.
pub fn platform_native_set_ime(platform_native_handle_t h, bool allowed, bool has_area, render.rect_t area):bool {
    var hwnd = win32_hwnd(h)
    if hwnd == (0 as anyptr) { return false }
    var state = win32_state(hwnd)
    if allowed != state.ime {
        state.ime = allowed
        var context = win32_ime_context(hwnd)
        if !allowed && context != (0 as anyptr) {
            // NI_COMPOSITIONSTR, CPS_CANCEL
            var nc = win32_imm('ImmNotifyIME')
            var notify = (&nc as anyptr) as win32_fn_ime_notify_t
            notify(context, 0x15, 4, 0)
            win32_ime_release(hwnd, context)
        }
        // IACE_DEFAULT
        u32 how = 0
        if allowed { how = 0x10 }
        var tc = win32_imm('ImmAssociateContextEx')
        var attach = (&tc as anyptr) as win32_fn_ime_attach_t
        attach(hwnd, 0 as anyptr, how)
    }
    var was = state.ime_area
    if allowed && has_area && (!state.has_ime_area || was.x != area.x || was.y != area.y || was.w != area.w || was.h != area.h) {
        state.has_ime_area = true
        state.ime_area = area
        win32_ime_place(hwnd, state)
    }
    return true
}

// The input method's composition (Ime::Preedit), with its caret.
pub fn platform_native_preedit():(string, bool, int, int) { return (g_win32_preedit, true, g_win32_preedit_start, g_win32_preedit_end) }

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
pub fn platform_native_warm_up():void { win32_dpi_aware() }
pub fn platform_native_handle_app_events():void {
}
pub fn platform_native_test_quit_requested():bool { return false }
pub fn platform_native_test_reopen():void {
}
pub fn platform_native_test_close_button(platform_native_handle_t h):bool { return false }
