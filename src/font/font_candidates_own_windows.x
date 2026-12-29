#!target windows
mod font

// font_candidates_own.x for Windows.

pub fn font_candidates_own(int platform, int han, string language, bool fontconfig_available, string windows_fonts_dir):font_candidates_t {
    if platform != FONT_PLATFORM_WINDOWS { return font_candidates_web() }
    return font_candidates_windows(han, windows_fonts_dir)
}

pub fn font_candidates_own_for_char(int platform, int c, string windows_fonts_dir):font_file_t {
    if platform != FONT_PLATFORM_WINDOWS { return font_file_t{} }
    return font_candidates_windows_for_char(c, windows_fonts_dir)
}

pub fn font_candidates_by_language_files(int cut):vec<font_file_t> { return font_system_files_new() }
