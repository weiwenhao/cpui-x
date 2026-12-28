mod core

import libc
import cpui.render as render

// The pure parts of paint.rs that paint_software.x draws with: ring_inside, solid_width, choice_edge,
// the check, radio and switch geometry, and broken borders.

fn paint_corners_clamp(render.corners_t c, f32 lo, f32 hi):render.corners_t {
    var tl = c.top_left
    var tr = c.top_right
    var br = c.bottom_right
    var bl = c.bottom_left
    if tl < lo { tl = lo }
    if tl > hi { tl = hi }
    if tr < lo { tr = lo }
    if tr > hi { tr = hi }
    if br < lo { br = lo }
    if br > hi { br = hi }
    if bl < lo { bl = lo }
    if bl > hi { bl = hi }
    return render.corners_from(tl, tr, br, bl)
}

fn paint_corners_sub(render.corners_t c, f32 amount):render.corners_t {
    return render.corners_from(
        paint_float_max(c.top_left - amount, 0.0 as f32),
        paint_float_max(c.top_right - amount, 0.0 as f32),
        paint_float_max(c.bottom_right - amount, 0.0 as f32),
        paint_float_max(c.bottom_left - amount, 0.0 as f32),
    )
}

fn paint_corners_add(render.corners_t c, f32 amount):render.corners_t {
    return render.corners_from(
        c.top_left + amount,
        c.top_right + amount,
        c.bottom_right + amount,
        c.bottom_left + amount,
    )
}

fn paint_float_max(f32 a, f32 b):f32 { if a > b { return a }; return b }
fn paint_float_min(f32 a, f32 b):f32 { if a < b { return a }; return b }

// paint.rs ring_inside: a ring goes inside when the edge of what the node is
// shown in would cut it and there is room for it. `has_parent=false` is
// parent == NONE.
pub fn paint_ring_inside(style_t style, render.rect_t rect, render.rect_t window, bool has_parent, render.rect_t parent_clip, bool is_float):bool {
    if !style.has_ring { return false }
    var w = style.ring_width
    var shown = window
    if has_parent && !is_float { shown = window.intersect(parent_clip) }
    var outer = rect.inset(-w, -w)
    var room = rect.w >= 4.0 as f32 * w && rect.h >= 4.0 as f32 * w
    var cut = outer.x < shown.x || outer.y < shown.y || outer.right() > shown.right() || outer.bottom() > shown.bottom()
    return room && cut
}

// paint.rs solid_width: width of a solid border, which a gradient stays inside.
pub fn paint_solid_width(style_t style, f32 scale):f32 {
    if style.has_border && style.border_style == BORDER_SOLID {
        return paint_line_width(style.border_width, scale)
    }
    return 0.0 as f32
}

// paint.rs choice_edge.
pub fn paint_choice_edge(paint_ink_t theme, f32 on, f32 hover):render.color_t {
    var off = theme.border_strong.mix(theme.muted_foreground, 0.5 as f32 * hover)
    var accent = theme.accent.mix(theme.accent_hover, hover)
    return off.mix(accent, on)
}

// The shared inner fill of check and radio: surface mixed with the accent's
// hover-adjusted fill by `on`.
pub fn paint_choice_fill(paint_ink_t theme, f32 on, f32 hover):render.color_t {
    var accent = theme.accent.mix(theme.accent_hover, hover)
    return theme.surface.mix(accent, on)
}

// switch track colour: off deepens under the pointer, on blends to accent.
pub fn paint_switch_track(paint_ink_t theme, f32 on, f32 hover):render.color_t {
    var off = theme.border_strong.mix(theme.muted_foreground, 0.3 as f32 * hover)
    var accent = theme.accent.mix(theme.accent_hover, hover)
    return off.mix(accent, on)
}

// switch knob: a circle stretched by `press` while held.
pub fn paint_switch_knob(render.rect_t rect, f32 on, f32 press):render.rect_t {
    var d = rect.h - 4.0 as f32
    var w = d + 4.0 as f32 * press
    return render.rect_new(rect.x + 2.0 as f32 + on * (rect.w - 4.0 as f32 - w), rect.y + 2.0 as f32, w, d)
}

pub fn paint_switch_knob_radius(render.rect_t rect):f32 {
    return (rect.h - 4.0 as f32) / 2.0 as f32
}

// paint.rs paint_broken_border plan: middle rect, corner radii, whole number
// of periods and the dash pattern/cap for a dashed or dotted border.
pub type paint_border_plan_t = struct {
    bool valid
    render.rect_t middle
    render.corners_t radius
    f32 width
    int kind
    f32 length
    f32 period
    f32 dash0
    f32 dash1
    int cap
}

pub fn paint_broken_border_plan(render.rect_t rect, render.corners_t radius, f32 width, int kind):paint_border_plan_t {
    var out = paint_border_plan_t{}
    if width <= 0.0 as f32 { return out }
    var middle = rect.inset(width / 2.0 as f32, width / 2.0 as f32)
    if middle.w <= 0.0 as f32 || middle.h <= 0.0 as f32 { return out }
    var limit = paint_float_min(middle.w, middle.h) / 2.0 as f32
    out.radius = paint_corners_clamp(paint_corners_sub(radius, width / 2.0 as f32), 0.0 as f32, limit)
    var arcs = out.radius.top_left + out.radius.top_right + out.radius.bottom_right + out.radius.bottom_left
    var quarter = 1.5707963267948966 as f32
    var length = 2.0 as f32 * (middle.w + middle.h) - (2.0 as f32 - quarter) * arcs
    var raw_period = 6.0 as f32 * width
    out.cap = render.LINE_CAP_BUTT
    if kind == BORDER_DOTTED {
        raw_period = 2.0 as f32 * width
        out.cap = render.LINE_CAP_ROUND
    }
    var count = libc.roundf(length / raw_period)
    if count < 1.0 as f32 { count = 1.0 as f32 }
    var period = length / count
    out.valid = true
    out.middle = middle
    out.width = width
    out.kind = kind
    out.length = length
    out.period = period
    if kind == BORDER_DOTTED {
        out.dash0 = 0.0 as f32
        out.dash1 = period
    } else {
        out.dash0 = period / 2.0 as f32
        out.dash1 = period / 2.0 as f32
    }
    return out
}
