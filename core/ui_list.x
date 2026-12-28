mod core

import libc
import cpui.render as render

// Port of crates/cpui/src/ui/list.rs, the virtual list:
//   ui.list(100_000).row_height(28.0).fill().show(fn(ptr<ui_core_t> ui, int i) { ... })
//   ui.list(n).estimated_row_height(48.0).h_px(240.0).row_key(fn(int i):u64 {...}).show(...)
//
// Only the rows near view are declared each pass; the space of the rows before and after them is
// a leaf each. Rows of one height are placed evenly; rows with an estimated height are measured as
// they come into view and kept in Context::lists with their keys (ui_list_rows.x).
// Ui::virtual_list is split as Rust splits it, into plan_rows, which settles which rows to build
// and reads their keys, and build_rows, which opens the list's node (build_rows_begin), takes the
// rows the caller declares (build_row_begin / build_row_end) and places the scrollbars
// (build_rows_end). The list and the table share it.

pub type ui_core_list_t = struct {
    ptr<ui_core_t> ui
    int count
    // RowHeight: LIST_ROW_FIXED or LIST_ROW_ESTIMATED, of `row_h`.
    int height_kind
    f32 row_h
    style_t style_value
    int scrollbar_show
    bool stick
    scroll_setup_t setup
}

pub type ui_core_list_result_t = struct {
    u64 id
    f32 offset
    int first_row
    int end_row
    ui_core_response_t response
}

// Planned (list.rs): the list's id, its state as scroll_state read it, its offset, the rows to
// build [first, last) and the space of those before and after them; the height of every row if
// they have one; where the built rows' scopes start in Context::row_scopes, with keys (-1
// without); for a list that also scrolls across (the table's), the least width of its rows and
// its state across.
pub type ui_list_planned_t = struct {
    u64 id
    scroll_state_t state
    f32 offset
    int first
    int last
    f32 above
    f32 below
    bool has_fixed
    f32 fixed
    int scopes
    bool has_width
    f32 width
    // build_rows' corner and state across, and the single_line it restores.
    bool corner
    scroll_state_t x
    bool single_line
    style_t row_style
}

// Ui::list: a virtual list of `count` rows, of the theme's row height unless row_height or
// estimated_row_height set another. show declares the visible rows.
pub fn ui_core_t.list(*self, int count):ui_core_list_t {
    var c = count
    if c < 0 { c = 0 }
    return ui_core_list_t{
        ui: self,
        count: c,
        height_kind: LIST_ROW_FIXED,
        row_h: self.theme.row_height,
        style_value: style_column().w_fill(),
        scrollbar_show: SCROLLBAR_HOVER,
    }
}

// List::row_height: the row height in logical pixels (at least 1), grown with the text size as the
// theme's heights are. It replaces estimated_row_height: the last one set counts.
pub fn ui_core_list_t.row_height(self, f32 height):ui_core_list_t {
    var l = self
    var h = height
    if !(h >= (1.0 as f32)) { h = 1.0 as f32 }
    l.height_kind = LIST_ROW_FIXED
    l.row_h = self.ui.theme.taller(h)
    return l
}

// List::estimated_row_height: lets each row be as tall as its content, with text that wraps, as
// in a chat or a feed. `height` is what a row is expected to take: rows are measured as they come
// into view and count as that tall before, so the scrollbar adjusts a little as it goes. The rows
// in view stay where they are as the heights above them change; to keep them there when rows are
// added or removed above, too, give them a row_key. It replaces row_height, and grows with the
// text size as that does.
pub fn ui_core_list_t.estimated_row_height(self, f32 height):ui_core_list_t {
    var l = self
    var h = height
    if !(h >= (1.0 as f32)) { h = 1.0 as f32 }
    l.height_kind = LIST_ROW_ESTIMATED
    l.row_h = self.ui.theme.taller(h)
    return l
}

pub fn ui_core_list_t.w(self, sizing_t width):ui_core_list_t {
    var l = self
    l.style_value.width = width
    return l
}

pub fn ui_core_list_t.h(self, sizing_t height):ui_core_list_t {
    var l = self
    l.style_value.height = height
    return l
}

pub fn ui_core_list_t.w_px(self, f32 width):ui_core_list_t {
    var l = self
    l.style_value = l.style_value.w_px(width)
    return l
}

pub fn ui_core_list_t.h_px(self, f32 height):ui_core_list_t {
    var l = self
    l.style_value = l.style_value.h_px(height)
    return l
}

pub fn ui_core_list_t.w_fill(self):ui_core_list_t {
    var l = self
    l.style_value.width = sizing_fill()
    return l
}

pub fn ui_core_list_t.h_fill(self):ui_core_list_t {
    var l = self
    l.style_value.height = sizing_fill()
    return l
}

pub fn ui_core_list_t.fill(self):ui_core_list_t {
    var l = self
    l.style_value = l.style_value.fill()
    return l
}

// List::bordered: a one-pixel border in the theme's border color.
pub fn ui_core_list_t.bordered(self):ui_core_list_t {
    var l = self
    l.style_value = l.style_value.border(1.0 as f32, l.ui.theme.border)
    return l
}

// List::rounded_md: rounded corners of the theme's radius.
pub fn ui_core_list_t.rounded_md(self):ui_core_list_t {
    var l = self
    l.style_value = l.style_value.rounded(l.ui.theme.radius)
    return l
}

// List::style: replaces the list's style.
pub fn ui_core_list_t.style(self, style_t style):ui_core_list_t {
    var l = self
    l.style_value = style
    return l
}

// List::stick_to_end: keeps the list at its last row while it is there. Rows added at the end stay
// in view, as in a chat or a log, until the user scrolls away, and follow again once they scroll
// back. The list starts at its end.
pub fn ui_core_list_t.stick_to_end(self):ui_core_list_t {
    var l = self
    l.stick = true
    return l
}

pub fn ui_core_list_t.scrollbar(self, int show):ui_core_list_t {
    var l = self
    l.scrollbar_show = show
    return l
}

// List::scrollbar_gutter: keeps a strip of the list for its scrollbar, so that the bar covers no
// row.
pub fn ui_core_list_t.scrollbar_gutter(self):ui_core_list_t {
    var l = self
    l.setup.gutter = true
    return l
}

// List::snap_start / snap_center / snap_end: brings the list to rest with a row's start, center or
// end at its own once the user stops scrolling it.
pub fn ui_core_list_t.snap_start(self):ui_core_list_t {
    var l = self
    l.setup.has_snap = true
    l.setup.snap = ALIGN_START
    return l
}
pub fn ui_core_list_t.snap_center(self):ui_core_list_t {
    var l = self
    l.setup.has_snap = true
    l.setup.snap = ALIGN_CENTER
    return l
}
pub fn ui_core_list_t.snap_end(self):ui_core_list_t {
    var l = self
    l.setup.has_snap = true
    l.setup.snap = ALIGN_END
    return l
}

// List::scroll_smooth: Ui::scroll_to_row and Ui::set_top_row glide there instead of jumping; the
// wheel, touch and the scrollbar still take it at once, and a window whose theme has no motion
// jumps.
pub fn ui_core_list_t.scroll_smooth(self):ui_core_list_t {
    var l = self
    l.setup.smooth = true
    return l
}

// List::show: places the list and returns its interaction result. `row_fn` is called only for the
// rows near view, each scoped by its index; see row_key for rows that move.
pub fn ui_core_list_t.show(self, fn(ptr<ui_core_t>, int):void row_fn):ui_core_list_result_t {
    return self.plan(false, list_no_key).show(row_fn)
}

// List::row_key: names each row by something that stays with it, such as a message's number, for
// rows that come and go. When rows are added or removed above the view, as when older messages
// load, the rows in view stay where they are, and what a row holds, such as keyboard focus, stays
// with that row. A list at its start stays there and shows the rows added before it; with
// stick_to_end, where those are older messages, it stays on the rows it shows. Keys differ between
// rows. `key` is called here, not later, so KeyedList::show may change the data it reads; for the
// same reason this comes after the list's other settings.
pub fn ui_core_list_t.row_key(self, fn(int):u64 key):ui_core_keyed_list_t {
    return self.plan(true, key)
}

fn list_no_key(int row):u64 {
    return 0
}

// List::plan: settles the list's rows, reading their keys with `key` when `keyed`.
fn ui_core_list_t.plan(self, bool keyed, fn(int):u64 key):ui_core_keyed_list_t {
    var ui = self.ui
    var setup = self.setup
    setup.show = self.scrollbar_show
    var plan = ui.plan_rows(self.count, self.height_kind, self.row_h, keyed, key, self.stick, false, 0, 0.0 as f32, setup)
    return ui_core_keyed_list_t{ui: ui, plan: plan, style_value: self.style_value, setup: setup}
}

// KeyedList: a virtual list whose rows have keys, ready to place; created by List::row_key.
pub type ui_core_keyed_list_t = struct {
    ptr<ui_core_t> ui
    ui_list_planned_t plan
    style_t style_value
    scroll_setup_t setup
}

// KeyedList::show: places the list, as List::show does. The list takes the pointer below its rows.
pub fn ui_core_keyed_list_t.show(self, fn(ptr<ui_core_t>, int):void row_fn):ui_core_list_result_t {
    var ui = self.ui
    var plan = self.plan
    var live = !ui.disabled
    var id = plan.id
    var widgets = ui.build_rows_begin(&plan, self.style_value, self.setup, live)
    var index = plan.first
    for index < plan.last {
        ui.build_row_begin(&plan, index)
        row_fn(ui, index)
        ui.build_row_end()
        index += 1
    }
    ui.build_rows_end(&plan, self.setup)
    var response = ui.respond(id, !ui.disabled)
    response.hovered = live && ui.within(id, widgets, ui.interaction.hovered)
    var pressed = ui.interaction.active
    if !pressed.has { pressed = ui.interaction.touched }
    response.pressed = live && ui.within(id, widgets, pressed)
    response.secondary_clicked = live && ui.within(id, widgets, ui.interaction.secondary)
    response.middle_clicked = live && ui.within(id, widgets, ui.interaction.middle_clicked)
    return ui_core_list_result_t{
        id: id,
        offset: plan.offset,
        first_row: plan.first,
        end_row: plan.last,
        response: response,
    }
}

// `(v as usize).min(count)` of a row position: negative values and NaN are 0.
fn list_index_at(f32 v, int count):int {
    if !(v > (0.0 as f32)) { return 0 }
    if v >= (count as f32) { return count }
    return v as int
}

// Ui::plan_rows: settles which rows of the next list to build, and reads their keys with `key`
// when `keyed`, so that what `key` reads is free again when the rows are declared. `kind` and
// `each` are its RowHeight. `sideways` (with `width`) is the table's id, under which its rows'
// positions are kept, for a list that also scrolls across; else the list takes an id of its own.
pub fn ui_core_t.plan_rows(*self, int count, int kind, f32 each, bool keyed, fn(int):u64 key, bool stick_to_end, bool sideways, u64 sideways_id, f32 width, scroll_setup_t setup):ui_list_planned_t {
    var id = sideways_id
    if !sideways { id = self.next_id(UI_KIND_LIST) }
    if setup.has_snap { self.ctx.snaps.push(context_snap_t{id: id, align: setup.snap}) }
    var fallback = self.logical_height()
    if stick_to_end { self.ctx.sticky.push(id) }
    var fixed = kind == LIST_ROW_FIXED
    // Dropped if the list no longer needs it.
    var at = self.ctx.find_list(id)
    var kept = !fixed || keyed
    if !kept && at >= 0 {
        self.ctx.drop_list(at)
        at = -1
    }
    if kept {
        if at < 0 {
            self.ctx.lists.push(context_list_t{id: id})
            at = self.ctx.lists.len() - 1
        }
        // At its start, a list stays there and shows what is added before; one that sticks to its
        // end takes that for history and keeps its place.
        var s = self.ctx.find_scroll_index(id)
        var at_start = s < 0 || self.ctx.scrolls[s].state.offset <= (0.5 as f32)
        var follow = keyed && (stick_to_end || !at_start)
        var moved = self.ctx.lists[at].rows.update(count, kind, each, id, follow, key)
        if s >= 0 { self.ctx.scrolls[s].state.shift(moved) }
    }
    var places = list_places_even(each, count)
    if kept { places = self.ctx.lists[at].rows.places() }

    var smooth = setup.smooth && self.theme.motion_enabled(MOTION_EFFECT_SCROLL)
    var resumed = self.resume_goal(id, smooth)
    var target = -1
    var n = self.ctx.row_requests.len()
    var ri = -1
    var i = 0
    for i < n {
        if self.ctx.row_requests[i].list == id {
            ri = i
            break
        }
        i += 1
    }
    if ri >= 0 {
        var req = self.ctx.row_requests[ri]
        var index = req.row
        var last = count - 1
        if last < 0 { last = 0 }
        if index > last { index = last }
        var state = self.ctx.scroll_entry(id)
        var viewport = state.viewport
        if !(viewport > (0.0 as f32)) { viewport = fallback }
        var span = places.span(index)
        var offset = 0.0 as f32
        if req.aim == LIST_AIM_REVEAL {
            var from = state.offset
            if req.has_side { from = req.side }
            offset = list_reveal(from, viewport, span[0], span[1])
            if offset != from {
                // f32::INFINITY.copysign(from - offset): the side it was reached from.
                var inf = (1.0 as f32) / (0.0 as f32)
                self.ctx.row_requests[ri].has_side = true
                self.ctx.row_requests[ri].side = inf
                if from - offset < (0.0 as f32) { self.ctx.row_requests[ri].side = -inf }
            }
        } else {
            var w = req.within
            if span[1] < w { w = span[1] }
            offset = span[0] + w
            // With the rows from it to the end measured, it stops at the end here, or each pass
            // would move it past and the layout back.
            if places.measured_from(index) {
                var end = places.total() - state.viewport
                if end < (0.0 as f32) { end = 0.0 as f32 }
                if end < offset { offset = end }
            }
        }
        var request = self.ctx.row_requests[ri]
        // Rows not measured are only estimated, so those lists look again each pass.
        if fixed {
            self.ctx.row_requests[ri] = self.ctx.row_requests[n - 1]
            frame_vec_truncate(&self.ctx.row_requests, n - 1)
        }
        // A glide goes there instead of jumping, and the row is held only once it is there.
        if !smooth || self.glide_to_row(request, offset, resumed) {
            var st = self.ctx.scroll_entry(id)
            // A fling or wheel glide would carry it off.
            if offset != st.offset {
                st.offset = offset
                self.ctx.stop_scrolling(id)
            }
            if count > 0 { target = index }
        }
    }
    if fixed && !resumed && ri < 0 { self.ctx.foresee_extent(id, each * (count as f32)) }
    var entry = self.ctx.scroll_entry(id)
    entry.row = 0.0 as f32
    if fixed { entry.row = each }
    var plan = ui_list_planned_t{id: id, has_fixed: fixed, fixed: each, scopes: -1, has_width: sideways, width: width}
    plan.state = self.scroll_state(id, self.has_corner(id))
    plan.offset = plan.state.offset
    var view = plan.state.viewport
    if !(view > (0.0 as f32)) { view = fallback }
    if places.own {
        var heights = places.of()
        // What stays put: the row asked for, else the end if there, else the top row.
        var rest = target
        if rest < 0 {
            if plan.offset > (0.0 as f32) && plan.offset >= heights.total() - view - (1.0 as f32) {
                rest = count
            } else {
                rest = self.ctx.lists[at].rows.top
            }
        }
        var built = heights.window(plan.offset, view, rest)
        plan.first = built[0]
        plan.last = built[1]
        plan.above = heights.offset_of(plan.first)
        plan.below = heights.total() - heights.offset_of(plan.last)
        if plan.below < (0.0 as f32) { plan.below = 0.0 as f32 }
    } else {
        // Negative values and NaN become 0.
        plan.first = list_index_at(libc.floorf(plan.offset / each), count)
        var to = libc.ceilf((plan.offset + view) / each)
        var last_row = count
        if !(to > (0.0 as f32)) {
            last_row = 1
        } else if to < (count as f32) {
            last_row = (to as int) + 1
        }
        if last_row > count { last_row = count }
        plan.last = last_row
        plan.above = (plan.first as f32) * each
        plan.below = ((count - plan.last) as f32) * each
    }
    var top = places.row_at(plan.offset)
    if kept {
        var list = &self.ctx.lists[at].rows
        var held = top
        if target >= 0 {
            held = target
        } else if list.top >= plan.first && list.top < plan.last {
            var known = list.places().known(list.top)
            if known[0] { held = list.top }
        }
        list.held = held
        list.top = top
        list.has_key = keyed && count > 0
        if list.has_key { list.key = list_row_scope(id, key, top) }
        list.built_start = plan.first
        list.built_end = plan.last
        list.seen = self.ctx.frames
    }
    if keyed {
        plan.scopes = self.ctx.row_scopes.len()
        var index = plan.first
        for index < plan.last {
            var scope = list_row_scope(id, key, index)
            self.check_key(scope)
            self.ctx.row_scopes.push(scope)
            index += 1
        }
    }
    return plan
}

// Ui::build_rows up to the rows: the list's node, scrolled where its state says, and the space of
// the rows before those built. With `hit`, the list takes the pointer below its rows. Returns
// where the rows' widgets start.
pub fn ui_core_t.build_rows_begin(*self, ptr<ui_list_planned_t> plan, style_t style, scroll_setup_t setup, bool hit):int {
    var id = plan.id
    plan.corner = self.has_corner(id)
    var overflows = false
    if plan.has_width {
        plan.x = self.scroll_state(context_across(id), plan.corner)
        overflows = plan.x.overflows()
    }
    var box = setup.make_room(style, true, overflows)
    box.clip = true
    box.gap = 0.0 as f32
    var node = self.open_own(&box)
    var scale = self.effective_scale()
    var n = &self.tree.nodes[node]
    n.scroll_x = 0
    if plan.has_width { n.scroll_x = context_scroll_px(plan.x.offset, scale) }
    n.scroll_y = context_scroll_px(plan.offset, scale)
    self.scroll_areas.push(ui_core_scroll_area_t{id: id, node: node, horizontal: false, show_bar: setup.show})
    if plan.has_width {
        self.pan(node)
        self.scroll_areas.push(ui_core_scroll_area_t{id: context_across(id), node: node, horizontal: true, show_bar: setup.show})
    }
    if hit { self.widget_add(id, node) }
    var widgets = self.widgets.len()
    // As wide as the rows, so that there is as far to scroll across with none built.
    var wide = style_default()
    if plan.has_width { wide = wide.w_px(plan.width) }
    wide = wide.h_px(plan.above)
    self.leaf_box(&wide, 0.0 as f32, 0.0 as f32)
    // Rows of one height keep their text on one line.
    plan.single_line = self.single_line
    self.single_line = plan.has_fixed
    var min_w = 0.0 as f32
    if plan.has_width { min_w = plan.width }
    plan.row_style = style_row().w_fill().min_w(min_w)
    if plan.has_fixed { plan.row_style = plan.row_style.h_px(plan.fixed) }
    return widgets
}

// build_rows for one row: its box, and the row's scope: its key's with keys, else id.with(index).
pub fn ui_core_t.build_row_begin(*self, ptr<ui_list_planned_t> plan, int index):void {
    self.open_box(&plan.row_style, false)
    var scope = id_with_usize(plan.id, index)
    if plan.scopes >= 0 { scope = self.ctx.row_scopes[plan.scopes + index - plan.first] }
    self.nested_enter(scope)
}

pub fn ui_core_t.build_row_end(*self):void {
    self.nested_leave()
    self.tree.close()
}

// build_rows after the rows: the space of those after them, the scrollbars, and the list closes.
pub fn ui_core_t.build_rows_end(*self, ptr<ui_list_planned_t> plan, scroll_setup_t setup):void {
    self.single_line = plan.single_line
    var after = style_default().h_px(plan.below)
    self.leaf_box(&after, 0.0 as f32, 0.0 as f32)
    self.scrollbar(plan.id, plan.state, plan.corner, setup.show)
    if plan.has_width {
        self.scrollbar(context_across(plan.id), plan.x, plan.corner, setup.show)
    }
    self.tree.close()
}

// Ui::resume_goal: takes up the row that the list `id` glides to from a frame before, when nothing
// asked for another this frame and nothing but the glide has moved it since. Returns whether it
// did.
fn ui_core_t.resume_goal(*self, u64 id, bool smooth):bool {
    var asked = false
    var i = 0
    for i < self.ctx.row_requests.len() {
        if self.ctx.row_requests[i].list == id {
            asked = true
            break
        }
        i += 1
    }
    var goals = &self.ctx.row_goals
    var at = -1
    i = 0
    for i < goals.len() {
        if (*goals)[i].request.list == id {
            at = i
            break
        }
        i += 1
    }
    if at < 0 { return false }
    // The goal is set again while the glide goes on.
    var goal = (*goals)[at]
    var last = goals.len() - 1
    (*goals)[at] = (*goals)[last]
    frame_vec_truncate(goals, last)
    var offset = 0.0 as f32
    var si = self.ctx.find_scroll_index(id)
    if si >= 0 { offset = self.ctx.scrolls[si].state.offset }
    var left = self.ctx.glide_left(id)
    var here = offset
    if left[0] { here = offset + left[1] }
    // Asked again, it is a new goal; moved by the wheel or a press, it is no longer one.
    if asked || !smooth || !self.ctx.same_place(here, goal.aimed) { return false }
    self.ctx.row_requests.push(goal.request)
    return true
}

// Ui::glide_to_row: glides the list of `request` toward offset `to`, and keeps the row as its goal
// while it does, for rows measured on the way move it. Returns whether to set the offset at once
// instead: when it is there already, or has glided as far as it goes, `resumed` from a frame
// before.
fn ui_core_t.glide_to_row(*self, context_row_request_t request, f32 to, bool resumed):bool {
    var id = request.list
    var gliding = self.ctx.glide_left(id)[0]
    var offset = 0.0 as f32
    var si = self.ctx.find_scroll_index(id)
    if si >= 0 { offset = self.ctx.scrolls[si].state.offset }
    if (!gliding && (resumed || self.ctx.same_place(to, offset))) || !self.ctx.glide_to(id, to) { return true }
    self.ctx.row_goals.push(context_row_goal_t{request: request, aimed: to})
    return false
}

// ---------------------------------------------------------------------------
// Shared pieces of ui/list.rs: culled rows (select, combobox, tree), the
// position/size of the item just described, and row requests of virtual lists
// (scroll_to_row, set_top_row, top_row).
// ---------------------------------------------------------------------------

// Context::culled entry: a column of culled rows, its node and the window it built.
pub type context_culled_t = struct {
    u64 id
    u32 node
    f32 top
    f32 bottom
}

pub const LIST_AIM_REVEAL = 0
pub const LIST_AIM_TOP = 1

// RowRequest: the row a list was asked to show. Aim::Reveal(side) brings it into view from
// `side` (an infinity once it moved, for the side it was reached from), Aim::Top(within) puts
// it at the top with `within` of it above.
pub type context_row_request_t = struct {
    u64 list
    int row
    int aim
    bool has_side
    f32 side
    f32 within
}

// Rows of one height in any scroll area, of which only those near view are built; the others
// leave their space. Created by Ui::begin_culled.
pub type ui_core_culled_t = struct {
    u64 id
    u32 node
    f32 window_top
    f32 window_bottom
    f32 row_height
    int next
    int skipped
}

// list::reveal: the least scroll from `offset` that shows a row `height` tall at `top`, or its
// top if it is taller than `viewport`. The layout clamps it to the end.
pub fn list_reveal(f32 offset, f32 viewport, f32 top, f32 height):f32 {
    var o = offset
    var low = top + height - viewport
    if low > o { o = low }
    if top < o { o = top }
    if o < (0.0 as f32) { o = 0.0 as f32 }
    return o
}

// The window's logical height (renderer.logical_size().1): the root's fixed height.
fn ui_core_t.logical_height(*self):f32 {
    if self.tree.nodes.len() == 0 { return 0.0 as f32 }
    return self.tree.nodes[0].style.height.value
}

// Ui::cull_window: the part of `id`'s height to build rows in: last pass's visible part and a
// screen's height on each side, or the window's height before it was laid out. A pass whose
// visible part leaves it is rebuilt.
pub fn ui_core_t.cull_window(*self, u64 id):(f32, f32) {
    var margin = self.logical_height() / self.subtree_factor
    var at = self.ctx.rect_at(id)
    if at < 0 { return (0.0 as f32, margin) }
    var visible = self.ctx.rects[at].visible
    var full = self.ctx.rects[at].full
    if self.ctx.local_rects.len() > 0 {
        var local = self.ctx.local_rects_of(id)
        visible = local[1]
        full = local[2]
    }
    if visible.h > (0.0 as f32) {
        var top = visible.y - full.y
        return (top - margin, top + visible.h + margin)
    }
    return (0.0 as f32, 0.0 as f32)
}

// Ui::begin_culled: opens a column of rows `row_height` tall, identified by `id`, for culled_row.
pub fn ui_core_t.begin_culled(*self, u64 id, f32 row_height):ui_core_culled_t {
    var window = self.cull_window(id)
    var node = self.open_plain(style_column().w_fill())
    return ui_core_culled_t{id: id, node: node, window_top: window[0], window_bottom: window[1], row_height: row_height}
}

// Ui::culled_row: whether to build the next row: it is near view, or `keep`. The space of the
// rows not built before it is placed first.
pub fn ui_core_t.culled_row(*self, ptr<ui_core_culled_t> rows, bool keep):bool {
    var top = (rows.next as f32) * rows.row_height
    rows.next += 1
    if keep || (top + rows.row_height > rows.window_top && top < rows.window_bottom) {
        self.culled_gap(rows)
        return true
    }
    rows.skipped += 1
    return false
}

// Ui::end_culled.
pub fn ui_core_t.end_culled(*self, ui_core_culled_t rows_in):void {
    var rows = rows_in
    self.culled_gap(&rows)
    self.tree.close()
    self.ctx.culled.push(context_culled_t{id: rows.id, node: rows.node, top: rows.window_top, bottom: rows.window_bottom})
}

fn ui_core_t.culled_gap(*self, ptr<ui_core_culled_t> rows):void {
    var h = (rows.skipped as f32) * rows.row_height
    rows.skipped = 0
    if h > (0.0 as f32) {
        self.leaf_plain(style_default().w_fill().h_px(h))
    }
}

// Context::after_layout for the culled rows of this build: their rects, and another pass when
// the visible part left the window they were built for.
fn ui_core_t.publish_culled(*self, vec<render.rect_t> clips):void {
    var n = self.ctx.culled.len()
    var has_transforms = self.tree.transforms.len() > 0
    var i = 0
    for i < n {
        var c = self.ctx.culled[i]
        var local = self.tree.nodes[c.node as int].rect
        var full = local
        if has_transforms { full = self.publish_local(c.id, c.node, local) }
        var visible = clips[c.node as int].intersect(full)
        self.ctx.set_widget_rect(c.id, visible, full)
        var local_visible = visible
        if has_transforms { local_visible = self.tree.transforms[c.node as int].inverse_rect(visible) }
        var from = local_visible.y - local.y
        var to = local_visible.y + local_visible.h - local.y
        if visible.h > (0.0 as f32) && (from < c.top - (0.5 as f32) || to > c.bottom + (0.5 as f32)) {
            self.ctx.relayout = true
        }
        i += 1
    }
}

// Ui::set_position: gives the item just described its index among all, built or not.
pub fn ui_core_t.set_position(*self, int index):void {
    var n = self.ctx.access.len()
    if n > 0 { self.ctx.access[n - 1].set_position_in_set(index) }
}

// Ui::set_size: gives the container just described the number of its items, built or not.
pub fn ui_core_t.set_size(*self, int count):void {
    var n = self.ctx.access.len()
    if n > 0 { self.ctx.access[n - 1].set_size_of_set(count) }
}

// Context::scroll.entry(id).or_default().
pub fn context_core_t.scroll_entry(*self, u64 id):ptr<scroll_state_t> {
    var at = self.find_scroll_index(id)
    if at < 0 {
        self.scrolls.push(context_scroll_entry_t{id: id, state: scroll_state_new()})
        at = self.scrolls.len() - 1
    }
    return &self.scrolls[at].state
}

// Ui::laid_rows: the scroll state of the list `id` and where its rows are, as last laid out;
// (false, ..) before.
fn ui_core_t.laid_rows(*self, u64 id):(bool, scroll_state_t, list_places_t) {
    var at = self.ctx.find_scroll_index(id)
    if at < 0 { return (false, scroll_state_t{}, list_places_t{}) }
    var state = self.ctx.scrolls[at].state
    if !state.laid_out() { return (false, scroll_state_t{}, list_places_t{}) }
    var l = self.ctx.find_list(id)
    if l >= 0 && self.ctx.lists[l].rows.has_heights {
        return (true, state, list_places_own(&self.ctx.lists[l].rows.heights))
    }
    if !(state.row > (0.0 as f32)) { return (false, scroll_state_t{}, list_places_t{}) }
    var count = libc.roundf(state.extent / state.row) as int
    if count < 0 { count = 0 }
    return (true, state, list_places_even(state.row, count))
}

// Ui::scroll_to_row: scrolls the list `list` (List::show's id, this or the previous frame) just
// enough to show row `row`: to its top if the row is above, to its bottom if below, and to its top
// if it is taller than the view. A row already shown asks for nothing.
pub fn ui_core_t.scroll_to_row(*self, u64 list, int row):void {
    var laid = self.laid_rows(list)
    if laid[0] {
        var state = laid[1]
        var known = laid[2].known(row)
        if known[0] && list_reveal(state.offset, state.viewport, known[1], known[2]) == state.offset { return }
    }
    self.request_row(list, row, LIST_AIM_REVEAL, 0.0 as f32)
}

// Ui::top_row: the row at the top of the list and how far it is scrolled up out of view, as of
// the last layout; (0, 0) for an empty list or one not laid out yet.
pub fn ui_core_t.top_row(*self, u64 list):(int, f32) {
    var laid = self.laid_rows(list)
    if !laid[0] { return (0, 0.0 as f32) }
    var places = laid[2]
    var offset = laid[1].metrics().offset
    // A hair past the offset, so that rounding does not name the row before.
    var row = places.row_at(offset + (0.01 as f32))
    var span = places.span(row)
    var within = offset - span[0]
    if within < (0.0 as f32) { within = 0.0 as f32 }
    return (row, within)
}

// Ui::set_top_row: scrolls the list so that row `row` is at its top with `offset` logical
// pixels of it above, as far as the content allows.
pub fn ui_core_t.set_top_row(*self, u64 list, int row, f32 offset):void {
    var within = offset
    if !(within > (0.0 as f32)) { within = 0.0 as f32 }
    self.ctx.drop_scroll_requests(list)
    var laid = self.laid_rows(list)
    if laid[0] {
        var state = laid[1]
        var known = laid[2].known(row)
        if known[0] {
            var w = within
            if known[2] < w { w = known[2] }
            var to = known[1] + w
            var max = state.metrics().max_offset()
            if max < to { to = max }
            var d = to - state.offset
            if d < (0.0 as f32) { d = -d }
            if d < (0.01 as f32) {
                self.ctx.drop_row_requests(list)
                return
            }
        }
    }
    self.request_row(list, row, LIST_AIM_TOP, within)
}

// offset_requests.retain(id != list) and end_requests.retain(id != list).
pub fn context_core_t.drop_scroll_requests(*self, u64 list):void {
    var kept = 0
    var i = 0
    var n = self.offset_requests.len()
    for i < n {
        if self.offset_requests[i].id != list {
            if kept != i { self.offset_requests[kept] = self.offset_requests[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.offset_requests, kept)
    kept = 0
    i = 0
    n = self.end_requests.len()
    for i < n {
        if self.end_requests[i] != list {
            if kept != i { self.end_requests[kept] = self.end_requests[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.end_requests, kept)
}

// row_requests.retain(r.list != list).
pub fn context_core_t.drop_row_requests(*self, u64 list):void {
    var kept = 0
    var i = 0
    var n = self.row_requests.len()
    for i < n {
        if self.row_requests[i].list != list {
            if kept != i { self.row_requests[kept] = self.row_requests[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.row_requests, kept)
}

// Ui::request_row: asks for a row; the last request for a list counts.
fn ui_core_t.request_row(*self, u64 list, int row, int aim, f32 within):void {
    var req = context_row_request_t{list: list, row: row, aim: aim, within: within}
    var n = self.ctx.row_requests.len()
    var i = 0
    var found = false
    for i < n {
        var old = &self.ctx.row_requests[i]
        if old.list == list {
            found = true
            // Asked again, it keeps the side it was reached from.
            if !(old.row == row && old.aim == LIST_AIM_REVEAL && aim == LIST_AIM_REVEAL) {
                *old = req
            }
            break
        }
        i += 1
    }
    if !found { self.ctx.row_requests.push(req) }
    self.ctx.relayout = true
}

