import allocator as ac
import cpui.src.font.{
    FONT_HAN_HONGKONG, FONT_HAN_JAPANESE, FONT_HAN_KOREAN, FONT_HAN_SIMPLIFIED, FONT_HAN_TRADITIONAL,
    font_candidates_apple, font_candidates_cjk_language, font_candidates_file_equal, font_candidates_han_of,
    font_candidates_han_preferred, font_candidates_t, font_candidates_windows, font_choices_t, font_file_t,
    font_str_ends_with,
}
import cpui.src.testkit as tk

// cpui-render/src/text/font/candidates/tests.rs: the CJK language: the user's languages pick
// glyph forms, the app's takes precedence.
//
// Rust's cjk_language_of(locale) and cjk_language(app) are both r.font_candidates_cjk_language
// (has_app, app, locale) in nax; Han::of and Han::preferred are font_candidates_han_of and
// font_candidates_han_preferred (-1 for None); {windows,apple,android}::defaults(han) are
// font_candidates_{windows,apple,android}(han).

fn chinese_japanese_and_korean_locales_pick_their_own_glyph_forms() {
    [string; 9] locales = ['zh_TW.UTF-8', 'zh_HK.UTF-8', 'zh_CN.UTF-8', 'ja_JP.UTF-8', 'ko_KR.UTF-8', 'zh', 'en_US.UTF-8', 'C', '']
    [string; 9] languages = ['zh-tw', 'zh-hk', 'zh-cn', 'ja-jp', 'ko-kr', 'zh-cn', 'zh-cn', 'zh-cn', 'zh-cn']
    var i = 0
    for i < 9 {
        tk.check(font_candidates_cjk_language(false, '', locales[i]) == languages[i], tk.cat('locale ', locales[i]))
        i += 1
    }
}

fn the_app_language_overrides_the_system_language_for_cjk_glyphs() {
    tk.check(font_candidates_cjk_language(true, 'zh-tw', 'ja_JP.UTF-8') == 'zh-tw', 'the app language wins')
}

fn user():vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push('en-US')
    out.push('ja-JP')
    out.push('zh-CN')
    return out
}

fn han_forms_follow_the_apps_language_then_the_users() {
    [string; 9] tags = ['ja_JP.UTF-8', 'ko', 'zh-CN', 'zh-Hans-HK', 'zh-TW', 'zh-Hant-CN', 'zh-Hant-HK', 'yue-MO', 'en-US']
    [int; 9] hans = [FONT_HAN_JAPANESE, FONT_HAN_KOREAN, FONT_HAN_SIMPLIFIED, FONT_HAN_SIMPLIFIED, FONT_HAN_TRADITIONAL, FONT_HAN_TRADITIONAL, FONT_HAN_HONGKONG, FONT_HAN_HONGKONG, -1]
    var i = 0
    for i < 9 {
        tk.check(font_candidates_han_of(tags[i]) == hans[i], tk.cat('han of ', tags[i]))
        i += 1
    }
    tk.check(font_candidates_han_preferred(user(), false, '') == FONT_HAN_JAPANESE, 'preferred: the user languages')
    tk.check(font_candidates_han_preferred(user(), true, 'zh-TW') == FONT_HAN_TRADITIONAL, 'preferred: the app language')
    // An app in a language without Han characters leaves them to the user's.
    tk.check(font_candidates_han_preferred(user(), true, 'fr') == FONT_HAN_JAPANESE, 'preferred: an app without Han')
    var none = vec<string>.alloc(&ac.heap, '', 0)
    tk.check(font_candidates_han_preferred(none, true, 'fr') == FONT_HAN_SIMPLIFIED, 'preferred: simplified by default')
}

// Choices::all: the fontconfig results (none here) then the files.
fn all(font_choices_t choices):vec<font_file_t> {
    return choices.files
}

fn first(font_candidates_t found):font_file_t {
    return all(found.fallbacks[0])[0]
}

fn same_files(vec<font_file_t> a, vec<font_file_t> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if !font_candidates_file_equal(a[i], b[i]) { return false }
        i += 1
    }
    return true
}

fn every_platform_puts_the_japanese_font_ahead_and_keeps_emoji_in_place() {
    var plain = vec<font_candidates_t>.alloc(&ac.heap, font_candidates_t{}, 0)
    var japanese = vec<font_candidates_t>.alloc(&ac.heap, font_candidates_t{}, 0)
    plain.push(font_candidates_windows(FONT_HAN_SIMPLIFIED, 'C:/Windows/Fonts'))
    japanese.push(font_candidates_windows(FONT_HAN_JAPANESE, 'C:/Windows/Fonts'))
    plain.push(font_candidates_apple(FONT_HAN_SIMPLIFIED))
    japanese.push(font_candidates_apple(FONT_HAN_JAPANESE))
    [string; 2] names = ['YuGothM.ttc', 'W4.ttc']
    var i = 0
    for i < 2 {
        tk.check(font_str_ends_with(first(japanese[i]).path, names[i]), tk.cat('the Japanese font first: ', names[i]))
        var emoji_japanese = all(japanese[i].fallbacks[japanese[i].emoji])
        var emoji_plain = all(plain[i].fallbacks[plain[i].emoji])
        tk.check(same_files(emoji_japanese, emoji_plain), tk.cat('the emoji font kept: ', names[i]))
        i += 1
    }
}

fn main() {
    chinese_japanese_and_korean_locales_pick_their_own_glyph_forms()
    the_app_language_overrides_the_system_language_for_cjk_glyphs()
    han_forms_follow_the_apps_language_then_the_users()
    every_platform_puts_the_japanese_font_ahead_and_keeps_emoji_in_place()
    tk.report('u_font_candidates')
}
