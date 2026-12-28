mod font

import allocator as ac

// Port of cpui-render/src/text/font/candidates.rs and
// font/candidates/{apple,windows,android,unix,web}.rs, plus the pure parts of
// fontconfig.rs and font_list.rs family lookup rules.
//
// On Linux the candidates are the fixed files; fontconfig is asked only for a character that none of them has. The
// environment's locale is read by the caller, which gives it to font_candidates_cjk_language(has_app, app, locale).

pub const FONT_PLATFORM_WEB = 0
pub const FONT_PLATFORM_APPLE = 1
pub const FONT_PLATFORM_WINDOWS = 2
pub const FONT_PLATFORM_UNIX = 4

pub const FONT_HAN_SIMPLIFIED = 0
pub const FONT_HAN_TRADITIONAL = 1
pub const FONT_HAN_HONGKONG = 2
pub const FONT_HAN_JAPANESE = 3
pub const FONT_HAN_KOREAN = 4
// Those of the user's languages, which are asked for when the first character needs a fallback font: the system takes most
// of a millisecond to tell them. Apple platforms only.
pub const FONT_HAN_USER = 5

pub type font_choices_t = struct {
    bool has_query
    string query
    vec<font_file_t> files
    bool has_probe
    int probe
    // The files are those of the user's languages, found when it is opened (font_candidates_by_language_files).
    bool by_language
}

pub type font_candidates_t = struct {
    vec<font_file_t> mono
    vec<font_file_t> ui
    vec<font_file_t> math
    vec<font_file_t> mono_rest
    vec<font_file_t> ui_rest
    vec<font_choices_t> fallbacks
    int emoji
}

fn font_candidates_empty_files():vec<font_file_t> {
    return vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
}

pub fn font_candidates_file(string path):font_file_t {
    return font_file_first(path)
}

pub fn font_candidates_face(string path, string postscript):font_file_t {
    return font_file_t{path: path, has_postscript: true, postscript: postscript, has_index: false, index: 0}
}

pub fn font_candidates_file_equal(font_file_t a, font_file_t b):bool {
    if a.path != b.path { return false }
    if a.has_postscript != b.has_postscript { return false }
    if a.has_postscript && a.postscript != b.postscript { return false }
    if a.has_index != b.has_index { return false }
    if a.has_index && a.index != b.index { return false }
    return true
}

pub fn font_candidates_file_in(vec<font_file_t> files, font_file_t file):bool {
    var i = 0
    for i < files.len() {
        if font_candidates_file_equal(files[i], file) { return true }
        i += 1
    }
    return false
}

pub fn font_choices_new():font_choices_t {
    return font_choices_t{has_query: false, query: '', files: font_candidates_empty_files(), has_probe: false, probe: 0}
}

fn font_choices_with_query(string query, vec<font_file_t> files, int probe):font_choices_t {
    return font_choices_t{has_query: true, query: query, files: files, has_probe: true, probe: probe}
}

pub fn font_candidates_new():font_candidates_t {
    return font_candidates_t{
        mono: font_candidates_empty_files(),
        ui: font_candidates_empty_files(),
        math: font_candidates_empty_files(),
        mono_rest: font_candidates_empty_files(),
        ui_rest: font_candidates_empty_files(),
        fallbacks: vec<font_choices_t>.alloc(&ac.heap, font_choices_t{}, 0),
        emoji: 0,
    }
}

fn font_candidates_concat_files(vec<font_file_t> a, vec<font_file_t> b):vec<font_file_t> {
    var out = font_candidates_empty_files()
    var i = 0
    for i < a.len() {
        out.push(a[i])
        i += 1
    }
    i = 0
    for i < b.len() {
        out.push(b[i])
        i += 1
    }
    return out
}

// Candidates::prefer: put files ahead of every fallback and shift the emoji index.
pub fn font_candidates_t.prefer(*self, vec<font_file_t> files):void {
    if files.len() == 0 { return }
    var first = font_choices_new()
    first.files = files
    self.put_first(first)
}

// The same for the font of the user's languages, not known yet.
fn font_candidates_t.prefer_by_language(*self):void {
    var first = font_choices_new()
    first.by_language = true
    self.put_first(first)
}

fn font_candidates_t.put_first(*self, font_choices_t first):void {
    var next = vec<font_choices_t>.alloc(&ac.heap, font_choices_t{}, 0)
    next.push(first)
    var i = 0
    for i < self.fallbacks.len() {
        next.push(self.fallbacks[i])
        i += 1
    }
    self.fallbacks = next
    self.emoji += 1
}

// ---------------------------------------------------------------------------
// Han glyph forms and CJK language tags (font/candidates.rs).

fn font_candidates_norm_tag(string tag):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < tag.len() {
        var b = tag[i]
        if b == 46 || b == 64 { break }
        if b == 95 { b = 45 }
        if b >= 65 && b <= 90 { b = (b + 32) as u8 }
        buf.push(b)
        i += 1
    }
    if buf.len() == 0 {
        buf.deinit()
        return ''
    }
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
    buf.deinit()
    return out
}

fn font_candidates_has_subtag(string tag, string wanted):bool {
    var start = 0
    var i = 0
    for i <= tag.len() {
        if i == tag.len() || tag[i] == 45 {
            var n = i - start
            if n == wanted.len() {
                var same = true
                var j = 0
                for j < n {
                    if tag[start + j] != wanted[j] { same = false; break }
                    j += 1
                }
                if same { return true }
            }
            start = i + 1
        }
        i += 1
    }
    return false
}

fn font_candidates_lang_eq(string tag, string lang):bool {
    var n = 0
    for n < tag.len() {
        if tag[n] == 45 { break }
        n += 1
    }
    if n != lang.len() { return false }
    var i = 0
    for i < n {
        if tag[i] != lang[i] { return false }
        i += 1
    }
    return true
}

// Han::of: returns a FONT_HAN_* value, or -1 for a language without Han.
pub fn font_candidates_han_of(string source):int {
    var tag = font_candidates_norm_tag(source)
    if tag.len() == 0 { return -1 }
    var result = -1
    if font_candidates_lang_eq(tag, 'ja') {
        result = FONT_HAN_JAPANESE
    } else if font_candidates_lang_eq(tag, 'ko') {
        result = FONT_HAN_KOREAN
    } else if font_candidates_lang_eq(tag, 'zh') || font_candidates_lang_eq(tag, 'yue') {
        if font_candidates_has_subtag(tag, 'hans') {
            result = FONT_HAN_SIMPLIFIED
        } else if font_candidates_has_subtag(tag, 'hk') || font_candidates_has_subtag(tag, 'mo') {
            result = FONT_HAN_HONGKONG
        } else if font_candidates_lang_eq(tag, 'zh') && (font_candidates_has_subtag(tag, 'hant') || font_candidates_has_subtag(tag, 'tw')) {
            result = FONT_HAN_TRADITIONAL
        } else if font_candidates_lang_eq(tag, 'yue') {
            result = FONT_HAN_TRADITIONAL
        } else {
            result = FONT_HAN_SIMPLIFIED
        }
    }
    tag.deinit()
    return result
}

// Han::preferred: app language, then first user language with Han, else simplified.
pub fn font_candidates_han_preferred(vec<string> user_languages, bool has_app, string app):int {
    if has_app {
        var h = font_candidates_han_of(app)
        if h >= 0 { return h }
    }
    var i = 0
    for i < user_languages.len() {
        var h = font_candidates_han_of(user_languages[i])
        if h >= 0 { return h }
        i += 1
    }
    return FONT_HAN_SIMPLIFIED
}

// cjk_language: app language if present, else locale-derived; Japanese/Korean
// and region-tagged Chinese keep their tag, everything else becomes zh-cn.
pub fn font_candidates_cjk_language(bool has_app, string app, string locale):string {
    if has_app { return font_str_copy(app) }
    var tag = font_candidates_norm_tag(locale)
    if tag.len() == 0 { return 'zh-cn' }
    if font_candidates_lang_eq(tag, 'ja') || font_candidates_lang_eq(tag, 'ko') { return tag }
    if font_candidates_lang_eq(tag, 'zh') && tag != 'zh' { return tag }
    tag.deinit()
    return 'zh-cn'
}

pub fn font_candidates_noto_cjk_postscript(int han):string {
    var region = 'sc'
    if han == FONT_HAN_TRADITIONAL { region = 'tc' } else if han == FONT_HAN_HONGKONG { region = 'hk' } else if han == FONT_HAN_JAPANESE { region = 'jp' } else if han == FONT_HAN_KOREAN { region = 'kr' }
    var p = font_str_concat('NotoSansCJK', region)
    return font_str_concat(p, '-Regular')
}

pub fn font_candidates_noto_cjk_file(string path, int han):font_file_t {
    return font_candidates_face(path, font_candidates_noto_cjk_postscript(han))
}

// ---------------------------------------------------------------------------
// Generic family name tables (candidates.rs::generic_fonts).

pub fn font_candidates_generic_count(int platform, int family):int {
    if platform == FONT_PLATFORM_APPLE {
        if family == GENERIC_SERIF { return 2 }
        if family == GENERIC_SANS_SERIF { return 4 }
        if family == GENERIC_MONOSPACE { return 2 }
        if family == GENERIC_CURSIVE { return 1 }
        if family == GENERIC_FANTASY { return 1 }
        if family == GENERIC_SYSTEM_UI { return 3 }
        return 0
    }
    if platform == FONT_PLATFORM_WINDOWS {
        if family == GENERIC_CURSIVE || family == GENERIC_FANTASY { return 1 }
        if family == GENERIC_SYSTEM_UI || family == GENERIC_SANS_SERIF || family == GENERIC_SERIF || family == GENERIC_MONOSPACE { return 2 }
        return 0
    }
    if family == GENERIC_SERIF || family == GENERIC_SANS_SERIF { return 4 }
    if family == GENERIC_MONOSPACE { return 3 }
    if family == GENERIC_CURSIVE || family == GENERIC_FANTASY { return 2 }
    if family == GENERIC_SYSTEM_UI { return 5 }
    return 0
}

pub fn font_candidates_generic_name(int platform, int family, int index):string {
    if platform == FONT_PLATFORM_APPLE {
        if family == GENERIC_SERIF {
            if index == 0 { return 'Times' }
            if index == 1 { return 'Songti SC' }
        } else if family == GENERIC_SANS_SERIF {
            if index == 0 { return 'Helvetica' }
            if index == 1 { return 'PingFang SC' }
            if index == 2 { return 'STHeitiSC-Light' }
            if index == 3 { return 'HiraginoSansGB-W3' }
        } else if family == GENERIC_MONOSPACE {
            if index == 0 { return 'Courier' }
            if index == 1 { return 'Menlo' }
        } else if family == GENERIC_CURSIVE {
            if index == 0 { return 'Apple Chancery' }
        } else if family == GENERIC_FANTASY {
            if index == 0 { return 'Papyrus' }
        } else if family == GENERIC_SYSTEM_UI {
            if index == 0 { return 'SF Pro' }
            if index == 1 { return 'Helvetica Neue' }
            if index == 2 { return 'PingFang SC' }
        }
        return ''
    }
    if platform == FONT_PLATFORM_WINDOWS {
        if family == GENERIC_SERIF {
            if index == 0 { return 'Times New Roman' }
            if index == 1 { return 'SimSun' }
        } else if family == GENERIC_SANS_SERIF {
            if index == 0 { return 'Arial' }
            if index == 1 { return 'Microsoft YaHei' }
        } else if family == GENERIC_MONOSPACE {
            if index == 0 { return 'Courier New' }
            if index == 1 { return 'Consolas' }
        } else if family == GENERIC_CURSIVE {
            if index == 0 { return 'Comic Sans MS' }
        } else if family == GENERIC_FANTASY {
            if index == 0 { return 'Impact' }
        } else if family == GENERIC_SYSTEM_UI {
            if index == 0 { return 'Segoe UI' }
            if index == 1 { return 'Microsoft YaHei' }
        }
        return ''
    }
    if family == GENERIC_SERIF {
        if index == 0 { return 'serif' }
        if index == 1 { return 'DejaVu Serif' }
        if index == 2 { return 'Noto Serif' }
        if index == 3 { return 'Noto Serif CJK SC' }
    } else if family == GENERIC_SANS_SERIF {
        if index == 0 { return 'sans-serif' }
        if index == 1 { return 'DejaVu Sans' }
        if index == 2 { return 'Noto Sans' }
        if index == 3 { return 'Noto Sans CJK SC' }
    } else if family == GENERIC_MONOSPACE {
        if index == 0 { return 'monospace' }
        if index == 1 { return 'DejaVu Sans Mono' }
        if index == 2 { return 'Noto Sans Mono' }
    } else if family == GENERIC_CURSIVE {
        if index == 0 { return 'cursive' }
        if index == 1 || index == 2 { return 'DejaVu Sans' }
    } else if family == GENERIC_FANTASY {
        if index == 0 { return 'fantasy' }
        if index == 1 || index == 2 { return 'DejaVu Sans' }
    } else if family == GENERIC_SYSTEM_UI {
        if index == 0 { return 'system-ui' }
        if index == 1 { return 'sans-serif' }
        if index == 2 { return 'Roboto' }
        if index == 3 { return 'DejaVu Sans' }
        if index == 4 { return 'Noto Sans' }
    }
    return ''
}

// ---------------------------------------------------------------------------
// Platform candidate lists.

fn font_candidates_apple_generic_one(string path):font_choices_t {
    var c = font_choices_new()
    c.files.push(font_candidates_file(path))
    return c
}

// apple::defaults: the font with the forms of `han`; none for simplified ones, which PingFang SC, always there, draws.
fn font_candidates_apple_han(int han):vec<font_file_t> {
    var files = font_candidates_empty_files()
    if han == FONT_HAN_TRADITIONAL {
        files.push(font_candidates_face('/System/Library/PrivateFrameworks/FontServices.framework/Resources/Reserved/PingFangUI.ttc', 'PingFangTC-Regular'))
    } else if han == FONT_HAN_HONGKONG {
        files.push(font_candidates_face('/System/Library/PrivateFrameworks/FontServices.framework/Resources/Reserved/PingFangUI.ttc', 'PingFangHK-Regular'))
    } else if han == FONT_HAN_JAPANESE {
        files.push(font_candidates_file('/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc'))
    } else if han == FONT_HAN_KOREAN {
        files.push(font_candidates_face('/System/Library/Fonts/AppleSDGothicNeo.ttc', 'AppleSDGothicNeo-Regular'))
    }
    return files
}

pub fn font_candidates_apple(int han):font_candidates_t {
    var cand = font_candidates_new()
    cand.mono.push(font_candidates_file('/System/Library/Fonts/SFNSMono.ttf'))
    cand.mono.push(font_candidates_file('/System/Library/Fonts/Menlo.ttc'))
    cand.mono.push(font_candidates_file('/System/Library/Fonts/Monaco.ttf'))
    cand.ui.push(font_candidates_file('/System/Library/Fonts/SFNS.ttf'))
    cand.ui.push(font_candidates_file('/System/Library/Fonts/Helvetica.ttc'))
    cand.math.push(font_candidates_file('/System/Library/Fonts/Supplemental/STIXTwoMath.otf'))

    var cjk = font_choices_new()
    cjk.files.push(font_candidates_face('/System/Library/PrivateFrameworks/FontServices.framework/Resources/Reserved/PingFangUI.ttc', 'PingFangSC-Regular'))
    cjk.files.push(font_candidates_file('/System/Library/Fonts/Hiragino Sans GB.ttc'))
    cjk.files.push(font_candidates_file('/System/Library/Fonts/STHeiti Medium.ttc'))
    cjk.files.push(font_candidates_file('/System/Library/Fonts/STHeiti Light.ttc'))
    cand.fallbacks.push(cjk)

    var arabic = font_choices_new()
    arabic.files.push(font_candidates_file('/System/Library/Fonts/SFArabic.ttf'))
    arabic.files.push(font_candidates_file('/System/Library/Fonts/GeezaPro.ttc'))
    cand.fallbacks.push(arabic)

    var hebrew = font_choices_new()
    hebrew.files.push(font_candidates_file('/System/Library/Fonts/SFHebrew.ttf'))
    hebrew.files.push(font_candidates_file('/System/Library/Fonts/ArialHB.ttc'))
    cand.fallbacks.push(hebrew)

    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/Menlo.ttc'))
    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/Apple Symbols.ttf'))
    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/Apple Color Emoji.ttc'))
    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc'))
    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/AppleSDGothicNeo.ttc'))
    cand.emoji = 5

    if han == FONT_HAN_USER {
        cand.prefer_by_language()
    } else {
        cand.prefer(font_candidates_apple_han(han))
    }
    return cand
}

fn font_candidates_windows_join(string dir, string name):string {
    var sep = font_str_char(47)
    if font_str_contains_byte(dir, 92) { sep = font_str_char(92) }
    return font_str_join(dir, name, sep)
}

fn font_candidates_windows_choice(string dir, string a):font_choices_t {
    var c = font_choices_new()
    c.files.push(font_candidates_file(font_candidates_windows_join(dir, a)))
    return c
}

pub fn font_candidates_windows(int han, string fonts_dir):font_candidates_t {
    var cand = font_candidates_new()
    cand.mono.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'CascadiaMono.ttf')))
    cand.mono.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'consola.ttf')))
    cand.ui.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'segoeui.ttf')))
    cand.math.push(font_candidates_face(font_candidates_windows_join(fonts_dir, 'cambria.ttc'), 'CambriaMath'))

    var cjk = font_candidates_windows_choice(fonts_dir, 'msyh.ttc')
    cjk.files.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'simsun.ttc')))
    cand.fallbacks.push(cjk)
    var ar_he = font_candidates_windows_choice(fonts_dir, 'segoeui.ttf')
    ar_he.files.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'arial.ttf')))
    cand.fallbacks.push(ar_he)
    cand.fallbacks.push(font_candidates_windows_choice(fonts_dir, 'seguisym.ttf'))
    cand.fallbacks.push(font_candidates_windows_choice(fonts_dir, 'seguiemj.ttf'))
    cand.emoji = 3

    if han == FONT_HAN_TRADITIONAL || han == FONT_HAN_HONGKONG {
        var f = font_candidates_empty_files()
        f.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'msjh.ttc')))
        f.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'mingliu.ttc')))
        cand.prefer(f)
    } else if han == FONT_HAN_JAPANESE {
        var f = font_candidates_empty_files()
        f.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'YuGothM.ttc')))
        f.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'meiryo.ttc')))
        f.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'msgothic.ttc')))
        cand.prefer(f)
    } else if han == FONT_HAN_KOREAN {
        var f = font_candidates_empty_files()
        f.push(font_candidates_file(font_candidates_windows_join(fonts_dir, 'malgun.ttf')))
        cand.prefer(f)
    }
    return cand
}

pub fn font_candidates_windows_script_file(int script, int index):string {
    if index != 0 { return '' }
    if script == 1 { return 'estre.ttf' }
    if script == 2 { return 'mvboli.ttf' }
    if script == 3 { return 'Nirmala.ttc' }
    if script == 4 { return 'leelawui.ttf' }
    if script == 5 { return 'himalaya.ttf' }
    if script == 6 { return 'mmrtext.ttf' }
    if script == 7 { return 'malgun.ttf' }
    if script == 8 { return 'ebrima.ttf' }
    if script == 9 { return 'gadugi.ttf' }
    if script == 10 { return 'leelawui.ttf' }
    if script == 11 { return 'monbaiti.ttf' }
    return ''
}

pub fn font_candidates_windows_script(int cp):int {
    if cp >= 0x700 && cp < 0x750 { return 1 }
    if cp >= 0x780 && cp < 0x7c0 { return 2 }
    if (cp >= 0x900 && cp < 0xe00) || (cp >= 0x1cd0 && cp < 0x1d00) || (cp >= 0xa830 && cp < 0xa840) || (cp >= 0xa8e0 && cp < 0xa900) { return 3 }
    if cp >= 0xe00 && cp < 0xf00 { return 4 }
    if cp >= 0xf00 && cp < 0x1000 { return 5 }
    if (cp >= 0x1000 && cp < 0x10a0) || (cp >= 0xa9e0 && cp < 0xaa00) || (cp >= 0xaa60 && cp < 0xaa80) { return 6 }
    if (cp >= 0x1100 && cp < 0x1200) || (cp >= 0x3130 && cp < 0x3190) || (cp >= 0x3200 && cp < 0x3220) || (cp >= 0x3260 && cp < 0x3280) || (cp >= 0xa960 && cp < 0xa980) || (cp >= 0xac00 && cp < 0xd800) { return 7 }
    if (cp >= 0x1200 && cp < 0x13a0) || (cp >= 0x2d80 && cp < 0x2de0) || (cp >= 0xab00 && cp < 0xab30) { return 8 }
    if (cp >= 0x13a0 && cp < 0x1680) || (cp >= 0xab70 && cp < 0xabc0) { return 9 }
    if (cp >= 0x1780 && cp < 0x1800) || (cp >= 0x19e0 && cp < 0x1a00) { return 10 }
    if cp >= 0x1800 && cp < 0x18b0 { return 11 }
    return 0
}

pub fn font_candidates_windows_for_char(int cp, string fonts_dir):font_file_t {
    var script = font_candidates_windows_script(cp)
    var name = font_candidates_windows_script_file(script, 0)
    if name.len() == 0 { return font_file_t{} }
    return font_candidates_file(font_candidates_windows_join(fonts_dir, name))
}

pub fn font_candidates_web():font_candidates_t {
    var cand = font_candidates_new()
    cand.fallbacks.push(font_choices_new())
    return cand
}

pub fn font_candidates_unix(int han, string language, bool fontconfig_available):font_candidates_t {
    var cand = font_candidates_new()
    var lang = language
    if lang.len() == 0 { lang = 'zh-cn' }
    var common = !fontconfig_available
    if common {
        cand.mono.push(font_candidates_file('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf'))
        cand.mono.push(font_candidates_file('/usr/share/fonts/TTF/DejaVuSansMono.ttf'))
        cand.mono.push(font_candidates_file('/usr/share/fonts/liberation/LiberationMono-Regular.ttf'))
        cand.ui.push(font_candidates_file('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
        cand.ui.push(font_candidates_file('/usr/share/fonts/TTF/DejaVuSans.ttf'))
        cand.ui.push(font_candidates_file('/usr/share/fonts/noto/NotoSans-Regular.ttf'))
        cand.math.push(font_candidates_file('/usr/share/fonts/opentype/stix/STIXTwoMath-Regular.otf'))
        cand.math.push(font_candidates_file('/usr/share/fonts/opentype/lmodern/latinmodern-math.otf'))
        cand.math.push(font_candidates_file('/usr/share/fonts/texlive-lm-math/latinmodern-math.otf'))
    }

    if common {
        var cjk = font_choices_new()
        cjk.files.push(font_candidates_noto_cjk_file('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc', han))
        cjk.files.push(font_candidates_noto_cjk_file('/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc', han))
        cjk.files.push(font_candidates_file('/usr/share/fonts/truetype/wqy/wqy-microhei.ttc'))
        var cjk_q = font_str_concat('sans-serif:lang=', lang)
        var with_q = font_choices_with_query(cjk_q, cjk.files, 0x4e2d)
        cand.fallbacks.push(with_q)
    } else {
        var cjk = font_choices_new()
        var cjk_q = font_str_concat('sans-serif:lang=', lang)
        var with_q = font_choices_with_query(cjk_q, cjk.files, 0x4e2d)
        cand.fallbacks.push(with_q)
    }

    var arabic = font_choices_new()
    if common {
        arabic.files.push(font_candidates_file('/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf'))
        arabic.files.push(font_candidates_file('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
        arabic.files.push(font_candidates_file('/usr/share/fonts/TTF/DejaVuSans.ttf'))
    }
    var ar_q = font_choices_with_query('sans-serif:lang=ar', arabic.files, 0x628)
    cand.fallbacks.push(ar_q)

    var hebrew = font_choices_new()
    if common {
        hebrew.files.push(font_candidates_file('/usr/share/fonts/truetype/noto/NotoSansHebrew-Regular.ttf'))
        hebrew.files.push(font_candidates_file('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
        hebrew.files.push(font_candidates_file('/usr/share/fonts/TTF/DejaVuSans.ttf'))
    }
    var he_q = font_choices_with_query('sans-serif:lang=he', hebrew.files, 0x5d0)
    cand.fallbacks.push(he_q)

    var emoji = font_choices_new()
    if common { emoji.files.push(font_candidates_file('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf')) }
    var emoji_q = font_choices_with_query('emoji', emoji.files, 0x1f600)
    cand.fallbacks.push(emoji_q)
    cand.emoji = 3
    return cand
}

pub fn font_candidates_load(int platform, int han, string language, bool fontconfig_available, string windows_fonts_dir, vec<font_file_t> configured_mono, vec<font_file_t> configured_ui):font_candidates_t {
    var found = font_candidates_own(platform, han, language, fontconfig_available, windows_fonts_dir)
    found.put_configured(configured_mono, configured_ui)
    return found
}

fn font_candidates_t.put_configured(*self, vec<font_file_t> mono, vec<font_file_t> ui):void {
    self.mono = font_candidates_concat_files(mono, self.mono)
    self.ui = font_candidates_concat_files(ui, self.ui)
}

// candidates::fallback_files: UI fonts, then all fallbacks, deduplicated.
// Fontconfig query results are expected to already sit in each choice's files.
pub fn font_candidates_fallback_files(font_candidates_t found):vec<font_file_t> {
    var out = font_candidates_empty_files()
    var i = 0
    for i < found.ui.len() {
        if !font_candidates_file_in(out, found.ui[i]) { out.push(found.ui[i]) }
        i += 1
    }
    i = 0
    for i < found.ui_rest.len() {
        if !font_candidates_file_in(out, found.ui_rest[i]) { out.push(found.ui_rest[i]) }
        i += 1
    }
    i = 0
    for i < found.fallbacks.len() {
        var f = found.fallbacks[i].files
        var j = 0
        for j < f.len() {
            if !font_candidates_file_in(out, f[j]) { out.push(f[j]) }
            j += 1
        }
        i += 1
    }
    return out
}

// ---------------------------------------------------------------------------
// Android fallback XML parsing (candidates/android.rs::fallback_fonts).

// ---------------------------------------------------------------------------
// Pure fontconfig family matching helpers (fontconfig.rs).
