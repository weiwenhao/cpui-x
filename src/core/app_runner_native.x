mod core

import libc
import cpui.src.font.{font_catalog_t, font_system_t, font_ui}
import cpui.src.render

// Native-window + software-renderer integration on top of app_runner.
//
// The window is created hidden unless show_window is requested, so the path is
// headless-safe: when the platform backend is unavailable it simply runs
// without a native handle, and when it exists events can be pumped from the
// platform queue (posted Win32 messages included) into Context input, the
// runner builds/lays out the Ui, and the frame is painted into a software
// buffer whose snapshot can be read back for verification.

pub type app_runner_native_t = struct {
    app_runner_t runner
    render.renderer_software_t renderer
    font_catalog_t font_catalog
    font_system_t font_system
    platform_native_handle_t handle
    bool has_window
    bool window_visible
    int frames_stepped
    bool has_scheduled_wake
    f64 scheduled_wake_at
    bool scheduled_wake_from_frame
    int scheduled_redraws
    // View::decorations and click_through (app/view.rs): what the window has now, so that only a
    // change reaches the system.
    bool decorations
    bool click_through
    // View::applied_decorations: the decoration setting last sent to the window; it trails
    // `decorations` while full screen.
    bool applied_decorations
    // View::options, when the runner was made from them (app_runner_native_new_options).
    bool has_options
    options_t options
    // View::cursor: the cursor the interface last asked for, sent to the window.
    int cursor
    // View::transparent: whether the window keeps alpha.
    bool transparent
    // View::appearance: the appearance last sent to the window.
    int appearance
    // View::shown, hidden, held, focus_on_show and center: shown after its first frame, hidden by
    // the app or opened so, waiting for a frame at the size the first asked for, taking the
    // keyboard once shown, moving to the middle before it first shows.
    bool shown
    bool hidden
    bool held
    bool focus_on_show
    bool center
    // Whether the system window may be put on the screen: false keeps it off for headless runs,
    // which go on as if it were shown.
    bool show_allowed
    // View::attention: the attention asked of the system.
    platform_attention_state_t attention
    // View::dialog_open: the file dialog request this window waits on (an Arc<Id> in Rust: the
    // request's own number, and the id its answer comes back under).
    bool dialog_open
    u64 dialog_request
    u64 dialog_id
    u64 dialog_requests
    // Runner::badge: the application badge as last sent, shown for all windows.
    bool badge_has
    string badge
    // Runner::screens_watched: the screens are watched once the app reads them.
    bool screens_watched
    // View::key and parent: the window's key, and the window it is over, for the multi-window
    // runner (core/app_run.x), with that window's system handle.
    window_t key
    bool has_parent
    window_t parent
    platform_native_handle_t parent_handle
    // A frame was asked for (Window::request_redraw), and input changed what the app may show in
    // other windows (View::touched).
    bool redraw
    bool touched
    // View::ticking: the last frame asked for another, which waits for the screen's next refresh. The screen says when
    // that is, or else the time does: when the last frame was due, and when the next one is, 0 while that is not known.
    bool ticking
    f64 last_frame
    f64 due
    // The window it is over has not shown yet: this one waits for it (View::frame's parent_shown).
    bool parent_waiting
}

pub fn app_runner_native_new(app_runner_app_t app, f32 width, f32 height, bool show_window):app_runner_native_t {
    return app_runner_native_new_theme(app, width, height, show_window, theme_light(platform_native_backend_name() == 'appkit-dynamic'))
}

pub fn app_runner_native_new_theme(app_runner_app_t app, f32 width, f32 height, bool show_window, theme_t theme_in):app_runner_native_t {
    return app_runner_native_new_styled(app, width, height, show_window, theme_in, true, true)
}

// The window before the runner: the system takes much of the stack to make it, which would come on top of the runner's parts.
fn app_runner_native_new_styled(app_runner_app_t app, f32 width, f32 height, bool show_window, theme_t theme_in, bool decorations, bool resizable):app_runner_native_t {
    var handle = app_runner_native_window(width, height, show_window, decorations, resizable)
    return app_runner_native_over(app, width, height, show_window, theme_in, handle)
}

// The system's window; none when the system gives none.
fn app_runner_native_window(f32 width, f32 height, bool show_window, bool decorations, bool resizable):platform_native_handle_t {
    if !platform_native_available() { return platform_native_handle_none() }
    var made = platform_native_window_create_styled(width as i32, height as i32, show_window, decorations, resizable)
    if made.status != PLATFORM_NATIVE_OK { return platform_native_handle_none() }
    return made.handle
}

// The runner of the window `handle`. Apart from its caller, as app_runner_new_theme.
#inline never
fn app_runner_native_over(app_runner_app_t app, f32 width, f32 height, bool show_window, theme_t theme_in, platform_native_handle_t handle):app_runner_native_t {
    var runner = app_runner_new_theme(app, width, height, theme_in)
    var fonts = native_font_resources_load(platform_native_backend_name())
    var rr = render.renderer_software_unhinted(width, height, 1.0 as f32, theme_in.background)
    rr.glyphs.use_platform_hinting()
    return app_runner_native_t{
        runner: runner,
        renderer: rr,
        font_catalog: fonts.catalog,
        font_system: fonts.system,
        handle: handle,
        has_window: platform_native_handle_valid(handle),
        window_visible: show_window,
        decorations: true,
        applied_decorations: true,
        appearance: APPEARANCE_SYSTEM,
        show_allowed: show_window,
        shown: show_window,
    }
}

// The runner of the window `handle`, where it is to stay. Apart from its caller, which goes on to call the system.
#inline never
fn app_runner_native_put(ptr<app_runner_native_t> nat, app_runner_app_t app, f32 width, f32 height, theme_t theme_in, platform_native_handle_t handle):void {
    *nat = app_runner_native_over(app, width, height, false, theme_in, handle)
}

fn app_runner_native_t.rebuild_renderer(*self):void {
    var scale = self.runner.scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    var width = (self.runner.width * scale) as i32
    var height = (self.runner.height * scale) as i32
    self.renderer.resize_surface(width, height, scale)
}

// Applies one normalized platform event to the runner (and resizes the
// software target with RESIZE/DPI events).
pub fn app_runner_native_t.apply_event(*self, platform_native_event_t ev):bool {
    if ev.kind == PLATFORM_NATIVE_EVENT_WHEEL || ev.kind == PLATFORM_NATIVE_EVENT_WHEEL_X {
        self.mouse_wheel(ev)
        return true
    }
    // Runner Event::FileDialog: the answer of the dialog this window showed.
    if ev.kind == PLATFORM_NATIVE_EVENT_FILE_DIALOG {
        var paths = platform_native_file_dialog_paths(ev.wparam)
        self.file_dialog_closed(ev.wparam, ev.a != 0, paths)
        return true
    }
    // Runner Event::Screens: screens read before are read again.
    if ev.kind == PLATFORM_NATIVE_EVENT_SCREENS {
        if self.runner.ui.ctx.window_state.monitors_read {
            self.runner.ui.ctx.forget_monitors()
            self.runner.ui.ctx.repaint = true
            self.ask_redraw()
        }
        return true
    }
    if ev.kind == PLATFORM_NATIVE_EVENT_SETTINGS {
        var ctx = &self.runner.ui.ctx
        ctx.set_system_dark(platform_native_system_dark(self.handle))
        ctx.set_system_text_scale(platform_native_text_scale(self.handle))
        self.ask_redraw()
        return true
    }
    // View::input: a new scale means the screens changed or the window went to another; focus may
    // follow unannounced changes, and ends a request for attention.
    if ev.kind == PLATFORM_NATIVE_EVENT_DPI_CHANGED { self.runner.ui.ctx.forget_monitors() }
    if ev.kind == PLATFORM_NATIVE_EVENT_FOCUS || ev.kind == PLATFORM_NATIVE_EVENT_BLUR {
        self.attention.focus(ev.kind == PLATFORM_NATIVE_EVENT_FOCUS)
        self.runner.ui.ctx.forget_monitors()
    }
    var changed = self.runner.apply_platform_event(ev)
    if ev.kind == PLATFORM_NATIVE_EVENT_PAINT && self.window_visible { self.renderer.state.invalidate() }
    if ev.kind == PLATFORM_NATIVE_EVENT_RESIZE {
        if ev.a > 0 && ev.b > 0 { self.rebuild_renderer() }
    }
    if ev.kind == PLATFORM_NATIVE_EVENT_DPI_CHANGED { self.rebuild_renderer() }
    return changed
}

// view.rs text_unit: a character's width and a line's advance in the interface's text, which a
// wheel notch scrolls by. Already at the text scale.
fn app_runner_native_t.text_unit(*self):(f32, f32) {
    var size = self.runner.ui.theme.font_size
    var char = size / 2.0
    var glyphs = size
    var font = font_ui(size)
    var m = self.font_system.metrics_loaded_ref(font.kind, font.custom_index, font.size)
    if m.ascent + m.descent > 0.0 {
        char = m.cell
        glyphs = libc.ceilf(m.ascent + m.descent)
    }
    return (char, line_advance(glyphs, size))
}

// view.rs WindowEvent::MouseWheel, through core/platform_event_map.x with the runner's wheel view:
// the window's size, the text unit measured by the font system (for a LineDelta only, as Rust
// measures it there), and when the last trackpad gesture ended.
fn app_runner_native_t.mouse_wheel(*self, platform_native_event_t ev):void {
    self.runner.wheel.width = self.runner.width
    self.runner.wheel.height = self.runner.height
    if !platform_wheel_pixels(ev) {
        var unit_of_text = self.text_unit()
        self.runner.wheel.char = unit_of_text[0]
        self.runner.wheel.line = unit_of_text[1]
    }
    platform_native_mouse_wheel(&self.runner.ui.ctx.input, ev, &self.runner.wheel)
}

// Drains platform_native_pump + poll_event, routing both input events and
// window events (close/resize/focus/...) into the runner.
pub fn app_runner_native_t.pump_events(*self):int {
    platform_native_pump()
    var changed = 0
    for var i = 0; i < 256; i += 1 {
        var ev = platform_native_poll_event()
        if ev.kind == PLATFORM_NATIVE_EVENT_NONE { break }
        if self.apply_event(ev) { changed += 1 }
    }
    return changed
}

// Pure input pump variant backed directly by platform_native_pump_into_input.
pub fn app_runner_native_t.pump_input_only(*self):int {
    self.runner.wheel.width = self.runner.width
    self.runner.wheel.height = self.runner.height
    var unit_of_text = self.text_unit()
    self.runner.wheel.char = unit_of_text[0]
    self.runner.wheel.line = unit_of_text[1]
    return platform_native_pump_into_input(&self.runner.ui.ctx.input, &self.runner.wheel)
}

// Posts a raw window message (Win32 path) and leaves it queued for
// platform_native_pump; false when no native window exists.
pub fn app_runner_native_t.post_win32_message(*self, u32 msg, u64 wparam, i64 lparam):bool {
    if !self.has_window { return false }
    return platform_native_window_post(self.handle, msg, wparam, lparam)
}

// Arms the next host timer redraw (earlier wakes win). A due wake emits a
// scheduled repaint when step/timer service reaches its time.
pub fn app_runner_native_t.schedule_wake(*self, f64 at):void {
    if !self.has_scheduled_wake || at < self.scheduled_wake_at {
        self.has_scheduled_wake = true
        self.scheduled_wake_at = at
        self.scheduled_wake_from_frame = false
    }
}

pub fn app_runner_native_t.cancel_wake(*self):void {
    self.has_scheduled_wake = false
    self.scheduled_wake_at = 0.0
    self.scheduled_wake_from_frame = false
}

// If the scheduled wake time has arrived, count and emit a redraw request.
pub fn app_runner_native_t.service_timer(*self, f64 now):bool {
    if !self.has_scheduled_wake || now < self.scheduled_wake_at { return false }
    self.has_scheduled_wake = false
    self.scheduled_wake_from_frame = false
    self.scheduled_redraws += 1
    self.runner.ui.ctx.repaint = true
    if self.has_window { platform_native_window_invalidate(self.handle) }
    return true
}

// Pumps native events, runs one Context+Ui frame, and paints the resulting
// Ui into the software renderer. Returns the frame output/requests.
pub fn app_runner_native_t.step(*self, f64 now):frame_output_t {
    // Instant::now() of the events pumped for this frame: the frame time.
    self.runner.wheel.now = now
    if !self.draws_on_create() { self.pump_events() }
    return self.frame_step(now)
}

// step after the events: the frame of events already applied (the multi-window runner pumps
// once for all its windows).
pub fn app_runner_native_t.frame_step(*self, f64 now):frame_output_t {
    self.runner.wheel.now = now
    self.redraw = false
    // Runner::redraw_frame: native input that arrived between frames, drops among it.
    self.read_drops()
    var timer_fired = self.service_timer(now)
    if self.renderer.glyphs.sync_fonts(&self.font_system) { self.renderer.state.stale = true }
    var source = paint_text_source_system(&self.font_system, 4)
    var out = self.runner.run_frame_on_target(now, &self.renderer, &source, self.has_window && (self.window_visible || self.shows_next()), self.handle)
    if timer_fired { out.repaint = true }
    self.runner.last_output = out
    var has_wake = out.has_wake
    if has_wake {
        if self.scheduled_wake_from_frame || !self.has_scheduled_wake || out.wake < self.scheduled_wake_at {
            self.has_scheduled_wake = true
            self.scheduled_wake_at = out.wake
            self.scheduled_wake_from_frame = true
        }
    } else if self.scheduled_wake_from_frame {
        self.has_scheduled_wake = false
        self.scheduled_wake_at = 0.0
        self.scheduled_wake_from_frame = false
    }
    self.frames_stepped += 1
    return out
}

pub fn app_runner_native_t.snapshot(*self):render.snapshot_t {
    return self.renderer.snapshot()
}

// Blits the software pixels into the native window surface when one exists.
// Pixels are 0xAARRGGBB words (BGRA bytes), which is what the native present
// hooks expect. Headless runs without a handle return false.
pub fn app_runner_native_t.present(*self):bool {
    if !self.has_window { return false }
    if self.renderer.width <= 0 || self.renderer.height <= 0 { return false }
    if self.renderer.pixels.len() == 0 { return false }
    // The window has the frame: it was drawn into its surface.
    if self.renderer.lends { return true }
    self.renderer.wake()
    return platform_native_surface_present_bgra(self.handle, &self.renderer.pixels[0] as anyptr, self.renderer.width, self.renderer.height)
}

pub fn app_runner_native_t.request_close(*self):void {
    self.runner.native_request_close = true
}

pub fn app_runner_native_t.request_repaint(*self):void {
    self.runner.ui.ctx.repaint = true
    if self.has_window { platform_native_window_invalidate(self.handle) }
}

// Runs a fixed frame budget while pumping native events and painting (unlike
// run_until_idle, idle frames still count). Wake times advance the simulated
// clock; quit/close/window destruction stops early.
pub fn app_runner_native_t.run_for(*self, f64 start_time, f64 step, int frame_budget):int {
    if !self.runner.started { self.runner.start() }
    var frames = 0
    var now = start_time
    var keep_going = true
    for keep_going && frames < frame_budget && self.runner.running && self.runner.window_open && self.runner.window_visible {
        var out = self.step(now)
        frames += 1
        var quit_now = out.quit
        if quit_now { keep_going = false }
        if !self.runner.running || !self.runner.window_open || !self.runner.window_visible { keep_going = false }
        var next = now + step
        if self.has_scheduled_wake {
            if self.scheduled_wake_at > now { next = self.scheduled_wake_at } else { next = now }
        }
        now = next
    }
    return frames
}

// Event-loop-like headless driver: starts the app, pumps events, renders and
// stops when no repaint/wake work remains or the window closes.
pub fn app_runner_native_t.run_until_idle(*self, f64 start_time, f64 step, int max_frames):int {
    if !self.runner.started { self.runner.start() }
    var frames = 0
    var now = start_time
    var keep_going = true
    for keep_going && frames < max_frames && self.runner.running && self.runner.window_open && self.runner.window_visible {
        var out = self.step(now)
        frames += 1
        var work = out.repaint
        if out.has_wake { work = true }
        if self.has_scheduled_wake { work = true }
        if platform_native_events_pending() > 0 { work = true }
        var quit_now = out.quit
        if quit_now { keep_going = false }
        if !self.runner.running || !self.runner.window_open || !self.runner.window_visible { keep_going = false }
        if work {
            var next = now + step
            if self.has_scheduled_wake {
                if self.scheduled_wake_at > now { next = self.scheduled_wake_at } else { next = now }
            }
            now = next
        } else {
            keep_going = false
        }
    }
    return frames
}

// View::read_drops: adds what other programs dragged over the window or dropped on it since the
// last frame to the input, where the window takes drops itself (macOS and Windows). Where the
// pointer is while they are over, and where they dropped, is the pointer's place.
pub fn app_runner_native_t.read_drops(*self):void {
    if !self.has_window { return }
    var taken = platform_native_take_drops(self.handle)
    if !taken[0] { return }
    var drops = taken[1]
    var input = &self.runner.ui.ctx.input
    var was_over = input.file_hover || input.text_hover
    input.file_hover = drops.has_hover && drops.hover.kinds.files
    input.text_hover = drops.has_hover && drops.hover.kinds.text
    if drops.has_hover {
        input.has_pointer = true
        input.pointer_x = drops.hover.at_x
        input.pointer_y = drops.hover.at_y
    } else if drops.has_at {
        input.has_pointer = true
        input.pointer_x = drops.at_x
        input.pointer_y = drops.at_y
    } else if was_over {
        // What was over the window has left, and the pointer with it.
        input.has_pointer = false
    }
    if drops.files.len() > 0 || drops.has_text {
        for var i = 0; i < drops.files.len(); i += 1 {
            input.dropped.push(drops.files[i])
        }
        drops.files.deinit()
        input.has_dropped_text = drops.has_text
        input.dropped_text.deinit()
        input.dropped_text = drops.text
        self.runner.ui.ctx.repaint = true
    }
}

pub fn app_runner_native_t.close_native_window(*self):void {
    if self.has_window {
        platform_native_detach_drops(self.handle)
        platform_native_window_destroy(self.handle)
        self.has_window = false
        self.handle = platform_native_handle_none()
        // DestroyWindow can queue WM_DESTROY; drop events from the closed
        // window so a later window created in this process does not consume it.
        for var i = 0; i < 256; i += 1 {
            var ev = platform_native_poll_event()
            if ev.kind == PLATFORM_NATIVE_EVENT_NONE { break }
        }
    }
}
