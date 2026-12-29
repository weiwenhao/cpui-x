import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{
    TEXT_DIRECTION_LTR, font_feature_on, font_feature_t, font_mono, font_set_default, font_set_t, font_spec_bytes,
    font_spec_t, font_ui, punctuation_contextual, text_utf8_at,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/text/glyphs/tests.rs: per-character advances, contextual punctuation
// chosen from the whole run, ranges cut from it (Frame::text_in, advances_in, measure_in), optical
// sizes, emoji sequences and the OpenType features of a family. Renderer::offscreen_with is core's
// offscreen with a font set; GlyphCache's own calls are the font system's, which shapes as it
// does. Not ported: contextual_ranges_require_valid_utf8_boundaries, which catches the panics of
// ranges that split a character (no unwinding in nax).

const MARKS = '‘’“”–—―‥…·‧※†‡•‰′″‵‾‐‖¡¿§¶․'

// The generated fonts, kept for as long as the test runs.
vec<vec<u8>> g_fonts = []
bool g_fonts_ready = false

fn generated(vec<u8> bytes):font_spec_t {
    if !g_fonts_ready {
        g_fonts = vec<vec<u8>>.alloc(&ac.heap, vec<u8>.alloc(&ac.heap, 0 as u8, 0), 0)
        g_fonts_ready = true
    }
    g_fonts.push(bytes)
    return font_spec_bytes(&bytes[0] as anyptr, bytes.len())
}

// `c` as UTF-8.
fn enc(int c):string {
    var cps = vec<int>.alloc(&ac.heap, 0, 0)
    cps.push(c)
    return tk.test_font_text(cps)
}

fn close(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.01
}

fn abs(f32 a):f32 {
    if a < 0.0 { return -a }
    return a
}

// Bytes a..b of `text`.
fn slice_of(string text, int a, int b):string {
    return string.alloc(&ac.heap, (text.ref() as int + a) as anyptr, b - a)
}

fn sum(vec<f32> values):f32 {
    var total = 0.0 as f32
    var i = 0
    for i < values.len() {
        total += values[i]
        i += 1
    }
    return total
}

// Space-separated whole numbers as advances.
fn fl(string spec):vec<f32> {
    var out = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    var v = 0
    var seen = false
    var i = 0
    for i <= spec.len() {
        if i == spec.len() || spec[i] == 32 {
            if seen { out.push(v as f32) }
            v = 0
            seen = false
        } else {
            v = v * 10 + ((spec[i] as int) - 48)
            seen = true
        }
        i += 1
    }
    return out
}

fn same(vec<f32> a, vec<f32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if !close(a[i], b[i]) { return false }
        i += 1
    }
    return true
}

fn show(vec<f32> values):string {
    var out = ' ['
    var i = 0
    for i < values.len() {
        if i > 0 { out = tk.cat(out, ' ') }
        out = tk.cat(out, tk.itoa(libc.roundf(values[i] * 100.0) as int))
        i += 1
    }
    return tk.cat(out, ']/100')
}

fn repeat(string text, int n):string {
    var out = ''
    var i = 0
    for i < n {
        out = tk.cat(out, text)
        i += 1
    }
    return out
}

// The code points of `text`.
fn chars_of(string text):vec<int> {
    return tk.test_font_chars(text)
}

fn contextual(int c):bool {
    return punctuation_contextual(c)
}

bool g_context_ready = false
font_spec_t g_latin = font_spec_t{}
font_spec_t g_cjk = font_spec_t{}

fn contextual_specs() {
    if g_context_ready { return }
    var latin = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    var c = 32
    for c <= 126 {
        latin.push(tk.test_font_glyph(c, 500, 0, 0, 500, 700))
        c += 1
    }
    var extra = chars_of(tk.cat(MARKS, '±≤★×'))
    var i = 0
    for i < extra.len() {
        latin.push(tk.test_font_glyph(extra[i], 500, 0, 0, 500, 700))
        i += 1
    }
    g_latin = generated(tk.test_font_font_with_glyphs('TestContextLatin', latin))
    var cjk = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    var chars = chars_of(tk.cat('处不好仅你使用编写他说就走了中文的马丁路德01 ±≤★×。Ａ・ー￩', MARKS))
    i = 0
    for i < chars.len() {
        var k = chars[i]
        if k == 0x3002 {
            cjk.push(tk.test_font_glyph(k, 1000, 100, 0, 400, 300))
        } else if k == 0x201c {
            cjk.push(tk.test_font_glyph(k, 1000, 600, 400, 900, 700))
        } else if k == 0x201d {
            cjk.push(tk.test_font_glyph(k, 1000, 100, 400, 400, 700))
        } else {
            cjk.push(tk.test_font_glyph(k, 1000, 0, 0, 1000, 700))
        }
        i += 1
    }
    g_cjk = generated(tk.test_font_font_with_glyphs('TestContextCJK', cjk))
    g_context_ready = true
}

// A Latin font of 500 units and a CJK one of 1000, both with the contextual marks.
fn contextual_fonts():font_set_t {
    contextual_specs()
    var fonts = font_set_default()
    fonts.ui.push(g_latin)
    fonts.ui.push(g_cjk)
    fonts.mono.push(g_latin)
    return fonts
}

// One renderer per scale with the contextual fonts, cleared before each draw.
bool g_context_renderers = false
core.offscreen_t g_context1 = core.offscreen_t{}
core.offscreen_t g_context2 = core.offscreen_t{}

fn context_renderer(int scale):ptr<core.offscreen_t> {
    if !g_context_renderers {
        g_context1 = core.offscreen_with_fonts(400.0, 40.0, 1.0, contextual_fonts())
        g_context2 = core.offscreen_with_fonts(400.0, 40.0, 2.0, contextual_fonts())
        g_context_renderers = true
    }
    if scale == 2 { return &g_context2 }
    return &g_context1
}

fn white():r.color_t {
    return r.color_hex(0xffffff)
}

// The bytes where each character of `text` starts.
fn starts_of(string text):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < text.len() {
        out.push(i)
        i = text_utf8_at(text, i)[1]
    }
    return out
}

fn emoji_sequences_are_composed_by_the_emoji_font() {
    var o = core.offscreen_new(200.0, 40.0, 1.0)
    var fonts = &o.font_system
    // Nothing to compare without a color emoji font.
    if !fonts.emoji_face('😀')[0] || !fonts.sequence(14.0, tk.cat('😀', enc(0xfe0f)))[0] { return }
    var font = font_ui(20.0)
    var single = fonts.measure(font, '😀')
    tk.check(single > 0.0, 'emoji: a single emoji is drawn')
    var units = vec<string>.alloc(&ac.heap, '', 0)
    units.push(tk.cat('❤', enc(0xfe0f)))
    units.push(tk.cat('👍', enc(0x1f3fd)))
    units.push(tk.cat3(tk.cat('👨', enc(0x200d)), tk.cat('👩', enc(0x200d)), '👧'))
    units.push('🇨🇳')
    units.push(tk.cat3('1', enc(0xfe0f), enc(0x20e3)))
    var i = 0
    for i < units.len() {
        var unit = units[i]
        var seq = fonts.sequence(14.0, unit)
        if !seq[0] {
            i += 1
            continue
        }
        var shaped = seq[1]
        // Only these two compose in every emoji font; others may yield several glyphs.
        if i < 2 { tk.check(shaped.glyphs.len() == 1, tk.cat3('emoji: composed to one glyph: ', unit, tk.itoa(shaped.glyphs.len()))) }
        tk.check(shaped.advance() > 0.0, tk.cat('emoji: the sequence has width: ', unit))
        var width = fonts.measure(font, unit)
        tk.check(close(width, shaped.advance() * 20.0), tk.cat('emoji: measured as shaped: ', unit))
        // Surrounding text adds linearly: measure and draw segment alike.
        var around = fonts.measure(font, tk.cat3('a', unit, 'b'))
        var ends = fonts.measure(font, 'ab')
        tk.check(close(around - ends, width), tk.cat('emoji: surrounding text adds linearly: ', unit))
        i += 1
    }
    // Two layers, the second moving back, take one layer's width.
    var layered = r.shaped_glyphs_new()
    layered.glyphs.push(r.shaped_glyph_pos_t{id: 1, dx: 0.0, dy: 0.0, advance: 1.0})
    layered.glyphs.push(r.shaped_glyph_pos_t{id: 2, dx: -1.0, dy: 0.0, advance: 1.0})
    tk.check(close(layered.advance(), 1.0), 'emoji: layered glyphs take one layer')
    // Text presentation is not composed; its width is that of the visible characters.
    var marked = tk.cat('a', enc(0xfe0f))
    tk.check(!fonts.sequence(14.0, marked)[0], 'emoji: a letter with a selector is not an emoji')
    tk.check(close(fonts.measure(font, 'a'), fonts.measure(font, marked)), 'emoji: the selector takes no width')
}

// Per-character advances of shaped text come from the drawn line: they add up to the measured
// width, and each running sum is where the next glyph is drawn.
fn advances_of_shaped_text_follow_the_line() {
    var o = core.offscreen_new(200.0, 40.0, 1.0)
    var fonts = &o.font_system
    var font = font_ui(24.0)
    var text = 'AVATAR To'
    var chars = chars_of(text)
    var advances = fonts.advances_of(font, text)
    tk.check(advances.len() == chars.len(), 'shaped advances: one per character')
    var total = sum(advances)
    var width = fonts.measure(font, text)
    tk.check(abs(total - width) < 0.001, 'shaped advances: add up to the width')
    var line = r.text_system_layout_font(fonts, font, text, -1).line
    tk.check(line.glyphs.len() == chars.len(), 'shaped advances: one glyph per letter')
    var pen = 0.0 as f32
    var follows = line.glyphs.len() == advances.len()
    var i = 0
    for i < line.glyphs.len() && i < advances.len() {
        if abs(line.glyphs[i].x - pen) >= 0.001 { follows = false }
        pen += advances[i]
        i += 1
    }
    tk.check(follows, 'shaped advances: each running sum is where the next glyph is drawn')
    // System interface fonts kern these pairs, which per-character advances would miss.
    var plain = 0.0 as f32
    i = 0
    for i < chars.len() {
        plain += fonts.measure(font, enc(chars[i]))
        i += 1
    }
    if tk.is_apple() { tk.check(total < plain - 1.0, 'shaped advances: kerned narrower than per character') }
}

// Text laid out per character adds up to its measured width too, squeezed punctuation and emoji
// sequences included.
fn advances_of_unshaped_text_add_up_to_the_measured_width() {
    var o = core.offscreen_new(200.0, 40.0, 1.0)
    var fonts = &o.font_system
    var font = font_ui(20.0)
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('你好，「世界」。')
    texts.push(tk.cat3('1👍', enc(0x1f3fd), '2'))
    texts.push('12:30')
    var i = 0
    for i < texts.len() {
        var advances = fonts.advances_of(font, texts[i])
        tk.check(advances.len() == chars_of(texts[i]).len(), tk.cat('unshaped advances: one per character: ', texts[i]))
        tk.check(abs(sum(advances) - fonts.measure(font, texts[i])) < 0.001, tk.cat('unshaped advances: add up: ', texts[i]))
        i += 1
    }
}

fn check_run(string text, vec<f32> expected) {
    var font = font_ui(20.0)
    var scale = 1
    for scale <= 2 {
        var o = context_renderer(scale)
        o.target.state.invalidate()
        var frame = o.target.begin()
        frame.fonts = &o.font_system
        var all = frame.bounds_rect()
        var width = frame.measure(font, text)
        var advances = frame.advances(font, text)
        var pen = frame.text(font, 10.0, 30.0, text, white(), all)
        var dash = frame.advance(font, 0x2014)
        o.target.end(true)
        var name = tk.cat3(text, ' at ', tk.itoa(scale))
        tk.check(close(width, sum(advances)), tk.cat('run: the advances add up: ', name))
        tk.check(close(width + 10.0, pen), tk.cat('run: drawn as measured: ', name))
        tk.check(same(advances, expected), tk.cat3('run: advances: ', name, tk.cat(show(advances), show(expected))))
        tk.check(close(dash, 10.0), 'run: a dash alone takes the first font')
        scale += 1
    }
}

// `text` with its ASCII letters replaced by digits, which no font shapes.
fn digits_of(string text):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < text.len() {
        var b = text[i]
        if (b >= 65 && b <= 90) || (b >= 97 && b <= 122) {
            out.push(49 as u8)
        } else {
            out.push(b)
        }
        i += 1
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn check_contextual_marks(string text, vec<f32> expected) {
    var font = font_ui(20.0)
    var digits = digits_of(text)
    var shaped = tk.cat3('a', enc(10), text)
    tk.check(!r.text_is_complex(digits), tk.cat('marks: digits are laid out per character: ', digits))
    tk.check(r.text_is_complex(shaped), tk.cat('marks: letters are shaped: ', text))
    var runs = vec<string>.alloc(&ac.heap, '', 0)
    runs.push(text)
    runs.push(digits)
    runs.push(shaped)
    var scale = 1
    for scale <= 2 {
        var o = context_renderer(scale)
        var k = 0
        for k < runs.len() {
            var run = runs[k]
            o.target.state.invalidate()
            var frame = o.target.begin()
            frame.fonts = &o.font_system
            var all = frame.bounds_rect()
            var width = frame.measure(font, run)
            var advances = frame.advances(font, run)
            var pen = frame.text(font, 10.0, 30.0, run, white(), all)
            o.target.end(true)
            var name = tk.cat3(run, ' at ', tk.itoa(scale))
            tk.check(close(width, sum(advances)), tk.cat('marks: the advances add up: ', name))
            tk.check(close(width + 10.0, pen), tk.cat('marks: drawn as measured: ', name))
            var chars = chars_of(run)
            var marks = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
            var i = 0
            for i < chars.len() && i < advances.len() {
                if contextual(chars[i]) { marks.push(advances[i]) }
                i += 1
            }
            tk.check(same(marks, expected), tk.cat3('marks: ', name, tk.cat(show(marks), show(expected))))
            k += 1
        }
        scale += 1
    }
}

fn contextual_quote_examples() {
    check_contextual_marks('the word “你好” means', fl('10 10'))
    check_contextual_marks('使用“Rust”编写', fl('20 20'))
    check_contextual_marks('使用 “Rust” 编写', fl('20 20'))
    check_contextual_marks('他说“OK”就走了', fl('20 20'))
    check_contextual_marks('“Hello,” 他说', fl('20 20'))
    check_contextual_marks('“中文” is Chinese', fl('10 10'))
    check_contextual_marks('“你A”', fl('20 20'))
    check_contextual_marks('“A你”', fl('20 20'))
    check_contextual_marks('“Apple 的 iPhone”', fl('20 20'))
    check_contextual_marks('“Hello”', fl('10 10'))
}

fn contextual_dash_and_other_mark_examples() {
    check_contextual_marks('处——不', fl('20 20'))
    check_contextual_marks('处—不', fl('20'))
    check_contextual_marks('好…', fl('20'))
    check_contextual_marks('中文 — 中文', fl('20'))
    check_contextual_marks('中文—English', fl('10'))
    check_contextual_marks('English—中文', fl('10'))
    check_contextual_marks('wait…中文', fl('10'))
    check_contextual_marks('English——中文', fl('20 20'))
    check_contextual_marks('English……中文', fl('20 20'))
    check_contextual_marks('中文—–English', fl('10 10'))
    check_contextual_marks('马丁·路德', fl('20'))
    check_contextual_marks('a·b', fl('10'))
    var marks = chars_of('–—―‥…·‧※†‡•‰′″‵‾‐‖¡¿§¶․')
    var i = 0
    for i < marks.len() {
        var mark = enc(marks[i])
        check_contextual_marks(tk.cat3('好 ', mark, ' 不'), fl('20'))
        var mixed = fl('10')
        if marks[i] == 0xb7 || marks[i] == 0x2027 { mixed = fl('20') }
        check_contextual_marks(tk.cat3('好 ', mark, ' a'), mixed)
        i += 1
    }
}

fn contextual_nested_and_unpaired_quotes() {
    check_contextual_marks('好 “a “你” b” 不', fl('20 10 10 20'))
    check_contextual_marks('a ‘好 ‘x’ 不’ b', fl('10 20 20 10'))
    check_contextual_marks('“‘你好’”', fl('20 20 20 20'))
    check_contextual_marks('“你好', fl('20'))
    check_contextual_marks('好“', fl('20'))
    check_contextual_marks('”好', fl('20'))
    check_contextual_marks('好”', fl('20'))
    check_contextual_marks('好“a', fl('20'))
    check_contextual_marks('好”a', fl('10'))
    check_contextual_marks('a“好', fl('10'))
    check_contextual_marks('a”好', fl('20'))
}

fn contextual_apostrophes() {
    check_contextual_marks('don’t', fl('10'))
    check_contextual_marks('中文’s', fl('10'))
    check_contextual_marks('你’好', fl('20'))
    check_contextual_marks('‘don’t’', fl('10 10 10'))
    check_contextual_marks('好 ‘don’t’ 不', fl('20 10 20'))
}

fn contextual_search_stops_at_line_breaks_and_the_scan_limit() {
    var stops = vec<int>.alloc(&ac.heap, 0, 0)
    stops.push(10)
    stops.push(13)
    stops.push(0x2028)
    stops.push(0x2029)
    var i = 0
    for i < stops.len() {
        var stop = enc(stops[i])
        check_contextual_marks(tk.cat3('好 “a', stop, 'a” b'), fl('20 10'))
        check_contextual_marks(tk.cat3('好', stop, ' ——a'), fl('10 10'))
        i += 1
    }
    var edge = repeat(' ', 255)
    check_contextual_marks(tk.cat3('好 “', edge, '” a'), fl('20 20'))
    check_contextual_marks(tk.cat3('好', edge, '——a'), fl('20 10'))
    check_contextual_marks(tk.cat3('a——', edge, '好'), fl('10 20'))
    var gap = repeat(' ', 257)
    check_contextual_marks(tk.cat3('好 “', gap, '” a'), fl('20 10'))
    check_contextual_marks(tk.cat3('好', gap, '——'), fl('10 10'))
}

fn contextual_punctuation_can_use_the_following_font() {
    check_run('——不仅', fl('20 20 20 20'))
    check_run('——不仅a', fl('20 20 20 20 10'))
    check_run('Ａ——', fl('20 20 20'))
    check_run('・——', fl('20 20 20'))
    check_run('ー——', fl('20 20 20'))
    check_run('￩——a', fl('20 10 10 10'))
    check_run('好1—— 好', fl('20 10 20 20 10 20'))
}

fn contextual_runs_keep_the_stack_order_for_other_neutral_characters() {
    check_run('好1 ±≤★×', fl('20 10 10 10 10 10 10'))
    check_run('a好1 ±≤★×', fl('10 20 10 10 10 10 10 10'))
    check_run('a好 不', fl('10 20 10 20'))
    check_run('aＡ1', fl('10 20 10'))
}

fn contextual_quotes_squeeze_using_the_drawn_glyph() {
    check_run('好。”a', fl('20 20 10 10'))
    check_run('好。”', fl('20 10 20'))
}

fn contextual_carets_use_the_full_run() {
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, contextual_fonts())
    var fonts = &o.font_system
    var font = font_ui(20.0)
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('——好')
    texts.push('好。”')
    var xs = vec<vec<f32>>.alloc(&ac.heap, fl('0'), 0)
    xs.push(fl('0 20 40'))
    xs.push(fl('0 20 30'))
    var t = 0
    for t < texts.len() {
        var text = texts[t]
        var starts = starts_of(text)
        var i = 0
        for i < starts.len() {
            var x = xs[t][i]
            var actual = fonts.caret_x(font, text, TEXT_DIRECTION_LTR, starts[i])
            tk.check(close(actual, x), tk.cat3('carets: ', text, tk.cat(' at ', tk.itoa(starts[i]))))
            tk.check(fonts.index_at(font, text, TEXT_DIRECTION_LTR, x) == starts[i], tk.cat3('carets: hit testing ', text, tk.itoa(i)))
            i += 1
        }
        t += 1
    }
}

type range_case_t = struct {
    string text
    string split
    f32 mark
}

fn contextual_ranges_keep_the_whole_run_decisions() {
    var font = font_ui(20.0)
    var cases = vec<range_case_t>.alloc(&ac.heap, range_case_t{}, 0)
    cases.push(range_case_t{text: '好——a', split: '好—', mark: 20.0})
    cases.push(range_case_t{text: tk.cat3('a好', enc(10), '——a'), split: tk.cat('a好', enc(10)), mark: 10.0})
    cases.push(range_case_t{text: 'a “你好” b', split: 'a “', mark: 10.0})
    cases.push(range_case_t{text: '“你好”', split: '“你', mark: 20.0})
    cases.push(range_case_t{text: tk.cat3('你—', enc(0x2003), '好'), split: '你', mark: 20.0})
    // `。` loses its right blank against the `”` after the range.
    cases.push(range_case_t{text: '好。”', split: '好。', mark: 20.0})
    cases.push(range_case_t{text: 'a好。”', split: 'a好。', mark: 20.0})
    var scale = 1
    for scale <= 2 {
        var o = context_renderer(scale)
        o.target.state.invalidate()
        var frame = o.target.begin()
        frame.fonts = &o.font_system
        var all = frame.bounds_rect()
        var c = 0
        for c < cases.len() {
            var text = cases[c].text
            var chars = chars_of(text)
            var widths = frame.advances(font, text)
            var marks_ok = true
            var i = 0
            for i < chars.len() && i < widths.len() {
                if contextual(chars[i]) && !close(widths[i], cases[c].mark) { marks_ok = false }
                i += 1
            }
            tk.check(marks_ok, tk.cat3('ranges: the marks of the whole run: ', text, show(widths)))
            var width = frame.measure(font, text)
            var pen = 0.0 as f32
            var bounds = vec<int>.alloc(&ac.heap, 0, 0)
            bounds.push(0)
            bounds.push(cases[c].split.len())
            bounds.push(text.len())
            var part = 0
            for part < 2 {
                var a = bounds[part]
                var b = bounds[part + 1]
                var f = font
                if part == 1 { f = font.italic_text() }
                var start = chars_of(slice_of(text, 0, a)).len()
                var end = chars_of(slice_of(text, 0, b)).len()
                var advances = frame.advances_in(f, text, a, b)
                var expected = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
                i = start
                for i < end {
                    expected.push(widths[i])
                    i += 1
                }
                tk.check(same(advances, expected), tk.cat3('ranges: advances_in as in the whole run: ', text, tk.cat(show(advances), show(expected))))
                var measured = frame.measure_in(f, text, a, b)
                tk.check(close(measured, sum(advances)), tk.cat('ranges: measure_in adds the advances: ', text))
                var next = frame.text_in(f, pen, 30.0, text, a, b, white(), all)
                tk.check(close(next - pen, measured), tk.cat('ranges: text_in draws as measured: ', text))
                pen = next
                part += 1
            }
            tk.check(close(pen, width), tk.cat('ranges: the parts end where the whole does: ', text))
            c += 1
        }
        o.target.end(true)
        scale += 1
    }
}

fn contextual_slices_do_not_share_a_line_with_different_fonts() {
    var font = font_ui(20.0)
    var text = '好——a'
    var start = '好—'.len()
    var slice = slice_of(text, start, text.len())
    var round = 0
    for round < 2 {
        var contextual_first = round == 1
        var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, contextual_fonts())
        o.target.state.invalidate()
        var frame = o.target.begin()
        frame.fonts = &o.font_system
        var all = frame.bounds_rect()
        var k = 0
        for k < 3 {
            var use_context = contextual_first
            if k == 1 { use_context = !contextual_first }
            var width = 0.0 as f32
            var advances = fl('0')
            var pen = 0.0 as f32
            var dash = 10.0 as f32
            if use_context {
                width = frame.measure_in(font, text, start, text.len())
                advances = frame.advances_in(font, text, start, text.len())
                pen = frame.text_in(font, 0.0, 30.0, text, start, text.len(), white(), all)
                dash = 20.0
            } else {
                width = frame.measure(font, slice)
                advances = frame.advances(font, slice)
                pen = frame.text(font, 0.0, 30.0, slice, white(), all)
            }
            var expected = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
            expected.push(dash)
            expected.push(10.0)
            var name = tk.cat3(tk.itoa(round), ':', tk.itoa(k))
            tk.check(same(advances, expected), tk.cat3('slices: advances ', name, show(advances)))
            tk.check(close(width, dash + 10.0), tk.cat('slices: width ', name))
            tk.check(close(pen, width), tk.cat('slices: drawn as measured ', name))
            k += 1
        }
        o.target.end(true)
        round += 1
    }
}

fn contextual_slices_reuse_their_line_where_the_context_agrees() {
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, contextual_fonts())
    var fonts = &o.font_system
    var font = font_ui(20.0)
    var slice = '“OK”'
    var text = '他说“OK”就走了'
    var other = '他说“OK” then'
    var start = '他说'.len()
    var end = start + slice.len()
    var first = r.text_system_layout_in(fonts, font, text, start, end)
    var misses = r.text_layout_cache_misses_total()
    var again = r.text_system_layout_in(fonts, font, text, start, end)
    tk.check(r.text_layout_cache_misses_total() == misses && close(again.width, first.width), 'slices: the same slice in the same text is the same line')
    // Still CJK quotes: `说` is outside the pair.
    var agreeing = r.text_system_layout_in(fonts, font, other, start, end)
    tk.check(r.text_layout_cache_misses_total() == misses && close(agreeing.width, first.width), 'slices: a text whose punctuation agrees shares the line')
    var alone = r.text_system_layout_in(fonts, font, slice, 0, slice.len())
    tk.check(close(first.width, 60.0), 'slices: CJK quotes in the sentence')
    tk.check(close(alone.width, 40.0), 'slices: Latin quotes alone')
}

fn monospaced_text_keeps_its_own_punctuation() {
    contextual_specs()
    var fset = contextual_fonts()
    fset.mono = vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0)
    fset.mono.push(g_latin)
    fset.mono.push(g_cjk)
    var font = font_mono(20.0)
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, fset)
    var frame = o.target.begin()
    frame.fonts = &o.font_system
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('好—好“你”')
    texts.push(tk.cat3('a', enc(10), '好—好“你”'))
    var t = 0
    for t < texts.len() {
        var chars = chars_of(texts[t])
        var advances = frame.advances(font, texts[t])
        var marks = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        var i = 0
        for i < chars.len() && i < advances.len() {
            if contextual(chars[i]) { marks.push(advances[i]) }
            i += 1
        }
        tk.check(same(marks, fl('10 10 10')), tk.cat3('monospaced: its own punctuation: ', tk.itoa(t), show(marks)))
        t += 1
    }
    o.target.end(true)
}

fn contextual_quotes_require_both_glyphs_in_the_chosen_font() {
    contextual_specs()
    var following_glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    var chars = chars_of('文“”')
    var i = 0
    for i < chars.len() {
        following_glyphs.push(tk.test_font_glyph(chars[i], 750, 0, 0, 750, 700))
        i += 1
    }
    var following = generated(tk.test_font_font_with_glyphs('TestContextFollowing', following_glyphs))
    var preceding_glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    chars = chars_of('汉“')
    i = 0
    for i < chars.len() {
        preceding_glyphs.push(tk.test_font_glyph(chars[i], 1000, 0, 0, 1000, 700))
        i += 1
    }
    var preceding = generated(tk.test_font_font_with_glyphs('TestContextPreceding', preceding_glyphs))
    var fset = font_set_default()
    fset.ui.push(g_latin)
    fset.ui.push(preceding)
    fset.ui.push(following)
    fset.mono.push(g_latin)
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, fset)
    var frame = o.target.begin()
    frame.fonts = &o.font_system
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('汉“a”文')
    texts.push('汉“1”文')
    texts.push('文“a”汉')
    texts.push('文“1”汉')
    var t = 0
    for t < texts.len() {
        var text = texts[t]
        var k = 0
        for k < 2 {
            var font = font_ui(20.0)
            if k == 1 { font = font.bold() }
            var advances = frame.advances(font, text)
            var drawn = frame.text(font, 0.0, 30.0, text, white(), frame.bounds_rect())
            var width = frame.measure(font, text)
            tk.check(close(width, drawn), tk.cat('quotes: drawn as measured: ', text))
            tk.check(close(width, sum(advances)), tk.cat('quotes: the advances add up: ', text))
            var step = font.parts().step
            if step < 0 { step = 0 }
            var widen = 20.0 * r.glyph_widening(step as u8)
            tk.check(advances.len() == 5 && close(advances[1], 15.0 + widen) && close(advances[3], 15.0 + widen), tk.cat3('quotes: both from the following font: ', text, show(advances)))
            k += 1
        }
        t += 1
    }
    o.target.end(true)
}

bool g_optical_ready = false
font_spec_t g_optical = font_spec_t{}

fn optical_fonts():font_set_t {
    if !g_optical_ready {
        g_optical = generated(tk.test_font_optical_font())
        g_optical_ready = true
    }
    var fset = font_set_default()
    fset.ui.push(g_optical)
    return fset
}

fn optical_size_changes_advances_and_cached_word_shapes() {
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, optical_fonts())
    var fonts = &o.font_system
    var sizes = fl('20 40 20 30 80')
    var widths = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    widths.push(10.0)
    widths.push(28.0)
    widths.push(10.0)
    widths.push(16.5)
    widths.push(56.0)
    var i = 0
    for i < sizes.len() {
        var font = font_ui(sizes[i])
        var name = tk.cat(tk.itoa(sizes[i] as int), 'px')
        tk.check(close(fonts.measure(font, 'A'), widths[i]), tk.cat('optical: the advance at ', name))
        tk.check(close(fonts.metrics(font).cell, widths[i]), tk.cat('optical: the cell at ', name))
        tk.check(close(fonts.measure(font, 'AA'), 2.0 * widths[i]), tk.cat('optical: the shaped word at ', name))
        i += 1
    }
}

// How many columns of the picture have ink (differ from the white background).
fn ink_columns(ptr<r.renderer_software_t> target):int {
    var n = 0
    var x = 0
    for x < (target.width as int) {
        var y = 0
        var inked = false
        for y < (target.height as int) {
            if target.pixels[y * (target.width as int) + x] != (0xffffffff as u32) {
                inked = true
                break
            }
            y += 1
        }
        if inked { n += 1 }
        x += 1
    }
    return n
}

fn glyph_masks_at_the_same_pixel_size_keep_their_optical_sizes() {
    var o = core.offscreen_with_fonts(60.0, 40.0, 2.0, optical_fonts())
    // The same 40 physical pixels at 2x, 1x, and 2x again.
    var sizes = fl('20 40 20')
    var expected = vec<int>.alloc(&ac.heap, 0, 0)
    expected.push(18)
    expected.push(26)
    expected.push(18)
    var i = 0
    for i < sizes.len() {
        var scale = 2.0 as f32
        if sizes[i] == 40.0 { scale = 1.0 }
        o.target.resize_surface(120, 80, scale)
        o.target.state.invalidate()
        var frame = o.target.begin()
        frame.fonts = &o.font_system
        var baseline = 30.0 as f32
        if scale == 1.0 { baseline = 50.0 }
        frame.text(font_ui(sizes[i]), 4.0, baseline, 'A', r.color_hex(0), frame.bounds_rect())
        o.target.end(true)
        var columns = ink_columns(&o.target)
        var d = columns - expected[i]
        tk.check(d >= -1 && d <= 1, tk.cat3('optical masks: logical size ', tk.itoa(sizes[i] as int), tk.cat(' is wide ', tk.itoa(columns))))
        i += 1
    }
}

// Asserts that `text` cut at each character adds up to the whole: each running sum of its
// advances is where drawing up to there ends, and the rest drawn from there ends with it.
fn assert_cuts_add_up(font_set_t fset, string text):vec<f32> {
    var font = font_ui(20.0)
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, fset)
    var frame = o.target.begin()
    frame.fonts = &o.font_system
    var all = frame.bounds_rect()
    var width = frame.measure(font, text)
    var advances = frame.advances_in(font, text, 0, text.len())
    var total = 0.0 as f32
    var starts = starts_of(text)
    var i = 0
    for i < starts.len() {
        var at = starts[i]
        var end = frame.text_in(font, 0.0, 30.0, text, 0, at, white(), all)
        tk.check(close(end, total), tk.cat3('cuts: ', text, tk.cat(' up to ', tk.itoa(at))))
        var rest = frame.text_in(font, end, 30.0, text, at, text.len(), white(), all)
        tk.check(close(rest, width), tk.cat3('cuts: ', text, tk.cat(' from ', tk.itoa(at))))
        if i < advances.len() { total += advances[i] }
        i += 1
    }
    o.target.end(true)
    return advances
}

fn ranges_cut_anywhere_add_up_to_the_whole_text() {
    var pairs = vec<tk.test_font_pair_t>.alloc(&ac.heap, tk.test_font_pair_t{}, 0)
    pairs.push(tk.test_font_pair(65, 86, -100))
    var kerned = font_set_default()
    kerned.ui.push(generated(tk.test_font_font_with_kerning('TestKerned', 'AV', pairs)))
    // Kerned across a cut.
    assert_cuts_add_up(kerned, 'AVA')
    // A font that draws `->` as one arrow: the arrow belongs to the range holding `-`.
    var joined = font_set_default()
    joined.ui.push(generated(tk.test_font_joined_font('TestJoined', chars_of('ab->'), 45, 62)))
    var arrow = assert_cuts_add_up(joined, 'a->b')
    tk.check(arrow.len() == 4 && arrow[2] == 0.0, tk.cat('cuts: the arrow is drawn with its first character', show(arrow)))
    // Both opening quotes are blank on the left: the second loses its blank, which comes off the
    // first, as per-character layout of the same marks gives.
    var squeezed = assert_cuts_add_up(contextual_fonts(), '他说““OK')
    var head = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    var i = 0
    for i < 4 && i < squeezed.len() {
        head.push(squeezed[i])
        i += 1
    }
    tk.check(same(head, fl('20 20 10 20')), tk.cat('cuts: squeezed quotes', show(squeezed)))
}

// A sequence is shaped by the configured color emoji font when that has every character of it
// that is drawn, else by the platform's.
fn emoji_sequences_take_the_configured_font_that_has_them() {
    // Regional indicators A, C and N and the white flag, each 500 units wide; C and N in a row
    // are one glyph 900 units wide.
    var chars = vec<int>.alloc(&ac.heap, 0, 0)
    chars.push(0x1f1e6)
    chars.push(0x1f1e8)
    chars.push(0x1f1f3)
    chars.push(0x1f3f3)
    var fset = font_set_default()
    fset.mono.push(generated(tk.test_font_flag_font('CpuiFlags', chars, 0x1f1e8, 0x1f1f3)))
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, fset)
    var fonts = &o.font_system
    var china = tk.cat(enc(0x1f1e8), enc(0x1f1f3))
    var found = fonts.emoji_face(china)
    tk.check(found[0], 'configured emoji: the font is built in')
    var configured = found[1]
    var platform = fonts.emoji_face('😀')
    tk.check(!platform[0] || platform[1] != configured, 'configured emoji: not the platform font')
    var font = font_ui(14.0)
    // The font's rule joins the two letters of its flag, and no others.
    var flag = fonts.sequence(14.0, china)
    tk.check(flag[0] && flag[1].slot == configured && flag[1].glyphs.len() == 1, tk.cat('configured emoji: the flag is one glyph of the font: ', tk.itoa(flag[1].glyphs.len())))
    tk.check(close(flag[1].advance(), 0.9), 'configured emoji: the flag is 900 units wide')
    var letters = fonts.sequence(14.0, tk.cat(enc(0x1f1e8), enc(0x1f1e6)))
    tk.check(letters[0] && letters[1].slot == configured && letters[1].glyphs.len() == 2, 'configured emoji: other letters are two glyphs of the font')
    tk.check(close(letters[1].advance(), 1.0), 'configured emoji: two letters 500 units wide')
    // The selector is not drawn, so the font need not have it.
    var white_flag = fonts.sequence(14.0, tk.cat(enc(0x1f3f3), enc(0xfe0f)))
    tk.check(white_flag[0] && white_flag[1].slot == configured && white_flag[1].glyphs.len() == 1, tk.cat('configured emoji: the white flag with its selector: ', tk.itoa(white_flag[1].glyphs.len())))
    // Laid out, the flag is the font's glyph as wide.
    var laid = r.text_system_layout_font(fonts, font, china, -1)
    tk.check(laid.line.glyphs.len() == 1 && laid.line.glyphs[0].slot == configured && close(laid.width / 14.0, 0.9), 'configured emoji: the flag laid out')
    // A sequence it has only part of, or none of, is left to the platform's font, which may
    // compose it; without one it is drawn per character.
    var others = vec<string>.alloc(&ac.heap, '', 0)
    others.push(tk.cat3(tk.cat(enc(0x1f3f3), enc(0xfe0f)), enc(0x200d), '🌈'))
    others.push(tk.cat('😀', enc(0xfe0f)))
    var i = 0
    for i < others.len() {
        var other = fonts.sequence(14.0, others[i])
        tk.check(!other[0] || (platform[0] && other[1].slot == platform[1]), tk.cat('configured emoji: left to the platform: ', tk.itoa(i)))
        i += 1
    }
}

fn a_space_after_an_emoji_takes_the_text_font() {
    var o = core.offscreen_new(200.0, 40.0, 1.0)
    var fonts = &o.font_system
    // Nothing to compare without a color emoji font.
    if !fonts.emoji_face('😀')[0] { return }
    var font = font_ui(14.0)
    var space = fonts.measure(font, ' ')
    // The letter makes the text shaped.
    var advances = fonts.advances_of(font, '🔍 a')
    tk.check(advances.len() == 3 && close(advances[1], space), tk.cat('emoji: the space after it takes the text font', show(advances)))
}

fn changing_fonts_lays_out_the_same_text_again() {
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, optical_fonts())
    var font = font_ui(40.0)
    tk.check(close(o.font_system.measure_in(font, 'AA', 0, 1), 28.0), 'set fonts: the optical font first')
    o.set_fonts(contextual_fonts())
    tk.check(close(o.font_system.measure_in(font, 'AA', 0, 1), 20.0), 'set fonts: the new fonts after')
}

fn gasp(int version, string spec):vec<u8> {
    var ranges = fl(spec)
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var words = vec<int>.alloc(&ac.heap, 0, 0)
    words.push(version)
    words.push(ranges.len() / 2)
    var i = 0
    for i < ranges.len() {
        words.push(ranges[i] as int)
        i += 1
    }
    i = 0
    for i < words.len() {
        out.push(((words[i] >> 8) & 0xff) as u8)
        out.push((words[i] & 0xff) as u8)
        i += 1
    }
    return out
}

fn fits(vec<u8> table, int ppem):bool {
    return r.glyph_grid_fits_at(&table[0] as anyptr, table.len(), ppem as u32)
}

fn the_gasp_table_tells_where_to_grid_fit() {
    // As Microsoft YaHei: antialiased text grid-fitted up to 21 pixels per em, not above.
    var yahei = gasp(1, '8 14 21 7 65535 11')
    tk.check(fits(yahei, 12) && fits(yahei, 21) && !fits(yahei, 22) && !fits(yahei, 40), 'gasp: grid-fitted up to 21 pixels per em')
    // Version 0 tells only for the older font smoothing, which antialiased text then follows.
    tk.check(!fits(gasp(0, '65535 2'), 16), 'gasp: version 0 follows the older smoothing')
    // Without a table, or with a short one, fonts are grid-fitted as before.
    var short = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    short.push(0)
    short.push(1)
    tk.check(r.glyph_grid_fits_at(null, 0, 16 as u32) && fits(short, 16), 'gasp: without a table fonts are grid-fitted')
}

fn open_type_features_substitute_cell_glyphs() {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    glyphs.push(tk.test_font_glyph(97, 500, 0, 0, 500, 700))
    glyphs.push(tk.test_font_glyph(98, 700, 0, 0, 700, 700))
    var spec = generated(tk.test_font_font_with_substitution('TestFeatures', glyphs, 'ss01', 97, 98))
    var fset = font_set_default()
    fset.ui.push(spec)
    fset.mono.push(spec)
    fset.features.mono = vec<font_feature_t>.alloc(&ac.heap, font_feature_t{}, 0)
    fset.features.mono.push(font_feature_on('ss01'))
    var o = core.offscreen_with_fonts(250.0, 40.0, 1.0, fset)
    var fonts = &o.font_system
    var ui = r.text_system_layout_font(fonts, font_ui(20.0), 'a', -1)
    var mono = r.text_system_layout_font(fonts, font_mono(20.0), 'a', -1)
    tk.check(ui.line.glyphs.len() == 1 && mono.line.glyphs.len() == 1, 'features: one glyph each')
    if ui.line.glyphs.len() == 1 && mono.line.glyphs.len() == 1 {
        tk.check(ui.line.glyphs[0].slot == mono.line.glyphs[0].slot, 'features: one font for both kinds')
        tk.check(ui.line.glyphs[0].id == 1 && close(ui.width, 10.0), 'features: interface text keeps its glyph')
        tk.check(mono.line.glyphs[0].id == 2 && close(mono.width, 14.0), 'features: monospaced text takes the alternate')
    }
    // Characters the feature does not replace keep their own glyph.
    var other = r.text_system_layout_font(fonts, font_mono(20.0), 'b', -1)
    tk.check(other.line.glyphs.len() == 1 && other.line.glyphs[0].id == 2 && close(other.width, 14.0), 'features: other characters keep their glyph')
}

// The glyphs a frame made, made ahead of the frame of another renderer: it draws the same and makes none itself.
fn glyphs_made_early_are_drawn_as_those_made_in_the_frame() {
    var draw = fn(ptr<core.offscreen_t> o) {
        o.target.state.invalidate()
        var frame = o.target.begin()
        frame.fonts = &o.font_system
        frame.text(font_ui(20.0), 4.0, 30.0, 'AB A', white(), frame.bounds_rect())
        o.target.end(true)
    }
    var fonts = font_set_default()
    fonts.ui.push(generated(tk.test_font_font_covering('TestEarly', 'Regular', 400, false, chars_of(' AB'))))
    var one = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    r.glyphs_note()
    draw(&one)
    var asks = r.glyphs_noted()
    tk.check(asks.len() == 2, 'early: the frame made two glyphs')
    var two = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    r.glyphs_make_early(&two.font_system, asks)
    tk.check(r.glyphs_early_waiting() == 2, 'early: they wait')
    draw(&two)
    tk.check(r.glyphs_early_waiting() == 0, 'early: the frame took them')
    r.glyphs_noted().deinit()
    var a = one.snapshot().pixels
    var b = two.snapshot().pixels
    var same = a.len() == b.len()
    for i in 0..a.len() { if same && a[i] != b[i] { same = false } }
    tk.check(same, 'early: the frames are the same')
    asks.deinit()
}

fn main() {
    glyphs_made_early_are_drawn_as_those_made_in_the_frame()
    emoji_sequences_are_composed_by_the_emoji_font()
    advances_of_shaped_text_follow_the_line()
    advances_of_unshaped_text_add_up_to_the_measured_width()
    contextual_quote_examples()
    contextual_dash_and_other_mark_examples()
    contextual_nested_and_unpaired_quotes()
    contextual_apostrophes()
    contextual_search_stops_at_line_breaks_and_the_scan_limit()
    contextual_punctuation_can_use_the_following_font()
    contextual_runs_keep_the_stack_order_for_other_neutral_characters()
    contextual_quotes_squeeze_using_the_drawn_glyph()
    contextual_carets_use_the_full_run()
    contextual_ranges_keep_the_whole_run_decisions()
    contextual_slices_do_not_share_a_line_with_different_fonts()
    contextual_slices_reuse_their_line_where_the_context_agrees()
    monospaced_text_keeps_its_own_punctuation()
    contextual_quotes_require_both_glyphs_in_the_chosen_font()
    optical_size_changes_advances_and_cached_word_shapes()
    glyph_masks_at_the_same_pixel_size_keep_their_optical_sizes()
    ranges_cut_anywhere_add_up_to_the_whole_text()
    emoji_sequences_take_the_configured_font_that_has_them()
    a_space_after_an_emoji_takes_the_text_font()
    changing_fonts_lays_out_the_same_text_again()
    the_gasp_table_tells_where_to_grid_fit()
    open_type_features_substitute_cell_glyphs()
    tk.report('u_text_glyphs')
}
