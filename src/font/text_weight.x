mod font

import allocator as ac

// Port of cpui-render/src/text/font/weight.rs name_prefix helper.
// Returns the lowercase shared sibling prefix length written to out, or -1.

fn weight_lower(u8 b):u8 { if b >= 65 && b <= 90 { return (b + 32) as u8 }; return b }

pub fn font_weight_name_prefix(string path, anyptr out, int cap):int {
    var base = 0
    var i = 0
    for i < path.len() {
        if path[i] == 47 || path[i] == 92 { base = i + 1 }
        i += 1
    }
    // The first SIBLING_PREFIX (3) characters, as UTF-8 bytes.
    var chars = 0
    var short = 0
    i = base
    for i < path.len() {
        if (path[i] & 0xC0) != 0x80 {
            if chars == 3 { break }
            chars += 1
        }
        i += 1
        short = i - base
    }
    if chars < 3 { return -1 }
    var dash = -1
    i = base
    for i < path.len() {
        if weight_lower(path[i]) == 45 { dash = i - base; break }
        i += 1
    }
    var outn = short
    if dash >= 0 && dash + 1 > short { outn = dash + 1 }
    if outn > cap { return -1 }
    var k = 0
    for k < outn {
        var p = (out as int + k) as anyptr as ptr<u8>
        *p = weight_lower(path[base + k])
        k += 1
    }
    return outn
}

// name_prefix as a string; '' when the name is too short.
pub fn font_weight_prefix(string path):string {
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, path.len() + 1)
    var n = font_weight_name_prefix(path, &buf[0] as anyptr, buf.len())
    var out = ''
    if n > 0 { out = string.alloc(&ac.heap, &buf[0] as anyptr, n) }
    buf.deinit()
    return out
}

// Path::parent: `path` up to its last separator ('' without one).
pub fn font_weight_parent(string path):string {
    var at = -1
    var i = 0
    for i < path.len() {
        if path[i] == 47 || path[i] == 92 { at = i }
        i += 1
    }
    if at < 0 { return '' }
    if at == 0 { return '/' }
    return string.alloc(&ac.heap, path.ref(), at)
}

// weight::sibling's test of a directory entry: a font file (ttf, otf, ttc or
// otc, any case) whose lowercase name starts with `prefix`.
pub fn font_weight_sibling_named(string name, string prefix):bool {
    var base = 0
    var i = 0
    for i < name.len() {
        if name[i] == 47 || name[i] == 92 { base = i + 1 }
        i += 1
    }
    var n = name.len() - base
    if prefix.len() == 0 || n < prefix.len() { return false }
    // Path::extension: after the last dot, not a leading one.
    var dot = -1
    i = base + 1
    for i < name.len() {
        if name[i] == 46 { dot = i }
        i += 1
    }
    if dot < 0 || name.len() - dot - 1 != 3 { return false }
    var e0 = weight_lower(name[dot + 1])
    var e1 = weight_lower(name[dot + 2])
    var e2 = weight_lower(name[dot + 3])
    var known = (e0 == 116 && e1 == 116 && e2 == 102) || (e0 == 111 && e1 == 116 && e2 == 102) || (e0 == 116 && e1 == 116 && e2 == 99) || (e0 == 111 && e1 == 116 && e2 == 99)
    if !known { return false }
    i = 0
    for i < prefix.len() {
        if weight_lower(name[base + i]) != prefix[i] { return false }
        i += 1
    }
    return true
}

const FONT_WEIGHT_NAMES = 9

// The file beside `path` that has `weight`, when both go by the usual names ('Sans-Regular.ttf', 'Sans-SemiBold.ttf');
// '' when they do not. It need not be there.
pub fn font_weight_named_file(string path, f32 weight):string {
    [string; 9] names = ['Thin', 'ExtraLight', 'Light', 'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']
    var dash = -1
    var dot = -1
    var i = 0
    for i < path.len() {
        if path[i] == 47 || path[i] == 92 { dash = -1 }
        if path[i] == 45 { dash = i }
        if path[i] == 46 { dot = i }
        i += 1
    }
    if dash < 0 || dot < dash { return '' }
    var own = font_str_slice(path, dash + 1, dot)
    var step = -1
    var known = false
    i = 0
    for i < FONT_WEIGHT_NAMES {
        if names[i] == own { known = true }
        if weight == ((i + 1) * 100) as f32 { step = i }
        i += 1
    }
    if !known || step < 0 { return '' }
    return font_str_concat3(font_str_slice(path, 0, dash + 1), names[step], font_str_slice(path, dot, path.len()))
}
