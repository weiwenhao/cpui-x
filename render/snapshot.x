mod render

// Renderer::snapshot result (renderer.rs): physical pixels row-major.
pub type snapshot_t = struct {
    vec<u32> pixels
    u32 width
    u32 height
}
pub fn snapshot_t.pixel(self, u32 x, u32 y):u32 { return self.pixels[(y * self.width + x) as int] }
