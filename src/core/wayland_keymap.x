#!target linux
mod core

// What the keys type, from the text of the XKB keymap the compositor sends (wl_keyboard.keymap): the symbol of each key at
// four levels (plain, Shift, AltGr, both) of the first two layouts. A symbol is a character, or WL_NAMED and a KEY_*.
// Characters named by neither themselves, their code point nor ASCII's and Latin-1's names are not known yet; dead keys and
// Compose are not done.

const WL_KEYS = 256
const WL_NAMED = 0x1000000
[u32; 2048] g_wl_syms = []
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

// A symbol by its number, as libxkbcommon writes them since 1.9 (X11/keysymdef.h).
fn wl_keysym(u32 sym):u32 {
    if sym >= 0x1000000 { return sym - 0x1000000 }
    if sym < 0x100 || sym == 0x20AC { return sym }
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
    return 0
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
    if n == 8 && t.has(from, 'EuroSign') { return 0x20AC }
    if n == 9 && t.has(from, 'KP_Divide') { return 47 }
    if n == 11 && t.has(from, 'KP_Multiply') { return 42 }
    if n == 11 && t.has(from, 'KP_Subtract') { return 45 }
    if n == 6 && t.has(from, 'KP_Add') { return 43 }
    if n == 10 && t.has(from, 'KP_Decimal') { return 46 }
    var code = wl_name_in(t, from, to, WL_NAMES_20, 0x20)
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_3A, 0x3A) }
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_5B, 0x5B) }
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_7B, 0x7B) }
    if code == 0 { code = wl_name_in(t, from, to, WL_NAMES_A0, 0xA0) }
    return code
}

fn wl_keymap_read(anyptr base, int len):void {
    var k = 0
    for k < 2048 {
        g_wl_syms[k] = 0
        k += 1
    }
    k = 0
    for k < WL_KEYS {
        g_wl_key_names[k] = 0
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
            for layout < 2 && t.past('[', end) {
                // Of symbols[1]= [ .. ] and actions[1]= [ .. ] this was the layout's number; type[1] has only that.
                var symbols = t.has(t.at - 8, 'symbols[')
                var before = t.byte(t.at - 2)
                if symbols || t.has(t.at - 8, 'actions[') { t.past('[', end) }
                if symbols || before < 97 || before > 122 {
                    wl_keymap_level_row(&t, code * 8 + layout * 4, end)
                    layout += 1
                }
            }
            // One layout only: the same on the second.
            if layout == 1 {
                k = 0
                for k < 4 {
                    g_wl_syms[code * 8 + 4 + k] = g_wl_syms[code * 8 + k]
                    k += 1
                }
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
                g_wl_syms[row + level] = wl_symbol(t, from, t.at)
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
fn wl_key_symbol(int code, u32 mods, int layout):u32 {
    if code < 0 || code >= WL_KEYS { return 0 }
    if layout > 1 { layout = 1 }
    var row = code * 8 + layout * 4
    var plain = g_wl_syms[row]
    var shifted = g_wl_syms[row + 1]
    var shift = (mods & WL_MOD_SHIFT) != 0
    var letter = plain != shifted && ((plain >= 97 && plain <= 122) || (plain >= 0xE0 && plain <= 0xFE)) && plain - 32 == shifted
    if letter && (mods & WL_MOD_LOCK) != 0 { shift = !shift }
    // The number pad: its digits are the second level, which Num Lock chooses.
    if plain >= WL_NAMED && shifted >= 46 && shifted <= 57 && (mods & WL_MOD_NUM) != 0 { shift = !shift }
    var level = 0
    if shift { level = 1 }
    if (mods & WL_MOD_LEVEL3) != 0 && g_wl_syms[row + 2] != 0 { level += 2 }
    var found = g_wl_syms[row + level]
    if found == 0 && level > 0 { found = g_wl_syms[row + level - 1] }
    if found == 0 { found = plain }
    return found
}
