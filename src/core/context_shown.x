mod core

import allocator as ac

// Port of context.rs Shown: remembers text shown on the window or icon and
// reports only changes. Option<String> is has_text + string.
pub type context_shown_t = struct {
    bool has_text
    string text
    // `text` is a copy made here (set_copied), freed when another takes its place.
    bool owned
    bool changed
}
pub fn context_shown_new():context_shown_t { return context_shown_t{} }
pub fn context_shown_t.set(*self, string text):void {
    if !self.has_text || text != self.text {
        self.replace(text, false)
        self.changed = true
    }
}
// Shown::set of text borrowed for the moment, such as what write_* put in Context::strings: kept
// as a copy, made only when the text changed, as Rust compares the text as it is written.
pub fn context_shown_t.set_copied(*self, string text):void {
    if self.has_text && text == self.text { return }
    if text.len() == 0 {
        self.replace('', false)
    } else {
        self.replace(string.alloc(&ac.heap, text.ref(), text.len()), true)
    }
    self.changed = true
}
fn context_shown_t.replace(*self, string text, bool owned):void {
    if self.owned { self.text.deinit() }
    self.text = text
    self.owned = owned
    self.has_text = true
}
fn context_shown_t.deinit(*self):void {
    if self.owned { self.text.deinit() }
}
pub fn context_shown_t.clear(*self):void {
    if self.has_text { self.has_text = false; self.changed = true }
}
// Returns (changed, has_text, text); clears `changed`.
pub fn context_shown_t.take_change(*self):(bool, bool, string) {
    if !self.changed { return (false, false, '') }
    self.changed = false
    return (true, self.has_text, self.text)
}
