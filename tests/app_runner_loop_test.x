import cpui.core as core
import libc

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type loop_timer_state_t = struct {
    int ui_calls
    int frames_seen
    u64 last_ui_frame
}

fn loop_timer_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<loop_timer_state_t>
    (*s).ui_calls += 1
    var f = (*ui).frame
    if f != (*s).last_ui_frame {
        (*s).last_ui_frame = f
        (*s).frames_seen += 1
        core.app_runner_requests_wake_at(requests, (*ui).ctx.last_time + 0.5)
    }
    var panel = core.ui_core_row().w(core.sizing_fixed(60.0 as f32)).h(core.sizing_fixed(20.0 as f32)).respond()
    (*ui).container_begin(panel)
    (*ui).container_end()
}

pub type loop_idle_state_t = struct {
    int ui_calls
}

fn loop_idle_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<loop_idle_state_t>
    (*s).ui_calls += 1
    var panel = core.ui_core_row().w(core.sizing_fixed(40.0 as f32)).h(core.sizing_fixed(20.0 as f32)).respond()
    (*ui).container_begin(panel)
    (*ui).container_end()
}

fn test_env_visibility() {
    check(!core.app_runner_env_show_window_value(''), 'empty env value is hidden')
    check(!core.app_runner_env_show_window_value('0'), 'env 0 is hidden')
    check(!core.app_runner_env_show_window_value('false'), 'env false is hidden')
    check(core.app_runner_env_show_window_value('1'), 'env 1 requests visible')
    check(core.app_runner_env_show_window_value('true'), 'env true requests visible')
    var hk = 'CPUI_HEADLESS'
    var sk = 'CPUI_SHOW_WINDOW'
    var one = '1'
    var zero = '0'
    libc.setenv(sk.to_cstr(), one.to_cstr(), 1)
    check(core.app_runner_env_visible_window(), 'CPUI_SHOW_WINDOW enables visible intent')
    libc.setenv(sk.to_cstr(), zero.to_cstr(), 1)
    check(!core.app_runner_env_visible_window(), 'CPUI_SHOW_WINDOW=0 stays hidden')
    libc.setenv(sk.to_cstr(), one.to_cstr(), 1)
    libc.setenv(hk.to_cstr(), one.to_cstr(), 1)
    check(!core.app_runner_env_visible_window(), 'CPUI_HEADLESS overrides show intent')
    libc.unsetenv(hk.to_cstr())
    libc.unsetenv(sk.to_cstr())
    check(!core.app_runner_env_visible_window(), 'unset environment defaults hidden')

    var s = loop_idle_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, loop_idle_ui as core.app_runner_ui_fn_t)
    var nat = core.app_runner_native_new(app, 120.0 as f32, 80.0 as f32, false)
    var shown = nat.apply_env_visibility()
    check(!nat.window_visible && !shown, 'window remains hidden without env request')
    nat.close_native_window()
}

fn test_periodic_timer() {
    var s = loop_timer_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, loop_timer_ui as core.app_runner_ui_fn_t)
    var nat = core.app_runner_native_new(app, 120.0 as f32, 80.0 as f32, false)
    nat.runner.start()
    var frames = nat.run_until_idle(0.0, 0.1, 5)
    check(frames == 5, 'periodic wake drives max-frame budget')
    // Context::pass counts every pass, and the first frame lays out twice.
    check(s.frames_seen >= 5 && s.ui_calls == s.frames_seen, 'persistent app state sees all five frames')
    check(nat.scheduled_redraws == 4, 'each due wake emits a scheduled redraw')
    check(nat.runner.ui.ctx.last_time == 2.0, 'simulated clock follows 0.5s timer cadence')
    check(nat.has_scheduled_wake && nat.scheduled_wake_at == 2.5, 'next periodic wake stays armed')
    nat.close_native_window()
}

fn test_host_timer_drives_loop() {
    var s = loop_idle_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, loop_idle_ui as core.app_runner_ui_fn_t)
    var nat = core.app_runner_native_new(app, 120.0 as f32, 80.0 as f32, false)
    nat.runner.start()
    nat.schedule_wake(3.0)
    var frames = nat.run_until_idle(0.0, 0.1, 10)
    check(frames == 3, 'host wake keeps idle loop alive then stops')
    check(nat.scheduled_redraws == 1, 'host wake emits one scheduled redraw')
    check(nat.runner.ui.ctx.last_time == 3.1 && s.ui_calls >= 3, 'clock jumps to host wake and runs frame')
    nat.close_native_window()
}

fn main() {
    test_env_visibility()
    test_periodic_timer()
    test_host_timer_drives_loop()
    println('app_runner_loop tests:', g_pass, 'passed,', g_fail, 'failed')
}
