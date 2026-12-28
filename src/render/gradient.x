mod render

import libc
import allocator as ac

// Port of cpui-render/src/gradient.rs.

// GradientShape: CPUI enum { Linear(angle), Radial }. Nax port uses a tagged
// struct so the same branches and math are preserved.
pub const GRADIENT_LINEAR = 0
pub const GRADIENT_RADIAL = 1

pub type gradient_shape_t = struct {
    u8 kind
    f32 angle
}

pub fn gradient_linear(f32 angle):gradient_shape_t {
    return gradient_shape_t{kind: GRADIENT_LINEAR, angle: angle}
}

pub fn gradient_radial():gradient_shape_t {
    return gradient_shape_t{kind: GRADIENT_RADIAL}
}

pub type color_stop_t = struct {
    color_t color
    f32 at
}

pub fn color_stop_new(color_t color, f32 at):color_stop_t {
    return color_stop_t{color: color, at: at}
}

// Entries in a gradient's color table (CPUI RAMP = 256).
pub const GRADIENT_RAMP = 256

// A gradient's fine color table: `[a, r, g, b]` per entry in 8.8 fixed point.
pub type gradient_ramp_t = struct {
    [u16; 1024] fine
    // The same as [b, g, r, a], the order of a pixel's bytes, which gradient_row4 reads.
    [u16; 1024] shown
    // Every color is opaque, or none is seen.
    bool opaque
    bool clear
}

// Stops of a ramp that is kept, at most, and how many are.
const GRADIENT_KEPT_STOPS = 8
const GRADIENT_KEPT = 32

// A ramp and what it was made of: per stop the color and position, then the frame's opacity and fade.
type gradient_kept_t = struct {
    [f32; 48] made_of
    int count
    int used
    gradient_ramp_t ramp
}

fn stop_at(ptr<color_stop_t> stops, int i):color_stop_t {
    var p = (stops as anyptr as int + i * @sizeof(color_stop_t)) as anyptr as ptr<color_stop_t>
    return *p
}

fn fine_of(f32 v):u16 {
    return (clamp01(v) * 255.0 * 256.0) as u16
}

// color.rs srgb_to_linear: one sRGB channel (0..=1) in linear light (IEC 61966-2-1).
pub fn srgb_to_linear(f32 c):f32 {
    var v = clamp01(c)
    if v <= 0.04045 { return v / 12.92 }
    return libc.powf((v + 0.055) / 1.055, 2.4)
}

// color.rs linear_to_srgb: one linear-light channel (0..=1) in sRGB.
pub fn linear_to_srgb(f32 x):f32 {
    var v = clamp01(x)
    if v <= 0.0031308 { return 12.92 * v }
    return 1.055 * libc.powf(v, 1.0 / 2.4) - 0.055
}

// gradient.rs ramp's `at(i)`: the position of stop `i`, at least as far as those before it.
fn gradient_stop_at(ptr<color_stop_t> stops, int i):f32 {
    f32 at = -3.4028235e38
    var j = 0
    for j <= i {
        var s = stop_at(stops, j)
        // f32::max: a NaN position leaves the one before.
        if s.at > at { at = s.at }
        j += 1
    }
    return at
}

// Where gradient_ramp_color is: the stops passed so far, and the two colors it is between, premultiplied in linear light.
type gradient_walk_t = struct {
    int next
    int between
    color_t from
    color_t to
    f32 at
    f32 length
}

fn gradient_linear_color(color_t c):color_t {
    return color_t{r: srgb_to_linear(c.r) * c.a, g: srgb_to_linear(c.g) * c.a, b: srgb_to_linear(c.b) * c.a, a: c.a}
}

// The colors of gradient.rs ramp before `ink`: entry `i` of 256, at t = i / 255. `w` is carried from one entry to the
// next.
fn gradient_ramp_color(ptr<color_stop_t> stops, int count, int i, ptr<gradient_walk_t> w):color_t {
    var t = (i as f32) / ((GRADIENT_RAMP - 1) as f32)
    for w.next < count && gradient_stop_at(stops, w.next) <= t {
        w.next += 1
    }
    var n = w.next
    if count == 0 { return color_hex(0).alpha(0.0) }
    if n == 0 { return stop_at(stops, 0).color }
    if n == count { return stop_at(stops, count - 1).color }
    if w.between != n {
        // Premultiplied linear sRGB, so complementary hues stay luminous and transparent stops fade
        // without darkening the edges.
        w.from = gradient_linear_color(stop_at(stops, n - 1).color)
        w.to = gradient_linear_color(stop_at(stops, n).color)
        w.at = gradient_stop_at(stops, n - 1)
        w.length = gradient_stop_at(stops, n) - w.at
        w.between = n
    }
    var k = (t - w.at) / w.length
    var r = w.from.r + (w.to.r - w.from.r) * k
    var g = w.from.g + (w.to.g - w.from.g) * k
    var bl = w.from.b + (w.to.b - w.from.b) * k
    var alpha = w.from.a + (w.to.a - w.from.a) * k
    if alpha <= 0.0 { return stop_at(stops, n - 1).color.alpha(0.0) }
    return color_t{r: linear_to_srgb(r / alpha), g: linear_to_srgb(g / alpha), b: linear_to_srgb(bl / alpha), a: alpha}
}

fn gradient_ramp_store(ptr<gradient_ramp_t> ramp, int i, color_t c) {
    var base = i * 4
    var a = fine_of(c.a)
    var r = fine_of(c.r)
    var g = fine_of(c.g)
    var b = fine_of(c.b)
    ramp.fine[base] = a
    ramp.fine[base + 1] = r
    ramp.fine[base + 2] = g
    ramp.fine[base + 3] = b
    ramp.shown[base] = b
    ramp.shown[base + 1] = g
    ramp.shown[base + 2] = r
    ramp.shown[base + 3] = a
    if a < 65280 { ramp.opaque = false }
    if a != 0 { ramp.clear = false }
}

// gradient.rs ramp(stops, |c| c.alpha(c.a * opacity)): the 256 colors of `stops` at evenly spaced
// positions from 0 to 1, at `opacity`. Without stops, the gradient is transparent.
pub fn gradient_fill_ramp(ptr<gradient_ramp_t> ramp, ptr<color_stop_t> stops, int count, f32 opacity) {
    var walk = gradient_walk_t{}
    ramp.opaque = true
    ramp.clear = true
    var i = 0
    for i < GRADIENT_RAMP {
        var c = gradient_ramp_color(stops, count, i, &walk)
        gradient_ramp_store(ramp, i, c.alpha(c.a * opacity))
        i += 1
    }
}

fn frame_t.fill_ramp(*self, ptr<gradient_ramp_t> ramp, ptr<color_stop_t> stops, int count) {
    var walk = gradient_walk_t{}
    ramp.opaque = true
    ramp.clear = true
    var i = 0
    for i < GRADIENT_RAMP {
        var c = gradient_ramp_color(stops, count, i, &walk)
        gradient_ramp_store(ramp, i, (*self).faded(c))
        i += 1
    }
}

// Frame::ramp: the color table of `stops` passed through the frame's fade and opacity (faded). The last few are kept
// in the scratch; what is returned lasts until the next one, or in the queue of the frame until that is flushed.
pub fn frame_t.ramp_of(*self, ptr<color_stop_t> stops, int count):ptr<gradient_ramp_t> {
    var sc = self.scratch_of()
    if !sc.has_ramps {
        sc.ramps = vec<gradient_kept_t>.alloc(&ac.heap, gradient_kept_t{}, 0)
        sc.has_ramps = true
    }
    sc.ramp_turn += 1
    var key = gradient_kept_t{count: count, used: sc.ramp_turn}
    if count <= GRADIENT_KEPT_STOPS {
        var i = 0
        for i < count {
            var s = stop_at(stops, i)
            key.made_of[i * 5] = s.color.r
            key.made_of[i * 5 + 1] = s.color.g
            key.made_of[i * 5 + 2] = s.color.b
            key.made_of[i * 5 + 3] = s.color.a
            key.made_of[i * 5 + 4] = s.at
            i += 1
        }
        key.made_of[40] = self.opacity
        if self.has_toward {
            key.made_of[41] = 1.0
            key.made_of[42] = self.toward.r
            key.made_of[43] = self.toward.g
            key.made_of[44] = self.toward.b
            key.made_of[45] = self.toward_keep
        }
        i = 0
        for i < sc.ramps.len() {
            var kept = &sc.ramps[i]
            if kept.count == count && libc.memcmp(&kept.made_of[0] as anyptr, &key.made_of[0] as anyptr, 192) == 0 {
                kept.used = sc.ramp_turn
                return &kept.ramp
            }
            i += 1
        }
    } else {
        key.count = -1
    }
    // What is queued may be drawn with one that makes room, or that moves as the list grows.
    self.flush()
    // The one not used for the longest time makes room.
    var at = sc.ramps.len()
    if at < GRADIENT_KEPT {
        sc.ramps.push(key)
    } else {
        at = 0
        var i = 1
        for i < GRADIENT_KEPT {
            if sc.ramps[i].used < sc.ramps[at].used { at = i }
            i += 1
        }
        sc.ramps[at] = key
    }
    self.fill_ramp(&sc.ramps[at].ramp, stops, count)
    return &sc.ramps[at].ramp
}

// CPUI Layout enum (Linear {dx,dy,t0} | Radial {cx,cy,kx,ky}) as tagged struct.
pub const LAYOUT_LINEAR = 0
pub const LAYOUT_RADIAL = 1

pub type gradient_layout_t = struct {
    int kind
    f32 dx
    f32 dy
    f32 t0
    f32 cx
    f32 cy
    f32 kx
    f32 ky
}

fn fabs(f32 v):f32 { if v < 0.0 { return -v }; return v }

pub fn gradient_layout_new(gradient_shape_t shape, rect_t area):gradient_layout_t {
    var cx = area.x + area.w / 2.0
    var cy = area.y + area.h / 2.0
    if shape.kind == GRADIENT_LINEAR {
        // f32::to_radians: the angle times PI / 180 in f32.
        f32 rads_per_degree = 0.01745329238474369
        var rad = shape.angle * rads_per_degree
        var sc = sin_cos(rad)
        var sin = sc[0]
        var cos = sc[1]
        var ux = sin
        var uy = -cos
        var length = fabs(area.w * sin) + fabs(area.h * cos)
        f32 scale = 0.0
        if length > 0.0 { scale = 1.0 / length }
        var dx = ux * scale
        var dy = uy * scale
        return gradient_layout_t{kind: LAYOUT_LINEAR, dx: dx, dy: dy, t0: 0.5 - cx * dx - cy * dy}
    }
    var hw = area.w / 2.0
    var hh = area.h / 2.0
    var rw = hw * 1.4142135623730951
    var rh = hh * 1.4142135623730951
    f32 kx = 0.0
    f32 ky = 0.0
    if rw > 0.0 { kx = 1.0 / rw }
    if rh > 0.0 { ky = 1.0 / rh }
    return gradient_layout_t{kind: LAYOUT_RADIAL, cx: cx, cy: cy, kx: kx, ky: ky}
}

pub fn gradient_layout_index(gradient_layout_t layout, f32 x, f32 y):int {
    f32 t = 0.0
    if layout.kind == LAYOUT_LINEAR {
        t = x * layout.dx + y * layout.dy + layout.t0
    } else {
        var u = (x - layout.cx) * layout.kx
        var v = (y - layout.cy) * layout.ky
        t = libc.sqrtf(u * u + v * v)
    }
    var idx = t * ((GRADIENT_RAMP - 1) as f32) + 0.5
    if idx < 0.0 { idx = 0.0 }
    if idx > (GRADIENT_RAMP - 1) as f32 { idx = (GRADIENT_RAMP - 1) as f32 }
    return idx as int
}

// CPUI dither(): 4x4 ordered dither of a fine color, returned as 0xAARRGGBB.
pub fn gradient_dither(gradient_ramp_t ramp, int entry, i32 x, i32 y):u32 {
    return gradient_dither_ptr(&ramp, entry, x, y)
}

// What dither() adds to a color at (x,y).
fn gradient_dither_step(i32 x, i32 y):u32 {
    u64 order = 0x5D7F91B36E4CA280
    var idx = ((y & 3) * 4 + (x & 3)) as u64
    return (((order >> (idx * 4)) & 15) * 16 + 8) as u32
}

// gradient_dither without copying the ramp; shade_t.at calls it per
// pixel. The 4x4 ordered-dither table [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1,
// 9, 15, 7, 13, 5] is packed one entry per nibble, entry 0 lowest.
pub fn gradient_dither_ptr(ptr<gradient_ramp_t> ramp, int entry, i32 x, i32 y):u32 {
    var d = gradient_dither_step(x, y)
    var base = entry * 4
    var a = (ramp.fine[base] as u32 + d) >> 8
    var r = (ramp.fine[base + 1] as u32 + d) >> 8
    var g = (ramp.fine[base + 2] as u32 + d) >> 8
    var b = (ramp.fine[base + 3] as u32 + d) >> 8
    return (a << 24) | (r << 16) | (g << 8) | b
}
