mod core

import allocator as ac

// Port of crates/cpui/src/ui/list/rows.rs: what a virtual list keeps between passes when its rows
// differ in height or have keys: their heights, and a row in view that stays where it is as the
// rows above it change.

// RowHeight: how tall a list's rows are. Fixed: all `each` tall.
pub const LIST_ROW_FIXED = 0
// Estimated: as tall as their content; a row not built yet counts as `each` tall.
pub const LIST_ROW_ESTIMATED = 1

// Heights: the heights of a list's rows: as measured, or the estimate before. A binary indexed
// tree of them finds a row's offset, and the row at an offset, in logarithmic time.
pub type list_heights_t = struct {
    f32 estimate
    // Negative for a row not measured.
    vec<f32> rows
    vec<f64> sums
    bool has_smallest
    f32 smallest
}

fn list_heights_new():list_heights_t {
    return list_heights_t{rows: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0), sums: vec<f64>.alloc(&ac.heap, 0.0, 0)}
}

fn list_heights_t.deinit(*self):void {
    self.rows.deinit()
    self.sums.deinit()
}

pub fn list_heights_t.len(*self):int {
    return self.rows.len()
}

fn list_heights_t.is_measured(*self, int row):bool {
    return row >= 0 && row < self.rows.len() && self.rows[row] >= (0.0 as f32)
}

pub fn list_heights_t.height(*self, int row):f32 {
    if self.is_measured(row) { return self.rows[row] }
    return self.estimate
}

pub fn list_heights_t.offset_of(*self, int row):f32 {
    var i = row
    if i > self.len() { i = self.len() }
    var sum = 0.0
    for i > 0 {
        sum += self.sums[i - 1]
        i = i & (i - 1)
    }
    return sum as f32
}

fn list_heights_t.total(*self):f32 {
    return self.offset_of(self.len())
}

// The row at `offset`, or the first or last row beyond them.
pub fn list_heights_t.row_at(*self, f32 offset):int {
    var n = self.len()
    var row = 0
    var rest = offset as f64
    var step = 0
    if n > 0 {
        step = 1
        for step * 2 <= n {
            step = step * 2
        }
    }
    for step > 0 {
        if row + step <= n && self.sums[row + step - 1] <= rest {
            rest -= self.sums[row + step - 1]
            row += step
        }
        step = step / 2
    }
    var last = n - 1
    if last < 0 { last = 0 }
    if row > last { row = last }
    return row
}

// A row's height for Heights::window: as measured, or `least`.
fn list_heights_t.tall(*self, int row, f32 least):f32 {
    if self.is_measured(row) { return self.rows[row] }
    return least
}

// The rows to build for a view of `viewport` at `offset`, and one on each side. A `rest` row, or
// the end, in view stays where it is as rows are measured, so they are counted from it. Rows not
// measured count as the smallest seen, to fill the view whatever the estimate.
fn list_heights_t.window(*self, f32 offset, f32 viewport, int rest_in):(int, int) {
    var least = self.estimate
    if self.has_smallest { least = self.smallest }
    if self.estimate < least { least = self.estimate }
    if least < (8.0 as f32) { least = 8.0 as f32 }
    var n = self.len()
    var rest = rest_in
    if rest > n { rest = n }
    var below = self.offset_of(rest) - offset
    var from = rest
    var y = below
    if !(below >= (0.0 as f32) && below <= viewport + (1.0 as f32)) {
        var top = self.row_at(offset)
        from = top
        y = self.offset_of(top) - offset
    }
    var end = from
    var down = y
    for end < n && down < viewport {
        down += self.tall(end, least)
        end += 1
    }
    // Cut short by the end, the view comes to rest there, and shows more above.
    var start = from
    var room = viewport - down
    if room < (0.0 as f32) { room = 0.0 as f32 }
    var up = y + room
    for start > 0 && up > (0.0 as f32) {
        start -= 1
        up -= self.tall(start, least)
    }
    var first = start - 1
    if first < 0 { first = 0 }
    var last = end + 1
    if last > n { last = n }
    return (first, last)
}

// Records a row's height, and returns whether that changed where rows are.
fn list_heights_t.measure(*self, int row, f32 height):bool {
    var fresh = !self.is_measured(row)
    var delta = height - self.height(row)
    if !self.has_smallest || height < self.smallest {
        self.has_smallest = true
        self.smallest = height
    }
    var d = delta
    if d < (0.0 as f32) { d = -d }
    if d < (0.01 as f32) {
        if fresh { self.rows[row] = self.estimate }
        return false
    }
    self.rows[row] = height
    var i = row + 1
    var n = self.len()
    for i <= n {
        self.sums[i - 1] += delta as f64
        i += i & (-i)
    }
    return true
}

fn list_heights_t.resize(*self, int count, f32 estimate):void {
    if self.estimate != estimate {
        self.estimate = estimate
        self.rebuild()
    }
    // A prefix of the tree is the tree of the prefix.
    if self.rows.len() > count {
        frame_vec_truncate(&self.rows, count)
        frame_vec_truncate(&self.sums, count)
    }
    for self.rows.len() < count {
        self.rows.push(-1.0 as f32)
        self.push_sum(estimate)
    }
}

// Adds `by` rows at the start, or removes as many.
fn list_heights_t.shift(*self, int by):void {
    var n = self.rows.len()
    var rows = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    var from = 0
    if by > 0 {
        var k = 0
        for k < by {
            rows.push(-1.0 as f32)
            k += 1
        }
    } else {
        from = -by
        if from > n { from = n }
    }
    var i = from
    for i < n {
        rows.push(self.rows[i])
        i += 1
    }
    self.rows.deinit()
    self.rows = rows
    self.rebuild()
}

fn list_heights_t.rebuild(*self):void {
    frame_vec_clear(&self.sums)
    var row = 0
    var n = self.rows.len()
    for row < n {
        self.push_sum(self.height(row))
        row += 1
    }
}

fn list_heights_t.push_sum(*self, f32 height):void {
    var i = self.sums.len() + 1
    var below = i - 1
    var sum = height as f64
    for below > (i & (i - 1)) {
        sum += self.sums[below - 1]
        below = below & (below - 1)
    }
    self.sums.push(sum)
}

// Places: where the rows of a list are: evenly spaced (`own` false: `count` rows `height` tall),
// or as the list's heights say.
pub type list_places_t = struct {
    bool own
    anyptr heights
    f32 height
    int count
}

fn list_places_even(f32 height, int count):list_places_t {
    return list_places_t{height: height, count: count}
}

fn list_places_own(ptr<list_heights_t> heights):list_places_t {
    return list_places_t{own: true, heights: heights as anyptr}
}

fn list_places_t.of(self):ptr<list_heights_t> {
    return self.heights as ptr<list_heights_t>
}

fn list_places_t.len(self):int {
    if self.own { return self.of().len() }
    return self.count
}

// The top and height of `row`.
fn list_places_t.span(self, int row):(f32, f32) {
    if self.own {
        var h = self.of()
        return (h.offset_of(row), h.height(row))
    }
    return ((row as f32) * self.height, self.height)
}

// The span of `row`, or of the last row, unless it is only estimated; empty at the top for a list
// without rows.
fn list_places_t.known(self, int row):(bool, f32, f32) {
    var last = self.len() - 1
    if last < 0 { return (true, 0.0 as f32, 0.0 as f32) }
    var r = row
    if r > last { r = last }
    if self.own && !self.of().is_measured(r) { return (false, 0.0 as f32, 0.0 as f32) }
    var s = self.span(r)
    return (true, s[0], s[1])
}

// The row at `offset`, or the first or last row beyond them.
fn list_places_t.row_at(self, f32 offset):int {
    if self.own { return self.of().row_at(offset) }
    var row = 0
    var at = offset / self.height
    // `as usize` takes negative values and NaN to 0.
    if at > (0.0 as f32) { row = at as int }
    var last = self.count - 1
    if last < 0 { last = 0 }
    if row > last { row = last }
    return row
}

// Whether the rows from `row` to the end are placed as they are, none of them estimated.
fn list_places_t.measured_from(self, int row):bool {
    if !self.own { return true }
    var h = self.of()
    var r = row
    for r < h.len() {
        if !h.is_measured(r) { return false }
        r += 1
    }
    return true
}

fn list_places_t.total(self):f32 {
    var s = self.span(self.len())
    return s[0]
}

// ListRows: kept in Context::lists for a list whose rows differ in height or have keys.
pub type list_rows_t = struct {
    // Rows of one height, `fixed`, without heights.
    bool has_heights
    list_heights_t heights
    f32 fixed
    int count
    // The row at the top of the view, and its key.
    int top
    bool has_key
    u64 key
    // The row that measuring keeps in place: the one at the top a pass earlier, while it is still
    // built, so that scrolling goes as far as asked over rows not measured before.
    int held
    // The rows built this pass.
    int built_start
    int built_end
    // The last pass that declared it.
    u64 seen
}

// Context::lists entry.
pub type context_list_t = struct {
    u64 id
    list_rows_t rows
}

fn list_rows_t.deinit(*self):void {
    if self.has_heights { self.heights.deinit() }
    self.has_heights = false
}

fn list_rows_t.places(*self):list_places_t {
    if self.has_heights { return list_places_own(&self.heights) }
    return list_places_even(self.fixed, self.count)
}

// RowScope: the scope of row `row` of list `list`, from the row's key.
fn list_row_scope(u64 list, fn(int):u64 key, int row):u64 {
    return ui_core_key_id_u64(list, key(row))
}

// ListRows::update: takes this pass's rows. With keys (`follow`), finds the top row again if rows
// were added or removed above it, and returns how far that moved it.
fn list_rows_t.update(*self, int count, int kind, f32 each, u64 list, bool follow, fn(int):u64 key):f32 {
    var was = self.places().span(self.top)
    var moved = -1
    if follow && self.has_key {
        var wanted = self.key
        if !(self.top < count && list_row_scope(list, key, self.top) == wanted) {
            // Most often as many rows came or went above it as the count changed by.
            var guess = self.top + count - self.count
            if guess < 0 { guess = 0 }
            if guess < count && list_row_scope(list, key, guess) == wanted {
                moved = guess
            } else {
                var far = count
                if self.top + 1 > far { far = self.top + 1 }
                var d = 1
                for d < far && moved < 0 {
                    var above = self.top - d
                    if above >= 0 && above < count && list_row_scope(list, key, above) == wanted {
                        moved = above
                    } else {
                        var below = self.top + d
                        if below < count && list_row_scope(list, key, below) == wanted { moved = below }
                    }
                    d += 1
                }
            }
        }
    }
    if moved >= 0 {
        var by = moved - self.top
        if self.has_heights { self.heights.shift(by) }
        self.held += by
        if self.held < 0 { self.held = 0 }
        self.top = moved
    }
    if kind == LIST_ROW_FIXED {
        self.deinit()
        self.fixed = each
    } else {
        if !self.has_heights {
            self.heights = list_heights_new()
            self.has_heights = true
        }
        self.heights.resize(count, each)
    }
    self.count = count
    if moved < 0 { return 0.0 as f32 }
    var now = self.places().span(moved)
    return now[0] - was[0]
}

// Context::lists.get(id): the list's index, or -1.
fn context_core_t.find_list(*self, u64 id):int {
    var i = 0
    var n = self.lists.len()
    for i < n {
        if self.lists[i].id == id { return i }
        i += 1
    }
    return -1
}

// Context::lists.remove(id), its rows dropped.
fn context_core_t.drop_list(*self, int at):void {
    self.lists[at].rows.deinit()
    var last = self.lists.len() - 1
    if at != last { self.lists[at] = self.lists[last] }
    frame_vec_truncate(&self.lists, last)
}

// lists.retain(|_, list| list.seen == frame).
fn context_core_t.retain_lists(*self):void {
    var i = 0
    for i < self.lists.len() {
        if self.lists[i].rows.seen != self.frames {
            self.drop_list(i)
        } else {
            i += 1
        }
    }
}

// Context::measure_rows: takes the heights of the rows this pass laid out, before the scroll areas
// are settled.
fn ui_core_t.measure_rows(*self):void {
    var a = 0
    for a < self.scroll_areas.len() {
        var area = self.scroll_areas[a]
        a += 1
        var at = self.ctx.find_list(area.id)
        if at < 0 || !self.ctx.lists[at].rows.has_heights { continue }
        var s = self.ctx.find_scroll_index(area.id)
        if s < 0 { continue }
        var list = &self.ctx.lists[at].rows
        var heights = &list.heights
        var state = &self.ctx.scrolls[s].state
        var held = list.held
        var within = state.offset - heights.offset_of(held)
        var tall = heights.height(held)
        // The first child is the space of the rows above.
        var changed = false
        var row = list.built_start
        var c = self.tree.nodes[area.node].first
        var skipped = false
        for c != layout_none() && row < list.built_end {
            var child = &self.tree.nodes[c]
            if !child.detached() {
                if skipped {
                    if heights.measure(row, child.rect.h) { changed = true }
                    row += 1
                } else {
                    skipped = true
                }
            }
            c = child.next
        }
        if !changed { continue }
        self.ctx.relayout = true
        // A row seen part of the way down stays in view if it became shorter.
        if within >= (0.0 as f32) && within < tall {
            var now = heights.height(held)
            if now < within { within = now }
        }
        var offset = heights.offset_of(held) + within
        if offset < (0.0 as f32) { offset = 0.0 as f32 }
        state.shift(offset - state.offset)
    }
}
