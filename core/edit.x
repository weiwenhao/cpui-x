mod core

import allocator as ac
import libc
import reflect.{vec_t}
import allocator.types.{allocatable, vec_header_t}
import cpui.render as render

// Port of crates/cpui/src/edit.rs cursor basics: Affinity, Cursor movement and
// UTF-8 boundary clamping. Grapheme segmentation, undo History and word
// movement follow.

pub const AFFINITY_BEFORE = 0
pub const AFFINITY_AFTER = 1

pub type cursor_t = struct {
    int caret
    int anchor
    int affinity
}
pub fn cursor_new():cursor_t { return cursor_t{} }
pub fn cursor_at(int pos):cursor_t { return cursor_t{caret: pos, anchor: pos, affinity: AFFINITY_BEFORE} }
pub fn cursor_span(int anchor, int caret):cursor_t { return cursor_t{caret: caret, anchor: anchor, affinity: AFFINITY_BEFORE} }
pub fn cursor_all(string text):cursor_t { return cursor_span(0, text.len()) }
pub fn cursor_t.has_selection(self):bool { return self.caret != self.anchor }
pub fn cursor_t.selection_start(self):int { if self.caret < self.anchor { return self.caret }; return self.anchor }
pub fn cursor_t.selection_end(self):int { if self.caret > self.anchor { return self.caret }; return self.anchor }
pub fn cursor_t.move_to(*self, int pos, bool extend):void {
    self.move_to_side(pos, AFFINITY_BEFORE, extend)
}
pub fn cursor_t.move_to_side(*self, int pos, int affinity, bool extend):void {
    self.caret = pos
    self.affinity = affinity
    if !extend { self.anchor = pos }
}

fn edit_is_boundary(string text, int pos):bool {
    if pos <= 0 || pos >= text.len() { return true }
    var b = text[pos]
    return (b & 192) != 128
}
fn edit_fit_boundary(string text, int pos_in):int {
    var pos = pos_in
    if pos > text.len() { pos = text.len() }
    if pos < 0 { pos = 0 }
    for pos > 0 && !edit_is_boundary(text, pos) {
        pos -= 1
    }
    return pos
}
pub fn cursor_t.clamp(self, string text):cursor_t {
    return cursor_t{caret: edit_fit_boundary(text, self.caret), anchor: edit_fit_boundary(text, self.anchor), affinity: self.affinity}
}

// Affinity::RowEnd: at the end of the row before, where a soft wrap shares the index with the
// next row and a caret is otherwise drawn at the start of that row.
pub const AFFINITY_ROW_END = 2

// Cursor::selection: the selected bytes, from the start.
pub fn cursor_t.selection(self):(int, int) {
    if self.caret < self.anchor { return (self.caret, self.anchor) }
    return (self.anchor, self.caret)
}

// Cursor == Cursor
pub fn cursor_t.same(self, cursor_t other):bool {
    return self.caret == other.caret && self.anchor == other.anchor && self.affinity == other.affinity
}

// backward: what Backspace deletes, the selection or the grapheme before the caret.
pub fn edit_backward(string text, cursor_t cursor):(int, int) {
    if cursor.has_selection() { return cursor.selection() }
    return (edit_prev_grapheme(text, cursor.caret), cursor.caret)
}

// forward: what Delete deletes, the selection or the grapheme after the caret.
pub fn edit_forward(string text, cursor_t cursor):(int, int) {
    if cursor.has_selection() { return cursor.selection() }
    return (cursor.caret, edit_next_grapheme(text, cursor.caret))
}

// prev_grapheme: 0 at the start. Segmented as text[..pos] is: the boundary rules look back only.
pub fn edit_prev_grapheme(string text, int pos):int { return text_edit_prev_grapheme(text, pos) }

// next_grapheme: the length at the end.
pub fn edit_next_grapheme(string text, int pos):int { return text_edit_next_grapheme(text, pos) }

// prev_word: the start of the previous word, skipping spaces and punctuation.
pub fn edit_prev_word(string text, int pos):int { return text_edit_prev_word(text, pos) }

// next_word: the end of the next word.
pub fn edit_next_word(string text, int pos):int { return text_edit_next_word(text, pos) }

// word_at: the word at `pos` (double click); the last word at the end.
pub fn edit_word_at(string text, int pos):(int, int) {
    var r = text_edit_word_at(text, pos)
    return (r.start, r.end)
}

// Join: how an edit joins the undo step before it.
pub const EDIT_JOIN_TYPING = 0
pub const EDIT_JOIN_DELETING = 1
pub const EDIT_JOIN_NEVER = 2

// JOIN: edits of one kind closer together than this undo as one step (seconds).
const EDIT_JOIN_SECONDS = 1.0
// STEPS: undo steps kept; the oldest go first.
const EDIT_STEPS = 100

// Step: `removed` replaced by `inserted` at byte `at`, with the selection before and after.
pub type edit_step_t = struct {
    int at
    string removed
    string inserted
    int join
    cursor_t before
    cursor_t after
}

// The hashes of a text in three parts: up to byte `from`, up to byte `to` and the rest. Edits follow one another at
// nearly the same place, and one between `from` and `to` changes the part in the middle only.
type edit_seen_t = struct {
    // Whether there is a text yet.
    bool known
    int len
    int from
    int to
    u64 head
    u64 middle
    u64 tail
}

// The bytes around an edit that the middle begins with, and how long it grows.
const EDIT_SEEN_ROOM = 256
const EDIT_SEEN_MOST = 4096

fn edit_seen_hash(string text, int from, int to):u64 {
    return render.fx_hash_text((text.ref() as int + from) as anyptr, to - from)
}

// Whether `text` is the one seen last.
fn edit_seen_t.same(*self, string text):bool {
    if text.len() != self.len { return false }
    if edit_seen_hash(text, self.from, self.to) != self.middle { return false }
    return edit_seen_hash(text, 0, self.from) == self.head && edit_seen_hash(text, self.to, self.len) == self.tail
}

// Sees `text`, which is the one seen last but for `was` bytes at `at` that are `now` bytes since.
fn edit_seen_t.changed(*self, string text, int at, int was, int now):void {
    var to = self.to + now - was
    var inside = self.known && at >= self.from && at + was <= self.to && to - self.from <= EDIT_SEEN_MOST
    self.known = true
    self.len = text.len()
    if inside {
        self.to = to
    } else {
        self.from = at - EDIT_SEEN_ROOM
        if self.from < 0 { self.from = 0 }
        self.to = at + now + EDIT_SEEN_ROOM
        if self.to > self.len { self.to = self.len }
        self.head = edit_seen_hash(text, 0, self.from)
        self.tail = edit_seen_hash(text, self.to, self.len)
    }
    self.middle = edit_seen_hash(text, self.from, self.to)
}

// History: the undo and redo steps of one text, holding only the text each step changed. The
// steps are a ring as VecDeque is: `head` is the oldest.
pub type edit_history_t = struct {
    vec<edit_step_t> steps
    int head
    int count
    // The steps before this index are done; the rest were undone and can be redone.
    int done
    // When the last step was made or extended; none after undo and redo, which nothing joins.
    bool has_last
    f64 last
    // The text as the history last left it, to tell when it was replaced from outside.
    edit_seen_t seen
}

pub fn edit_history_new():edit_history_t {
    return edit_history_t{steps: vec<edit_step_t>.alloc(&ac.heap, edit_step_t{}, 0)}
}

fn edit_history_t.at(*self, int i):ptr<edit_step_t> {
    var n = self.steps.len()
    var k = self.head + i
    if k >= n { k -= n }
    return &self.steps[k]
}

fn edit_step_free(ptr<edit_step_t> step):void {
    step.removed.deinit()
    step.inserted.deinit()
    step.removed = ''
    step.inserted = ''
}

pub fn edit_history_t.deinit(*self):void {
    var i = 0
    for i < self.count {
        edit_step_free(self.at(i))
        i += 1
    }
    self.steps.deinit()
    self.count = 0
    self.head = 0
}

// History::default(), keeping the step memory.
fn edit_history_t.reset(*self):void {
    var i = 0
    for i < self.count {
        edit_step_free(self.at(i))
        i += 1
    }
    self.head = 0
    self.count = 0
    self.done = 0
    self.has_last = false
    self.last = 0.0
    self.seen = edit_seen_t{}
}

// steps.truncate(done)
fn edit_history_t.truncate(*self, int n):void {
    for self.count > n {
        edit_step_free(self.at(self.count - 1))
        self.count -= 1
    }
}

// steps.push_back(step), the oldest dropped at STEPS.
fn edit_history_t.push_back(*self, edit_step_t step):void {
    if self.count == EDIT_STEPS {
        edit_step_free(self.at(0))
        self.head += 1
        if self.head == self.steps.len() { self.head = 0 }
        self.count -= 1
    }
    if self.count == self.steps.len() {
        // Grows only before the ring wraps: unwrap it first.
        if self.head != 0 {
            var n = self.steps.len()
            var moved = vec<edit_step_t>.alloc(&ac.heap, edit_step_t{}, 0)
            var i = 0
            for i < n {
                var kept = self.at(i)
                moved.push(*kept)
                i += 1
            }
            self.steps.deinit()
            self.steps = moved
            self.head = 0
        }
        self.steps.push(step)
    } else {
        var slot = self.at(self.count)
        *slot = step
    }
    self.count += 1
}

// Makes `s` a string this side owns, with room for `need` bytes and the terminator: a literal
// or a GC string is copied to the heap first.
pub fn edit_string_reserve(ptr<string> s, int need):void {
    var h = s as anyptr as ptr<vec_t>
    if h.allocator == null {
        var len = h.length
        var cap = need + 1
        if cap < len + 1 { cap = len + 1 }
        if cap < 16 { cap = 16 }
        var owned = string.alloc(&ac.heap, h.data, len)
        var oh = &owned as anyptr as ptr<vec_t>
        allocatable a0 = (oh as anyptr as ptr<vec_header_t>).allocator
        var data0 = a0.alloc(cap)
        libc.memmove(data0, oh.data, (len + 1) as u64)
        a0.dealloc(oh.data)
        oh.data = data0
        oh.capacity = cap
        *s = owned
        return
    }
    if need + 1 <= h.capacity { return }
    var cap2 = h.capacity * 2
    if cap2 < need + 1 { cap2 = need + 1 }
    allocatable a = (h as anyptr as ptr<vec_header_t>).allocator
    var data = a.alloc(cap2)
    libc.memmove(data, h.data, (h.length + 1) as u64)
    a.dealloc(h.data)
    h.data = data
    h.capacity = cap2
}

// Puts the `len` bytes at `data` in place of start..end.
pub fn edit_string_splice(ptr<string> s, int start, int end, anyptr data, int len):void {
    var h0 = s as anyptr as ptr<vec_t>
    var old = h0.length
    var next = old - (end - start) + len
    edit_string_reserve(s, next)
    var h = s as anyptr as ptr<vec_t>
    var base = h.data as int
    if end < old && start + len != end {
        libc.memmove((base + start + len) as anyptr, (base + end) as anyptr, (old - end) as u64)
    }
    if len > 0 { libc.memmove((base + start) as anyptr, data, len as u64) }
    h.length = next
    var term = (base + next) as anyptr as ptr<u8>
    *term = 0 as u8
}

// s.clear(); s.push_str(&text[start..end]) in place.
pub fn edit_string_set(ptr<string> s, anyptr data, int len):void {
    var h = s as anyptr as ptr<vec_t>
    edit_string_splice(s, 0, h.length, data, len)
}

fn edit_owned(anyptr data, int len):string {
    return string.alloc(&ac.heap, data, len)
}

// History::replace: replaces `start..end` of `text` with `insert`, puts the caret after it and
// records the change.
pub fn edit_history_t.replace(*self, ptr<string> text, ptr<cursor_t> cursor, int start, int end, anyptr insert, int insert_len, int join, f64 now):void {
    self.sync(*text)
    var after = cursor_at(start + insert_len)
    var removed_at = ((*text).ref() as int + start) as anyptr
    var removed_len = end - start
    self.truncate(self.done)
    var sel = cursor.selection()
    var joined = false
    if self.count > 0 && join != EDIT_JOIN_NEVER {
        var last = self.at(self.count - 1)
        var ls = last.after.selection()
        joined = last.join == join && ls[0] == sel[0] && ls[1] == sel[1] && self.has_last && now - self.last < EDIT_JOIN_SECONDS
    }
    if joined {
        var step = self.at(self.count - 1)
        if join == EDIT_JOIN_TYPING {
            // Typing continues where the step's text ends.
            edit_string_splice(&step.inserted, step.inserted.len(), step.inserted.len(), insert, insert_len)
        } else if end == step.at {
            // Backspace deletes before the step's start.
            edit_string_splice(&step.removed, 0, 0, removed_at, removed_len)
            step.at = start
        } else {
            // Delete deletes from it.
            edit_string_splice(&step.removed, step.removed.len(), step.removed.len(), removed_at, removed_len)
        }
    } else {
        self.push_back(edit_step_t{at: start, removed: edit_owned(removed_at, removed_len), inserted: edit_owned(insert, insert_len), join: join, before: *cursor, after: after})
    }
    if self.count > 0 {
        var top = self.at(self.count - 1)
        top.after = after
    }
    self.done = self.count
    edit_string_splice(text, start, end, insert, insert_len)
    *cursor = after
    self.has_last = true
    self.last = now
    self.seen.changed(*text, start, removed_len, insert_len)
}

// History::undo: undoes the last step done; false if there is none.
pub fn edit_history_t.undo(*self, ptr<string> text, ptr<cursor_t> cursor):bool {
    self.sync(*text)
    if self.done == 0 { return false }
    var step = self.at(self.done - 1)
    edit_string_splice(text, step.at, step.at + step.inserted.len(), step.removed.ref(), step.removed.len())
    *cursor = step.before
    self.done -= 1
    self.has_last = false
    self.seen.changed(*text, step.at, step.inserted.len(), step.removed.len())
    return true
}

// History::redo: does the last step undone again; false if there is none.
pub fn edit_history_t.redo(*self, ptr<string> text, ptr<cursor_t> cursor):bool {
    self.sync(*text)
    if self.done >= self.count { return false }
    var step = self.at(self.done)
    edit_string_splice(text, step.at, step.at + step.removed.len(), step.inserted.ref(), step.inserted.len())
    *cursor = step.after
    self.done += 1
    self.has_last = false
    self.seen.changed(*text, step.at, step.removed.len(), step.inserted.len())
    return true
}

// Forgets the steps if the text is no longer as they left it: replaced by the application.
fn edit_history_t.sync(*self, string text):void {
    if self.count > 0 && !self.seen.same(text) { self.reset() }
}
