mod core

import allocator as ac
import libc
import cpui.src.render

// Headless App/Ui runner built on context_core + ui_core.
//
// Ports the ordering that matters from cpui/src/app.rs, app/runner.rs and
// app/view.rs without a window, renderer, fonts or winit:
//   start / App::update (startup + wake/frame request handling),
//   Context::begin (input begin) -> build passes (App::ui declaration,
//   settle between passes) -> layout -> after_layout focus flow -> end_frame
//   -> finish_output -> App frame-finished callback.
//
// Apps can implement `app_t` (`fn ui(*self, ptr<ui_core_t> ui):void`) and pass
// `app_runner_app_for(&app)` (like Rust's `impl App for MyApp`), or use the
// low-level `app_runner_app_new(state, ui_fn)` function-pointer constructor.
pub type app_t = interface {
    fn ui(ptr<ui_core_t> ui):void
}

pub type app_paint_t = interface {
    fn ui(ptr<ui_core_t> ui):void
    fn paint(u32 tag, ptr<render.frame_t> frame, render.rect_t rect):void
}

pub type app_runner_ui_fn_t = fn(anyptr, ptr<ui_core_t>, ptr<app_runner_requests_t>):void
pub type app_runner_paint_fn_t = fn(anyptr, u32, ptr<render.frame_t>, render.rect_t):void
pub type app_runner_update_fn_t = fn(anyptr, ptr<app_runner_control_t>):void
pub type app_runner_start_fn_t = fn(anyptr):void
pub type app_runner_finish_fn_t = fn(anyptr, ptr<frame_output_t>):void
// App::close_requested(window): whether `window` may close.
pub type app_runner_close_fn_t = fn(anyptr, window_t):bool

pub type app_runner_app_t = struct {
    anyptr state
    app_runner_ui_fn_t ui_fn
    app_runner_paint_fn_t paint_fn
    app_runner_update_fn_t update_fn
    app_runner_start_fn_t start_fn
    app_runner_finish_fn_t finish_fn
    app_runner_close_fn_t close_fn
    bool has_ui
    bool has_paint
    bool has_update
    bool has_start
    bool has_finish
    bool has_close
}

fn app_runner_no_paint(anyptr state, u32 tag, ptr<render.frame_t> frame, render.rect_t rect):void {
}

fn app_runner_no_update(anyptr state, ptr<app_runner_control_t> control):void {
}
fn app_runner_no_start(anyptr state):void {
}
fn app_runner_no_finish(anyptr state, ptr<frame_output_t> output):void {
}
fn app_runner_no_close(anyptr state, window_t window):bool { return true }

pub fn app_runner_app_new(anyptr state, app_runner_ui_fn_t ui_fn):app_runner_app_t {
    return app_runner_app_t{
        state: state,
        ui_fn: ui_fn,
        paint_fn: app_runner_no_paint as app_runner_paint_fn_t,
        update_fn: app_runner_no_update as app_runner_update_fn_t,
        start_fn: app_runner_no_start as app_runner_start_fn_t,
        finish_fn: app_runner_no_finish as app_runner_finish_fn_t,
        close_fn: app_runner_no_close as app_runner_close_fn_t,
        has_ui: true,
    }
}

// Rust CPUI-style typed App registration: monomorphizes `app.ui(ui)` once.
#where T:app_t
pub fn app_runner_app_for<T>(ptr<T> app):app_runner_app_t {
    var cb = fn(anyptr state, ptr<ui_core_t> ui, ptr<app_runner_requests_t> requests):void {
        var target = state as ptr<T>
        target.ui(ui)
    }
    return app_runner_app_new(app as anyptr, cb as app_runner_ui_fn_t)
}

// Typed App registration with custom_area `paint(tag, frame, rect)` callback.
#where T:app_paint_t
pub fn app_runner_app_with_paint<T>(ptr<T> app):app_runner_app_t {
    var ui_cb = fn(anyptr state, ptr<ui_core_t> ui, ptr<app_runner_requests_t> requests):void {
        var target = state as ptr<T>
        target.ui(ui)
    }
    var paint_cb = fn(anyptr state, u32 tag, ptr<render.frame_t> frame, render.rect_t rect):void {
        var target = state as ptr<T>
        target.paint(tag, frame, rect)
    }
    var out = app_runner_app_new(app as anyptr, ui_cb as app_runner_ui_fn_t)
    out.paint_fn = paint_cb as app_runner_paint_fn_t
    out.has_paint = true
    return out
}

pub fn app_runner_app_t.with_paint(self, app_runner_paint_fn_t callback):app_runner_app_t {
    var out = self
    out.paint_fn = callback
    out.has_paint = true
    return out
}

pub fn app_runner_app_t.with_update(self, app_runner_update_fn_t callback):app_runner_app_t {
    var out = self
    out.update_fn = callback
    out.has_update = true
    return out
}
pub fn app_runner_app_t.with_start(self, app_runner_start_fn_t callback):app_runner_app_t {
    var out = self
    out.start_fn = callback
    out.has_start = true
    return out
}
pub fn app_runner_app_t.with_finish(self, app_runner_finish_fn_t callback):app_runner_app_t {
    var out = self
    out.finish_fn = callback
    out.has_finish = true
    return out
}
pub fn app_runner_app_t.with_close_requested(self, app_runner_close_fn_t callback):app_runner_app_t {
    var out = self
    out.close_fn = callback
    out.has_close = true
    return out
}

// Per-frame requests from the app's ui callback (the subset of Ui/Context
// request flags that has a matching FrameOutput field).
pub type app_runner_requests_t = struct {
    bool quit
    bool close_window
    bool request_close
    bool hide_window
    bool focus_window
    bool minimize_window
    bool has_wake
    f64 wake_at
}

// app.rs Requests: what App::update asked for, applied once it returns.
pub type app_requests_t = struct {
    vec<window_t> open
    vec<options_t> open_options
    vec<window_t> close
    vec<window_t> request_close
    vec<window_t> focus
    vec<bool> focus_has_token
    vec<string> focus_token
    vec<window_t> minimize
    vec<window_t> show
    vec<bool> show_visible
    bool quit
}

pub fn app_requests_new():app_requests_t {
    return app_requests_t{
        open: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        open_options: vec<options_t>.alloc(&ac.heap, options_default(), 0),
        close: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        request_close: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        focus: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        focus_has_token: vec<bool>.alloc(&ac.heap, false, 0),
        focus_token: vec<string>.alloc(&ac.heap, '', 0),
        minimize: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        show: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        show_visible: vec<bool>.alloc(&ac.heap, false, 0),
    }
}

fn app_requests_t.deinit(*self):void {
    self.open.deinit()
    self.open_options.deinit()
    self.close.deinit()
    self.request_close.deinit()
    self.focus.deinit()
    self.focus_has_token.deinit()
    self.focus_token.deinit()
    self.minimize.deinit()
    self.show.deinit()
    self.show_visible.deinit()
}

// app.rs AppControl: App::update's view of the application's windows and its requests. The
// runner drives one native window, the main one; requests for other windows are kept in
// `requests` but not carried out.
pub type app_runner_control_t = struct {
    vec<window_t> windows_open
    vec<window_t> hidden
    vec<window_t> minimized
    bool was_reopened
    app_requests_t requests
}

fn app_window_in(vec<window_t> list, window_t window):bool {
    for var i = 0; i < list.len(); i += 1 {
        if list[i].same(window) { return true }
    }
    return false
}

// AppControl::new.
pub fn app_runner_control_new(vec<window_t> windows, vec<window_t> hidden, vec<window_t> minimized, bool reopened):app_runner_control_t {
    return app_runner_control_t{windows_open: windows, hidden: hidden, minimized: minimized, was_reopened: reopened, requests: app_requests_new()}
}

// AppControl::windows: the open windows, hidden ones too, in the order they opened.
pub fn app_runner_control_t.windows(*self):vec<window_t> { return self.windows_open }
// AppControl::is_window_visible: open and not hidden.
pub fn app_runner_control_t.is_window_visible(*self, window_t window):bool {
    return app_window_in(self.windows_open, window) && !app_window_in(self.hidden, window)
}
pub fn app_runner_control_t.is_window_minimized(*self, window_t window):bool { return app_window_in(self.minimized, window) }
// AppControl::reopened: the user asked for the application again (the Dock icon clicked).
pub fn app_runner_control_t.reopened(*self):bool { return self.was_reopened }
pub fn app_runner_control_t.open_window(*self, window_t window, options_t options):void {
    self.requests.open.push(window)
    self.requests.open_options.push(options)
}
pub fn app_runner_control_t.close_window(*self, window_t window):void { self.requests.close.push(window) }
pub fn app_runner_control_t.request_close(*self, window_t window):void { self.requests.request_close.push(window) }
pub fn app_runner_control_t.hide_window(*self, window_t window):void {
    self.requests.show.push(window)
    self.requests.show_visible.push(false)
}
pub fn app_runner_control_t.show_window(*self, window_t window):void {
    self.requests.show.push(window)
    self.requests.show_visible.push(true)
}
pub fn app_runner_control_t.focus_window(*self, window_t window):void {
    self.requests.focus.push(window)
    self.requests.focus_has_token.push(false)
    self.requests.focus_token.push('')
}
// AppControl::focus_window_with_token: with the desktop's activation token (Wayland, X11).
pub fn app_runner_control_t.focus_window_with_token(*self, window_t window, bool has_token, string token):void {
    self.requests.focus.push(window)
    self.requests.focus_has_token.push(has_token)
    self.requests.focus_token.push(token)
}
pub fn app_runner_control_t.minimize_window(*self, window_t window):void { self.requests.minimize.push(window) }
pub fn app_runner_control_t.quit(*self):void { self.requests.quit = true }

pub fn app_runner_requests_quit(ptr<app_runner_requests_t> r):void { (*r).quit = true }
pub fn app_runner_requests_close_window(ptr<app_runner_requests_t> r):void { (*r).close_window = true }
pub fn app_runner_requests_request_close(ptr<app_runner_requests_t> r):void { (*r).request_close = true }
pub fn app_runner_requests_hide_window(ptr<app_runner_requests_t> r):void { (*r).hide_window = true }
pub fn app_runner_requests_focus_window(ptr<app_runner_requests_t> r):void { (*r).focus_window = true }
pub fn app_runner_requests_minimize_window(ptr<app_runner_requests_t> r):void { (*r).minimize_window = true }
pub fn app_runner_requests_wake_at(ptr<app_runner_requests_t> r, f64 at):void {
    if !(*r).has_wake || at < (*r).wake_at {
        (*r).has_wake = true
        (*r).wake_at = at
    }
}

// Rust CPUI-style frame/window requests directly on Ui (`ui.quit()`, `ui.wake_at(...)`).
pub fn ui_core_t.quit(*self):void {
    if self.frame_requests != null { app_runner_requests_quit(self.frame_requests) }
}
pub fn ui_core_t.close_window(*self):void {
    if self.frame_requests != null { app_runner_requests_close_window(self.frame_requests) }
}
pub fn ui_core_t.request_close(*self):void {
    if self.frame_requests != null { app_runner_requests_request_close(self.frame_requests) }
}
pub fn ui_core_t.hide_window(*self):void {
    if self.frame_requests != null { app_runner_requests_hide_window(self.frame_requests) }
}
pub fn ui_core_t.focus_window(*self):void {
    if self.frame_requests != null { app_runner_requests_focus_window(self.frame_requests) }
}
pub fn ui_core_t.minimize_window(*self):void {
    if self.frame_requests != null { app_runner_requests_minimize_window(self.frame_requests) }
}
pub fn ui_core_t.wake_at(*self, f64 at):void {
    if self.frame_requests != null { app_runner_requests_wake_at(self.frame_requests, at) }
    self.ctx.wake_at(at)
}

// Input event kinds accepted by the headless host harness. Events are queued
// and applied to Context input at the start of the next frame, in order.
pub const APP_RUNNER_EVENT_POINTER_MOVE = 0
pub const APP_RUNNER_EVENT_POINTER_DOWN = 1
pub const APP_RUNNER_EVENT_POINTER_UP = 2
pub const APP_RUNNER_EVENT_POINTER_CANCEL = 3
pub const APP_RUNNER_EVENT_SCROLL = 4
pub const APP_RUNNER_EVENT_KEY_DOWN = 5
pub const APP_RUNNER_EVENT_KEY_UP = 6
pub const APP_RUNNER_EVENT_TEXT = 7
pub const APP_RUNNER_EVENT_SHORTCUT = 8
pub const APP_RUNNER_EVENT_MODIFIERS = 9

pub type app_runner_event_t = struct {
    int kind
    f32 x
    f32 y
    f32 dx
    f32 dy
    int key
    string text
    shortcut_t shortcut
    bool shift
    bool command
    bool is_apple
    bool notches
}

pub type app_runner_key_hold_t = struct {
    int key
    f64 next_repeat
}

pub fn app_runner_event_pointer_move(f32 x, f32 y):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_POINTER_MOVE, x: x, y: y, text: ''}
}
pub fn app_runner_event_pointer_down(f32 x, f32 y):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_POINTER_DOWN, x: x, y: y, text: ''}
}
pub fn app_runner_event_pointer_up(f32 x, f32 y):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_POINTER_UP, x: x, y: y, text: ''}
}
pub fn app_runner_event_pointer_cancel():app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_POINTER_CANCEL, text: ''}
}
pub fn app_runner_event_scroll(f32 dy, f32 dx, bool notches):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_SCROLL, dy: dy, dx: dx, notches: notches, text: ''}
}
pub fn app_runner_event_key_down(int key):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_KEY_DOWN, key: key, text: ''}
}
pub fn app_runner_event_key_up(int key):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_KEY_UP, key: key, text: ''}
}
pub fn app_runner_event_text(string text):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_TEXT, text: text}
}
pub fn app_runner_event_shortcut(shortcut_t shortcut, bool is_apple):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_SHORTCUT, shortcut: shortcut, is_apple: is_apple, text: ''}
}
pub fn app_runner_event_modifiers(bool shift, bool command):app_runner_event_t {
    return app_runner_event_t{kind: APP_RUNNER_EVENT_MODIFIERS, shift: shift, command: command, text: ''}
}

fn app_runner_shortcut_eq(shortcut_t a, shortcut_t b):bool {
    if a.key.kind != b.key.kind { return false }
    if a.key.named != b.key.named { return false }
    if a.key.ch != b.key.ch { return false }
    if a.mods.cmd != b.mods.cmd { return false }
    if a.mods.ctrl != b.mods.ctrl { return false }
    if a.mods.alt != b.mods.alt { return false }
    if a.mods.shift != b.mods.shift { return false }
    return true
}

// Ui::shortcut_pressed (ui_ui_input.x).
pub fn app_runner_shortcut_pressed(ptr<ui_core_t> ui, shortcut_t shortcut, bool is_apple):bool {
    return ui.shortcut_pressed(shortcut, is_apple)
}

pub fn app_runner_claim_shortcut(ptr<ui_core_t> ui, shortcut_t shortcut, bool is_apple):void {
    // Remove the matching shortcut from this pass's input so later widgets
    // cannot trigger it again, and claim its editing key when it has one.
    var kept = vec<shortcut_t>.alloc(&ac.heap, shortcut_t{}, 0)
    for var i = 0; i < (*ui).ctx.input.shortcuts.len(); i += 1 {
        if !app_runner_shortcut_eq((*ui).ctx.input.shortcuts[i], shortcut) { kept.push((*ui).ctx.input.shortcuts[i]) }
    }
    (*ui).ctx.input.shortcuts.deinit()
    (*ui).ctx.input.shortcuts = kept
    var key = shortcut.editing(is_apple)
    if key >= 0 {
        (*ui).ctx.claim_keys((1 as u64) << (key as u64))
    } else {
        (*ui).ctx.claim_keys(keyset_editing())
    }
}

pub fn app_runner_action_pressed(ptr<ui_core_t> ui, action_keymap_t keymap, string action, bool is_apple):bool {
    var keys = keymap.keys(action, is_apple)
    var found = false
    for var i = 0; i < keys.len(); i += 1 {
        if app_runner_shortcut_pressed(ui, keys[i], is_apple) {
            app_runner_claim_shortcut(ui, keys[i], is_apple)
            found = true
            break
        }
    }
    keys.deinit()
    return found
}

pub type app_runner_scroll_area_t = struct {
    u64 id
    render.rect_t rect
    f32 viewport
    f32 extent
    bool horizontal
}

type app_runner_vec_header_t = struct {
    anyptr data
    i64 length
    i64 capacity
    i64 element_size
    i64 hash
    anyptr allocator
}
fn app_runner_clear_events(ptr<vec<app_runner_event_t>> v):void {
    var h = v as anyptr as ptr<app_runner_vec_header_t>
    h.length = 0
}
fn app_runner_clear_ints(ptr<vec<int>> v):void {
    var h = v as anyptr as ptr<app_runner_vec_header_t>
    h.length = 0
}
fn app_runner_set_ints_len(ptr<vec<int>> v, int n):void {
    var h = v as anyptr as ptr<app_runner_vec_header_t>
    h.length = n as i64
}
fn app_runner_clear_holds(ptr<vec<app_runner_key_hold_t>> v):void {
    var h = v as anyptr as ptr<app_runner_vec_header_t>
    h.length = 0
}
fn app_runner_set_holds_len(ptr<vec<app_runner_key_hold_t>> v, int n):void {
    var h = v as anyptr as ptr<app_runner_vec_header_t>
    h.length = n as i64
}

pub type app_runner_t = struct {
    ui_core_t ui
    // A window of the multi-window runner (core/app_run.x): what a frame asks of other windows or
    // the application (closing, hiding, quitting) is the runner's to carry out, not this one's.
    bool managed
    app_runner_app_t app
    f32 width
    f32 height
    f32 scale
    bool started
    bool running
    bool window_open
    bool window_visible
    bool window_focused
    // Minimized by AppControl::minimize_window, until shown or focused again.
    bool window_minimized
    bool has_output
    // What the last frame returned, as cpui-test's Harness keeps it: the native runner and test drivers store it;
    // run_frame only returns it, as Context::frame does.
    frame_output_t last_output
    app_runner_requests_t frame_requests
    int passes_last_frame
    bool last_build_ok
    bool native_request_close
    vec<app_runner_event_t> events
    vec<int> keys_down
    vec<app_runner_key_hold_t> key_holds
    f64 key_repeat_delay
    f64 key_repeat_interval
    vec<app_runner_scroll_area_t> scroll_areas
    // What a wheel from the platform reads beside Input (view.rs MouseWheel): the window's size,
    // the text unit, the time of the event and when the last trackpad gesture ended.
    platform_wheel_view_t wheel
    bool profiling
    u64 prof_frames
    u64 prof_passes
    u64 prof_events
    u64 prof_key_repeats
    u64 prof_begin_ns
    u64 prof_build_ns
    u64 prof_layout_ns
    u64 prof_finish_ns
    u64 prof_damage_ns
    u64 prof_frame_ns
}

pub fn app_runner_new(app_runner_app_t app, f32 width, f32 height):app_runner_t {
    return app_runner_new_theme(app, width, height, theme_light(true))
}

// Apart from its caller, whose frame, there as long as the program runs, would else hold the parts it is made of.
#inline never
pub fn app_runner_new_theme(app_runner_app_t app, f32 width, f32 height, theme_t theme_in):app_runner_t {
    var ui = ui_core_new(theme_in)
    ui.is_apple = platform_native_backend_name() == 'appkit-dynamic'
    return app_runner_t{
        ui: ui,
        app: app,
        width: width,
        height: height,
        scale: 1.0 as f32,
        running: true,
        window_open: true,
        window_visible: true,
        window_focused: true,
        last_output: frame_output_new(),
        events: vec<app_runner_event_t>.alloc(&ac.heap, app_runner_event_t{}, 0),
        keys_down: vec<int>.alloc(&ac.heap, 0, 0),
        key_holds: vec<app_runner_key_hold_t>.alloc(&ac.heap, app_runner_key_hold_t{}, 0),
        key_repeat_delay: 0.5 as f64,
        key_repeat_interval: 0.05 as f64,
        scroll_areas: vec<app_runner_scroll_area_t>.alloc(&ac.heap, app_runner_scroll_area_t{}, 0),
        wheel: platform_wheel_view_new(width, height, ui.theme.font_size),
    }
}

// Earliest timed redraw for the frame being built (Context::wake_at).
pub fn app_runner_t.wake_at(*self, f64 at):void {
    self.ui.ctx.wake_at(at)
}

pub fn app_runner_t.set_key_repeat(*self, f64 delay, f64 interval):void {
    if delay < 0.0 { delay = 0.0 }
    if interval < 0.001 { interval = 0.001 }
    self.key_repeat_delay = delay
    self.key_repeat_interval = interval
}

// Real-clock phase instrumentation API (nanoseconds; context_profile_now_ns).
pub fn app_runner_t.profile_enable(*self):void {
    self.profiling = true
}
pub fn app_runner_t.profile_disable(*self):void {
    self.profiling = false
}
pub fn app_runner_t.profile_reset(*self):void {
    self.prof_frames = 0
    self.prof_passes = 0
    self.prof_events = 0
    self.prof_key_repeats = 0
    self.prof_begin_ns = 0
    self.prof_build_ns = 0
    self.prof_layout_ns = 0
    self.prof_finish_ns = 0
    self.prof_damage_ns = 0
    self.prof_frame_ns = 0
}
pub fn app_runner_t.profile_snapshot(self):app_runner_profile_t {
    return app_runner_profile_t{
        frames: self.prof_frames,
        passes: self.prof_passes,
        events: self.prof_events,
        key_repeats: self.prof_key_repeats,
        begin_ns: self.prof_begin_ns,
        build_ns: self.prof_build_ns,
        layout_ns: self.prof_layout_ns,
        finish_ns: self.prof_finish_ns,
        damage_ns: self.prof_damage_ns,
        frame_ns: self.prof_frame_ns,
        hover_updates: self.ui.ctx.stat_hover_updates,
        scroll_routes: self.ui.ctx.stat_scroll_routes,
        scroll_steps: self.ui.ctx.stat_scroll_steps,
    }
}

pub fn app_runner_t.push_event(*self, app_runner_event_t ev):void {
    self.events.push(ev)
}
pub fn app_runner_t.push_pointer_move(*self, f32 x, f32 y):void {
    self.push_event(app_runner_event_pointer_move(x, y))
}
pub fn app_runner_t.push_pointer_down(*self, f32 x, f32 y):void {
    self.push_event(app_runner_event_pointer_down(x, y))
}
pub fn app_runner_t.push_pointer_up(*self, f32 x, f32 y):void {
    self.push_event(app_runner_event_pointer_up(x, y))
}
pub fn app_runner_t.push_pointer_cancel(*self):void {
    self.push_event(app_runner_event_pointer_cancel())
}
pub fn app_runner_t.push_scroll(*self, f32 dy, f32 dx, bool notches):void {
    self.push_event(app_runner_event_scroll(dy, dx, notches))
}
pub fn app_runner_t.push_key_down(*self, int key):void {
    self.push_event(app_runner_event_key_down(key))
}
pub fn app_runner_t.push_key_up(*self, int key):void {
    self.push_event(app_runner_event_key_up(key))
}
pub fn app_runner_t.push_text_input(*self, string text):void {
    self.push_event(app_runner_event_text(text))
}
pub fn app_runner_t.push_shortcut(*self, shortcut_t shortcut, bool is_apple):void {
    self.push_event(app_runner_event_shortcut(shortcut, is_apple))
}
pub fn app_runner_t.push_modifiers(*self, bool shift, bool command):void {
    self.push_event(app_runner_event_modifiers(shift, command))
}

// Headless scroll area: the Ui layer has no scroll container yet, so the host
// can declare wheel targets here. layout_scroll states and wheel hit rects
// are republished every pass.
pub fn app_runner_t.add_scroll_area(*self, u64 id, render.rect_t rect, f32 viewport, f32 extent, bool horizontal):void {
    for var i = 0; i < self.scroll_areas.len(); i += 1 {
        if self.scroll_areas[i].id == id {
            self.scroll_areas[i].rect = rect
            self.scroll_areas[i].viewport = viewport
            self.scroll_areas[i].extent = extent
            self.scroll_areas[i].horizontal = horizontal
            return
        }
    }
    self.scroll_areas.push(app_runner_scroll_area_t{id: id, rect: rect, viewport: viewport, extent: extent, horizontal: horizontal})
}

fn app_runner_t.process_events(*self, f64 now):void {
    self.prof_events += self.events.len() as u64
    for var i = 0; i < self.events.len(); i += 1 {
        var ev = self.events[i]
        if ev.kind == APP_RUNNER_EVENT_POINTER_MOVE {
            self.ui.ctx.input.has_pointer = true
            self.ui.ctx.input.pointer_x = ev.x
            self.ui.ctx.input.pointer_y = ev.y
        }
        if ev.kind == APP_RUNNER_EVENT_POINTER_DOWN {
            self.ui.ctx.input.has_pointer = true
            self.ui.ctx.input.pointer_x = ev.x
            self.ui.ctx.input.pointer_y = ev.y
            self.ui.ctx.input.pressed = true
            self.ui.ctx.input.down = true
        }
        if ev.kind == APP_RUNNER_EVENT_POINTER_UP {
            self.ui.ctx.input.has_pointer = true
            self.ui.ctx.input.pointer_x = ev.x
            self.ui.ctx.input.pointer_y = ev.y
            self.ui.ctx.input.released = true
            self.ui.ctx.input.down = false
        }
        if ev.kind == APP_RUNNER_EVENT_POINTER_CANCEL {
            self.ui.ctx.input.cancel = true
            self.ui.ctx.input.down = false
        }
        if ev.kind == APP_RUNNER_EVENT_SCROLL {
            self.ui.ctx.input.scroll = self.ui.ctx.input.scroll + ev.dy
            self.ui.ctx.input.scroll_x = self.ui.ctx.input.scroll_x + ev.dx
            if ev.notches { self.ui.ctx.input.scroll_notches = true }
        }
        if ev.kind == APP_RUNNER_EVENT_KEY_DOWN {
            var already = false
            for var j = 0; j < self.keys_down.len(); j += 1 {
                if self.keys_down[j] == ev.key {
                    already = true
                    break
                }
            }
            if !already {
                self.keys_down.push(ev.key)
                self.ui.ctx.input.push_key(ev.key)
                self.key_holds.push(app_runner_key_hold_t{key: ev.key, next_repeat: now + self.key_repeat_delay})
            } else {
                // Explicit repeat event from the platform: deliver now and
                // restart the simulated repeat timer.
                self.ui.ctx.input.push_key(ev.key)
                for var hi = 0; hi < self.key_holds.len(); hi += 1 {
                    if self.key_holds[hi].key == ev.key {
                        self.key_holds[hi].next_repeat = now + self.key_repeat_interval
                    }
                }
            }
        }
        if ev.kind == APP_RUNNER_EVENT_KEY_UP {
            var write = 0
            for var k = 0; k < self.keys_down.len(); k += 1 {
                if self.keys_down[k] != ev.key {
                    self.keys_down[write] = self.keys_down[k]
                    write += 1
                }
            }
            app_runner_set_ints_len(&self.keys_down, write)
            write = 0
            for var k = 0; k < self.key_holds.len(); k += 1 {
                if self.key_holds[k].key != ev.key {
                    self.key_holds[write] = self.key_holds[k]
                    write += 1
                }
            }
            app_runner_set_holds_len(&self.key_holds, write)
        }
        if ev.kind == APP_RUNNER_EVENT_TEXT {
            if ev.text.len() > 0 { self.ui.ctx.input.push_text(ev.text) }
        }
        if ev.kind == APP_RUNNER_EVENT_SHORTCUT {
            self.ui.ctx.input.push_shortcut(ev.shortcut, ev.is_apple)
            self.ui.ctx.input.command = ev.shortcut.mods.command(ev.is_apple)
            self.ui.ctx.input.shift = ev.shortcut.mods.shift
        }
        if ev.kind == APP_RUNNER_EVENT_MODIFIERS {
            self.ui.ctx.input.shift = ev.shift
            self.ui.ctx.input.command = ev.command
        }
    }
    app_runner_clear_events(&self.events)
}

// Emits held keys again once the repeat delay has elapsed, every repeat
// interval. Repeated keys go into this frame's Input.keys, like key events.
fn app_runner_t.emit_key_repeats(*self, f64 now):void {
    for var i = 0; i < self.key_holds.len(); i += 1 {
        var h = self.key_holds[i]
        if h.next_repeat <= now {
            self.ui.ctx.input.push_key(h.key)
            self.prof_key_repeats += 1
            var next = h.next_repeat + self.key_repeat_interval
            if next <= now { next = now + self.key_repeat_interval }
            self.key_holds[i].next_repeat = next
        }
    }
}

fn app_runner_t.apply_requests(*self, bool quit, bool close_window, bool request_close, bool hide_window, bool focus_window, bool minimize_window, bool hide_only, bool show_window, bool open_window):void {
    if quit {
        self.running = false
        self.window_open = false
        self.window_visible = false
    }
    if close_window {
        self.window_open = false
        self.window_visible = false
    }
    if request_close {
        var agreed = true
        if self.app.has_close { agreed = self.app.close_fn(self.app.state, self.ui.window()) }
        if agreed {
            self.window_open = false
            self.window_visible = false
        }
    }
    if hide_window || hide_only { self.window_visible = false }
    if show_window || open_window {
        self.window_open = true
        self.window_visible = true
        self.window_minimized = false
    }
    if focus_window {
        self.window_open = true
        self.window_visible = true
        self.window_focused = true
        self.window_minimized = false
    }
    if minimize_window {
        self.window_focused = false
        self.window_minimized = true
    }
}

// The default App::update (app.rs): quits once no window is open. An app that keeps running
// without windows quits with AppControl::quit instead.
pub fn app_runner_default_update(ptr<app_runner_control_t> app):void {
    if app.windows_open.len() == 0 { app.quit() }
}

// runner.rs visible: whether each window shows, given each window, the window it is over and
// whether it was hidden: a window over a hidden one hides with it. A parent comes before the
// windows over it, as windows open after their parent.
pub type app_window_entry_t = struct {
    window_t window
    bool has_parent
    window_t parent
    bool hidden
}

pub fn app_window_entry(window_t window, bool has_parent, window_t parent, bool hidden):app_window_entry_t {
    return app_window_entry_t{window: window, has_parent: has_parent, parent: parent, hidden: hidden}
}

pub fn app_runner_visible(vec<app_window_entry_t> windows):vec<bool> {
    var visible = vec<bool>.alloc(&ac.heap, false, 0)
    for var i = 0; i < windows.len(); i += 1 {
        var parent_visible = true
        if windows[i].has_parent {
            for var at = 0; at < windows.len(); at += 1 {
                if windows[at].window.same(windows[i].parent) {
                    // A parent not yet placed (after this window) counts as visible.
                    if at < visible.len() { parent_visible = visible[at] }
                    break
                }
            }
        }
        visible.push(!windows[i].hidden && parent_visible)
    }
    return visible
}

// runner.rs closing: `window` and the windows over it in the order they close, the ones over
// another first, given each window and the window it is over.
pub fn app_runner_closing(vec<app_window_entry_t> windows, window_t window):vec<window_t> {
    var closing = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    closing.push(window)
    for var next = 0; next < closing.len(); next += 1 {
        var parent = closing[next]
        for var i = 0; i < windows.len(); i += 1 {
            if windows[i].has_parent && windows[i].parent.same(parent) { closing.push(windows[i].window) }
        }
    }
    var reversed = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    var j = closing.len() - 1
    for j >= 0 {
        reversed.push(closing[j])
        j -= 1
    }
    closing.deinit()
    return reversed
}

// App::update: runs at startup and whenever the host wakes the app. Default
// App::update quits once no window is open.
pub fn app_runner_t.run_update(*self, bool reopened):void {
    var main = window_main()
    var windows = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    var hidden = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    var minimized = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    if self.window_open {
        windows.push(main)
        if !self.window_visible { hidden.push(main) }
        if self.window_minimized { minimized.push(main) }
    }
    var control = app_runner_control_new(windows, hidden, minimized, reopened)
    if self.app.has_update {
        self.app.update_fn(self.app.state, &control)
    } else {
        app_runner_default_update(&control)
    }
    self.apply_control(control.requests)
    control.requests.deinit()
    windows.deinit()
    hidden.deinit()
    minimized.deinit()
    if !self.window_open && !self.app.has_update { self.running = false }
}

// Runner's handling of Requests, for the main window it drives: quit, then closes, requests to
// close (the app may refuse), shows and hides, focus and minimizing, as in the order Rust applies
// them. Opening the main window shows it.
fn app_runner_t.apply_control(*self, app_requests_t r):void {
    var main = window_main()
    var close = app_window_in(r.close, main)
    var request_close = app_window_in(r.request_close, main)
    var hide = false
    var show = false
    for var i = 0; i < r.show.len(); i += 1 {
        if r.show[i].same(main) {
            if r.show_visible[i] {
                show = true
                hide = false
            } else {
                hide = true
                show = false
            }
        }
    }
    var focus = app_window_in(r.focus, main)
    var minimize = app_window_in(r.minimize, main)
    var open = app_window_in(r.open, main)
    self.apply_requests(r.quit, close, request_close, hide, focus, minimize, hide, show, open)
}

// Runner startup: App::start hook, then the startup update before the first
// frame, as Runner::resumed does.
pub fn app_runner_t.start(*self):void {
    if self.started { return }
    self.started = true
    if self.app.has_start { self.app.start_fn(self.app.state) }
    self.run_update(false)
    if !self.window_open && !self.app.has_update { self.running = false }
}

pub fn app_runner_t.wake(*self):void {
    self.run_update(false)
}

// Applies one normalized platform_native_event_t to the runner: window-level
// events update the headless window state, input events go through
// core/platform_event_map.x into the Context input frame.
pub fn app_runner_t.apply_platform_event(*self, platform_native_event_t ev):bool {
    var kind = ev.kind
    if kind == PLATFORM_NATIVE_EVENT_RESIZE {
        if ev.a > 0 && ev.b > 0 {
            self.width = ev.a as f32
            self.height = ev.b as f32
        }
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_DPI_CHANGED {
        if ev.a > 0 {
            var next_scale = (ev.a as f32) / (96.0 as f32)
            if next_scale > 0.0 as f32 { self.scale = next_scale }
        }
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_CLOSE {
        self.native_request_close = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_DESTROY {
        self.window_open = false
        self.window_visible = false
        self.running = false
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_FOCUS {
        self.window_focused = true
        self.ui.ctx.set_window_focused(true)
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_BLUR {
        self.window_focused = false
        self.ui.ctx.set_window_focused(false)
        app_runner_clear_ints(&self.keys_down)
        app_runner_clear_holds(&self.key_holds)
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_PAINT {
        self.ui.ctx.repaint = true
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_WHEEL || kind == PLATFORM_NATIVE_EVENT_WHEEL_X {
        // Headless there is no surface, so view.rs text_unit falls back to the font size.
        self.wheel.width = self.width
        self.wheel.height = self.height
        var unit = platform_wheel_text_unit_unmeasured(self.ui.theme.font_size)
        self.wheel.char = unit[0]
        self.wheel.line = unit[1]
    }
    // view.rs CursorLeft: Context::pointer_left; CursorMoved: the pointer is in the window again.
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_LEAVE {
        self.ui.ctx.pointer_left()
        return true
    }
    if kind == PLATFORM_NATIVE_EVENT_MOUSE_MOVE { self.ui.ctx.pointer_outside = false }
    return platform_native_apply_event(&self.ui.ctx.input, ev, &self.wheel)
}

// apply_platform_event for an event that arrived at `now` (Instant::now() in view.rs), which a
// wheel's scroll_at and its gesture phases read.
pub fn app_runner_t.apply_platform_event_at(*self, platform_native_event_t ev, f64 now):bool {
    self.wheel.now = now
    return self.apply_platform_event(ev)
}

// Context::pass: one build and layout pass of the frame begin_frame started.
pub fn app_runner_t.run_pass(*self):void {
    self.ui.ctx.damage_clear_opaque()
    self.prof_passes += 1
    var phase_start = 0 as u64
    if self.profiling { phase_start = context_profile_now_ns() }
    self.ui.ctx.begin_pass()
    self.ui.ctx.pass_size(self.width, self.height)
    // Ui::scale_factor reads the scale the frame is drawn at (Renderer::scale).
    self.ui.ctx.set_layout_scale(self.scale)
    self.ui.ctx.begin_build()
    self.ui.begin_build(self.width, self.height)
    self.ui.frame_requests = &self.frame_requests
    if self.app.has_ui { self.app.ui_fn(self.app.state, &self.ui, &self.frame_requests) }
    // Ui::new(..).toasts(), after the app's build (context.rs frame).
    self.ui.toasts()
    self.ui.frame_requests = null
    self.last_build_ok = self.ui.end_build()
    self.ui.ctx.end_build()
    if self.profiling {
        var build_end = context_profile_now_ns()
        if build_end >= phase_start { self.prof_build_ns += build_end - phase_start }
        phase_start = build_end
    }
    if self.last_build_ok {
        // Scroll states are created/updated before publish's retain pass, then
        // their wheel hit rects are added after Ui publishes its layout.
        for var si = 0; si < self.scroll_areas.len(); si += 1 {
            var sa = self.scroll_areas[si]
            self.ui.ctx.layout_scroll(sa.id, sa.viewport, sa.extent, sa.rect, sa.rect, sa.horizontal)
        }
        self.last_build_ok = self.ui.layout_and_publish(self.scale)
        if self.last_build_ok {
            self.sync_layout_meta()
            self.ui.ctx.compute_press_through_decorations()
            self.ui.ctx.apply_reveal()
            self.ui.ui_text_input_after_layout()
        }
        for var si = 0; si < self.scroll_areas.len(); si += 1 {
            var sa2 = self.scroll_areas[si]
            self.ui.ctx.add_scroll_hit(sa2.id, sa2.rect, 0, sa2.horizontal)
        }
    }
    if self.profiling {
        var layout_end = context_profile_now_ns()
        if layout_end >= phase_start { self.prof_layout_ns += layout_end - phase_start }
    }
    self.ui.ctx.end_pass()
}

// Tells the context where the layout is.
fn app_runner_t.lend_layout(*self):void {
    self.ui.ctx.laid_out = &self.ui.tree
    self.ui.ctx.laid_out_clips = &self.ui.layout_clips
}

// Mirrors ui_core's laid-out tree/clips/scroll-area mapping into context_core
// for CPUI focus reachability and reveal planning.
fn app_runner_t.sync_layout_meta(*self):void {
    var n = self.ui.tree.nodes.len()
    var there = self.ui.same_places && self.ui.ctx.layout_nodes.len() == n
    if there {
        self.ui.ctx.clear_scroll_nodes()
    } else {
        self.ui.ctx.clear_layout_meta()
        self.lend_layout()
    }
    var s_len = self.ui.scroll_areas.len()
    for var si = 0; si < s_len; si += 1 {
        var a = &self.ui.scroll_areas[si]
        self.ui.ctx.set_scroll_node(a.node, a.horizontal, a.id)
    }
    // A table header follows its rows across: to reveal what is in it, its rows' across area
    // scrolls (focus.rs: the followers of a node).
    for var si = 0; si < self.ui.followers.len(); si += 1 {
        var f = &self.ui.followers[si]
        self.ui.ctx.set_scroll_node(f.node, true, context_across(f.id))
    }
    var w_len = self.ui.widgets.len()
    if w_len > 0 {
        if self.ui.ctx.layout_widgets.len() == 0 {
            var w_dst = frame_vec_overwrite(&self.ui.ctx.layout_widgets, w_len)
            libc.memmove(w_dst, &self.ui.widgets[0] as anyptr, (w_len * @sizeof(focusable_t)) as u64)
        } else {
            for var wi = 0; wi < w_len; wi += 1 {
                var w = &self.ui.widgets[wi]
                self.ui.ctx.add_widget_node(w.id, w.node)
            }
        }
    }
    self.ui.ctx.set_layout_scale(self.scale)
}

// Draws one headless frame: Context::begin, up to MAX_PASSES build/layout
// passes while unsettled, Context::end_frame, finish_output and mapping to the
// standard FrameOutput value.
pub fn app_runner_t.begin_frame(*self, f64 now):void {
    // A runner that was returned or copied since its last frame has it at another place.
    if self.ui.ctx.laid_out != null { self.lend_layout() }
    self.frame_requests = app_runner_requests_t{}
    if self.native_request_close {
        self.frame_requests.request_close = true
        self.native_request_close = false
    }
    self.process_events(now)
    self.emit_key_repeats(now)
    // Context::run_passes: input that has to follow a key's effect waits for a later pass.
    self.ui.ctx.input.hold_later()
    // Context::theme: scroll motion follows the theme's motion and its scroll effect.
    self.ui.ctx.scroll_motion = self.ui.ctx.settings.theme.motion_enabled(MOTION_EFFECT_SCROLL)
    self.ui.ctx.begin_frame(now)
    // Context::fade_theme moved the app's theme on: run_pass's begin_build gives it to the Ui.
    self.ui.ctx.drag_begin(self.width, self.height)
}

pub fn app_runner_t.finish_frame(*self):frame_output_t {
    return self.finish_rendered_frame(self.last_build_ok, 0.0 as f32)
}

fn app_runner_t.finish_rendered_frame(*self, bool drawn, f32 damaged):frame_output_t {
    var cout = self.ui.ctx.finish_output()
    var out = frame_output_new()
    out.drawn = drawn
    out.damaged = damaged
    out.cursor = self.ui.ctx.cursor
    // Over whatever it passes, a drag shows the closed hand.
    if self.ui.ctx.drags.has_drag && !self.ui.ctx.drags.drag.dropped { out.cursor = CURSOR_GRABBING }
    if self.ui.ctx.drags.has_drag_out {
        out.has_drag_out = true
        out.drag_out = self.ui.ctx.drags.drag_out
        self.ui.ctx.drags.has_drag_out = false
        self.ui.ctx.drags.drag_out = drag_out_none()
    }
    var repaint = cout.repaint
    out.repaint = repaint
    var has_clipboard = cout.has_clipboard
    out.has_clipboard = has_clipboard
    out.clipboard = cout.clipboard
    var has_clipboard_image = cout.has_clipboard_image
    out.has_clipboard_image = has_clipboard_image
    out.clipboard_image = cout.clipboard_image
    // finish_output: the input method is on while an editable input has the focus.
    out.ime = self.ui.ctx.text_inputs.ime_set
    out.ime_restart = self.ui.ctx.ime_restarts()
    if out.ime_restart { out.repaint = true }
    out.has_ime_area = self.ui.ctx.text_inputs.ime_area_set
    out.ime_area = self.ui.ctx.text_inputs.ime_area
    var has_wake = cout.has_wake
    if self.frame_requests.has_wake {
        if !has_wake || self.frame_requests.wake_at < cout.wake { cout.wake = self.frame_requests.wake_at }
        has_wake = true
    }
    out.has_wake = has_wake
    if has_wake { out.wake = cout.wake }
    out.drag_window = cout.drag_window
    out.title_bar_double_click = cout.title_bar_double_click
    out.has_window_menu = cout.has_window_menu
    out.window_menu_x = cout.window_menu_x
    out.window_menu_y = cout.window_menu_y
    out.quit = self.frame_requests.quit
    out.close_window = self.frame_requests.close_window
    out.request_close = self.frame_requests.request_close
    out.hide_window = self.frame_requests.hide_window
    out.focus_window = self.frame_requests.focus_window
    out.minimize_window = self.frame_requests.minimize_window
    self.ui.ctx.window_requests.take_into(&out)
    self.ui.ctx.window_state.take_into(&out)
    if self.app.has_finish { self.app.finish_fn(self.app.state, &out) }
    if !self.managed {
        self.apply_requests(self.frame_requests.quit, self.frame_requests.close_window, self.frame_requests.request_close, self.frame_requests.hide_window, self.frame_requests.focus_window, self.frame_requests.minimize_window, false, false, false)
    }
    self.has_output = true
    return out
}

pub fn app_runner_t.run_frame(*self, f64 now):frame_output_t {
    return self.run_frame_with_source(now, null, paint_text_source_none())
}

pub fn app_runner_t.run_frame_with_source(*self, f64 now, ptr<render.renderer_software_t> target, paint_text_source_t source):frame_output_t {
    return self.run_frame_on_target(now, target, &source, false, platform_native_handle_none())
}

fn app_runner_t.run_frame_on_target(*self, f64 now, ptr<render.renderer_software_t> target, ptr<paint_text_source_t> source, bool present, platform_native_handle_t handle):frame_output_t {
    if !self.running || !self.window_open || !self.window_visible {
        return frame_output_new()
    }
    if target != null {
        if target.width <= 0 || target.height <= 0 || target.state.scale <= 0.0 { return frame_output_new() }
        // Context::draw: sync_zoom gives the renderer the zoom and takes its scale and size.
        self.sync_zoom(target)
        self.ui.window_scale = self.scale
        if source.has_system { self.ui.set_measure_system(source.system) }
    }
    frame_pace_begin()
    // Context::native: the system window, while its frame is drawn.
    self.ui.ctx.set_native_window(true, handle)
    var frame_start = 0 as u64
    var begin_start = 0 as u64
    if self.profiling {
        frame_start = context_profile_now_ns()
        begin_start = frame_start
    }
    self.prof_frames += 1
    // Context::draw: what moves focus this frame says how, unless the frame says otherwise.
    self.ui.ctx.inspection.focus_via = FOCUS_VIA_OTHER
    var timing = self.ui.ctx.inspection.timing
    var t_start = 0 as u64
    if timing { t_start = context_profile_now_ns() }
    self.begin_frame(now)
    var t_input = 0 as u64
    if timing { t_input = context_profile_now_ns() }
    if self.profiling {
        var begin_end = context_profile_now_ns()
        if begin_end >= begin_start { self.prof_begin_ns += begin_end - begin_start }
    }
    self.passes_last_frame = 0
    self.run_pass()
    self.passes_last_frame = 1
    var more = self.ui.ctx.needs_pass()
    var continues = true
    for continues && more && self.passes_last_frame < CONTEXT_MAX_PASSES {
        // Later passes consume this pass's input events, recompute hover and
        // start with settle/relayout cleared (Context::resume).
        self.ui.ctx.input.end_frame()
        self.ui.ctx.resume()
        self.ui.ctx.release_held()
        self.ui.ctx.apply_access_between_passes()
        self.sync_zoom(target)
        self.run_pass()
        self.passes_last_frame += 1
        more = self.ui.ctx.needs_pass()
        if self.passes_last_frame >= CONTEXT_MAX_PASSES { continues = false }
    }
    if self.sync_zoom(target) { self.ui.ctx.repaint = true }
    var finish_start = 0 as u64
    if self.profiling { finish_start = context_profile_now_ns() }
    self.ui.ctx.end_frame()
    self.ui.ctx.record_focus_change()
    var t_layout = 0 as u64
    if timing { t_layout = context_profile_now_ns() }
    // Context::draw reads the clock again before painting: a build that turned timing off leaves
    // this frame untimed.
    timing = timing && self.ui.ctx.inspection.timing
    self.ui.ctx.inspection.declared = 0
    var drawn = self.last_build_ok
    var damaged = 0.0 as f32
    if target != null && self.last_build_ok {
        self.ui.ctx.sync_renderer(&target.state, self.ui.theme.background)
        var painted = paint_runner_frame(target, self, source, present && PLATFORM_NATIVE_LENDS, handle)
        drawn = painted[0]
        damaged = painted[1]
        if present && !target.last_skipped {
            if !PLATFORM_NATIVE_LENDS { drawn = platform_native_surface_present_bgra(handle, &target.pixels[0] as anyptr, target.width, target.height) }
            if !drawn {
                target.state.invalidate()
                self.ui.ctx.repaint = true
            }
        }
        if drawn { self.ui.ctx.keep_paints(&self.ui, self.width, self.height, self.scale) }
    }
    if timing {
        var t_end = context_profile_now_ns()
        // Context::draw: layout runs until the hints and damage are declared, paint from there.
        var t_mid = t_layout
        if self.ui.ctx.inspection.declared > t_layout { t_mid = self.ui.ctx.inspection.declared }
        self.ui.ctx.record_frame_timing(frame_timing_t{
            input: ((t_input - t_start) as f64) / 1000000000.0,
            layout: ((t_mid - t_input) as f64) / 1000000000.0,
            paint: ((t_end - t_mid) as f64) / 1000000000.0,
            total: ((t_end - t_start) as f64) / 1000000000.0,
        })
    }
    self.ui.ctx.inspection.inspected = self.ui.ctx.inspection.inspect
    self.ui.ctx.set_native_window(false, platform_native_handle_none())
    var out = self.finish_rendered_frame(drawn, damaged)
    if self.profiling {
        var finish_end = context_profile_now_ns()
        if finish_end >= finish_start { self.prof_finish_ns += finish_end - finish_start }
        if finish_end >= frame_start { self.prof_frame_ns += finish_end - frame_start }
    }
    frame_pace_end()
    return out
}

// Starts the app and runs up to max_frames while requested repaint/wake work
// remains. Time advances by the wake time when given, otherwise by step.
pub fn app_runner_t.run_headless(*self, f64 start_time, f64 step, int max_frames):int {
    if !self.started { self.start() }
    var frames = 0
    var now = start_time
    var keep_going = true
    for keep_going && frames < max_frames && self.running && self.window_open && self.window_visible {
        var out = self.run_frame(now)
        frames += 1
        var work = out.repaint
        if out.has_wake { work = true }
        var quit_now = out.quit
        if quit_now { keep_going = false }
        if !self.running || !self.window_open || !self.window_visible { keep_going = false }
        if work {
            var next = now + step
            if out.has_wake {
                if out.wake > now { next = out.wake }
            }
            now = next
        } else {
            keep_going = false
        }
    }
    return frames
}

pub fn app_runner_t.deinit(*self):void {
    self.ui.deinit()
    self.events.deinit()
    self.keys_down.deinit()
    self.key_holds.deinit()
    self.scroll_areas.deinit()
}
