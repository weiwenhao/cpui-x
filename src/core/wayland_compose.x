#!target linux
mod core

import allocator as ac
import libc

// Dead keys and the Compose key: characters typed with several keys, after the user's or the system's Compose file, as
// libxkbcommon has them (src/compose). The files are read with each key of a sequence: they come from the system's cache, and
// nothing of them stays in memory.

pub const WL_COMPOSE_NONE = 0
pub const WL_COMPOSE_WAITS = 1
pub const WL_COMPOSE_DONE = 2
pub const WL_COMPOSE_FAILED = 3

// MAX_LHS_LEN and MAX_INCLUDE_DEPTH of libxkbcommon.
const WL_COMPOSE_KEYS = 10
const WL_COMPOSE_DEPTH = 5
const WL_LOCALE_FOLDER = '/usr/share/X11/locale'

type wl_path_t = struct {
    [u8; 1024] bytes
    int len
}

[u32; 10] g_wl_compose_keys = []
int g_wl_compose_count = 0
// What the last fitting line of the files says: there is more to come, or this is typed.
int g_wl_compose_state = WL_COMPOSE_NONE
[u8; 256] g_wl_compose_text = []
int g_wl_compose_len = 0
// Where the line has no text, the name of a character.
u32 g_wl_compose_symbol = 0

// The key `symbol`: whether it begins, goes on with, ends or breaks a sequence; what it types is in g_wl_compose_text or
// g_wl_compose_symbol.
pub fn wl_compose(u32 symbol):int {
    if g_wl_compose_count == 0 && symbol < WL_DEAD { return WL_COMPOSE_NONE }
    g_wl_compose_keys[g_wl_compose_count] = symbol
    g_wl_compose_count += 1
    g_wl_compose_state = WL_COMPOSE_FAILED
    // xkb_compose_table_new_from_locale
    if !wl_compose_from('XCOMPOSEFILE', '') && !wl_compose_from('XDG_CONFIG_HOME', '/XCompose') && !wl_compose_from('HOME', '/.config/XCompose') && !wl_compose_from('HOME', '/.XCompose') {
        wl_compose_of_locale(0)
    }
    if g_wl_compose_count == WL_COMPOSE_KEYS && g_wl_compose_state == WL_COMPOSE_WAITS { g_wl_compose_state = WL_COMPOSE_FAILED }
    if g_wl_compose_state != WL_COMPOSE_WAITS { g_wl_compose_count = 0 }
    return g_wl_compose_state
}

pub fn wl_compose_typed():string {
    return string.alloc(&ac.heap, &g_wl_compose_text[0] as anyptr, g_wl_compose_len)
}

fn wl_path_t.add(*self, anyptr text, int len):void {
    // The byte after it ends the path for open.
    if self.len + len >= 1024 { return }
    libc.memmove(&self.bytes[self.len] as anyptr, text, len as u64)
    self.len += len
}

fn wl_path_t.add_variable(*self, string name):bool {
    var value = libc.getenv(name.to_cstr())
    if value == null || libc.strlen(value) == 0 { return false }
    self.add(value as anyptr, libc.strlen(value) as int)
    return true
}

fn wl_compose_from(string variable, string rest):bool {
    var path = wl_path_t{}
    if !path.add_variable(variable) { return false }
    path.add(rest.ref(), rest.len())
    return wl_compose_file(&path, 0)
}

// The file as text to read; its length is 0 if it cannot be read.
fn wl_file_text(ptr<wl_path_t> path):wl_text_t {
    // O_CLOEXEC; SEEK_END; PROT_READ, MAP_PRIVATE
    var fd = libc.open(&path.bytes[0] as anyptr as libc.cstr, 524288, 0)
    if fd < 0 { return wl_text_t{} }
    var len = libc.lseek(fd, 0, 2) as int
    var text = wl_text_t{}
    if len > 0 {
        var map = wl_c_mmap(null, len as u64, 1, 2, fd, 0)
        var failed = -1
        if map as int != failed { text = wl_text_t{base: map as int, len: len} }
    }
    libc.close(fd)
    return text
}

// The file of the locale, which compose.dir names: "en_US.UTF-8/Compose: de_DE.UTF-8". One it does not have types as
// American English does; so do C and POSIX.
fn wl_compose_of_locale(int depth):void {
    var path = wl_path_t{}
    path.add(WL_LOCALE_FOLDER.ref(), WL_LOCALE_FOLDER.len())
    var folder = path
    path.add('/compose.dir'.ref(), 12)
    var list = wl_file_text(&path)
    var locale = native_font_locale()
    var name = wl_path_t{}
    var i = 0
    for i < locale.len() && locale[i] != 46 && locale[i] != 64 { i += 1 }
    name.add(locale.ref(), i)
    name.add('.UTF-8\n'.ref(), 7)
    if locale.len() > 0 { locale.deinit() }
    path = folder
    path.add('/en_US.UTF-8/Compose'.ref(), 20)
    var line = 0
    for line < list.len {
        var end = line
        for end < list.len && list.byte(end) != 10 { end += 1 }
        var at = end + 1 - name.len
        if list.byte(line) != 35 && at > line && list.byte(at - 1) <= 32 && libc.memcmp((list.base + at) as anyptr, &name.bytes[0] as anyptr, name.len as u64) == 0 {
            var to = line
            for list.byte(to) > 32 && list.byte(to) != 58 { to += 1 }
            path = folder
            path.add('/'.ref(), 1)
            path.add((list.base + line) as anyptr, to - line)
            break
        }
        line = end + 1
    }
    if list.len > 0 { wl_c_munmap(list.base as anyptr, list.len as u64) }
    wl_compose_file(&path, depth)
}

// Goes through a file for the keys pressed so far; the last line that fits counts. False if there is no such file.
fn wl_compose_file(ptr<wl_path_t> path, int depth):bool {
    var t = wl_text_t{}
    if depth < WL_COMPOSE_DEPTH { t = wl_file_text(path) }
    if t.len == 0 { return false }
    // The first key of the line before: many lines after each other begin with the same.
    var first = 0
    var first_len = 0
    var fits = false
    for t.at < t.len {
        for t.byte(t.at) == 32 || t.byte(t.at) == 9 { t.at += 1 }
        if t.byte(t.at) == 60 {
            var from = t.at + 1
            var to = from
            for to < t.len && t.byte(to) > 32 && t.byte(to) != 62 { to += 1 }
            if to - from != first_len || libc.memcmp((t.base + from) as anyptr, (t.base + first) as anyptr, first_len as u64) != 0 {
                first = from
                first_len = to - from
                fits = wl_symbol(&t, from, to) == g_wl_compose_keys[0]
            }
            t.at = to + 1
            if fits { wl_compose_line(&t) }
        } else if t.has(t.at, 'include') {
            t.at += 7
            wl_compose_include(&t, depth)
        }
        for t.at < t.len && t.byte(t.at) != 10 { t.at += 1 }
        t.at += 1
    }
    wl_c_munmap(t.base as anyptr, t.len as u64)
    return true
}

// The rest of a line whose first key fits: <key> <key> : "text" name
fn wl_compose_line(ptr<wl_text_t> t):void {
    var count = 1
    for true {
        for t.byte(t.at) == 32 || t.byte(t.at) == 9 { t.at += 1 }
        if t.byte(t.at) != 60 { break }
        var from = t.at + 1
        for t.at < t.len && t.byte(t.at) > 32 && t.byte(t.at) != 62 { t.at += 1 }
        if count < g_wl_compose_count && wl_symbol(t, from, t.at) != g_wl_compose_keys[count] { return }
        t.at += 1
        count += 1
    }
    if t.byte(t.at) != 58 || count < g_wl_compose_count { return }
    if count > g_wl_compose_count {
        g_wl_compose_state = WL_COMPOSE_WAITS
        return
    }
    t.at += 1
    for t.byte(t.at) == 32 || t.byte(t.at) == 9 { t.at += 1 }
    g_wl_compose_len = 0
    g_wl_compose_symbol = 0
    if t.byte(t.at) == 34 {
        t.at += 1
        for t.at < t.len && t.byte(t.at) != 34 && t.byte(t.at) != 10 && g_wl_compose_len < 256 {
            g_wl_compose_text[g_wl_compose_len] = wl_compose_byte(t)
            g_wl_compose_len += 1
        }
    } else {
        // Only the name of what it types.
        var from = t.at
        for t.byte(t.at) > 32 { t.at += 1 }
        g_wl_compose_symbol = wl_symbol(t, from, t.at)
    }
    g_wl_compose_state = WL_COMPOSE_DONE
}

// A byte of a string: itself, or \\ \" \n \123 \xAB.
fn wl_compose_byte(ptr<wl_text_t> t):u8 {
    var c = t.byte(t.at)
    t.at += 1
    if c != 92 { return c }
    c = t.byte(t.at)
    t.at += 1
    if c == 110 { return 10 }
    if c == 120 || c == 88 {
        var from = t.at
        for t.at < from + 2 && (wl_hex(t, t.at, t.at + 1) != 0 || t.byte(t.at) == 48) { t.at += 1 }
        return wl_hex(t, from, t.at) as u8
    }
    if c < 48 || c > 55 { return c }
    var v = c as int - 48
    var digits = 1
    for digits < 3 && t.byte(t.at) >= 48 && t.byte(t.at) <= 55 {
        v = v * 8 + t.byte(t.at) as int - 48
        t.at += 1
        digits += 1
    }
    return v as u8
}

// include "path": %L is the file of the locale, %H the home folder, %S the folder of the system's files.
fn wl_compose_include(ptr<wl_text_t> t, int depth):void {
    for t.byte(t.at) == 32 || t.byte(t.at) == 9 { t.at += 1 }
    if t.byte(t.at) != 34 { return }
    t.at += 1
    var path = wl_path_t{}
    for t.at < t.len && t.byte(t.at) != 34 && t.byte(t.at) != 10 {
        if t.byte(t.at) == 37 {
            t.at += 1
            var c = t.byte(t.at)
            if c == 76 {
                if depth + 1 < WL_COMPOSE_DEPTH { wl_compose_of_locale(depth + 1) }
                return
            }
            if c == 72 { path.add_variable('HOME') }
            if c == 83 { path.add(WL_LOCALE_FOLDER.ref(), WL_LOCALE_FOLDER.len()) }
            if c == 37 { path.add('%'.ref(), 1) }
        } else {
            path.add((t.base + t.at) as anyptr, 1)
        }
        t.at += 1
    }
    wl_compose_file(&path, depth + 1)
}
