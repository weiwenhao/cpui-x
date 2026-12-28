#!target linux

import cpui.src.core
import cpui.src.font.{FONT_KIND_UI, FONT_PLATFORM_UNIX, font_candidates_own_for_char, font_set_default, font_str_ends_with}
import cpui.src.testkit as tk

// A script whose known files are not on this system is drawn with the font fontconfig names for it, not with a monospaced font
// that happens to have it: Liberation Mono for Hebrew on Arch.
fn main() {
    var fonts = core.native_font_resources_load_set('', font_set_default()).system
    [int; 2] letters = [0x5d0, 0x628]
    var i = 0
    for i < 2 {
        var named = font_candidates_own_for_char(FONT_PLATFORM_UNIX, letters[i], '').path
        var got = fonts.resolve(FONT_KIND_UI, 0, false, letters[i])
        var from = fonts.slots[got.slot as int].opened.path
        println(letters[i], 'comes from', from, 'and fontconfig names', named)
        tk.check(got.glyph != 0, 'the letter has a glyph')
        tk.check(from == named || font_str_ends_with(from, '/truetype/noto/NotoSansHebrew-Regular.ttf') || font_str_ends_with(from, '/truetype/noto/NotoSansArabic-Regular.ttf') || font_str_ends_with(from, '/DejaVuSans.ttf'), 'the letter comes from a known file or the one fontconfig names')
        i += 1
    }
    tk.report('font_script')
}
