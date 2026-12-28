import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/access.rs: the accessibility tree and actions from assistive technology. The
// tests of access.rs not here are in tests/access_test.x.

fn fruits():vec<core.select_option_t> {
    var all = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    all.push(core.select_option(0, '苹果'))
    all.push(core.select_option(1, '香蕉'))
    return all
}

// ---- Form ----

type form_t:core.app_t = struct {
    string name
    bool agree
    int clicks
    f64 volume
    int fruit
    int tab
    bool dialog
    bool read_only
    vec<core.select_option_t> fruits
    vec<core.ui_tab_t> tabs
}

fn form_new():form_t {
    var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    tabs.push(core.ui_tab(0, '一'))
    tabs.push(core.ui_tab(1, '二'))
    return form_t{name: '', fruits: fruits(), tabs: tabs}
}

pub fn form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('设置').show()
        ui.text('说明文字').show()
        ui.text_input(&self.name).placeholder('名字').when(self.read_only, fn(core.ui_text_input_t input):core.ui_text_input_t {
            return input.read_only()
        }).show()
        if ui.button('提交').clicked() { self.clicks += 1 }
        ui.checkbox_mut(&self.agree, '同意条款').show()
        ui.slider_mut(&self.volume, 0.0, 10.0, false).step(1.0).show()
        ui.select_box(&self.fruit, self.fruits).show()
        ui.tabs(&self.tab, self.tabs).show()
        ui.progress(0.25).show()
        if self.dialog {
            ui.open_dialog('confirm')
        }
        ui.dialog('confirm').title('确认删除').children(fn(ptr<core.ui_core_t> ui) {
            ui.text('删除后无法恢复').show()
        })
        self.dialog = ui.is_dialog_open('confirm')
    })
}

// The form on a screen at twice the scale, with its second frame built.
fn form(ptr<form_t> app):tk.harness_t {
    var h = tk.harness_with(tk.setup_new().size(400.0, 500.0).scale(2.0), core.app_runner_app_for(app))
    h.frame()
    return h
}

// Sends `action` to the first node of `role`, then draws an idle frame.
fn act(ptr<tk.harness_t> h, int role, int action) {
    var target = h.only(role).id
    tk.check(h.ctx().accessibility_action(target, action, core.ACCESS_DATA_NONE, '', 0.0), 'act: the request is taken')
    h.frame()
    h.frame()
}

fn focused_id(ptr<tk.harness_t> h):u64 {
    var f = h.focused()
    if !f[0] { return 0 }
    return f[1].id
}

fn a_modal_blocks_background_typing_and_accessibility_and_restores_focus() {
    var app = form_new()
    app.name = 'original'
    var h = form(&app)
    act(&h, core.ACCESS_ROLE_TEXT_INPUT, core.ACCESS_ACTION_FOCUS)
    var field = h.only(core.ACCESS_ROLE_TEXT_INPUT).id
    var target_node = h.only(core.ACCESS_ROLE_BUTTON).id
    app.dialog = true
    h.frame()
    var tree = h.ui().accessibility()
    var behind = false
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].id == field || tree.nodes[i].id == target_node { behind = true }
        i += 1
    }
    tk.check(!behind, 'modal: what is behind the dialog is not listed')
    tk.check(!h.ctx().accessibility_action(target_node, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'modal: a click behind the dialog is refused')
    h.type_text('background')
    tk.check(app.name == 'original', 'modal: typing does not reach the field behind')
    tk.check(app.clicks == 0, 'modal: the button behind is not clicked')

    // Stop sending the open request, then dismiss the dialog as a user would.
    app.dialog = false
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(focused_id(&h) == field, 'modal: focus is back on the field')
}

// ---- Names ----

// A widget in a field is named by it unless it has its own name.
type page_t:core.app_t = struct {
    f64 volume
    f64 seats
    int fruit
    string name
    vec<core.select_option_t> fruits
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.slider_mut(&self.volume, 0.0, 10.0, false).aria_label('音量').show()
    ui.progress(0.5).aria_label('进度').show()
    ui.number_input(&self.seats, 0.0, 9.0, false).aria_label('席位').show()
    ui.select_box(&self.fruit, self.fruits).aria_label('水果').show()
    ui.field('名字').children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.name).aria_label('全名').show()
    })
}

fn controls_are_named_by_their_aria_label() {
    var app = page_t{name: '', fruits: fruits()}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 400.0)
    tk.check(h.only(core.ACCESS_ROLE_SLIDER).name() == '音量', 'aria label: the slider')
    tk.check(h.only(core.ACCESS_ROLE_PROGRESS_INDICATOR).name() == '进度', 'aria label: the progress bar')
    tk.check(h.only(core.ACCESS_ROLE_SPIN_BUTTON).name() == '席位', 'aria label: the number input')
    tk.check(h.only(core.ACCESS_ROLE_COMBO_BOX).name() == '水果', 'aria label: the select')
    tk.check(h.only(core.ACCESS_ROLE_TEXT_INPUT).name() == '全名', 'aria label: the input in a field')
}

fn dialogs_are_modal_and_named_by_their_title() {
    var app = form_new()
    app.dialog = true
    var h = form(&app)
    var dialog = h.only(core.ACCESS_ROLE_DIALOG).node
    tk.check(dialog.has_label && dialog.label == '确认删除' && dialog.modal, 'dialog: modal and named by its title')
    tk.check(dialog.children.len() == 2, 'dialog: title and body')
}

// What accesskit_consumer::Tree::new, used by platform adapters, checks: the root and the focus
// are listed, ids are unique, every child is a listed node and no node has two parents.
fn tree_valid(core.access_tree_t tree):bool {
    if tree.find(tree.root) < 0 { return false }
    if tree.find(tree.focus) < 0 { return false }
    var parents = vec<int>.alloc(&ac.heap, 0, tree.nodes.len())
    var i = 0
    for i < tree.nodes.len() {
        var j = i + 1
        for j < tree.nodes.len() {
            if tree.nodes[j].id == tree.nodes[i].id { return false }
            j += 1
        }
        var k = 0
        for k < tree.nodes[i].children.len() {
            var at = tree.find(tree.nodes[i].children[k])
            if at < 0 { return false }
            parents[at] += 1
            if parents[at] > 1 { return false }
            k += 1
        }
        i += 1
    }
    return true
}

fn root_children(core.access_tree_t tree):int {
    var at = tree.find(tree.root)
    if at < 0 { return 0 }
    return tree.nodes[at].children.len()
}

fn trees_are_valid_for_the_platform_adapters() {
    // `accesskit_consumer`, used by platform adapters, fails on incomplete trees.
    var app = form_new()
    app.dialog = true
    var h = form(&app)
    var tree = h.ui().accessibility()
    tk.check(tree_valid(tree) && root_children(tree) > 0, 'valid tree: with the dialog')
    app.dialog = false
    h.key(core.KEY_ESCAPE)
    act(&h, core.ACCESS_ROLE_COMBO_BOX, core.ACCESS_ACTION_CLICK)
    var combo = h.only(core.ACCESS_ROLE_COMBO_BOX).node
    tk.check(combo.has_expanded && combo.expanded, 'valid tree: the select is expanded')
    tk.check(h.only(core.ACCESS_ROLE_LIST_BOX).node.children.len() == 2, 'valid tree: the list has its two options')
    tree = h.ui().accessibility()
    tk.check(tree_valid(tree) && root_children(tree) > 0, 'valid tree: with the list open')
}

// ---- Requests ----

// Sends `action` to the node labeled `label`.
fn request(ptr<tk.harness_t> h, string label, int action) {
    var tree = h.ui().accessibility()
    var found = false
    u64 target = 0
    var i = 0
    for i < tree.nodes.len() {
        if !found && tree.nodes[i].has_label && tree.nodes[i].label == label {
            target = tree.nodes[i].id
            found = true
        }
        i += 1
    }
    tk.check(found, tk.cat('request: no ', label))
    tk.check(h.ctx().accessibility_action(target, action, core.ACCESS_DATA_NONE, '', 0.0), label)
}

type confirm_t:core.app_t = struct {
    int behind
}

pub fn confirm_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.button('Delete').clicked() {
        ui.open_dialog('confirm')
    }
    if ui.button('Behind').clicked() { self.behind += 1 }
    ui.dialog('confirm').title('Delete the file?').children(fn(ptr<core.ui_core_t> ui) {
        ui.text('It cannot be restored.').show()
    })
}

fn a_request_behind_a_dialog_an_earlier_one_opened_is_dropped() {
    var app = confirm_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 400.0, 320.0)
    request(&h, 'Delete', core.ACCESS_ACTION_CLICK)
    request(&h, 'Behind', core.ACCESS_ACTION_CLICK)
    h.frame()
    h.frame()
    h.only(core.ACCESS_ROLE_DIALOG)
    tk.check(app.behind == 0, 'behind a dialog: the second request is dropped')
}

// ---- Descriptions ----

type settings_t:core.app_t = struct {
    bool sync
    string name
    int fruit
    vec<core.select_option_t> pears
}

pub fn settings_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.switch_mut(&self.sync, 'Sync').tooltip('Syncs now').aria_description('Every hour').show()
    ui.button('Save').tooltip('Writes the file').show()
    ui.button('Close').tooltip('Close').show()
    ui.combobox(&self.fruit, self.pears).aria_label('Fruit').aria_description('One a day').show()
    ui.field('Name').description('As on the passport').children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.name).tooltip('Your name').show()
    })
}

fn described(ptr<tk.harness_t> h, int role, string name, bool has, string description) {
    var node = h.get(role, name).node
    var ok = node.has_description == has
    if has { ok = ok && node.description == description }
    tk.check(ok, tk.cat('described: ', name))
}

fn controls_are_described_by_the_app_else_by_their_tooltip() {
    var pears = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    pears.push(core.select_option(0, 'Pear'))
    var app = settings_t{name: '', pears: pears}
    var h = tk.window(core.app_runner_app_for(&app))
    described(&h, core.ACCESS_ROLE_SWITCH, 'Sync', true, 'Every hour')
    described(&h, core.ACCESS_ROLE_BUTTON, 'Save', true, 'Writes the file')
    // The tooltip only repeats the name.
    described(&h, core.ACCESS_ROLE_BUTTON, 'Close', false, '')
    described(&h, core.ACCESS_ROLE_TEXT_INPUT, 'Name', true, 'As on the passport')
    // The input inside a combobox is what is named and described.
    described(&h, core.ACCESS_ROLE_COMBO_BOX, 'Fruit', true, 'One a day')
}

fn main() {
    a_modal_blocks_background_typing_and_accessibility_and_restores_focus()
    controls_are_named_by_their_aria_label()
    dialogs_are_modal_and_named_by_their_title()
    trees_are_valid_for_the_platform_adapters()
    a_request_behind_a_dialog_an_earlier_one_opened_is_dropped()
    controls_are_described_by_the_app_else_by_their_tooltip()
    tk.report('it_access')
}
