// Ui::radio, Ui::radio_group, Ui::toggle_group, Ui::multi_toggle_group and Ui::segmented (cpui
// ui/radio.rs, toggle_group.rs, segmented.rs): tests/integration/radio_group.rs and the radio part
// of controls.rs.
import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

// ---------------------------------------------------------------------------
// Harness: an app in a 400 × 300 window, driven by pointer and key events
// ---------------------------------------------------------------------------

f64 g_now = 1.0
core.frame_output_t g_out = core.frame_output_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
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

fn present(ptr<core.app_runner_t> runner, int role, string label):bool {
    return find(runner, role, label).id != 0
}

// Whether the node of `role` and `label` has the keyboard.
fn focused(ptr<core.app_runner_t> runner, int role, string label):bool {
    var id = find(runner, role, label).id
    return id != 0 && runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == id
}

fn checked(ptr<core.app_runner_t> runner, string label):bool {
    var node = find(runner, core.ACCESS_ROLE_RADIO_BUTTON, label)
    return node.has_toggled && node.toggled
}

fn center(core.access_tree_node_t node):(f32, f32) {
    return (node.bounds.x + node.bounds.w / 2.0, node.bounds.y + node.bounds.h / 2.0)
}

fn click(ptr<core.app_runner_t> runner, int role, string label) {
    var c = center(find(runner, role, label))
    runner.push_pointer_move(c[0], c[1])
    runner.push_pointer_down(c[0], c[1])
    frame(runner)
    runner.push_pointer_up(c[0], c[1])
    frame(runner)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

fn tab(ptr<core.app_runner_t> runner, bool back) {
    runner.push_event(core.app_runner_event_modifiers(back, false))
    key(runner, core.KEY_TAB)
    runner.push_event(core.app_runner_event_modifiers(false, false))
    frame(runner)
}

// ---------------------------------------------------------------------------
// Radios, a toggle group and a multiple toggle group between two buttons
// ---------------------------------------------------------------------------

type page_t = struct {
    int plan
    // Disables the radio for plan 2.
    bool locked
    core.toggle_choice_t view
    vec<int> marks
    int clicks
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<page_t>
    ui.container_begin(ui.column().p(20.0 as f32).gap(8.0 as f32))
    if ui.button('Before').clicked() { p.clicks += 1 }
    ui.radio(&p.plan, 0, 'Free').show()
    ui.radio(&p.plan, 1, 'Pro').show()
    ui.radio(&p.plan, 2, 'Team').disabled(p.locked).show()
    ui.radio(&p.plan, 3, 'Enterprise').show()
    var views = ui.toggle_group(&p.view)
    var v = views.begin()
    v.item(0, 'List').show()
    v.item(1, 'Grid').show()
    v.item(2, 'Board').show()
    views.end(&v)
    ui.multi_toggle_group(&p.marks).children(fn(ptr<core.ui_toggle_group_ui_t> group) {
        group.item(0, 'Bold').show()
        group.item(1, 'Italic').show()
    })
    ui.button('After').show()
    ui.container_end()
}

fn page(ptr<page_t> p):core.app_runner_t {
    return window(p as anyptr, page_ui as core.app_runner_ui_fn_t)
}

fn new_page():page_t {
    return page_t{marks: vec<int>.alloc(&ac.heap, 0, 0)}
}

// Focuses the "Before" button with the keyboard.
fn start(ptr<core.app_runner_t> h) {
    frame(h)
    tab(h, false)
    check(focused(h, core.ACCESS_ROLE_BUTTON, 'Before'), 'start on Before')
}

fn arrows_select_the_next_radio_and_wrap() {
    var p = new_page()
    var h = page(&p)
    start(&h)
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Free'), 'Tab enters the radios at the first')
    key(&h, core.KEY_DOWN)
    check(p.plan == 1 && focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Pro'), 'Down chooses the next, focus moves along')
    key(&h, core.KEY_RIGHT)
    key(&h, core.KEY_RIGHT)
    check(p.plan == 3, 'Right chooses the next')
    key(&h, core.KEY_DOWN)
    check(p.plan == 0, 'wraps after the last')
    key(&h, core.KEY_UP)
    check(p.plan == 3, 'and before the first')
    key(&h, core.KEY_LEFT)
    check(p.plan == 2 && focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Team'), 'Left chooses the one before')
}

fn arrows_skip_a_disabled_radio() {
    var p = new_page()
    p.plan = 1
    p.locked = true
    var h = page(&p)
    start(&h)
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Pro'), 'Tab enters at the selected radio')
    key(&h, core.KEY_DOWN)
    check(p.plan == 3, 'Down skips the disabled radio')
    key(&h, core.KEY_UP)
    check(p.plan == 1, 'Up skips it back')
}

fn tab_stops_once_on_the_selected_radio() {
    var p = new_page()
    p.plan = 2
    var h = page(&p)
    start(&h)
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Team'), 'Tab stops on the selected radio')
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'List'), 'past the other radios')
    tab(&h, true)
    check(focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Team'), 'back to the selected radio')
    tab(&h, true)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Before'), 'and past the others backwards')
}

fn arrows_move_focus_in_a_toggle_group_without_pressing() {
    var p = new_page()
    var h = page(&p)
    start(&h)
    tab(&h, false)
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'List'), 'the first without a pressed one')
    key(&h, core.KEY_RIGHT)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Grid'), 'Right moves focus')
    check(!p.view.has, 'moving does not press')
    key(&h, core.KEY_SPACE)
    check(p.view.has && p.view.value == 1, 'Space presses')
    key(&h, core.KEY_END)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Board'), 'End goes to the last')
    key(&h, core.KEY_DOWN)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'List'), 'wraps')
    key(&h, core.KEY_HOME)
    key(&h, core.KEY_UP)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Board'), 'Home, then Up wraps back')
    check(p.view.has && p.view.value == 1, 'still the pressed one')
    // One stop per group: on to the multiple group, whose first toggle has it.
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Bold'), 'one stop per group')
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'After'), 'then out of it')
    // Pressing the pressed one of a single group releases it.
    var grid = find(&h, core.ACCESS_ROLE_BUTTON, 'Grid')
    check(grid.has_toggled && grid.toggled, 'Grid is said pressed')
    click(&h, core.ACCESS_ROLE_BUTTON, 'Grid')
    check(!p.view.has, 'pressing it again clears the choice')
}

fn tab_enters_a_toggle_group_at_its_pressed_toggle() {
    var p = new_page()
    p.view = core.toggle_choice_t{has: true, value: 2}
    p.marks.push(1)
    var h = page(&p)
    start(&h)
    tab(&h, false)
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Board'), 'enters at the pressed toggle')
    tab(&h, false)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Italic'), 'the multiple group at its pressed one')
    key(&h, core.KEY_LEFT)
    key(&h, core.KEY_ENTER)
    check(p.marks.len() == 2 && p.marks[0] == 1 && p.marks[1] == 0, 'Enter adds to the end')
    tab(&h, true)
    check(focused(&h, core.ACCESS_ROLE_BUTTON, 'Board'), 'leaves the group backwards')
    // Pressing a pressed one of a multiple group takes it out.
    click(&h, core.ACCESS_ROLE_BUTTON, 'Italic')
    check(p.marks.len() == 1 && p.marks[0] == 0, 'a click takes it out')
}

// ---------------------------------------------------------------------------
// A segmented control
// ---------------------------------------------------------------------------

type settings_t = struct {
    int mode
    // Hides the "Commit" segment.
    bool outside
}

fn settings_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<settings_t>
    var control = ui.segmented(&s.mode).aria_label('Mode')
    var g = control.begin()
    g.item(0, 'Off').show()
    g.item(1, 'Native').show()
    g.item(2, 'English').disabled(true).show()
    g.item(3, 'Auto').badge('new').show()
    g.item(4, 'Commit').hidden(s.outside).show()
    control.end(&g)
}

// A segmented control is a radio group: one chosen always, one Tab stop on it, and arrows that
// choose, wrapping and skipping a disabled or hidden segment.
fn a_segmented_control_chooses_like_a_radio_group() {
    var s = settings_t{mode: 1, outside: true}
    var h = window(&s as anyptr, settings_ui as core.app_runner_ui_fn_t)
    check(!present(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Commit'), 'screen readers skip a hidden segment')
    check(present(&h, core.ACCESS_ROLE_RADIO_GROUP, 'Mode'), 'named by its label')
    var auto = find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Auto')
    check(auto.has_description && auto.description == 'new', 'its badge described')
    click(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Native')
    check(checked(&h, 'Native') && s.mode == 1, 'clicking the chosen one keeps it')
    click(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'English')
    check(s.mode == 1, 'a disabled segment cannot be chosen')
    // Clicking the disabled one took focus away; coming back lands on the chosen one.
    tab(&h, true)
    check(focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Native'), 'Tab lands on the chosen one')
    key(&h, core.KEY_RIGHT)
    check(s.mode == 3 && focused(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Auto'), 'Right skips the disabled one')
    key(&h, core.KEY_RIGHT)
    check(s.mode == 0, 'wraps after the last')
    key(&h, core.KEY_END)
    check(checked(&h, 'Auto'), 'End chooses the last')
    key(&h, core.KEY_HOME)
    check(s.mode == 0, 'Home the first')
    // Shown again, it can be chosen.
    s.outside = false
    frame(&h)
    frame(&h)
    check(present(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Commit'), 'shown again')
    key(&h, core.KEY_END)
    check(s.mode == 4, 'and chosen')
}

// ---------------------------------------------------------------------------
// Radio groups
// ---------------------------------------------------------------------------

type plans_t = struct {
    int plan
    int changes
    int billing
}

fn plans_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<plans_t>
    var field = ui.field('Plan')
    var f = field.begin()
    var changed = ui.radio_group(&p.plan).children(fn(ptr<core.ui_radio_group_ui_t> group) {
        group.item(0, 'Free').show()
        group.item(1, 'Pro').show()
        group.item(2, 'Team').disabled(true).show()
    })
    if changed { p.changes += 1 }
    field.end(&f)
    var billing = ui.radio_group(&p.billing).horizontal().aria_label('Billing').aria_description('Charged at the start')
    var g = billing.begin()
    g.item(0, 'Monthly').show()
    g.item(1, 'Yearly').show()
    billing.end(&g)
}

fn a_radio_group_is_one_named_group_of_radios_that_reports_a_choice() {
    var p = plans_t{}
    var h = window(&p as anyptr, plans_ui as core.app_runner_ui_fn_t)
    var group = find(&h, core.ACCESS_ROLE_RADIO_GROUP, 'Plan')
    check(group.children.len() == 3, 'three radios in the group')
    var billing = find(&h, core.ACCESS_ROLE_RADIO_GROUP, 'Billing')
    check(billing.has_description && billing.description == 'Charged at the start', 'described')
    var monthly = find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Monthly').bounds
    var yearly = find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Yearly').bounds
    check(monthly.y == yearly.y && yearly.x > monthly.x, 'a row')
    var free = find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Free').bounds
    var pro = find(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Pro').bounds
    check(free.y != pro.y, 'a column')
    click(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Pro')
    check(p.plan == 1 && p.changes == 1, 'a click chooses')
    click(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Team')
    check(p.plan == 1 && p.changes == 1, 'a disabled radio is not chosen')
    click(&h, core.ACCESS_ROLE_RADIO_BUTTON, 'Pro')
    check(p.changes == 1, 'choosing the chosen one is no change')
    check(checked(&h, 'Pro') && !checked(&h, 'Free'), 'one selected')
}

// What a radio group declares: a column of rows, each a circle and a label; side by side, a
// wrapping row.
fn a_radio_group_declares_rows_of_a_circle_and_a_label() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var size = 0
    ui.begin_frame(1.0)
    ui.begin_build(360.0 as f32, 180.0 as f32)
    var group = ui.radio_group(&size)
    var g = group.begin()
    g.item(0, 'Small').show()
    g.item(1, 'Medium').show()
    g.item(2, 'Large').show()
    check(!group.end(&g), 'nothing chosen while declaring')
    check(ui.tree.nodes.len() == 11, 'a column of three rows of a circle and a label')
    var column = ui.tree.nodes[1].style
    check(column.direction == core.DIRECTION_COLUMN && column.gap == theme.spacing, 'a column spaced by the theme')
    var row = ui.tree.nodes[2].style
    check(row.direction == core.DIRECTION_ROW && row.gap == 8.0, 'a row of circle and label')
    var circle = ui.tree.nodes[3].style
    check(circle.width.value == theme.font_size + 2.0 && circle.radius.top_left == (theme.font_size + 2.0) / 2.0, 'a circle of the font size and 2')
    check(ui.elements[3].kind == core.UI_CORE_CONTENT_RADIO && ui.elements[6].kind == core.UI_CORE_CONTENT_RADIO, 'drawn as radios')
    var label = ui.text_slice(ui.elements[4].text)
    check(label == 'Small', 'labelled')
    label.deinit()
    check(ui.widgets.len() == 3 && ui.focusables.len() == 3, 'each radio a widget in the focus order')
    check(ui.end_build(), 'built')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()

    var ui2 = core.ui_core_new(theme)
    ui2.begin_frame(1.0)
    ui2.begin_build(360.0 as f32, 120.0 as f32)
    var across = ui2.radio_group(&size).horizontal()
    var a = across.begin()
    a.item(0, 'A').show()
    a.item(1, 'B').show()
    across.end(&a)
    var wrapping = ui2.tree.nodes[1].style
    check(wrapping.direction == core.DIRECTION_ROW && wrapping.wrap && wrapping.gap == theme.spacing * 2.0, 'horizontal: a wrapping row, spaced wider')
    check(ui2.end_build(), 'built across')
    ui2.end_frame()
    ui2.deinit()
}

fn main() {
    a_radio_group_declares_rows_of_a_circle_and_a_label()
    arrows_select_the_next_radio_and_wrap()
    arrows_skip_a_disabled_radio()
    tab_stops_once_on_the_selected_radio()
    arrows_move_focus_in_a_toggle_group_without_pressing()
    tab_enters_a_toggle_group_at_its_pressed_toggle()
    a_segmented_control_chooses_like_a_radio_group()
    a_radio_group_is_one_named_group_of_radios_that_reports_a_choice()
    println(g_pass, 'passed,', g_fail, 'failed')
}
