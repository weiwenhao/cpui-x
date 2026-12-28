mod core

import cpui.render as render

// Port of cpui/src/style.rs Look (appearance fields an interaction state changes
// from the base style): diff, is_empty, blend. Option<Option<T>> is flattened
// to has_<field>/<field>_has flags.

pub type look_t = struct {
    bool has_background
    bool background_has
    render.color_t background
    bool has_gradient
    bool gradient_has
    style_gradient_t gradient
    bool has_border
    bool border_has
    f32 border_width
    render.color_t border_color
    bool has_border_style
    int border_style
    bool has_radius
    render.corners_t radius
    bool has_shadow
    bool shadow_has
    box_shadow_t shadow
    bool has_ring
    bool ring_has
    f32 ring_width
    render.color_t ring_color
    bool has_opacity
    f32 opacity
}

fn look_color_eq(render.color_t a, render.color_t b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}
fn look_gradient_shape_eq(render.gradient_shape_t a, render.gradient_shape_t b):bool {
    return a.kind == b.kind && a.angle == b.angle
}
fn look_gradient_eq(style_gradient_t a, style_gradient_t b):bool {
    if !look_gradient_shape_eq(a.shape, b.shape) || a.has_via != b.has_via { return false }
    var i = 0
    for i < 3 {
        if a.colors[i] != b.colors[i] || a.at[i] != b.at[i] { return false }
        i += 1
    }
    return true
}
fn look_corners_eq(render.corners_t a, render.corners_t b):bool {
    return a.top_left == b.top_left && a.top_right == b.top_right && a.bottom_right == b.bottom_right && a.bottom_left == b.bottom_left
}
fn look_box_shadow_eq(box_shadow_t a, box_shadow_t b):bool {
    return a.blur == b.blur && a.offset_x == b.offset_x && a.offset_y == b.offset_y && a.spread == b.spread && look_color_eq(a.color, b.color)
}

pub fn style_look_diff(style_t base, style_t changed):look_t {
    var l = look_t{}
    if base.has_background != changed.has_background || (base.has_background && !look_color_eq(base.background, changed.background)) {
        l.has_background = true; l.background_has = changed.has_background; l.background = changed.background
    }
    if base.has_gradient != changed.has_gradient || (base.has_gradient && !look_gradient_eq(base.gradient, changed.gradient)) {
        l.has_gradient = true; l.gradient_has = changed.has_gradient; l.gradient = changed.gradient
    }
    if base.has_border != changed.has_border || (base.has_border && (base.border_width != changed.border_width || !look_color_eq(base.border_color, changed.border_color))) {
        l.has_border = true; l.border_has = changed.has_border; l.border_width = changed.border_width; l.border_color = changed.border_color
    }
    if base.border_style != changed.border_style {
        l.has_border_style = true; l.border_style = changed.border_style as int
    }
    if !look_corners_eq(base.radius, changed.radius) {
        l.has_radius = true; l.radius = changed.radius
    }
    var bs = base.outer_shadow()
    var cs = changed.outer_shadow()
    if bs.ok != cs.ok || (bs.ok && !look_box_shadow_eq(bs.value, cs.value)) {
        l.has_shadow = true; l.shadow_has = cs.ok; l.shadow = cs.value
    }
    if base.has_ring != changed.has_ring || (base.has_ring && (base.ring_width != changed.ring_width || !look_color_eq(base.ring_color, changed.ring_color))) {
        l.has_ring = true; l.ring_has = changed.has_ring; l.ring_width = changed.ring_width; l.ring_color = changed.ring_color
    }
    if base.opacity != changed.opacity {
        l.has_opacity = true; l.opacity = changed.opacity
    }
    return l
}

pub fn look_t.is_empty(self):bool {
    return !self.has_background && !self.has_gradient && !self.has_border && !self.has_border_style && !self.has_radius && !self.has_shadow && !self.has_ring && !self.has_opacity
}

fn look_gradient_clear(style_gradient_t g):style_gradient_t {
    var out = g
    var i = 0
    for i < 3 {
        out.colors[i] = out.colors[i] & 0x00ffffff
        i += 1
    }
    return out
}
fn look_gradient_with_middle(style_gradient_t g):style_gradient_t {
    if g.has_via { return g }
    var out = g
    var at = ((g.at[0] as f32) + (g.at[2] as f32)) / (2.0 as f32)
    var from = style_gradient_unpack(g.colors[0])
    var to = style_gradient_unpack(g.colors[2])
    var alpha = (from.a + to.a) / (2.0 as f32)
    var cr = (from.r + to.r) / 2.0
    var cg = (from.g + to.g) / 2.0
    var cb = (from.b + to.b) / 2.0
    if alpha > (0.0 as f32) {
        cr = (from.r * from.a + to.r * to.a) / (2.0 as f32) / alpha
        cg = (from.g * from.a + to.g * to.a) / (2.0 as f32) / alpha
        cb = (from.b * from.a + to.b * to.a) / (2.0 as f32) / alpha
    }
    var middle = render.color_t{r: cr, g: cg, b: cb, a: alpha}
    out.colors[1] = middle.argb()
    out.at[1] = (at + (0.5 as f32)) as u16
    out.has_via = true
    return out
}

pub type look_gradient_option_t = struct {
    bool has
    style_gradient_t value
}
pub fn style_blend_gradient(bool from_has, style_gradient_t from, bool to_has, style_gradient_t to, f32 t):look_gradient_option_t {
    if t >= (1.0 as f32) {
        if to_has { return look_gradient_option_t{has: true, value: to} }
        return look_gradient_option_t{}
    }
    if !from_has && !to_has { return look_gradient_option_t{} }
    var a = from
    var b = to
    if !from_has { a = look_gradient_clear(to) } else if !to_has { b = look_gradient_clear(from) }
    var shape = a.shape
    if a.shape.kind == b.shape.kind {
        if a.shape.kind == render.GRADIENT_LINEAR {
            shape = render.gradient_linear(a.shape.angle + (b.shape.angle - a.shape.angle) * t)
        } else {
            shape = a.shape
        }
    } else if t >= (0.5 as f32) { shape = b.shape }
    var aa = look_gradient_with_middle(a)
    var bb = look_gradient_with_middle(b)
    var out = aa
    out.shape = shape
    var i = 0
    for i < 3 {
        var ca = style_gradient_unpack(aa.colors[i])
        var cb = style_gradient_unpack(bb.colors[i])
        out.colors[i] = ca.mix(cb, t).argb()
        var at = (aa.at[i] as f32) + ((bb.at[i] as f32) - (aa.at[i] as f32)) * t
        out.at[i] = (at + (0.5 as f32)) as u16
        i += 1
    }
    return look_gradient_option_t{has: true, value: out}
}

pub fn look_t.blend(self, style_t base_in, f32 t):style_t {
    if t <= (0.0 as f32) { return base_in }
    var style = base_in
    if self.has_background {
        var r = style_blend_color(base_in.has_background, base_in.background, self.background_has, self.background, t)
        style.has_background = r.has
        style.background = r.value
    }
    if self.has_gradient {
        var rg = style_blend_gradient(base_in.has_gradient, base_in.gradient, self.gradient_has, self.gradient, t)
        style.has_gradient = rg.has
        style.gradient = rg.value
    }
    if self.has_border {
        var rb = style_blend_line(base_in.has_border, base_in.border_width, base_in.border_color, self.border_has, self.border_width, self.border_color, t)
        style.has_border = rb.has
        style.border_width = rb.width
        style.border_color = rb.color
    }
    if self.has_border_style && t >= (0.5 as f32) { style.border_style = self.border_style as u8 }
    if self.has_radius {
        var a = base_in.radius
        var b = self.radius
        style.radius = render.corners_from(a.top_left + (b.top_left - a.top_left) * t, a.top_right + (b.top_right - a.top_right) * t, a.bottom_right + (b.bottom_right - a.bottom_right) * t, a.bottom_left + (b.bottom_left - a.bottom_left) * t)
    }
    if self.has_shadow {
        var bs = base_in.outer_shadow()
        var rs = style_blend_shadow(bs.ok, bs.value, self.shadow_has, self.shadow, t)
        if rs.has { style = style.box_shadow(rs.value) } else { style.has_shadow = false }
    }
    if self.has_ring {
        var rr = style_blend_line(base_in.has_ring, base_in.ring_width, base_in.ring_color, self.ring_has, self.ring_width, self.ring_color, t)
        style.has_ring = rr.has
        style.ring_width = rr.width
        style.ring_color = rr.color
    }
    if self.has_opacity {
        style.opacity = base_in.opacity + (self.opacity - base_in.opacity) * t
    }
    return style
}
