mod core

import allocator as ac

// An open-addressed index from a widget id to the position of its entry in a vec, the lookup of CPUI's
// IdMap<Id, _>. Entries live in the caller's vec; this only answers "where is id". Clearing starts a new
// generation, so a slot of an older generation counts as empty and nothing is rewritten.
pub type id_slot_t = struct {
    u64 id
    int idx
    int gen
}

pub type id_index_t = struct {
    vec<id_slot_t> slots
    int mask
    int gen
    int count
}

pub fn id_index_new():id_index_t {
    return id_index_t{slots: vec<id_slot_t>.alloc(&ac.heap, id_slot_t{}, 0), mask: -1, gen: 1, count: 0}
}

pub fn id_index_t.deinit(*self):void {
    self.slots.deinit()
}

fn id_index_hash(u64 id):u64 {
    var h = id * (0x9e3779b97f4a7c15 as u64)
    return h ^ (h >> 32)
}

// The position stored for `id`, or -1.
pub fn id_index_t.find(*self, u64 id):int {
    if self.mask < 0 { return -1 }
    var mask = self.mask
    var pos = (id_index_hash(id) & (mask as u64)) as int
    for true {
        var s = &self.slots[pos]
        if s.gen != self.gen { return -1 }
        if s.id == id { return s.idx }
        pos = (pos + 1) & mask
    }
    return -1
}

fn id_index_t.place(*self, u64 id, int idx):void {
    var mask = self.mask
    var pos = (id_index_hash(id) & (mask as u64)) as int
    for self.slots[pos].gen == self.gen {
        pos = (pos + 1) & mask
    }
    self.slots[pos] = id_slot_t{id: id, idx: idx, gen: self.gen}
}

// Records that `id` is at `idx`; the caller has checked with find that it is not there yet.
pub fn id_index_t.insert(*self, u64 id, int idx):void {
    if (self.count + 1) * 2 > self.mask + 1 {
        var old = self.slots
        var old_len = self.mask + 1
        var cap = 64
        for cap < (self.count + 1) * 4 {
            cap = cap * 2
        }
        self.slots = vec<id_slot_t>.alloc(&ac.heap, id_slot_t{}, cap)
        self.mask = cap - 1
        var live = self.gen
        self.gen = 1
        var i = 0
        for i < old_len {
            var s = old[i]
            if s.gen == live { self.place(s.id, s.idx) }
            i += 1
        }
        old.deinit()
    }
    self.place(id, idx)
    self.count += 1
}

// Forgets every id.
pub fn id_index_t.clear(*self):void {
    self.gen += 1
    self.count = 0
}
