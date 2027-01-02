import cpui.src.core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.001
}

fn drain_events():int {
    var n = 0
    for n < 128 {
        var e = core.platform_native_poll_event()
        if e.kind == core.PLATFORM_NATIVE_EVENT_NONE { return n }
        n += 1
    }
    return n
}

fn find_event(int kind):bool {
    var i = 0
    for i < 128 {
        var e = core.platform_native_poll_event()
        if e.kind == core.PLATFORM_NATIVE_EVENT_NONE { return false }
        if e.kind == kind { return true }
    }
    return false
}

fn find_resize(i32 width, i32 height):bool {
    var i = 0
    for i < 128 {
        var e = core.platform_native_poll_event()
        if e.kind == core.PLATFORM_NATIVE_EVENT_NONE { return false }
        if e.kind == core.PLATFORM_NATIVE_EVENT_RESIZE && e.a == width && e.b == height { return true }
    }
    return false
}

fn find_event_ab(int kind, i32 a, i32 b):bool {
    var i = 0
    for i < 128 {
        var e = core.platform_native_poll_event()
        if e.kind == core.PLATFORM_NATIVE_EVENT_NONE { return false }
        if e.kind == kind && e.a == a && e.b == b { return true }
    }
    return false
}

pub type platform_test_minmax_t = struct {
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

pub type platform_test_rect_t = struct {
    i32 left
    i32 top
    i32 right
    i32 bottom
}

fn test_window_options(core.platform_native_handle_t h) {
    check(core.platform_native_window_flags(h) == 3, 'window options initial resizable+decorated')
    check(core.platform_native_window_set_resizable(h, false), 'set resizable false')
    check((core.platform_native_window_flags(h) & 1) == 0, 'resizable flag cleared')
    check(core.platform_native_window_set_resizable(h, true), 'set resizable true')
    check((core.platform_native_window_flags(h) & 1) == 1, 'resizable flag set')
    check(core.platform_native_window_set_decorations(h, false), 'set decorations false')
    check((core.platform_native_window_flags(h) & 2) == 0, 'decorated flag cleared')
    check(core.platform_native_window_set_decorations(h, true), 'set decorations true')
    check((core.platform_native_window_flags(h) & 2) == 2, 'decorated flag set')
    check(core.platform_native_window_set_min_size(h, 300, 200), 'set min size')
    check(core.platform_native_window_set_max_size(h, 600, 400), 'set max size')
    var lim = core.platform_native_window_size_limits(h)
    check(lim[0] == 300 && lim[1] == 200 && lim[2] == 600 && lim[3] == 400, 'size limits stored')
    drain_events()
}

fn test_window_dynamic_options(core.platform_native_handle_t h) {
    check(core.platform_native_window_set_always_on_top(h, true), 'set always on top')
    check(core.platform_native_window_is_always_on_top(h), 'always on top state')
    check(core.platform_native_window_set_always_on_top(h, false), 'clear always on top')
    check(!core.platform_native_window_is_always_on_top(h), 'always on top cleared')
    check(core.platform_native_window_set_click_through(h, true), 'set click through')
    check(core.platform_native_window_is_click_through(h), 'click through state')
    check(core.platform_native_window_set_click_through(h, false), 'clear click through')
    check(!core.platform_native_window_is_click_through(h), 'click through cleared')
    check(core.platform_native_window_set_maximized(h, true), 'maximize window')
    check(core.platform_native_window_is_maximized(h), 'maximized state')
    var mrec = core.platform_native_window_rect(h)
    check(!mrec.visible, 'maximize keeps window hidden')
    check(core.platform_native_window_set_maximized(h, false), 'restore maximized window')
    check(!core.platform_native_window_is_maximized(h), 'restored from maximize')
    check(core.platform_native_window_set_minimized(h, true), 'minimize window')
    if core.platform_native_backend_name() == 'win32-user32' {
        check(core.platform_native_window_is_minimized(h), 'minimized state')
    }
    var nrec = core.platform_native_window_rect(h)
    check(!nrec.visible, 'minimize keeps window hidden')
    check(core.platform_native_window_set_minimized(h, false), 'restore minimized window')
    check(!core.platform_native_window_is_minimized(h), 'restored from minimize')
    drain_events()
}

fn test_event_mapping() {
    var input = core.input_frame_new()
    var view = core.platform_wheel_view_new(800.0, 600.0, 14.0)
    var e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, a: 12, b: 34}
    var changed = core.platform_native_apply_event(&input, e, &view)
    check(changed && input.has_pointer && input.pointer_x == 12.0 && input.pointer_y == 34.0, 'map mouse move to pointer')

    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN, a: 20, b: 30}
    changed = core.platform_native_apply_event(&input, e, &view)
    check(changed && input.pressed && input.down && input.pointer_x == 20.0, 'map left down')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_UP, a: 20, b: 30}
    changed = core.platform_native_apply_event(&input, e, &view)
    check(changed && input.released && !input.down, 'map left up')

    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN, a: 5, b: 6}
    core.platform_native_apply_event(&input, e, &view)
    check(input.secondary, 'map right down to secondary')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN, a: 5, b: 6}
    core.platform_native_apply_event(&input, e, &view)
    check(input.middle_pressed && input.middle_down, 'map middle down')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP, a: 5, b: 6}
    core.platform_native_apply_event(&input, e, &view)
    check(input.middle_released && !input.middle_down, 'map middle up')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_BACK, a: 5, b: 6}
    core.platform_native_apply_event(&input, e, &view)
    check(input.back, 'map back button')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_FORWARD, a: 5, b: 6}
    core.platform_native_apply_event(&input, e, &view)
    check(input.forward, 'map forward button')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_LEAVE}
    core.platform_native_apply_event(&input, e, &view)
    check(!input.has_pointer, 'map mouse leave')

    // A notch scrolls by platform::wheel_step of the text unit and a page (view.rs MouseWheel).
    var step = core.platform_native_wheel_step(view.char, view.line, 800.0 * 0.875, 600.0 * 0.875)
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_WHEEL, a: 120, wparam: 8 as u64}
    core.platform_native_apply_event(&input, e, &view)
    check(input.scroll == -step[1] && input.scroll_notches && input.wheel_control, 'map wheel notch with control')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_WHEEL_X, a: -120}
    core.platform_native_apply_event(&input, e, &view)
    check(input.scroll_x == -step[0], 'map horizontal wheel')
    // A trackpad's pixels scroll as they are, and are no notches.
    input.end_frame()
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_WHEEL, a: 24, wparam: 16 as u64}
    core.platform_native_apply_event(&input, e, &view)
    check(near(input.scroll, -12.0) && !input.scroll_notches, 'map trackpad pixels without notches')
    input.end_frame()

    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 8}
    core.platform_native_apply_event(&input, e, &view)
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 13}
    core.platform_native_apply_event(&input, e, &view)
    check(input.keys.len() == 2 && input.keys[0] == core.KEY_BACKSPACE && input.keys[1] == core.KEY_ENTER, 'map editing keys')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 16}
    core.platform_native_apply_event(&input, e, &view)
    check(input.shift, 'map shift down')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_UP, a: 16}
    core.platform_native_apply_event(&input, e, &view)
    check(!input.shift, 'map shift up')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 17}
    core.platform_native_apply_event(&input, e, &view)
    check(input.command, 'map control to command')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_UP, a: 17}
    core.platform_native_apply_event(&input, e, &view)
    check(!input.command, 'map control up')

    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_CHAR, a: 65}
    core.platform_native_apply_event(&input, e, &view)
    check(input.text.len() == 1 && input.text[0] == 65, 'map ASCII char')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_CHAR, a: 0xE9}
    core.platform_native_apply_event(&input, e, &view)
    check(input.text.len() == 3 && input.text[1] == 195 && input.text[2] == 169, 'map 2-byte UTF-8 char')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_CHAR, a: 0x20AC}
    core.platform_native_apply_event(&input, e, &view)
    check(input.text.len() == 6, 'map 3-byte UTF-8 char')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_CHAR, a: 0xD83D}
    core.platform_native_apply_event(&input, e, &view)
    check(input.text.len() == 6, 'hold high surrogate')
    e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_CHAR, a: 0xDE00}
    core.platform_native_apply_event(&input, e, &view)
    check(input.text.len() == 10, 'decode surrogate pair to 4-byte UTF-8')
    input.end_frame()
    check(!input.pressed && input.keys.len() == 0, 'end_frame clears frame events')
}

fn main() {
    if !core.platform_native_available() {
        // Targets without a real native binding use the pure fallback variant.
        check(core.platform_native_backend_name() == 'none', 'fallback backend name')
        var w = core.platform_native_window_create(320, 200, false)
        check(w.status == core.PLATFORM_NATIVE_UNAVAILABLE && !core.platform_native_handle_valid(w.handle), 'fallback window create unavailable')
        check(!core.platform_native_window_destroy(w.handle), 'fallback destroy unavailable')
        check(!core.platform_native_window_valid(w.handle), 'fallback window never valid')
        check(core.platform_native_window_show(w.handle) == false, 'fallback show unavailable')
        check(core.platform_native_window_set_title(w.handle, 'x') == false, 'fallback title unavailable')
        check(core.platform_native_window_resize(w.handle, 10, 10) == false, 'fallback resize unavailable')
        check(core.platform_native_window_set_position(w.handle, 1, 2) == false, 'fallback position unavailable')
        check(core.platform_native_window_invalidate(w.handle) == false, 'fallback invalidate unavailable')
        check(core.platform_native_window_post(w.handle, 5 as u32, 0 as u64, 0 as i64) == false, 'fallback post unavailable')
        var info = core.platform_native_window_rect(w.handle)
        check(info.width == 0 && info.height == 0 && !info.visible, 'fallback rect empty')
        check(core.platform_native_pump() == 0 && core.platform_native_events_pending() == 0, 'fallback pump no events')
        var f = core.platform_native_poll_event()
        check(f.kind == core.PLATFORM_NATIVE_EVENT_NONE, 'fallback poll none')
        var s = core.platform_native_surface_acquire(w.handle)
        check(!s.ok && s.width == 0 && s.height == 0, 'fallback surface unavailable')
        check(!core.platform_native_surface_release(w.handle, s), 'fallback surface release unavailable')
        check(!core.platform_native_surface_present_bgra(w.handle, 0 as anyptr, 4, 4), 'fallback present unavailable')
        check(core.platform_native_surface_read_pixel(w.handle, 0, 0) == 0 as u32, 'fallback read pixel zero')
        check(core.platform_native_wait_events(0) == 0, 'fallback wait events none')
        var fclip = core.platform_native_clipboard_text()
        check(!fclip[0] && fclip[1] == '', 'fallback clipboard none')
        check(!core.platform_native_set_clipboard_text('x'), 'fallback clipboard set unavailable')
        var fimg = core.platform_native_clipboard_image()
        check(!fimg.ok && !core.platform_native_set_clipboard_image(fimg.image), 'fallback clipboard image unavailable')
    } else if core.platform_native_backend_name() == 'appkit-dynamic' {
        // macOS target variant: real hidden NSWindow via AppKit/objc dynamic FFI.
        check(core.platform_native_backend_name() == 'appkit-dynamic', 'appkit backend name')
        // As app_run does: the window is made while the thread of the warm up still runs.
        core.platform_native_warm_up()
        var w = core.platform_native_window_create(320, 200, false)
        check(w.status == core.PLATFORM_NATIVE_OK, 'appkit window create ok')
        check(w.handle.kind == core.PLATFORM_HANDLE_APPKIT_WINDOW && w.handle.id != 0, 'appkit window handle')
        check(core.platform_native_window_valid(w.handle), 'appkit window valid')
        var info = core.platform_native_window_rect(w.handle)
        check(info.width == 320 && info.height == 200, 'appkit content size matches request')
        check(!info.visible, 'appkit hidden window not visible')
        var bare = core.platform_native_window_create_styled(320, 200, false, false, false)
        check(core.platform_native_window_flags(bare.handle) == 0, 'appkit window made without a title bar and resizing')
        info = core.platform_native_window_rect(bare.handle)
        check(info.width == 320 && info.height == 200, 'its content size matches request')
        check(core.platform_native_window_destroy(bare.handle), 'it is destroyed')
        test_window_options(w.handle)
        test_window_dynamic_options(w.handle)
        check(core.platform_native_window_is_fullscreen(w.handle) == false, 'appkit not fullscreen initially')
        check(core.platform_native_window_set_fullscreen(w.handle, false), 'appkit fullscreen false noop')
        check(core.platform_native_window_set_title_visible(w.handle, false), 'appkit hide title')
        check(!core.platform_native_window_title_visible(w.handle), 'appkit title hidden')
        check(core.platform_native_window_set_title_visible(w.handle, true), 'appkit show title')
        check(core.platform_native_window_title_visible(w.handle), 'appkit title visible')
        check(core.platform_native_window_set_titlebar_transparent(w.handle, true), 'appkit titlebar transparent')
        check(core.platform_native_window_titlebar_transparent(w.handle), 'appkit titlebar transparent state')
        check(core.platform_native_window_set_titlebar_transparent(w.handle, false), 'appkit titlebar opaque')
        check(!core.platform_native_window_titlebar_transparent(w.handle), 'appkit titlebar opaque state')
        check(core.platform_native_window_set_title(w.handle, 'CPUI native probe'), 'appkit set title')
        check(core.platform_native_window_set_position(w.handle, 140, 160), 'appkit set position')
        var moved = core.platform_native_window_rect(w.handle)
        check(moved.x == 140 && moved.y == 160, 'appkit position updated')
        check(core.platform_native_window_resize(w.handle, 400, 240), 'appkit resize')
        var sized = core.platform_native_window_rect(w.handle)
        check(sized.width == 400 && sized.height == 240, 'appkit resized content')
        check(core.platform_native_test_post_mouse_move(12, 34), 'appkit post mouse move')
        var pumped_ns = core.platform_native_pump()
        check(pumped_ns >= 1, 'appkit pump dequeued mouse event')
        check(find_event_ab(core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, 12, 34), 'appkit mouse move normalized')
        drain_events()
        check(core.platform_native_test_post_key(0, 0, 'a'), 'appkit post key a')
        var pumped_key = core.platform_native_pump()
        check(pumped_key >= 1, 'appkit pump dequeued key event')
        check(find_event_ab(core.PLATFORM_NATIVE_EVENT_CHAR, 97, 0), 'appkit key char normalized')
        drain_events()
        check(core.platform_native_test_post_keycode(51, 1), 'appkit post backspace keycode')
        core.platform_native_pump()
        // view.rs key: a named key is pushed as a shortcut (Key::Named), which stands for its editing key.
        check(find_event_ab(core.PLATFORM_NATIVE_EVENT_SHORTCUT, core.KEY_BACKSPACE as i32, 1), 'appkit backspace normalized key')
        drain_events()
        check(core.platform_native_wait_events(0) == 0, 'appkit wait_events timeout without events')
        check(core.platform_native_test_post_mouse_move(3, 4), 'appkit post move for wait_events')
        var waited = core.platform_native_wait_events(100)
        check(waited == 1, 'appkit wait_events dequeued event')
        check(find_event_ab(core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, 3, 4), 'appkit wait_events mapped move')
        drain_events()
        var frame = core.input_frame_new()
        var frame_view = core.platform_wheel_view_new(320.0, 200.0, 14.0)
        check(core.platform_native_test_post_mouse_move(7, 9), 'appkit post mouse for input')
        var mapped_count = core.platform_native_pump_into_input(&frame, &frame_view)
        check(mapped_count >= 1 && frame.has_pointer && frame.pointer_x == 7.0 && frame.pointer_y == 9.0, 'appkit pump into input pointer')
        drain_events()
        [u32; 16] pixels = []
        var pi = 0
        for pi < 16 {
            pixels[pi] = 0xFFFF0000 as u32
            pi += 1
        }
        check(core.platform_native_surface_present_bgra(w.handle, &pixels[0] as anyptr, 4, 4), 'appkit present via bitmap rep and layer')
        // Frames drawn into the window's surfaces: each says whether it still holds the one drawn there last.
        var wrong = 0
        var step = 1
        [int; 3] drawn = [0, 0, 0]
        for step < 9 {
            var to = core.platform_native_present_begin(w.handle, 4, 4)
            if !to.ok || to.stride < 4 || to.kept != (drawn[to.index] > 0) {
                wrong += 100
                break
            }
            if to.kept && *(to.base as ptr<u32>) != (0xFF000000 as u32 | drawn[to.index] as u32) { wrong += 10 }
            pi = 0
            for pi < 4 {
                *((to.base as int + pi * to.stride * 4) as anyptr as ptr<u32>) = 0xFF000000 as u32 | step as u32
                pi += 1
            }
            drawn[to.index] = step
            if !core.platform_native_present_end(w.handle, to.index) { wrong += 100 }
            if core.platform_native_surface_read_pixel(w.handle, 0, 3) != (0xFF000000 as u32 | step as u32) { wrong += 1 }
            step += 1
        }
        check(core.platform_native_surface_present_bgra(w.handle, &pixels[0] as anyptr, 4, 4), 'appkit present of pixels after frames drawn there')
        check(wrong == 0, 'appkit frames drawn into the surfaces')
        check(core.platform_native_set_clipboard_text('CPUI mac clip\nline'), 'appkit set clipboard text')
        var mclip = core.platform_native_clipboard_text()
        check(mclip[0] && mclip[1] == 'CPUI mac clip\nline', 'appkit clipboard roundtrip')
        [u8; 8] img_rgba = [37, 99, 235, 255, 255, 255, 255, 255]
        var mimg = core.clipboard_image_from_rgba(2 as u32, 1 as u32, &img_rgba[0] as anyptr, 8)
        check(mimg.ok && core.platform_native_set_clipboard_image(mimg.image), 'appkit set clipboard image')
        var mread = core.platform_native_clipboard_image()
        check(mread.ok && mread.image.width == 2 && mread.image.height == 1, 'appkit clipboard image dimensions')
        check(mread.image.png_data.len() > 8 && mread.image.png_data[0] == 137 && mread.image.png_data[1] == 80, 'appkit clipboard image PNG')
        var mdecode = core.bitmap_from_png(&mread.image.png_data[0] as anyptr, mread.image.png_data.len())
        check(mdecode.ok && mdecode.bitmap.rgba[0] == 37 && mdecode.bitmap.rgba[1] == 99 && mdecode.bitmap.rgba[2] == 235, 'appkit clipboard image pixels')
        check(core.platform_native_window_hide(w.handle), 'appkit hide hidden window')
        check(core.platform_native_window_invalidate(w.handle), 'appkit invalidate')
        check(core.platform_native_pump() == 0 && core.platform_native_events_pending() == 0, 'appkit event queue drained')
        var noev = core.platform_native_poll_event()
        check(noev.kind == core.PLATFORM_NATIVE_EVENT_NONE, 'appkit poll none')
        var surf = core.platform_native_surface_acquire(w.handle)
        check(!surf.ok, 'appkit surface hook unavailable')
        check(core.platform_native_surface_read_pixel(w.handle, 0, 0) == pixels[0], 'appkit read pixel of the shown frame')
        check(core.platform_native_window_destroy(w.handle), 'appkit destroy')
        check(!core.platform_native_window_valid(w.handle), 'appkit window gone after destroy')
    } else {
        // Windows target variant: real user32 window, message dispatch and GDI surface. What is posted is in pixels.
        check(core.platform_native_backend_name() == 'win32-user32', 'win32 backend name')
        var w = core.platform_native_window_create(320, 200, false)
        check(w.status == core.PLATFORM_NATIVE_OK, 'win32 window create ok')
        check(w.handle.kind == core.PLATFORM_HANDLE_WIN32_HWND && w.handle.id != 0, 'win32 hwnd handle')
        check(core.platform_native_window_valid(w.handle), 'win32 window valid')
        var info = core.platform_native_window_rect(w.handle)
        check(info.width == 320 && info.height == 200, 'win32 client size matches request')
        var scale = core.platform_native_window_scale(w.handle) as i64
        check(scale >= 1, 'win32 window has a scale')
        var bare = core.platform_native_window_create_styled(320, 200, false, false, false)
        check(core.platform_native_window_flags(bare.handle) == 0, 'win32 window made without a title bar and resizing')
        info = core.platform_native_window_rect(bare.handle)
        check(info.width == 320 && info.height == 200, 'its content size matches request')
        info = core.platform_native_window_outer_rect(bare.handle)
        check(info.width == 320 && info.height == 200, 'it is all content')
        check(core.platform_native_window_destroy(bare.handle), 'it is destroyed')
        core.platform_native_pump()
        drain_events()
        info = core.platform_native_window_rect(w.handle)
        check(!info.visible, 'win32 hidden window not visible')
        test_window_options(w.handle)
        test_window_dynamic_options(w.handle)
        check(core.platform_native_window_is_fullscreen(w.handle) == false, 'win32 not fullscreen initially')
        check(core.platform_native_window_set_fullscreen(w.handle, true), 'win32 enter fullscreen')
        check(core.platform_native_window_is_fullscreen(w.handle), 'win32 fullscreen state')
        var fsrect = core.platform_native_window_rect(w.handle)
        check(!fsrect.visible && fsrect.width > 280 && fsrect.height > 200, 'win32 fullscreen keeps hidden and fills monitor')
        check(core.platform_native_window_set_fullscreen(w.handle, false), 'win32 exit fullscreen')
        check(!core.platform_native_window_is_fullscreen(w.handle), 'win32 fullscreen cleared')
        var backrect = core.platform_native_window_rect(w.handle)
        check(backrect.width == 320 && backrect.height == 200, 'win32 fullscreen restores size')
        drain_events()
        drain_events()
        check(core.platform_native_events_pending() == 0, 'win32 create events drained')
        core.platform_native_pump()
        drain_events()
        // The system may post what is no event.
        core.platform_native_wait_events(0)
        check(core.platform_native_events_pending() == 0, 'win32 wait_events timeout without events')
        check(core.platform_native_window_post(w.handle, 0x0200 as u32, 0 as u64, (8 * scale << 16) | 6 * scale), 'win32 post message for wait_events')
        var waited = core.platform_native_wait_events(100)
        check(waited > 0, 'win32 wait_events woke on posted message')
        check(find_event_ab(core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, 6, 8), 'win32 wait_events pumped move')
        drain_events()
        var mm = platform_test_minmax_t{}
        mm.max_track_x = 100000
        mm.max_track_y = 100000
        var mm_lp = (&mm as anyptr) as int as i64
        core.platform_native_window_send(w.handle, 0x0024 as u32, 0 as u64, mm_lp)
        check(mm.min_track_x >= 300 && mm.min_track_y >= 200, 'win32 WM_GETMINMAXINFO min track from min size')
        check(mm.max_track_x >= 600 && mm.max_track_x >= mm.min_track_x, 'win32 WM_GETMINMAXINFO max track from max size')

        check(core.platform_native_window_set_title(w.handle, 'CPUI native probe'), 'win32 set title')
        check(core.platform_native_window_set_position(w.handle, 140, 160), 'win32 set position')
        var moved = core.platform_native_window_rect(w.handle)
        check(moved.x == 140 && moved.y == 160, 'win32 position updated')

        check(core.platform_native_window_resize(w.handle, 400, 240), 'win32 resize')
        var got_resize = find_resize(400, 240)
        check(got_resize, 'win32 resize event queued synchronously')
        drain_events()

        // PostMessageW + PeekMessageW/TranslateMessage/DispatchMessageW path.
        check(core.platform_native_window_post(w.handle, 5 as u32, 0 as u64, (240 * scale << 16) | 400 * scale), 'win32 post WM_SIZE')
        var pumped = core.platform_native_pump()
        check(pumped > 0, 'win32 pump dispatched posted message')
        var got_posted = find_resize(400, 240)
        check(got_posted, 'pumped resize event decoded')
        drain_events()

        // More Win32 message kinds map into the normalized event stream.
        check(core.platform_native_window_post(w.handle, 0x0200 as u32, 0 as u64, (34 * scale << 16) | 12 * scale), 'win32 post mouse move')
        check(core.platform_native_window_post(w.handle, 0x020B as u32, (1 as u64) << 16, (34 as i64 << 16) | 12), 'win32 post xbutton down')
        check(core.platform_native_window_post(w.handle, 0x020A as u32, (120 as u64) << 16, 0 as i64), 'win32 post wheel')
        check(core.platform_native_window_post(w.handle, 0x0100 as u32, 65 as u64, 0 as i64), 'win32 post key down')
        check(core.platform_native_window_post(w.handle, 0x0102 as u32, 65 as u64, 0 as i64), 'win32 post char')
        var pumped2 = core.platform_native_pump()
        check(pumped2 >= 5, 'win32 pump dispatched extra events')
        var moved_event = find_event_ab(core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, 12, 34)
        check(moved_event, 'win32 mouse move normalized coords')
        var back_event = find_event(core.PLATFORM_NATIVE_EVENT_MOUSE_BACK)
        check(back_event, 'win32 xbutton mapped to back')
        var got_wheel = false
        var got_key = false
        var got_char = false
        var i = 0
        for i < 16 {
            var e = core.platform_native_poll_event()
            if e.kind == core.PLATFORM_NATIVE_EVENT_NONE { break }
            if e.kind == core.PLATFORM_NATIVE_EVENT_WHEEL && e.a == 120 { got_wheel = true }
            if e.kind == core.PLATFORM_NATIVE_EVENT_SHORTCUT && e.a == 97 && e.b == 0 && e.window == w.handle.id { got_key = true }
            if e.kind == core.PLATFORM_NATIVE_EVENT_CHAR && e.a == 65 { got_char = true }
        }
        check(got_wheel && got_key && got_char, 'win32 wheel/key/char decoded')
        drain_events()

        // End-to-end pump: posted Win32 messages -> input frame.
        var frame = core.input_frame_new()
        check(core.platform_native_window_post(w.handle, 0x0200 as u32, 0 as u64, (34 * scale << 16) | 12 * scale), 'win32 post move for input')
        check(core.platform_native_window_post(w.handle, 0x0201 as u32, 1 as u64, (34 * scale << 16) | 12 * scale), 'win32 post left down for input')
        check(core.platform_native_window_post(w.handle, 0x0102 as u32, 66 as u64, 0 as i64), 'win32 post char B for input')
        var frame_view = core.platform_wheel_view_new(320.0, 200.0, 14.0)
        var mapped = core.platform_native_pump_into_input(&frame, &frame_view)
        check(mapped >= 3, 'win32 pump_into_input changed count')
        // The mouse itself is elsewhere, which the system tells after the first move.
        check(frame.pointer_x == 12.0 && frame.pointer_y == 34.0, 'win32 input pointer mapped')
        check(frame.pressed && frame.down, 'win32 input left press mapped')
        check(frame.text.len() == 1 && frame.text[0] == 66, 'win32 input char mapped')
        drain_events()

        check(core.platform_native_window_hide(w.handle), 'win32 hide hidden window')
        var s = core.platform_native_surface_acquire(w.handle)
        check(s.ok && s.dc != (0 as anyptr), 'win32 surface dc acquired')
        check(s.width as i64 == 400 * scale && s.height as i64 == 240 * scale, 'win32 surface client size')
        check(core.platform_native_surface_release(w.handle, s), 'win32 surface released')

        // Software BGRA buffer -> StretchDIBits on the hidden window HDC.
        [u32; 16] pixels = []
        var pi = 0
        for pi < 16 {
            pixels[pi] = 0xFFFF0000 as u32
            pi += 1
        }
        check(core.platform_native_surface_present_bgra(w.handle, &pixels[0] as anyptr, 4, 4), 'win32 present bgra scanlines')
        var hiddenpx = core.platform_native_surface_read_pixel(w.handle, 0, 0)
        check(hiddenpx == 0xFFFFFFFF as u32, 'win32 hidden window getpixel is CLR_INVALID')
        var memcolor = core.platform_native_surface_present_memory_bgra(w.handle, &pixels[0] as anyptr, 4, 4)
        check(memcolor == 0x000000FF as u32, 'win32 memory DIB present readback red')

        var suggested = platform_test_rect_t{left: 30, top: 40, right: 670, bottom: 520}
        var sug_lp = (&suggested as anyptr) as int as i64
        core.platform_native_window_send(w.handle, 0x02E0 as u32, (192 as u64) | ((192 as u64) << 16), sug_lp)
        check(find_event_ab(core.PLATFORM_NATIVE_EVENT_DPI_CHANGED, 192, 0), 'win32 DPI_CHANGED event new dpi')
        var after_dpi = core.platform_native_window_rect(w.handle)
        check(after_dpi.x == 30 && after_dpi.y == 40, 'win32 DPI change applies suggested placement')
        drain_events()

        check(core.platform_native_window_post(w.handle, 0x0010 as u32, 0 as u64, 0 as i64), 'win32 post WM_CLOSE')
        core.platform_native_pump()
        check(find_event(core.PLATFORM_NATIVE_EVENT_CLOSE), 'win32 WM_CLOSE delivered as close request')
        check(core.platform_native_window_valid(w.handle), 'win32 WM_CLOSE leaves window alive for App decision')
        drain_events()

        check(core.platform_native_set_clipboard_text('CPUI clip\r\nsecond'), 'win32 set clipboard text')
        var wclip = core.platform_native_clipboard_text()
        check(wclip[0] && wclip[1] == 'CPUI clip\nsecond', 'win32 clipboard text normalizes CRLF')
        [u8; 8] img_rgba2 = [37, 99, 235, 255, 255, 255, 255, 255]
        var wimg = core.clipboard_image_from_rgba(2 as u32, 1 as u32, &img_rgba2[0] as anyptr, 8)
        check(wimg.ok && core.platform_native_set_clipboard_image(wimg.image), 'win32 set clipboard image')
        var wread = core.platform_native_clipboard_image()
        check(wread.ok && wread.image.width == 2 && wread.image.height == 1, 'win32 clipboard image dimensions')
        check(wread.image.png_data.len() > 8 && wread.image.png_data[0] == 137 && wread.image.png_data[1] == 80, 'win32 clipboard image PNG')
        var wdecode = core.bitmap_from_png(&wread.image.png_data[0] as anyptr, wread.image.png_data.len())
        check(wdecode.ok && wdecode.bitmap.rgba[0] == 37 && wdecode.bitmap.rgba[1] == 99 && wdecode.bitmap.rgba[2] == 235, 'win32 clipboard image pixels')

        check(core.platform_native_window_invalidate(w.handle), 'win32 invalidate')
        drain_events()

        check(core.platform_native_window_destroy(w.handle), 'win32 destroy')
        check(!core.platform_native_window_valid(w.handle), 'win32 window gone after destroy')
        var got_destroy = find_event(core.PLATFORM_NATIVE_EVENT_DESTROY)
        check(got_destroy, 'win32 destroy event recorded')
        drain_events()
        var empty = core.platform_native_poll_event()
        check(empty.kind == core.PLATFORM_NATIVE_EVENT_NONE, 'win32 queue empty after drain')
        check(core.platform_native_pump() >= 0, 'win32 pump after quit harmless')
    }

    test_event_mapping()
    println('platform_native tests:', g_pass, 'passed,', g_fail, 'failed')
}
