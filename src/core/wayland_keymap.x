#!target linux
mod core

import allocator as ac

// What the keys type, from the text of the XKB keymap the compositor sends (wl_keyboard.keymap): the symbol of each key at
// four levels (plain, Shift, AltGr, both) of each layout. A symbol is a character, WL_NAMED and a KEY_*, or WL_DEAD and the
// number of a dead key or Compose (wayland_compose.x).

const WL_KEYS = 256
pub const WL_NAMED = 0x1000000
pub const WL_DEAD = 0x2000000
// XkbNumKbdGroups
const WL_LAYOUTS = 4
// Symbols of a key: WL_LAYOUTS of four.
const WL_ROW = 16
type wl_symbols_t = struct { [u32; 4096] at = [] }

// Made with the first keymap: a program without a window does not carry it.
ptr<wl_symbols_t> g_wl_syms = null
// How many levels each layout of a key has.
[u8; 1024] g_wl_levels = []
[u32; 256] g_wl_key_names = []

const WL_NAMES_20 = 'space exclam quotedbl numbersign dollar percent ampersand apostrophe parenleft parenright asterisk plus comma minus period slash'
const WL_NAMES_3A = 'colon semicolon less equal greater question at'
const WL_NAMES_5B = 'bracketleft backslash bracketright asciicircum underscore grave'
const WL_NAMES_7B = 'braceleft bar braceright asciitilde'
const WL_NAMES_A0 = 'nobreakspace exclamdown cent sterling currency yen brokenbar section diaeresis copyright ordfeminine guillemotleft notsign hyphen registered macron degree plusminus twosuperior threesuperior acute mu paragraph periodcentered cedilla onesuperior masculine guillemotright onequarter onehalf threequarters questiondown Agrave Aacute Acircumflex Atilde Adiaeresis Aring AE Ccedilla Egrave Eacute Ecircumflex Ediaeresis Igrave Iacute Icircumflex Idiaeresis ETH Ntilde Ograve Oacute Ocircumflex Otilde Odiaeresis multiply Oslash Ugrave Uacute Ucircumflex Udiaeresis Yacute THORN ssharp agrave aacute acircumflex atilde adiaeresis aring ae ccedilla egrave eacute ecircumflex ediaeresis igrave iacute icircumflex idiaeresis eth ntilde ograve oacute ocircumflex otilde odiaeresis division oslash ugrave uacute ucircumflex udiaeresis yacute thorn ydiaeresis'

type wl_text_t = struct {
    int base
    int len
    int at
}

fn wl_text_t.byte(*self, int at):u8 {
    if at < 0 || at >= self.len { return 0 }
    return *((self.base + at) as anyptr as ptr<u8>)
}

fn wl_text_t.has(*self, int at, string what):bool {
    var i = 0
    for i < what.len() {
        if self.byte(at + i) != what[i] { return false }
        i += 1
    }
    return true
}

// Goes past the next `what`; false, and nowhere, if there is none before `end`.
fn wl_text_t.past(*self, string what, int end):bool {
    var i = self.at
    var first = what[0]
    for i < end {
        if self.byte(i) == first && self.has(i, what) {
            self.at = i + what.len()
            return true
        }
        i += 1
    }
    return false
}

// <NAME>, up to four bytes, as a number; the text is after the `<`.
fn wl_text_t.key_name(*self):u32 {
    var name = 0 as u32
    for self.at < self.len {
        var c = self.byte(self.at)
        self.at += 1
        if c == 62 { break }
        name = (name << 8) | (c as u32)
    }
    return name
}

fn wl_name_in(ptr<wl_text_t> t, int from, int to, string names, u32 first):u32 {
    var word = 0
    var i = 0
    for i < names.len() {
        var end = i
        for end < names.len() && names[end] != 32 { end += 1 }
        if end - i == to - from {
            var k = 0
            for k < to - from && t.byte(from + k) == names[i + k] { k += 1 }
            if k == to - from { return first + (word as u32) }
        }
        word += 1
        i = end + 1
    }
    return 0
}

fn wl_hex(ptr<wl_text_t> t, int from, int to):u32 {
    var v = 0 as u32
    var i = from
    for i < to {
        var c = t.byte(i) as u32
        if c >= 48 && c <= 57 { c -= 48 } else if c >= 65 && c <= 70 { c -= 55 } else if c >= 97 && c <= 102 { c -= 87 } else { return 0 }
        v = v * 16 + c
        i += 1
    }
    return v
}

fn wl_named_symbol(ptr<wl_text_t> t, int from, int to):int {
    var n = to - from
    if n == 6 && t.has(from, 'Return') { return KEY_ENTER }
    if n == 8 && t.has(from, 'KP_Enter') { return KEY_ENTER }
    if n == 9 && t.has(from, 'BackSpace') { return KEY_BACKSPACE }
    if n == 3 && t.has(from, 'Tab') { return KEY_TAB }
    if n == 12 && t.has(from, 'ISO_Left_Tab') { return KEY_TAB }
    if n == 6 && t.has(from, 'Escape') { return KEY_ESCAPE }
    if t.has(from, 'KP_') && n > 4 {
        from += 3
        n -= 3
    }
    if n == 6 && t.has(from, 'Delete') { return KEY_DELETE }
    if n == 6 && t.has(from, 'Insert') { return KEY_INSERT }
    if n == 4 && t.has(from, 'Left') { return KEY_LEFT }
    if n == 5 && t.has(from, 'Right') { return KEY_RIGHT }
    if n == 2 && t.has(from, 'Up') { return KEY_UP }
    if n == 4 && t.has(from, 'Down') { return KEY_DOWN }
    if n == 4 && t.has(from, 'Home') { return KEY_HOME }
    if n == 3 && t.has(from, 'End') { return KEY_END }
    if n == 5 && t.has(from, 'Prior') { return KEY_PAGE_UP }
    if n == 4 && t.has(from, 'Next') { return KEY_PAGE_DOWN }
    if t.byte(from) == 70 && n >= 2 && n <= 3 {
        var f = t.byte(from + 1) as int - 48
        if n == 3 { f = f * 10 + (t.byte(from + 2) as int - 48) }
        if f >= 1 && f <= 12 { return KEY_F1 + f - 1 }
    }
    return -1
}

// A symbol by its number, as libxkbcommon writes them since 1.9 (xkbcommon-keysyms.h).
pub fn wl_keysym(u32 sym):u32 {
    if sym >= 0x1000020 && sym <= 0x110FFFF { return sym - 0x1000000 }
    if sym > 0xFFFF { return 0 }
    if sym < 0x100 { return sym }
    var key = -1
    if sym == 0xFF08 { key = KEY_BACKSPACE }
    if sym == 0xFF09 || sym == 0xFE20 { key = KEY_TAB }
    if sym == 0xFF0D || sym == 0xFF8D { key = KEY_ENTER }
    if sym == 0xFF1B { key = KEY_ESCAPE }
    if sym == 0xFFFF || sym == 0xFF9F { key = KEY_DELETE }
    if sym == 0xFF63 || sym == 0xFF9E { key = KEY_INSERT }
    if sym == 0xFF50 || sym == 0xFF95 { key = KEY_HOME }
    if sym == 0xFF51 || sym == 0xFF96 { key = KEY_LEFT }
    if sym == 0xFF52 || sym == 0xFF97 { key = KEY_UP }
    if sym == 0xFF53 || sym == 0xFF98 { key = KEY_RIGHT }
    if sym == 0xFF54 || sym == 0xFF99 { key = KEY_DOWN }
    if sym == 0xFF55 || sym == 0xFF9A { key = KEY_PAGE_UP }
    if sym == 0xFF56 || sym == 0xFF9B { key = KEY_PAGE_DOWN }
    if sym == 0xFF57 || sym == 0xFF9C { key = KEY_END }
    if sym >= 0xFFBE && sym <= 0xFFC9 { key = KEY_F1 + (sym - 0xFFBE) as int }
    if key >= 0 { return (WL_NAMED + key) as u32 }
    // The number pad's * + , - . / and digits.
    if sym >= 0xFFAA && sym <= 0xFFB9 { return sym - 0xFF80 }
    if sym == 0xFFBD { return 61 }
    var low = 0
    var high = WL_KEYSYMS
    for low < high {
        var middle = (low + high) / 2
        if (g_wl_keysyms[middle] >> 16) < sym { low = middle + 1 } else { high = middle }
    }
    if low < WL_KEYSYMS && (g_wl_keysyms[low] >> 16) == sym { return wl_keysym_at(low) }
    return 0
}

fn wl_keysym_at(int i):u32 {
    var both = g_wl_keysyms[i]
    if (both & 0xFFFF) == 0 { return WL_DEAD as u32 + (both >> 16) }
    return both & 0xFFFF
}

fn wl_symbol(ptr<wl_text_t> t, int from, int to):u32 {
    var n = to - from
    if n <= 0 { return 0 }
    if n == 1 { return t.byte(from) as u32 }
    if t.has(from, '0x') { return wl_keysym(wl_hex(t, from + 2, to)) }
    var named = wl_named_symbol(t, from, to)
    if named >= 0 { return (WL_NAMED + named) as u32 }
    var c = t.byte(from)
    if c == 85 && n >= 5 {
        var code = wl_hex(t, from + 1, to)
        if code != 0 { return code }
    }
    if n == 4 && t.has(from, 'KP_') { return t.byte(from + 3) as u32 }
    // The keys of music and screens, and the modifiers, which every keymap has.
    if t.has(from, 'XF86') || t.has(from, 'ISO_') || t.has(to - 2, '_L') || t.has(to - 2, '_R') { return 0 }
    if n == 8 && t.has(from, 'KP_Equal') { return 61 }
    if n == 9 && t.has(from, 'KP_Divide') { return 47 }
    if n == 11 && t.has(from, 'KP_Multiply') { return 42 }
    if n == 11 && t.has(from, 'KP_Subtract') { return 45 }
    if n == 6 && t.has(from, 'KP_Add') { return 43 }
    if n == 10 && t.has(from, 'KP_Decimal') { return 46 }
    if n == 12 && t.has(from, 'KP_Separator') { return 44 }
    var code = wl_name_in(t, from, to, WL_NAMES_20, 0x20)
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_3A, 0x3A) }
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_5B, 0x5B) }
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_7B, 0x7B) }
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_A0, 0xA0) }
    if code == 0 { code = wl_keysym_named(t, from, to) }
    return code
}

fn wl_keysym_named(ptr<wl_text_t> t, int from, int to):u32 {
    var low = 0
    var high = WL_KEYSYMS
    for low < high {
        var middle = (low + high) / 2
        var name = g_wl_keysym_starts[middle] as int
        var i = 0
        for from + i < to && t.byte(from + i) == WL_KEYSYM_NAMES[name + i] { i += 1 }
        // Each name ends with a space, which is before all that names have.
        var end = WL_KEYSYM_NAMES[name + i] == 32
        if from + i == to && end { return wl_keysym_at(g_wl_keysym_by_name[middle] as int) }
        if end || (from + i < to && WL_KEYSYM_NAMES[name + i] < t.byte(from + i)) { low = middle + 1 } else { high = middle }
    }
    return 0
}

pub fn wl_keymap_read(anyptr base, int len):void {
    if g_wl_syms == null { g_wl_syms = ac.new(wl_symbols_t{}) }
    var k = 0
    for k < WL_KEYS * WL_ROW {
        g_wl_syms.at[k] = 0
        k += 1
    }
    k = 0
    for k < WL_KEYS {
        g_wl_key_names[k] = 0
        k += 1
    }
    k = 0
    for k < WL_KEYS * WL_LAYOUTS {
        g_wl_levels[k] = 0
        k += 1
    }
    var t = wl_text_t{base: base as int, len: len}
    if !t.past('xkb_keycodes', len) { return }
    var codes = t.at
    if !t.past('xkb_types', len) { return }
    var codes_end = t.at
    t.at = codes
    // <NAME> = 24;
    for t.past('\t<', codes_end) {
        var name = t.key_name()
        for t.byte(t.at) == 32 || t.byte(t.at) == 61 { t.at += 1 }
        var code = 0
        for t.byte(t.at) >= 48 && t.byte(t.at) <= 57 {
            code = code * 10 + (t.byte(t.at) as int - 48)
            t.at += 1
        }
        if code > 0 && code < WL_KEYS { g_wl_key_names[code] = name }
    }
    if !t.past('xkb_symbols', len) { return }
    // key <AE01> { [ 1, exclam ] };  or  key <AE01> { type= "..", symbols[1]= [ 1, exclam ], symbols[2]= [ .. ] };
    for t.past('key <', len) {
        var name = t.key_name()
        var start = t.at
        if !t.past('};', len) { return }
        var end = t.at
        t.at = start
        var code = 0
        for code < WL_KEYS && g_wl_key_names[code] != name { code += 1 }
        if code < WL_KEYS && name != 0 {
            var layout = 0
            for layout < WL_LAYOUTS && t.past('[', end) {
                // Of symbols[1]= [ .. ] and actions[1]= [ .. ] this was the layout's number; type[1] has only that.
                var symbols = t.has(t.at - 8, 'symbols[')
                var before = t.byte(t.at - 2)
                if symbols || t.has(t.at - 8, 'actions[') { t.past('[', end) }
                if symbols || before < 97 || before > 122 {
                    wl_keymap_level_row(&t, code * WL_ROW + layout * 4, end)
                    layout += 1
                }
            }
            // A key with fewer layouts than there are begins again with its first (XkbWrapIntoRange).
            k = layout * 4
            for layout > 0 && k < WL_ROW {
                g_wl_syms.at[code * WL_ROW + k] = g_wl_syms.at[code * WL_ROW + k - layout * 4]
                g_wl_levels[code * WL_LAYOUTS + k / 4] = g_wl_levels[code * WL_LAYOUTS + k / 4 - layout]
                k += 1
            }
        }
        t.at = end
    }
}

fn wl_keymap_level_row(ptr<wl_text_t> t, int row, int end):void {
    var level = 0
    var from = -1
    for t.at < end {
        var c = t.byte(t.at)
        var stop = c == 93 || c == 44
        if stop || c == 32 {
            if from >= 0 && level < 4 {
                g_wl_syms.at[row + level] = wl_symbol(t, from, t.at)
                g_wl_levels[row / 4] = (level + 1) as u8
                from = -1
            }
            if c == 44 { level += 1 }
        } else if from < 0 {
            from = t.at
        }
        t.at += 1
        if c == 93 { return }
    }
}

const WL_MOD_SHIFT = 1
const WL_MOD_LOCK = 2
const WL_MOD_CTRL = 4
const WL_MOD_ALT = 8
const WL_MOD_NUM = 16
const WL_MOD_SUPER = 64
const WL_MOD_LEVEL3 = 128

// What the key of XKB code `code` is with the modifiers `mods` (wl_keyboard.modifiers' masks) in `layout`.
pub fn wl_key_symbol(int code, u32 mods, int layout):u32 {
    if g_wl_syms == null || code < 0 || code >= WL_KEYS || layout < 0 || layout >= WL_LAYOUTS { return 0 }
    var row = code * WL_ROW + layout * 4
    var plain = g_wl_syms.at[row]
    var shifted = g_wl_syms.at[row + 1]
    var shift = (mods & WL_MOD_SHIFT) != 0
    if (mods & WL_MOD_LOCK) != 0 && plain != shifted {
        var upper = text_edit_upper_cps(plain as int)
        if upper[0] == shifted as int { shift = !shift }
    }
    // The number pad: its digits are the second level, which Num Lock chooses.
    if plain >= WL_NAMED && shifted >= 46 && shifted <= 57 && (mods & WL_MOD_NUM) != 0 { shift = !shift }
    var levels = g_wl_levels[row / 4] as int
    var level = 0
    if shift && levels > 1 { level = 1 }
    if (mods & WL_MOD_LEVEL3) != 0 && levels > 2 { level += 2 }
    if level == 3 && levels == 3 { level = 2 }
    return g_wl_syms.at[row + level]
}
