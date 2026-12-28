import cpui.core as core
import allocator as ac

// The text area went with the text input's port (ui_text_input.x, ui.textarea); what stays here is
// the incremental rewrap its multiline inputs rely on: wrap/tests.rs
// rewrapping_after_edits_matches_wrapping_from_scratch.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

u64 g_seed = 0x2545f4914f6cdd1d

fn next(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 7)
    g_seed = g_seed ^ (g_seed << 17)
    return (g_seed % (n as u64)) as int
}

fn piece(int i):string {
    if i == 0 { return 'a' }
    if i == 1 { return 'word ' }
    if i == 2 { return '  ' }
    if i == 3 { return '\n' }
    if i == 4 { return '\n\n' }
    if i == 5 { return '长文字' }
    if i == 6 { return '，' }
    if i == 7 { return 'é' }
    if i == 8 { return 'x y z ' }
    if i == 9 { return '🙂' }
    return '\t'
}

fn append_piece(ptr<string> text) {
    var p = piece(next(11))
    core.edit_string_splice(text, (*text).len(), (*text).len(), p.ref(), p.len())
}

fn char_boundary_at(string text):int {
    var i = next(text.len() + 1)
    for i > 0 && i < text.len() && (text[i] & 192) == 128 {
        i -= 1
    }
    return i
}

fn same_lines(vec<core.text_wrap_range_t> a, vec<core.text_wrap_range_t> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i].start != b[i].start || a[i].end != b[i].end { return false }
        i += 1
    }
    return true
}

// Random edits wrapped again incrementally give the lines of wrapping from scratch.
fn test_rewrapping_after_edits_matches_wrapping_from_scratch() {
    var m = core.text_wrap_measure_uniform(10.0 as f32)
    var failures = 0
    var round = 0
    for round < 200 {
        var width = 20.0 as f32 + (next(12) as f32) * (10.0 as f32)
        var text = ''
        var count = next(30)
        var k = 0
        for k < count {
            append_piece(&text)
            k += 1
        }
        var wrapped = core.text_wrap_wrapped_new()
        var kept = vec<core.text_wrap_range_t>.alloc(&ac.heap, core.text_wrap_range_t{}, 0)
        var edit = 0
        for edit < 20 {
            var a = char_boundary_at(text)
            var b = char_boundary_at(text)
            if b < a { b = a }
            var inserted = ''
            var n = next(4)
            var j = 0
            for j < n {
                append_piece(&inserted)
                j += 1
            }
            core.edit_string_splice(&text, a, b, inserted.ref(), inserted.len())
            inserted.deinit()
            wrapped.rewrap(text, width, 0 as u32, 0 as u64, m, &kept)
            var fresh = core.text_wrap_break_editable_lines(text, width, m)
            if !same_lines(kept, fresh) {
                failures += 1
                if failures <= 3 { println('rewrap differs from scratch at width', width as int, 'text bytes', text.len()) }
            }
            fresh.deinit()
            edit += 1
        }
        wrapped.deinit()
        kept.deinit()
        text.deinit()
        round += 1
    }
    check(failures == 0, 'rewrapping after edits matches wrapping from scratch')
}

fn main() {
    test_rewrapping_after_edits_matches_wrapping_from_scratch()
    println('text_edit_textarea tests:', g_pass, 'passed,', g_fail, 'failed')
}
