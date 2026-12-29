mod core

import allocator as ac
import cpui.src.render

// Phase 5 bridge: connect app_runner_native_t (headless Ui runner + software
// renderer) to the native window backends in platform_native.*.x:
//   - FrameOutput window requests drive the native window (apply_frame_output)
//   - software renderer pixels (0xAARRGGBB) become BGRA and are presented via
//     platform_native_surface_present_bgra on macOS and Windows
//   - visibility bookkeeping keeps app_runner_native_t.window_visible in sync
// Show is explicit (show_native_window) so tests can keep the window hidden.

// Convert the software renderer's 0xAARRGGBB pixels to top-down BGRA bytes
// (B,G,R,A per pixel) for StretchDIBits / NSBitmapImageRep.
pub fn platform_native_renderer_bgra(render.renderer_software_t rr):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var n = (rr.width as int) * (rr.height as int)
    if n <= 0 { return out }
    for var i = 0; i < n; i += 1 {
        var p = rr.pixels[i]
        out.push((p & 255) as u8)
        out.push(((p >> 8) & 255) as u8)
        out.push(((p >> 16) & 255) as u8)
        out.push(((p >> 24) & 255) as u8)
    }
    return out
}

// Present the software renderer's current pixels to the native window.
pub fn app_runner_native_t.present_software(*self):bool {
    return self.present()
}

// Windows memory-DIB readback of the current software renderer pixels
// (COLORREF at pixel 0,0); CLR_INVALID / 0xFFFFFFFF elsewhere or on failure.
pub fn app_runner_native_t.present_software_memory(*self):u32 {
    if !self.has_window { return 0xFFFFFFFF as u32 }
    if self.renderer.width <= 0 || self.renderer.height <= 0 { return 0xFFFFFFFF as u32 }
    var bytes = platform_native_renderer_bgra(self.renderer)
    if bytes.len() == 0 { return 0xFFFFFFFF as u32 }
    var color = platform_native_surface_present_memory_bgra(self.handle, &bytes[0] as anyptr, self.renderer.width, self.renderer.height)
    bytes.deinit()
    return color
}

pub fn app_runner_native_t.show_native_window(*self):bool {
    if !self.has_window { return false }
    if !platform_native_window_show(self.handle) { return false }
    self.window_visible = true
    self.renderer.state.invalidate()
    self.runner.window_open = true
    self.runner.window_visible = true
    return true
}

pub fn app_runner_native_t.hide_native_window(*self):bool {
    if !self.has_window { return false }
    if !platform_native_window_hide(self.handle) { return false }
    self.window_visible = false
    self.runner.window_visible = false
    return true
}

// Wait up to timeout_ms for native messages/events, then leave the normalized
// events queued for step_integrated's pump_events. Returns native count.
pub fn app_runner_native_t.wait_native_events(*self, i32 timeout_ms):int {
    if !self.has_window { return 0 }
    return platform_native_wait_events(timeout_ms)
}

// View::frame's application of a frame's output (app/view.rs), and Runner::frame's badge: the
// decorations, position and size first, then showing a window after its first frame, the cursor,
// the title, full screen, always on top, click through, minimize, maximize, focus, attention, the
// system's window drag, the title bar's double click, the window menu, the file dialog, the
// appearance, the clipboard, the badge, and hiding and closing. The runner's layout size follows
// a resize at once, so the next software frame uses it without waiting for an OS resize event.
// Returns false only if a native call failed.
pub fn app_runner_native_t.apply_frame_output(*self, ptr<frame_output_t> out):bool {
    if !self.has_window { return false }
    var ok = true
    var ctx = &self.runner.ui.ctx
    // Apply before a size request so it includes the right frame; a repeated request is no change
    // (decoration_change).
    var change = app_view_decoration_change(self.decorations, out.has_decorations, out.decorations, self.transparent)
    if change[0] {
        self.decorations = change[1]
        if !self.apply_decorations() { ok = false }
    }
    // Placed before it shows, so as not to show where it was first.
    if out.has_window_position {
        var screens = platform_screens_of(self.handle, !app_view_windows())
        var to = platform_screens_position_at(screens, out.window_x, out.window_y, !app_view_windows())
        screens.deinit()
        if !platform_native_window_set_position(self.handle, to.x as i32, to.y as i32) { ok = false }
        self.sync_position()
    }
    var resized = false
    if out.has_window_size {
        var ww = out.window_w as i32
        var wh = out.window_h as i32
        if ww > 0 && wh > 0 {
            resized = out.window_w != self.runner.width || out.window_h != self.runner.height
            if !platform_native_window_resize(self.handle, ww, wh) { ok = false }
            self.runner.width = out.window_w
            self.runner.height = out.window_h
            self.rebuild_renderer()
            self.sync_maximized()
        }
    }
    // Resized by its first frame, it shows with the next, drawn at that size; only once, for a
    // frame that resizes it each time.
    if self.has_options {
        var wait = !self.shown && resized && !self.held
        if wait { self.held = true }
        // It shows once the window it is over, if any, has (parent_shown).
        if !self.shown && !wait && !self.parent_waiting { self.show() }
    }
    // View::sync_ime: the input method follows whether the interface takes text, its candidates
    // the text being composed; without, a composition is dropped.
    if !out.ime { ctx.input.set_preedit('') }
    var zoom_ime = ctx.zoom()
    var area = out.ime_area
    area = render.rect_new(area.x * zoom_ime, area.y * zoom_ime, area.w * zoom_ime, area.h * zoom_ime)
    if out.ime_restart { platform_native_set_ime(self.handle, false, false, area) }
    platform_native_set_ime(self.handle, out.ime, out.has_ime_area, area)
    if out.cursor != self.cursor {
        if !platform_native_window_set_cursor(self.handle, out.cursor) { ok = false }
        self.cursor = out.cursor
    }
    if out.has_title {
        if !platform_native_window_set_title(self.handle, out.title) { ok = false }
    }
    if out.has_fullscreen {
        if !platform_native_window_set_fullscreen(self.handle, out.fullscreen) { ok = false }
    }
    if out.has_always_on_top {
        if !platform_native_window_set_always_on_top(self.handle, out.always_on_top) { ok = false }
    }
    if !self.set_click_through(out.has_click_through, out.click_through) { ok = false }
    if out.minimize_window {
        if !platform_minimize(self.handle) { ok = false }
    }
    if out.has_window_maximized {
        if !platform_native_window_set_maximized(self.handle, out.window_maximized) { ok = false }
    }
    // platform::focus_window: restored if minimized, then brought to the front.
    if out.focus_window {
        if platform_native_window_is_minimized(self.handle) { platform_native_window_set_minimized(self.handle, false) }
        if !platform_native_window_show(self.handle) { ok = false }
    }
    // Asking again every frame does not restart the request; a focused window does not ask.
    if out.has_attention {
        var asked = self.attention.ask(out.attention_has, out.attention)
        if asked[0] {
            if !platform_native_request_attention(self.handle, asked[1], asked[2]) { ok = false }
        }
    }
    if out.drag_window {
        platform_native_window_drag(self.handle)
        // The system moves the window and keeps the release.
        ctx.input.down = false
    }
    if out.title_bar_double_click {
        if !platform_title_bar_double_click(self.handle) { ok = false }
    }
    if out.has_window_menu {
        // In the window's pixels: the interface's times its zoom, times the screen's scale.
        var zoom = ctx.zoom()
        var scale = self.runner.scale
        platform_native_window_show_menu(self.handle, (out.window_menu_x * zoom * scale) as i32, (out.window_menu_y * zoom * scale) as i32)
    }
    // One file dialog per window at a time.
    if out.has_file_dialog && !self.dialog_open {
        self.dialog_requests += 1
        self.dialog_open = true
        self.dialog_request = self.dialog_requests
        self.dialog_id = out.file_dialog_id
        out.has_file_dialog = false
        platform_native_show_file_dialog(self.handle, self.dialog_request, out.file_dialog)
    }
    var appearance = ctx.appearance()
    if appearance != self.appearance {
        self.appearance = appearance
        platform_native_window_set_theme(self.handle, appearance)
        ctx.set_system_dark(platform_native_system_dark(self.handle))
        ctx.repaint = true
    }
    if out.has_clipboard { platform_native_set_clipboard_text(out.clipboard) }
    if out.has_clipboard_image {
        platform_native_set_clipboard_image(out.clipboard_image)
        out.clipboard_image.png_data.deinit()
        out.clipboard_image = clipboard_image_none()
        self.runner.last_output.clipboard_image = clipboard_image_none()
    }
    if out.has_drag_out {
        out.drag_out.deinit()
        out.drag_out = drag_out_none()
        self.runner.last_output.drag_out = drag_out_none()
    }
    // Runner::frame: the screens are watched once the app reads them.
    if !self.screens_watched && ctx.window_state.monitors_read {
        self.screens_watched = true
        platform_native_watch_screens()
    }
    // Runner::frame: the application badge, for all windows, when it changed.
    if out.has_badge && (out.badge_has != self.badge_has || (out.badge_has && out.badge != self.badge)) {
        self.badge_has = out.badge_has
        // The text is the interface's until the next one.
        self.badge.deinit()
        self.badge = ''
        if out.badge.len() > 0 { self.badge = string.alloc(&ac.heap, out.badge.ref(), out.badge.len()) }
        var theme = ctx.theme()
        platform_native_set_badge(self.badge_has, self.badge, theme.danger, theme.danger_foreground)
    }
    // The multi-window runner hides and closes windows itself (Runner::frame's requests).
    if self.runner.managed { return ok }
    if out.hide_window {
        if !self.hide_native_window() { ok = false }
    }
    if !self.runner.window_open { self.close_native_window() }
    return ok
}

// Step the runner, apply frame window requests, and present drawn frames.
pub fn app_runner_native_t.step_integrated(*self, f64 now):frame_output_t {
    var out = self.step(now)
    if self.has_window { self.apply_frame_output(&out) }
    return out
}
