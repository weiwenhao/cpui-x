import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// Unit tests of crates/cpui/src/app.rs: the default App::update, and the order windows over
// another close and hide in (runner.rs closing and visible).

fn windows_are(vec<core.window_t> got, [core.window_t; 4] want, int n):bool {
    if got.len() != n { return false }
    var i = 0
    for i < n {
        if !got[i].same(want[i]) { return false }
        i += 1
    }
    return true
}

fn by_default_an_app_quits_once_no_window_is_open() {
    // Plain.update(AppControl::new(windows, ..)): the app has no update of its own.
    var windows = vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)
    windows.push(core.window_main())
    var empty = vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)
    var open = core.app_runner_control_new(windows, empty, empty, false)
    core.app_runner_default_update(&open)
    tk.check(!open.requests.quit, 'default update: a window is open, no quit')
    var none = core.app_runner_control_new(empty, empty, empty, false)
    core.app_runner_default_update(&none)
    tk.check(none.requests.quit, 'default update: no window, quit')
}

fn a_window_closes_after_the_windows_over_it() {
    var main = core.window_main()
    var settings = core.window_named('settings')
    var find = core.window_named('find')
    var palette = core.window_named('palette')
    // Find is over settings, which is over the main window; the palette is on its own.
    var windows = vec<core.app_window_entry_t>.alloc(&ac.heap, core.app_window_entry_t{}, 0)
    windows.push(core.app_window_entry(main, false, core.window_t{}, false))
    windows.push(core.app_window_entry(settings, true, main, false))
    windows.push(core.app_window_entry(find, true, settings, false))
    windows.push(core.app_window_entry(palette, false, core.window_t{}, false))
    [core.window_t; 4] order = [find, settings, main, palette]
    tk.check(windows_are(core.app_runner_closing(windows, main), order, 3), 'closing: find, settings, main')
    [core.window_t; 4] alone = [palette, palette, palette, palette]
    tk.check(windows_are(core.app_runner_closing(windows, palette), alone, 1), 'closing: the palette alone')
}

fn visible_with(bool main_hidden, bool find_hidden):vec<bool> {
    var main = core.window_main()
    var settings = core.window_named('settings')
    var find = core.window_named('find')
    var windows = vec<core.app_window_entry_t>.alloc(&ac.heap, core.app_window_entry_t{}, 0)
    windows.push(core.app_window_entry(main, false, core.window_t{}, main_hidden))
    windows.push(core.app_window_entry(settings, true, main, false))
    windows.push(core.app_window_entry(find, true, settings, find_hidden))
    return core.app_runner_visible(windows)
}

fn three(vec<bool> v, bool a, bool b, bool c):bool {
    return v.len() == 3 && v[0] == a && v[1] == b && v[2] == c
}

fn a_window_over_a_hidden_one_hides_with_it() {
    tk.check(three(visible_with(false, false), true, true, true), 'visible: all shown')
    tk.check(three(visible_with(true, false), false, false, false), 'visible: all hide with the main window')
    tk.check(three(visible_with(false, true), true, true, false), 'visible: hidden on its own')
}

// AppControl: the windows it was made with, and the requests made of it, in order.
fn app_control_reports_windows_and_keeps_requests() {
    var main = core.window_main()
    var settings = core.window_named('settings')
    var windows = vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)
    windows.push(main)
    windows.push(settings)
    var hidden = vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)
    hidden.push(settings)
    var minimized = vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)
    minimized.push(main)
    var app = core.app_runner_control_new(windows, hidden, minimized, true)
    tk.check(app.windows().len() == 2 && app.reopened(), 'control: windows and reopened')
    tk.check(app.is_window_visible(main) && !app.is_window_visible(settings), 'control: a hidden window is not visible')
    tk.check(!app.is_window_visible(core.window_named('find')), 'control: a window not open is not visible')
    tk.check(app.is_window_minimized(main) && !app.is_window_minimized(settings), 'control: minimized')
    app.open_window(core.window_named('find'), core.options_new('Find'))
    app.show_window(settings)
    app.focus_window_with_token(settings, true, 't0k3n')
    app.hide_window(main)
    tk.check(app.requests.open.len() == 1 && app.requests.open[0].same(core.window_named('find')), 'control: open kept')
    tk.check(app.requests.show.len() == 2 && app.requests.show_visible[0] && !app.requests.show_visible[1], 'control: show and hide kept in order')
    tk.check(app.requests.focus.len() == 1 && app.requests.focus_has_token[0] && app.requests.focus_token[0] == 't0k3n', 'control: focus with token')
    tk.check(!app.requests.quit, 'control: no quit unless asked')
}

fn main() {
    app_control_reports_windows_and_keeps_requests()
    by_default_an_app_quits_once_no_window_is_open()
    a_window_closes_after_the_windows_over_it()
    a_window_over_a_hidden_one_hides_with_it()
    tk.report('u_app')
}
