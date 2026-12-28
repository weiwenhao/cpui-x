import allocator as ac
import cpui.src.core
import cpui.src.font.{TEXT_DIRECTION_LTR, font_set_default, font_t, font_ui, text_utf8_at}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/text/squeeze/tests.rs: punctuation squeezing (render/text_squeeze.x) and
// its agreement with drawing, carets and selection. Renderer::offscreen_with is the offscreen
// target of core (core.offscreen_with_fonts), whose font system measures as FontSystem does.

const SIZE = 20.0

fn face():font_t {
    return font_ui(20.0)
}

// With Simplified Chinese fonts: those of other languages shape punctuation their own way.
fn renderer():core.offscreen_t {
    var fonts = font_set_default()
    fonts.cjk_language = 'zh-CN'
    return core.offscreen_with_fonts(400.0, 40.0, 1.0, fonts)
}

fn the_blank_half_is_the_side_the_ink_does_not_cross() {
    tk.check(r.squeeze_blank_of(0.1, 0.35, 1.0) == r.SQUEEZE_BLANK_RIGHT, 'ink on the left: the right half is blank')
    tk.check(r.squeeze_blank_of(0.6, 0.9, 1.0) == r.SQUEEZE_BLANK_LEFT, 'ink on the right: the left half is blank')
    // Centered periods (Traditional Chinese) and colons (Japanese), and filled glyphs.
    tk.check(r.squeeze_blank_of(0.35, 0.65, 1.0) == r.SQUEEZE_BLANK_NEITHER, 'centered ink: neither half')
    tk.check(r.squeeze_blank_of(0.05, 0.95, 1.0) == r.SQUEEZE_BLANK_NEITHER, 'filled glyph: neither half')
    // Slightly past the midline still counts.
    tk.check(r.squeeze_blank_of(0.1, 0.53, 1.0) == r.SQUEEZE_BLANK_RIGHT, 'slightly past the midline still counts')
}

fn only_punctuation_is_a_candidate() {
    var yes = tk.test_font_chars('，。、「」（）《》：！“”')
    var i = 0
    for i < yes.len() {
        tk.check(r.squeeze_candidate(yes[i]), tk.cat('candidate: ', tk.itoa(yes[i])))
        i += 1
    }
    var no = tk.test_font_chars('中a,.…—·１Ａ')
    i = 0
    for i < no.len() {
        tk.check(!r.squeeze_candidate(no[i]), tk.cat('not a candidate: ', tk.itoa(no[i])))
        i += 1
    }
}

fn width(ptr<core.offscreen_t> o, string text):f32 {
    return o.font_system.measure(font_ui(20.0), text) / 20.0
}

fn close(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.02
}

// Two adjacent PingFang SC marks take 1.5 em. A space or ideograph breaks the pair.
fn adjacent_full_width_punctuation_drops_half_a_blank() {
    var o = renderer()
    var pairs = vec<string>.alloc(&ac.heap, '', 0)
    pairs.push('。」')
    pairs.push('）（')
    pairs.push('（「')
    pairs.push('，「')
    pairs.push('」。')
    pairs.push('）、')
    var i = 0
    for i < pairs.len() {
        tk.check(close(width(&o, pairs[i]), 1.5), tk.cat('a pair takes 1.5 em: ', pairs[i]))
        i += 1
    }
    var apart = vec<string>.alloc(&ac.heap, '', 0)
    apart.push('中。')
    apart.push('。中')
    apart.push('「中」')
    i = 0
    for i < apart.len() {
        var text = apart[i]
        f32 sum = 0.0
        var at = 0
        for at < text.len() {
            var next = text_utf8_at(text, at)[1]
            sum += width(&o, string.alloc(&ac.heap, (text.ref() as int + at) as anyptr, next - at))
            at = next
        }
        tk.check(close(width(&o, text), sum), tk.cat('apart marks keep their widths: ', text))
        i += 1
    }
    // The closing quote takes the font of the CJK text before it in both runs.
    var sum2 = width(&o, '。') + width(&o, ' ') + width(&o, '好”') - width(&o, '好')
    tk.check(close(width(&o, '。 ”'), sum2), 'the closing quote takes the font of the CJK text before it')
}

fn far(f32 a, f32 b):f32 {
    var d = a - b
    if d < 0.0 { d = -d }
    return d
}

// Carets and selection match drawing, and hit testing returns the same byte position.
fn caret_selection_and_hits_follow_the_squeezed_glyphs() {
    var o = renderer()
    var text = '他说：「你好。」（完）'
    var drawer = renderer()
    var frame = drawer.target.begin()
    frame.fonts = &drawer.font_system
    var all = frame.bounds_rect()
    var end = frame.text(font_ui(20.0), 0.0, 30.0, text, r.color_hex(0), all)
    drawer.target.end(true)
    var w = o.font_system.measure(font_ui(20.0), text)
    tk.check(far(end, w) < 0.01, 'the drawn pen ends at the measured width')

    var boundaries = vec<int>.alloc(&ac.heap, 0, 0)
    var at = 0
    for at < text.len() {
        boundaries.push(at)
        at = text_utf8_at(text, at)[1]
    }
    boundaries.push(text.len())
    var xs = vec<f32>.alloc(&ac.heap, 0.0, 0)
    var i = 0
    for i < boundaries.len() {
        xs.push(o.font_system.caret_x(face(), text, TEXT_DIRECTION_LTR, boundaries[i]))
        i += 1
    }
    var rising = true
    i = 1
    for i < xs.len() {
        if !(xs[i] > xs[i - 1]) { rising = false }
        i += 1
    }
    tk.check(rising, 'carets move right at every boundary')
    tk.check(far(xs[xs.len() - 1], w) < 0.01, 'the last caret is at the width')
    i = 0
    for i < boundaries.len() {
        var x = xs[i]
        tk.check(o.font_system.index_at(face(), text, TEXT_DIRECTION_LTR, x) == boundaries[i], tk.cat('hit testing returns the caret position ', tk.itoa(boundaries[i])))
        var spans = o.font_system.selection_spans(face(), text, TEXT_DIRECTION_LTR, 0, boundaries[i])
        if boundaries[i] > 0 {
            tk.check(spans.len() == 1, 'the selection is one span')
            if spans.len() == 1 {
                tk.check(far(spans[0].x1, x) < 0.01, 'the selection ends at the caret')
            }
        }
        i += 1
    }
}

fn main() {
    the_blank_half_is_the_side_the_ink_does_not_cross()
    only_punctuation_is_a_candidate()
    adjacent_full_width_punctuation_drops_half_a_blank()
    caret_selection_and_hits_follow_the_squeezed_glyphs()
    tk.report('u_text_squeeze')
}
