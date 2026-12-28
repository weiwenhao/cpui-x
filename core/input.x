mod core

import allocator as ac

// Port of crates/cpui/src/input.rs (Key, Mods, KeyCode, Shortcut parse/builders).
// Key/Mods/Shortcut are public pieces of the input module; Input/Pinch follow.

pub const KEY_BACKSPACE = 0
pub const KEY_DELETE = 1
pub const KEY_INSERT = 2
pub const KEY_LEFT = 3
pub const KEY_RIGHT = 4
pub const KEY_UP = 5
pub const KEY_DOWN = 6
pub const KEY_WORD_LEFT = 7
pub const KEY_WORD_RIGHT = 8
pub const KEY_SELECT_ALL = 9
pub const KEY_COPY = 10
pub const KEY_CUT = 11
pub const KEY_UNDO = 12
pub const KEY_REDO = 13
pub const KEY_HOME = 14
pub const KEY_END = 15
pub const KEY_ENTER = 16
pub const KEY_TAB = 17
pub const KEY_SPACE = 18
pub const KEY_ESCAPE = 19
pub const KEY_PAGE_UP = 20
pub const KEY_PAGE_DOWN = 21
pub const KEY_F1 = 22
pub const KEY_F2 = 23
pub const KEY_F3 = 24
pub const KEY_F4 = 25
pub const KEY_F5 = 26
pub const KEY_F6 = 27
pub const KEY_F7 = 28
pub const KEY_F8 = 29
pub const KEY_F9 = 30
pub const KEY_F10 = 31
pub const KEY_F11 = 32
pub const KEY_F12 = 33

fn input_lower(u8 b):u8 { if b >= 65 && b <= 90 { return (b + 32) as u8 }; return b }
fn input_eq_ci(string s, int start, int end, string known):bool {
    if end - start != known.len() { return false }
    var i = 0
    for i < known.len() {
        if input_lower(s[start + i]) != input_lower(known[i]) { return false }
        i += 1
    }
    return true
}
fn input_trim_bounds(string s, ptr<int> out_start, ptr<int> out_end) {
    var a = 0
    var b = s.len()
    for a < b {
        var c = s[a]
        if c != 32 && c != 9 && c != 10 && c != 13 { break }
        a += 1
    }
    for b > a {
        var c = s[b - 1]
        if c != 32 && c != 9 && c != 10 && c != 13 { break }
        b -= 1
    }
    *out_start = a
    *out_end = b
}

// Key::named: the table from KEY_NAMES in CPUI input.rs.
pub fn key_named(string name):int {
    var s = 0
    var e = 0
    input_trim_bounds(name, &s, &e)
    if input_eq_ci(name, s, e, 'backspace') { return KEY_BACKSPACE }
    if input_eq_ci(name, s, e, 'delete') { return KEY_DELETE }
    if input_eq_ci(name, s, e, 'insert') { return KEY_INSERT }
    if input_eq_ci(name, s, e, 'left') { return KEY_LEFT }
    if input_eq_ci(name, s, e, 'right') { return KEY_RIGHT }
    if input_eq_ci(name, s, e, 'up') { return KEY_UP }
    if input_eq_ci(name, s, e, 'down') { return KEY_DOWN }
    if input_eq_ci(name, s, e, 'home') { return KEY_HOME }
    if input_eq_ci(name, s, e, 'end') { return KEY_END }
    if input_eq_ci(name, s, e, 'enter') || input_eq_ci(name, s, e, 'return') { return KEY_ENTER }
    if input_eq_ci(name, s, e, 'tab') { return KEY_TAB }
    if input_eq_ci(name, s, e, 'space') { return KEY_SPACE }
    if input_eq_ci(name, s, e, 'escape') || input_eq_ci(name, s, e, 'esc') { return KEY_ESCAPE }
    if input_eq_ci(name, s, e, 'pageup') { return KEY_PAGE_UP }
    if input_eq_ci(name, s, e, 'pagedown') { return KEY_PAGE_DOWN }
    if input_eq_ci(name, s, e, 'f1') { return KEY_F1 }
    if input_eq_ci(name, s, e, 'f2') { return KEY_F2 }
    if input_eq_ci(name, s, e, 'f3') { return KEY_F3 }
    if input_eq_ci(name, s, e, 'f4') { return KEY_F4 }
    if input_eq_ci(name, s, e, 'f5') { return KEY_F5 }
    if input_eq_ci(name, s, e, 'f6') { return KEY_F6 }
    if input_eq_ci(name, s, e, 'f7') { return KEY_F7 }
    if input_eq_ci(name, s, e, 'f8') { return KEY_F8 }
    if input_eq_ci(name, s, e, 'f9') { return KEY_F9 }
    if input_eq_ci(name, s, e, 'f10') { return KEY_F10 }
    if input_eq_ci(name, s, e, 'f11') { return KEY_F11 }
    if input_eq_ci(name, s, e, 'f12') { return KEY_F12 }
    return -1
}

pub type mods_t = struct {
    bool cmd
    bool ctrl
    bool alt
    bool shift
}
pub fn mods_t.command(self, bool is_apple):bool { if is_apple { return self.cmd }; return self.ctrl }
fn mods_t.with_command(self, bool is_apple):mods_t {
    var m = self
    if is_apple { m.cmd = true } else { m.ctrl = true }
    return m
}

pub type keycode_t = struct {
    int kind
    int named
    int ch
}
pub fn keycode_char(int ch):keycode_t {
    var c = ch
    if c >= 65 && c <= 90 { c += 32 }
    return keycode_t{kind: 0, ch: c}
}
pub fn keycode_named(int key):keycode_t { return keycode_t{kind: 1, named: key} }

pub type shortcut_t = struct {
    mods_t mods
    keycode_t key
}

pub fn shortcut_new(keycode_t key):shortcut_t { return shortcut_t{key: key} }
pub fn shortcut_new_key(int key):shortcut_t { return shortcut_t{key: keycode_named(key)} }
pub fn shortcut_command(keycode_t key, bool is_apple):shortcut_t {
    var m = mods_t{}
    m = m.with_command(is_apple)
    return shortcut_t{mods: m, key: key}
}
pub fn shortcut_starts_with(keycode_t key):shortcut_t { return shortcut_t{key: key} }

pub fn shortcut_t.shift(self):shortcut_t { var s = self; s.mods.shift = true; return s }
pub fn shortcut_t.alt(self):shortcut_t { var s = self; s.mods.alt = true; return s }
pub fn shortcut_t.ctrl(self):shortcut_t { var s = self; s.mods.ctrl = true; return s }

pub type shortcut_option_t = struct {
    bool ok
    shortcut_t value
}

fn input_split_key(string text, int start, int end):keycode_t {
    if end - start == 1 {
        var c = text[start]
        if c == 32 || c == 9 || c == 10 || c == 13 { return keycode_t{} }
        return keycode_char(c as int)
    }
    var s = 0
    var e = 0
    // Compare the complete slice; key_named accepts a string only, so match manually by table.
    if input_eq_ci(text, start, end, 'backspace') { return keycode_named(KEY_BACKSPACE) }
    if input_eq_ci(text, start, end, 'delete') { return keycode_named(KEY_DELETE) }
    if input_eq_ci(text, start, end, 'insert') { return keycode_named(KEY_INSERT) }
    if input_eq_ci(text, start, end, 'left') { return keycode_named(KEY_LEFT) }
    if input_eq_ci(text, start, end, 'right') { return keycode_named(KEY_RIGHT) }
    if input_eq_ci(text, start, end, 'up') { return keycode_named(KEY_UP) }
    if input_eq_ci(text, start, end, 'down') { return keycode_named(KEY_DOWN) }
    if input_eq_ci(text, start, end, 'home') { return keycode_named(KEY_HOME) }
    if input_eq_ci(text, start, end, 'end') { return keycode_named(KEY_END) }
    if input_eq_ci(text, start, end, 'enter') || input_eq_ci(text, start, end, 'return') { return keycode_named(KEY_ENTER) }
    if input_eq_ci(text, start, end, 'tab') { return keycode_named(KEY_TAB) }
    if input_eq_ci(text, start, end, 'space') { return keycode_named(KEY_SPACE) }
    if input_eq_ci(text, start, end, 'escape') || input_eq_ci(text, start, end, 'esc') { return keycode_named(KEY_ESCAPE) }
    if input_eq_ci(text, start, end, 'pageup') { return keycode_named(KEY_PAGE_UP) }
    if input_eq_ci(text, start, end, 'pagedown') { return keycode_named(KEY_PAGE_DOWN) }
    if input_eq_ci(text, start, end, 'f1') { return keycode_named(KEY_F1) }
    if input_eq_ci(text, start, end, 'f2') { return keycode_named(KEY_F2) }
    if input_eq_ci(text, start, end, 'f3') { return keycode_named(KEY_F3) }
    if input_eq_ci(text, start, end, 'f4') { return keycode_named(KEY_F4) }
    if input_eq_ci(text, start, end, 'f5') { return keycode_named(KEY_F5) }
    if input_eq_ci(text, start, end, 'f6') { return keycode_named(KEY_F6) }
    if input_eq_ci(text, start, end, 'f7') { return keycode_named(KEY_F7) }
    if input_eq_ci(text, start, end, 'f8') { return keycode_named(KEY_F8) }
    if input_eq_ci(text, start, end, 'f9') { return keycode_named(KEY_F9) }
    if input_eq_ci(text, start, end, 'f10') { return keycode_named(KEY_F10) }
    if input_eq_ci(text, start, end, 'f11') { return keycode_named(KEY_F11) }
    if input_eq_ci(text, start, end, 'f12') { return keycode_named(KEY_F12) }
    return keycode_t{}
}

pub fn shortcut_parse(string text, bool is_apple):shortcut_option_t {
    var start = 0
    var end = 0
    input_trim_bounds(text, &start, &end)
    var mods_end = start
    var key_start = start
    var key_end = end
    if end - start == 1 && text[start] == 45 {
        mods_end = start
        key_start = start
        key_end = end
    } else if end - start >= 2 && text[end - 1] == 45 && text[end - 2] == 45 {
        mods_end = end - 2
        key_start = end - 1
        key_end = end
    } else {
        var last = -1
        var i = start
        for i < end {
            if text[i] == 45 { last = i }
            i += 1
        }
        if last >= 0 {
            mods_end = last
            key_start = last + 1
            key_end = end
        } else {
            mods_end = start
            key_start = start
            key_end = end
        }
    }
    var key = input_split_key(text, key_start, key_end)
    if key.kind == 0 && key.ch == 0 { return shortcut_option_t{ok: false} }
    var s = shortcut_t{key: key}
    // Parse modifier names split by '-', ignoring empty tokens.
    var pos = start
    for pos < mods_end {
        var next = pos
        for next < mods_end {
            if text[next] == 45 { break }
            next += 1
        }
        if next > pos {
            if input_eq_ci(text, pos, next, 'mod') { s.mods = s.mods.with_command(is_apple) } else if input_eq_ci(text, pos, next, 'cmd') { s.mods.cmd = true } else if input_eq_ci(text, pos, next, 'ctrl') { s.mods.ctrl = true } else if input_eq_ci(text, pos, next, 'alt') { s.mods.alt = true } else if input_eq_ci(text, pos, next, 'shift') { s.mods.shift = true } else { return shortcut_option_t{ok: false} }
        }
        pos = next + 1
    }
    return shortcut_option_t{ok: true, value: s}
}

// KEY_NAMES' first name of a named key, '' for one without.
fn input_key_name(int key):string {
    if key == KEY_BACKSPACE { return 'backspace' }
    if key == KEY_DELETE { return 'delete' }
    if key == KEY_INSERT { return 'insert' }
    if key == KEY_LEFT { return 'left' }
    if key == KEY_RIGHT { return 'right' }
    if key == KEY_UP { return 'up' }
    if key == KEY_DOWN { return 'down' }
    if key == KEY_HOME { return 'home' }
    if key == KEY_END { return 'end' }
    if key == KEY_ENTER { return 'enter' }
    if key == KEY_TAB { return 'tab' }
    if key == KEY_SPACE { return 'space' }
    if key == KEY_ESCAPE { return 'escape' }
    if key == KEY_PAGE_UP { return 'pageup' }
    if key == KEY_PAGE_DOWN { return 'pagedown' }
    if key == KEY_F1 { return 'f1' }
    if key == KEY_F2 { return 'f2' }
    if key == KEY_F3 { return 'f3' }
    if key == KEY_F4 { return 'f4' }
    if key == KEY_F5 { return 'f5' }
    if key == KEY_F6 { return 'f6' }
    if key == KEY_F7 { return 'f7' }
    if key == KEY_F8 { return 'f8' }
    if key == KEY_F9 { return 'f9' }
    if key == KEY_F10 { return 'f10' }
    if key == KEY_F11 { return 'f11' }
    if key == KEY_F12 { return 'f12' }
    return ''
}

fn input_push_str(ptr<vec<u8>> out, string s):void {
    var i = 0
    for i < s.len() {
        out.push(s[i])
        i += 1
    }
}

// Shortcut::to_text: the shortcut as shortcut_parse reads it, such as `mod-shift-s`; none for a key
// without a name.
pub fn shortcut_t.to_text(self, bool is_apple):(bool, string) {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var key = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if self.key.kind == 0 {
        var c = self.key.ch
        // A whitespace character has no name.
        if c == 32 || c == 9 || c == 10 || c == 13 || c == 0 {
            out.deinit()
            key.deinit()
            return (false, '')
        }
        // Lowercase, as parsing makes it.
        if c >= 65 && c <= 90 { c += 32 }
        if c < 128 {
            key.push(c as u8)
        } else if c < 2048 {
            key.push((192 | (c >> 6)) as u8)
            key.push((128 | (c & 63)) as u8)
        } else if c < 65536 {
            key.push((224 | (c >> 12)) as u8)
            key.push((128 | ((c >> 6) & 63)) as u8)
            key.push((128 | (c & 63)) as u8)
        } else {
            key.push((240 | (c >> 18)) as u8)
            key.push((128 | ((c >> 12) & 63)) as u8)
            key.push((128 | ((c >> 6) & 63)) as u8)
            key.push((128 | (c & 63)) as u8)
        }
    } else {
        var name = input_key_name(self.key.named)
        if name.len() == 0 {
            out.deinit()
            key.deinit()
            return (false, '')
        }
        input_push_str(&key, name)
    }
    var cmd = self.mods.cmd
    var ctrl = self.mods.ctrl
    if is_apple { cmd = false } else { ctrl = false }
    if self.mods.command(is_apple) { input_push_str(&out, 'mod-') }
    if cmd { input_push_str(&out, 'cmd-') }
    if ctrl { input_push_str(&out, 'ctrl-') }
    if self.mods.alt { input_push_str(&out, 'alt-') }
    if self.mods.shift { input_push_str(&out, 'shift-') }
    var i = 0
    for i < key.len() {
        out.push(key[i])
        i += 1
    }
    key.deinit()
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return (true, text)
}

pub fn shortcut_t.available(self, bool is_apple):bool {
    return is_apple || !self.mods.cmd
}
pub fn shortcut_t.editing(self, bool is_apple):int {
    var cmd = self.mods.cmd
    var ctrl = self.mods.ctrl
    var alt = self.mods.alt
    var shift = self.mods.shift
    var command = self.mods.command(is_apple)
    var word = ctrl
    if is_apple { word = alt }
    if self.key.kind == 0 {
        var ch = self.key.ch
        if ch == 97 && command { return KEY_SELECT_ALL }
        if ch == 99 && command { return KEY_COPY }
        if ch == 120 && command { return KEY_CUT }
        if ch == 122 && command && shift { return KEY_REDO }
        if ch == 122 && command { return KEY_UNDO }
        if ch == 121 && command && !is_apple { return KEY_REDO }
        return -1
    }
    var key = self.key.named
    if key == KEY_INSERT && !is_apple && ctrl && !shift { return KEY_COPY }
    if key == KEY_DELETE && !is_apple && shift && !ctrl { return KEY_CUT }
    if key == KEY_LEFT && is_apple && cmd { return KEY_HOME }
    if key == KEY_RIGHT && is_apple && cmd { return KEY_END }
    if key == KEY_LEFT && word { return KEY_WORD_LEFT }
    if key == KEY_RIGHT && word { return KEY_WORD_RIGHT }
    if key == KEY_SPACE && command { return -1 }
    return key
}
pub fn shortcut_t.pastes(self, bool is_apple):bool {
    if self.key.kind == 0 { return self.key.ch == 118 && self.mods.command(is_apple) }
    if self.key.named == KEY_INSERT { return !is_apple && self.mods.shift && !self.mods.ctrl }
    return false
}
pub fn shortcut_t.types_text(self, bool is_apple):bool {
    if self.pastes(is_apple) { return true }
    if self.key.kind == 0 {
        if self.mods.cmd || self.mods.ctrl { return false }
        if is_apple { return true }
        return !self.mods.alt
    }
    return false
}

pub type pinch_t = struct {
    f32 factor
    f32 center_x
    f32 center_y
}
pub type pinch_option_t = struct {
    bool has
    pinch_t value
}

// Input::pinch_by: keep the previous factor, ignore non-finite/non-positive factors.
pub fn input_pinch_by(bool has, pinch_t old, f32 factor, f32 center_x, f32 center_y):pinch_option_t {
    var d = factor - factor
    var finite = d == (0.0 as f32)
    if !finite || factor <= (0.0 as f32) { return pinch_option_t{has: has, value: old} }
    f32 base = 1.0 as f32
    if has { base = old.factor }
    var p = pinch_t{factor: base * factor, center_x: center_x, center_y: center_y}
    return pinch_option_t{has: true, value: p}
}

// Port of KeySet: a u64 bitmask of editing keys, bit 63 for text.
fn input_keyset_of(int key):u64 { return (1 as u64) << (key as u64) }
pub fn keyset_activate():u64 {
    return input_keyset_of(KEY_SPACE) | input_keyset_of(KEY_ENTER)
}
pub fn keyset_editing():u64 {
    var b = input_keyset_of(KEY_BACKSPACE) | input_keyset_of(KEY_DELETE) | input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_WORD_LEFT) | input_keyset_of(KEY_WORD_RIGHT) | input_keyset_of(KEY_SELECT_ALL) | input_keyset_of(KEY_COPY) | input_keyset_of(KEY_CUT) | input_keyset_of(KEY_UNDO) | input_keyset_of(KEY_REDO) | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END) | input_keyset_of(KEY_ENTER) | input_keyset_of(KEY_SPACE)
    return b | (1 as u64 << 63)
}
pub fn keyset_union(u64 a, u64 b):u64 { return a | b }
pub fn keyset_contains(u64 ks, int key):bool { return (ks & input_keyset_of(key)) != 0 }
pub fn keyset_claims_text(u64 ks):bool { return (ks & (1 as u64 << 63)) != 0 }
pub fn keyset_covers(u64 ks, shortcut_t shortcut, bool is_apple):bool {
    var k = shortcut.editing(is_apple)
    if k >= 0 && keyset_contains(ks, k) { return true }
    return keyset_claims_text(ks) && shortcut.types_text(is_apple)
}

// CursorIcon variants from input.rs (tag order).
pub const CURSOR_DEFAULT = 0
pub const CURSOR_POINTER = 1
pub const CURSOR_TEXT = 2
pub const CURSOR_VERTICAL_TEXT = 3
pub const CURSOR_GRAB = 4
pub const CURSOR_GRABBING = 5
pub const CURSOR_RESIZE_HORIZONTAL = 6
pub const CURSOR_RESIZE_VERTICAL = 7
pub const CURSOR_RESIZE_NWSE = 8
pub const CURSOR_RESIZE_NESW = 9
pub const CURSOR_RESIZE_COLUMN = 10
pub const CURSOR_RESIZE_ROW = 11
pub const CURSOR_MOVE = 12
pub const CURSOR_ALL_SCROLL = 13
pub const CURSOR_CROSSHAIR = 14
pub const CURSOR_CELL = 15
pub const CURSOR_PROGRESS = 16
pub const CURSOR_WAIT = 17
pub const CURSOR_COPY = 18
pub const CURSOR_ALIAS = 19
pub const CURSOR_CONTEXT_MENU = 20
pub const CURSOR_HELP = 21
pub const CURSOR_ZOOM_IN = 22
pub const CURSOR_ZOOM_OUT = 23
pub const CURSOR_NOT_ALLOWED = 24
