mod render

import libc
import allocator as ac

// Port of cpui-render/src/draw/frame/effects.rs: fades, captured pixels for transitions and
// checkerboards; and Frame::with_opacity (frame.rs).

// Capture: pixels copied from a frame with Frame::capture, for Frame::restore and Frame::blend.
// Physical pixels at the frame's scale: a frame at another scale ignores it.
pub type capture_t = struct {
    irect_t area
    vec<u32> px
    f32 scale
    bool made
}

pub fn capture_new():capture_t {
    return capture_t{area: irect_new(0, 0, 0, 0), px: vec<u32>.alloc(&ac.heap, 0 as u32, 0), scale: 0.0, made: true}
}

// Capture::covers: whether this holds exactly `rect` at `scale`, as a frame captures it.
pub fn capture_t.covers(self, rect_t rect, f32 scale):bool {
    var a = rect.to_pixels(scale)
    return self.scale == scale && self.area.x0 == a.x0 && self.area.y0 == a.y0 && self.area.x1 == a.x1 && self.area.y1 == a.y1
}

// Frame::with_opacity: draws `paint` at `opacity` (0–1) times the current opacity.
pub fn frame_t.with_opacity(*self, f32 opacity, fn(ptr<frame_t>):void paint) {
    var outer = self.opacity
    var o = opacity
    if o < 0.0 { o = 0.0 }
    if o > 1.0 { o = 1.0 }
    self.opacity = outer * o
    paint(self)
    self.opacity = outer
}

// Frame::with_fade: draws `paint` with every color moved toward `backdrop`, keeping `amount` of
// its own, so overlapping shapes stay opaque. With a wallpaper it is with_opacity.
pub fn frame_t.with_fade(*self, color_t backdrop, f32 amount, fn(ptr<frame_t>):void paint) {
    if amount >= 1.0 {
        paint(self)
        return
    }
    if self.has_wall {
        self.with_opacity(amount, paint)
        return
    }
    var had = self.has_toward
    var was = self.toward
    var kept = self.toward_keep
    var k = amount
    if k < 0.0 { k = 0.0 }
    if k > 1.0 { k = 1.0 }
    self.has_toward = true
    self.toward = backdrop
    self.toward_keep = k
    paint(self)
    self.has_toward = had
    self.toward = was
    self.toward_keep = kept
}

// Frame::capture: copies the pixels under `rect` so far.
pub fn frame_t.capture(*self, rect_t rect):capture_t {
    var capture = capture_new()
    self.capture_into(rect, &capture)
    return capture
}

// Frame::capture_into: capture into `capture`, reusing its memory.
pub fn frame_t.capture_into(*self, rect_t rect, ptr<capture_t> capture) {
    self.flush()
    if !capture.made { *capture = capture_new() }
    capture.area = self.canvas.copy_into(self.area(rect), &capture.px)
    capture.scale = self.scale
}

// Frame::restore: writes `capture` back where it was taken, moved toward `tint` by its alpha.
pub fn frame_t.restore(*self, ptr<capture_t> capture, color_t tint_in) {
    if capture.scale != self.scale { return }
    var tint = (*self).faded(tint_in)
    self.settle(capture.area)
    var px = 0 as anyptr as ptr<u32>
    if capture.px.len() > 0 { px = &capture.px[0] }
    self.canvas.paste_tinted(capture.area, px, capture.px.len(), tint.argb())
}

// Frame::blend: draws `capture` back as a card with corner `radius`, at `opacity` and `scale`
// about its center.
pub fn frame_t.blend(*self, ptr<capture_t> capture, f32 radius, f32 opacity, f32 scale) {
    if capture.scale != self.scale { return }
    var r = radius * self.scale
    self.settle(capture.area)
    var sc = self.scratch_of()
    var px = 0 as anyptr as ptr<u32>
    if capture.px.len() > 0 { px = &capture.px[0] }
    self.canvas.blend_layer(capture.area, px, capture.px.len(), opacity, scale, r, &sc.layer)
}

// Frame::checker: a checkerboard of `cell`-wide squares over `rect`, `first` at its top left,
// within `clip`.
pub fn frame_t.checker(*self, rect_t rect, f32 cell, color_t first, color_t second, rect_t clip) {
    var solid = self.opacity >= 1.0 && !self.has_toward
    if solid && first.a >= 1.0 && second.a >= 1.0 {
        var area = (*self).area(rect)
        var c = libc.roundf(cell * self.scale)
        // `as usize` saturates: NaN and negatives are 0, then at least 1; very large stay large.
        if !(c >= 1.0) { c = 1.0 }
        var cells = 18446744073709551615 as u64
        if c < 18446744073709551615.0 { cells = c as u64 }
        var cl = (*self).clip(clip)
        self.settle(area.intersect(cl))
        self.canvas.checker(area, cells, first.argb(), second.argb(), cl)
        return
    }
    var seen = rect.intersect(clip).intersect((*self).limit_rect())
    if seen.w <= 0.0 || seen.h <= 0.0 { return }
    // As wide as a pixel at least, as on the opaque path: smaller squares blend into one color and
    // come in any number. f32::max ignores NaN.
    var c = cell
    var least = 1.0 / self.scale
    if !(c >= least) { c = least }
    self.rect_clipped(rect, corners_t{}, second, clip)
    // Rows and columns of the squares meeting `seen`, at least the one it starts in; `first`
    // where their sum is even.
    var cols = frame_checker_span(seen.x - rect.x, seen.right() - rect.x, c)
    var rows = frame_checker_span(seen.y - rect.y, seen.bottom() - rect.y, c)
    var row = rows[0]
    for row < rows[1] {
        var col = cols[0] + (cols[0] + row) % (2 as u64)
        for col < cols[1] {
            var x = rect.x + (col as f32) * c
            var square = rect_new(x, rect.y + (row as f32) * c, c, c)
            self.rect_clipped(square.intersect(rect), corners_t{}, first, clip)
            col += 2 as u64
        }
        row += 1 as u64
    }
}

// `as usize` of a float: saturating, NaN to 0.
fn frame_usize(f32 v):u64 {
    if !(v > 0.0) { return 0 as u64 }
    if v >= 18446744073709551615.0 { return 18446744073709551615 as u64 }
    return v as u64
}

fn frame_checker_span(f32 from, f32 to, f32 cell):(u64, u64) {
    var start = frame_usize(libc.floorf(from / cell))
    var end = frame_usize(libc.ceilf(to / cell))
    if end < start + 1 as u64 { end = start + 1 as u64 }
    return (start, end)
}

// Not in cpui: what is drawn so far in `rect` turns, color and alpha alike, into `into`, with `from` of itself left at the top of
// `rect` and `to` at its bottom, each row of pixels by what lies between at its middle. In a window with a clear background it
// dissolves into what is behind the window when `into` is clear, as under a mask that is a gradient.
pub fn frame_t.dissolve(*self, rect_t rect, f32 from, f32 to, color_t into, rect_t clip) {
    var area = self.area(rect)
    var v = area.intersect(self.clip(clip))
    if v.is_empty() { return }
    if self.pending != null {
        self.pending.push_fade(&self.canvas, area, from, to, into.argb(), v)
        return
    }
    self.canvas.dissolve(area, from, to, into.argb(), v)
}

pub fn canvas_t.dissolve(*self, irect_t area, f32 from, f32 to, u32 into, irect_t clip) {
    var v = self.visible(area, clip)
    if v.is_empty() { return }
    var h = area.height() as f32
    var c = mix_pixel_alpha(0, into, into >> 24)
    for var y = v.y0; y < v.y1; y += 1 {
        var kept = from + (to - from) * (((y - area.y0) as f32 + 0.5) / h)
        if kept < 0.0 { kept = 0.0 }
        if kept > 1.0 { kept = 1.0 }
        var m = libc.roundf(kept * 255.0) as u32
        if m == 0 {
            canvas_fill_u32(self.span(y, v.x0, v.x1), v.width(), c)
        } else if m < 255 && c == 0 {
            fade_row(self.span(y, v.x0, v.x1) as anyptr, v.width(), m)
        } else if m < 255 {
            var row = self.span(y, v.x0, v.x1) as anyptr as int
            for var i = 0; i < v.width() as int; i += 1 {
                var p = (row + i * 4) as anyptr as ptr<u32>
                *p = mix_premul(*p, c, 255 - m)
            }
        }
    }
}
