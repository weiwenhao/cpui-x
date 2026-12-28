mod render

import libc

// Port of cpui-render/src/geometry.rs (Rect, Corners, pixel helpers) and the
// IRect type used by draw/canvas.rs + region.rs. Logic and defaults match CPUI.

pub type rect_t = struct {
    f32 x
    f32 y
    f32 w
    f32 h
}

pub fn rect_new(f32 x, f32 y, f32 w, f32 h):rect_t {
    return rect_t{x: x, y: y, w: w, h: h}
}

pub fn rect_t.right(self):f32 { return self.x + self.w }
pub fn rect_t.bottom(self):f32 { return self.y + self.h }

pub fn rect_t.contains(self, f32 x, f32 y):bool {
    return x >= self.x && y >= self.y && x < self.right() && y < self.bottom()
}

// f32::max and f32::min take the other operand for NaN (`x != x`).
pub fn rect_t.intersect(self, rect_t other):rect_t {
    var x = self.x
    if other.x > x || x != x { x = other.x }
    var y = self.y
    if other.y > y || y != y { y = other.y }
    var right = self.x + self.w
    var other_right = other.x + other.w
    if other_right < right || right != right { right = other_right }
    var bottom = self.y + self.h
    var other_bottom = other.y + other.h
    if other_bottom < bottom || bottom != bottom { bottom = other_bottom }
    var w = right - x
    if !(w >= 0.0) { w = 0.0 }
    var h = bottom - y
    if !(h >= 0.0) { h = 0.0 }
    return rect_t{x: x, y: y, w: w, h: h}
}

pub fn rect_t.inset(self, f32 dx, f32 dy):rect_t {
    var w = self.w - 2.0 * dx
    if !(w >= 0.0) { w = 0.0 }
    var h = self.h - 2.0 * dy
    if !(h >= 0.0) { h = 0.0 }
    return rect_t{x: self.x + dx, y: self.y + dy, w: w, h: h}
}

// draw/canvas.rs IRect
pub type irect_t = struct {
    i32 x0
    i32 y0
    i32 x1
    i32 y1
}

pub fn irect_new(i32 x, i32 y, i32 w, i32 h):irect_t {
    // CPUI IRect::new uses x.saturating_add(w) / y.saturating_add(h).
    // Do the addition in i64: the previous i32 checks (2147483647 - y)
    // overflowed when y was negative, turning a normal rect into y1=INT_MAX
    // and making glyph coverage read far past its sprite buffer.
    var x1 = x
    var sx = (x as i64) + (w as i64)
    if sx > (2147483647 as i64) { x1 = 2147483647 } else if sx < (-2147483648 as i64) { x1 = -2147483648 } else { x1 = sx as i32 }
    var y1 = y
    var sy = (y as i64) + (h as i64)
    if sy > (2147483647 as i64) { y1 = 2147483647 } else if sy < (-2147483648 as i64) { y1 = -2147483648 } else { y1 = sy as i32 }
    return irect_t{x0: x, y0: y, x1: x1, y1: y1}
}

pub fn irect_t.translate(self, i32 dx, i32 dy):irect_t {
    return irect_t{x0: self.x0 + dx, y0: self.y0 + dy, x1: self.x1 + dx, y1: self.y1 + dy}
}

pub fn irect_t.intersect(self, irect_t other):irect_t {
    var x0 = self.x0
    if other.x0 > x0 { x0 = other.x0 }
    var y0 = self.y0
    if other.y0 > y0 { y0 = other.y0 }
    var x1 = self.x1
    if other.x1 < x1 { x1 = other.x1 }
    var y1 = self.y1
    if other.y1 < y1 { y1 = other.y1 }
    return irect_t{x0: x0, y0: y0, x1: x1, y1: y1}
}

pub fn irect_t.width(self):int {
    var w = self.x1 - self.x0
    if w < 0 { return 0 }
    return w as int
}

pub fn irect_t.height(self):int {
    var h = self.y1 - self.y0
    if h < 0 { return 0 }
    return h as int
}

pub fn irect_t.is_empty(self):bool {
    return self.x1 <= self.x0 || self.y1 <= self.y0
}

pub fn irect_t.union_rect(self, irect_t other):irect_t {
    if self.is_empty() { return other }
    if other.is_empty() { return self }
    var x0 = self.x0
    if other.x0 < x0 { x0 = other.x0 }
    var y0 = self.y0
    if other.y0 < y0 { y0 = other.y0 }
    var x1 = self.x1
    if other.x1 > x1 { x1 = other.x1 }
    var y1 = self.y1
    if other.y1 > y1 { y1 = other.y1 }
    return irect_t{x0: x0, y0: y0, x1: x1, y1: y1}
}

pub fn irect_t.max_radius(self):f32 {
    var m = self.width()
    if self.height() < m { m = self.height() }
    var v = (m as f32) / 2.0
    if v < 0.0 { v = 0.0 }
    return v
}

pub fn irect_t.pixels(self):int {
    return self.width() * self.height()
}

const PIXEL_LIMIT = 268435456.0

pub fn pixel(f32 v):i32 {
    var x = v
    if x > PIXEL_LIMIT { x = PIXEL_LIMIT }
    if x < -PIXEL_LIMIT { x = -PIXEL_LIMIT }
    // NaN comparisons are false above; mirror Rust NaN -> 0.
    if x != x { return 0 }
    return x as i32
}

pub fn round_half_up(f32 v):f32 {
    // From 2^23 up an f32 has no fraction, and converting it to an i32 could overflow; NaN stays.
    if !(v > -8388608.0 && v < 8388608.0) { return v }
    var floor = v as i32 as f32
    if v < 0.0 && (floor as f32) != v { floor = (floor as i32 - 1) as f32 }
    if v - floor >= 0.5 { return floor + 1.0 }
    return floor
}

pub fn pixel_round(f32 v):i32 {
    return pixel(round_half_up(v))
}

pub fn rect_t.to_pixels(self, f32 scale):irect_t {
    var x0 = pixel_round(self.x * scale)
    var y0 = pixel_round(self.y * scale)
    var x1 = pixel_round(self.right() * scale)
    var y1 = pixel_round(self.bottom() * scale)
    return irect_t{x0: x0, y0: y0, x1: x1, y1: y1}
}

pub fn rect_t.to_pixels_outer(self, f32 scale):irect_t {
    var x0 = pixel(libc.floorf(self.x * scale))
    var y0 = pixel(libc.floorf(self.y * scale))
    var x1 = pixel(libc.ceilf(self.right() * scale))
    var y1 = pixel(libc.ceilf(self.bottom() * scale))
    return irect_t{x0: x0, y0: y0, x1: x1, y1: y1}
}

pub type corners_t = struct {
    f32 top_left
    f32 top_right
    f32 bottom_right
    f32 bottom_left
}

pub fn corners_all(f32 radius):corners_t {
    return corners_t{top_left: radius, top_right: radius, bottom_right: radius, bottom_left: radius}
}

pub fn corners_from(f32 top_left, f32 top_right, f32 bottom_right, f32 bottom_left):corners_t {
    return corners_t{top_left: top_left, top_right: top_right, bottom_right: bottom_right, bottom_left: bottom_left}
}

pub fn corners_t.max(self):f32 {
    var m = self.top_left
    if self.top_right > m { m = self.top_right }
    if self.bottom_right > m { m = self.bottom_right }
    if self.bottom_left > m { m = self.bottom_left }
    if m < 0.0 { return 0.0 }
    return m
}

// CPUI's `Corners::to_array` cannot use a fixed-array return here: Nax
// weekly.2026.51 miscompiles returning [f32;4] from a function (returns
// zero/garbage). Keep the identical values as a tuple instead.
pub fn corners_t.to_tuple(self):(f32, f32, f32, f32) {
    return (self.top_left, self.top_right, self.bottom_right, self.bottom_left)
}
