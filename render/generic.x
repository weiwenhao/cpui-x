mod render

// Port of cpui-render/src/text/generic.rs.
pub const GENERIC_SERIF = 0
pub const GENERIC_SANS_SERIF = 1
pub const GENERIC_MONOSPACE = 2
pub const GENERIC_CURSIVE = 3
pub const GENERIC_FANTASY = 4
pub const GENERIC_SYSTEM_UI = 5

fn ascii_lower(u8 b):u8 {
    if b >= 65 && b <= 90 { return (b + 32) as u8 }
    return b
}

fn eq_ci(string name, int start, int end, string known):bool {
    if end - start != known.len() { return false }
    var i = 0
    for i < known.len() {
        if ascii_lower(name[start + i]) != ascii_lower(known[i]) { return false }
        i += 1
    }
    return true
}

// GenericFamily::from_name: trim CSS generic names, ASCII case-insensitive.
// Returns -1 for None.
pub fn generic_from_name(string name):int {
    var start = 0
    var end = name.len()
    for start < end {
        var b = name[start]
        if b != 32 && b != 9 && b != 10 && b != 13 { break }
        start += 1
    }
    for end > start {
        var b = name[end - 1]
        if b != 32 && b != 9 && b != 10 && b != 13 { break }
        end -= 1
    }
    if eq_ci(name, start, end, 'serif') || eq_ci(name, start, end, 'ui-serif') { return GENERIC_SERIF }
    if eq_ci(name, start, end, 'sans-serif') || eq_ci(name, start, end, 'ui-sans-serif') { return GENERIC_SANS_SERIF }
    if eq_ci(name, start, end, 'monospace') || eq_ci(name, start, end, 'ui-monospace') { return GENERIC_MONOSPACE }
    if eq_ci(name, start, end, 'cursive') { return GENERIC_CURSIVE }
    if eq_ci(name, start, end, 'fantasy') { return GENERIC_FANTASY }
    if eq_ci(name, start, end, 'system-ui') { return GENERIC_SYSTEM_UI }
    return -1
}
