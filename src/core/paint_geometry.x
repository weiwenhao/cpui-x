mod core

import libc
import cpui.src.font.{text_metrics_t}
import cpui.src.render

pub fn paint_round_half_up(f32 v):f32 {
    var floor = libc.floorf(v)
    if v - floor >= 0.5 { return floor + 1.0 }
    return floor
}

pub fn paint_line_width(f32 width, f32 scale):f32 {
    if width > 0.0 {
        var v = libc.floorf(width * scale + 0.001)
        if v < 1.0 { v = 1.0 }
        return v / scale
    }
    return width
}

fn paint_snap(render.rect_t rect, f32 scale):render.rect_t {
    var p = paint_pixels(rect, scale)
    return render.rect_new((p[0] as f32) / scale, (p[1] as f32) / scale, ((p[2] - p[0]) as f32) / scale, ((p[3] - p[1]) as f32) / scale)
}

pub fn paint_rule(render.rect_t rect, f32 scale):render.rect_t {
    var line = paint_snap(rect, scale)
    if rect.w > rect.h { line.h = paint_line_width(rect.h, scale) } else { line.w = paint_line_width(rect.w, scale) }
    return line
}

pub fn paint_boxed(style_t style, render.rect_t rect, f32 scale):render.rect_t {
    if style.has_border { return paint_snap(rect, scale) }
    return rect
}

pub fn paint_pixels(render.rect_t rect, f32 scale):(i32, i32, i32, i32) {
    var x0 = paint_round_half_up(rect.x * scale) as i32
    var y0 = paint_round_half_up(rect.y * scale) as i32
    var x1 = paint_round_half_up(rect.right() * scale) as i32
    var y1 = paint_round_half_up(rect.bottom() * scale) as i32
    return (x0, y0, x1, y1)
}

pub fn paint_clip_pixels(render.rect_t rect, f32 scale):(i32, i32, i32, i32) {
    if rect.w <= 0.0 || rect.h <= 0.0 { return (0, 0, 0, 0) }
    return (libc.floorf(rect.x * scale) as i32, libc.floorf(rect.y * scale) as i32, libc.ceilf(rect.right() * scale) as i32, libc.ceilf(rect.bottom() * scale) as i32)
}

pub fn paint_baseline_in(text_metrics_t m, f32 line):f32 {
    if m.cap_height > 0.0 { return (line + m.cap_height) / 2.0 }
    return (line - m.ascent - m.descent) / 2.0 + m.ascent
}

pub fn paint_baseline_of(f32 top, text_metrics_t m, f32 line, f32 scale):f32 {
    return paint_round_half_up((top + paint_baseline_in(m, line)) * scale) / scale
}
