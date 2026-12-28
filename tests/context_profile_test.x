import cpui.core as core
import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type profile_state_t = struct {
    int ui_calls
    u64 id0
    u64 id1
}

fn profile_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<profile_state_t>
    (*s).ui_calls += 1
    var r0 = (*ui).button_place((*ui).button('One').w(core.sizing_fixed(80.0 as f32)))
    (*s).id0 = r0.id
    var r1 = (*ui).button_place((*ui).button('Two').w(core.sizing_fixed(80.0 as f32)))
    (*s).id1 = r1.id
}

fn main() {
    var s = profile_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, profile_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 200.0 as f32, 120.0 as f32)
    runner.start()
    runner.profile_reset()
    runner.profile_enable()
    runner.set_key_repeat(0.1 as f64, 0.05 as f64)
    var area = r.rect_new(0.0 as f32, 0.0 as f32, 160.0 as f32, 80.0 as f32)
    runner.add_scroll_area(77 as u64, area, 40.0 as f32, 200.0 as f32, false)

    var expected_events = 0
    runner.run_frame(0.0)
    var hit_cap0 = runner.ui.ctx.hits.cap()
    var focus_cap0 = runner.ui.ctx.focus.focusables.cap()
    runner.push_pointer_move(10.0 as f32, 10.0 as f32)
    expected_events += 1
    runner.run_frame(0.02)
    runner.push_scroll(20.0 as f32, 0.0 as f32, false)
    expected_events += 1
    runner.run_frame(0.04)
    runner.push_key_down(core.KEY_TAB)
    expected_events += 1
    runner.run_frame(0.10)
    runner.run_frame(0.20)
    runner.run_frame(0.30)
    runner.push_key_up(core.KEY_TAB)
    expected_events += 1
    runner.run_frame(0.40)
    runner.run_frame(0.50)
    runner.run_frame(0.60)
    var p = runner.profile_snapshot()
    check(p.frames == 9 && runner.prof_frames == 9, 'profile counts real frames')
    check(p.passes >= p.frames && p.passes <= p.frames * core.CONTEXT_MAX_PASSES, 'profile counts passes')
    check(p.events == expected_events as u64, 'profile counts queued input events')
    check(p.key_repeats >= 2, 'profile counts held key repeats')
    check(p.hover_updates > 0 && p.scroll_routes >= 1 && p.scroll_steps >= 1, 'profile counts hover and scroll route steps')
    check(p.frame_ns > 0 as u64, 'profile real frame nanoseconds are positive')
    check(p.build_ns > 0 as u64 && p.layout_ns > 0 as u64, 'profile build/layout nanoseconds are positive')
    check(p.frame_ns >= p.build_ns + p.layout_ns, 'frame time includes phase time')

    check(runner.ui.ctx.hits.cap() >= hit_cap0, 'layout hit vector reuses capacity across frames')
    check(runner.ui.ctx.focus.focusables.cap() >= focus_cap0, 'focus list reuses capacity across frames')
    check(runner.events.cap() >= 1 && runner.events.len() == 0, 'event queue retains capacity when emptied')
    var scrolled = runner.ui.ctx.scroll_offset(77 as u64)
    check(scrolled > 0.0 as f32, 'scroll route applied wheel offset')
    runner.profile_reset()
    var p0 = runner.profile_snapshot()
    check(p0.frames == 0 && p0.passes == 0 && p0.frame_ns == 0, 'profile reset clears counters')
    println('context_profile tests:', g_pass, 'passed,', g_fail, 'failed')
}
