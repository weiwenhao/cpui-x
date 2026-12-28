import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn find_tree_id(core.access_tree_t tree, u64 id):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].id == id { return i }
        i += 1
    }
    return -1
}

fn find_tree_role(core.access_tree_t tree, int role):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { return i }
        i += 1
    }
    return -1
}

fn find_tree_label(core.access_tree_t tree, string label):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].has_label && tree.nodes[i].label == label { return i }
        i += 1
    }
    return -1
}

fn find_tree_value(core.access_tree_t tree, string value):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].has_value && tree.nodes[i].value == value { return i }
        i += 1
    }
    return -1
}

fn access_tree_from_builders_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(320.0 as f32, 240.0 as f32)
    var br = ui.button_place(ui.button('Save'))
    var cr = ui.checkbox_place(ui.checkbox(true, 'Accept terms'))
    var crid = cr.response.id
    var sr = ui.switch_place(ui.switch(false, 'Dark mode'))
    var srid = sr.response.id
    var txt = ui.text('Hello world')
    ui.text_place(txt)
    var head = ui.heading('Settings')
    ui.text_place(head)
    ui.text_place(ui.text(''))
    check(ui.end_build(), 'build ends cleanly')
    check(ui.layout_and_publish(1.0 as f32), 'layout and publish')
    ui.end_frame()

    var tree = ui.accessibility()
    check(tree.toolkit_name == 'CPUI' && tree.toolkit_version == core.ACCESS_TOOLKIT_VERSION, 'tree metadata')
    var root = tree.find(tree.root)
    check(root == tree.nodes.len() - 1 && tree.nodes[root].role == core.ACCESS_ROLE_WINDOW && tree.nodes[root].children.len() == 5, 'window lists the five widgets')
    var bidx = find_tree_id(tree, br.id)
    check(bidx >= 0 && tree.nodes[bidx].role == core.ACCESS_ROLE_BUTTON && tree.nodes[bidx].label == 'Save', 'button described with its label')
    check(tree.nodes[bidx].action_mask == ((core.ACCESS_ACTION_CLICK | core.ACCESS_ACTION_FOCUS) as u32), 'button actions')
    var cidx = find_tree_id(tree, crid)
    check(cidx >= 0 && tree.nodes[cidx].role == core.ACCESS_ROLE_CHECK_BOX && tree.nodes[cidx].label == 'Accept terms', 'checkbox described with its label')
    check(tree.nodes[cidx].has_toggled && tree.nodes[cidx].toggled && !tree.nodes[cidx].mixed, 'checkbox toggled')
    var sidx = find_tree_id(tree, srid)
    check(sidx >= 0 && tree.nodes[sidx].role == core.ACCESS_ROLE_SWITCH && tree.nodes[sidx].label == 'Dark mode', 'switch described with its label')
    check(tree.nodes[sidx].has_toggled && !tree.nodes[sidx].toggled, 'switch state')
    check(find_tree_label(tree, 'Accept terms') == cidx, 'checkbox text listed once')
    var lidx = find_tree_value(tree, 'Hello world')
    check(lidx >= 0 && tree.nodes[lidx].role == core.ACCESS_ROLE_LABEL && !tree.nodes[lidx].has_label, 'text is a Label with its text as value')
    var hidx = find_tree_label(tree, 'Settings')
    check(hidx >= 0 && tree.nodes[hidx].role == core.ACCESS_ROLE_HEADING && !tree.nodes[hidx].has_value, 'heading names itself with its text')
    check(find_tree_role(tree, core.ACCESS_ROLE_LABEL) == lidx, 'blank text not listed')
    // Bounds come from the laid-out widget rect.
    var wr = ui.rect_of(br.id)
    check(wr[0] && tree.nodes[bidx].bounds.x == wr[1].x && tree.nodes[bidx].bounds.w == wr[1].w && wr[1].w > 0.0, 'bounds from widget rect')

    // Element settings (aria_label, aria_description, aria_role) apply to the widget's own record.
    ui.begin_frame(0.016)
    ui.begin_build(320.0 as f32, 240.0 as f32)
    var described = ui.ctx.access.len()
    var first = ui.tree.nodes.len()
    var br2 = ui.button_place(ui.button('Save').disabled(true))
    var e = core.access_element_t{has_label: true, label: ui.push_text('Save changes'), has_description: true, description: ui.push_text('Writes the file')}
    ui.describe_element(br2.id, described, first, e)
    // A widget without a record of its own (a box) gets one for its first node.
    var box_first = ui.tree.nodes.len()
    var box_described = ui.ctx.access.len()
    var box_id = ui.next_id(core.UI_KIND_CUSTOM)
    ui.leaf(core.style_default().w_px(20.0 as f32).h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.describe_element(box_id, box_described, box_first, core.access_element_t{has_label: true, label: ui.push_text('Chart'), has_range: true, range_value: 3.0, range_min: 0.0, range_max: 5.0})
    // No settings, no record.
    var plain_first = ui.tree.nodes.len()
    var plain_id = ui.next_id(core.UI_KIND_CUSTOM)
    ui.leaf(core.style_default().w_px(20.0 as f32).h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.describe_element(plain_id, ui.ctx.access.len(), plain_first, core.access_element_t{})
    check(ui.end_build(), 'element frame build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    var t2 = ui.accessibility()
    var b2 = find_tree_id(t2, br2.id)
    check(b2 >= 0 && t2.nodes[b2].label == 'Save changes' && t2.nodes[b2].has_description && t2.nodes[b2].description == 'Writes the file', 'aria label/description override')
    check(t2.nodes[b2].disabled && t2.nodes[b2].action_mask == 0, 'disabled button has no actions')
    var x2 = find_tree_id(t2, box_id)
    check(x2 >= 0 && t2.nodes[x2].role == core.ACCESS_ROLE_IMAGE && t2.nodes[x2].label == 'Chart' && t2.nodes[x2].has_numeric && t2.nodes[x2].numeric_value == 3.0 && t2.nodes[x2].numeric_max == 5.0, 'described box is an Image with a range')
    check(find_tree_id(t2, plain_id) < 0, 'plain box not listed')
}

fn dispatch_click_focus_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(200.0 as f32, 120.0 as f32)
    var br = ui.button_place(ui.button('Run'))
    var bid = br.id
    var cr = ui.checkbox_place(ui.checkbox(false, 'On'))
    var crid = cr.response.id
    check(ui.end_build(), 'frame 1 build')
    check(ui.layout_and_publish(1.0 as f32), 'frame 1 layout')
    ui.end_frame()
    ui.ctx.finish_output()
    var tree = ui.accessibility()
    check(find_tree_id(tree, bid) >= 0 && find_tree_id(tree, crid) >= 0, 'tree has button and checkbox')

    // A click requested between frames reaches the button in the next frame.
    check(ui.ctx.accessibility_action(bid, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'click accepted')
    check(ui.ctx.access_requests_pending(), 'click waits for the next frame')
    ui.begin_frame(0.02)
    check(ui.ctx.has_clicked && ui.ctx.clicked == bid && ui.ctx.clicks == 1 && !ui.ctx.access_requests_pending(), 'click applied as the frame begins')
    ui.begin_build(200.0 as f32, 120.0 as f32)
    var b2 = ui.button_place(ui.button('Run'))
    check(b2.id == bid && b2.clicked, 'button clicked in the next build')
    ui.checkbox_place(ui.checkbox(false, 'On'))
    check(ui.end_build(), 'frame 2 build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()

    // A focus request is validated after layout, then the checkbox shows focus.
    check(ui.ctx.accessibility_action(crid, core.ACCESS_ACTION_FOCUS, core.ACCESS_DATA_NONE, '', 0.0), 'focus accepted')
    ui.begin_frame(0.04)
    check(ui.ctx.has_assistive_focus && ui.ctx.assistive_focus == crid, 'focus request applied as assistive focus')
    ui.begin_build(200.0 as f32, 120.0 as f32)
    ui.button_place(ui.button('Run'))
    ui.checkbox_place(ui.checkbox(false, 'On'))
    check(ui.end_build(), 'frame 3 build')
    ui.layout_and_publish(1.0 as f32)
    check(ui.ctx.focus.focus_set && ui.ctx.focus.focus == crid && ui.ctx.focus.focus_visible && !ui.ctx.has_assistive_focus, 'assistive focus applied after layout')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.begin_frame(0.06)
    ui.begin_build(200.0 as f32, 120.0 as f32)
    ui.button_place(ui.button('Run'))
    var c2 = ui.checkbox_place(ui.checkbox(false, 'On'))
    check(c2.response.id == crid && c2.response.focused, 'checkbox focused in next build')
    check(ui.end_build(), 'frame 4 build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    check(ui.accessibility().focus == crid, 'tree focus follows')

    // Unknown ids fail.
    check(!ui.ctx.accessibility_action(999999 as u64, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'unknown target rejected')
    check(!ui.ctx.access_requests_pending(), 'nothing queued')
}

fn dispatch_slider_step_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(300.0 as f32, 100.0 as f32)
    var described = ui.ctx.access.len()
    var first = ui.tree.nodes.len()
    var slr = ui.slider_place(ui.slider(50.0, 0.0, 100.0, true).step(10.0))
    var slid = slr.response.id
    ui.describe_element(slid, described, first, core.access_element_t{has_label: true, label: ui.push_text('Volume')})
    check(slr.value == 50.0, 'slider initial state')
    check(ui.end_build(), 'slider frame build')
    check(ui.layout_and_publish(1.0 as f32), 'slider frame layout')
    ui.end_frame()
    ui.ctx.finish_output()
    var tree = ui.accessibility()
    var si = find_tree_id(tree, slid)
    check(si >= 0 && tree.nodes[si].role == core.ACCESS_ROLE_SLIDER && tree.nodes[si].label == 'Volume', 'slider role and aria label')
    check(tree.nodes[si].has_numeric && tree.nodes[si].numeric_value == 50.0 && tree.nodes[si].numeric_min == 0.0 && tree.nodes[si].numeric_max == 100.0 && tree.nodes[si].has_numeric_step && tree.nodes[si].numeric_step == 10.0, 'slider numeric properties')
    check(tree.nodes[si].action_mask == ((core.ACCESS_ACTION_FOCUS | core.ACCESS_ACTION_INCREMENT | core.ACCESS_ACTION_DECREMENT) as u32), 'slider action mask')
    check(!ui.ctx.accessibility_action(slid, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, '80', 0.0), 'slider rejects set value')

    check(ui.ctx.accessibility_action(slid, core.ACCESS_ACTION_INCREMENT, core.ACCESS_DATA_NONE, '', 0.0), 'increment accepted')
    ui.begin_frame(0.016)
    check(ui.ctx.input.keys.len() == 1 && ui.ctx.input.keys[0] == core.KEY_UP && ui.ctx.focus.focus == slid, 'increment focuses the slider and presses Up')
    ui.begin_build(300.0 as f32, 100.0 as f32)
    var slr2 = ui.slider_place(ui.slider(50.0, 0.0, 100.0, true).step(10.0))
    check(slr2.response.id == slid && slr2.response.focused && slr2.value == 60.0, 'slider step takes effect in next build')
    check(ui.end_build(), 'slider frame 2 build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
}

// A text field reduced to what Access needs: a leaf, focus, the value assistive technology
// sets (TextInput takes it from ctx.access_value) and its record.
fn field(ptr<core.ui_core_t> ui, string label, ptr<string> text, bool read_only):u64 {
    var id = ui.next_id(core.UI_KIND_INPUT)
    var set = ui.ctx.take_access_value(id)
    if set[0] && !read_only { *text = set[1] }
    ui.respond(id, true)
    var node = ui.leaf(core.style_default().w_px(80.0 as f32).h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.interactive(id, node)
    var l = ui.push_text(label)
    var v = ui.push_text(*text)
    var a = ui.describe(id, node, core.ACCESS_ROLE_TEXT_INPUT)
    a.label = l
    a.value = v
    a.read_only = read_only
    return id
}

fn dispatch_set_value_test() {
    var name = 'old'
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(200.0 as f32, 100.0 as f32)
    var id = field(&ui, 'Name', &name, false)
    check(ui.end_build(), 'value frame build')
    check(ui.layout_and_publish(1.0 as f32), 'value frame layout')
    ui.end_frame()
    ui.ctx.finish_output()
    var tree = ui.accessibility()
    var ni = find_tree_id(tree, id)
    check(ni >= 0 && tree.nodes[ni].role == core.ACCESS_ROLE_TEXT_INPUT && tree.nodes[ni].label == 'Name' && tree.nodes[ni].value == 'old', 'text input role/label/value')
    check(tree.nodes[ni].action_mask == ((core.ACCESS_ACTION_FOCUS | core.ACCESS_ACTION_SET_VALUE) as u32), 'text input actions')
    check(!ui.ctx.accessibility_action(id, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_NUMERIC, '', 1.0), 'numeric payload rejected for text input')

    check(ui.ctx.accessibility_action(id, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, 'new value', 0.0), 'set value accepted')
    ui.begin_frame(0.016)
    check(ui.ctx.has_access_value && ui.ctx.access_value_id == id && ui.ctx.access_value == 'new value', 'set value kept for the pass')
    ui.begin_build(200.0 as f32, 100.0 as f32)
    field(&ui, 'Name', &name, false)
    check(name == 'new value' && !ui.ctx.has_access_value, 'the field takes the value once')
    check(ui.end_build(), 'value frame 2 build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    var t2 = ui.accessibility()
    check(t2.nodes[find_tree_id(t2, id)].value == 'new value', 'tree shows the new value')
}

fn i18n_ui_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', 'save = Save\nfiles = { $count -> [one] One file *[other] { $count } files }\ntitle = Notes')
    tr = tr.add('zh-CN', 'save = 保存\nfiles = { $count -> [other] { $count } 个文件 }\ntitle = 笔记')
    tr = tr.add('ja-JP', 'save = 保存する\nfiles = { $count } ファイル\ntitle = ノート')
    var pref = vec<string>.alloc(&ac.heap, '', 0)
    pref.push('en-US')
    var st = core.i18n_ui_new(tr, pref, 7)
    check(st.language() == 'en-US' && st.text('save') == 'Save' && st.text_args('save', vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)) == 'Save', 'i18n_ui initial catalog')
    check(st.catalog.settled_set().len() == 1 && st.catalog.settled_set()[0] == 7, 'watcher registered and synced')
    check(st.locale().ok == 'OK' && st.i18n_ui_ok() == 'OK', 'framework locale english')
    var cnt = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    cnt.push(core.i18n_arg_number('count', 3))
    check(st.text_args('files', cnt) == '3 files', 'args lookup')

    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(240.0 as f32, 160.0 as f32)
    var b = st.i18n_ui_button(&ui, 'save')
    var br = ui.button_place(b)
    var t = st.i18n_ui_text(&ui, 'title')
    var trr = ui.text_place(t)
    var h = st.i18n_ui_heading(&ui, 'save')
    var hr = ui.text_place(h)
    check(ui.end_build(), 'localized frame build')
    check(ui.layout_and_publish(1.0 as f32), 'localized frame layout')
    ui.end_frame()
    ui.ctx.finish_output()
    var ls = ui.text_slice(b.text)
    check(ls == 'Save', 'localized button contains Save')
    var ts = ui.text_slice(t.spec.text)
    check(ts == 'Notes', 'localized text contains Notes')
    var hs = ui.text_slice(h.spec.text)
    check(hs == 'Save', 'localized heading contains Save')

    var old_rev = st.catalog.revision
    check(st.set_language('zh-CN'), 'switch language to zh-CN')
    check(st.catalog.revision == old_rev + 1 && st.language() == 'zh-CN', 'language revision bumped')
    check(st.catalog.settled_set().len() == 1 && st.catalog.settled_set()[0] == 7, 'watcher resynced after language change')
    check(st.text('save') == '保存' && st.text_args('files', cnt) == '3 个文件' && st.text('title') == '笔记', 'zh-CN lookups')
    check(st.locale().ok == '确定' && st.i18n_ui_ok() == '确定' && st.i18n_ui_cancel() == '取消', 'framework locale zh-CN')
    var same_rev = st.catalog.revision
    check(st.set_language('zh-CN') && st.catalog.revision == same_rev, 'same language keeps revision')
    check(!st.set_language('fr-FR') && st.language() == 'zh-CN', 'unknown language rejected')
    check(st.set_language('ja-JP') && st.text('save') == '保存する' && st.locale().ok == 'OK', 'ja-JP lookup and locale')

    // Localized button built after switching language uses the new text.
    ui.begin_frame(0.016)
    ui.begin_build(240.0 as f32, 160.0 as f32)
    var b2 = st.i18n_ui_button(&ui, 'save')
    var br2 = ui.button_place(b2)
    var pushed = st.i18n_ui_push_text(&ui, 'title')
    check(ui.end_build(), 'localized frame 2 build')
    check(ui.text_slice(b2.text) == '保存する', 'localized widget after language switch')
    check(ui.text_slice(pushed) == 'ノート', 'push_text helper localizes arena range')
}

fn main() {
    access_tree_from_builders_test()
    dispatch_click_focus_test()
    dispatch_slider_step_test()
    dispatch_set_value_test()
    i18n_ui_test()
    println('access_i18n_ui tests:', g_pass, 'passed,', g_fail, 'failed')
}
