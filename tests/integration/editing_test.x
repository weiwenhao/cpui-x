import allocator as ac
import cpui.src.core
import cpui.src.icons
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/editing.rs: input editing (the tests not ported in ui_editing_test).

// ---- Form ----

type form_t:core.app_t = struct {
    string value
    bool multiline
    bool password
    bool read_only
    bool has_max_length
    int max_length
    bool search
    r.rect_t input
    int changed
    int submitted
    int pasted
    // Keys taken before the input every pass.
    vec<int> take
    // Asked of the input once, in this order.
    bool has_replace
    int replace_start
    int replace_end
    string replace_text
    bool has_select
    int select_start
    int select_end
    // Read every pass.
    bool has_selection
    core.text_selection_t selection
    bool has_scroll
    core.scroll_metrics_t scroll
}

pub fn form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).w_px(320.0)).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < self.take.len() {
            ui.take_key(self.take[i])
            i += 1
        }
        var input = ui.text_input(&self.value)
        if self.password { input = input.password() }
        if self.read_only { input = input.read_only() }
        if self.has_max_length { input = input.max_length(self.max_length) }
        if self.search { input = input.icon(core.icon_named(icons.ICON_SEARCH)).clearable() }
        if self.multiline { input = input.multiline(3) }
        var resp = input.response()
        self.input = resp.last_rect
        if resp.changed { self.changed += 1 }
        if resp.submitted { self.submitted += 1 }
        if resp.pasted { self.pasted += 1 }
        if self.has_replace {
            self.has_replace = false
            ui.replace_text(resp, self.replace_start, self.replace_end, self.replace_text)
        }
        if self.has_select {
            self.has_select = false
            ui.select_text(resp, self.select_start, self.select_end)
        }
        var selection = ui.text_selection(resp)
        self.has_selection = selection[0]
        self.selection = selection[1]
        var scroll = ui.scroll_metrics(resp.id)
        self.has_scroll = scroll[0]
        self.scroll = scroll[1]
    })
}

fn form_new(string value, bool multiline):form_t {
    return form_t{value: value, multiline: multiline, take: vec<int>.alloc(&ac.heap, 0, 0), replace_text: ''}
}

// Runs a form in a 600 × 400 window.
fn form(ptr<form_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 600.0, 400.0)
}

// Clicks at (x, y) a second after anything before, so that it starts no double click.
fn single_click(ptr<tk.harness_t> h, f32 x, f32 y) {
    h.advance(1.0)
    h.click_at(x, y)
}

fn focus(ptr<tk.harness_t> h, ptr<form_t> app) {
    var rect = app.input
    single_click(h, rect.x + rect.w - 4.0, rect.y + 12.0)
}

fn keys(ptr<tk.harness_t> h, vec<int> list):core.frame_output_t {
    var i = 0
    for i < list.len() {
        h.input().keys.push(list[i])
        i += 1
    }
    return h.frame()
}

fn key1(ptr<tk.harness_t> h, int key):core.frame_output_t {
    h.input().keys.push(key)
    return h.frame()
}

fn shift_keys(ptr<tk.harness_t> h, vec<int> list):core.frame_output_t {
    h.hold_shift(true)
    var out = keys(h, list)
    h.hold_shift(false)
    return out
}

fn list1(int a):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    v.push(a)
    return v
}

fn list2(int a, int b):vec<int> {
    var v = list1(a)
    v.push(b)
    return v
}

fn repeat(int key, int n):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < n {
        v.push(key)
        i += 1
    }
    return v
}

fn repeat_text(string s, int n):string {
    var out = ''
    var i = 0
    for i < n {
        out = tk.cat(out, s)
        i += 1
    }
    return out
}

fn starts_with(string s, string prefix):bool {
    if s.len() < prefix.len() { return false }
    var i = 0
    for i < prefix.len() {
        if s[i] != prefix[i] { return false }
        i += 1
    }
    return true
}

fn ends_with(string s, string suffix):bool {
    if s.len() < suffix.len() { return false }
    var off = s.len() - suffix.len()
    var i = 0
    for i < suffix.len() {
        if s[off + i] != suffix[i] { return false }
        i += 1
    }
    return true
}

// ---- Area: a monospace multiline input that reads its rect, caret and selection every frame ----

type area_t:core.app_t = struct {
    string text
    r.rect_t input
    bool has_selection
    core.text_selection_t selection
}

pub fn area_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var resp = ui.textarea(&self.text).mono().w(core.sizing_fixed(160.0)).multiline(6).autofocus().response()
    self.input = resp.last_rect
    var selection = ui.text_selection(resp)
    self.has_selection = selection[0]
    self.selection = selection[1]
}

fn area(ptr<area_t> app):tk.harness_t {
    var h = tk.harness_new(core.app_runner_app_for(app))
    h.frame()
    return h
}

// Up and Down keep the caret's column across short rows until another move or edit sets it aside.
fn vertical_moves_keep_the_preferred_column() {
    var app = area_t{text: '12345678\nx\n12345678'}
    var h = area(&app)
    tk.check(app.selection.caret == 19, 'preferred column: at the end')
    h.key(core.KEY_UP)
    tk.check(app.selection.caret == 10, 'preferred column: up to the short row')
    h.key(core.KEY_UP)
    tk.check(app.selection.caret == 8, 'preferred column: up keeps the column')
    h.key(core.KEY_DOWN)
    tk.check(app.selection.caret == 10, 'preferred column: down to the short row')
    h.key(core.KEY_DOWN)
    tk.check(app.selection.caret == 19, 'preferred column: down keeps the column')
    // Shift extends the selection through the short row at the remembered column.
    h.key(core.KEY_UP)
    h.hold_shift(true)
    h.key(core.KEY_UP)
    h.hold_shift(false)
    tk.check(app.selection.anchor == 10 && app.selection.caret == 8, 'preferred column: shift extends')
    // A horizontal move sets the column aside, so Up from the short row's end stays there.
    h.key(core.KEY_RIGHT)
    h.key(core.KEY_UP)
    tk.check(app.selection.caret == 1, tk.cat('preferred column: a horizontal move sets it aside, caret ', tk.itoa(app.selection.caret)))

    // An edit sets it aside too: the column is taken again from the caret it leaves.
    var app2 = area_t{text: '12345678\nx\n12345678'}
    var h2 = area(&app2)
    h2.key(core.KEY_UP)
    h2.type_text('y')
    h2.key(core.KEY_UP)
    tk.check(app2.selection.caret == 2, tk.cat('preferred column: an edit sets it aside, caret ', tk.itoa(app2.selection.caret)))

    // So does a pointer press, which places the caret at the start of the first row.
    var app3 = area_t{text: '12345678\n12345678\n12345678'}
    var h3 = area(&app3)
    h3.key(core.KEY_UP)
    var rect = app3.input
    h3.click_at(rect.x + 4.0, rect.y + 12.0)
    h3.key(core.KEY_DOWN)
    tk.check(app3.selection.caret == 9, tk.cat('preferred column: a press sets it aside, caret ', tk.itoa(app3.selection.caret)))
}

// Lines kept from the last frame follow an edit that rewraps the paragraph above.
fn moving_between_lines_follows_edits_that_rewrap() {
    var app = form_new('top\nbottom', true)
    var h = form(&app)
    focus(&h, &app)
    h.type_text(repeat_text(' wrapped', 30))
    keys(&h, repeat(core.KEY_DOWN, 12))
    key1(&h, core.KEY_HOME)
    h.type_text('→')
    tk.check(ends_with(app.value, '\n→bottom'), 'rewrap: down to the last line')
    keys(&h, repeat(core.KEY_UP, 12))
    key1(&h, core.KEY_HOME)
    h.type_text('↑')
    tk.check(starts_with(app.value, '↑top wrapped'), 'rewrap: up to the first line')
}

// Clicks land on the right character beside the icon. The clear button shows only with text,
// empties it, reports a change and keeps focus.
fn inputs_with_an_icon_can_be_cleared() {
    var app = form_new('alpha beta', false)
    var h = form(&app)
    var plain = app.input
    app.search = true
    h.frame()
    h.frame()
    var rect = app.input
    tk.check(rect.x > plain.x + 10.0 && rect.x + rect.w < plain.x + plain.w - 10.0, 'icon input: both sides make room')
    single_click(&h, rect.x + 1.0, rect.y + 12.0)
    h.type_text('>')
    tk.check(app.value == '>alpha beta', tk.cat('icon input: a click beside the icon: ', app.value))
    // Clicking the icon also focuses.
    key1(&h, core.KEY_ESCAPE)
    single_click(&h, plain.x + 12.0, rect.y + 12.0)
    key1(&h, core.KEY_SELECT_ALL)
    h.type_text('abc')
    tk.check(app.value == 'abc', 'icon input: clicking the icon focuses')

    var changes = app.changed
    var clear = h.find(core.ACCESS_ROLE_BUTTON, 'Clear')
    tk.check(clear[0], 'icon input: clear button shown when there is text')
    if clear[0] {
        var at = clear[1].center()
        single_click(&h, at[0], at[1])
    }
    tk.check(app.value == '', 'icon input: cleared')
    tk.check(app.changed == changes + 1, 'icon input: a change is reported')
    tk.check(!h.find(core.ACCESS_ROLE_BUTTON, 'Clear')[0], 'icon input: clear button disappears once empty')
    h.type_text('x')
    tk.check(app.value == 'x', 'icon input: focus stays in the input')
}

// The column of the accent caret along the input's middle line, borders excluded.
fn caret_column(ptr<tk.harness_t> h, ptr<form_t> app):int {
    h.frame()
    var image = h.snapshot()
    var c = tk.theme_light().accent
    var accent = ((((c.r * 255.0) + 0.5) as u32) << 16) | ((((c.g * 255.0) + 0.5) as u32) << 8) | (((c.b * 255.0) + 0.5) as u32)
    var rect = app.input
    var w = image.width as int
    var y = (rect.y + rect.h / 2.0) as int
    var x = (rect.x + 4.0) as int
    var to = (rect.x + rect.w - 4.0) as int
    for x < to {
        if (image.pixels[y * w + x] & (0x00ffffff as u32)) == accent { return x }
        x += 1
    }
    return -1
}

fn preedit_at(ptr<tk.harness_t> h, int start, int end) {
    var input = h.input()
    input.has_preedit_cursor = true
    input.preedit_start = start
    input.preedit_end = end
}

// Without a position, or one off a character boundary, the caret is at the end.
fn the_caret_follows_the_input_method_inside_the_composition() {
    var app = form_new('ab', false)
    var h = form(&app)
    focus(&h, &app)
    key1(&h, core.KEY_END)
    var plain = caret_column(&h, &app)
    h.compose('nihao')
    var end = caret_column(&h, &app)
    tk.check(plain >= 0 && end > plain, 'preedit caret: preedit text sits at the caret, with the caret after it')
    preedit_at(&h, 2, 2)
    var middle = caret_column(&h, &app)
    preedit_at(&h, 0, 0)
    var start = caret_column(&h, &app)
    tk.check(start < middle && middle < end, tk.cat3('preedit caret: ', tk.itoa(start), tk.cat3(' ', tk.itoa(middle), tk.cat(' ', tk.itoa(end)))))
    tk.check(start == plain, 'preedit caret: at the start of the preedit it matches the original caret')
    // A segment being converted: the caret is at its end.
    preedit_at(&h, 0, 2)
    tk.check(caret_column(&h, &app) == middle, 'preedit caret: a converted segment puts it at its end')
    h.compose('你好')
    end = caret_column(&h, &app)
    preedit_at(&h, 1, 1)
    tk.check(caret_column(&h, &app) == end, 'preedit caret: invalid 1,1')
    preedit_at(&h, 0, 4)
    tk.check(caret_column(&h, &app) == end, 'preedit caret: invalid 0,4')
    preedit_at(&h, 9, 9)
    tk.check(caret_column(&h, &app) == end, 'preedit caret: invalid 9,9')
    preedit_at(&h, 3, 0)
    tk.check(caret_column(&h, &app) == end, 'preedit caret: invalid 3,0')
    preedit_at(&h, 3, 3)
    tk.check(caret_column(&h, &app) < end, 'preedit caret: between the characters')
}

// Sets the focused input's value the way assistive technology does.
fn set_by_assistive_technology(ptr<tk.harness_t> h, string text) {
    var inputs = h.all(core.ACCESS_ROLE_TEXT_INPUT)
    if inputs.len() == 0 { inputs = h.all(core.ACCESS_ROLE_MULTILINE_TEXT_INPUT) }
    var target = inputs[inputs.len() - 1].id
    tk.check(h.ctx().accessibility_action(target, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, text, 0.0), 'set value: accepted')
    h.frame()
}

fn a_value_set_by_assistive_technology_obeys_the_input_limits() {
    var app = form_new('', false)
    app.has_max_length = true
    app.max_length = 5
    var h = form(&app)
    h.frame()
    set_by_assistive_technology(&h, 'a\r\nb\ncdefg')
    tk.check(app.value == 'a b c', tk.cat('set value: flattened and cut: ', app.value))
    tk.check(app.changed == 1, 'set value: one change')
    // The same value again is not a change.
    set_by_assistive_technology(&h, 'a b c')
    tk.check(app.changed == 1, 'set value: the same value again is not a change')

    var app2 = form_new('', true)
    var h2 = form(&app2)
    set_by_assistive_technology(&h2, 'a\r\nb')
    tk.check(app2.value == 'a\nb', 'set value: a multiline input keeps one newline')
}

fn ime_x(ptr<tk.harness_t> h):f32 {
    return h.frame().ime_area.x
}

fn compose_case(string value, vec<int> list, string composed, string name) {
    var app = form_new(value, true)
    var h = form(&app)
    focus(&h, &app)
    if list.len() > 0 { keys(&h, list) }
    h.compose('ni')
    h.type_text('你')
    tk.check(app.value == composed, tk.cat3(name, ': ', app.value))
}

fn input_methods_compose_after_trailing_spaces_in_multiline_inputs() {
    // At the end of a paragraph, the caret moves past a typed space.
    var app = form_new('', true)
    var h = form(&app)
    focus(&h, &app)
    h.type_text('hello')
    var before = ime_x(&h)
    h.type_text(' ')
    tk.check(ime_x(&h) > before, 'trailing spaces: the caret passes the space')
    h.compose('ni')
    h.type_text('你')
    tk.check(app.value == 'hello 你', 'trailing spaces: composed after the space')

    // On a line of spaces, before a newline, and among spaces where a line wraps.
    var prefix = repeat_text('a', 28)
    compose_case('   ', vec<int>.alloc(&ac.heap, 0, 0), '   你', 'trailing spaces: a line of spaces')
    compose_case('hello \nworld', list2(core.KEY_UP, core.KEY_END), 'hello 你\nworld', 'trailing spaces: before a newline')
    var inside = list2(core.KEY_UP, core.KEY_HOME)
    var i = 0
    for i < prefix.len() + 1 {
        inside.push(core.KEY_RIGHT)
        i += 1
    }
    compose_case(tk.cat(prefix, '   next'), inside, tk.cat(prefix, ' 你  next'), 'trailing spaces: where a line wraps')
}

// ---- Editor: a key pressed while an input method composes leaves the committed caret ----

type editor_t:core.app_t = struct {
    string text
}

pub fn editor_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.textarea(&self.text).mono().w(core.sizing_fixed(160.0)).multiline(6).autofocus().show()
}

fn an_input_method_composition_keeps_the_committed_caret() {
    var app = editor_t{text: 'abcd'}
    var h = tk.harness_new(core.app_runner_app_for(&app))
    h.frame()
    h.compose('ni')
    h.key(core.KEY_LEFT)
    tk.check(h.input().preedit == 'ni', 'composition caret: the preedit stays')
    h.type_text('你')
    tk.check(app.text == 'abcd你', tk.cat('composition caret: committed at the old caret: ', app.text))
}

type two_inputs_t:core.app_t = struct {
    string first
    string second
    int focus
}

pub fn two_inputs_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.text_input(&self.first).aria_label('First').autofocus().show()
    var second = ui.text_input(&self.second).aria_label('Second').response()
    if self.focus == 2 { ui.focus(second) }
}

// What is composed stays with the input it was begun in: the input method is told when that is left, or the caret put elsewhere.
fn a_composition_does_not_follow_to_another_input() {
    var app = two_inputs_t{first: '', second: ''}
    var h = tk.harness_new(core.app_runner_app_for(&app))
    h.frame()
    var out = h.compose('ce shi')
    tk.check(out.ime && !out.ime_restart, 'left composition: composing goes on')
    out = h.click(core.ACCESS_ROLE_TEXT_INPUT, 'Second')
    tk.check(h.input().preedit == '' && h.output.ime, 'left composition: gone with the click')
    h.compose('a')
    h.hover(core.ACCESS_ROLE_TEXT_INPUT, 'First')
    out = h.press()
    tk.check(out.ime && out.ime_restart && h.input().preedit == '', 'left composition: a click in another input')
    out = h.release()
    tk.check(!out.ime_restart, 'left composition: told once')
    h.compose('b')
    out = h.press()
    tk.check(out.ime_restart && h.input().preedit == '', 'left composition: a click in the same input')
    h.release()
    out = h.compose('c')
    tk.check(!out.ime_restart, 'left composition: a new one')
    // The input method ends it itself.
    out = h.type_text('测')
    tk.check(!out.ime_restart && app.first == '测', tk.cat('left composition: committed: ', app.first))
    h.compose('d')
    app.focus = 2
    out = h.frame()
    tk.check(out.ime_restart && h.input().preedit == '', 'left composition: the focus moved by the program')
    app.focus = 0
    out = h.frame()
    tk.check(out.ime && !out.ime_restart, 'left composition: nothing composed')
    tk.check(app.second == '', 'left composition: nothing typed')
}

// End and Home stay on the visual row of a soft wrap, and Up and Down follow the rows.
fn end_and_home_stay_on_the_wrapped_row() {
    var app = area_t{text: repeat_text('0123456789', 5)}
    var h = area(&app)
    var i = 0
    for i < 3 {
        h.key(core.KEY_UP)
        i += 1
    }
    h.key(core.KEY_HOME)
    var start = app.selection
    tk.check(start.caret == 0, 'wrapped row: home at the start')
    h.key(core.KEY_END)
    var end = app.selection
    h.key(core.KEY_HOME)
    var home = app.selection
    tk.check(end.caret > 0 && end.caret < app.text.len(), 'wrapped row: end stays on the row')
    tk.check(end.caret_rect.y == start.caret_rect.y && home.caret == 0 && home.caret_rect.y == start.caret_rect.y, 'wrapped row: home and end on the same row')
    h.key(core.KEY_DOWN)
    tk.check(app.selection.caret_rect.y > start.caret_rect.y, 'wrapped row: down to the next row')
}

fn the_caret_reaches_past_trailing_spaces_in_multiline_inputs() {
    var app = form_new('hello ', true)
    var h = form(&app)
    focus(&h, &app)
    keys(&h, list2(core.KEY_HOME, core.KEY_END))
    h.type_text('world')
    tk.check(app.value == 'hello world', 'past spaces: end reaches past the space')

    var app2 = form_new('hello ', true)
    var h2 = form(&app2)
    var rect = app2.input
    single_click(&h2, rect.x + rect.w - 6.0, rect.y + 12.0)
    h2.type_text('world')
    tk.check(app2.value == 'hello world', 'past spaces: a click reaches past the space')

    // Spaces hanging past the edge where the line wraps keep the caret inside.
    var app3 = form_new(tk.cat(repeat_text('a', 28), repeat_text(' ', 30)), true)
    var h3 = form(&app3)
    focus(&h3, &app3)
    key1(&h3, core.KEY_END)
    var caret = h3.frame().ime_area
    tk.check(caret.x + caret.w <= app3.input.x + app3.input.w, 'past spaces: the caret stays inside')
}

fn a_key_taken_before_the_input_does_not_reach_it() {
    var app = form_new('', true)
    var h = form(&app)
    focus(&h, &app)
    app.take.push(core.KEY_ENTER)
    key1(&h, core.KEY_ENTER)
    tk.check(app.value == '', 'taken key: does not reach the input')
    app.take = vec<int>.alloc(&ac.heap, 0, 0)
    key1(&h, core.KEY_ENTER)
    tk.check(app.value == '\n', 'taken key: reaches it once no longer taken')
}

fn a_multiline_input_scrolls_by_wheel_and_back_to_the_caret_when_it_moves() {
    var lines = ''
    var n = 1
    for n <= 20 {
        if n > 1 { lines = tk.cat(lines, '\n') }
        lines = tk.cat3(lines, 'Line ', tk.itoa(n))
        n += 1
    }
    var app = form_new(lines, true)
    var h = form(&app)
    tk.check(app.has_scroll && app.scroll.offset == 0.0 && app.scroll.max_offset() > 100.0, 'wheel: at the top, with room to scroll')
    // The wheel scrolls the text, not the caret.
    var input = app.input
    h.scroll_at(input.x + 20.0, input.y + 20.0, 0.0, 40.0)
    h.frame()
    tk.check(app.scroll.offset == 40.0, tk.cat('wheel: scrolled 40, got ', tk.itoa(app.scroll.offset as int)))
    tk.check(app.selection.caret == lines.len(), 'wheel: the caret stays')
    // Moving the caret brings it into view: to the first line, then the last.
    var k = 0
    for k < 2 {
        var at = 0
        if k == 1 { at = lines.len() }
        app.has_select = true
        app.select_start = at
        app.select_end = at
        h.frame()
        h.frame()
        tk.check((app.scroll.offset > 0.0) == (k == 1), tk.cat('wheel: the caret is brought into view, case ', tk.itoa(k)))
        var caret = app.selection.caret_rect
        tk.check(caret.y >= input.y && caret.y + caret.h <= input.y + input.h, tk.cat('wheel: the caret shows, case ', tk.itoa(k)))
        k += 1
    }
    // A wheel does not move the text of a single line sideways.
    var app2 = form_new(repeat_text('A long line ', 10), false)
    var h2 = form(&app2)
    var input2 = app2.input
    h2.scroll_at(input2.x + 20.0, input2.y + 10.0, 0.0, 40.0)
    tk.check(app2.scroll.offset == 0.0, 'wheel: a single line does not move')
}

// ---- Found: highlights ----

type found_t:core.app_t = struct {
    string value
    bool password
}

pub fn found_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var input = ui.text_input(&self.value).w(core.sizing_fixed(300.0))
    if self.password { input = input.password() }
    // match_indices("tent").
    var i = 0
    var n = self.value.len()
    for i + 4 <= n {
        if self.value[i] == 116 && self.value[i + 1] == 101 && self.value[i + 2] == 110 && self.value[i + 3] == 116 {
            input = input.highlight(i, i + 4, r.color_hex(0x00ff00))
            i += 4
        } else {
            i += 1
        }
    }
    input.show()
}

// Runs of columns with the highlight in them.
fn green_runs(ptr<tk.harness_t> h):int {
    h.frame()
    var image = h.snapshot()
    var w = image.width as int
    var hh = image.height as int
    var runs = 0
    var before = false
    var x = 0
    for x < w {
        var green = false
        var y = 0
        for y < hh {
            if (image.pixels[y * w + x] & (0xffffff as u32)) == (0x00ff00 as u32) {
                green = true
                break
            }
            y += 1
        }
        if green && !before { runs += 1 }
        before = green
        x += 1
    }
    return runs
}

fn highlights_paint_behind_their_bytes_but_not_behind_a_passwords_dots() {
    var app = found_t{value: 'tent and tent'}
    var h = tk.sized(core.app_runner_app_for(&app), 320.0, 60.0)
    tk.check(green_runs(&h) == 2, 'highlights: one behind each match')
    app.password = true
    tk.check(green_runs(&h) == 0, 'highlights: none behind a password')
}

// ---- Message: grows to three rows near the bottom of a page ----

type message_t:core.app_t = struct {
    string text
    f32 scrolled
}

pub fn message_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().h_px(250.0).children(fn(ptr<core.ui_core_t> ui) {
        })
        var area = ui.textarea(&self.text).multiline(1).max_rows(3).aria_label('信息').response()
        self.scrolled = ui.scroll_offset(area.id)
    })
}

fn message_bounds(ptr<tk.harness_t> h):r.rect_t {
    return h.get(core.ACCESS_ROLE_MULTILINE_TEXT_INPUT, '信息').rect()
}

fn a_multiline_input_grows_with_its_text_up_to_its_limit() {
    var app = message_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var one = message_bounds(&h).h
    h.key(core.KEY_TAB)
    h.key(core.KEY_ENTER)
    var row = message_bounds(&h).h - one
    h.key(core.KEY_ENTER)
    h.frame()
    tk.check(message_bounds(&h).h - one == 2.0 * row && app.scrolled == 0.0, 'grows: all shows')
    h.key(core.KEY_ENTER)
    h.frame()
    tk.check(message_bounds(&h).h - one == 2.0 * row, 'grows: no taller than three')
    tk.check(app.scrolled > 0.0, 'grows: scrolls inside')
    var b = message_bounds(&h)
    tk.check(b.y + b.h <= 300.0, 'grows: the page follows the caret as the box grows')
    app.text = ''
    h.frame()
    tk.check(message_bounds(&h).h == one, 'grows: back to one row')
    // A composition grows it too, and the page follows that as well.
    h.compose(repeat_text('zhongwen shurufa ', 8))
    h.frame()
    b = message_bounds(&h)
    tk.check(b.h > one && b.y + b.h <= 300.0, 'grows: a composition grows it')
}

// ---- Notepad ----

type notepad_t:core.app_t = struct {
    string text
    bool has_metrics
    core.scroll_metrics_t metrics
}

pub fn notepad_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Header').show()
        var area = ui.textarea(&self.text).h_fill().max_rows(200).aria_label('正文').response()
        var m = ui.scroll_metrics(area.id)
        self.has_metrics = m[0]
        self.metrics = m[1]
        ui.text('Status').show()
    })
}

fn a_multiline_input_takes_the_remaining_height() {
    var app = notepad_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var empty = h.get(core.ACCESS_ROLE_MULTILINE_TEXT_INPUT, '正文').rect()
    var labels = h.all(core.ACCESS_ROLE_LABEL)
    var status = labels[labels.len() - 1].rect()
    tk.check(status.y + status.h == 300.0, 'remaining height: the status line is at the bottom of the window')
    // Long text scrolls inside it and does not push the status line out.
    app.text = repeat_text('line\n', 100)
    h.frame()
    h.scroll_at(empty.x + 20.0, empty.y + 20.0, 0.0, 40.0)
    h.frame()
    var now = h.get(core.ACCESS_ROLE_MULTILINE_TEXT_INPUT, '正文').rect()
    tk.check(now.y + now.h == empty.y + empty.h, 'remaining height: the area keeps its size')
    tk.check(app.has_metrics && app.metrics.offset == 40.0, 'remaining height: scrolled inside')
    // A press in the space below shorter text puts the caret at its end.
    app.text = 'one\ntwo'
    h.frame()
    h.click_at(empty.x + empty.w - 40.0, empty.y + empty.h - 10.0)
    h.type_text('!')
    tk.check(app.text == 'one\ntwo!', tk.cat('remaining height: a press below the text: ', app.text))
}

// ---- Source: code whose lines are not wrapped ----

type source_t:core.app_t = struct {
    string code
    bool has_across
    core.scroll_metrics_t across
    f32 down
    int caret
    int selected
}

pub fn source_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var area = ui.textarea(&self.code).mono().no_wrap().w(core.sizing_fixed(200.0)).response()
    var across = ui.scroll_metrics_x(area.id)
    self.has_across = across[0]
    self.across = across[1]
    self.down = ui.scroll_offset(area.id)
    var selection = ui.text_selection(area)
    if selection[0] {
        self.caret = selection[1].caret
        var range = selection[1].range()
        self.selected = range[1] - range[0]
    } else {
        self.caret = 0
        self.selected = 0
    }
}

fn unwrapped_lines_scroll_across_with_the_caret() {
    var app = source_t{code: 'x\nlet total = first + second + third + fourth;'}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    // Tab leaves the caret at the end, selecting nothing, and brings it into view.
    h.key(core.KEY_TAB)
    h.frame()
    tk.check(app.selected == 0, 'across: tab selects nothing')
    tk.check(app.has_across && app.across.offset > 0.0, 'across: scrolled across')
    // A short line above shows from its start, not from where the caret is on it.
    h.key(core.KEY_UP)
    h.frame()
    tk.check(app.across.offset == 0.0, 'across: a short line shows from its start')
}

// ---- Narrow: a line too long for its input, above notes that wrap ----

type narrow_t:core.app_t = struct {
    string line
    string notes
    bool has_jump
    f32 jump
    bool has_line_metrics
    core.scroll_metrics_t line_metrics
    bool has_notes_metrics
    core.scroll_metrics_t notes_metrics
}

pub fn narrow_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var line = ui.text_input(&self.line).autofocus().w(core.sizing_fixed(200.0)).response()
    if self.has_jump {
        self.has_jump = false
        ui.set_scroll_offset(line.id, self.jump)
    }
    var notes = ui.textarea(&self.notes).w(core.sizing_fixed(200.0)).response()
    var a = ui.scroll_metrics(line.id)
    var b = ui.scroll_metrics(notes.id)
    self.has_line_metrics = a[0]
    self.line_metrics = a[1]
    self.has_notes_metrics = b[0]
    self.notes_metrics = b[1]
}

fn narrow(ptr<narrow_t> app):tk.harness_t {
    app.line = 'a line of text that is longer than its input'
    app.notes = ''
    var h = tk.window(core.app_runner_app_for(app))
    h.frame()
    return h
}

fn autofocus_and_caret_keys_show_the_caret() {
    var app = narrow_t{}
    var h = narrow(&app)
    var end = app.line_metrics.offset
    tk.check(app.has_line_metrics && end > 0.0, 'caret keys: autofocus shows the end, where the caret is')
    app.has_jump = true
    app.jump = 0.0
    h.frame()
    tk.check(app.line_metrics.offset == 0.0, 'caret keys: the app scrolls it back')
    // The caret is already at the end: the key still shows it.
    h.key(core.KEY_END)
    h.frame()
    tk.check(app.line_metrics.offset == end, 'caret keys: End shows the caret again')
}

fn drawn_at(ptr<tk.harness_t> h, ptr<narrow_t> app, f32 offset):vec<u32> {
    app.has_jump = true
    app.jump = offset
    h.frame()
    h.frame()
    return h.snapshot().pixels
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

fn a_scrolled_line_is_drawn_by_whole_pixels() {
    var app = narrow_t{}
    var h = narrow(&app)
    // Less than half a pixel apart: drawn by fractions, the characters would move unevenly.
    var a = drawn_at(&h, &app, 20.0)
    var b = drawn_at(&h, &app, 20.3)
    tk.check(same_pixels(a, b), 'whole pixels: 20 and 20.3 draw alike')
}

fn a_composition_scrolls_and_wraps_with_the_text() {
    var app = narrow_t{}
    var h = narrow(&app)
    var before = app.line_metrics.extent
    h.compose('zhongwenshurufa')
    h.frame()
    var line = app.line_metrics
    tk.check(line.extent > before, 'composition scroll: the line grows')
    tk.check(line.offset == line.extent - line.viewport, 'composition scroll: its end shows')
    h.compose('')
    h.key(core.KEY_TAB)
    var notes_before = app.notes_metrics.extent
    h.compose('zhongwen shurufa zhongwen shurufa')
    h.frame()
    tk.check(app.notes_metrics.extent > notes_before, 'composition scroll: onto a second line')
    tk.check(app.notes == '', 'composition scroll: nothing is committed yet')
}

fn a_text_inputs_scrollbar_drags_and_leaves_the_focus() {
    var code = 'line'
    var i = 1
    for i < 30 {
        code = tk.cat(code, '\nline')
        i += 1
    }
    var end = code.len()
    var app = source_t{code: code}
    var h = tk.window(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    h.frame()
    var at_end = app.down
    var bounds = h.only(core.ACCESS_ROLE_MULTILINE_TEXT_INPUT).rect()
    // The thumb, at the bottom of the bar along the right.
    var x = bounds.x + bounds.w - 5.0
    var y = bounds.y + bounds.h - 6.0
    h.move_to(x, y)
    h.frame()
    h.press()
    h.move_to(x, y - 30.0)
    h.release()
    tk.check(app.down < at_end, 'input scrollbar: dragged up')
    tk.check(app.caret == end, 'input scrollbar: the press is the bar\'s, not the text\'s')
    tk.check(h.frame().ime, 'input scrollbar: still focused')
}

fn text_dropped_from_another_program_goes_in_where_it_is_dropped_as_one_undo_step() {
    var app = form_new('ab', false)
    var h = form(&app)
    // Over the input, which takes the text and the focus.
    var rect = app.input
    h.move_to(rect.x + 1.0, rect.y + 12.0)
    h.input().has_dropped_text = true
    h.input().dropped_text = 'x\ny'
    h.frame()
    tk.check(app.value == 'x yab', tk.cat('dropped text: put at the pointer, on one line: ', app.value))
    tk.check(app.changed > 0, 'dropped text: a change')
    tk.check(h.focused()[0], 'dropped text: the input is focused')
    key1(&h, core.KEY_UNDO)
    tk.check(app.value == 'ab', 'dropped text: one undo step')
    // Away from it, nothing is taken.
    h.move_to(rect.x + 1.0, rect.y + rect.h + 40.0)
    h.input().has_dropped_text = true
    h.input().dropped_text = 'z'
    h.frame()
    tk.check(app.value == 'ab', 'dropped text: nothing taken away from it')
}

// ---- Rtl ----

type rtl_t:core.app_t = struct {
    string text
}

pub fn rtl_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.text_input(&self.text).w_fill().show()
}

fn a_right_to_left_line_sits_at_the_right_of_its_input() {
    var app = rtl_t{text: 'مرحبا'}
    var h = tk.sized(core.app_runner_app_for(&app), 200.0, 40.0)
    var image = h.snapshot()
    var w = image.width as int
    var hh = image.height as int
    var bg = image.pixels[0]
    var left = -1
    var y = hh / 3
    for y < 2 * hh / 3 {
        var x = 4
        for x < w - 4 {
            if image.pixels[y * w + x] != bg {
                if left < 0 || x < left { left = x }
                break
            }
            x += 1
        }
        y += 1
    }
    tk.check(left > w / 2, tk.cat('rtl input: sits at the right, leftmost ink at ', tk.itoa(left)))
}

fn main() {
    vertical_moves_keep_the_preferred_column()
    moving_between_lines_follows_edits_that_rewrap()
    inputs_with_an_icon_can_be_cleared()
    the_caret_follows_the_input_method_inside_the_composition()
    a_value_set_by_assistive_technology_obeys_the_input_limits()
    input_methods_compose_after_trailing_spaces_in_multiline_inputs()
    an_input_method_composition_keeps_the_committed_caret()
    a_composition_does_not_follow_to_another_input()
    end_and_home_stay_on_the_wrapped_row()
    the_caret_reaches_past_trailing_spaces_in_multiline_inputs()
    a_key_taken_before_the_input_does_not_reach_it()
    a_multiline_input_scrolls_by_wheel_and_back_to_the_caret_when_it_moves()
    highlights_paint_behind_their_bytes_but_not_behind_a_passwords_dots()
    a_multiline_input_grows_with_its_text_up_to_its_limit()
    a_multiline_input_takes_the_remaining_height()
    unwrapped_lines_scroll_across_with_the_caret()
    autofocus_and_caret_keys_show_the_caret()
    a_scrolled_line_is_drawn_by_whole_pixels()
    a_composition_scrolls_and_wraps_with_the_text()
    a_text_inputs_scrollbar_drags_and_leaves_the_focus()
    text_dropped_from_another_program_goes_in_where_it_is_dropped_as_one_undo_step()
    a_right_to_left_line_sits_at_the_right_of_its_input()
    tk.report('editing')
}
