#!target linux
mod render

// Rust's f32::sin_cos is (self.sin(), self.cos()); LLVM folds the pair into one libm sincos call
// where the target has one. On Linux (glibc, musl) that is sincosf.
#linkid sincosf
fn render_libm_sincosf(f32 x, ptr<f32> sin, ptr<f32> cos):void

pub fn sin_cos(f32 x):(f32, f32) {
    f32 s = 0.0
    f32 c = 0.0
    render_libm_sincosf(x, &s, &c)
    return (s, c)
}
