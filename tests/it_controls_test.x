import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/controls.rs: the tests not yet ported elsewhere (collapsing and the disabled
// scope are in ui_collapsible_test and ui_select_test).

// ---- Settings: a switch with an enlarged target ----

type settings_t:core.app_t = struct {
    bool on
    bool large
    bool disabled
    int changes
    int row_clicks
}

pub fn settings_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var row = ui.row().w_px(120.0).h_px(64.0).center().children_with_response(fn(ptr<core.ui_core_t> ui) {
        var sw = ui.switch_mut(&self.on, '').aria_label('Sync').disabled(self.disabled)
        if self.large { sw = sw.min_w(72.0).min_h(40.0) }
        if sw.changed() { self.changes += 1 }
    })
    if row.clicked { self.row_clicks += 1 }
}

fn switch_owns_its_enlarged_target_without_stretching_the_track() {
    var app = settings_t{}
    var h = tk.harness_with(tk.setup_new().size(160.0, 100.0).scale(2.0), core.app_runner_app_for(&app))
    var compact = h.only(core.ACCESS_ROLE_SWITCH)
    tk.check(compact.rect().w == 44.0 && compact.rect().h == 20.0, 'switch: compact size')
    app.large = true
    h.frame()
    var sw_el = h.only(core.ACCESS_ROLE_SWITCH)
    var rect = sw_el.rect()
    tk.check(rect.w == 72.0 && rect.h == 40.0, 'switch: enlarged size')
    tk.check(sw_el.id == compact.id, 'switch: same id')
    tk.check(sw_el.name() == 'Sync', 'switch: named by its aria label')
    var c = sw_el.center()
    var x = c[0]
    var y = c[1]
    var image = h.snapshot()
    var background = image.pixels[0]
    tk.check(image.pixel((2.0 * x) as u32, (2.0 * (y - 9.5)) as u32) != background, 'switch: the top track edge is centered')
    tk.check(image.pixel((2.0 * x) as u32, (2.0 * (y - 11.0)) as u32) == background, 'switch: outside the top track edge')
    tk.check(image.pixel((2.0 * x) as u32, (2.0 * (y + 9.5)) as u32) != background, 'switch: the bottom track edge is centered')
    tk.check(image.pixel((2.0 * x) as u32, (2.0 * (y + 11.0)) as u32) == background, 'switch: outside the bottom track edge')
    tk.check(image.pixel((2.0 * (x + 17.5)) as u32, (2.0 * y) as u32) != background, 'switch: inside the right track end')
    tk.check(image.pixel((2.0 * (x + 19.0)) as u32, (2.0 * y) as u32) == background, 'switch: outside the right track end')

    var side_x = rect.x + 2.0
    var top_y = rect.y + 2.0
    h.press_at(side_x, y)
    var focused = h.focused()
    tk.check(focused[0] && focused[1].id == sw_el.id, 'switch: a press on the target focuses it')
    h.release_at(x, y)
    tk.check(app.on && app.changes == 1, 'switch: a click on the target flips it')
    var node = h.only(core.ACCESS_ROLE_SWITCH).node
    tk.check(node.has_toggled && node.toggled, 'switch: reports on')
    h.press_at(x, y)
    h.release_at(x, top_y)
    tk.check(!app.on && app.changes == 2, 'switch: released inside the target')
    h.press_at(x, top_y)
    h.release_at(x, rect.y - 2.0)
    tk.check(!app.on && app.changes == 2 && app.row_clicks == 0, 'switch: released outside, nothing')
    h.key(core.KEY_SPACE)
    tk.check(app.on && app.changes == 3, 'switch: space flips it')
    app.disabled = true
    h.frame()
    h.click_at(x, top_y)
    tk.check(app.on && app.changes == 3, 'switch: disabled, a click does nothing')
}

// ---- Page: radios, a number input and a table ----

// The three plans.
fn plan_name(int i):string {
    if i == 0 { return '免费' }
    if i == 1 { return '专业' }
    return '团队'
}

type page_t:core.app_t = struct {
    int plan
    bool open
    int body_built
    f64 amount
    int amount_changes
    int picked
    int activated
    int row_clicks
    int selection_changes
    bool enter_leaked
    bool menu_open
    int hovered_row
    int removed
    bool remove_clicked
    // Each built cell as row * 10 + column.
    vec<int> cells
    vec<core.table_column_t> columns
}

fn page_new():page_t {
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('名称'))
    columns.push(core.table_column_new('大小').w_px(80.0).align(core.ALIGN_END))
    return page_t{amount: 5.0, picked: -1, activated: -1, hovered_row: -1, removed: -1, cells: vec<int>.alloc(&ac.heap, 0, 0), columns: columns}
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.cells = vec<int>.alloc(&ac.heap, 0, 0)
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < 3 {
            ui.radio(&self.plan, i, plan_name(i)).show()
            i += 1
        }
        self.open = ui.collapsible('高级设置').children(fn(ptr<core.ui_core_t> ui) {
            self.body_built += 1
            ui.text('折叠的内容').show()
        })
        var amount = ui.number_input(&self.amount, 0.0, 10.0, false).response()
        if amount.changed { self.amount_changes += 1 }
        var result = ui.table(self.columns, 100).row_height(20.0).h_px(120.0).selected(&self.picked).show(fn(ptr<core.ui_table_row_t> row, int i) {
            var column = 0
            for column < 2 {
                self.cells.push(i * 10 + column)
                var m = row.ui.text_mark()
                row.ui.write_int(i)
                row.ui.write_str('-')
                row.ui.write_int(column)
                row.text_written(m).show()
                column += 1
            }
            row.tooltip(tk.cat3('第 ', tk.itoa(i), ' 行'))
        })
        if result.activated >= 0 { self.activated = result.activated }
        if result.response.clicked { self.row_clicks += 1 }
        if result.response.changed { self.selection_changes += 1 }
        self.enter_leaked = self.enter_leaked || ui.key_pressed(core.KEY_ENTER)
        self.remove_clicked = false
        self.menu_open = ui.context_menu(result.response).children(fn(ptr<core.ui_core_t> ui) {
            self.remove_clicked = ui.menu_item('删除').clicked()
        })
        self.hovered_row = result.hovered
        if self.menu_open && self.remove_clicked { self.removed = self.picked }
    })
}

fn page(ptr<page_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 400.0, 500.0)
}

fn has_cell(ptr<page_t> app, int row, int column):bool {
    var i = 0
    for i < app.cells.len() {
        if app.cells[i] == row * 10 + column { return true }
        i += 1
    }
    return false
}

fn radio_state(ptr<tk.harness_t> h, string name):int {
    var node = h.get(core.ACCESS_ROLE_RADIO_BUTTON, name).node
    if !node.has_toggled { return -1 }
    if node.toggled { return 1 }
    return 0
}

fn radios_select_one_value() {
    var app = page_new()
    var h = page(&app)
    tk.check(radio_state(&h, '免费') == 1, 'radios: the first is chosen')
    h.click(core.ACCESS_ROLE_RADIO_BUTTON, '团队')
    tk.check(app.plan == 2, 'radios: a click chooses')
    tk.check(radio_state(&h, '团队') == 1, 'radios: the chosen one reports on')
    tk.check(radio_state(&h, '免费') == 0, 'radios: the others report off')
}

fn number_input_steps_parses_and_clamps() {
    var app = page_new()
    var h = page(&app)
    h.click(core.ACCESS_ROLE_BUTTON, 'Increase')
    tk.check(app.amount == 6.0 && app.amount_changes == 1, 'number: increase steps it')
    var input = h.only(core.ACCESS_ROLE_SPIN_BUTTON).node
    tk.check(input.has_value && input.value == '6', 'number: the text')
    tk.check(input.has_numeric && input.numeric_value == 6.0, 'number: the value')
    tk.check(input.numeric_min == 0.0 && input.numeric_max == 10.0, 'number: the range')
    var at = h.only(core.ACCESS_ROLE_SPIN_BUTTON).center()
    h.click_at(at[0], at[1])
    h.key(core.KEY_SELECT_ALL)
    h.type_text('3.5')
    tk.check(app.amount == 3.5, 'number: typed value')
    h.key(core.KEY_SELECT_ALL)
    h.type_text('abc')
    tk.check(app.amount == 3.5, 'number: not a number keeps the old value')
    h.key(core.KEY_SELECT_ALL)
    h.type_text('99')
    tk.check(app.amount == 10.0, 'number: clamped to the range')
    h.key(core.KEY_DOWN)
    tk.check(app.amount == 9.0, 'number: down steps it')
}

fn row_point(ptr<tk.harness_t> h, int row):(f32, f32) {
    var b = h.only(core.ACCESS_ROLE_TABLE).rect()
    return (b.x + 40.0, b.y + 21.0 + ((row as f32) + 0.5) * 20.0)
}

fn click_row(ptr<tk.harness_t> h, int row):core.frame_output_t {
    var at = row_point(h, row)
    return h.click_at(at[0], at[1])
}

fn table_builds_visible_rows_and_reports_clicks() {
    var app = page_new()
    var h = page(&app)
    tk.check(app.cells.len() > 0 && app.cells[0] / 10 == 0, 'table: the first row is built first')
    var only_visible = true
    var i = 0
    for i < app.cells.len() {
        if app.cells[i] / 10 >= 8 { only_visible = false }
        i += 1
    }
    tk.check(only_visible, 'table: only visible rows are built')
    tk.check(has_cell(&app, 0, 1), 'table: every column of a row is built')
    click_row(&h, 2)
    tk.check(app.picked == 2, 'table: a click selects the row')
}

fn arrow_keys_move_the_table_selection_and_keep_it_visible() {
    var app = page_new()
    var h = page(&app)
    click_row(&h, 0)
    tk.check(app.picked == 0, 'table keys: the first row')
    h.key(core.KEY_DOWN)
    h.key(core.KEY_DOWN)
    h.key(core.KEY_DOWN)
    tk.check(app.picked == 3, 'table keys: down three times')
    h.key(core.KEY_END)
    tk.check(app.picked == 99, 'table keys: end')
    h.frame()
    tk.check(has_cell(&app, 99, 0), 'table keys: the last row is built')
    h.key(core.KEY_UP)
    tk.check(app.picked == 98, 'table keys: up')
}

fn page_keys_and_a_selection_set_by_the_app_keep_the_row_visible() {
    var app = page_new()
    var h = page(&app)
    click_row(&h, 0)
    h.key(core.KEY_PAGE_DOWN)
    var at_page = app.picked
    tk.check(at_page >= 3 && at_page <= 5, 'table pages: a page down')
    h.key(core.KEY_PAGE_DOWN)
    tk.check(app.picked == 2 * at_page, 'table pages: another page down')
    h.key(core.KEY_PAGE_UP)
    tk.check(app.picked == at_page, 'table pages: a page up')
    app.picked = 60
    h.frame()
    h.frame()
    tk.check(has_cell(&app, 60, 0), 'table pages: a row the app selects comes into view')
}

// ---- Locked ----

type locked_t:core.app_t = struct {
    bool off
    string name
    bool agree
    int plan
    f64 volume
    int fruit
    f64 amount
    int clicks
    bool alone
    vec<core.select_option_t> fruits
}

fn locked_new(bool off):locked_t {
    var fruits = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    fruits.push(core.select_option(0, '苹果'))
    fruits.push(core.select_option(1, '香蕉'))
    return locked_t{off: off, fruits: fruits}
}

pub fn locked_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.container(core.style_default()).disabled(self.off).children(fn(ptr<core.ui_core_t> ui) {
            ui.text_input(&self.name).placeholder('名字').show()
            ui.checkbox_mut(&self.agree, '同意').show()
            ui.radio(&self.plan, 1, '专业').show()
            ui.slider_mut(&self.volume, 0.0, 10.0, false).show()
            ui.select_box(&self.fruit, self.fruits).show()
            ui.number_input(&self.amount, 0.0, 10.0, false).show()
            if ui.button('提交').focusable_when_disabled(true).clicked() { self.clicks += 1 }
        })
        ui.checkbox_mut(&self.alone, '单独停用').disabled(true).show()
    })
}

fn the_same_widgets_respond_when_the_scope_is_enabled() {
    var app = locked_new(false)
    var h = tk.sized(core.app_runner_app_for(&app), 400.0, 500.0)
    var check_box = h.all(core.ACCESS_ROLE_CHECK_BOX)[0]
    tk.check(!check_box.node.disabled, 'enabled scope: the checkbox is enabled')
    var c = check_box.center()
    h.click_at(c[0], c[1])
    var radio = h.all(core.ACCESS_ROLE_RADIO_BUTTON)[0]
    tk.check(!radio.node.disabled, 'enabled scope: the radio is enabled')
    c = radio.center()
    h.click_at(c[0], c[1])
    tk.check(app.agree && app.plan == 1, 'enabled scope: both respond')
    var boxes = h.all(core.ACCESS_ROLE_CHECK_BOX)
    tk.check(boxes.len() == 2 && !boxes[0].node.disabled && boxes[1].node.disabled, 'enabled scope: one disabled on its own')
}

// ---- Filled ----

type filled_t:core.app_t = struct {
    string text
    f64 number
    f64 level
    int choice
    [f32; 5] widths
    vec<core.select_option_t> options
}

pub fn filled_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().w_px(300.0).with_gap(8.0)).children(fn(ptr<core.ui_core_t> ui) {
        self.widths[0] = ui.button('确定').w_fill().response().rect().w
        self.widths[1] = ui.text_input(&self.text).w_fill().response().rect().w
        self.widths[2] = ui.slider_mut(&self.level, 0.0, 1.0, false).w_fill().response().rect().w
        self.widths[3] = ui.select_box(&self.choice, self.options).w_fill().response().rect().w
        self.widths[4] = ui.number_input(&self.number, 0.0, 9.0, false).w_fill().response().rect().w
    })
}

fn w_fill_makes_each_control_take_the_container_width() {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    options.push(core.select_option(0, '甲'))
    options.push(core.select_option(1, '乙'))
    var app = filled_t{options: options}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    tk.check(app.widths[0] == 300.0 && app.widths[1] == 300.0 && app.widths[2] == 300.0 && app.widths[3] == 300.0, 'w_fill: four controls take the width')
    tk.check(app.widths[4] >= 200.0 && app.widths[4] < 300.0, 'w_fill: the number input keeps room for its buttons')
}

fn double_click_activates_a_table_row() {
    var app = page_new()
    var h = page(&app)
    click_row(&h, 2)
    tk.check(app.picked == 2 && app.activated == -1, 'activate: one click selects')
    click_row(&h, 2)
    tk.check(app.picked == 2 && app.activated == 2, 'activate: a double click activates')
    tk.check(app.row_clicks == 2 && app.selection_changes == 1, 'activate: two clicks, one change')
}

fn enter_activates_the_selected_row_and_is_not_passed_on() {
    var app = page_new()
    var h = page(&app)
    click_row(&h, 0)
    h.key(core.KEY_DOWN)
    tk.check(app.picked == 1 && app.row_clicks == 1, 'enter: down moves the selection')
    h.key(core.KEY_ENTER)
    tk.check(app.activated == 1, 'enter: activates the row')
    tk.check(!app.enter_leaked, 'enter: not passed on to the ui')
}

fn secondary_click_selects_the_row_and_opens_the_table_menu() {
    var app = page_new()
    var h = page(&app)
    var at = row_point(&h, 3)
    h.secondary_click_at(at[0], at[1])
    h.frame()
    tk.check(app.picked == 3 && app.activated == -1, 'menu: a right click selects the row')
    tk.check(app.menu_open, 'menu: and opens the menu')
    tk.check(app.row_clicks == 0, 'menu: not a click')
    var item = h.only(core.ACCESS_ROLE_MENU_ITEM).center()
    h.click_at(item[0], item[1])
    h.frame()
    tk.check(app.removed == 3, 'menu: the item acts on the row')
    tk.check(!app.menu_open, 'menu: closed after the choice')
}

// The text of the tooltip shown, or '' with none.
fn tooltip(ptr<tk.harness_t> h):string {
    var tips = h.all(core.ACCESS_ROLE_TOOLTIP)
    if tips.len() == 0 { return '' }
    var tip = tips[tips.len() - 1]
    var texts = h.all(core.ACCESS_ROLE_LABEL)
    var i = 0
    for i < texts.len() {
        var j = 0
        for j < tip.node.children.len() {
            if tip.node.children[j] == texts[i].id { return texts[i].name() }
            j += 1
        }
        i += 1
    }
    return ''
}

fn a_hovered_row_shows_its_own_tooltip() {
    var app = page_new()
    var h = page(&app)
    var at = row_point(&h, 1)
    h.move_to(at[0], at[1])
    h.frame()
    tk.check(app.hovered_row == 1, 'row tooltip: the hovered row')
    tk.check(tooltip(&h) == '', 'row tooltip: not shown before the hover delay')
    h.advance(0.6)
    tk.check(tooltip(&h) == '第 1 行', 'row tooltip: the row\'s own text')
    at = row_point(&h, 2)
    h.move_to(at[0], at[1])
    h.frame()
    tk.check(app.hovered_row == 2, 'row tooltip: the next row')
    tk.check(tooltip(&h) == '第 2 行', 'row tooltip: switches at once')
    h.leave()
    h.advance(2.4)
    at = row_point(&h, 1)
    h.move_to(at[0], at[1])
    h.frame()
    tk.check(tooltip(&h) == '', 'row tooltip: waits again after a while')
    h.advance(0.4)
    tk.check(tooltip(&h) == '第 1 行', 'row tooltip: shown after the delay')
}

// ---- Listing ----

type listing_t:core.app_t = struct {
    core.ui_core_response_t list
    bool menu
    f64 count
    bool copy_clicked
}

pub fn listing_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var list = ui.list(100).row_height(20.0).h_px(200.0).show(fn(ptr<core.ui_core_t> ui, int row) {
        ui.button(tk.cat3('第 ', tk.itoa(row), ' 行')).ghost().small().show()
    })
    var open = ui.context_menu(list.response).children(fn(ptr<core.ui_core_t> ui) {
        self.copy_clicked = ui.menu_item('全部复制').clicked()
    })
    self.menu = self.menu || open
    self.list = list.response
    ui.slider_mut(&self.count, 0.0, 1000.0, true).step(1.0).show()
}

fn a_list_reports_the_pointer_over_its_rows_and_opens_its_menu() {
    var app = listing_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 300.0)
    var rect = app.list.rect()
    tk.check(rect.h > 100.0, 'list: tall')
    h.move_to(rect.x + 20.0, rect.y + 10.0)
    h.frame()
    tk.check(app.list.hovered, 'list: hovered over a row')
    h.secondary_click_at(rect.x + 20.0, rect.y + 10.0)
    h.frame()
    tk.check(app.menu, 'list: a right click opens the list\'s menu')
}

fn main() {
    switch_owns_its_enlarged_target_without_stretching_the_track()
    radios_select_one_value()
    number_input_steps_parses_and_clamps()
    table_builds_visible_rows_and_reports_clicks()
    arrow_keys_move_the_table_selection_and_keep_it_visible()
    page_keys_and_a_selection_set_by_the_app_keep_the_row_visible()
    the_same_widgets_respond_when_the_scope_is_enabled()
    w_fill_makes_each_control_take_the_container_width()
    double_click_activates_a_table_row()
    enter_activates_the_selected_row_and_is_not_passed_on()
    secondary_click_selects_the_row_and_opens_the_table_menu()
    a_hovered_row_shows_its_own_tooltip()
    a_list_reports_the_pointer_over_its_rows_and_opens_its_menu()
    tk.report('controls')
}
