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

pub fn font_candidates_file(string path):font_file_t {
    return font_file_first(path)
}

// Apart from the lists that call it: a font_file_t written out for each push made them several times as long.
#inline never
fn font_files_add(ptr<vec<font_file_t>> files, string path):void { files.push(font_candidates_file(path)) }

#inline never
fn font_files_add_face(ptr<vec<font_file_t>> files, string path, string postscript):void { files.push(font_candidates_face(path, postscript)) }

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
    for var i = 0; i < files.len(); i += 1 {
        if font_candidates_file_equal(files[i], file) { return true }
    }
    return false
}

pub fn font_choices_new():font_choices_t {
    return font_choices_t{has_query: false, query: '', files: font_system_files_new(), has_probe: false, probe: 0}
}

fn font_choices_with_query(string query, vec<font_file_t> files, int probe):font_choices_t {
    return font_choices_t{has_query: true, query: query, files: files, has_probe: true, probe: probe}
}

pub fn font_candidates_new():font_candidates_t {
    return font_candidates_t{
        mono: font_system_files_new(),
        ui: font_system_files_new(),
        math: font_system_files_new(),
        mono_rest: font_system_files_new(),
        ui_rest: font_system_files_new(),
        fallbacks: vec<font_choices_t>.alloc(&ac.heap, font_choices_t{}, 0),
        emoji: 0,
    }
}

fn font_candidates_concat_files(vec<font_file_t> a, vec<font_file_t> b):vec<font_file_t> {
    var out = font_system_files_new()
    for var i = 0; i < a.len(); i += 1 {
        out.push(a[i])
    }
    for var i = 0; i < b.len(); i += 1 {
        out.push(b[i])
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
    for var i = 0; i < self.fallbacks.len(); i += 1 {
        next.push(self.fallbacks[i])
    }
    self.fallbacks.deinit()
    self.fallbacks = next
    self.emoji += 1
}

// ---------------------------------------------------------------------------
// Han glyph forms and CJK language tags (font/candidates.rs).

fn font_candidates_norm_tag(string tag):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < tag.len(); i += 1 {
        var b = tag[i]
        if b == 46 || b == 64 { break }
        if b == 95 { b = 45 }
        if b >= 65 && b <= 90 { b = (b + 32) as u8 }
        buf.push(b)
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
    for var i = 0; i <= tag.len(); i += 1 {
        if i == tag.len() || tag[i] == 45 {
            var n = i - start
            if n == wanted.len() {
                var same = true
                for var j = 0; j < n; j += 1 {
                    if tag[start + j] != wanted[j] { same = false; break }
                }
                if same { return true }
            }
            start = i + 1
        }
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
    for var i = 0; i < n; i += 1 {
        if tag[i] != lang[i] { return false }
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
    for var i = 0; i < user_languages.len(); i += 1 {
        var h = font_candidates_han_of(user_languages[i])
        if h >= 0 { return h }
    }
    return FONT_HAN_SIMPLIFIED
}

// The forms the first of the user's languages has, -1 for one without Han, and whether one of them is Chinese or Japanese:
// text in the first has some marks of the font for them, and for a reader of these the system parts Han from Latin letters.
fn font_candidates_of_user():(int, bool) {
    var languages = system_languages()
    var first = -1
    var parts = false
    for i in 0..languages.len() {
        var han = font_candidates_han_of(languages[i])
        if i == 0 { first = han }
        if han >= 0 && han != FONT_HAN_KOREAN { parts = true }
        languages[i].deinit()
    }
    languages.deinit()
    return (first, parts)
}

// The one the languages of the system's settings ask for.
fn font_candidates_han_of_user():int {
    var languages = system_languages()
    var han = font_candidates_han_preferred(languages, false, '')
    for i in 0..languages.len() { languages[i].deinit() }
    languages.deinit()
    return han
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
    return font_str_concat3('NotoSansCJK', region, '-Regular')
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
    font_files_add(&c.files, path)
    return c
}

// Spelled as on disk, decomposed, so that the other weights beside it are found.
const FONT_HIRAGINO = '/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc'
// The name of its cut for interfaces.
const FONT_HIRAGINO_INTERFACE = '.HiraKakuInterface-W4'

// apple::defaults: the font with the forms of `han`; none for simplified ones, which PingFang SC, always there, draws.
fn font_candidates_apple_han(int han):vec<font_file_t> {
    var files = font_system_files_new()
    if han == FONT_HAN_TRADITIONAL {
        font_files_add_face(&files, '/System/Library/PrivateFrameworks/FontServices.framework/Resources/Reserved/PingFangUI.ttc', 'PingFangTC-Regular')
    } else if han == FONT_HAN_HONGKONG {
        font_files_add_face(&files, '/System/Library/PrivateFrameworks/FontServices.framework/Resources/Reserved/PingFangUI.ttc', 'PingFangHK-Regular')
    } else if han == FONT_HAN_JAPANESE {
        font_files_add(&files, FONT_HIRAGINO)
    } else if han == FONT_HAN_KOREAN {
        font_files_add_face(&files, '/System/Library/Fonts/AppleSDGothicNeo.ttc', 'AppleSDGothicNeo-Regular')
    }
    return files
}

// What a slot of a fallback is for besides the characters that no font before it has (font_set_t.native).
pub const FONT_CUT_NONE = 0
// Han from 20 points up.
pub const FONT_CUT_LARGE = 1
// Marks that the system takes from a font of its own.
pub const FONT_CUT_SYMBOLS = 2

// The files by the names that the system's own text is drawn with, PingFang in its cut for interfaces and for the size.
fn font_candidates_native(vec<font_file_t> files, int cut):vec<font_file_t> {
    var out = font_system_files_new()
    for i in 0..files.len() {
        var f = files[i]
        if cut == FONT_CUT_LARGE {
            if f.postscript == 'PingFangSC-Regular' { f.postscript = '.PingFangUIDisplaySC-Regular' } else if f.postscript == 'PingFangTC-Regular' { f.postscript = '.PingFangUIDisplayTC-Regular' } else if f.postscript == 'PingFangHK-Regular' { f.postscript = '.PingFangUIDisplayHK-Regular' } else { continue }
        } else {
            if f.postscript == 'PingFangSC-Regular' { f.postscript = '.PingFangUITextSC-Regular' } else if f.postscript == 'PingFangTC-Regular' { f.postscript = '.PingFangUITextTC-Regular' } else if f.postscript == 'PingFangHK-Regular' { f.postscript = '.PingFangUITextHK-Regular' } else if f.path == FONT_HIRAGINO {
                f.has_postscript = true
                f.postscript = FONT_HIRAGINO_INTERFACE
            }
        }
        out.push(f)
    }
    return out
}

// The font the system takes some marks from, in the forms of `han`; none for Korean.
fn font_candidates_symbols(int han):vec<font_file_t> {
    var files = font_system_files_new()
    if han == FONT_HAN_JAPANESE {
        font_files_add_face(&files, FONT_HIRAGINO, FONT_HIRAGINO_INTERFACE)
        return files
    }
    var name = ''
    if han == FONT_HAN_SIMPLIFIED { name = '.CJKSymbolsFallbackSC-Regular' }
    if han == FONT_HAN_TRADITIONAL { name = '.CJKSymbolsFallbackTC-Regular' }
    if han == FONT_HAN_HONGKONG { name = '.CJKSymbolsFallbackHK-Regular' }
    if name.len() > 0 { font_files_add_face(&files, '/System/Library/Fonts/CJKSymbolsFallback.ttc', name) }
    return files
}

pub fn font_candidates_apple(int han):font_candidates_t {
    var cand = font_candidates_new()
    font_files_add(&cand.mono, '/System/Library/Fonts/SFNSMono.ttf')
    font_files_add(&cand.mono, '/System/Library/Fonts/Menlo.ttc')
    font_files_add(&cand.mono, '/System/Library/Fonts/Monaco.ttf')
    font_files_add(&cand.ui, '/System/Library/Fonts/SFNS.ttf')
    font_files_add(&cand.ui, '/System/Library/Fonts/Helvetica.ttc')
    font_files_add(&cand.math, '/System/Library/Fonts/Supplemental/STIXTwoMath.otf')

    var cjk = font_choices_new()
    font_files_add_face(&cjk.files, '/System/Library/PrivateFrameworks/FontServices.framework/Resources/Reserved/PingFangUI.ttc', 'PingFangSC-Regular')
    font_files_add(&cjk.files, '/System/Library/Fonts/Hiragino Sans GB.ttc')
    font_files_add(&cjk.files, '/System/Library/Fonts/STHeiti Medium.ttc')
    font_files_add(&cjk.files, '/System/Library/Fonts/STHeiti Light.ttc')
    cand.fallbacks.push(cjk)

    var arabic = font_choices_new()
    font_files_add(&arabic.files, '/System/Library/Fonts/SFArabic.ttf')
    font_files_add(&arabic.files, '/System/Library/Fonts/GeezaPro.ttc')
    cand.fallbacks.push(arabic)

    var hebrew = font_choices_new()
    font_files_add(&hebrew.files, '/System/Library/Fonts/SFHebrew.ttf')
    font_files_add(&hebrew.files, '/System/Library/Fonts/ArialHB.ttc')
    cand.fallbacks.push(hebrew)

    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/Menlo.ttc'))
    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/Apple Symbols.ttf'))
    cand.fallbacks.push(font_candidates_apple_generic_one('/System/Library/Fonts/Apple Color Emoji.ttc'))
    cand.fallbacks.push(font_candidates_apple_generic_one(FONT_HIRAGINO))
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
    if font_str_contains_byte(dir, 92) { return font_str_join(dir, name, '\\') }
    return font_str_join(dir, name, '/')
}

fn font_candidates_windows_choice(string dir, string a):font_choices_t {
    var c = font_choices_new()
    font_files_add(&c.files, font_candidates_windows_join(dir, a))
    return c
}

pub fn font_candidates_windows(int han, string fonts_dir):font_candidates_t {
    var cand = font_candidates_new()
    font_files_add(&cand.mono, font_candidates_windows_join(fonts_dir, 'CascadiaMono.ttf'))
    font_files_add(&cand.mono, font_candidates_windows_join(fonts_dir, 'consola.ttf'))
    font_files_add(&cand.ui, font_candidates_windows_join(fonts_dir, 'segoeui.ttf'))
    font_files_add_face(&cand.math, font_candidates_windows_join(fonts_dir, 'cambria.ttc'), 'CambriaMath')

    var cjk = font_candidates_windows_choice(fonts_dir, 'msyh.ttc')
    font_files_add(&cjk.files, font_candidates_windows_join(fonts_dir, 'simsun.ttc'))
    cand.fallbacks.push(cjk)
    var ar_he = font_candidates_windows_choice(fonts_dir, 'segoeui.ttf')
    font_files_add(&ar_he.files, font_candidates_windows_join(fonts_dir, 'arial.ttf'))
    cand.fallbacks.push(ar_he)
    cand.fallbacks.push(font_candidates_windows_choice(fonts_dir, 'seguisym.ttf'))
    cand.fallbacks.push(font_candidates_windows_choice(fonts_dir, 'seguiemj.ttf'))
    cand.emoji = 3

    if han == FONT_HAN_TRADITIONAL || han == FONT_HAN_HONGKONG {
        var f = font_system_files_new()
        font_files_add(&f, font_candidates_windows_join(fonts_dir, 'msjh.ttc'))
        font_files_add(&f, font_candidates_windows_join(fonts_dir, 'mingliu.ttc'))
        cand.prefer(f)
    } else if han == FONT_HAN_JAPANESE {
        var f = font_system_files_new()
        font_files_add(&f, font_candidates_windows_join(fonts_dir, 'YuGothM.ttc'))
        font_files_add(&f, font_candidates_windows_join(fonts_dir, 'meiryo.ttc'))
        font_files_add(&f, font_candidates_windows_join(fonts_dir, 'msgothic.ttc'))
        cand.prefer(f)
    } else if han == FONT_HAN_KOREAN {
        var f = font_system_files_new()
        font_files_add(&f, font_candidates_windows_join(fonts_dir, 'malgun.ttf'))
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
        font_files_add(&cand.mono, '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf')
        font_files_add(&cand.mono, '/usr/share/fonts/TTF/DejaVuSansMono.ttf')
        font_files_add(&cand.mono, '/usr/share/fonts/liberation/LiberationMono-Regular.ttf')
        font_files_add(&cand.ui, '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
        font_files_add(&cand.ui, '/usr/share/fonts/TTF/DejaVuSans.ttf')
        font_files_add(&cand.ui, '/usr/share/fonts/noto/NotoSans-Regular.ttf')
        font_files_add(&cand.math, '/usr/share/fonts/opentype/stix/STIXTwoMath-Regular.otf')
        font_files_add(&cand.math, '/usr/share/fonts/opentype/lmodern/latinmodern-math.otf')
        font_files_add(&cand.math, '/usr/share/fonts/texlive-lm-math/latinmodern-math.otf')
    }

    if common {
        var cjk = font_choices_new()
        cjk.files.push(font_candidates_noto_cjk_file('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc', han))
        cjk.files.push(font_candidates_noto_cjk_file('/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc', han))
        font_files_add(&cjk.files, '/usr/share/fonts/truetype/wqy/wqy-microhei.ttc')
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
        font_files_add(&arabic.files, '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf')
        font_files_add(&arabic.files, '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
        font_files_add(&arabic.files, '/usr/share/fonts/TTF/DejaVuSans.ttf')
    }
    var ar_q = font_choices_with_query('sans-serif:lang=ar', arabic.files, 0x628)
    cand.fallbacks.push(ar_q)

    var hebrew = font_choices_new()
    if common {
        font_files_add(&hebrew.files, '/usr/share/fonts/truetype/noto/NotoSansHebrew-Regular.ttf')
        font_files_add(&hebrew.files, '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
        font_files_add(&hebrew.files, '/usr/share/fonts/TTF/DejaVuSans.ttf')
    }
    var he_q = font_choices_with_query('sans-serif:lang=he', hebrew.files, 0x5d0)
    cand.fallbacks.push(he_q)

    var emoji = font_choices_new()
    if common {
        // Debian's place, Arch's, Fedora's and openSUSE's.
        font_files_add(&emoji.files, '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf')
        font_files_add(&emoji.files, '/usr/share/fonts/noto/NotoColorEmoji.ttf')
        font_files_add(&emoji.files, '/usr/share/fonts/google-noto-color-emoji-fonts/NotoColorEmoji.ttf')
        font_files_add(&emoji.files, '/usr/share/fonts/truetype/NotoColorEmoji.ttf')
    }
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
    var own_mono = self.mono
    var own_ui = self.ui
    self.mono = font_candidates_concat_files(mono, own_mono)
    self.ui = font_candidates_concat_files(ui, own_ui)
    own_mono.deinit()
    own_ui.deinit()
}

// Frees the lists of files but those of the fallbacks.
fn font_candidates_t.free_lists(*self):void {
    self.mono.deinit()
    self.ui.deinit()
    self.math.deinit()
    self.mono_rest.deinit()
    self.ui_rest.deinit()
}

// Frees all lists, for a caller that only looked at them.
pub fn font_candidates_t.deinit(*self):void {
    self.free_lists()
    for i in 0..self.fallbacks.len() { self.fallbacks[i].files.deinit() }
    self.fallbacks.deinit()
}

// candidates::fallback_files: UI fonts, then all fallbacks, deduplicated.
// Fontconfig query results are expected to already sit in each choice's files.
pub fn font_candidates_fallback_files(font_candidates_t found):vec<font_file_t> {
    var out = font_system_files_new()
    for var i = 0; i < found.ui.len(); i += 1 {
        if !font_candidates_file_in(out, found.ui[i]) { out.push(found.ui[i]) }
    }
    for var i = 0; i < found.ui_rest.len(); i += 1 {
        if !font_candidates_file_in(out, found.ui_rest[i]) { out.push(found.ui_rest[i]) }
    }
    for var i = 0; i < found.fallbacks.len(); i += 1 {
        var f = found.fallbacks[i].files
        for var j = 0; j < f.len(); j += 1 {
            if !font_candidates_file_in(out, f[j]) { out.push(f[j]) }
        }
    }
    return out
}

// ---------------------------------------------------------------------------
// Android fallback XML parsing (candidates/android.rs::fallback_fonts).

// ---------------------------------------------------------------------------
// Pure fontconfig family matching helpers (fontconfig.rs).
