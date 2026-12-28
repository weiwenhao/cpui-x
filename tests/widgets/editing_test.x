import allocator as ac
import cpui.src.core
import cpui.src.render

// Ports of cpui's edit/tests.rs and of tests/integration/editing.rs and keys.rs (the text input
// parts), driven through app_runner frames as cpui_test::Harness drives them.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// ---------------------------------------------------------------------------
// edit/tests.rs
// ---------------------------------------------------------------------------

fn test_backspace_and_delete_take_whole_graphemes_or_the_selection() {
    var text = 'a👍🏽b'
    var emoji_start = 1
    var emoji_end = text.len() - 1
    var b = core.edit_backward(text, core.cursor_at(emoji_end))
    check(b[0] == emoji_start && b[1] == emoji_end, 'backward takes the whole emoji')
    var f = core.edit_forward(text, core.cursor_at(emoji_start))
    check(f[0] == emoji_start && f[1] == emoji_end, 'forward takes the whole emoji')
    var e = core.edit_forward(text, core.cursor_at(text.len()))
    check(e[0] == text.len() && e[1] == text.len(), 'forward at the end takes nothing')
    var s = core.edit_backward(text, core.cursor_span(5, 1))
    check(s[0] == 1 && s[1] == 5, 'backward takes the selection')
}

fn rep(ptr<core.edit_history_t> h, ptr<string> text, ptr<core.cursor_t> cursor, int start, int end, string insert, int join, f64 now) {
    h.replace(text, cursor, start, end, insert.ref(), insert.len(), join, now)
}

// Typing and deleting join one step while the caret stays where the last edit left it and within a
// second; a step of its own never joins, and an edit after undo drops the redo.
fn test_undo_steps() {
    var history = core.edit_history_new()
    var text = ''
    var cursor = core.cursor_at(0)
    rep(&history, &text, &cursor, 0, 0, 'a', core.EDIT_JOIN_TYPING, 0.0)
    rep(&history, &text, &cursor, 1, 1, 'b', core.EDIT_JOIN_TYPING, 0.1)
    rep(&history, &text, &cursor, 2, 2, 'c', core.EDIT_JOIN_TYPING, 0.2)
    rep(&history, &text, &cursor, 1, 3, '', core.EDIT_JOIN_DELETING, 0.3)
    rep(&history, &text, &cursor, 0, 1, '', core.EDIT_JOIN_DELETING, 0.4)
    // A second later, typing starts a step of its own, as does a paste right after it.
    rep(&history, &text, &cursor, 0, 0, 'x', core.EDIT_JOIN_TYPING, 1.5)
    rep(&history, &text, &cursor, 1, 1, 'yz', core.EDIT_JOIN_NEVER, 1.51)
    check(text == 'xyz', 'undo_steps: edits apply')
    var steps = 0
    var ok = true
    for history.undo(&text, &cursor) {
        steps += 1
        if steps == 1 { ok = ok && text == 'x' && cursor.same(core.cursor_at(1)) }
        if steps == 2 { ok = ok && text == '' && cursor.same(core.cursor_at(0)) }
        if steps == 3 { ok = ok && text == 'abc' && cursor.same(core.cursor_at(3)) }
        if steps == 4 { ok = ok && text == '' && cursor.same(core.cursor_at(0)) }
    }
    check(steps == 4 && ok, 'undo_steps: four steps back')
    var r1 = history.redo(&text, &cursor)
    var r2 = history.redo(&text, &cursor)
    check(r1 && r2 && text == '' && cursor.same(core.cursor_at(0)), 'undo_steps: two redos')
    rep(&history, &text, &cursor, 0, 0, 'q', core.EDIT_JOIN_TYPING, 2.0)
    check(!history.redo(&text, &cursor), 'undo_steps: an edit drops the redo')
    // Text replaced from outside the history cannot be undone into.
    text = 'replaced'
    check(!history.undo(&text, &cursor) && text == 'replaced', 'undo_steps: outside text is not undone')
    history.deinit()
}

fn test_moving_with_extend_keeps_the_anchor() {
    var cursor = core.cursor_at(2)
    cursor.move_to(5, true)
    var s = cursor.selection()
    check(s[0] == 2 && s[1] == 5, 'extend to 5')
    cursor.move_to(1, true)
    s = cursor.selection()
    check(s[0] == 1 && s[1] == 2, 'extend back past the anchor')
    cursor.move_to(4, false)
    check(!cursor.has_selection(), 'a plain move drops the selection')
}

fn test_words_skip_spaces_and_punctuation() {
    var text = 'hello, big world'
    check(core.edit_next_word(text, 0) == 5, 'next_word 0')
    check(core.edit_next_word(text, 5) == 10, 'next_word 5')
    check(core.edit_prev_word(text, text.len()) == 11, 'prev_word end')
    check(core.edit_prev_word(text, 11) == 7, 'prev_word 11')
    var w = core.edit_word_at(text, 8)
    check(w[0] == 7 && w[1] == 10, 'word_at 8')
    var w2 = core.edit_word_at(text, text.len())
    check(w2[0] == 11 && w2[1] == 16, 'word_at end')
}

fn test_clamp_snaps_to_char_boundaries() {
    var cursor = core.cursor_span(99, 2).clamp('中文')
    check(cursor.anchor == 6 && cursor.caret == 0, 'clamp snaps to char boundaries')
}

// Bytes that belong to no character stay with the letter before them, and every step goes on.
fn test_broken_bytes_stay_with_the_letter_before() {
    [u8; 6] bytes = [97, 128, 129, 98, 240, 159]
    var text = string.alloc(&ac.heap, &bytes[0] as anyptr, 6)
    check(core.edit_next_grapheme(text, 0) == 3 && core.edit_next_grapheme(text, 3) == 4 && core.edit_next_grapheme(text, 4) == 6, 'forward past broken bytes')
    check(core.edit_prev_grapheme(text, 6) == 4 && core.edit_prev_grapheme(text, 4) == 3 && core.edit_prev_grapheme(text, 3) == 0, 'back past broken bytes')
}

// ---------------------------------------------------------------------------
// The harness: frames 16 ms apart, clicks as press and release in frames of their own.
// ---------------------------------------------------------------------------

f64 g_now = 0.0

// The window: frames draw offscreen through the platform's fonts, as cpui-test's Harness does,
// so that the text is measured and clicks land on characters.
core.offscreen_t g_screen = core.offscreen_t{}
bool g_has_screen = false
f32 g_screen_w = 0.0
f32 g_screen_h = 0.0

fn frame(ptr<core.app_runner_t> r):core.frame_output_t {
    g_now += 0.016
    return g_screen.frame(r, g_now)
}

// Harness::with: a runner in a `w` × `h` window, started and through its first frame. Rust's
// first frame always lays out twice (Context::built_size changes); here that is two frames.
fn new_runner(core.app_runner_app_t app, f32 w, f32 h):core.app_runner_t {
    if !g_has_screen || g_screen_w != w || g_screen_h != h {
        if g_has_screen { g_screen.target.pixels.deinit() }
        g_screen = core.offscreen_new(w, h, 1.0 as f32)
        g_has_screen = true
        g_screen_w = w
        g_screen_h = h
    } else {
        g_screen.invalidate()
    }
    var r = core.app_runner_new(app, w, h)
    r.start()
    frame(&r)
    return r
}


fn click_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.push_pointer_move(x, y)
    r.push_pointer_down(x, y)
    frame(r)
    r.push_pointer_up(x, y)
    frame(r)
}

// Clicks at a point a second after anything before, so that it starts no double click.
fn single_click(ptr<core.app_runner_t> r, f32 x, f32 y) {
    g_now += 1.0
    click_at(r, x, y)
}

fn key(ptr<core.app_runner_t> r, int k):core.frame_output_t {
    r.ui.ctx.input.keys.push(k)
    return frame(r)
}

fn shift_key(ptr<core.app_runner_t> r, int k):core.frame_output_t {
    r.ui.ctx.input.shift = true
    r.ui.ctx.input.keys.push(k)
    var out = frame(r)
    r.ui.ctx.input.shift = false
    return out
}

fn type_text(ptr<core.app_runner_t> r, string text):core.frame_output_t {
    r.ui.ctx.input.push_text(text)
    return frame(r)
}

fn paste_text(ptr<core.app_runner_t> r, string text):core.frame_output_t {
    r.ui.ctx.input.shortcuts.push(core.shortcut_command(core.keycode_char(118), r.ui.ctx.input.is_apple))
    r.ui.ctx.input.push_text(text)
    return frame(r)
}

fn clipboard_is(core.frame_output_t out, string text):bool { return out.has_clipboard && out.clipboard == text }

// ---------------------------------------------------------------------------
// editing.rs: Form
// ---------------------------------------------------------------------------

pub type form_t:core.app_t = struct {
    string value
    bool multiline
    bool password
    bool read_only
    int max_length
    render.rect_t input
    int changed
    int submitted
    int pasted
    bool has_replace
    int replace_start
    int replace_end
    string replace_text
    bool has_select
    int select_start
    int select_end
    bool has_selection
    core.text_selection_t selection
}

pub fn form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0 as f32).w_px(320.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var input = ui.text_input(&self.value)
        if self.password { input = input.password() }
        if self.read_only { input = input.read_only() }
        if self.max_length > 0 { input = input.max_length(self.max_length) }
        if self.multiline { input = input.multiline(3) }
        var r = input.response()
        self.input = r.rect()
        if r.changed { self.changed += 1 }
        if r.submitted { self.submitted += 1 }
        if r.pasted { self.pasted += 1 }
        if self.has_replace {
            self.has_replace = false
            ui.replace_text(r, self.replace_start, self.replace_end, self.replace_text)
        }
        if self.has_select {
            self.has_select = false
            ui.select_text(r, self.select_start, self.select_end)
        }
        var sel = ui.text_selection(r)
        self.has_selection = sel[0]
        self.selection = sel[1]
    })
}

fn form_new(string value, bool multiline):form_t {
    var f = form_t{}
    f.value = value
    f.multiline = multiline
    f.replace_text = ''
    return f
}

fn form_runner(ptr<form_t> f):core.app_runner_t {
    var runner = new_runner(core.app_runner_app_for(f), 600.0 as f32, 400.0 as f32)
    return runner
}

fn focus(ptr<core.app_runner_t> r, ptr<form_t> f) {
    single_click(r, f.input.x + f.input.w - 4.0, f.input.y + 12.0)
}

fn test_select_all_then_typing_replaces_everything() {
    var f = form_new('旧的内容', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    key(&r, core.KEY_SELECT_ALL)
    type_text(&r, '新')
    check(f.value == '新' && f.changed > 0, 'select all then typing replaces everything')
}

// A step of keys_and_text_apply_in_the_order_they_arrived: the key `k` (push_key), or `text` when
// `k` is negative, then a frame of its own when `split`.
fn order_step(ptr<core.app_runner_t> r, bool split, int k, string text) {
    if k >= 0 {
        r.ui.ctx.input.push_key(k)
    } else {
        r.ui.ctx.input.push_text(text)
    }
    if split { frame(r) }
}

fn order_form(ptr<form_t> f):core.app_runner_t {
    var r = form_runner(f)
    frame(&r)
    focus(&r, f)
    key(&r, core.KEY_END)
    return r
}

// editing.rs keys_and_text_apply_in_the_order_they_arrived: each step is a key or text, delivered in
// one frame or one per frame.
fn test_keys_and_text_apply_in_the_order_they_arrived() {
    [bool; 2] splits = [false, true]
    var si = 0
    for si < 2 {
        var split = splits[si]
        var f1 = form_new('AB', false)
        var r1 = order_form(&f1)
        order_step(&r1, split, core.KEY_BACKSPACE, '')
        order_step(&r1, split, -1, 'x')
        frame(&r1)
        check(f1.value == 'Ax', 'order: Backspace then x')

        var f2 = form_new('AB', false)
        var r2 = order_form(&f2)
        order_step(&r2, split, -1, 'x')
        order_step(&r2, split, core.KEY_BACKSPACE, '')
        frame(&r2)
        check(f2.value == 'AB', 'order: x then Backspace')

        var f3 = form_new('AB', false)
        var r3 = order_form(&f3)
        order_step(&r3, split, -1, 'x')
        order_step(&r3, split, core.KEY_LEFT, '')
        order_step(&r3, split, -1, 'y')
        order_step(&r3, split, core.KEY_END, '')
        order_step(&r3, split, -1, 'z')
        frame(&r3)
        check(f3.value == 'AByxz', 'order: x Left y End z')

        var f4 = form_new('AB', false)
        var r4 = order_form(&f4)
        order_step(&r4, split, core.KEY_BACKSPACE, '')
        order_step(&r4, split, core.KEY_BACKSPACE, '')
        order_step(&r4, split, -1, 'xy')
        order_step(&r4, split, core.KEY_BACKSPACE, '')
        frame(&r4)
        check(f4.value == 'x', 'order: Backspace Backspace xy Backspace')

        // Space arrives both as a key and as text.
        var f5 = form_new('AB', false)
        var r5 = order_form(&f5)
        order_step(&r5, split, core.KEY_BACKSPACE, '')
        order_step(&r5, split, core.KEY_SPACE, '')
        order_step(&r5, split, -1, ' ')
        order_step(&r5, split, -1, 'x')
        frame(&r5)
        check(f5.value == 'A x', 'order: Backspace Space, its space, x')
        si += 1
    }
}

// editing.rs input_beyond_the_passes_of_a_frame_waits_for_the_next
fn test_input_beyond_the_passes_of_a_frame_waits_for_the_next() {
    var f = form_new('AB', false)
    var r = order_form(&f)
    r.ui.ctx.input.push_text('a')
    r.ui.ctx.input.push_key(core.KEY_BACKSPACE)
    r.ui.ctx.input.push_text('b')
    r.ui.ctx.input.push_key(core.KEY_BACKSPACE)
    r.ui.ctx.input.push_text('c')
    r.ui.ctx.input.push_key(core.KEY_BACKSPACE)
    r.ui.ctx.input.push_text('d')
    r.ui.ctx.input.push_key(core.KEY_BACKSPACE)
    r.ui.ctx.input.push_text('e')
    r.ui.ctx.input.push_key(core.KEY_BACKSPACE)
    var out = type_text(&r, 'f')
    check(out.repaint, 'beyond the passes: the rest is drawn right away')
    check(f.value != 'ABf', 'beyond the passes: not all of it in one frame')
    frame(&r)
    frame(&r)
    check(f.value == 'ABf', 'beyond the passes: the rest follows in the next frames')
}

fn test_keys_pushed_directly_come_after_the_frames_text() {
    var f = form_new('AB', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    key(&r, core.KEY_END)
    r.ui.ctx.input.keys.push(core.KEY_BACKSPACE)
    type_text(&r, 'x')
    check(f.value == 'AB', 'keys pushed directly come after the frame text')
}

fn test_shift_arrows_select_and_words_move_by_word() {
    var f = form_new('hello big world', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    // Select the last word and type over it.
    shift_key(&r, core.KEY_WORD_LEFT)
    type_text(&r, 'there')
    check(f.value == 'hello big there', 'shift word left selects the last word')
    // Selects the r.
    key(&r, core.KEY_LEFT)
    key(&r, core.KEY_LEFT)
    shift_key(&r, core.KEY_RIGHT)
    key(&r, core.KEY_BACKSPACE)
    check(f.value == 'hello big thee', 'shift right selects one character')
}

fn test_copy_and_cut_fill_the_clipboard_and_paste_flattens_newlines() {
    var f = form_new('剪切这几个字', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    r.ui.ctx.input.shift = true
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    frame(&r)
    r.ui.ctx.input.shift = false
    var copied = key(&r, core.KEY_COPY)
    check(clipboard_is(copied, '几个字'), 'copy fills the clipboard')
    check(f.value == '剪切这几个字', 'copying leaves the text unchanged')
    var cut = key(&r, core.KEY_CUT)
    check(clipboard_is(cut, '几个字') && f.value == '剪切这', 'cut fills the clipboard and removes the text')
    // Without a selection, Copy and Cut do nothing.
    r.ui.ctx.input.keys.push(core.KEY_COPY)
    r.ui.ctx.input.keys.push(core.KEY_CUT)
    var none = frame(&r)
    check(!none.has_clipboard, 'copy and cut without a selection do nothing')
    // Pasted newlines become spaces in a single-line input.
    type_text(&r, '第一行\n第二行')
    check(f.value == '剪切这第一行 第二行', 'newlines become spaces in a single-line input')
}

fn test_clicking_places_the_caret_and_double_click_selects_a_word() {
    var f = form_new('alpha beta', false)
    var r = form_runner(&f)
    frame(&r)
    var rect = f.input
    single_click(&r, rect.x + 11.0, rect.y + 12.0)
    type_text(&r, '>')
    check(f.value == '>alpha beta', 'a click places the caret')
    var x = rect.x + 10.0 + 60.0
    var y = rect.y + 12.0
    single_click(&r, x, y)
    g_now += 0.1
    click_at(&r, x, y)
    type_text(&r, 'gamma')
    check(f.value == '>alpha gamma', 'a double click selects a word')
}

fn test_long_text_scrolls_to_keep_the_caret_visible() {
    var f = form_new('', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    type_text(&r, '很长的一行文字很长的一行文字很长的一行文字很长的一行文字很长的一行文字很长的一行文字很长的一行文字很长的一行文字很长的一行文字很长的一行文字')
    frame(&r)
    var out = frame(&r)
    var rect = f.input
    check(out.has_ime_area && out.ime_area.x > rect.x && out.ime_area.x < rect.x + rect.w, 'the caret stays in view at the end')
    key(&r, core.KEY_HOME)
    var home = frame(&r)
    check(home.has_ime_area && home.ime_area.x < rect.x + 20.0, 'Home scrolls back to the start')
}

fn test_multiline_inputs_insert_newlines_and_move_between_lines() {
    var f = form_new('', true)
    var r = form_runner(&f)
    frame(&r)
    check(f.input.h > 60.0, 'three lines tall')
    focus(&r, &f)
    type_text(&r, '第一行')
    key(&r, core.KEY_ENTER)
    type_text(&r, '第二行')
    check(f.value == '第一行\n第二行', 'Enter inserts a newline')
    key(&r, core.KEY_UP)
    key(&r, core.KEY_END)
    type_text(&r, '！')
    check(f.value == '第一行！\n第二行', 'Up and End reach the end of the first line')
    r.ui.ctx.input.keys.push(core.KEY_DOWN)
    r.ui.ctx.input.keys.push(core.KEY_HOME)
    frame(&r)
    type_text(&r, '→')
    check(f.value == '第一行！\n→第二行', 'Down and Home reach the start of the second line')
}

fn test_dragging_selects_text() {
    var f = form_new('drag to select', false)
    var r = form_runner(&f)
    frame(&r)
    var rect = f.input
    var y = rect.y + 12.0
    r.push_pointer_move(rect.x + 11.0, y)
    r.push_pointer_down(rect.x + 11.0, y)
    frame(&r)
    // Dragging past the right edge selects to the end.
    r.push_pointer_move(rect.x + rect.w + 40.0, y)
    frame(&r)
    r.push_pointer_up(rect.x + rect.w + 40.0, y)
    frame(&r)
    type_text(&r, 'x')
    check(f.value == 'x', 'dragging selects text')
}

fn test_passwords_are_masked_and_cannot_be_copied() {
    var f = form_new('密码ab', false)
    f.password = true
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    type_text(&r, 'c')
    check(f.value == '密码abc', 'a password takes typing')
    key(&r, core.KEY_SELECT_ALL)
    var copied = key(&r, core.KEY_COPY)
    check(!copied.has_clipboard, 'a password cannot be copied')
    var cut = key(&r, core.KEY_CUT)
    check(!cut.has_clipboard && f.value == '密码abc', 'a password cannot be cut')
    // Arrows move by characters.
    r.ui.ctx.input.keys.push(core.KEY_END)
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    r.ui.ctx.input.keys.push(core.KEY_BACKSPACE)
    frame(&r)
    check(f.value == '密abc', 'arrows move by characters')
    var rect = f.input
    single_click(&r, rect.x + 11.0, rect.y + 12.0)
    type_text(&r, '<')
    single_click(&r, rect.x + rect.w - 4.0, rect.y + 12.0)
    type_text(&r, '>')
    check(f.value == '<密abc>', 'clicks land between the dots')
    // A double click selects everything, not a word.
    f.value = 'one two'
    frame(&r)
    single_click(&r, rect.x + 14.0, rect.y + 12.0)
    g_now += 0.1
    click_at(&r, rect.x + 14.0, rect.y + 12.0)
    type_text(&r, 'x')
    check(f.value == 'x', 'a double click selects the whole password')
}

fn test_pastes_are_reported_with_or_without_text() {
    var f = form_new('', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    r.ui.ctx.input.shortcuts.push(core.shortcut_command(core.keycode_char(118), r.ui.ctx.input.is_apple))
    frame(&r)
    check(f.pasted == 1 && f.changed == 0, 'a paste without text is reported')
    paste_text(&r, '粘贴')
    check(f.pasted == 2 && f.value == '粘贴', 'a paste with text is reported')
    f.read_only = true
    r.ui.ctx.input.shortcuts.push(core.shortcut_command(core.keycode_char(118), r.ui.ctx.input.is_apple))
    frame(&r)
    check(f.pasted == 2, 'a read-only input takes no paste')
}

fn test_read_only_inputs_can_be_copied_but_not_changed() {
    var f = form_new('只读的内容', false)
    f.read_only = true
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    type_text(&r, '新')
    r.ui.ctx.input.keys.push(core.KEY_BACKSPACE)
    r.ui.ctx.input.keys.push(core.KEY_DELETE)
    r.ui.ctx.input.keys.push(core.KEY_ENTER)
    frame(&r)
    key(&r, core.KEY_SELECT_ALL)
    var cut = key(&r, core.KEY_CUT)
    check(!cut.has_clipboard && f.changed == 0, 'a read-only input cannot be cut')
    type_text(&r, '替换')
    check(f.value == '只读的内容', 'a read-only input keeps its text')
    var copied = key(&r, core.KEY_COPY)
    check(clipboard_is(copied, '只读的内容'), 'a read-only input can be copied')
}

fn test_only_an_editable_input_asks_for_the_input_method() {
    var f = form_new('ab', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    var out = frame(&r)
    check(out.ime && out.has_ime_area, 'an editable input enables the IME')
    f.read_only = true
    var ro = frame(&r)
    check(!ro.ime && !ro.has_ime_area, 'a read-only input leaves the IME off')
    key(&r, core.KEY_SELECT_ALL)
    var copied = key(&r, core.KEY_COPY)
    check(clipboard_is(copied, 'ab'), 'a read-only input can still be copied')
}

// The limit counts characters; replacing a selection frees room.
fn test_max_length_stops_typing_and_pasting_at_the_limit() {
    var f = form_new('中文', false)
    f.max_length = 4
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    type_text(&r, 'abc')
    check(f.value == '中文ab', 'room for only two more characters')
    var changes = f.changed
    type_text(&r, 'x')
    check(f.value == '中文ab' && f.changed == changes, 'nothing more at the limit')
    r.ui.ctx.input.shift = true
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    r.ui.ctx.input.keys.push(core.KEY_LEFT)
    frame(&r)
    r.ui.ctx.input.shift = false
    type_text(&r, 'xyz')
    check(f.value == '中文xy', 'replacing a selection frees room')
    // Already overlong text stays; it only cannot grow.
    f.value = '已经超过四个字'
    frame(&r)
    key(&r, core.KEY_END)
    type_text(&r, '!')
    check(f.value == '已经超过四个字', 'overlong text cannot grow')
    key(&r, core.KEY_BACKSPACE)
    check(f.value == '已经超过四个', 'overlong text can shrink')
}

fn test_enter_does_not_submit_a_multiline_input_that_cannot_take_a_newline() {
    var round = 0
    for round < 2 {
        var f = form_new('ab', true)
        f.read_only = round == 0
        if round == 1 { f.max_length = 2 }
        var r = form_runner(&f)
        frame(&r)
        focus(&r, &f)
        r.ui.ctx.input.keys.push(core.KEY_END)
        r.ui.ctx.input.keys.push(core.KEY_ENTER)
        frame(&r)
        check(f.value == 'ab' && f.submitted == 0, 'Enter does not submit a multiline input that cannot take a newline')
        round += 1
    }
    // A single line still submits, read-only included.
    var f2 = form_new('ab', false)
    f2.read_only = true
    var r2 = form_runner(&f2)
    frame(&r2)
    focus(&r2, &f2)
    key(&r2, core.KEY_ENTER)
    check(f2.submitted == 1, 'a read-only single line submits')
}

// Typing undoes as one step and a paste as another.
fn test_undo_takes_back_typing_and_pastes() {
    var f = form_new('', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    type_text(&r, 'he')
    type_text(&r, 'llo')
    paste_text(&r, ' world')
    key(&r, core.KEY_UNDO)
    check(f.value == 'hello', 'undo takes back the paste')
    key(&r, core.KEY_UNDO)
    check(f.value == '', 'undo takes back the typing')
}

fn test_the_app_reads_replaces_and_selects_text_in_steps_of_its_own() {
    var f = form_new('', false)
    var r = form_runner(&f)
    frame(&r)
    focus(&r, &f)
    type_text(&r, 'Some words')
    var range = f.selection.range()
    check(f.has_selection && f.selection.caret == 10 && range[0] == 10 && range[1] == 10, 'the app reads the selection')
    var caret = f.selection.caret_rect
    var input = f.input
    check(caret.x > input.x && caret.x + caret.w < input.x + input.w && caret.y > input.y, 'the caret rectangle lies in the input')
    // A toolbar wraps the first word and keeps it selected; typing replaces it.
    f.has_replace = true
    f.replace_start = 0
    f.replace_end = 4
    f.replace_text = '**Some**'
    f.has_select = true
    f.select_start = 2
    f.select_end = 6
    frame(&r)
    check(f.value == '**Some** words', 'the app replaces text')
    var sel = f.selection.range()
    check(sel[0] == 2 && sel[1] == 6, 'the app selects text')
    type_text(&r, 'Many')
    check(f.value == '**Many** words', 'typing replaces the selection')
    key(&r, core.KEY_UNDO)
    check(f.value == '**Some** words', 'undo the typing')
    key(&r, core.KEY_UNDO)
    check(f.value == 'Some words', 'undo the replacement')
    key(&r, core.KEY_UNDO)
    check(f.value == '', 'undo the first typing')
}

// ---------------------------------------------------------------------------
// editing.rs: Chat, three inputs; Enter in the first sends its text and empties it.
// ---------------------------------------------------------------------------

pub type chat_t:core.app_t = struct {
    string first
    string second
    string third
    int sent
    string last_sent
}

pub fn chat_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0 as f32).gap(10.0 as f32).w_px(320.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        if ui.text_input(&self.first).autofocus().response().submitted {
            self.sent += 1
            self.last_sent = self.first
            self.first = ''
        }
        ui.text_input(&self.second).show()
        ui.text_input(&self.third).show()
    })
}

fn test_text_typed_after_tab_goes_to_the_next_input() {
    var c = chat_t{first: '', second: '', third: '', last_sent: ''}
    var r = new_runner(core.app_runner_app_for(&c), 800.0 as f32, 600.0 as f32)
    frame(&r)
    r.ui.ctx.input.push_text('a')
    r.ui.ctx.input.push_key(core.KEY_TAB)
    r.ui.ctx.input.push_text('b')
    r.ui.ctx.input.push_key(core.KEY_TAB)
    r.ui.ctx.input.push_text('c')
    frame(&r)
    check(c.first == 'a' && c.second == 'b' && c.third == 'c', 'text typed after Tab goes to the next input')
}

fn test_text_typed_after_enter_follows_what_enter_did() {
    var c = chat_t{first: '', second: '', third: '', last_sent: ''}
    var r = new_runner(core.app_runner_app_for(&c), 800.0 as f32, 600.0 as f32)
    frame(&r)
    r.ui.ctx.input.push_text('hi')
    r.ui.ctx.input.push_key(core.KEY_ENTER)
    type_text(&r, 'x')
    check(c.sent == 1 && c.last_sent == 'hi' && c.first == 'x', 'text typed after Enter follows what Enter did')
}

// ---------------------------------------------------------------------------
// keys.rs: a focused text input keeps its editing keys.
// ---------------------------------------------------------------------------

pub type keys_page_t:core.app_t = struct {
    string text
    vec<int> seen
    int clicks
}

pub fn keys_page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    [int; 5] watched = [core.KEY_BACKSPACE, core.KEY_ENTER, core.KEY_SPACE, core.KEY_LEFT, core.KEY_ESCAPE]
    var i = 0
    for i < 5 {
        if ui.key_pressed(watched[i]) { self.seen.push(watched[i]) }
        i += 1
    }
    ui.column().p(20.0 as f32).gap(10.0 as f32).w_px(300.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.text).placeholder('名字').show()
        if ui.button('提交').response().clicked { self.clicks += 1 }
    })
}

fn seen_after(ptr<core.app_runner_t> r, ptr<keys_page_t> p, int k):int {
    p.seen.deinit()
    p.seen = vec<int>.alloc(&ac.heap, 0, 0)
    key(r, k)
    return p.seen.len()
}

fn test_a_focused_text_input_keeps_its_editing_keys() {
    var p = keys_page_t{text: '张三', seen: vec<int>.alloc(&ac.heap, 0, 0)}
    var r = new_runner(core.app_runner_app_for(&p), 800.0 as f32, 600.0 as f32)
    frame(&r)
    check(seen_after(&r, &p, core.KEY_BACKSPACE) == 1 && p.text == '张三', 'keys reach the interface when nothing has focus')
    var at = r.ui.rect_of(r.ui.ctx.focus.focusables[0].id)
    click_at(&r, at[1].x + at[1].w / 2.0, at[1].y + at[1].h / 2.0)
    check(seen_after(&r, &p, core.KEY_BACKSPACE) == 0 && p.text == '张', 'a focused input keeps Backspace')
    check(seen_after(&r, &p, core.KEY_LEFT) == 0, 'a focused input keeps Left')
    check(seen_after(&r, &p, core.KEY_ESCAPE) == 1, 'inputs ignore Escape')
}

fn main() {
    test_backspace_and_delete_take_whole_graphemes_or_the_selection()
    test_undo_steps()
    test_moving_with_extend_keeps_the_anchor()
    test_words_skip_spaces_and_punctuation()
    test_clamp_snaps_to_char_boundaries()
    test_broken_bytes_stay_with_the_letter_before()
    test_select_all_then_typing_replaces_everything()
    test_keys_and_text_apply_in_the_order_they_arrived()
    test_input_beyond_the_passes_of_a_frame_waits_for_the_next()
    test_keys_pushed_directly_come_after_the_frames_text()
    test_shift_arrows_select_and_words_move_by_word()
    test_copy_and_cut_fill_the_clipboard_and_paste_flattens_newlines()
    test_clicking_places_the_caret_and_double_click_selects_a_word()
    test_long_text_scrolls_to_keep_the_caret_visible()
    test_multiline_inputs_insert_newlines_and_move_between_lines()
    test_dragging_selects_text()
    test_passwords_are_masked_and_cannot_be_copied()
    test_pastes_are_reported_with_or_without_text()
    test_read_only_inputs_can_be_copied_but_not_changed()
    test_only_an_editable_input_asks_for_the_input_method()
    test_max_length_stops_typing_and_pasting_at_the_limit()
    test_enter_does_not_submit_a_multiline_input_that_cannot_take_a_newline()
    test_undo_takes_back_typing_and_pastes()
    test_the_app_reads_replaces_and_selects_text_in_steps_of_its_own()
    test_text_typed_after_tab_goes_to_the_next_input()
    test_text_typed_after_enter_follows_what_enter_did()
    test_a_focused_text_input_keeps_its_editing_keys()
    println('ui_editing tests:', g_pass, 'passed,', g_fail, 'failed')
}
