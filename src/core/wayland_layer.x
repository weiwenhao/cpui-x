#!target linux
mod core

import libc

// Windows over all others on Wayland: surfaces of the layer `overlay` (wlr-layer-shell), for a window that is always on top and
// has no decorations; the compositor draws none there. Where it has no layers, as GNOME, they stay ordinary windows. Their
// surface is made when they show, since the compositor then chooses the screen, the one in use, and goes when they hide.

const WL_LAYER_OVERLAY = 3
// zwlr_layer_surface_v1.anchor and keyboard_interactivity.
const WL_ANCHOR_TOP = 1
const WL_ANCHOR_LEFT = 4
const WL_KEYBOARD_NONE = 0
const WL_KEYBOARD_EXCLUSIVE = 1
const WL_KEYBOARD_ON_DEMAND = 2

u32 g_wl_layers = 0
u32 g_wl_layers_version = 0
// Hyprland's: until a click elsewhere the keyboard stays with the window, though the pointer is over another.
u32 g_wl_grabs = 0
u32 g_wl_effects = 0
// Until it says that it does not blur.
bool g_wl_blurs = true

// Whether the window belongs on the layer changed: a surface keeps the role it has, so it gets another.
fn wl_layer_follow(int i):void {
    var w = &g_wl_windows[i]
    var layered = w.top && !w.decorated && g_wl_layers != 0
    if layered == w.layered { return }
    wl_window_shut(i)
    w.layered = layered
    if layered && !w.visible { return }
    wl_window_open(w)
    wl_push(i, PLATFORM_NATIVE_EVENT_PAINT, 0, 0, 0)
}

fn wl_layer_open(ptr<wl_window_t> w):void {
    var name = g_wl_app_id
    if name.len() == 0 { name = 'cpui' }
    w.layer = wl_new_id()
    wl_begin(g_wl_layers, 0, WL_STRING)
    wl_put(w.layer)
    wl_put(w.surface)
    // The compositor chooses the screen.
    wl_put(0)
    wl_put(WL_LAYER_OVERLAY as u32)
    wl_put_string(name)
    wl_end()
    // Its place is told from the screen's corner, whatever bars there are.
    wl_call1(w.layer, 2, 0xFFFFFFFF)
    wl_layer_size(w)
    wl_layer_place(w)
    wl_layer_keyboard(w)
}

// What these three say counts from the next commit of the surface.
fn wl_layer_size(ptr<wl_window_t> w):void {
    w.layer_width = w.width
    w.layer_height = w.height
    wl_call2(w.layer, 0, w.width as u32, w.height as u32)
}

fn wl_layer_place(ptr<wl_window_t> w):void {
    // Along a side it is not anchored to it is in the middle.
    var anchor = 0
    var x = w.x
    var y = w.y
    if x == PLATFORM_CENTERED { x = 0 } else { anchor += WL_ANCHOR_LEFT }
    if y == PLATFORM_CENTERED { y = 0 } else { anchor += WL_ANCHOR_TOP }
    wl_call1(w.layer, 1, anchor as u32)
    wl_call4(w.layer, 3, y as u32, 0, 0, x as u32)
}

fn wl_layer_keyboard(ptr<wl_window_t> w):void {
    var mode = WL_KEYBOARD_ON_DEMAND
    if g_wl_layers_version < 4 { mode = WL_KEYBOARD_EXCLUSIVE }
    if w.unfocused { mode = WL_KEYBOARD_NONE }
    wl_call1(w.layer, 4, mode as u32)
}

// `unfocused` has changed.
fn wl_layer_refocus(ptr<wl_window_t> w):void {
    if w.unfocused && w.grab != 0 {
        wl_call(w.grab, 3)
        w.grab = 0
    }
    if !w.unfocused && w.mapped {
        // On demand is a click, or its first showing: to get it now it has to insist.
        wl_call1(w.layer, 4, WL_KEYBOARD_EXCLUSIVE)
        wl_call(w.surface, 6)
    }
    wl_layer_keyboard(w)
    if w.mapped {
        wl_call(w.surface, 6)
        wl_flush()
    }
}

// Whether `w` had the event.
fn wl_layer_event(int i, ptr<wl_window_t> w, u32 object, int opcode, int at):bool {
    if object == w.grab {
        // A click elsewhere.
        wl_call(w.grab, 3)
        w.grab = 0
        return true
    }
    if object != w.layer { return false }
    if opcode == 0 {
        // The size told is the one asked for: it is not anchored to opposite sides.
        wl_call1(w.layer, 6, wl_word(at))
        w.configured = true
    } else {
        // Its screen is gone. As gtk-layer-shell, it goes to another. One that was closed before it was seen has none to go to, and
        // waits for the next screen.
        var seen = w.mapped
        wl_window_shut(i)
        if seen { wl_layer_reopen(i) }
    }
    return true
}

fn wl_layer_reopen(int i):void {
    wl_window_open(&g_wl_windows[i])
    wl_push(i, PLATFORM_NATIVE_EVENT_PAINT, 0, 0, 0)
}

// A screen came: windows that had none show on it.
fn wl_layers_return():void {
    for var i = 0; i < WL_WINDOWS; i += 1 {
        var w = &g_wl_windows[i]
        if w.layered && w.visible && w.surface == 0 { wl_layer_reopen(i) }
    }
}

// The window is on the screen now, or may take the keyboard now.
fn wl_layer_grab(ptr<wl_window_t> w):void {
    if g_wl_grabs == 0 || w.layer == 0 || w.grab != 0 || w.unfocused || !w.mapped { return }
    w.grab = wl_new_id()
    wl_call1(g_wl_grabs, 0, w.grab)
    wl_call1(w.grab, 0, w.surface)
    wl_call(w.grab, 2)
}

// Where the window takes the pointer: all of it, a part of it, or nowhere.
fn wl_input_area(ptr<wl_window_t> w):void {
    if !w.has_input_area && !w.click_through {
        wl_call1(w.surface, 5, 0)
        return
    }
    var region = wl_new_id()
    wl_call1(g_wl_compositor, 1, region)
    if !w.click_through { wl_call4(region, 1, w.input_area[0] as u32, w.input_area[1] as u32, w.input_area[2] as u32, w.input_area[3] as u32) }
    wl_call1(w.surface, 5, region)
    wl_call(region, 0)
}

// A region is made of rectangles: a row each where the corners are.
fn wl_add_rounded(u32 region, [i32; 5] area):void {
    var x = area[0]
    var y = area[1]
    var width = area[2]
    var height = area[3]
    var radius = area[4]
    if radius * 2 > height { radius = height / 2 }
    for var row = 0 as i32; row < radius; row += 1 {
        var up = (radius - row) as f32 - 0.5
        var inset = radius - libc.sqrtf((radius * radius) as f32 - up * up) as i32
        wl_call4(region, 1, (x + inset) as u32, (y + row) as u32, (width - inset * 2) as u32, 1)
        wl_call4(region, 1, (x + inset) as u32, (y + height - 1 - row) as u32, (width - inset * 2) as u32, 1)
    }
    wl_call4(region, 1, x as u32, (y + radius) as u32, width as u32, (height - radius * 2) as u32)
}

// Asks for the blur of what is behind the window (ext-background-effect), or for none.
fn wl_blur(ptr<wl_window_t> w):void {
    if g_wl_effects == 0 { return }
    if w.blur == 0 {
        w.blur = wl_new_id()
        wl_call2(g_wl_effects, 1, w.blur, w.surface)
    }
    if w.blurs == 0 {
        wl_call1(w.blur, 1, 0)
        return
    }
    var region = wl_new_id()
    wl_call1(g_wl_compositor, 1, region)
    for i in 0..w.blurs {
        wl_add_rounded(region, w.blur_areas[i])
    }
    wl_call1(w.blur, 1, region)
    wl_call(region, 0)
}

fn wl_input_changed(ptr<wl_window_t> w):void {
    if w.surface == 0 { return }
    wl_input_area(w)
    if w.mapped {
        wl_call(w.surface, 6)
        wl_flush()
    }
}
