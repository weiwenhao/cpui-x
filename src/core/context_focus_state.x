mod core

import allocator as ac

// Partial port of context/focus.rs focus request/target state.
// Focusable pairs are structs with (id, node). Modal/reveal/scroll behavior and
// input-held focus checks are not yet included.

pub type focusable_t = struct {
    u64 id
    u32 node
}
// Context::parts: a tab stop of a composite widget, given focus as the widget.
pub type focus_part_t = struct {
    u64 whole
    u64 part
}
pub type context_focus_state_t = struct {
    bool focus_set
    u64 focus
    bool focus_visible
    bool reveal_focus
    bool settle
    vec<focusable_t> focusables
    vec<focusable_t> menu_items
    vec<focus_part_t> parts
    vec<context_focus_request_t> focus_requests
    bool has_sought_focus
    u64 sought_focus
}
pub fn context_focus_state_new():context_focus_state_t {
    return context_focus_state_t{
        focusables: vec<focusable_t>.alloc(&ac.heap, focusable_t{}, 0),
        menu_items: vec<focusable_t>.alloc(&ac.heap, focusable_t{}, 0),
        parts: vec<focus_part_t>.alloc(&ac.heap, focus_part_t{}, 0),
        focus_requests: vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0),
    }
}
pub fn context_focus_state_t.has_focus(self, u64 id):bool {
    if self.focus_set && self.focus == id { return true }
    for var i = 0; i < self.parts.len(); i += 1 {
        if self.parts[i].whole == id && self.focus_set && self.focus == self.parts[i].part { return true }
    }
    return false
}
pub fn context_focus_state_t.wants_focus(self, u64 id):bool {
    if self.focus_set && self.focus == id { return true }
    for var i = 0; i < self.focus_requests.len(); i += 1 {
        if self.focus_requests[i].id == id { return true }
    }
    return false
}
pub fn context_focus_state_t.focus_target(self, u64 id):(bool, u64, u32) {
    for var i = 0; i < self.focusables.len(); i += 1 {
        if self.focusables[i].id == id { return (true, self.focusables[i].id, self.focusables[i].node) }
    }
    for var i = 0; i < self.menu_items.len(); i += 1 {
        if self.menu_items[i].id == id { return (true, self.menu_items[i].id, self.menu_items[i].node) }
    }
    u64 part_target = 0
    var has_part = false
    for var i = 0; i < self.parts.len(); i += 1 {
        if self.parts[i].whole == id { part_target = self.parts[i].part; has_part = true; break }
    }
    if has_part {
        for var i = 0; i < self.focusables.len(); i += 1 {
            if self.focusables[i].id == part_target { return (true, self.focusables[i].id, self.focusables[i].node) }
        }
        for var i = 0; i < self.menu_items.len(); i += 1 {
            if self.menu_items[i].id == part_target { return (true, self.menu_items[i].id, self.menu_items[i].node) }
        }
    }
    return (false, 0, 0)
}
pub fn context_focus_state_t.request_focus(*self, u64 id, bool keyboard):void {
    if self.has_focus(id) { return }
    self.focus_set = true
    self.focus = id
    self.reveal_focus = true
    self.focus_visible = keyboard
    self.settle = true
}
pub fn context_focus_state_t.request_widget_focus(*self, u64 id, bool keyboard):void {
    if self.has_focus(id) { return }
    var ft = self.focus_target(id)
    if ft[0] {
        self.focus_requests.deinit()
        self.focus_requests = vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0)
        self.request_focus(ft[1], keyboard)
        return
    }
    // hold as a pending request (deduplicated like CPUI)
    var found = false
    for var i = 0; i < self.focus_requests.len(); i += 1 {
        if self.focus_requests[i].id == id { self.focus_requests[i].keyboard = keyboard; found = true }
    }
    if !found { self.focus_requests.push(context_focus_request_t{id: id, keyboard: keyboard}) }
}
pub fn context_focus_state_t.clear_focus(*self):void {
    self.focus_requests.deinit()
    self.focus_requests = vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0)
    if self.focus_set { self.focus_set = false; self.settle = true }
}
pub fn context_focus_state_t.apply_focus_requests(*self):void {
    for self.focus_requests.len() > 0 {
        var req = self.focus_requests[self.focus_requests.len() - 1]
        var ft = self.focus_target(req.id)
        if ft[0] {
            self.focus_requests.deinit()
            self.focus_requests = vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0)
            self.request_focus(ft[1], req.keyboard)
            return
        }
        self.focus_requests.deinit()
        var nxt = vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0)
        for var i = 0; i < self.focus_requests.len() - 1; i += 1 {
            nxt.push(self.focus_requests[i])
        }
        self.focus_requests = nxt
    }
}
