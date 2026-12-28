mod core

import allocator as ac
import libc
import cpui.render as render

// Port of crates/cpui/src/context/labels.rs: per-pass cache of wrapped label
// widths (`wrap::measure`) and broken line ranges (`break_lines`/`clamp_lines`),
// retaining entries seen on the previous pass and dropping stale ones.

pub type label_lines_entry_t = struct {
    u32 width_bits
    bool has_clamp
    u32 clamp
    vec<text_wrap_range_t> ranges
    bool cut
    u64 seen
}

pub type label_entry_t = struct {
    u64 hash
    render.font_t font
    string text
    // text's bytes and length, read when matching without a call into the runtime
    anyptr text_data
    int text_len
    f32 widest
    f32 min_w
    // Without a newline and a tab, where its one line ends when all of it fits: before the blanks at the end. Else -1.
    int one_line
    render.text_metrics_t metrics
    vec<label_lines_entry_t> lines
    u64 seen
}

// The entries that the texts of a pass found, in turn, or -1. The next pass mostly asks for the same texts in the same
// order, so that comparing one text finds its entry, without hashing it.
pub type label_trail_t = struct {
    vec<i32> entries
    int at
}

fn label_trail_new():label_trail_t {
    return label_trail_t{entries: vec<i32>.alloc(&ac.heap, 0, 0), at: 0}
}

// A pass that asked for nothing leaves the guesses of the one before.
fn label_trail_t.begin(*self):void {
    if self.at > 0 { frame_vec_truncate(&self.entries, self.at) }
    self.at = 0
}

// The text asked for last has entry `at`.
fn label_trail_t.found(*self, int at):void {
    var k = self.at - 1
    if k < self.entries.len() {
        self.entries[k] = at as i32
    } else {
        self.entries.push(at as i32)
    }
}

pub type label_cache_t = struct {
    u64 pass
    vec<label_entry_t> entries
    // Of the texts placed, and of those wrapped.
    label_trail_t placed
    label_trail_t wrapped
    // Where each entry went when some were dropped.
    vec<i32> moved
    // Entries seen since pass `used` are kept, and the pass that was so before.
    u64 used
    u64 used_before
    // hash -> the first entry with that hash; an entry sharing a hash with an earlier one is found by scanning.
    id_index_t index
    // The last two fonts hashed and the hashes of their fields: most labels of a pass share a few
    // fonts, such as a heading's and a body's, so they hash only their text. memo_older is the one
    // to replace next.
    int memo_count
    int memo_older
    render.font_t memo_font_a
    u64 memo_hash_a
    render.font_t memo_font_b
    u64 memo_hash_b
}

pub fn label_cache_new():label_cache_t {
    return label_cache_t{
        pass: 0 as u64,
        entries: vec<label_entry_t>.alloc(&ac.heap, label_entry_t{}, 0),
        index: id_index_new(),
        placed: label_trail_new(),
        wrapped: label_trail_new(),
        moved: vec<i32>.alloc(&ac.heap, 0, 0),
    }
}

fn label_f32_bits(f32 x):u32 {
    var p = &x as anyptr as ptr<u32>
    return *p
}

// The bits of a float that is already in memory, read as an integer load.
fn label_f32_bits_at(ptr<f32> x):u32 {
    return *(x as anyptr as ptr<u32>)
}

fn label_font_eq(ptr<render.font_t> a, ptr<render.font_t> b):bool {
    return a.kind == b.kind && a.custom_index == b.custom_index && label_f32_bits_at(&a.size) == label_f32_bits_at(&b.size) && a.weight == b.weight && a.italic == b.italic && a.tabular_nums == b.tabular_nums && label_f32_bits_at(&a.letter_spacing) == label_f32_bits_at(&b.letter_spacing)
}

fn label_font_hash(render.font_t f):u64 {
    var h = id_add(id_root(), f.kind as u64)
    h = id_add(h, f.custom_index as u64)
    h = id_add(h, label_f32_bits(f.size) as u64)
    h = id_add(h, f.weight as u64)
    var flags = 0 as u64
    if f.italic { flags = flags | (1 as u64) }
    if f.tabular_nums { flags = flags | (2 as u64) }
    h = id_add(h, flags)
    return id_add(h, label_f32_bits(f.letter_spacing) as u64)
}

fn label_text_hash(u64 h, anyptr data, int len):u64 {
    // id_with_bytes(h, data, len) and then id_add(len), in one call
    return render.fx_hash_str(h, data, len)
}

// The key of a label, with the font's part kept from the last two fonts hashed.
pub fn label_cache_t.hash(*self, ptr<render.font_t> f, anyptr data, int len):u64 {
    if self.memo_count > 0 && label_font_eq(&self.memo_font_a, f) {
        self.memo_older = 1
        return label_text_hash(self.memo_hash_a, data, len)
    }
    if self.memo_count > 1 && label_font_eq(&self.memo_font_b, f) {
        self.memo_older = 0
        return label_text_hash(self.memo_hash_b, data, len)
    }
    var h = label_font_hash(*f)
    if self.memo_count == 0 || self.memo_older == 0 {
        self.memo_font_a = *f
        self.memo_hash_a = h
        self.memo_older = 1
    } else {
        self.memo_font_b = *f
        self.memo_hash_b = h
        self.memo_older = 0
    }
    if self.memo_count < 2 { self.memo_count += 1 }
    return label_text_hash(h, data, len)
}

fn label_entry_deinit(ptr<label_entry_t> e):void {
    e.text.deinit()
    var j = 0
    for j < e.lines.len() {
        e.lines[j].ranges.deinit()
        j += 1
    }
    e.lines.deinit()
}

pub fn label_cache_t.clear(*self):void {
    var i = 0
    for i < self.entries.len() {
        label_entry_deinit(&self.entries[i])
        i += 1
    }
    frame_vec_clear(&self.entries)
    self.index.clear()
    frame_vec_clear(&self.placed.entries)
    frame_vec_clear(&self.wrapped.entries)
}

pub fn label_cache_t.deinit(*self):void {
    self.clear()
    self.entries.deinit()
    self.index.deinit()
    self.placed.entries.deinit()
    self.wrapped.entries.deinit()
    self.moved.deinit()
}

// Where the entries of a trail went when those marked -1 in `moved` were dropped.
fn label_trail_t.follow_moves(*self, ptr<vec<i32>> moved):void {
    var i = 0
    for i < self.entries.len() {
        var at = self.entries[i]
        if at >= 0 { self.entries[i] = (*moved)[at as int] }
        i += 1
    }
}

pub fn label_cache_t.begin(*self, u64 pass):void {
    var last = self.used
    self.used_before = last
    self.used = pass
    self.placed.begin()
    self.wrapped.begin()
    var kept = 0
    var dropped = false
    var i = 0
    for i < self.entries.len() {
        var e = &self.entries[i]
        if e.seen >= last {
            var lkept = 0
            var j = 0
            for j < e.lines.len() {
                if e.lines[j].seen >= last {
                    if lkept != j { e.lines[lkept] = e.lines[j] }
                    lkept += 1
                } else {
                    e.lines[j].ranges.deinit()
                }
                j += 1
            }
            frame_vec_truncate(&e.lines, lkept)
            if kept != i { self.entries[kept] = self.entries[i] }
            if dropped { self.moved.push(kept as i32) }
            kept += 1
        } else {
            label_entry_deinit(e)
            if !dropped {
                dropped = true
                frame_vec_clear(&self.moved)
                var k = 0
                for k < i {
                    self.moved.push(k as i32)
                    k += 1
                }
            }
            self.moved.push(-1)
        }
        i += 1
    }
    frame_vec_truncate(&self.entries, kept)
    self.pass = pass
    // With none dropped none moved, and the index still holds their positions.
    if !dropped { return }
    // entries moved down, so the positions the index and the trails hold are stale
    self.placed.follow_moves(&self.moved)
    self.wrapped.follow_moves(&self.moved)
    self.index.clear()
    var k = 0
    for k < self.entries.len() {
        if self.index.find(self.entries[k].hash) < 0 { self.index.insert(self.entries[k].hash, k) }
        k += 1
    }
}

fn label_entry_matches(ptr<label_entry_t> e, u64 hash, ptr<render.font_t> font, anyptr data, int len):bool {
    if e.hash == hash && e.text_len == len && label_font_eq(&e.font, font) {
        return len == 0 || libc.memcmp(e.text_data, data, len as u64) == 0
    }
    return false
}

pub fn label_cache_t.find(*self, u64 hash, ptr<render.font_t> font, anyptr data, int len):int {
    var at = self.index.find(hash)
    // No entry has this hash.
    if at < 0 { return -1 }
    var first = &self.entries[at]
    if label_entry_matches(first, hash, font, data, len) {
        first.seen = self.pass
        return at
    }
    // Another entry shares the hash: rare, so scan.
    var i = 0
    var n = self.entries.len()
    for i < n {
        var e = &self.entries[i]
        if label_entry_matches(e, hash, font, data, len) {
            e.seen = self.pass
            return i
        }
        i += 1
    }
    return -1
}

// The texts of this pass were those of the pass before, and most were not asked for: what that one used stays.
fn label_cache_t.keep_used(*self):void {
    self.used = self.used_before
}

// The texts placed so far were counted but not asked for.
fn label_cache_t.touch_placed(*self):void {
    var i = 0
    for i < self.placed.at && i < self.placed.entries.len() {
        var at = self.placed.entries[i] as int
        if at >= 0 { self.entries[at].seen = self.pass }
        i += 1
    }
}

// The next text of `trail`: its entry, or -1 and its hash.
pub fn label_cache_t.follow(*self, ptr<label_trail_t> trail, ptr<render.font_t> font, anyptr data, int len, ptr<u64> hash):int {
    var k = trail.at
    trail.at = k + 1
    if k < trail.entries.len() {
        var guess = trail.entries[k] as int
        if guess >= 0 {
            var e = &self.entries[guess]
            if e.text_len == len && label_font_eq(&e.font, font) && (len == 0 || libc.memcmp(e.text_data, data, len as u64) == 0) {
                e.seen = self.pass
                return guess
            }
        }
    }
    *hash = self.hash(font, data, len)
    var at = self.find(*hash, font, data, len)
    trail.found(at)
    return at
}

// label_entry_t.one_line of the text.
fn label_one_line(string text):int {
    var len = text.len()
    if len == 0 { return -1 }
    var data = text.ref()
    var i = 0
    for i < len {
        var b = text_wrap_byte(data, i)
        if b == 10 || b == 9 { return -1 }
        i += 1
    }
    return text_wrap_trim_end(text, 0, len)
}

pub fn label_cache_t.insert_widths(*self, u64 hash, render.font_t font, anyptr data, int len, f32 widest, f32 min_w, render.text_metrics_t metrics):int {
    var owned = ''
    if len > 0 {
        owned = string.alloc(&ac.heap, data, len)
    } else {
        [u8; 1] zero = [0]
        owned = string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    }
    var entry = label_entry_t{
        hash: hash,
        font: font,
        text: owned,
        text_data: owned.ref(),
        text_len: len,
        widest: widest,
        min_w: min_w,
        one_line: label_one_line(owned),
        metrics: metrics,
        lines: vec<label_lines_entry_t>.alloc(&ac.heap, label_lines_entry_t{}, 0),
        seen: self.pass,
    }
    self.entries.push(entry)
    var at = self.entries.len() - 1
    if self.index.find(hash) < 0 { self.index.insert(hash, at) }
    return at
}

pub fn label_cache_t.find_lines(*self, int entry_idx, f32 width, bool has_clamp, u32 clamp):int {
    if entry_idx < 0 || entry_idx >= self.entries.len() { return -1 }
    var wb = label_f32_bits(width)
    var e = &self.entries[entry_idx]
    e.seen = self.pass
    var j = 0
    var n = e.lines.len()
    for j < n {
        var le = &e.lines[j]
        if le.width_bits == wb && le.has_clamp == has_clamp && (!has_clamp || le.clamp == clamp) {
            le.seen = self.pass
            return j
        }
        j += 1
    }
    return -1
}

pub fn label_cache_t.store_lines(*self, int entry_idx, f32 width, bool has_clamp, u32 clamp, vec<text_wrap_range_t> ranges, bool cut):int {
    if entry_idx < 0 || entry_idx >= self.entries.len() {
        ranges.deinit()
        return -1
    }
    var e = &self.entries[entry_idx]
    e.seen = self.pass
    var le = label_lines_entry_t{
        width_bits: label_f32_bits(width),
        has_clamp: has_clamp,
        clamp: clamp,
        ranges: ranges,
        cut: cut,
        seen: self.pass,
    }
    e.lines.push(le)
    return e.lines.len() - 1
}
