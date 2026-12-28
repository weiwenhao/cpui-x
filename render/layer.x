mod render

import libc
import allocator as ac
import reflect.{vec_t}

// Port of cpui-render/src/draw/canvas/layer.rs: copying canvas pixels out and back: captures,
// tinted restores and scaled card layers, and checkerboards.

// What blending a scaled layer works in, kept so that it allocates nothing once grown
// (LayerBuffers). Per column and row: the sampled pixel, its neighbor and the neighbor's weight
// (1/256); the columns' weights are `xw`.
pub type layer_buffers_t = struct {
    bool made
    vec<int> x0s
    vec<int> x1s
    vec<u32> xw
    vec<int> y0s
    vec<int> y1s
    vec<u32> yw
    // A row mixed vertically, and each column's pixel and neighbor from it.
    vec<u32> blended
    vec<u32> before
    vec<u32> after
}

fn layer_buffers_t.make(*self) {
    if self.made { return }
    self.made = true
    self.x0s = vec<int>.alloc(&ac.heap, 0, 0)
    self.x1s = vec<int>.alloc(&ac.heap, 0, 0)
    self.xw = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    self.y0s = vec<int>.alloc(&ac.heap, 0, 0)
    self.y1s = vec<int>.alloc(&ac.heap, 0, 0)
    self.yw = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    self.blended = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    self.before = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    self.after = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
}

fn layer_vec_u32_clear(ptr<vec<u32>> v) {
    (v as anyptr as ptr<vec_t>).length = 0
}

fn layer_vec_int_clear(ptr<vec<int>> v) {
    (v as anyptr as ptr<vec_t>).length = 0
}

// A row of `n` pixels, grown when shorter (row.clear(); row.resize(n, 0)).
fn layer_row(ptr<vec<u32>> v, int n) {
    if (*v).len() < n { *v = vec<u32>.alloc(&ac.heap, 0 as u32, n) }
}

// Per column or row of `n`: the sampled pixel, its neighbor and the neighbor's weight (1/256).
fn layer_samples(ptr<vec<int>> first, ptr<vec<int>> second, ptr<vec<u32>> weight, int n, f32 c, f32 scale) {
    layer_vec_int_clear(first)
    layer_vec_int_clear(second)
    layer_vec_u32_clear(weight)
    var top = (n - 1) as f32
    var i = 0
    for i < n {
        var s = c + ((i as f32) + 0.5 - c) / scale - 0.5
        if s < 0.0 { s = 0.0 }
        if s > top { s = top }
        var i0 = libc.floorf(s) as int
        var i1 = i0 + 1
        if i1 > n - 1 { i1 = n - 1 }
        (*first).push(i0)
        (*second).push(i1)
        (*weight).push(((s - (i0 as f32)) * 256.0) as u32)
        i += 1
    }
}

// Copies the pixels of `area` within the writable region into `out`, row by row, reusing its
// capacity; returns the area copied.
pub fn canvas_t.copy_into(*self, irect_t area_in, ptr<vec<u32>> out):irect_t {
    layer_vec_u32_clear(out)
    var all = irect_new(0, 0, self.width as i32, self.height as i32)
    var area = area_in.intersect(all).intersect(self.region)
    if !area.is_empty() {
        // What is owed there is written before it is read.
        if self.surface != null { self.surface.touch(area) }
        self.copy_append(area, out)
    }
    return area
}

// canvas_t.copy_append (frame_rounded.x) appends the pixels of `area` row by row.

// paste_rows: the rows of `area` to write, clipped to the canvas and the writable region; empty
// when `px_len` does not match `area`.
fn canvas_t.paste_clip(*self, irect_t area, int px_len):irect_t {
    var none = irect_new(0, 0, 0, 0)
    var w = area.width() as int
    var all = irect_new(0, 0, self.width as i32, self.height as i32)
    var clipped = area.intersect(all).intersect(self.region)
    if area.is_empty() || clipped.is_empty() || px_len != w * (area.height() as int) { return none }
    if self.surface != null { self.surface.touch(clipped) }
    return clipped
}

// Writes pixels copied by copy_into back to `area`, within the writable region.
pub fn canvas_t.paste(*self, irect_t area, ptr<u32> px, int px_len) {
    var clipped = self.paste_clip(area, px_len)
    if clipped.is_empty() { return }
    var w = area.width() as int
    var cw = clipped.width() as int
    var dx = (clipped.x0 - area.x0) as int
    if dx < 0 { dx = 0 }
    var y = clipped.y0
    for y < clipped.y1 {
        var dst = (y as int - self.top) * self.stride + clipped.x0 as int
        var src = ((y - area.y0) as int) * w + dx
        libc.memmove(canvas_px_ptr(self.px, dst) as anyptr, canvas_px_ptr(px, src) as anyptr, (cw * 4) as u64)
        y += 1
    }
}

// Like paste, moving each pixel toward `tint` (non-premultiplied 0xAARRGGBB) by its alpha, in the
// same pass.
pub fn canvas_t.paste_tinted(*self, irect_t area, ptr<u32> px, int px_len, u32 tint) {
    var a = (tint >> 24) * 256 / 255
    if a == 0 {
        self.paste(area, px, px_len)
        return
    }
    var clipped = self.paste_clip(area, px_len)
    if clipped.is_empty() { return }
    var w = area.width() as int
    var cw = clipped.width() as int
    var dx = (clipped.x0 - area.x0) as int
    if dx < 0 { dx = 0 }
    var y = clipped.y0
    for y < clipped.y1 {
        var dst = canvas_px_ptr(self.px, (y as int - self.top) * self.stride + clipped.x0 as int)
        var src = canvas_px_ptr(px, ((y - area.y0) as int) * w + dx)
        if self.alpha {
            wide_lerp_to_color_alpha(dst, cw, src, tint, a)
        } else {
            wide_lerp_to_color(dst, cw, src, tint, a)
        }
        y += 1
    }
}

fn layer_clamp_int(int v, int lo, int hi):int {
    if v < lo { return lo }
    if v > hi { return hi }
    return v
}

// Coverage (1/256) at the edge and corners of the scaled rectangle, from the distance of the
// pixel center.
fn layer_edge(f32 px, f32 py, f32 hw, f32 hh, f32 r, f32 opacity):u32 {
    var qx = px - (hw - r)
    var qy = py - (hh - r)
    var ox = qx
    if ox < 0.0 { ox = 0.0 }
    var oy = qy
    if oy < 0.0 { oy = 0.0 }
    var inside = qx
    if qy > inside { inside = qy }
    if inside > 0.0 { inside = 0.0 }
    var d = libc.hypotf(ox, oy) + inside - r
    var cover = 0.5 - d
    if cover < 0.0 { cover = 0.0 }
    if cover > 1.0 { cover = 1.0 }
    return libc.roundf(opacity * cover * 256.0) as u32
}

// Blends `layer` (pixels of `area`, row by row) over the canvas as a rounded rectangle.
//
// The rectangle has corner radius `radius` (physical pixels), is scaled by `scale` about its center
// and blended at `opacity` (0–1) in one pass, so a translucent card does not show its own borders.
// Pixels outside the scaled corners stay. Scaling samples bilinearly: each row is mixed vertically
// first, then sampled horizontally. Does nothing unless `area` lies within the canvas and `layer`
// matches it.
pub fn canvas_t.blend_layer(*self, irect_t area, ptr<u32> layer, int layer_len, f32 opacity_in, f32 scale_in, f32 radius, ptr<layer_buffers_t> buffers) {
    var all = irect_new(0, 0, self.width as i32, self.height as i32)
    var w = area.width() as int
    var h = area.height() as int
    var cut = area.intersect(all)
    if cut.x0 != area.x0 || cut.y0 != area.y0 || cut.x1 != area.x1 || cut.y1 != area.y1 || area.is_empty() || layer_len != w * h { return }
    if self.surface != null {
        var drawn = area.intersect(self.region)
        if !drawn.is_empty() { self.surface.touch(drawn) }
    }
    buffers.make()
    // Writable columns, relative to `area`.
    var lo = layer_clamp_int((self.region.x0 - area.x0) as int, 0, w)
    var hi = layer_clamp_int((self.region.x1 - area.x0) as int, lo, w)
    var opacity = opacity_in
    if opacity < 0.0 { opacity = 0.0 }
    if opacity > 1.0 { opacity = 1.0 }
    var scale = scale_in
    if scale < 0.01 { scale = 0.01 }
    var cx = (w as f32) / 2.0
    var cy = (h as f32) / 2.0
    // The scaled rectangle keeps its center.
    var hw = cx * scale
    var hh = cy * scale
    var r = radius * scale
    var d1 = scale - 1.0
    if d1 < 0.0 { d1 = -d1 }
    var scaled = d1 >= 0.0001
    // An unscaled layer reads its own rows and needs none of them.
    if scaled {
        layer_samples(&buffers.x0s, &buffers.x1s, &buffers.xw, w, cx, scale)
        layer_samples(&buffers.y0s, &buffers.y1s, &buffers.yw, h, cy, scale)
        layer_row(&buffers.blended, w)
        layer_row(&buffers.before, w)
        layer_row(&buffers.after, w)
    }
    var full = libc.roundf(opacity * 256.0) as u32
    var alpha = self.alpha
    var y = 0
    for y < h {
        var line = area.y0 + y as i32
        var py = (y as f32) + 0.5 - cy
        if py < 0.0 { py = -py }
        if line < self.region.y0 || line >= self.region.y1 || py > hh + 1.0 {
            y += 1
            continue
        }
        // Columns more than a pixel inside the edges and outside the corners.
        f32 half = 0.0
        if py >= hh - 1.0 {
            half = 0.0
        } else if py < hh - r - 1.0 {
            half = hw - 1.0
        } else {
            half = hw - r - 1.0
        }
        var in0 = w
        var in1 = w
        if half > 0.0 {
            var from = layer_clamp_int((libc.floorf(cx - half - 0.5) as int) + 1, 0, w)
            var to = layer_clamp_int(libc.ceilf(cx + half - 0.5) as int, 0, w)
            if to < from { to = from }
            in0 = from
            in1 = to
        }
        var m0 = layer_clamp_int(in0, lo, hi)
        var m1 = layer_clamp_int(in1, lo, hi)
        var source = canvas_px_ptr(layer, y * w)
        if scaled {
            var top = canvas_px_ptr(layer, buffers.y0s[y] * w)
            var bottom = canvas_px_ptr(layer, buffers.y1s[y] * w)
            if alpha {
                wide_lerp_rows_alpha(&buffers.blended[0], w, top, bottom, buffers.yw[y])
            } else {
                wide_lerp_rows(&buffers.blended[0], w, top, bottom, buffers.yw[y])
            }
            source = &buffers.blended[0]
        }
        var start = (line as int - self.top) * self.stride + area.x0 as int
        var row = canvas_px_ptr(self.px, start)
        if m1 > m0 {
            var middle = canvas_px_ptr(row, m0)
            if scaled {
                // Gather both neighbors first, so the blending loop reads contiguous memory.
                var k = 0
                for k < m1 - m0 {
                    buffers.before[k] = *canvas_px_ptr(source, buffers.x0s[m0 + k])
                    buffers.after[k] = *canvas_px_ptr(source, buffers.x1s[m0 + k])
                    k += 1
                }
                if alpha {
                    wide_lerp_pairs_onto_alpha(middle, m1 - m0, &buffers.before[0], &buffers.after[0], &buffers.xw[m0], full)
                } else {
                    wide_lerp_pairs_onto(middle, m1 - m0, &buffers.before[0], &buffers.after[0], &buffers.xw[m0], full)
                }
            } else if alpha {
                wide_lerp_onto_alpha(middle, m1 - m0, canvas_px_ptr(source, m0), full)
            } else {
                wide_lerp_onto(middle, m1 - m0, canvas_px_ptr(source, m0), full)
            }
        }
        // The edge columns: lo..m0 then m1..hi.
        var x = lo
        for x < hi {
            if x == m0 && m1 > m0 {
                x = m1
                continue
            }
            var px = (x as f32) + 0.5 - cx
            if px < 0.0 { px = -px }
            if px <= hw + 1.0 {
                var a = layer_edge(px, py, hw, hh, r, opacity)
                if a > 0 {
                    var s = *canvas_px_ptr(source, x)
                    if scaled {
                        var s0 = *canvas_px_ptr(source, buffers.x0s[x])
                        var s1 = *canvas_px_ptr(source, buffers.x1s[x])
                        if alpha { s = lerp_alpha(s0, s1, buffers.xw[x]) } else { s = lerp_pixel(s0, s1, buffers.xw[x]) }
                    }
                    var at = canvas_px_ptr(row, x)
                    if alpha { *at = lerp_alpha(*at, s, a) } else { *at = lerp_pixel(*at, s, a) }
                }
            }
            x += 1
        }
        y += 1
    }
}

// Fills `area` with a checkerboard of `cell`-pixel squares, `first` at the top left. Both colors
// must be opaque. Each row is filled in runs, square by square.
pub fn canvas_t.checker(*self, irect_t area, u64 cell_in, u32 first, u32 second, irect_t clip) {
    var v = self.visible(area, clip)
    if v.is_empty() { return }
    var cell = cell_in
    if cell < 1 as u64 { cell = 1 as u64 }
    var y = v.y0
    for y < v.y1 {
        var parity = ((y - area.y0) as u64) / cell
        var row = self.span(y, v.x0, v.x1)
        var x = v.x0
        for x < v.x1 {
            var offset = (x - area.x0) as u64
            var col = offset / cell
            var run = cell - offset % cell
            var left = (v.x1 - x) as u64
            if left < run { run = left }
            var end = x + (run as i32)
            var color = second
            if (col + parity) % (2 as u64) == 0 as u64 { color = first }
            canvas_fill_u32(canvas_px_ptr(row, (x - v.x0) as int), (end - x) as int, color)
            x = end
        }
        y += 1
    }
}
