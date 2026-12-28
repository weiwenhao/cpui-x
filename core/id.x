mod core

import cpui.render as render

// Port of crates/cpui/src/id.rs. CPUI's Id(u64) maps directly to u64 here (Nax
// type aliases are nominal, so the alias would not mix with u64 word hashing).
// `Id::with` hashes a Rust Hash value seeded with the prior id using FxHash;
// Nax has no Hash trait, so typed adapters hash the same byte/word inputs.

pub fn id_root():u64 { return 0x9e3779b97f4a7c15 }

pub fn id_add(u64 id, u64 word):u64 {
    u64 seed = 0x517cc1b727220a95
    return (((id << 5) | (id >> 59)) ^ word) * seed
}

// Mirrors FxHasher::write_u64 / write_usize / write_u32.
pub fn id_with_u64(u64 id, u64 n):u64 { return id_add(id, n) }
pub fn id_with_u32(u64 id, u32 n):u64 { return id_add(id, n as u64) }
pub fn id_with_usize(u64 id, int n):u64 { return id_add(id, n as u64) }

// Mirrors FxHasher::write: 8-byte LE chunks, then remaining bytes individually.
pub fn id_with_bytes(u64 id, anyptr bytes, int len):u64 {
    var hasher = render.fx_hasher_t{hash: id}
    hasher.write(bytes, len)
    return hasher.finish()
}
