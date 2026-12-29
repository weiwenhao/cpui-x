#!target linux
mod core

import allocator as ac
import libc

// The windows of other programs, for launchers and docks (wlr-foreign-toplevel-management, as in wlrctl), and keys pressed for the one
// that has the keyboard (virtual-keyboard, as in wtype). Hyprland, sway and others made with wlroots have both, GNOME and KDE neither.

pub type platform_native_toplevel_t = struct {
    // Of this window as long as it is watched; what it names afterwards is no window.
    u32 id
    // The program's name, as in its desktop entry.
    string app_id
    // It has the keyboard, or had it when a window over all others took it.
    bool active
}

u32 g_wl_toplevels_name = 0
u32 g_wl_toplevels = 0
// One that was told to stop may still tell of a window or two.
u32 g_wl_toplevels_stopped = 0
vec<platform_native_toplevel_t> g_wl_programs = []

u32 g_wl_virtual_name = 0
// Bound with the first key and kept: there is no request to be rid of it.
u32 g_wl_virtual = 0

fn wl_toplevels_watch(bool on):bool {
    if !wl_ready() || g_wl_toplevels_name == 0 { return false }
    if on == (g_wl_toplevels != 0) { return on }
    if !on {
        for i in 0..g_wl_programs.len() {
            wl_call(g_wl_programs[i].id, 7)
            g_wl_programs[i].app_id.deinit()
        }
        frame_vec_clear(&g_wl_programs)
        wl_call(g_wl_toplevels, 0)
        g_wl_toplevels_stopped = g_wl_toplevels
        g_wl_toplevels = 0
        wl_flush()
        return false
    }
    if g_wl_programs.cap() == 0 { g_wl_programs = vec<platform_native_toplevel_t>.alloc(&ac.heap, platform_native_toplevel_t{}, 0) }
    g_wl_toplevels = wl_bind_global(g_wl_toplevels_name, 'zwlr_foreign_toplevel_manager_v1', 1)
    wl_roundtrip()
    return true
}

// Whether the event was of these.
fn wl_toplevels_event(u32 object, int opcode, int at):bool {
    if object == g_wl_toplevels && object != 0 {
        if opcode == 0 { g_wl_programs.push(platform_native_toplevel_t{id: wl_word(at), app_id: ''}) }
        return true
    }
    if object == g_wl_toplevels_stopped && object != 0 {
        if opcode == 0 { wl_call(wl_word(at), 7) } else { g_wl_toplevels_stopped = 0 }
        return true
    }
    for i in 0..g_wl_programs.len() {
        var p = &g_wl_programs[i]
        if p.id != object { continue }
        if opcode == 1 {
            p.app_id.deinit()
            p.app_id = wl_string(at)
            wl_toplevels_tell()
        } else if opcode == 4 {
            var active = false
            var n = wl_word(at) as int / 4
            // Activated is 2.
            for k in 0..n { active = active || wl_word(at + 4 + 4 * k) == 2 }
            if active != p.active {
                p.active = active
                wl_toplevels_tell()
            }
        } else if opcode == 6 {
            wl_call(object, 7)
            p.app_id.deinit()
            var last = g_wl_programs.len() - 1
            for k in i..last { g_wl_programs[k] = g_wl_programs[k + 1] }
            frame_vec_truncate(&g_wl_programs, last)
            wl_toplevels_tell()
        }
        return true
    }
    return false
}

// What was there at the start is no news.
fn wl_toplevels_tell():void {
    if g_wl_sync == 0 { wl_push(-1, PLATFORM_NATIVE_EVENT_TOPLEVELS, 0, 0, 0) }
}

fn wl_toplevel_call(u32 id, bool close):bool {
    for i in 0..g_wl_programs.len() {
        if g_wl_programs[i].id != id { continue }
        if close { wl_call(id, 5) } else { wl_call1(id, 4, g_wl_seat) }
        wl_flush()
        return true
    }
    return false
}

fn wl_can_press():bool { return wl_ready() && g_wl_virtual_name != 0 && g_wl_seat != 0 }

// Presses and lets go a key with `mods`, PLATFORM_MOD_*, for whoever has the keyboard. `name`: the key's in XKB, such as v; `code`: the
// one of the kernel's input-event-codes.h that has it on most keyboards, by which some programs go.
fn wl_press_key(string name, int code, int mods):bool {
    if !wl_can_press() { return false }
    // A keymap of this one key, and the numbers of the modifiers every keymap has.
    var text = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer text.deinit()
    push_text(&text, 'xkb_keymap { xkb_keycodes { minimum = 8; maximum = 255; <K> = ')
    [u8; 3] digits = [((code + 8) / 100 % 10 + 48) as u8, ((code + 8) / 10 % 10 + 48) as u8, ((code + 8) % 10 + 48) as u8]
    for i in 0..3 { text.push(digits[i]) }
    push_text(&text, '; }; xkb_types { include "complete" }; xkb_compatibility { include "complete" }; xkb_symbols { key <K> { [ ')
    push_text(&text, name)
    push_text(&text, ' ] }; }; };')
    text.push(0)
    var (fd, base) = wl_shared(text.len())
    if fd < 0 { return false }
    libc.memcpy(base, &text[0] as anyptr, text.len() as u64)
    wl_c_munmap(base, text.len() as u64)
    if g_wl_virtual == 0 { g_wl_virtual = wl_bind_global(g_wl_virtual_name, 'zwp_virtual_keyboard_manager_v1', 1) }
    var keyboard = wl_new_id()
    wl_call2(g_wl_virtual, 0, g_wl_seat, keyboard)
    wl_flush()
    wl_begin(keyboard, 0, 0)
    wl_put(1)
    wl_put(text.len() as u32)
    wl_end()
    wl_send(fd)
    libc.close(fd)
    // Shift 1, Control 4, Alt 8 (Mod1), Super 64 (Mod4).
    u32 held = 0
    if (mods & PLATFORM_MOD_SHIFT) != 0 { held = held | 1 }
    if (mods & PLATFORM_MOD_CTRL) != 0 { held = held | 4 }
    if (mods & PLATFORM_MOD_ALT) != 0 { held = held | 8 }
    if (mods & PLATFORM_MOD_CMD) != 0 { held = held | 64 }
    wl_call4(keyboard, 2, held, 0, 0, 0)
    for down in 0..2 {
        wl_begin(keyboard, 1, 0)
        wl_put(0)
        wl_put(code as u32)
        wl_put((1 - down) as u32)
        wl_end()
        wl_roundtrip()
    }
    wl_call4(keyboard, 2, 0, 0, 0, 0)
    wl_call(keyboard, 3)
    wl_roundtrip()
    return true
}
