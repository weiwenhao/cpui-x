import allocator as ac
import libc
import cpui.src.core
import cpui.src.testkit as tk

// crates/cpui/src/wrap/tests.rs: the unit tests of wrap.rs, run against its port in
// core/text_wrap_*.x. Rust's Measure closures become text_wrap_measure_t with a width function
// (and a glued function for Glued); a line callback becomes the returned vec of ranges.

// Every character, spaces included, is 10 pixels wide.
fn count_chars(string text, int start, int end):int {
    var n = 0
    var at = start
    for at < end {
        if (text[at] & 192) != 128 { n += 1 }
        at += 1
    }
    return n
}

fn w(anyptr ctx, string text, int start, int end):f32 {
    return (count_chars(text, start, end) as f32) * 10.0
}

fn measure_w():core.text_wrap_measure_t {
    return core.text_wrap_measure_custom(0 as anyptr, w as core.text_wrap_width_fn_t)
}

fn sub(string text, int start, int end):string {
    return core.text_edit_slice(text, start, end)
}

// The expected pieces, written joined by '|'.
fn pieces(string joined):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var start = 0
    var i = 0
    for i <= joined.len() {
        if i == joined.len() || joined[i] == 124 {
            out.push(sub(joined, start, i))
            start = i + 1
        }
        i += 1
    }
    return out
}

fn show(string text, vec<core.text_wrap_range_t> got):string {
    var out = '['
    var i = 0
    for i < got.len() {
        if i > 0 { out = tk.cat(out, '|') }
        out = tk.cat(out, sub(text, got[i].start, got[i].end))
        i += 1
    }
    return tk.cat(out, ']')
}

// Whether `got` cuts `text` into the pieces `joined` lists.
fn ranges_are(string text, vec<core.text_wrap_range_t> got, string joined, string name) {
    var want = pieces(joined)
    var ok = got.len() == want.len()
    var i = 0
    for ok && i < got.len() {
        if sub(text, got[i].start, got[i].end) != want[i] { ok = false }
        i += 1
    }
    if !ok { println('  got', show(text, got)) }
    tk.check(ok, name)
}

fn lines(string text, f32 width):vec<core.text_wrap_range_t> {
    return core.text_wrap_break_lines(text, width, measure_w())
}

fn lines_are(string text, f32 width, string joined, string name) {
    ranges_are(text, lines(text, width), joined, name)
}

fn extent_is(core.text_wrap_extent_t e, f32 line, f32 min):bool {
    return e.widest_line == line && e.min_width == min
}

// ---- units_without_trailing_spaces_are_measured_once ----

type recorder_t = struct {
    vec<string> list
}

var measured = recorder_t{}

fn recording(anyptr ctx, string text, int start, int end):f32 {
    measured.list.push(sub(text, start, end))
    return w(ctx, text, start, end)
}

fn units_without_trailing_spaces_are_measured_once() {
    measured.list = vec<string>.alloc(&ac.heap, '', 0)
    var m = core.text_wrap_measure_custom(0 as anyptr, recording as core.text_wrap_width_fn_t)
    core.text_wrap_measure_extent('中英文', m)
    core.text_wrap_break_lines('中英文', 20.0, m)
    // Once to measure the text and once to break it.
    var want = pieces('中|英|文|中|英|文')
    var ok = measured.list.len() == want.len()
    var i = 0
    for ok && i < want.len() {
        if measured.list[i] != want[i] { ok = false }
        i += 1
    }
    if !ok {
        i = 0
        for i < measured.list.len() {
            println('  measured', measured.list[i])
            i += 1
        }
    }
    tk.check(ok, 'each unit measured once per pass')
}

// ---- a_tab_is_measured_from_the_start_of_its_line ----

// Tab stops 40 pixels apart.
fn tabbed(anyptr ctx, string text, int start, int end):f32 {
    var x = 0.0 as f32
    var at = start
    for at < end {
        var b = text[at]
        if b == 9 {
            x = (libc.floorf(x / 40.0) + 1.0) * 40.0
        } else if (b & 192) != 128 {
            x = x + 10.0
        }
        at += 1
    }
    return x
}

fn a_tab_is_measured_from_the_start_of_its_line() {
    var m = core.text_wrap_measure_custom(0 as anyptr, tabbed as core.text_wrap_width_fn_t)
    var text = 'x \ty'
    tk.check(core.text_wrap_measure_extent(text, m).widest_line == 50.0, 'x tab y measures 50')
    ranges_are(text, core.text_wrap_break_lines(text, 50.0, m), text, 'x tab y fits 50')
    tk.check(core.text_wrap_truncate(text, 0, text.len(), 50.0, m) == text.len(), 'x tab y is not truncated at 50')
    // Tabs at the end of a line do not count toward its width, as spaces do not.
    var text2 = 'x y\t\tz'
    ranges_are(text2, core.text_wrap_break_lines(text2, 30.0, m), 'x y|z', 'trailing tabs hang')
}

fn latin_breaks_at_spaces_and_trims_trailing_space() {
    lines_are('hello world foo', 120.0, 'hello world|foo', 'latin at 120')
    lines_are('hello world foo', 50.0, 'hello|world|foo', 'latin at 50')
}

fn editable_is(string text, f32 width, string joined, string name) {
    ranges_are(text, core.text_wrap_break_editable_lines(text, width, measure_w()), joined, name)
}

fn editable_wrapping_keeps_trailing_spaces() {
    editable_is('hello ', 120.0, 'hello ', 'editable keeps a trailing space')
    editable_is('   ', 120.0, '   ', 'editable keeps only spaces')
    editable_is('hello \nworld', 120.0, 'hello |world', 'editable keeps spaces before a newline')
    editable_is('hello   world', 50.0, 'hello   |world', 'editable keeps spaces at a soft break')
}

fn units_are(string text, string joined, string name) {
    ranges_are(text, core.text_wrap_units(text, 0), joined, name)
}

// Lines break by the Unicode rules: between CJK characters, beside Latin words, after hyphens
// and at zero-width spaces, never at no-break spaces or within numbers, and never before closing
// or after opening punctuation, which moves to the next line with its neighbour.
fn breaks_follow_the_unicode_rules() {
    units_are('用 Rust 写CPU合成', '用 |Rust |写|CPU|合|成', 'CJK and Latin units')
    units_are('well-known', 'well-|known', 'break after a hyphen')
    units_are('a​b', 'a​|b', 'break at a zero-width space')
    units_are('10 km 1,000.5', '10 km |1,000.5', 'no break at a no-break space or in numbers')
    lines_are('你好吗，世界', 30.0, '你好|吗，世|界', 'closing punctuation stays with its neighbour')
    lines_are('一二「三四」', 30.0, '一二|「三|四」', 'opening punctuation moves with its neighbour')
}

fn newline_forces_a_break() {
    lines_are('第一行\n第二行', 1000.0, '第一行|第二行', 'newline breaks')
    lines_are('a\n\nb', 1000.0, 'a||b', 'an empty line between newlines')
}

fn too_long_unit_is_split_by_grapheme() {
    lines_are('abcdefgh', 30.0, 'abc|def|gh', 'split by grapheme')
}

fn tracked(string text, f32 width):vec<core.text_wrap_range_t> {
    var out = vec<core.text_wrap_range_t>.alloc(&ac.heap, core.text_wrap_range_t{}, 0)
    // emit returns false: every line is wanted; the ranges are as emitted, untrimmed.
    core.text_wrap_wrap_tracked(&out, text, 0, text.len(), width, measure_w(), false, 2147483647)
    return out
}

fn a_split_unit_keeps_closing_punctuation_off_the_next_line() {
    // A word too wide for its line splits before the mark, which stays with its last letter.
    lines_are('aaaaaaaa）', 80.0, 'aaaaaaa|a）', 'a fullwidth parenthesis stays with its letter')
    lines_are('aaaaaaaa。', 80.0, 'aaaaaaa|a。', 'a full stop stays with its letter')
    // Marks stacked together move back together.
    lines_are('aaaaaa）」', 60.0, 'aaaaa|a）」', 'stacked marks move together')
    // With no letter to move, the mark cannot stay: the split goes where it must.
    lines_are('a)', 5.0, 'a|)', 'a mark alone splits where it must')
    // Tracked text splits the same way.
    var text = 'aaaaaa）」'
    ranges_are(text, tracked(text, 60.0), 'aaaaa|a）」', 'tracked text splits before the marks')
}

fn graphemes_are_never_split() {
    var text = '👍🏽👍🏽👍🏽'
    var got = lines(text, 10.0)
    var ok = true
    var i = 0
    for i < got.len() {
        var count = 0
        var at = got[i].start
        for at < got[i].end {
            at = core.text_edit_next_grapheme(text, at)
            count += 1
        }
        if count > 1 { ok = false }
        i += 1
    }
    if !ok { println('  got', show(text, got)) }
    tk.check(ok, 'no line holds more than one grapheme')
}

fn cut(string text, f32 width):int {
    return core.text_wrap_truncate(text, 0, text.len(), width, measure_w())
}

fn truncate_keeps_whole_graphemes_and_drops_trailing_spaces() {
    tk.check(cut('abcdef', 30.0) == 3, 'abcdef at 30')
    tk.check(cut('ab cdef', 30.0) == 2, 'ab cdef at 30 drops the space')
    tk.check(cut('中文字', 25.0) == '中文'.len(), '中文字 at 25')
    tk.check(cut('👍🏽x', 5.0) == 0, 'an emoji wider than the room is dropped whole')
    // The width can fit the first scalar of the emoji, but not its full grapheme.
    var text = 'AV👩‍💻X'
    var end = core.text_wrap_fit_graphemes(text, 0, text.len(), 30.0, measure_w())
    tk.check(sub(text, 0, end) == 'AV', 'fit_graphemes keeps the emoji whole')
}

fn measure_reports_single_line_and_widest_unit() {
    tk.check(extent_is(core.text_wrap_measure_extent('hello world', measure_w()), 110.0, 50.0), 'hello world')
    tk.check(extent_is(core.text_wrap_measure_extent('中文，你好', measure_w()), 50.0, 20.0), '中文，你好')
    tk.check(extent_is(core.text_wrap_measure_extent('ab\ncdef', measure_w()), 40.0, 40.0), 'ab newline cdef')
}

fn leading_spaces_stay_with_the_first_word() {
    // No line of only spaces.
    lines_are('    hiya', 80.0, '    hiya', 'indent fits')
    // The indent stays with the first character; the rest splits by grapheme.
    lines_are('    hiya', 60.0, '    hi|ya', 'indent stays with the first character')
    // Later breaks are at spaces.
    lines_are('  ab cd', 50.0, '  ab|cd', 'later breaks at spaces')
    var text = '    hiya'
    ranges_are(text, tracked(text, 30.0), '    h|iya', 'tracked keeps the indent with the first character')
}

fn the_minimum_width_includes_the_indent() {
    tk.check(extent_is(core.text_wrap_measure_extent('    hiya', measure_w()), 80.0, 80.0), 'indent counts in the minimum')
    tk.check(extent_is(core.text_wrap_measure_extent('  ab cdef', measure_w()), 90.0, 40.0), 'indent with the first word only')
    // Wrapping at the minimum width adds no empty line.
    var min = core.text_wrap_measure_extent('    hiya', measure_w()).min_width
    lines_are('    hiya', min, '    hiya', 'wrapping at the minimum adds no line')
}

// Like `w`, but "）（" squeezes by 5 pixels, as in the renderer.
fn squeezed(anyptr ctx, string text, int start, int end):f32 {
    var n = 0
    var at = start
    for at + 6 <= end {
        // ） is EF BC 89 and （ is EF BC 88.
        if text[at] == 0xef && text[at + 1] == 0xbc && text[at + 2] == 0x89 && text[at + 3] == 0xef && text[at + 4] == 0xbc && text[at + 5] == 0x88 {
            n += 1
            at += 6
        } else {
            at += 1
        }
    }
    return w(ctx, text, start, end) - (n as f32) * 5.0
}

fn punctuation_squeezed_across_units_counts_once_joined() {
    var m = core.text_wrap_measure_custom(0 as anyptr, squeezed as core.text_wrap_width_fn_t)
    // 20 each apart, but joined they fit in 35.
    var text = '甲）（乙'
    ranges_are(text, core.text_wrap_break_lines(text, 35.0, m), text, 'joined they fit in 35')
    tk.check(core.text_wrap_measure_extent(text, m).widest_line == 35.0, 'measured joined')
    tk.check(core.text_wrap_truncate(text, 0, text.len(), 35.0, m) == text.len(), 'truncated joined')
    // A break at the seam does not carry the squeeze over.
    ranges_are(text, core.text_wrap_break_lines(text, 30.0, m), '甲）|（乙', 'a break at the seam')
}

// Thai, Lao, Khmer and Myanmar have no spaces. Rust breaks between their words only with the
// `word-break` feature (dictionaries of about 1.1 MB), which is off by default; the port has no
// dictionaries, so scripts_without_spaces_break_between_words is not ported.
//
// Without the dictionaries such text is one unbreakable run, split wherever a line is full.
fn scripts_without_spaces_split_anywhere_without_the_feature() {
    tk.check(core.text_wrap_units('สวัสดีครับ', 0).len() == 1, 'Thai is one unit')
}

// ---- rewrapping_after_edits_matches_wrapping_from_scratch ----

u64 seed = 0

fn next(int n):int {
    seed = seed ^ (seed << 13)
    seed = seed ^ (seed >> 7)
    seed = seed ^ (seed << 17)
    return (seed % (n as u64)) as int
}

fn piece():string {
    var k = next(11)
    if k == 0 { return 'a' }
    if k == 1 { return 'word ' }
    if k == 2 { return '  ' }
    if k == 3 { return '\n' }
    if k == 4 { return '\n\n' }
    if k == 5 { return '长文字' }
    if k == 6 { return '，' }
    if k == 7 { return 'é' }
    if k == 8 { return 'x y z ' }
    if k == 9 { return '🙂' }
    return '\t'
}

fn pieces_text(int n):string {
    var out = ''
    var i = 0
    for i < n {
        var p = piece()
        core.edit_string_splice(&out, out.len(), out.len(), p.ref(), p.len())
        i += 1
    }
    return out
}

fn char_at(string text):int {
    var i = next(text.len() + 1)
    for i > 0 && i < text.len() && (text[i] & 192) == 128 {
        i -= 1
    }
    return i
}

// Random edits wrapped again incrementally give the lines of wrapping from scratch.
fn rewrapping_after_edits_matches_wrapping_from_scratch() {
    seed = 0x2545f4914f6cdd1d as u64
    var ok = true
    var round = 0
    for ok && round < 200 {
        var width = 20.0 + (next(12) as f32) * 10.0
        var text = pieces_text(next(30))
        var wrapped = core.text_wrap_wrapped_new()
        var kept = vec<core.text_wrap_range_t>.alloc(&ac.heap, core.text_wrap_range_t{}, 0)
        var edit = 0
        for ok && edit < 20 {
            var a = char_at(text)
            var b = char_at(text)
            if b < a { b = a }
            var inserted = pieces_text(next(4))
            core.edit_string_splice(&text, a, b, inserted.ref(), inserted.len())
            wrapped.rewrap(text, width, 0 as u32, 0 as u64, measure_w(), &kept)
            var fresh = core.text_wrap_break_editable_lines(text, width, measure_w())
            var same = kept.len() == fresh.len()
            var i = 0
            for same && i < fresh.len() {
                if kept[i].start != fresh[i].start || kept[i].end != fresh[i].end { same = false }
                i += 1
            }
            if !same {
                println('  differs for', text, 'at', width)
                println('  kept', show(text, kept))
                println('  fresh', show(text, fresh))
                ok = false
            }
            edit += 1
        }
        round += 1
    }
    tk.check(ok, 'rewrapping matches wrapping from scratch')
}

// ---- glued_text_moves_to_the_next_line_whole ----

int glue_start = 0
int glue_end = 0

// Glued: every character 10 pixels wide; no break inside the bytes it holds.
fn glued(anyptr ctx, int at):bool {
    return glue_start < at && at < glue_end
}

fn glued_measure(int start, int end):core.text_wrap_measure_t {
    glue_start = start
    glue_end = end
    return core.text_wrap_measure_with_glued(measure_w(), glued as core.text_wrap_glued_fn_t)
}

fn glued_text_moves_to_the_next_line_whole() {
    var text = 'see ada lovelace now'
    ranges_are(text, core.text_wrap_break_lines(text, 120.0, glued_measure(4, 16)), 'see|ada lovelace|now', 'glued text moves whole')
    // The narrowest the text can be is the glued part.
    tk.check(extent_is(core.text_wrap_measure_extent(text, glued_measure(4, 16)), 200.0, 120.0), 'the minimum is the glued part')
    // Wider than a line, it is split by grapheme, as a long word is.
    ranges_are(text, core.text_wrap_break_lines(text, 80.0, glued_measure(4, 16)), 'see|ada love|lace now', 'glued text wider than a line splits')
}

fn main() {
    units_without_trailing_spaces_are_measured_once()
    a_tab_is_measured_from_the_start_of_its_line()
    latin_breaks_at_spaces_and_trims_trailing_space()
    editable_wrapping_keeps_trailing_spaces()
    breaks_follow_the_unicode_rules()
    newline_forces_a_break()
    too_long_unit_is_split_by_grapheme()
    a_split_unit_keeps_closing_punctuation_off_the_next_line()
    graphemes_are_never_split()
    truncate_keeps_whole_graphemes_and_drops_trailing_spaces()
    measure_reports_single_line_and_widest_unit()
    leading_spaces_stay_with_the_first_word()
    the_minimum_width_includes_the_indent()
    punctuation_squeezed_across_units_counts_once_joined()
    scripts_without_spaces_split_anywhere_without_the_feature()
    rewrapping_after_edits_matches_wrapping_from_scratch()
    glued_text_moves_to_the_next_line_whole()
    tk.report('u_wrap_test')
}
