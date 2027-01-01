#!target linux
mod core

import allocator as ac
import cpui.src.render

// Native-window backend for Linux: windows on Wayland (core/wayland_window.x, over the socket: core/wayland_wire.x), the
// same core.platform_native_* API as the Win32 and AppKit variants. Where $WAYLAND_DISPLAY names no compositor there is no
// backend: platform_native_available() is false and no window is made.
//
// What returns false below is not done here yet, or not possible: Wayland tells a window neither where it is nor lets it
// choose, and does not let it take the focus, unless it is one over all others (core/wayland_layer.x).

pub fn platform_native_available():bool {
    return wl_ready()
}
pub fn platform_native_backend_name():string {
    if wl_ready() { return 'wayland' }
    return 'none'
}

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
    return platform_native_window_create_styled(width, height, visible, true, true)
}

pub fn platform_native_window_create_styled(i32 width, i32 height, bool visible, bool decorations, bool resizable):platform_native_window_t {
    var i = -1
    if wl_ready() { i = wl_window_new(width, height, decorations) }
    if i < 0 { return platform_native_window_t{status: PLATFORM_NATIVE_UNAVAILABLE, handle: platform_native_handle_none()} }
    g_wl_windows[i].visible = visible
    var h = platform_native_handle_t{kind: PLATFORM_HANDLE_WAYLAND, id: (i + 1) as u64}
    if !resizable { platform_native_window_set_resizable(h, false) }
    return platform_native_window_t{status: PLATFORM_NATIVE_OK, handle: h}
}

pub fn platform_native_window_destroy(platform_native_handle_t h):bool {
    if wl_window_at(h) == null { return false }
    wl_window_close(h.id as int - 1)
    return true
}
pub fn platform_native_window_valid(platform_native_handle_t h):bool {
    return wl_window_at(h) != null
}
pub fn platform_native_window_show(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    // As the other systems, a window just shown asks to be drawn.
    if !w.visible { wl_push(h.id as int - 1, PLATFORM_NATIVE_EVENT_PAINT, 0, 0, 0) }
    w.visible = true
    if w.surface == 0 {
        wl_window_open(w)
        // The scale of the screen it shows on comes before: the first frame is drawn for it.
        wl_configured(w)
    }
    return true
}
pub fn platform_native_window_hide(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.visible = false
    if w.layered {
        wl_window_shut(h.id as int - 1)
        return true
    }
    // Without a buffer the surface is off the screen; it takes a new configure to be on it again.
    wl_begin(w.surface, 1, 0)
    wl_put(0)
    wl_put(0)
    wl_put(0)
    wl_end()
    wl_call(w.surface, 6)
    w.configured = false
    w.mapped = false
    w.has_serial = false
    // No frame is on its way any more, and what was drawn is not needed again: it is drawn anew when shown.
    w.frame = 0
    wl_buffers_drop(w)
    wl_call(w.surface, 6)
    wl_flush()
    return true
}
pub fn platform_native_window_set_title(platform_native_handle_t h, string title):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    if w.toplevel != 0 { wl_call_string(w.toplevel, 2, title) }
    if w.title.len() > 0 { w.title.deinit() }
    w.title = string.alloc(&ac.heap, title.ref(), title.len())
    wl_frame_changed(w)
    return true
}
// On a layer (core/wayland_layer.x): from the corner of the screen it is on, which the compositor chooses. Of the others it does.
pub fn platform_native_window_set_position(platform_native_handle_t h, i32 x, i32 y):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.x = x
    w.y = y
    if w.layer != 0 {
        wl_layer_place(w)
        if w.mapped {
            wl_call(w.surface, 6)
            wl_flush()
        }
    }
    return w.layered
}
pub fn platform_native_window_resize(platform_native_handle_t h, i32 width, i32 height):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.width = width
    w.height = height
    w.free_width = width
    w.free_height = height
    if w.own_frame != null { w.own_frame.stale = true }
    if !w.resizable { wl_limits(w) }
    return true
}
pub fn platform_native_window_invalidate(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_post(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):bool { return false }
pub fn platform_native_window_send(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):i64 { return 0 }

pub fn platform_native_window_rect(platform_native_handle_t h):platform_native_window_info_t {
    var w = wl_window_at(h)
    if w == null { return platform_native_window_info_t{} }
    return platform_native_window_info_t{width: w.width, height: w.height, visible: w.visible}
}

pub fn platform_native_turn_begin():anyptr { return null }
pub fn platform_native_turn_end(anyptr turn):void {}
pub fn platform_native_pump():int {
    if g_wl_fd >= 0 { for wl_read(0) && g_wl_events_len < WL_EVENTS {} }
    wl_repeat()
    return g_wl_events_len
}
pub fn platform_native_events_pending():int {
    return g_wl_events_len
}
pub fn platform_native_poll_event():platform_native_event_t {
    if g_wl_events_len == 0 { return platform_native_event_t{} }
    var ev = g_wl_events[g_wl_events_from]
    g_wl_events_from += 1
    g_wl_events_len -= 1
    if g_wl_events_len == 0 {
        g_wl_events_from = 0
        frame_vec_clear(&g_wl_events)
    }
    return ev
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

// Frames are drawn into the buffers the compositor reads.
pub const PLATFORM_NATIVE_LENDS = true

// The compositor is told what changed, a rectangle at a time, before the frame is shown.
pub const PLATFORM_NATIVE_DAMAGE = true

pub fn platform_native_present_damage(platform_native_handle_t h, i32 x, i32 y, i32 width, i32 height):void {
    var w = wl_window_at(h)
    if w != null && w.surface != 0 { wl_call4(w.surface, 9, x as u32, y as u32, width as u32, height as u32) }
}

pub fn platform_native_present_begin(platform_native_handle_t h, i32 width, i32 height):platform_native_canvas_t {
    var w = wl_window_at(h)
    if w == null { return platform_native_canvas_t{} }
    return wl_present_begin(w, width, height)
}

pub fn platform_native_present_end(platform_native_handle_t h, int index):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    return wl_present_end(w, index)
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

// platform_native_wait_events ends too when `fd` has something to read, which is left to the program; -1 for none. Linux only.
pub fn platform_native_watch_fd(i32 fd):void { g_wl_watched = fd }

pub fn platform_native_wait_events(i32 timeout_ms):int {
    return wl_wait(timeout_ms as int)
}

pub fn platform_native_clipboard_text():(bool, string) {
    return wl_clipboard_read()
}

pub fn platform_native_set_clipboard_text(string text):bool { return wl_clipboard_write(PLATFORM_CLIPBOARD_TEXT, text.ref(), text.len(), '') }

pub fn platform_native_clipboard_image():clipboard_image_result_t { return wl_clipboard_image() }

pub fn platform_native_set_clipboard_image(clipboard_image_t image):bool {
    if image.png_data.len() == 0 { return false }
    return wl_clipboard_write(PLATFORM_CLIPBOARD_PNG, &image.png_data[0] as anyptr, image.png_data.len(), '')
}

// Files by their URIs, a line each, and what is pasted of them into a text. Linux only.
pub fn platform_native_set_clipboard_files(string uris, string text):bool { return wl_clipboard_write(PLATFORM_CLIPBOARD_FILES, uris.ref(), uris.len(), text) }

// Whether the clipboard has one of PLATFORM_CLIPBOARD_*. Linux only.
pub fn platform_native_clipboard_has(int what):bool { return wl_clipboard_has(what) }

// Asks for what another program copied, and gives a pipe to read it from, for the caller to close; -1 when it is not there. The other
// program takes its time to write it. Linux only.
pub fn platform_native_clipboard_open(int what):i32 { return wl_clipboard_open(what) }

// Has CLIPBOARD events come when another program copies something, or no more. False when the compositor tells that only while a window
// of this program has the keyboard. Linux only.
pub fn platform_native_watch_clipboard(bool on):bool { return wl_clipboard_watch(on) }

// Has the windows of all programs told, and TOPLEVELS events come when they change; or no more. False when the compositor does not tell
// them. The list is there when this returns. Linux only.
pub fn platform_native_watch_toplevels(bool on):bool { return wl_toplevels_watch(on) }

// These windows, for the caller to copy what it keeps: they are good until events are read. Linux only.
pub fn platform_native_toplevels():vec<platform_native_toplevel_t> { return g_wl_programs }

// Gives one the keyboard, or asks it to close. False when it is gone. Linux only.
pub fn platform_native_toplevel_activate(u32 id):bool { return wl_toplevel_call(id, false) }
pub fn platform_native_toplevel_close(u32 id):bool { return wl_toplevel_call(id, true) }

// Presses and lets go a key with `mods`, PLATFORM_MOD_*, for the window that has the keyboard, whichever program's it is. `name`: the
// key's name in XKB, such as v; `code`: the number it has on most keyboards in the kernel's input-event-codes.h, by which some programs
// go. False when the compositor does not let programs do that. Linux only.
pub fn platform_native_press_key(string name, int code, int mods):bool { return wl_press_key(name, code, mods) }
pub fn platform_native_can_press_keys():bool { return wl_can_press() }

pub fn platform_native_window_set_resizable(platform_native_handle_t h, bool resizable):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.resizable = resizable
    wl_limits(w)
    return true
}
pub fn platform_native_window_set_decorations(platform_native_handle_t h, bool decorations):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.decorated = decorations
    wl_layer_follow(h.id as int - 1)
    if w.toplevel != 0 { wl_decorate(w) }
    return true
}
pub fn platform_native_window_flags(platform_native_handle_t h):int { return 0 }
pub fn platform_native_window_set_min_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.min_width = width
    w.min_height = height
    wl_limits(w)
    return true
}
pub fn platform_native_window_set_max_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.max_width = width
    w.max_height = height
    wl_limits(w)
    return true
}
pub fn platform_native_window_size_limits(platform_native_handle_t h):(i32, i32, i32, i32) {
    var w = wl_window_at(h)
    if w == null { return (0, 0, 0, 0) }
    return (w.min_width, w.min_height, w.max_width, w.max_height)
}
pub fn platform_native_window_set_maximized(platform_native_handle_t h, bool maximized):bool {
    var w = wl_window_at(h)
    if w == null || w.toplevel == 0 { return false }
    var opcode = 10
    if maximized { opcode = 9 }
    wl_call(w.toplevel, opcode)
    return true
}
pub fn platform_native_window_is_maximized(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    return w.maximized
}
pub fn platform_native_window_set_minimized(platform_native_handle_t h, bool minimized):bool {
    var w = wl_window_at(h)
    if w == null || w.toplevel == 0 { return false }
    if !minimized { return false }
    wl_call(w.toplevel, 13)
    return true
}
pub fn platform_native_window_is_minimized(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_fullscreen(platform_native_handle_t h, bool fullscreen):bool {
    var w = wl_window_at(h)
    if w == null || w.toplevel == 0 { return false }
    if fullscreen { wl_call1(w.toplevel, 11, 0) } else { wl_call(w.toplevel, 12) }
    return true
}
pub fn platform_native_window_is_fullscreen(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    return w.fullscreen
}
// Only for windows without decorations, and not on GNOME: core/wayland_layer.x.
pub fn platform_native_window_set_always_on_top(platform_native_handle_t h, bool top):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.top = top
    wl_layer_follow(h.id as int - 1)
    return w.layered == top
}
pub fn platform_native_window_is_always_on_top(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    return w != null && w.layered
}
pub fn platform_native_window_set_click_through(platform_native_handle_t h, bool through):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.click_through = through
    wl_input_changed(w)
    return true
}
pub fn platform_native_window_is_click_through(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    return w != null && w.click_through
}
// The part of the window that takes the pointer, as without the shadow drawn around it; all of it if not `has`. Linux only.
pub fn platform_native_window_set_input_area(platform_native_handle_t h, bool has, render.rect_t area):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.has_input_area = has
    w.input_area = [area.x as i32, area.y as i32, area.w as i32, area.h as i32]
    wl_input_changed(w)
    return true
}
// A part of a window, and how round its corners are.
pub type platform_native_blur_t = struct {
    render.rect_t area
    f32 radius
}
// In how many parts at most.
pub const PLATFORM_NATIVE_BLURS = 8
// Blurs what is behind these parts of the window, `areas`' first `n`, from the next frame on; nothing if there are none. False if the
// compositor does not do that, or only by rules of its user. Linux only.
pub fn platform_native_window_set_blur(platform_native_handle_t h, ptr<[platform_native_blur_t; PLATFORM_NATIVE_BLURS]> areas, int n):bool {
    var w = wl_window_at(h)
    if w == null || g_wl_effects == 0 || !g_wl_blurs { return false }
    var same = n == w.blurs
    for i in 0..n {
        var a = areas[i]
        [i32; 5] to = [a.area.x as i32, a.area.y as i32, a.area.w as i32, a.area.h as i32, a.radius as i32]
        for k in 0..5 {
            if to[k] != w.blur_areas[i][k] { same = false }
        }
        w.blur_areas[i] = to
    }
    if same { return true }
    w.blurs = n
    if w.surface != 0 { wl_blur(w) }
    return true
}
pub fn platform_native_window_set_title_visible(platform_native_handle_t h, bool visible):bool { return false }
pub fn platform_native_window_title_visible(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_titlebar_transparent(platform_native_handle_t h, bool transparent):bool { return false }
pub fn platform_native_window_titlebar_transparent(platform_native_handle_t h):bool { return false }

// The calls of View::frame and Runner::create beyond size and state (cursor, attention, badge,
// window drag, title bar double click, window menu, attributes, appearance, screens, file
// dialogs): no window here, so nothing to do, and no screens.
pub fn platform_native_window_set_cursor(platform_native_handle_t h, int icon):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.cursor = icon
    if g_wl_over == h.id as int - 1 { wl_cursor_show(icon, g_wl_windows[g_wl_over].scale) }
    return true
}
pub fn platform_native_window_cursor(platform_native_handle_t h):int {
    var w = wl_window_at(h)
    if w == null { return CURSOR_DEFAULT }
    return w.cursor
}
pub fn platform_native_test_reset_cursor_rects(platform_native_handle_t h):bool { return false }
pub fn platform_native_test_cursor_is(platform_native_handle_t h, int icon):bool { return false }
pub fn platform_native_request_attention(platform_native_handle_t h, bool has, int attention):bool { return false }
pub fn platform_native_attention_calls():int { return 0 }
pub fn platform_native_set_badge(bool has, string text, render.color_t fill, render.color_t ink):bool { return false }
pub fn platform_native_badge():(bool, string) { return (false, '') }
pub fn platform_native_window_drag(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    if w == null || w.toplevel == 0 { return false }
    if g_wl_seat == 0 { return false }
    wl_call2(w.toplevel, 5, g_wl_seat, g_wl_input_serial)
    return true
}
pub fn platform_native_title_bar_double_click_action():int { return PLATFORM_DOUBLE_CLICK_ZOOM }
pub fn platform_native_window_show_menu(platform_native_handle_t h, i32 x, i32 y):bool {
    var w = wl_window_at(h)
    if w == null || w.toplevel == 0 { return false }
    if g_wl_seat == 0 { return false }
    // In logical pixels.
    var left = (x as int) * 120 / (w.scale as int)
    var top = (y as int) * 120 / (w.scale as int)
    wl_call4(w.toplevel, 4, g_wl_seat, g_wl_input_serial, left as u32, top as u32)
    return true
}
pub fn platform_native_window_title(platform_native_handle_t h):string {
    var w = wl_window_at(h)
    if w == null { return '' }
    return w.title
}
pub fn platform_native_window_outer_rect(platform_native_handle_t h):platform_native_window_info_t {
    var rect = platform_native_window_rect(h)
    var w = wl_window_at(h)
    if w != null { rect.height += wl_header_height(w) }
    return rect
}
pub fn platform_native_window_center(platform_native_handle_t h):bool { return platform_native_window_set_position(h, PLATFORM_CENTERED, PLATFORM_CENTERED) }
pub fn platform_native_window_set_transparent(platform_native_handle_t h, bool transparent):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    if w.alpha != transparent { wl_buffers_drop(w) }
    w.alpha = transparent
    return true
}
pub fn platform_native_window_is_opaque(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    return w == null || !w.alpha
}
pub fn platform_native_window_set_has_shadow(platform_native_handle_t h, bool shadow):bool { return false }
pub fn platform_native_window_has_shadow(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_fullsize_content(platform_native_handle_t h, bool fullsize):bool { return false }
pub fn platform_native_window_fullsize_content(platform_native_handle_t h):bool { return false }
pub fn platform_native_window_set_theme(platform_native_handle_t h, int appearance):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    w.appearance = appearance
    wl_frame_changed(w)
    return true
}
pub fn platform_native_system_dark(platform_native_handle_t h):bool {
    desktop_settings_read()
    return g_desktop_dark
}
pub fn platform_native_text_scale(platform_native_handle_t h):f32 {
    desktop_settings_read()
    return g_desktop_text_scale
}
pub fn platform_native_window_scale(platform_native_handle_t h):f32 {
    var w = wl_window_at(h)
    if w == null { return 0.0 }
    return (w.scale as f32) / 120.0
}
pub fn platform_native_window_has_focus(platform_native_handle_t h):bool {
    return wl_window_at(h) != null && g_wl_focus == h.id as int - 1
}
// Only a window on a layer has a say in whether it takes the keyboard. One that shows already gives it back, or gets it again.
pub fn platform_native_window_show_focused(platform_native_handle_t h, bool focused):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    if w.unfocused == focused {
        w.unfocused = !focused
        if w.layer != 0 { wl_layer_refocus(w) }
    }
    if focused && w.mapped { wl_layer_grab(w) }
    return platform_native_window_show(h)
}
pub fn platform_native_window_set_skip_taskbar(platform_native_handle_t h, bool skip):bool { return false }
pub fn platform_native_set_app_id(string id):bool {
    g_wl_app_id = id
    return true
}
pub fn platform_native_window_set_icon(platform_native_handle_t h, bitmap_t icon):bool { return false }

pub fn platform_native_monitors(platform_native_handle_t h):vec<platform_native_monitor_t> {
    return wl_monitors()
}

pub fn platform_native_window_current_monitor(platform_native_handle_t h):(bool, render.rect_t) {
    return wl_monitor_of(wl_window_at(h))
}

// FRAME events of the window while `animating`, each when the compositor has shown the frame before (wl_surface.frame).
pub fn platform_native_window_set_animating(platform_native_handle_t h, bool animating):void {
    var w = wl_window_at(h)
    if w != null { w.animating = animating }
}

// Whether one is to come: none does after a frame that changed nothing, and the program goes by the refresh rate instead.
pub fn platform_native_window_has_frame_clock(platform_native_handle_t h):bool {
    var w = wl_window_at(h)
    return w != null && w.frame != 0
}

// The events alone tell of the refreshes.
pub fn platform_native_on_refresh(platform_native_refresh_fn_t code, anyptr state):void {}

// Not known. What is on the screen does not change where this is asked.
pub fn platform_native_window_refresh_rate(platform_native_handle_t h):f64 { return 0.0 }

pub fn platform_native_show_file_dialog(platform_native_handle_t h, u64 request, file_dialog_t dialog):bool {
    if wl_window_at(h) == null { return false }
    return portal_dialog_show(h.id as int - 1, request, dialog)
}
pub fn platform_native_file_dialog_paths(u64 request):vec<string> { return portal_dialog_paths(request) }
pub fn platform_native_test_file_dialog_answer(bool ok, vec<string> paths):void {
}
pub fn platform_native_test_file_dialog_panel(file_dialog_t dialog):platform_native_panel_info_t {
    return platform_native_panel_info_t{}
}

pub fn platform_native_watch_screens():bool { return wl_outputs_ask() }
pub fn platform_native_test_post_screens_changed():bool { return false }

// DropTarget (Windows and macOS): no window here, so no drops.
pub fn platform_native_attach_drops(platform_native_handle_t h):bool { return false }
pub fn platform_native_take_drops(platform_native_handle_t h):(bool, platform_drops_t) { return (false, platform_drops_new()) }
pub fn platform_native_detach_drops(platform_native_handle_t h):void {}

// Window::set_ime_allowed and set_ime_cursor_area.
pub fn platform_native_set_ime(platform_native_handle_t h, bool allowed, bool has_area, render.rect_t area):bool {
    var w = wl_window_at(h)
    if w == null { return false }
    wl_text_allow(w, allowed, has_area, area)
    return true
}
// The input method's composition (Ime::Preedit).
pub fn platform_native_preedit():(string, bool, int, int) { return (g_wl_preedit, g_wl_preedit_begin >= 0, g_wl_preedit_begin, g_wl_preedit_end) }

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
// The compositor answers while the fonts load.
pub fn platform_native_warm_up():void {
    wl_start()
    if g_wl_state == WL_NONE { wl_fail('no window can be opened: there is no Wayland compositor at $WAYLAND_DISPLAY in $XDG_RUNTIME_DIR') }
}
pub fn platform_native_handle_app_events():void {
}
pub fn platform_native_test_quit_requested():bool { return false }
pub fn platform_native_test_reopen():void {
}
pub fn platform_native_test_close_button(platform_native_handle_t h):bool { return false }
