mod desktop

import allocator as ac
import reflect.{vec_t}
import cpui.src.core

// Port of cpui-desktop/src/global_shortcuts.rs: shortcuts the system reports while another
// application is in front. The platform part is global_shortcuts_platform*.x.

pub const GS_PRESSED = 0
// The system turned the shortcut down later; it is free to register again.
pub const GS_REJECTED = 1

pub type gs_event_t = struct {
    int kind
    core.shortcut_t shortcut
}

// Target: the modifiers and a key every system names: an ASCII letter, digit or punctuation
// mark (lowercased), or one of the named keys below.
pub type gs_target_t = struct {
    core.mods_t mods
    bool named
    int key
    int ch
}

// PUNCTUATION: `-=[]\;',./
fn gs_punctuation(int c):bool {
    return c == 96 || c == 45 || c == 61 || c == 91 || c == 93 || c == 92 || c == 59 || c == 39 || c == 44 || c == 46 || c == 47
}

// Target::of: false (Error::Unsupported) for a key with no name everywhere, a character outside
// ASCII, or Command where there is none.
pub fn gs_target_of(core.shortcut_t shortcut, bool is_apple):(bool, gs_target_t) {
    var target = gs_target_t{mods: shortcut.mods}
    if shortcut.mods.cmd && !is_apple { return (false, target) }
    if shortcut.key.kind == 0 {
        var c = shortcut.key.ch
        if c >= 65 && c <= 90 { c += 32 }
        var alnum = (c >= 48 && c <= 57) || (c >= 97 && c <= 122)
        if !(alnum || gs_punctuation(c)) { return (false, target) }
        target.ch = c
        return (true, target)
    }
    var key = shortcut.key.named
    var known = key == core.KEY_BACKSPACE || key == core.KEY_DELETE || key == core.KEY_INSERT || key == core.KEY_LEFT || key == core.KEY_RIGHT || key == core.KEY_UP || key == core.KEY_DOWN || key == core.KEY_HOME || key == core.KEY_END || key == core.KEY_ENTER || key == core.KEY_TAB || key == core.KEY_SPACE || key == core.KEY_ESCAPE || key == core.KEY_PAGE_UP || key == core.KEY_PAGE_DOWN || (key >= core.KEY_F1 && key <= core.KEY_F12)
    if !known { return (false, target) }
    target.named = true
    target.key = key
    return (true, target)
}

pub fn gs_same(core.shortcut_t a, core.shortcut_t b):bool {
    return a.mods.cmd == b.mods.cmd && a.mods.ctrl == b.mods.ctrl && a.mods.alt == b.mods.alt && a.mods.shift == b.mods.shift && a.key.kind == b.key.kind && a.key.named == b.key.named && a.key.ch == b.key.ch
}

// GlobalShortcuts: the shortcuts held, each with the system's registration.
pub type global_shortcuts_t = struct {
    bool live
    vec<core.shortcut_t> held
    vec<u32> ids
    vec<u64> hot_keys
}

fn gs_none():desktop_error_t {
    return desktop_error_t{kind: -1}
}

// GlobalShortcuts::new: the error's kind is -1 on success.
pub fn global_shortcuts_new(string app_id):(global_shortcuts_t, desktop_error_t) {
    var shortcuts = global_shortcuts_t{
        held: vec<core.shortcut_t>.alloc(&ac.heap, core.shortcut_t{}, 0),
        ids: vec<u32>.alloc(&ac.heap, 0 as u32, 0),
        hot_keys: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
    }
    var error = gs_backend_new(app_id)
    shortcuts.live = error.kind < 0
    return (shortcuts, error)
}

fn global_shortcuts_t.find(*self, core.shortcut_t shortcut):int {
    for var i = 0; i < self.held.len(); i += 1 {
        if gs_same(self.held[i], shortcut) { return i }
    }
    return -1
}

fn global_shortcuts_t.forget(*self, int i):void {
    var k = i
    for k + 1 < self.held.len() {
        self.held[k] = self.held[k + 1]
        self.ids[k] = self.ids[k + 1]
        self.hot_keys[k] = self.hot_keys[k + 1]
        k += 1
    }
    var n = self.held.len() - 1
    (&self.held as anyptr as ptr<vec_t>).length = n
    (&self.ids as anyptr as ptr<vec_t>).length = n
    (&self.hot_keys as anyptr as ptr<vec_t>).length = n
}

// GlobalShortcuts::register: Taken if this application or another holds it, Unsupported if the
// system cannot name its key.
pub fn global_shortcuts_t.register(*self, core.shortcut_t shortcut, string description):desktop_error_t {
    var (ok, target) = gs_target_of(shortcut, gs_is_apple())
    if !ok { return desktop_error_t{kind: DESKTOP_ERROR_UNSUPPORTED} }
    if self.find(shortcut) >= 0 { return desktop_error_t{kind: DESKTOP_ERROR_TAKEN} }
    var (error, id, hot_key) = gs_backend_register(target, description)
    if error.kind >= 0 { return error }
    self.held.push(shortcut)
    self.ids.push(id)
    self.hot_keys.push(hot_key)
    return gs_none()
}

// GlobalShortcuts::unregister: nothing if it is not held.
pub fn global_shortcuts_t.unregister(*self, core.shortcut_t shortcut):void {
    var i = self.find(shortcut)
    if i < 0 { return }
    gs_backend_unregister(self.hot_keys[i])
    self.forget(i)
}

// GlobalShortcuts::events: what happened since the last call, oldest first. A shortcut the system
// turned down is free to register again.
pub fn global_shortcuts_t.events(*self):vec<gs_event_t> {
    var out = vec<gs_event_t>.alloc(&ac.heap, gs_event_t{}, 0)
    var pressed = gs_backend_take()
    defer pressed.deinit()
    for var i = 0; i < pressed.len(); i += 1 {
        for var k = 0; k < self.ids.len(); k += 1 {
            if self.ids[k] == pressed[i] {
                out.push(gs_event_t{kind: GS_PRESSED, shortcut: self.held[k]})
                break
            }
        }
    }
    return out
}

// GlobalShortcuts::wake_with: the waker called after each event.
pub fn global_shortcuts_t.wake_with(*self, core.waker_t waker):void {
    gs_backend_wake_with(waker)
}

// Drop for Backend: every shortcut held is let go, then the handler.
pub fn global_shortcuts_t.drop(*self):void {
    if !self.live { return }
    for var i = 0; i < self.hot_keys.len(); i += 1 {
        gs_backend_unregister(self.hot_keys[i])
    }
    gs_backend_drop()
    self.held.deinit()
    self.ids.deinit()
    self.hot_keys.deinit()
    *self = global_shortcuts_t{}
}
