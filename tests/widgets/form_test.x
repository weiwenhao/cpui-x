// Ui::field and Ui::form (cpui ui/form.rs): tests/integration/form.rs and the field part of
// radio_group.rs.
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 1.0
core.frame_output_t g_out = core.frame_output_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    g_out = runner.run_frame(g_now)
}

fn sized(anyptr state, core.app_runner_ui_fn_t ui, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    frame(&runner)
    frame(&runner)
    return runner
}

fn find(ptr<core.app_runner_t> runner, int role, string label):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && (label.len() == 0 || (tree.nodes[i].has_label && tree.nodes[i].label == label)) {
            return tree.nodes[i]
        }
        i += 1
    }
    return core.access_tree_node_t{}
}

// The `n`th node of `role`.
fn nth(ptr<core.app_runner_t> runner, int role, int n):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var seen = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role {
            if seen == n { return tree.nodes[i] }
            seen += 1
        }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn focus_is(ptr<core.app_runner_t> runner, u64 id):bool {
    return runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == id
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

// ---------------------------------------------------------------------------
// tests/integration/form.rs
// ---------------------------------------------------------------------------

type signup_t = struct {
    string name
    string note
}

fn signup_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<signup_t>
    var form = ui.form()
    var scope = form.begin()
    var name = ui.field('名字').required()
    var f1 = name.begin()
    ui.text_input(&s.name).w_fill().show()
    name.end(&f1)
    var note = ui.field('备注')
    var f2 = note.begin()
    ui.text_input(&s.note).w_fill().show()
    note.end(&f2)
    form.end(&scope)
}

fn required_fields_mark_their_control() {
    var s = signup_t{name: '', note: ''}
    var h = sized(&s as anyptr, signup_ui as core.app_runner_ui_fn_t, 400.0 as f32, 200.0 as f32)
    frame(&h)
    var first = nth(&h, core.ACCESS_ROLE_TEXT_INPUT, 0)
    var second = nth(&h, core.ACCESS_ROLE_TEXT_INPUT, 1)
    check(first.has_label && first.label == '名字' && first.required, 'the required field names and marks its control')
    check(second.has_label && second.label == '备注' && !second.required, 'the other is not required')
    check(find(&h, core.ACCESS_ROLE_LABEL, '*').id == 0, 'the asterisk is not read out on its own')
    // In a form the labels share one column: both controls start at the same x.
    check(first.bounds.x == second.bounds.x && first.bounds.x > 0.0, 'the controls line up beside the labels')
}

type checked_t = struct {
    string email
    string name
    string code
}

fn checked_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var c = state as ptr<checked_t>
    ui.field('Email').error('Enter an email address.').children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&c.email).w_fill().show()
    })
    ui.field('Name').children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&c.name).w_fill().show()
    })
    ui.field('Code').error('Enter six digits.').error_frame(false).children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&c.code).w_fill().show()
    })
}

// The color at the left edge of `input`, half way down: its border (harness.snapshot()).
fn border_at(ptr<core.offscreen_t> screen, core.access_tree_node_t input):r.color_t {
    var x = (input.bounds.x + 0.5) as int
    var y = (input.bounds.y + input.bounds.h / 2.0) as int
    return r.color_hex(screen.target.pixel_at(x, y) & (0x00ffffff as u32))
}

fn same_color(r.color_t a, r.color_t b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b
}

fn an_error_shows_on_its_control_only() {
    var c = checked_t{email: '', name: '', code: ''}
    var h = sized(&c as anyptr, checked_ui as core.app_runner_ui_fn_t, 400.0 as f32, 300.0 as f32)
    var screen = core.offscreen_new(400.0 as f32, 300.0 as f32, 1.0 as f32)
    g_now += 0.016
    screen.frame(&h, g_now)
    var email = nth(&h, core.ACCESS_ROLE_TEXT_INPUT, 0)
    var name = nth(&h, core.ACCESS_ROLE_TEXT_INPUT, 1)
    var code = nth(&h, core.ACCESS_ROLE_TEXT_INPUT, 2)
    var danger = h.ui.theme.danger
    check(same_color(border_at(&screen, email), danger), 'the field with an error frames its control in red')
    check(!same_color(border_at(&screen, name), danger), 'the next field is not affected')
    check(!same_color(border_at(&screen, code), danger), 'the frame can be turned off')
    check(email.invalid && email.has_description && email.description == 'Enter an email address.', 'the error describes the control, heard first')
    check(!name.invalid && !name.has_description, 'the next field is not affected (access)')
    check(code.invalid, 'without the frame it is still invalid')
    screen.target.pixels.deinit()
}

type locked_t = struct {
    string name
    int zoom
}

fn locked_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var l = state as ptr<locked_t>
    var name = ui.field('Name')
    var f1 = name.begin()
    var outer = ui.disabled
    ui.disabled = true
    ui.text_input(&l.name).w_fill().show()
    ui.disabled = outer
    ui.button('Browse').show()
    name.end(&f1)
    var speech = ui.field('Speech playback')
    var f2 = speech.begin()
    ui.button('Stop').disabled(true).focusable_when_disabled(true).show()
    speech.end(&f2)
    var zoom = ui.field('Zoom')
    var f3 = zoom.begin()
    var control = ui.segmented(&l.zoom)
    var g = control.begin()
    g.item(100, '100%').show()
    control.end(&g)
    zoom.end(&f3)
}

fn a_field_names_a_disabled_control_and_a_group_as_a_whole() {
    var l = locked_t{name: '', zoom: 100}
    var h = sized(&l as anyptr, locked_ui as core.app_runner_ui_fn_t, 400.0 as f32, 300.0 as f32)
    check(find(&h, core.ACCESS_ROLE_TEXT_INPUT, 'Name').id != 0, 'a disabled control takes the label')
    check(find(&h, core.ACCESS_ROLE_RADIO_GROUP, 'Zoom').id != 0, 'a group is named as a whole')
    var stop = find(&h, core.ACCESS_ROLE_BUTTON, 'Stop')
    // Click the field label above the button, then show the same target is in the Tab order.
    click_at(&h, 8.0, stop.bounds.y - 8.0)
    check(!h.ui.ctx.focus.focus_set, 'a disabled control is not focused by its label')
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_TAB)
    check(focus_is(&h, stop.id), 'Tab reaches it after Browse')
}

// ---------------------------------------------------------------------------
// radio_group.rs: a radio group in a field
// ---------------------------------------------------------------------------

type plans_t = struct {
    int plan
}

fn plans_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<plans_t>
    var field = ui.field('Plan')
    var f = field.begin()
    var group = ui.radio_group(&p.plan)
    var g = group.begin()
    g.item(0, 'Free').show()
    g.item(1, 'Pro').show()
    g.item(2, 'Team').disabled(true).show()
    group.end(&g)
    field.end(&f)
}

fn a_field_names_its_radio_group() {
    var p = plans_t{plan: 1}
    var h = sized(&p as anyptr, plans_ui as core.app_runner_ui_fn_t, 400.0 as f32, 300.0 as f32)
    var group = find(&h, core.ACCESS_ROLE_RADIO_GROUP, 'Plan')
    check(group.id != 0 && group.children.len() == 3, 'the field names the group, of three radios')
    check(!find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Free').has_description, 'the radios keep their own names')
}

type picks_t = struct {
    int plan
}

fn picks_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<picks_t>
    // The label in the glyphs of the test font, so that it has a width to press.
    var field = ui.field('AB')
    var f = field.begin()
    var group = ui.radio_group(&p.plan)
    var g = group.begin()
    g.item(0, 'Free').show()
    g.item(1, 'Pro').show()
    g.item(2, 'Team').disabled(true).show()
    group.end(&g)
    field.end(&f)
}

// A press on a field's label focuses its control; among radios, the one Tab reaches.
fn a_press_on_the_label_focuses_the_choice_tab_reaches() {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    var p = picks_t{plan: 1}
    var app = core.app_runner_app_new(&p as anyptr, picks_ui as core.app_runner_ui_fn_t)
    var h = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    var fonts = tk.font_system_of(&latin[0] as anyptr, 352)
    h.ui.set_measure_system(&fonts)
    h.start()
    frame(&h)
    frame(&h)
    var free = find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Free')
    click_at(&h, free.bounds.x + 2.0, free.bounds.y / 3.0)
    check(focus_is(&h, find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Pro').id), 'the label focuses the selected radio')
    check(p.plan == 1, 'without choosing')
}

// ---------------------------------------------------------------------------
// form.rs as declared: field and form layout
// ---------------------------------------------------------------------------

fn style_of(ptr<core.ui_core_t> ui, int node):core.style_t {
    return ui.tree.nodes[node].style
}

fn build(ptr<core.ui_core_t> ui, f64 now) {
    ui.begin_frame(now)
    ui.begin_build(400.0 as f32, 300.0 as f32)
}

fn finish(ptr<core.ui_core_t> ui) {
    check(ui.end_build(), 'built')
    ui.end_frame()
    ui.ctx.finish_output()
}

fn a_field_and_a_form_lay_out_as_form_rs() {
    var t = core.theme_light(true)
    var ui = core.ui_core_new(t)
    build(&ui, 1.0)
    var field = ui.field('Name').description('As on the passport')
    var f = field.begin()
    ui.button('Pick').show()
    field.end(&f)
    var outer = style_of(&ui, 1)
    check(outer.direction == core.DIRECTION_COLUMN && outer.width.kind == core.SIZING_GROW && outer.gap == t.spacing * 0.75, 'a field is a column: the label over the control')
    var inner = style_of(&ui, 3)
    check(inner.direction == core.DIRECTION_COLUMN && inner.width.kind == core.SIZING_GROW && inner.gap == t.spacing * 0.75, 'the control and its help, a column')
    var at = ui.tree.nodes.len()
    var form = ui.form()
    var fs = form.begin()
    var short = ui.field('Plan').required()
    var s1 = short.begin()
    ui.button('Free').show()
    short.end(&s1)
    var second = ui.tree.nodes.len()
    var long = ui.field('A much longer label')
    var s2 = long.begin()
    ui.button('Pro').show()
    long.end(&s2)
    form.end(&fs)
    var column = style_of(&ui, at)
    check(column.direction == core.DIRECTION_COLUMN && column.width.kind == core.SIZING_GROW && column.gap == t.spacing * 1.5, 'a form is a column of fields')
    var row = style_of(&ui, at + 1)
    check(row.direction == core.DIRECTION_ROW && row.cross == core.ALIGN_START && row.gap == t.spacing * 1.5 && row.width.kind == core.SIZING_GROW, 'in a form, the label beside the control')
    var labels = style_of(&ui, at + 2)
    var top = (t.control_height - ui.glyph_height(t.font_size)) / 2.0
    if top < 0.0 { top = 0.0 }
    check(labels.direction == core.DIRECTION_ROW && labels.width.kind == core.SIZING_FIXED && labels.main == core.ALIGN_END && labels.padding.top == top, 'the label column: right-aligned, level with the first line')
    var required = style_of(&ui, at + 3)
    check(required.direction == core.DIRECTION_ROW && required.gap == 2.0, 'a required label is a row with its star')
    var star = ui.text_slice(ui.elements[at + 5].text)
    check(star == '*', 'the star after the label')
    star.deinit()
    var widths_before = style_of(&ui, at + 2).width.value
    var long_before = style_of(&ui, second + 1).width.value
    check(ui.ctx.relayout == (widths_before > 0.0 || long_before > 0.0), 'a new label column width builds again')
    finish(&ui)
    // The next build lines both labels up in a column as wide as the widest.
    build(&ui, 1.016)
    var field2 = ui.field('Name').description('As on the passport')
    var g = field2.begin()
    ui.button('Pick').show()
    field2.end(&g)
    var form2 = ui.form()
    var gs = form2.begin()
    var short2 = ui.field('Plan').required()
    var t1 = short2.begin()
    ui.button('Free').show()
    short2.end(&t1)
    var long2 = ui.field('A much longer label')
    var t2 = long2.begin()
    ui.button('Pro').show()
    long2.end(&t2)
    form2.end(&gs)
    var widest = widths_before
    if long_before > widest { widest = long_before }
    check(style_of(&ui, at + 2).width.value == widest && style_of(&ui, second + 1).width.value == widest, 'one label column, as wide as the widest label')
    finish(&ui)
    ui.deinit()
}

type named_t = struct {
    string name
}

fn named_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var n = state as ptr<named_t>
    ui.field('Name').description('As on the passport').children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&n.name).w_fill().show()
    })
}

// access.rs: a field's description describes its control.
fn a_field_describes_its_control() {
    var n = named_t{name: ''}
    var h = sized(&n as anyptr, named_ui as core.app_runner_ui_fn_t, 400.0 as f32, 300.0 as f32)
    var input = find(&h, core.ACCESS_ROLE_TEXT_INPUT, 'Name')
    check(input.id != 0 && input.has_description && input.description == 'As on the passport', 'named and described by its field')
}

// form.rs Field::when and Field::when_some, as their examples use them.
fn when_and_when_some_apply_only_as_asked() {
    var t = core.theme_light(true)
    var ui = core.ui_core_new(t)
    build(&ui, 1.0)
    var checkout = ui.field('Email').when(true, fn(core.ui_field_t f):core.ui_field_t {
        return f.required()
    })
    check(checkout.is_required, 'when(true, ..) applies')
    var browsing = ui.field('Email').when(false, fn(core.ui_field_t f):core.ui_field_t {
        return f.required()
    })
    check(!browsing.is_required, 'when(false, ..) does not')
    var problem = ui.field('Name').when_some(true, 'Enter a name.', fn(core.ui_field_t f, string p):core.ui_field_t {
        return f.error(p)
    })
    check(problem.has_error && ui.text_slice(problem.error_text) == 'Enter a name.', 'when_some with a value applies it')
    var fine = ui.field('Name').when_some(false, '', fn(core.ui_field_t f, string p):core.ui_field_t {
        return f.error(p)
    })
    check(!fine.has_error, 'when_some without one does not')
    finish(&ui)
    ui.deinit()
}

fn main() {
    when_and_when_some_apply_only_as_asked()
    a_field_and_a_form_lay_out_as_form_rs()
    a_field_describes_its_control()
    required_fields_mark_their_control()
    an_error_shows_on_its_control_only()
    a_field_names_a_disabled_control_and_a_group_as_a_whole()
    a_field_names_its_radio_group()
    a_press_on_the_label_focuses_the_choice_tab_reaches()
    println(g_pass, 'passed,', g_fail, 'failed')
}
