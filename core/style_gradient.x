mod core

import cpui.render as render

// Port of crates/cpui/src/style.rs Gradient (linear/radial color stops and at).
pub type style_gradient_t = struct {
    render.gradient_shape_t shape
    [u32; 3] colors
    [u16; 3] at
    bool has_via
}

fn style_gradient_position(f32 at):u16 {
    var a = at
    if a < 0.0 { a = 0.0 }
    if a > 1.0 { a = 1.0 }
    return (a * 65535.0 + 0.5) as u16
}
fn style_gradient_new(render.gradient_shape_t shape, render.color_t from, render.color_t to):style_gradient_t {
    return style_gradient_t{
        shape: shape,
        colors: [from.argb(), from.argb(), to.argb()],
        at: [0, 32767, 65535],
        has_via: false,
    }
}
pub fn style_gradient_linear(f32 angle, render.color_t from, render.color_t to):style_gradient_t {
    return style_gradient_new(render.gradient_linear(angle), from, to)
}
pub fn style_gradient_radial(render.color_t from, render.color_t to):style_gradient_t {
    return style_gradient_new(render.gradient_radial(), from, to)
}
pub fn style_gradient_t.via(self, render.color_t color):style_gradient_t {
    var g = self
    g.colors[1] = color.argb()
    g.has_via = true
    return g
}
pub fn style_gradient_t.from_at(self, f32 at):style_gradient_t { var g = self; g.at[0] = style_gradient_position(at); return g }
pub fn style_gradient_t.via_at(self, f32 at):style_gradient_t { var g = self; g.at[1] = style_gradient_position(at); return g }
pub fn style_gradient_t.to_at(self, f32 at):style_gradient_t { var g = self; g.at[2] = style_gradient_position(at); return g }

fn style_gradient_unpack(u32 argb):render.color_t {
    return render.color_hex(argb & 0xffffff).alpha(((argb >> 24) as f32) / 255.0)
}
pub fn style_gradient_t.stop_count(self):int { if self.has_via { return 3 }; return 2 }
pub fn style_gradient_t.stop(self, int i):render.color_stop_t {
    if self.has_via { return render.color_stop_new(style_gradient_unpack(self.colors[i]), (self.at[i] as f32) / 65535.0) }
    var k = 0
    if i > 0 { k = 2 }
    return render.color_stop_new(style_gradient_unpack(self.colors[k]), (self.at[k] as f32) / 65535.0)
}

// CPUI Gradient::with_middle (private helper reused by blend): ensure a middle
// stop exists at the midpoint between the end stops, alpha-aware.
pub fn style_gradient_t.with_middle(self):style_gradient_t {
    return look_gradient_with_middle(self)
}
