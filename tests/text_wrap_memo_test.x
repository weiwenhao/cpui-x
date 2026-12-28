import cpui.core as core

// Paragraphs edited at random: the breaks, widths and lines found with what was kept of the paragraph before are
// those found with nothing kept.

int g_pass = 0
int g_fail = 0
u64 g_seed = 88172645463325252

// text.replace_range(start..end, put).
fn splice(ptr<string> text, int start, int end, string put) {
    core.edit_string_splice(text, start, end, put.ref(), put.len())
}

fn random(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 7)
    g_seed = g_seed ^ (g_seed << 17)
    return ((g_seed >> 11) % (n as u64)) as int
}

fn check(bool cond, string label, int step):void {
    if cond {
        g_pass += 1
    } else {
        g_fail += 1
        if g_fail < 20 { println('FAIL:', label, step) }
    }
}

const PIECES = 44

fn piece(int i):string {
    [string; 44] all = [
        'a', 'word', ' ', '  ', '你', '好', '，', '。', '「', '」',
        '“', '”', '"', '1', '23', '.', ',', '$', '%', '-',
        '(', ')', '/', '!', '́', '‍', '​', ' ', '⁠', 'שלום',
        'ا', '한', 'ᄀ', 'ᅡ', 'ᆨ', '🇨', '🇳', '👨', '👍', '🏽',
        '’', '：', '\t', 'カ',
    ]
    return all[i]
}

// A width that goes by the text alone, not the sum of its characters.
fn width(anyptr ctx, string text, int start, int end):f32 {
    var w = 0.0 as f32
    var before = 0
    var i = start
    for i < end {
        var b = text[i] as int
        w = w + ((3 + b % 7) as f32)
        if before > b { w = w - (0.25 as f32) }
        before = b
        i += 1
    }
    return w
}

fn same_ints(vec<int> a, vec<int> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn same_ranges(vec<core.text_wrap_range_t> a, vec<core.text_wrap_range_t> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i].start != b[i].start || a[i].end != b[i].end { return false }
        i += 1
    }
    return true
}

fn edit(ptr<string> text):void {
    var at = core.text_edit_fit_boundary(*text, random((*text).len() + 1))
    if random(3) == 0 { at = (*text).len() }
    if random(5) < 3 || (*text).len() < 4 {
        splice(text, at, at, piece(random(PIECES)))
    } else {
        var to = core.text_edit_fit_boundary(*text, at + random(12))
        if to < at { to = at }
        splice(text, at, to, '')
    }
}

// The lines of an input after a few edits, of which only the first and the last byte that were changed are told, are
// those of the whole text.
fn wrapped_lines_follow_edits():void {
    var plain = core.text_wrap_measure_custom(0 as anyptr, width as core.text_wrap_width_fn_t)
    var keyed = core.text_wrap_measure_keyed(0 as anyptr, width as core.text_wrap_width_fn_t, 9)
    var wrapped = core.text_wrap_wrapped_new()
    wrapped.measured = true
    var rows = core.text_wrap_rows_new()
    var text = core.text_edit_empty()
    var room = 100.0 as f32
    var step = 0
    for step < 4000 {
        var head = text.len()
        var foot = text.len()
        var edits = random(3)
        for edits > 0 {
            var from = core.text_edit_fit_boundary(text, random(text.len() + 1))
            var to = from
            if random(3) == 0 { to = core.text_edit_fit_boundary(text, from + random(30)) }
            if to < from { to = from }
            var put = piece(random(PIECES))
            if random(6) == 0 { put = '\n' }
            if from < head { head = from }
            if text.len() - to < foot { foot = text.len() - to }
            splice(&text, from, to, put)
            edits -= 1
        }
        if random(10) == 0 {
            head = 0
            foot = 0
        }
        if random(20) == 0 { room = (20 + random(120)) as f32 }
        wrapped.rewrap_rows(text, room, 7 as u32, 9, keyed, &rows, head, foot)
        var want = core.text_wrap_break_editable_lines(text, room, plain)
        var same = rows.len() == want.len() && wrapped.widths.len() == want.len()
        var i = 0
        for same && i < want.len() {
            var row = rows.at(i)
            same = row.start == want[i].start && row.end == want[i].end && wrapped.widths[i] == width(0 as anyptr, text, row.start, row.end)
            i += 1
        }
        check(same && wrapped.text == text, 'wrapped lines', step)
        want.deinit()
        step += 1
    }
}

fn main() {
    wrapped_lines_follow_edits()
    var plain = core.text_wrap_measure_custom(0 as anyptr, width as core.text_wrap_width_fn_t)
    var keyed = core.text_wrap_measure_keyed(0 as anyptr, width as core.text_wrap_width_fn_t, 7)
    [string; 3] texts = [core.text_edit_empty(), core.text_edit_empty(), core.text_edit_empty()]
    var step = 0
    var room = 100.0 as f32
    for step < 6000 {
        var one = random(3)
        var text = &texts[one]
        var edits = 1 + random(2)
        for edits > 0 {
            edit(text)
            edits -= 1
        }
        if random(400) == 0 { splice(text, 0, (*text).len(), 'again ') }
        if random(3) == 0 { room = (20 + random(120)) as f32 }
        if random(3) == 0 {
            var breaks = core.text_wrap_breaks(*text)
            core.text_wrap_forget()
            var fresh = core.text_wrap_breaks(*text)
            check(same_ints(breaks, fresh), 'breaks', step)
            breaks.deinit()
            fresh.deinit()
        } else {
            var extent = core.text_wrap_measure_extent(*text, keyed)
            var lines = core.text_wrap_break_lines(*text, room, keyed)
            var editable = core.text_wrap_break_editable_lines(*text, room, keyed)
            var want = core.text_wrap_measure_extent(*text, plain)
            var want_lines = core.text_wrap_break_lines(*text, room, plain)
            var want_editable = core.text_wrap_break_editable_lines(*text, room, plain)
            check(extent.widest_line == want.widest_line && extent.min_width == want.min_width, 'extent', step)
            check(same_ranges(lines, want_lines), 'lines', step)
            check(same_ranges(editable, want_editable), 'editable lines', step)
            var most = 1 + random(4)
            var few = core.text_wrap_clamp_lines(*text, room, most, 9.0 as f32, keyed)
            var want_few = core.text_wrap_clamp_lines(*text, room, most, 9.0 as f32, plain)
            check(few.clamped == want_few.clamped && same_ranges(few.lines, want_few.lines), 'clamped lines', step)
            few.lines.deinit()
            want_few.lines.deinit()
            if random(2) == 0 { core.text_wrap_forget() }
            var fresh = core.text_wrap_break_lines(*text, room, keyed)
            check(same_ranges(lines, fresh), 'fresh lines', step)
            lines.deinit()
            editable.deinit()
            want_lines.deinit()
            want_editable.deinit()
            fresh.deinit()
        }
        step += 1
    }
    println('text_wrap_memo tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
