mod core

import allocator as ac
import libc
import cpui.src.font.{font_set_t, font_weights_default}

// Port of crates/cpui/src/app/view.rs and app/runner.rs for the native runner's one window: how
// Options apply when it opens (View::new, View::attributes, Runner::create), how it shows after
// its first frame (View::show, move_to_middle), and the answers it takes back (file_dialog_closed).
// What a frame asks of the window is applied in platform_native_runner.x apply_frame_output.

// view.rs window_theme: the title bar's theme. Each backend turns APPEARANCE_SYSTEM into what
// its system needs: none on macOS, which knows the system's, the value read on Windows.

// Options::fills_screen: maximized, and not full screen.
pub fn options_t.fills_screen(self):bool {
    return self.maximized && !self.fullscreen
}

// platform::shows_alpha: a window created transparent shows what is behind.
fn app_view_shows_alpha():bool {
    return platform_native_available()
}

fn app_view_windows():bool {
    return platform_native_backend_name() == 'win32-user32'
}

fn app_view_macos():bool {
    return platform_native_backend_name() == 'appkit-dynamic'
}

// The runner of a window opened with `options`, as `run` opens the main window: the context takes
// the options' themes, appearance, locale, text size and zoom (View::new), the window is created
// hidden with the options' attributes (View::attributes) and the system's appearance and text size
// are read from it (Runner::create). It shows after its first frame unless the options keep it
// hidden. `show_window` false keeps the system window off the screen, for headless runs, which
// otherwise go on as if it were shown. The caller frees the runner, which is large, after its deinit.
pub fn app_runner_native_new_options(app_runner_app_t app, options_t options, bool show_window):ptr<app_runner_native_t> {
    // Runner::new: the app's identity before any window, which takes the process's identity on
    // Windows (platform::set_app_id); macOS knows the app by its bundle.
    if options.has_app_id { platform_native_set_app_id(options.app_id) }
    var loaded = native_font_resources_t{}
    if options.early != null { loaded = options.early.take() }
    var handle = app_runner_native_window(options.width, options.height, false, options.decorations, options.resizable)
    var nat = libc.malloc(@sizeof(app_runner_native_t) as u64) as ptr<app_runner_native_t>
    app_runner_native_put(nat, app, options.width, options.height, options.theme_light, handle)
    nat.has_options = true
    nat.options = options
    nat.options.early = null
    nat.show_allowed = show_window
    // Runner::new and create: the renderer's fonts are the options' (Renderer::new(.., &fonts)).
    // The default set is the one already loaded.
    if options.early != null || !app_view_default_fonts(options.fonts) {
        if options.early == null { loaded = native_font_resources_load_set(platform_native_backend_name(), options.fonts) }
        nat.font_catalog = loaded.catalog
        nat.font_system = loaded.system
    }
    // Runner::new: the main window shares the options' keymap (Context::share_keymap: no new pass).
    nat.runner.ui.ctx.actions.keymap = options.keymap.clone()
    // View::new: Style is (light, dark, appearance, locale, text scale, zoom).
    var ctx = &nat.runner.ui.ctx
    ctx.set_themes(options.theme_light, options.theme_dark)
    ctx.set_appearance(options.appearance_kind)
    ctx.set_locale(options.locale)
    ctx.set_text_scale(options.scale)
    ctx.set_zoom(options.zoom)
    nat.appearance = options.appearance_kind
    nat.hidden = !options.visible
    nat.window_visible = false
    nat.runner.window_visible = options.visible
    nat.shown = false
    // A maximized window is not moved to the middle.
    nat.center = options.centered_flag && !options.has_position && !options.fills_screen()
    nat.decorations = options.decorations
    nat.applied_decorations = options.decorations
    if nat.has_window { nat.create() }
    return nat
}

// view.rs decoration_change: the decoration setting a frame asked for, if it differs from what the
// window has and the system can change it: not on mobile or the web, nor on Windows for a window
// that keeps alpha. (false, _) is None.
pub fn app_view_decoration_change(bool current, bool has_wanted, bool wanted, bool transparent):(bool, bool) {
    if !has_wanted || wanted == current { return (false, false) }
    if app_view_windows() && transparent { return (false, false) }
    return (true, wanted)
}

// Whether `fonts` is FontSet::default(), which native_font_resources_load already loaded.
fn app_view_default_fonts(font_set_t fonts):bool {
    var d = font_weights_default()
    return !fonts.native && fonts.ui.len() == 0 && fonts.mono.len() == 0 && fonts.stacks.len() == 0 && fonts.cjk_language.len() == 0 && fonts.weights.ui == d.ui && fonts.weights.mono == d.mono
}

// View::decorated: the system's title bar and border. Windows shows a transparent window, which
// keeps alpha, from a bitmap that covers all of it.
fn app_runner_native_t.decorated(*self, bool transparent):bool {
    return self.decorations && !(app_view_windows() && transparent)
}

// View::has_sizing_frame: on Windows, a window without decorations that the user may resize keeps
// the system's sizing frame, unless it keeps alpha.
fn app_runner_native_t.has_sizing_frame(*self, bool transparent):bool {
    return app_view_windows() && !self.decorations && self.options.resizable && !transparent
}

// View::integrated: the content extends into the title bar, which a window has only with
// decorations.
fn app_runner_native_t.integrated(*self):bool {
    return self.options.integrated_title_bar && self.decorations
}

// View::attributes, applied to the window created hidden at the options' size: the title,
// resizing, decorations, transparency, the title bar's theme, the level, the size limits, full
// screen or maximized, the position (or the system's place for a window without one) and, on
// macOS, the integrated title bar and the shadow.
fn app_runner_native_t.apply_attributes(*self, bool transparent):void {
    var h = self.handle
    var o = self.options
    platform_native_window_set_title(h, o.title)
    platform_native_window_set_resizable(h, o.resizable)
    var decorated = self.decorated(transparent)
    if !decorated { platform_native_window_set_decorations(h, false) }
    // Windows needs no transparency from winit for its bitmap.
    if transparent && !app_view_windows() { platform_native_window_set_transparent(h, true) }
    platform_native_window_set_theme(h, self.appearance)
    // winit makes the window with its title bar style first, then sizes and places its frame.
    if self.integrated() {
        platform_native_window_set_titlebar_transparent(h, true)
        platform_native_window_set_fullsize_content(h, true)
        platform_native_window_set_title_visible(h, false)
    }
    if o.always_on_top { platform_native_window_set_always_on_top(h, true) }
    if o.has_min_size { platform_native_window_set_min_size(h, o.min_w as i32, o.min_h as i32) }
    if o.has_max_size { platform_native_window_set_max_size(h, o.max_w as i32, o.max_h as i32) }
    // A window with a sizing frame fills the screen once it has the frame, to come back to it.
    if !self.has_sizing_frame(transparent) {
        if o.fullscreen {
            platform_native_window_set_fullscreen(h, true)
        } else if o.fills_screen() {
            platform_native_window_set_maximized(h, true)
        }
    }
    if o.has_position {
        var screens = platform_screens_of(h, !app_view_windows())
        var at = platform_screens_position_at(screens, o.pos_x, o.pos_y, !app_view_windows())
        screens.deinit()
        platform_native_window_set_position(h, at.x as i32, at.y as i32)
    } else {
        // winit's macOS window opens in the middle of the screen without a position.
        platform_native_window_center(h)
    }
    // The system would draw a shadow around what the first frame showed.
    if !app_view_windows() && transparent { platform_native_window_set_has_shadow(h, false) }
    if o.skip_taskbar { platform_native_window_set_skip_taskbar(h, true) }
    // with_window_icon: the title bar and taskbar icon of Windows and X11; macOS shows the app's
    // icon, not a window's, so there it does nothing.
    if o.has_icon { platform_native_window_set_icon(h, o.icon) }
}

// Runner::create, after the window is made: the system's appearance and text size, the renderer's
// background and transparency, click through, where the window is, whether it is maximized and
// focused.
fn app_runner_native_t.create(*self):void {
    var transparent = self.options.transparent && app_view_shows_alpha()
    // Runner::create: the parent is an open window other than this one. This runner has the one
    // window, opened first, so no parent is open and Options::parent is ignored, as Rust ignores a
    // parent that is not open.
    self.apply_attributes(transparent)
    var ctx = &self.runner.ui.ctx
    ctx.set_system_dark(platform_native_system_dark(self.handle))
    ctx.set_system_text_scale(platform_native_text_scale(self.handle))
    // Runner::create: the surface has the window's pixels per point (Window::scale_factor).
    var scale = platform_native_window_scale(self.handle)
    if scale > 0.0 as f32 && scale != self.runner.scale {
        self.runner.scale = scale
        self.rebuild_renderer()
    }
    self.renderer.state.set_background(ctx.theme().background)
    self.renderer.state.set_transparent(transparent)
    self.transparent = self.renderer.state.is_transparent()
    if self.has_sizing_frame(self.transparent) {
        if self.options.fullscreen {
            platform_native_window_set_fullscreen(self.handle, true)
        } else if self.options.fills_screen() {
            platform_native_window_set_maximized(self.handle, true)
        }
    }
    // Native::attach: the window takes drops of its own (platform/apple/drop.rs DropTarget).
    platform_native_attach_drops(self.handle)
    self.set_click_through(true, self.options.click_through)
    self.sync_position()
    self.sync_maximized()
    var focused = self.runner.window_visible && platform_native_window_has_focus(self.handle)
    self.runner.ui.ctx.set_window_focused(focused)
}

// View::set_click_through: lets the pointer through the window or not, if asked and not already
// so.
pub fn app_runner_native_t.set_click_through(*self, bool has, bool click_through):bool {
    if !has || click_through == self.click_through || !self.has_window { return true }
    if !platform_native_window_set_click_through(self.handle, click_through) { return false }
    self.click_through = click_through
    return true
}

// View::sync_position: tells the interface where the window is (screens::position_of).
pub fn app_runner_native_t.sync_position(*self):void {
    if !self.has_window { return }
    var outer = platform_native_window_outer_rect(self.handle)
    var x = outer.x as f32
    var y = outer.y as f32
    if app_view_windows() {
        var screens = platform_screens_of(self.handle, false)
        var at = platform_screens_position_of(screens, true, x, y, self.runner.scale, false)
        screens.deinit()
        x = at[1]
        y = at[2]
    }
    self.runner.ui.ctx.set_window_position(true, x, y)
}

// View::sync_maximized: tells the interface whether the window is maximized, or on macOS zoomed.
pub fn app_runner_native_t.sync_maximized(*self):void {
    if !self.has_window { return }
    self.runner.ui.ctx.set_window_maximized(platform_native_window_is_maximized(self.handle))
}

// View::apply_decorations: sends a decoration change to the window. A window that is full screen
// takes it when it leaves.
pub fn app_runner_native_t.apply_decorations(*self):bool {
    if self.decorations == self.applied_decorations || platform_native_window_is_fullscreen(self.handle) { return true }
    self.applied_decorations = self.decorations
    if app_view_windows() && self.options.resizable {
        // set_sizing_frame: the style keeps the resizing border; set_decorations below does it.
    }
    var ok = platform_native_window_set_decorations(self.handle, self.decorations)
    self.renderer.state.invalidate()
    self.runner.ui.ctx.repaint = true
    return ok
}

// Whether the frame last drawn is whole and has the size and scale the window has now.
pub fn app_runner_native_t.frame_fits_window(*self):bool {
    if self.renderer.state.is_invalidated() || platform_native_window_scale(self.handle) != self.runner.scale { return false }
    var window = platform_native_window_rect(self.handle)
    return window.width == self.runner.width as i32 && window.height == self.runner.height as i32
}

// Whether the next step draws before it looks for events, as Runner::resumed draws a window's
// first frame (DRAW_ON_CREATE): AppKit's first look takes over 10 ms, and the window shows with
// that frame. The events stay queued for the step after it.
fn app_runner_native_t.draws_on_create(*self):bool {
    return self.shows_next() && self.has_options && self.has_window && self.frames_stepped == 0
}

// Whether the window shows with the frame drawn next: it is drawn into the layer of the window as those after it are. In
// pixels of the renderer it would be there twice for as long as nothing changes.
fn app_runner_native_t.shows_next(*self):bool { return app_view_macos() && self.show_allowed && !self.shown }

// View::show: shows the window, centered first if it opens so. On macOS a hidden window's layer
// keeps the frame it is given, so the window shows with the one just drawn; Rust shows it empty
// and draws again.
pub fn app_runner_native_t.show(*self):void {
    if self.center {
        self.center = false
        self.move_to_middle()
    }
    if self.show_allowed {
        var presented = app_view_macos() && self.frame_fits_window() && self.present()
        platform_native_window_show_focused(self.handle, self.options.focused)
        // platform::show_window: a child window shows as soon as it is added, so it is added once
        // shown.
        if self.has_parent { platform_native_window_add_child(self.parent_handle, self.handle) }
        self.window_visible = true
        // It showed on a screen of another scale. The first look for events takes the scale it
        // finds as known, so it does not tell.
        var scale = platform_native_window_scale(self.handle)
        if app_view_macos() && scale != self.runner.scale {
            self.apply_event(platform_native_event_t{kind: PLATFORM_NATIVE_EVENT_DPI_CHANGED, a: (scale * 96.0) as i32})
        }
        // A frame drawn before it showed and not presented: the next one draws and presents all.
        if !presented { self.renderer.state.invalidate() }
        self.runner.ui.ctx.repaint = true
    }
    // focus_on_show: platform::focus_window, as once shown.
    if self.focus_on_show {
        self.focus_on_show = false
        if self.show_allowed { platform_native_window_show_focused(self.handle, true) }
    }
    self.shown = true
    self.held = false
}

// View::move_to_middle: moves the window, with its title bar and border, to the middle of the main
// screen's work area, kept on the screen the middle is on.
pub fn app_runner_native_t.move_to_middle(*self):void {
    // The compositor knows the screen it will show on.
    if platform_native_backend_name() == 'wayland' {
        platform_native_window_center(self.handle)
        return
    }
    var (monitors, bounds) = platform_monitors(self.handle)
    defer {
        monitors.deinit()
        bounds.deinit()
    }
    if monitors.len() == 0 { return }
    var main = 0
    for var i = 0; i < monitors.len(); i += 1 {
        if monitors[i].primary {
            main = i
            break
        }
    }
    var area = monitors[main].work_area
    var cx = area.x + area.w / 2.0
    var cy = area.y + area.h / 2.0
    var within = monitors[main].work_area
    for var i = 0; i < monitors.len(); i += 1 {
        if monitors[i].work_area.contains(cx, cy) {
            within = monitors[i].work_area
            break
        }
    }
    var outer = platform_native_window_outer_rect(self.handle)
    var at = platform_window_middle(area, outer.width as f32, outer.height as f32, within)
    var screens = platform_screens_of(self.handle, !app_view_windows())
    var to = platform_screens_position_at(screens, at[0], at[1], !app_view_windows())
    screens.deinit()
    platform_native_window_set_position(self.handle, to.x as i32, to.y as i32)
}

// View::file_dialog_closed: the result, the chosen paths, empty if cancelled, or the dialog could
// not be shown (`shown` false), read next frame by Ui::file_dialog_outcome. An answer to another
// request than the one this window waits on is dropped (finish_file_dialog).
pub fn app_runner_native_t.file_dialog_closed(*self, u64 request, bool shown, vec<string> paths):void {
    var finished = app_view_finish_file_dialog(self.dialog_open, self.dialog_request, request)
    if !finished {
        for i in 0..paths.len() { paths[i].deinit() }
        paths.deinit()
        return
    }
    self.dialog_open = false
    var input = &self.runner.ui.ctx.input
    for i in 0..input.file_dialog_paths.len() { input.file_dialog_paths[i].deinit() }
    input.file_dialog_paths.deinit()
    // The interface's until another dialog closes; none when it was not shown.
    input.file_dialog_paths = paths
    if shown {
        input.has_file_dialog = true
        input.file_dialog_id = self.dialog_id
    } else {
        input.has_file_dialog_unavailable = true
        input.file_dialog_unavailable = self.dialog_id
    }
    self.runner.ui.ctx.repaint = true
    if self.has_window { platform_native_window_invalidate(self.handle) }
}

// view.rs finish_file_dialog: whether `request` is the one pending. A late answer can arrive after
// another window took the same name and opened the same dialog.
pub fn app_view_finish_file_dialog(bool has_pending, u64 pending, u64 request):bool {
    return has_pending && pending == request
}

// platform::monitors' raw screens, for screens::read and position_at.
pub fn platform_monitors_raw(vec<platform_native_monitor_t> monitors):vec<platform_raw_monitor_t> {
    var raws = vec<platform_raw_monitor_t>.alloc(&ac.heap, platform_raw_monitor_t{}, 0)
    for var i = 0; i < monitors.len(); i += 1 {
        raws.push(platform_raw_monitor_t{physical: monitors[i].physical, scale: monitors[i].scale, primary: monitors[i].primary})
    }
    return raws
}
