mod render

// Port of cpui-render/src/cache.rs (part 1): FxHasher.
// Generations<K,V> and StrokeCache depend on the not-yet-ported Canvas/Stroke/
// VectorScratch types; they follow after draw/canvas.rs and vector.rs.

pub type fx_hasher_t = struct {
    u64 hash
}

// CPUI FxHasher SEED (golden ratio fraction in 64 bits).
const FX_SEED = 0x517cc1b727220a95

pub fn fx_hasher_new():fx_hasher_t {
    return fx_hasher_t{}
}

pub fn fx_hasher_t.add(*self, u64 word) {
    var h = self.hash
    var rot = (h << 5) | (h >> 59)
    h = rot ^ word
    h = h * FX_SEED
    self.hash = h
}

pub fn fx_hasher_t.write_u8(*self, u8 i) { self.add(i as u64) }
pub fn fx_hasher_t.write_u32(*self, u32 i) { self.add(i as u64) }
pub fn fx_hasher_t.write_u64(*self, u64 i) { self.add(i) }
pub fn fx_hasher_t.write_usize(*self, int i) { self.add(i as u64) }

// Hasher::write: 8-byte little-endian chunks, then remaining bytes individually.
pub fn fx_hasher_t.write(*self, anyptr bytes, int len) {
    if len <= 0 { return }
    var words = len / 8
    if words > 0 { self.hash = fx_hash_u64s(self.hash, bytes, words) }
    var offset = words * 8
    if offset < len { self.hash = fx_hash_bytes(self.hash, (bytes as int + offset) as anyptr, len - offset) }
}

pub fn fx_hasher_t.finish(self):u64 {
    return self.hash
}
