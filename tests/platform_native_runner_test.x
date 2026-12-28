import cpui.core as core
import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type platform_native_runner_state_t = struct {
    int ui_calls
    int finish_calls
    bool drawn
    f32 damage
    u64 panel_id
}

fn pnr_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<platform_native_runner_state_t>
    (*s).ui_calls += 1
    var green = r.color_hex(0x00c000)
    var panel = core.ui_core_row().w(core.sizing_fixed(120.0 as f32)).h(core.sizing_fixed(40.0 as f32)).bg(green).respond()
    var pid = (*ui).container_begin(panel)
    (*s).panel_id = pid
    (*ui).container_end()
}

fn pnr_finish(anyptr state, ptr<core.frame_output_t> out) {
    var s = state as ptr<platform_native_runner_state_t>
    (*s).finish_calls += 1
    (*s).drawn = (*out).drawn
    (*s).damage = (*out).damaged
    if (*s).finish_calls == 1 {
        (*out).has_title = true
        (*out).title = 'CPUI native runner'
        (*out).has_window_position = true
        (*out).window_x = 130.0
        (*out).window_y = 150.0
        (*out).has_window_size = true
        (*out).window_w = 280.0
        (*out).window_h = 160.0
    }
}

fn test_native_runner_integration() {
    var s = platform_native_runner_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, pnr_ui as core.app_runner_ui_fn_t)
    app = app.with_finish(pnr_finish as core.app_runner_finish_fn_t)
    var nat = core.app_runner_native_new(app, 200.0 as f32, 120.0 as f32, false)
    nat.runner.start()

    if !core.platform_native_available() {
        var out = nat.step_integrated(0.0)
        check(out.drawn && s.ui_calls >= 1, 'fallback integrated frame draws')
        check(!nat.has_window && !nat.present_software(), 'fallback no native present')
        check(!nat.apply_frame_output(&out), 'fallback apply frame output unavailable')
        nat.close_native_window()
        return
    }

    check(nat.has_window, 'native runner window created hidden')
    check(s.panel_id == 0, 'panel not yet declared')
    var out0 = nat.step_integrated(0.0)
    check(out0.drawn && s.ui_calls >= 1 && s.panel_id != 0, 'first integrated frame draws')
    var calls0 = s.ui_calls
    check(nat.runner.width == 280.0 && nat.runner.height == 160.0, 'frame output resize applied to runner')
    check(nat.renderer.width == 280 && nat.renderer.height == 160, 'frame output resize rebuilt renderer')
    var info = core.platform_native_window_rect(nat.handle)
    check(info.width == 280 && info.height == 160, 'native window resized by frame output')
    check(info.x == 130 && info.y == 150, 'native window positioned by frame output')
    check(!info.visible, 'native window still hidden')
    check(nat.apply_frame_output(&out0), 'apply frame output reports success')
    check(nat.window_visible == false, 'hidden window stays marked hidden')

    var out1 = nat.step_integrated(0.02)
    check(out1.drawn && s.ui_calls > calls0, 'second integrated frame draws')
    check(s.drawn && s.damage == 280.0 * 160.0, 'finish sees full resize damage')
    var idle = nat.step_integrated(0.03)
    check(idle.drawn && s.drawn && nat.runner.last_output.drawn && s.damage == 0.0 && nat.renderer.last_skipped, 'idle frame succeeds without painting')
    var snap = nat.snapshot()
    check(snap.width == 280 && snap.height == 160, 'snapshot is resized')
    check(snap.pixel(5, 5) == 0xff00c000 && snap.pixel(0, 0) == 0xff00c000, 'software frame painted after resize')
    check(nat.present_software(), 'present_software to native window succeeds')
    if core.platform_native_backend_name() == 'win32-user32' {
        var color = nat.present_software_memory()
        check(color == 0x0000C000 as u32, 'memory DIB readback of rendered pixel')
    }

    // Native event pump -> Input -> runner hover (hidden window).
    var posted = false
    if core.platform_native_backend_name() == 'win32-user32' {
        posted = core.platform_native_window_post(nat.handle, 0x0200 as u32, 0 as u64, (10 as i64 << 16) | 10)
        if posted {
            nat.step_integrated(0.04)
            check(nat.runner.ui.ctx.has_hot && nat.runner.ui.ctx.hot == s.panel_id, 'posted WM_MOUSEMOVE hovers runner panel')
        }
    } else if core.platform_native_backend_name() == 'appkit-dynamic' {
        posted = core.platform_native_test_post_mouse_move(10, 10)
        if posted {
            nat.step_integrated(0.04)
            check(nat.runner.ui.ctx.has_hot && nat.runner.ui.ctx.hot == s.panel_id, 'pumped NSEvent mouse move hovers runner panel')
        }
    }
    check(posted, 'native event posted for runner hover')

    var saved_handle = nat.handle
    nat.handle = core.platform_native_handle_none()
    nat.window_visible = true
    nat.renderer.state.invalidate()
    var failed = nat.step(0.045)
    check(!failed.drawn && !s.drawn && !nat.runner.last_output.drawn, 'failed presentation reaches finish and caller')
    check(failed.repaint && nat.renderer.state.stale, 'failed presentation schedules a full retry')
    nat.handle = saved_handle
    nat.window_visible = false
    var retry = nat.step(0.05)
    check(retry.drawn && retry.damaged == 280.0 * 160.0 && !nat.renderer.last_skipped, 'retry repaints the entire software surface')

    var hideout = core.frame_output_new()
    hideout.hide_window = true
    check(nat.apply_frame_output(&hideout), 'frame output hide request applied')
    check(!nat.window_visible && !nat.runner.window_visible, 'hide updates visibility flags')
    var calls_before_hide = s.ui_calls
    var out2 = nat.step_integrated(0.06)
    check(!out2.drawn && s.ui_calls == calls_before_hide, 'hidden runner draws nothing')
    var info2 = core.platform_native_window_rect(nat.handle)
    check(!info2.visible, 'native window hidden')
    nat.close_native_window()
    check(!nat.has_window, 'window closed')
}

fn main() {
    test_native_runner_integration()
    println('platform_native_runner tests:', g_pass, 'passed,', g_fail, 'failed')
}
