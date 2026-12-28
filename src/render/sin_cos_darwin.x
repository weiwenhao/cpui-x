#!target darwin
mod render

// Rust's f32::sin_cos is (self.sin(), self.cos()); on Apple targets LLVM folds the pair into
// __sincosf_stret. Its results differ from separate sinf/cosf calls in about 1 of 1000 inputs
// (by 1 ulp), so arcs (zeno round caps and joins, vector.rs push_arc) must take both from the
// same call to match Rust bit for bit. __sincosf is the pointer form of the same routine.
#linkid __sincosf
fn render_libm_sincosf(f32 x, ptr<f32> sin, ptr<f32> cos):void

pub fn sin_cos(f32 x):(f32, f32) {
    f32 s = 0.0
    f32 c = 0.0
    render_libm_sincosf(x, &s, &c)
    return (s, c)
}
