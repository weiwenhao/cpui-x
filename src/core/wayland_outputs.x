#!target linux
mod core

import allocator as ac
import cpui.src.render

// The screens on Wayland: their sizes, places and scales, from wl_output and xdg-output, as winit's platform_impl/linux/wayland/output.rs.
// The compositor is asked for them when the program first wants to know, and tells every change from then on. It does not tell what
// panels leave free of a screen, nor which one is the main one: Wayland has neither.

const WL_OUTPUTS = 16

type wl_output_t = struct {
    // Its name in the registry, 0 for none.
    u32 name
    u32 version
    u32 id
    u32 xdg
    // Pixels as the screen counts them, before it is turned, and points as windows do.
    i32 mode_width
    i32 mode_height
    i32 x
    i32 y
    i32 width
    i32 height
    i32 scale
}

[wl_output_t; 16] g_wl_outputs = []
// Of zxdg_output_manager_v1: its name in the registry, and it once it is bound.
u32 g_wl_xdg_outputs_name = 0
u32 g_wl_xdg_outputs = 0
bool g_wl_outputs_asked = false
bool g_wl_outputs_changed = false

fn wl_output_global(u32 name, u32 version):void {
    for var i = 0; i < WL_OUTPUTS; i += 1 {
        var o = &g_wl_outputs[i]
        if o.name != 0 { continue }
        *o = wl_output_t{name: name, version: version, scale: 1}
        if g_wl_outputs_asked { wl_output_ask(o) }
        return
    }
}

fn wl_output_gone(u32 name):void {
    for var i = 0; i < WL_OUTPUTS; i += 1 {
        var o = &g_wl_outputs[i]
        if o.name != name { continue }
        if o.xdg != 0 { wl_call(o.xdg, 0) }
        // wl_output.release is there from version 3 on.
        if o.id != 0 && o.version >= 3 { wl_call(o.id, 0) }
        g_wl_outputs_changed = o.id != 0
        *o = wl_output_t{}
        wl_outputs_tell()
        return
    }
}

fn wl_output_ask(ptr<wl_output_t> o):void {
    if o.version > 3 { o.version = 3 }
    o.id = wl_bind_global(o.name, 'wl_output', o.version)
    if g_wl_xdg_outputs == 0 { return }
    o.xdg = wl_new_id()
    wl_call2(g_wl_xdg_outputs, 1, o.xdg, o.id)
}

// Has the compositor tell of its screens and waits for it, once.
fn wl_outputs_ask():bool {
    if !wl_ready() { return false }
    if g_wl_outputs_asked { return true }
    g_wl_outputs_asked = true
    if g_wl_xdg_outputs_name != 0 { g_wl_xdg_outputs = wl_bind_global(g_wl_xdg_outputs_name, 'zxdg_output_manager_v1', 1) }
    for var i = 0; i < WL_OUTPUTS; i += 1 {
        if g_wl_outputs[i].name != 0 { wl_output_ask(&g_wl_outputs[i]) }
    }
    g_wl_sync = wl_new_id()
    wl_call1(1, 0, g_wl_sync)
    wl_flush()
    for g_wl_sync != 0 { wl_read(-1) }
    g_wl_outputs_changed = false
    return true
}

fn wl_outputs_tell():void {
    if !g_wl_outputs_changed || g_wl_sync != 0 { return }
    g_wl_outputs_changed = false
    wl_push(-1, PLATFORM_NATIVE_EVENT_SCREENS, 0, 0, 0)
}

// Whether a screen had the event.
fn wl_output_event(u32 object, int opcode, int at):bool {
    if !g_wl_outputs_asked { return false }
    for var i = 0; i < WL_OUTPUTS; i += 1 {
        var o = &g_wl_outputs[i]
        if object == o.id {
            var was = *o
            if opcode == 0 {
                o.x = wl_word(at) as i32
                o.y = wl_word(at + 4) as i32
            } else if opcode == 1 && (wl_word(at) & 1) != 0 {
                o.mode_width = wl_word(at + 4) as i32
                o.mode_height = wl_word(at + 8) as i32
            } else if opcode == 3 {
                o.scale = wl_word(at) as i32
            }
            wl_output_compare(was, o)
            // A new one's size in points is still to come.
            if opcode == 2 && (o.xdg == 0 || o.width > 0) { wl_outputs_tell() }
            return true
        }
        if object == o.xdg {
            var was = *o
            if opcode == 0 {
                o.x = wl_word(at) as i32
                o.y = wl_word(at + 4) as i32
            } else if opcode == 1 {
                o.width = wl_word(at) as i32
                o.height = wl_word(at + 4) as i32
            }
            wl_output_compare(was, o)
            // xdg_output.done, for a compositor that does not say wl_output.done.
            if opcode == 2 { wl_outputs_tell() }
            return true
        }
    }
    return false
}

fn wl_output_compare(wl_output_t was, ptr<wl_output_t> o):void {
    if was.x != o.x || was.y != o.y || was.width != o.width || was.height != o.height || was.scale != o.scale || was.mode_width != o.mode_width || was.mode_height != o.mode_height { g_wl_outputs_changed = true }
}

fn wl_output_monitor(ptr<wl_output_t> o):platform_native_monitor_t {
    var width = o.mode_width
    var height = o.mode_height
    var scale = o.scale as f32
    if o.width > 0 && o.height > 0 {
        // A screen on its side has the size of its mode the other way round.
        if (o.width > o.height) != (width > height) {
            width = o.mode_height
            height = o.mode_width
        }
        // The scale may have a fraction, which wl_output rounds up.
        scale = width as f32 / o.width as f32
    }
    return platform_native_monitor_t{physical: render.rect_new(o.x as f32 * scale, o.y as f32 * scale, width as f32, height as f32), scale: scale}
}

fn wl_monitors():vec<platform_native_monitor_t> {
    var all = vec<platform_native_monitor_t>.alloc(&ac.heap, platform_native_monitor_t{}, 0)
    if !wl_outputs_ask() { return all }
    for var i = 0; i < WL_OUTPUTS; i += 1 {
        if g_wl_outputs[i].id != 0 && g_wl_outputs[i].mode_width > 0 { all.push(wl_output_monitor(&g_wl_outputs[i])) }
    }
    return all
}

// The screen the window came to last.
fn wl_monitor_of(ptr<wl_window_t> w):(bool, render.rect_t) {
    if w == null || w.output == 0 || !wl_outputs_ask() { return (false, render.rect_t{}) }
    for var i = 0; i < WL_OUTPUTS; i += 1 {
        if g_wl_outputs[i].id == w.output { return (true, wl_output_monitor(&g_wl_outputs[i]).physical) }
    }
    return (false, render.rect_t{})
}
