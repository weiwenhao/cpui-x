import allocator as ac
import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn main() {
    check(core.ui_slider_height(4.0) == 16.0 && core.ui_slider_height(30.0) == 30.0 && core.ui_slider_height(0.0 / 0.0) == 16.0, 'slider height clamp finite')
    check(core.ui_slider_position_at(8.0, r.rect_new(0.0, 0.0, 100.0, 20.0)) == 0.0, 'slider position at thumb start')
    check(near(core.ui_slider_position_at(50.0, r.rect_new(0.0, 0.0, 100.0, 20.0)), 0.5), 'slider position mid')
    check(near(core.ui_slider_thumb_x(0.5, 100.0), 50.0), 'slider thumb_x midpoint')
    check(core.ui_slider_fraction_of(5.0, 0.0, 10.0) == 0.5 && core.ui_slider_fraction_of(20.0, 0.0, 10.0) == 1.0 && core.ui_slider_fraction_of(0.0, 0.0, 0.0) == 0.0, 'slider fraction clamp/range')
    check(core.ui_time_digit_of(53) == 5 && core.ui_time_digit_of(0xff15) == 5 && core.ui_time_digit_of(65) == -1, 'time digit ASCII/fullwidth')
    check(core.ui_drag_is_outside(false, 0.0, 0.0, 10.0, 10.0) && core.ui_drag_is_outside(true, 11.0, 5.0, 10.0, 10.0) && !core.ui_drag_is_outside(true, 5.0, 5.0, 10.0, 10.0), 'drag outside pointer bounds')
    // avatar.rs initials: tests/ui_avatar_test.x; pagination.rs page_items: tests/ui_pagination_test.x.
    var wd = vec<int>.alloc(&ac.heap, 0, 0)
    wd.push(0); wd.push(6); wd.push(9); wd.push(-1)
    check(core.ui_calendar_weekday_mask(wd) == 65, 'calendar mask bits for valid weekdays')
    wd.deinit()
    // table.rs select_range: tests/ui_table_test.x.
    check(core.ui_time_afternoon_of(97, 'AM', 'PM') == 0 && core.ui_time_afternoon_of(112, 'AM', 'PM') == 1 && core.ui_time_afternoon_of(120, 'AM', 'PM') == -1, 'time afternoon_of AM/PM case insensitive')
    println('core_ui_helpers tests:', g_pass, 'passed,', g_fail, 'failed')
}
