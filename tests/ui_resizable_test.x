import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of crates/cpui/tests/integration/resizable.rs (split panes).

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    runner.run_frame(0.0)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.run_frame(0.0)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    runner.run_frame(0.0)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    runner.run_frame(0.0)
    runner.push_key_up(k)
}

type page_t = struct {
    f32 size
    bool vertical
    int second
    bool sized_second
    u64 left
    u64 right
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    var panes = ui.resizable(&s.size).min(100.0).max(400.0)
    if s.vertical { panes = panes.vertical() }
    if s.sized_second { panes = panes.size_second().min_rest(250.0) }
    var rest = panes.first(fn(ptr<core.ui_core_t> ui) {
        s.left = ui.button_place(ui.button('左')).id
    })
    rest.second(fn(ptr<core.ui_core_t> ui) {
        s.right = ui.button_place(ui.button('右')).id
        s.second += 1
    })
}

fn handle_id():u64 {
    return core.ui_core_with_str(core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32), 'handle')
}

fn rect(ptr<core.app_runner_t> runner, u64 id):render.rect_t {
    return runner.ui.ctx.full_rect_of(id)[1]
}

fn access_of(ptr<core.app_runner_t> runner, u64 id):core.access_t {
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        if runner.ui.ctx.access[i].id == id { return runner.ui.ctx.access[i] }
        i -= 1
    }
    return core.access_t{}
}

fn page(ptr<page_t> s, bool vertical, f32 w, f32 h):core.app_runner_t {
    s.vertical = vertical
    var app = core.app_runner_app_new(s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    runner.run_frame(0.0)
    runner.run_frame(0.0)
    return runner
}

// Drags the divider to `x`.
fn drag(ptr<core.app_runner_t> runner, f32 x) {
    var bar = rect(runner, handle_id())
    var cy = bar.y + bar.h / 2.0
    press_at(runner, bar.x + bar.w / 2.0, cy)
    move_to(runner, x, cy)
    release_at(runner, x, cy)
    runner.run_frame(0.0)
}

fn test_panes_sit_on_either_side_of_the_divider() {
    var s = page_t{size: 200.0}
    var runner = page(&s, false, 600.0, 400.0)
    check(rect(&runner, s.left).x == 0.0 && rect(&runner, handle_id()).x == 200.0 && rect(&runner, s.right).x == 205.0, 'panes on either side of the divider')
    check(s.second > 0, 'the second pane is declared')
    check(rect(&runner, handle_id()).bottom() == 400.0, 'the handle is as tall as the panes')
    var a = access_of(&runner, handle_id())
    check(a.role == core.ACCESS_ROLE_SPLITTER && a.has_numeric && a.numeric_value == 200.0 && a.numeric_min == 100.0 && a.numeric_max == 400.0, 'the splitter tells its value and range')
    check(a.has_numeric_step && a.numeric_step == 16.0, 'the splitter tells its step')

    var v = page_t{size: 200.0}
    var vr = page(&v, true, 600.0, 400.0)
    check(rect(&vr, v.left).y == 0.0 && rect(&vr, handle_id()).y == 200.0 && rect(&vr, v.right).y == 205.0, 'stacked panes')
}

fn test_dragging_the_divider_resizes_within_the_limits() {
    var s = page_t{size: 200.0}
    var runner = page(&s, false, 600.0, 400.0)
    drag(&runner, 302.5)
    check(s.size == 300.0, 'the handle center follows the pointer')
    check(rect(&runner, s.right).x == 305.0, 'the second pane follows')
    move_to(&runner, 150.0, 50.0)
    check(s.size == 300.0, 'a move after the release changes nothing')
}

fn test_the_limits_hold_and_leave_room_for_the_second_pane() {
    var s = page_t{size: 200.0}
    var runner = page(&s, false, 600.0, 400.0)
    drag(&runner, 10.0)
    check(s.size == 100.0, 'not below the minimum')
    drag(&runner, 590.0)
    check(s.size == 400.0, 'not above the maximum')
    // The second pane keeps its minimum in a 300 wide window; the caller's value is unchanged.
    var n = page_t{size: 400.0}
    var nr = page(&n, false, 300.0, 200.0)
    check(rect(&nr, handle_id()).x == 195.0, 'the second pane keeps its minimum')
    check(n.size == 400.0, 'the caller value is unchanged')
}

fn test_the_keyboard_moves_a_focused_divider() {
    var s = page_t{size: 200.0}
    var runner = page(&s, false, 600.0, 400.0)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_RIGHT)
    check(s.size == 216.0, 'Right moves the divider')
    key(&runner, core.KEY_LEFT)
    key(&runner, core.KEY_LEFT)
    check(s.size == 184.0, 'Left moves it back')
    key(&runner, core.KEY_HOME)
    check(s.size == 100.0, 'Home goes to the minimum')
    key(&runner, core.KEY_END)
    check(s.size == 400.0, 'End goes to the maximum')
}

fn test_the_second_pane_can_be_the_sized_one() {
    var s = page_t{size: 200.0}
    var runner = page(&s, false, 600.0, 400.0)
    s.sized_second = true
    runner.run_frame(0.0)
    runner.run_frame(0.0)
    check(rect(&runner, s.right).x == 400.0, '200 for the second pane of 600')
    drag(&runner, 347.5)
    check(s.size == 250.0 && rect(&runner, s.right).x == 350.0, 'dragging sizes the second pane')
    // The press focused the divider.
    key(&runner, core.KEY_LEFT)
    check(s.size == 266.0, 'the divider moves the way of the arrow')
    drag(&runner, 10.0)
    check(s.size == 345.0, 'the first pane keeps its own minimum')
}

type half_t = struct {
    f32 size
    u64 outside
}

fn half_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<half_t>
    ui.container_begin(ui.column().w_px(300.0).h_px(100.0))
    var rest = ui.resizable(&s.size).first(fn(ptr<core.ui_core_t> ui) {
        ui.button_place(ui.button('内'))
    })
    // Rust's Drop of ResizableSecond.
    rest.close()
    ui.container_end()
    s.outside = ui.button_place(ui.button('外')).id
}

// Later widgets do not fall into the split.
fn test_a_split_without_a_second_pane_still_closes() {
    var s = half_t{size: 120.0}
    var app = core.app_runner_app_new(&s as anyptr, half_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0, 300.0)
    runner.start()
    runner.run_frame(0.0)
    runner.run_frame(0.0)
    var r = rect(&runner, s.outside)
    check(r.x == 0.0 && r.y == 100.0, 'later widgets do not fall into the split')
}

fn main() {
    test_panes_sit_on_either_side_of_the_divider()
    test_dragging_the_divider_resizes_within_the_limits()
    test_the_limits_hold_and_leave_room_for_the_second_pane()
    test_the_keyboard_moves_a_focused_divider()
    test_the_second_pane_can_be_the_sized_one()
    test_a_split_without_a_second_pane_still_closes()
    println('ui_resizable tests:', g_pass, 'passed,', g_fail, 'failed')
}
