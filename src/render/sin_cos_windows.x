#!target windows
mod render

import libc

// Rust's f32::sin_cos is (self.sin(), self.cos()); the MSVC runtime has no sincos, so LLVM
// keeps the two calls.
pub fn sin_cos(f32 x):(f32, f32) {
    return (libc.sinf(x), libc.cosf(x))
}
