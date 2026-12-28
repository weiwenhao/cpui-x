import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/design.rs: the size every row shares: in a menu, list, table, tree, sidebar
// or accordion, a row is the theme's row height. Control heights are checked in `theme`. Lines
// of one width are as thick wherever they are.

type page_t:core.app_t = struct {
    int fruit
    int page
    core.tree_option_t selected
    vec<core.select_option_t> fruits
    vec<core.table_column_t> columns
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(12.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.select_box(&self.fruit, self.fruits).aria_label('Fruit').show()
        ui.sidebar_item(&self.page, 0, 'Inbox').show()
        ui.tree_view(&self.selected).children(fn(ptr<core.tree_ui_t> tree) {
            tree.item(1, 'src').show()
        })
        ui.collapsible('More').children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Body').show()
        })
        ui.accordion().children(fn(ptr<core.ui_accordion_ui_t> a) {
            a.item('Shipping').children(fn(ptr<core.ui_core_t> ui) {
                ui.text('Body').show()
            })
        })
        ui.table(self.columns, 1).show(fn(ptr<core.ui_table_row_t> row, int i) {
            row.text('a.txt').show()
        })
    })
}

fn page_new():page_t {
    var fruits = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    fruits.push(core.select_option(0, 'Apple'))
    fruits.push(core.select_option(1, 'Pear'))
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('File'))
    return page_t{fruits: fruits, columns: columns}
}

fn height(ptr<tk.harness_t> h, int role, string label):f32 {
    return h.get(role, label).node.bounds.h
}

fn rows_take_the_row_height() {
    var app = page_new()
    var h = tk.sized(core.app_runner_app_for(&app), 400.0, 700.0)
    // A table lays out its rows once it knows its height.
    h.frame()
    var row = h.ctx().theme().row_height
    tk.check(height(&h, core.ACCESS_ROLE_LINK, 'Inbox') == row, 'rows_take_the_row_height: sidebar item')
    tk.check(height(&h, core.ACCESS_ROLE_TREE_ITEM, 'src') == row, 'rows_take_the_row_height: tree item')
    tk.check(height(&h, core.ACCESS_ROLE_BUTTON, 'More') == row, 'rows_take_the_row_height: collapsible')
    tk.check(height(&h, core.ACCESS_ROLE_BUTTON, 'Shipping') == row, 'rows_take_the_row_height: accordion item')
    var rows = h.all(core.ACCESS_ROLE_ROW)
    tk.check(rows.len() == 1 && rows[0].node.bounds.h == row, 'rows_take_the_row_height: table rows')
    // The options of an open select.
    h.click(core.ACCESS_ROLE_COMBO_BOX, 'Fruit')
    tk.check(height(&h, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Pear') == row, 'rows_take_the_row_height: select option')
}

type lines_t:core.app_t = struct {
    bool unused
}

pub fn lines_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var black = r.color_hex(0x000000)
    ui.column().gap(3.0).children(fn(ptr<core.ui_core_t> ui) {
        // Square and rounded borders and separators, each at another height.
        var i = 0
        for i < 3 {
            ui.row().size(core.sizing_fixed(60.0), core.sizing_fixed(9.0)).border(1.0, black).show()
            ui.row().size(core.sizing_fixed(60.0), core.sizing_fixed(12.0)).rounded(4.0).border(1.0, black).show()
            ui.separator()
            i += 1
        }
    })
}

fn lines_of_one_width_are_as_thick_wherever_they_are() {
    var theme = tk.theme_light()
    theme.border = r.color_hex(0x000000)
    [f32; 5] scales = [1.0, 1.25, 1.5, 1.75, 2.0]
    [int; 5] thicks = [1, 1, 1, 1, 2]
    var k = 0
    for k < 5 {
        var scale = scales[k]
        var app = lines_t{}
        var setup = tk.setup_new().size(100.0, 120.0).scale(scale).theme(theme)
        var h = tk.harness_with(setup, core.app_runner_app_for(&app))
        var image = h.snapshot()
        var x = (30.0 * scale) as u32
        // The lengths of the runs of dark pixels down the column at x.
        var lines = vec<int>.alloc(&ac.heap, 0, 0)
        var run = 0
        var y = 0 as u32
        for y < image.height {
            var p = image.pixels[(y * image.width + x) as int]
            if (p & 0xff) < 0x80 {
                run += 1
            } else {
                if run > 0 { lines.push(run) }
                run = 0
            }
            y += 1
        }
        if run > 0 { lines.push(run) }
        var ok = lines.len() == 15
        var i = 0
        for i < lines.len() {
            if lines[i] != thicks[k] { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat3('lines_of_one_width_are_as_thick_wherever_they_are: x', tk.itoa((scale * 100.0) as int), tk.cat(' lines ', tk.itoa(lines.len()))))
        k += 1
    }
}

fn main() {
    rows_take_the_row_height()
    lines_of_one_width_are_as_thick_wherever_they_are()
    tk.report('it_design')
}
