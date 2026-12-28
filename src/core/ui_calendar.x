mod core

import cpui.src.icons
import cpui.src.render
import cpui.src.simd

// Port of crates/cpui/src/ui/calendar.rs: month calendars and date pickers, for one day or a range
// of days (Ui::calendar, Ui::calendar_range, Ui::date_picker, Ui::date_range_picker).
//
// Nax has no `&mut Option<Date>`: a widget takes a ptr<date_t> (Option<Date>, `valid` false for
// None) or a ptr<calendar_span_t> (Option<(Date, Date)>, `has` false for None) and writes it back
// as Rust does. The builders place the widget on .show(), .response() or .changed(), as dropping
// or reading an Element does in Rust.

// Side of a day cell, in logical pixels, for text at a text scale of 1.
const UI_CALENDAR_CELL = 32.0
// Height of the weekday row, in logical pixels.
const UI_CALENDAR_WEEKDAYS = 24.0
// Space above and below the band that joins the ends of a range, in logical pixels.
const UI_CALENDAR_BAND_INSET = 2.0
// A picker of a range stays open this many times the theme's motion after the range is whole.
const UI_CALENDAR_LINGER = 2.5
// Diameter of the dot under today, in logical pixels.
const UI_CALENDAR_TODAY_DOT = 3.0
// Opacity of the accent in the band of a chosen range.
const UI_CALENDAR_BAND = 0.14
// How much of that a range still being chosen has.
const UI_CALENDAR_PENDING = 0.5
// Fixed, so the height does not change between months.
const UI_CALENDAR_WEEKS = 6

// icon.rs IconName values the stand-ins name (cpui.icons ICON_*).

// Option<(Date, Date)>: the first and last chosen day.
pub type calendar_span_t = struct {
    bool has
    date_t first
    date_t last
}

pub fn calendar_span(date_t first, date_t last):calendar_span_t {
    return calendar_span_t{has: true, first: first, last: last}
}

fn ui_calendar_span_same(calendar_span_t a, calendar_span_t b):bool {
    if a.has != b.has { return false }
    if !a.has { return true }
    return a.first.key() == b.first.key() && a.last.key() == b.last.key()
}

// ---------------------------------------------------------------------------
// Limits
// ---------------------------------------------------------------------------

// Limits: selectable dates, both ends included. `min`/`max` not valid are None; their day numbers
// are kept beside them so each cell compares one number.
pub type ui_calendar_limits_t = struct {
    date_t min
    date_t max
    i64 min_days
    i64 max_days
    // Disabled dates, as a range of the frame's list (Context::disabled_days).
    u32 days_start
    u32 days_end
    // Disabled weekdays, a bit for each, Monday's lowest.
    u8 weekdays
}

pub fn ui_calendar_limits_t.with_min(self, date_t date):ui_calendar_limits_t {
    var l = self
    l.min = date
    l.min_days = date.to_days()
    return l
}

pub fn ui_calendar_limits_t.with_max(self, date_t date):ui_calendar_limits_t {
    var l = self
    l.max = date
    l.max_days = date.to_days()
    return l
}

// Limits::allows for a date whose day number and weekday are known, as they are along the grid.
fn ui_calendar_limits_t.allows_at(*self, date_t date, i64 days, int weekday, ptr<vec<date_t>> off):bool {
    if self.min.valid && days < self.min_days { return false }
    if self.max.valid && days > self.max_days { return false }
    if ((self.weekdays as int) & (1 << weekday)) != 0 { return false }
    var i = self.days_start as int
    var end = self.days_end as int
    for i < end {
        var d = (*off)[i]
        if d.day == date.day && d.month == date.month && d.year == date.year { return false }
        i += 1
    }
    return true
}

// Limits::allows: whether `date` can be chosen; `off` is the frame's list of disabled dates.
pub fn ui_calendar_limits_t.allows(*self, date_t date, ptr<vec<date_t>> off):bool {
    var days = date.to_days()
    var weekday = date_mod(days + 3, 7) as int
    return self.allows_at(date, days, weekday, off)
}

// Limits::clamp: the max first, then the min.
pub fn ui_calendar_limits_t.clamp(*self, date_t date):date_t {
    var out = date
    if self.max.valid && out.key() > self.max.key() { out = self.max }
    if self.min.valid && out.key() < self.min.key() { out = self.min }
    return out
}

// Limits::seek: the date `step` days at a time from `date`, itself first, that can be chosen;
// none (not valid) within a year.
pub fn ui_calendar_limits_t.seek(*self, date_t from, i64 step, ptr<vec<date_t>> off):date_t {
    var date = from
    var i = 0
    for i <= 366 {
        if self.allows(date, off) { return date }
        var next = self.clamp(date.add_days(step))
        if next.key() == date.key() { break }
        date = next
        i += 1
    }
    return date_t{}
}

// note_dates: notes `dates` among the frame's disabled ones; returns their run.
fn ui_core_t.ui_calendar_note_dates(*self, vec<date_t> dates):(u32, u32) {
    var start = self.ctx.disabled_days.len() as u32
    var i = 0
    for i < dates.len() {
        self.ctx.disabled_days.push(dates[i])
        i += 1
    }
    return (start, self.ctx.disabled_days.len() as u32)
}

// ---------------------------------------------------------------------------
// Text: Date, Span and Heading as Display writes them, straight into Context::strings
// ---------------------------------------------------------------------------

// `{}` of a Date: 2026-03-09.
pub fn ui_core_t.ui_calendar_push_date(*self, date_t date):ui_core_range_t {
    var start = self.text_mark()
    [u8; 10] digits = []
    date.digits(&digits[0])
    self.write_bytes(&digits[0] as anyptr, 10)
    return ui_core_range_t{start: start, end: self.text_mark()}
}

// Span: a range as a button shows it, `2026-03-09 – 2026-03-15`.
fn ui_core_t.ui_calendar_push_span(*self, date_t first, date_t last):ui_core_range_t {
    var start = self.text_mark()
    [u8; 25] bytes = []
    first.digits(&bytes[0])
    bytes[10] = 32 as u8
    bytes[11] = 0xe2 as u8
    bytes[12] = 0x80 as u8
    bytes[13] = 0x93 as u8
    bytes[14] = 32 as u8
    last.digits(&bytes[15])
    self.write_bytes(&bytes[0] as anyptr, 25)
    return ui_core_range_t{start: start, end: self.text_mark()}
}

// The day of the month as Display writes a u8.
fn ui_core_t.ui_calendar_push_day(*self, int day):ui_core_range_t {
    var start = self.text_mark()
    [u8; 2] bytes = []
    if day >= 10 {
        bytes[0] = (48 + day / 10) as u8
        bytes[1] = (48 + day % 10) as u8
        self.write_bytes(&bytes[0] as anyptr, 2)
    } else {
        bytes[0] = (48 + day) as u8
        self.write_bytes(&bytes[0] as anyptr, 1)
    }
    return ui_core_range_t{start: start, end: self.text_mark()}
}

// Heading's Display: `pattern` with `{month}` and `{year}` filled in; any other `{` stays.
pub fn ui_core_t.ui_calendar_push_heading(*self, string pattern, string month, int year):ui_core_range_t {
    var start = self.text_mark()
    var n = pattern.len()
    var base = pattern.ref() as int
    var from = 0
    var i = 0
    for i < n {
        if pattern[i] != 123 {
            i += 1
            continue
        }
        if i > from { self.write_bytes((base + from) as anyptr, i - from) }
        if ui_calendar_has_at(pattern, i, '{month}') {
            self.write_str(month)
            i += 7
        } else if ui_calendar_has_at(pattern, i, '{year}') {
            self.write_int(year)
            i += 6
        } else {
            self.write_bytes((base + i) as anyptr, 1)
            i += 1
        }
        from = i
    }
    if n > from { self.write_bytes((base + from) as anyptr, n - from) }
    return ui_core_range_t{start: start, end: self.text_mark()}
}

fn ui_calendar_has_at(string s, int at, string part):bool {
    var m = part.len()
    if at + m > s.len() { return false }
    var j = 0
    for j < m {
        if s[at + j] != part[j] { return false }
        j += 1
    }
    return true
}

// ---------------------------------------------------------------------------
// The cell ids of the grid: id.with(days) for each of the six weeks' days
// ---------------------------------------------------------------------------

// Fills ids[i] with `id`.with(start + i) (FxHasher::write_i64: rotate, xor, multiply) for i in
// 0..count, and returns the first i in [lo, hi) whose id is `hot` when `has_hot`, else -1: the
// hovered day of the grid, found as Rust's `find` over the grid's days finds it.
asm ui_calendar_cell_ids_asm(u64 id, u64 start, anyptr ids, i64 count, u64 hot, i64 has_hot, i64 lo, i64 hi):i64 {
    u64 seed = 0x517cc1b727220a95
    u64 base = simd.ROTL64 id, 5
    i64 i = 0
    i64 found = -1
    anyptr out = ids
next_day:
    BGE i, count, done
    u64 step = MOV i
    u64 days = ADD start, step
    u64 word = XOR base, days
    u64 h = MUL word, seed
    [out] = ST h
    BNE found, -1, advance
    BEQ has_hot, 0, advance
    BLT i, lo, advance
    BGE i, hi, advance
    BNE h, hot, advance
    found = MOV i
advance:
    out = ADD out, 8
    i = ADD i, 1
    JMP next_day
done:
    RET found
}

// ---------------------------------------------------------------------------
// The month: Calendar::show, CalendarRange::show and the picker's calendar
// ---------------------------------------------------------------------------

// View: the shown month (its first day) and last frame's value; a change by the app turns to it.
type ui_calendar_view_t = struct {
    date_t month
    calendar_span_t seen
    // Choosing a range: the day chosen first, while the second is awaited.
    date_t anchor
    // Choosing a range: the day the keyboard is on.
    date_t cursor
    // Choosing a range: the day a range begun reaches to, the last the pointer or the keyboard was
    // on, so the range stays when the pointer leaves the days.
    date_t reach
    // The day under the pointer last frame.
    date_t hovered
    // Whether the button that began the range is still held: releasing it on another day completes
    // the range.
    bool dragging
}

// What a calendar chooses: one day (`range` null) or a first and a last day (`day` null).
type ui_calendar_pick_t = struct {
    ptr<date_t> day
    ptr<calendar_span_t> range
}

// Pick::span: the first and last chosen day; the same day twice for one day.
fn ui_calendar_pick_t.span(*self):calendar_span_t {
    if self.range != null { return *self.range }
    var d = *self.day
    if d.valid { return calendar_span_t{has: true, first: d, last: d} }
    return calendar_span_t{}
}

fn ui_calendar_keys():u64 {
    return input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END) | input_keyset_of(KEY_PAGE_UP) | input_keyset_of(KEY_PAGE_DOWN)
}

// The style of one piece of a range's band, `x` from the day's left and `w` wide.
fn ui_calendar_band_piece(f32 x, f32 w, f32 side, render.color_t tint):style_t {
    var s = style_default()
    s.width = sizing_fixed(w)
    s.height = sizing_fixed(side - 2.0 * (UI_CALENDAR_BAND_INSET as f32))
    s.offset_x = x
    s.offset_y = UI_CALENDAR_BAND_INSET as f32
    s.has_background = true
    s.background = tint
    return s
}

fn ui_calendar_ring(ptr<style_t> s, ptr<theme_t> t, f32 ring):void {
    if ring <= 0.0 { return }
    s.has_ring = true
    s.ring_width = 3.0
    s.ring_color = t.ring.alpha(t.ring.a * ring)
}

fn ui_calendar_dim(ptr<style_t> s, ptr<theme_t> t, bool dim):void {
    if !dim { return }
    var o = t.disabled_opacity
    if o < 0.0 { o = 0.0 }
    if o > 1.0 { o = 1.0 }
    s.opacity = o
}

// The next day, as the grid walks its days one by one.
fn ui_calendar_next_day(date_t d):date_t {
    var out = d
    out.day += 1
    if out.day > date_days_in_month(out.year, out.month) {
        out.day = 1
        out.month += 1
        if out.month > 12 {
            out.month = 1
            out.year += 1
        }
    }
    return out
}

// month(): `autofocus` takes focus on first appearance. Returns the response (`changed` when the
// value changed) and whether the choice was made this frame: a day clicked, or a range completed.
fn ui_core_t.ui_calendar_month(*self, ui_calendar_pick_t pick, ptr<ui_calendar_limits_t> limits, bool autofocus):(ui_core_response_t, bool) {
    var id = self.next_id(UI_KIND_CONTAINER)
    var disabled = self.disabled
    var response = self.respond(id, !disabled)
    var t = &self.theme
    var locale = &self.locale
    var today = date_today()
    var ranged = pick.range != null
    var appears = self.ctx.rect_at(id) < 0
    if autofocus && !disabled && appears {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = id
    }
    var off = &self.ctx.disabled_days

    var current = pick.span()
    var fresh = ui_calendar_view_t{}
    if current.has { fresh.month = current.first.first_of_month() } else { fresh.month = today.first_of_month() }
    fresh.seen = current
    var kept = self.local_mut_pair(id, 'view', fresh)
    var view = *kept
    // A range begun in a popup closed since is given up.
    if !ui_calendar_span_same(view.seen, current) || (appears && ranged) { view = fresh }
    var keys = ui_calendar_keys()
    if ranged { keys = keys | keyset_activate() }
    if view.anchor.valid { keys = keys | input_keyset_of(KEY_ESCAPE) }
    var focus = self.take_focus(id, keys)
    var focused = focus[0]
    var ring = focus[1]
    var first_weekday = 0
    if locale.week_starts_on_sunday { first_weekday = 6 }

    // The day the keyboard is on: the chosen day, or in a range the cursor.
    var at = date_t{}
    if ranged {
        at = view.cursor
        if !at.valid && current.has { at = current.last }
    } else {
        at = *pick.day
    }
    var picked = date_t{}
    if focused {
        var before = at
        var input_keys = self.ctx.input.widget_keys()
        var k = 0
        for k < input_keys.len() {
            var key = input_keys[k]
            k += 1
            var from = today
            if at.valid { from = at }
            // Where the key leads, and which way to go on from a disabled date there.
            var to = from
            i64 onward = 0
            if key == KEY_LEFT {
                to = from.add_days(-1)
                onward = -1
            } else if key == KEY_RIGHT {
                to = from.add_days(1)
                onward = 1
            } else if key == KEY_UP {
                to = from.add_days(-7)
                onward = -7
            } else if key == KEY_DOWN {
                to = from.add_days(7)
                onward = 7
            } else if key == KEY_HOME {
                var column = ((from.weekday() as int) + 7 - first_weekday) % 7
                to = from.add_days(-(column as i64))
                onward = 1
            } else if key == KEY_END {
                var column = ((from.weekday() as int) + 7 - first_weekday) % 7
                to = from.add_days((6 - column) as i64)
                onward = -1
            } else if key == KEY_PAGE_UP {
                to = from.add_months(-1)
                onward = -1
            } else if key == KEY_PAGE_DOWN {
                to = from.add_months(1)
                onward = 1
            } else if (key == KEY_SPACE || key == KEY_ENTER) && ranged && !appears {
                // Not the press that opened the calendar.
                at = limits.clamp(from)
                picked = date_t{}
                if limits.allows(at, off) { picked = at }
                continue
            } else if key == KEY_ESCAPE && ranged {
                view.anchor = date_t{}
                view.dragging = false
                continue
            } else {
                continue
            }
            // The arrows choose a single day, so they pass over disabled ones; the cursor of a
            // range goes anywhere, to reach across them.
            to = limits.clamp(to)
            if ranged {
                at = to
            } else {
                var found = limits.seek(to, onward, off)
                if found.valid { at = found }
            }
        }
        if !at.same(before) {
            if ranged {
                view.cursor = at
                view.reach = at
            } else {
                *pick.day = at
                response.changed = true
            }
            if at.valid { view.month = at.first_of_month() }
        }
    }

    var month_first = view.month
    var start = month_first.to_days() - ((((month_first.weekday() as int) + 7 - first_weekday) % 7) as i64)
    // The cells' ids, and the day under the pointer among those that exist.
    [u64; 42] cells = []
    var lo = 0 as i64
    if start < DATE_FIRST_DAY as i64 { lo = DATE_FIRST_DAY as i64 - start }
    var hi = (DATE_LAST_DAY as i64) - start + 1
    if hi > 42 { hi = 42 }
    var has_hot = 0 as i64
    if self.ctx.has_hot { has_hot = 1 }
    var hot_at = ui_calendar_cell_ids_asm(id, start as u64, &cells[0] as anyptr, 42, self.ctx.hot, has_hot, lo, hi)
    var hovered = date_t{}
    if hot_at >= 0 && !disabled {
        var day = date_from_days(start + hot_at)
        if limits.allows(day, off) { hovered = day }
    }
    if hovered.valid && !hovered.same(view.hovered) { view.reach = hovered }
    view.hovered = hovered
    // What is drawn as chosen. A range begun reaches to where the pointer or the keyboard is.
    var span = calendar_span_t{}
    if view.anchor.valid {
        var to = view.anchor
        if view.reach.valid { to = view.reach }
        if to.key() < view.anchor.key() {
            span = calendar_span(to, view.anchor)
        } else {
            span = calendar_span(view.anchor, to)
        }
    } else {
        span = pick.span()
    }
    var span_first = span.first.key()
    var span_last = span.last.key()
    // Paler while the other end is awaited, and deepening once it is chosen.
    var pending = 1.0 as f32
    if view.anchor.valid { pending = UI_CALENDAR_PENDING as f32 }
    var depth = self.animate(id, 0, pending)
    // The focus ring goes on the keyboard's day, or on the calendar if that day is not shown.
    var marked = false
    var marked_key = 0 as i32
    if at.valid {
        var offset = at.to_days() - start
        if offset >= 0 && offset < 42 {
            marked = true
            marked_key = at.key()
        }
    }
    var style = style_column()
    style.gap = 4.0
    style.radius = render.corners_all(t.radius)
    if !marked { ui_calendar_ring(&style, t, ring) }
    ui_calendar_dim(&style, t, disabled)
    var node = self.open_box(&style, false)
    if !disabled { self.widget_add(id, node) }
    var heading = self.ui_calendar_push_heading(locale.month_heading, locale.months[(month_first.month - 1) as int], month_first.year as int)
    var side = self.theme.taller(UI_CALENDAR_CELL as f32)
    var weekdays = self.theme.taller(UI_CALENDAR_WEEKDAYS as f32)
    var turned = 0
    self.nested_enter(id)
    self.open_plain(style_row().w_fill().items_center())
    var before = self.button(locale.previous_month).icon(icon_named(icons.ICON_CHEVRON_LEFT))
    if before.icon_only().ghost().small().tooltip(locale.previous_month).clicked() { turned -= 1 }
    self.open_plain(style_row().fill().center())
    self.text_leaf_range(heading, t.font_size, t.foreground, true)
    self.tree.close()
    var after = self.button(locale.next_month).icon(icon_named(icons.ICON_CHEVRON_RIGHT))
    if after.icon_only().ghost().small().tooltip(locale.next_month).clicked() { turned += 1 }
    self.tree.close()

    self.open_plain(style_row())
    var name_style = style_row().w_px(side).h_px(weekdays).center()
    var col = 0
    for col < 7 {
        var name = self.push_text(locale.weekdays[(first_weekday + col) % 7])
        self.open_box(&name_style, false)
        self.text_leaf_range(name, t.font_size_sm, t.muted_foreground, false)
        self.tree.close()
        col += 1
    }
    self.tree.close()
    self.nested_leave()
    // Tab order: month buttons, then the calendar.
    if !disabled { self.focus_order(id, node) }

    // The grid walks its days in order: each cell's date follows the last one's.
    var walk_days = start
    if walk_days < DATE_FIRST_DAY as i64 { walk_days = DATE_FIRST_DAY as i64 }
    var date = date_from_days(walk_days)
    var today_key = today.key()
    var shown_month = month_first.month
    var input = &self.ctx.input
    var blank = style_default().w_px(side).h_px(side)
    var cell_stack = style_stack().w_px(side).h_px(side)
    var clicked = false
    var i = 0
    var week = 0
    for week < UI_CALENDAR_WEEKS {
        self.open_plain(style_row())
        var day = 0
        for day < 7 {
            var days = start + (i as i64)
            var cell = cells[i]
            i += 1
            if days < DATE_FIRST_DAY as i64 || days > DATE_LAST_DAY as i64 {
                // A cell beyond the supported years is blank instead of repeating the nearest date.
                self.leaf_plain(blank)
                day += 1
                continue
            }
            var cur = date
            date = ui_calendar_next_day(date)
            var key = cur.key()
            var weekday = (first_weekday + day) % 7
            var enabled = !disabled && limits.allows_at(cur, days, weekday, off)
            var pointer = self.respond(cell, false)
            var hot = self.ctx.has_hot && self.ctx.hot == cell
            if enabled && input.pressed && hot {
                self.ctx.focus.focus_set = true
                self.ctx.focus.focus = id
                self.ctx.focus_claimed = true
                self.ctx.focus.focus_visible = false
            }
            // One day is chosen by a click. The ends of a range are chosen as the button goes
            // down, or by dragging from one to the other.
            var here = enabled && hot
            var dropped = view.dragging && input.released && !(view.anchor.valid && view.anchor.key() == key)
            var chosen = false
            if ranged {
                chosen = here && (input.pressed || dropped)
            } else {
                chosen = enabled && pointer.clicked
            }
            if chosen {
                picked = cur
                clicked = true
            }
            var end = span.has && (key == span_first || key == span_last)
            var within = span.has && span_first < key && key < span_last
            // A band joins the ends of a range of several days, behind the days.
            var band = span.has && span_first != span_last && (end || within)
            // Shown at once, so the range keeps up with the pointer, and faded out.
            var ended = self.fade(cell, 0, end, 1.0)
            if end { ended = 1.0 }
            var banded = self.fade(cell, 1, band, 1.0)
            if band { banded = 1.0 }
            var lit_on = !end && !within && enabled && pointer.hovered
            var lit = self.fade(cell, 2, lit_on, 1.0)
            if lit_on { lit = 1.0 }
            if ranged { self.open_box(&cell_stack, false) }
            if banded > 0.0 {
                var tint = t.accent.alpha((UI_CALENDAR_BAND as f32) * depth * banded)
                var half = side / 2.0
                // An end takes the half towards the other end, unless the week ends there. A day
                // between them, or one fading out, is rounded where the week ends.
                var first_end = band && key == span_first
                var last_end = band && key == span_last
                if (first_end && day == 6) || (last_end && day == 0) {
                } else if first_end {
                    self.leaf_plain(ui_calendar_band_piece(half, half, side, tint))
                } else if last_end {
                    self.leaf_plain(ui_calendar_band_piece(0.0, half, side, tint))
                } else if day == 0 || day == 6 {
                    // Wider than the day by the radius, with the inner corners clipped off.
                    var r = t.radius_sm
                    var x = -r
                    if day == 0 { x = 0.0 }
                    var clip = cell_stack
                    clip.clip = true
                    self.open_box(&clip, false)
                    var piece = ui_calendar_band_piece(x, side + r, side, tint)
                    piece.radius = render.corners_all(r)
                    self.leaf_plain(piece)
                    self.tree.close()
                } else {
                    self.leaf_plain(ui_calendar_band_piece(0.0, side, side, tint))
                }
            }
            var outside = cur.month != shown_month
            // Today is in the accent and bold, with a dot under it.
            var is_today = key == today_key
            var cs = style_row()
            if is_today { cs = style_stack() }
            cs.width = sizing_fixed(side)
            cs.height = sizing_fixed(side)
            cs.cross = ALIGN_CENTER
            cs.main = ALIGN_CENTER
            cs.radius = render.corners_all(t.radius_sm)
            var color = t.foreground
            if is_today {
                color = t.accent
            } else if outside || (!disabled && !enabled) {
                // Dimmed too, a disabled day is fainter than one of another month.
                color = t.muted_foreground
            }
            color = color.mix(t.accent_foreground, ended)
            if ended > 0.0 {
                cs.has_background = true
                cs.background = t.accent.alpha(ended)
            } else if lit > 0.0 {
                cs.has_background = true
                cs.background = t.muted.alpha(lit)
            }
            if marked && marked_key == key { ui_calendar_ring(&cs, t, ring) }
            ui_calendar_dim(&cs, t, !disabled && !enabled)
            var cell_node = self.open_box(&cs, false)
            if enabled { self.widget_add(cell, cell_node) }
            self.text_leaf_range(self.ui_calendar_push_day(cur.day as int), t.font_size, color, is_today)
            if is_today {
                var dot = style_default().w_px(UI_CALENDAR_TODAY_DOT as f32).h_px(UI_CALENDAR_TODAY_DOT as f32)
                dot.radius = render.corners_all((UI_CALENDAR_TODAY_DOT as f32) / 2.0)
                dot.offset_y = side / 2.0 - (UI_CALENDAR_TODAY_DOT as f32) - 2.0
                dot.has_background = true
                dot.background = color
                self.leaf_plain(dot)
            }
            self.tree.close()
            if ranged { self.tree.close() }
            var label = self.ui_calendar_push_date(cur)
            var access = self.describe(cell, cell_node, ACCESS_ROLE_BUTTON)
            access.label = label
            access.set_selected(end || within)
            access.disabled = !enabled
            day += 1
        }
        self.tree.close()
        week += 1
    }
    self.tree.close()
    var group = self.describe(id, node, ACCESS_ROLE_GROUP)
    group.label = heading

    var done = false
    if picked.valid {
        view.month = picked.first_of_month()
        if ranged {
            view.cursor = picked
            if view.anchor.valid {
                var anchor = view.anchor
                view.anchor = date_t{}
                var whole = calendar_span(anchor, picked)
                if picked.key() < anchor.key() { whole = calendar_span(picked, anchor) }
                if !ui_calendar_span_same(*pick.range, whole) { response.changed = true }
                *pick.range = whole
                done = true
            } else {
                view.anchor = picked
                view.reach = picked
                view.dragging = clicked
            }
        } else {
            if !(*pick.day).same(picked) { response.changed = true }
            *pick.day = picked
            done = clicked
        }
    }
    if turned != 0 { view.month = view.month.add_months(turned as i32) }
    if !self.ctx.input.down { view.dragging = false }
    view.seen = pick.span()
    // The key was declared above; its box is the same this frame.
    *kept = view
    return (response, done)
}

// ---------------------------------------------------------------------------
// Ui::calendar and Ui::calendar_range
// ---------------------------------------------------------------------------

// Calendar / CalendarRange: a month calendar being set up; `day` or `range` is the value.
pub type ui_calendar_t = struct {
    ptr<ui_core_t> ui
    ptr<date_t> day
    ptr<calendar_span_t> range
    ui_calendar_limits_t limits
    ui_element_t el
}

// Ui::calendar: a calendar of one month with `value` selected. Clicking a day sets `value`, and
// the arrow buttons change the month. While focused, the arrow keys move by a day or week, Home
// and End go to the ends of the week, and Page Up and Page Down move by a month.
pub fn ui_core_t.calendar(*self, ptr<date_t> value):ui_calendar_t {
    return ui_calendar_t{ui: self, day: value}
}

// Ui::calendar_range: a calendar of one month for choosing a range of days. The first click
// chooses one end and the second the other, in either order, or one drag from one end to the
// other; `value` is set when both are chosen, to the earlier and the later day.
pub fn ui_core_t.calendar_range(*self, ptr<calendar_span_t> value):ui_calendar_t {
    return ui_calendar_t{ui: self, range: value}
}

// Disables these dates: they are dimmed and cannot be chosen.
pub fn ui_calendar_t.disabled_dates(self, vec<date_t> dates):ui_calendar_t {
    var c = self
    var run = c.ui.ui_calendar_note_dates(dates)
    c.limits.days_start = run[0]
    c.limits.days_end = run[1]
    return c
}

// Disables these days of every week, numbered as Date::weekday does: Monday is 0.
pub fn ui_calendar_t.disabled_weekdays(self, vec<int> weekdays):ui_calendar_t {
    var c = self
    c.limits.weekdays = ui_calendar_weekday_mask(weekdays)
    return c
}

// The earliest choosable day. Earlier days are dimmed.
pub fn ui_calendar_t.min(self, date_t date):ui_calendar_t {
    var c = self
    c.limits = c.limits.with_min(date)
    return c
}

// The latest choosable day. Later days are dimmed.
pub fn ui_calendar_t.max(self, date_t date):ui_calendar_t {
    var c = self
    c.limits = c.limits.with_max(date)
    return c
}

@ui_element(ui_calendar_t, self, calendar_show)

// Calendar::show / CalendarRange::show, inside Element::place.
fn ui_core_t.calendar_show(*self, ptr<ui_calendar_t> c):ui_core_response_t {
    self.ctx.composite = true
    var pick = ui_calendar_pick_t{day: c.day, range: c.range}
    var shown = self.ui_calendar_month(pick, &c.limits, false)
    var response = shown[0]
    return response
}

// ---------------------------------------------------------------------------
// Ui::date_picker and Ui::date_range_picker
// ---------------------------------------------------------------------------

// DatePicker / DateRangePicker: a picker being set up; `day` or `range` is the value.
pub type ui_date_picker_t = struct {
    ptr<ui_core_t> ui
    ptr<date_t> day
    ptr<calendar_span_t> range
    ui_calendar_limits_t limits
    ui_core_range_t placeholder_text
    bool has_width
    sizing_t width
    ui_element_t el
}

// Ui::date_picker: a button showing `value` as 2026-03-09. Clicking opens a calendar, where
// choosing a day sets `value` and closes it. The calendar's keys work there; Enter keeps the
// selected day and Escape closes it.
pub fn ui_core_t.date_picker(*self, ptr<date_t> value):ui_date_picker_t {
    return ui_date_picker_t{ui: self, day: value}
}

// Ui::date_range_picker: a button showing `value` as 2026-03-09 – 2026-03-15. Clicking opens a
// calendar for a range, which closes a moment after both ends are chosen. Escape closes it and
// leaves `value` as it was.
pub fn ui_core_t.date_range_picker(*self, ptr<calendar_span_t> value):ui_date_picker_t {
    return ui_date_picker_t{ui: self, range: value}
}

pub fn ui_date_picker_t.disabled_dates(self, vec<date_t> dates):ui_date_picker_t {
    var p = self
    var run = p.ui.ui_calendar_note_dates(dates)
    p.limits.days_start = run[0]
    p.limits.days_end = run[1]
    return p
}

pub fn ui_date_picker_t.disabled_weekdays(self, vec<int> weekdays):ui_date_picker_t {
    var p = self
    p.limits.weekdays = ui_calendar_weekday_mask(weekdays)
    return p
}

// The text shown without a date, by default the Locale's "Pick a date" ("Pick a date range").
pub fn ui_date_picker_t.placeholder(self, string text):ui_date_picker_t {
    var p = self
    p.placeholder_text = p.ui.push_text(text)
    return p
}

pub fn ui_date_picker_t.min(self, date_t date):ui_date_picker_t {
    var p = self
    p.limits = p.limits.with_min(date)
    return p
}

pub fn ui_date_picker_t.max(self, date_t date):ui_date_picker_t {
    var p = self
    p.limits = p.limits.with_max(date)
    return p
}

// The width; a plain length is a fixed width. By default it fits a date and the placeholder.
pub fn ui_date_picker_t.w(self, sizing_t width):ui_date_picker_t {
    var p = self
    p.has_width = true
    p.width = width
    return p
}

pub fn ui_date_picker_t.w_fill(self):ui_date_picker_t {
    return self.w(sizing_fill())
}

@ui_element(ui_date_picker_t, self, date_picker_show)

// The local `(button, "closing")`: when a whole range's calendar closes (Option<Instant>).
type ui_calendar_closing_t = struct {
    bool has
    f64 at
}

// DatePicker::show / DateRangePicker::show (picker()), inside Element::place: the button of a
// picker, and its calendar while open.
fn ui_core_t.date_picker_show(*self, ptr<ui_date_picker_t> p):ui_core_response_t {
    self.ctx.composite = true
    var pick = ui_calendar_pick_t{day: p.day, range: p.range}
    var ranged = p.range != null
    var button = self.popup_button(keyset_activate(), false)
    var t = &self.theme

    var placeholder = p.placeholder_text
    if placeholder.end <= placeholder.start {
        if ranged {
            placeholder = self.push_text(self.locale.pick_date_range)
        } else {
            placeholder = self.push_text(self.locale.pick_date)
        }
    }
    var px = t.spacing * 1.5
    var gap = 8.0 as f32
    var font = t.font_size
    var icon = t.font_size + 2.0
    var width = p.width
    if !p.has_width {
        var longest = ui_core_range_t{}
        if ranged {
            longest = self.push_text('0000-00-00 – 0000-00-00')
        } else {
            longest = self.push_text('0000-00-00')
        }
        var widest = self.measure(longest, font)
        var other = self.measure(placeholder, font)
        if other > widest { widest = other }
        // The icon gap and a 1 px border on each side.
        width = sizing_fixed(widest + 2.0 * px + gap + icon + 2.0)
    }
    var value = pick.span()
    var node = self.popup_button_box_begin(&button, popup_button_box_t{width: width, height: t.control_height, px: px, gap: gap})
    self.icon_leaf(icons.ICON_CALENDAR, icon, t.muted_foreground)
    var shown_node = -1
    if value.has {
        var text = ui_core_range_t{}
        if ranged {
            text = self.ui_calendar_push_span(value.first, value.last)
        } else {
            text = self.ui_calendar_push_date(value.first)
        }
        shown_node = self.tree.nodes.len()
        self.text_from(text).text_px(font).text_color(t.foreground).truncate().show()
    } else {
        self.text_from(placeholder).text_px(font).text_color(t.muted_foreground).truncate().show()
    }
    self.popup_button_box_end()
    var shown = ui_core_range_t{}
    if shown_node >= 0 { shown = self.text_of(shown_node as u32) }

    self.popup_dismiss(&button, true)
    var open = button.open
    var fade = self.float_shown(button.id, open)
    var has_calendar = false
    var grid = ui_core_response_t{}
    var done = false
    var layer = ui_float_layer_t{}
    if fade > 0.0 {
        var anchor = button.response.last_rect
        var style = self.panel_style(t.spacing * 1.5).with_opacity(fade)
        var inert = self.inert_begin(open)
        var place = place_below(anchor).following(button.response.id)
        layer = self.float_layer_begin(place, style, true)
        var month = self.ui_calendar_month(pick, &p.limits, true)
        grid = month[0]
        done = month[1]
        self.float_layer_end()
        self.inert_end(&inert)
        has_calendar = true
    }
    var closing_slot = self.local_mut_pair(button.id, 'closing', ui_calendar_closing_t{})
    if has_calendar && open {
        self.describe(layer.id, layer.node, ACCESS_ROLE_GROUP)
        button.response.changed = grid.changed
        // Enter or Space on a calendar of one day confirms and closes, except the press that
        // opened it. A calendar of a range takes them itself, and closes when the range is whole.
        var on_grid = self.ctx.focus.focus_set && self.ctx.focus.focus == grid.id
        if on_grid { self.ctx.claim_keys(keyset_activate()) }
        var confirmed = !ranged && !button.opened && self.activated(on_grid)
        // A range stays for a moment once it is whole, to be seen before the calendar closes.
        var linger = 0.0 as f64
        if t.motion_enabled(MOTION_EFFECT_POPUP) { linger = (t.motion * (UI_CALENDAR_LINGER as f32)) as f64 }
        var now = 0.0 as f64
        if self.ctx.has_last_time { now = self.ctx.last_time }
        var closing = *closing_slot
        if done && ranged && linger > 0.0 { closing = ui_calendar_closing_t{has: true, at: now + linger} }
        var due = closing.has && now >= closing.at
        if (done && !closing.has) || confirmed || due {
            closing = ui_calendar_closing_t{}
            self.popup_close(&button)
        } else if closing.has {
            self.wake_at(closing.at)
        }
        *closing_slot = closing
    } else {
        *closing_slot = ui_calendar_closing_t{}
    }
    self.popup_describe(&button, node, shown, true, placeholder)
    var response = button.response
    return response
}
