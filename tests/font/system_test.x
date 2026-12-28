import allocator as ac
import cpui.src.font.{
    FONT_ADVANCE_SLOTS, FONT_HAN_HONGKONG, FONT_HAN_JAPANESE, FONT_HAN_KOREAN, FONT_HAN_SIMPLIFIED,
    FONT_HAN_TRADITIONAL, FONT_PLATFORM_APPLE, FONT_PLATFORM_UNIX, FONT_PLATFORM_WINDOWS, GENERIC_CURSIVE,
    GENERIC_FANTASY, GENERIC_MONOSPACE, GENERIC_SANS_SERIF, GENERIC_SERIF, font_advance_cache_new,
    font_candidates_apple, font_candidates_cjk_language, font_candidates_fallback_files, font_candidates_generic_count,
    font_candidates_generic_name, font_candidates_han_of, font_candidates_han_preferred,
    font_candidates_noto_cjk_postscript, font_candidates_unix, font_candidates_web, font_candidates_windows,
    font_candidates_windows_for_char, font_candidates_windows_script, font_candidates_windows_script_file,
    font_match_clamp_weight, font_match_embolden, font_match_instance_consider, font_match_italic_axes_stem,
    font_match_italic_postscript, font_match_italic_regular_stem, font_match_italic_suffix_stem,
    font_match_postscript_family_equal, font_match_weight_shift, font_set_default, font_spec_name,
    font_stack_monospaced, font_stack_proportional, font_str_ends_with, font_system_shift_add, font_system_step_toward,
    font_system_system_fallback_allowed,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.0001 as f32) }

// The advances kept find their way when the table grows, and it starts over when it is full.
fn advances():void {
    var cache = font_advance_cache_new()
    var top = 0x8000000000000000 as u64
    check(cache.find(top) == -1, 'nothing is kept at first')
    var full = FONT_ADVANCE_SLOTS * 3 / 4
    var i = 0
    for i < full {
        cache.store(top | ((i * 977) as u64), i as f32)
        i += 1
    }
    var lost = 0
    i = 0
    for i < full {
        var at = cache.find(top | ((i * 977) as u64))
        if at < 0 || cache.values[at] != (i as f32) { lost += 1 }
        i += 1
    }
    check(lost == 0 && cache.count == full, 'all advances are found')
    check(cache.find(top | (full * 977) as u64) == -1, 'one that was not kept is not')
    cache.store(top | (full * 977) as u64, 1.5 as f32)
    check(cache.count == 1 && cache.find(top) == -1 && cache.keys.len() == FONT_ADVANCE_SLOTS, 'a full table starts over')
}

fn main() {
    advances()
    // Weights and rank matching.
    check(font_match_clamp_weight(50) == 100 && font_match_clamp_weight(1000) == 900 && font_match_clamp_weight(450) == 450, 'weight clamp')
    check(font_match_weight_shift(400) == 0 && font_match_weight_shift(700) == 300 && font_match_weight_shift(100) == -300 && font_match_weight_shift(1000) == 500, 'weight shift')
    check(near(font_match_embolden(300.0, 150.0), 0.020833334) && near(font_match_embolden(100.0, 200.0), 0.0), 'embolden')
    check(font_match_postscript_family_equal('PingFangSC-Semibold', 'PingFangSC-Regular') && !font_match_postscript_family_equal('PingFangSC-Regular', 'PingFangTC-Regular'), 'postscript family prefix')
    check(font_match_instance_consider(400.0, 300.0, 'PingFangSC-Regular', 'PingFangSC-Semibold', true, 600.0, false, 0.0) && !font_match_instance_consider(400.0, 300.0, 'PingFangSC-Regular', 'PingFangSC-Semibold', false, 600.0, false, 0.0), 'named instance consider')
    check(font_match_instance_consider(400.0, -100.0, 'Foo-Regular', 'Foo-Light', true, 300.0, false, 0.0), 'named instance lighter')
    var s1 = font_match_italic_regular_stem('DejaVuSans-Regular')
    check(s1 == 'DejaVuSans-Italic', 'italic regular stem')
    var s2 = font_match_italic_regular_stem('DejaVuSans-Bold')
    check(s2 == '', 'italic regular stem absent')
    var s3 = font_match_italic_axes_stem('Inter[wght]')
    check(s3 == 'Inter-Italic[wght]', 'italic axes stem')
    var s4 = font_match_italic_suffix_stem('consola', 2)
    check(s4 == 'consola-Oblique', 'italic suffix stem')
    var s5 = font_match_italic_postscript('Menlo-Regular')
    var s6 = font_match_italic_postscript('Menlo-Bold')
    check(s5 == 'Menlo-Italic' && s6 == 'Menlo-Bold-Italic', 'italic ttc postscript')

    // Han forms, CJK language tags, Noto collections.
    check(font_candidates_han_of('zh_TW.UTF-8') == FONT_HAN_TRADITIONAL && font_candidates_han_of('zh_CN.UTF-8') == FONT_HAN_SIMPLIFIED, 'han zh regions')
    check(font_candidates_han_of('zh-Hant-HK') == FONT_HAN_HONGKONG && font_candidates_han_of('zh-Hans-HK') == FONT_HAN_SIMPLIFIED, 'han script/region precedence')
    check(font_candidates_han_of('yue-MO') == FONT_HAN_HONGKONG && font_candidates_han_of('yue') == FONT_HAN_TRADITIONAL, 'han yue')
    check(font_candidates_han_of('ja_JP.UTF-8') == FONT_HAN_JAPANESE && font_candidates_han_of('ko') == FONT_HAN_KOREAN && font_candidates_han_of('en-US') == -1, 'han ja/ko/none')
    var users = vec<string>.alloc(&ac.heap, '', 0)
    users.push('en-US')
    users.push('ja-JP')
    users.push('zh-CN')
    check(font_candidates_han_preferred(users, false, '') == FONT_HAN_JAPANESE, 'han preferred user order')
    check(font_candidates_han_preferred(users, true, 'zh-TW') == FONT_HAN_TRADITIONAL, 'han preferred app override')
    check(font_candidates_han_preferred(users, true, 'fr') == FONT_HAN_JAPANESE, 'han preferred app without han')
    var empty_users = vec<string>.alloc(&ac.heap, '', 0)
    check(font_candidates_han_preferred(empty_users, true, 'fr') == FONT_HAN_SIMPLIFIED, 'han preferred default simplified')
    users.deinit()
    empty_users.deinit()
    check(font_candidates_cjk_language(false, '', 'zh_TW.UTF-8') == 'zh-tw' && font_candidates_cjk_language(false, '', 'ja_JP.UTF-8') == 'ja-jp', 'cjk locale tag')
    check(font_candidates_cjk_language(false, '', 'en_US.UTF-8') == 'zh-cn' && font_candidates_cjk_language(false, '', 'C') == 'zh-cn' && font_candidates_cjk_language(false, '', '') == 'zh-cn', 'cjk locale fallback')
    check(font_candidates_cjk_language(true, 'zh-Hant', 'en_US.UTF-8') == 'zh-Hant', 'cjk app override')
    check(font_candidates_noto_cjk_postscript(FONT_HAN_JAPANESE) == 'NotoSansCJKjp-Regular' && font_candidates_noto_cjk_postscript(FONT_HAN_TRADITIONAL) == 'NotoSansCJKtc-Regular' && font_candidates_noto_cjk_postscript(FONT_HAN_HONGKONG) == 'NotoSansCJKhk-Regular' && font_candidates_noto_cjk_postscript(FONT_HAN_KOREAN) == 'NotoSansCJKkr-Regular', 'noto cjk postscript')

    // Platform candidate tables.
    var apple = font_candidates_apple(FONT_HAN_SIMPLIFIED)
    check(apple.fallbacks.len() == 8 && apple.emoji == 5 && apple.ui.len() == 2 && apple.mono.len() == 3, 'apple candidates shape')
    check(font_str_ends_with(apple.fallbacks[0].files[0].path, 'PingFangUI.ttc') && apple.fallbacks[0].files[0].postscript == 'PingFangSC-Regular' && apple.fallbacks[5].files[0].path == '/System/Library/Fonts/Apple Color Emoji.ttc', 'apple cjk/emoji fallback')
    check(apple.math.len() == 1 && font_str_ends_with(apple.math[0].path, 'STIXTwoMath.otf'), 'apple math candidate')
    var apple_fallbacks = font_candidates_fallback_files(apple)
    var menlo_count = 0
    var fi = 0
    for fi < apple_fallbacks.len() {
        if font_str_ends_with(apple_fallbacks[fi].path, 'Menlo.ttc') { menlo_count += 1 }
        fi += 1
    }
    check(apple_fallbacks.len() == 15 && apple_fallbacks[0].path == '/System/Library/Fonts/SFNS.ttf' && menlo_count == 1, 'fallback_files ui then fallbacks dedup')
    var apple_jp = font_candidates_apple(FONT_HAN_JAPANESE)
    check(apple_jp.fallbacks.len() == 9 && apple_jp.emoji == 6 && font_str_ends_with(apple_jp.fallbacks[0].files[0].path, 'W4.ttc') && apple_jp.fallbacks[6].files[0].path == '/System/Library/Fonts/Apple Color Emoji.ttc', 'apple japanese prefer keeps emoji')
    var apple_tc = font_candidates_apple(FONT_HAN_TRADITIONAL)
    check(apple_tc.fallbacks[0].files[0].postscript == 'PingFangTC-Regular' && apple_tc.emoji == 6, 'apple traditional prefer')
    var win = font_candidates_windows(FONT_HAN_SIMPLIFIED, 'W:/Fonts')
    check(win.fallbacks.len() == 4 && win.emoji == 3 && win.fallbacks[0].files[0].path == 'W:/Fonts/msyh.ttc' && win.math[0].postscript == 'CambriaMath', 'windows candidates')
    var win_jp = font_candidates_windows(FONT_HAN_JAPANESE, 'W:/Fonts')
    check(win_jp.fallbacks.len() == 5 && win_jp.emoji == 4 && font_str_ends_with(win_jp.fallbacks[0].files[0].path, 'YuGothM.ttc') && font_str_ends_with(win_jp.fallbacks[4].files[0].path, 'seguiemj.ttf'), 'windows japanese prefer')
    var web = font_candidates_web()
    check(web.fallbacks.len() == 1 && web.fallbacks[0].files.len() == 0 && web.emoji == 0 && web.ui.len() == 0, 'web candidates empty')
    var unix = font_candidates_unix(FONT_HAN_SIMPLIFIED, 'zh-cn', false)
    check(unix.fallbacks.len() == 4 && unix.emoji == 3 && unix.ui.len() == 3 && unix.mono.len() == 3 && font_str_ends_with(unix.fallbacks[1].files[0].path, 'NotoSansArabic-Regular.ttf'), 'unix fixed candidates')
    check(unix.fallbacks[0].has_query && unix.fallbacks[0].query == 'sans-serif:lang=zh-cn' && unix.fallbacks[0].has_probe && unix.fallbacks[0].probe == 20013 && unix.fallbacks[3].query == 'emoji', 'unix fontconfig queries')
    var unix_fc = font_candidates_unix(FONT_HAN_SIMPLIFIED, 'ja', true)
    check(unix_fc.ui.len() == 0 && unix_fc.fallbacks[0].files.len() == 0 && unix_fc.fallbacks[0].query == 'sans-serif:lang=ja', 'unix fontconfig fixed paths suppressed')
    check(font_candidates_generic_count(FONT_PLATFORM_APPLE, GENERIC_SANS_SERIF) == 4 && font_candidates_generic_name(FONT_PLATFORM_APPLE, GENERIC_SERIF, 0) == 'Times' && font_candidates_generic_name(FONT_PLATFORM_APPLE, GENERIC_SERIF, 2) == '', 'apple generic table')
    check(font_candidates_generic_name(FONT_PLATFORM_WINDOWS, GENERIC_MONOSPACE, 1) == 'Consolas' && font_candidates_generic_count(FONT_PLATFORM_WINDOWS, GENERIC_FANTASY) == 1, 'windows generic table')
    check(font_candidates_generic_name(FONT_PLATFORM_UNIX, GENERIC_SANS_SERIF, 3) == 'Noto Sans CJK SC' && font_candidates_generic_count(FONT_PLATFORM_UNIX, GENERIC_CURSIVE) == 2, 'unix generic table')
    check(font_candidates_windows_script(0x700) == 1 && font_candidates_windows_script_file(1, 0) == 'estre.ttf', 'windows syriac script')
    check(font_candidates_windows_script(0x900) == 3 && font_candidates_windows_script_file(3, 0) == 'Nirmala.ttc' && font_candidates_windows_script(0xac00) == 7 && font_candidates_windows_script_file(7, 0) == 'malgun.ttf' && font_candidates_windows_script(0x1f600) == 0, 'windows script blocks')
    var wf = font_candidates_windows_for_char(0xac00, 'W:/Fonts')
    check(wf.path == 'W:/Fonts/malgun.ttf' && font_candidates_windows_for_char(0x1f600, 'W:/Fonts').path == '', 'windows char file')

    // fontconfig pure helpers.

    // FontSpec resolution callbacks.
    var i = 0

    // FontSystem load plan with configured fonts only (web platform).
    var fset = font_set_default()
    fset.ui.push(font_spec_name('Inter'))
    fset.mono.push(font_spec_name('Menlo'))
    fset.weights.ui = 450
    fset.weights.mono = 700
    var st0 = font_stack_monospaced()
    st0.add(font_spec_name('Mono2'))
    st0 = st0.with_weight(500)
    fset.add(st0)
    var st1 = font_stack_proportional()
    st1.add(font_spec_name('Georgia'))
    fset.add(st1)

    // Weight glyph planning.
    check(font_system_step_toward(3) == 1.0 && font_system_step_toward(-2) == -1.0 && font_system_step_toward(0) == 0.0, 'step direction')
    check(font_system_shift_add(300, 300) == 600 && font_system_shift_add(32000, 1000) == 32767 && font_system_shift_add(-32000, -1000) == -32768, 'saturating shift add')
    check(font_system_system_fallback_allowed(3, false) && !font_system_system_fallback_allowed(4, false) && !font_system_system_fallback_allowed(0, true), 'system fallback miss gate')

    println('font_system tests:', g_pass, 'passed,', g_fail, 'failed')
}
