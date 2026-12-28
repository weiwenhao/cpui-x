import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/table_selection.rs: multiple selection in tables. The other tests of the file
// are in widgets/table_test.x.

type page_t:core.app_t = struct {
    // BTreeSet<usize>: kept sorted.
    vec<int> picked
    // Option<usize>: -1 for none.
    int last
    int changes
    // Shows 3 rows instead of 8.
    bool shrunk
    // Leaves the last chosen row to the table.
    bool unbound
    // Makes every row a source of files that are not made until a program takes them.
    bool drag_out
}

fn page_new():page_t {
    return page_t{picked: vec<int>.alloc(&ac.heap, 0, 0), last: -1}
}

fn not_asked_for():vec<string> {
    tk.check(false, 'the files are not asked for')
    return vec<string>.alloc(&ac.heap, '', 0)
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('名称'))
    var rows = 8
    if self.shrunk { rows = 3 }
    var table = ui.table(columns, rows).row_height(20.0).h_px(240.0).selection(&self.picked)
    if !self.unbound { table = table.selected(&self.last) }
    var drag_out = self.drag_out
    var result = table.show(fn(ptr<core.ui_table_row_t> row, int i) {
        var response = row.response()
        row.cell(fn(ptr<core.ui_core_t> ui) {
            var start = ui.text_mark()
            ui.write_str('第 ')
            ui.write_int(i)
            ui.write_str(' 行')
            ui.text_written(start).show()
            if drag_out {
                ui.drag_out(&response, fn():core.drag_out_t {
                    return core.drag_out_files_later(1, not_asked_for)
                })
            }
        })
    })
    if result.changed() { self.changes += 1 }
}

fn click(ptr<tk.harness_t> h, int row, bool command, bool shift) {
    var rows = h.all(core.ACCESS_ROLE_ROW)
    h.hold_command(command)
    h.hold_shift(shift)
    var at = rows[row].center()
    h.click_at(at[0], at[1])
    h.hold_command(false)
    h.hold_shift(false)
}

// picked == [a, b] (pass -1 for fewer).
fn picked_is(ptr<page_t> app, int a, int b):bool {
    var want = 0
    if a >= 0 { want += 1 }
    if b >= 0 { want += 1 }
    if app.picked.len() != want { return false }
    if a >= 0 && app.picked[0] != a { return false }
    if b >= 0 && app.picked[1] != b { return false }
    return true
}

fn a_row_is_a_drag_out_source_and_the_table_keeps_its_clicks() {
    var app = page_new()
    app.drag_out = true
    var h = tk.window(core.app_runner_app_for(&app))
    click(&h, 1, false, false)
    click(&h, 4, true, false)
    tk.check(picked_is(&app, 1, 4), 'drag out row: 1 and 4 picked')

    // Past the threshold the row's drag goes to the system, and its release is no click.
    var rows = h.all(core.ACCESS_ROLE_ROW)
    var at = rows[2].center()
    h.press_at(at[0], at[1])
    var out = h.move_to(at[0] + 12.0, at[1])
    tk.check(out.has_drag_out && out.drag_out.label() == '1 file', 'drag out row: one file goes to the system')
    h.release()
    tk.check(picked_is(&app, 1, 4), 'drag out row: the drag did not select the row')
}

// Where the text `value` is shown.
fn shown(ptr<tk.harness_t> h, string value):r.rect_t {
    return h.get(core.ACCESS_ROLE_LABEL, value).rect()
}

type after_fill_t:core.app_t = struct {
    vec<f32> widths
}

pub fn after_fill_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('名称'))
    columns.push(core.table_column_new('大小').w(core.sizing_fixed(200.0)).resizable())
    var table = ui.table(columns, 0).column_widths(&self.widths)
    table.show(fn(ptr<core.ui_table_row_t> row, int i) {
    })
}

fn a_column_after_a_filling_one_narrows_as_far_as_the_pointer_moves() {
    var app = after_fill_t{widths: vec<f32>.alloc(&ac.heap, 0.0, 0)}
    var h = tk.window(core.app_runner_app_for(&app))
    // The column ends at 400 - 13; its handle is centered 6.5 past that.
    h.press_at(393.5, 11.0)
    h.move_to(383.5, 11.0)
    var i = 0
    for i < 3 {
        h.frame()
        i += 1
    }
    tk.check(app.widths.len() == 2 && app.widths[0] == -1.0 && app.widths[1] == 190.0, 'after a filling column: narrows by the move')
}

// Columns of 300 and 200 in the 360 beside a strip, as beside an app's sidebar, and then in a
// scroll area there that scrolls across itself.
type panned_t:core.app_t = struct {
    bool wrapped
    vec<f32> widths
    bool has_across
    core.scroll_metrics_t across
}

fn panned_table(ptr<core.ui_core_t> ui, ptr<panned_t> app) {
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('名称').w(core.sizing_fixed(300.0)).resizable())
    columns.push(core.table_column_new('大小').w(core.sizing_fixed(200.0)).resizable())
    var table = ui.table(columns, 1).column_widths(&app.widths)
    var shown = table.show(fn(ptr<core.ui_table_row_t> row, int i) {
        row.text('甲').show()
        row.text('乙').show()
    })
    var m = ui.scroll_metrics_x(shown.response.id)
    app.has_across = m[0]
    app.across = m[1]
}

pub fn panned_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().w_fill().gap(0.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(40.0).children(fn(ptr<core.ui_core_t> ui) {
        })
        ui.column().fill().children(fn(ptr<core.ui_core_t> ui) {
            if self.wrapped {
                ui.scroll().flex_row().w_fill().children(fn(ptr<core.ui_core_t> ui) {
                    panned_table(ui, self)
                })
            } else {
                panned_table(ui, self)
            }
        })
    })
}

fn across_is(ptr<panned_t> app, f32 offset, f32 viewport, f32 extent):bool {
    return app.has_across && app.across.offset == offset && app.across.viewport == viewport && app.across.extent == extent
}

fn columns_wider_than_the_table_scroll_across_with_their_headers() {
    var app = panned_t{widths: vec<f32>.alloc(&ac.heap, 0.0, 0)}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    tk.check(across_is(&app, 0.0, 358.0, 536.0), 'panned: the table keeps its place')
    // The wheel over the header scrolls as over the rows.
    h.scroll_at(200.0, 11.0, 40.0, 0.0)
    h.frame()
    tk.check(shown(&h, '大小').x == 325.0 && shown(&h, '乙').x == 325.0, 'panned: the wheel over the header scrolls as over the rows')
    // Past the first column's edge, the second's, out of view until focused.
    h.key(core.KEY_TAB)
    h.key(core.KEY_TAB)
    var edge = h.get(core.ACCESS_ROLE_SPLITTER, '大小').rect()
    tk.check(edge.x + edge.w <= 400.0, 'panned: the focused edge is in view')
    // Then the table, which Left and Right scroll.
    h.key(core.KEY_TAB)
    var from = app.across.offset
    h.key(core.KEY_LEFT)
    h.frame()
    tk.check(app.across.offset == from - 40.0, 'panned: Left scrolls the table across')
    app.widths = vec<f32>.alloc(&ac.heap, 0.0, 0)
    app.widths.push(150.0)
    app.widths.push(100.0)
    h.frame()
    h.frame()
    tk.check(across_is(&app, 0.0, 358.0, 358.0), 'panned: they fit again')
    app.wrapped = true
    app.widths = vec<f32>.alloc(&ac.heap, 0.0, 0)
    h.frame()
    h.frame()
    tk.check(across_is(&app, 0.0, 536.0, 536.0), 'panned: the area around scrolls')
}

fn main() {
    a_column_after_a_filling_one_narrows_as_far_as_the_pointer_moves()
    a_row_is_a_drag_out_source_and_the_table_keeps_its_clicks()
    columns_wider_than_the_table_scroll_across_with_their_headers()
    tk.report('table_selection')
}
