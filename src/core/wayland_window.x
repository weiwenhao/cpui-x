#!target linux
mod core

import allocator as ac
import libc

// Windows on Wayland, for core/platform_native.x: the shared objects (compositor, shared memory, seat), the windows with
// their buffers, and what the compositor says turned into platform_native_event_t. Sizes and places are logical pixels;
// buffers have the window's scale.

const WL_WINDOWS = 8
const WL_BUFFERS = 3
// No more is read from the compositor while this many wait.
const WL_EVENTS = 2048
// BTN_LEFT, BTN_RIGHT and BTN_MIDDLE of linux/input-event-codes.h.
const WL_BUTTON_LEFT = 0x110
const WL_BUTTON_RIGHT = 0x111
const WL_BUTTON_MIDDLE = 0x112
// wl_shm.format of a window's buffer, and of one that lets through what is behind.
const WL_XRGB = 1
const WL_ARGB = 0

// winit's MIN_WINDOW_SIZE: a window without a pixel can not be shown.
const WL_LEAST_WIDTH = 2
const WL_LEAST_HEIGHT = 1

// A buffer of a window: `base` is shared with the compositor, which reads it while `busy`.
type wl_buffer_t = struct {
    u32 id
    anyptr base
    int size
    i32 width
    i32 height
    bool busy
    bool kept
}

type wl_window_t = struct {
    bool used
    // 0 while it is hidden on a layer.
    u32 surface
    u32 xdg_surface
    u32 toplevel
    // The compositor's side of the decorations, if it has one, and the mode it told: 1 the window draws them, 2 it does.
    u32 decoration
    u32 server_mode
    // The window wants a title bar and edges; `own_frame` is the one drawn here (core/wayland_frame.x), or null.
    bool decorated
    bool resizable
    ptr<wl_frame_t> own_frame
    string title
    int appearance
    u32 viewport
    u32 fraction
    // The callback of the last frame shown: the next is due when it comes.
    u32 frame
    // The program is told when it comes.
    bool animating
    i32 width
    i32 height
    // The size before the compositor chose one: maximized, tiled.
    i32 free_width
    i32 free_height
    // 120ths.
    u32 scale
    // The configure to answer with the next frame, and whether there was one: without, no buffer may be attached.
    u32 serial
    bool has_serial
    bool configured
    i32 next_width
    i32 next_height
    bool visible
    // It has shown a buffer.
    bool mapped
    bool active
    bool maximized
    bool fullscreen
    i32 min_width
    i32 min_height
    i32 max_width
    i32 max_height
    int cursor
    // Whether it takes text now, and where: core/wayland_text_input.x.
    bool ime
    [i32; 4] ime_area
    [wl_buffer_t; 3] buffers
    // Lets through what is behind it.
    bool alpha
    // Always on top; `layered` is one on a layer above the others, with its surface there: core/wayland_layer.x.
    bool top
    bool layered
    u32 layer
    // The size it was told, and where the window is on its screen.
    i32 layer_width
    i32 layer_height
    i32 x
    i32 y
    // The screen it came to last, 0 while the program has not asked for screens.
    u32 output
    // It does not take the keyboard; if it does, what keeps it there.
    bool unfocused
    u32 grab
    bool click_through
    bool has_input_area
    [i32; 4] input_area
    // What is behind these parts is blurred: how many, and of each where it is and how round its corners are.
    int blurs
    [[i32; 5]; PLATFORM_NATIVE_BLURS] blur_areas
    u32 blur
    // The file dialog over it, or null: core/file_dialog_portal.x.
    ptr<portal_dialog_t> dialog
}

[wl_window_t; 8] g_wl_windows = []
vec<platform_native_event_t> g_wl_events = []
int g_wl_events_from = 0
int g_wl_events_len = 0

// Not connected yet, no compositor to connect to, waiting for what it has, connected.
const WL_NEW = 0
const WL_NONE = 1
const WL_ASKED = 2
const WL_CONNECTED = 3
int g_wl_state = WL_NEW
u32 g_wl_registry = 0
u32 g_wl_sync = 0
u32 g_wl_compositor = 0
u32 g_wl_subcompositor = 0
u32 g_wl_shm = 0
u32 g_wl_wm = 0
u32 g_wl_seat = 0
u32 g_wl_pointer = 0
u32 g_wl_keyboard = 0
u32 g_wl_decorations = 0
u32 g_wl_viewporter = 0
u32 g_wl_fractions = 0
u32 g_wl_exporter = 0
string g_wl_app_id = ''

// The window under the pointer and the one with the keyboard, or -1.
int g_wl_over = -1
int g_wl_focus = -1
i32 g_wl_x = 0
i32 g_wl_y = 0
u32 g_wl_enter_serial = 0
u32 g_wl_input_serial = 0
u32 g_wl_mods = 0
int g_wl_layout = 0
// The parts of the scroll that one wl_pointer.frame ends: 24.8 pixels, and whole notches.
[i32; 2] g_wl_axis = []
[i32; 2] g_wl_notches = []
[bool; 2] g_wl_stopped = []
int g_wl_repeat_rate = 25
int g_wl_repeat_delay = 600
int g_wl_repeat_key = -1
// A file of the program's, or -1: platform_native_watch_fd.
i32 g_wl_watched = -1
u64 g_wl_repeat_at = 0

fn wl_window_at(platform_native_handle_t h):ptr<wl_window_t> {
    var i = h.id as int - 1
    if g_wl_fd < 0 || i < 0 || i >= WL_WINDOWS || !g_wl_windows[i].used { return null }
    return &g_wl_windows[i]
}

fn wl_push(int window, int kind, i32 a, i32 b, u64 wparam):void {
    g_wl_events.push(platform_native_event_t{kind: kind, a: a, b: b, wparam: wparam, window: (window + 1) as u64})
    g_wl_events_len += 1
}

// The program can not go on without what `why` names: says so and ends, as GTK does when it loses its compositor.
fn wl_fail(string why):void {
    libc.write(2, 'cpui: '.ref(), 6)
    libc.write(2, why.ref(), why.len() as u64)
    libc.write(2, '\n'.ref(), 1)
    libc._exit(1)
}

// Connects once, and asks what the compositor has.
fn wl_start():void {
    if g_wl_state != WL_NEW { return }
    g_wl_state = WL_NONE
    if !wl_connect() { return }
    g_wl_state = WL_ASKED
    g_wl_events = vec<platform_native_event_t>.alloc(&ac.heap, platform_native_event_t{}, 0)
    desktop_settings_ask()
    g_wl_registry = wl_new_id()
    wl_call1(1, 1, g_wl_registry)
    g_wl_sync = wl_new_id()
    wl_call1(1, 0, g_wl_sync)
    wl_flush()
}

// Whether there is a compositor. The first time waits for its answer.
fn wl_ready():bool {
    wl_start()
    if g_wl_state == WL_ASKED {
        for g_wl_sync != 0 { wl_read(-1) }
        if g_wl_compositor == 0 || g_wl_shm == 0 || g_wl_wm == 0 { wl_fail('the Wayland compositor lacks wl_compositor 4, wl_shm or xdg_wm_base') }
        g_wl_state = WL_CONNECTED
        wl_clipboard_start()
        wl_text_start()
    }
    return g_wl_state == WL_CONNECTED
}

// Waits until the compositor has answered all that was asked so far.
fn wl_roundtrip():void {
    g_wl_sync = wl_new_id()
    wl_call1(1, 0, g_wl_sync)
    wl_flush()
    for g_wl_sync != 0 { wl_read(-1) }
}

fn wl_is(int at, string what):bool {
    if wl_word(at) as int != what.len() + 1 { return false }
    return libc.memcmp(&g_wl_in.at[at + 4] as anyptr, what.ref(), what.len() as u64) == 0
}

// The string argument at `at`, copied; '' for none.
fn wl_string(int at):string {
    var len = wl_word(at) as int
    if len <= 1 { return '' }
    return string.alloc(&ac.heap, &g_wl_in.at[at + 4] as anyptr, len - 1)
}

fn wl_bind(int at, string kind, u32 most):u32 {
    var version = wl_global_version(at)
    if version > most { version = most }
    return wl_bind_global(wl_word(at), kind, version)
}

// The version of the global that wl_registry.global at `at` tells of.
fn wl_global_version(int at):u32 { return wl_word(at + 8 + (wl_word(at + 4) as int + 3) / 4 * 4) }

fn wl_bind_global(u32 name, string kind, u32 version):u32 {
    var id = wl_new_id()
    wl_begin(g_wl_registry, 0, 64)
    wl_put(name)
    wl_put_string(kind)
    wl_put(version)
    wl_put(id)
    wl_end()
    return id
}

fn wl_global(int at):void {
    var name = at + 4
    if wl_is(name, 'wl_subcompositor') { g_wl_subcompositor = wl_bind(at, 'wl_subcompositor', 1) }
    if wl_is(name, 'wl_compositor') { g_wl_compositor = wl_bind(at, 'wl_compositor', 6) }
    if wl_is(name, 'wl_data_device_manager') { g_wl_data_manager = wl_bind(at, 'wl_data_device_manager', 3) }
    if wl_is(name, 'ext_data_control_manager_v1') { wl_control_global(wl_word(at), true) }
    if wl_is(name, 'zwlr_data_control_manager_v1') { wl_control_global(wl_word(at), false) }
    if wl_is(name, 'zwp_text_input_manager_v3') { g_wl_text_manager = wl_bind(at, 'zwp_text_input_manager_v3', 1) }
    if wl_is(name, 'wl_shm') { g_wl_shm = wl_bind(at, 'wl_shm', 1) }
    if wl_is(name, 'xdg_wm_base') { g_wl_wm = wl_bind(at, 'xdg_wm_base', 1) }
    if wl_is(name, 'wl_seat') && g_wl_seat == 0 { g_wl_seat = wl_bind(at, 'wl_seat', 5) }
    if wl_is(name, 'zxdg_decoration_manager_v1') { g_wl_decorations = wl_bind(at, 'zxdg_decoration_manager_v1', 1) }
    if wl_is(name, 'wp_viewporter') { g_wl_viewporter = wl_bind(at, 'wp_viewporter', 1) }
    if wl_is(name, 'wp_fractional_scale_manager_v1') { g_wl_fractions = wl_bind(at, 'wp_fractional_scale_manager_v1', 1) }
    if wl_is(name, 'zxdg_exporter_v2') { g_wl_exporter = wl_bind(at, 'zxdg_exporter_v2', 1) }
    if wl_is(name, 'zwlr_layer_shell_v1') {
        g_wl_layers = wl_bind(at, 'zwlr_layer_shell_v1', 4)
        g_wl_layers_version = wl_global_version(at)
    }
    if wl_is(name, 'ext_background_effect_manager_v1') { g_wl_effects = wl_bind(at, 'ext_background_effect_manager_v1', 1) }
    if wl_is(name, 'hyprland_focus_grab_manager_v1') { g_wl_grabs = wl_bind(at, 'hyprland_focus_grab_manager_v1', 1) }
    if wl_is(name, 'wl_output') { wl_output_global(wl_word(at), wl_global_version(at)) }
    if wl_is(name, 'zwlr_foreign_toplevel_manager_v1') { g_wl_toplevels_name = wl_word(at) }
    if wl_is(name, 'zwp_virtual_keyboard_manager_v1') { g_wl_virtual_name = wl_word(at) }
    if wl_is(name, 'zxdg_output_manager_v1') { g_wl_xdg_outputs_name = wl_word(at) }
    if wl_is(name, 'wp_cursor_shape_manager_v1') { g_wl_cursors = wl_bind(at, 'wp_cursor_shape_manager_v1', 1) }
}

// One message from the compositor: `at` is where its arguments start in g_wl_in, `size` their bytes.
fn wl_event(u32 object, int opcode, int at, int size):void {
    if object == 1 {
        // delete_id: the number may be used again. error: the compositor closes the connection.
        if opcode == 1 { wl_id_free(wl_word(at)) }
        if opcode == 0 { wl_fail(wl_string(at + 8)) }
        return
    }
    if object == g_wl_registry {
        if opcode == 0 { wl_global(at) } else { wl_output_gone(wl_word(at)) }
        return
    }
    if object == g_wl_sync && g_wl_sync != 0 {
        g_wl_sync = 0
        return
    }
    if object == g_wl_wm {
        wl_call1(g_wl_wm, 3, wl_word(at))
        return
    }
    if object == g_wl_effects {
        g_wl_blurs = (wl_word(at) & 1) != 0
        return
    }
    if object == g_wl_seat {
        if opcode == 0 { wl_seat_has(wl_word(at)) }
        return
    }
    if object == g_wl_pointer {
        wl_pointer_event(opcode, at)
        return
    }
    if object == g_wl_keyboard {
        wl_keyboard_event(opcode, at)
        return
    }
    if object == g_wl_data_device && object != 0 {
        wl_data_event(opcode, at)
        return
    }
    if object == g_wl_control_device && object != 0 {
        wl_control_event(opcode, at)
        return
    }
    if object == g_wl_source && object != 0 {
        wl_source_event(opcode, at)
        return
    }
    if object == g_wl_text_input && object != 0 {
        wl_text_event(opcode, at)
        return
    }
    var offer = wl_offer_at(object)
    if offer != null {
        wl_offer_event(offer, opcode, at)
        return
    }
    for var i = 0; i < WL_WINDOWS; i += 1 {
        if g_wl_windows[i].surface != 0 && wl_window_event(i, &g_wl_windows[i], object, opcode, at) { return }
    }
    if wl_output_event(object, opcode, at) || wl_toplevels_event(object, opcode, at) { return }
    wl_zombie_event(object, opcode)
}

// wl_seat.capabilities: a mouse or a keyboard may come and go.
fn wl_seat_has(u32 has):void {
    var pointer = (has & 1) != 0
    var keyboard = (has & 2) != 0
    if pointer && g_wl_pointer == 0 {
        g_wl_pointer = wl_new_id()
        wl_call1(g_wl_seat, 0, g_wl_pointer)
        if g_wl_cursors != 0 {
            g_wl_cursor = wl_new_id()
            wl_call2(g_wl_cursors, 1, g_wl_cursor, g_wl_pointer)
        }
    } else if !pointer && g_wl_pointer != 0 {
        wl_pointer_left()
        if g_wl_cursor != 0 { wl_call(g_wl_cursor, 0) }
        wl_call(g_wl_pointer, 1)
        g_wl_cursor = 0
        g_wl_pointer = 0
    }
    if keyboard && g_wl_keyboard == 0 {
        g_wl_keyboard = wl_new_id()
        wl_call1(g_wl_seat, 1, g_wl_keyboard)
    } else if !keyboard && g_wl_keyboard != 0 {
        wl_keyboard_left()
        wl_call(g_wl_keyboard, 0)
        // Its message with a file is keymap.
        wl_zombie_add(g_wl_keyboard, 0)
        g_wl_keyboard = 0
    }
}

fn wl_pointer_left():void {
    wl_frame_leave()
    if g_wl_over >= 0 { wl_push(g_wl_over, PLATFORM_NATIVE_EVENT_MOUSE_LEAVE, 0, 0, 0) }
    g_wl_over = -1
}

fn wl_keyboard_left():void {
    wl_mods(0)
    if g_wl_focus >= 0 { wl_push(g_wl_focus, PLATFORM_NATIVE_EVENT_BLUR, 0, 0, 0) }
    g_wl_focus = -1
    g_wl_repeat_key = -1
    g_wl_compose_count = 0
}

fn wl_window_of(u32 surface):int {
    for var i = 0; i < WL_WINDOWS; i += 1 {
        if surface != 0 && g_wl_windows[i].surface == surface { return i }
    }
    return -1
}

// Pixels per point changed, in 120ths.
fn wl_scale(int i, u32 scale):void {
    var w = &g_wl_windows[i]
    if scale == 0 || w.scale == scale { return }
    w.scale = scale
    if w.own_frame != null { w.own_frame.stale = true }
    wl_push(i, PLATFORM_NATIVE_EVENT_DPI_CHANGED, (scale * 96 / 120) as i32, 0, 0)
}

fn wl_window_event(int i, ptr<wl_window_t> w, u32 object, int opcode, int at):bool {
    if w.layered && wl_layer_event(i, w, object, opcode, at) { return true }
    if object == w.frame {
        w.frame = 0
        if w.animating { wl_push(i, PLATFORM_NATIVE_EVENT_FRAME, 0, 0, 0) }
        return true
    }
    if object == w.fraction {
        wl_scale(i, wl_word(at))
        return true
    }
    if object == w.surface {
        if opcode == 0 { w.output = wl_word(at) }
        // wl_surface.preferred_buffer_scale, where there is nothing finer.
        if opcode == 2 && w.fraction == 0 && w.viewport != 0 { wl_scale(i, wl_word(at) * 120) }
        return true
    }
    if object == w.decoration {
        w.server_mode = wl_word(at)
        return true
    }
    if w.dialog != null && object == w.dialog.exported {
        w.dialog.handle = wl_string(at)
        return true
    }
    if object == w.toplevel {
        if opcode == 1 { wl_push(i, PLATFORM_NATIVE_EVENT_CLOSE, 0, 0, 0) }
        if opcode != 0 { return true }
        w.next_width = wl_word(at) as i32
        w.next_height = wl_word(at + 4) as i32
        var was_active = w.active
        w.active = false
        w.maximized = false
        w.fullscreen = false
        var count = wl_word(at + 8) as int / 4
        for var k = 0; k < count; k += 1 {
            var state = wl_word(at + 12 + k * 4)
            if state == 1 { w.maximized = true }
            if state == 2 { w.fullscreen = true }
            if state == 4 { w.active = true }
        }
        return true
    }
    if object == w.xdg_surface {
        w.serial = wl_word(at)
        w.has_serial = true
        w.configured = true
        wl_frame_follow(w)
        if w.own_frame != null { w.own_frame.stale = true }
        // 0 leaves the size to the window.
        var width = w.next_width
        var height = w.next_height
        if width == 0 { width = w.free_width }
        if height == 0 { height = w.free_height } else { height -= wl_header_height(w) }
        // Not all compositors keep to the smallest size.
        if width < WL_LEAST_WIDTH as i32 { width = WL_LEAST_WIDTH as i32 }
        if height < WL_LEAST_HEIGHT as i32 { height = WL_LEAST_HEIGHT as i32 }
        if width != w.width || height != w.height {
            w.width = width
            w.height = height
            if !w.maximized && !w.fullscreen {
                w.free_width = width
                w.free_height = height
            }
            wl_push(i, PLATFORM_NATIVE_EVENT_RESIZE, width, height, 0)
        } else if w.mapped {
            // The answer goes with a frame.
            wl_call1(w.xdg_surface, 4, w.serial)
            w.has_serial = false
            wl_frame_draw(w)
            wl_call(w.surface, 6)
        }
        return true
    }
    for var k = 0; k < WL_BUFFERS; k += 1 {
        if w.buffers[k].id == object {
            w.buffers[k].busy = false
            return true
        }
        if w.own_frame != null && w.own_frame.headers[k].id == object {
            w.own_frame.headers[k].busy = false
            return true
        }
    }
    return false
}

fn wl_move(int at):void {
    // 24.8, rounded down.
    g_wl_x = (wl_word(at) as i32) >> 8
    g_wl_y = (wl_word(at + 4) as i32) >> 8
    wl_push(g_wl_over, PLATFORM_NATIVE_EVENT_MOUSE_MOVE, g_wl_x, g_wl_y, 0)
}

fn wl_pointer_event(int opcode, int at):void {
    if opcode == 0 {
        g_wl_enter_serial = wl_word(at)
        g_wl_over = wl_window_of(wl_word(at + 4))
        if g_wl_over < 0 {
            var (window, part) = wl_part_of(wl_word(at + 4))
            if window >= 0 {
                wl_frame_enter(window, part)
                wl_frame_move((wl_word(at + 8) as i32) >> 8, (wl_word(at + 12) as i32) >> 8)
            }
            return
        }
        wl_cursor_show(g_wl_windows[g_wl_over].cursor, g_wl_windows[g_wl_over].scale)
        wl_move(at + 8)
        return
    }
    if g_wl_frame_over >= 0 {
        if opcode == 1 { wl_frame_leave() }
        if opcode == 2 { wl_frame_move((wl_word(at + 4) as i32) >> 8, (wl_word(at + 8) as i32) >> 8) }
        if opcode == 3 { wl_frame_button(wl_word(at + 8), wl_word(at + 12) == 1, wl_word(at), wl_word(at + 4)) }
        return
    }
    if g_wl_over < 0 { return }
    if opcode == 1 {
        wl_pointer_left()
    } else if opcode == 2 {
        wl_move(at + 4)
    } else if opcode == 3 {
        g_wl_input_serial = wl_word(at)
        var button = wl_word(at + 8)
        var down = wl_word(at + 12) == 1
        var kind = PLATFORM_NATIVE_EVENT_NONE
        // Back is BTN_SIDE or BTN_BACK, forward BTN_EXTRA or BTN_FORWARD.
        if button == WL_BUTTON_LEFT { if down { kind = PLATFORM_NATIVE_EVENT_MOUSE_DOWN } else { kind = PLATFORM_NATIVE_EVENT_MOUSE_UP } }
        if button == WL_BUTTON_RIGHT { if down { kind = PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN } else { kind = PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP } }
        if button == WL_BUTTON_MIDDLE { if down { kind = PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN } else { kind = PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP } }
        if down && (button == 0x113 || button == 0x116) { kind = PLATFORM_NATIVE_EVENT_MOUSE_BACK }
        if down && (button == 0x114 || button == 0x115) { kind = PLATFORM_NATIVE_EVENT_MOUSE_FORWARD }
        if kind != PLATFORM_NATIVE_EVENT_NONE { wl_push(g_wl_over, kind, g_wl_x, g_wl_y, 0) }
    } else if opcode == 4 {
        var axis = wl_word(at + 4) as int
        if axis < 2 { g_wl_axis[axis] += wl_word(at + 8) as i32 }
    } else if opcode == 7 {
        var axis = wl_word(at + 4) as int
        if axis < 2 { g_wl_stopped[axis] = true }
    } else if opcode == 8 {
        var axis = wl_word(at) as int
        if axis < 2 { g_wl_notches[axis] += wl_word(at + 4) as i32 }
    } else if opcode == 5 {
        wl_scroll(0, PLATFORM_NATIVE_EVENT_WHEEL, -1)
        wl_scroll(1, PLATFORM_NATIVE_EVENT_WHEEL_X, 1)
    }
}

// What a frame of the pointer scrolled along one axis: notches of a wheel in 120ths, else a touchpad's half pixels.
fn wl_scroll(int axis, int kind, i32 sign):void {
    var bits = 0 as u64
    if (g_wl_mods & WL_MOD_CTRL) != 0 { bits = 8 }
    if g_wl_notches[axis] != 0 {
        wl_push(g_wl_over, kind, g_wl_notches[axis] * 120 * sign, 0, bits)
    } else if g_wl_axis[axis] != 0 || g_wl_stopped[axis] {
        bits = bits | 16
        if g_wl_stopped[axis] { bits = bits | (PLATFORM_WHEEL_ENDED as u64) }
        wl_push(g_wl_over, kind, g_wl_axis[axis] / 128 * sign, 0, bits)
    }
    g_wl_axis[axis] = 0
    g_wl_notches[axis] = 0
    g_wl_stopped[axis] = false
}

fn wl_keyboard_event(int opcode, int at):void {
    if opcode == 0 {
        var fd = wl_take_fd()
        var len = wl_word(at + 4) as int
        if fd < 0 { return }
        if wl_word(at) == 1 && len > 0 {
            // PROT_READ, MAP_PRIVATE
            var map = wl_c_mmap(null, len as u64, 1, 2, fd, 0)
            var failed = -1
            if map as int != failed {
                wl_keymap_read(map, len)
                wl_c_munmap(map, len as u64)
            }
        }
        libc.close(fd)
    } else if opcode == 1 {
        g_wl_focus = wl_window_of(wl_word(at + 4))
        if g_wl_focus >= 0 { wl_push(g_wl_focus, PLATFORM_NATIVE_EVENT_FOCUS, 0, 0, 0) }
    } else if opcode == 2 {
        wl_keyboard_left()
    } else if opcode == 3 {
        var code = wl_word(at + 8) as int + 8
        if wl_word(at + 12) == 1 {
            g_wl_input_serial = wl_word(at)
            wl_key(code)
            var symbol = wl_key_symbol(code, g_wl_mods, g_wl_layout)
            if symbol != 0 && symbol < WL_DEAD && g_wl_repeat_rate > 0 {
                g_wl_repeat_key = code
                g_wl_repeat_at = monotonic_now_ns() + (g_wl_repeat_delay * 1000000) as u64
            }
        } else if code == g_wl_repeat_key {
            g_wl_repeat_key = -1
        }
    } else if opcode == 4 {
        wl_mods(wl_word(at + 4) | wl_word(at + 8) | wl_word(at + 12))
        g_wl_layout = wl_word(at + 16) as int
    } else if opcode == 5 {
        // Keys do not repeat at rate 0, and one held now ends to.
        g_wl_repeat_rate = wl_word(at) as int
        if g_wl_repeat_rate <= 0 { g_wl_repeat_key = -1 }
        g_wl_repeat_delay = wl_word(at + 4) as int
    }
}

// Shift and Control held, as the wheel and the selection read them: Win32's VK_SHIFT and VK_CONTROL.
fn wl_mods(u32 mods):void {
    var changed = mods ^ g_wl_mods
    g_wl_mods = mods
    if g_wl_focus < 0 { return }
    if (changed & WL_MOD_SHIFT) != 0 { wl_mod_key(16, (mods & WL_MOD_SHIFT) != 0) }
    if (changed & WL_MOD_CTRL) != 0 { wl_mod_key(17, (mods & WL_MOD_CTRL) != 0) }
}

fn wl_mod_key(i32 key, bool down):void {
    var kind = PLATFORM_NATIVE_EVENT_KEY_UP
    if down { kind = PLATFORM_NATIVE_EVENT_KEY_DOWN }
    wl_push(g_wl_focus, kind, key, 0, 0)
}

// view.rs key, as mac_key_down: a named key is a shortcut with the modifiers held; a character is one too, as its key's
// plain character, and types its text unless Control, Alt or Super is held.
fn wl_key(int code):void {
    if g_wl_focus < 0 { return }
    var symbol = wl_key_symbol(code, g_wl_mods, g_wl_layout)
    if symbol == 0 { return }
    var mods = 0
    if (g_wl_mods & WL_MOD_SHIFT) != 0 { mods = mods | PLATFORM_MOD_SHIFT }
    if (g_wl_mods & WL_MOD_CTRL) != 0 { mods = mods | PLATFORM_MOD_CTRL }
    if (g_wl_mods & WL_MOD_ALT) != 0 { mods = mods | PLATFORM_MOD_ALT }
    if (g_wl_mods & WL_MOD_SUPER) != 0 { mods = mods | PLATFORM_MOD_CMD }
    var command = (mods & (PLATFORM_MOD_CTRL | PLATFORM_MOD_ALT | PLATFORM_MOD_CMD)) != 0
    if !command {
        var composed = wl_compose(symbol)
        if composed == WL_COMPOSE_DONE { wl_type(g_wl_focus, &g_wl_compose_text[0] as anyptr, g_wl_compose_len) }
        if composed == WL_COMPOSE_DONE && g_wl_compose_symbol != 0 { wl_type_char(g_wl_focus, g_wl_compose_symbol) }
        if composed != WL_COMPOSE_NONE { return }
    }
    if symbol >= WL_DEAD { return }
    if symbol == 32 { symbol = (WL_NAMED + KEY_SPACE) as u32 }
    if symbol >= WL_NAMED {
        wl_push(g_wl_focus, PLATFORM_NATIVE_EVENT_SHORTCUT, (symbol - WL_NAMED) as i32, 1, mods as u64)
        return
    }
    var plain = wl_key_symbol(code, 0, g_wl_layout)
    // A layout without Latin letters: the shortcut is the other layout's.
    var layout = 0
    for plain > 127 && layout < WL_LAYOUTS {
        var other = wl_key_symbol(code, 0, layout)
        if other < 128 { plain = other }
        layout += 1
    }
    wl_push(g_wl_focus, PLATFORM_NATIVE_EVENT_SHORTCUT, plain as i32, 0, mods as u64)
    if command { return }
    wl_type_char(g_wl_focus, symbol)
}

// The held key again, when it is due.
fn wl_repeat():void {
    if g_wl_repeat_key < 0 { return }
    var now = monotonic_now_ns()
    if now < g_wl_repeat_at { return }
    wl_key(g_wl_repeat_key)
    g_wl_repeat_at = now + (1000000000 / g_wl_repeat_rate) as u64
}

fn wl_window_new(i32 width, i32 height, bool decorations):int {
    var i = 0
    for i < WL_WINDOWS && g_wl_windows[i].used { i += 1 }
    if i == WL_WINDOWS { return -1 }
    g_wl_windows[i] = wl_window_t{used: true, width: width, height: height, free_width: width, free_height: height, scale: 120, decorated: decorations, resizable: true, title: '', appearance: APPEARANCE_SYSTEM, x: PLATFORM_CENTERED, y: PLATFORM_CENTERED}
    wl_window_open(&g_wl_windows[i])
    return i
}

// The window's surface and its role, for what the window is like now.
fn wl_window_open(ptr<wl_window_t> w):void {
    w.surface = wl_new_id()
    wl_call1(g_wl_compositor, 0, w.surface)
    if w.layered { wl_layer_open(w) } else { wl_toplevel_open(w) }
    if g_wl_viewporter != 0 {
        w.viewport = wl_new_id()
        wl_call2(g_wl_viewporter, 1, w.viewport, w.surface)
        if g_wl_fractions != 0 {
            w.fraction = wl_new_id()
            wl_call2(g_wl_fractions, 1, w.fraction, w.surface)
        }
    }
    if w.click_through || w.has_input_area { wl_input_area(w) }
    if w.blurs > 0 { wl_blur(w) }
    // Asks for the first configure, which comes while the first frame is laid out.
    wl_call(w.surface, 6)
    wl_flush()
}

fn wl_toplevel_open(ptr<wl_window_t> w):void {
    w.xdg_surface = wl_new_id()
    wl_call2(g_wl_wm, 2, w.xdg_surface, w.surface)
    w.toplevel = wl_new_id()
    wl_call1(w.xdg_surface, 1, w.toplevel)
    if g_wl_app_id.len() > 0 { wl_call_string(w.toplevel, 3, g_wl_app_id) }
    if w.title.len() > 0 { wl_call_string(w.toplevel, 2, w.title) }
    if g_wl_decorations != 0 {
        w.decoration = wl_new_id()
        wl_call2(g_wl_decorations, 1, w.decoration, w.toplevel)
    }
    if !w.resizable || w.min_width > 0 || w.min_height > 0 || w.max_width > 0 || w.max_height > 0 { wl_limits(w) }
    wl_decorate(w)
}

// Whether the window has a title bar and edges. The compositor is asked to draw them, if it can; its answer comes before the
// next configure.
fn wl_decorate(ptr<wl_window_t> w):void {
    if w.decoration == 0 {
        wl_frame_follow(w)
        return
    }
    var mode = 1 as u32
    if w.decorated { mode = 2 }
    wl_call1(w.decoration, 1, mode)
}

// The smallest and the largest size, 0 for no largest; those of the compositor include the title bar.
fn wl_limits(ptr<wl_window_t> w):void {
    if w.toplevel == 0 { return }
    var header = wl_header_height(w)
    var min_width = w.min_width
    var min_height = w.min_height
    var max_width = w.max_width
    var max_height = w.max_height
    if !w.resizable {
        min_width = w.width
        min_height = w.height
        max_width = w.width
        max_height = w.height
    }
    if min_width < WL_LEAST_WIDTH as i32 { min_width = WL_LEAST_WIDTH as i32 }
    if min_height < WL_LEAST_HEIGHT as i32 { min_height = WL_LEAST_HEIGHT as i32 }
    min_height += header
    if max_height > 0 { max_height += header }
    wl_call2(w.toplevel, 8, min_width as u32, min_height as u32)
    wl_call2(w.toplevel, 7, max_width as u32, max_height as u32)
}

fn wl_buffer_drop(ptr<wl_buffer_t> b):void {
    if b.id != 0 { wl_call(b.id, 0) }
    if b.base != null { wl_c_munmap(b.base, b.size as u64) }
    *b = wl_buffer_t{}
}

fn wl_buffers_drop(ptr<wl_window_t> w):void {
    for var k = 0; k < WL_BUFFERS; k += 1 {
        wl_buffer_drop(&w.buffers[k])
    }
}

// Takes the window's surface away, with all that belongs to it: the window can get another.
fn wl_window_shut(int i):void {
    var w = &g_wl_windows[i]
    if w.surface == 0 { return }
    wl_buffers_drop(w)
    wl_frame_close(w)
    if w.fraction != 0 { wl_call(w.fraction, 0) }
    if w.viewport != 0 { wl_call(w.viewport, 0) }
    if w.decoration != 0 { wl_call(w.decoration, 0) }
    if w.grab != 0 { wl_call(w.grab, 3) }
    if w.blur != 0 { wl_call(w.blur, 0) }
    if w.layer != 0 {
        wl_call(w.layer, 7)
    } else {
        wl_call(w.toplevel, 0)
        wl_call(w.xdg_surface, 0)
    }
    wl_call(w.surface, 0)
    wl_flush()
    // The compositor may say nothing more about a window that is gone.
    if g_wl_over == i { g_wl_over = -1 }
    if g_wl_focus == i {
        wl_mods(0)
        g_wl_focus = -1
        wl_keyboard_left()
    }
    if g_wl_text_window == i {
        wl_preedit_set('', -1, -1)
        g_wl_text_window = -1
    }
    w.surface = 0
    w.xdg_surface = 0
    w.toplevel = 0
    w.layer = 0
    w.grab = 0
    w.blur = 0
    w.decoration = 0
    w.server_mode = 0
    w.fraction = 0
    w.viewport = 0
    w.frame = 0
    w.next_width = 0
    w.next_height = 0
    w.has_serial = false
    w.configured = false
    w.mapped = false
    w.active = false
    w.maximized = false
    w.fullscreen = false
}

fn wl_window_close(int i):void {
    var w = &g_wl_windows[i]
    portal_dialog_drop(w)
    wl_window_shut(i)
    if w.title.len() > 0 { w.title.deinit() }
    *w = wl_window_t{}
    wl_events_drop(i)
}

// Takes a closed window's events out of the queue: the next window made has its handle.
fn wl_events_drop(int window):void {
    var to = g_wl_events_from + g_wl_events_len
    var from = to
    for from > g_wl_events_from {
        from -= 1
        var ev = g_wl_events[from]
        if ev.window != (window + 1) as u64 {
            to -= 1
            g_wl_events[to] = ev
        }
    }
    g_wl_events_len -= to - g_wl_events_from
    g_wl_events_from = to
}

// A pool over the shared memory `fd`, which goes to the compositor and is closed here.
fn wl_pool(i32 fd, int size):u32 {
    wl_flush()
    var pool = wl_new_id()
    wl_begin(g_wl_shm, 0, 0)
    wl_put(pool)
    wl_put(size as u32)
    wl_end()
    wl_send(fd)
    libc.close(fd)
    return pool
}

fn wl_pool_buffer(u32 pool, int offset, int width, int height, int stride, int format):u32 {
    var id = wl_new_id()
    wl_begin(pool, 0, 0)
    wl_put(id)
    wl_put(offset as u32)
    wl_put(width as u32)
    wl_put(height as u32)
    wl_put(stride as u32)
    wl_put(format as u32)
    wl_end()
    return id
}

// A buffer of this size the compositor does not read: one that has the size, else a new one in place of any other. -1 if it
// has them all.
fn wl_buffer_free(ptr<[wl_buffer_t; 3]> buffers, i32 width, i32 height, int format):int {
    var other = -1
    for var k = 0; k < WL_BUFFERS; k += 1 {
        var b = &(*buffers)[k]
        if !b.busy {
            if b.id != 0 && b.width == width && b.height == height { return k }
            if other < 0 || (b.id != 0 && (*buffers)[other].id == 0) { other = k }
        }
    }
    if other < 0 { return -1 }
    var b = &(*buffers)[other]
    wl_buffer_drop(b)
    var stride = (width as int) * 4
    var size = stride * (height as int)
    var (fd, base) = wl_shared(size)
    if base == null { return -1 }
    b.base = base
    b.size = size
    b.width = width
    b.height = height
    var pool = wl_pool(fd, size)
    b.id = wl_pool_buffer(pool, 0, width as int, height as int, stride, format)
    // The pool is not needed once the buffer is made.
    wl_call(pool, 1)
    return other
}

// Waits for the compositor to say how the window is to be. False when it has no surface: a window on a layer without a screen.
fn wl_configured(ptr<wl_window_t> w):bool {
    for g_wl_fd >= 0 && w.surface != 0 && !w.configured { wl_read(-1) }
    return w.configured
}

fn wl_present_begin(ptr<wl_window_t> w, i32 width, i32 height):platform_native_canvas_t {
    if !wl_configured(w) { return platform_native_canvas_t{} }
    var format = WL_XRGB
    if w.alpha { format = WL_ARGB }
    // All three with the compositor: it gives one back when it shows the next, unless the window is hidden.
    var at = wl_buffer_free(&w.buffers, width, height, format)
    if at < 0 && wl_read(100) { at = wl_buffer_free(&w.buffers, width, height, format) }
    if g_wl_fd < 0 || at < 0 { return platform_native_canvas_t{} }
    var b = &w.buffers[at]
    return platform_native_canvas_t{ok: true, index: at, base: b.base, stride: width as int, kept: b.kept}
}

fn wl_present_end(ptr<wl_window_t> w, int index):bool {
    var b = &w.buffers[index]
    b.kept = true
    b.busy = true
    var first = !w.mapped
    w.mapped = true
    if w.layered && (w.layer_width != w.width || w.layer_height != w.height) { wl_layer_size(w) }
    if w.has_serial {
        wl_call1(w.xdg_surface, 4, w.serial)
        w.has_serial = false
    }
    if w.viewport != 0 { wl_call2(w.viewport, 2, w.width as u32, w.height as u32) }
    wl_begin(w.surface, 1, 0)
    wl_put(b.id)
    wl_put(0)
    wl_put(0)
    wl_end()
    if w.frame == 0 {
        w.frame = wl_new_id()
        wl_call1(w.surface, 3, w.frame)
    }
    wl_frame_draw(w)
    wl_call(w.surface, 6)
    if first { wl_layer_grab(w) }
    wl_flush()
    return g_wl_fd >= 0
}

// Waits for the compositor, at most `timeout_ms`; with a frame on its way, until that is shown, so that an animation runs at
// the screen's pace (a tenth of a second at most: a hidden window's are not shown). Ends too when the program's own file has
// something to read.
fn wl_wait(int timeout_ms):int {
    var until = monotonic_now_ns() + (timeout_ms * 1000000) as u64
    var shown_by = monotonic_now_ns() + 100000000
    for g_wl_fd >= 0 {
        var pending = false
        for var i = 0; i < WL_WINDOWS; i += 1 {
            if g_wl_windows[i].surface != 0 && g_wl_windows[i].frame != 0 { pending = true }
        }
        var now = monotonic_now_ns()
        if now >= shown_by { pending = false }
        if !pending && (g_wl_events_len > 0 || now >= until) { break }
        var to = until
        if pending { to = shown_by }
        if g_wl_repeat_key >= 0 && g_wl_repeat_at < to { to = g_wl_repeat_at }
        var ms = 0
        if to > now { ms = ((to - now + 999999) / 1000000) as int }
        if wl_read_beside(ms, g_wl_watched) { break }
        wl_repeat()
        if g_wl_repeat_key >= 0 && !pending && g_wl_events_len > 0 { break }
    }
    return g_wl_events_len
}
