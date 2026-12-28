// Port of cpui's time input tests: tests/integration/calendar.rs's time inputs, and Entry's
// editing (time_input.rs).
import allocator as ac
import cpui.src.core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn time(int h, int m):core.time_t { return core.time_new(h, m) }

// ---------------------------------------------------------------------------
// The harness, as in widgets/calendar_test.x
// ---------------------------------------------------------------------------

f64 g_now = 1.0

fn frame(ptr<core.app_runner_t> runner) {
    runner.run_frame(g_now)
}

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

fn count_role(ptr<core.app_runner_t> runner, int role):int {
    var tree = runner.ui.accessibility()
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn click(ptr<core.app_runner_t> runner, int role, string label) {
    var n = find(runner, role, label)
    check(n.id != 0, 'clicked widget exists')
    var x = n.bounds.x + n.bounds.w / 2.0
    var y = n.bounds.y + n.bounds.h / 2.0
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
}

// Harness::type_text, a character at a time.
fn typed(ptr<core.app_runner_t> runner, string text) {
    var i = 0
    for i < text.len() {
        var n = 1
        var b = text[i] as int
        if b >= 0xf0 {
            n = 4
        } else if b >= 0xe0 {
            n = 3
        } else if b >= 0xc0 {
            n = 2
        }
        var one = string.alloc(&ac.heap, ((text.ref() as int) + i) as anyptr, n)
        runner.push_text_input(one)
        frame(runner)
        i += n
    }
}

// ---------------------------------------------------------------------------
// Entry (time_input.rs)
// ---------------------------------------------------------------------------

fn entry_edits_its_segments() {
    var te = core.ui_time_entry_of(time(13, 5))
    check(te.has_hour && te.hour == 13 && te.has_minute && te.minute == 5 && te.afternoon, 'entry from a time')
    check(te.time().same(time(13, 5)), 'entry time')
    te.set_hour(7)
    check(te.hour == 7 && !te.afternoon, 'set_hour keeps afternoon true to it')
    te.set_afternoon(true)
    check(te.hour == 19 && te.afternoon, 'set_afternoon moves the hour')
    te.set_afternoon(false)
    check(te.hour == 7 && !te.afternoon, 'set_afternoon moves it back')
    var t24 = core.ui_time_entry_of(time(23, 0))
    t24.step(core.UI_TIME_SEGMENT_HOUR, true, 1, false)
    check(t24.hour == 0 && !t24.afternoon, '24-hour clock steps round')
    t24.step(core.UI_TIME_SEGMENT_HOUR, false, 1, false)
    check(t24.hour == 23, '24-hour clock steps back round')
    var t12 = core.ui_time_entry_of(time(11, 0))
    t12.step(core.UI_TIME_SEGMENT_HOUR, true, 1, true)
    check(t12.hour == 0 && !t12.afternoon, '12-hour clock goes round within the morning')
    var empty = core.ui_time_entry_of(core.time_t{})
    empty.step(core.UI_TIME_SEGMENT_HOUR, true, 1, true)
    check(empty.hour == 1, 'up from empty on the 12-hour clock is 1')
    var m15 = core.ui_time_entry_of(time(0, 0))
    m15.step(core.UI_TIME_SEGMENT_MINUTE, false, 15, false)
    check(m15.minute == 45, 'down from 0 is the last step')
    m15.step(core.UI_TIME_SEGMENT_MINUTE, true, 15, false)
    check(m15.minute == 0, 'up from the last step is 0')
    var m16 = core.ui_time_entry_of(time(0, 16))
    m16.step(core.UI_TIME_SEGMENT_MINUTE, false, 15, false)
    check(m16.minute == 15, 'down goes to a step')
    var period = core.ui_time_entry_of(core.time_t{})
    period.step(core.UI_TIME_SEGMENT_PERIOD, true, 1, true)
    check(period.afternoon && !period.has_hour, 'the period turns without an hour')
    var d = core.ui_time_entry_of(core.time_t{})
    check(!d.digit(core.UI_TIME_SEGMENT_HOUR, 2, false) && d.has_first && d.hour == 2, 'a digit a second may follow')
    check(d.digit(core.UI_TIME_SEGMENT_HOUR, 3, false) && d.hour == 23 && !d.has_first, 'the second completes it')
    var d2 = core.ui_time_entry_of(core.time_t{})
    d2.digit(core.UI_TIME_SEGMENT_HOUR, 2, false)
    check(d2.digit(core.UI_TIME_SEGMENT_HOUR, 9, false) && d2.hour == 9, '29 is not an hour: 9 is')
    var d3 = core.ui_time_entry_of(core.time_t{})
    check(d3.digit(core.UI_TIME_SEGMENT_MINUTE, 6, false) && d3.minute == 6, 'no minute follows 6')
    var d4 = core.ui_time_entry_of(core.time_t{})
    check(!d4.digit(core.UI_TIME_SEGMENT_HOUR, 0, true) && !d4.has_hour, 'hour 0 on the 12-hour clock only leads')
    check(d4.digit(core.UI_TIME_SEGMENT_HOUR, 9, true) && d4.hour == 9, '09')
}

// ---------------------------------------------------------------------------
// Ui::time_input (tests/integration/calendar.rs)
// ---------------------------------------------------------------------------

// A time between 9 and 18, in a field.
pub type opening_t = struct {
    core.time_t time
    int lost
}

ptr<opening_t> g_opening = null

fn opening_field(ptr<core.ui_core_t> ui) {
    var s = g_opening
    var response = ui.time_input(&s.time).step(15).min(time(9, 0)).max(time(18, 0)).response()
    if response.lost_focus { s.lost += 1 }
}

fn opening_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    g_opening = state as ptr<opening_t>
    ui.field('开门').children(opening_field)
}

fn opening(ptr<opening_t> s):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, opening_ui as core.app_runner_ui_fn_t)
    return harness(app, 400.0, 300.0)
}

fn a_time_is_typed_or_stepped_in_its_segments() {
    var s = opening_t{}
    var runner = opening(&s)
    runner.ui.set_locale(core.locale_zh_cn())
    frame(&runner)
    // The field's label names the whole, and each segment has its own name.
    check(find(&runner, core.ACCESS_ROLE_GROUP, '开门').id != 0, 'the field names the whole')
    key(&runner, core.KEY_TAB)
    // A digit that no other can follow moves on; an input method's full width counts too.
    typed(&runner, '９')
    check(!s.time.valid, 'the minute is still to come')
    typed(&runner, '30')
    check(s.time.same(time(9, 30)), '9:30')
    key(&runner, core.KEY_UP)
    check(s.time.same(time(9, 45)), 'Up steps by 15')
    key(&runner, core.KEY_LEFT)
    typed(&runner, '20')
    check(s.time.same(time(18, 0)), 'kept within the limits')
    check(s.lost == 0, 'moving between segments stays in the field')
    key(&runner, core.KEY_BACKSPACE)
    check(!s.time.valid, 'Backspace empties the hour')
    // Without the keyboard, the buttons step the segment last focused, the minute here.
    click(&runner, core.ACCESS_ROLE_BUTTON, core.locale_zh_cn().decrease)
    frame(&runner)
    check(s.time.same(time(18, 0)), '45, kept within')
}

fn twelve_hour(core.locale_t locale, string keys) {
    var s = opening_t{}
    var runner = opening(&s)
    runner.ui.set_locale(locale)
    frame(&runner)
    key(&runner, core.KEY_TAB)
    var i = 0
    var n = 0
    for i < keys.len() {
        var b = keys[i] as int
        var w = 1
        if b >= 0xe0 { w = 3 } else if b >= 0xc0 { w = 2 }
        typed(&runner, string.alloc(&ac.heap, ((keys.ref() as int) + i) as anyptr, w))
        if n == 0 && locale.day_period_first { key(&runner, core.KEY_RIGHT) }
        i += w
        n += 1
    }
    // 21:30, kept to the latest.
    check(s.time.same(time(18, 0)), keys)
    var period = find(&runner, core.ACCESS_ROLE_SPIN_BUTTON, locale.day_period)
    check(period.has_value && period.value == locale.pm, 'the period reads pm')
    // Assistive technology sets the hour as the segment reads: of the afternoon here.
    var hour = find(&runner, core.ACCESS_ROLE_SPIN_BUTTON, locale.hour)
    check(runner.ui.ctx.accessibility_action(hour.id, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_TEXT, '3', 0.0), 'set value accepted')
    frame(&runner)
    frame(&runner)
    check(s.time.same(time(15, 30)), 'the hour set by assistive technology')
}

fn a_locale_that_counts_to_12_adds_the_morning_or_afternoon() {
    // Written after the time in English, and before it in Traditional Chinese.
    twelve_hour(core.locale_en(), '930p')
    twelve_hour(core.locale_zh_tw(), '下930')
}

pub type compact_t = struct {
    core.time_t time
}

fn compact_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<compact_t>
    ui.time_input(&s.time).step(15).no_steppers().show()
}

fn a_time_input_without_steppers_keeps_typing_and_arrow_stepping() {
    var s = compact_t{}
    var app = core.app_runner_app_new(&s as anyptr, compact_ui as core.app_runner_ui_fn_t)
    var runner = harness(app, 400.0, 300.0)
    runner.ui.set_locale(core.locale_zh_cn())
    frame(&runner)
    check(count_role(&runner, core.ACCESS_ROLE_BUTTON) == 0, 'no buttons')
    key(&runner, core.KEY_TAB)
    typed(&runner, '0930')
    check(s.time.same(time(9, 30)), '0930 types 9:30')
    key(&runner, core.KEY_UP)
    check(s.time.same(time(9, 45)), 'Up still steps')
}

fn main() {
    entry_edits_its_segments()
    a_time_is_typed_or_stepped_in_its_segments()
    a_locale_that_counts_to_12_adds_the_morning_or_afternoon()
    a_time_input_without_steppers_keeps_typing_and_arrow_stepping()
    println(g_pass, 'passed,', g_fail, 'failed')
}
