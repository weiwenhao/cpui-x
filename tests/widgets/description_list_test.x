// ui/description_list.rs: values are read with their labels, and line up beside or under them.
// Ports cpui's tests/integration/description_list.rs.
import allocator as ac
import cpui.src.core
import cpui.src.font.{font_system_t}
import cpui.src.render
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0
// The runner frames without a renderer, so text gets no width unless a measure
// model is installed: every test runner measures with the tiny Latin face of
// ui_core_test (missing glyphs advance by the .notdef width).
font_system_t g_fonts = font_system_t{}

fn measured(ptr<core.app_runner_t> runner) {
    runner.ui.set_measure_system(&g_fonts)
}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    runner.run_frame(g_now)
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

fn find(core.access_tree_t tree, int role, string name):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && ((n.has_label && n.label == name) || (n.has_value && n.value == name)) { return i }
        i += 1
    }
    return -1
}

fn all(core.access_tree_t tree, int role):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { out.push(i) }
        i += 1
    }
    return out
}

fn bounds_of(ptr<core.app_runner_t> runner, int role, string name):render.rect_t {
    var tree = runner.ui.accessibility()
    var at = find(tree, role, name)
    if at < 0 { return render.rect_t{} }
    return tree.nodes[at].bounds
}

fn click_node(ptr<core.app_runner_t> runner, int role, string name) {
    var b = bounds_of(runner, role, name)
    click_at(runner, b.x + b.w / 2.0, b.y + b.h / 2.0)
}

fn absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn note():string { return 'Leave the parcel with a neighbor if nobody is at home, and ring the bell twice so that they know that it is there' }
fn long_label():string { return 'Requested delivery date, time, and access instructions' }
fn long_token():string { return '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' }

type order_t = struct {
    f32 panel_width
    string label
    string note
    string customer
    bool vertical
    bool opened
    int builds
}

fn order_default():order_t {
    return order_t{panel_width: 400.0, label: 'Delivery instructions', note: note(), customer: 'Ada Lovelace'}
}

fn order_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<order_t>
    s.builds += 1
    ui.column().w_px(s.panel_width).children(fn(ptr<core.ui_core_t> ui) {
        var list = ui.description_list()
        if s.vertical { list = list.vertical() }
        var items = list.children_begin()
        items.item('Status').text('Shipped')
        items.item(s.label).text(s.note)
        var value = items.item('Customer').children_begin()
        if value.ui.button(s.customer).link().clicked() { s.opened = true }
        value.children_end()
        items.children_end()
    })
}

fn order(ptr<order_t> s, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, order_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    measured(&runner)
    frame(&runner)
    return runner
}

// Harness::layout: the terms and definitions, beside each other or stacked, inside the panel.
fn layout(ptr<core.app_runner_t> runner, ptr<order_t> s, bool stacked, string name):[render.rect_t; 6] {
    [render.rect_t; 6] out = []
    var tree = runner.ui.accessibility()
    var terms = all(tree, core.ACCESS_ROLE_TERM)
    var definitions = all(tree, core.ACCESS_ROLE_DEFINITION)
    if terms.len() != 3 || definitions.len() != 3 {
        check(false, name)
        return out
    }
    var label_x = tree.nodes[terms[0]].bounds.x
    var value_x = tree.nodes[definitions[0]].bounds.x
    var ok = true
    var i = 0
    for i < 3 {
        var label = tree.nodes[terms[i]].bounds
        var value = tree.nodes[definitions[i]].bounds
        if label.x + label.w > s.panel_width || value.x + value.w > s.panel_width { ok = false }
        if value.w <= 0.0 { ok = false }
        if stacked {
            if value.x != label.x || value.y < label.y + label.h { ok = false }
        } else {
            if label.x != label_x || value.x != value_x || value.x <= label.x + label.w { ok = false }
        }
        out[i * 2] = label
        out[i * 2 + 1] = value
        i += 1
    }
    check(ok, name)
    return out
}

fn accessibility_test() {
    // accessibility_exposes_each_term_before_its_definition
    var s = order_default()
    var runner = order(&s, 400.0 as f32, 300.0 as f32)
    var tree = runner.ui.accessibility()
    var lists = all(tree, core.ACCESS_ROLE_DESCRIPTION_LIST)
    check(lists.len() == 1, 'one description list')
    var list = tree.nodes[lists[0]]
    check(list.children.len() == 6, 'the list holds a term and a definition for each item')
    [string; 3] labels = ['Status', 'Delivery instructions', 'Customer']
    var i = 0
    for i < 3 {
        var term = tree.nodes[tree.find(list.children[i * 2])]
        var definition = tree.nodes[tree.find(list.children[i * 2 + 1])]
        check(term.role == core.ACCESS_ROLE_TERM && term.has_label && term.label == labels[i], 'each term is named by its label')
        check(definition.role == core.ACCESS_ROLE_DEFINITION, 'each term is followed by its definition')
        i += 1
    }
    var held1 = tree.nodes[tree.find(tree.nodes[tree.find(list.children[1])].children[0])]
    check(held1.has_value && held1.value == 'Shipped', 'a text value is read as the value of a label')
    var held5 = tree.nodes[tree.find(tree.nodes[tree.find(list.children[5])].children[0])]
    check(held5.role == core.ACCESS_ROLE_BUTTON && held5.label == 'Ada Lovelace', 'a custom value holds its widget')
}

fn horizontal_test() {
    // horizontal_values_align_and_wrap_beside_their_labels
    var s = order_default()
    var runner = order(&s, 400.0 as f32, 300.0 as f32)
    var r = layout(&runner, &s, false, 'horizontal values line up beside their labels')
    var status = r[1]
    var label = r[2]
    var note = r[3]
    var customer = r[4]
    check(note.h > status.h * 2.0, 'the long note wraps')
    check(absf(note.y - label.y) < 1.0, 'the note starts level with its label')
    var link = bounds_of(&runner, core.ACCESS_ROLE_BUTTON, 'Ada Lovelace')
    check(absf((link.y + link.h / 2.0) - (customer.y + customer.h / 2.0)) <= 1.0, 'the link is centered on its label')
}

fn narrow_test() {
    // long_labels_and_unbroken_values_wrap_in_a_narrow_panel
    var s = order_default()
    var runner = order(&s, 400.0 as f32, 300.0 as f32)
    var r0 = layout(&runner, &s, false, 'initial layout')
    var initial = r0[1].x
    var builds = s.builds
    s.label = long_label()
    frame(&runner)
    var r1 = layout(&runner, &s, false, 'long label layout')
    check(r1[1].x > initial, 'a longer label widens the label column')
    check(s.builds == builds + 1, 'changing the label rebuilt the UI once')

    // The window is still 400 px wide; the component must use its own available width.
    s.panel_width = 180.0
    s.note = long_token()
    frame(&runner)
    var r = layout(&runner, &s, false, 'narrow layout')
    check(r[2].h > r[0].h, 'the long label wraps in a narrow panel')
    var token = bounds_of(&runner, core.ACCESS_ROLE_LABEL, long_token())
    check(token.x + token.w <= 180.0 && token.h > r[0].h, 'an unbroken value breaks inside the panel')

    s.vertical = true
    frame(&runner)
    var v = layout(&runner, &s, true, 'vertical layout')
    check(v[2].h > v[0].h, 'a vertical list still wraps the long label')
}

fn custom_values_test() {
    // custom_values_get_room_before_the_list_stacks
    var customer = 'View the original invoice'
    var s = order_default()
    s.label = long_label()
    s.note = 'Tomorrow'
    s.customer = customer
    var runner = order(&s, 400.0 as f32, 300.0 as f32)
    var button_w = bounds_of(&runner, core.ACCESS_ROLE_BUTTON, customer).w
    // Widen again after stacking: the mode follows the current width, not the previous frame.
    [f32; 3] extras = [64.0, 20.0, 64.0]
    [bool; 3] stacks = [false, true, false]
    var i = 0
    for i < 3 {
        s.panel_width = button_w + extras[i]
        frame(&runner)
        layout(&runner, &s, stacks[i], 'custom value layout follows the width')
        var button = bounds_of(&runner, core.ACCESS_ROLE_BUTTON, customer)
        check(button.w == button_w, 'the button keeps its width')
        check(button.x + button.w <= s.panel_width, 'the button fits the panel')
        if stacks[i] {
            click_node(&runner, core.ACCESS_ROLE_BUTTON, customer)
            check(s.opened, 'the stacked button can be clicked')
        }
        i += 1
    }
}

fn nearly_closed_test() {
    // a_nearly_closed_panel_clips_pixels_and_pointer_hits (the pointer half: Nax paints no
    // text in the software snapshot this harness has)
    var panel = 8.0 as f32
    var s = order_default()
    s.panel_width = panel
    s.label = 'W'
    s.note = 'W'
    var runner = order(&s, 400.0 as f32, 640.0 as f32)
    var button = bounds_of(&runner, core.ACCESS_ROLE_BUTTON, 'Ada Lovelace')
    var y = button.y + button.h / 2.0
    check(button.x + button.w > panel && y < 640.0, 'the button runs past the panel')
    click_at(&runner, (panel + button.x + button.w) * 0.5, y)
    check(!s.opened, 'a click beside the panel misses the clipped button')
    click_at(&runner, panel * 0.5, y)
    check(s.opened, 'a click inside the panel reaches the button')
}

type actions_t = struct {
    bool show_first
    int opened
}

fn actions_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<actions_t>
    var list = ui.description_list().children_begin()
    [string; 3] names = ['Open project', 'Open backup', 'Open original']
    var id = 1
    for id <= 3 {
        if id == 1 && !s.show_first {
            id += 1
            continue
        }
        list.key_begin(id as u64)
        var value = list.item('Location').children_begin()
        var clicked = value.ui.button(names[id - 1]).link().clicked()
        value.children_end()
        list.key_end()
        if clicked { s.opened = id }
        id += 1
    }
    list.children_end()
}

fn focused_name(ptr<core.app_runner_t> runner):string {
    var tree = runner.ui.accessibility()
    var at = tree.find(runner.ui.ctx.focus.focus)
    if at < 0 || !runner.ui.ctx.focus.focus_set { return '' }
    return tree.nodes[at].label
}

fn keyed_test() {
    // a_keyed_value_keeps_focus_when_an_earlier_item_disappears
    var s = actions_t{show_first: true}
    var app = core.app_runner_app_new(&s as anyptr, actions_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    measured(&runner)
    frame(&runner)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    check(focused_name(&runner) == 'Open backup', 'two Tabs reach the second value')
    s.show_first = false
    frame(&runner)
    check(focused_name(&runner) == 'Open backup', 'the keyed value keeps focus when an earlier item goes')
    key(&runner, core.KEY_ENTER)
    check(s.opened == 2, 'Enter activates the keyed value')
}

fn main() {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    g_fonts = tk.font_system_of(&latin[0] as anyptr, 352)
    check(g_fonts.ok, 'the measure face opens')
    accessibility_test()
    horizontal_test()
    narrow_test()
    custom_values_test()
    nearly_closed_test()
    keyed_test()
    println(g_pass, 'passed,', g_fail, 'failed')
}
