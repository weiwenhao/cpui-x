mod core

import libc

// Shared Ui helpers of crates/cpui/src/ui.rs and ui/text.rs that widgets build on:
// Ui::local / local_mut, Ui::widget_text, Ui::arrow_choice, Ui::note_off / is_off.
// Ui::describe, text_of and Element::describe are in access.x, Ui::key in ui_core.x.

// ---- Ui::local / Ui::local_mut ----

// The state of type T under the slot, created from `init` the first time or when the key
// held another type (Box<dyn Any> downcast in Rust). Boxed on the heap; freed once the key
// is no longer declared.
fn ui_core_t.local_box<T>(*self, u64 id, T init):ptr<T> {
    var tag = @reflect_hash(T)
    var slot = self.local_slot(id)
    if slot.tag == tag && slot.boxed != null { return slot.boxed as ptr<T> }
    // First declaration, or the key changed type.
    slot.free_box()
    var size = @sizeof(T)
    var p = libc.malloc(size as u64)
    libc.memmove(p, &init as anyptr, size as u64)
    slot.boxed = p
    slot.tag = tag
    return p as ptr<T>
}

// local_box for a value that owns memory: `drop` frees what it owns when the local goes.
fn ui_core_t.local_box_drop<T>(*self, u64 id, T init, ui_core_local_drop_t drop):ptr<T> {
    var p = self.local_box(id, init)
    var slot = &self.locals[self.locals.len() - 1]
    if slot.id != id { slot = self.local_slot(id) }
    slot.drop = drop
    return p
}

// Ui::local_mut: the state under `key`, created with `init` the first time. Kept while declared
// each frame; keys are scoped to the container. The pointer is valid until the frame ends.
pub fn ui_core_t.local_mut<T>(*self, u64 key, T init):ptr<T> {
    return self.local_box(ui_core_local_id_u64(self.parent, key), init)
}

// Ui::local_mut with a string key.
pub fn ui_core_t.local_mut_str<T>(*self, string key, T init):ptr<T> {
    return self.local_box(ui_core_local_id_str(self.parent, key), init)
}

// local_mut_str, `drop` freeing the value when it is forgotten.
pub fn ui_core_t.local_mut_str_drop<T>(*self, string key, T init, ui_core_local_drop_t drop):ptr<T> {
    return self.local_box_drop(ui_core_local_id_str(self.parent, key), init, drop)
}

// Ui::local: a copy of the state under `key`, created with `init` the first time.
pub fn ui_core_t.local<T>(*self, u64 key, T init):T {
    var p = self.local_box(ui_core_local_id_u64(self.parent, key), init)
    return *p
}

// Ui::local with a string key.
pub fn ui_core_t.local_str<T>(*self, string key, T init):T {
    var p = self.local_box(ui_core_local_id_str(self.parent, key), init)
    return *p
}

// ---- Ui::widget_text (ui/text.rs) ----

// Text in a widget's own style: without the line height of the containers around it.
pub fn ui_core_t.widget_text(*self, string text):ui_core_text_t {
    return self.text_from(self.push_text(text))
}

// ---- Ui::note_off / Ui::is_off / Ui::arrow_choice ----

// Ui::note_off: notes which of the options (by value, `values[i]` the value of option i) have a
// value among `off`, for is_off. Returns the run of Context::disabled_items it wrote.
pub fn ui_core_t.note_off<V>(*self, vec<V> values, vec<V> off):(u32, u32) {
    var start = self.ctx.disabled_items.len() as u32
    var i = 0
    for i < values.len() {
        var j = 0
        for j < off.len() {
            if off[j] == values[i] {
                self.ctx.disabled_items.push(i as u32)
                break
            }
            j += 1
        }
        i += 1
    }
    return (start, self.ctx.disabled_items.len() as u32)
}

// Ui::note_off over options that are records, Rust's (V, T) pairs: `count` of them `stride` bytes
// apart from `records`, the int value of each `at` bytes into it. Notes those with a value among
// `off`.
pub fn ui_core_t.note_off_records(*self, anyptr records, int stride, int at, int count, vec<int> off):(u32, u32) {
    var start = self.ctx.disabled_items.len() as u32
    var n = off.len()
    if n == 0 { return (start, start) }
    var values = &off[0] as anyptr
    var i = 0
    for i < count {
        if ui_off_has_asm((records as int + i * stride + at) as anyptr, values, n) != 0 { self.ctx.disabled_items.push(i as u32) }
        i += 1
    }
    return (start, self.ctx.disabled_items.len() as u32)
}

// values.contains(*value) over `len` ints at `values`: 1 or 0.
asm ui_off_has_asm(anyptr value, anyptr values, int len):int {
    i64 v = LD [value]
    i64 n = 0
next_value:
    BGE n, len, none
    i64 o = LD [values + n * 8]
    BEQ o, v, found
    n = ADD n, 1
    JMP next_value
found:
    i64 yes = 1
    RET yes
none:
    i64 no = 0
    RET no
}

// Ui::is_off: whether the option at `index` is among those noted as `off` (a binary search of
// the run, whose indices ascend).
pub fn ui_core_t.is_off(*self, u32 off_start, u32 off_end, int index):bool {
    var lo = off_start as int
    var hi = off_end as int
    var want = index as u32
    for lo < hi {
        var mid = (lo + hi) / 2
        var v = self.ctx.disabled_items[mid]
        if v == want { return true }
        if v < want {
            lo = mid + 1
        } else {
            hi = mid
        }
    }
    return false
}

// The first on option in [from, to), or -1.
fn ui_core_t.arrow_first(*self, int from, int to, u32 off_start, u32 off_end):int {
    var i = from
    for i < to {
        if !self.is_off(off_start, off_end, i) { return i }
        i += 1
    }
    return -1
}

// The last on option in [from, to), or -1.
fn ui_core_t.arrow_last(*self, int from, int to, u32 off_start, u32 off_end):int {
    var i = to - 1
    for i >= from {
        if !self.is_off(off_start, off_end, i) { return i }
        i -= 1
    }
    return -1
}

// Ui::arrow_choice: moves among `len` (> 0) choices, applying the widget's keys in the order
// they arrived. `back`/`forward` stop at the ends and choose the first item from no selection
// (`current` -1); with `has_ends`, `first`/`last` go straight to the first and last items.
// Options in the run (off_start, off_end) of disabled_items are skipped. Returns the choice
// (-1 for none) and whether it changed.
pub fn ui_core_t.arrow_choice(*self, int back, int forward, bool has_ends, int first, int last, int current_in, int len, u32 off_start, u32 off_end):(int, bool) {
    var current = current_in
    var changed = false
    var keys = self.ctx.input.widget_keys()
    var k = 0
    for k < keys.len() {
        var key = keys[k]
        k += 1
        var next = -1
        if has_ends && key == first {
            next = self.arrow_first(0, len, off_start, off_end)
        } else if has_ends && key == last {
            next = self.arrow_last(0, len, off_start, off_end)
        } else if key == back {
            if current >= 0 {
                next = self.arrow_last(0, current, off_start, off_end)
            } else {
                next = self.arrow_first(0, len, off_start, off_end)
            }
        } else if key == forward {
            next = self.arrow_first(current + 1, len, off_start, off_end)
        } else {
            continue
        }
        if next >= 0 {
            if next != current { changed = true }
            current = next
        }
    }
    return (current, changed)
}

// Ui::set_cursor: the pointer's icon for this pass, a CURSOR_*, as over a widget the pointer is
// on.
pub fn ui_core_t.set_cursor(*self, int cursor):void {
    self.ctx.cursor = cursor
}

// Ui::grab: a press on the widget of `response` drags it, not the window under it.
pub fn ui_core_t.grab(*self, ui_core_response_t response):void {
    self.ctx.grabbers.push(response.id)
}
