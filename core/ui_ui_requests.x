mod core

// The app's requests and queries of crates/cpui/src/ui.rs that are not widgets: the clipboard
// (copy_text, copy_image, clipboard_text, clipboard_image), the window's size and scale, the time
// since the first frame, and redraws (request_repaint, request_repaint_after).

// Ui::copy_text: puts `text` on the system clipboard after this frame, in place of anything copied
// earlier in the frame.
pub fn ui_core_t.copy_text(*self, string text):void {
    self.ctx.copy_text(text)
}

// Ui::copy_image: puts `image` on the system clipboard after this frame, in place of anything
// copied earlier in the frame.
pub fn ui_core_t.copy_image(*self, clipboard_image_t image):void {
    self.ctx.copy_image(image)
}

// Ui::clipboard_text: the text on the clipboard, what this frame copied if it copied anything:
// none if that was an image. Reads the system's otherwise.
pub fn ui_core_t.clipboard_text(*self):(bool, string) {
    if self.ctx.has_clipboard { return (true, self.ctx.clipboard) }
    if self.ctx.has_clipboard_image { return (false, '') }
    return platform_native_clipboard_text()
}

// Ui::clipboard_image: the image on the clipboard, what this frame copied if it copied anything:
// none if that was text. Reads the system's otherwise.
pub fn ui_core_t.clipboard_image(*self):(bool, clipboard_image_t) {
    if self.ctx.has_clipboard_image { return (true, self.ctx.clipboard_image) }
    if self.ctx.has_clipboard { return (false, clipboard_image_none()) }
    var read = platform_native_clipboard_image()
    return (read.ok, read.image)
}

// Ui::window_size: the window's size in logical pixels.
pub fn ui_core_t.window_size(*self):(f32, f32) {
    return self.logical_size()
}

// Ui::scale_factor: physical pixels per logical pixel: 2 on a Retina screen.
pub fn ui_core_t.scale_factor(*self):f32 {
    // The renderer's scale (ui.rs renderer.scale()), known before the Ui is built; the context's
    // layout scale follows only after it.
    if self.window_scale > 0.0 { return self.window_scale }
    return self.ctx.layout_scale
}

// Ui::elapsed: the time since the first frame, in seconds, by the frame's clock.
pub fn ui_core_t.elapsed(*self):f64 {
    var since = self.ctx.now() - self.ctx.epoch
    if since < 0.0 { return 0.0 }
    return since
}

// Ui::request_repaint: draws another frame after this one, as an animation does.
pub fn ui_core_t.request_repaint(*self):void {
    self.ctx.repaint = true
}

// Ui::request_repaint_after: draws a frame `delay` seconds from now, unless one is drawn before;
// the earliest of a frame's requests counts.
pub fn ui_core_t.request_repaint_after(*self, f64 delay):void {
    self.ctx.wake_at(self.ctx.now() + delay)
}

// Context::now: the frame's time.
pub fn context_core_t.now(*self):f64 {
    return self.last_time
}
