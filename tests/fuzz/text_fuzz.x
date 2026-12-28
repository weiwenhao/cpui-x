import allocator as ac
import libc
import cpui.src.core
import cpui.src.render
import cpui.src.testkit as tk

// Random texts edited at random in a text field, a text area and a wrapped selectable text; scripts/fuzz.py runs it and
// lists the seeds at which it crashes or prints a fault. FUZZ_FROM and FUZZ_TO are the seeds, FUZZ_STEPS how much is done
// in each, FUZZ_SAY prints it.

u64 g_state = 0 as u64

fn next(int below):int {
    g_state = g_state ^ (g_state << 13)
    g_state = g_state ^ (g_state >> 7)
    g_state = g_state ^ (g_state << 17)
    return ((g_state >> 11) % (below as u64)) as int
}

fn seed(int n) {
    g_state = (n as u64 + 1) * 0x9e3779b97f4a7c15
    var i = 0
    for i < 4 { next(2); i += 1 }
}

fn number(string name, int none):int {
    var value = libc.getenv(name.to_cstr())
    if value as anyptr == null { return none }
    return libc.atoi(value) as int
}

fn code(ptr<vec<u8>> out, int cp) { core.text_edit_push_cp(out, cp) }

fn between(int from, int to):int { return from + next(to - from + 1) }

// One to a few characters of one kind.
fn piece(ptr<vec<u8>> out) {
    var kind = next(24)
    if g_valid && (kind == 12 || kind == 13) { kind = 0 }
    var n = 1 + next(6)
    var i = 0
    if kind == 0 { code(out, 0x61); n = next(300) }
    if kind == 8 { n = 1 }
    if kind == 9 { code(out, 0x1F468) }
    for i < n {
        if kind == 0 || kind == 1 { code(out, between(0x300, 0x36F)) }
        if kind == 2 { code(out, between(0x5D0, 0x5EA)) }
        if kind == 3 { code(out, between(0x600, 0x6FF)) }
        if kind == 4 { code(out, between(0x900, 0x97F)) }
        if kind == 5 { code(out, between(0x4E00, 0x4E80)) }
        if kind == 6 { code(out, between(0x1780, 0x17F9)) }
        if kind == 7 { code(out, between(0x1000, 0x109F)) }
        if kind == 8 { if next(4) == 0 { code(out, 0x0A) } else { code(out, 0x20) } }
        if kind == 9 { code(out, 0x200D); code(out, between(0x1F466, 0x1F469)); if next(3) == 0 { code(out, 0x1F3FB + next(5)) } }
        if kind == 10 { code(out, between(0x1F1E6, 0x1F1FF)) }
        if kind == 11 { code(out, next(32)) }
        if kind == 12 { out.push((128 + next(128)) as u8) }
        if kind == 13 { out.push(0xF0 as u8); out.push(0x9F as u8) }
        if kind == 14 { out.push(0 as u8) }
        if kind == 15 { code(out, 9) }
        if kind == 16 { code(out, 0x2028 + next(2)) }
        if kind == 17 { code(out, between(0x202A, 0x202E)) }
        if kind == 18 { code(out, between(0x2066, 0x2069)) }
        if kind == 19 { code(out, between(0x200B, 0x200F)) }
        if kind == 20 { code(out, 0x0D); if next(2) == 0 { code(out, 0x0A) } }
        if kind == 21 { code(out, between(0xAC00, 0xAC80)); code(out, between(0x1100, 0x11FF)) }
        if kind == 22 { code(out, next(0x10FFFF)) }
        if kind >= 23 { code(out, between(0x20, 0x7E)) }
        i += 1
    }
}

fn random_text(int pieces):string {
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < pieces { piece(&bytes); i += 1 }
    if bytes.len() == 0 { return '' }
    return string.alloc(&ac.heap, &bytes[0] as anyptr, bytes.len())
}

type form_t: core.app_t = struct {
    string line
    string area
    string shown
    f32 width
    int caret
}

pub fn form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(8.0 as f32).gap(6.0 as f32).w_px(self.width).children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.line).show()
        ui.textarea(&self.area).max_rows(6).show()
        ui.text(self.shown).selectable().show()
    })
}

bool g_say = false
// Whether every text is whole UTF-8.
bool g_valid = false
int g_seed = 0

fn fault(string what) { println(what) }

fn check_carets(ptr<tk.harness_t> h, ptr<form_t> form) {
    // The carets are checked against both texts: the field that is no longer than its caret.
    var carets = h.ctx().text_inputs.carets
    var i = 0
    for i < carets.len() {
        var at = carets[i].cursor
        var text = form.line
        if i == 1 { text = form.area }
        if at.caret < 0 || at.anchor < 0 { fault('a caret below zero') }
        if at.caret > form.line.len() && at.caret > form.area.len() { fault('a caret past both texts') }
        var fits_line = at.caret <= form.line.len() && core.text_edit_is_char_boundary(form.line, at.caret)
        var fits_area = at.caret <= form.area.len() && core.text_edit_is_char_boundary(form.area, at.caret)
        if !fits_line && !fits_area { fault('a caret inside a character') }
        i += 1
    }
}

// The lines of `text` have all of it but the line ends and the spaces cut at the ends.
fn check_lines(string text, f32 width, f32 unit) {
    var lines = core.text_wrap_break_editable_lines(text, width, core.text_wrap_measure_uniform(unit))
    var at = 0
    var i = 0
    for i < lines.len() {
        if lines[i].start < at || lines[i].end < lines[i].start || lines[i].end > text.len() { fault('lines out of order') }
        for at < lines[i].start && at < text.len() {
            if text[at] != 10 && text[at] != 13 { fault('a line leaves text out'); break }
            at += 1
        }
        at = lines[i].end
        i += 1
    }
    for at < text.len() {
        if text[at] != 10 && text[at] != 13 { fault('the last line leaves text out'); break }
        at += 1
    }
    lines.deinit()
}

fn check_moves(string text) {
    var at = 0
    var steps = 0
    for at < text.len() {
        var to = core.edit_next_grapheme(text, at)
        if to <= at || to > text.len() { fault('the next letter is not after this one'); return }
        if core.edit_prev_grapheme(text, to) != at { fault('the letter before the next is another one'); return }
        at = to
        steps += 1
        if steps > 400 { return }
    }
}

fn check_history(int edits) {
    var text = random_text(next(5))
    var first = core.text_edit_clone(text)
    var history = core.edit_history_new()
    var cursor = core.cursor_at(text.len())
    var i = 0
    for i < edits {
        if next(2) == 0 {
            cursor = core.cursor_span(core.text_edit_fit_boundary(text, next(text.len() + 1)), core.text_edit_fit_boundary(text, next(text.len() + 1)))
        }
        var kind = next(4)
        var put = ''
        var at = cursor.selection()
        var join = core.EDIT_JOIN_DELETING
        if kind == 0 { at = core.edit_backward(text, cursor) }
        if kind == 1 { at = core.edit_forward(text, cursor) }
        if kind == 2 { join = core.EDIT_JOIN_TYPING; put = random_text(next(3)) }
        if kind == 3 { join = core.EDIT_JOIN_NEVER; put = random_text(next(3)) }
        history.replace(&text, &cursor, at[0], at[1], put.ref(), put.len(), join, i as f64 * 0.4)
        i += 1
    }
    var last = core.text_edit_clone(text)
    for history.undo(&text, &cursor) {}
    if text != first { fault('undo does not give the old text back') }
    for history.redo(&text, &cursor) {}
    if text != last { fault('redo does not give the new text back') }
    history.deinit()
}

// The same interface drawn with nothing kept by the renderer.
fn check_pixels(ptr<tk.harness_t> h) {
    h.frame()
    h.target.invalidate()
    h.frame()
    var before = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var i = 0
    for i < h.target.target.pixels.len() { before.push(h.target.target.pixels[i]); i += 1 }
    h.resize(h.width, h.height)
    var after = h.target.target.pixels
    if after.len() != before.len() { fault('another size'); return }
    i = 0
    for i < before.len() {
        if before[i] != after[i] { fault('drawn from what is kept, the pixels differ'); break }
        i += 1
    }
    before.deinit()
}

fn main() {
    var from = number('FUZZ_FROM', 0)
    var to = number('FUZZ_TO', 10)
    var steps = number('FUZZ_STEPS', 60)
    g_say = number('FUZZ_SAY', 0) == 1
    g_valid = number('FUZZ_VALID', 0) == 1
    var n = from
    for n < to {
        println(n)
        g_seed = n
        libc.alarm(3)
        seed(n)
        check_history(12)
        var plain = random_text(1 + next(40))
        check_moves(plain)
        check_lines(plain, (1 + next(60)) as f32, 5.0)
        var form = form_t{line: random_text(next(12)), area: random_text(next(40)), shown: random_text(next(40)), width: 400.0}
        if next(30) == 0 { form.shown = random_text(3000) }
        var h = tk.sized(core.app_runner_app_for(&form), 420.0, 420.0)
        var y = 24.0 as f32
        if next(3) != 0 { y = 70.0 }
        h.click_at(20.0 + next(300) as f32, y)
        var k = 0
        for k < steps {
            h.now += 0.05 * next(12) as f64
            var what = next(20)
            if g_say { println('  step', k, 'does', what) }
            if what < 5 { h.type_text(random_text(1 + next(3))) }
            if what == 5 { h.key(core.KEY_BACKSPACE) }
            if what == 6 { h.key(core.KEY_DELETE) }
            if what >= 7 && what <= 10 {
                h.hold_shift(next(3) == 0)
                h.key(core.KEY_LEFT + next(6))
                h.hold_shift(false)
            }
            if what == 11 { h.key(core.KEY_HOME + next(2)) }
            if what == 12 { h.key(core.KEY_UNDO) }
            if what == 13 { h.key(core.KEY_REDO) }
            if what == 14 { h.key(core.KEY_ENTER) }
            if what == 15 { h.drag_at(next(420) as f32, next(420) as f32, next(420) as f32, next(420) as f32) }
            if what == 16 { h.compose(random_text(1 + next(2))) }
            if what == 17 { var cx = next(420) as f32; var cy = next(420) as f32; h.click_at(cx, cy); h.click_at(cx, cy) }
            if what == 18 { form.width = (20 + next(390)) as f32; h.frame() }
            if what == 19 { h.key(core.KEY_PAGE_UP + next(2)) }
            check_carets(&h, &form)
            k += 1
        }
        h.compose('')
        check_pixels(&h)
        n += 1
    }
}
