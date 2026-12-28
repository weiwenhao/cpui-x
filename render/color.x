mod render

// Port of cpui-render/src/color.rs. Non-premultiplied sRGB components 0..1.

pub type color_t = struct {
    f32 r
    f32 g
    f32 b
    f32 a
}

pub fn color_hex(u32 rgb):color_t {
    return color_t{
        r: (((rgb >> 16) & 255) as f32) / 255.0,
        g: (((rgb >> 8) & 255) as f32) / 255.0,
        b: ((rgb & 255) as f32) / 255.0,
        a: 1.0,
    }
}

pub fn color_t.alpha(self, f32 a):color_t {
    return color_t{r: self.r, g: self.g, b: self.b, a: a}
}

fn clamp01(f32 v):f32 {
    if v < 0.0 { return 0.0 }
    if v > 1.0 { return 1.0 }
    return v
}

pub fn color_t.mix(self, color_t other, f32 t):color_t {
    var k = clamp01(t)
    return color_t{
        r: self.r + (other.r - self.r) * k,
        g: self.g + (other.g - self.g) * k,
        b: self.b + (other.b - self.b) * k,
        a: self.a + (other.a - self.a) * k,
    }
}

fn channel(f32 v):u32 {
    var c = clamp01(v) * 255.0 + 0.5
    return c as u32
}

pub fn color_t.argb(self):u32 {
    return (channel(self.a) << 24) | (channel(self.r) << 16) | (channel(self.g) << 8) | channel(self.b)
}
