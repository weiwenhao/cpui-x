mod core

// Robust f32 finite check (Nax/LLVM optimization can fold v - v to 0 on Windows,
// hiding NaN from `v - v == 0`). Equality catches NaN; range catches ±Infinity.
pub fn float_finite(f32 v):bool {
    if v != v { return false }
    f32 biggest = 3.4028235e38 as f32
    return v <= biggest && v >= -biggest
}
