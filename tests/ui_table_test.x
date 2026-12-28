// ui/table.rs: tables with a fixed header and a virtualized body. Ports cpui's
// tests/integration/sorting.rs and table_selection.rs, and the doc examples of table.rs.
import cpui.core as core
import cpui.render as render
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0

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

// The index of the node of `role` named or valued `name`, or -1.
fn find(core.access_tree_t tree, int role, string name):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && ((n.has_label && n.label == name) || (n.has_value && n.value == name)) { return i }
        i += 1
    }
    return -1
}

// The nodes of `role`, in order.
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

// Where the text `value` is shown: its left and right edges.
fn x0(ptr<core.app_runner_t> runner, string value):f32 {
    return bounds_of(runner, core.ACCESS_ROLE_LABEL, value).x
}

fn x1(ptr<core.app_runner_t> runner, string value):f32 {
    var b = bounds_of(runner, core.ACCESS_ROLE_LABEL, value)
    return b.x + b.w
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < (0.01 as f32)
}

// ---------------------------------------------------------------------------
// table.rs doc examples: Sort
// ---------------------------------------------------------------------------

fn sort_test() {
    var sort = core.sort_ascending(0)
    check(sort.has && sort.direction == core.SORT_ASCENDING && core.sort_ascending(2).column == 2, 'Sort::ascending')
    check(core.sort_descending(0).direction == core.SORT_DESCENDING, 'Sort::descending')
    var d = core.sort_descending(0)
    check(d.order(-1) == 1 && d.order(1) == -1 && d.order(0) == 0 && sort.order(-1) == -1, 'Sort::order reverses when descending')
    var t = core.sort_toggled(core.sort_t{}, 1)
    check(t.has && t.column == 1 && t.direction == core.SORT_ASCENDING, 'toggled: none to ascending')
    t = core.sort_toggled(t, 1)
    check(t.has && t.direction == core.SORT_DESCENDING, 'toggled: ascending to descending')
    check(!core.sort_toggled(t, 1).has, 'toggled: descending to none')
    var other = core.sort_toggled(t, 0)
    check(other.has && other.column == 0 && other.direction == core.SORT_ASCENDING, 'toggled: another column starts ascending')
    var col = core.table_column_new('Name')
    check(col.width.kind == core.SIZING_GROW && col.align_to == core.ALIGN_START && !col.can_sort && !col.can_resize, 'TableColumn::new fills')
    var size = core.table_column_new('Size').w_px(80.0).align(core.ALIGN_END).sortable().resizable()
    check(size.width.kind == core.SIZING_FIXED && size.width.value == 80.0 && size.align_to == core.ALIGN_END && size.can_sort && size.can_resize, 'TableColumn builders')
}

// navigate, select_range and select_clicked: the selection rules of table.rs.
fn rules_test() {
    var keys = vec<int>.alloc(&ac.heap, 0, 0)
    keys.push(core.KEY_DOWN)
    var n = core.ui_table_navigate(keys, -1, 5, 2)
    check(n[0] == 0 && n[1] == -1 && !n[2], 'Down from none is the first row')
    n = core.ui_table_navigate(keys, 4, 5, 2)
    check(n[0] == 4, 'Down stops at the last row')
    keys[0] = core.KEY_UP
    var a = core.ui_table_navigate(keys, -1, 5, 2)
    var b = core.ui_table_navigate(keys, 0, 5, 2)
    check(a[0] == 4 && b[0] == 0, 'Up from none is the last row, stops at the first')
    keys[0] = core.KEY_PAGE_DOWN
    a = core.ui_table_navigate(keys, 1, 10, 4)
    b = core.ui_table_navigate(keys, 8, 10, 4)
    check(a[0] == 5 && b[0] == 9, 'PageDown steps a page')
    keys[0] = core.KEY_PAGE_UP
    a = core.ui_table_navigate(keys, 6, 10, 4)
    b = core.ui_table_navigate(keys, -1, 10, 4)
    check(a[0] == 2 && b[0] == 9, 'PageUp steps a page back')
    keys[0] = core.KEY_ENTER
    n = core.ui_table_navigate(keys, 3, 5, 2)
    check(n[0] == -1 && n[1] == 3, 'Enter activates the selected row')
    keys[0] = core.KEY_SELECT_ALL
    a = core.ui_table_navigate(keys, 3, 5, 2)
    check(a[2], 'SelectAll')
    keys[0] = core.KEY_HOME
    keys.push(core.KEY_DOWN)
    keys.push(core.KEY_ENTER)
    n = core.ui_table_navigate(keys, 3, 5, 2)
    check(n[0] == 1 && n[1] == 1, 'keys apply in order')

    var rows_set = vec<int>.alloc(&ac.heap, 0, 0)
    check(core.ui_table_select_range(&rows_set, 2, 4) && rows_set.len() == 3 && rows_set[0] == 2 && rows_set[2] == 4, 'select_range fills')
    check(!core.ui_table_select_range(&rows_set, 2, 4), 'select_range of the same rows changes nothing')
    check(core.ui_table_set_contains(&rows_set, 3) && !core.ui_table_set_contains(&rows_set, 5), 'contains')
    var anchor = -1
    check(core.ui_table_select_clicked(&rows_set, 1, -1, false, false, &anchor) && rows_set.len() == 1 && rows_set[0] == 1 && anchor == 1, 'a click selects one row')
    check(core.ui_table_select_clicked(&rows_set, 4, -1, true, false, &anchor) && rows_set.len() == 2 && rows_set[1] == 4 && anchor == 4, 'Command adds a row')
    check(core.ui_table_select_clicked(&rows_set, 3, -1, true, false, &anchor) && rows_set.len() == 3 && rows_set[1] == 3, 'Command inserts in order')
    check(core.ui_table_select_clicked(&rows_set, 3, -1, true, false, &anchor) && rows_set.len() == 2 && rows_set[0] == 1 && rows_set[1] == 4, 'Command removes a selected row')
    check(core.ui_table_select_clicked(&rows_set, 6, -1, false, true, &anchor) && rows_set.len() == 4 && rows_set[0] == 3 && rows_set[3] == 6 && anchor == 3, 'Shift selects from the anchor')
    check(!core.ui_table_select_clicked(&rows_set, -1, 5, false, false, &anchor) && rows_set.len() == 4, 'select_clicked: a secondary click inside keeps the selection')
    check(core.ui_table_select_clicked(&rows_set, -1, 0, false, false, &anchor) && rows_set.len() == 1 && rows_set[0] == 0 && anchor == 0, 'a secondary click outside selects the row')
}

// ---------------------------------------------------------------------------
// sorting.rs
// ---------------------------------------------------------------------------

type files_t = struct {
    [string; 3] names
    [int; 3] sizes
    core.sort_t sort
    int sort_changes
    bool bound
    vec<core.table_column_t> columns
}

fn files_swap(ptr<files_t> s, int a, int b) {
    var n = s.names[a]
    s.names[a] = s.names[b]
    s.names[b] = n
    var z = s.sizes[a]
    s.sizes[a] = s.sizes[b]
    s.sizes[b] = z
}

fn files_cmp(ptr<files_t> s, int a, int b):int {
    if s.sort.column == 0 {
        if s.names[a] < s.names[b] { return -1 }
        if s.names[a] > s.names[b] { return 1 }
        return 0
    }
    if s.sizes[a] < s.sizes[b] { return -1 }
    if s.sizes[a] > s.sizes[b] { return 1 }
    return 0
}

fn files_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<files_t>
    var changed = false
    var changed_p = &changed
    ui.column().p(10.0).w_px(400.0).children(fn(ptr<core.ui_core_t> ui) {
        var table = ui.table(s.columns, 3)
        if s.bound { table = table.sort(&s.sort) }
        var out = table.show(fn(ptr<core.ui_table_row_t> row, int i) {
            row.text(s.names[i]).show()
            var m = row.ui.text_mark()
            row.ui.write_int(s.sizes[i])
            row.text_written(m).show()
            row.text('').show()
        })
        *changed_p = out.sort_changed()
    })
    if changed {
        s.sort_changes += 1
        if s.sort.has {
            var i = 0
            for i < 3 {
                var j = 0
                for j < 2 - i {
                    if s.sort.order(files_cmp(s, j, j + 1)) > 0 { files_swap(s, j, j + 1) }
                    j += 1
                }
                i += 1
            }
        }
    }
}

fn files(ptr<files_t> s):core.app_runner_t {
    s.names[0] = 'b.txt'
    s.names[1] = 'c.txt'
    s.names[2] = 'a.txt'
    s.sizes[0] = 20
    s.sizes[1] = 5
    s.sizes[2] = 10
    s.columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    s.columns.push(core.table_column_new('Name').sortable())
    s.columns.push(core.table_column_new('Size').w_px(80.0).align(core.ALIGN_END).sortable())
    s.columns.push(core.table_column_new('Notes').w_px(80.0))
    var app = core.app_runner_app_new(s as anyptr, files_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 500.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

fn names_are(ptr<files_t> s, string a, string b, string c):bool {
    return s.names[0] == a && s.names[1] == b && s.names[2] == c
}

fn sorting_test() {
    // clicking_a_header_cycles_ascending_descending_and_off
    var s = files_t{bound: true}
    var runner = files(&s)
    click_node(&runner, core.ACCESS_ROLE_COLUMN_HEADER, 'Name')
    check(s.sort.has && s.sort.column == 0 && s.sort.direction == core.SORT_ASCENDING, 'header click sorts ascending')
    check(names_are(&s, 'a.txt', 'b.txt', 'c.txt'), 'rows sorted ascending')
    click_node(&runner, core.ACCESS_ROLE_COLUMN_HEADER, 'Name')
    check(s.sort.has && s.sort.direction == core.SORT_DESCENDING, 'second click sorts descending')
    check(names_are(&s, 'c.txt', 'b.txt', 'a.txt'), 'rows sorted descending')
    click_node(&runner, core.ACCESS_ROLE_COLUMN_HEADER, 'Name')
    check(!s.sort.has && s.sort_changes == 3, 'third click unsorts; three changes')

    // another_column_starts_ascending
    var s2 = files_t{bound: true}
    var r2 = files(&s2)
    click_node(&r2, core.ACCESS_ROLE_COLUMN_HEADER, 'Name')
    click_node(&r2, core.ACCESS_ROLE_COLUMN_HEADER, 'Name')
    click_node(&r2, core.ACCESS_ROLE_COLUMN_HEADER, 'Size')
    check(s2.sort.has && s2.sort.column == 1 && s2.sort.direction == core.SORT_ASCENDING, 'another column starts ascending')
    check(names_are(&s2, 'c.txt', 'a.txt', 'b.txt'), 'rows sorted by size')

    // only_sortable_columns_are_headers_and_they_report_the_direction
    var s3 = files_t{bound: true}
    var r3 = files(&s3)
    var tree = r3.ui.accessibility()
    var headers = all(tree, core.ACCESS_ROLE_COLUMN_HEADER)
    check(headers.len() == 2 && tree.nodes[headers[0]].label == 'Name' && tree.nodes[headers[1]].label == 'Size', 'only sortable columns are headers')
    check(!tree.nodes[find(tree, core.ACCESS_ROLE_COLUMN_HEADER, 'Name')].has_sort, 'unsorted header has no direction')
    click_node(&r3, core.ACCESS_ROLE_COLUMN_HEADER, 'Size')
    tree = r3.ui.accessibility()
    var size = tree.nodes[find(tree, core.ACCESS_ROLE_COLUMN_HEADER, 'Size')]
    check(size.has_sort && size.sort == core.ACCESS_SORT_ASCENDING, 'header reports ascending')
    click_node(&r3, core.ACCESS_ROLE_COLUMN_HEADER, 'Size')
    tree = r3.ui.accessibility()
    size = tree.nodes[find(tree, core.ACCESS_ROLE_COLUMN_HEADER, 'Size')]
    check(size.has_sort && size.sort == core.ACCESS_SORT_DESCENDING, 'header reports descending')

    // the_keyboard_sorts_a_focused_header
    var s4 = files_t{bound: true}
    var r4 = files(&s4)
    key(&r4, core.KEY_TAB)
    key(&r4, core.KEY_ENTER)
    check(s4.sort.has && s4.sort.column == 0 && s4.sort.direction == core.SORT_ASCENDING, 'Enter on a focused header sorts')
    key(&r4, core.KEY_SPACE)
    check(s4.sort.has && s4.sort.direction == core.SORT_DESCENDING, 'Space on a focused header sorts again')

    // without_a_binding_headers_stay_plain_text
    var s5 = files_t{bound: false}
    var r5 = files(&s5)
    check(all(r5.ui.accessibility(), core.ACCESS_ROLE_COLUMN_HEADER).len() == 0, 'without a binding headers stay plain text')
}

// ---------------------------------------------------------------------------
// table_selection.rs
// ---------------------------------------------------------------------------

type page_t = struct {
    vec<int> picked
    int last
    int changes
    bool shrunk
    bool unbound
    vec<core.table_column_t> columns
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    var rows = 8
    if s.shrunk { rows = 3 }
    var table = ui.table(s.columns, rows).row_height(20.0).h_px(240.0).selection(&s.picked)
    if !s.unbound { table = table.selected(&s.last) }
    var result = table.show(fn(ptr<core.ui_table_row_t> row, int i) {
        var ui = row.cell_begin()
        var m = ui.text_mark()
        ui.write_str('第 ')
        ui.write_int(i)
        ui.write_str(' 行')
        ui.text_written(m).show()
        row.cell_end()
    })
    if result.changed() { s.changes += 1 }
}

fn page(ptr<page_t> s):core.app_runner_t {
    s.picked = vec<int>.alloc(&ac.heap, 0, 0)
    s.last = -1
    s.columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    s.columns.push(core.table_column_new('名称'))
    var app = core.app_runner_app_new(s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

fn click_row(ptr<core.app_runner_t> runner, int row, bool command, bool shift) {
    var tree = runner.ui.accessibility()
    var rows = all(tree, core.ACCESS_ROLE_ROW)
    var b = tree.nodes[rows[row]].bounds
    runner.push_modifiers(shift, command)
    click_at(runner, b.x + b.w / 2.0, b.y + b.h / 2.0)
    runner.push_modifiers(false, false)
}

fn picked_is(ptr<page_t> s, int a, int b, int c):bool {
    var want = 0
    if a >= 0 { want += 1 }
    if b >= 0 { want += 1 }
    if c >= 0 { want += 1 }
    if s.picked.len() != want { return false }
    if a >= 0 && s.picked[0] != a { return false }
    if b >= 0 && s.picked[1] != b { return false }
    if c >= 0 && s.picked[2] != c { return false }
    return true
}

fn selection_test() {
    // clicks_select_one_row_toggle_with_command_and_extend_with_shift
    var s = page_t{}
    var runner = page(&s)
    click_row(&runner, 1, false, false)
    check(picked_is(&s, 1, -1, -1) && s.last == 1, 'a click selects one row')
    click_row(&runner, 4, true, false)
    check(picked_is(&s, 1, 4, -1), 'Command adds a row')
    click_row(&runner, 4, true, false)
    check(picked_is(&s, 1, -1, -1), 'Command removes it again')
    click_row(&runner, 6, false, true)
    check(picked_is(&s, 4, 5, 6), 'Shift selects from the last anchor')
    click_row(&runner, 2, false, true)
    check(picked_is(&s, 2, 3, 4), 'Shift selects back from the anchor')
    click_row(&runner, 0, false, false)
    check(picked_is(&s, 0, -1, -1), 'a plain click selects one row again')
    var tree = runner.ui.accessibility()
    var rows = all(tree, core.ACCESS_ROLE_ROW)
    check(tree.nodes[rows[0]].has_selected && tree.nodes[rows[0]].selected && tree.nodes[rows[1]].has_selected && !tree.nodes[rows[1]].selected, 'rows report their selection')

    // the_keyboard_moves_extends_and_selects_all
    var k = page_t{}
    var kr = page(&k)
    click_row(&kr, 2, false, false)
    key(&kr, core.KEY_DOWN)
    check(picked_is(&k, 3, -1, -1), 'Down moves the selection')
    kr.push_modifiers(true, false)
    key(&kr, core.KEY_DOWN)
    key(&kr, core.KEY_DOWN)
    check(picked_is(&k, 3, 4, 5), 'Shift with an arrow extends from the anchor')
    key(&kr, core.KEY_UP)
    check(picked_is(&k, 3, 4, -1), 'Shift with Up shrinks it')
    kr.push_modifiers(false, false)
    key(&kr, core.KEY_SELECT_ALL)
    check(k.picked.len() == 8 && k.picked[0] == 0 && k.picked[7] == 7, 'SelectAll selects every row')
    var changes = k.changes
    key(&kr, core.KEY_SELECT_ALL)
    frame(&kr)
    check(k.changes == changes, 'SelectAll again changes nothing')

    // rows_that_are_gone_leave_the_selection
    var g = page_t{}
    var gr = page(&g)
    click_row(&gr, 6, false, false)
    var before = g.changes
    g.shrunk = true
    frame(&gr)
    check(g.picked.len() == 0 && g.last == -1, 'rows that are gone leave the selection')
    check(g.changes > before, 'reported as a change')
    g.shrunk = false
    frame(&gr)
    check(g.picked.len() == 0 && g.last == -1, 'rows that come back stay deselected')
    click_row(&gr, 1, false, true)
    check(picked_is(&g, 1, -1, -1), 'Shift selects from the target as the anchor is gone')

    // a_secondary_click_keeps_a_selection_it_lands_on
    var c = page_t{}
    var cr = page(&c)
    click_row(&cr, 1, false, false)
    click_row(&cr, 3, false, true)
    var ctree = cr.ui.accessibility()
    var crows = all(ctree, core.ACCESS_ROLE_ROW)
    var b2 = ctree.nodes[crows[2]].bounds
    var b6 = ctree.nodes[crows[6]].bounds
    cr.push_pointer_move(b2.x + b2.w / 2.0, b2.y + b2.h / 2.0)
    frame(&cr)
    cr.ui.ctx.input.secondary = true
    frame(&cr)
    frame(&cr)
    check(picked_is(&c, 1, 2, 3), 'a secondary click inside keeps the selection')
    cr.push_pointer_move(b6.x + b6.w / 2.0, b6.y + b6.h / 2.0)
    frame(&cr)
    cr.ui.ctx.input.secondary = true
    frame(&cr)
    frame(&cr)
    check(picked_is(&c, 6, -1, -1), 'a secondary click outside selects its row')

    // without_a_selection_keys_start_from_the_end_they_point_to
    [int; 6] keys = [core.KEY_DOWN, core.KEY_PAGE_DOWN, core.KEY_HOME, core.KEY_UP, core.KEY_PAGE_UP, core.KEY_END]
    [int; 6] want = [0, 0, 0, 7, 7, 7]
    var i = 0
    for i < 6 {
        var p = page_t{}
        var pr = page(&p)
        key(&pr, core.KEY_TAB)
        key(&pr, keys[i])
        check(p.last == want[i], 'without a selection keys start from the end they point to')
        i += 1
    }
}

// Wide: a resizable first column of 120, end-aligned, and a filling one.
type wide_t = struct {
    vec<core.table_column_t> columns
    vec<f32> widths
    bool bound
}

fn wide_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<wide_t>
    var table = ui.table(s.columns, 3).row_height(20.0)
    if s.bound { table = table.column_widths(&s.widths) }
    table.show(fn(ptr<core.ui_table_row_t> row, int i) {
        var m = row.ui.text_mark()
        row.ui.write_str('甲')
        row.ui.write_int(i)
        row.text_written(m).show()
        var n = row.ui.text_mark()
        row.ui.write_str('乙')
        row.ui.write_int(i)
        row.text_written(n).show()
    })
}

fn wide(ptr<wide_t> s, bool end_aligned):core.app_runner_t {
    s.columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    var first = core.table_column_new('名称').w_px(120.0).resizable()
    if end_aligned { first = first.align(core.ALIGN_END) }
    s.columns.push(first)
    s.columns.push(core.table_column_new('大小'))
    s.widths = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    var app = core.app_runner_app_new(s as anyptr, wide_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

fn drag(ptr<core.app_runner_t> runner, f32 from, f32 x) {
    runner.push_pointer_move(from, 11.0)
    runner.push_pointer_down(from, 11.0)
    frame(runner)
    runner.push_pointer_move(x, 11.0)
    frame(runner)
    runner.push_pointer_up(x, 11.0)
    frame(runner)
    frame(runner)
}

fn resize_test() {
    // dragging_a_header_edge_resizes_the_column
    var s = wide_t{}
    var runner = wide(&s, true)
    check(near(x0(&runner, '大小'), 145.0) && near(x0(&runner, '乙0'), 145.0), 'border 1, padding 12, first column 120, gap 12')
    check(near(x1(&runner, '名称'), 133.0) && near(x1(&runner, '甲0'), 133.0), 'the handle takes nothing from its column')
    drag(&runner, 139.5, 219.5)
    check(near(x0(&runner, '大小'), 225.0) && near(x0(&runner, '乙0'), 225.0), "the handle's centre follows the pointer: 80 wider")
    drag(&runner, 219.5, 20.0)
    check(near(x0(&runner, '大小'), 65.0) && near(x0(&runner, '乙0'), 65.0), 'not below the minimum width of 40')
    // The handle is now at 13 + 40 + 6.5: a double click restores the declared width.
    click_at(&runner, 59.5, 11.0)
    click_at(&runner, 59.5, 11.0)
    frame(&runner)
    check(near(x0(&runner, '乙0'), 145.0), 'a double click restores the declared width')

    // column_widths_can_be_bound_to_the_application
    var k = wide_t{bound: true}
    var kr = wide(&k, false)
    check(k.widths.len() == 2 && k.widths[0] == -1.0 && k.widths[1] == -1.0, 'columns never dragged are negative')
    kr.push_pointer_move(139.5, 11.0)
    kr.push_pointer_down(139.5, 11.0)
    frame(&kr)
    check(k.widths[0] == -1.0 && k.widths[1] == -1.0, 'a press alone records no width')
    kr.push_pointer_move(219.5, 11.0)
    frame(&kr)
    kr.push_pointer_up(219.5, 11.0)
    frame(&kr)
    frame(&kr)
    check(k.widths[0] == 200.0 && k.widths[1] == -1.0, 'a drag writes the bound widths')
    check(near(x0(&kr, '乙0'), 225.0), 'and the column is that wide')
    k.widths[0] = 60.0
    frame(&kr)
    frame(&kr)
    check(near(x0(&kr, '乙0'), 85.0), "the application's widths are used")

    // the_keyboard_resizes_a_column_from_its_edge
    var e = wide_t{}
    var er = wide(&e, true)
    frame(&er)
    var tree = er.ui.accessibility()
    var edge = tree.nodes[find(tree, core.ACCESS_ROLE_SPLITTER, '名称')]
    check(edge.has_numeric && edge.numeric_value == 120.0 && edge.numeric_min == 40.0 && edge.numeric_max >= 120.0, 'the edge is a splitter at the column width')
    key(&er, core.KEY_TAB)
    key(&er, core.KEY_RIGHT)
    frame(&er)
    check(near(x0(&er, '乙0'), 161.0), 'Right widens by a step')
    tree = er.ui.accessibility()
    check(tree.nodes[find(tree, core.ACCESS_ROLE_SPLITTER, '名称')].numeric_value == 136.0, 'the splitter reports the new width')
    var i = 0
    for i < 8 {
        key(&er, core.KEY_LEFT)
        i += 1
    }
    frame(&er)
    check(near(x0(&er, '乙0'), 65.0), 'not below the minimum width of 40')
    key(&er, core.KEY_ENTER)
    frame(&er)
    check(near(x0(&er, '乙0'), 145.0), 'Enter restores the declared width')
}

// AfterFill: a resizable column after a filling one.
type after_fill_t = struct {
    vec<core.table_column_t> columns
    vec<f32> widths
}

fn after_fill_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<after_fill_t>
    ui.table(s.columns, 0).column_widths(&s.widths).show(fn(ptr<core.ui_table_row_t> row, int i) {})
}

fn after_fill_test() {
    var s = after_fill_t{}
    s.columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    s.columns.push(core.table_column_new('名称'))
    s.columns.push(core.table_column_new('大小').w_px(200.0).resizable())
    s.widths = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    var app = core.app_runner_app_new(&s as anyptr, after_fill_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    // The column ends at 400 - 13; its handle is centered 6.5 past that.
    runner.push_pointer_move(393.5, 11.0)
    runner.push_pointer_down(393.5, 11.0)
    frame(&runner)
    runner.push_pointer_move(383.5, 11.0)
    frame(&runner)
    frame(&runner)
    frame(&runner)
    check(s.widths.len() == 2 && s.widths[0] == -1.0 && s.widths[1] == 190.0, 'a column after a filling one narrows as far as the pointer moves')
}

// Panned: columns of 300 and 200 in the 360 beside a 40 strip.
type panned_t = struct {
    vec<core.table_column_t> columns
    vec<f32> widths
    bool wrapped
    bool has_across
    core.scroll_metrics_t across
    u64 table
}

fn panned_table(ptr<core.ui_core_t> ui, ptr<panned_t> s) {
    var table = ui.table(s.columns, 1).column_widths(&s.widths).show(fn(ptr<core.ui_table_row_t> row, int i) {
        row.text('甲').show()
        row.text('乙').show()
    })
    s.table = table.response.id
    var m = ui.scroll_metrics_x(table.response.id)
    s.has_across = m[0]
    s.across = m[1]
}

fn panned_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<panned_t>
    ui.row().w_fill().gap(0.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(40.0).children(fn(ptr<core.ui_core_t> ui) {})
        ui.column().fill().children(fn(ptr<core.ui_core_t> ui) {
            if s.wrapped {
                ui.scroll().flex_row().w_fill().children(fn(ptr<core.ui_core_t> ui) {
                    panned_table(ui, s)
                })
            } else {
                panned_table(ui, s)
            }
        })
    })
}

fn across_is(ptr<panned_t> s, f32 offset, f32 viewport, f32 extent):bool {
    return s.has_across && near(s.across.offset, offset) && near(s.across.viewport, viewport) && near(s.across.extent, extent)
}

fn panned_test() {
    var s = panned_t{}
    s.columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    s.columns.push(core.table_column_new('名称').w_px(300.0).resizable())
    s.columns.push(core.table_column_new('大小').w_px(200.0).resizable())
    s.widths = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    var app = core.app_runner_app_new(&s as anyptr, panned_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    frame(&runner)
    check(across_is(&s, 0.0, 358.0, 536.0), 'the table keeps its place and scrolls across')
    // The wheel over the header scrolls as over the rows.
    runner.push_pointer_move(200.0, 11.0)
    runner.push_scroll(0.0, 40.0, false)
    frame(&runner)
    frame(&runner)
    check(near(x0(&runner, '大小'), 325.0) && near(x0(&runner, '乙'), 325.0), 'the wheel over the header scrolls header and rows')
    // Then the table, which Left and Right scroll.
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    var eb = bounds_of(&runner, core.ACCESS_ROLE_SPLITTER, '大小')
    check(eb.x + eb.w <= 400.0, 'the second edge is revealed when focused')
    key(&runner, core.KEY_TAB)
    var from = s.across.offset
    key(&runner, core.KEY_LEFT)
    frame(&runner)
    check(near(s.across.offset, from - 40.0), 'Left scrolls a wide table across')
    s.widths[0] = 150.0
    s.widths[1] = 100.0
    frame(&runner)
    frame(&runner)
    check(across_is(&s, 0.0, 358.0, 358.0), 'they fit again')
    s.wrapped = true
    s.widths = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    frame(&runner)
    frame(&runner)
    check(across_is(&s, 0.0, 536.0, 536.0), 'the area around scrolls')
}

fn main() {
    sort_test()
    rules_test()
    sorting_test()
    selection_test()
    resize_test()
    after_fill_test()
    panned_test()
    println(g_pass, 'passed,', g_fail, 'failed')
}
