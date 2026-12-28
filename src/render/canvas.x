mod render

import libc

// Port of cpui-render/src/draw/canvas.rs (part 1): pixel blend primitives and
// rounded-rectangle distance. Canvas methods come after the shared Shape,
// Stroke and vector dependencies are ported.

pub fn div255(u32 x):u32 {
    return (x + 128 + ((x + 128) >> 8)) >> 8
}

// Blends non-premultiplied src over dst with coverage cov (0-255); opaque result.
pub fn blend_pixel(u32 dst, u32 src, u32 cov):u32 {
    var a = (src >> 24) & 255
    if a == 0 || cov == 0 { return dst }
    var sa = div255(a * cov)
    if sa >= 255 { return src | 0xff000000 }
    return mix_pixel(dst, src, sa)
}

// Blends src color over dst with alpha sa (0-255), ignoring src alpha.
pub fn mix_pixel(u32 dst, u32 src, u32 sa):u32 {
    u32 limit = 255
    var da = limit - sa
    var rb = (src & 0x00ff00ff) * sa + (dst & 0x00ff00ff) * da + 0x00800080
    rb = ((rb + ((rb >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff
    var g = div255(((src >> 8) & 255) * sa + ((dst >> 8) & 255) * da)
    return 0xff000000 | rb | (g << 8)
}

pub fn blend_pixel_alpha(u32 dst, u32 src, u32 cov):u32 {
    var a = (src >> 24) & 255
    if a == 0 || cov == 0 { return dst }
    var sa = div255(a * cov)
    if sa >= 255 { return src | 0xff000000 }
    return mix_pixel_alpha(dst, src, sa)
}

pub fn mix_pixel_alpha(u32 dst, u32 src, u32 sa):u32 {
    u32 limit = 255
    var da = limit - sa
    var alpha = sa + div255((dst >> 24) * da)
    var rb = (src & 0x00ff00ff) * sa + (dst & 0x00ff00ff) * da + 0x00800080
    rb = ((rb + ((rb >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff
    var g = div255(((src >> 8) & 255) * sa + ((dst >> 8) & 255) * da)
    return (alpha << 24) | rb | (g << 8)
}

pub fn mix_premul(u32 dst, u32 src, u32 sa):u32 {
    u32 limit = 255
    var da = limit - sa
    var rb = (src & 0x00ff00ff) * sa + (dst & 0x00ff00ff) * da + 0x00800080
    rb = ((rb + ((rb >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff
    var ag = ((src >> 8) & 0x00ff00ff) * sa + ((dst >> 8) & 0x00ff00ff) * da + 0x00800080
    ag = ((ag + ((ag >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff
    return (ag << 8) | rb
}

pub fn lerp_pixel(u32 d, u32 s, u32 a):u32 {
    u32 limit = 256
    var da = limit - a
    var rb = ((d & 0x00ff00ff) * da + (s & 0x00ff00ff) * a) >> 8
    var g = ((d & 0x0000ff00) * da + (s & 0x0000ff00) * a) >> 8
    return 0xff000000 | (rb & 0x00ff00ff) | (g & 0x0000ff00)
}

pub fn lerp_alpha(u32 d, u32 s, u32 a):u32 {
    u32 limit = 256
    var da = limit - a
    var c0 = ((((d & 255) * da + (s & 255) * a) >> 8)) & 255
    var c1 = (((((d >> 8) & 255) * da + ((s >> 8) & 255) * a) >> 8)) & 255
    var c2 = (((((d >> 16) & 255) * da + ((s >> 16) & 255) * a) >> 8)) & 255
    var c3 = (((((d >> 24) & 255) * da + ((s >> 24) & 255) * a) >> 8)) & 255
    return c0 | (c1 << 8) | (c2 << 16) | (c3 << 24)
}

pub fn fabs_f32(f32 v):f32 { if v < 0.0 { return -v }; return v }
pub fn max_f32(f32 a, f32 b):f32 { if a > b { return a }; return b }
pub fn min_f32(f32 a, f32 b):f32 { if a < b { return a }; return b }

// Signed distance to the rounded rectangle's edge, negative inside.
pub fn rounded_distance(irect_t area, f32 r, f32 px, f32 py):f32 {
    var half_w = ((area.x1 - area.x0) as f32) / 2.0
    var half_h = ((area.y1 - area.y0) as f32) / 2.0
    var qx = fabs_f32(px - ((area.x0 as f32) + half_w)) - (half_w - r)
    var qy = fabs_f32(py - ((area.y0 as f32) + half_h)) - (half_h - r)
    var ox = max_f32(qx, 0.0)
    var oy = max_f32(qy, 0.0)
    var outside = libc_sqrtf(ox * ox + oy * oy)
    var m = max_f32(qx, qy)
    return outside + min_f32(m, 0.0) - r
}

fn libc_sqrtf(f32 v):f32 { return libc.sqrtf(v) }

// rounded_distance's terms along one side of row `y` of `area` rounded by `r`: the area's middle column, half_w - r,
// the row's qy at the pixel centers and at the two sample rows (y + 0.25 and y + 0.75), and r. These are its
// subtractions in its order, none a product, so that every rounding that could fuse is left to the asm that reads
// them (render/asm.x rounded_edge_span, rounded_coverage_at). Offsets 0, 4, 8, 12, 16, 20.
pub type rounded_side_t = struct {
    f32 middle
    f32 inner
    f32 qy
    f32 qy_lo
    f32 qy_hi
    f32 r
}

pub fn rounded_side_of(irect_t area, f32 r, i32 y):rounded_side_t {
    var half_w = ((area.x1 - area.x0) as f32) / 2.0
    var half_h = ((area.y1 - area.y0) as f32) / 2.0
    var mid_y = (area.y0 as f32) + half_h
    var fy = y as f32
    var ry = half_h - r
    return rounded_side_t{
        middle: (area.x0 as f32) + half_w,
        inner: half_w - r,
        qy: fabs_f32((fy + 0.5) - mid_y) - ry,
        qy_lo: fabs_f32((fy + 0.25) - mid_y) - ry,
        qy_hi: fabs_f32((fy + 0.75) - mid_y) - ry,
        r: r,
    }
}

// canvas.rs rounded_coverage: pixel coverage (0..=255) inside `area` rounded by corner radius `r`, at physical pixel
// (x, y). A pixel strictly inside or outside the arc is decided at its center; one straddling it averages 2×2 samples,
// so that small radii stay smooth and symmetric across fills, clips, gradients and restored corners.
pub fn rounded_coverage(irect_t area, f32 r, i32 x, i32 y):u32 {
    var side = rounded_side_of(area, r, y)
    return rounded_coverage_at(&side as anyptr, x)
}

// The first column whose center is right of the middle `cx` of a rounded rectangle (px < cx picks a left corner):
// x + 0.5 >= cx, cx a multiple of one half.
fn rounded_split(f32 cx):i32 {
    return libc.ceilf(cx - 0.5) as i32
}

// ---------------------------------------------------------------------------
// Port of cpui-render/src/draw/canvas.rs: Canvas, Stroke, Covered, spans.
// Nax deviations:
//   * usize -> int; Option<IRect> -> irect_t where empty means None; Option<Covered>
//     / Option<Tinted> -> option structs; slices -> pointer + length;
//     [f32;4] / [IRect;4] outputs are passed via pointers (fixed-array returns
//     are miscompiled by Nax weekly.2026.51).
//   * The canvas keeps `px_len` (Rust gets it from the slice).
//   * parallel::bands / move_rows are serial: `threads` and `top` are still
//     stored and honoured, but this port does not spawn workers yet.
// ---------------------------------------------------------------------------

// Shorter spans of a shadow row blend pixel by pixel: finding their constant part costs more than it saves, below
// about 256 pixels on 64-bit ARM and 32 elsewhere, as CPUI measured.
#target arm64
pub const SHADOW_SPAN = 256
#target amd64, riscv64
pub const SHADOW_SPAN = 32

fn canvas_px_ptr(ptr<u32> base, int offset):ptr<u32> {
    return (base as anyptr as int + offset * 4) as anyptr as ptr<u32>
}

fn canvas_byte_at(anyptr base, int offset):u8 {
    var p = (base as int + offset) as anyptr as ptr<u8>
    return *p
}

fn canvas_f32_at(ptr<f32> base, int offset):f32 {
    var p = (base as anyptr as int + offset * 4) as anyptr as ptr<f32>
    return *p
}

fn canvas_f32_set(ptr<f32> base, int offset, f32 v) {
    var p = (base as anyptr as int + offset * 4) as anyptr as ptr<f32>
    *p = v
}

fn canvas_irect_at(ptr<irect_t> base, int offset):irect_t {
    var p = (base as anyptr as int + offset * @sizeof(irect_t)) as anyptr as ptr<irect_t>
    return *p
}

fn canvas_irect_set(ptr<irect_t> base, int offset, irect_t v) {
    var p = (base as anyptr as int + offset * @sizeof(irect_t)) as anyptr as ptr<irect_t>
    *p = v
}

fn canvas_stroke_set(ptr<stroke_t> base, int offset, stroke_t v) {
    var p = (base as anyptr as int + offset * @sizeof(stroke_t)) as anyptr as ptr<stroke_t>
    *p = v
}

fn canvas_fill_u32(ptr<u32> row, int len, u32 v) {
    fill_u32(row as anyptr, len, v)
}

fn clamp_f32(f32 v, f32 lo, f32 hi):f32 {
    if v < lo { return lo }
    if v > hi { return hi }
    return v
}

fn clamp_i32(i32 v, i32 lo, i32 hi):i32 {
    if v < lo { return lo }
    if v > hi { return hi }
    return v
}

fn max_i32(i32 a, i32 b):i32 { if a > b { return a }; return b }
fn min_i32(i32 a, i32 b):i32 { if a < b { return a }; return b }

// canvas.rs corner_radius: `radii` are the four corners' from the top left, clockwise.
fn corner_radius_ptr(ptr<f32> radii, bool left, bool top):f32 {
    if left && top { return canvas_f32_at(radii, 0) }
    if !left && top { return canvas_f32_at(radii, 1) }
    if !left && !top { return canvas_f32_at(radii, 2) }
    return canvas_f32_at(radii, 3)
}

// ---------------------------------------------------------------------------
// Stroke (Rust enum -> tagged struct).
// ---------------------------------------------------------------------------

pub const STROKE_LINE = 0
pub const STROKE_CIRCLE = 1
pub const STROKE_ARC = 2

pub type stroke_t = struct {
    int kind
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    f32 r
    f32 from
    f32 to
}

pub fn stroke_line(f32 x0, f32 y0, f32 x1, f32 y1):stroke_t {
    return stroke_t{kind: STROKE_LINE, x0: x0, y0: y0, x1: x1, y1: y1}
}

pub fn stroke_circle(f32 cx, f32 cy, f32 r):stroke_t {
    return stroke_t{kind: STROKE_CIRCLE, x0: cx, y0: cy, r: r}
}

pub fn stroke_arc(f32 cx, f32 cy, f32 r, f32 from, f32 to):stroke_t {
    return stroke_t{kind: STROKE_ARC, x0: cx, y0: cy, r: r, from: from, to: to}
}

// The same shape, with an arc starting within the first turn.
pub fn stroke_t.wrapped(self):stroke_t {
    if self.kind != STROKE_ARC { return self }
    // from.rem_euclid(TAU) % TAU
    f32 tau = 6.283185307179586
    var start = libc.fmodf(self.from, tau)
    if start < 0.0 { start += tau }
    start = libc.fmodf(start, tau)
    return stroke_arc(self.x0, self.y0, self.r, start, start + (self.to - self.from))
}

pub type bounds_t = struct {
    f32 left
    f32 top
    f32 right
    f32 bottom
}

// (left, top, right, bottom) in logical pixels, without the pen width.
pub fn stroke_t.bounds(self):bounds_t {
    if self.kind == STROKE_LINE {
        return bounds_t{left: min_f32(self.x0, self.x1), top: min_f32(self.y0, self.y1),
            right: max_f32(self.x0, self.x1), bottom: max_f32(self.y0, self.y1)}
    }
    return bounds_t{left: self.x0 - self.r, top: self.y0 - self.r,
        right: self.x0 + self.r, bottom: self.y0 + self.r}
}

// Physical pixels that may be covered: includes `half` the pen and 1 pixel of
// antialiasing.
pub fn stroke_t.pixel_area(self, f32 half, f32 scale):irect_t {
    var b = self.bounds()
    return irect_t{
        x0: pixel(libc.floorf(b.left * scale - half - 1.0)),
        y0: pixel(libc.floorf(b.top * scale - half - 1.0)),
        x1: pixel(libc.ceilf(b.right * scale + half + 1.0)),
        y1: pixel(libc.ceilf(b.bottom * scale + half + 1.0)),
    }
}

// Stroke::rounded_rect. Returns the outline as four sides and four corner
// arcs into `out[0..8]` (fixed-array returns are broken in this Nax version).
pub fn stroke_rounded_rect(ptr<stroke_t> out, rect_t rect, corners_t radius) {
    var tl = radius.top_left
    var tr = radius.top_right
    var br = radius.bottom_right
    var bl = radius.bottom_left
    var x = rect.x
    var y = rect.y
    var right = rect.right()
    var bottom = rect.bottom()
    f32 half_pi = 1.5707963267948966
    f32 pi = 3.141592653589793
    canvas_stroke_set(out, 0, stroke_line(x + tl, y, right - tr, y))
    canvas_stroke_set(out, 1, stroke_arc(right - tr, y + tr, tr, -half_pi, 0.0))
    canvas_stroke_set(out, 2, stroke_line(right, y + tr, right, bottom - br))
    canvas_stroke_set(out, 3, stroke_arc(right - br, bottom - br, br, 0.0, half_pi))
    canvas_stroke_set(out, 4, stroke_line(right - br, bottom, x + bl, bottom))
    canvas_stroke_set(out, 5, stroke_arc(x + bl, bottom - bl, bl, half_pi, pi))
    canvas_stroke_set(out, 6, stroke_line(x, bottom - bl, x, y + tl))
    canvas_stroke_set(out, 7, stroke_arc(x + tl, y + tl, tl, -pi, -half_pi))
}

fn stroke_at(ptr<stroke_t> shapes, int i):stroke_t {
    var p = (shapes as anyptr as int + i * @sizeof(stroke_t)) as anyptr as ptr<stroke_t>
    return *p
}

// Physical pixels the stroke may cover. Returns false when `shapes` is empty
// (Rust Option::None); otherwise writes the bounding IRect to `out`.
pub fn stroke_area(ptr<irect_t> out, ptr<stroke_t> shapes, int count, f32 width, f32 scale):bool {
    if count <= 0 { return false }
    var half = width * scale / 2.0
    var area = stroke_at(shapes, 0).pixel_area(half, scale)
    var i = 1
    for i < count {
        var b = stroke_at(shapes, i).pixel_area(half, scale)
        area = irect_t{
            x0: min_i32(area.x0, b.x0), y0: min_i32(area.y0, b.y0),
            x1: max_i32(area.x1, b.x1), y1: max_i32(area.y1, b.y1),
        }
        i += 1
    }
    *out = area
    return true
}

// ---------------------------------------------------------------------------
// Falloff (shadow row opacity).
// ---------------------------------------------------------------------------

pub type falloff_t = struct {
    irect_t area
    // The radii of the left and right corners on the row's side.
    f32 r0
    f32 r1
    f32 blur
    // The shadow color's alpha.
    f32 strength
    // The middle of the row's pixels.
    f32 y
}

// The opacity (0-255) at column `x`.
pub fn falloff_t.at(*self, i32 x):u32 { return falloff_of(self.strength, self.slope(x)) }

// How much of the color is left at column `x`, 0 to 1.
fn falloff_t.slope(*self, i32 x):f32 {
    f32 px = (x as f32) + 0.5
    var left = px * 2.0 < ((self.area.x0 + self.area.x1) as f32)
    var r = self.r1
    if left { r = self.r0 }
    var d = rounded_distance(self.area, r, px, self.y)
    // Smoothstep: half strength at the edge.
    var u = clamp_f32((d / self.blur + 1.0) / 2.0, 0.0, 1.0)
    return 1.0 - u * u * (3.0 - 2.0 * u)
}

fn falloff_of(f32 strength, f32 slope):u32 {
    var op = strength * slope
    // Rust `as u32` saturates NaN to 0.
    if op != op { return 0 }
    return op as u32
}

// ---------------------------------------------------------------------------
// Covered and uncovered spans.
// ---------------------------------------------------------------------------

pub type covered_t = struct {
    irect_t area
    // Corner radii from the top left, clockwise, rounded up.
    [i32; 4] r
}

pub fn covered_new(irect_t area, ptr<f32> radii):covered_t {
    var limit = area.max_radius()
    var c = covered_t{}
    c.area = area
    var i = 0
    for i < 4 {
        var r = clamp_f32(canvas_f32_at(radii, i), 0.0, limit)
        c.r[i] = libc.ceilf(r) as i32
        i += 1
    }
    return c
}

pub type span_t = struct {
    i32 a
    i32 b
}

fn covered_inset(i32 y, i32 top, i32 bottom, i32 y0, i32 y1):i32 {
    i32 t = 0
    if y < y0 + top { t = top }
    i32 b = 0
    if y >= y1 - bottom { b = bottom }
    if b > t { return b }
    return t
}

// Covered half-open columns of row `y`, possibly empty.
pub fn covered_t.span(self, i32 y):span_t {
    var a = self.area
    var tl = self.r[0]
    var tr = self.r[1]
    var br = self.r[2]
    var bl = self.r[3]
    if y < a.y0 || y >= a.y1 {
        return span_t{a: 0, b: 0}
    }
    var left = covered_inset(y, tl, bl, a.y0, a.y1)
    var right = covered_inset(y, tr, br, a.y0, a.y1)
    return span_t{a: a.x0 + left, b: a.x1 - right}
}

pub type covered_opt_t = struct {
    bool has
    covered_t value
}

pub fn covered_none():covered_opt_t {
    return covered_opt_t{}
}

pub fn covered_some(covered_t c):covered_opt_t {
    return covered_opt_t{has: true, value: c}
}

pub type uncovered_t = struct {
    span_t first
    span_t second
}

// Uncovered parts of row `y` of `v`: two spans, either possibly empty. Inlined into the per-row
// loops of rect, rounded_rect and shadow, as Rust's is.
#inline always
pub fn uncovered(irect_t v, covered_opt_t covered, i32 y):uncovered_t {
    if !covered.has {
        return uncovered_t{first: span_t{a: v.x0, b: v.x1}, second: span_t{a: v.x1, b: v.x1}}
    }
    var cs = covered.value.span(y)
    if cs.a >= cs.b {
        return uncovered_t{first: span_t{a: v.x0, b: v.x1}, second: span_t{a: v.x1, b: v.x1}}
    }
    var left_end = clamp_i32(cs.a, v.x0, v.x1)
    var right_start = clamp_i32(cs.b, left_end, v.x1)
    return uncovered_t{first: span_t{a: v.x0, b: left_end}, second: span_t{a: right_start, b: v.x1}}
}

fn row_after(i32 y, i32 next, i32 row):i32 {
    if row > y && row < next { return row }
    return next
}

// The first row after `y`, at most `stop`, whose uncovered parts may be others: `covered` is cut in steps.
fn uncovered_until(ptr<covered_opt_t> covered, i32 y, i32 stop):i32 {
    if !covered.has { return stop }
    var c = &covered.value
    var next = row_after(y, stop, c.area.y0)
    next = row_after(y, next, c.area.y0 + c.r[0])
    next = row_after(y, next, c.area.y0 + c.r[1])
    next = row_after(y, next, c.area.y1 - c.r[2])
    next = row_after(y, next, c.area.y1 - c.r[3])
    return row_after(y, next, c.area.y1)
}

// Whether what is covered in the rows of `v` lies in `v`.
fn covered_within(ptr<covered_opt_t> covered, irect_t v):bool {
    var y = v.y0
    for y < v.y1 {
        var s = covered.value.span(y)
        if s.a < s.b && (s.a < v.x0 || s.b > v.x1) { return false }
        y = uncovered_until(covered, y, v.y1)
    }
    return true
}

// The radii `area` is rounded with, from the top left clockwise, each at most
// half its shorter side, and the squares of its corners. Returns false for a
// square (Rust None); otherwise writes `out_radii[0..4]` and
// `out_tiles[0..4]`.
pub fn corner_tiles(irect_t area, ptr<f32> radii_in, ptr<f32> out_radii, ptr<irect_t> out_tiles):bool {
    if area.is_empty() { return false }
    var limit = area.max_radius()
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    var has_any = false
    var i = 0
    for i < 4 {
        var r = clamp_f32(canvas_f32_at(radii_in, i), 0.0, limit)
        if r > 0.5 { rs[i] = r; has_any = true } else { rs[i] = 0.0 }
        i += 1
    }
    if !has_any { return false }
    var x0 = area.x0
    var y0 = area.y0
    var x1 = area.x1
    var y1 = area.y1
    // Split at the middle, so that the corners of a circle of odd size do not
    // overlap.
    var mid_x = x0 + (x1 - x0 + 1) / 2
    var mid_y = y0 + (y1 - y0 + 1) / 2
    [i32; 4] n = [0, 0, 0, 0]
    i = 0
    for i < 4 {
        n[i] = libc.ceilf(rs[i]) as i32
        canvas_f32_set(out_radii, i, rs[i])
        i += 1
    }
    canvas_irect_set(out_tiles, 0, irect_t{x0: x0, y0: y0,
        x1: min_i32(x0 + n[0], mid_x), y1: min_i32(y0 + n[0], mid_y)})
    canvas_irect_set(out_tiles, 1, irect_t{x0: max_i32(x1 - n[1], mid_x), y0: y0,
        x1: x1, y1: min_i32(y0 + n[1], mid_y)})
    canvas_irect_set(out_tiles, 2, irect_t{x0: max_i32(x1 - n[2], mid_x), y0: max_i32(y1 - n[2], mid_y),
        x1: x1, y1: y1})
    canvas_irect_set(out_tiles, 3, irect_t{x0: x0, y0: max_i32(y1 - n[3], mid_y),
        x1: min_i32(x0 + n[3], mid_x), y1: y1})
    return true
}

// ---------------------------------------------------------------------------
// Shape and Canvas.
// ---------------------------------------------------------------------------

pub type shape_t = struct {
    int width
    int height
    int stride
    irect_t region
    bool alpha
}

// Nanoseconds of drawing from which on it pays to wake threads for it, and to share it with some that are awake.
const CANVAS_SHARE_ALONE = 100000
const CANVAS_SHARE_AWAKE = 15000
// The same when frames are calm (parallel_calm).
const CANVAS_SHARE_CALM = 1600000
// So much of it in the frame before, and they are woken for this one.
const CANVAS_SHARE_FRAME = 200000

// What large fills, gradients and paths of a frame take, from which the next one knows whether to have threads awake
// for them: what one alone is too short for pays when more come one after the other.
pub type canvas_share_t = struct {
    int threads
    int work
    bool awake
}

pub type canvas_t = struct {
    // 0xAARRGGBB pixels in rows.
    ptr<u32> px
    int width
    int height
    // Pixels per row, possibly more than `width`; padding is never written.
    int stride
    // Writable area; all drawing is clipped to it.
    irect_t region
    // Canvas row of the first row in `px`; parallel bands start further down.
    int top
    // Maximum threads; 1 disables parallelism.
    int threads
    // The threads that may share what takes long by itself, in a frame too small for `threads` as well (hands); null
    // where there are none.
    ptr<canvas_share_t> share
    // Pixels keep their alpha; opaque canvas pixels are all 0xff.
    bool alpha
    // Length of `px` in pixels (Rust slice len; Nax pointers carry no length).
    int px_len
    // What is known of the rows, told of everything drawn; null when nothing is.
    ptr<surface_t> surface
}

pub fn canvas_new(ptr<u32> px, int width, int height, int stride):canvas_t {
    return canvas_new_len(px, stride * height, width, height, stride)
}

pub fn canvas_new_len(ptr<u32> px, int px_len, int width, int height, int stride):canvas_t {
    var c = canvas_t{}
    c.px = px
    c.width = width
    c.height = height
    c.stride = stride
    c.region = irect_new(0, 0, width as i32, height as i32)
    c.top = 0
    c.threads = 1
    c.alpha = false
    c.px_len = px_len
    return c
}

pub fn canvas_t.limited(*self, irect_t region):canvas_t {
    var c = *self
    c.region = region.intersect(self.region)
    return c
}

// How many threads may share an operation that takes one thread `work` nanoseconds.
fn canvas_t.hands(*self, int work):int {
    if self.threads > 1 { return self.threads }
    var share = self.share
    if share == null || share.threads <= 1 { return 1 }
    if share.work == 0 && share.awake { parallel_wake() }
    share.work += work
    if g_pp_calm {
        if work >= CANVAS_SHARE_CALM { return share.threads }
        return 1
    }
    if work >= CANVAS_SHARE_ALONE || (share.awake && work >= CANVAS_SHARE_AWAKE) { return share.threads }
    return 1
}

// A frame starts.
fn canvas_share_t.next_frame(*self, int threads):void {
    self.threads = threads
    self.awake = self.work >= CANVAS_SHARE_FRAME && !g_pp_calm
    self.work = 0
}

pub fn canvas_t.shape(*self):shape_t {
    return shape_t{width: self.width, height: self.height, stride: self.stride,
        region: self.region, alpha: self.alpha}
}

// A canvas over the rows `px` starting at row `top`, writable only there.
// `px_len` is the pixel-buffer length (the Rust slice len).
pub fn canvas_band(ptr<u32> px, int px_len, int top, shape_t shape):canvas_t {
    var s = shape.stride
    if s < 1 { s = 1 }
    var rows = (px_len + s - 1) / s
    var lines = irect_new(0, top as i32, shape.width as i32, rows as i32)
    var c = canvas_t{}
    c.px = px
    c.width = shape.width
    c.height = shape.height
    c.stride = shape.stride
    c.region = shape.region.intersect(lines)
    c.top = top
    c.threads = 1
    c.alpha = shape.alpha
    c.px_len = px_len
    return c
}

// Rust `Canvas::lines(from, to) -> &mut [u32]` as pointer + length.
pub fn canvas_t.lines_ptr(*self, int from, int to):ptr<u32> {
    var start = (from - self.top) * self.stride
    var end = (to - self.top) * self.stride
    if end > self.px_len { end = self.px_len }
    if start > end { start = end }
    if start < 0 { start = 0 }
    return canvas_px_ptr(self.px, start)
}

pub fn canvas_t.lines_len(*self, int from, int to):int {
    var start = (from - self.top) * self.stride
    var end = (to - self.top) * self.stride
    if end > self.px_len { end = self.px_len }
    if start > end { return 0 }
    if start < 0 { start = 0 }
    return end - start
}

// The pixels of rows `from..to` as a pointer; the caller uses lines_len for the
// slice length.
pub fn canvas_t.lines(*self, int from, int to):ptr<u32> {
    return self.lines_ptr(from, to)
}

// Writes a pixel by canvas coordinates. Internal helper mirroring the Rust
// slice indexing used by `row`/`span`.
fn canvas_t.pixel_ptr(*self, i32 y, i32 x):ptr<u32> {
    var start = (y as int - self.top) * self.stride
    return canvas_px_ptr(self.px, start + x as int)
}

pub fn canvas_t.span(*self, i32 y, i32 x0, i32 x1):ptr<u32> {
    var start = (y as int - self.top) * self.stride
    return canvas_px_ptr(self.px, start + x0 as int)
}

pub fn canvas_t.row(*self, i32 y, irect_t v):ptr<u32> {
    return self.span(y, v.x0, v.x1)
}

pub fn canvas_t.visible(*self, irect_t area, irect_t clip):irect_t {
    var v = self.seen(area, clip)
    if self.surface != null { self.surface.touch(v) }
    return v
}

// What of `area` can be drawn, without a word to the surface.
fn canvas_t.seen(*self, irect_t area, irect_t clip):irect_t {
    // IRect::new(0, 0, w, h): 0 + w never saturates, so this is the rect itself.
    var canvas = irect_t{x0: 0, y0: 0, x1: self.width as i32, y1: self.height as i32}
    return area.intersect(clip).intersect(canvas).intersect(self.region)
}

// Tells the surface of an opaque rectangle: its corners, `r` wide and high from the top left clockwise, blend into
// what is there, the rest is written whatever is there, and `covered` is left alone. `v` is the visible part.
fn canvas_t.tell_opaque(*self, irect_t v, irect_t area, ptr<i32> r, ptr<covered_opt_t> covered, u32 color) {
    var s = self.surface
    if s == null { return }
    if !covered.has {
        s.cover_round(v, area, r, color)
        return
    }
    var left = max_i32(*r, canvas_i32_at(r, 3))
    var right = max_i32(canvas_i32_at(r, 1), canvas_i32_at(r, 2))
    var y0 = area.y0 + max_i32(*r, canvas_i32_at(r, 1))
    var y1 = area.y1 - max_i32(canvas_i32_at(r, 2), canvas_i32_at(r, 3))
    var x0 = area.x0 + left
    var x1 = area.x1 - right
    if x0 > x1 || y0 > y1 {
        s.touch(v)
        return
    }
    // Only where its own corners lie beside those of the rectangle: the rest is easy to tell then.
    var c = &covered.value
    var hole = c.area
    var beside = hole.y0 + max_i32(c.r[0], c.r[1]) <= y0 && hole.y1 - max_i32(c.r[2], c.r[3]) >= y1
    beside = beside && hole.x0 + max_i32(c.r[0], c.r[3]) <= x0 && hole.x1 - max_i32(c.r[1], c.r[2]) >= x1
    if !beside {
        s.touch(v)
        return
    }
    if left > 0 || right > 0 {
        s.touch(irect_within(area.x0, area.y0, x0, y0, v))
        s.touch(irect_within(x1, area.y0, area.x1, y0, v))
        s.touch(irect_within(area.x0, y1, x0, area.y1, v))
        s.touch(irect_within(x1, y1, area.x1, area.y1, v))
        self.tell_except(irect_within(x0, area.y0, x1, y0, v), hole, color)
        self.tell_except(irect_within(x0, y1, x1, area.y1, v), hole, color)
    }
    self.tell_except(irect_within(area.x0, y0, area.x1, y1, v), hole, color)
}

// Something is blended inside `v`, but for what `covered` holds.
fn canvas_t.touch_around(*self, irect_t v, ptr<covered_opt_t> covered) {
    var s = self.surface
    if s == null { return }
    var h = irect_t{}
    if covered.has {
        // The rows beside its corners count as not covered.
        var c = &covered.value
        h = irect_within(c.area.x0, c.area.y0 + max_i32(c.r[0], c.r[1]), c.area.x1, c.area.y1 - max_i32(c.r[2], c.r[3]), v)
    }
    if h.is_empty() {
        s.touch(v)
        return
    }
    if v.y0 < h.y0 { s.touch(irect_t{x0: v.x0, y0: v.y0, x1: v.x1, y1: h.y0}) }
    if v.x0 < h.x0 { s.touch(irect_t{x0: v.x0, y0: h.y0, x1: h.x0, y1: h.y1}) }
    if h.x1 < v.x1 { s.touch(irect_t{x0: h.x1, y0: h.y0, x1: v.x1, y1: h.y1}) }
    if h.y1 < v.y1 { s.touch(irect_t{x0: v.x0, y0: h.y1, x1: v.x1, y1: v.y1}) }
}

// All of `v` outside `hole` is written.
fn canvas_t.tell_except(*self, irect_t v, irect_t hole, u32 color) {
    if v.is_empty() { return }
    var s = self.surface
    var h = hole.intersect(v)
    if h.is_empty() {
        s.cover_flat(v, color)
        return
    }
    if v.y0 < h.y0 { s.cover_flat(irect_t{x0: v.x0, y0: v.y0, x1: v.x1, y1: h.y0}, color) }
    if v.x0 < h.x0 { s.cover_flat(irect_t{x0: v.x0, y0: h.y0, x1: h.x0, y1: h.y1}, color) }
    if h.x1 < v.x1 { s.cover_flat(irect_t{x0: h.x1, y0: h.y0, x1: v.x1, y1: h.y1}, color) }
    if h.y1 < v.y1 { s.cover_flat(irect_t{x0: v.x0, y0: h.y1, x1: v.x1, y1: v.y1}, color) }
}

// The part of x0..x1, y0..y1 inside `v`.
fn irect_within(i32 x0, i32 y0, i32 x1, i32 y1, irect_t v):irect_t {
    var a = irect_t{x0: x0, y0: y0, x1: x1, y1: y1}
    return a.intersect(v)
}

fn canvas_i32_at(ptr<i32> p, int i):i32 { return *((p as anyptr as int + i * 4) as anyptr as ptr<i32>) }

// Moves the pixels in `rect` by `(dx, dy)`. Pixels moved past `rect` are
// dropped; those it leaves behind keep their old values. A vertical move of
// enough pixels on a canvas with threads goes in parallel bands (parallel_move_rows).
pub fn canvas_t.move_rect(*self, irect_t rect, i32 dx, i32 dy) {
    var bounds = irect_new(0, 0, self.width as i32, self.height as i32)
    var r = rect.intersect(bounds)
    var to = irect_t{
        x0: r.x0 + max_i32(dx, 0),
        y0: r.y0 + max_i32(dy, 0),
        x1: r.x1 + min_i32(dx, 0),
        y1: r.y1 + min_i32(dy, 0),
    }
    if to.is_empty() || (dx == 0 && dy == 0) { return }
    var stride = self.stride
    var x0 = to.x0 as int
    var width = to.width()
    var from_x = (to.x0 - dx) as int
    var rows_y0 = to.y0 as int
    var rows_y1 = to.y1 as int
    // canvas.rs move_rect: a vertical move goes in parallel bands when it is large enough
    if dx == 0 && parallel_move_rows(self.px, self.px_len, stride, self.threads, x0, width, rows_y0, rows_y1, dy) {
        return
    }
    if dy > 0 {
        var y = rows_y1 - 1
        for y >= rows_y0 {
            var from = (y - (dy as int)) * stride + from_x
            var dst = y * stride + x0
            libc.memmove(canvas_px_ptr(self.px, dst) as anyptr,
                canvas_px_ptr(self.px, from) as anyptr, (width * 4) as u64)
            y -= 1
        }
    } else {
        var y = rows_y0
        for y < rows_y1 {
            var from = (y - (dy as int)) * stride + from_x
            var dst = y * stride + x0
            libc.memmove(canvas_px_ptr(self.px, dst) as anyptr,
                canvas_px_ptr(self.px, from) as anyptr, (width * 4) as u64)
            y += 1
        }
    }
}

pub type rect_color_t = struct {
    irect_t area
    u32 color
}

fn canvas_rect_color_at(ptr<rect_color_t> rects, int i):rect_color_t {
    var p = (rects as anyptr as int + i * @sizeof(rect_color_t)) as anyptr as ptr<rect_color_t>
    return *p
}

// Fills the canvas, forcing opacity unless it keeps alpha.
pub fn canvas_t.fill(*self, u32 color) {
    var n = self.stride * self.height
    if self.px_len < n { n = self.px_len }
    var c = color
    if !self.alpha { c = color | 0xff000000 }
    canvas_fill_u32(self.px, n, c)
}

type layered_fill_t = struct {
    ptr<rect_color_t> rects
    int count
    int length
    i32 width
    u32 force
    bool stream
}

// From this many bytes a frame does not stay in the caches: on amd64 fill_layered copies its rows, and
// parallel_move_rows moves them, with stores that go past the caches (move_stream).
pub const CANVAS_STREAM_BYTES = 32 * 1024 * 1024

// From this many bytes a move on arm64 reads its source past the caches (canvas_move_bytes).
pub const CANVAS_LOAD_STREAM_BYTES = 1024 * 1024

// The `len` pixels of `src` to `dst`, which it does not overlap. On amd64, with `stream`, move_stream writes the
// whole cache lines without reading them first; canvas_stream_done must follow before another thread reads them.
#target amd64
fn canvas_copy_row(ptr<u32> dst, ptr<u32> src, int len, bool stream) {
    if stream && len >= 32 {
        move_stream(dst as anyptr, src as anyptr, len * 4, (0 - (dst as anyptr as int)) & 63)
        return
    }
    libc.memcpy(dst as anyptr, src as anyptr, (len * 4) as u64)
}

#target arm64, riscv64
fn canvas_copy_row(ptr<u32> dst, ptr<u32> src, int len, bool stream) {
    libc.memcpy(dst as anyptr, src as anyptr, (len * 4) as u64)
}

// The `n` bytes at `src` to `dst`, as memmove. On amd64, with `stream`, move_stream writes the whole cache lines of
// dst without reading them first, when they are 64 bytes or more apart; canvas_stream_done must follow before
// another thread reads them.
#target amd64
fn canvas_move_bytes(anyptr dst, anyptr src, int n, bool stream) {
    var gap = (dst as int) - (src as int)
    if gap < 0 { gap = -gap }
    if stream && n >= 128 && gap >= 64 {
        move_stream(dst, src, n, (0 - (dst as int)) & 63)
        return
    }
    libc.memmove(dst, src, n as u64)
}

// The `n` bytes at `src` to `dst`, as memmove. On arm64 from CANVAS_LOAD_STREAM_BYTES, whatever `stream` says, with
// dst and src 128 bytes or more apart, copy_forward (dst below src) or copy_backward (above) copy them 128 bytes a
// step: their ldnp loads hint that the source is not read again, so a band move does not push the rest of the
// frame's data out of the caches as memmove does. memmove copies the bytes before the first 64 byte boundary of dst
// and those after the last step; the pieces go from the start when dst is below src and from the end when it is
// above, so each reads its source before it is overwritten.
#target arm64
fn canvas_move_bytes(anyptr dst, anyptr src, int n, bool stream) {
    var d = dst as int
    var s = src as int
    var gap = s - d
    if gap < 0 { gap = -gap }
    if n < CANVAS_LOAD_STREAM_BYTES || gap < 128 {
        libc.memmove(dst, src, n as u64)
        return
    }
    if d < s {
        var head = (64 - (d & 63)) & 63
        var body = (n - head) / 128 * 128
        libc.memmove(dst, src, head as u64)
        copy_forward((d + head) as anyptr, (s + head) as anyptr, body)
        libc.memmove((d + head + body) as anyptr, (s + head + body) as anyptr, (n - head - body) as u64)
    } else {
        var tail = (d + n) & 63
        var body = (n - tail) / 128 * 128
        var head = n - tail - body
        libc.memmove((d + head + body) as anyptr, (s + head + body) as anyptr, tail as u64)
        copy_backward((d + head) as anyptr, (s + head) as anyptr, body)
        libc.memmove(dst, src, head as u64)
    }
}

#target riscv64
fn canvas_move_bytes(anyptr dst, anyptr src, int n, bool stream) {
    libc.memmove(dst, src, n as u64)
}

#target amd64
fn canvas_stream_done() {
    stream_fence()
}

#target arm64, riscv64
fn canvas_stream_done() {
}

// Fills `background`, then `rects` in order, forcing opacity.
// Writes in address order as CPUI does (identical rows between rectangle edges
// produce identical pixels).
pub fn canvas_t.fill_layered(*self, u32 background, ptr<rect_color_t> rects, int count) {
    var stride = self.stride
    if stride == 0 { return }
    var n = stride * self.height
    if self.px_len < n { n = self.px_len }
    u32 force = 0
    if !self.alpha { force = 0xff000000 }
    var stream = n * 4 >= CANVAS_STREAM_BYTES
    var layers = layered_fill_t{rects: rects, count: count, length: n, width: self.width as i32, force: force, stream: stream}
    var rows = (n + stride - 1) / stride
    var area = irect_new(0, 0, stride as i32, rows as i32)
    parallel_fill_job(self.px, stride, area, background | force, self.threads, &layers as anyptr)
}

fn layered_fill_t.fill_band(*self, ptr<u32> pixels, int stride, i32 first, i32 bottom, u32 background) {
    var current = first
    for current < bottom {
        var next = bottom
        var offset = (current as int) * stride
        var length = stride
        if offset + length > self.length { length = self.length - offset }
        var head = canvas_px_ptr(pixels, offset)
        canvas_fill_u32(head, length, background)
        var limit = self.width
        if length < limit as int { limit = length as i32 }
        var index = 0
        for index < self.count {
            var layer = canvas_rect_color_at(self.rects, index)
            var area = layer.area
            if area.y0 > current && area.y0 < next { next = area.y0 }
            if area.y1 > current && area.y1 < next { next = area.y1 }
            if area.y0 <= current && current < area.y1 {
                var left = clamp_i32(area.x0, 0, limit)
                var right = clamp_i32(area.x1, 0, limit)
                if left < right {
                    canvas_fill_u32(canvas_px_ptr(head, left as int), (right - left) as int, layer.color | self.force)
                }
            }
            index += 1
        }
        current += 1
        for current < next {
            offset += stride
            if offset + length > self.length { length = self.length - offset }
            canvas_copy_row(canvas_px_ptr(pixels, offset), head, length, self.stream)
            current += 1
        }
    }
    if self.stream { canvas_stream_done() }
}

// Clears `area`, within the canvas, to transparent.
pub fn canvas_t.clear(*self, irect_t area) {
    var all = irect_new(0, 0, self.width as i32, self.height as i32)
    var v = self.visible(area, all)
    if v.is_empty() { return }
    var y = v.y0
    for y < v.y1 {
        canvas_fill_u32(self.span(y, v.x0, v.x1), v.width(), 0)
        y += 1
    }
}

// One uncovered span of `rect`/`rounded_rect`'s opaque middle.
fn canvas_t.fill_span_rect(*self, i32 y, i32 a, i32 b, u32 color, bool opaque, tinted_t tint) {
    if a >= b { return }
    var row = self.span(y, a, b)
    var len = (b - a) as int
    if tint.used {
        tint.write(y, a, row, len)
    } else if opaque {
        canvas_fill_u32(row, len, color)
    } else if self.alpha {
        wide_mix_span_alpha(row, len, color, color >> 24)
    } else {
        wide_mix_span(row, len, color, color >> 24)
    }
}

// Draws a rectangle, blending unless opaque, and skips `covered`. With `tint`
// it writes the background image showing through instead.
pub fn canvas_t.rect(*self, irect_t area, u32 color_in, irect_t clip, covered_opt_t covered, tinted_t tint) {
    var v = self.seen(area, clip)
    if v.is_empty() { return }
    var color = color_in
    if !tint.used { color = self.over_flat(v, color) }
    var opaque = (color >> 24) == 0xff
    if opaque && !tint.used {
        [i32; 4] square = [0, 0, 0, 0]
        self.tell_opaque(v, area, &square[0], &covered, color)
    } else if self.surface != null {
        self.surface.touch(v)
    }
    var y = v.y0
    for y < v.y1 {
        var u = uncovered(v, covered, y)
        if !tint.used {
            var next = uncovered_until(&covered, y, v.y1)
            self.fill_block(y, next, u.first, color)
            self.fill_block(y, next, u.second, color)
            y = next
            continue
        }
        self.fill_span_rect(y, u.first.a, u.first.b, color, opaque, tint)
        self.fill_span_rect(y, u.second.a, u.second.b, color, opaque, tint)
        y += 1
    }
}

// What `color` gives over the pixels of `v` when those are known to be all alike: an opaque color, which is written
// without reading them. Else `color`.
fn canvas_t.over_flat(*self, irect_t v, u32 color):u32 {
    var a = color >> 24
    if a == 0xff || a == 0 || self.surface == null { return color }
    u32 under = 0
    if !self.surface.flat(v, &under) || (under >> 24) != 0xff { return color }
    return mix_pixel(under, color, a)
}

// Whether surface_t.veil can take a translucent color over `v`.
fn canvas_t.can_veil(*self, irect_t v):bool {
    return self.surface != null && !self.alpha && v.x0 == 0 && v.x1 == self.surface.width as i32
}

// Whether the opaque `color` goes over pixels of `v` that are all of one opaque color: that is `under`. A mask is blended
// without reading them then (mix_over_flat), and what is owed there need not be written.
fn canvas_t.over_one(*self, irect_t v, u32 color, ptr<u32> under):bool {
    if self.surface == null || (color >> 24) != 0xff || !self.surface.flat(v, under) { return false }
    return !self.alpha || (*under >> 24) == 0xff
}

// Draws `color` over the pixels s of the rows y0..y1, blended unless it is opaque.
fn canvas_t.fill_block(*self, i32 y0, i32 y1, span_t s, u32 color) {
    if s.a >= s.b || y0 >= y1 { return }
    var to = self.span(y0, s.a, s.b) as anyptr
    var weight = color >> 24
    if weight == 0xff {
        fill_rows(to, (s.b - s.a) as int, color, (y1 - y0) as int, self.stride * 4)
        return
    }
    var keep_alpha = 0
    if self.alpha { keep_alpha = 1 }
    mix_rows(to, (s.b - s.a) as int, color, weight, keep_alpha, (y1 - y0) as int, self.stride * 4)
}

// Draws `color` over the columns of `v` in the rows y0..y1 but where they are covered.
fn canvas_t.fill_uncovered(*self, irect_t v, i32 y0, i32 y1, ptr<covered_opt_t> covered, u32 color) {
    if !covered.has {
        self.fill_block(y0, y1, span_t{a: v.x0, b: v.x1}, color)
        return
    }
    var y = y0
    for y < y1 {
        var stop = uncovered_until(covered, y, y1)
        var flat = uncovered(v, *covered, y)
        self.fill_block(y, stop, flat.first, color)
        self.fill_block(y, stop, flat.second, color)
        y = stop
    }
}

// Pixels of one rounded-rectangle corner span (left or right of the solid middle) with a tint: rounded_coverage
// of every pixel, the left corner's left of `split`, then the tint's color blended with it.
fn canvas_t.rounded_edge(*self, i32 y, i32 start, i32 end, i32 split, ptr<rounded_side_t> left,
        ptr<rounded_side_t> right, tinted_t tint) {
    if start >= end { return }
    var span = self.span(y, start, end)
    var len = (end - start) as int
    var i = 0
    for i < len {
        var x = start + (i as i32)
        var side = left
        if x >= split { side = right }
        var cov = rounded_coverage_at(side as anyptr, x)
        if cov > 0 {
            var col = tint.at(x, y)
            var p = canvas_px_ptr(span, i)
            if self.alpha {
                *p = blend_pixel_alpha(*p, col, cov)
            } else {
                *p = blend_pixel(*p, col, cov)
            }
        }
        i += 1
    }
}

// Blends `color` over the pixels [x0, x1) of row `y`, which are the columns of one corner's row `coverage`: the first
// of them `at` from the corner's outer edge, the next ones further in (step 1) or out (step -1).
fn canvas_t.corner_run(*self, i32 y, i32 x0, i32 x1, anyptr coverage, int at, int step, u32 color) {
    if x0 >= x1 { return }
    var p = self.span(y, x0, x1)
    var len = (x1 - x0) as int
    var i = 0
    for i < len {
        var c = canvas_byte_at(coverage, at) as u32
        var d = canvas_px_ptr(p, i)
        if self.alpha {
            *d = blend_pixel_alpha(*d, color, c)
        } else {
            *d = blend_pixel(*d, color, c)
        }
        at += step
        i += 1
    }
}

// Whether the corners of a rectangle with `radii`, clamped already, can be drawn from masks. A corner reaching past the
// middle of an odd side has the pixels there sampled on both sides of it, which its mask, one corner alone, has not.
fn corner_masks_fit(irect_t area, ptr<f32> radii):bool {
    var room = min_i32(area.x1 - area.x0, area.y1 - area.y0) / 2
    var i = 0
    for i < 4 {
        var radius = canvas_f32_at(radii, i)
        if radius > (CORNER_MASK_MAX as f32) || (libc.ceilf(radius) as i32) > room { return false }
        i += 1
    }
    return true
}

// Corners are blended as squares, which a vector takes in fewer steps than their rows one by one. In a color that is not
// opaque it stops nowhere for what is covered in full or not at all, so that only those no larger than this are.
const CORNER_SQUARE_MAX = 32

// The rows y0..y1 of the square at the corner of `area` that `mask` is of: `top` or not, on the left or the right.
fn canvas_t.corner_square(*self, irect_t area, ptr<corner_mask_t> mask, bool top, bool left, irect_t v, i32 y0, i32 y1, u32 color) {
    var n = mask.n as i32
    var from = area.x0
    var bytes = &mask.coverage[0] as anyptr as int
    if !left {
        from = area.x1 - n
        bytes = &mask.mirrored[0] as anyptr as int
    }
    var x0 = max_i32(from, v.x0)
    var x1 = min_i32(from + n, v.x1)
    if x0 >= x1 || y0 >= y1 { return }
    // The rows of the mask count from the outer edge.
    var row = y0 - area.y0
    var pitch = n as int
    if !top {
        row = area.y1 - 1 - y0
        pitch = -pitch
    }
    var keep_alpha = 0
    if self.alpha { keep_alpha = 1 }
    var at = bytes + (row as int) * (n as int) + ((x0 - from) as int)
    mix_coverage_rows(self.span(y0, x0, x1) as anyptr, at as anyptr, (x1 - x0) as int, color, keep_alpha, (y1 - y0) as int, self.stride, pitch)
}

// rounded_rect from the corner masks, which must fit: `radii` are clamped already, `v` is the visible part, `solid` is
// what the pixels become where it covers them as a whole, if that is known (over_flat), else `color`.
fn canvas_t.rounded_masked(*self, irect_t area, ptr<f32> radii, u32 color, u32 solid, irect_t v, covered_opt_t covered) {
    corner_masks_begin()
    var opaque = (solid >> 24) == 0xff
    var plain = tint_none()
    // The middle of the rectangle: pixels before it belong to the corners on the left, rows to those on top.
    var mid_x = (area.x0 + area.x1) >> 1
    var mid_y = (area.y0 + area.y1) >> 1
    var half = 0
    for half < 2 {
        var top = half == 0
        half += 1
        var y0 = v.y0
        var y1 = v.y1
        if top {
            if y1 > mid_y { y1 = mid_y }
        } else if y0 < mid_y {
            y0 = mid_y
        }
        if y0 >= y1 { continue }
        var left_radius = corner_radius_ptr(radii, true, top)
        var right_radius = corner_radius_ptr(radii, false, top)
        var left_n = libc.ceilf(left_radius) as i32
        var right_n = libc.ceilf(right_radius) as i32
        ptr<corner_mask_t> left_mask = null
        ptr<corner_mask_t> right_mask = null
        if left_n > 0 { left_mask = corner_mask_of(left_radius) }
        if right_n > 0 { right_mask = corner_mask_of(right_radius) }
        var corner_rows = max_i32(left_n, right_n)
        // The rows of the corners.
        var c0 = y0
        var c1 = y1
        if top { c1 = clamp_i32(area.y0 + corner_rows, y0, y1) } else { c0 = clamp_i32(area.y1 - corner_rows, y0, y1) }
        var inner = irect_t{x0: max_i32(v.x0, area.x0 + left_n), y0: c0, x1: min_i32(v.x1, area.x1 - right_n), y1: c1}
        var squares = left_n == right_n && left_n > 0 && (left_n <= CORNER_SQUARE_MAX || (color >> 24) == 0xff)
        if squares && covered.has {
            // Asked of all rows of the corners, not only of those drawn: a square makes pixels opaque that a row leaves, and
            // threads that draw some rows each are to do the same.
            var between = irect_t{x0: area.x0 + left_n, y0: area.y0, x1: area.x1 - right_n, y1: area.y0 + corner_rows}
            if !top {
                between.y0 = area.y1 - corner_rows
                between.y1 = area.y1
            }
            squares = covered_within(&covered, between)
        }
        if squares {
            if top { self.fill_uncovered(v, c1, y1, &covered, solid) } else { self.fill_uncovered(v, y0, c0, &covered, solid) }
            if c0 < c1 {
                self.corner_square(area, left_mask, top, true, v, c0, c1, color)
                self.fill_uncovered(inner, c0, c1, &covered, solid)
                self.corner_square(area, right_mask, top, false, v, c0, c1, color)
            }
            continue
        }
        var y = y0
        for y < y1 {
            var row = y - area.y0
            if !top { row = area.y1 - 1 - y }
            if row >= corner_rows {
                // Past the corners the rows are those of a rectangle.
                var stop = y1
                if !top { stop = min_i32(y1, area.y1 - corner_rows) }
                stop = uncovered_until(&covered, y, stop)
                var flat = uncovered(v, covered, y)
                self.fill_block(y, stop, flat.first, solid)
                self.fill_block(y, stop, flat.second, solid)
                y = stop
                continue
            }
            // Where the row starts and ends, and where between them it is solid.
            var x0 = area.x0
            var x1 = area.x1
            var solid0 = x0
            var solid1 = x1
            var lefts = null as anyptr
            var rights = null as anyptr
            if row < left_n {
                x0 = area.x0 + (left_mask.first[row as int] as i32)
                solid0 = area.x0 + (left_mask.full[row as int] as i32)
                if x0 > mid_x { x0 = mid_x }
                if solid0 > mid_x { solid0 = mid_x }
                lefts = corner_mask_row(left_mask, row as int)
            }
            if row < right_n {
                x1 = area.x1 - (right_mask.first[row as int] as i32)
                solid1 = area.x1 - (right_mask.full[row as int] as i32)
                if x1 < mid_x { x1 = mid_x }
                if solid1 < mid_x { solid1 = mid_x }
                rights = corner_mask_row(right_mask, row as int)
            }
            var u = uncovered(v, covered, y)
            var part = 0
            for part < 2 {
                var a = u.first.a
                var b = u.first.b
                if part == 1 {
                    a = u.second.a
                    b = u.second.b
                }
                part += 1
                if a >= b { continue }
                self.fill_span_rect(y, max_i32(a, solid0), min_i32(b, solid1), solid, opaque, plain)
                if x0 < solid0 {
                    var from = max_i32(a, x0)
                    self.corner_run(y, from, min_i32(b, solid0), lefts, (from - area.x0) as int, 1, color)
                }
                if solid1 < x1 {
                    var start = max_i32(a, solid1)
                    self.corner_run(y, start, min_i32(b, x1), rights, (area.x1 - 1 - start) as int, -1, color)
                }
            }
            y += 1
        }
    }
}

// The pixels of columns a..b of row y that rounded_rect blends along the arcs without a tint (rounded_edge_span):
// left of `split` with the left corner's radius, the others with the right's.
fn canvas_t.rounded_runs(*self, i32 y, i32 a, i32 b, i32 split, u32 color, int flags, ptr<rounded_side_t> left,
        ptr<rounded_side_t> right) {
    if a >= b { return }
    var m = clamp_i32(split, a, b)
    if a < m {
        rounded_edge_span(self.span(y, a, m) as anyptr, (m - a) as int, a, color, flags, left as anyptr)
    }
    if m < b {
        rounded_edge_span(self.span(y, m, b) as anyptr, (b - m) as int, m, color, flags, right as anyptr)
    }
}

// Draws an antialiased rounded rectangle, skipping `covered`; `tint` as in
// `rect`. `radii` start top left, clockwise, each capped at half the short
// side.
// Tells the surface of a rectangle over `area`, of which `v` is drawn.
fn canvas_t.tell_rounded(*self, irect_t v, irect_t area, ptr<f32> radii, u32 color, ptr<covered_opt_t> covered) {
    if self.surface == null { return }
    if (color >> 24) != 0xff {
        self.surface.touch(v)
        return
    }
    [i32; 4] corners = [0, 0, 0, 0]
    var limit = area.max_radius()
    var i = 0
    for i < 4 {
        corners[i] = libc.ceilf(clamp_f32(canvas_f32_at(radii, i), 0.0, limit)) as i32
        i += 1
    }
    self.tell_opaque(v, area, &corners[0], covered, color)
}

// rounded_rect without a tint where what is drawn over is known already: `solid` is what `color` gives over it, or
// `color`.
fn canvas_t.rounded_over(*self, irect_t area, ptr<f32> radii, u32 color, u32 solid, irect_t clip, covered_opt_t covered) {
    var limit = area.max_radius()
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    var round = false
    var i = 0
    for i < 4 {
        rs[i] = clamp_f32(canvas_f32_at(radii, i), 0.0, limit)
        if rs[i] > 0.5 { round = true }
        i += 1
    }
    if !round {
        self.rect(area, solid, clip, covered, tint_none())
        return
    }
    if solid == color {
        self.rounded_rect(area, radii, color, clip, covered, tint_none())
        return
    }
    var v = self.seen(area, clip)
    if !v.is_empty() { self.rounded_masked(area, &rs[0] as anyptr as ptr<f32>, color, solid, v, covered) }
}

pub fn canvas_t.rounded_rect(*self, irect_t area, ptr<f32> radii, u32 color, irect_t clip,
        covered_opt_t covered, tinted_t tint) {
    var limit = area.max_radius()
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    var round = false
    var i = 0
    for i < 4 {
        var r = clamp_f32(canvas_f32_at(radii, i), 0.0, limit)
        rs[i] = r
        if r > 0.5 { round = true }
        i += 1
    }
    if !round {
        self.rect(area, color, clip, covered, tint)
        return
    }
    var v = self.seen(area, clip)
    if v.is_empty() { return }
    if !tint.used {
        var masked = corner_masks_fit(area, &rs[0] as anyptr as ptr<f32>)
        var solid = color
        if masked { solid = self.over_flat(v, color) }
        self.tell_rounded(v, area, &rs[0], solid, &covered)
        if masked {
            self.rounded_masked(area, &rs[0] as anyptr as ptr<f32>, color, solid, v, covered)
            return
        }
    } else if self.surface != null {
        self.surface.touch(v)
    }
    var cx = ((area.x0 + area.x1) as f32) / 2.0
    var cy = ((area.y0 + area.y1) as f32) / 2.0
    var opaque = (color >> 24) == 0xff
    var alpha = self.alpha
    f32 rmaxf = 0.0
    i = 0
    for i < 4 {
        if rs[i] > rmaxf { rmaxf = rs[i] }
        i += 1
    }
    var r_max = libc.ceilf(rmaxf) as i32
    var rs_ptr = &rs[0] as anyptr as ptr<f32>
    var split = rounded_split(cx)
    var flags = 0
    if alpha { flags = 1 }
    if opaque { flags = flags | 2 }
    var left = rounded_side_t{}
    var right = rounded_side_t{}
    var left_ptr = &left
    var right_ptr = &right
    var y = v.y0
    for y < v.y1 {
        i32 solid0 = area.x0 + r_max
        i32 solid1 = area.x1 - r_max
        if y >= area.y0 + r_max && y < area.y1 - r_max {
            solid0 = -2147483647 - 1
            solid1 = 2147483647
        } else {
            // A row through the corners: rounded_coverage's terms for its left and right corner.
            f32 py = (y as f32) + 0.5
            var top = py < cy
            left = rounded_side_of(area, corner_radius_ptr(rs_ptr, true, top), y)
            right = rounded_side_of(area, corner_radius_ptr(rs_ptr, false, top), y)
        }
        var u = uncovered(v, covered, y)
        var a = u.first.a
        var b = u.first.b
        if a < b {
            var mid0 = clamp_i32(solid0, a, b)
            var mid1 = clamp_i32(solid1, mid0, b)
            self.fill_span_rect(y, mid0, mid1, color, opaque, tint)
            if tint.used {
                self.rounded_edge(y, a, mid0, split, left_ptr, right_ptr, tint)
                self.rounded_edge(y, mid1, b, split, left_ptr, right_ptr, tint)
            } else {
                self.rounded_runs(y, a, mid0, split, color, flags, left_ptr, right_ptr)
                self.rounded_runs(y, mid1, b, split, color, flags, left_ptr, right_ptr)
            }
        }
        a = u.second.a
        b = u.second.b
        if a < b {
            var mid0 = clamp_i32(solid0, a, b)
            var mid1 = clamp_i32(solid1, mid0, b)
            self.fill_span_rect(y, mid0, mid1, color, opaque, tint)
            if tint.used {
                self.rounded_edge(y, a, mid0, split, left_ptr, right_ptr, tint)
                self.rounded_edge(y, mid1, b, split, left_ptr, right_ptr, tint)
            } else {
                self.rounded_runs(y, a, mid0, split, color, flags, left_ptr, right_ptr)
                self.rounded_runs(y, mid1, b, split, color, flags, left_ptr, right_ptr)
            }
        }
        y += 1
    }
}

// Fills outside the corner arcs with `color`, rounding content drawn square;
// `tint` as in `rect`.
pub fn canvas_t.round_corners(*self, irect_t area, ptr<f32> radii, u32 color, irect_t clip, tinted_t tint) {
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    [irect_t; 4] tiles = [irect_t{}, irect_t{}, irect_t{}, irect_t{}]
    var radius = &rs[0] as anyptr as ptr<f32>
    if !corner_tiles(area, radii, radius, &tiles[0] as anyptr as ptr<irect_t>) {
        return
    }
    var masked = corner_masks_fit(area, radius)
    if masked { corner_masks_begin() }
    // A corner's columns are no more than CORNER_MASK_MAX where there are masks.
    [u8; 96] outside = [0; 96]
    [u32; 96] colors = [0; 96]
    var flags = BLEND_BY_ALPHA
    if !self.alpha { flags = flags | BLEND_OPAQUE }
    var ti = 0
    for ti < 4 {
        var corner = tiles[ti]
        var r = rs[ti]
        var v = self.visible(corner, clip)
        if v.is_empty() {
            ti += 1
            continue
        }
        var cols = v.width()
        ptr<corner_mask_t> mask = null
        if masked {
            mask = corner_mask_of(r)
            var i = 0
            for i < cols {
                colors[i] = color
                i += 1
            }
        }
        var y = v.y0
        for y < v.y1 {
            var row = self.span(y, v.x0, v.x1)
            if mask != null {
                corner_mask_read(mask, area, ti, y, v.x0, cols, &outside[0] as anyptr)
                var i = 0
                for i < cols {
                    outside[i] = 255 - outside[i]
                    if tint.used { colors[i] = tint.at(v.x0 + (i as i32), y) }
                    i += 1
                }
                blend_row(row, row, &colors[0] as anyptr, &outside[0] as anyptr, cols, flags)
                y += 1
                continue
            }
            var side = rounded_side_of(area, r, y)
            var i = 0
            for i < cols {
                var x = v.x0 + (i as i32)
                var cov = (255 as u32) - rounded_coverage_at(&side as anyptr, x)
                if cov > 0 {
                    var col = color
                    if tint.used { col = tint.at(x, y) }
                    var p = canvas_px_ptr(row, i)
                    if self.alpha {
                        *p = blend_pixel_alpha(*p, col, cov)
                    } else {
                        *p = blend_pixel(*p, col, cov)
                    }
                }
                i += 1
            }
            y += 1
        }
        ti += 1
    }
}

// Puts the pixels `saved` from `tiles` back outside the corners of `area`
// rounded by `radii`, blended with what is drawn there along the arcs.
pub fn canvas_t.restore_rounded_corners(*self, irect_t area, ptr<f32> radii,
        ptr<irect_t> tiles, ptr<u32> saved) {
    var masked = corner_masks_fit(area, radii)
    if masked { corner_masks_begin() }
    [u8; 96] inside = [0; 96]
    var flags = 0
    if !self.alpha { flags = BLEND_OPAQUE }
    var kept = 0
    var ti = 0
    for ti < 4 {
        var tile = canvas_irect_at(tiles, ti)
        var r = canvas_f32_at(radii, ti)
        if self.surface != null { self.surface.touch(tile) }
        ptr<corner_mask_t> mask = null
        if masked && !tile.is_empty() { mask = corner_mask_of(r) }
        // The rows of a band.
        var y = max_i32(tile.y0, self.region.y0)
        var end = min_i32(tile.y1, self.region.y1)
        var si = kept + ((y - tile.y0) as int) * tile.width()
        kept += tile.pixels()
        for y < end {
            if mask != null {
                var cols = tile.width()
                var row = self.span(y, tile.x0, tile.x1)
                corner_mask_read(mask, area, ti, y, tile.x0, cols, &inside[0] as anyptr)
                blend_row(row, canvas_px_ptr(saved, si), row as anyptr, &inside[0] as anyptr, cols, flags)
                si += cols
                y += 1
                continue
            }
            var side = rounded_side_of(area, r, y)
            var x = tile.x0
            for x < tile.x1 {
                var backdrop = *canvas_px_ptr(saved, si)
                si += 1
                var cov = rounded_coverage_at(&side as anyptr, x)
                var p = self.pixel_ptr(y, x)
                if cov == 0 {
                    *p = backdrop
                } else if cov == 255 {
                } else if self.alpha {
                    *p = mix_premul(backdrop, *p, cov)
                } else {
                    *p = mix_pixel(backdrop, *p, cov)
                }
                x += 1
            }
            y += 1
        }
        ti += 1
    }
}

fn shadow_partition_lt(falloff_t falloff, i32 start, i32 end, u32 peak):i32 {
    var s = start
    var e = end
    for s < e {
        var middle = s + (e - s) / 2
        if falloff.at(middle) < peak {
            s = middle + 1
        } else {
            e = middle
        }
    }
    return s
}

fn shadow_partition_eq(falloff_t falloff, i32 start, i32 end, u32 peak):i32 {
    var s = start
    var e = end
    for s < e {
        var middle = s + (e - s) / 2
        if falloff.at(middle) == peak {
            s = middle + 1
        } else {
            e = middle
        }
    }
    return s
}

fn canvas_t.shadow_row(*self, i32 y, i32 start, i32 end, i32 middle, bool alpha,
        falloff_t falloff, u32 color) {
    if start >= end { return }
    var first = end
    var last = end
    if end - start >= (SHADOW_SPAN as i32) && falloff.blur > 0.0 {
        var center = clamp_i32(middle, start, end - 1)
        var peak = falloff.at(center)
        first = shadow_partition_lt(falloff, start, center, peak)
        last = shadow_partition_eq(falloff, center + 1, end, peak)
        var row = self.span(y, first, last)
        if last > first {
            if alpha {
                wide_mix_span_alpha(row, (last - first) as int, color, peak)
            } else {
                wide_mix_span(row, (last - first) as int, color, peak)
            }
        }
    }
    if first > start {
        var row = self.span(y, start, first)
        if alpha {
            wide_mix_falloff_alpha(row, (first - start) as int, start, falloff, color)
        } else {
            wide_mix_falloff(row, (first - start) as int, start, falloff, color)
        }
    }
    if end > last {
        var row = self.span(y, last, end)
        if alpha {
            wide_mix_falloff_alpha(row, (end - last) as int, last, falloff, color)
        } else {
            wide_mix_falloff(row, (end - last) as int, last, falloff, color)
        }
    }
}

// Canvas::shadow's rows from `from` whose two uncovered parts (uncovered) are empty, because
// `covered` hides all of the row from x0 to x1: they draw nothing. Returns the first row before
// `end` that has an uncovered part, or `end`.
asm shadow_covered_rows_asm(anyptr covered, i32 x0, i32 x1, i32 from, i32 end):int {
    i64 vx0 = SEXT x0
    i64 vx1 = SEXT x1
    i64 y = SEXT from
    i64 stop = SEXT end
    anyptr ap = ADD covered, @offsetof(covered_t, area)
    i32 t = LD [ap + @offsetof(irect_t, x0)]
    i64 ax0 = SEXT t
    t = LD [ap + @offsetof(irect_t, y0)]
    i64 ay0 = SEXT t
    t = LD [ap + @offsetof(irect_t, x1)]
    i64 ax1 = SEXT t
    t = LD [ap + @offsetof(irect_t, y1)]
    i64 ay1 = SEXT t
    anyptr rp = ADD covered, @offsetof(covered_t, r)
    t = LD [rp]
    i64 tl = SEXT t
    t = LD [rp + 4]
    i64 tr = SEXT t
    t = LD [rp + 8]
    i64 br = SEXT t
    t = LD [rp + 12]
    i64 bl = SEXT t
    // A row within a corner's rows skips its square (Covered::span).
    i64 top_l = ADD ay0, tl
    i64 top_r = ADD ay0, tr
    i64 bottom_l = SUB ay1, bl
    i64 bottom_r = SUB ay1, br
    i64 zero = 0
next_row:
    BGE y, stop, done
    BLT y, ay0, done
    BGE y, ay1, done
    i64 left = MOV zero
    BGE y, top_l, left_bottom
    left = MOV tl
left_bottom:
    BLT y, bottom_l, left_done
    BGE left, bl, left_done
    left = MOV bl
left_done:
    i64 right = MOV zero
    BGE y, top_r, right_bottom
    right = MOV tr
right_bottom:
    BLT y, bottom_r, right_done
    BGE right, br, right_done
    right = MOV br
right_done:
    i64 c0 = ADD ax0, left
    i64 c1 = SUB ax1, right
    BGE c0, c1, done
    BGT c0, vx0, done
    BLT c1, vx1, done
    y = ADD y, 1
    JMP next_row
done:
    RET y
}

// Draws a rounded rectangle's shadow, fading from `blur` pixels inside the
// edge to `blur` outside. Skips `covered`.
pub fn canvas_t.shadow(*self, irect_t area, ptr<f32> radii, f32 blur, u32 color,
        irect_t clip, covered_opt_t covered) {
    var spread = pixel(libc.ceilf(blur))
    var outer = irect_t{x0: area.x0 - spread, y0: area.y0 - spread,
        x1: area.x1 + spread, y1: area.y1 + spread}
    var v = self.seen(outer, clip)
    if v.is_empty() { return }
    self.touch_around(v, &covered)
    var limit = area.max_radius()
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    var i = 0
    for i < 4 {
        rs[i] = max_f32(min_f32(canvas_f32_at(radii, i), limit), 0.0)
        i += 1
    }
    var rs_ptr = &rs[0] as anyptr as ptr<f32>
    var strength = ((color >> 24) & 0xff) as f32
    var alpha = self.alpha
    var middle = libc.floorf((area.x0 as f32) + ((area.x1 - area.x0) as f32) / 2.0) as i32
    var center = ((area.y0 + area.y1) as f32) / 2.0
    // shadow_rows draws the rows whose runs shadow_row would blend whole; the loop below draws the others.
    var half_w = ((area.x1 - area.x0) as f32) / 2.0
    var half_h = ((area.y1 - area.y0) as f32) / 2.0
    var rows = shadow_rows_t{
        px: self.px as anyptr, stride: self.stride, top: self.top,
        vx0: v.x0, vy0: v.y0, vx1: v.x1, vy1: v.y1,
        color: color, limit: 0x7fffffff,
        edges: (area.x0 + area.x1) as f32, middle: (area.x0 as f32) + half_w,
        half_w: half_w, half_h: half_h, mid_y: (area.y0 as f32) + half_h, center: center,
        rtl: rs[0], rtr: rs[1], rbr: rs[2], rbl: rs[3], blur: blur, strength: strength,
    }
    if covered.has {
        var c = covered.value
        rows.covered = 1
        rows.cx0 = c.area.x0
        rows.cy0 = c.area.y0
        rows.cx1 = c.area.x1
        rows.cy1 = c.area.y1
        rows.ctl = c.r[0]
        rows.ctr = c.r[1]
        rows.cbr = c.r[2]
        rows.cbl = c.r[3]
    }
    if alpha { rows.keep_alpha = 1 }
    if blur > 0.0 { rows.limit = SHADOW_SPAN as i32 }
    var y = v.y0
    for y < v.y1 {
        // The rows whose uncovered parts are empty draw nothing: skipped in one scan.
        if covered.has {
            y = shadow_covered_rows_asm(&covered.value as anyptr, v.x0, v.x1, y, v.y1) as i32
            if y >= v.y1 { break }
        }
        // shadow_rows draws rows on from y until one whose run shadow_row partitions (arm64; others return y).
        y = shadow_rows(&rows as anyptr, y)
        if y >= v.y1 { break }
        f32 py = (y as f32) + 0.5
        var top = py < center
        var falloff = falloff_t{
            area: area,
            r0: corner_radius_ptr(rs_ptr, true, top),
            r1: corner_radius_ptr(rs_ptr, false, top),
            blur: blur,
            strength: strength,
            y: py,
        }
        var u = uncovered(v, covered, y)
        self.shadow_row(y, u.first.a, u.first.b, middle, alpha, falloff, color)
        self.shadow_row(y, u.second.a, u.second.b, middle, alpha, falloff, color)
        y += 1
    }
}

// Draws an 8-bit coverage mask the size of `area` in `color`, without
// remapping coverage.
pub fn canvas_t.coverage(*self, irect_t area, anyptr data, u32 color, irect_t clip) {
    var opacity = (color >> 24) & 0xff
    var v = self.visible(area, clip)
    if opacity == 0 || v.is_empty() { return }
    var w = area.width()
    var cols = v.width()
    var keep_alpha = 0
    if self.alpha { keep_alpha = 1 }
    var src = ((v.y0 - area.y0) as int) * w + (v.x0 - area.x0) as int
    var row = self.span(v.y0, v.x0, v.x1)
    mix_coverage_rows(row as anyptr, (data as int + src) as anyptr, cols, color, keep_alpha, v.height(), self.stride, w)
}

pub const GLYPH_SUBPIXEL = 1
pub const GLYPH_COLOR = 2

// Draws a glyph's bitmap of `format` the size of `area`: in `color`, or at the
// opacity `color` (0-255) for color glyphs.
pub fn canvas_t.glyph(*self, int format, irect_t area, anyptr data, u32 color, irect_t clip) {
    if format == GLYPH_SUBPIXEL {
        self.subpixel(area, data, color, clip)
    } else if format == GLYPH_COLOR {
        self.rgba(area, data, color, clip)
    } else {
        self.coverage(area, data, color, clip)
    }
}

// Draws red, green and blue coverage, three bytes per pixel of `area`, in
// `color`, without remapping coverage. Each channel blends by its own
// coverage.
pub fn canvas_t.subpixel(*self, irect_t area, anyptr data, u32 color, irect_t clip) {
    var alpha = (color >> 24) & 0xff
    var v = self.visible(area, clip)
    if alpha == 0 || v.is_empty() { return }
    var pitch = area.width() * 3
    var offset = ((v.y0 - area.y0) as int) * pitch + ((v.x0 - area.x0) as int) * 3
    var row = self.span(v.y0, v.x0, v.x1)
    mix_subpixel_rows(row as anyptr, (data as int + offset) as anyptr, v.width(), color, v.height(), self.stride, pitch)
}

// Draws a non-premultiplied RGBA8 bitmap the size of `area` at `opacity`
// (0-255).
pub fn canvas_t.rgba(*self, irect_t area, anyptr data, u32 opacity, irect_t clip) {
    var v = self.visible(area, clip)
    if v.is_empty() { return }
    var pitch = area.width() * 4
    var from = data as int + ((v.y0 - area.y0) as int) * pitch + ((v.x0 - area.x0) as int) * 4
    picture_rows(self.span(v.y0, v.x0, v.x1) as anyptr, from as anyptr, v.width(), v.height(), self.stride * 4, pitch, opacity, self.picture_force())
}

fn canvas_t.picture_force(*self):u32 {
    if self.alpha { return 0 }
    return 0xff000000
}

// Scales a non-premultiplied RGBA bitmap of `width` x `height` into `area` by
// nearest neighbor.
pub fn canvas_t.rgba_scaled(*self, irect_t area, int width, int height, anyptr data,
        u32 opacity, irect_t clip) {
    var w = area.width()
    var h = area.height()
    if width == w && height == h {
        self.rgba(area, data, opacity, clip)
        return
    }
    var v = self.visible(area, clip)
    if v.is_empty() { return }
    if width == 0 || height == 0 { return }
    // 32-bit fraction fixed point. The step must round up.
    var step = ((((width as u64) << 32) + (w as u64) - 1) / (w as u64))
    var at = ((v.x0 - area.x0) as u64) * step
    var force = self.picture_force()
    // The line that a row shows is its number times height / h: `down` lines further on each row, and one more whenever
    // the rest comes to h.
    var top = ((v.y0 - area.y0) as int) * height
    var down = height / h
    var rest = height - down * h
    // Which pixel of a line each column shows is the same in every row. As many rows as there is room for are picked and
    // then drawn.
    var columns = picture_columns_t{}
    [u32; 516] picked = [0; 516]
    var x = v.x0
    for x < v.x1 {
        var cols = min_i32(v.x1 - x, PICTURE_COLUMNS as i32) as int
        var k = 0
        for k < cols {
            var from = (at >> 32) as int
            if from > width - 1 { from = width - 1 }
            columns.places[k] = (from * 4) as u32
            at += step
            k += 1
        }
        columns.count = cols
        columns.gather(width)
        var room = PICTURE_PICKED / cols
        var line = top / h
        var over = top - line * h
        var y = v.y0
        for y < v.y1 {
            var rows = min_i32(v.y1 - y, room as i32) as int
            k = 0
            for k < rows {
                columns.pick(&picked[k * cols] as anyptr, canvas_px_ptr(data as ptr<u32>, line * width) as anyptr)
                line += down
                over += rest
                if over >= h {
                    over -= h
                    line += 1
                }
                k += 1
            }
            picture_rows(self.span(y, x, x + (cols as i32)) as anyptr, &picked[0] as anyptr, cols, rows, self.stride * 4, cols * 4, opacity, force)
            y += rows as i32
        }
        x += cols as i32
    }
}

// Fills an antialiased convex polygon (physical pixels, either winding), moved
// by `shift` whole pixels, 4 scanlines per row. `points` holds `count` (x, y)
// pairs; `cover` must have room for the visible width of floats.
pub fn canvas_t.polygon(*self, ptr<f32> points, int count, i32 shift_x, i32 shift_y,
        u32 color, irect_t clip, ptr<f32> cover) {
    if count < 3 { return }
    f32 x0 = 3.4028235e38
    f32 y0 = 3.4028235e38
    f32 x1 = -3.4028235e38
    f32 y1 = -3.4028235e38
    var i = 0
    for i < count {
        var x = canvas_f32_at(points, i * 2)
        var y = canvas_f32_at(points, i * 2 + 1)
        x0 = min_f32(x0, x)
        y0 = min_f32(y0, y)
        x1 = max_f32(x1, x)
        y1 = max_f32(y1, y)
        i += 1
    }
    var area = irect_t{
        x0: pixel(libc.floorf(x0)),
        y0: pixel(libc.floorf(y0)),
        x1: pixel(libc.ceilf(x1)),
        y1: pixel(libc.ceilf(y1)),
    }
    var v = self.visible(area.translate(shift_x, shift_y), clip)
    if v.is_empty() { return }
    var cols = v.width()
    i = 0
    for i < cols {
        canvas_f32_set(cover, i, 0.0)
        i += 1
    }
    // Crossings are found where the points are, before the shift.
    var vx0 = v.x0 - shift_x
    var vx1 = v.x1 - shift_x
    var alpha = self.alpha
    var y = v.y0
    for y < v.y1 {
        i = 0
        for i < cols {
            canvas_f32_set(cover, i, 0.0)
            i += 1
        }
        var k = 0
        for k < 4 {
            f32 sy = ((y - shift_y) as f32) + 0.125 + (k as f32) * 0.25
            // A convex polygon spans from the leftmost to the rightmost crossing.
            f32 l = 3.4028235e38
            f32 r = -3.4028235e38
            var j = 0
            for j < count {
                var j2 = j + 1
                if j2 == count { j2 = 0 }
                var ax = canvas_f32_at(points, j * 2)
                var ay = canvas_f32_at(points, j * 2 + 1)
                var bx = canvas_f32_at(points, j2 * 2)
                var by = canvas_f32_at(points, j2 * 2 + 1)
                var a_le = ay <= sy
                var b_le = by <= sy
                if (a_le && !b_le) || (!a_le && b_le) {
                    var x = ax + (sy - ay) / (by - ay) * (bx - ax)
                    l = min_f32(l, x)
                    r = max_f32(r, x)
                }
                j += 1
            }
            if l < r {
                var from = max_i32((libc.floorf(l) as i32), vx0)
                var to = min_i32((libc.ceilf(r) as i32), vx1)
                var x = from
                for x < to {
                    f32 fx = x as f32
                    var part = clamp_f32(min_f32(r, fx + 1.0) - max_f32(l, fx), 0.0, 1.0)
                    var old = canvas_f32_at(cover, (x - vx0) as int)
                    canvas_f32_set(cover, (x - vx0) as int, old + part * 0.25)
                    x += 1
                }
            }
            k += 1
        }
        var row = self.span(y, v.x0, v.x1)
        i = 0
        for i < cols {
            var c = canvas_f32_at(cover, i)
            f32 rounded = min_f32(c, 1.0) * 255.0
            var cov = libc.roundf(rounded) as u32
            if cov > 0 {
                var p = canvas_px_ptr(row, i)
                if alpha {
                    *p = blend_pixel_alpha(*p, color, cov)
                } else {
                    *p = blend_pixel(*p, color, cov)
                }
            }
            i += 1
        }
        y += 1
    }
}
