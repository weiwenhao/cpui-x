mod core

import allocator as ac
import reflect.{vec_t}

// Port of crates/cpui/src/action.rs, and the action state of Context (context.rs triggered,
// triggering, actions_off, actions_set, keymap): commands an app names once and triggers from a
// button, a menu item or a key.
//
//   var save = action_key('save')
//   var keymap = action_keymap_new()
//   keymap.bind('mod-s', 'save', ui.is_apple)
//   ui.set_keymap(keymap)
//   if ui.action(save) { write_file() }
//   ui.button('Save').action(save).show()
//
// Rust's Action is an enum whose variants have names, told apart by ActionKey (the enum's type and
// the variant's name). Nax has no Action trait: an action is its name, and action_key(name) its
// key, which a binding keeps beside the name. Keymap::with_overrides and Keymap::to_text, generic
// over A: Action in Rust, take the names of the app's actions (A::all()).

// ActionKey::of: the key of the action named `name`.
pub fn action_key(string name):u64 {
    return ui_core_with_str(id_root(), name)
}

pub type action_binding_t = struct {
    shortcut_t shortcut
    string action
    u64 key
}
pub type action_keymap_t = struct {
    vec<action_binding_t> bindings
}
pub fn action_keymap_new():action_keymap_t {
    return action_keymap_t{bindings: vec<action_binding_t>.alloc(&ac.heap, action_binding_t{}, 0)}
}
fn action_shortcut_eq(shortcut_t a, shortcut_t b):bool {
    return a.key.kind == b.key.kind && a.key.named == b.key.named && a.key.ch == b.key.ch && a.mods.cmd == b.mods.cmd && a.mods.ctrl == b.mods.ctrl && a.mods.alt == b.mods.alt && a.mods.shift == b.mods.shift
}

// Keymap::bind: binds `key` (see shortcut_parse) to `action`, taking it from any other action.
// Unreadable keys are skipped, as release builds do.
pub fn action_keymap_t.bind(*self, string key, string action, bool is_apple):void {
    var parsed = shortcut_parse(key, is_apple)
    if !parsed.ok { return }
    self.insert(parsed.value, action)
}
pub fn action_keymap_t.action(self, shortcut_t shortcut):string {
    var i = 0
    for i < self.bindings.len() {
        if action_shortcut_eq(self.bindings[i].shortcut, shortcut) { return self.bindings[i].action }
        i += 1
    }
    return ''
}
// Keymap::action: the key of the action `shortcut` is bound to, or 0 for none.
pub fn action_keymap_t.action_of(*self, shortcut_t shortcut):u64 {
    var i = 0
    for i < self.bindings.len() {
        if action_shortcut_eq(self.bindings[i].shortcut, shortcut) { return self.bindings[i].key }
        i += 1
    }
    return 0
}

// Keymap::first_key: the first key of `action` that this system has.
pub fn action_keymap_t.first_key(*self, u64 action, bool is_apple):shortcut_option_t {
    var i = 0
    for i < self.bindings.len() {
        var b = self.bindings[i]
        if b.key == action && b.shortcut.available(is_apple) { return shortcut_option_t{ok: true, value: b.shortcut} }
        i += 1
    }
    return shortcut_option_t{}
}

// Keymap::keys: the keys of `action` that exist on this platform, in binding order.
pub fn action_keymap_t.keys(self, string action, bool is_apple):vec<shortcut_t> {
    var out = vec<shortcut_t>.alloc(&ac.heap, shortcut_t{}, 0)
    var key = action_key(action)
    var i = 0
    for i < self.bindings.len() {
        if self.bindings[i].key == key && self.bindings[i].shortcut.available(is_apple) { out.push(self.bindings[i].shortcut) }
        i += 1
    }
    return out
}

// Keymap::insert: binds `shortcut` to `action`, last. Returns the action that had the key, if it
// was another.
fn action_keymap_t.insert(*self, shortcut_t shortcut, string action):(bool, string) {
    var key = action_key(action)
    var n = self.bindings.len()
    var index = -1
    var i = 0
    for i < n {
        if action_shortcut_eq(self.bindings[i].shortcut, shortcut) {
            index = i
            break
        }
        i += 1
    }
    if index < 0 {
        self.bindings.push(action_binding_t{shortcut: shortcut, action: action, key: key})
        return (false, '')
    }
    var old = self.bindings[index]
    i = index
    for i + 1 < n {
        self.bindings[i] = self.bindings[i + 1]
        i += 1
    }
    self.bindings[n - 1] = action_binding_t{shortcut: shortcut, action: action, key: key}
    if old.key != key { return (true, old.action) }
    return (false, '')
}

// A copy of the keymap with bindings of its own (Keymap::clone).
pub fn action_keymap_t.clone(*self):action_keymap_t {
    var out = action_keymap_new()
    var i = 0
    for i < self.bindings.len() {
        out.bindings.push(self.bindings[i])
        i += 1
    }
    return out
}

// KeymapProblem: a line with_overrides could not use. Lines count from 1.
// Not `name = keys`.
pub const KEYMAP_PROBLEM_SYNTAX = 0
// Unknown action name: `text` is the written name.
pub const KEYMAP_PROBLEM_UNKNOWN_ACTION = 1
// Unreadable key: `text` is the written key.
pub const KEYMAP_PROBLEM_UNKNOWN_KEY = 2
// The key moved away from another action: `text` is the written key, `other` the previous action.
pub const KEYMAP_PROBLEM_TAKEN = 3

pub type keymap_problem_t = struct {
    int kind
    int line
    string text
    string other
}

// Display for KeymapProblem.
pub fn keymap_problem_t.to_string(self):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    action_push_str(&out, 'line ')
    action_push_int(&out, self.line)
    if self.kind == KEYMAP_PROBLEM_SYNTAX {
        action_push_str(&out, ': expected `name = keys`')
    } else if self.kind == KEYMAP_PROBLEM_UNKNOWN_ACTION {
        action_push_str(&out, ': unknown action `')
        action_push_str(&out, self.text)
        action_push_str(&out, '`')
    } else if self.kind == KEYMAP_PROBLEM_UNKNOWN_KEY {
        action_push_str(&out, ': unknown key `')
        action_push_str(&out, self.text)
        action_push_str(&out, '`')
    } else {
        action_push_str(&out, ': `')
        action_push_str(&out, self.text)
        action_push_str(&out, '` was bound to `')
        action_push_str(&out, self.other)
        action_push_str(&out, '`')
    }
    return action_bytes_string(&out)
}

fn action_push_str(ptr<vec<u8>> out, string s):void {
    var i = 0
    for i < s.len() {
        out.push(s[i])
        i += 1
    }
}

fn action_push_int(ptr<vec<u8>> out, int v):void {
    [u8; 24] digits = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var n = 0
    var x = v
    if x < 0 {
        out.push(45)
        x = -x
    }
    for true {
        digits[n] = (48 + x % 10) as u8
        n += 1
        x = x / 10
        if x == 0 { break }
    }
    for n > 0 {
        n -= 1
        out.push(digits[n])
    }
}

fn action_bytes_string(ptr<vec<u8>> out):string {
    var s = ''
    if out.len() > 0 { s = string.alloc(&ac.heap, &(*out)[0] as anyptr, out.len()) }
    out.deinit()
    return s
}

fn action_space(u8 b):bool { return b == 32 || b == 9 || b == 10 || b == 13 }
fn action_trim_range(string text, int start_in, int end_in):(int, int) {
    var a = start_in
    var b = end_in
    for a < b {
        if !action_space(text[a]) { break }
        a += 1
    }
    for b > a {
        if !action_space(text[b - 1]) { break }
        b -= 1
    }
    return (a, b)
}
fn action_slice(string text, int start, int end):string {
    if end <= start { return '' }
    return string.alloc(&ac.heap, (text.ref() as int + start) as anyptr, end - start)
}

// split_keys: the keys of `text[start..end]`, split at commas; a comma after a modifier's dash is
// the key, as in `mod-,`.
fn action_split_keys(string text, int start, int end):vec<(int, int)> {
    var keys = vec<(int, int)>.alloc(&ac.heap, (0, 0), 0)
    var from = start
    var i = start
    for i < end {
        if text[i] == 44 {
            var piece = action_trim_range(text, from, i)
            var a = piece[0]
            var b = piece[1]
            var dash = b > a && text[b - 1] == 45
            var lone = b - a == 1
            var double = b - a >= 2 && text[b - 2] == 45
            var awaits_key = dash && !lone && !(dash && double)
            if a < b && !awaits_key {
                keys.push((a, b))
                from = i + 1
            }
        }
        i += 1
    }
    var rest = action_trim_range(text, from, end)
    if rest[0] < rest[1] { keys.push(rest) }
    return keys
}

// Keymap::with_overrides: replaces the bindings of the actions named in `text` and keeps the rest.
// Returns the new keymap and the unusable lines. `actions` are the names of the app's actions,
// A::all() in Rust, whose Action trait nax has no counterpart of.
//
// Each line is `name = key, key`; no keys unbinds the action. Blank lines and lines starting with
// `#` are ignored. A key taken from another action is reported and moved.
pub fn action_keymap_t.with_overrides(*self, vec<string> actions, string text, bool is_apple):(action_keymap_t, vec<keymap_problem_t>) {
    var keymap = self.clone()
    var problems = vec<keymap_problem_t>.alloc(&ac.heap, keymap_problem_t{}, 0)
    var replaced = vec<int>.alloc(&ac.heap, 0, 0)
    var pos = 0
    // UTF-8 files from Notepad and the like may start with a BOM.
    if text.len() >= 3 && text[0] == 239 && text[1] == 187 && text[2] == 191 { pos = 3 }
    var line_no = 0
    // str::lines: a last line ending in a newline is not followed by an empty one.
    for pos < text.len() {
        line_no += 1
        var end = pos
        for end < text.len() {
            if text[end] == 10 { break }
            end += 1
        }
        var next = end + 1
        var line = action_trim_range(text, pos, end)
        var ls = line[0]
        var le = line[1]
        pos = next
        if ls == le || text[ls] == 35 { continue }
        var eq = -1
        var i = ls
        for i < le {
            if text[i] == 61 {
                eq = i
                break
            }
            i += 1
        }
        if eq < 0 {
            problems.push(keymap_problem_t{kind: KEYMAP_PROBLEM_SYNTAX, line: line_no, text: '', other: ''})
            continue
        }
        var nt = action_trim_range(text, ls, eq)
        var name = action_slice(text, nt[0], nt[1])
        var action = -1
        i = 0
        for i < actions.len() {
            if actions[i] == name {
                action = i
                break
            }
            i += 1
        }
        if action < 0 {
            problems.push(keymap_problem_t{kind: KEYMAP_PROBLEM_UNKNOWN_ACTION, line: line_no, text: name, other: ''})
            continue
        }
        // Report each unknown key. If all are unknown keep the bindings; no keys clears them.
        var pieces = action_split_keys(text, eq + 1, le)
        var shortcuts = vec<shortcut_t>.alloc(&ac.heap, shortcut_t{}, 0)
        var written = vec<(int, int)>.alloc(&ac.heap, (0, 0), 0)
        i = 0
        for i < pieces.len() {
            var piece = pieces[i]
            var key_text = action_slice(text, piece[0], piece[1])
            var parsed = shortcut_parse(key_text, is_apple)
            if parsed.ok {
                shortcuts.push(parsed.value)
                written.push(piece)
                key_text.deinit()
            } else {
                problems.push(keymap_problem_t{kind: KEYMAP_PROBLEM_UNKNOWN_KEY, line: line_no, text: key_text, other: ''})
            }
            i += 1
        }
        if shortcuts.len() == 0 && pieces.len() > 0 {
            pieces.deinit()
            shortcuts.deinit()
            written.deinit()
            continue
        }
        var known = actions[action]
        var key = action_key(known)
        var done = false
        i = 0
        for i < replaced.len() {
            if replaced[i] == action { done = true }
            i += 1
        }
        if !done {
            replaced.push(action)
            var kept = 0
            i = 0
            for i < keymap.bindings.len() {
                if keymap.bindings[i].key != key {
                    keymap.bindings[kept] = keymap.bindings[i]
                    kept += 1
                }
                i += 1
            }
            var header = &keymap.bindings as anyptr as ptr<vec_t>
            header.length = kept
        }
        i = 0
        for i < shortcuts.len() {
            var other = keymap.insert(shortcuts[i], known)
            if other[0] {
                problems.push(keymap_problem_t{kind: KEYMAP_PROBLEM_TAKEN, line: line_no, text: action_slice(text, written[i][0], written[i][1]), other: other[1]})
            }
            i += 1
        }
        pieces.deinit()
        shortcuts.deinit()
        written.deinit()
    }
    replaced.deinit()
    return (keymap, problems)
}

// Keymap::to_text: writes the bindings of `actions` (A::all() in Rust) in the format
// with_overrides reads.
pub fn action_keymap_t.to_text(*self, vec<string> actions, bool is_apple):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var a = 0
    for a < actions.len() {
        var key = action_key(actions[a])
        action_push_str(&out, actions[a])
        action_push_str(&out, ' =')
        var first = true
        var i = 0
        for i < self.bindings.len() {
            if self.bindings[i].key == key {
                if first {
                    out.push(32)
                } else {
                    action_push_str(&out, ', ')
                }
                // Bound from text, so its key has a name.
                var written = self.bindings[i].shortcut.to_text(is_apple)
                if written[0] {
                    action_push_str(&out, written[1])
                    written[1].deinit()
                }
                first = false
            }
            i += 1
        }
        out.push(10)
        a += 1
    }
    return action_bytes_string(&out)
}

type action_set_t = struct {
    u64 action
    bool on
}

// The action state of Context.
pub type context_actions_t = struct {
    // Actions true in this pass.
    vec<u64> triggered
    // Actions true in the next pass.
    vec<u64> triggering
    // Actions disabled in the previous pass.
    vec<u64> off
    vec<action_set_t> declared
    action_keymap_t keymap
}

pub fn context_actions_new():context_actions_t {
    return context_actions_t{
        triggered: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        triggering: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        off: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        declared: vec<action_set_t>.alloc(&ac.heap, action_set_t{}, 0),
        keymap: action_keymap_new(),
    }
}

// Context::pass for actions: what was triggered last pass is true in this one, and the actions
// switched off last pass are off. Returns whether an action was delivered: it may change widgets
// declared before it, so another pass follows.
pub fn context_actions_t.pass(*self):bool {
    var t = self.triggered
    self.triggered = self.triggering
    self.triggering = t
    frame_vec_clear(&self.triggering)
    frame_vec_clear(&self.off)
    var i = 0
    for i < self.declared.len() {
        if !self.declared[i].on { self.off.push(self.declared[i].action) }
        i += 1
    }
    frame_vec_clear(&self.declared)
    return self.triggered.len() > 0
}

// Context::trigger: true in the next pass.
pub fn context_actions_t.trigger(*self, u64 action):void {
    if !action_listed(&self.triggering, action) { self.triggering.push(action) }
}

// Context::action_enabled: this pass's declaration, else the previous one's.
pub fn context_actions_t.enabled(*self, u64 action):bool {
    var i = self.declared.len() - 1
    for i >= 0 {
        if self.declared[i].action == action { return self.declared[i].on }
        i -= 1
    }
    return !action_listed(&self.off, action)
}

pub fn context_actions_t.deinit(*self):void {
    self.triggered.deinit()
    self.triggering.deinit()
    self.off.deinit()
    self.declared.deinit()
    self.keymap.bindings.deinit()
}

fn action_listed(ptr<vec<u64>> list, u64 action):bool {
    var i = 0
    for i < list.len() {
        if (*list)[i] == action { return true }
        i += 1
    }
    return false
}

// Ui::action: whether `action` happened: triggered last pass by a button or menu item, or its key
// pressed now while no modal dialog keeps the keyboard from this part of the window. False while
// the action is disabled.
pub fn ui_core_t.action(*self, u64 action):bool {
    var a = &self.ctx.actions
    if !a.enabled(action) { return false }
    if action_listed(&a.triggered, action) { return true }
    if !self.keyboard_in_scope() { return false }
    var shortcuts = &self.ctx.input.shortcuts
    var i = 0
    for i < shortcuts.len() {
        var s = (*shortcuts)[i]
        i += 1
        if !s.available(self.is_apple) { continue }
        if a.keymap.action_of(s) != action { continue }
        if !self.ctx.shortcut_claimed(s, self.is_apple) { return true }
    }
    return false
}

// Ui::keyboard_in_scope: no modal dialog is open, or this is declared inside it.
pub fn ui_core_t.keyboard_in_scope(*self):bool {
    return self.popup.in_modal || !(self.ctx.has_modal || self.ctx.modal_before)
}

// Ui::trigger: makes `action` true in the next pass, as a click on its button does.
pub fn ui_core_t.trigger(*self, u64 action):void {
    self.ctx.actions.trigger(action)
}

// Ui::set_action_enabled: an action disabled in this pass disables its buttons and menu items and
// ignores its key, from this pass on.
pub fn ui_core_t.set_action_enabled(*self, u64 action, bool enabled):void {
    var declared = &self.ctx.actions.declared
    var i = 0
    for i < declared.len() {
        if (*declared)[i].action == action {
            (*declared)[i].on = enabled
            return
        }
        i += 1
    }
    declared.push(action_set_t{action: action, on: enabled})
}

// Ui::key_for: the key shown for `action`.
pub fn ui_core_t.key_for(*self, u64 action):shortcut_option_t {
    return self.ctx.actions.keymap.first_key(action, self.is_apple)
}

// Ui::set_keymap: replaces the keymap.
pub fn ui_core_t.set_keymap(*self, action_keymap_t keymap):void {
    // Context::set_keymap: a different keymap asks for another pass.
    if self.ctx.actions.keymap.eq(&keymap) {
        keymap.bindings.deinit()
        return
    }
    self.ctx.actions.keymap.bindings.deinit()
    self.ctx.actions.keymap = keymap
    self.ctx.focus.settle = true
}

// Ui::keymap: the keymap.
pub fn ui_core_t.keymap(*self):ptr<action_keymap_t> {
    return &self.ctx.actions.keymap
}

// Keymap's PartialEq: the same bindings in the same order.
pub fn action_keymap_t.eq(*self, ptr<action_keymap_t> other):bool {
    if self.bindings.len() != other.bindings.len() { return false }
    var i = 0
    for i < self.bindings.len() {
        if self.bindings[i].key != other.bindings[i].key || !action_shortcut_eq(self.bindings[i].shortcut, other.bindings[i].shortcut) { return false }
        i += 1
    }
    return true
}
