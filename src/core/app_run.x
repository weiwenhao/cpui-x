mod core

import allocator as ac
import libc
import cpui.src.font.{font_catalog_t, font_set_default, font_set_t, font_system_t}
import cpui.src.render

// Port of crates/cpui/src/app/runner.rs (Runner) and app.rs run / run_in_background: the
// application's windows and its event loop. Each window is a view (app_runner_native_t, View in
// Rust) with its own interface state; the app, the fonts, the style (themes, appearance, locale,
// text size, zoom) and the keymap are shared. The main window stays first until closed. Events
// from the system carry their window (platform_native_event_t.window) and go to its view; a view
// draws when a frame was asked for (View::redraw) or its wake time comes (View::poll).

pub type app_windows_t = struct {
    app_runner_app_t app
    // Runner::views: the main window first until closed.
    vec<ptr<app_runner_native_t>> views
    // The keys of `views`, for App::update, and the keys of the hidden ones.
    vec<window_t> windows
    vec<window_t> hidden
    // App::update ran at startup.
    bool started
    // ActiveEventLoop::exit: the loop ends.
    bool exiting
    // An event taken from the system and left for the next turn (pump).
    platform_native_event_t held
    // When the loop goes on if nothing ends its wait before.
    f64 wait_until
    // Whether system windows may be put on the screen: false for headless runs, which go on as
    // if they were shown.
    bool show_allowed
    // Runner::fonts: the options' fonts, which every window's renderer shares.
    font_set_t fonts
    // Those fonts once loaded, as the last window that closed had them, for one that opens while no other is open.
    bool has_loaded
    font_catalog_t font_catalog
    font_system_t font_system
    // Runner::style: shared by all windows; a change in one is synced to the others.
    theme_t style_light
    theme_t style_dark
    int style_appearance
    locale_t style_locale
    text_scale_t style_text_scale
    f32 style_zoom
    // Runner::keymap: synced like the style.
    action_keymap_t keymap
}

// Runner::new: windows and renderers are created once the loop runs (resumed). Without `main`,
// `options` only give the settings all windows share.
pub fn app_windows_new(options_t options, app_runner_app_t app, bool main, bool show_allowed):app_windows_t {
    // Before any window, which takes the process's identity on Windows.
    if options.has_app_id { platform_native_set_app_id(options.app_id) }
    var r = app_windows_t{
        app: app,
        views: vec<ptr<app_runner_native_t>>.alloc(&ac.heap, null, 0),
        windows: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        hidden: vec<window_t>.alloc(&ac.heap, window_t{}, 0),
        show_allowed: show_allowed,
        fonts: options.fonts,
        style_light: options.theme_light,
        style_dark: options.theme_dark,
        style_appearance: options.appearance_kind,
        style_locale: options.locale,
        style_text_scale: options.scale,
        style_zoom: options.zoom,
        keymap: options.keymap.clone(),
    }
    if main { r.views.push(r.view_new(window_main(), options)) }
    r.sync_windows()
    return r
}

// View::new and Runner::create: the window's view, its context taking the shared style and
// keymap, its window created hidden with the options' attributes and over `parent` if that is
// open. Later renderers share the first one's fonts (Renderer::with_font_system).
fn app_windows_t.view_new(*self, window_t key, options_t options):ptr<app_runner_native_t> {
    var first = self.first_with_window()
    var opts = options
    opts.fonts = self.fonts
    if first != null || self.has_loaded { opts.fonts = font_set_default() }
    var nat = app_runner_native_new_options(self.app, opts, self.show_allowed)
    nat.key = key
    nat.runner.managed = true
    nat.runner.started = true
    if first != null {
        nat.font_catalog = first.font_catalog
        nat.font_system = first.font_system
    } else if self.has_loaded {
        nat.font_catalog = self.font_catalog
        nat.font_system = self.font_system
    }
    var ctx = &nat.runner.ui.ctx
    ctx.set_themes(self.style_light, self.style_dark)
    ctx.set_appearance(self.style_appearance)
    ctx.set_locale(self.style_locale)
    ctx.set_text_scale(self.style_text_scale)
    ctx.set_zoom(self.style_zoom)
    nat.appearance = self.style_appearance
    ctx.actions.keymap.bindings.deinit()
    ctx.actions.keymap = self.keymap.clone()
    return nat
}

fn app_windows_t.first_with_window(*self):ptr<app_runner_native_t> {
    for var i = 0; i < self.views.len(); i += 1 {
        if self.views[i].has_window { return self.views[i] }
    }
    return null
}

// Runner::find: the view of the system window `id`.
pub fn app_windows_t.find(*self, u64 id):int {
    if id == 0 { return -1 }
    for var i = 0; i < self.views.len(); i += 1 {
        if self.views[i].has_window && self.views[i].handle.id == id { return i }
    }
    return -1
}

// Runner::index: where `window` is in `views`, if open (-1 if not).
pub fn app_windows_t.index(*self, window_t window):int {
    for var i = 0; i < self.views.len(); i += 1 {
        if self.views[i].key.same(window) { return i }
    }
    return -1
}

// Vec::remove: the view at `at` leaves `views`, the others keeping their order, and is freed. The fonts are shared with
// the other windows.
fn app_windows_t.drop_view(*self, int at):void {
    var view = self.views[at]
    var rest = vec<ptr<app_runner_native_t>>.alloc(&ac.heap, null, 0)
    for var i = 0; i < self.views.len(); i += 1 {
        if i != at { rest.push(self.views[i]) }
    }
    self.views.deinit()
    self.views = rest
    self.has_loaded = true
    self.font_catalog = view.font_catalog
    self.font_system = view.font_system
    view.runner.deinit()
    view.renderer.deinit()
    view.badge.deinit()
    libc.free(view as anyptr)
}

// View::redraw: asks for a frame of the window.
pub fn app_runner_native_t.ask_redraw(*self):void {
    self.redraw = true
    if self.has_window { platform_native_window_invalidate(self.handle) }
}

// View::set_ticking: whether the window draws with every refresh of the screen.
fn app_runner_native_t.set_ticking(*self, bool ticking):void {
    if self.ticking == ticking { return }
    self.ticking = ticking
    if self.has_window { platform_native_window_set_animating(self.handle, ticking) }
}

// Time between frames where only the refresh rate is known (view.rs frame_interval): it is 0 where it is not, and Windows says 0
// or 1 for the default of the hardware. 60 below 20.
fn app_runner_native_t.frame_interval(*self):f64 {
    f64 rate = 0.0
    if self.has_window { rate = platform_native_window_refresh_rate(self.handle) }
    if rate < 20.0 { rate = 60.0 }
    return 1.0 / rate
}

pub fn app_windows_t.redraw_all(*self):void {
    for var i = 0; i < self.views.len(); i += 1 {
        self.views[i].ask_redraw()
    }
}

// Runner::sync_windows: every view knows its key and the windows open.
fn app_windows_t.sync_windows(*self):void {
    frame_vec_clear(&self.windows)
    for var i = 0; i < self.views.len(); i += 1 {
        self.windows.push(self.views[i].key)
    }
    for var i = 0; i < self.views.len(); i += 1 {
        self.views[i].runner.ui.ctx.set_windows(self.views[i].key, self.windows)
    }
}

// Runner::update: runs App::update, then carries out what it asked for.
pub fn app_windows_t.update(*self, bool reopened):void {
    frame_vec_clear(&self.hidden)
    var minimized = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    for var i = 0; i < self.views.len(); i += 1 {
        var v = self.views[i]
        if !v.runner.window_visible { self.hidden.push(v.key) }
        if v.has_window && platform_native_window_is_minimized(v.handle) { minimized.push(v.key) }
    }
    var control = app_runner_control_new(self.windows, self.hidden, minimized, reopened)
    var open = self.views.len()
    if self.app.has_update {
        self.app.update_fn(self.app.state, &control)
    } else {
        app_runner_default_update(&control)
    }
    minimized.deinit()
    self.apply(control.requests)
    control.requests.deinit()
    // Again after it closed windows, as after one closes from its own frame: by default this is
    // where the application quits once none is open. Only while fewer are, so it ends.
    if self.views.len() < open && !self.exiting { self.update(false) }
}

// Runner::apply: carries out what a frame or App::update asked for. Returns whether a window
// closed.
pub fn app_windows_t.apply(*self, app_requests_t requests):bool {
    if requests.quit {
        self.exiting = true
        return false
    }
    for var i = 0; i < requests.open.len(); i += 1 {
        self.open(requests.open[i], requests.open_options[i])
    }
    var closed = false
    for var i = 0; i < requests.close.len(); i += 1 {
        var at = self.index(requests.close[i])
        if at >= 0 {
            self.remove(at)
            closed = true
        }
    }
    for var i = 0; i < requests.request_close.len(); i += 1 {
        var at = self.index(requests.request_close[i])
        if at >= 0 && self.close_if_agreed(at) { closed = true }
    }
    if requests.show.len() > 0 {
        for var i = 0; i < requests.show.len(); i += 1 {
            var at = self.index(requests.show[i])
            if at >= 0 {
                var view = self.views[at]
                var show = requests.show_visible[i]
                // A window not yet shown stays hidden until it is, everywhere (platform::can_hide
                // holds on the desktop).
                view.hidden = !show
            }
        }
        self.sync_visible()
    }
    for var i = 0; i < requests.minimize.len(); i += 1 {
        // Minimizing a window not on screen would put it there on Windows.
        var at = self.index(requests.minimize[i])
        if at >= 0 {
            var view = self.views[at]
            if view.runner.window_visible && view.shown && view.has_window { platform_minimize(view.handle) }
        }
    }
    for var i = 0; i < requests.focus.len(); i += 1 {
        self.focus(requests.focus[i], true)
    }
    return closed
}

// Runner::focus: brings an open window to the front, showing it if hidden. Without `keyboard`,
// one opened without taking the keyboard comes back without taking it.
pub fn app_windows_t.focus(*self, window_t key, bool keyboard):void {
    var at = self.index(key)
    if at < 0 { return }
    if self.views[at].hidden {
        self.views[at].hidden = false
        self.sync_visible()
    }
    at = self.index(key)
    if at < 0 { return }
    var view = self.views[at]
    var take = keyboard || view.options.focused
    if !view.shown {
        // Shown with its next frame.
        if take && view.runner.window_visible { view.focus_on_show = true }
        return
    }
    if !view.has_window { return }
    if take {
        if view.show_allowed { platform_focus_window(view.handle) }
    } else {
        platform_native_window_set_minimized(view.handle, false)
    }
}

// platform::focus_window on macOS: restored if minimized, the application activated (a window
// comes forward only in the active application), then the window made key and brought forward.
fn platform_focus_window(platform_native_handle_t h):void {
    platform_native_window_set_minimized(h, false)
    platform_native_window_show_focused(h, true)
}

// Each window and the window it is over, with whether the app hid it.
fn app_windows_t.entries(*self):vec<app_window_entry_t> {
    var out = vec<app_window_entry_t>.alloc(&ac.heap, app_window_entry_t{}, 0)
    for var i = 0; i < self.views.len(); i += 1 {
        var v = self.views[i]
        out.push(app_window_entry_t{window: v.key, has_parent: v.has_parent, parent: v.parent, hidden: v.hidden})
    }
    return out
}

// The window at `index` and those over it, in the order they close.
fn app_windows_t.closing(*self, int index):vec<window_t> {
    var entries = self.entries()
    defer entries.deinit()
    return app_runner_closing(entries, self.views[index].key)
}

// Runner::sync_visible: shows the windows that are no longer hidden, nor over a hidden one, and
// hides those that now are: the windows over another after it as they show, and before it as
// they hide.
pub fn app_windows_t.sync_visible(*self):void {
    var entries = self.entries()
    var visible = app_runner_visible(entries)
    entries.deinit()
    var i = self.views.len() - 1
    for i >= 0 {
        var v = self.views[i]
        if v.runner.window_visible && !visible[i] { v.view_hide() }
        i -= 1
    }
    var showing = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
    defer {
        visible.deinit()
        showing.deinit()
    }
    i = 0
    for i < self.views.len() {
        if !self.views[i].runner.window_visible && visible[i] { showing.push(self.views[i].key) }
        i += 1
    }
    i = 0
    for i < showing.len() {
        var at = self.index(showing[i])
        if at >= 0 {
            self.views[at].view_unhide()
            self.draw_first(at)
        }
        i += 1
    }
}

// View::hide: hides the window, which keeps its interface state and draws nothing until shown
// again.
pub fn app_runner_native_t.view_hide(*self):void {
    self.runner.window_visible = false
    self.held = false
    self.focus_on_show = false
    // Shown again where the pointer then is, with no press carried over.
    self.runner.ui.ctx.input.has_pointer = false
    self.runner.ui.ctx.set_window_focused(false)
    if !self.has_window { return }
    self.set_occluded(true)
    if self.shown {
        self.shown = false
        // platform::hide_window: a child window leaves its parent first, which would otherwise
        // show it again with itself; show adds it back.
        platform_native_window_remove_from_parent(self.handle)
        if self.show_allowed { platform_native_window_hide(self.handle) }
        self.window_visible = false
    }
}

// View::unhide: makes a hidden window draw again, from scratch, to show with its next frame.
pub fn app_runner_native_t.view_unhide(*self):void {
    self.runner.window_visible = true
    if self.has_window {
        self.set_occluded(false)
        self.renderer.state.invalidate()
    }
}

// Renderer::set_occluded: an invisible window releases what its frames grew, and its displayed
// buffer may be purged; its next frame draws everything when that content is gone.
pub fn app_runner_native_t.set_occluded(*self, bool occluded):void {
    self.renderer.set_occluded(occluded)
    if self.has_window && platform_native_present_set_occluded(self.handle, occluded) {
        self.renderer.state.stale = true
    }
}

// View::poll: runs due timed work and returns the next wake time: idle presentation buffers are
// released without waiting for a frame; a hidden window needs no timer to draw.
pub fn app_runner_native_t.poll(*self, f64 now):(bool, f64) {
    var has = false
    f64 wake = 0.0
    if !self.runner.window_visible { self.set_ticking(false) }
    // Called again with every refresh.
    var clocked = self.ticking && self.has_window && platform_native_window_has_frame_clock(self.handle)
    if self.has_window {
        var at = platform_native_present_purgeable_at(self.handle)
        var clock = (monotonic_now_ns() as f64) / 1000000000.0
        if at[0] && clock >= at[1] {
            self.renderer.release_scratch()
            platform_native_present_make_idle_purgeable(self.handle)
            // Those still on the screen are tried again.
            at = platform_native_present_purgeable_at(self.handle)
        }
        if at[0] && !clocked {
            has = true
            wake = now + (at[1] - clock)
        }
    }
    if !self.runner.window_visible { return (has, wake) }
    if self.ticking && !clocked {
        if self.due == 0.0 {
            self.due = self.last_frame + self.frame_interval()
            // After an idle spell no refresh was missed.
            if self.due < now { self.due = now }
        }
        if now >= self.due {
            self.ask_redraw()
        } else if !has || self.due < wake {
            has = true
            wake = self.due
        }
    }
    if self.has_scheduled_wake {
        if now >= self.scheduled_wake_at {
            self.ask_redraw()
        } else if !has || self.scheduled_wake_at < wake {
            has = true
            wake = self.scheduled_wake_at
        }
    }
    return (has, wake)
}

// Runner::draw_first: draws a window's first frame, which shows it (DRAW_ON_CREATE on macOS and
// Windows).
fn app_windows_t.draw_first(*self, int index):void {
    self.frame(index, 0.0, false)
}

// Runner::create's part after the window is made: over its parent, shown with it, drawn once
// visible.
fn app_windows_t.create(*self, int index):void {
    var view = self.views[index]
    var key = view.key
    var parent = -1
    if view.options.has_parent {
        var pkey = window_t{id: view.options.parent_id}
        if !pkey.same(key) { parent = self.index(pkey) }
    }
    if parent >= 0 && self.views[parent].has_window {
        var p = self.views[parent]
        view.has_parent = true
        view.parent = p.key
        view.parent_handle = p.handle
        // platform::parent_attributes: it minimizes with its parent.
        if view.has_window { platform_native_window_without_minimize(view.handle) }
        // A window opened over a hidden one shows with it.
        if !p.runner.window_visible { view.runner.window_visible = false }
    }
    if !view.has_window { return }
    if !view.runner.window_visible {
        // Drawn once shown.
        view.set_occluded(true)
        return
    }
    self.draw_first(index)
}

// Runner::frame: draws a frame of a window, then handles its requests that affect other windows
// or the app.
pub fn app_windows_t.frame(*self, int index, f64 now, bool app_frame):void {
    if index < 0 || index >= self.views.len() { return }
    if now == 0.0 { now = (monotonic_now_ns() as f64) / 1000000000.0 }
    var view = self.views[index]
    var key = view.key
    // A window over another shows once that one has, where it was placed.
    var parent_shown = true
    if view.has_parent {
        var p = self.index(view.parent)
        parent_shown = p >= 0 && self.views[p].shown
    }
    var was_shown = view.shown
    // View::frame: none while minimized or invisible.
    if !view.runner.window_visible || (view.has_window && view.shown && platform_native_window_is_minimized(view.handle)) {
        view.redraw = false
        view.set_ticking(false)
        return
    }
    // Counted from when the frame was due, so as not to drift. An earlier frame or a missed one starts anew.
    var on_time = view.due > 0.0 && now >= view.due && now - view.due < view.due - view.last_frame
    view.last_frame = now
    if on_time { view.last_frame = view.due }
    view.due = 0.0
    view.parent_waiting = !parent_shown
    var out = view.frame_step(now)
    if view.has_window { view.apply_frame_output(&out) }
    var shown = !was_shown && view.shown
    // The style and keymap are shared: a change in one window is synced to the others.
    var ctx = &view.runner.ui.ctx
    var touched = view.touched
    view.touched = false
    if !ctx.actions.keymap.eq(&self.keymap) {
        self.keymap.bindings.deinit()
        self.keymap = ctx.actions.keymap.clone()
        for var k = 0; k < self.views.len(); k += 1 {
            if k != index {
                var other = &self.views[k].runner.ui.ctx
                other.actions.keymap.bindings.deinit()
                other.actions.keymap = self.keymap.clone()
            }
        }
        self.redraw_all()
    }
    var light = ctx.settings.light
    var dark = ctx.settings.dark
    var appearance = ctx.appearance()
    var locale = ctx.locale()
    var scale = ctx.text_scale()
    var zoom = ctx.zoom()
    var same = light.eq(self.style_light) && dark.eq(self.style_dark) && appearance == self.style_appearance && locale.eq(self.style_locale) && scale.kind == self.style_text_scale.kind && scale.value == self.style_text_scale.value && zoom == self.style_zoom
    if !same {
        self.style_light = light
        self.style_dark = dark
        self.style_appearance = appearance
        self.style_locale = locale
        self.style_text_scale = scale
        self.style_zoom = zoom
        for var k = 0; k < self.views.len(); k += 1 {
            var other = &self.views[k].runner.ui.ctx
            var prev_zoom = other.zoom()
            other.set_themes(light, dark)
            other.set_appearance(appearance)
            other.set_locale(locale)
            other.set_text_scale(scale)
            other.set_zoom(zoom)
            if other.zoom() != prev_zoom {
                // View::rescale_pointer: the logical pointer stays over the same pixel.
                var ratio = prev_zoom / other.zoom()
                other.input.pointer_x = other.input.pointer_x * ratio
                other.input.pointer_y = other.input.pointer_y * ratio
            }
        }
        self.redraw_all()
    }
    // Input may have changed app state that other windows show.
    if touched {
        for var k = 0; k < self.views.len(); k += 1 {
            if k != index { self.views[k].ask_redraw() }
        }
    }
    var requests = app_requests_new()
    if out.open_windows.len() > 0 {
        for var w = 0; w < out.open_windows.len(); w += 1 {
            requests.open.push(out.open_windows[w].window)
            requests.open_options.push(out.open_windows[w].options)
        }
        out.open_windows.deinit()
        view.runner.last_output.open_windows = vec<window_open_t>.alloc(&ac.heap, window_open_t{}, 0)
    }
    if out.close_window { requests.close.push(key) }
    if out.request_close { requests.request_close.push(key) }
    if out.hide_window {
        requests.show.push(key)
        requests.show_visible.push(false)
    }
    requests.quit = out.quit
    var closed = self.apply(requests)
    requests.deinit()
    if closed { self.update(false) }
    // A frame that asks for another (repaint) is followed by one when the screen can show it.
    var at = self.index(key)
    if at >= 0 { self.views[at].set_ticking(out.repaint) }
    // A first frame that resized the window shows it with the next, drawn at that size.
    if parent_shown && at >= 0 && self.views[at].held { self.frame(at, now, false) }
    // The windows over it that waited for it show now.
    if shown {
        var waiting = vec<window_t>.alloc(&ac.heap, window_t{}, 0)
        for var k = 0; k < self.views.len(); k += 1 {
            var v = self.views[k]
            if v.runner.window_visible && !v.shown && v.has_parent && v.parent.same(key) { waiting.push(v.key) }
        }
        for var k = 0; k < waiting.len(); k += 1 {
            var wi = self.index(waiting[k])
            if wi >= 0 { self.draw_first(wi) }
        }
        waiting.deinit()
    }
}

// Runner::open: opens a window, or raises it if already open, showing it if hidden.
pub fn app_windows_t.open(*self, window_t key, options_t options):void {
    if self.index(key) >= 0 {
        self.focus(key, false)
        return
    }
    self.views.push(self.view_new(key, options))
    self.sync_windows()
    var index = self.views.len() - 1
    if !self.views[index].has_window && platform_native_available() {
        // cannot open the window
        self.views[index].close_native_window()
        self.drop_view(index)
        self.sync_windows()
    } else {
        self.create(index)
    }
    self.redraw_all()
}

// Runner::quit_requested: asks each window in turn, as closing it would, and exits if all agree.
// One that refuses keeps the application, and the windows asked before it, open.
pub fn app_windows_t.quit_requested(*self):void {
    for var i = 0; i < self.views.len(); i += 1 {
        if !self.close_requested(self.views[i].key) {
            self.views[i].ask_redraw()
            return
        }
    }
    self.exiting = true
}

fn app_windows_t.close_requested(*self, window_t window):bool {
    if !self.app.has_close { return true }
    return self.app.close_fn(self.app.state, window)
}

// Runner::close_if_agreed: closes a window, and the windows over it, if App::close_requested
// agrees for each, those asked first; returns whether they closed.
pub fn app_windows_t.close_if_agreed(*self, int index):bool {
    var closing = self.closing(index)
    defer closing.deinit()
    var agreed = true
    for var i = 0; i < closing.len() && agreed; i += 1 {
        if !self.close_requested(closing[i]) { agreed = false }
    }
    if agreed {
        self.remove(index)
        return true
    }
    self.views[index].ask_redraw()
    return false
}

// Runner::remove: closes a window and the windows over it, those first, freeing their windows
// and renderers.
pub fn app_windows_t.remove(*self, int index):void {
    var closing = self.closing(index)
    defer closing.deinit()
    for var i = 0; i < closing.len(); i += 1 {
        var at = self.index(closing[i])
        if at >= 0 {
            var view = self.views[at]
            if view.has_window {
                // platform::ime_close: a composition is dropped with the window.
                platform_native_set_ime(view.handle, false, false, render.rect_new(0.0, 0.0, 0.0, 0.0))
                if self.held.window == view.handle.id { self.held = platform_native_event_t{} }
                view.close_native_window()
            }
            view.runner.window_open = false
            view.runner.window_visible = false
            self.drop_view(at)
        }
    }
    self.sync_windows()
    self.redraw_all()
}

// Runner::resumed: the application's events are handled, every view gets its window, and the
// startup update runs.
pub fn app_windows_t.resumed(*self):void {
    var turn = platform_native_turn_begin()
    defer platform_native_turn_end(turn)
    platform_native_handle_app_events()
    for var i = 0; i < self.views.len(); i += 1 {
        self.create(i)
    }
    if !self.started {
        self.started = true
        if self.app.has_start { self.app.start_fn(self.app.state) }
        self.update(false)
    }
}

fn app_platform_input_kind(int kind):bool {
    if kind == PLATFORM_NATIVE_EVENT_RESIZE || kind == PLATFORM_NATIVE_EVENT_DPI_CHANGED || kind == PLATFORM_NATIVE_EVENT_MOVED { return false }
    if kind == PLATFORM_NATIVE_EVENT_FOCUS || kind == PLATFORM_NATIVE_EVENT_BLUR || kind == PLATFORM_NATIVE_EVENT_PAINT { return false }
    if kind == PLATFORM_NATIVE_EVENT_OCCLUDED || kind == PLATFORM_NATIVE_EVENT_SCREENS || kind == PLATFORM_NATIVE_EVENT_SETTINGS || kind == PLATFORM_NATIVE_EVENT_FILE_DIALOG { return false }
    return true
}

// ApplicationHandler::user_event and window_event: one event from the system, for the app or the
// view of its window.
pub fn app_windows_t.event(*self, platform_native_event_t ev):void {
    var kind = ev.kind
    if kind == PLATFORM_NATIVE_EVENT_QUIT {
        self.quit_requested()
        return
    }
    if kind == PLATFORM_NATIVE_EVENT_REOPEN {
        self.update(true)
        return
    }
    if kind == PLATFORM_NATIVE_EVENT_SCREENS || kind == PLATFORM_NATIVE_EVENT_SETTINGS {
        for var k = 0; k < self.views.len(); k += 1 {
            self.views[k].apply_event(ev)
        }
        return
    }
    var index = self.find(ev.window)
    if index < 0 {
        // An event of no known window (such as one from before the window was told apart) goes to
        // the only window, if there is one.
        if ev.window != 0 || self.views.len() != 1 { return }
        index = 0
    }
    var view = self.views[index]
    if kind == PLATFORM_NATIVE_EVENT_CLOSE {
        // Then App::update, which by default exits if no window is left.
        if self.close_if_agreed(index) { self.update(false) }
        return
    }
    if kind == PLATFORM_NATIVE_EVENT_FRAME {
        if view.ticking { view.redraw = true }
        return
    }
    if kind == PLATFORM_NATIVE_EVENT_OCCLUDED {
        view.set_occluded(ev.a != 0 || !view.runner.window_visible)
        if ev.a == 0 { view.ask_redraw() }
        return
    }
    if kind == PLATFORM_NATIVE_EVENT_MOVED {
        view.sync_position()
        view.ask_redraw()
        return
    }
    if kind == PLATFORM_NATIVE_EVENT_FOCUS || kind == PLATFORM_NATIVE_EVENT_BLUR {
        // Renderer::set_foreground: going to the background marks idle buffers purgeable at once.
        if view.has_window { platform_native_present_set_foreground(view.handle, kind == PLATFORM_NATIVE_EVENT_FOCUS) }
    }
    view.apply_event(ev)
    if app_platform_input_kind(kind) { view.touched = true }
    view.redraw = true
}

// The events the system queued: each to its window or the app. A click after something typed waits for the next turn: a frame
// moves the focus to where it was clicked before it takes the text, and what an input method commits because the pointer goes
// down would go into the field that was clicked.
pub fn app_windows_t.pump(*self):void {
    platform_native_pump()
    if self.held.kind != PLATFORM_NATIVE_EVENT_NONE {
        var held = self.held
        self.held = platform_native_event_t{}
        self.event(held)
    }
    for var i = 0; i < 256 && !self.exiting; i += 1 {
        var ev = platform_native_poll_event()
        if ev.kind == PLATFORM_NATIVE_EVENT_NONE { break }
        if self.clicks_after_typing(ev) {
            self.held = ev
            break
        }
        self.event(ev)
    }
}

fn app_windows_t.clicks_after_typing(*self, platform_native_event_t ev):bool {
    if ev.kind != PLATFORM_NATIVE_EVENT_MOUSE_DOWN && ev.kind != PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN { return false }
    var index = self.find(ev.window)
    return index >= 0 && self.views[index].runner.ui.ctx.input.text.len() > 0
}

// One turn of the event loop: the events, then the frames asked for, then
// ApplicationHandler::about_to_wait's next wake. Returns (has a wake, when).
pub fn app_windows_t.turn(*self, f64 now):(bool, f64) {
    var turn = platform_native_turn_begin()
    defer platform_native_turn_end(turn)
    self.pump()
    return self.draw(now)
}

fn app_windows_t.draw(*self, f64 now):(bool, f64) {
    for var i = 0; i < self.views.len() && !self.exiting; i += 1 {
        var view = self.views[i]
        // Runner::redraw_frame: drops arrived between frames.
        if view.redraw && view.runner.window_visible {
            view.read_drops()
            self.frame(i, now, false)
        }
    }
    var has = self.held.kind != PLATFORM_NATIVE_EVENT_NONE
    f64 wake = now
    for var i = 0; i < self.views.len(); i += 1 {
        var view = self.views[i]
        var at = view.poll(now)
        if at[0] && (!has || at[1] < wake) {
            has = true
            wake = at[1]
        }
        if view.redraw && view.runner.window_visible {
            has = true
            wake = now
        }
    }
    return (has, wake)
}

// A window's screen was refreshed while the loop waits: its next frame is drawn without ending the wait, as winit draws from the
// run loop. Ending it and waiting anew costs the system more than a frame costs. Returns whether the loop has to go on now.
fn app_windows_refreshed(anyptr state, u64 window):bool {
    var self = state as ptr<app_windows_t>
    var turn = platform_native_turn_begin()
    defer platform_native_turn_end(turn)
    self.event(platform_native_event_t{kind: PLATFORM_NATIVE_EVENT_FRAME, window: window})
    var next = self.draw(app_run_now())
    return self.exiting || next[0] && next[1] < self.wait_until
}

fn app_run_now():f64 {
    return (monotonic_now_ns() as f64) / 1000000000.0
}

// EventLoop::run_app: turns until the application exits; waits for events between turns, until
// the next wake.
pub fn app_windows_t.run(*self):void {
    self.resumed()
    platform_native_on_refresh(app_windows_refreshed, self as anyptr)
    for !self.exiting {
        var now = app_run_now()
        var next = self.turn(now)
        if self.exiting { break }
        var wait = -1
        if next[0] {
            // Whole milliseconds, never too few: woken early, the loop would go round until it is time.
            wait = libc.ceil((next[1] - app_run_now()) * 1000.0) as int
            if wait < 0 { wait = 0 }
        }
        if wait < 0 || wait > 500 { wait = 500 }
        self.wait_until = app_run_now() + wait as f64 / 1000.0
        platform_native_wait_events(wait as i32)
    }
    // Runner's Drop: windows over another close before it, as they opened after it.
    var i = self.views.len() - 1
    for i >= 0 {
        self.views[i].close_native_window()
        i -= 1
    }
    self.views = vec<ptr<app_runner_native_t>>.alloc(&ac.heap, null, 0)
}

// run: runs `app` in a window made with `options` until the application exits; with the default
// App::update, once no window is open.
pub fn app_run(options_t options, app_runner_app_t app):void {
    platform_native_warm_up()
    var r = app_windows_new(options, app, true, true)
    r.run()
}

// run_in_background: runs `app` without opening a window, for an app that lives in the tray or
// menu bar: its App::update opens windows when needed and keeps it running while none is open.
// `options` gives the theme, appearance, fonts, keymap and locale that all windows share; the
// rest applies to no window. With the default update, the app quits at once.
pub fn app_run_in_background(options_t options, app_runner_app_t app):void {
    var r = app_windows_new(options, app, false, true)
    r.run()
}
