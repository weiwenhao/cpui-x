import cpui.core as core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type runner_test_state_t = struct {
    int ui_calls
    int finish_calls
    int start_calls
    int update_calls
    int close_calls
    int clicks_seen
    bool saw_hover
    bool saw_pressed
    bool saw_focused
    bool saw_focus_second
    bool asked_wake
    bool ask_quit
    bool ask_close_window
    bool allow_close
    u64 button_id
    u64 second_id
}

fn runner_test_start(anyptr state) {
    var s = state as ptr<runner_test_state_t>
    (*s).start_calls = (*s).start_calls + 1
}

fn runner_test_finish(anyptr state, ptr<core.frame_output_t> output) {
    var s = state as ptr<runner_test_state_t>
    (*s).finish_calls = (*s).finish_calls + 1
}

fn runner_test_update(anyptr state, ptr<core.app_runner_control_t> control) {
    var s = state as ptr<runner_test_state_t>
    (*s).update_calls = (*s).update_calls + 1
    if (*s).ask_quit { control.quit() }
    if (*s).ask_close_window { control.request_close(core.window_main()) }
}

fn runner_test_close(anyptr state, core.window_t window):bool {
    var s = state as ptr<runner_test_state_t>
    (*s).close_calls = (*s).close_calls + 1
    return (*s).allow_close
}

fn runner_test_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<runner_test_state_t>
    (*s).ui_calls = (*s).ui_calls + 1
    var b1 = (*ui).button('Click me').w(core.sizing_fixed(120.0 as f32))
    var r1 = (*ui).button_place(b1)
    (*s).button_id = r1.id
    var clicked = false
    if r1.clicked { clicked = true }
    if clicked { (*s).clicks_seen = (*s).clicks_seen + 1 }
    var hovered = false
    if r1.hovered { hovered = true }
    if hovered { (*s).saw_hover = true }
    var pressed = false
    if r1.pressed { pressed = true }
    if pressed { (*s).saw_pressed = true }
    var focused1 = false
    if r1.focused { focused1 = true }
    if focused1 { (*s).saw_focused = true }
    var b2 = (*ui).button('Other').w(core.sizing_fixed(120.0 as f32))
    var r2 = (*ui).button_place(b2)
    (*s).second_id = r2.id
    var focused2 = false
    if r2.focused { focused2 = true }
    if focused2 { (*s).saw_focus_second = true }
    if !(*s).asked_wake && (*s).ui_calls == 1 {
        (*s).asked_wake = true
        core.app_runner_requests_wake_at(requests, 5.0)
    }
    if (*s).ask_close_window { core.app_runner_requests_close_window(requests) }
}

fn test_flow() {
    var s = runner_test_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, runner_test_ui as core.app_runner_ui_fn_t)
    app = app.with_start(runner_test_start as core.app_runner_start_fn_t)
    app = app.with_update(runner_test_update as core.app_runner_update_fn_t)
    app = app.with_finish(runner_test_finish as core.app_runner_finish_fn_t)
    app = app.with_close_requested(runner_test_close as core.app_runner_close_fn_t)
    var runner = core.app_runner_new(app, 200.0 as f32, 100.0 as f32)
    check(runner.running && runner.window_open && !runner.started && runner.ui.ctx.frames == 0 && runner.ui.frame == 0, 'runner defaults')
    runner.start()
    check(s.start_calls == 1 && s.update_calls == 1 && runner.started, 'start hook and startup update run once')
    runner.start()
    check(s.start_calls == 1 && s.update_calls == 1, 'start is idempotent')

    var out1 = runner.run_frame(0.0)
    var drawn1 = false
    if out1.drawn { drawn1 = true }
    // Context::pass: the first pass has no built size yet, so a second pass lays out again.
    check(drawn1 && runner.passes_last_frame == 2 && s.ui_calls == 2, 'two passes for the first frame')
    check(s.finish_calls == 1 && s.button_id != 0 && s.second_id != 0 && s.button_id != s.second_id, 'ui declared two distinct buttons and finish hook ran')
    check(runner.ui.widgets.len() == 2 && runner.ui.focusables.len() == 2 && runner.ui.ctx.hits.len() == 2, 'ui widgets/focusables copied into context hits')
    check(runner.ui.ctx.has_rect(s.button_id) && runner.ui.ctx.frames == 2 && runner.ui.frame == 2, 'layout rects and frame counters synchronised')
    var root = runner.ui.tree.nodes[0].rect
    check(root.w == 200.0 && root.h == 100.0, 'root layout uses runner size')
    var br = runner.ui.rect_of(s.button_id)
    var found_rect = false
    if br[0] { found_rect = true }
    check(found_rect && br[1].w == 120.0 && br[1].h > 0.0, 'button laid out at fixed width')
    var wake1 = false
    if out1.has_wake { wake1 = true }
    check(wake1 && out1.wake == 5.0, 'ui callback wake request carried to output')
    var repaint1 = false
    if out1.repaint { repaint1 = true }
    check(!repaint1, 'settled first frame needs no repaint')

    // Press over the first button: hover, press state and pointer focus flow
    // from Context through the Ui interaction snapshot and back.
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = br[1].x + 10.0
    runner.ui.ctx.input.pointer_y = br[1].y + 10.0
    runner.ui.ctx.input.pressed = true
    runner.ui.ctx.input.down = true
    var out2 = runner.run_frame(0.02)
    check(runner.ui.ctx.has_hot && runner.ui.ctx.hot == s.button_id && runner.ui.ctx.has_active && runner.ui.ctx.active == s.button_id, 'press hovers and activates button')
    check(s.saw_hover && s.saw_pressed, 'ui response saw hover and pressed via context snapshot')
    check(runner.passes_last_frame >= 1 && runner.passes_last_frame <= core.CONTEXT_MAX_PASSES, 'press frame stays within MAX_PASSES')
    var pressed_out = false
    if out2.has_clipboard { pressed_out = true }
    check(!pressed_out, 'no clipboard requested by this app')

    // Release on the button: clicked becomes visible to button_place and
    // pointer focus stays on it.
    runner.ui.ctx.input.pressed = false
    runner.ui.ctx.input.down = false
    runner.ui.ctx.input.released = true
    var out3 = runner.run_frame(0.05)
    check(s.clicks_seen == 1, 'release delivers one clicked response through Ui')
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == s.button_id, 'pointer press focused the button')
    check(s.saw_focused, 'ui response saw focused state on the following pass')

    // Tab moves keyboard focus to the second button across the settle passes.
    runner.ui.ctx.input.has_pointer = false
    runner.ui.ctx.input.released = false
    runner.ui.ctx.input.keys.push(core.KEY_TAB)
    var out4 = runner.run_frame(0.08)
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == s.second_id && s.saw_focus_second, 'Tab moves focus to the second button')

    // Focus-ring animation settles over several frames after Tab; drain it first so this
    // checks idle stopping rather than an in-flight transition.
    runner.run_headless(5.1, 0.016, 200)
    var ran = runner.run_headless(10.0, 0.016, 3)
    check(ran == 1, 'run_headless stops after idle frame')
    check(runner.ui.ctx.frames == runner.ui.frame && runner.has_output, 'context/ui frame counters stay aligned')
}

fn test_requests() {
    var s = runner_test_state_t{}
    s.ask_close_window = true
    var app = core.app_runner_app_new(&s as anyptr, runner_test_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 120.0 as f32, 80.0 as f32)
    runner.start()
    var out = runner.run_frame(0.0)
    var close_requested = false
    if out.close_window { close_requested = true }
    check(close_requested && !runner.window_open, 'ui close request appears in output and closes window')
    var empty = runner.run_frame(0.02)
    var drawn = false
    if empty.drawn { drawn = true }
    check(!drawn, 'closed headless window does not draw')
}

fn test_app_control() {
    var s = runner_test_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, runner_test_ui as core.app_runner_ui_fn_t)
    app = app.with_update(runner_test_update as core.app_runner_update_fn_t)
    var runner = core.app_runner_new(app, 120.0 as f32, 80.0 as f32)
    runner.start()
    check(s.update_calls == 1 && runner.running && runner.window_open, 'update runs at start')
    s.ask_quit = true
    runner.run_update(false)
    check(s.update_calls == 2 && !runner.running && !runner.window_open, 'AppControl quit stops the runner')

    // request_close asks close_requested; a refusal keeps the window open.
    var s2 = runner_test_state_t{}
    s2.ask_close_window = true
    s2.allow_close = false
    var app2 = core.app_runner_app_new(&s2 as anyptr, runner_test_ui as core.app_runner_ui_fn_t)
    app2 = app2.with_update(runner_test_update as core.app_runner_update_fn_t)
    app2 = app2.with_close_requested(runner_test_close as core.app_runner_close_fn_t)
    var runner2 = core.app_runner_new(app2, 120.0 as f32, 80.0 as f32)
    runner2.start()
    check(s2.update_calls == 1 && s2.close_calls == 1 && runner2.window_open, 'close_requested refusal keeps window open')
    s2.allow_close = true
    runner2.run_update(false)
    check(s2.close_calls == 2 && !runner2.window_open, 'close_requested agreement closes window')
}

fn main() {
    test_flow()
    test_requests()
    test_app_control()
    println('context_runner tests:', g_pass, 'passed,', g_fail, 'failed')
}
