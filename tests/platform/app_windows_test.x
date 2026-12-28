import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// The multi-window runner (core/app_run.x, a port of app/runner.rs): windows opened by App::update
// and by a frame, each with its own interface, their requests carried out by the runner, closing
// with the windows over them, the user quitting and reopening, and the style shared. The windows
// are real but kept off the screen.

type state_t = struct {
    // What each frame saw: the window being built, and the windows it saw open.
    vec<u64> built
    int seen_open
    bool open_second
    bool open_child
    bool opened_in_update
    int updates
    int reopened
    vec<u64> asked
    bool refuse
    bool zoom_in_second
    bool hide_second
}

fn second():core.window_t { return core.window_named('second') }
fn child():core.window_t { return core.window_named('child') }

fn ui_fn(anyptr p, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> r) {
    var s = p as ptr<state_t>
    var w = ui.window()
    s.built.push(w.id)
    s.seen_open = ui.ctx.window_state.windows.len()
    ui.text('window').show()
    if w.same(core.window_main()) {
        if s.open_second {
            s.open_second = false
            ui.open_window(second(), core.options_new('Second').size(220.0, 120.0))
        }
        if s.open_child {
            s.open_child = false
            ui.open_window(child(), core.options_new('Child').size(160.0, 100.0).parent(core.window_main().id))
        }
    }
    if w.same(second()) && s.zoom_in_second {
        s.zoom_in_second = false
        ui.set_zoom(1.25)
    }
}

fn update_fn(anyptr p, ptr<core.app_runner_control_t> app) {
    var s = p as ptr<state_t>
    s.updates += 1
    if app.reopened() { s.reopened += 1 }
    if s.opened_in_update {
        s.opened_in_update = false
        app.open_window(core.window_named('reminder'), core.options_new('Reminder').size(200.0, 100.0))
        // The default quits with no window open, which this one is about to be.
        return
    }
    if s.hide_second {
        s.hide_second = false
        app.hide_window(second())
    }
    core.app_runner_default_update(app)
}

fn close_fn(anyptr p, core.window_t window):bool {
    var s = p as ptr<state_t>
    s.asked.push(window.id)
    return !s.refuse
}

fn state():ptr<state_t> {
    var s = ac.new(state_t{})
    s.built = vec<u64>.alloc(&ac.heap, 0, 0)
    s.asked = vec<u64>.alloc(&ac.heap, 0, 0)
    return s
}

fn app_of(ptr<state_t> s):core.app_runner_app_t {
    return core.app_runner_app_new(s as anyptr, ui_fn as core.app_runner_ui_fn_t).with_update(update_fn as core.app_runner_update_fn_t).with_close_requested(close_fn as core.app_runner_close_fn_t)
}

fn built(ptr<state_t> s, core.window_t w):bool {
    var i = 0
    for i < s.built.len() {
        if s.built[i] == w.id { return true }
        i += 1
    }
    return false
}

fn turns(ptr<core.app_windows_t> r, int n) {
    var i = 0
    var now = 1.0
    for i < n && !r.exiting {
        r.turn(now)
        now += 0.016
        i += 1
    }
}

fn a_frame_opens_a_window_with_its_own_interface() {
    var s = state()
    var r = core.app_windows_new(core.options_new('Main').size(300.0, 200.0), app_of(s), true, false)
    r.resumed()
    if !r.views[0].has_window {
        tk.check(!core.platform_native_available(), 'the main window is made where windows can be')
        return
    }
    tk.check(s.updates == 1 && r.views.len() == 1, 'the startup update runs once the main window is made')
    tk.check(built(s, core.window_main()), 'the main window drew its first frame at once')
    s.open_second = true
    r.views[0].ask_redraw()
    turns(&r, 3)
    tk.check(r.views.len() == 2 && r.views[1].key.same(second()), 'a frame opened the second window after the main one')
    tk.check(built(s, second()), 'the second window builds its own interface')
    tk.check(r.windows.len() == 2 && r.views[1].runner.ui.is_window_open(core.window_main()), 'each window sees the windows open')
    // Opening it again raises it: still two windows.
    r.open(second(), core.options_new('Second'))
    tk.check(r.views.len() == 2, 'opening an open window raises it')
    // The style is shared: a zoom set in the second window reaches the main one.
    s.zoom_in_second = true
    r.views[1].ask_redraw()
    turns(&r, 2)
    tk.check(r.views[0].runner.ui.ctx.zoom() == 1.25, 'a change of zoom in one window is synced to the others')
    // The close button asks the app with the window, then the update quits only when none is left.
    var updates = s.updates
    core.platform_native_test_close_button(r.views[1].handle)
    turns(&r, 1)
    tk.check(s.asked.len() == 1 && s.asked[0] == second().id, 'the close button asks close_requested with the window')
    tk.check(r.views.len() == 1 && s.updates > updates && !r.exiting, 'the window closed and the update ran; the main one keeps the app')
    core.platform_native_test_close_button(r.views[0].handle)
    turns(&r, 1)
    tk.check(r.views.len() == 0 && r.exiting, 'closing the last window quits by the default update')
}

fn windows_over_another_close_first_and_hide_with_it() {
    var s = state()
    var r = core.app_windows_new(core.options_new('Main').size(300.0, 200.0), app_of(s), true, false)
    r.resumed()
    if !r.views[0].has_window { return }
    s.open_child = true
    r.views[0].ask_redraw()
    turns(&r, 3)
    tk.check(r.views.len() == 2 && r.views[1].has_parent && r.views[1].parent.same(core.window_main()), 'the child is over the main window')
    tk.check(r.views[1].shown, 'the child showed once its parent had')
    // Hiding the parent hides the child; showing it shows both.
    var requests = core.app_requests_new()
    requests.show.push(core.window_main())
    requests.show_visible.push(false)
    r.apply(requests)
    tk.check(!r.views[0].runner.window_visible && !r.views[1].runner.window_visible, 'a window over a hidden one hides with it')
    requests = core.app_requests_new()
    requests.show.push(core.window_main())
    requests.show_visible.push(true)
    r.apply(requests)
    tk.check(r.views[0].runner.window_visible && r.views[1].runner.window_visible, 'showing it again shows the one over it')
    // A refusal keeps both open; agreement asks the child first, then the parent.
    s.refuse = true
    core.platform_native_test_close_button(r.views[0].handle)
    turns(&r, 1)
    tk.check(r.views.len() == 2 && s.asked.len() == 1 && s.asked[0] == child().id, 'the window over it is asked first, and a refusal keeps both')
    s.refuse = false
    s.asked = vec<u64>.alloc(&ac.heap, 0, 0)
    core.platform_native_test_close_button(r.views[0].handle)
    turns(&r, 1)
    tk.check(s.asked.len() == 2 && s.asked[0] == child().id && s.asked[1] == core.window_main().id, 'closing asks the child, then the parent')
    tk.check(r.views.len() == 0, 'the child closed with its parent')
}

fn the_app_opens_windows_from_update_and_hears_quit_and_reopen() {
    var s = state()
    s.opened_in_update = true
    var r = core.app_windows_new(core.options_new('Shared'), app_of(s), false, false)
    r.resumed()
    if !core.platform_native_available() { return }
    tk.check(r.views.len() == 1 && r.views[0].key.same(core.window_named('reminder')), 'run_in_background: update opens a window')
    tk.check(built(s, core.window_named('reminder')), 'the opened window drew its first frame')
    // Hidden by the app: the update sees it hidden.
    var requests = core.app_requests_new()
    requests.show.push(core.window_named('reminder'))
    requests.show_visible.push(false)
    r.apply(requests)
    tk.check(!r.views[0].runner.window_visible, 'hide_window hides it')
    r.update(false)
    tk.check(r.hidden.len() == 1, 'the update sees the hidden window')
    // Reopening runs the update with reopened.
    core.platform_native_test_reopen()
    turns(&r, 1)
    tk.check(s.reopened == 1, 'reopening the app runs update with reopened')
    // Quitting asks each window; a refusal keeps the app.
    s.refuse = true
    tk.check(core.platform_native_test_quit_requested(), 'the quit is the runner to answer')
    turns(&r, 1)
    tk.check(!r.exiting && s.asked.len() == 1, 'a window that refuses keeps the app')
    s.refuse = false
    core.platform_native_test_quit_requested()
    turns(&r, 1)
    tk.check(r.exiting, 'once all agree the app quits')
}

fn main() {
    a_frame_opens_a_window_with_its_own_interface()
    windows_over_another_close_first_and_hide_with_it()
    the_app_opens_windows_from_update_and_hears_quit_and_reopen()
    tk.report('app_windows')
}
