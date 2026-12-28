mod core

import allocator as ac

// Port of crates/cpui/src/context/touch.rs: touch text selection: long press, drag handles and the
// edit menu. The Ui half, the handles and the menu, is core/ui_touch_select.x.

// End: window x, line top and line bottom of a selection end; `some` is false if not visible.
pub type touch_end_t = struct {
    bool some
    f32 x
    f32 top
    f32 bottom
}

pub fn touch_end(f32 x, f32 top, f32 bottom):touch_end_t {
    return touch_end_t{some: true, x: x, top: top, bottom: bottom}
}

// TouchSelection.
pub type touch_selection_t = struct {
    // Selectable text or input holding the selection.
    bool has_owner
    u64 owner
    // An input, whose menu has cut and paste.
    bool editable
    // Front and back.
    [touch_end_t; 2] ends
    // Only a caret: no handles; the menu has paste and select all.
    bool collapsed
    // The theme `owner` was built under, for the handles and the menu.
    bool has_theme
    theme_t theme
    // `owner` wrote the ends this pass.
    bool written
    // Text long-pressed this frame.
    bool has_long_press
    u64 long_press
    [bool; 2] has_handle
    [u64; 2] handles
    // Widgets in the edit menu.
    vec<u64> menu
    // Dragged handle (0 is front) and its point on the text.
    bool has_drag
    int drag_end
    f32 drag_x
    f32 drag_y
    // Offset from the finger to the end's line middle.
    f32 grab_x
    f32 grab_y
}

pub fn touch_selection_new():touch_selection_t {
    var t = touch_selection_t{}
    t.menu = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
    return t
}

// Whether `id` is a handle or menu widget.
pub fn touch_selection_t.contains(*self, u64 id):bool {
    if (self.has_handle[0] && self.handles[0] == id) || (self.has_handle[1] && self.handles[1] == id) { return true }
    var i = 0
    for i < self.menu.len() {
        if self.menu[i] == id { return true }
        i += 1
    }
    return false
}

// Which handle `id` is (0 is front), or -1.
fn touch_selection_t.handle_of(*self, u64 id):int {
    if self.has_handle[0] && self.handles[0] == id { return 0 }
    if self.has_handle[1] && self.handles[1] == id { return 1 }
    return -1
}

// Called by `owner`, built under `theme`; both ends are the caret if `collapsed`.
pub fn touch_selection_t.write(*self, theme_t theme, bool editable, touch_end_t front, touch_end_t back, bool collapsed):void {
    self.editable = editable
    self.ends[0] = front
    self.ends[1] = back
    self.collapsed = collapsed
    self.has_theme = true
    self.theme = theme
    self.written = true
}

// The text a long press may select in: a selectable text or an input of the last pass.
fn context_core_t.touch_on_text(*self, u64 id):bool {
    var i = 0
    for i < self.selectables.len() {
        if self.selectables[i].id == id { return true }
        i += 1
    }
    var editables = &self.text_inputs.editables
    i = 0
    for i < editables.len() {
        if (*editables)[i] == id { return true }
        i += 1
    }
    return false
}

// Context::touch_begin: frame start: long press and handle drags. A mouse press leaves touch
// selection.
pub fn context_core_t.touch_begin(*self):void {
    var input = &self.input
    self.edit_command = context_edit_command_t{}
    var touch = &self.touch
    touch.has_long_press = false
    if input.pressed && !input.touch { touch.has_owner = false }
    if input.touch && input.secondary && self.has_hot && self.touch_on_text(self.hot) {
        touch.has_long_press = true
        touch.long_press = self.hot
        self.has_secondary = false
        self.secondary = 0
    }
    if input.pressed && self.has_hot && input.has_pointer {
        var end = touch.handle_of(self.hot)
        if end >= 0 && touch.ends[end].some {
            var e = touch.ends[end]
            touch.grab_x = e.x - input.pointer_x
            touch.grab_y = (e.top + e.bottom) / (2.0 as f32) - input.pointer_y
        }
    }
    touch.has_drag = false
    if self.has_active && input.down && input.has_pointer {
        var dragged = touch.handle_of(self.active)
        if dragged >= 0 {
            touch.has_drag = true
            touch.drag_end = dragged
            touch.drag_x = input.pointer_x + touch.grab_x
            touch.drag_y = input.pointer_y + touch.grab_y
        }
    }
}

// Context::touch_end_pass: leave touch selection if `owner` wrote nothing this pass.
pub fn context_core_t.touch_end_pass(*self):void {
    var written = self.touch.written
    self.touch.written = false
    if !written {
        self.touch.has_owner = false
        self.touch.ends[0] = touch_end_t{}
        self.touch.ends[1] = touch_end_t{}
    }
}

// move_end: moves one end (0 is front) to `pos`; the ends never cross or meet.
pub fn touch_move_end(cursor_t cursor, int end, int pos):cursor_t {
    var start = cursor.selection_start()
    var stop = cursor.selection_end()
    var crossed = false
    if end == 0 {
        crossed = pos >= stop
    } else {
        crossed = pos <= start
    }
    if crossed { return cursor }
    var anchor = start
    if end == 0 { anchor = stop }
    return cursor_span(anchor, pos)
}
