import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of cpui's crates/cpui/src/context/touch/tests.rs: a long press, the handles and the edit
// menu of touch text selection, on selectable text and in a text input. Frames draw offscreen
// through the platform's fonts, so that text is measured and presses land on characters.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0

fn text():string { return 'hello brave new world' }

pub type page_t:core.app_t = struct {
    string value
    render.rect_t label
    render.rect_t input
    bool menu_opened
    // Builds the text under this theme.
    bool has_theme
    core.theme_t theme
    core.ui_core_response_t row
}

fn page_t.texts(*self, ptr<core.ui_core_t> ui):void {
    self.row = ui.column().p(40.0).gap(40.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        self.label = ui.text(text()).selectable().response().rect()
        self.input = ui.text_input(&self.value).w(core.sizing_fixed(300.0)).response().rect()
    })
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has_theme {
        ui.with_theme(self.theme, fn(ptr<core.ui_core_t> ui) {
            self.texts(ui)
        })
    } else {
        self.texts(ui)
    }
    var row = self.row
    var scope = ui.context_menu(row).begin()
    if scope.shown {
        self.menu_opened = true
        ui.menu_item('Menu').show()
    }
    ui.context_menu_end(&scope)
}

type driver_t = struct {
    core.offscreen_t target
    core.app_runner_t runner
    bool has_clipboard
    string clipboard
}

fn driver(ptr<page_t> app):driver_t {
    var runner = core.app_runner_new(core.app_runner_app_for(app), 500.0, 300.0)
    var d = driver_t{target: core.offscreen_new(500.0, 300.0, 1.0), runner: runner, clipboard: ''}
    d.runner.start()
    frames(&d)
    return d
}

fn frames(ptr<driver_t> d) {
    var i = 0
    for i < 2 {
        g_now += 0.016
        var out = d.target.frame(&d.runner, g_now)
        if out.has_clipboard {
            d.has_clipboard = true
            d.clipboard = out.clipboard
        }
        i += 1
    }
}

fn ctx(ptr<driver_t> d):ptr<core.context_core_t> {
    return &d.runner.ui.ctx
}

fn put_pointer(ptr<driver_t> d, f32 x, f32 y) {
    var input = &d.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

fn long_press(ptr<driver_t> d, f32 x, f32 y) {
    var input = &d.runner.ui.ctx.input
    input.touch = true
    put_pointer(d, x, y)
    input.pressed = true
    input.down = true
    frames(d)
    input.secondary = true
    input.cancel = true
    frames(d)
}

// A lift after a long press or drag is not a click.
fn lift(ptr<driver_t> d, bool cancel) {
    var input = &d.runner.ui.ctx.input
    input.released = true
    input.down = false
    input.cancel = cancel
    frames(d)
}

fn tap(ptr<driver_t> d, (f32, f32) at) {
    var input = &d.runner.ui.ctx.input
    input.touch = true
    put_pointer(d, at[0], at[1])
    input.pressed = true
    input.down = true
    frames(d)
    lift(d, false)
}

// The middle of the edit menu's button `label`; (-1, -1) if there is none.
fn menu_button(ptr<driver_t> d, string label):(f32, f32) {
    var tree = d.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = &tree.nodes[i]
        if n.role == core.ACCESS_ROLE_BUTTON && n.has_label && n.label == label {
            return (n.bounds.x + n.bounds.w / 2.0, n.bounds.y + n.bounds.h / 2.0)
        }
        i += 1
    }
    println('no', label, 'in the edit menu')
    return (-1.0 as f32, -1.0 as f32)
}

fn has_menu_button(ptr<driver_t> d, string label):bool {
    var at = menu_button(d, label)
    return at[0] >= 0.0
}

fn selected(ptr<driver_t> d):(int, int) {
    var s = d.runner.ui.ctx.text_selection
    if !s.some { return (0, 0) }
    return s.cursor.selection()
}

fn center(render.rect_t r):(f32, f32) {
    return (r.x + r.w / 2.0, r.y + r.h / 2.0)
}

fn both_handles(ptr<driver_t> d):bool {
    var t = &d.runner.ui.ctx.touch
    return t.has_handle[0] && t.has_handle[1]
}

fn no_handles(ptr<driver_t> d):bool {
    var t = &d.runner.ui.ctx.touch
    return !t.has_handle[0] && !t.has_handle[1]
}

fn a_long_press_on_text_selects_the_word_without_the_context_menu() {
    var app = page_t{value: text()}
    var d = driver(&app)
    var label = app.label
    long_press(&d, label.x + 4.0, label.y + label.h / 2.0)
    var sel = selected(&d)
    check(sel[0] == 0 && sel[1] == 5, 'long press selects the word')
    check(!app.menu_opened, 'a long press on text selects a word, not the context menu')
    var touch = &d.runner.ui.ctx.touch
    check(touch.has_owner && both_handles(&d), 'long press: owner and both handles')
    check(touch.menu.len() == 0, 'no edit menu while the finger is down')

    lift(&d, true)
    check(d.runner.ui.ctx.touch.menu.len() > 0, 'the edit menu shows once lifted')
    tap(&d, menu_button(&d, 'Copy'))
    check(d.has_clipboard && d.clipboard == 'hello', 'copy puts the word on the clipboard')
    check(!d.runner.ui.ctx.touch.has_owner, 'copy hides the handles and the menu')
    sel = selected(&d)
    check(sel[0] == 0 && sel[1] == 5, 'the selection is kept')
}

fn dragging_the_end_handle_extends_the_selection() {
    var app = page_t{value: text()}
    var d = driver(&app)
    var label = app.label
    long_press(&d, label.x + 4.0, label.y + label.h / 2.0)
    lift(&d, true)
    check(d.runner.ui.ctx.touch.has_handle[1], 'drag: an end handle')
    var handle = d.runner.ui.ctx.touch.handles[1]
    var full = d.runner.ui.ctx.full_rect_of(handle)
    check(full[0], 'drag: the handle has a rect')
    var at = center(full[1])
    var input = &d.runner.ui.ctx.input
    put_pointer(&d, at[0], at[1])
    input.pressed = true
    input.down = true
    frames(&d)
    put_pointer(&d, label.x + label.w - 1.0, at[1])
    frames(&d)
    var sel = selected(&d)
    check(sel[0] == 0 && sel[1] == text().len(), 'dragging the end handle selects to the end')
    lift(&d, true)
    sel = selected(&d)
    check(sel[0] == 0 && sel[1] == text().len(), 'the selection stays after the lift')
    check(d.runner.ui.ctx.touch.has_owner, 'still in touch selection after dragging a handle')
}

fn the_text_input_menu_selects_all_and_cuts() {
    var app = page_t{value: text()}
    var d = driver(&app)
    var input = app.input
    long_press(&d, input.x + 14.0, input.y + input.h / 2.0)
    lift(&d, true)
    var touch = &d.runner.ui.ctx.touch
    check(touch.editable && touch.has_owner, 'an input owns an editable touch selection')
    tap(&d, menu_button(&d, 'Select All'))
    check(d.runner.ui.ctx.touch.has_owner, 'the menu stays after select all')
    tap(&d, menu_button(&d, 'Cut'))
    check(app.value == '', 'cut empties the input')
    check(d.has_clipboard && d.clipboard == text(), 'cut copies the text')
}

fn a_mouse_press_leaves_touch_selection() {
    var app = page_t{value: text()}
    var d = driver(&app)
    var label = app.label
    long_press(&d, label.x + 4.0, label.y + label.h / 2.0)
    lift(&d, true)
    var input = &d.runner.ui.ctx.input
    input.touch = false
    put_pointer(&d, 5.0, 5.0)
    input.pressed = true
    input.down = true
    frames(&d)
    check(!d.runner.ui.ctx.touch.has_owner, 'a mouse press leaves touch selection')
    check(no_handles(&d), 'and its handles')
}

fn a_long_press_in_an_empty_input_offers_paste_at_the_caret() {
    var app = page_t{value: text()}
    var d = driver(&app)
    app.value = ''
    frames(&d)
    var input = app.input
    long_press(&d, input.x + 14.0, input.y + input.h / 2.0)
    lift(&d, true)
    var touch = &d.runner.ui.ctx.touch
    check(touch.collapsed && touch.has_owner, 'an empty input leaves a caret')
    check(no_handles(&d), 'no handles with only a caret')
    check(has_menu_button(&d, 'Select All'), 'the caret menu has select all')
    tap(&d, menu_button(&d, 'Paste'))
    check(!d.runner.ui.ctx.touch.has_owner, 'paste hides the menu')
    app.value = ''
    long_press(&d, input.x + 14.0, input.y + input.h / 2.0)
    lift(&d, true)
    // Typing dismisses the menu.
    d.runner.ui.ctx.input.push_text('x')
    frames(&d)
    check(!d.runner.ui.ctx.touch.has_owner, 'typing dismisses the menu')
    check(app.value == 'x', 'the text is typed')
}

fn the_caret_handle_stays_with_the_caret_where_directions_meet() {
    // In a right-to-left paragraph ending in Latin, the left of `a` is drawn against `a`, not
    // where the same index would be drawn against the space before it.
    var app = page_t{value: text()}
    var d = driver(&app)
    app.value = 'אבגד abc'
    frames(&d)
    var input = app.input
    long_press(&d, input.x + 14.0, input.y + input.h / 2.0)
    lift(&d, true)
    d.runner.ui.ctx.input.push_key(core.KEY_SELECT_ALL)
    frames(&d)
    // From the end, after `c`, across `c`, `b` and `a`.
    d.runner.ui.ctx.input.shift = true
    var i = 0
    for i < 3 {
        d.runner.ui.ctx.input.push_key(core.KEY_LEFT)
        frames(&d)
        i += 1
    }
    g_now += 0.016
    var out = d.target.frame(&d.runner, g_now)
    var ends = d.runner.ui.ctx.touch.ends
    check(out.has_ime_area && ends[0].some && ends[1].some, 'both handles of a selection')
    var dx = ends[1].x - out.ime_area.x
    if dx < 0.0 { dx = -dx }
    check(dx < 0.5, 'the handle is at the caret')
}

fn touch_handles_take_the_theme_of_the_selected_text() {
    var input = 0
    for input < 2 {
        var app = page_t{value: text()}
        var d = driver(&app)
        app.has_theme = true
        app.theme = core.theme_light(true).with_accent(render.color_hex(0x16a34a))
        frames(&d)
        var r = app.label
        if input == 1 { r = app.input }
        long_press(&d, r.x + 14.0, r.y + r.h / 2.0)
        check(d.runner.ui.ctx.touch.has_handle[0], 'theme: a front handle')
        var full = d.runner.ui.ctx.full_rect_of(d.runner.ui.ctx.touch.handles[0])
        var handle = full[1]
        // The middle of the knob, above the stem.
        var x = (handle.x + handle.w / 2.0) as int
        var y = (handle.y + 6.0) as int
        var w = d.target.snapshot_width() as int
        var px = d.target.target.pixels[y * w + x] & 0x00ffffff
        if input == 1 {
            check(px == 0x16a34a, 'in the input: the knob takes its accent')
        } else {
            check(px == 0x16a34a, 'in the label: the knob takes its accent')
        }
        input += 1
    }
}

fn a_combobox_opened_by_text_after_a_long_press_filters_the_first_pass() {
    var app = combo_t{options: vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)}
    app.options.push(core.select_option(1, 'Apple'))
    app.options.push(core.select_option(2, 'Cherry'))
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    runner.start()
    g_now += 0.016
    target.frame(&runner, g_now)
    g_now += 0.016
    target.frame(&runner, g_now)
    var tree = runner.ui.accessibility()
    var field = render.rect_t{}
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == core.ACCESS_ROLE_COMBO_BOX { field = tree.nodes[i].bounds }
        i += 1
    }
    var input = &runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = field.x + field.w / 2.0
    input.pointer_y = field.y + field.h / 2.0
    input.touch = true
    input.secondary = true
    input.push_text('ch')
    // Context::begin and one Context::pass: the first pass already filters.
    g_now += 0.016
    runner.begin_frame(g_now)
    runner.run_pass()
    tree = runner.ui.accessibility()
    var n = 0
    var cherry = false
    i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == core.ACCESS_ROLE_LIST_BOX_OPTION {
            n += 1
            cherry = tree.nodes[i].has_label && tree.nodes[i].label == 'Cherry'
        }
        i += 1
    }
    check(n == 1 && cherry, 'the long-pressed combobox filters by what is typed')
}

pub type combo_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
}

pub fn combo_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.combobox(&self.value, self.options).w(core.sizing_fixed(240.0)).show()
}

fn main() {
    a_combobox_opened_by_text_after_a_long_press_filters_the_first_pass()
    a_long_press_on_text_selects_the_word_without_the_context_menu()
    dragging_the_end_handle_extends_the_selection()
    the_text_input_menu_selects_all_and_cuts()
    a_mouse_press_leaves_touch_selection()
    a_long_press_in_an_empty_input_offers_paste_at_the_caret()
    the_caret_handle_stays_with_the_caret_where_directions_meet()
    touch_handles_take_the_theme_of_the_selected_text()
    println('u_context_touch tests:', g_pass, 'passed,', g_fail, 'failed')
}
