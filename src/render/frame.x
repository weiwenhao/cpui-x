mod render

import libc
import allocator as ac
import cpui.src.font.{font_system_t, text_antialias_system, text_antialias_t}

// Port of cpui-render/src/draw/frame.rs (shape/fill subset).
// Fields are the same logical state: scale, logical bounds, physical limit,
// whole-pixel shift, opacity, background. Text is in frame_text.x and paths are in frame_path.x.

pub type frame_t = struct {
    canvas_t canvas
    // GlyphKey.dark of the text being drawn: its faded color is light ink (frame.rs is_light_ink).
    // Each text entry point sets it from its color before it makes a key (frame_t.ink).
    bool dark
    text_antialias_t antialias
    bool opaque
    f32 scale
    rect_t bounds
    irect_t limit
    i32 shift_x
    i32 shift_y
    f32 opacity
    u32 background
    bool has_wall
    wall_t wall
    bool has_toward
    color_t toward
    f32 toward_keep
    // Base rectangles already filled with the background (frame.rs Frame::based); see base.
    ptr<rect_color_t> based
    int based_len
    // Text state (frame.rs Frame::glyphs): the shared glyph cache the Renderer
    // owns; both coverage tables are text_color.x's. `has_glyphs` is false for a frame
    // made with frame_new; frame_text.x then draws nothing until a renderer
    // (render/renderer_software.x) attaches its cache.
    bool has_glyphs
    ptr<glyph_cache_t> glyphs
    // The fonts the text is shaped with (renderer.rs FontSystem, shared with the frame's glyph
    // cache in Rust): set before App::paint draws a custom area; null for a bare frame.
    ptr<font_system_t> fonts
    // Renderer-owned StrokeCache (cache.rs): null for a bare frame_new.
    bool has_strokes
    ptr<renderer_stroke_cache_t> strokes
    // Shadows the renderer keeps, may be null.
    ptr<shadow_rings_t> rings
    // Some queues glyphs for parallel blending (frame.rs Frame::pending), null draws them at once.
    ptr<frame_pending_t> pending
    // The renderer's reused buffers (frame.rs Frame::scratch); null for a bare frame_new, which
    // then shares g_frame_scratch (render/frame_scratch.x).
    ptr<frame_scratch_t> scratch
}

pub fn frame_new(ptr<u32> px, int px_len, int width, int height, int stride, f32 scale, rect_t bounds, u32 background):frame_t {
    var f = frame_t{}
    f.canvas = canvas_new_len(px, px_len, width, height, stride)
    f.antialias = text_antialias_system()
    f.opaque = false
    f.scale = scale
    f.bounds = bounds
    f.limit = irect_new(0, 0, width as i32, height as i32)
    f.opacity = 1.0
    f.background = background
    f.has_glyphs = false
    f.has_strokes = false
    return f
}

pub fn frame_t.bounds_rect(*self):rect_t { return self.bounds }
pub fn frame_t.scale_factor(*self):f32 { return self.scale }

pub fn frame_t.area(*self, rect_t rect):irect_t {
    return rect.to_pixels(self.scale).translate(self.shift_x, self.shift_y)
}

pub fn frame_t.clip(*self, rect_t clip):irect_t {
    if clip.w <= 0.0 || clip.h <= 0.0 { return irect_new(0, 0, 0, 0) }
    return clip.to_pixels_outer(self.scale).translate(self.shift_x, self.shift_y).intersect(self.limit)
}

pub fn frame_t.limit_rect(*self):rect_t {
    var l = self.limit.translate(-self.shift_x, -self.shift_y)
    var s = self.scale
    return rect_t{x: (l.x0 as f32) / s, y: (l.y0 as f32) / s, w: ((l.x1 - l.x0) as f32) / s, h: ((l.y1 - l.y0) as f32) / s}
}

pub fn frame_t.faded(*self, color_t color):color_t {
    var c = color
    if self.has_toward {
        var b = self.toward
        c.r = b.r + (color.r - b.r) * self.toward_keep
        c.g = b.g + (color.g - b.g) * self.toward_keep
        c.b = b.b + (color.b - b.b) * self.toward_keep
        c.a = color.a
    }
    return c.alpha(c.a * self.opacity)
}

// frame.rs draw_glyph_at_size / draw_run_glyph: the glyphs of text drawn in `color` take
// GlyphKey.dark from the faded color, which picks their coverage table.
pub fn frame_t.ink(*self, color_t color) {
    self.dark = text_is_light_ink(self.faded(color))
}

pub fn frame_t.pixel_opacity(*self):u32 {
    f32 fade = 1.0
    if self.has_toward { fade = self.toward_keep }
    return libc_roundf(self.opacity * fade * 255.0) as u32
}

pub fn frame_t.physical(*self, corners_t radius, ptr<f32> out) {
    canvas_f32_set(out, 0, radius.top_left * self.scale)
    canvas_f32_set(out, 1, radius.top_right * self.scale)
    canvas_f32_set(out, 2, radius.bottom_right * self.scale)
    canvas_f32_set(out, 3, radius.bottom_left * self.scale)
}

fn frame_tinted(frame_t self, color_t color):tinted_t {
    if self.has_wall && color.a >= 1.0 {
        return self.wall.tinted(color)
    }
    return tint_none()
}

// Fills a rectangle; as a surface, with the background image showing through.
pub fn frame_t.fill(*self, rect_t rect, corners_t radius, color_t color_in, bool has_clip, rect_t clip_rect, bool surface) {
    var color = (*self).faded(color_in)
    if rect.w <= 0.0 || rect.h <= 0.0 || color.a <= 0.0 { return }
    var area = (*self).area(rect)
    var clip = self.limit
    if has_clip { clip = (*self).clip(clip_rect) }
    var tint = tint_none()
    if surface { tint = frame_tinted(*self, color) }
    if tint.used { self.settle(area.intersect(clip)) }
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    (*self).physical(radius, &radii[0])
    if self.pending != null && !tint.used {
        var whole = covered_none()
        self.pending.push_shape(&self.canvas, area, &radii[0], color.argb(), clip, &whole)
    } else if radius.max() > 0.0 {
        self.canvas.rounded_rect(area, &radii[0], color.argb(), clip, covered_none(), tint)
    } else {
        self.canvas.rect(area, color.argb(), clip, covered_none(), tint)
    }
}

// Every row of `area`, physical pixels, becomes the opaque pixels at `row`, as wide as it: columns drawn beside each other
// at once. False, with nothing drawn, when it is too narrow for that.
pub fn frame_t.spread(*self, irect_t area, ptr<u32> row, rect_t clip_rect):bool {
    var v = self.canvas.seen(area, (*self).clip(clip_rect))
    if v.is_empty() { return true }
    if v.width() < 4 { return false }
    self.settle(v)
    if self.canvas.surface != null { self.canvas.surface.cover(v) }
    var from = canvas_px_ptr(row, (v.x0 - area.x0) as int) as anyptr
    copy_rows(self.canvas.span(v.y0, v.x0, v.x1) as anyptr, from, v.width() * 4, v.height(), self.canvas.stride * 4, 0)
    return true
}

pub fn frame_t.rect(*self, rect_t rect, color_t color) {
    self.fill(rect, corners_t{}, color, false, rect_t{}, false)
}

pub fn frame_t.rounded(*self, rect_t rect, f32 radius, color_t color) {
    self.fill(rect, corners_all(radius), color, false, rect_t{}, false)
}

pub fn frame_t.rounded_corners(*self, rect_t rect, corners_t radius, color_t color) {
    self.fill(rect, radius, color, false, rect_t{}, false)
}

pub fn frame_t.rect_clipped(*self, rect_t rect, corners_t radius, color_t color, rect_t clip) {
    self.fill(rect, radius, color, true, clip, false)
}

pub fn frame_t.surface(*self, rect_t rect, color_t color) {
    self.fill(rect, corners_t{}, color, false, rect_t{}, true)
}

pub fn frame_t.surface_clipped(*self, rect_t rect, corners_t radius, color_t color, rect_t clip) {
    self.fill(rect, radius, color, true, clip, true)
}

pub fn frame_t.covered(*self, rect_t rect, corners_t radius):covered_t {
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    self.physical(radius, &radii[0])
    return covered_new(self.area(rect), &radii[0])
}

pub fn frame_t.rect_except(*self, rect_t rect, corners_t radius, color_t color_in, covered_t covered) {
    var color = (*self).faded(color_in)
    if rect.w <= 0.0 || rect.h <= 0.0 || color.a <= 0.0 { return }
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    (*self).physical(radius, &radii[0])
    if self.pending != null {
        var beside = covered_some(covered)
        self.pending.push_shape(&self.canvas, (*self).area(rect), &radii[0], color.argb(), self.limit, &beside)
        return
    }
    self.canvas.rounded_rect((*self).area(rect), &radii[0], color.argb(), self.limit, covered_some(covered), tint_none())
}

fn frame_t.trim_corners(*self, rect_t rect, corners_t radius, color_t color_in, bool surface) {
    var color = (*self).faded(color_in)
    if rect.w <= 0.0 || rect.h <= 0.0 || color.a <= 0.0 { return }
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    (*self).physical(radius, &radii[0])
    var tint = tint_none()
    if surface { tint = frame_tinted(*self, color) }
    if self.pending != null && !tint.used {
        self.pending.push_corners(&self.canvas, (*self).area(rect), &radii[0], color.argb(), self.limit)
        return
    }
    self.settle((*self).area(rect).intersect(self.limit))
    self.canvas.round_corners((*self).area(rect), &radii[0], color.argb(), self.limit, tint)
}

pub fn frame_t.round_corners(*self, rect_t rect, corners_t radius, color_t color) {
    self.trim_corners(rect, radius, color, false)
}

pub fn frame_t.round_surface_corners(*self, rect_t rect, corners_t radius, color_t color) {
    self.trim_corners(rect, radius, color, true)
}

pub fn frame_t.shadow(*self, rect_t rect, corners_t radius, f32 blur, f32 offset, color_t color_in, covered_opt_t covered) {
    var color = (*self).faded(color_in)
    if color.a <= 0.0 { return }
    var area = (*self).area(rect_t{x: rect.x, y: rect.y + offset, w: rect.w, h: rect.h})
    var clip = self.limit
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    (*self).physical(radius, &radii[0])
    if self.draw_kept_shadow(area, &radii[0], blur * self.scale, color.argb(), clip, &covered) { return }
    if self.pending != null {
        self.pending.push_falloff(&self.canvas, area, &radii[0], blur * self.scale, color.argb(), clip, &covered)
        return
    }
    self.canvas.shadow(area, &radii[0], blur * self.scale, color.argb(), clip, covered)
}

pub type frame_base_rect_t = struct {
    rect_t rect
    color_t color
}

// Frame::base: fills `rects` (logical, opaque) as surfaces. Declared beforehand with
// renderer_t.base_next_frame, they were filled together with the background and this returns at
// once. A differing declaration refills the background first; the image is the same either way.
pub fn frame_t.base(*self, ptr<frame_base_rect_t> rects, int count) {
    var scale = self.scale
    var painted = self.based_len == count
    var i = 0
    for painted && i < count {
        var item = *((rects as anyptr as int + i * @sizeof(frame_base_rect_t)) as anyptr as ptr<frame_base_rect_t>)
        var done = *((self.based as anyptr as int + i * @sizeof(rect_color_t)) as anyptr as ptr<rect_color_t>)
        var area = item.rect.to_pixels(scale)
        if area.x0 != done.area.x0 || area.y0 != done.area.y0 || area.x1 != done.area.x1 || area.y1 != done.area.y1 || item.color.argb() != done.color {
            painted = false
        }
        i += 1
    }
    if painted { return }
    self.flush()
    if self.based_len > 0 {
        var all = irect_new(0, 0, self.canvas.width as i32, self.canvas.height as i32)
        if self.canvas.alpha {
            // No background to fill: the canvas clears, and the opaque rects follow.
            self.canvas.clear(all)
        } else {
            var background = self.background | 0xff000000
            var tint = tint_none()
            if self.has_wall { tint = self.wall.tinted(color_hex(background & 0x00ffffff)) }
            self.canvas.rect(all, background, all, covered_none(), tint)
        }
    }
    i = 0
    for i < count {
        var item = *((rects as anyptr as int + i * @sizeof(frame_base_rect_t)) as anyptr as ptr<frame_base_rect_t>)
        self.surface(item.rect, item.color)
        i += 1
    }
}

fn frame_px_clamp(f32 v):i32 {
    if v > 1000000000.0 { return 1000000000 }
    if v < -1000000000.0 { return -1000000000 }
    return v as i32
}

pub fn frame_t.polygon(*self, ptr<f32> points, int point_count, color_t color_in, rect_t clip_rect) {
    var color = (*self).faded(color_in)
    if color.a <= 0.0 { return }
    var s = self.scale
    var clip = (*self).clip(clip_rect)
    // Scratch::points and Scratch::cover, reused from call to call.
    var sc = self.scratch_of()
    if !sc.has_polygon {
        sc.points = vec<f32>.alloc(&ac.heap, 0.0, 0)
        sc.cover = vec<f32>.alloc(&ac.heap, 0.0, 0)
        sc.has_polygon = true
    }
    var scaled = &sc.points
    vector_vec_empty(scaled as anyptr)
    var i = 0
    for i < point_count {
        scaled.push(canvas_f32_at(points, i * 2) * s)
        scaled.push(canvas_f32_at(points, i * 2 + 1) * s)
        i += 1
    }
    // Only glyphs under the polygon, not under all of the clip, are drawn before it.
    f32 x0 = 3.4028235e38
    f32 y0 = 3.4028235e38
    f32 x1 = -3.4028235e38
    f32 y1 = -3.4028235e38
    i = 0
    for i < point_count {
        var x = (*scaled)[i * 2]
        var y = (*scaled)[i * 2 + 1]
        if x < x0 { x0 = x }
        if y < y0 { y0 = y }
        if x > x1 { x1 = x }
        if y > y1 { y1 = y }
        i += 1
    }
    var area = irect_t{x0: frame_px_clamp(libc.floorf(x0)), y0: frame_px_clamp(libc.floorf(y0)), x1: frame_px_clamp(libc.ceilf(x1)), y1: frame_px_clamp(libc.ceilf(y1))}
    self.settle(area.translate(self.shift_x, self.shift_y).intersect(clip))
    // canvas_t.polygon zeroes the columns it uses.
    var cover = &sc.cover
    var cols = clip.width()
    for cover.len() < cols {
        cover.push(0.0)
    }
    if point_count >= 3 && cols > 0 {
        self.canvas.polygon(&(*scaled)[0], point_count, self.shift_x, self.shift_y, color.argb(), clip, &(*cover)[0])
    }
}

pub fn frame_t.fill_gradient(*self, rect_t rect, corners_t radius, gradient_shape_t shape, ptr<color_stop_t> stops, int stop_count, rect_t clip_rect) {
    if rect.w <= 0.0 || rect.h <= 0.0 { return }
    var ramp = self.ramp_of(stops, stop_count)
    if ramp.clear { return }
    var area = (*self).area(rect)
    var clip = (*self).clip(clip_rect)
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    (*self).physical(radius, &radii[0])
    var s = self.scale
    var exact = rect_t{x: rect.x * s, y: rect.y * s, w: rect.w * s, h: rect.h * s}
    var layout = gradient_layout_new(shape, exact)
    var shade = shade_new(ramp, layout, self.shift_x, self.shift_y, area.x0, area.y0)
    if self.pending != null {
        self.pending.push_shade(&self.canvas, area, &radii[0], shade, clip)
        return
    }
    self.canvas.shade_rect(area, &radii[0], shade, clip)
}

pub fn frame_t.pixels(*self, f32 x, f32 y, int width, int height, anyptr rgba, int rgba_len, rect_t clip_rect) {
    var opacity = (*self).pixel_opacity()
    if opacity == 0 || rgba_len < width * height * 4 { return }
    var area = irect_new(pixel_round(x * self.scale) + self.shift_x, pixel_round(y * self.scale) + self.shift_y, width as i32, height as i32)
    var clip = (*self).clip(clip_rect)
    self.settle(area.intersect(clip))
    self.canvas.rgba(area, rgba, opacity, clip)
}

pub fn frame_t.pixels_scaled(*self, rect_t rect, int width, int height, anyptr rgba, int rgba_len, rect_t clip_rect) {
    var opacity = (*self).pixel_opacity()
    if opacity == 0 || rgba_len < width * height * 4 { return }
    var area = (*self).area(rect)
    var clip = (*self).clip(clip_rect)
    self.settle(area.intersect(clip))
    self.canvas.rgba_scaled(area, width, height, rgba, opacity, clip)
}

// pixels_scaled of pixels that stay where they are until the frame is drawn.
pub fn frame_t.pixels_kept(*self, rect_t rect, int width, int height, anyptr rgba, int rgba_len, rect_t clip_rect) {
    if self.pending == null {
        self.pixels_scaled(rect, width, height, rgba, rgba_len, clip_rect)
        return
    }
    var opacity = (*self).pixel_opacity()
    if opacity == 0 || rgba_len < width * height * 4 { return }
    self.pending.push_image(&self.canvas, (*self).area(rect), width, height, rgba, opacity, (*self).clip(clip_rect))
}

// Frame::within: runs `paint` with drawing limited to `clip`, whatever clip each call passes.
// Calls nest, and an inner clip never exceeds the outer one.
pub fn frame_t.within(*self, rect_t clip, fn(ptr<frame_t>):void paint) {
    var outer = self.within_begin(clip)
    paint(self)
    self.limit = outer
}

// Frame::within before `paint`: limits drawing to `clip` and returns the limit to put back after it.
pub fn frame_t.within_begin(*self, rect_t clip):irect_t {
    var outer = self.limit
    self.limit = self.clip(clip)
    return outer
}

// Frame::within_damage: runs `paint` with drawing limited to `clip`, only if that reaches what
// is being redrawn: a partial redraw draws each changed part in turn.
pub fn frame_t.within_damage(*self, rect_t clip, fn(ptr<frame_t>):void paint) {
    var outer = self.within_begin(clip)
    if !self.limit.intersect(self.canvas.region).is_empty() { paint(self) }
    self.limit = outer
}

// Frame::shifted: runs `paint` with what it draws moved by whole physical pixels and limited to
// the physical pixels x0..x1, y0..y1 of the frame.
pub fn frame_t.shifted(*self, i32 shift_x, i32 shift_y, irect_t clip, fn(ptr<frame_t>):void paint) {
    var limit = self.limit
    var sx = self.shift_x
    var sy = self.shift_y
    self.limit = self.limit.intersect(clip)
    self.shift_x = sx + shift_x
    self.shift_y = sy + shift_y
    paint(self)
    self.limit = limit
    self.shift_x = sx
    self.shift_y = sy
}

// Frame::transformed: runs `paint` at `scale` physical pixels per local logical pixel, moved by
// whole physical pixels and limited to the physical pixels of `clip`.
pub fn frame_t.transformed(*self, f32 scale, i32 shift_x, i32 shift_y, irect_t clip, fn(ptr<frame_t>):void paint) {
    var outer_scale = self.scale
    var bounds = self.bounds
    var limit = self.limit
    var sx = self.shift_x
    var sy = self.shift_y
    self.limit = self.limit.intersect(clip)
    self.scale = scale
    self.shift_x = sx + shift_x
    self.shift_y = sy + shift_y
    self.bounds = rect_new(-(self.shift_x as f32) / scale, -(self.shift_y as f32) / scale, (self.canvas.width as f32) / scale, (self.canvas.height as f32) / scale)
    paint(self)
    self.scale = outer_scale
    self.bounds = bounds
    self.limit = limit
    self.shift_x = sx
    self.shift_y = sy
}

// Frame::within_rounded: runs `paint` clipped to the rounded rectangle `rect` (moved by `shift`
// whole physical pixels) with corner `radius` (logical pixels), within `clip` (physical pixels).
pub fn frame_t.within_rounded(*self, rect_t rect, corners_t radius, i32 shift_x, i32 shift_y, irect_t clip, fn(ptr<frame_t>):void paint) {
    var saved = self.within_rounded_begin(rect, radius, shift_x, shift_y, clip)
    paint(self)
    self.within_rounded_end(&saved)
}

fn libc_roundf(f32 v):f32 { return libc.roundf(v) }
