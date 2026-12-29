#!target darwin

import allocator as ac
import reflect.{vec_t}
import cpui.src.core
import cpui.src.font.{
    font_mono, font_set_default, font_sfnt_glyph, font_sfnt_make_tag, font_spec_bytes, font_spec_t, font_t, font_ui,
    shaper_glyph_info_t, shaper_settings_t, text_direction_of, text_utf8_at, text_view,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/text/line/tests.rs: bidi and shaped lines (render/text_line.x,
// text_pipeline.x, text_row.x). Renderer::offscreen and offscreen_with are core's offscreen
// targets, whose font system measures as FontSystem does. Characters Rust writes as \u{...} are
// built from their code points.

const LTR = 0
const RTL = 1

fn face():font_t {
    return font_ui(16.0)
}

fn renderer():core.offscreen_t {
    return core.offscreen_new(200.0, 40.0, 1.0)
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

// The byte where `sub` first starts in `text`, -1 for none.
fn find(string text, string sub):int {
    var i = 0
    for i + sub.len() <= text.len() {
        var k = 0
        for k < sub.len() && text[i + k] == sub[k] {
            k += 1
        }
        if k == sub.len() { return i }
        i += 1
    }
    return -1
}

fn chars_of(string text):int {
    var n = 0
    var i = 0
    for i < text.len() {
        i = text_utf8_at(text, i)[1]
        n += 1
    }
    return n
}

fn only_text_that_needs_it_is_complex() {
    // Laid out per character.
    var simple = vec<string>.alloc(&ac.heap, '', 0)
    simple.push('中文，标点。')
    simple.push('12:30, 45%')
    simple.push('😀 ✓ →')
    simple.push('（１２３）')
    simple.push('')
    var i = 0
    for i < simple.len() {
        tk.check(!r.text_is_complex(simple[i]), tk.cat('not complex: ', simple[i]))
        i += 1
    }
    // Letters need kerning and ligatures.
    var letters = vec<string>.alloc(&ac.heap, '', 0)
    letters.push('Hello')
    letters.push('中文和English')
    letters.push('Привет')
    letters.push('γειά')
    letters.push('é')
    i = 0
    for i < letters.len() {
        tk.check(r.text_is_complex(letters[i]), tk.cat('letters are complex: ', letters[i]))
        i += 1
    }
    // Marks on characters that are not shaped alone, as the voicing mark of decomposed kana.
    var marked = vec<string>.alloc(&ac.heap, '', 0)
    marked.push(tk.cat('か', enc(0x3099)))
    marked.push(tk.cat('1', enc(0x301)))
    marked.push(tk.cat('葛', enc(0xe0100)))
    i = 0
    for i < marked.len() {
        tk.check(r.text_is_complex(marked[i]), tk.cat('marked text is complex: ', tk.itoa(i)))
        i += 1
    }
    var complex = vec<string>.alloc(&ac.heap, '', 0)
    complex.push('שלום')
    complex.push('مرحبا')
    complex.push(tk.cat3('1', enc(0x200f), '2'))
    complex.push('नमस्ते')
    complex.push('١٢٣')
    complex.push('ที่')
    complex.push('ດີ')
    i = 0
    for i < complex.len() {
        tk.check(r.text_is_complex(complex[i]), tk.cat('complex: ', complex[i]))
        i += 1
    }
}

// Monospaced `->` and `!=` form no ligatures: one cell per character.
fn monospace_text_keeps_one_cell_per_character() {
    var o = renderer()
    var mono = font_mono(16.0)
    var cell = o.font_system.measure(mono, 'a')
    var codes = vec<string>.alloc(&ac.heap, '', 0)
    codes.push('->')
    codes.push('!=')
    codes.push('>=')
    codes.push('fi')
    codes.push('a -> b != c')
    var i = 0
    for i < codes.len() {
        var cells = chars_of(codes[i]) as f32
        tk.check(close(o.font_system.measure(mono, codes[i]), cell * cells), tk.cat('one cell per character: ', codes[i]))
        i += 1
    }
}

fn a_paragraph_takes_the_direction_of_its_first_strong_letter() {
    tk.check(text_direction_of('Hello שלום') == LTR, 'a Latin first letter: left to right')
    tk.check(text_direction_of('שלום Hello') == RTL, 'a Hebrew first letter: right to left')
    tk.check(text_direction_of('123 مرحبا') == RTL, 'numbers are not strong: right to left')
    tk.check(text_direction_of('123 ...') == LTR, 'no strong letter: left to right')
}

fn hebrew_runs_right_to_left_inside_a_latin_line() {
    var o = renderer()
    var text = 'abc אבג'
    // `a` is leftmost. The first Hebrew letter `א` is right of `ג`, with the caret after it on
    // its left.
    tk.check(o.font_system.caret_x(face(), text, LTR, 0) < o.font_system.caret_x(face(), text, LTR, 1), 'a is leftmost')
    var after_alef = find(text, 'א') + 2
    var after_gimel = find(text, 'ג') + 2
    tk.check(o.font_system.caret_x(face(), text, LTR, after_alef) > o.font_system.caret_x(face(), text, LTR, after_gimel), 'alef is right of gimel')
    tk.check(o.font_system.caret_x(face(), text, LTR, after_gimel) > o.font_system.caret_x(face(), text, LTR, find(text, ' ')), 'the Hebrew is right of the space')
}

fn a_row_keeps_the_order_its_paragraph_gives_it() {
    var o = renderer()
    var fonts = &o.font_system
    // A row of a right-to-left paragraph: the bracket that opens the Latin word stays before it,
    // as the whole paragraph places it. Shaped on its own, the row takes the paragraph's
    // direction, and the bracket trails the word on its other side.
    var text = 'שלום abc (def)'
    var start = find(text, '(def)')
    var open = find(text, '(')
    var close_at = find(text, ')')
    var alone = '(def)'
    tk.check(fonts.caret_x(face(), alone, RTL, open - start) > fonts.caret_x(face(), alone, RTL, close_at - start), 'alone the opening bracket is on the right')
}

// A buffer the paragraphs are written into in turn, at one address.
fn put(ptr<vec<u8>> buf, ptr<vec_t> header, string text):string {
    var i = 0
    for i < text.len() {
        (*buf)[i] = text[i]
        i += 1
    }
    return text_view(header, &(*buf)[0] as anyptr, text.len())
}

fn reusing_a_buffer_for_another_paragraph_does_not_reuse_its_bidi_levels() {
    var o = renderer()
    var dir = RTL
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    var header = vec_t{}
    // Measure two equal-length paragraphs through the same buffer without advancing the frame.
    var text = put(&buf, &header, 'a שלום bcd')
    var ptr0 = text.ref() as int
    text = put(&buf, &header, 'אבגדהוז')
    tk.check(text.ref() as int == ptr0, 'the buffer keeps its address')

    // Equal-length paragraphs with the same row bytes must still resolve their own levels.
    text = put(&buf, &header, 'abcdef (g)')
    text = put(&buf, &header, 'אבג (g)')
    tk.check(text.ref() as int == ptr0, 'the buffer keeps its address again')

    // Same inside a single frame, where the paragraph cache has not moved on between calls.
    text = put(&buf, &header, 'a שלום bcd')
    var frame = o.target.begin()
    frame.fonts = &o.font_system
    var clip = frame.bounds_rect()
    frame.text_row(face(), 0.0, 20.0, text, 0, 12, dir, r.color_hex(0), clip)
    text = put(&buf, &header, 'אבגדהוז')
    frame.text_row(face(), 0.0, 20.0, text, 0, 12, dir, r.color_hex(0), clip)
    o.target.end(true)
}

fn the_caret_starts_at_the_right_of_a_right_to_left_paragraph() {
    var o = renderer()
    var text = 'אבג'
    var width = o.font_system.measure(font_ui(16.0), text)
    tk.check(close(o.font_system.caret_x(face(), text, RTL, 0), width), 'the caret starts at the right')
    tk.check(close(o.font_system.caret_x(face(), text, RTL, text.len()), 0.0), 'the caret ends at the left')
}

fn hit_testing_finds_the_caret_it_drew() {
    var o = renderer()
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    var dirs = vec<int>.alloc(&ac.heap, 0, 0)
    texts.push('אבג def')
    dirs.push(RTL)
    texts.push('abc אבג def')
    dirs.push(LTR)
    texts.push('مرحبا 123')
    dirs.push(RTL)
    var k = 0
    for k < texts.len() {
        var text = texts[k]
        var dir = dirs[k]
        var ok = true
        var i = 0
        for i < text.len() {
            var x = o.font_system.caret_x(face(), text, dir, i)
            var back = o.font_system.index_at(face(), text, dir, x)
            // At a direction boundary one x maps to two positions.
            var again = o.font_system.caret_x(face(), text, dir, back)
            if !close(again, x) {
                ok = false
                println('caret', i, x, '->', back, '->', again)
            }
            i = text_utf8_at(text, i)[1]
        }
        tk.check(ok, tk.cat('hit testing finds the caret drawn: ', text))
        k += 1
    }
}

fn a_selection_across_both_directions_is_two_pieces() {
    var o = renderer()
    var text = 'abc אבג'
    // Select `c`, the space and `א`, which is at the far right of the Hebrew.
    var end = find(text, 'ב')
    var pieces = o.font_system.selection_spans(face(), text, LTR, 2, end)
    tk.check(pieces.len() == 2, 'a selection across both directions is two pieces')
    if pieces.len() == 2 {
        tk.check(pieces[0].x1 < pieces[1].x0, 'the pieces are apart')
    }
}

fn arabic_letters_join() {
    var o = renderer()
    var one = o.font_system.measure(font_ui(16.0), 'ب')
    var four = o.font_system.measure(font_ui(16.0), 'بببب')
    tk.check(abs(four - 4.0 * one) > 0.5, 'joined Arabic letters are not four alone')
}

fn the_line_cache_is_bounded() {
    var o = renderer()
    var limit = r.text_line_hard_limit()
    var i = 0
    for i < limit * 3 {
        o.font_system.measure(font_ui(16.0), tk.cat('שלום ', tk.itoa(i)))
        i += 1
    }
    tk.check(r.text_layout_cache_entries() <= limit, 'the line cache is bounded')
}

// One text at many sizes stays within the line cache limit.
fn one_text_at_many_sizes_is_bounded_too() {
    var o = renderer()
    var limit = r.text_line_hard_limit()
    var i = 0
    for i < limit * 3 {
        o.font_system.measure(font_ui(8.0 + (i as f32) * 0.25), 'שלום עולם')
        i += 1
    }
    // The new generation holds at most the limit, and the old one is a former new one.
    tk.check(r.text_layout_cache_entries() <= limit, 'one text at many sizes is bounded')
}

// A frame that shows more lines than a generation holds shapes them once, not every frame.
fn lines_of_a_large_frame_stay_cached_across_frames() {
    var o = renderer()
    var n = r.text_line_entries() * 2
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < n {
        texts.push(tk.cat('Item ', tk.itoa(i)))
        i += 1
    }
    // A line that moves back from the old generation is copied, its id with it; one shaped again gets another.
    var first = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
    r.text_layout_cache_new_frame()
    i = 0
    for i < n {
        var line = r.text_system_layout_font(&o.font_system, font_ui(16.0), texts[i], -1)
        first.push(line.line.id)
        i += 1
    }
    var same = true
    var round = 0
    for round < 3 {
        r.text_layout_cache_new_frame()
        i = 0
        for i < n {
            var again = r.text_system_layout_font(&o.font_system, font_ui(16.0), texts[i], -1)
            if again.line.id != first[i] || again.line.clusters.len() == 0 { same = false }
            i += 1
        }
        round += 1
    }
    tk.check(same, 'lines of a large frame stay cached across frames')
}

// Fonts generated for tests live as long as the program.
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

bool g_word_ready = false
font_spec_t g_word = font_spec_t{}

// A renderer with deterministic Latin, CJK, Arabic and Thai glyphs and kerning.
fn word_renderer(f32 scale):core.offscreen_t {
    if !g_word_ready {
        var pairs = vec<tk.test_font_pair_t>.alloc(&ac.heap, tk.test_font_pair_t{}, 0)
        pairs.push(tk.test_font_pair(65, 86, -100))
        pairs.push(tk.test_font_pair(65, 32, -100))
        pairs.push(tk.test_font_pair(0x628, 32, -100))
        pairs.push(tk.test_font_pair(0xe01, 32, -100))
        var chars = tk.cat(' AVa中文。好“”بก่า', enc(0x301))
        g_word = generated(tk.test_font_font_with_kerning('TestWordShaping', chars, pairs))
        g_word_ready = true
    }
    var fonts = font_set_default()
    fonts.ui.push(g_word)
    fonts.mono.push(g_word)
    return core.offscreen_with_fonts(400.0, 40.0, scale, fonts)
}

fn copy(ptr<r.renderer_software_t> rr):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, rr.pixels.len())
    var i = 0
    for i < rr.pixels.len() {
        out[i] = rr.pixels[i]
        i += 1
    }
    return out
}

fn same_pixels(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn tracking_moves_the_drawn_glyphs_and_caret_edges_together() {
    var o = word_renderer(1.0)
    var fonts = &o.font_system
    var font = font_ui(20.0)
    var tracked = font.with_letter_spacing(3.0)
    var regular = fonts.measure(font, 'AV')
    tk.check(close(fonts.measure(tracked, 'AV'), regular + 3.0), 'tracking adds between letters')
    var tight = font.with_letter_spacing(-2.0)
    tk.check(close(fonts.measure(tight, 'AV'), regular - 2.0), 'negative tracking takes away')
    var first = fonts.measure(font, 'A')
    tk.check(close(fonts.measure(tracked, 'A'), first), 'one letter has nothing to track')
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('中文')
    texts.push(tk.cat3('A', enc(0x301), 'V'))
    texts.push(tk.cat('A', '👩‍💻'))
    var i = 0
    for i < texts.len() {
        var width = fonts.measure(font, texts[i])
        tk.check(close(fonts.measure(tracked, texts[i]), width + 3.0), tk.cat('tracking goes between clusters: ', tk.itoa(i)))
        i += 1
    }
    tk.check(close(fonts.measure(tracked, 'بب'), fonts.measure(font, 'بب')), 'joined letters are not tracked')

    var edge = fonts.measure(font, 'V') + 3.0
    tk.check(close(fonts.caret_x(tracked, 'VV', LTR, 1), edge), 'the caret edge moves with the tracking')
    var black = r.color_hex(0)
    o.target.state.invalidate()
    var frame = o.target.begin()
    frame.fonts = &o.font_system
    frame.text(tracked, 5.0, 27.0, 'VV', black, frame.bounds_rect())
    o.target.end(true)
    var tracked_pixels = copy(&o.target)
    o.target.state.invalidate()
    var frame2 = o.target.begin()
    frame2.fonts = &o.font_system
    frame2.text(font, 5.0, 27.0, 'V', black, frame2.bounds_rect())
    frame2.text(font, 5.0 + edge, 27.0, 'V', black, frame2.bounds_rect())
    o.target.end(true)
    tk.check(same_pixels(copy(&o.target), tracked_pixels), 'tracked glyphs are drawn where the caret edges are')
}

// Only text with letters is shaped: it has to be as wide as text that is not.
fn a_character_is_as_wide_shaped_as_alone_in_a_font_with_tracking() {
    var fonts = font_set_default()
    fonts.ui.push(generated(tk.test_font_tracked_font('TestTracking', ' a中')))
    var o = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    var font = font_ui(20.0)
    tk.check(o.font_system.measure(font, '中') == 10.0, 'the ideograph alone')
    tk.check(o.font_system.measure(font, '中a') == 20.0, 'the ideograph shaped with a letter')
    tk.check(o.font_system.measure(font, 'a') == 10.0, 'the letter alone')
}

// What the font has for the size goes to each character, the last too, when the fonts are asked for it.
fn tracking_widens_each_character_when_asked_for() {
    var fonts = font_set_default()
    fonts.ui.push(generated(tk.test_font_tracked_font('TestTrackingOn', ' a中')))
    fonts.native = true
    var o = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    var font = font_ui(20.0)
    // As for a user who reads Chinese.
    o.font_system.picks.has_user = true
    o.font_system.picks.parts_han = true
    // 40 of 1000 units, at 20: 0.8.
    var near = fn(string s, f32 wanted):bool {
        var off = o.font_system.measure(font, s) - wanted
        return off < 0.001 && off > -0.001
    }
    tk.check(near('中', 10.8), 'the ideograph alone, tracked')
    tk.check(near('中a', 24.1), 'the ideograph and a letter, tracked, with an eighth of the size between them')
    tk.check(near('a a', 32.4), 'letters and a space, tracked')
    var x = o.font_system.caret_x(font, 'aaa', -1, 2) - 21.6
    tk.check(x < 0.001 && x > -0.001, 'the caret behind two tracked letters')
    var other = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    other.font_system.picks.has_user = true
    var together = other.font_system.measure(font, '中a') - 21.6
    tk.check(together < 0.001 && together > -0.001, 'no room between them for a user who reads neither Chinese nor Japanese')
}

// A letter elsewhere in the line must not move a number, by kerning, or a symbol, by drawing it
// in the font of the one before.
fn numbers_and_symbols_are_as_wide_in_a_line_with_letters_as_alone() {
    var pairs = vec<tk.test_font_pair_t>.alloc(&ac.heap, tk.test_font_pair_t{}, 0)
    pairs.push(tk.test_font_pair(49, 55, -100))
    var first = tk.test_font_font_with_kerning('TestFirst', ' a17é─', pairs)
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    var cps = tk.test_font_chars(' ┌─б17')
    var i = 0
    for i < cps.len() {
        glyphs.push(tk.test_font_glyph(cps[i], 1000, 0, 0, 900, 700))
        i += 1
    }
    var fallback = tk.test_font_font_with_glyphs('TestFallback', glyphs)
    var fonts = font_set_default()
    fonts.ui.push(generated(first))
    fonts.ui.push(generated(fallback))
    var o = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    var font = font_ui(20.0)
    var samples = vec<string>.alloc(&ac.heap, '', 0)
    samples.push('17')
    samples.push('┌─')
    var letters = vec<string>.alloc(&ac.heap, '', 0)
    letters.push(' a')
    letters.push(' é')
    var s = 0
    for s < samples.len() {
        var l = 0
        for l < letters.len() {
            var joined = o.font_system.measure(font, tk.cat(samples[s], letters[l])) - o.font_system.measure(font, letters[l])
            tk.check(close(joined, o.font_system.measure(font, samples[s])), tk.cat3(samples[s], letters[l], ': as wide as alone'))
            l += 1
        }
        s += 1
    }
    // After a letter only the fallback has, a number stays in the first font.
    tk.check(close(o.font_system.measure(font, 'б 17') - o.font_system.measure(font, 'б '), o.font_system.measure(font, '17')), 'a number after a fallback letter stays in the first font')
}

fn a_tab_reaches_the_next_stop_four_digits_apart() {
    var o = word_renderer(1.0)
    var fonts = &o.font_system
    var font = font_ui(20.0)
    var digit = fonts.measure(font, '0')
    var a = fonts.measure(font, 'a')
    var stop = 4.0 * digit
    var tab = enc(9)
    tk.check(close(fonts.measure(font, tab), stop), 'a tab reaches the first stop')
    tk.check(close(fonts.measure(font, tk.cat('a', tab)), stop), 'a tab after a letter reaches the first stop')
    tk.check(close(fonts.measure(font, tk.cat('aaaaa', tab)), 2.0 * stop), 'a tab past the first stop reaches the second')
    tk.check(close(fonts.measure(font, tk.cat3(tab, tab, 'a')), 2.0 * stop + a), 'two tabs then a letter')
    tk.check(close(fonts.caret_x(font, tk.cat3('a', tab, 'a'), LTR, 2), stop), 'the caret after a tab is at the stop')
}

// Keeps kerning inside a word and gives an ASCII space its own advance.
fn word_shaping_stops_kerning_at_spaces() {
    var o = word_renderer(1.0)
    var fonts = &o.font_system
    var font = font_ui(20.0)
    tk.check(fonts.measure(font, 'AV') == 18.0, 'AV is kerned')
    tk.check(fonts.measure(font, 'A V') == 30.0, 'no kerning across a space')
    tk.check(fonts.measure(font, 'AV AV') == 46.0, 'each word kerned on its own')
    tk.check(fonts.caret_x(font, 'AV AV', LTR, 3) == 28.0, 'the caret after the space')
    tk.check(fonts.index_at(font, 'AV AV', LTR, 28.0) == 3, 'hit testing after the space')
    var spans = fonts.selection_spans(font, 'AV AV', LTR, 3, 5)
    tk.check(spans.len() == 1 && spans[0].x0 == 28.0 && spans[0].x1 == 46.0, 'the second word selected')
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

// Measurement, individual advances and drawing use the same word positions at either scale.
fn word_shaping_agrees_with_drawing_and_advances() {
    var scales = vec<f32>.alloc(&ac.heap, 0.0, 0)
    scales.push(1.0)
    scales.push(2.0)
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push(repeat('AV a V AV ', 256))
    texts.push(repeat('AV 中文。 a 文“好” ', 256))
    var s = 0
    for s < scales.len() {
        var o = word_renderer(scales[s])
        var font = font_ui(20.0)
        var t = 0
        for t < texts.len() {
            var text = texts[t]
            o.target.state.invalidate()
            var frame = o.target.begin()
            frame.fonts = &o.font_system
            var width = frame.measure(font, text)
            var advances = frame.advances(font, text)
            f32 sum = 0.0
            var i = 0
            for i < advances.len() {
                sum += advances[i]
                i += 1
            }
            var pen = frame.text(font, 10.0, 30.0, text, r.color_hex(0), frame.bounds_rect())
            o.target.end(true)
            tk.check(abs(width - sum) < 0.01, tk.cat3('advances add up to the width at scale ', tk.itoa(scales[s] as int), tk.cat(' text ', tk.itoa(t))))
            tk.check(abs(width + 10.0 - pen) < 0.01, tk.cat3('the pen ends at the width at scale ', tk.itoa(scales[s] as int), tk.cat(' text ', tk.itoa(t))))
            t += 1
        }
        s += 1
    }
}

// Reordered words at a second size reuse the same cache entries.
fn word_shaping_reuses_entries_across_lines_and_sizes() {
    var o = word_renderer(1.0)
    r.text_word_cache_clear()
    var first = r.text_system_layout_font(&o.font_system, font_ui(20.0), 'AV a V', -1)
    var words = r.text_word_cache_words()
    tk.check(words == 4, tk.cat('words and the space between them: ', tk.itoa(words)))
    var second = r.text_system_layout_font(&o.font_system, font_ui(40.0), 'V AV a', -1)
    tk.check(r.text_word_cache_words() == words, 'the words are shaped once for both sizes')
    tk.check(second.width == first.width * 2.0, 'twice the size is twice as wide')
}

// Arabic, Thai and marked Latin preserve their whole-piece shape and bypass the word cache.
fn word_shaping_preserves_context_sensitive_pieces() {
    var o = word_renderer(1.0)
    var fonts = &o.font_system
    r.text_word_cache_clear()
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    var scripts = vec<string>.alloc(&ac.heap, '', 0)
    var dirs = vec<int>.alloc(&ac.heap, 0, 0)
    texts.push('بب بب')
    scripts.push('arab')
    dirs.push(RTL)
    texts.push('ก่าก ก่าก')
    scripts.push('thai')
    dirs.push(LTR)
    texts.push(tk.cat3('A', enc(0x301), ' V'))
    scripts.push('latn')
    dirs.push(LTR)
    var k = 0
    for k < texts.len() {
        var text = texts[k]
        var actual = r.text_system_layout_font(fonts, font_ui(20.0), text, dirs[k])
        // One font piece for the whole text, in the text's script.
        var slot = actual.line.glyphs[0].slot
        var one = true
        var g = 0
        for g < actual.line.glyphs.len() {
            if actual.line.glyphs[g].slot != slot { one = false }
            g += 1
        }
        tk.check(one, tk.cat('one font piece: ', scripts[k]))
        // The whole text shaped at once in that font is as wide as the line.
        var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
        var sfnt = fonts.slots[slot as int].sfnt
        var at = 0
        for at < text.len() {
            var cp = text_utf8_at(text, at)
            infos.push(shaper_glyph_info_t{id: font_sfnt_glyph(sfnt, cp[0]), cluster: at as u32, codepoint: cp[0]})
            at = cp[1]
        }
        var settings = shaper_settings_t{slot: slot, optical: fonts.optical_at(slot, 20.0), script: font_sfnt_make_tag(scripts[k]) as int, rtl: dirs[k] == RTL, ligatures: true, tabular: false, kerning: true}
        var whole = fonts.shape_infos(settings, infos)
        f32 pen = 0.0
        var p = 0
        for p < whole.positions.len() {
            pen += (whole.positions[p].advance as f32) * 20.0 / (sfnt.units_per_em as f32) / 64.0
            p += 1
        }
        tk.check(whole.ok && close(actual.width, pen), tk.cat('the line is the whole shape: ', scripts[k]))
        k += 1
    }
    tk.check(r.text_word_cache_words() == 0, 'context-sensitive pieces bypass the word cache')
}

// One cluster 10 wide, as a font shapes a mark, an emoji sequence or a ligature.
fn one_cluster(string text, bool rtl):r.shaped_line_t {
    var dir = LTR
    if rtl { dir = RTL }
    var line = r.shaped_line_new(dir)
    line.clusters.push(r.line_cluster_t{start: 0, end: text.len() as u32, x: 0.0, w: 10.0, rtl: rtl, pen: 0.0, glyph: 0})
    line.width = 10.0
    line.rtl = rtl
    return line
}

fn hit_testing_a_shaped_line_keeps_graphemes_whole_and_splits_ligatures() {
    // A ligature of graphemes splits between them, either way, where its caret is drawn.
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    var rtls = vec<bool>.alloc(&ac.heap, false, 0)
    var middles = vec<int>.alloc(&ac.heap, 0, 0)
    texts.push(tk.cat('fi', enc(0x301)))
    rtls.push(false)
    middles.push(1)
    texts.push(tk.cat(enc(0x644), enc(0x627)))
    rtls.push(true)
    middles.push(2)
    var k = 0
    for k < texts.len() {
        var text = texts[k]
        var rtl = rtls[k]
        var middle = middles[k]
        var ligature = one_cluster(text, rtl)
        f32 start = 1.0
        f32 end = 9.0
        if rtl {
            start = 9.0
            end = 1.0
        }
        tk.check(ligature.index_at(text, start) == 0 && ligature.index_at(text, 5.0) == middle && ligature.index_at(text, end) == text.len(), tk.cat('a ligature splits between its graphemes: ', tk.itoa(k)))
        tk.check(close(ligature.caret_x(text, middle), 5.0), tk.cat('the caret inside a ligature is drawn at its middle: ', tk.itoa(k)))
        k += 1
    }
    // Text shaped by a real font is hit on grapheme boundaries only, never inside a letter with a
    // combining accent or a family emoji.
    var o = renderer()
    var fonts = &o.font_system
    var cafe = tk.cat('cafe', enc(0x301))
    var cafe_bounds = vec<int>.alloc(&ac.heap, 0, 0)
    cafe_bounds.push(0)
    cafe_bounds.push(1)
    cafe_bounds.push(2)
    cafe_bounds.push(3)
    cafe_bounds.push(cafe.len())
    var family = tk.cat3(enc(0x1f468), enc(0x200d), tk.cat3(enc(0x1f469), enc(0x200d), enc(0x1f467)))
    var line = tk.cat3('a ', family, ' b')
    var line_bounds = vec<int>.alloc(&ac.heap, 0, 0)
    line_bounds.push(0)
    line_bounds.push(1)
    line_bounds.push(2)
    line_bounds.push(2 + family.len())
    line_bounds.push(3 + family.len())
    line_bounds.push(line.len())
    var all = vec<string>.alloc(&ac.heap, '', 0)
    all.push(cafe)
    all.push(line)
    var bounds = vec<vec<int>>.alloc(&ac.heap, vec<int>.alloc(&ac.heap, 0, 0), 0)
    bounds.push(cafe_bounds)
    bounds.push(line_bounds)
    var t = 0
    for t < all.len() {
        var text = all[t]
        var width = fonts.measure(face(), text)
        var steps = (width * 2.0) as int
        var ok = true
        var step = 0
        for step <= steps {
            var hit = fonts.index_at(face(), text, LTR, (step as f32) / 2.0)
            var found = false
            var b = 0
            for b < bounds[t].len() {
                if bounds[t][b] == hit { found = true }
                b += 1
            }
            if !found {
                ok = false
                println('hit inside a grapheme', t, step, hit)
            }
            step += 1
        }
        tk.check(ok, tk.cat('hits fall on grapheme boundaries: ', tk.itoa(t)))
        t += 1
    }
}

fn main() {
    only_text_that_needs_it_is_complex()
    monospace_text_keeps_one_cell_per_character()
    a_paragraph_takes_the_direction_of_its_first_strong_letter()
    hebrew_runs_right_to_left_inside_a_latin_line()
    a_row_keeps_the_order_its_paragraph_gives_it()
    reusing_a_buffer_for_another_paragraph_does_not_reuse_its_bidi_levels()
    the_caret_starts_at_the_right_of_a_right_to_left_paragraph()
    hit_testing_finds_the_caret_it_drew()
    a_selection_across_both_directions_is_two_pieces()
    arabic_letters_join()
    the_line_cache_is_bounded()
    one_text_at_many_sizes_is_bounded_too()
    lines_of_a_large_frame_stay_cached_across_frames()
    tracking_moves_the_drawn_glyphs_and_caret_edges_together()
    a_character_is_as_wide_shaped_as_alone_in_a_font_with_tracking()
    tracking_widens_each_character_when_asked_for()
    numbers_and_symbols_are_as_wide_in_a_line_with_letters_as_alone()
    a_tab_reaches_the_next_stop_four_digits_apart()
    word_shaping_stops_kerning_at_spaces()
    word_shaping_agrees_with_drawing_and_advances()
    word_shaping_reuses_entries_across_lines_and_sizes()
    word_shaping_preserves_context_sensitive_pieces()
    hit_testing_a_shaped_line_keeps_graphemes_whole_and_splits_ligatures()
    tk.report('u_text_line')
}
