mod render

import libc

// Port of cpui-render/src/draw/canvas/wall.rs: background images showing
// through surfaces. Rust slices become pointers; `Tinted` maps to a struct
// with `used` standing for Option::Some. The caller's `row` buffer in
// wall_layered must hold at least `canvas.width` pixels (Rust resized a Vec).

// The background image premultiplied by its opacity, with the image column and
// row of each canvas column and row.
pub type wall_t = struct {
    ptr<u32> px
    int width
    ptr<u32> xmap
    ptr<u32> ymap
    // Canvas area the image covers; only the surface color shows outside it.
    irect_t span
    // One minus the image's opacity: how much of a surface's color shows.
    f32 keep
}

fn wall_part(f32 c, f32 keep):u32 {
    return round_half_up(clamp01(c) * keep * 255.0) as u32
}

// Returns the surface of `color`, which is opaque.
pub fn wall_t.tinted(self, color_t color):tinted_t {
    u32 k = 0xff000000 | (wall_part(color.r, self.keep) << 16) | (wall_part(color.g, self.keep) << 8) | wall_part(color.b, self.keep)
    return tinted_t{used: true, wall: self, k: k, plain: color.argb() | 0xff000000}
}

// A surface color the image shows through: an image pixel plus `k` is the
// final color. Channel sums stay at most 255, so packed addition never carries.
pub type tinted_t = struct {
    bool used
    wall_t wall
    // The surface color times one minus the image opacity, opaque.
    u32 k
    // The surface color itself, opaque, used outside the image.
    u32 plain
}

pub fn tint_none():tinted_t {
    return tinted_t{}
}

// Returns the color at canvas pixel `(x, y)`.
pub fn tinted_t.at(self, i32 x, i32 y):u32 {
    var wall = self.wall
    var span = wall.span
    if x < span.x0 || x >= span.x1 || y < span.y0 || y >= span.y1 {
        return self.plain
    }
    var ym = *canvas_px_ptr(wall.ymap, y as int) as int
    var xm = *canvas_px_ptr(wall.xmap, x as int) as int
    var idx = ym * wall.width + xm
    return *canvas_px_ptr(wall.px, idx) + self.k
}

// Writes the colors of canvas row `y` from column `x0` into `row`.
pub fn tinted_t.write(self, i32 y, i32 x0, ptr<u32> row, int len) {
    var wall = self.wall
    var span = wall.span
    if y < span.y0 || y >= span.y1 {
        canvas_fill_u32(row, len, self.plain)
        return
    }
    var x1 = x0 + (len as i32)
    var a = clamp_i32(span.x0, x0, x1)
    var b = clamp_i32(span.x1, x0, x1)
    var left_len = (a - x0) as int
    var inside_len = (b - a) as int
    var right_start = left_len + inside_len
    canvas_fill_u32(row, left_len, self.plain)
    canvas_fill_u32(canvas_px_ptr(row, right_start), len - right_start, self.plain)
    var line_start = (*canvas_px_ptr(wall.ymap, y as int) as int) * wall.width
    var line = canvas_px_ptr(wall.px, line_start)
    var i = 0
    for i < inside_len {
        var xx = *canvas_px_ptr(wall.xmap, (a as int) + i) as int
        var p = canvas_px_ptr(row, left_len + i)
        *p = *canvas_px_ptr(line, xx) + self.k
        i += 1
    }
}

// Like `Canvas::fill_layered` with the image showing through everywhere:
// `background` and the colors of `rects` are the values added to image pixels
// (`Tinted::k`). Writes only inside `Wall::span`. Rows taken from the same
// image row are copied.
pub fn canvas_t.wall_layered(*self, wall_t wall, u32 background,
        ptr<rect_color_t> rects, int count, ptr<u32> row) {
    var stride = self.stride
    var area = wall.span.intersect(self.region)
    if stride == 0 || area.is_empty() { return }
    var w = self.width as i32
    var left = area.x0 as int
    var right = area.x1 as int
    var y = area.y0
    for y < area.y1 {
        var end = area.y1
        var ri = 0
        for ri < count {
            var rc = canvas_rect_color_at(rects, ri)
            var r = rc.area
            if r.y0 > y && r.y0 < end { end = r.y0 }
            if r.y1 > y && r.y1 < end { end = r.y1 }
            ri += 1
        }
        canvas_fill_u32(row, self.width, background)
        ri = 0
        for ri < count {
            var rc = canvas_rect_color_at(rects, ri)
            var r = rc.area
            var a = clamp_i32(r.x0, 0, w)
            var b = clamp_i32(r.x1, 0, w)
            if r.y0 <= y && y < r.y1 && a < b {
                canvas_fill_u32(canvas_px_ptr(row, a as int), (b - a) as int, rc.color)
            }
            ri += 1
        }
        var line = y
        for line < end {
            var at = ((line as int) - self.top) * stride
            var source = *canvas_px_ptr(wall.ymap, line as int)
            if line > y && *canvas_px_ptr(wall.ymap, (line as int) - 1) == source {
                var src_off = at - stride + left
                var dst_off = at + left
                libc.memmove(canvas_px_ptr(self.px, dst_off) as anyptr,
                    canvas_px_ptr(self.px, src_off) as anyptr, ((right - left) * 4) as u64)
            } else {
                var from = canvas_px_ptr(wall.px, (source as int) * wall.width)
                var to = canvas_px_ptr(self.px, at + left)
                var span_len = right - left
                var i = 0
                for i < span_len {
                    var xm = *canvas_px_ptr(wall.xmap, left + i) as int
                    var p = canvas_px_ptr(to, i)
                    *p = *canvas_px_ptr(from, xm) + *canvas_px_ptr(row, left + i)
                    i += 1
                }
            }
            line += 1
        }
        y = end
    }
}
