mod core

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.render as render
import cpui.icons as icons

// Port of crates/cpui/src/ui/table.rs: tables with a fixed header and a virtualized body,
// declared cell by cell.
//
//   var columns = vec<table_column_t>...  // table_column_new('Name').w_fill(), table_column_new('Size').w_px(80).align(ALIGN_END)
//   var table = ui.table(columns, rows).selected(&selected).show(fn(ptr<ui_table_row_t> row, int i) {
//       row.text(names[i]).show()
//       row.text(sizes[i]).show()
//   })
//
// Rust's Option<usize> is an int with -1 for None; a BTreeSet<usize> of rows is a vec<int> kept
// sorted ascending without duplicates (the application's vec must come from vec.alloc).

// ---------------------------------------------------------------------------
// Sort
// ---------------------------------------------------------------------------

// SortDirection.
pub const SORT_ASCENDING = 0
pub const SORT_DESCENDING = 1

// Option<Sort>: a table's sort column and direction; `has` false is None. The application sorts
// the rows; the table does not.
pub type sort_t = struct {
    bool has
    int column
    int direction
}

// Sort::ascending: sorts column `column`, smallest first.
pub fn sort_ascending(int column):sort_t {
    return sort_t{has: true, column: column, direction: SORT_ASCENDING}
}

// Sort::descending: sorts column `column`, largest first.
pub fn sort_descending(int column):sort_t {
    return sort_t{has: true, column: column, direction: SORT_DESCENDING}
}

// Sort::order: reverses `ordering` (-1, 0 or 1), the ascending comparison of two rows, when the
// direction is descending.
pub fn sort_t.order(self, int ordering):int {
    if self.direction == SORT_DESCENDING { return -ordering }
    return ordering
}

// Sort::toggled: the sort after a click on a header: ascending, then descending, then none.
pub fn sort_toggled(sort_t current, int column):sort_t {
    if current.has && current.column == column {
        if current.direction == SORT_ASCENDING { return sort_descending(column) }
        return sort_t{}
    }
    return sort_ascending(column)
}

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

// The most a table's height grows to fit its rows, at the default text size.
fn ui_table_max_height():f32 { return 240.0 }
// Space between columns, and before the first and after the last.
pub fn ui_table_column_gap():f32 { return 12.0 }
// The width of the resize handle in the gap after a column.
fn ui_table_resize_handle():f32 { return 7.0 }
// The least width a column fills or is dragged to.
pub fn ui_table_min_column():f32 { return 40.0 }
// How far Left and Right scroll a wide table across.
fn ui_table_across_step():f32 { return 40.0 }
// resizable::STEP: how far an arrow key widens or narrows a column.
fn ui_table_resizable_step():f32 { return 16.0 }

// ---------------------------------------------------------------------------
// TableColumn
// ---------------------------------------------------------------------------

// TableColumn: title, width and alignment.
pub type table_column_t = struct {
    string title
    sizing_t width
    int align_to
    bool can_sort
    bool can_resize
}

// TableColumn::new: a column headed `title`. Columns without a set width share the remaining
// width.
pub fn table_column_new(string title):table_column_t {
    return table_column_t{title: title, width: sizing_fill(), align_to: ALIGN_START}
}

// TableColumn::w: the width; w_px is a fixed width.
pub fn table_column_t.w(self, sizing_t width):table_column_t {
    var c = self
    c.width = width
    return c
}

pub fn table_column_t.w_px(self, f32 width):table_column_t {
    return self.w(sizing_fixed(width))
}

// TableColumn::w_fill: takes the remaining width, at least 40 logical pixels.
pub fn table_column_t.w_fill(self):table_column_t {
    return self.w(sizing_fill())
}

// TableColumn::align: the horizontal alignment of the content: start (default), center or end.
pub fn table_column_t.align(self, int align):table_column_t {
    var c = self
    c.align_to = align
    return c
}

// TableColumn::sortable: with Table::sort bound, a click on the header, or Space or Enter while it
// is focused, cycles ascending, descending and unsorted.
pub fn table_column_t.sortable(self):table_column_t {
    var c = self
    c.can_sort = true
    return c
}

// TableColumn::resizable: the user resizes the column by dragging its header's right edge; a
// double click there restores the declared width. The edge is also a Tab stop after the header.
pub fn table_column_t.resizable(self):table_column_t {
    var c = self
    c.can_resize = true
    return c
}

// TableColumn::cell: `width` is the user's dragged width, negative if never dragged.
fn table_column_t.cell(*self, f32 width):style_t {
    var sizing = self.width
    if self.can_resize && width >= (0.0 as f32) { sizing = sizing_fixed(width) }
    var style = style_row().w(sizing)
    if sizing.kind == SIZING_GROW { style = style.min_w(ui_table_min_column()) }
    if self.align_to == ALIGN_CENTER { return style.justify_center() }
    if self.align_to == ALIGN_END { return style.justify_end() }
    return style
}

// widths.get(i).copied().unwrap_or(-1.0)
fn ui_table_width_at(ptr<vec<f32>> widths, int i):f32 {
    if i < widths.len() { return (*widths)[i] }
    return -1.0 as f32
}

// content_width: the least width the columns take: their fixed widths, MIN_COLUMN for the
// others, and the gaps before, between and after them.
fn ui_table_content_width(vec<table_column_t> columns, ptr<vec<f32>> widths):f32 {
    var sum = 0.0 as f32
    var i = 0
    var n = columns.len()
    for i < n {
        var cell = columns[i].cell(ui_table_width_at(widths, i))
        if cell.width.kind == SIZING_FIXED {
            sum += cell.width.value
        } else {
            sum += ui_table_min_column()
        }
        i += 1
    }
    return sum + ui_table_column_gap() * ((n + 1) as f32)
}

// ---------------------------------------------------------------------------
// The selected rows: a sorted vec<int> for Rust's BTreeSet<usize>
// ---------------------------------------------------------------------------

// The first index in data[0..len) whose row is at least `value` (data ascending).
pub asm ui_table_lower_bound(anyptr data, int len, int value):int {
    i64 lo = 0
    i64 hi = len
next:
    BGE lo, hi, done
    i64 mid = ADD lo, hi
    mid = SHR mid, 1
    i64 v = LD [data + mid * 8]
    BGE v, value, upper
    lo = ADD mid, 1
    JMP next
upper:
    hi = MOV mid
    JMP next
done:
    RET lo
}

// Writes first, first + 1, .. to `count` rows at data.
pub asm ui_table_fill_range(anyptr data, int first, int count) {
    i64 i = 0
    i64 v = first
    anyptr p = data
next:
    BGE i, count, done
    [p] = ST v
    p = ADD p, 8
    v = ADD v, 1
    i = ADD i, 1
    JMP next
done:
    RET
}

fn ui_table_set_data(ptr<vec<int>> rows_set):anyptr {
    return (rows_set as anyptr as ptr<vec_t>).data
}

// set.contains(&row)
pub fn ui_table_set_contains(ptr<vec<int>> rows_set, int row):bool {
    var n = rows_set.len()
    if n == 0 { return false }
    var at = ui_table_lower_bound(ui_table_set_data(rows_set), n, row)
    return at < n && (*rows_set)[at] == row
}

// set.remove(&row): whether it was there.
fn ui_table_set_remove(ptr<vec<int>> rows_set, int row):bool {
    var n = rows_set.len()
    if n == 0 { return false }
    var data = ui_table_set_data(rows_set)
    var at = ui_table_lower_bound(data, n, row)
    if at >= n || (*rows_set)[at] != row { return false }
    var p = (data as int + at * 8) as anyptr
    libc.memmove(p, (p as int + 8) as anyptr, ((n - at - 1) * 8) as u64)
    frame_vec_truncate(rows_set, n - 1)
    return true
}

// set.insert(row) of a row not in the set.
fn ui_table_set_insert(ptr<vec<int>> rows_set, int row):void {
    var n = rows_set.len()
    var at = 0
    if n > 0 { at = ui_table_lower_bound(ui_table_set_data(rows_set), n, row) }
    rows_set.push(row)
    var data = ui_table_set_data(rows_set)
    if at < n {
        var p = (data as int + at * 8) as anyptr
        libc.memmove((p as int + 8) as anyptr, p, ((n - at) * 8) as u64)
        (*rows_set)[at] = row
    }
}

// select_range: makes the selection exactly first..=last; whether it changed.
pub fn ui_table_select_range(ptr<vec<int>> rows_set, int first, int last):bool {
    var n = rows_set.len()
    // Distinct rows from `first` to `last`, as many as the range holds, are all of it.
    var same = n > 0 && (*rows_set)[0] == first && (*rows_set)[n - 1] == last && n == last - first + 1
    if !same {
        var count = last - first + 1
        var data = frame_vec_overwrite(rows_set, count)
        ui_table_fill_range(data, first, count)
    }
    return !same
}

// select_clicked: updates a multiple selection for this frame's click. Command toggles the row
// clicked, Shift selects from the anchor to it, a plain click selects it alone; a secondary click
// selects the row unless it is selected. Returns whether the selection changed.
pub fn ui_table_select_clicked(ptr<vec<int>> rows_set, int clicked, int secondary, bool command, bool shift, ptr<int> anchor):bool {
    if clicked >= 0 {
        if command {
            if !ui_table_set_remove(rows_set, clicked) { ui_table_set_insert(rows_set, clicked) }
            *anchor = clicked
            return true
        }
        if shift {
            var from = *anchor
            if from < 0 { from = clicked }
            var lo = from
            var hi = clicked
            if hi < lo {
                lo = clicked
                hi = from
            }
            return ui_table_select_range(rows_set, lo, hi)
        }
        *anchor = clicked
        return ui_table_select_range(rows_set, clicked, clicked)
    }
    // A secondary click inside the selection keeps it for a context menu.
    if secondary >= 0 && !ui_table_set_contains(rows_set, secondary) {
        *anchor = secondary
        return ui_table_select_range(rows_set, secondary, secondary)
    }
    return false
}

// navigate: follows the keys from `before` (-1 for none) among `rows` (> 0) rows, `page` to a
// page. Returns the row moved to, the row activated with Enter (each -1 for none) and whether
// SelectAll was pressed.
pub fn ui_table_navigate(vec<int> keys, int before, int rows, int page):(int, int, bool) {
    var moved = -1
    var activated = -1
    var select_all = false
    var i = 0
    for i < keys.len() {
        var key = keys[i]
        i += 1
        var current = moved
        if current < 0 { current = before }
        var next = 0
        if key == KEY_DOWN {
            if current < 0 {
                next = 0
            } else {
                next = current + 1
                if next > rows - 1 { next = rows - 1 }
            }
        } else if key == KEY_UP {
            if current < 0 {
                next = rows - 1
            } else {
                next = current - 1
                if next < 0 { next = 0 }
            }
        } else if key == KEY_PAGE_DOWN {
            if current < 0 {
                next = 0
            } else {
                next = current + page
                if next > rows - 1 { next = rows - 1 }
            }
        } else if key == KEY_PAGE_UP {
            if current < 0 {
                next = rows - 1
            } else {
                next = current - page
                if next < 0 { next = 0 }
            }
        } else if key == KEY_HOME {
            next = 0
        } else if key == KEY_END {
            next = rows - 1
        } else if key == KEY_ENTER {
            activated = current
            continue
        } else if key == KEY_SELECT_ALL {
            select_all = true
            continue
        } else {
            continue
        }
        moved = next
    }
    return (moved, activated, select_all)
}

// ---------------------------------------------------------------------------
// Table, TableResponse
// ---------------------------------------------------------------------------

// TableResponse: a table's interaction result for one frame. `activated` is the row
// double-clicked or activated with Enter while the table is focused, `hovered` the row under the
// mouse pointer (each -1 for none), `sorted` whether the user changed the sort (sort_changed).
pub type ui_table_response_t = struct {
    ui_core_response_t response
    int activated
    int hovered
    bool sorted
}

// TableResponse::sort_changed: whether the user changed the sort this frame, by a header or its
// keys. The table does not reorder rows: declare them sorted when it is true.
pub fn ui_table_response_t.sort_changed(self):bool {
    return self.sorted
}

// TableResponse::changed: whether the user changed the selection this frame.
pub fn ui_table_response_t.changed(self):bool {
    return self.response.changed
}

// Table: a table being declared; created by Ui::table, placed by show.
pub type ui_table_t = struct {
    ptr<ui_core_t> ui
    vec<table_column_t> columns
    int rows
    f32 row_h
    bool has_height
    sizing_t height
    // Bindings; null when not bound.
    ptr<int> bound_selected
    ptr<vec<int>> bound_selection
    ptr<sort_t> bound_sort
    ptr<vec<f32>> bound_widths
    scroll_setup_t setup
}

// Ui::table: a table of `rows` rows under the `columns` headers. Rows are the theme's row height
// and only those in view are built; it is as tall as its rows up to 240 logical pixels, scrolling
// beyond. Up, Down, Page Up, Page Down, Home and End move the selection while it is focused;
// Enter activates it.
pub fn ui_core_t.table(*self, vec<table_column_t> columns, int rows):ui_table_t {
    return ui_table_t{ui: self, columns: columns, rows: rows, row_h: self.theme.row_height}
}

// Table::row_height: the row height in logical pixels; it grows with the text size as the
// theme's heights do.
pub fn ui_table_t.row_height(self, f32 row_height):ui_table_t {
    var t = self
    var px = row_height
    if !(px > (1.0 as f32)) { px = 1.0 }
    t.row_h = t.ui.theme.taller(px)
    return t
}

// Table::h: the height, header included.
pub fn ui_table_t.h(self, sizing_t height):ui_table_t {
    var t = self
    t.has_height = true
    t.height = height
    return t
}

pub fn ui_table_t.h_px(self, f32 height):ui_table_t {
    return self.h(sizing_fixed(height))
}

// Table::h_fill: takes the remaining height.
pub fn ui_table_t.h_fill(self):ui_table_t {
    return self.h(sizing_fill())
}

// Table::scrollbar: when the scrollbar shows.
pub fn ui_table_t.scrollbar(self, int show):ui_table_t {
    var t = self
    t.setup.show = show
    return t
}

// Table::scrollbar_gutter: keeps room for the scrollbar.
pub fn ui_table_t.scrollbar_gutter(self):ui_table_t {
    var t = self
    t.setup.gutter = true
    return t
}

// Table::snap_start / snap_center / snap_end: the rows a scroll comes to rest on.
pub fn ui_table_t.snap_start(self):ui_table_t {
    var t = self
    t.setup.has_snap = true
    t.setup.snap = ALIGN_START
    return t
}

pub fn ui_table_t.snap_center(self):ui_table_t {
    var t = self
    t.setup.has_snap = true
    t.setup.snap = ALIGN_CENTER
    return t
}

pub fn ui_table_t.snap_end(self):ui_table_t {
    var t = self
    t.setup.has_snap = true
    t.setup.snap = ALIGN_END
    return t
}

// Table::selected: binds the selected row (-1 for none). Without it the table keeps its own.
pub fn ui_table_t.selected(self, ptr<int> row):ui_table_t {
    var t = self
    t.bound_selected = row
    return t
}

// Table::selection: binds a multiple selection, kept sorted: Command toggles a row, Shift
// selects a range, Shift with the arrow keys extends it and SelectAll selects every row.
pub fn ui_table_t.selection(self, ptr<vec<int>> rows):ui_table_t {
    var t = self
    t.bound_selection = rows
    return t
}

// Table::column_widths: binds the widths of resizable columns, -1 where never dragged.
pub fn ui_table_t.column_widths(self, ptr<vec<f32>> widths):ui_table_t {
    var t = self
    t.bound_widths = widths
    return t
}

// Table::sort: binds the sort, which clicks on sortable headers change.
pub fn ui_table_t.sort(self, ptr<sort_t> sort):ui_table_t {
    var t = self
    t.bound_sort = sort
    return t
}

// The table's own column widths, kept under (table, "widths") when not bound.
type ui_table_widths_t = struct {
    bool made
    vec<f32> values
}

// Drop for the kept widths.
fn ui_table_widths_drop(anyptr p):void {
    var kept = p as ptr<ui_table_widths_t>
    if kept.made { kept.values.deinit() }
}

// Table::show: places the table, calling `row` for each row in view with its index.
pub fn ui_table_t.show(self, fn(ptr<ui_table_row_t>, int):void row):ui_table_response_t {
    var ui = self.ui
    var columns = self.columns
    var rows = self.rows
    var row_height = self.row_h
    var setup = self.setup
    var t = &ui.theme
    var table = ui.next_id(UI_KIND_TABLE)
    var kept_selected = self.bound_selected
    if kept_selected == null { kept_selected = ui.local_mut_pair(table, 'selected', -1) }
    var selected = *kept_selected
    // A row past the end is gone; should rows come back, that index is another record.
    var dropped = selected >= 0 && selected >= rows
    if dropped { selected = -1 }
    var keys = ui_core_keyset_of(KEY_UP) | ui_core_keyset_of(KEY_DOWN) | ui_core_keyset_of(KEY_PAGE_UP) | ui_core_keyset_of(KEY_PAGE_DOWN) | ui_core_keyset_of(KEY_HOME) | ui_core_keyset_of(KEY_END) | ui_core_keyset_of(KEY_ENTER)
    var selection = self.bound_selection
    if selection != null { keys = keys | ui_core_keyset_of(KEY_SELECT_ALL) }
    // Columns wider than the table scroll across, which Left and Right then do.
    var across = context_across(table)
    var across_at = ui.ctx.find_scroll_index(across)
    var wide = across_at >= 0 && ui.ctx.scrolls[across_at].state.overflows()
    if wide { keys = keys | ui_core_keyset_of(KEY_LEFT) | ui_core_keyset_of(KEY_RIGHT) }
    var focus = ui.take_focus(table, keys)
    var focused = focus[0]
    var ring = focus[1]
    if focused && wide {
        var step = 0.0 as f32
        var wk = ui.ctx.input.widget_keys()
        var k = 0
        for k < wk.len() {
            if wk[k] == KEY_LEFT {
                step -= ui_table_across_step()
            } else if wk[k] == KEY_RIGHT {
                step += ui_table_across_step()
            }
            k += 1
        }
        if step != (0.0 as f32) {
            var state = &ui.ctx.scrolls[across_at].state
            var end = state.extent - state.viewport
            if end < (0.0 as f32) { end = 0.0 }
            var to = state.offset + step
            if to < (0.0 as f32) { to = 0.0 }
            if to > end { to = end }
            state.offset = to
            ui.ctx.stop_scrolling(across)
        }
    }
    var response = ui.respond(table, !ui.disabled)
    var before = selected
    // The rows' positions are kept under the table's own id, so that its response reads and sets
    // them.
    var table_at = ui.ctx.find_scroll_index(table)
    var has_viewport = table_at >= 0
    var page = 1
    if has_viewport {
        var fit = libc.floorf(ui.ctx.scrolls[table_at].state.viewport / row_height) as int
        if fit > page { page = fit }
    }
    var moved = -1
    var activated = -1
    var select_all = false
    if focused && rows > 0 {
        var nav = ui_table_navigate(ui.ctx.input.widget_keys(), before, rows, page)
        moved = nav[0]
        activated = nav[1]
        select_all = nav[2]
    }
    // Shift selects from the anchor, the row last selected without Shift, to the target.
    var shift = ui.ctx.input.shift
    var command = ui.ctx.input.command
    var anchor_kept = ui.local_mut_pair(table, 'anchor', -1)
    var anchor = *anchor_kept
    if anchor >= rows { anchor = -1 }
    var selection_changed = false
    if selection != null {
        // Rows that are gone are at the end: found without a walk of every selected row.
        var n = selection.len()
        if n > 0 && (*selection)[n - 1] >= rows {
            frame_vec_truncate(selection, ui_table_lower_bound(ui_table_set_data(selection), n, rows))
            selection_changed = true
        }
        if moved >= 0 {
            var from = moved
            if shift && anchor >= 0 { from = anchor }
            var lo = from
            var hi = moved
            if hi < lo {
                lo = moved
                hi = from
            }
            if ui_table_select_range(selection, lo, hi) { selection_changed = true }
            if !shift { anchor = moved }
        }
        if select_all && rows > 0 {
            if ui_table_select_range(selection, 0, rows - 1) { selection_changed = true }
        }
    }
    var highlighted = before
    if moved >= 0 { highlighted = moved }
    var seen_kept = ui.local_mut_pair(table, 'seen', -1)
    var seen = *seen_kept
    var reveal = moved
    if reveal < 0 && highlighted != seen { reveal = highlighted }
    // Header, separator, rows, the frame's own edges, and room for a bar across that keeps its
    // own, or that has no rows to lie over.
    var across_bar = setup
    across_bar.gutter = setup.gutter || rows == 0
    var bar = across_bar.make_room(style_default(), false, wide).padding.bottom
    var fitted = ((rows + 1) as f32) * row_height + (3.0 as f32) + bar
    var tallest = t.taller_rows(ui_table_max_height())
    var height = sizing_fixed(fitted)
    if tallest < fitted { height = sizing_fixed(tallest) }
    if self.has_height { height = self.height }
    var disabled = ui.disabled
    var frame = style_column().w_fill().h(height).p(1.0).border(1.0, t.border).rounded(t.radius).focus_ring(*t, ring).dimmed(*t, disabled)
    var node = ui.open_plain(frame)
    ui.widget_add(table, node)
    var row_style = style_row().w_fill().px(ui_table_column_gap()).with_gap(ui_table_column_gap())
    var clicked = -1
    var secondary = -1
    var hovered = -1
    var sorted = -1
    var widths = self.bound_widths
    if widths == null {
        var kept = ui.local_mut_pair_drop(table, 'widths', ui_table_widths_t{}, ui_table_widths_drop)
        widths = &kept.values
        var any_resizable = false
        var c = 0
        for c < columns.len() {
            if columns[c].can_resize { any_resizable = true }
            c += 1
        }
        if !kept.made && any_resizable {
            kept.values = vec<f32>.alloc(&ac.heap, -1.0 as f32, 0)
            kept.made = true
        }
    }
    if widths.len() != columns.len() {
        var resizable = false
        var c = 0
        for c < columns.len() {
            if columns[c].can_resize { resizable = true }
            c += 1
        }
        if resizable {
            frame_vec_truncate(widths, columns.len())
            for widths.len() < columns.len() {
                widths.push(-1.0 as f32)
            }
        }
    }
    ui.nested_enter(table)
    if reveal >= 0 && reveal < rows && table_at >= 0 {
        var state = &ui.ctx.scrolls[table_at].state
        var top = (reveal as f32) * row_height
        var offset = list_reveal(state.offset, state.viewport, top, row_height)
        // A fling or wheel glide would carry it off.
        if offset != state.offset {
            state.offset = offset
            ui.ctx.stop_scrolling(table)
        }
    }
    var has_sort = self.bound_sort != null
    var current = sort_t{}
    if has_sort { current = *self.bound_sort }
    var content = ui_table_content_width(columns, widths)
    // The header scrolls across with the rows. A column, so that clipping it does not keep its
    // content from sizing a table.
    var across_offset = ui.scroll_state(across, ui.has_corner(table)).offset
    var band_style = setup.make_room(style_column().w_fill().h_px(row_height), true, false)
    band_style.clip = true
    var band = ui.open_own(&band_style)
    ui.tree.nodes[band].scroll_x = context_scroll_px(across_offset, ui.effective_scale())
    ui.tree.nodes[band].scroll_y = 0
    ui.pan(band)
    ui.followers.push(ui_core_widget_t{id: table, node: band})
    var header = row_style.h_px(row_height).min_w(content)
    sorted = ui.table_header(table, columns, has_sort, current, widths, header)
    ui.tree.close()
    if !disabled { ui.focus_order(table, node) }
    ui.separator()
    // Ui::virtual_list of Rows { count: rows, height: Fixed(row_height), key: None,
    // stick_to_end: false, sideways: Some((table, content_width)) }: the list's positions are kept
    // under the table's id.
    var list_style = style_column().fill()
    var plan = ui.plan_rows(rows, LIST_ROW_FIXED, row_height, false, list_no_key, false, true, table, ui_table_content_width(columns, widths), setup)
    ui.build_rows_begin(&plan, list_style, setup, false)
    var cell_row = row_style.h_fill()
    var cells = ui_table_row_t{ui: ui, columns: columns, widths: widths}
    var index = plan.first
    for index < plan.last {
        ui.build_row_begin(&plan, index)
        var id = ui.next_id(UI_KIND_ROW)
        var hit = ui.respond(id, !ui.disabled)
        if hit.clicked { clicked = index }
        if hit.double_clicked() { activated = index }
        if hit.secondary_clicked { secondary = index }
        if hit.hovered { hovered = index }
        response.hovered = response.hovered || hit.hovered
        response.pressed = response.pressed || hit.pressed
        response.merge_clicks(hit)
        response.secondary_clicked = response.secondary_clicked || hit.secondary_clicked
        response.middle_clicked = response.middle_clicked || hit.middle_clicked
        if !disabled && ui.ctx.input.pressed && ui.ctx.has_hot && ui.ctx.hot == id {
            ui.ctx.focus.focus_set = true
            ui.ctx.focus.focus = table
            ui.ctx.focus_claimed = true
            ui.ctx.focus.focus_visible = false
        }
        var lit = 0.0 as f32
        if hit.hovered { lit = 1.0 }
        var hover = ui.animate(id, 0, lit)
        var on = highlighted == index
        if selection != null { on = ui_table_set_contains(selection, index) }
        var background = t.muted.alpha(hover)
        if on { background = t.accent.alpha(0.14) }
        var row_node = ui.open_plain(cell_row.bg(background))
        ui.widget_add(id, row_node)
        ui.nested_enter(id)
        cells.column = 0
        cells.open = false
        cells.hit = hit
        row(&cells, index)
        cells.finish()
        ui.nested_leave()
        ui.tree.close()
        var access = ui.describe(id, row_node, ACCESS_ROLE_ROW)
        access.set_selected(on)
        ui.build_row_end()
        index += 1
    }
    ui.build_rows_end(&plan, setup)
    ui.nested_leave()
    ui.tree.close()
    ui.describe(table, node, ACCESS_ROLE_TABLE)
    var chosen = clicked
    if chosen < 0 { chosen = secondary }
    if chosen < 0 { chosen = moved }
    if chosen >= 0 { selected = chosen }
    *kept_selected = selected
    if selection != null {
        if ui_table_select_clicked(selection, clicked, secondary, command, shift, &anchor) { selection_changed = true }
    }
    *anchor_kept = anchor
    // Recorded once the scroll area exists, so a first-frame selection scrolls in next frame.
    if has_viewport { *seen_kept = selected }
    response.changed = (chosen >= 0 && chosen != before) || dropped || selection_changed
    var sort_changed = false
    if sorted >= 0 && has_sort {
        *self.bound_sort = sort_toggled(*self.bound_sort, sorted)
        sort_changed = true
    }
    return ui_table_response_t{response: response, activated: activated, hovered: hovered, sorted: sort_changed}
}

// ---------------------------------------------------------------------------
// The scroll pieces of the table's rows (ui/scroll.rs)
// ---------------------------------------------------------------------------

// Ui::effective_scale: the scale of the last layout.
fn ui_core_t.table_scale(*self):f32 {
    if self.layout_scale > (0.0 as f32) { return self.layout_scale }
    return 1.0 as f32
}

// ---------------------------------------------------------------------------
// The header
// ---------------------------------------------------------------------------

// Ui::table_header: places the header row in `style`; resizable columns get a handle in the gap
// after them. Returns the index of the sortable column clicked, or -1.
fn ui_core_t.table_header(*self, u64 table, vec<table_column_t> columns, bool has_sort, sort_t sort, ptr<vec<f32>> widths, style_t style):int {
    var muted = self.theme.muted_foreground
    var sorted = -1
    var table_rect = self.ctx.local_rect_of(table)
    self.open_plain(style)
    var i = 0
    for i < columns.len() {
        var column = &columns[i]
        var cell = column.cell(ui_table_width_at(widths, i))
        var outer = id_add(ui_core_with_str(table, 'column'), i as u64)
        var inner = cell
        if column.can_resize {
            var wrap = style_row().w(cell.width).min_w(cell.min_width).h_fill()
            var wrap_node = self.open_plain(wrap)
            self.widget_add(outer, wrap_node)
            inner = cell.w(sizing_fill())
        }
        if has_sort && column.can_sort {
            var direction = -1
            if sort.has && sort.column == i { direction = sort.direction }
            if self.table_sort_header(column, inner, direction) { sorted = i }
        } else {
            var c = ui_core_container_new(inner)
            c.ui = self
            self.container_begin_at(&c)
            self.widget_text(column.title).text_sm().font_bold().text_color(muted).truncate().show()
            self.container_end()
        }
        if column.can_resize {
            var edge = self.ctx.local_rect_of(outer)
            var handle = id_add(ui_core_with_str(table, 'resize'), i as u64)
            var width = self.table_resize_handle(handle, column.title, edge[0], edge[1], table_rect[0], table_rect[1].w)
            if width[0] { (*widths)[i] = width[1] }
            self.tree.close()
        }
        i += 1
    }
    self.tree.close()
    return sorted
}

// Ui::resize_handle: the handle on a column's right edge, whose left edge is at `edge`'s, in a
// table `room` wide. Returns the width it gives the column, negative for the declared one.
fn ui_core_t.table_resize_handle(*self, u64 id, string title, bool has_edge, render.rect_t edge, bool has_room, f32 room):(bool, f32) {
    var t = &self.theme
    var response = self.respond(id, !self.disabled)
    var keys = ui_core_keyset_of(KEY_LEFT) | ui_core_keyset_of(KEY_RIGHT) | ui_core_keyset_of(KEY_ENTER)
    var focus = self.take_focus(id, keys)
    var focused = focus[0]
    var ring = focus[1]
    var active = response.hovered || response.pressed || ring > (0.0 as f32)
    var lit = 0.0 as f32
    if active { lit = 1.0 }
    var glow = self.animate(id, 0, lit)
    // In the middle of the gap after the column, so that it takes nothing from the title.
    var past = libc.ceilf((ui_table_column_gap() + ui_table_resize_handle()) / (2.0 as f32))
    var bar = style_row().w_px(ui_table_resize_handle()).px(3.0).py(4.0)
    bar = bar.set_absolute().top(0.0).bottom(0.0).right(-past)
    var node = self.open_plain(bar)
    self.interactive(id, node)
    if !self.disabled {
        self.ctx.grabbers.push(id)
        if response.hovered || response.pressed { self.ctx.cursor = CURSOR_RESIZE_HORIZONTAL }
    }
    var line = style_default().fill().rounded(t.radius_sm)
    line = line.bg(t.border.mix(t.accent, glow)).focus_ring(*t, ring)
    self.open_plain(line)
    self.tree.close()
    self.tree.close()
    // A step may take the edge out of view: it is shown again once the column is laid out so.
    var stepped_kept = self.local_mut_pair(id, 'stepped', false)
    if *stepped_kept {
        *stepped_kept = false
        self.ctx.focus.reveal_focus = true
    }
    // Steps from the width shown, which is unknown until the column has been laid out.
    var has_stepped = false
    var stepped = 0.0 as f32
    if has_edge && focused {
        var width = edge.w
        var wk = self.ctx.input.widget_keys()
        var k = 0
        for k < wk.len() {
            var key = wk[k]
            k += 1
            if key == KEY_LEFT {
                width = width - ui_table_resizable_step()
                if width < ui_table_min_column() { width = ui_table_min_column() }
            } else if key == KEY_RIGHT {
                width = width + ui_table_resizable_step()
            } else if key == KEY_ENTER {
                has_stepped = true
                stepped = -1.0
                break
            } else {
                continue
            }
            has_stepped = true
            stepped = width
        }
    }
    var has_shown = has_edge
    var shown = edge.w
    if has_stepped && stepped >= (0.0 as f32) {
        has_shown = true
        shown = stepped
    }
    var label = self.push_text(title)
    var disabled = self.disabled
    var access = self.describe(id, node, ACCESS_ROLE_SPLITTER)
    access.label = label
    access.disabled = disabled
    if has_shown {
        var most = shown
        if has_room { most = room }
        if most < shown { most = shown }
        access.set_numeric_step(shown as f64, ui_table_min_column() as f64, most as f64, ui_table_resizable_step() as f64)
    }
    if response.double_clicked() { return (true, -1.0 as f32) }
    if has_stepped {
        *stepped_kept = true
        return (true, stepped)
    }
    var pointer = self.ctx.local_pointer_for(id)
    if !pointer[0] || !has_edge { return (false, 0.0 as f32) }
    var x = pointer[1]
    var now = edge.w
    // The column widens by as far as the pointer moves from where it grabbed, wherever the
    // column's left edge goes meanwhile.
    if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == id {
        var grab = self.local_mut_pair(id, 'grab', ui_table_grab_t{from: x, start: now})
        grab.from = x
        grab.start = now
    }
    if !response.pressed { return (false, 0.0 as f32) }
    var kept = *self.local_mut_pair(id, 'grab', ui_table_grab_t{from: x, start: now})
    var width = kept.start + x - kept.from
    // A press alone records nothing, so that a column that fills keeps filling.
    var moved = width - now
    if moved < (0.0 as f32) { moved = -moved }
    if moved < (0.5 as f32) { return (false, 0.0 as f32) }
    if width < ui_table_min_column() { width = ui_table_min_column() }
    return (true, width)
}

// Where a handle was grabbed: the pointer's x and the column's width then.
type ui_table_grab_t = struct {
    f32 from
    f32 start
}

// Ui::sort_header: a sortable column's header, a button with an arrow; `direction` is the
// column's sort direction, -1 when it is not the sorted one. Returns whether it was pressed.
fn ui_core_t.table_sort_header(*self, ptr<table_column_t> column, style_t cell, int direction):bool {
    var t = &self.theme
    var id = self.next_id(UI_KIND_BUTTON)
    var response = self.respond(id, !self.disabled)
    var focus = self.take_focus(id, ui_core_keyset_of(KEY_SPACE) | ui_core_keyset_of(KEY_ENTER))
    var focused = focus[0]
    var ring = focus[1]
    var pressed = response.clicked || self.activated(focused)
    var lit = 0.0 as f32
    if response.hovered { lit = 1.0 }
    var hover = self.animate(id, 0, lit)
    var style = cell.with_gap(4.0).rounded(t.radius_sm)
    style = style.focus_ring(*t, ring)
    var node = self.open_plain(style)
    self.interactive(id, node)
    var icon = icons.ICON_ARROW_UP
    var arrow = t.muted_foreground.alpha((0.6 as f32) * hover)
    if direction == SORT_DESCENDING {
        icon = icons.ICON_ARROW_DOWN
        arrow = t.foreground
    } else if direction == SORT_ASCENDING {
        arrow = t.foreground
    }
    var color = t.muted_foreground
    if direction >= 0 { color = t.foreground }
    var size = t.font_size_sm
    // End-aligned columns put the arrow first so the title stays aligned with the numbers.
    var arrow_first = column.align_to == ALIGN_END
    self.nested_enter(id)
    if arrow_first { self.icon_leaf(icon, size, arrow) }
    self.widget_text(column.title).text_sm().font_bold().text_color(color).truncate().show()
    if !arrow_first { self.icon_leaf(icon, size, arrow) }
    self.nested_leave()
    self.tree.close()
    var label = self.push_text(column.title)
    var disabled = self.disabled
    var access = self.describe(id, node, ACCESS_ROLE_COLUMN_HEADER)
    access.label = label
    access.disabled = disabled
    if direction == SORT_ASCENDING {
        access.set_sort(ACCESS_SORT_ASCENDING)
    } else if direction == SORT_DESCENDING {
        access.set_sort(ACCESS_SORT_DESCENDING)
    }
    return pressed
}

// ---------------------------------------------------------------------------
// TableRow
// ---------------------------------------------------------------------------

// TableRow: the cells of one row, declared in column order; extra cells are dropped and missing
// ones left empty.
pub type ui_table_row_t = struct {
    ptr<ui_core_t> ui
    vec<table_column_t> columns
    // The widths shown, -1 where never dragged.
    ptr<vec<f32>> widths
    int column
    bool open
    ui_core_response_t hit
}

// TableRow::text: the next cell holds `text`; chain text styles and call .show().
pub fn ui_table_row_t.text(*self, string text):ui_core_text_t {
    self.next_cell()
    return self.ui.text(text)
}

// TableRow::text of what write_* put in the strings since `start` (format_args).
pub fn ui_table_row_t.text_written(*self, u32 start):ui_core_text_t {
    self.next_cell()
    return self.ui.text_written(start)
}

// TableRow::cell: the next cell holds what `f` declares.
pub fn ui_table_row_t.cell(*self, fn(ptr<ui_core_t>):void f):void {
    self.next_cell()
    f(self.ui)
    self.close_cell()
}

// TableRow::cell without a closure: declare the content on the returned Ui, then cell_end.
pub fn ui_table_row_t.cell_begin(*self):ptr<ui_core_t> {
    self.next_cell()
    return self.ui
}

pub fn ui_table_row_t.cell_end(*self):void {
    self.close_cell()
}

// TableRow::response: the row's response: hover, clicks and the rest.
pub fn ui_table_row_t.response(*self):ui_core_response_t {
    return self.hit
}

// TableRow::tooltip: shows `text` while the pointer rests on the row.
pub fn ui_table_row_t.tooltip(*self, string text):void {
    if self.hit.hovered { self.ui.tooltip(self.hit, text) }
}

fn ui_table_row_t.next_cell(*self):void {
    self.close_cell()
    if self.column >= self.columns.len() { return }
    var width = ui_table_width_at(self.widths, self.column)
    var column = &self.columns[self.column]
    self.column += 1
    var ui = self.ui
    var id = ui.next_id(UI_KIND_CONTAINER)
    ui.open_plain(column.cell(width))
    ui.nested_enter(id)
    self.open = true
}

fn ui_table_row_t.close_cell(*self):void {
    if self.open {
        self.open = false
        self.ui.tree.close()
        self.ui.nested_leave()
    }
}

fn ui_table_row_t.finish(*self):void {
    self.close_cell()
    for self.column < self.columns.len() {
        self.next_cell()
        self.close_cell()
    }
}
