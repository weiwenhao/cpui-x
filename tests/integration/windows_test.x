import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/windows.rs: open and close requests, the host's report of open windows, a
// window's place on the screen, and a bar of the app's own that works as the title bar, with its
// buttons. The title bar tests of windows.rs not here are in platform/window_drag_test.x.

type page_t:core.app_t = struct {
    vec<core.window_t> built_for
    bool settings_open
    r.rect_t open
    r.rect_t done
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.built_for.push(ui.window())
    self.settings_open = ui.is_window_open(core.window_named('settings'))
    if ui.window().same(core.window_named('settings')) {
        var done = ui.button('完成').response()
        self.done = done.rect()
        if done.clicked {
            ui.close_window()
        }
        return
    }
    var open = ui.button('设置').response()
    self.open = open.rect()
    if open.clicked {
        ui.open_window(core.window_named('settings'), core.options_new('设置').size(300.0, 200.0))
    }
}

fn page_new():page_t {
    return page_t{built_for: vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)}
}

fn last_built(ptr<page_t> app):core.window_t {
    if app.built_for.len() == 0 { return core.window_t{} }
    return app.built_for[app.built_for.len() - 1]
}

fn a_click_requests_a_window_with_its_options() {
    var app = page_new()
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    tk.check(last_built(&app).same(core.window_main()), 'open: built for the main window')
    tk.check(!app.settings_open, 'open: settings not open yet')

    var output = h.click_at(app.open.x + 4.0, app.open.y + 4.0)
    tk.check(output.open_windows.len() == 1, 'open: one window asked for')
    if output.open_windows.len() > 0 {
        var opened = output.open_windows[0]
        tk.check(opened.window.same(core.window_named('settings')), 'open: the settings window')
        tk.check(opened.options.title == '设置' && opened.options.width == 300.0 && opened.options.height == 200.0, 'open: with its options')
    }
    tk.check(!output.close_window, 'open: nothing closes')
    // Reported once.
    tk.check(h.frame().open_windows.len() == 0, 'open: reported once')
}

fn a_window_builds_its_own_interface_and_can_close_itself() {
    var settings = core.window_named('settings')
    var app = page_new()
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    var open = vec<core.window_t>.alloc(&ac.heap, core.window_t{}, 0)
    open.push(core.window_main())
    open.push(settings)
    h.ctx().set_windows(settings, open)
    h.frame()
    tk.check(last_built(&app).same(settings), 'own window: built for the settings window')
    tk.check(app.settings_open, 'own window: settings is open')

    var output = h.click_at(app.done.x + 4.0, app.done.y + 4.0)
    tk.check(output.close_window, 'own window: it closes itself')
    tk.check(output.open_windows.len() == 0, 'own window: opens nothing')
}

type overlay_t:core.app_t = struct {
    bool has_seen
    f32 seen_x
    f32 seen_y
    bool locked
}

pub fn overlay_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var seen = ui.window_position()
    self.has_seen = seen[0]
    self.seen_x = seen[1]
    self.seen_y = seen[2]
    if self.locked {
        ui.set_click_through(true)
        ui.set_window_position(40.0, 60.0)
        ui.set_window_size(320.0, 120.0)
    }
}

fn a_window_reads_where_it_is_and_asks_to_move_resize_and_let_the_pointer_through() {
    var app = overlay_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    var output = h.frame()
    tk.check(!app.has_seen, 'overlay: unknown until the host tells')
    tk.check(!output.has_click_through && !output.has_window_position && !output.has_window_size, 'overlay: nothing asked')

    h.ctx().set_window_position(true, 120.0, 80.0)
    app.locked = true
    output = h.frame()
    tk.check(app.has_seen && app.seen_x == 120.0 && app.seen_y == 80.0, 'overlay: where the host says it is')
    tk.check(output.has_click_through && output.click_through, 'overlay: click through')
    tk.check(output.has_window_position && output.window_x == 40.0 && output.window_y == 60.0, 'overlay: moved')
    tk.check(output.has_window_size && output.window_w == 320.0 && output.window_h == 120.0, 'overlay: resized')
}

type buttons_t:core.app_t = struct {
    bool focused
}

pub fn buttons_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.focused = ui.window_focused()
    if ui.button('Minimize').clicked() {
        ui.minimize_window()
    }
    var maximized = ui.window_maximized()
    var label = 'Maximize'
    if maximized { label = 'Restore' }
    var maximize = ui.button(label)
    if maximize.maximize_button().clicked() {
        ui.set_window_maximized(!maximized)
    }
}

// Clicks the button `label`; the output's (minimize_window, window_maximized).
fn click_button(ptr<tk.harness_t> h, string label):core.frame_output_t {
    return h.click(core.ACCESS_ROLE_BUTTON, label)
}

fn title_bar_buttons_control_the_window_and_follow_its_state() {
    var app = buttons_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(app.focused, 'buttons: focused until the host tells')
    var button = h.get(core.ACCESS_ROLE_BUTTON, 'Maximize').rect()
    // Where Windows offers Snap Layouts.
    var snap = h.ui().maximize_button()
    tk.check(snap[0] && snap[1].x == button.x && snap[1].y == button.y, 'buttons: the maximize button is known')
    var output = click_button(&h, 'Maximize')
    tk.check(!output.minimize_window && output.has_window_maximized && output.window_maximized, 'buttons: maximize')
    h.ctx().set_window_maximized(true)
    h.frame()
    output = click_button(&h, 'Restore')
    tk.check(!output.minimize_window && output.has_window_maximized && !output.window_maximized, 'buttons: restore')
    output = click_button(&h, 'Minimize')
    tk.check(output.minimize_window && !output.has_window_maximized, 'buttons: minimize')

    h.ctx().set_window_focused(false)
    h.frame()
    tk.check(!app.focused, 'buttons: unfocused once the host tells')
}

type bar_t:core.app_t = struct {
    // Option<bool>: none, or the decorations wanted.
    bool has
    bool system
}

pub fn bar_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has {
        ui.set_decorations(!self.system)
        ui.set_decorations(self.system)
    }
}

fn the_last_decoration_request_is_sent_for_one_frame() {
    var app = bar_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    // None, Some(false), Some(false), None, Some(true), None.
    [bool; 6] has = [false, true, true, false, true, false]
    [bool; 6] system = [false, false, false, false, true, false]
    var i = 0
    for i < 6 {
        app.has = has[i]
        app.system = system[i]
        var output = h.frame()
        var ok = output.has_decorations == has[i]
        if has[i] { ok = ok && output.decorations == system[i] }
        tk.check(ok, tk.cat('decorations: request ', tk.itoa(i)))
        i += 1
    }
}

fn main() {
    a_click_requests_a_window_with_its_options()
    a_window_builds_its_own_interface_and_can_close_itself()
    a_window_reads_where_it_is_and_asks_to_move_resize_and_let_the_pointer_through()
    title_bar_buttons_control_the_window_and_follow_its_state()
    the_last_decoration_request_is_sent_for_one_frame()
    tk.report('it_windows')
}
