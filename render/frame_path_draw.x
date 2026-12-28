mod render

import libc
import allocator as ac

// Port of cpui-render/src/draw/frame.rs Frame::draw_path, draw_path_gradient, raster_path, raster and
// fill_path_gradient, and of vector.rs PathList::draw: a path's verbs and points (Path::data, here a
// pointer and a count each) painted moved by an offset in logical pixels, solid or with a gradient.
//
// zeno transforms each point as (x * s + y * 0) + offset * s before it adds the mask offset; the
// device points below are made the same way, so the rasterizer sees the same coordinates.

// Ink: what coverage is drawn with (draw/canvas.rs Ink::Color or Ink::Shade).
pub type path_ink_t = struct {
    bool shaded
    u32 color
    shade_t shade
}

// The points of `points` (logical) under zeno's Transform(s, 0, 0, s, ox * s, oy * s), with `verbs`,
// written into `dev`, emptied first.
fn frame_path_device(ptr<path_t> dev, ptr<vpoint_t> points, int point_count, ptr<u8> verbs, int verb_count, f32 s, f32 ox, f32 oy) {
    dev.clear()
    var dx = ox * s
    var dy = oy * s
    var i = 0
    for i < verb_count {
        dev.verbs.push(vector_verb_at(verbs, i))
        i += 1
    }
    i = 0
    for i < point_count {
        var p = vector_point_at(points, i)
        dev.points.push(vpoint_new(p.x * s + dx, p.y * s + dy))
        i += 1
    }
}

// Frame::draw_path: paints the path moved by (ox, oy) logical pixels in `color`.
pub fn frame_t.draw_path(*self, ptr<vpoint_t> points, int point_count, ptr<u8> verbs, int verb_count, f32 ox, f32 oy, paint_t paint, color_t color_in, rect_t clip) {
    var color = (*self).faded(color_in)
    if color.a > 0.0 {
        var ink = path_ink_t{color: color.argb()}
        (*self).raster_path(points, point_count, verbs, verb_count, ox, oy, paint, &ink, clip)
    }
}

// Frame::draw_path_gradient: paints the path moved by (ox, oy) with a gradient of `stops` laid out
// over `area`, moved too, as `shape`.
pub fn frame_t.draw_path_gradient(*self, ptr<vpoint_t> points, int point_count, ptr<u8> verbs, int verb_count, f32 ox, f32 oy, paint_t paint, gradient_shape_t shape, ptr<color_stop_t> stops, int stop_count, rect_t area_in, rect_t clip) {
    var area = rect_t{x: area_in.x + ox, y: area_in.y + oy, w: area_in.w, h: area_in.h}
    var ramp = self.ramp_of(stops, stop_count)
    if ramp.clear { return }
    // Frame::shade: the ramp laid out over `area`, unshifted and unrounded.
    var px = (*self).area(area)
    var s = self.scale
    var exact = rect_t{x: area.x * s, y: area.y * s, w: area.w * s, h: area.h * s}
    var ink = path_ink_t{shaded: true, shade: shade_new(ramp, gradient_layout_new(shape, exact), self.shift_x, self.shift_y, px.x0, px.y0)}
    (*self).raster_path(points, point_count, verbs, verb_count, ox, oy, paint, &ink, clip)
}

// Frame::fill_path_gradient: fills `path` (logical pixels) using `rule` with a gradient of `stops`
// laid out over `area` as `shape`, inside `clip`.
pub fn frame_t.fill_path_gradient(*self, path_t path, int rule, gradient_shape_t shape, ptr<color_stop_t> stops, int stop_count, rect_t area, rect_t clip) {
    if path.verbs.len() == 0 { return }
    var points = null as anyptr as ptr<vpoint_t>
    if path.points.len() > 0 { points = &path.points[0] }
    (*self).draw_path_gradient(points, path.points.len(), &path.verbs[0], path.verbs.len(), 0.0, 0.0, paint_fill(rule), shape, stops, stop_count, area, clip)
}

// Frame::raster_path: a stroke too thin draws nothing; a stroked subpath no more than a dot across is
// drawn as its caps (vector.rs with_dots).
pub fn frame_t.raster_path(*self, ptr<vpoint_t> points, int point_count, ptr<u8> verbs, int verb_count, f32 ox, f32 oy, paint_t paint, ptr<path_ink_t> ink, rect_t clip) {
    if paint.kind == PAINT_STROKE {
        var width = paint.stroke.stroke_width
        if width != width || width <= 0.0 { return }
    }
    var s = self.scale
    var dotted = false
    var sc = self.scratch_of()
    var vs = &sc.vector
    if paint.kind == PAINT_STROKE && verb_count > 0 {
        dotted = vector_with_dots(points, point_count, verbs, verb_count, s, &vs.dot_verbs, &vs.dot_points)
    }
    if dotted {
        var dot_verbs = vs.dot_verbs
        var dot_points = vs.dot_points
        var dp = null as anyptr as ptr<vpoint_t>
        if dot_points.len() > 0 { dp = &dot_points[0] }
        (*self).path_raster(dp, dot_points.len(), &dot_verbs[0], dot_verbs.len(), ox, oy, paint, ink, clip)
    } else {
        (*self).path_raster(points, point_count, verbs, verb_count, ox, oy, paint, ink, clip)
    }
}

// Frame::raster: the path's exact bounds under its style and transform, the part of them visible in
// `clip`, rasterized there and composited with `ink`.
fn frame_t.path_raster(*self, ptr<vpoint_t> points, int point_count, ptr<u8> verbs, int verb_count, f32 ox, f32 oy, paint_t paint, ptr<path_ink_t> ink, rect_t clip) {
    // vector.rs raster_bounds: no verbs, no bounds.
    if verb_count <= 0 { return }
    var s = self.scale
    var clip_px = (*self).clip(clip)
    // The device path, dashes, outline, mask and rasterizer are the scratch's (vector.rs raster).
    var sc = self.scratch_of()
    var vs = &sc.vector
    frame_path_device(&vs.device, points, point_count, verbs, verb_count, s, ox, oy)
    var shape = vs.device
    var fill = ZENO_FILL_NON_ZERO
    if paint.kind == PAINT_FILL {
        if paint.fill_rule == FILL_RULE_EVEN_ODD { fill = ZENO_FILL_EVEN_ODD }
    } else {
        // StrokeStyle::to_zeno: width and dashes scaled; dashing only up to MAX_DASHES, measured
        // along the path's own points.
        var style = paint.stroke
        var dashes = null as anyptr as ptr<f32>
        var dash_count = 0
        var dash_offset = 0.0 as f32
        if style.dash_count > 0 && point_count > 0 {
            if style.dash_plan(s, points, point_count, &vs.dashes) {
                var scaled_dashes = vs.dashes
                dashes = &scaled_dashes[0]
                dash_count = scaled_dashes.len()
                dash_offset = style.dash_offset * s
            }
        }
        zeno_stroke_outline_with(&vs.stroke, shape, style.stroke_width * s, style.cap_kind, style.join_kind, style.miter, dashes, dash_count, dash_offset, &vs.outline)
        shape = vs.outline
    }
    [f32; 4] b = [0.0 as f32, 0.0, 0.0, 0.0]
    var ok = frame_path_points_bounds(shape, &b[0]) && frame_path_bounds_near(&b[0])
    if ok {
        var bounds = frame_path_area_of_bounds(b[0], b[1], b[2], b[3], 0 as i32, 0 as i32)
        if !bounds.is_empty() {
            var visible = irect_t{}
            if self.pending != null && !ink.shaded {
                visible = (*self).canvas.seen(bounds.translate(self.shift_x, self.shift_y), clip_px)
            } else {
                visible = (*self).canvas.visible(bounds.translate(self.shift_x, self.shift_y), clip_px)
            }
            if !visible.is_empty() {
                if self.pending != null && !ink.shaded {
                    self.pending.push_path(&self.canvas, &shape, fill, (self.shift_x - visible.x0) as f32, (self.shift_y - visible.y0) as f32, ink.color, visible)
                    return
                }
                self.settle(visible)
                frame_path_rasterize(&self.canvas, shape, fill, self.shift_x, self.shift_y, ink, visible, vs)
            }
        }
    }
}

// vector.rs rasterize_to_canvas: `path` (device pixels) into the scratch mask for `area`, moved by
// the frame's shift, composited with `ink`. A plain color needs no mask. The mask grows when too small and is cleared as
// far as it is used.
fn frame_path_rasterize(ptr<canvas_t> canvas, path_t path, int fill, i32 shift_x, i32 shift_y, ptr<path_ink_t> ink, irect_t area, ptr<vector_scratch_t> vs) {
    var w = area.width()
    var h = area.height()
    var len = w * h
    if len == 0 { return }
    if !ink.shaded {
        path_rows_draw(canvas, path, fill, (shift_x - area.x0) as f32, (shift_y - area.y0) as f32, ink.color, area, vs)
        return
    }
    if vs.mask.len() < len {
        vs.mask.deinit()
        vs.mask = vec<u8>.alloc(&ac.heap, 0 as u8, len)
    }
    var mask = vs.mask
    libc.memset(&mask[0] as anyptr, 0, len as u64)
    var tx = (shift_x - area.x0) as f32
    var ty = (shift_y - area.y0) as f32
    zeno_fill_path_mask_with(&vs.raster, path, 1.0 as f32, tx, ty, w, h, fill, &mask[0], false)
    if ink.shaded {
        canvas.shade_coverage(area, &mask[0] as anyptr, ink.shade, area)
    } else {
        canvas.coverage(area, &mask[0] as anyptr, ink.color, area)
    }
}

// PathList::draw: draws path `index` moved by (ox, oy) logical pixels.
pub fn path_list_t.draw(*self, u32 index, ptr<frame_t> frame, f32 ox, f32 oy, rect_t clip) {
    var at = index as int
    if at < 0 || at >= self.ops.len() { return }
    var verb_start = 0
    var point_start = 0
    var dash_start = 0
    if at > 0 {
        var before = self.ops[at - 1]
        verb_start = before.verb_end as int
        point_start = before.point_end as int
        dash_start = before.dash_end as int
    }
    var op = self.ops[at]
    var verb_count = op.verb_end as int - verb_start
    var point_count = op.point_end as int - point_start
    if verb_count <= 0 { return }
    var paint = op.paint
    if paint.kind == PAINT_STROKE {
        var dash_count = op.dash_end as int - dash_start
        var dashes = null as anyptr as ptr<f32>
        if dash_count > 0 { dashes = &self.dashes[dash_start] }
        paint.stroke = paint.stroke.dash(dashes, dash_count, paint.stroke.dash_offset)
    }
    var points = null as anyptr as ptr<vpoint_t>
    if point_count > 0 { points = &self.points[point_start] }
    var verbs = &self.verbs[verb_start]
    if op.tone.kind == TONE_SOLID {
        frame.draw_path(points, point_count, verbs, verb_count, ox, oy, paint, op.tone.color, clip)
    } else {
        var stop_count = op.tone.to_stop - op.tone.from_stop
        var stops = null as anyptr as ptr<color_stop_t>
        if stop_count > 0 { stops = &self.stops[op.tone.from_stop] }
        frame.draw_path_gradient(points, point_count, verbs, verb_count, ox, oy, paint, op.tone.shape, stops, stop_count, op.tone.area, clip)
    }
}
