mod core

import libc
import reflect.{vec_t}

// Context's window requests (context.rs, window.rs, ui.rs): the title and the badge, kept as
// Shown text, the one-frame requests FrameOutput carries (fullscreen, always on top, decorations,
// click through, position, size, maximized, attention), what was dropped onto the window, and the
// Waker.

// The title and badge are context_shown_t (core/context_shown.x).

// Waker: wakes the app from elsewhere, as when work done off the frame has a result to show.
pub type waker_t = struct {
    bool has
    fn():void wake_fn
}

// A Waker that wakes nothing, until a window's runner sets one.
pub fn waker_none_fn():void {
}

pub fn waker_none():waker_t {
    return waker_t{has: false, wake_fn: waker_none_fn}
}

pub fn waker_new(fn():void wake):waker_t {
    return waker_t{has: true, wake_fn: wake}
}

// Waker::wake: asks for a frame.
pub fn waker_t.wake(self):void {
    if self.has { self.wake_fn() }
}

pub type context_window_requests_t = struct {
    context_shown_t title
    context_shown_t badge
    bool has_fullscreen
    bool fullscreen
    bool has_always_on_top
    bool always_on_top
    bool has_decorations
    bool decorations
    bool has_click_through
    bool click_through
    bool has_move
    f32 move_x
    f32 move_y
    bool has_resize
    f32 resize_w
    f32 resize_h
    bool has_maximize
    bool maximize
    // Some(Some(attention)) is has_attention && attention_has; Some(None) cancels.
    bool has_attention
    bool attention_has
    int attention
    // The Waker, boxed: a struct holding a fn must name it, and the context is built as {}.
    ptr<waker_t> waker
}

// Context::finish_output's part for the window: the requests of this frame, taken, and the title
// and badge when they changed.
pub fn context_window_requests_t.take_into(*self, ptr<frame_output_t> out):void {
    var title = self.title.take_change()
    if title[0] && title[1] {
        out.has_title = true
        out.title = title[2]
    }
    var badge = self.badge.take_change()
    if badge[0] {
        out.has_badge = true
        out.badge_has = badge[1]
        out.badge = badge[2]
    }
    out.has_fullscreen = self.has_fullscreen
    out.fullscreen = self.fullscreen
    out.has_always_on_top = self.has_always_on_top
    out.always_on_top = self.always_on_top
    out.has_decorations = self.has_decorations
    out.decorations = self.decorations
    out.has_click_through = self.has_click_through
    out.click_through = self.click_through
    out.has_window_position = self.has_move
    out.window_x = self.move_x
    out.window_y = self.move_y
    out.has_window_size = self.has_resize
    out.window_w = self.resize_w
    out.window_h = self.resize_h
    out.has_window_maximized = self.has_maximize
    out.window_maximized = self.maximize
    out.has_attention = self.has_attention
    out.attention_has = self.attention_has
    out.attention = self.attention
    self.has_fullscreen = false
    self.has_always_on_top = false
    self.has_decorations = false
    self.has_click_through = false
    self.has_move = false
    self.has_resize = false
    self.has_maximize = false
    self.has_attention = false
}

// ---- Ui ----

// Ui::set_title: the window's title. Set every frame if need be: only a change reaches the window.
pub fn ui_core_t.set_title(*self, string title):void {
    self.ctx.window_requests.title.set(title)
}

// Ui::set_title of formatted text, as `ui.set_title(format_args!(...))`: what write_* put in
// Context::strings since `mark`. Kept as a copy, made only when the title changed.
pub fn ui_core_t.set_title_written(*self, u32 mark):void {
    var header = vec_t{}
    var text = self.text_view(&header, ui_core_range_t{start: mark, end: self.text_mark()})
    self.ctx.window_requests.title.set_copied(text)
}

// Ui::set_fullscreen: makes the window fill the screen, or leave it.
pub fn ui_core_t.set_fullscreen(*self, bool fullscreen):void {
    self.ctx.window_requests.has_fullscreen = true
    self.ctx.window_requests.fullscreen = fullscreen
}

// Ui::set_always_on_top: keeps the window above the others, or lets it go behind them.
pub fn ui_core_t.set_always_on_top(*self, bool always_on_top):void {
    self.ctx.window_requests.has_always_on_top = true
    self.ctx.window_requests.always_on_top = always_on_top
}

// Ui::set_window_position: moves the window's top-left corner to (x, y) logical pixels.
pub fn ui_core_t.set_window_position(*self, f32 x, f32 y):void {
    self.ctx.window_requests.has_move = true
    self.ctx.window_requests.move_x = x
    self.ctx.window_requests.move_y = y
}

// Ui::set_window_size: resizes the window's content to `width` by `height` logical pixels.
pub fn ui_core_t.set_window_size(*self, f32 width, f32 height):void {
    self.ctx.window_requests.has_resize = true
    self.ctx.window_requests.resize_w = width
    self.ctx.window_requests.resize_h = height
}

// Ui::set_window_maximized: maximizes the window, or restores it.
pub fn ui_core_t.set_window_maximized(*self, bool maximized):void {
    self.ctx.window_requests.has_maximize = true
    self.ctx.window_requests.maximize = maximized
}

// Ui::set_decorations: shows or hides the system's title bar and border.
pub fn ui_core_t.set_decorations(*self, bool decorations):void {
    self.ctx.window_requests.has_decorations = true
    self.ctx.window_requests.decorations = decorations
}

// Ui::set_click_through: lets presses pass through the window to what is behind it.
pub fn ui_core_t.set_click_through(*self, bool click_through):void {
    self.ctx.window_requests.has_click_through = true
    self.ctx.window_requests.click_through = click_through
}

// Ui::request_attention: asks the user to look at the window (ATTENTION_*), as by bouncing its
// icon. The last request of a frame wins.
pub fn ui_core_t.request_attention(*self, int attention):void {
    self.ctx.window_requests.has_attention = true
    self.ctx.window_requests.attention_has = true
    self.ctx.window_requests.attention = attention
}

// Ui::cancel_attention: withdraws a request for attention.
pub fn ui_core_t.cancel_attention(*self):void {
    self.ctx.window_requests.has_attention = true
    self.ctx.window_requests.attention_has = false
    self.ctx.window_requests.attention = 0
}

// Ui::set_badge: shows `text` on the app's icon, as a count of unread items. Set every frame if
// need be: only a change reaches the system.
pub fn ui_core_t.set_badge(*self, string text):void {
    self.ctx.window_requests.badge.set(text)
}

// Ui::set_badge of formatted text, as `ui.set_badge(count)`: what write_* put in Context::strings
// since `mark`. Kept as a copy, made only when the badge changed.
pub fn ui_core_t.set_badge_written(*self, u32 mark):void {
    var header = vec_t{}
    var text = self.text_view(&header, ui_core_range_t{start: mark, end: self.text_mark()})
    self.ctx.window_requests.badge.set_copied(text)
}

// Ui::clear_badge: takes the badge off the app's icon.
pub fn ui_core_t.clear_badge(*self):void {
    self.ctx.window_requests.badge.clear()
}

// Ui::waker: wakes the app from elsewhere.
pub fn ui_core_t.waker(*self):waker_t {
    if self.ctx.window_requests.waker == null { return waker_none() }
    return *self.ctx.window_requests.waker
}

// Context::set_waker: what waking the app calls; a window's runner sets it.
pub fn context_core_t.set_waker(*self, waker_t waker):void {
    if self.window_requests.waker == null {
        self.window_requests.waker = libc.malloc(@sizeof(waker_t) as u64) as ptr<waker_t>
    }
    *self.window_requests.waker = waker
}

// Ui::dropped_files: the paths of the files dropped onto the window this frame. They last this frame: copy what is kept.
pub fn ui_core_t.dropped_files(*self):vec<string> {
    return self.ctx.input.dropped
}

// Ui::files_hovering: whether files are being dragged over the window.
pub fn ui_core_t.files_hovering(*self):bool {
    return self.ctx.input.file_hover
}

// Ui::dropped_text: text, such as a selection or a link, dropped onto the window this frame. It lasts this frame, as the
// files do.
pub fn ui_core_t.dropped_text(*self):(bool, string) {
    return (self.ctx.input.has_dropped_text, self.ctx.input.dropped_text)
}

// Ui::text_hovering: whether text is being dragged over the window.
pub fn ui_core_t.text_hovering(*self):bool {
    return self.ctx.input.text_hover
}
