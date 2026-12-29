mod font

import allocator as ac

// Port of cpui-render/src/text/font_list.rs: installed fonts, family listing and lenient lookup
// by name. macOS asks CoreText (system_outline_darwin.x); elsewhere cpui reads the name tables of
// the files fontconfig lists or of those in the usual font directories, which is not ported: the
// list is empty there.

// FontFamily: an installed font family.
pub type font_family_t = struct {
    // The family name, usable as a FONT_SPEC_NAME.
    string name
    // The other names the family goes by, such as its localized family names and its PostScript
    // name. A font resolves by any of them, as it does by `name`.
    vec<string> aliases
    bool monospaced
    // File of the regular face.
    font_file_t file
}

// FontFamily::matches: whether `normalized` is this family's name or one of its aliases.
pub fn font_family_t.matches(self, string normalized):bool {
    if font_normalize_equal(self.name, normalized) { return true }
    for var i = 0; i < self.aliases.len(); i += 1 {
        if font_normalize_equal(self.aliases[i], normalized) { return true }
    }
    return false
}

// ---------------------------------------------------------------------------
// The installed families.

type font_list_cache_t = struct {
    bool ready
    vec<font_family_t> families
}

// The list font_installed returns, once it has been read. Each refresh keeps its own list; one a
// previous call returned stays valid.
var font_list_cache = font_list_cache_t{}

// installed_fonts: the installed font families, sorted by name ignoring case. The first call
// reads font files and can be slow; the result is cached, and font_refresh_installed reads them
// again.
pub fn font_installed():vec<font_family_t> {
    if font_list_cache.ready { return font_list_cache.families }
    return font_refresh_installed()
}

// refresh_installed_fonts: reads the installed fonts again and returns the new list, which
// font_installed then returns.
pub fn font_refresh_installed():vec<font_family_t> {
    var found = font_list_platform()
    var families = font_list_sorted(found)
    found.deinit()
    font_list_cache.families = families
    font_list_cache.ready = true
    return families
}

// find_family: the family whose normalized name, or that of one of its aliases, equals that of
// `name`. A family goes by its own name before one that only answers to it in another language.
pub fn font_find_family(string name):(bool, font_family_t) {
    var target = font_path_normalize(name)
    defer target.deinit()
    if target.len() == 0 { return (false, font_family_t{}) }
    var families = font_installed()
    for var i = 0; i < families.len(); i += 1 {
        if font_normalize_equal(families[i].name, target) { return (true, families[i]) }
    }
    for var i = 0; i < families.len(); i += 1 {
        if families[i].matches(target) { return (true, families[i]) }
    }
    return (false, font_family_t{})
}

// Byte order of two strings (String's Ord), of their lowercase when `lower`.
fn font_list_cmp(string a, string b, bool lower):int {
    var n = a.len()
    if b.len() < n { n = b.len() }
    for var i = 0; i < n; i += 1 {
        var x = a[i]
        var y = b[i]
        if lower {
            x = font_lower(x)
            y = font_lower(y)
        }
        if x < y { return -1 }
        if x > y { return 1 }
    }
    if a.len() < b.len() { return -1 }
    if a.len() > b.len() { return 1 }
    return 0
}

// The sort key of a family: (lowercase name, name). Names are lowercased in ASCII only.
fn font_list_before(font_family_t a, font_family_t b):bool {
    var by_lower = font_list_cmp(a.name, b.name, true)
    if by_lower != 0 { return by_lower < 0 }
    return font_list_cmp(a.name, b.name, false) < 0
}

// sorted: sorts by name (stably), keeping one of each normalized name.
pub fn font_list_sorted(vec<font_family_t> families):vec<font_family_t> {
    var order = vec<font_family_t>.alloc(&ac.heap, font_family_t{}, 0)
    for var i = 0; i < families.len(); i += 1 {
        var family = families[i]
        // Insertion after every family not after it keeps equal keys in order.
        var at = order.len()
        for at > 0 && font_list_before(family, order[at - 1]) {
            at -= 1
        }
        order.push(family)
        var j = order.len() - 1
        for j > at {
            order[j] = order[j - 1]
            j -= 1
        }
        order[at] = family
    }
    var out = vec<font_family_t>.alloc(&ac.heap, font_family_t{}, 0)
    for var i = 0; i < order.len(); i += 1 {
        if i == 0 || !font_normalize_equal(order[i].name, order[i - 1].name) { out.push(order[i]) }
    }
    order.deinit()
    return out
}

// list on Apple platforms: CoreText's families plus system fonts it omits but accepts by name,
// excluding reserved names starting with `.`.
fn font_list_platform():vec<font_family_t> {
    var out = vec<font_family_t>.alloc(&ac.heap, font_family_t{}, 0)
    if !system_fonts_apple() { return out }
    var names = system_font_families()
    names.push('SF Mono')
    names.push('SF Pro')
    names.push('SF Pro Rounded')
    names.push('SF Compact')
    names.push('New York')
    for var i = 0; i < names.len(); i += 1 {
        var name = names[i]
        if name.len() > 0 && name[0] != 46 {
            var file = font_exact(name)
            if file.path.len() > 0 {
                out.push(font_family_t{
                    name: name,
                    aliases: vec<string>.alloc(&ac.heap, '', 0),
                    monospaced: font_list_file_is_monospace(file),
                    file: file,
                })
            }
        }
    }
    names.deinit()
    return out
}

// file_is_monospace: whether the font `file` names is monospaced; false if unreadable.
fn font_list_file_is_monospace(font_file_t file):bool {
    var data = font_load(file.path)
    if data == null { return false }
    var selected = font_face_select(data.bytes, data.len, file)
    var mono = false
    if selected.ok { mono = font_list_is_monospace(font_sfnt_open(data.bytes, data.len, selected.index)) }
    font_data_release(data)
    return mono
}

// is_monospace: the post table's isFixedPitch, else equal nonzero advances of `i` and `W`
// (monospaced CJK fonts often lack the flag).
pub fn font_list_is_monospace(font_sfnt_t font):bool {
    if !font.ok { return false }
    if font.post_off > 0 && font.post_len >= 16 && font_sfnt_u32(font.data, font.len, font.post_off + 12) != 0 { return true }
    var narrow = font_sfnt_glyph(font, 105)
    var wide = font_sfnt_glyph(font, 87)
    if narrow == 0 || wide == 0 { return false }
    var a = font_sfnt_advance(font, narrow)
    return a > 0 && a == font_sfnt_advance(font, wide)
}

// ---------------------------------------------------------------------------
// Families of font files.
