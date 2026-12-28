import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL, text_grapheme_boundary_in}

int g_pass = 0
int g_fail = 0
bool g_squeeze = false
int g_glue_from = 0
int g_glue_to = 0
int g_resolve_calls = 0
int g_last_near = 0
int g_last_mark = 0
bool g_last_has_other = false

fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }

fn test_count(string text, int start, int end):int {
    var n = 0
    var at = core.text_edit_fit_boundary(text, start)
    for at < end {
        var info = core.text_edit_decode_at(text, at)
        if info.len <= 0 { break }
        at += info.len
        n += 1
    }
    return n
}

fn test_squeeze_pairs(string text, int start, int end):int {
    var n = 0
    var prev = -1
    var at = core.text_edit_fit_boundary(text, start)
    for at < end {
        var info = core.text_edit_decode_at(text, at)
        if info.len <= 0 { break }
        if prev == 0xff09 && info.cp == 0xff08 { n += 1 }
        prev = info.cp
        at += info.len
    }
    return n
}

// Every codepoint is 10 pixels wide; optionally （） squeeze by 5 across a seam.
fn test_width(anyptr ctx, string text, int start, int end):f32 {
    var n = test_count(text, start, end)
    var w = (n as f32) * (10.0 as f32)
    if g_squeeze { w = w - ((test_squeeze_pairs(text, start, end) as f32) * (5.0 as f32)) }
    return w
}

// Tab stops every 40 pixels; other codepoints 10 pixels.
fn test_tabbed_width(anyptr ctx, string text, int start, int end):f32 {
    var x = 0.0 as f32
    var at = core.text_edit_fit_boundary(text, start)
    for at < end {
        var info = core.text_edit_decode_at(text, at)
        if info.len <= 0 { break }
        if info.cp == 9 {
            x = (libc.floorf(x / (40.0 as f32)) + (1.0 as f32)) * (40.0 as f32)
        } else {
            x = x + (10.0 as f32)
        }
        at += info.len
    }
    return x
}

fn test_whole_true(anyptr ctx):bool { return true }
fn test_glued(anyptr ctx, int at):bool { return g_glue_from < at && at < g_glue_to }

fn test_resolver(anyptr ctx, int near, int mark, int other, bool has_other):core.text_wrap_glyph_t {
    g_resolve_calls += 1
    g_last_near = near
    g_last_mark = mark
    g_last_has_other = has_other
    var widen = 0
    if has_other { widen = 1 }
    return core.text_wrap_glyph_t{ok: true, slot: near % 7, glyph: mark % 1000, widen: widen}
}

fn line_is(string text, core.text_wrap_range_t line, string expected):bool {
    var s = core.text_edit_slice(text, line.start, line.end)
    var ok = s == expected
    s.deinit()
    return ok
}

fn main() {
    // --- UTF-8 decode / grapheme approximation -----------------------------
    var d = core.text_edit_decode_at('你', 0)
    check(d.valid && d.cp == 0x4f60 && d.len == 3, 'utf8 decode 3-byte')
    var d2 = core.text_edit_decode_at('A', 0)
    check(d2.valid && d2.cp == 65 && d2.len == 1, 'utf8 decode ascii')
    var d3 = core.text_edit_decode_at('你', 1)
    check(!d3.valid && d3.len == 1, 'utf8 decode invalid continuation lead')
    check(core.text_edit_fit_boundary('你', 2) == 0 && core.text_edit_fit_boundary('你', 3) == 3, 'fit boundary')
    var enc = vec<u8>.alloc(&ac.heap, 0, 0)
    core.text_edit_push_cp(&enc, 0x4f60)

    var emoji_text = 'a👍🏽b'
    check(core.text_edit_next_grapheme(emoji_text, 1) == 9, 'grapheme emoji modifier cluster')
    check(core.text_edit_prev_grapheme(emoji_text, 9) == 1, 'prev grapheme emoji cluster')
    check(core.text_edit_next_grapheme(emoji_text, 0) == 1, 'grapheme ascii')
    var zwj = 'AV👩‍💻X'
    check(core.text_edit_next_grapheme(zwj, 2) == 13, 'grapheme ZWJ cluster')
    check(core.text_edit_prev_grapheme(zwj, 13) == 2, 'prev grapheme ZWJ cluster')
    var flags = '🇺🇸🇨🇳'
    check(core.text_edit_next_grapheme(flags, 0) == 8 && core.text_edit_next_grapheme(flags, 8) == 16, 'grapheme regional indicator pairs')
    var combining = 'éx'
    check(core.text_edit_next_grapheme(combining, 0) == 3, 'grapheme combining mark')
    check(core.text_edit_next_grapheme('a\r\nb', 1) == 3, 'grapheme CRLF cluster')
    check(core.text_edit_is_grapheme_boundary(emoji_text, 1) && !core.text_edit_is_grapheme_boundary(emoji_text, 5), 'grapheme boundary check')
    var indic = 'क्ष'
    check(core.text_edit_next_grapheme(indic, 0) == indic.len(), 'Unicode 18 GB9c InCB conjunct grapheme')
    var spacing = 'का'
    check(core.text_edit_next_grapheme(spacing, 0) == spacing.len(), 'grapheme SpacingMark')
    var prepend = '؀a'
    check(core.text_edit_next_grapheme(prepend, 0) == prepend.len(), 'grapheme Prepend joins next')
    var zwj_latin = 'a‍b'
    check(core.text_edit_next_grapheme(zwj_latin, 0) == 4 && core.text_edit_next_grapheme(zwj_latin, 4) == 5, 'ZWJ only joins Extended_Pictographic')
    var keycap = '1️⃣'
    check(core.text_edit_next_grapheme(keycap, 0) == keycap.len(), 'grapheme keycap sequence')
    var hindi = 'हिन्दी'
    check(core.text_edit_next_grapheme(hindi, 0) == 6, 'grapheme Indic spacing/virama clusters')
    check(core.text_edit_is_grapheme_boundary(zwj_latin, 4) && !core.text_edit_is_grapheme_boundary(zwj_latin, 1), 'exact grapheme boundary context')
    check(core.text_edit_is_alphanumeric_cp(0x4e00) && core.text_edit_is_alphanumeric_cp(0x10400), 'Unicode alphanumeric property table')
    check(core.text_edit_is_alphanumeric_cp(0x1f600) == false && core.text_edit_is_whitespace_cp(0x85), 'Unicode symbol/whitespace property tables')
    var numeric_word = '123.45'
    check(core.text_edit_next_word(numeric_word, 0) == 6 && core.text_edit_prev_word(numeric_word, 6) == 0, 'UAX29 numeric mid-number word')
    var hebrew_word = 'א"ב'
    check(core.text_edit_next_word(hebrew_word, 0) == hebrew_word.len(), 'UAX29 Hebrew double quote word')
    var kata_word = 'カタカナ'
    check(core.text_edit_next_word(kata_word, 0) == kata_word.len(), 'UAX29 Katakana run is one word')
    check(core.text_edit_next_word('🇺🇸🇨🇳', 0) == 16, 'UAX29 RI pairs segment as flags, not alphanumeric words')

    // --- word boundaries ---------------------------------------------------
    var words = 'hello, big world'
    check(core.text_edit_next_word(words, 0) == 5, 'next_word hello')
    check(core.text_edit_next_word(words, 5) == 10, 'next_word skips punctuation')
    check(core.text_edit_prev_word(words, words.len()) == 11, 'prev_word world')
    check(core.text_edit_prev_word(words, 11) == 7, 'prev_word big')
    var wa = core.text_edit_word_at(words, 8)
    check(wa.start == 7 && wa.end == 10, 'word_at big')
    wa = core.text_edit_word_at(words, words.len())
    check(wa.start == 11 && wa.end == 16, 'word_at at end')
    var cjk_words = '你好，世界'
    check(core.text_edit_next_word(cjk_words, 0) == 3, 'next_word one CJK character')
    check(core.text_edit_next_word(cjk_words, 3) == 6, 'next_word second CJK character')
    check(core.text_edit_next_word(cjk_words, 6) == 12, 'next_word skips CJK comma')
    check(core.text_edit_prev_word(cjk_words, 15) == 12, 'prev_word CJK end')
    check(core.text_edit_word_is_word_approx('abc') && !core.text_edit_word_is_word_approx(' , '), 'word_is_word')
    check(core.text_edit_next_word("don't stop", 0) == 5, 'word apostrophe stays in word')

    // --- break opportunities and units -------------------------------------
    var m = core.text_wrap_measure_uniform(10.0 as f32)
    var units_text = '用 Rust 写CPU合成'
    var units = core.text_wrap_break_ranges(units_text, 0)
    check(units.len() == 6, 'CJK/Latin unit count')
    check(line_is(units_text, units[0], '用 '), 'unit 用 space')
    check(line_is(units_text, units[1], 'Rust '), 'unit Rust space')
    check(line_is(units_text, units[2], '写'), 'unit 写')
    check(line_is(units_text, units[3], 'CPU'), 'unit CPU')
    check(line_is(units_text, units[4], '合') && line_is(units_text, units[5], '成'), 'unit CJK split')
    units.deinit()
    units = core.text_wrap_break_ranges('well-known', 0)
    check(units.len() == 2 && line_is('well-known', units[0], 'well-') && line_is('well-known', units[1], 'known'), 'hyphen break')
    units.deinit()
    var zwsp_text = 'a​b'
    units = core.text_wrap_break_ranges(zwsp_text, 0)
    check(units.len() == 2 && line_is(zwsp_text, units[0], 'a​') && line_is(zwsp_text, units[1], 'b'), 'zero width space break')
    units.deinit()
    var nbsp_text = '10 km 1,000.5'
    units = core.text_wrap_break_ranges(nbsp_text, 0)
    check(units.len() == 2 && line_is(nbsp_text, units[0], '10 km ') && line_is(nbsp_text, units[1], '1,000.5'), 'NBSP and number stay together')
    units.deinit()
    units = core.text_wrap_break_ranges('a/b', 0)
    check(units.len() == 2 && line_is('a/b', units[0], 'a/') && line_is('a/b', units[1], 'b'), 'UAX14 break after solidus SY')
    units.deinit()
    var hebrew_hyphen = 'א-a'
    units = core.text_wrap_break_ranges(hebrew_hyphen, 0)
    check(units.len() == 1 && line_is(hebrew_hyphen, units[0], hebrew_hyphen), 'UAX14 LB21a Hebrew hyphen stays')
    units.deinit()
    var unicode_hyphen = 'a‐b'
    units = core.text_wrap_break_ranges(unicode_hyphen, 0)
    check(units.len() == 2 && line_is(unicode_hyphen, units[0], 'a‐') && line_is(unicode_hyphen, units[1], 'b'), 'UAX14 HH hyphen break')
    units.deinit()
    var number_currency = '$(12.35)%'
    units = core.text_wrap_break_ranges(number_currency, 0)
    check(units.len() == 1 && line_is(number_currency, units[0], number_currency), 'UAX14 LB25 numeric expression keeps together')
    units.deinit()

    // --- break_lines: unicode-ish and CJK punctuation ----------------------
    var lines = core.text_wrap_break_lines('你好吗，世界', 30.0 as f32, m)
    check(lines.len() == 3 && line_is('你好吗，世界', lines[0], '你好') && line_is('你好吗，世界', lines[1], '吗，世') && line_is('你好吗，世界', lines[2], '界'), 'CJK punctuation wraps without leading closers')
    lines.deinit()
    lines = core.text_wrap_break_lines('一二「三四」', 30.0 as f32, m)
    check(lines.len() == 3 && line_is('一二「三四」', lines[0], '一二') && line_is('一二「三四」', lines[1], '「三') && line_is('一二「三四」', lines[2], '四」'), 'opening punctuation stays with next char')
    lines.deinit()
    lines = core.text_wrap_break_lines('第一行\n第二行', 1000.0 as f32, m)
    check(lines.len() == 2 && line_is('第一行\n第二行', lines[0], '第一行') && line_is('第一行\n第二行', lines[1], '第二行'), 'newline forces break')
    lines.deinit()
    lines = core.text_wrap_break_lines('a\n\nb', 1000.0 as f32, m)
    check(lines.len() == 3 && line_is('a\n\nb', lines[0], 'a') && line_is('a\n\nb', lines[1], '') && line_is('a\n\nb', lines[2], 'b'), 'newline empty paragraph')
    lines.deinit()
    lines = core.text_wrap_break_lines('abcdefgh', 30.0 as f32, m)
    check(lines.len() == 3 && line_is('abcdefgh', lines[0], 'abc') && line_is('abcdefgh', lines[1], 'def') && line_is('abcdefgh', lines[2], 'gh'), 'long unit splits by grapheme')
    lines.deinit()
    lines = core.text_wrap_break_lines('👍🏽👍🏽👍🏽', 10.0 as f32, m)
    check(lines.len() == 3 && line_is('👍🏽👍🏽👍🏽', lines[0], '👍🏽') && line_is('👍🏽👍🏽👍🏽', lines[1], '👍🏽') && line_is('👍🏽👍🏽👍🏽', lines[2], '👍🏽'), 'graphemes never split')
    lines.deinit()

    // leading indent stays on the first line
    lines = core.text_wrap_break_lines('    hiya', 80.0 as f32, m)
    check(lines.len() == 1 && line_is('    hiya', lines[0], '    hiya'), 'leading indent fits')
    lines.deinit()
    lines = core.text_wrap_break_lines('    hiya', 60.0 as f32, m)
    check(lines.len() == 2 && line_is('    hiya', lines[0], '    hi') && line_is('    hiya', lines[1], 'ya'), 'leading indent split keeps first char')
    lines.deinit()
    lines = core.text_wrap_break_lines('  ab cd', 50.0 as f32, m)
    check(lines.len() == 2 && line_is('  ab cd', lines[0], '  ab') && line_is('  ab cd', lines[1], 'cd'), 'indent with first word then space break')
    lines.deinit()
    lines = core.text_wrap_break_lines('hello world foo', 120.0 as f32, m)
    check(lines.len() == 2 && line_is('hello world foo', lines[0], 'hello world') && line_is('hello world foo', lines[1], 'foo'), 'latin wrap trims trailing space')
    lines.deinit()
    lines = core.text_wrap_break_lines('hello world foo', 50.0 as f32, m)
    check(lines.len() == 3 && line_is('hello world foo', lines[0], 'hello') && line_is('hello world foo', lines[1], 'world') && line_is('hello world foo', lines[2], 'foo'), 'latin wraps words')
    lines.deinit()

    // editable wrapping keeps trailing spaces
    lines = core.text_wrap_break_editable_lines('hello ', 120.0 as f32, m)
    check(lines.len() == 1 && line_is('hello ', lines[0], 'hello '), 'editable keeps trailing space')
    lines.deinit()
    lines = core.text_wrap_break_editable_lines('   ', 120.0 as f32, m)
    check(lines.len() == 1 && line_is('   ', lines[0], '   '), 'editable spaces line')
    lines.deinit()
    lines = core.text_wrap_break_editable_lines('hello   world', 50.0 as f32, m)
    check(lines.len() == 2 && line_is('hello   world', lines[0], 'hello   ') && line_is('hello   world', lines[1], 'world'), 'editable wraps keeping spaces')
    lines.deinit()

    // --- measure extent / truncate -----------------------------------------
    var e = core.text_wrap_measure_extent('hello world', m)
    check(e.widest_line == 110.0 && e.min_width == 50.0, 'measure extent hello world')
    e = core.text_wrap_measure_extent('中文，你好', m)
    check(e.widest_line == 50.0 && e.min_width == 20.0, 'measure extent CJK punctuation')
    e = core.text_wrap_measure_extent('ab\ncdef', m)
    check(e.widest_line == 40.0 && e.min_width == 40.0, 'measure extent paragraphs')
    e = core.text_wrap_measure_extent('    hiya', m)
    check(e.widest_line == 80.0 && e.min_width == 80.0, 'min width includes indent')
    e = core.text_wrap_measure_extent('  ab cdef', m)
    check(e.widest_line == 90.0 && e.min_width == 40.0, 'min width with indent and second word')
    check(core.text_wrap_shrink_width('    hiya', m) == 80.0, 'shrink width is min width')
    check(core.text_wrap_truncate('abcdef', 0, 6, 30.0 as f32, m) == 3, 'truncate abcdef')
    check(core.text_wrap_truncate('ab cdef', 0, 7, 30.0 as f32, m) == 2, 'truncate drops trailing space')
    check(core.text_wrap_truncate('中文字', 0, 9, 25.0 as f32, m) == 6, 'truncate CJK')
    check(core.text_wrap_truncate('👍🏽x', 0, 10, 5.0 as f32, m) == 0, 'truncate emoji cluster')
    check(core.text_wrap_fit_graphemes('AV👩‍💻X', 0, 'AV👩‍💻X'.len(), 30.0 as f32, m) == 2, 'fit graphemes AV before ZWJ')
    lines = core.text_wrap_break_lines('    hiya', 80.0 as f32, m)
    check(lines.len() == 1, 'wrap at minimum width has no empty line')
    lines.deinit()

    // --- squeeze across seam -------------------------------------------------
    g_squeeze = true
    var sq = core.text_wrap_measure_custom(0 as anyptr, test_width as core.text_wrap_width_fn_t)
    var sq_text = '甲）（乙'
    lines = core.text_wrap_break_lines(sq_text, 35.0 as f32, sq)
    check(lines.len() == 1 && line_is(sq_text, lines[0], sq_text), 'squeeze lets punctuation fit joined')
    lines.deinit()
    e = core.text_wrap_measure_extent(sq_text, sq)
    check(e.widest_line == 35.0, 'squeeze extent widest line')
    check(core.text_wrap_truncate(sq_text, 0, sq_text.len(), 35.0 as f32, sq) == sq_text.len(), 'squeeze truncate')
    lines = core.text_wrap_break_lines(sq_text, 30.0 as f32, sq)
    check(lines.len() == 2 && line_is(sq_text, lines[0], '甲）') && line_is(sq_text, lines[1], '（乙'), 'squeeze not carried across break')
    lines.deinit()
    g_squeeze = false

    // --- tabs measured from line start -------------------------------------
    var tm = core.text_wrap_measure_custom(0 as anyptr, test_tabbed_width as core.text_wrap_width_fn_t)
    var tab_text = 'x \ty'
    e = core.text_wrap_measure_extent(tab_text, tm)
    check(e.widest_line == 50.0, 'tab width measured from line start')
    lines = core.text_wrap_break_lines(tab_text, 50.0 as f32, tm)
    check(lines.len() == 1 && line_is(tab_text, lines[0], tab_text), 'tab fits its line')
    lines.deinit()
    check(core.text_wrap_truncate(tab_text, 0, tab_text.len(), 50.0 as f32, tm) == tab_text.len(), 'tab truncate uses line width')
    var tab_text2 = 'x y\t\tz'
    lines = core.text_wrap_break_lines(tab_text2, 30.0 as f32, tm)
    check(lines.len() == 2 && line_is(tab_text2, lines[0], 'x y') && line_is(tab_text2, lines[1], 'z'), 'trailing tabs do not count width')
    lines.deinit()

    // --- glued measure (trait adaptation) ----------------------------------
    var text_g = 'see ada lovelace now'
    g_glue_from = 4; g_glue_to = 16
    var gm = core.text_wrap_measure_with_glued(m, test_glued as core.text_wrap_glued_fn_t)
    lines = core.text_wrap_break_lines(text_g, 120.0 as f32, gm)
    check(lines.len() == 3 && line_is(text_g, lines[0], 'see') && line_is(text_g, lines[1], 'ada lovelace') && line_is(text_g, lines[2], 'now'), 'glued text moves whole to next line')
    lines.deinit()
    e = core.text_wrap_measure_extent(text_g, gm)
    check(e.widest_line == 200.0 && e.min_width == 120.0, 'glued extent min width')
    lines = core.text_wrap_break_lines(text_g, 80.0 as f32, gm)
    check(lines.len() == 3 && line_is(text_g, lines[0], 'see') && line_is(text_g, lines[1], 'ada love') && line_is(text_g, lines[2], 'lace now'), 'glued wider than line splits by grapheme')
    lines.deinit()
    g_glue_from = 0; g_glue_to = 0

    // --- whole_line tracked wrapping ---------------------------------------
    var wm = core.text_wrap_measure_with_whole_line(m, test_whole_true as core.text_wrap_whole_fn_t)
    lines = core.text_wrap_break_lines('    hiya', 30.0 as f32, wm)
    check(lines.len() == 2 && line_is('    hiya', lines[0], '    h') && line_is('    hiya', lines[1], 'iya'), 'whole_line tracked wrap keeps indent')
    lines.deinit()

    // --- clamp lines --------------------------------------------------------
    var cl = core.text_wrap_clamp_lines('hello world again', 50.0 as f32, 1, 10.0 as f32, m)
    check(cl.clamped && cl.lines.len() == 1 && line_is('hello world again', cl.lines[0], 'hell'), 'clamp_lines truncates with ellipsis room')
    cl.lines.deinit()
    cl = core.text_wrap_clamp_lines('hello', 100.0 as f32, 1, 10.0 as f32, m)
    check(!cl.clamped && cl.lines.len() == 1 && line_is('hello', cl.lines[0], 'hello'), 'clamp_lines no clamp when fit')
    cl.lines.deinit()

    // --- Paragraphs dir cache ----------------------------------------------
    var para_text = 'hello\nשלום\nabc'
    var paras = core.text_wrap_paragraphs_new(para_text)
    check(paras.dir(2) == TEXT_DIRECTION_LTR, 'paragraphs LTR first')
    check(paras.has_cache && paras.cache_start == 0 && paras.cache_end == 6, 'paragraphs cache bounds first')
    check(paras.dir(8) == TEXT_DIRECTION_RTL && paras.cache_start == 6 && paras.cache_end == 15, 'paragraphs RTL cache after newline')
    check(paras.dir(15) == TEXT_DIRECTION_LTR && paras.cache_start == 15, 'paragraphs cache third paragraph')
    check(core.text_wrap_paragraph_dir_at('abc\n', 4) == TEXT_DIRECTION_LTR, 'paragraph dir at end empty')

    // --- punctuation context state -----------------------------------------
    var quote_text = '他说“你好”。'
    var pctx = core.text_wrap_punctuation_context_new(quote_text, 0 as anyptr, test_resolver as core.text_wrap_punct_resolve_fn_t)
    g_resolve_calls = 0
    var qg = pctx.glyph(6, 0x201c)
    check(qg.ok && qg.slot == 0x8bf4 % 7 && g_last_near == 0x8bf4 && g_last_mark == 0x201c && g_last_has_other, 'opening curly quote picks preceding CJK neighbour')
    var cg = pctx.glyph(15, 0x201d)
    check(cg.ok && g_last_mark == 0x201d && g_last_has_other && g_last_near == 0x8bf4, 'closing curly quote pairs backward')
    // a pair with no outer neighbours takes the first CJK inside whose font has both quotes
    var inner = core.text_wrap_punctuation_context_new('“你好”', 0 as anyptr, test_resolver as core.text_wrap_punct_resolve_fn_t)
    var ig = inner.glyph(0, 0x201c)
    check(ig.ok && g_last_near == 0x4f60 && g_last_mark == 0x201c && g_last_has_other, 'quote pair alone checks inside CJK with its mate')
    // unmatched opening quote with Latin neighbours resolves to nothing
    var unmatched = core.text_wrap_punctuation_context_new('a“b', 0 as anyptr, test_resolver as core.text_wrap_punct_resolve_fn_t)
    g_resolve_calls = 0
    var ug = unmatched.glyph(1, 0x201c)
    check(!ug.ok && g_resolve_calls == 0, 'unmatched quote with Latin neighbours unresolved')
    // repeated ellipses share one decision over the run
    var ell = core.text_wrap_punctuation_context_new('中……文', 0 as anyptr, test_resolver as core.text_wrap_punct_resolve_fn_t)
    g_resolve_calls = 0
    var eg = ell.glyph(3, 0x2026)
    check(eg.ok && g_last_near == 0x4e2d && g_resolve_calls == 1 && ell.repeated_start == 3 && ell.repeated_end == 9, 'contextual ellipsis mark cached over run')
    var eg2 = ell.glyph(6, 0x2026)
    check(eg2.ok && g_resolve_calls == 1 && eg2.glyph == eg.glyph, 'repeated punctuation reuses cached glyph')
    // neighbour scanning stops at line breaks
    var nb = core.text_wrap_punctuation_neighbour_forward('中\n文', 3, 0x2026)
    check(!nb.has_char && nb.distance == 1, 'neighbour stops at newline')

    // --- incremental Wrapped cache matches wrapping from scratch -----------
    // The lines belong to the caller (Editor::lines), as in Rust's Wrapped::rewrap.
    var wrapped = core.text_wrap_wrapped_new()
    wrapped.measured = true
    var wlines = vec<core.text_wrap_range_t>.alloc(&ac.heap, core.text_wrap_range_t{}, 0)
    var wt = core.text_edit_clone('hello world foo')
    wrapped.rewrap(wt, 50.0 as f32, 7 as u32, 9 as u64, m, &wlines)
    check(wlines.len() == 3 && line_is(wt, wlines[0], 'hello ') && line_is(wt, wlines[1], 'world ') && line_is(wt, wlines[2], 'foo'), 'wrapped editable lines')
    check(wrapped.widths.len() == 3 && wrapped.widths[0] == 60.0 && wrapped.widths[1] == 60.0 && wrapped.widths[2] == 30.0, 'wrapped measured widths')
    check(wrapped.widest() == 60.0, 'wrapped widest')
    wt.deinit()
    wlines.deinit()
    wrapped.deinit()

    // Han characters are stepped over without their classes: the rules, asked directly, agree on every one.
    var han = string.alloc(&ac.heap, '一一a'.ref(), 7)
    var to = han.ref() as int
    var agree = true
    var cp = 0x4000
    for cp < 0xa000 {
        var k = 0
        for k < 2 {
            // It stands before a Han character, then behind one.
            var at = to + k * 3
            *(at as anyptr as ptr<u8>) = (0xe0 | (cp >> 12)) as u8
            *((at + 1) as anyptr as ptr<u8>) = (0x80 | ((cp >> 6) & 63)) as u8
            *((at + 2) as anyptr as ptr<u8>) = (0x80 | (cp & 63)) as u8
            if !text_grapheme_boundary_in(han, 0, 7, 3) || !text_grapheme_boundary_in(han, 0, 7, 6) { agree = false }
            if core.text_edit_next_grapheme(han, 0) != 3 || core.text_edit_next_grapheme(han, 3) != 6 { agree = false }
            k += 1
        }
        cp += 1
    }
    check(agree, 'every character from U+4000 to U+9FFF is a grapheme of its own')
    han.deinit()
    check(core.text_edit_next_grapheme('中︀a', 0) == 6, 'a variation selector (U+FE00) stays with its character')

    println('text_edit_wrap tests:', g_pass, 'passed,', g_fail, 'failed')
}
