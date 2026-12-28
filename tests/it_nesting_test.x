import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/nesting.rs: nested popups do not close their parents, and focus does not leak
// between menus or rows.

fn fruits():vec<core.select_option_t> {
    var v = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    v.push(core.select_option(0, 'Apple'))
    v.push(core.select_option(1, 'Banana'))
    v.push(core.select_option(2, 'Cherry'))
    v.push(core.select_option(3, 'Date'))
    v.push(core.select_option(4, 'Elder'))
    v.push(core.select_option(5, 'Fig'))
    return v
}

fn last(vec<tk.element_t> all):tk.element_t {
    if all.len() == 0 { return tk.element_t{} }
    return all[all.len() - 1]
}

fn focused_id(ptr<tk.harness_t> h):u64 {
    var f = h.focused()
    if !f[0] { return 0 }
    return f[1].id
}

// ---- Nested ----

type nested_t:core.app_t = struct {
    int fruit
    bool popover_open
    bool dialog_open
    vec<core.select_option_t> fruits
}

pub fn nested_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(10.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var more = ui.button('More').response()
        self.popover_open = ui.popover(more).children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Pick one').show()
            ui.select_box(&self.fruit, self.fruits).show()
        })
        if ui.button('Settings').clicked() {
            ui.open_dialog('settings')
        }
        self.dialog_open = ui.dialog('settings').title('Settings').children(fn(ptr<core.ui_core_t> ui) {
            ui.select_box(&self.fruit, self.fruits).show()
        })
    })
}

fn choosing_from_a_select_inside_a_popover_keeps_the_popover_open() {
    var app = nested_t{fruits: fruits()}
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'More')
    tk.check(app.popover_open, 'select in popover: opens')
    var c = last(h.all(core.ACCESS_ROLE_COMBO_BOX)).center()
    h.click_at(c[0], c[1])
    // The list extends past the popover.
    h.click(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Fig')
    tk.check(app.fruit == 5, 'select in popover: the selected value is kept')
    tk.check(app.popover_open, 'select in popover: the outer popover stays open')
    h.click_at(390.0, 290.0)
    tk.check(!app.popover_open, 'select in popover: a press outside closes it')
}

fn expanded(ptr<tk.harness_t> h):(bool, bool) {
    var node = last(h.all(core.ACCESS_ROLE_COMBO_BOX)).node
    return (node.has_expanded, node.expanded)
}

fn escape_closes_only_the_topmost_popup() {
    var app = nested_t{fruits: fruits()}
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Settings')
    tk.check(app.dialog_open, 'topmost escape: dialog opens')
    var c = last(h.all(core.ACCESS_ROLE_COMBO_BOX)).center()
    h.click_at(c[0], c[1])
    var e = expanded(&h)
    tk.check(e[0] && e[1], 'topmost escape: the select is expanded')
    h.key(core.KEY_ESCAPE)
    tk.check(app.dialog_open, 'topmost escape: the first Esc only closes the dropdown')
    e = expanded(&h)
    tk.check(e[0] && !e[1], 'topmost escape: the select is collapsed')
    h.key(core.KEY_ESCAPE)
    tk.check(!app.dialog_open, 'topmost escape: the second Esc closes the dialog')
}

// ---- Menus ----

type menus_t:core.app_t = struct {
    vec<string> open
}

fn menus_t.menu(*self, ptr<core.ui_core_t> ui, string menu, string a, string b) {
    var shown = ui.menu(menu).children(fn(ptr<core.ui_core_t> ui) {
        ui.menu_item(a).show()
        ui.menu_item(b).show()
    })
    if shown { self.open.push(menu) }
}

pub fn menus_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.open = vec<string>.alloc(&ac.heap, '', 0)
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        self.menu(ui, 'File', 'New', 'Open')
        self.menu(ui, 'Edit', 'Undo', 'Redo')
    })
}

fn switching_menus_does_not_carry_focus_to_the_same_position() {
    var app = menus_t{open: vec<string>.alloc(&ac.heap, '', 0)}
    var h = tk.window(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    h.key(core.KEY_DOWN)
    h.key(core.KEY_DOWN)
    tk.check(focused_id(&h) == h.get(core.ACCESS_ROLE_MENU_ITEM, 'Open').id, 'menus: focus is on Open')
    h.key(core.KEY_RIGHT)
    tk.check(app.open.len() == 1 && app.open[0] == 'Edit', 'menus: right opens Edit')
    tk.check(focused_id(&h) != h.get(core.ACCESS_ROLE_MENU_ITEM, 'Redo').id, 'menus: focus did not land on Redo')
}

// ---- Rows ----

type rows_t:core.app_t = struct {
    int selected
    vec<core.table_column_t> columns
}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.table(self.columns, 3).selected(&self.selected).show(fn(ptr<core.ui_table_row_t> row, int i) {
        row.text(tk.itoa(i)).show()
    })
}

fn request(ptr<tk.harness_t> h, u64 id, int action):bool {
    return h.ctx().accessibility_action(id, action, core.ACCESS_DATA_NONE, '', 0.0)
}

fn assistive_technology_focuses_the_table_not_a_row() {
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('Name'))
    var app = rows_t{selected: -1, columns: columns}
    var h = tk.window(core.app_runner_app_for(&app))
    var row = h.all(core.ACCESS_ROLE_ROW)[0].id
    var table = h.only(core.ACCESS_ROLE_TABLE).id
    tk.check(!request(&h, row, core.ACCESS_ACTION_FOCUS), 'table focus: rows do not take focus')
    tk.check(request(&h, row, core.ACCESS_ACTION_CLICK), 'table focus: a row takes a click')
    h.frame()
    tk.check(app.selected == 0, 'table focus: the click selects it')
    tk.check(request(&h, table, core.ACCESS_ACTION_FOCUS), 'table focus: the table takes focus')
    h.frame()
    h.key(core.KEY_DOWN)
    tk.check(app.selected == 1, 'table focus: down selects the next row')
}

// ---- Long ----

type long_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
}

pub fn long_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(10.0).w_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.select_box(&self.value, self.options).show()
    })
}

// A long list stays in the window, scrolls and reveals the item arrows move to.
fn a_long_select_list_stays_inside_the_window() {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    var i = 0
    for i < 40 {
        options.push(core.select_option(i, tk.cat('Option ', tk.itoa(i))))
        i += 1
    }
    var app = long_t{options: options}
    var h = tk.window(core.app_runner_app_for(&app))
    var c = last(h.all(core.ACCESS_ROLE_COMBO_BOX)).center()
    h.click_at(c[0], c[1])
    var list = last(h.all(core.ACCESS_ROLE_LIST_BOX)).rect()
    tk.check(list.y >= 0.0 && list.y + list.h <= 300.0, 'long list: the list is inside the window')
    // With focus outside the list, Up goes to the last item.
    h.key(core.KEY_UP)
    var b = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 39').rect()
    tk.check(b.y >= list.y && b.y + b.h <= list.y + list.h, 'long list: the last item is visible')
}

fn main() {
    choosing_from_a_select_inside_a_popover_keeps_the_popover_open()
    escape_closes_only_the_topmost_popup()
    switching_menus_does_not_carry_focus_to_the_same_position()
    assistive_technology_focuses_the_table_not_a_row()
    a_long_select_list_stays_inside_the_window()
    tk.report('nesting')
}
