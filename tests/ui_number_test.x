// Ui::number_input (cpui ui/number.rs): tests/integration/number.rs, and the build of the widget.
import cpui.core as core
import cpui.render as r
import cpui.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn opt(u64 id):core.ui_core_opt_id_t { return core.ui_core_opt_id_t{has: true, id: id} }
fn text_of(ptr<core.ui_core_t> ui, int at):string { return ui.text_slice(ui.elements[at].text) }

// ---------------------------------------------------------------------------
// Harness: an app in a 400 × 300 window, driven by pointer and key events
// ---------------------------------------------------------------------------

f64 g_now = 1.0
core.frame_output_t g_out = core.frame_output_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    g_out = runner.run_frame(g_now)
}

// Lets time pass until `at`, drawing the frames the app asks for on the way.
fn advance_to(ptr<core.app_runner_t> runner, f64 at) {
    for g_out.has_wake && g_out.wake > g_now && g_out.wake <= at {
        g_now = g_out.wake
        g_out = runner.run_frame(g_now)
    }
    g_now = at
    g_out = runner.run_frame(g_now)
}

fn window(anyptr state, core.app_runner_ui_fn_t ui):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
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

fn count(ptr<core.app_runner_t> runner, int role):int {
    var tree = runner.ui.accessibility()
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn center(core.access_tree_node_t node):(f32, f32) {
    return (node.bounds.x + node.bounds.w / 2.0, node.bounds.y + node.bounds.h / 2.0)
}

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

fn click(ptr<core.app_runner_t> runner, int role, string label) {
    var c = center(find(runner, role, label))
    click_at(runner, c[0], c[1])
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

// ---------------------------------------------------------------------------
// tests/integration/number.rs
// ---------------------------------------------------------------------------

// 0: buttons after the field; 1: before it; 2: one on each side.
type page_t = struct {
    int placement
    f64 value
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<page_t>
    ui.container_begin(ui.column().p(20.0 as f32))
    var input = ui.number_input(&p.value, 0.0, 9.0, true).w(core.sizing_fixed(64.0 as f32))
    if p.placement == 0 {
        input = input.steppers_end()
    } else if p.placement == 1 {
        input = input.steppers_start()
    } else {
        input = input.steppers_around()
    }
    input.show()
    ui.container_end()
}

// Left edges of the − button, the field and the + button.
fn edges(ptr<core.app_runner_t> runner):(f32, f32, f32) {
    var minus = find(runner, core.ACCESS_ROLE_BUTTON, 'Decrease').bounds.x
    var field = find(runner, core.ACCESS_ROLE_SPIN_BUTTON, '').bounds.x
    var plus = find(runner, core.ACCESS_ROLE_BUTTON, 'Increase').bounds.x
    return (minus, field, plus)
}

fn the_buttons_sit_where_asked() {
    var p0 = page_t{placement: 0, value: 5.0}
    var r0 = window(&p0 as anyptr, page_ui as core.app_runner_ui_fn_t)
    var e0 = edges(&r0)
    check(e0[1] < e0[0] && e0[0] < e0[2], 'after the field')
    var p1 = page_t{placement: 1, value: 5.0}
    var r1 = window(&p1 as anyptr, page_ui as core.app_runner_ui_fn_t)
    var e1 = edges(&r1)
    check(e1[0] < e1[2] && e1[2] < e1[1], 'before the field')
    var p2 = page_t{placement: 2, value: 5.0}
    var r2 = window(&p2 as anyptr, page_ui as core.app_runner_ui_fn_t)
    var e2 = edges(&r2)
    check(e2[0] < e2[1] && e2[1] < e2[2], 'one on each side')
}

fn a_button_before_the_field_steps_it() {
    var placement = 1
    for placement <= 2 {
        var p = page_t{placement: placement, value: 5.0}
        var runner = window(&p as anyptr, page_ui as core.app_runner_ui_fn_t)
        click(&runner, core.ACCESS_ROLE_BUTTON, 'Decrease')
        check(p.value == 4.0, 'a button before the field steps down')
        click(&runner, core.ACCESS_ROLE_BUTTON, 'Increase')
        click(&runner, core.ACCESS_ROLE_BUTTON, 'Increase')
        check(p.value == 6.0, 'and up')
        // The field shows the value at once.
        frame(&runner)
        check(find(&runner, core.ACCESS_ROLE_SPIN_BUTTON, '').value == '6', 'the field shows the value at once')
        placement += 1
    }
}

fn holding_a_button_steps_at_once_then_again_and_again_until_let_go() {
    var p = page_t{placement: 0, value: 0.0}
    var runner = window(&p as anyptr, page_ui as core.app_runner_ui_fn_t)
    var plus = center(find(&runner, core.ACCESS_ROLE_BUTTON, 'Increase'))
    var start = g_now + 0.016
    press_at(&runner, plus[0], plus[1])
    check(p.value == 1.0, 'as the press starts')
    advance_to(&runner, start + 0.3)
    check(p.value == 1.0, 'a moment before it repeats')
    // Every 80 ms after the first 400.
    advance_to(&runner, start + 0.6)
    check(p.value == 4.0, 'every 80 ms after the first 400')
    advance_to(&runner, start + 0.616)
    runner.push_pointer_move(0.0 as f32, 200.0 as f32)
    advance_to(&runner, start + 3.0)
    runner.push_pointer_move(plus[0], plus[1])
    advance_to(&runner, start + 3.032)
    check(p.value == 5.0, 'back on it: one step, not those missed')
    runner.push_pointer_up(plus[0], plus[1])
    advance_to(&runner, start + 4.0)
    check(p.value == 5.0, 'nothing more once let go')
    // A finger that goes on to scroll leaves the value; one that lifts steps once.
    runner.ui.ctx.input.touch = true
    press_at(&runner, plus[0], plus[1])
    advance_to(&runner, start + 4.016)
    runner.push_pointer_cancel()
    frame(&runner)
    check(p.value == 5.0, 'a finger that scrolls does not step')
    click_at(&runner, plus[0], plus[1])
    check(p.value == 6.0, 'a finger that lifts steps once')
}

fn a_button_is_disabled_at_the_end_it_steps_toward() {
    var p = page_t{placement: 0, value: 1.0}
    var runner = window(&p as anyptr, page_ui as core.app_runner_ui_fn_t)
    check(!find(&runner, core.ACCESS_ROLE_BUTTON, 'Decrease').disabled && !find(&runner, core.ACCESS_ROLE_BUTTON, 'Increase').disabled, 'both on inside the range')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Decrease')
    check(p.value == 0.0, 'steps to the start')
    frame(&runner)
    check(find(&runner, core.ACCESS_ROLE_BUTTON, 'Decrease').disabled && !find(&runner, core.ACCESS_ROLE_BUTTON, 'Increase').disabled, '− off at the start')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Decrease')
    check(p.value == 0.0, '− does nothing at the start')

    var p2 = page_t{placement: 2, value: 9.0}
    var runner2 = window(&p2 as anyptr, page_ui as core.app_runner_ui_fn_t)
    check(!find(&runner2, core.ACCESS_ROLE_BUTTON, 'Decrease').disabled && find(&runner2, core.ACCESS_ROLE_BUTTON, 'Increase').disabled, '+ off at the end')
    click(&runner2, core.ACCESS_ROLE_BUTTON, 'Increase')
    check(p2.value == 9.0, '+ does nothing at the end')
}

fn arrow_keys_still_stop_at_the_ends() {
    var p = page_t{placement: 0, value: 8.0}
    var runner = window(&p as anyptr, page_ui as core.app_runner_ui_fn_t)
    var c = center(find(&runner, core.ACCESS_ROLE_SPIN_BUTTON, ''))
    click_at(&runner, c[0], c[1])
    key(&runner, core.KEY_UP)
    key(&runner, core.KEY_UP)
    check(p.value == 9.0, 'arrows stop at the end')
    frame(&runner)
    check(find(&runner, core.ACCESS_ROLE_BUTTON, 'Increase').disabled, '+ off once there')
}

// A number input in a row sized to its content, for values up to 1000.00 or 9.
type in_row_t = struct {
    bool wide
    f64 value
}

fn in_row_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<in_row_t>
    ui.container_begin(ui.row().p(20.0 as f32))
    if p.wide {
        ui.number_input(&p.value, 0.0, 1000.0, false).decimals(2).show()
    } else {
        ui.number_input(&p.value, 0.0, 9.0, false).show()
    }
    ui.container_end()
}

fn in_row_widths(bool wide):(f32, f32) {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    var p = in_row_t{wide: wide, value: 1.0}
    var app = core.app_runner_app_new(&p as anyptr, in_row_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    var fonts = tk.font_system_of(&latin[0] as anyptr, 352)
    runner.ui.set_measure_system(&fonts)
    runner.start()
    frame(&runner)
    frame(&runner)
    var field = find(&runner, core.ACCESS_ROLE_SPIN_BUTTON, '').bounds.w
    var button = find(&runner, core.ACCESS_ROLE_BUTTON, 'Increase').bounds.w
    return (field, button)
}

fn a_field_in_a_row_sized_to_its_content_fits_its_values() {
    var w = in_row_widths(true)
    var n = in_row_widths(false)
    // Nothing is left to fill, so the field takes the room its widest value needs: a digit about
    // as wide as a button, and 1000.00 more than twice that.
    check(n[0] >= w[1] - 2.0 && w[0] > 2.0 * n[0], 'a field in a row sized to its content fits its values')
}

type compact_t = struct {
    f64 value
}

fn compact_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<compact_t>
    ui.number_input(&p.value, 0.0, 10.0, true).no_steppers().show()
}

fn a_number_input_without_steppers_keeps_typing_and_arrow_stepping() {
    var p = compact_t{value: 4.0}
    var runner = window(&p as anyptr, compact_ui as core.app_runner_ui_fn_t)
    check(count(&runner, core.ACCESS_ROLE_BUTTON) == 0, 'no buttons')
    var c = center(find(&runner, core.ACCESS_ROLE_SPIN_BUTTON, ''))
    click_at(&runner, c[0], c[1])
    key(&runner, core.KEY_UP)
    check(p.value == 5.0, 'Up steps')
    key(&runner, core.KEY_DOWN)
    check(p.value == 4.0, 'Down steps')
}

// ---------------------------------------------------------------------------
// The build: parts, ids, text, keys, typing (NumberInput::show)
// ---------------------------------------------------------------------------

fn the_build_and_its_edit_text() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var value = 5.0

    ui.begin_frame(1.0)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    // Ui::nested: the field and steppers are numbered under the number input's id.
    var num_id = ui.peek_id(core.UI_KIND_NUMBER)
    var field_id = core.ui_core_with_kind_count(num_id, core.UI_KIND_INPUT, 0 as u32)
    var minus_id = core.ui_core_with_kind_count(num_id, core.UI_KIND_BUTTON, 0 as u32)
    var plus_id = core.ui_core_with_kind_count(num_id, core.UI_KIND_BUTTON, 1 as u32)
    var r1 = ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(r1.id == field_id && value == 5.0 && !r1.changed, 'the response is the field, unchanged')
    // Root, the row, the field, and each button with its icon slot.
    check(ui.tree.nodes.len() == 7, 'outer row, field and two buttons')
    var outer_style = ui.tree.nodes[1].style
    check(outer_style.direction == core.DIRECTION_ROW && outer_style.width.kind == core.SIZING_GROW && outer_style.cross == core.ALIGN_CENTER, 'outer row fills, centered')
    check(ui.elements[2].kind == core.UI_CORE_CONTENT_INPUT, 'the field is a text input')
    var s1 = text_of(&ui, 2)
    check(s1 == '5', 'the field shows the value')
    s1.deinit()
    check(ui.tree.nodes[3].style.width.kind == core.SIZING_FIXED && near(ui.tree.nodes[3].style.width.value, theme.control_height), 'a stepper is a square icon button')
    check(ui.focusables.len() == 3 && ui.focusables[0].id == field_id && ui.focusables[1].id == minus_id && ui.focusables[2].id == plus_id, 'the field and steppers are Tab stops')
    var tree = ui.accessibility()
    var spin = -1
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == core.ACCESS_ROLE_SPIN_BUTTON { spin = i }
        i += 1
    }
    check(spin >= 0 && tree.nodes[spin].id == field_id && tree.nodes[spin].numeric_value == 5.0 && tree.nodes[spin].numeric_min == 0.0 && tree.nodes[spin].numeric_max == 10.0 && tree.nodes[spin].numeric_step == 2.0, 'one spin button with value, range and step')
    check(ui.end_build(), 'frame 1 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Up offsets by the step, is taken from the field, and the field shows the new value.
    ui.ctx.request_focus(field_id, true)
    ui.ctx.input.keys.push(core.KEY_UP)
    ui.begin_frame(1.016)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    var r2 = ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(value == 7.0 && r2.changed && r2.focused, 'Up steps the value')
    check(ui.ctx.input.keys.len() == 0, 'Up is taken from the field')
    var s2 = text_of(&ui, 2)
    check(s2 == '7', 'the field shows the stepped value')
    s2.deinit()
    check(ui.end_build(), 'frame 2 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Typing a number sets the value. The old text goes first, in a frame of its own: a frame's
    // typed text goes in before its keys run (Editor::keys).
    ui.ctx.input.keys.push(core.KEY_BACKSPACE)
    ui.begin_frame(1.024)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(ui.end_build(), 'frame 3a build')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.ctx.input.push_text('3')
    ui.begin_frame(1.032)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    var r3 = ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(value == 3.0 && r3.changed, 'typing a number sets the value')
    check(ui.end_build(), 'frame 3 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Out of range clamps; the half-typed text stays while focused.
    ui.ctx.input.push_text('0')
    ui.begin_frame(1.048)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    var r4 = ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(value == 10.0 && r4.changed, 'typing out of range clamps')
    var s4 = text_of(&ui, 2)
    check(s4 == '30', 'the typed text stays while focused')
    s4.deinit()
    check(ui.focusables.len() == 2 && ui.focusables[1].id == minus_id && near(ui.tree.nodes[5].style.opacity, theme.disabled_opacity), '+ off at the end it steps toward')
    check(ui.end_build(), 'frame 4 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Text that is no number changes the text, not the value.
    ui.ctx.input.keys.push(core.KEY_BACKSPACE)
    ui.ctx.input.keys.push(core.KEY_BACKSPACE)
    ui.begin_frame(1.056)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(ui.end_build(), 'frame 5a build')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.ctx.input.push_text('-')
    ui.begin_frame(1.064)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    var r5 = ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    check(value == 10.0 && !r5.changed, 'unparsable text keeps the value')
    check(ui.end_build(), 'frame 5 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Without the focus the field shows the value again.
    ui.ctx.focus.focus_set = false
    ui.begin_frame(1.080)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    var r6 = ui.number_input(&value, 0.0, 10.0, true).step(2.0).response()
    var s6 = text_of(&ui, 2)
    check(s6 == '10' && !r6.changed && !r6.focused, 'unfocused, the field shows the value')
    s6.deinit()
    check(ui.end_build(), 'frame 6 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Around: −, field, +; float decimals.
    var ui2 = core.ui_core_new(theme)
    var price = 1.25
    ui2.begin_build(300.0 as f32, 120.0 as f32)
    var ra = ui2.number_input(&price, 0.0, 10.0, false).step(0.25).decimals(2).steppers_around().response()
    check(price == 1.25 && !ra.changed && ui2.tree.nodes.len() == 7, 'around steppers build')
    var fa = text_of(&ui2, 4)
    check(fa == '1.25', 'float decimals format')
    fa.deinit()
    check(ui2.end_build(), 'around build')

    // Disabled: no interactive parts; they are dimmed.
    ui2.begin_build(300.0 as f32, 120.0 as f32)
    var five = 5.0
    var rd = ui2.number_input(&five, 0.0, 10.0, true).disabled(true).response()
    // Element::place puts a widget with a tooltip that is not under the pointer itself, as a
    // disabled stepper, under it for its tooltip only: as a decoration, which takes no press.
    check(five == 5.0 && !rd.changed && ui2.widgets.len() == 2 && ui2.focusables.len() == 0, 'disabled: not interactive')
    check(near(ui2.tree.nodes[2].style.opacity, theme.disabled_opacity) && near(ui2.tree.nodes[3].style.opacity, theme.disabled_opacity), 'disabled parts are dimmed')
    check(ui2.end_build(), 'disabled build')

    // A reversed range means the same range; an out-of-range value shows as is until changed.
    ui2.begin_build(300.0 as f32, 120.0 as f32)
    var far = 42.0
    ui2.number_input(&far, 10.0, 0.0, true).show()
    var sf = text_of(&ui2, 2)
    check(far == 42.0 && sf == '42', 'an out-of-range value shows as is')
    sf.deinit()
    check(ui2.end_build(), 'reversed range build')
    ui2.deinit()
    ui.deinit()
}

// stepper_steps: a press steps at once and takes the focus; held, it repeats after REPEAT_AFTER every REPEAT_EVERY
// while hovered; the click ending it does not step again.
fn the_stepper_beat() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var value = 1.0
    var num_id = ui.peek_id(core.UI_KIND_NUMBER)
    var minus_id = core.ui_core_with_kind_count(num_id, core.UI_KIND_BUTTON, 0 as u32)
    var plus_id = core.ui_core_with_kind_count(num_id, core.UI_KIND_BUTTON, 1 as u32)

    ui.ctx.last_time = 10.0
    ui.ctx.input.pressed = true
    ui.ctx.has_hot = true
    ui.ctx.hot = plus_id
    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.interaction.active = opt(plus_id)
    ui.interaction.hovered = opt(plus_id)
    var r1 = ui.number_input(&value, 0.0, 10.0, true).response()
    check(value == 2.0 && r1.changed, 'a press steps once')
    check(ui.ctx.focus.focus_set && ui.ctx.focus.focus == plus_id && r1.focused, 'a press takes the focus')
    check(ui.ctx.has_wake && ui.ctx.wake_time > 10.39 && ui.ctx.wake_time < 10.41, 'it wakes for the repeat')
    // The field, laid out before the buttons, shows the step from the next frame.
    var t1 = text_of(&ui, 2)
    check(t1 == '1', 'a button after the field: the field shows the old text this frame')
    t1.deinit()
    check(ui.end_build(), 'press build')

    ui.ctx.last_time = 10.2
    ui.ctx.input.pressed = false
    ui.ctx.has_hot = false
    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.interaction.active = opt(plus_id)
    ui.interaction.hovered = opt(plus_id)
    var r2 = ui.number_input(&value, 0.0, 10.0, true).response()
    check(value == 2.0 && !r2.changed, 'held, it waits for the repeat')
    check(ui.end_build(), 'wait build')

    ui.ctx.last_time = 10.45
    ui.ctx.has_wake = false
    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.interaction.active = opt(plus_id)
    ui.interaction.hovered = opt(plus_id)
    var r3 = ui.number_input(&value, 0.0, 10.0, true).response()
    check(value == 3.0 && r3.changed, 'held, it repeats after the delay')
    check(ui.ctx.has_wake && ui.ctx.wake_time > 10.47 && ui.ctx.wake_time < 10.49, 'on the beat')
    check(ui.end_build(), 'repeat build')

    ui.ctx.last_time = 10.7
    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.interaction.active = opt(plus_id)
    var r4 = ui.number_input(&value, 0.0, 10.0, true).response()
    check(value == 3.0 && !r4.changed, 'held off it, it waits')
    check(ui.end_build(), 'off build')

    ui.begin_build(300.0 as f32, 120.0 as f32)
    ui.interaction.clicked = opt(plus_id)
    ui.interaction.hovered = opt(plus_id)
    var r5 = ui.number_input(&value, 0.0, 10.0, true).response()
    check(value == 3.0 && !r5.changed, 'the click ending the press does not step again')
    check(ui.end_build(), 'release build')

    ui.ctx.focus.focus_set = true
    ui.ctx.focus.focus = minus_id
    ui.ctx.input.keys.push(core.KEY_SPACE)
    ui.begin_build(300.0 as f32, 120.0 as f32)
    var r6 = ui.number_input(&value, 0.0, 10.0, true).response()
    check(value == 2.0 && r6.changed && r6.focused, 'a click from the keyboard steps')
    check(ui.end_build(), 'keyboard build')
    ui.ctx.input.end_frame()
    ui.deinit()
}

fn main() {
    the_buttons_sit_where_asked()
    a_button_before_the_field_steps_it()
    holding_a_button_steps_at_once_then_again_and_again_until_let_go()
    a_button_is_disabled_at_the_end_it_steps_toward()
    arrow_keys_still_stop_at_the_ends()
    a_field_in_a_row_sized_to_its_content_fits_its_values()
    a_number_input_without_steppers_keeps_typing_and_arrow_stepping()
    the_build_and_its_edit_text()
    the_stepper_beat()
    println(g_pass, 'passed,', g_fail, 'failed')
}
