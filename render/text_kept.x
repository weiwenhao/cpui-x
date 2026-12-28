mod render

import libc

// What the caches of lines and words keep, by hash. Everything of a generation lies in blocks that are freed as a whole:
// thousands of small pieces, freed in another order than they came, would leave the heap full of holes.

type text_kept_place_t = struct {
    // The hash, 0 for a free place: probing reads this alone.
    u64 key
    // Null once a newer generation has it.
    anyptr at
}

type text_kept_t = struct {
    ptr<text_kept_place_t> places
    int capacity
    int count
    // Each block starts with the address of the next; what comes goes into the first, of which `taken` bytes are in use.
    anyptr blocks
    int taken
    // Of all blocks.
    int bytes
}

// How many places there are at first; they double as they fill.
const TEXT_KEPT_CAPACITY = 64
const TEXT_KEPT_BLOCK = 32768

fn text_kept_t.free(*self):void {
    var block = self.blocks
    for block != null {
        var next = *(block as ptr<anyptr>)
        libc.free(block)
        block = next
    }
    libc.free(self.places as anyptr)
    *self = text_kept_t{}
}

// Room for `bytes` in the blocks.
fn text_kept_t.room(*self, int bytes):anyptr {
    var whole = (bytes + 7) & -8
    if self.blocks == null || self.taken + whole > TEXT_KEPT_BLOCK {
        var size = TEXT_KEPT_BLOCK
        if whole + 8 > size { size = whole + 8 }
        var block = libc.malloc(size as u64)
        *(block as ptr<anyptr>) = self.blocks
        self.blocks = block
        self.taken = 8
        self.bytes += size
    }
    var at = (self.blocks as int + self.taken) as anyptr
    self.taken += whole
    return at
}

// 0 marks a free place.
fn text_kept_key(u64 hash):u64 {
    if hash == 0 as u64 { return 1 as u64 }
    return hash
}

// The first place of `key`: its high half folded in, since the final multiply of FxHasher leaves the low bits depending on
// few input bits.
fn text_kept_t.first(*self, u64 key):int {
    return ((key ^ (key >> 32)) & ((self.capacity - 1) as u64)) as int
}

fn text_kept_t.place(*self, int i):ptr<text_kept_place_t> {
    return (self.places as anyptr as int + i * @sizeof(text_kept_place_t)) as anyptr as ptr<text_kept_place_t>
}

// The first place that has `hash`, or with `after` the next one after it; null for none.
fn text_kept_t.find(*self, u64 hash, ptr<text_kept_place_t> after):ptr<text_kept_place_t> {
    if self.count == 0 { return null }
    var key = text_kept_key(hash)
    var mask = self.capacity - 1
    var i = self.first(key)
    if after != null { i = ((after as anyptr as int - (self.places as anyptr as int)) / @sizeof(text_kept_place_t) + 1) & mask }
    var p = self.place(i)
    for p.key != (0 as u64) {
        if p.key == key && p.at != null { return p }
        i = (i + 1) & mask
        p = self.place(i)
    }
    return null
}

fn text_kept_t.put(*self, u64 hash, anyptr at):void {
    if (self.count + 1) * 4 >= self.capacity * 3 { self.grow() }
    var key = text_kept_key(hash)
    var i = self.first(key)
    var p = self.place(i)
    for p.key != (0 as u64) {
        i = (i + 1) & (self.capacity - 1)
        p = self.place(i)
    }
    *p = text_kept_place_t{key: key, at: at}
    self.count += 1
}

fn text_kept_t.grow(*self):void {
    var before = *self
    self.capacity = before.capacity * 2
    if self.capacity == 0 { self.capacity = TEXT_KEPT_CAPACITY }
    self.places = libc.calloc(self.capacity as u64, @sizeof(text_kept_place_t) as u64) as ptr<text_kept_place_t>
    self.count = 0
    var i = 0
    for i < before.capacity {
        var p = before.place(i)
        i += 1
        if p.at != null { self.put(p.key, p.at) }
    }
    libc.free(before.places as anyptr)
}
