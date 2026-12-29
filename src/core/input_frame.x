mod core

import allocator as ac

// Partial port of crates/cpui/src/input.rs Input frame state: pointer/buttons,
// scroll, pinch, modifiers, keys/shortcuts vectors, push_key/push_shortcut,
// pinch_by and end_frame, the order keys and text arrived in (key_text, hold_later and the held
// text and keys release_held restores), the held focus input (hold_for_focus, release_held,
// widget_keys/widget_text/widget_pasted, keyboard_origin, finish_frame).
// Dropped files remain pending.

// Input's FocusInputPhase.
pub const FOCUS_INPUT_READY = 0
pub const FOCUS_INPUT_HELD = 1
pub const FOCUS_INPUT_REPLAYING = 2
pub const FOCUS_INPUT_SPENT = 3

// An entry of Input::key_text: a key added with push_key and the length `text` had then.
pub type input_key_at_t = struct {
    int key
    int at
}

pub type input_frame_t = struct {
    bool has_pointer
    f32 pointer_x
    f32 pointer_y
    bool pressed
    bool released
    bool down
    bool secondary
    bool middle_pressed
    bool middle_released
    bool middle_down
    bool back
    bool forward
    bool cancel
    f32 scroll
    f32 scroll_x
    bool scroll_notches
    bool scroll_began
    // Input::scroll_ended: a trackpad gesture or its momentum ended this frame, where the platform
    // tells. Input::scroll_at: when the first scroll of this frame arrived (none: the frame time).
    bool scroll_ended
    bool has_scroll_at
    f64 scroll_at
    bool touch_scroll
    bool touch
    bool shift
    bool command
    vec<int> keys
    vec<shortcut_t> shortcuts
    bool has_pinch
    pinch_t pinch
    bool wheel_control
    string text
    string preedit
    bool has_preedit_cursor
    int preedit_start
    int preedit_end
    // The command key convention of the pushed shortcuts (push_shortcut), for Shortcut::pastes.
    bool is_apple
    // Input::held_focus (HeldFocusInput): the keyboard input held while a focus request is
    // validated. Rust keeps a paste flag; the paste shortcuts are kept so widget_input can paste.
    string held_focus_text
    vec<int> held_focus_keys
    vec<shortcut_t> held_focus_paste
    int focus_phase
    // Input::drag_ended: how a drag out of the window ended (DRAG_END_*), from the system.
    bool has_drag_ended
    int drag_ended
    // Input::key_text: the keys added with push_key, each with the length `text` had then.
    vec<input_key_at_t> key_text
    // Input::held_text and held_keys: text and keys held back for a later pass, as in `text` and
    // `key_text`.
    string held_text
    vec<input_key_at_t> held_keys
    // Input::dropped, file_hover, dropped_text and text_hover: files and text dropped onto the
    // window this frame, and whether either is being dragged over it.
    vec<string> dropped
    bool file_hover
    bool has_dropped_text
    string dropped_text
    bool text_hover
    // Input::file_dialog and file_dialog_unavailable: the id and chosen paths of a file dialog that
    // closed (no paths when cancelled), or the id of one the system could not show
    // (FrameOutput::file_dialog).
    bool has_file_dialog
    u64 file_dialog_id
    vec<string> file_dialog_paths
    bool has_file_dialog_unavailable
    u64 file_dialog_unavailable
}

pub fn input_frame_new():input_frame_t {
    return input_frame_t{
        keys: vec<int>.alloc(&ac.heap, 0, 0),
        shortcuts: vec<shortcut_t>.alloc(&ac.heap, shortcut_t{}, 0),
        text: '',
        preedit: '',
        held_focus_text: '',
        held_focus_keys: vec<int>.alloc(&ac.heap, 0, 0),
        held_focus_paste: vec<shortcut_t>.alloc(&ac.heap, shortcut_t{}, 0),
        key_text: vec<input_key_at_t>.alloc(&ac.heap, input_key_at_t{}, 0),
        held_text: '',
        held_keys: vec<input_key_at_t>.alloc(&ac.heap, input_key_at_t{}, 0),
        dropped: vec<string>.alloc(&ac.heap, '', 0),
        dropped_text: '',
        file_dialog_paths: vec<string>.alloc(&ac.heap, '', 0),
    }
}
pub fn input_frame_t.pinch_by(*self, f32 factor, f32 center_x, f32 center_y):void {
    var r = input_pinch_by(self.has_pinch, self.pinch, factor, center_x, center_y)
    self.has_pinch = r.has
    self.pinch = r.value
}

// Input::push_key: adds an editing key pressed after the text typed so far.
//
// Keys and text apply in the order they arrived: Backspace and then `x` replace the character
// before the caret, and text typed after Tab goes to the next widget. Text that follows a key is
// taken in a later pass of the frame, once the key has taken effect. A key pushed onto `keys`
// directly comes after the text typed before the first key added with this method.
pub fn input_frame_t.push_key(*self, int key):void {
    self.keys.push(key)
    self.key_text.push(input_key_at_t{key: key, at: self.text.len()})
}

// Input::push_shortcut: adds a key pressed with the modifier keys held, as a window delivers it:
// the shortcut itself, the editing key it stands for, and the space the Space key types.
pub fn input_frame_t.push_shortcut(*self, shortcut_t shortcut, bool is_apple):void {
    self.shortcuts.push(shortcut)
    self.is_apple = is_apple
    if shortcut.pastes(is_apple) { return }
    var key = shortcut.editing(is_apple)
    if key >= 0 {
        self.push_key(key)
        if key == KEY_SPACE { self.push_text(' ') }
    }
}
pub fn input_frame_t.end_frame(*self):void {
    // Input::end_frame: a replayed focus hold is spent.
    if self.focus_phase == FOCUS_INPUT_REPLAYING {
        self.focus_phase = FOCUS_INPUT_SPENT
        self.held_focus_text.deinit()
        self.held_focus_text = ''
        frame_vec_clear(&self.held_focus_keys)
        frame_vec_clear(&self.held_focus_paste)
    }
    self.pressed = false
    self.released = false
    self.cancel = false
    self.has_drag_ended = false
    self.secondary = false
    self.middle_pressed = false
    self.middle_released = false
    self.back = false
    self.forward = false
    self.scroll = 0.0
    self.scroll_x = 0.0
    self.touch_scroll = false
    self.scroll_notches = false
    self.scroll_began = false
    self.scroll_ended = false
    self.has_scroll_at = false
    self.has_pinch = false
    self.wheel_control = false
    // Vec::clear and String::clear: emptied, their buffers kept.
    frame_vec_clear(&self.keys)
    frame_vec_clear(&self.key_text)
    for i in 0..self.dropped.len() { self.dropped[i].deinit() }
    frame_vec_clear(&self.dropped)
    self.has_dropped_text = false
    self.dropped_text.deinit()
    self.dropped_text = ''
    self.has_file_dialog = false
    self.has_file_dialog_unavailable = false
    frame_vec_clear(&self.shortcuts)
    self.clear_text()
}

// String::push_str.
fn input_frame_append(ptr<string> text, anyptr data, int n):void {
    if n <= 0 { return }
    var len = (*text).len()
    edit_string_splice(text, len, len, data, n)
}

pub fn input_frame_t.push_text(*self, string suffix):void {
    input_frame_append(&self.text, suffix.ref(), suffix.len())
}
pub fn input_frame_t.clear_text(*self):void {
    if self.text.len() == 0 { return }
    self.text.deinit()
    self.text = ''
}

// A copy of `text`, as the system replaces its own while a frame may still have to come.
pub fn input_frame_t.set_preedit(*self, string text):void {
    self.preedit.deinit()
    self.preedit = ''
    input_frame_append(&self.preedit, text.ref(), text.len())
}

// Input::hold_later: holds back what arrived after the first key that later input has to follow: a
// key with text after it, or Tab with anything after it. Space is not one, as its text comes with
// it.
pub fn input_frame_t.hold_later(*self):void {
    var text_len = self.text.len()
    var count = self.key_text.len()
    var split = -1
    for var n = 0; n < count; n += 1 {
        var key = self.key_text[n].key
        if key != KEY_SPACE {
            var at = self.key_text[n].at
            // The text length at the next key that is not Space, else all of the text.
            var next = text_len
            for var j = n + 1; j < count; j += 1 {
                if self.key_text[j].key != KEY_SPACE {
                    next = self.key_text[j].at
                    break
                }
            }
            if next > at || (key == KEY_TAB && (n + 1 < count || at < text_len)) {
                split = n
                break
            }
        }
    }
    if split < 0 { return }
    var at = self.key_text[split].at
    if at > text_len { at = text_len }
    // The held keys are the last of `keys` that match them; keys pushed directly stay.
    var end = self.keys.len()
    var k = count - 1
    for k > split {
        var key = self.key_text[k].key
        var i = end - 1
        for i >= 0 {
            if self.keys[i] == key { break }
            i -= 1
        }
        if i >= 0 {
            // Vec::remove
            var m = i
            for m + 1 < self.keys.len() {
                self.keys[m] = self.keys[m + 1]
                m += 1
            }
            frame_vec_truncate(&self.keys, self.keys.len() - 1)
            end = i
        }
        k -= 1
    }
    k = split + 1
    for k < count {
        var later = self.key_text[k]
        self.held_keys.push(input_key_at_t{key: later.key, at: later.at - at})
        k += 1
    }
    frame_vec_truncate(&self.key_text, split + 1)
    if at < text_len {
        input_frame_append(&self.held_text, (self.text.ref() as int + at) as anyptr, text_len - at)
        // String::truncate
        var kept = string.alloc(&ac.heap, self.text.ref(), at)
        self.text.deinit()
        self.text = kept
    }
}

// Whether a shortcut of this frame pastes.
fn input_frame_t.pastes(*self):bool {
    for var i = 0; i < self.shortcuts.len(); i += 1 {
        if self.shortcuts[i].pastes(self.is_apple) { return true }
    }
    return false
}

// Input::hold_for_focus: holds the current keyboard input (but not the shortcut that asked for
// focus). It is restored before input that was already held for a later action such as Tab.
pub fn input_frame_t.hold_for_focus(*self, u64 claimed):bool {
    if self.focus_phase != FOCUS_INPUT_READY { return false }
    var paste = self.pastes()
    var has_text = self.text.len() > 0 || paste
    // Do not replay input that an earlier widget in this build already took.
    if !has_text && self.keys.len() == 0 { return false }
    if has_text && keyset_claims_text(claimed) { return false }
    for var i = 0; i < self.keys.len(); i += 1 {
        if keyset_contains(claimed, self.keys[i]) { return false }
    }
    // mem::swap of text and keys with the (empty) held ones.
    var text = self.text
    self.text = self.held_focus_text
    self.held_focus_text = text
    var keys = self.keys
    self.keys = self.held_focus_keys
    self.held_focus_keys = keys
    frame_vec_clear(&self.key_text)
    // shortcuts.retain(!pastes): the paste ones are held.
    if paste {
        var kept = 0
        for var i = 0; i < self.shortcuts.len(); i += 1 {
            var sc = self.shortcuts[i]
            if sc.pastes(self.is_apple) {
                self.held_focus_paste.push(sc)
            } else {
                self.shortcuts[kept] = sc
                kept += 1
            }
        }
        frame_vec_truncate(&self.shortcuts, kept)
    }
    self.focus_phase = FOCUS_INPUT_HELD
    return true
}

// Input::has_held: a focus hold, or text and keys hold_later held back.
pub fn input_frame_t.has_held(*self):bool {
    return self.has_held_focus() || self.held_text.len() > 0 || self.held_keys.len() > 0
}

pub fn input_frame_t.has_held_focus(*self):bool {
    return self.focus_phase == FOCUS_INPUT_HELD
}

// Input::widget_keys: focus replay is delivered only to the keyboard handler, not to the app's
// event stream (keys, text, shortcuts).
pub fn input_frame_t.widget_keys(*self):vec<int> {
    if self.focus_phase == FOCUS_INPUT_REPLAYING { return self.held_focus_keys }
    return self.keys
}

// Whether nothing came in, but for where the pointer is.
fn input_frame_t.quiet(*self):bool {
    if self.pressed || self.released || self.down || self.secondary || self.middle_pressed || self.middle_released || self.back || self.forward || self.cancel { return false }
    if self.scroll != 0.0 || self.scroll_x != 0.0 || self.scroll_began || self.scroll_ended || self.has_pinch || self.has_drag_ended { return false }
    if self.keys.len() > 0 || self.key_text.len() > 0 || self.shortcuts.len() > 0 || self.text.len() > 0 || self.has_held() { return false }
    return self.dropped.len() == 0 && !self.has_dropped_text && !self.has_file_dialog && !self.has_file_dialog_unavailable
}

// Whether Tab is among the keys, pressed now or held back until the focus is known.
fn input_frame_t.brings_tab(*self):bool {
    for var i = 0; i < self.keys.len(); i += 1 {
        if self.keys[i] == KEY_TAB { return true }
    }
    for var i = 0; i < self.held_focus_keys.len(); i += 1 {
        if self.held_focus_keys[i] == KEY_TAB { return true }
    }
    return false
}

pub fn input_frame_t.widget_keys_mut(*self):ptr<vec<int>> {
    if self.focus_phase == FOCUS_INPUT_REPLAYING { return &self.held_focus_keys }
    return &self.keys
}

pub fn input_frame_t.widget_text(*self):string {
    if self.focus_phase == FOCUS_INPUT_REPLAYING { return self.held_focus_text }
    return self.text
}

pub fn input_frame_t.widget_pasted(*self):bool {
    if self.focus_phase == FOCUS_INPUT_REPLAYING { return self.held_focus_paste.len() > 0 }
    return self.pastes()
}

// The frame a widget's keyboard handler reads : while the focus hold replays, its keys,
// text and paste shortcuts.
pub fn input_frame_t.widget_input(*self):input_frame_t {
    var out = *self
    if self.focus_phase == FOCUS_INPUT_REPLAYING {
        out.keys = self.held_focus_keys
        out.text = self.held_focus_text
        out.shortcuts = self.held_focus_paste
    }
    return out
}

// Input::keyboard_origin
pub fn input_frame_t.keyboard_origin(*self):bool {
    return self.shortcuts.len() > 0 || self.keys.len() > 0 || self.held_focus_keys.len() > 0 || self.held_focus_paste.len() > 0
}

// Input::release_held: the focus hold is replayed in the next pass; otherwise the input held back
// by hold_later is restored, after end_frame. Returns whether there was any.
pub fn input_frame_t.release_held(*self):bool {
    if self.has_held_focus() {
        self.focus_phase = FOCUS_INPUT_REPLAYING
        return true
    }
    if self.held_text.len() == 0 && self.held_keys.len() == 0 { return false }
    var text = self.text
    self.text = self.held_text
    self.held_text = text
    var key_text = self.key_text
    self.key_text = self.held_keys
    self.held_keys = key_text
    for var i = 0; i < self.key_text.len(); i += 1 {
        self.keys.push(self.key_text[i].key)
    }
    return true
}

// Input::finish_frame: clears the frame's events and resets the focus hold for the next frame,
// unless validation is still pending; the input held for a later pass is the next frame's.
pub fn input_frame_t.finish_frame(*self):void {
    self.end_frame()
    if !self.has_held_focus() {
        self.focus_phase = FOCUS_INPUT_READY
        self.release_held()
    }
}

fn input_frame_t.deinit(*self):void {
    for i in 0..self.dropped.len() { self.dropped[i].deinit() }
    for i in 0..self.file_dialog_paths.len() { self.file_dialog_paths[i].deinit() }
    self.keys.deinit()
    self.shortcuts.deinit()
    self.text.deinit()
    self.preedit.deinit()
    self.held_focus_text.deinit()
    self.held_focus_keys.deinit()
    self.held_focus_paste.deinit()
    self.key_text.deinit()
    self.held_text.deinit()
    self.held_keys.deinit()
    self.dropped.deinit()
    self.dropped_text.deinit()
    self.file_dialog_paths.deinit()
}
