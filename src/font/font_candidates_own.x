#!target linux
mod font

// What the platform the program is built for has of the font lists in font_candidates.x, here for Linux and all that have
// no file of their own; the lists of the others stay out of the program. A `platform` that is not this one is
// FONT_PLATFORM_WEB: no list.

pub fn font_candidates_own(int platform, int han, string language, bool fontconfig_available, string windows_fonts_dir):font_candidates_t {
    if platform != FONT_PLATFORM_UNIX { return font_candidates_web() }
    return font_candidates_unix(han, language, fontconfig_available)
}

// candidates.rs font_for_char: the font the system names for `c`.
pub fn font_candidates_own_for_char(int platform, int c, string windows_fonts_dir):font_file_t { return font_file_t{} }

// The files of a choice that goes by the user's languages (FONT_HAN_USER).
pub fn font_candidates_by_language_files():vec<font_file_t> { return font_candidates_empty_files() }
