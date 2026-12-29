#!target darwin
mod font

// font_candidates_own.x for Apple platforms.

pub fn font_candidates_own(int platform, int han, string language, bool fontconfig_available, string windows_fonts_dir):font_candidates_t {
    if platform != FONT_PLATFORM_APPLE { return font_candidates_web() }
    return font_candidates_apple(han)
}

pub fn font_candidates_own_for_char(int platform, int c, string windows_fonts_dir):font_file_t {
    if platform != FONT_PLATFORM_APPLE { return font_file_t{} }
    return system_font_for_char(c)
}

pub fn font_candidates_by_language_files(int cut):vec<font_file_t> {
    if cut == FONT_CUT_SYMBOLS { return font_candidates_symbols(font_candidates_han_of_user()) }
    return font_candidates_apple_han(font_candidates_han_of_user())
}
