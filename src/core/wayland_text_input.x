#!target linux
mod core

import allocator as ac
import cpui.src.render

// Input methods on Wayland (text-input-unstable-v3), as winit's wayland/seat/text_input: what is being composed, what is
// committed, and where the text is, for the window of the candidates.

u32 g_wl_text_manager = 0
u32 g_wl_text_input = 0
// The window the input method is for, and whether it was told that this one takes text, and where.
int g_wl_text_window = -1
bool g_wl_text_enabled = false
[i32; 4] g_wl_text_area = []
// What comes before `done`, and what is composed now.
string g_wl_next_preedit = ''
int g_wl_next_begin = -1
int g_wl_next_end = -1
string g_wl_next_commit = ''
string g_wl_preedit = ''
int g_wl_preedit_begin = -1
int g_wl_preedit_end = -1

fn wl_text_start():void {
    if g_wl_text_manager == 0 || g_wl_seat == 0 { return }
    g_wl_text_input = wl_new_id()
    wl_call2(g_wl_text_manager, 1, g_wl_text_input, g_wl_seat)
}

// Tells the input method whether the window takes text and where; only what changed.
fn wl_text_follow():void {
    if g_wl_text_input == 0 || g_wl_text_window < 0 { return }
    var w = &g_wl_windows[g_wl_text_window]
    if !w.ime {
        if g_wl_text_enabled { wl_text_off() }
        return
    }
    var same = g_wl_text_enabled
    var i = 0
    for i < 4 {
        if g_wl_text_area[i] != w.ime_area[i] { same = false }
        i += 1
    }
    if same { return }
    if !g_wl_text_enabled {
        g_wl_text_enabled = true
        wl_call(g_wl_text_input, 1)
        // No hint, the normal purpose.
        wl_call2(g_wl_text_input, 5, 0, 0)
    }
    g_wl_text_area = w.ime_area
    wl_call4(g_wl_text_input, 6, w.ime_area[0] as u32, w.ime_area[1] as u32, w.ime_area[2] as u32, w.ime_area[3] as u32)
    wl_call(g_wl_text_input, 7)
}

fn wl_text_off():void {
    g_wl_text_enabled = false
    wl_call(g_wl_text_input, 2)
    wl_call(g_wl_text_input, 7)
    wl_preedit_set('', -1, -1)
}

// `text` is taken.
fn wl_preedit_set(string text, int begin, int end):void {
    var had = g_wl_preedit.len() > 0
    if had { g_wl_preedit.deinit() }
    g_wl_preedit = text
    g_wl_preedit_begin = begin
    g_wl_preedit_end = end
    if (had || text.len() > 0) && g_wl_text_window >= 0 { wl_push(g_wl_text_window, PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0) }
}

// Not inside a character.
fn wl_preedit_offset(string text, u32 offset):int {
    var at = offset as i32 as int
    if at < 0 || at > text.len() { return -1 }
    if at < text.len() && (text[at] & 0xC0) == 0x80 { return -1 }
    return at
}

fn wl_text_event(int opcode, int at):void {
    if opcode == 0 {
        // Nothing is enabled at enter, whatever the window before had: that may have closed without a leave.
        g_wl_text_window = wl_window_of(wl_word(at))
        g_wl_text_enabled = false
        wl_text_follow()
    } else if opcode == 1 {
        wl_text_off()
        g_wl_text_window = -1
    } else if opcode == 2 {
        if g_wl_next_preedit.len() > 0 { g_wl_next_preedit.deinit() }
        g_wl_next_preedit = wl_string(at)
        var after = at + 4 + (wl_word(at) as int + 3) / 4 * 4
        g_wl_next_begin = wl_preedit_offset(g_wl_next_preedit, wl_word(after))
        g_wl_next_end = wl_preedit_offset(g_wl_next_preedit, wl_word(after + 4))
        if g_wl_next_end < 0 { g_wl_next_end = g_wl_next_begin }
    } else if opcode == 3 {
        if g_wl_next_commit.len() > 0 { g_wl_next_commit.deinit() }
        g_wl_next_commit = wl_string(at)
    } else if opcode == 5 {
        if g_wl_text_window < 0 { return }
        if g_wl_next_commit.len() > 0 {
            wl_preedit_set('', -1, -1)
            wl_type(g_wl_text_window, g_wl_next_commit.ref(), g_wl_next_commit.len())
            g_wl_next_commit.deinit()
            g_wl_next_commit = ''
        }
        wl_preedit_set(g_wl_next_preedit, g_wl_next_begin, g_wl_next_end)
        g_wl_next_preedit = ''
    }
}

// The characters of UTF-8, typed.
fn wl_type(int window, anyptr text, int len):void {
    var t = wl_text_t{base: text as int, len: len}
    for t.at < len {
        var c = t.byte(t.at) as u32
        var more = 0
        if c >= 0xF0 { more = 3; c = c & 7 } else if c >= 0xE0 { more = 2; c = c & 15 } else if c >= 0xC0 { more = 1; c = c & 31 }
        t.at += 1
        for more > 0 && t.at < len {
            c = (c << 6) | ((t.byte(t.at) as u32) & 63)
            t.at += 1
            more -= 1
        }
        wl_type_char(window, c)
    }
}

// A character as the CHAR events have it, in UTF-16.
fn wl_type_char(int window, u32 c):void {
    if c > 0xFFFF {
        var rest = c - 0x10000
        wl_push(window, PLATFORM_NATIVE_EVENT_CHAR, (0xD800 + (rest >> 10)) as i32, 1, 0)
        c = 0xDC00 + (rest & 0x3FF)
    }
    wl_push(window, PLATFORM_NATIVE_EVENT_CHAR, c as i32, 1, 0)
}

fn wl_text_allow(ptr<wl_window_t> w, bool allowed, bool has_area, render.rect_t area):void {
    w.ime = allowed
    if has_area { w.ime_area = [area.x as i32, area.y as i32, area.w as i32, area.h as i32] }
    if g_wl_text_window >= 0 && w.surface == g_wl_windows[g_wl_text_window].surface { wl_text_follow() }
}
