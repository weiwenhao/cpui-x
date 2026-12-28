import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type timing_focus_state_t = struct {
    int ui_calls
    u64 id0
    u64 id1
    u64 id2
}

fn timing_focus_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<timing_focus_state_t>
    (*s).ui_calls += 1
    var r0 = (*ui).button_place((*ui).button('One').w(core.sizing_fixed(80.0 as f32)))
    (*s).id0 = r0.id
    var r1 = (*ui).button_place((*ui).button('Two').w(core.sizing_fixed(80.0 as f32)))
    (*s).id1 = r1.id
    var r2 = (*ui).button_place((*ui).button('Three').w(core.sizing_fixed(80.0 as f32)))
    (*s).id2 = r2.id
}

pub type timing_wake_state_t = struct {
    int ui_calls
    bool scheduled
    u64 panel_id
}

fn timing_wake_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<timing_wake_state_t>
    (*s).ui_calls += 1
    var panel = core.ui_core_row().w(core.sizing_fixed(80.0 as f32)).h(core.sizing_fixed(30.0 as f32)).bg(r.color_hex(0x2563eb)).respond()
    (*s).panel_id = (*ui).container_begin(panel)
    (*ui).container_end()
    if !(*s).scheduled {
        (*s).scheduled = true
        core.app_runner_requests_wake_at(requests, 2.0)
    }
}

pub type timing_scroll_state_t = struct {
    int ui_calls
    u64 scroll_id
}

fn timing_scroll_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<timing_scroll_state_t>
    (*s).ui_calls += 1
    var c = (*ui).scroll().w(core.sizing_fixed(160.0 as f32)).h(core.sizing_fixed(80.0 as f32))
    var sid = (*ui).container_begin(c)
    (*s).scroll_id = sid
    var i = 0
    for i < 5 {
        var item = core.ui_core_column().w_fill().h_px(40.0 as f32).bg(r.color_hex(0x00c000))
        (*ui).container_begin(item)
        (*ui).container_end()
        i += 1
    }
    (*ui).container_end()
}

fn test_key_repeat_and_tab() {
    var s = timing_focus_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, timing_focus_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 240.0 as f32, 140.0 as f32)
    runner.start()
    runner.set_key_repeat(0.2 as f64, 0.1 as f64)
    runner.run_frame(0.0)
    check(s.id0 != 0 && s.id1 != 0 && s.id2 != 0 && s.id0 != s.id1 && s.id1 != s.id2, 'three buttons declared')
    runner.push_key_down(core.KEY_TAB)
    runner.run_frame(0.05)
    check(runner.ui.ctx.focus.focus == s.id0, 'first Tab focuses button 1')
    runner.run_frame(0.10)
    check(runner.ui.ctx.focus.focus == s.id0, 'held Tab does not repeat before delay')
    runner.run_frame(0.24)
    check(runner.ui.ctx.focus.focus == s.id0, 'held Tab still waiting before repeat time')
    runner.run_frame(0.25)
    check(runner.ui.ctx.focus.focus == s.id1, 'held Tab repeats at delay and advances focus')
    runner.run_frame(0.35)
    check(runner.ui.ctx.focus.focus == s.id2, 'held Tab repeats after interval')
    runner.run_frame(0.45)
    check(runner.ui.ctx.focus.focus == s.id0, 'repeated Tab wraps around focus order')
    runner.push_key_up(core.KEY_TAB)
    runner.run_frame(0.55)
    check(runner.ui.ctx.focus.focus == s.id0, 'key up stops repeated Tab')

    runner.push_modifiers(true, false)
    runner.push_key_down(core.KEY_TAB)
    runner.run_frame(0.60)
    check(runner.ui.ctx.focus.focus == s.id2, 'Shift+Tab moves backwards with wrap')
    runner.push_key_up(core.KEY_TAB)
    runner.push_modifiers(false, false)
    runner.run_frame(0.65)
    check(runner.ui.ctx.focus.focus == s.id2, 'released Shift+Tab leaves focus on wrapped button')
}

fn test_timer_wake_native() {
    var s = timing_wake_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, timing_wake_ui as core.app_runner_ui_fn_t)
    var nat = core.app_runner_native_new(app, 120.0 as f32, 80.0 as f32, false)
    nat.runner.start()
    var frames = nat.run_until_idle(0.0, 0.1 as f64, 10)
    check(frames == 3, 'wake loop runs redraw frame then idles')
    check(s.ui_calls >= 3, 'wake frame rebuilt Ui')
    check(nat.scheduled_redraws == 1, 'scheduled wake emits one redraw')
    check(nat.runner.ui.ctx.last_time == 2.1, 'simulated clock jumps to wake time')
    check(!nat.has_scheduled_wake, 'fired wake is cleared')
    nat.schedule_wake(5.0)
    nat.schedule_wake(4.0)
    check(nat.has_scheduled_wake && nat.scheduled_wake_at == 4.0, 'earliest host wake wins')
    var early = nat.service_timer(3.9)
    check(!early && nat.scheduled_redraws == 1, 'timer not due yet')
    var due = nat.service_timer(4.0)
    check(due && nat.scheduled_redraws == 2 && !nat.has_scheduled_wake, 'due host timer emits redraw')
    nat.cancel_wake()
    check(!nat.has_scheduled_wake, 'cancel_wake clears schedule')
    nat.close_native_window()
}

fn test_scroll_keys() {
    var s = timing_scroll_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, timing_scroll_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 200.0 as f32, 120.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    var rect = runner.ui.rect_of(s.scroll_id)
    var x = rect[1].x + 10.0
    var y = rect[1].y + 10.0
    runner.push_pointer_move(x, y)
    runner.run_frame(0.02)
    check(runner.ui.ctx.has_hot_scroll_y && runner.ui.ctx.hot_scroll_y == s.scroll_id, 'pointer hovers scroll area')
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'scroll starts at top')
    runner.push_key_down(core.KEY_PAGE_DOWN)
    runner.run_frame(0.04)
    runner.push_key_up(core.KEY_PAGE_DOWN)
    runner.run_frame(0.05)
    // As in Rust, a scroll area takes no keys: they are left to the widgets in it.
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'PageDown leaves the area where it is')
    runner.push_key_down(core.KEY_END)
    runner.run_frame(0.06)
    runner.push_key_up(core.KEY_END)
    runner.run_frame(0.07)
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'End leaves the area where it is')
    runner.push_key_down(core.KEY_HOME)
    runner.run_frame(0.08)
    runner.push_key_up(core.KEY_HOME)
    runner.run_frame(0.09)
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'Home leaves the area where it is')
    runner.push_key_down(core.KEY_DOWN)
    runner.run_frame(0.10)
    runner.push_key_up(core.KEY_DOWN)
    runner.run_frame(0.11)
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'Down leaves the area where it is')
}

fn test_modal_focus_order() {
    var c = core.context_core_new()
    c.begin_pass()
    c.begin_build()
    var rect = r.rect_new(0.0 as f32, 0.0 as f32, 10.0 as f32, 10.0 as f32)
    c.set_layer(0 as u32, 0 as u32)
    c.set_layer(1 as u32, 0 as u32)
    c.set_layer(2 as u32, 2 as u32)
    c.set_layer(3 as u32, 2 as u32)
    c.set_opacity(0 as u32, 1.0 as f32)
    c.set_opacity(1 as u32, 1.0 as f32)
    c.set_opacity(2 as u32, 1.0 as f32)
    c.set_opacity(3 as u32, 1.0 as f32)
    [u64; 4] ids = [10 as u64, 20 as u64, 30 as u64, 40 as u64]
    [u32; 4] nodes = [0 as u32, 1 as u32, 2 as u32, 3 as u32]
    var i = 0
    for i < 4 {
        c.set_widget_rect(ids[i], rect, rect)
        c.add_focusable(ids[i], nodes[i], true)
        i += 1
    }
    c.set_modal(2 as u32)
    c.request_focus(30 as u64, true)
    c.contain_modal_focus()
    var f1 = c.move_focus(false)
    check(f1[0] && f1[1] == 40 as u64 && c.focus.focus == 40 as u64, 'Tab stays inside modal layer')
    var f2 = c.move_focus(false)
    check(f2[0] && f2[1] == 30 as u64, 'Tab wraps within modal focusables')
    var f3 = c.move_focus(true)
    check(f3[0] && f3[1] == 40 as u64, 'Shift+Tab reverses modal focus order')
    var f4 = c.move_focus(true)
    check(f4[0] && f4[1] == 30 as u64, 'Shift+Tab wraps backwards inside modal')
    c.request_focus(10 as u64, true)
    c.contain_modal_focus()
    check(!c.focus.focus_set, 'modal containment drops focus below floor')
}

fn main() {
    test_key_repeat_and_tab()
    test_timer_wake_native()
    test_scroll_keys()
    test_modal_focus_order()
    println('timing_focus tests:', g_pass, 'passed,', g_fail, 'failed')
}
