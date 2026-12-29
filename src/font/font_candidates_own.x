#!target linux
mod font

import allocator as ac
import libc

// What the platform the program is built for has of the font lists in font_candidates.x, here for Linux and all that have
// no file of their own; the lists of the others stay out of the program. A `platform` that is not this one is
// FONT_PLATFORM_WEB: no list.

pub fn font_candidates_own(int platform, int han, string language, bool fontconfig_available, string windows_fonts_dir):font_candidates_t {
    if platform != FONT_PLATFORM_UNIX { return font_candidates_web() }
    return font_candidates_unix(han, language, fontconfig_available)
}

// unix.rs font_for_char: the font fontconfig sorts first for `c`, asked of its fc-match, as the program is linked statically
// and cannot load the library. Without fontconfig there is none. It takes some 7 ms, once for a font: the characters it has
// are found in it from then on.
pub fn font_candidates_own_for_char(int platform, int c, string windows_fonts_dir):font_file_t {
    var out = font_file_t{}
    if platform != FONT_PLATFORM_UNIX || c <= 0 { return out }
    [u8; 6] digits = []
    var i = 5
    var rest = c
    for i >= 0 {
        var digit = rest % 16
        digits[i] = (48 + digit) as u8
        if digit > 9 { digits[i] = (87 + digit) as u8 }
        rest = rest / 16
        i -= 1
    }
    var hex = string.alloc(&ac.heap, &digits[0] as anyptr, 6)
    var command = font_str_concat3('fc-match -f \'%{index} %{file}\' sans-serif:charset=', hex, ' 2>/dev/null')
    hex.deinit()
    [u8; 4096] answer = []
    var pipe = libc.popen(command.to_cstr(), 'r'.to_cstr())
    command.deinit()
    if pipe == null { return out }
    var len = libc.fread(&answer[0] as anyptr, 1, 4095, pipe) as int
    libc.pclose(pipe)
    var index = 0
    var at = 0
    for at < len && answer[at] >= 48 && answer[at] <= 57 {
        index = index * 10 + answer[at] as int - 48
        at += 1
    }
    if at == 0 || at + 1 >= len { return out }
    out.path = string.alloc(&ac.heap, &answer[at + 1] as anyptr, len - at - 1)
    out.has_index = true
    // The upper half names an instance of a variable font (FC_INDEX).
    out.index = (index & 0xFFFF) as u32
    return out
}

// The files of a choice that goes by the user's languages (FONT_HAN_USER).
pub fn font_candidates_by_language_files(int cut):vec<font_file_t> { return font_system_files_new() }
