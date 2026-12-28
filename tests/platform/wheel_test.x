#!target darwin

import cpui.src.core

// view.rs WindowEvent::MouseWheel through core/platform_event_map.x: the step of a notch from
// platform::wheel_step, Shift turning a vertical wheel across, the gesture phases with the 50 ms
// momentum handoff, scroll_at, scroll_notches and wheel_control. The pure mapper, the headless
// runner (app_runner_t.apply_platform_event) and the native runner go through the same code.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', name)
    }
}

const PIXELS = 16

fn wheel(i32 a, u64 wparam):core.platform_native_event_t {
    return core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_WHEEL, a: a, wparam: wparam}
}

fn wheel_x(i32 a, u64 wparam):core.platform_native_event_t {
    return core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_WHEEL_X, a: a, wparam: wparam}
}

fn started():u64 { return (core.PLATFORM_WHEEL_STARTED as u64) | (PIXELS as u64) }
fn ended():u64 { return (core.PLATFORM_WHEEL_ENDED as u64) | (PIXELS as u64) }
fn cancelled():u64 { return (core.PLATFORM_WHEEL_CANCELLED as u64) | (PIXELS as u64) }

// platform.rs wheel_step, worked out per target from its own branches.
fn expected_step(f32 line):(f32, f32) {
    var backend = core.platform_native_backend_name()
    if backend == 'appkit-dynamic' {
        var mac_line = core.platform_wheel_line()
        return (mac_line, mac_line)
    }
    // Neither Windows nor macOS: three lines a notch.
    return (3.0 * line, 3.0 * line)
}

// view.rs text_unit with no surface: (size / 2, line_advance(size, size)).
fn test_text_unit_unmeasured() {
    var u = core.platform_wheel_text_unit_unmeasured(14.0)
    check(u[0] == 7.0 && u[1] == 21.0, 'unmeasured text unit at 14')
    u = core.platform_wheel_text_unit_unmeasured(16.0)
    check(u[0] == 8.0 && u[1] == 24.0, 'unmeasured text unit at 16')
    var view = core.platform_wheel_view_new(800.0, 600.0, 14.0)
    check(view.width == 800.0 && view.height == 600.0 && view.char == 7.0 && view.line == 21.0, 'view keeps size and text unit')
    check(!view.has_wheel_ended, 'no gesture has ended yet')
}

// A notch down (winit y -1) scrolls down by a step; one to the right scrolls right.
fn test_notch_steps() {
    var input = core.input_frame_new()
    var view = core.platform_wheel_view_new(800.0, 600.0, 14.0)
    var step = core.platform_native_wheel_step(view.char, view.line, 800.0 * 0.875, 600.0 * 0.875)
    if core.platform_native_backend_name() != 'win32-user32' {
        var want = expected_step(view.line)
        check(step[0] == want[0] && step[1] == want[1], 'wheel_step of the platform')
    }
    core.platform_native_apply_event(&input, wheel(-120, 0 as u64), &view)
    check(input.scroll == step[1] && input.scroll_x == 0.0, 'notch down scrolls a step down')
    check(input.scroll_notches, 'a whole notch is a notch')
    check(!input.wheel_control, 'no control without the bit')
    core.platform_native_apply_event(&input, wheel(-240, 0 as u64), &view)
    check(input.scroll == 3.0 * step[1], 'two more notches add two steps')
    input.end_frame()
    // WHEEL_X carries winit's x turned: right positive.
    core.platform_native_apply_event(&input, wheel_x(120, 0 as u64), &view)
    check(input.scroll_x == step[0] && input.scroll == 0.0, 'notch right scrolls a step across')
    input.end_frame()
    core.platform_native_apply_event(&input, wheel(120, 8 as u64), &view)
    check(input.scroll == -step[1] && input.wheel_control, 'control with the wheel is wheel_control')
    input.end_frame()
}

// A page keeps an eighth of the last in view: the page a step can be is 7/8 of the window. Only
// Windows reads it (its "one screen at a time" setting); elsewhere the size does not matter.
fn test_page_size_reaches_step() {
    var small = core.platform_wheel_view_new(400.0, 200.0, 14.0)
    var big = core.platform_wheel_view_new(1600.0, 1200.0, 14.0)
    var a = core.input_frame_new()
    var b = core.input_frame_new()
    core.platform_native_apply_event(&a, wheel(-120, 0 as u64), &small)
    core.platform_native_apply_event(&b, wheel(-120, 0 as u64), &big)
    var sa = core.platform_native_wheel_step(small.char, small.line, 350.0, 175.0)
    var sb = core.platform_native_wheel_step(big.char, big.line, 1400.0, 1050.0)
    check(a.scroll == sa[1] && b.scroll == sb[1], 'step takes the page of the view')
    if core.platform_native_backend_name() != 'win32-user32' {
        check(a.scroll == b.scroll, 'off Windows the page does not change a step')
    }
}

// turned: Shift turns a vertical wheel across, but leaves one that already goes across.
fn test_shift_turns_vertical() {
    var input = core.input_frame_new()
    var view = core.platform_wheel_view_new(800.0, 600.0, 14.0)
    var step = core.platform_native_wheel_step(view.char, view.line, 700.0, 525.0)
    input.shift = true
    core.platform_native_apply_event(&input, wheel(-120, 0 as u64), &view)
    check(input.scroll_x == step[1] && input.scroll == 0.0, 'shift turns a notch down to the right')
    input.end_frame()
    core.platform_native_apply_event(&input, wheel_x(-120, 0 as u64), &view)
    check(input.scroll_x == -step[0] && input.scroll == 0.0, 'shift keeps a sideways notch')
    input.end_frame()
    // A trackpad's pixels turn too.
    core.platform_native_apply_event(&input, wheel(-20, PIXELS as u64), &view)
    check(input.scroll_x == 10.0 && input.scroll == 0.0, 'shift turns trackpad pixels')
    input.end_frame()
    input.shift = false
    core.platform_native_apply_event(&input, wheel(-20, PIXELS as u64), &view)
    check(input.scroll == 10.0 && input.scroll_x == 0.0, 'pixels without shift go down')
}

// platform::wheel_notches: whole lines on Windows and Linux; macOS counts a wheel in parts too.
// Pixels are never notches.
fn test_notches() {
    var input = core.input_frame_new()
    var view = core.platform_wheel_view_new(800.0, 600.0, 14.0)
    core.platform_native_apply_event(&input, wheel(-60, 0 as u64), &view)
    var parts_glide = core.platform_native_backend_name() == 'appkit-dynamic'
    check(input.scroll_notches == parts_glide, 'half a notch is a notch only where wheels count in parts')
    check(input.scroll_notches == core.platform_native_wheel_notches(0.0, -0.5), 'notches as platform::wheel_notches says')
    input.end_frame()
    core.platform_native_apply_event(&input, wheel(-240, PIXELS as u64), &view)
    check(!input.scroll_notches && input.scroll == 120.0, 'pixels are no notches')
}

// A finger touching a trackpad starts a gesture; the momentum that starts within 50 ms of its
// lifting goes on with it. scroll_at is the time of the first scroll of a frame.
fn test_phases_and_handoff() {
    var input = core.input_frame_new()
    var view = core.platform_wheel_view_new(800.0, 600.0, 14.0)
    view.now = 1.0
    core.platform_native_apply_event(&input, wheel(-10, started()), &view)
    check(input.scroll_began && !input.scroll_ended, 'a touch begins a gesture')
    check(input.has_scroll_at && input.scroll_at == 1.0, 'scroll_at is the first scroll')
    check(input.scroll == 5.0, 'half points down')
    view.now = 1.01
    core.platform_native_apply_event(&input, wheel(-10, PIXELS as u64), &view)
    check(input.scroll_at == 1.0 && input.scroll == 10.0, 'a later scroll keeps scroll_at')
    input.end_frame()
    check(!input.has_scroll_at && !input.scroll_began, 'end_frame clears the frame')

    view.now = 1.2
    core.platform_native_apply_event(&input, wheel(0, ended()), &view)
    check(input.scroll_ended && !input.scroll_began, 'lifting ends the gesture')
    check(view.has_wheel_ended && view.wheel_ended == 1.2, 'the view keeps when it ended')
    check(input.scroll_at == 1.2, 'an end is a scroll too')
    input.end_frame()

    // Momentum 30 ms after: no new gesture.
    view.now = 1.23
    core.platform_native_apply_event(&input, wheel(-6, started()), &view)
    check(!input.scroll_began, 'momentum within 50 ms is handed off')
    check(input.scroll == 3.0, 'momentum still scrolls')
    input.end_frame()
    view.now = 1.4
    core.platform_native_apply_event(&input, wheel(0, ended()), &view)
    check(input.scroll_ended && view.wheel_ended == 1.4, 'momentum ends')
    input.end_frame()

    // A touch 100 ms after the end is a new gesture.
    view.now = 1.5
    core.platform_native_apply_event(&input, wheel(-4, started()), &view)
    check(input.scroll_began, 'a touch after 50 ms begins a new gesture')
    input.end_frame()

    // Cancelled ends the gesture but is no lift: what starts next is not its momentum.
    view.now = 3.0
    core.platform_native_apply_event(&input, wheel(0, cancelled()), &view)
    check(input.scroll_ended && view.wheel_ended == 1.4, 'cancel ends without a lift time')
    input.end_frame()
    view.now = 3.01
    core.platform_native_apply_event(&input, wheel(-4, started()), &view)
    check(input.scroll_began, 'a touch right after a cancel begins a gesture')
    input.end_frame()

    // A lift later than now (clocks of two sources) counts as no time since: handed off.
    view.wheel_ended = 5.0
    view.now = 4.0
    core.platform_native_apply_event(&input, wheel(-4, started()), &view)
    check(!input.scroll_began, 'saturating time since the lift')
}

fn wheel_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var panel = core.ui_core_row().w(core.sizing_fixed(40.0 as f32)).h(core.sizing_fixed(20.0 as f32)).respond()
    (*ui).container_begin(panel)
    (*ui).container_end()
}

// The headless runner has no surface: text_unit falls back to the theme's font size, and the
// page to its window size.
fn test_headless_runner() {
    int state = 0
    var runner = core.app_runner_new(core.app_runner_app_new(&state as anyptr, wheel_ui), 640.0, 480.0)
    var size = runner.ui.theme.font_size
    var unit = core.platform_wheel_text_unit_unmeasured(size)
    var step = core.platform_native_wheel_step(unit[0], unit[1], 640.0 * 0.875, 480.0 * 0.875)
    check(runner.apply_platform_event_at(wheel(-120, 0 as u64), 2.0), 'runner takes a wheel')
    check(runner.ui.ctx.input.scroll == step[1], 'runner notch is a step')
    check(runner.wheel.char == unit[0] && runner.wheel.line == unit[1], 'runner text unit without a surface')
    check(runner.ui.ctx.input.has_scroll_at && runner.ui.ctx.input.scroll_at == 2.0, 'runner scroll_at is the event time')
    check(runner.ui.ctx.input.scroll_notches, 'runner notch is a notch')
    runner.ui.ctx.input.end_frame()

    // A resize changes the page of the next step.
    var resize = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_RESIZE, a: 1000, b: 800}
    runner.apply_platform_event(resize)
    runner.apply_platform_event_at(wheel(-120, 0 as u64), 2.1)
    check(runner.wheel.width == 1000.0 && runner.wheel.height == 800.0, 'runner view follows the window')
    var big = core.platform_native_wheel_step(unit[0], unit[1], 875.0, 700.0)
    check(runner.ui.ctx.input.scroll == big[1], 'runner step of the new page')
    runner.ui.ctx.input.end_frame()

    // Shift from the platform turns the wheel.
    runner.apply_platform_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_DOWN, a: 16})
    runner.apply_platform_event_at(wheel(-120, 0 as u64), 2.2)
    check(runner.ui.ctx.input.scroll_x == big[1] && runner.ui.ctx.input.scroll == 0.0, 'runner shift turns the wheel')
    runner.apply_platform_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_KEY_UP, a: 16})
    runner.ui.ctx.input.end_frame()

    // Phases and the handoff live in the runner across frames.
    runner.apply_platform_event_at(wheel(-10, started()), 3.0)
    check(runner.ui.ctx.input.scroll_began, 'runner touch begins')
    runner.ui.ctx.input.end_frame()
    runner.apply_platform_event_at(wheel(0, ended()), 3.5)
    check(runner.ui.ctx.input.scroll_ended && runner.wheel.has_wheel_ended, 'runner lift ends')
    runner.ui.ctx.input.end_frame()
    runner.apply_platform_event_at(wheel(-10, started()), 3.52)
    check(!runner.ui.ctx.input.scroll_began, 'runner momentum is handed off')
    check(runner.ui.ctx.input.scroll_at == 3.52, 'runner momentum scroll_at')
    runner.ui.ctx.input.end_frame()
    runner.apply_platform_event_at(wheel(-10, started()), 3.6)
    check(runner.ui.ctx.input.scroll_began, 'runner later touch begins')
    runner.ui.ctx.input.end_frame()

    // A frame consumes the wheel input the runner gathered.
    runner.apply_platform_event_at(wheel(-120, 8 as u64), 4.0)
    check(runner.ui.ctx.input.wheel_control, 'runner wheel control')
    runner.run_frame(4.0)
    check(runner.ui.ctx.input.scroll == 0.0 && !runner.ui.ctx.input.wheel_control, 'runner frame consumes the wheel')
}

// The native runner measures its text unit with its font system and shares the runner's view.
fn test_native_runner() {
    int state = 0
    var nat = core.app_runner_native_new(core.app_runner_app_new(&state as anyptr, wheel_ui), 400.0, 300.0, false)
    nat.runner.wheel.now = 7.0
    check(nat.apply_event(wheel(-120, 0 as u64)), 'native takes a wheel')
    var step = core.platform_native_wheel_step(nat.runner.wheel.char, nat.runner.wheel.line, 350.0, 262.5)
    check(nat.runner.ui.ctx.input.scroll == step[1], 'native notch is a step')
    check(nat.runner.wheel.char > 0.0 && nat.runner.wheel.line > 0.0, 'native text unit measured')
    check(nat.runner.ui.ctx.input.scroll_at == 7.0, 'native scroll_at is the event time')
    nat.runner.ui.ctx.input.end_frame()
    nat.apply_event(wheel(0, ended()))
    nat.runner.ui.ctx.input.end_frame()
    nat.runner.wheel.now = 7.02
    nat.apply_event(wheel(-10, started()))
    check(!nat.runner.ui.ctx.input.scroll_began && nat.runner.ui.ctx.input.scroll == 5.0, 'native momentum handed off')
    nat.close_native_window()
}

fn main() {
    test_text_unit_unmeasured()
    test_notch_steps()
    test_page_size_reaches_step()
    test_shift_turns_vertical()
    test_notches()
    test_phases_and_handoff()
    test_headless_runner()
    test_native_runner()
    println('platform_wheel tests:', g_pass, 'passed,', g_fail, 'failed')
}
