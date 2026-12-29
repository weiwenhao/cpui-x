mod core

import allocator as ac

// Port of crates/cpui/src/platform/drops.rs: what other programs drag over a
// window and drop on it, as a system's drop target reports it, kept until the
// window reads it once a frame (Windows and macOS).
//
// PathBuf becomes a Nax string path. Option<T> becomes a has_* flag beside its
// value, as in the other core ports.

// What a drag carries that a window takes. A drag of files may carry their names
// as text too, which is not text to insert: files are not also text.
pub type platform_drop_kinds_t = struct {
    bool files
    bool text
}

pub fn platform_drop_kinds_new(bool files, bool text):platform_drop_kinds_t {
    return platform_drop_kinds_t{files: files, text: text}
}

// Whether the drag carries anything a window takes.
pub fn platform_drop_kinds_any(platform_drop_kinds_t k):bool {
    return k.files || k.text
}

// What is dragged over a window now.
pub type platform_drop_hover_t = struct {
    platform_drop_kinds_t kinds
    f32 at_x
    f32 at_y
}

// What changed since the window last read.
pub type platform_drops_t = struct {
    bool has_hover
    platform_drop_hover_t hover
    vec<string> files
    bool has_text
    string text
    bool has_at
    f32 at_x
    f32 at_y
}

pub fn platform_drops_new():platform_drops_t {
    return platform_drops_t{files: vec<string>.alloc(&ac.heap, '', 0)}
}

// The state of one window's drop target, shared by the system's calls and the
// window (Rust: DropState: RefCell<Drops> + Cell<bool> changed).
pub type platform_drop_state_t = struct {
    platform_drops_t drops
    bool changed
}

pub fn platform_drop_state_new():platform_drop_state_t {
    return platform_drop_state_t{drops: platform_drops_new()}
}

// Something is dragged over the window, or moves over it.
pub fn platform_drop_state_t.over(*self, platform_drop_kinds_t kinds, f32 x, f32 y):void {
    self.drops.has_hover = true
    self.drops.hover = platform_drop_hover_t{kinds: kinds, at_x: x, at_y: y}
    self.changed = true
}

// What was dragged over the window has left.
pub fn platform_drop_state_t.left(*self):void {
    self.drops.has_hover = false
    self.changed = true
}

// Files or text are dropped at (x, y). The hover ends; files accumulate until
// taken; the dropped text wins over text already waiting (Rust: text.or(take)).
pub fn platform_drop_state_t.dropped(*self, vec<string> files, bool has_text, string text, f32 x, f32 y):void {
    self.drops.has_hover = false
    for var i = 0; i < files.len(); i += 1 {
        self.drops.files.push(files[i])
    }
    if has_text {
        self.drops.has_text = true
        self.drops.text.deinit()
        self.drops.text = text
    }
    self.drops.has_at = true
    self.drops.at_x = x
    self.drops.at_y = y
    self.changed = true
}

// What changed since the last call: (false, ...) if nothing did. Takes the hover,
// files, text and place, so the next call without changes reports nothing.
pub fn platform_drop_state_t.take(*self):(bool, platform_drops_t) {
    if !self.changed { return (false, platform_drops_new()) }
    self.changed = false
    var out = platform_drops_t{
        has_hover: self.drops.has_hover,
        hover: self.drops.hover,
        files: self.drops.files,
        has_text: self.drops.has_text,
        text: self.drops.text,
        has_at: self.drops.has_at,
        at_x: self.drops.at_x,
        at_y: self.drops.at_y,
    }
    self.drops.has_hover = false
    self.drops.files = vec<string>.alloc(&ac.heap, '', 0)
    self.drops.has_text = false
    self.drops.text = ''
    self.drops.has_at = false
    return (true, out)
}
