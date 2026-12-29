mod render

import libc

pub fn fabs_f32(f32 v):f32 { if v < 0.0 { return -v }; return v }
pub fn max_f32(f32 a, f32 b):f32 { if a > b { return a }; return b }
pub fn min_f32(f32 a, f32 b):f32 { if a < b { return a }; return b }

pub fn clamp_f32(f32 v, f32 lo, f32 hi):f32 {
    if v < lo { return lo }
    if v > hi { return hi }
    return v
}

pub fn clamp01(f32 v):f32 {
    if v < 0.0 { return 0.0 }
    if v > 1.0 { return 1.0 }
    return v
}

pub fn f32_bits(f32 v):u32 {
    var x = v
    return *(&x as anyptr as ptr<u32>)
}

pub fn f32_finite(f32 v):bool {
    var bits = f32_bits(v)
    return (bits & 0x7f800000) != 0x7f800000
}

// f32::rem_euclid: the rest of a division that is never negative.
pub fn rem_euclid_f32(f32 a, f32 b):f32 {
    var r = libc.fmodf(a, b)
    if r < 0.0 { r += b }
    return r
}
