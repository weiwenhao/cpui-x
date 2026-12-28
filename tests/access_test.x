// The accessibility tree and actions from assistive technology (cpui tests/integration/access.rs),
// for the widgets nax builds today. Text fields are reduced to what Access needs.
import cpui.core as core
import cpui.render as r
import allocator as ac
import libc

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0

fn frame(ptr<core.app_runner_t> runner):core.frame_output_t {
    g_now += 0.016
    return runner.run_frame(g_now)
}

fn str_cat(string a, string b):string {
    var n = a.len() + b.len()
    var buf = vec<u8>.alloc(&ac.heap, 0, n + 1)
    if a.len() > 0 { libc.memmove(&buf[0] as anyptr, a.ref(), a.len() as u64) }
    if b.len() > 0 { libc.memmove(&buf[a.len()] as anyptr, b.ref(), b.len() as u64) }
    return string.alloc(&ac.heap, &buf[0] as anyptr, n)
}

// A text field reduced to what Access needs: focus, typed text, the value assistive technology
// sets (as TextInput takes ctx.access_value) and its TextInput record.
fn field(ptr<core.ui_core_t> ui, string label, string placeholder, ptr<string> text, bool read_only):u64 {
    var id = ui.next_id(core.UI_KIND_INPUT)
    var set = ui.ctx.take_access_value(id)
    if set[0] && !read_only { *text = set[1] }
    var response = ui.respond(id, true)
    if response.focused && !read_only && ui.ctx.input.widget_text().len() > 0 {
        *text = str_cat(*text, ui.ctx.input.widget_text())
    }
    var node = ui.leaf(core.style_default().w_px(120.0 as f32).h_px(24.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.interactive(id, node)
    var l = ui.push_text(label)
    var p = ui.push_text(placeholder)
    var v = ui.push_text(*text)
    var a = ui.describe(id, node, core.ACCESS_ROLE_TEXT_INPUT)
    a.label = l
    a.placeholder = p
    a.value = v
    a.read_only = read_only
    return id
}

// Element::aria_label on the widget just placed: `described` and `first` taken before it.
fn aria_label(ptr<core.ui_core_t> ui, u64 id, int described, int first, string label) {
    var e = core.access_element_t{has_label: true, label: ui.push_text(label)}
    ui.describe_element(id, described, first, e)
}

fn only(core.access_tree_t tree, int role):int {
    var found = -1
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role {
            if found >= 0 { return -1 }
            found = i
        }
        i += 1
    }
    return found
}

fn count_role(core.access_tree_t tree, int role):int {
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn by_label(core.access_tree_t tree, string label):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].has_label && tree.nodes[i].label == label { return i }
        i += 1
    }
    return -1
}

// What accesskit_consumer::Tree::new checks: the root is listed, ids are unique and every
// child is a listed node.
fn tree_valid(core.access_tree_t tree):bool {
    if tree.find(tree.root) < 0 { return false }
    var i = 0
    for i < tree.nodes.len() {
        var j = i + 1
        for j < tree.nodes.len() {
            if tree.nodes[j].id == tree.nodes[i].id { return false }
            j += 1
        }
        var k = 0
        for k < tree.nodes[i].children.len() {
            if tree.find(tree.nodes[i].children[k]) < 0 { return false }
            k += 1
        }
        i += 1
    }
    return tree.find(tree.focus) >= 0
}

// ---- Form ----

pub type form_t = struct {
    string name
    bool agree
    int clicks
    f64 volume
    bool read_only
}

fn form_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var f = state as ptr<form_t>
    ui.container_begin(ui.column().p(20.0 as f32).gap(10.0 as f32).w_px(300.0 as f32))
    ui.text_place(ui.heading('设置'))
    ui.text_place(ui.text('说明文字'))
    var name = f.name
    field(ui, '', '名字', &name, f.read_only)
    f.name = name
    if ui.button_place(ui.button('提交')).clicked { f.clicks += 1 }
    f.agree = ui.checkbox_place(ui.checkbox(f.agree, '同意条款')).checked
    f.volume = ui.slider_place(ui.slider(f.volume, 0.0, 10.0, false).step(1.0)).value
    ui.container_end()
}

fn form(ptr<form_t> f):core.app_runner_t {
    var app = core.app_runner_app_new(f as anyptr, form_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 500.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

// Sends `action` to the only node of `role`, then draws two frames.
fn act(ptr<core.app_runner_t> runner, int role, int action, int data_kind, string text) {
    var tree = runner.ui.accessibility()
    var at = only(tree, role)
    check(at >= 0 && runner.ui.ctx.accessibility_action(tree.nodes[at].id, action, data_kind, text, 0.0), 'act on the only node of its role')
    frame(runner)
    frame(runner)
}

fn widgets_describe_their_role_name_and_state() {
    var f = form_t{name: '张三', agree: true, volume: 4.0}
    var runner = form(&f)
    var tree = runner.ui.accessibility()
    var root = tree.find(tree.root)
    check(root >= 0 && tree.nodes[root].role == core.ACCESS_ROLE_WINDOW && tree.nodes[root].children.len() > 0, 'root window has children')
    var h = only(tree, core.ACCESS_ROLE_HEADING)
    check(h >= 0 && tree.nodes[h].label == '设置', 'heading named')
    var l = only(tree, core.ACCESS_ROLE_LABEL)
    check(l >= 0 && tree.nodes[l].value == '说明文字', 'text value')
    var t = only(tree, core.ACCESS_ROLE_TEXT_INPUT)
    check(t >= 0 && tree.nodes[t].value == '张三' && tree.nodes[t].placeholder == '名字', 'text input value')
    var b = only(tree, core.ACCESS_ROLE_BUTTON)
    check(b >= 0 && tree.nodes[b].label == '提交', 'button named')
    var c = only(tree, core.ACCESS_ROLE_CHECK_BOX)
    check(c >= 0 && tree.nodes[c].label == '同意条款' && tree.nodes[c].has_toggled && tree.nodes[c].toggled, 'checkbox named and toggled')
    var s = only(tree, core.ACCESS_ROLE_SLIDER)
    check(s >= 0 && tree.nodes[s].numeric_value == 4.0 && tree.nodes[s].numeric_min == 0.0 && tree.nodes[s].numeric_max == 10.0, 'slider value and range')
    check(tree.nodes[b].bounds.w > 0.0, 'button has bounds')
    check(tree_valid(tree), 'form tree valid')
}

fn text_inside_a_widget_is_not_listed_twice() {
    var f = form_t{}
    var runner = form(&f)
    var tree = runner.ui.accessibility()
    var l = only(tree, core.ACCESS_ROLE_LABEL)
    check(count_role(tree, core.ACCESS_ROLE_LABEL) == 1 && l >= 0 && tree.nodes[l].value == '说明文字', 'only the text is a label')
}

fn assistive_actions_click_set_values_and_step_sliders() {
    var f = form_t{}
    var runner = form(&f)
    act(&runner, core.ACCESS_ROLE_BUTTON, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '')
    check(f.clicks == 1, 'assistive click on the button')
    act(&runner, core.ACCESS_ROLE_CHECK_BOX, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '')
    check(f.agree, 'assistive click toggles the checkbox')
    act(&runner, core.ACCESS_ROLE_TEXT_INPUT, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, '李四')
    check(f.name == '李四', 'assistive set value')
    act(&runner, core.ACCESS_ROLE_SLIDER, core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '')
    act(&runner, core.ACCESS_ROLE_SLIDER, core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '')
    check(f.volume == 2.0, 'two increments step the slider')
    act(&runner, core.ACCESS_ROLE_SLIDER, core.ACCESS_ACTION_DECREMENT, core.ACCESS_DATA_NONE, '')
    check(f.volume == 1.0, 'a decrement steps back')
    act(&runner, core.ACCESS_ROLE_BUTTON, core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '')
    var tree = runner.ui.accessibility()
    var b = only(tree, core.ACCESS_ROLE_BUTTON)
    check(b >= 0 && tree.focus == tree.nodes[b].id, 'assistive focus on the button')
}

fn read_only_inputs_only_advertise_and_accept_focus() {
    var f = form_t{name: 'original', read_only: true}
    var runner = form(&f)
    var tree = runner.ui.accessibility()
    var t = only(tree, core.ACCESS_ROLE_TEXT_INPUT)
    check(t >= 0 && tree.nodes[t].read_only && tree.nodes[t].action_mask == (core.ACCESS_ACTION_FOCUS as u32), 'read-only input advertises focus only')
    check(!runner.ui.ctx.accessibility_action(tree.nodes[t].id, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, 'replacement', 0.0), 'read-only input rejects set value')
    frame(&runner)
    check(f.name == 'original', 'read-only value kept')
}

// ---- Images ----

pub type images_t = struct {
    core.bitmap_t bitmap
}

fn images_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<images_t>
    ui.image_place(ui.image(s.bitmap))
    ui.image_place(ui.image(s.bitmap).alt('头像'))
}

fn images_are_named_by_their_alt_text() {
    var px = vec<u8>.alloc(&ac.heap, 0x80 as u8, 64)
    var s = images_t{bitmap: core.bitmap_from_rgba(4, 4, &px[0] as anyptr, 64).bitmap}
    var app = core.app_runner_app_new(&s as anyptr, images_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 300.0 as f32, 200.0 as f32)
    runner.start()
    frame(&runner)
    var tree = runner.ui.accessibility()
    var i = only(tree, core.ACCESS_ROLE_IMAGE)
    check(i >= 0 && tree.nodes[i].has_label && tree.nodes[i].label == '头像', 'only the image with alt text is listed')
}

// ---- Duplicate keys ----

string g_dup_name = ''
string g_dup_text = ''

fn dup_body(ptr<core.ui_core_t> ui) {
    ui.button_place(ui.button(g_dup_name))
    var text = g_dup_text
    field(ui, '', g_dup_name, &text, false)
}

fn duplicates_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    ui.container_begin(ui.column().gap(8.0 as f32))
    g_dup_name = 'Ada'
    ui.key_str('Ada', dup_body)
    ui.key_str('Ada', dup_body)
    g_dup_name = 'Grace'
    ui.key_str('Grace', dup_body)
    ui.container_end()
}

fn duplicate_keys_keep_the_tree_valid() {
    var s = 0
    var app = core.app_runner_app_new(&s as anyptr, duplicates_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 300.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    frame(&runner)
    var tree = runner.ui.accessibility()
    check(count_role(tree, core.ACCESS_ROLE_BUTTON) == 2, 'a repeated key lists its button once')
    check(tree_valid(tree), 'tree with duplicate keys valid')
}

// ---- A widget described as a button speaks for the input inside ----

fn card_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var described = ui.ctx.access.len()
    var first = ui.tree.nodes.len()
    var id = ui.container_begin(ui.column().p(8.0 as f32))
    var text = ''
    field(ui, '', 'Name', &text, false)
    ui.container_end()
    var e = core.access_element_t{has_role: true, role: core.ACCESS_ROLE_BUTTON, has_label: true, label: ui.push_text('Card')}
    ui.describe_element(id, described, first, e)
}

fn focus_on_a_control_the_tree_leaves_out_falls_on_the_window() {
    var s = 0
    var app = core.app_runner_app_new(&s as anyptr, card_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 300.0 as f32, 200.0 as f32)
    runner.start()
    frame(&runner)
    runner.push_key_down(core.KEY_TAB)
    frame(&runner)
    runner.push_key_up(core.KEY_TAB)
    frame(&runner)
    var tree = runner.ui.accessibility()
    check(runner.ui.ctx.focus.focus_set, 'Tab focuses the input inside the card')
    check(count_role(tree, core.ACCESS_ROLE_TEXT_INPUT) == 0, 'input inside a button-described widget not listed')
    var card = by_label(tree, 'Card')
    check(card >= 0 && tree.nodes[card].role == core.ACCESS_ROLE_BUTTON, 'card listed as a button')
    check(tree.focus == tree.root, 'focus falls on the window')
    check(tree_valid(tree), 'card tree valid')
}

// ---- Pairs of controls for requests queued before one frame ----

pub type pair_t = struct {
    f64 slider0
    f64 slider1
    string text0
    string text1
    int clicks0
    int clicks1
}

fn pair_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<pair_t>
    ui.container_begin(ui.column().gap(8.0 as f32))
    var described = ui.ctx.access.len()
    var first = ui.tree.nodes.len()
    var s0 = ui.slider_place(ui.slider(p.slider0, 0.0, 10.0, false).step(1.0))
    p.slider0 = s0.value
    aria_label(ui, s0.response.id, described, first, 'Slider 0')
    described = ui.ctx.access.len()
    first = ui.tree.nodes.len()
    var s1 = ui.slider_place(ui.slider(p.slider1, 0.0, 10.0, false).step(1.0))
    p.slider1 = s1.value
    aria_label(ui, s1.response.id, described, first, 'Slider 1')
    var t0 = p.text0
    field(ui, 'Text 0', '', &t0, false)
    p.text0 = t0
    var t1 = p.text1
    field(ui, 'Text 1', '', &t1, false)
    p.text1 = t1
    if ui.button_place(ui.button('Button 0')).clicked { p.clicks0 += 1 }
    if ui.button_place(ui.button('Button 1')).clicked { p.clicks1 += 1 }
    ui.container_end()
}

fn pair(ptr<pair_t> p):core.app_runner_t {
    *p = pair_t{slider0: 2.0, slider1: 6.0, text0: 'old 0', text1: 'old 1'}
    var app = core.app_runner_app_new(p as anyptr, pair_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 320.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

// Sends `action` to the node labeled `label`.
fn request(ptr<core.app_runner_t> runner, string label, int action, int data_kind, string text) {
    var tree = runner.ui.accessibility()
    var at = by_label(tree, label)
    check(at >= 0 && runner.ui.ctx.accessibility_action(tree.nodes[at].id, action, data_kind, text, 0.0), label)
}

fn focused_label(ptr<core.app_runner_t> runner):string {
    var tree = runner.ui.accessibility()
    var at = tree.find(tree.focus)
    if at < 0 || !tree.nodes[at].has_label { return '' }
    return tree.nodes[at].label
}

fn requests_queued_before_a_frame_each_reach_their_target() {
    var p = pair_t{}
    var runner = pair(&p)
    request(&runner, 'Slider 0', core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '')
    request(&runner, 'Slider 1', core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '')
    request(&runner, 'Text 0', core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, 'new 0')
    request(&runner, 'Text 1', core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, 'new 1')
    request(&runner, 'Button 0', core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '')
    request(&runner, 'Button 1', core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '')
    // Six requests, one per pass: they may take a second frame.
    check(frame(&runner).repaint, 'requests left over ask for another frame')
    frame(&runner)
    check(p.slider0 == 3.0 && p.slider1 == 7.0, 'both sliders stepped')
    check(p.text0 == 'new 0' && p.text1 == 'new 1', 'both fields set')
    check(p.clicks0 == 1 && p.clicks1 == 1, 'both buttons clicked')
}

fn a_step_then_a_focus_elsewhere_steps_the_first_control() {
    var p = pair_t{}
    var runner = pair(&p)
    request(&runner, 'Slider 0', core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '')
    request(&runner, 'Text 1', core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '')
    frame(&runner)
    check(p.slider0 == 3.0 && p.slider1 == 6.0, 'the first slider stepped')
    check(focused_label(&runner) == 'Text 1', 'focus moved to Text 1')
}

fn requests_beyond_a_frame_carry_over_in_order() {
    var p = pair_t{}
    var runner = pair(&p)
    var i = 0
    for i < 4 {
        request(&runner, 'Slider 0', core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '')
        request(&runner, 'Slider 1', core.ACCESS_ACTION_DECREMENT, core.ACCESS_DATA_NONE, '')
        i += 1
    }
    var frames = 0
    for frames < 20 && frame(&runner).repaint {
        frames += 1
    }
    check(p.slider0 == 6.0 && p.slider1 == 2.0, 'eight steps over frames')
    check(focused_label(&runner) == 'Slider 1', 'the last step focused Slider 1')
}

fn typed_text_reaches_the_focused_field_before_a_request_moves_focus() {
    var p = pair_t{}
    var runner = pair(&p)
    request(&runner, 'Text 0', core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '')
    frame(&runner)
    check(focused_label(&runner) == 'Text 0', 'Text 0 focused')
    runner.push_text_input('!')
    request(&runner, 'Text 1', core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '')
    frame(&runner)
    check(p.text0 == 'old 0!' && p.text1 == 'old 1', 'typed text reached Text 0')
    check(focused_label(&runner) == 'Text 1', 'then focus moved to Text 1')
}

fn a_pointer_click_and_a_requested_click_in_one_frame_both_count() {
    var p = pair_t{}
    var runner = pair(&p)
    var tree = runner.ui.accessibility()
    var b0 = by_label(tree, 'Button 0')
    var bounds = tree.nodes[b0].bounds
    var x = bounds.x + bounds.w / (2.0 as f32)
    var y = bounds.y + bounds.h / (2.0 as f32)
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(&runner)
    request(&runner, 'Button 1', core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '')
    runner.push_pointer_up(x, y)
    frame(&runner)
    check(p.clicks0 == 1 && p.clicks1 == 1, 'pointer and requested clicks both count')
}

fn main() {
    widgets_describe_their_role_name_and_state()
    text_inside_a_widget_is_not_listed_twice()
    assistive_actions_click_set_values_and_step_sliders()
    read_only_inputs_only_advertise_and_accept_focus()
    images_are_named_by_their_alt_text()
    duplicate_keys_keep_the_tree_valid()
    focus_on_a_control_the_tree_leaves_out_falls_on_the_window()
    requests_queued_before_a_frame_each_reach_their_target()
    a_step_then_a_focus_elsewhere_steps_the_first_control()
    requests_beyond_a_frame_carry_over_in_order()
    typed_text_reaches_the_focused_field_before_a_request_moves_focus()
    a_pointer_click_and_a_requested_click_in_one_frame_both_count()
    println('access tests:', g_pass, 'passed,', g_fail, 'failed')
}
