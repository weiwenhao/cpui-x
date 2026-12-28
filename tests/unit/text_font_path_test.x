#!target darwin

import allocator as ac
import libc
import cpui.src.font.{
    FONT_ERROR_NOT_FOUND, FONT_ERROR_UNSUPPORTED, font_file_first, font_file_t, font_spec_bytes, font_spec_name,
    font_spec_path,
}
import cpui.src.testkit as tk

// Port of cpui-render/src/text/font_path/tests.rs: font name resolution (font/font_path.x,
// CoreText through system_font_resolve in font/system_outline_darwin.x).
//
// Left out: the seven tests of `mod fontconfig` (a_font_in_a_custom_directory_resolves,
// a_missing_name_is_not_replaced_by_a_substitute, a_configured_alias_resolves_to_its_target,
// a_family_name_with_pattern_syntax_is_taken_literally,
// a_request_for_italic_does_not_invent_an_italic_face, a_real_italic_face_is_reported_as_italic,
// the_style_flags_describe_the_face_that_was_found): they run on Linux only, against an isolated
// fontconfig configuration; nax targets macOS here and has no fontconfig.

#linkid mkdir
fn t_mkdir(libc.cstr path, u16 mode):i32

fn same_file(font_file_t a, font_file_t b):bool {
    return a.path == b.path && a.has_postscript == b.has_postscript && (!a.has_postscript || a.postscript == b.postscript) && a.has_index == b.has_index && (!a.has_index || a.index == b.index)
}

fn ends_with(string s, string suffix):bool {
    if suffix.len() > s.len() { return false }
    var i = 0
    for i < suffix.len() {
        if s[s.len() - suffix.len() + i] != suffix[i] { return false }
        i += 1
    }
    return true
}

fn contains(string s, string part):bool {
    var i = 0
    for i + part.len() <= s.len() {
        var j = 0
        for j < part.len() && s[i + j] == part[j] {
            j += 1
        }
        if j == part.len() { return true }
        i += 1
    }
    return false
}

fn write_file(string path, vec<u8> data) {
    var file = libc.fopen(path.to_cstr(), 'wb'.to_cstr())
    if data.len() > 0 { libc.fwrite(&data[0] as anyptr, 1 as u64, data.len() as u64, file) }
    libc.fclose(file)
}

fn bytes_of(string text):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < text.len() {
        out.push(text[i])
        i += 1
    }
    return out
}

fn path_spec_requires_an_existing_file() {
    // Rust takes the test process's own path; here a file this test writes, which exists as
    // surely.
    var existing = tk.cat('/tmp/cpui-font-exists-', tk.itoa(libc.getpid() as int))
    write_file(existing, bytes_of('x'))
    tk.check(same_file(font_spec_path(existing).resolve(), font_file_first(existing)), 'an existing path resolves to its file')
    tk.check(font_spec_path('/nope/nowhere.ttf').resolve().path.len() == 0, 'a missing path resolves to nothing')
    libc.unlink(existing.to_cstr())
}

fn check_tells_a_missing_font_from_one_that_cannot_be_drawn() {
    var dir = tk.cat('/tmp/cpui-font-check-', tk.itoa(libc.getpid() as int))
    t_mkdir(dir.to_cstr(), 448 as u16)
    var hvgl = tk.cat(dir, '/hvgl.ttf')
    write_file(hvgl, tk.test_font_bare_font('cmaphmtxhvgl'))
    var glyf = tk.cat(dir, '/glyf.ttf')
    write_file(glyf, tk.test_font_bare_font('cmapglyf'))

    var ok = font_spec_path(glyf).check()
    tk.check(ok[0], 'a font with glyf outlines can be drawn')
    var unsupported = font_spec_path(hvgl).check()
    tk.check(!unsupported[0] && unsupported[1] == FONT_ERROR_UNSUPPORTED, 'a font with only hvgl outlines and no name cannot be drawn')
    var missing = font_spec_path(tk.cat(dir, '/missing.ttf')).check()
    tk.check(!missing[0] && missing[1] == FONT_ERROR_NOT_FOUND, 'a missing file is not found')
    var unknown = font_spec_name('cpui 不存在的字体 42').check()
    tk.check(!unknown[0] && unknown[1] == FONT_ERROR_NOT_FOUND, 'an unknown name is not found')

    libc.unlink(hvgl.to_cstr())
    libc.unlink(glyf.to_cstr())
    libc.rmdir(dir.to_cstr())
}

fn coretext_finds_the_system_monospace_font() {
    var found = font_spec_name('Menlo').resolve()
    tk.check(found.path.len() > 0, 'Menlo ships with macOS')
    tk.check(contains(found.path, 'Menlo'), 'Menlo is found in its file')
    // A family name gives the regular face; a PostScript name picks the face in a collection.
    tk.check(found.has_postscript && found.postscript == 'Menlo-Regular', 'a family name gives the regular face')
    var bold = font_spec_name('Menlo-Bold').resolve()
    tk.check(bold.has_postscript && bold.postscript == 'Menlo-Bold', 'a PostScript name picks its face')
}

fn coretext_does_not_report_a_substitute_as_a_hit() {
    // Unknown names, name prefixes and reserved `.` names are not found.
    var names = vec<string>.alloc(&ac.heap, '', 0)
    names.push('Cpui 绝不会装的字体')
    names.push('H')
    names.push('Helvet')
    names.push('.SF NS Mono')
    names.push('')
    var i = 0
    for i < names.len() {
        tk.check(font_spec_name(names[i]).resolve().path.len() == 0, tk.cat('not found: ', names[i]))
        i += 1
    }
}

fn coretext_accepts_localized_family_names() {
    var found = font_spec_name('苹方-简').resolve()
    tk.check(found.path.len() > 0, 'PingFang ships with macOS')
    tk.check(found.has_postscript && found.postscript == 'PingFangSC-Regular', 'a localized family name finds its face')
}

fn font_files_with_spaces_in_their_names_are_found() {
    var found = font_spec_name('Hiragino Sans GB').resolve()
    tk.check(found.path.len() > 0, 'Hiragino Sans GB ships with macOS')
    tk.check(ends_with(found.path, 'Hiragino Sans GB.ttc'), 'the file name keeps its spaces')
}

fn system_font_names_map_to_the_system_font_files() {
    var mono = font_spec_name('SF Mono').resolve()
    tk.check(ends_with(mono.path, 'SFNSMono.ttf'), 'SF Mono is the system monospace file')
    var ui = font_spec_name('sf pro').resolve()
    tk.check(ends_with(ui.path, 'SFNS.ttf'), 'SF Pro is the system interface file')
}

fn bytes_spec_is_a_font_without_a_file() {
    var glyf = tk.test_font_bare_font('cmapglyf')
    var spec = font_spec_bytes(&glyf[0] as anyptr, glyf.len())
    var ok = spec.check()
    tk.check(ok[0], 'built-in bytes with glyf outlines can be drawn')
    tk.check(same_file(spec.resolve(), spec.resolve()), 'the same bytes resolve to the same file')
    tk.check(spec.debug() == tk.cat3('Bytes(', tk.itoa(glyf.len()), ' bytes)'), 'debug shows the size, not the contents')

    var hvgl = tk.test_font_bare_font('cmaphmtxhvgl')
    var unsupported = font_spec_bytes(&hvgl[0] as anyptr, hvgl.len()).check()
    tk.check(!unsupported[0] && unsupported[1] == FONT_ERROR_UNSUPPORTED, 'built-in hvgl bytes cannot be drawn')
}

fn main() {
    path_spec_requires_an_existing_file()
    check_tells_a_missing_font_from_one_that_cannot_be_drawn()
    coretext_finds_the_system_monospace_font()
    coretext_does_not_report_a_substitute_as_a_hit()
    coretext_accepts_localized_family_names()
    font_files_with_spaces_in_their_names_are_found()
    system_font_names_map_to_the_system_font_files()
    bytes_spec_is_a_font_without_a_file()
    tk.report('u_text_font_path')
}
