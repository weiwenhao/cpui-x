import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn access_node_by_id(core.access_tree_t tree, u64 id):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].id == id { return i }
        i += 1
    }
    return -1
}

fn access_tree_has_child(core.access_tree_t tree, u64 parent_id, u64 child_id):bool {
    var pi = access_node_by_id(tree, parent_id)
    if pi < 0 { return false }
    var i = 0
    for i < tree.nodes[pi].children.len() {
        if tree.nodes[pi].children[i] == child_id { return true }
        i += 1
    }
    return false
}

fn access_model_test() {
    var a = core.access_new(10, 3, core.ACCESS_ROLE_BUTTON)
    check(a.id == 10 && a.node == 3 && a.role == core.ACCESS_ROLE_BUTTON && !a.disabled && !a.has_owner, 'access defaults')
    check(a.is_of(10) && !a.is_of(11), 'access is_of own id')
    a.has_owner = true
    a.owner = 99
    check(a.is_of(10) && a.is_of(99) && !a.is_of(11), 'access is_of own id and owner alias')
    check(core.access_speaks_for_children(core.ACCESS_ROLE_BUTTON), 'button speaks for children')
    check(core.access_speaks_for_children(core.ACCESS_ROLE_LABEL) && core.access_speaks_for_children(core.ACCESS_ROLE_ALERT), 'badge/alert speak')
    check(core.access_speaks_for_children(core.ACCESS_ROLE_LINK) && !core.access_speaks_for_children(core.ACCESS_ROLE_ROW) && !core.access_speaks_for_children(core.ACCESS_ROLE_WINDOW), 'link speaks, row/window do not')

    u32 want_click_focus = (core.ACCESS_ACTION_CLICK | core.ACCESS_ACTION_FOCUS) as u32
    check(core.access_role_actions(core.ACCESS_ROLE_BUTTON) == want_click_focus, 'button click+focus')
    check(core.access_role_actions(core.ACCESS_ROLE_ROW) == (core.ACCESS_ACTION_CLICK as u32), 'row click only')
    check(core.access_role_actions(core.ACCESS_ROLE_TABLE) == (core.ACCESS_ACTION_FOCUS as u32), 'table focus only')
    check(core.access_role_actions(core.ACCESS_ROLE_TEXT_INPUT) == ((core.ACCESS_ACTION_FOCUS | core.ACCESS_ACTION_SET_VALUE) as u32), 'text input focus+setvalue')
    check(core.access_role_actions(core.ACCESS_ROLE_SLIDER) == ((core.ACCESS_ACTION_FOCUS | core.ACCESS_ACTION_INCREMENT | core.ACCESS_ACTION_DECREMENT) as u32), 'slider focus+steps')
    check(core.access_role_actions(core.ACCESS_ROLE_SPIN_BUTTON) == ((core.ACCESS_ACTION_FOCUS | core.ACCESS_ACTION_SET_VALUE | core.ACCESS_ACTION_INCREMENT | core.ACCESS_ACTION_DECREMENT) as u32), 'spin button all actions')
    check(core.access_role_actions(core.ACCESS_ROLE_TAB_LIST) == (core.ACCESS_ACTION_FOCUS as u32) && core.access_role_actions(core.ACCESS_ROLE_SPLITTER) == (core.ACCESS_ACTION_FOCUS as u32), 'tablist/splitter focus only')
    check(core.access_role_actions(core.ACCESS_ROLE_WINDOW) == 0 && core.access_role_actions(core.ACCESS_ROLE_LABEL) == 0, 'static roles have no actions')

    var b = core.access_new(1, 0, core.ACCESS_ROLE_BUTTON)
    check(b.supports_action(core.ACCESS_ACTION_CLICK) && b.supports_action(core.ACCESS_ACTION_FOCUS) && !b.supports_action(core.ACCESS_ACTION_SET_VALUE), 'button supports click/focus')
    b.disabled = true
    check(b.action_mask() == 0 && !b.supports_action(core.ACCESS_ACTION_CLICK) && !b.supports_action(core.ACCESS_ACTION_FOCUS), 'disabled removes all actions')
    b.focus_only = true
    check(b.action_mask() == (core.ACCESS_ACTION_FOCUS as u32) && b.supports_action(core.ACCESS_ACTION_FOCUS) && !b.supports_action(core.ACCESS_ACTION_CLICK), 'disabled focus-only keeps focus')
    var ti = core.access_new(2, 0, core.ACCESS_ROLE_TEXT_INPUT)
    ti.read_only = true
    check(ti.action_mask() == (core.ACCESS_ACTION_FOCUS as u32) && !ti.supports_action(core.ACCESS_ACTION_SET_VALUE), 'read-only removes setvalue')
    var sp = core.access_new(3, 0, core.ACCESS_ROLE_SPIN_BUTTON)
    sp.read_only = true
    check(sp.supports_action(core.ACCESS_ACTION_INCREMENT) && sp.supports_action(core.ACCESS_ACTION_DECREMENT) && !sp.supports_action(core.ACCESS_ACTION_SET_VALUE), 'read-only spin keeps steps')
    check(core.access_action_bit(core.ACCESS_ACTION_INCREMENT) == 8 && core.access_action_bit(99) == 0, 'action bits and unknown action')

    check(core.access_format_f64(42.0) == '42', 'format_f64 integer')
    check(core.access_format_f64(12.5) == '12.5', 'format_f64 fraction')
    check(core.access_format_f64(-0.25) == '-0.25', 'format_f64 negative fraction')
    check(core.access_format_f64(1.2345678901234567) == '1.2345678901234567', 'format_f64 shortest precise fraction')
    check(core.access_format_f64(1e23) == '99999999999999991611392', 'format_f64 integer uses fixed .0 exact digits')
    check(core.access_format_f64(1.0 / 0.0) == '' && core.access_format_f64(0.0 / 0.0) == '', 'format_f64 rejects non-finite')
    check(core.access_text_slice('abcdef', 2, 4) == 'cd' && core.access_text_slice('abc', 5, 9) == '', 'text slice')

    // CPUI Shortcut Display (apple / non-apple) and Access.shortcut struct.
    var cmd_s = core.shortcut_t{mods: core.mods_t{cmd: true}, key: core.keycode_char(115)}
    check(core.access_shortcut_string(cmd_s, true) == '⌘S', 'shortcut display apple command')
    check(core.access_shortcut_string(cmd_s, false) == 'Cmd+S', 'shortcut display non-apple command')
    var ctrl_shift = core.shortcut_t{mods: core.mods_t{ctrl: true, shift: true}, key: core.keycode_char(83)}
    check(core.access_shortcut_string(ctrl_shift, true) == '⌃⇧S', 'shortcut display apple ctrl+shift')
    check(core.access_shortcut_string(ctrl_shift, false) == 'Ctrl+Shift+S', 'shortcut display non-apple ctrl+shift')
    var enter = core.shortcut_t{key: core.keycode_named(core.KEY_ENTER)}
    check(core.access_shortcut_string(enter, true) == '↩' && core.access_shortcut_string(enter, false) == 'Enter', 'shortcut named key labels')
    var esc = core.shortcut_t{mods: core.mods_t{alt: true}, key: core.keycode_named(core.KEY_ESCAPE)}
    check(core.access_shortcut_string(esc, true) == '⌥⎋' && core.access_shortcut_string(esc, false) == 'Alt+Esc', 'shortcut escape/alt labels')
    // Access.shortcut formats for the platform when the tree is built.
    var ui = core.ui_core_new(core.theme_light(true))
    ui.is_apple = true
    ui.begin_frame(0.0)
    ui.begin_build(100.0 as f32, 40.0 as f32)
    var kn = access_leaf(&ui, 20.0 as f32, 10.0 as f32)
    var klabel = ui.push_text('S')
    var kbtn = ui.describe(77, kn, core.ACCESS_ROLE_BUTTON)
    kbtn.label = klabel
    kbtn.set_shortcut(cmd_s)
    check(ui.end_build(), 'shortcut frame build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    var ktree = ui.accessibility()
    var ki = ktree.find(77)
    check(ki >= 0 && ktree.nodes[ki].has_keyboard_shortcut && ktree.nodes[ki].keyboard_shortcut == '⌘S', 'tree formats Shortcut struct keyboard shortcut')
}

fn access_leaf(ptr<core.ui_core_t> ui, f32 w, f32 h):u32 {
    return ui.leaf(core.style_default().w_px(w).h_px(h), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
}

// One record per leaf, described as Ui::describe does while the frame is declared.
fn access_label(ptr<core.ui_core_t> ui, u64 id, int role, string label):u32 {
    var node = access_leaf(ui, 20.0 as f32, 10.0 as f32)
    var range = ui.push_text(label)
    var a = ui.describe(id, node, role)
    a.label = range
    return node
}

fn access_tree_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(200.0 as f32, 400.0 as f32)
    var n1 = access_leaf(&ui, 100.0 as f32, 50.0 as f32)
    var hello = ui.push_text('Hello')
    var root_label = ui.describe(1, n1, core.ACCESS_ROLE_LABEL)
    root_label.label = hello
    // A button and the label inside it: parents are recorded after their children.
    var n2 = ui.open(core.style_default().w_px(40.0 as f32).h_px(20.0 as f32), core.ui_core_content_box())
    access_label(&ui, 11, core.ACCESS_ROLE_LABEL, 'Click')
    ui.tree.close()
    var click = ui.push_text('Click')
    var button = ui.describe(10, n2, core.ACCESS_ROLE_BUTTON)
    button.label = click
    access_label(&ui, 12, core.ACCESS_ROLE_LABEL, '   ')
    access_label(&ui, 13, core.ACCESS_ROLE_LABEL, 'Dup')
    access_label(&ui, 13, core.ACCESS_ROLE_LABEL, 'Dup2')
    var n7 = access_label(&ui, 14, core.ACCESS_ROLE_LINK, 'Go')
    ui.ctx.access[ui.ctx.access.len() - 1].own_rect = true
    var n8 = access_label(&ui, 15, core.ACCESS_ROLE_LINK, 'Go2')
    ui.ctx.access[ui.ctx.access.len() - 1].own_rect = true
    var n9 = access_leaf(&ui, 20.0 as f32, 10.0 as f32)
    var tip = ui.push_text('Hello')
    var input = ui.describe(16, n9, core.ACCESS_ROLE_TEXT_INPUT)
    input.tooltip = tip
    input.placeholder = tip
    input.set_shortcut(core.shortcut_t{mods: core.mods_t{ctrl: true}, key: core.keycode_char(115)})
    input.required = true
    input.invalid = true
    input.set_numeric_step(5.0, 0.0, 10.0, 1.0)
    access_label(&ui, 17, core.ACCESS_ROLE_BUTTON, 'Hello')
    var badtip = ui.push_text('Hello')
    ui.ctx.access[ui.ctx.access.len() - 1].tooltip = badtip
    var n11 = access_label(&ui, 20, core.ACCESS_ROLE_BUTTON, 'Click')
    check(ui.end_build(), 'tree frame build')
    check(ui.layout_and_publish(1.0 as f32), 'tree frame layout')
    ui.end_frame()
    // A link inside text has a rect only where the text shows it.
    ui.ctx.set_widget_rect(15, r.rect_new(30.0, 0.0, 10.0, 10.0), r.rect_new(30.0, 0.0, 10.0, 10.0))

    var tree = ui.accessibility()
    check(tree.nodes.len() == 8, 'tree drops hidden nodes and appends root')
    var last = tree.nodes[tree.nodes.len() - 1]
    check(last.id == core.access_root_id() && last.role == core.ACCESS_ROLE_WINDOW && last.children.len() == 7, 'root window holds top children')
    check(tree.root == core.access_root_id() && tree.toolkit_name == 'CPUI' && tree.toolkit_version == core.ACCESS_TOOLKIT_VERSION && tree.scale == 1.0, 'tree metadata')
    var ri = tree.find(1)
    check(ri >= 0 && tree.nodes[ri].has_label && tree.nodes[ri].label == 'Hello', 'root label text resolved')
    check(tree.nodes[ri].bounds.w == 100.0 && tree.nodes[ri].bounds.h == 50.0, 'node bounds from node rect')
    var bi = tree.find(10)
    var n2r = ui.tree.nodes[n2 as int].rect
    check(bi >= 0 && tree.nodes[bi].bounds.y == n2r.y && tree.nodes[bi].bounds.w == 40.0, 'button bounds')
    check(tree.nodes[bi].action_mask == ((core.ACCESS_ACTION_CLICK | core.ACCESS_ACTION_FOCUS) as u32), 'button node actions')
    check(tree.find(11) < 0, 'label inside text-speaking button hidden')
    check(tree.find(12) < 0, 'empty label hidden')
    check(tree.find(13) >= 0 && tree.nodes[tree.find(13)].label == 'Dup', 'duplicate id keeps first')
    check(tree.find(14) < 0, 'cut own-rect link hidden')
    var li = tree.find(15)
    check(li >= 0 && tree.nodes[li].label == 'Go2' && tree.nodes[li].bounds.x == 30.0 && tree.nodes[li].bounds.w == 10.0, 'own rect overrides node rect')
    check(access_tree_has_child(tree, core.access_root_id(), 15) && access_tree_has_child(tree, core.access_root_id(), 13), 'top children attached')
    var ti = tree.find(16)
    check(ti >= 0 && tree.nodes[ti].has_value && tree.nodes[ti].value == '' && tree.nodes[ti].has_placeholder && tree.nodes[ti].placeholder == 'Hello', 'editable empty value and placeholder')
    check(tree.nodes[ti].has_description && tree.nodes[ti].description == 'Hello', 'tooltip fallback description')
    check(tree.nodes[ti].has_keyboard_shortcut && tree.nodes[ti].keyboard_shortcut == 'Ctrl+S', 'shortcut formatted')
    check(tree.nodes[ti].invalid && tree.nodes[ti].required && tree.nodes[ti].has_numeric && tree.nodes[ti].numeric_value == 5.0 && tree.nodes[ti].numeric_step == 1.0, 'invalid/required/numeric props')
    var badi = tree.find(17)
    check(badi >= 0 && !tree.nodes[badi].has_description, 'tooltip equal to label omitted')

    // Focus appears only when its record is shown; otherwise root.
    ui.ctx.focus.focus_set = true
    ui.ctx.focus.focus = 11
    var ft = ui.accessibility()
    check(ft.focus == core.access_root_id(), 'hidden focus falls back to root')
    ui.ctx.focus.focus = 10
    ft = ui.accessibility()
    check(ft.focus == 10, 'shown focus kept')
    ui.ctx.focus.focus_set = false

    // Modal layer floor hides background records; modal node still shown.
    ui.ctx.layers[n11 as int] = 2
    ui.ctx.set_modal(n11)
    var mt = ui.accessibility()
    check(mt.find(10) < 0 && mt.find(20) >= 0, 'modal floor hides background, keeps modal')
    check(mt.nodes.len() == 2 && mt.nodes[1].children.len() == 1 && mt.nodes[1].children[0] == 20, 'modal tree has only modal and root')
    ui.ctx.clear_modal()
    var at = ui.accessibility()
    check(at.find(10) >= 0 && at.find(20) >= 0, 'clear modal shows background again')
    check(n7 != n8, 'distinct link nodes')
}

fn access_requests_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(200.0 as f32, 200.0 as f32)
    access_label(&ui, 10, core.ACCESS_ROLE_BUTTON, 'Run')
    access_label(&ui, 20, core.ACCESS_ROLE_TEXT_INPUT, 'Name')
    access_label(&ui, 30, core.ACCESS_ROLE_SPIN_BUTTON, 'Amount')
    ui.ctx.access[ui.ctx.access.len() - 1].numeric_value = 12.5
    access_label(&ui, 40, core.ACCESS_ROLE_SLIDER, 'Volume')
    access_label(&ui, 50, core.ACCESS_ROLE_LABEL, '')
    var n5 = access_leaf(&ui, 10.0 as f32, 10.0 as f32)
    check(ui.end_build(), 'requests frame build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    var ctx = &ui.ctx

    check(!ctx.accessibility_action(50, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'label has no click action')
    check(!ctx.accessibility_action(10, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, 'x', 0.0), 'button rejects set value')
    check(!ctx.accessibility_action(99, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'unknown target rejected')
    check(!ctx.access_requests_pending(), 'rejected action not queued')
    check(ctx.accessibility_action(10, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'button click accepted')
    check(ctx.access_requests.len() == 1 && ctx.access_requests[0].kind == core.ACCESS_REQUEST_CLICK && ctx.access_requests[0].id == 10, 'click queued')
    ctx.input.push_text('x')
    check(!ctx.apply_access_request() && ctx.access_requests_pending(), 'typed text goes before an access request')
    ctx.input.clear_text()
    ctx.has_clicked = true
    check(!ctx.apply_access_request() && ctx.access_requests_pending(), 'a pointer click goes before an access request')
    ctx.has_clicked = false
    check(ctx.apply_access_request() && ctx.has_clicked && ctx.clicked == 10 && ctx.clicks == 1, 'click applied')
    ctx.has_clicked = false
    check(!ctx.access_requests_pending() && ctx.access_requests.len() == 0, 'queue drained')

    check(ctx.accessibility_action(20, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, 'hello', 0.0), 'text input set value accepted')
    check(ctx.apply_access_request() && ctx.has_access_value && ctx.access_value == 'hello' && ctx.access_value_id == 20, 'set value applied')
    var other = ctx.take_access_value(30)
    check(!other[0] && ctx.has_access_value, 'another widget does not take the value')
    var took = ctx.take_access_value(20)
    check(took[0] && took[1] == 'hello' && !ctx.has_access_value, 'value taken once')
    check(!ctx.take_access_value(20)[0], 'value gone after take')

    check(ctx.accessibility_action(30, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_NUMERIC, '', 12.5), 'spin numeric set value accepted')
    check(ctx.apply_access_request() && ctx.access_value == '12.5', 'spin numeric value formatted')
    check(!ctx.accessibility_action(20, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_NUMERIC, '', 12.5), 'non-spin rejects numeric data')
    check(!ctx.accessibility_action(30, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_NUMERIC, '', 1.0 / 0.0), 'spin rejects non-finite numeric')
    ctx.has_access_value = false

    check(ctx.accessibility_action(40, core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '', 0.0), 'slider increment accepted')
    var last = ctx.access_requests[ctx.access_requests.len() - 1]
    check(last.kind == core.ACCESS_REQUEST_STEP && last.key == core.KEY_UP && core.access_request_action(last) == core.ACCESS_ACTION_INCREMENT, 'increment maps to Up')
    check(ctx.apply_access_request() && ctx.focus.focus_set && ctx.focus.focus == 40 && ctx.input.keys.len() == 1 && ctx.input.keys[0] == core.KEY_UP, 'increment focuses and presses Up')
    ctx.input.end_frame()
    check(ctx.accessibility_action(40, core.ACCESS_ACTION_DECREMENT, core.ACCESS_DATA_NONE, '', 0.0), 'slider decrement accepted')
    check(ctx.apply_access_request() && ctx.input.keys.len() == 1 && ctx.input.keys[0] == core.KEY_DOWN, 'decrement presses Down')
    ctx.input.end_frame()

    // Focus request -> assistive focus; validation uses the current modal floor.
    check(ctx.accessibility_action(10, core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '', 0.0), 'focus accepted')
    check(ctx.apply_access_request() && ctx.has_assistive_focus && ctx.assistive_focus == 10, 'focus request sets assistive focus')
    ctx.focus.focus_visible = false
    ctx.has_entry_focus = true
    var af = ctx.apply_assistive_focus()
    check(af[0] && af[1] == 10 && ctx.focus.focus == 10 && ctx.focus.focus_visible && ctx.focus.reveal_focus && ctx.focus.settle && !ctx.has_entry_focus && !ctx.has_assistive_focus, 'apply_assistive_focus validates and reveals')
    check(!ctx.apply_assistive_focus()[0], 'assistive focus consumed once')

    // A request whose target is hidden behind a modal is dropped when its turn comes.
    check(ctx.accessibility_action(20, core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '', 0.0), 'queue focus before modal floor')
    ctx.layers[n5 as int] = 2
    ctx.set_modal(n5)
    check(ctx.modal_floor() == 2, 'modal floor follows modal node layer')
    check(!ctx.accessibility_action(20, core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '', 0.0), 'a target behind a modal rejects actions')
    check(!ctx.apply_access_request() && !ctx.access_requests_pending(), 'hidden target request dropped')
    ctx.clear_modal()
}

fn access_unicode_trim_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(100.0 as f32, 100.0 as f32)
    access_label(&ui, 1, core.ACCESS_ROLE_LABEL, '　')
    access_label(&ui, 2, core.ACCESS_ROLE_LABEL, ' ')
    access_label(&ui, 3, core.ACCESS_ROLE_LABEL, '　Hi')
    var n4 = access_leaf(&ui, 10.0 as f32, 10.0 as f32)
    var heading = ui.push_text(' ')
    var h = ui.describe(4, n4, core.ACCESS_ROLE_HEADING)
    h.value = heading
    check(ui.end_build(), 'trim frame build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    var tree = ui.accessibility()
    check(tree.find(1) < 0, 'unicode ideographic space label hidden')
    check(tree.find(2) < 0, 'unicode no-break space label hidden')
    check(tree.find(3) >= 0, 'unicode whitespace plus text label kept')
    check(tree.find(4) < 0, 'blank heading hidden')
}

// ---- Rich model tests ----

fn main() {
    access_model_test()
    access_tree_test()
    access_requests_test()
    access_unicode_trim_test()
    println('access_rich tests:', g_pass, 'passed,', g_fail, 'failed')
}
