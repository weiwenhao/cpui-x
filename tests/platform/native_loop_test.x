import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type native_loop_state_t = struct {
    int ui_calls
    int clicks
    int button_clicks
    bool saw_hover
    bool saw_pressed
    u64 panel_id
    u64 button_id
}

fn native_loop_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<native_loop_state_t>
    (*s).ui_calls = (*s).ui_calls + 1
    var green = r.color_hex(0x00c000)
    var panel = core.ui_core_row().w(core.sizing_fixed(120.0 as f32)).h(core.sizing_fixed(40.0 as f32)).bg(green).respond()
    var pid = (*ui).container_begin(panel)
    (*s).panel_id = pid
    var pr = (*ui).container_end()
    var clicked = false
    if pr.clicked { clicked = true }
    if clicked { (*s).clicks = (*s).clicks + 1 }
    var hovered = false
    if pr.hovered { hovered = true }
    if hovered { (*s).saw_hover = true }
    var pressed = false
    if pr.pressed { pressed = true }
    if pressed { (*s).saw_pressed = true }
    var b = (*ui).button('OK').w(core.sizing_fixed(120.0 as f32))
    var br = (*ui).button_place(b)
    (*s).button_id = br.id
    var bclicked = false
    if br.clicked { bclicked = true }
    if bclicked { (*s).button_clicks = (*s).button_clicks + 1 }
}

fn make_native(ptr<native_loop_state_t> state):core.app_runner_native_t {
    var app = core.app_runner_app_new(state as anyptr, native_loop_ui as core.app_runner_ui_fn_t)
    var nat = core.app_runner_native_new(app, 200.0 as f32, 120.0 as f32, false)
    nat.runner.start()
    return nat
}

fn test_synthetic_events_and_snapshot() {
    var s = native_loop_state_t{}
    var nat = make_native(&s)
    check(nat.runner.width == 200.0 && nat.renderer.width == 200 && nat.renderer.height == 120, 'native runner sizes')
    var out0 = nat.step(0.0)
    check(s.ui_calls >= 1 && s.panel_id != 0 && s.button_id != 0 && s.clicks == 0, 'first native frame declares Ui')
    var snap0 = nat.snapshot()
    check(snap0.width == 200 && snap0.height == 120, 'snapshot matches runner size')
    check(snap0.pixel(5, 5) == 0xff00c000, 'snapshot paints green panel background')

    // Synthetic platform events go platform_event_map -> Context -> Ui.
    var move = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, a: 10, b: 10}
    check(nat.apply_event(move), 'synthetic mouse move applied')
    nat.step(0.02)
    check(nat.runner.ui.ctx.has_hot && nat.runner.ui.ctx.hot == s.panel_id && s.saw_hover, 'synthetic mouse move hovers panel')
    var down = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN, a: 10, b: 10}
    nat.apply_event(down)
    nat.step(0.04)
    check(s.saw_pressed && nat.runner.ui.ctx.has_active && nat.runner.ui.ctx.active == s.panel_id, 'synthetic mouse down presses panel')
    var up = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_UP, a: 10, b: 10}
    nat.apply_event(up)
    nat.step(0.06)
    check(s.clicks == 1, 'synthetic mouse up clicks panel')

    // Synthetic Tab + Space keyboard flow reaches the native button.
    var tab_down = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 9}
    nat.apply_event(tab_down)
    nat.step(0.08)
    var tab_up = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_UP, a: 9}
    nat.apply_event(tab_up)
    nat.step(0.10)
    check(nat.runner.ui.ctx.focus.focus_set && nat.runner.ui.ctx.focus.focus == s.button_id, 'Tab focuses button from platform key event')
    var space_down = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 32}
    nat.apply_event(space_down)
    nat.step(0.12)
    var space_up = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_UP, a: 32}
    nat.apply_event(space_up)
    nat.step(0.14)
    check(s.button_clicks == 1, 'Space activates focused button via platform key event')

    // Synthetic resize resizes both runner layout and software snapshot.
    var resize = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_RESIZE, a: 280, b: 160}
    nat.apply_event(resize)
    nat.step(0.16)
    var snap1 = nat.snapshot()
    check(snap1.width == 280 && snap1.height == 160, 'resize updates snapshot dimensions')
    check(snap1.pixel(5, 5) == 0xff00c000, 'panel still painted after resize')
    check(nat.runner.width == 280.0 && nat.runner.height == 160.0, 'resize updates runner size')
    nat.close_native_window()
    check(!nat.has_window, 'native window handle closed')
}

fn test_win32_posted_events() {
    if core.platform_native_backend_name() != 'win32-user32' { return }
    var s = native_loop_state_t{}
    var nat = make_native(&s)
    check(nat.has_window, 'hidden Win32 window created')
    nat.step(0.0)
    check(nat.runner.ui.ctx.has_hot == false, 'no hover before posted event')
    // WM_MOUSEMOVE -> normalized mouse-move event through platform pump.
    check(nat.post_win32_message(0x0200 as u32, 0 as u64, (10 as i64 << 16) | 10), 'post WM_MOUSEMOVE')
    nat.step(0.02)
    check(nat.runner.ui.ctx.has_hot && nat.runner.ui.ctx.hot == s.panel_id && s.saw_hover, 'posted WM_MOUSEMOVE hovers panel')
    check(nat.post_win32_message(0x0201 as u32, 1 as u64, (10 as i64 << 16) | 10), 'post WM_LBUTTONDOWN')
    nat.step(0.04)
    check(nat.runner.ui.ctx.has_active && nat.runner.ui.ctx.active == s.panel_id, 'posted WM_LBUTTONDOWN presses panel')
    check(nat.post_win32_message(0x0202 as u32, 0 as u64, (10 as i64 << 16) | 10), 'post WM_LBUTTONUP')
    nat.step(0.06)
    check(s.clicks == 1, 'posted WM_LBUTTONUP clicks panel')
    var snapw = nat.snapshot()
    check(snapw.pixel(5, 5) == 0xff00c000, 'Win32 path paints snapshot')
    // Pure platform_native_pump_into_input path maps WM_CHAR into Context input.
    check(nat.post_win32_message(0x0102 as u32, 65 as u64, 0 as i64), 'post WM_CHAR A')
    var mapped = nat.pump_input_only()
    check(mapped >= 1 && nat.runner.ui.ctx.input.text.len() == 1 && nat.runner.ui.ctx.input.text[0] == 65, 'pump_into_input maps WM_CHAR text')
    nat.close_native_window()
}

fn main() {
    test_synthetic_events_and_snapshot()
    test_win32_posted_events()
    println('native_loop tests:', g_pass, 'passed,', g_fail, 'failed')
}
