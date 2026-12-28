mod core

import cpui.render as render

// Ui's input queries of crates/cpui/src/ui.rs: Ui::pointer, key_pressed_on, back_pressed,
// forward_pressed, ime_on, set_ime_caret, pinch_on, input, key_pressed, take_key and
// shortcut_pressed. The Ime they hand out is in ui_canvas.x; the pinch routing they read is in
// context_pinch.x.

// Ui::pointer: the pointer position in logical pixels, `false` outside the window.
//
// Moving the pointer asks for a frame when the hovered widget changes, while a button is held, and
// over a canvas or custom area that tracks the pointer; a move inside one widget otherwise leaves
// this position as it was.
pub fn ui_core_t.pointer(*self):(bool, f32, f32) {
    return (self.ctx.input.has_pointer, self.ctx.input.pointer_x, self.ctx.input.pointer_y)
}

// Ui::key_pressed_on: whether `key` was pressed while the widget of `response` had focus. For a
// canvas that takes keys, and for any widget with keys it does not handle itself.
pub fn ui_core_t.key_pressed_on(*self, ui_core_response_t response, int key):bool {
    if !response.focused || !self.ctx.has_focus(response.id) { return false }
    return ui_input_has_key(self.ctx.input.widget_keys(), key)
}

// Ui::back_pressed: the Back button of a mouse or a keyboard was pressed, for going back in a
// history.
pub fn ui_core_t.back_pressed(*self):bool {
    return self.ctx.input.back
}

// Ui::forward_pressed: the Forward button of a mouse or a keyboard was pressed, for going forward
// in a history.
pub fn ui_core_t.forward_pressed(*self):bool {
    return self.ctx.input.forward
}

// Ui::ime_on: the text the canvas or custom area of `response` receives: typed, pasted and composed
// with an input method. `false` unless it takes text (ime) and has focus.
pub fn ui_core_t.ime_on(*self, ui_core_response_t response):(bool, ui_ime_t) {
    var st = &self.ctx.text_inputs
    if !st.ime_set || !response.focused || st.ime_id != response.id { return (false, ui_ime_t{}) }
    return (true, ui_ime_t{input: &self.ctx.input})
}

// Ui::set_ime_caret: tells the input method where the caret of the canvas or custom area of
// `response` is, in its own coordinates: the candidate window opens next to `rect` without
// covering it. Without it, candidates open at the whole widget. Does nothing unless the widget
// takes text this frame.
pub fn ui_core_t.set_ime_caret(*self, ui_core_response_t response, render.rect_t rect):void {
    var st = &self.ctx.text_inputs
    if st.ime_set && response.focused && st.ime_id == response.id {
        st.ime_caret = rect
    }
}

// Ui::pinch_on: the pinch zooming the widget of `response` this frame: two fingers moving apart or
// together over it, or Command (Control outside Apple platforms) with the wheel, which then does
// not scroll. Its center is from the widget's top left.
//
// Asking makes the widget take pinches from the next frame on, while it keeps asking; the topmost
// one under a pinch takes it.
pub fn ui_core_t.pinch_on(*self, ui_core_response_t response):(bool, pinch_t) {
    self.ctx.pinchers.push(response.id)
    if !self.ctx.input.has_pinch || !self.ctx.has_pinched || self.ctx.pinched != response.id {
        return (false, pinch_t{})
    }
    var pinch = self.ctx.input.pinch
    var at = response.rect()
    return (true, pinch_t{factor: pinch.factor, center_x: pinch.center_x - at.x, center_y: pinch.center_y - at.y})
}

// Ui::focus: focuses the widget of `response` (this or the previous frame) and scrolls it into
// view. Widgets that cannot take focus ignore it; one outside an open modal waits for it.
pub fn ui_core_t.focus(*self, ui_core_response_t response):void {
    if !self.inert { self.ctx.request_widget_focus(response.id) }
}

// Ui::clear_focus: takes the keyboard from the focused widget, for an app that reads the keys
// itself. A request waiting for a modal is dropped; an open menu keeps its item focused.
pub fn ui_core_t.clear_focus(*self):void {
    if !self.inert { self.ctx.clear_focus() }
}

// Ui::scroll_into_view: scrolls the enclosing scroll areas minimally to show the widget of
// `response`, without focusing it.
pub fn ui_core_t.scroll_into_view(*self, ui_core_response_t response):void {
    self.ctx.has_reveal = true
    self.ctx.reveal = response.id
}

// Ui::input: this frame's input: the pointer, the keys pressed, whether Shift is held.
pub fn ui_core_t.input(*self):ptr<input_frame_t> {
    return &self.ctx.input
}

// Ui::key_pressed: whether `key` was pressed and not handled by the focused widget or an open
// popup. Text editing keys, button Space/Enter and popup Escape are excluded in any call order.
pub fn ui_core_t.key_pressed(*self, int key):bool {
    return ui_input_has_key(self.ctx.input.keys, key) && !self.ctx.key_claimed(key)
}

// Ui::take_key: whether `key` was pressed, and takes it, even from the focused widget: widgets
// declared after this call in the pass, and key_pressed, no longer see it. Widgets declared before
// it already handled it.
pub fn ui_core_t.take_key(*self, int key):bool {
    var input = &self.ctx.input
    var pressed = ui_input_has_key(input.keys, key)
    // keys.retain(|&k| k != key)
    var kept = 0
    var i = 0
    for i < input.keys.len() {
        var k = input.keys[i]
        if k != key {
            input.keys[kept] = k
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&input.keys, kept)
    // shortcuts.retain(|s| s.key != KeyCode::Named(key))
    kept = 0
    i = 0
    for i < input.shortcuts.len() {
        var s = input.shortcuts[i]
        if s.key.kind != 1 || s.key.named != key {
            input.shortcuts[kept] = s
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&input.shortcuts, kept)
    return pressed
}

// Ui::shortcut_pressed: whether `shortcut` was pressed and not handled by the focused widget or a
// popup. Excludes Command + A and plain characters in a text input and Enter on a button.
pub fn ui_core_t.shortcut_pressed(*self, shortcut_t shortcut, bool is_apple):bool {
    var shortcuts = self.ctx.input.shortcuts
    var i = 0
    for i < shortcuts.len() {
        if app_runner_shortcut_eq(shortcuts[i], shortcut) {
            return !self.ctx.shortcut_claimed(shortcut, is_apple)
        }
        i += 1
    }
    return false
}

// `keys` contains `key`.
fn ui_input_has_key(vec<int> keys, int key):bool {
    var i = 0
    for i < keys.len() {
        if keys[i] == key { return true }
        i += 1
    }
    return false
}
