// Port of cpui's calendar tests: the unit tests of ui/calendar.rs and date.rs, and
// tests/integration/calendar.rs for Ui::calendar, date_picker, calendar_range and
// date_range_picker.
import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

// The harness's clock stands still, as cpui_test's does until it is moved.
f64 g_now = 1.0

fn date(int y, int m, int d):core.date_t { return core.date_new(y as i32, m as i32, d as i32) }
fn range(int first, int last):core.calendar_span_t { return core.calendar_span(date(2026, 3, first), date(2026, 3, last)) }
fn same_day(core.date_t a, core.date_t b):bool { return a.same(b) }
fn same_span(core.calendar_span_t a, core.calendar_span_t b):bool {
    if a.has != b.has { return false }
    if !a.has { return true }
    return a.first.same(b.first) && a.last.same(b.last)
}

// ---------------------------------------------------------------------------
// The harness: frames, pointer and keys, and the accessibility tree
// ---------------------------------------------------------------------------

fn frame(ptr<core.app_runner_t> runner) {
    runner.run_frame(g_now)
}

// Harness::with(Setup::new()): transitions are off, so a change shows in the frame it is made.
fn harness(core.app_runner_app_t app, f32 w, f32 h):core.app_runner_t {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(app, w, h, theme)
    runner.start()
    frame(&runner)
    return runner
}

fn find(ptr<core.app_runner_t> runner, int role, string label):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && tree.nodes[i].has_label && tree.nodes[i].label == label { return tree.nodes[i] }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn center_of(core.access_tree_node_t n):(f32, f32) {
    return (n.bounds.x + n.bounds.w / 2.0, n.bounds.y + n.bounds.h / 2.0)
}

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    frame(runner)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

fn click(ptr<core.app_runner_t> runner, int role, string label) {
    var n = find(runner, role, label)
    check(n.id != 0, 'clicked widget exists')
    var c = center_of(n)
    click_at(runner, c[0], c[1])
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
}

// The name of the last group: the calendar's heading.
fn heading_is(ptr<core.app_runner_t> runner, string want):bool {
    var tree = runner.ui.accessibility()
    var i = tree.nodes.len() - 1
    for i >= 0 {
        if tree.nodes[i].role == core.ACCESS_ROLE_GROUP && tree.nodes[i].has_label {
            return tree.nodes[i].label == want
        }
        i -= 1
    }
    return false
}

fn is_day_label(string s):bool {
    return s.len() == 10 && s[4] == 45
}

// Day names from the top left.
fn days(ptr<core.app_runner_t> runner):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == core.ACCESS_ROLE_BUTTON && n.has_label && is_day_label(n.label) { out.push(n.label) }
        i += 1
    }
    return out
}

// The days drawn as chosen, as days of the month.
fn chosen(ptr<core.app_runner_t> runner):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == core.ACCESS_ROLE_BUTTON && n.has_selected && n.selected && n.has_label && is_day_label(n.label) {
            out.push(((n.label[8] as int) - 48) * 10 + (n.label[9] as int) - 48)
        }
        i += 1
    }
    return out
}

fn chosen_are(ptr<core.app_runner_t> runner, int first, int last):bool {
    var c = chosen(runner)
    if c.len() != last - first + 1 { return false }
    var i = 0
    for i < c.len() {
        if c[i] != first + i { return false }
        i += 1
    }
    return true
}

fn combo(ptr<core.app_runner_t> runner):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == core.ACCESS_ROLE_COMBO_BOX { return tree.nodes[i] }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn open_picker(ptr<core.app_runner_t> runner) {
    var c = center_of(combo(runner))
    click_at(runner, c[0], c[1])
    frame(runner)
}

// ---------------------------------------------------------------------------
// Unit tests (ui/calendar.rs, date.rs)
// ---------------------------------------------------------------------------

fn heading_text(ptr<core.ui_core_t> ui, string pattern):string {
    var range = ui.ui_calendar_push_heading(pattern, 'March', 2026)
    return ui.text_slice(range)
}

fn the_heading_follows_the_pattern() {
    var ui = core.ui_core_new(core.theme_light(true))
    check(heading_text(&ui, '{month} {year}') == 'March 2026', 'heading month year')
    check(heading_text(&ui, '{year}年{month}') == '2026年March', 'heading year first')
    check(heading_text(&ui, '{year} {other} {') == '2026 {other} {', 'heading keeps other braces')
}

fn limits_clamp_to_the_nearest_allowed_day() {
    var off = vec<core.date_t>.alloc(&ac.heap, core.date_t{}, 0)
    var limits = core.ui_calendar_limits_t{}
    limits = limits.with_min(date(2026, 3, 5)).with_max(date(2026, 3, 20))
    check(limits.allows(date(2026, 3, 5), &off) && limits.allows(date(2026, 3, 20), &off), 'limits allow their ends')
    check(!limits.allows(date(2026, 3, 4), &off) && !limits.allows(date(2026, 3, 21), &off), 'limits refuse outside')
    check(limits.clamp(date(2026, 3, 1)).same(date(2026, 3, 5)), 'clamp up to min')
    check(limits.clamp(date(2026, 3, 31)).same(date(2026, 3, 20)), 'clamp down to max')
    var none = core.ui_calendar_limits_t{}
    check(none.clamp(date(2026, 3, 31)).same(date(2026, 3, 31)), 'no limits keep the day')
}

fn days_round_trip_across_centuries_and_leap_years() {
    check(date(1970, 1, 1).to_days() == 0, 'epoch is day 0')
    check(date(2000, 3, 1).to_days() == 11017, '2000-03-01')
    var start = date(1899, 12, 25).to_days()
    var weekday = core.date_from_days(start).weekday()
    var ok = true
    var days = start
    for days < start + 366 * 250 {
        var d = core.date_from_days(days)
        if d.to_days() != days || !core.date_new(d.year, d.month, d.day).valid || d.weekday() != weekday {
            ok = false
            break
        }
        weekday = (weekday + 1) % 7
        days += 1
    }
    check(ok, 'every day round-trips and weekdays are consecutive')
}

fn arithmetic_stops_at_the_supported_years() {
    var first = date(1, 1, 1)
    var last = date(9999, 12, 31)
    i64 most = 9223372036854775807
    check(first.add_days(-1).same(first), 'first - 1 day')
    check(last.add_days(most).same(last), 'last + i64::MAX days')
    check(first.add_months(-1).same(first), 'first - 1 month')
    check(last.add_months(2147483647 as i32).same(last), 'last + i32::MAX months')
    check(first.add_months(12).same(date(2, 1, 1)), 'first + 12 months')
    check(core.DATE_FIRST_DAY as i64 == first.to_days() && core.DATE_LAST_DAY as i64 == last.to_days(), 'first and last days')
}

fn utc_dates_follow_the_epoch() {
    check(core.date_utc_date(0).same(date(1970, 1, 1)), 'utc 0')
    check(core.date_utc_date(-1).same(date(1969, 12, 31)), 'utc -1')
    check(core.date_utc_date(1700000000).same(date(2023, 11, 14)), 'utc 1.7e9')
    check(core.date_today().year >= 2025, 'today is recent')
}

// ---------------------------------------------------------------------------
// Ui::calendar
// ---------------------------------------------------------------------------

pub type month_app_t = struct {
    core.date_t day
    core.date_t min
    core.date_t max
    // Disables weekends and the 10th of March.
    bool closed
    int changes
}

fn month_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<month_app_t>
    var c = ui.calendar(&s.day)
    if s.min.valid { c = c.min(s.min) }
    if s.max.valid { c = c.max(s.max) }
    if s.closed {
        var weekend = vec<int>.alloc(&ac.heap, 0, 0)
        weekend.push(5)
        weekend.push(6)
        var holidays = vec<core.date_t>.alloc(&ac.heap, core.date_t{}, 0)
        holidays.push(date(2026, 3, 10))
        c = c.disabled_weekdays(weekend).disabled_dates(holidays)
        weekend.deinit()
        holidays.deinit()
    }
    if c.changed() { s.changes += 1 }
}

fn window(ptr<month_app_t> s):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, month_ui as core.app_runner_ui_fn_t)
    return harness(app, 400.0 as f32, 300.0 as f32)
}

fn it_shows_six_weeks_around_the_selected_month() {
    var s = month_app_t{day: date(2026, 3, 9)}
    var runner = window(&s)
    check(heading_is(&runner, 'March 2026'), 'heading March 2026')
    var d = days(&runner)
    // March 1, 2026 is a Sunday, where English weeks start.
    check(d.len() == 42 && d[0] == '2026-03-01' && d[41] == '2026-04-11', 'six weeks from Sunday March 1')
    var sel = find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-09')
    check(sel.has_selected && sel.selected, 'the value is selected')
    var other = find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-10')
    check(other.has_selected && !other.selected, 'another day is not')
}

fn days_outside_the_supported_years_leave_blank_cells() {
    var a = month_app_t{day: date(1, 1, 1)}
    var first = window(&a)
    var b = month_app_t{day: date(9999, 12, 31)}
    var last = window(&b)
    var f = find(&first, core.ACCESS_ROLE_BUTTON, '0001-01-01').bounds
    var l = find(&last, core.ACCESS_ROLE_BUTTON, '9999-12-31').bounds
    check(f.x == f.w, 'Monday is in the second column')
    check(l.x == 5.0 * l.w, 'Friday is in the sixth column')
    check(days(&first).len() == 41 && days(&last).len() == 34, 'blank cells beyond the years')
}

fn clicking_a_day_selects_it_and_the_arrows_turn_the_month() {
    var s = month_app_t{day: date(2026, 3, 9)}
    var runner = window(&s)
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-20')
    check(same_day(s.day, date(2026, 3, 20)) && s.changes == 1, 'click selects the day')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-20')
    check(s.changes == 1, 'clicking the same day again is not a change')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Next month')
    frame(&runner)
    check(heading_is(&runner, 'April 2026'), 'next month')
    check(same_day(s.day, date(2026, 3, 20)), 'changing the month keeps the value')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Previous month')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Previous month')
    frame(&runner)
    check(heading_is(&runner, 'February 2026'), 'previous month twice')
    // A neighboring month's day selects it and turns the month.
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-03')
    frame(&runner)
    check(same_day(s.day, date(2026, 3, 3)) && heading_is(&runner, 'March 2026'), 'a neighboring day turns the month')
    s.day = date(2027, 12, 25)
    frame(&runner)
    frame(&runner)
    check(heading_is(&runner, 'December 2027'), 'a value set by the app turns to its month')
}

fn the_keyboard_moves_by_days_weeks_and_months() {
    var s = month_app_t{day: date(2026, 3, 9)}
    var runner = window(&s)
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-11')
    key(&runner, core.KEY_RIGHT)
    check(same_day(s.day, date(2026, 3, 12)), 'Right')
    key(&runner, core.KEY_DOWN)
    check(same_day(s.day, date(2026, 3, 19)), 'Down')
    key(&runner, core.KEY_LEFT)
    check(same_day(s.day, date(2026, 3, 18)), 'Left')
    key(&runner, core.KEY_UP)
    check(same_day(s.day, date(2026, 3, 11)), 'Up')
    // March 11 is a Wednesday.
    key(&runner, core.KEY_HOME)
    check(same_day(s.day, date(2026, 3, 8)), 'Home')
    key(&runner, core.KEY_END)
    check(same_day(s.day, date(2026, 3, 14)), 'End')
    key(&runner, core.KEY_PAGE_DOWN)
    check(same_day(s.day, date(2026, 4, 14)), 'PageDown')
    key(&runner, core.KEY_PAGE_UP)
    check(same_day(s.day, date(2026, 3, 14)), 'PageUp')
    s.day = date(2026, 3, 31)
    frame(&runner)
    key(&runner, core.KEY_RIGHT)
    frame(&runner)
    check(same_day(s.day, date(2026, 4, 1)) && heading_is(&runner, 'April 2026'), 'Right past the month turns it')
}

fn days_outside_the_limits_cannot_be_chosen() {
    var s = month_app_t{day: date(2026, 3, 9), min: date(2026, 3, 5), max: date(2026, 3, 20)}
    var runner = window(&s)
    check(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-04').disabled, 'before min disabled')
    check(!find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-05').disabled, 'min enabled')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-25')
    check(same_day(s.day, date(2026, 3, 9)) && s.changes == 0, 'a day after max is not chosen')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-19')
    key(&runner, core.KEY_DOWN)
    check(same_day(s.day, date(2026, 3, 20)), 'Down stops at max')
    key(&runner, core.KEY_PAGE_UP)
    check(same_day(s.day, date(2026, 3, 5)), 'PageUp stops at min')
}

fn disabled_dates_and_weekdays_are_passed_over() {
    var s = month_app_t{day: date(2026, 3, 9), closed: true}
    var runner = window(&s)
    // The 7th is a Saturday.
    check(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-07').disabled, 'Saturday disabled')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-07')
    check(s.changes == 0, 'a disabled day is not chosen')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-06')
    key(&runner, core.KEY_RIGHT)
    key(&runner, core.KEY_RIGHT)
    check(same_day(s.day, date(2026, 3, 11)), 'Right passes over the weekend and the holiday')
    key(&runner, core.KEY_LEFT)
    key(&runner, core.KEY_LEFT)
    check(same_day(s.day, date(2026, 3, 6)), 'Left passes over them back')
}

fn the_locale_names_the_months_and_starts_the_week() {
    var s = month_app_t{day: date(2026, 3, 9)}
    var runner = window(&s)
    runner.ui.set_locale(core.locale_zh_cn())
    frame(&runner)
    frame(&runner)
    check(heading_is(&runner, '2026年3月'), 'Chinese heading')
    // Chinese weeks start on Monday, so Sunday March 1 ends the first row.
    var d = days(&runner)
    check(d.len() == 42 && d[0] == '2026-02-23' && d[6] == '2026-03-01', 'weeks start on Monday')
    check(find(&runner, core.ACCESS_ROLE_BUTTON, '上个月').id != 0, 'previous month named in Chinese')
}

// ---------------------------------------------------------------------------
// Ui::date_picker
// ---------------------------------------------------------------------------

pub type picker_app_t = struct {
    core.date_t day
    int changes
}

fn picker_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<picker_app_t>
    ui.button('Other').show()
    if ui.date_picker(&s.day).changed() { s.changes += 1 }
}

fn picker_window(ptr<picker_app_t> s, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, picker_ui as core.app_runner_ui_fn_t)
    return harness(app, w, h)
}

fn the_picker_shows_the_date_and_closes_on_a_choice() {
    var s = picker_app_t{}
    var runner = picker_window(&s, 400.0, 300.0)
    var node = combo(&runner)
    check(!node.has_value && node.has_placeholder && node.placeholder == 'Pick a date', 'placeholder without a date')
    s.day = date(2026, 3, 9)
    frame(&runner)
    node = combo(&runner)
    check(node.has_value && node.value == '2026-03-09', 'the button shows the date')
    check(days(&runner).len() == 0, 'closed at first')
    open_picker(&runner)
    node = combo(&runner)
    check(node.has_expanded && node.expanded, 'open is expanded')
    check(days(&runner).len() == 42, 'the calendar opens')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-17')
    frame(&runner)
    check(same_day(s.day, date(2026, 3, 17)) && s.changes == 1, 'a click chooses the day')
    check(days(&runner).len() == 0, 'closes after a pick')
    node = combo(&runner)
    check(node.has_value && node.value == '2026-03-17', 'the button shows the new date')
}

fn the_picker_works_from_the_keyboard() {
    // Tall enough for the calendar to open below the button.
    var s = picker_app_t{day: date(2026, 3, 9)}
    var runner = picker_window(&s, 400.0, 600.0)
    open_picker(&runner)
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-10')
    frame(&runner)
    key(&runner, core.KEY_ENTER)
    frame(&runner)
    check(days(&runner).len() == 42 && same_day(s.day, date(2026, 3, 10)), 'Enter on the button opens it again')
    key(&runner, core.KEY_DOWN)
    key(&runner, core.KEY_RIGHT)
    check(same_day(s.day, date(2026, 3, 18)), 'arrows move the day')
    check(days(&runner).len() == 42, 'arrow keys do not close it')
    key(&runner, core.KEY_ENTER)
    frame(&runner)
    check(days(&runner).len() == 0 && same_day(s.day, date(2026, 3, 18)), 'Enter keeps the day and closes')
    key(&runner, core.KEY_ENTER)
    frame(&runner)
    key(&runner, core.KEY_ESCAPE)
    frame(&runner)
    check(days(&runner).len() == 0, 'Escape closes')
    open_picker(&runner)
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Other')
    frame(&runner)
    check(days(&runner).len() == 0 && same_day(s.day, date(2026, 3, 18)), 'a press outside closes it')
}

// ---------------------------------------------------------------------------
// Ui::calendar_range and Ui::date_range_picker
// ---------------------------------------------------------------------------

pub type span_app_t = struct {
    core.calendar_span_t value
    bool picker
    bool limited
    int changes
}

fn span_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<span_app_t>
    var changed = false
    if s.picker {
        changed = ui.date_range_picker(&s.value).changed()
    } else if s.limited {
        var limits = range(5, 20)
        ui.calendar_range(&s.value).min(limits.first).max(limits.last).show()
    } else {
        changed = ui.calendar_range(&s.value).changed()
    }
    if changed { s.changes += 1 }
}

fn span_window(ptr<span_app_t> s, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, span_ui as core.app_runner_ui_fn_t)
    return harness(app, w, h)
}

fn two_clicks_choose_a_range_in_either_order() {
    var s = span_app_t{value: range(9, 11)}
    var runner = span_window(&s, 400.0, 300.0)
    check(chosen_are(&runner, 9, 11), 'the range is shown')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-20')
    frame(&runner)
    check(same_span(s.value, range(9, 11)) && s.changes == 0, 'the value waits for the second day')
    check(chosen_are(&runner, 20, 20), 'the range begun replaces the one shown')
    // The earlier day second: the ends are put in order.
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-17')
    frame(&runner)
    check(same_span(s.value, range(17, 20)) && s.changes == 1, 'the ends are put in order')
    check(chosen_are(&runner, 17, 20), 'the new range is shown')
    // The same day twice is that day alone.
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-05')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-05')
    frame(&runner)
    check(same_span(s.value, range(5, 5)) && s.changes == 2, 'the same day twice')
}

fn a_range_begun_follows_the_pointer_and_escape_gives_it_up() {
    var s = span_app_t{value: range(2, 2)}
    var runner = span_window(&s, 400.0, 300.0)
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-10')
    var at = center_of(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-13'))
    move_to(&runner, at[0], at[1])
    frame(&runner)
    check(chosen_are(&runner, 10, 13), 'the range follows the pointer')
    check(same_span(s.value, range(2, 2)), 'the value is as it was')
    key(&runner, core.KEY_ESCAPE)
    frame(&runner)
    check(chosen_are(&runner, 2, 2), 'the value is shown again')
    check(same_span(s.value, range(2, 2)) && s.changes == 0, 'Escape gives the range up')
}

fn a_range_is_chosen_from_the_keyboard() {
    var s = span_app_t{value: range(9, 11)}
    var runner = span_window(&s, 400.0, 300.0)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    // From the last day of the range.
    key(&runner, core.KEY_RIGHT)
    key(&runner, core.KEY_SPACE)
    check(same_span(s.value, range(9, 11)), 'one end waits')
    key(&runner, core.KEY_DOWN)
    frame(&runner)
    check(chosen(&runner).len() == 8, 'the range reaches to the keyboard day')
    key(&runner, core.KEY_ENTER)
    frame(&runner)
    check(same_span(s.value, range(12, 19)) && s.changes == 1, 'Enter completes the range')
}

fn a_range_stays_inside_the_limits() {
    var s = span_app_t{value: range(10, 10), limited: true}
    var runner = span_window(&s, 400.0, 300.0)
    check(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-04').disabled, 'before min disabled')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-04')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-06')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-25')
    check(same_span(s.value, range(10, 10)), 'a day outside the limits is not an end')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-20')
    check(same_span(s.value, range(6, 20)), 'the range inside the limits')
}

fn the_range_picker_closes_when_both_ends_are_chosen() {
    var s = span_app_t{picker: true}
    var runner = span_window(&s, 400.0, 600.0)
    var node = combo(&runner)
    check(!node.has_value && node.has_placeholder && node.placeholder == 'Pick a date range', 'range placeholder')
    s.value = range(9, 11)
    frame(&runner)
    open_picker(&runner)
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-17')
    frame(&runner)
    check(days(&runner).len() == 42, 'one end does not close it')
    // Closed halfway, the value is as it was, and the next opening starts again.
    key(&runner, core.KEY_ESCAPE)
    frame(&runner)
    check(days(&runner).len() == 0, 'Escape closes it')
    check(same_span(s.value, range(9, 11)) && s.changes == 0, 'closed halfway leaves the value')
    open_picker(&runner)
    check(chosen_are(&runner, 9, 11), 'the next opening starts again')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-17')
    click(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-19')
    frame(&runner)
    check(days(&runner).len() == 0, 'closes once both ends are chosen')
    check(same_span(s.value, range(17, 19)) && s.changes == 1, 'the range is chosen')
    node = combo(&runner)
    check(node.has_value && node.value == '2026-03-17 – 2026-03-19', 'the button shows the range')
}

fn dragging_from_one_day_to_another_chooses_the_range() {
    var s = span_app_t{value: range(2, 2)}
    var runner = span_window(&s, 400.0, 300.0)
    var a = center_of(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-10'))
    var b = center_of(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-12'))
    var c = center_of(find(&runner, core.ACCESS_ROLE_BUTTON, '2026-03-13'))
    press_at(&runner, a[0], a[1])
    move_to(&runner, b[0], b[1])
    check(chosen_are(&runner, 10, 12), 'the range follows the drag')
    // Off the days, the range stays where it reached.
    move_to(&runner, 1.0, 1.0)
    check(chosen_are(&runner, 10, 12), 'off the days the range stays')
    move_to(&runner, c[0], c[1])
    release_at(&runner, c[0], c[1])
    frame(&runner)
    check(same_span(s.value, range(10, 13)) && s.changes == 1, 'release completes the range')
}

fn main() {
    the_heading_follows_the_pattern()
    limits_clamp_to_the_nearest_allowed_day()
    days_round_trip_across_centuries_and_leap_years()
    arithmetic_stops_at_the_supported_years()
    utc_dates_follow_the_epoch()
    it_shows_six_weeks_around_the_selected_month()
    days_outside_the_supported_years_leave_blank_cells()
    clicking_a_day_selects_it_and_the_arrows_turn_the_month()
    the_keyboard_moves_by_days_weeks_and_months()
    days_outside_the_limits_cannot_be_chosen()
    disabled_dates_and_weekdays_are_passed_over()
    the_locale_names_the_months_and_starts_the_week()
    the_picker_shows_the_date_and_closes_on_a_choice()
    the_picker_works_from_the_keyboard()
    two_clicks_choose_a_range_in_either_order()
    a_range_begun_follows_the_pointer_and_escape_gives_it_up()
    a_range_is_chosen_from_the_keyboard()
    a_range_stays_inside_the_limits()
    the_range_picker_closes_when_both_ends_are_chosen()
    dragging_from_one_day_to_another_chooses_the_range()
    println(g_pass, 'passed,', g_fail, 'failed')
}
