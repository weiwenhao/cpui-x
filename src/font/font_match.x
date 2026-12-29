mod font

import allocator as ac

// Port of cpui-render/src/text/font/weight.rs (pure matching helpers),
// font/face.rs (style and named-instance selection), and the pure string
// helpers the font subsystem needs. Font parsing (skrifa) is replaced by
// metadata supplied by the native layer; see font/font_system.x.

pub fn font_match_bold_ratio():f32 { return (0.041666668 as f32) }
pub fn font_match_bold_step():f32 { return (300.0 as f32) }

pub fn font_match_clamp_weight(u16 weight):u16 {
    if weight < 100 { return 100 }
    if weight > 900 { return 900 }
    return weight
}

// FontWeights (u16) to the shift from regular passed to Face::open_at.
pub fn font_match_weight_shift(u16 weight):i16 {
    var w = font_match_clamp_weight(weight)
    return ((w as int) - 400) as i16
}

pub fn font_match_absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

// weight::embolden: widening that makes up the part of `wanted` not reached.
pub fn font_match_embolden(f32 wanted, f32 reached):f32 {
    var missing = wanted - reached
    if missing < 0.0 { missing = 0.0 }
    return missing / font_match_bold_step() * font_match_bold_ratio()
}

// Face::actual_style result tags.
pub type font_match_style_flags_t = struct {
    bool bold
    bool italic
}

// PostScript names share the family up to the first '-' (PingFangSC-Regular /
// PingFangSC-Semibold). Exact byte comparison, as in weight::system_instance.
pub fn font_match_postscript_family_equal(string a, string b):bool {
    var alen = a.len()
    var blen = b.len()
    for var i = 0; i < a.len(); i += 1 {
        if a[i] == 45 { alen = i; break }
    }
    for var i = 0; i < b.len(); i += 1 {
        if b[i] == 45 { blen = i; break }
    }
    if alen != blen { return false }
    for var i = 0; i < alen; i += 1 {
        if a[i] != b[i] { return false }
    }
    return true
}

// weight::system_instance's acceptance test for one named instance. `own` is
// the opened instance's weight (or 400 without a wght axis).
pub fn font_match_instance_consider(f32 own, f32 shift, string wanted_postscript, string instance_postscript, bool has_wght, f32 weight, bool has_best, f32 best_gained):bool {
    if !has_wght { return false }
    if !font_match_postscript_family_equal(wanted_postscript, instance_postscript) { return false }
    var wanted = own + shift
    var low = own
    if wanted < low { low = wanted }
    var high = own
    if wanted > high { high = wanted }
    if weight == own { return false }
    if weight < low || weight > high { return false }
    if has_best {
        var to_wanted = font_match_absf(wanted - weight)
        var to_reached = font_match_absf(shift - best_gained)
        if to_wanted >= to_reached { return false }
    }
    return true
}

// ---------------------------------------------------------------------------
// Small UTF-8/byte string helpers shared by font_candidates / font_system.
// Nax strings are immutable views; helpers allocate owned copies.

pub fn font_str_char(int b):string {
    if b < 0 || b > 255 { return '' }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    buf.push(b as u8)
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, 1)
    buf.deinit()
    return out
}

pub fn font_str_slice(string s, int start, int end):string {
    var a = start
    var b = end
    if a < 0 { a = 0 }
    if b > s.len() { b = s.len() }
    if b <= a { return '' }
    return string.alloc(&ac.heap, (s.ref() as int + a) as anyptr, b - a)
}

pub fn font_str_copy(string s):string {
    return font_str_slice(s, 0, s.len())
}

pub fn font_str_concat(string a, string b):string {
    var total = a.len() + b.len()
    if total == 0 { return '' }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < a.len(); i += 1 {
        buf.push(a[i])
    }
    for var i = 0; i < b.len(); i += 1 {
        buf.push(b[i])
    }
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, total)
    buf.deinit()
    return out
}

pub fn font_str_concat3(string a, string b, string c):string {
    var ab = font_str_concat(a, b)
    defer ab.deinit()
    return font_str_concat(ab, c)
}

// Trims ASCII whitespace (space, tab, LF, CR) at both ends, like str::trim.
pub fn font_str_trim(string s):string {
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
    if b <= a { return '' }
    return font_str_slice(s, a, b)
}

pub fn font_str_lower_ascii(string s):string {
    if s.len() == 0 { return '' }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < s.len(); i += 1 {
        var b = s[i]
        if b >= 65 && b <= 90 { b = (b + 32) as u8 }
        buf.push(b)
    }
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, s.len())
    buf.deinit()
    return out
}

pub fn font_str_index_of(string s, string needle, int start):int {
    if needle.len() == 0 { return start }
    if start < 0 { start = 0 }
    if needle.len() > s.len() { return -1 }
    var i = start
    for i + needle.len() <= s.len() {
        var same = true
        for var j = 0; j < needle.len(); j += 1 {
            if s[i + j] != needle[j] { same = false; break }
        }
        if same { return i }
        i += 1
    }
    return -1
}

pub fn font_str_contains_byte(string s, int b):bool {
    for var i = 0; i < s.len(); i += 1 {
        if (s[i] as int) == b { return true }
    }
    return false
}

pub fn font_str_starts_with(string s, string prefix):bool {
    if prefix.len() > s.len() { return false }
    for var i = 0; i < prefix.len(); i += 1 {
        if s[i] != prefix[i] { return false }
    }
    return true
}

pub fn font_str_ends_with(string s, string suffix):bool {
    if suffix.len() > s.len() { return false }
    var start = s.len() - suffix.len()
    for var i = 0; i < suffix.len(); i += 1 {
        if s[start + i] != suffix[i] { return false }
    }
    return true
}

pub fn font_str_join(string dir, string name, string sep):string {
    if dir.len() == 0 { return font_str_copy(name) }
    var last = dir[dir.len() - 1]
    if last == 47 || last == 92 { return font_str_concat(dir, name) }
    var with_sep = font_str_concat(dir, sep)
    defer with_sep.deinit()
    return font_str_concat(with_sep, name)
}

// Replaces the first occurrence of `from` with `to`; returns a copy when absent.
pub fn font_str_replace_first(string s, string from, string to):string {
    var at = font_str_index_of(s, from, 0)
    if at < 0 { return font_str_copy(s) }
    var prefix = font_str_slice(s, 0, at)
    var suffix = font_str_slice(s, at + from.len(), s.len())
    defer {
        prefix.deinit()
        suffix.deinit()
    }
    return font_str_concat3(prefix, to, suffix)
}

// ---------------------------------------------------------------------------
// Italic candidates (font.rs::italic_candidates, pure name generation).

// "DejaVuSans-Regular" -> "DejaVuSans-Italic"; "" when the stem has no Regular.
pub fn font_match_italic_regular_stem(string stem):string {
    if font_str_index_of(stem, 'Regular', 0) < 0 { return '' }
    return font_str_replace_first(stem, 'Regular', 'Italic')
}

// "Inter[wght]" -> "Inter-Italic[wght]"; "" when the stem has no axes.
pub fn font_match_italic_axes_stem(string stem):string {
    var at = font_str_index_of(stem, '[', 0)
    if at < 0 { return '' }
    var prefix = font_str_slice(stem, 0, at)
    var suffix = font_str_slice(stem, at, stem.len())
    defer {
        prefix.deinit()
        suffix.deinit()
    }
    return font_str_concat3(prefix, '-Italic', suffix)
}

// which: 0 "Italic", 1 "-Italic", 2 "-Oblique", 3 "i" (appended to the stem).
pub fn font_match_italic_suffix_stem(string stem, int which):string {
    if which == 0 { return font_str_concat(stem, 'Italic') }
    if which == 1 { return font_str_concat(stem, '-Italic') }
    if which == 2 { return font_str_concat(stem, '-Oblique') }
    if which == 3 { return font_str_concat(stem, 'i') }
    return ''
}

// PostScript name inside a .ttc collection: strip "-Regular" if present, then
// append "-Italic" ("Menlo-Regular" -> "Menlo-Italic").
pub fn font_match_italic_postscript(string postscript):string {
    if !font_str_ends_with(postscript, '-Regular') { return font_str_concat(postscript, '-Italic') }
    var base = font_str_slice(postscript, 0, postscript.len() - 8)
    defer base.deinit()
    return font_str_concat(base, '-Italic')
}
