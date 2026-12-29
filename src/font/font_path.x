mod font

import libc
import allocator as ac

// Port of cpui-render/src/text/font_path.rs: font file lookup by name (CoreText on Apple
// platforms, system_font_resolve in system_outline_darwin.x), FontSpec::resolve and check, and
// by_file_name over an index of font file names. normalize(name) (lowercase, without spaces,
// hyphens and underscores) is also a comparator, to compare without allocating.
// Not ported: fontconfig and the font directory walk of other platforms.

fn font_norm_skip(u8 c):bool { return c == 32 || c == 45 || c == 95 }
fn font_lower(u8 c):u8 { if c >= 65 && c <= 90 { return (c + 32) as u8 }; return c }

pub fn font_normalize_equal(string a, string b):bool {
    var i = 0
    var j = 0
    for true {
        for i < a.len() {
            if !font_norm_skip(a[i]) { break }
            i += 1
        }
        for j < b.len() {
            if !font_norm_skip(b[j]) { break }
            j += 1
        }
        if i >= a.len() || j >= b.len() { return i >= a.len() && j >= b.len() }
        if font_lower(a[i]) != font_lower(b[j]) { return false }
        i += 1
        j += 1
    }
    return false
}

// normalize: lowercases a font name and removes spaces, hyphens and underscores, which file names
// may omit.
pub fn font_path_normalize(string name):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for var i = 0; i < name.len(); i += 1 {
        if !font_norm_skip(name[i]) { out.push(font_lower(name[i])) }
    }
    defer out.deinit()
    if out.len() == 0 { return '' }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// str::to_ascii_lowercase.
fn font_path_ascii_lower(string name):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for var i = 0; i < name.len(); i += 1 {
        out.push(font_lower(name[i]))
    }
    defer out.deinit()
    if out.len() == 0 { return '' }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// Path::is_file: font_path_is_file in font_read.x.

// face.rs load: the contents of the file at `path`; empty when it cannot be read.
pub fn font_path_load(string path):vec<u8> {
    var empty = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if !font_path_is_file(path) { return empty }
    var file = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if file == (0 as libc.fileptr) { return empty }
    if libc.fseek(file, 0 as i64, libc.SEEK_END) != 0 {
        libc.fclose(file)
        return empty
    }
    var length = libc.ftell(file)
    if length <= 0 || length > (256 * 1024 * 1024) as i64 || libc.fseek(file, 0 as i64, libc.SEEK_SET) != 0 {
        libc.fclose(file)
        return empty
    }
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, length as int)
    var read = libc.fread(&bytes[0] as anyptr, 1 as u64, length as u64, file)
    libc.fclose(file)
    if read != length as u64 { return empty }
    return bytes
}

// face.rs has_table: whether the font at `index` of `data` lists the table `tag`.
pub fn font_sfnt_has_table(anyptr data, int len, u32 index, string tag):bool {
    var count = font_sfnt_face_count(data, len)
    if (index as int) >= count { return false }
    var at = 0
    if font_sfnt_u32(data, len, 0) == 0x74746366 { at = font_sfnt_u32(data, len, 12 + 4 * (index as int)) }
    if at < 0 { return false }
    var tables = font_sfnt_u16(data, len, at + 4)
    for var i = 0; i < tables; i += 1 {
        if font_sfnt_tag_is(data, len, at + 12 + 16 * i, tag) { return true }
    }
    return false
}

// face.rs select: the font of `data` that `file` picks (by PostScript name, then index, then the
// first), if it has glyphs drawn here (GLYPH_TABLES, hvgl) or, on Apple platforms, only in hvgl of
// another version, whose outlines the system provides. (ok, index, system).
pub fn font_path_select(anyptr data, int len, font_file_t file):(bool, int, bool) {
    var count = font_sfnt_face_count(data, len)
    if count <= 0 { return (false, 0, false) }
    var index = -1
    if file.has_postscript && file.postscript.len() > 0 {
        for var i = 0; i < count; i += 1 {
            var f = font_sfnt_open(data, len, i as u32)
            var n = font_sfnt_name(f, 6)
            defer n.value.deinit()
            if f.ok && n.has && n.value == file.postscript {
                index = i
                break
            }
        }
    }
    if index < 0 && file.has_index && (file.index as int) < count { index = file.index as int }
    if index < 0 { index = 0 }
    var at = index as u32
    if font_sfnt_has_table(data, len, at, 'glyf') || font_sfnt_has_table(data, len, at, 'CFF ') || font_sfnt_has_table(data, len, at, 'CFF2') || font_sfnt_has_table(data, len, at, 'sbix') || font_sfnt_has_table(data, len, at, 'CBDT') { return (true, index, false) }
    if font_hvgl_in(data, len, at) { return (true, index, false) }
    if system_outline_supported() && font_sfnt_has_table(data, len, at, 'hvgl') { return (true, index, true) }
    return (false, index, false)
}

// Face::open as FontSpec::check asks it: the face opens when select finds it, and a face whose
// glyphs only the system draws when the system gives its outlines, by its PostScript name.
fn font_path_opens(anyptr data, int len, string path, font_file_t file):bool {
    var selected = font_path_select(data, len, file)
    if !selected[0] { return false }
    if !selected[2] { return true }
    var name = file.postscript
    if !file.has_postscript {
        var f = font_sfnt_open(data, len, selected[1] as u32)
        var ps = font_sfnt_postscript_name(f)
        if !ps.has { return false }
        name = ps.value
    }
    if name.len() == 0 { return false }
    return system_outline_ready(system_outline_new(path, name, font_sfnt_open(data, len, selected[1] as u32)))
}

// The platform whose generic family names FontSpec::Generic resolves through.
fn font_path_platform():int {
    if system_outline_supported() { return FONT_PLATFORM_APPLE }
    return FONT_PLATFORM_UNIX
}

// exact_font: CoreText, then the system interface fonts, which CoreText cannot return by name:
// SF Mono and SF Pro map to the system files unless the user installed fonts of those names.
pub fn font_path_exact(string name):font_file_t {
    var found = system_font_resolve(name)
    if found.path.len() > 0 { return found }
    if !system_outline_supported() { return font_file_t{} }
    var lower = font_path_ascii_lower(name)
    defer lower.deinit()
    var path = ''
    if lower == 'sf mono' { path = '/System/Library/Fonts/SFNSMono.ttf' }
    if lower == 'sf pro' { path = '/System/Library/Fonts/SFNS.ttf' }
    if path.len() == 0 || !font_path_is_file(path) { return font_file_t{} }
    return font_file_first(path)
}

// resolve_name: on Apple platforms exact_font, else the installed family it names.
pub fn font_path_resolve_name(string name):font_file_t {
    var exact = font_path_exact(name)
    if exact.path.len() > 0 { return exact }
    var family = font_find_family(name)
    if family[0] { return family[1].file }
    return font_file_t{}
}

pub fn font_exact(string name):font_file_t { return font_path_exact(name) }
pub fn font_spec_resolve(font_spec_t spec):font_file_t { return spec.resolve() }

// face.rs built_in: the file a font built into the program resolves to. No file can have this
// path, and equal bytes share it.
pub fn font_path_built_in(anyptr bytes, int len):font_file_t {
    var a = font_path_decimal(bytes as int)
    var b = font_path_decimal(len)
    var head = font_str_concat3('\0', 'built-in/', a)
    defer {
        a.deinit()
        b.deinit()
        head.deinit()
    }
    return font_file_first(font_str_concat3(head, '/', b))
}

fn font_path_decimal(int value):string {
    var digits = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var v = value
    if v < 0 { v = -v }
    if v == 0 { digits.push(48) }
    for v > 0 {
        digits.push((48 + v % 10) as u8)
        v = v / 10
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, digits.len())
    defer {
        digits.deinit()
        out.deinit()
    }
    for var i = 0; i < digits.len(); i += 1 {
        out[i] = digits[digits.len() - 1 - i]
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// FontSpec::resolve: the font file; an empty path if the path is not a file or the name is
// unknown, in which case callers use built-in candidates.
pub fn font_spec_t.resolve(self):font_file_t {
    if self.kind == FONT_SPEC_PATH {
        if font_path_is_file(self.name) { return font_file_first(self.name) }
        return font_file_t{}
    }
    if self.kind == FONT_SPEC_NAME {
        var name = font_str_trim(self.name)
        defer name.deinit()
        return font_path_resolve_name(name)
    }
    if self.kind == FONT_SPEC_BYTES { return font_path_built_in(self.bytes, self.bytes_len) }
    if self.kind == FONT_SPEC_GENERIC {
        var platform = font_path_platform()
        var count = font_candidates_generic_count(platform, self.generic)
        for var i = 0; i < count; i += 1 {
            var found = font_path_resolve_name(font_candidates_generic_name(platform, self.generic, i))
            if found.path.len() > 0 { return found }
        }
    }
    return font_file_t{}
}

// FontSpec::check: (true, _) when the font exists and can display text; else the FONT_ERROR_*:
// NOT_FOUND when it cannot be found, UNSUPPORTED when it is found but its glyphs cannot be drawn.
pub fn font_spec_t.check(self):(bool, int) {
    var file = self.resolve()
    if file.path.len() == 0 { return (false, FONT_ERROR_NOT_FOUND) }
    if self.kind == FONT_SPEC_BYTES {
        if font_path_opens(self.bytes, self.bytes_len, file.path, file) { return (true, 0) }
        return (false, FONT_ERROR_UNSUPPORTED)
    }
    var data = font_path_load(file.path)
    defer data.deinit()
    if data.len() > 0 && font_path_opens(&data[0] as anyptr, data.len(), file.path, file) { return (true, 0) }
    return (false, FONT_ERROR_UNSUPPORTED)
}

// impl Debug for FontSpec: not the contents of built-in bytes, which are large.
pub fn font_spec_t.debug(self):string {
    if self.kind == FONT_SPEC_NAME { return font_str_concat3('Name("', self.name, '")') }
    if self.kind == FONT_SPEC_PATH { return font_str_concat3('Path("', self.name, '")') }
    if self.kind == FONT_SPEC_BYTES {
        var count = font_path_decimal(self.bytes_len)
        defer count.deinit()
        return font_str_concat3('Bytes(', count, ' bytes)')
    }
    [string; 6] names = ['Serif', 'SansSerif', 'Monospace', 'Cursive', 'Fantasy', 'SystemUi']
    var family = ''
    if self.generic >= 0 && self.generic < 6 { family = names[self.generic] }
    return font_str_concat3('Generic(', family, ')')
}
