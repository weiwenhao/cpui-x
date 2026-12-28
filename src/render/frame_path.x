mod render

import libc
import allocator as ac

// Coverage rasterizers for Frame::stroke, Frame::fill_path and
// Frame::stroke_path (cpui-render/src/draw/frame.rs + vector.rs).
//
// CPUI rasterizes paths with zeno 0.3.3. Both sides are ported:
//   * render/zeno_raster.x: analytic fill (fixed-point scanline cell
//     accumulation, NonZero/EvenOdd, zeno quad/cubic subdivision) for
//     Frame::fill_path;
//   * render/zeno_stroke.x: zeno segment simplification, Stroker
//     offsets/joins/caps/miter/dashes and stroke outline, rasterized with
//     the same zeno fill. Frame::stroke draws each Stroke shape separately
//     with round_stroke and combines per-pixel max coverage (CPUI
//     stroke_coverage); Frame::stroke uses Renderer's StrokeCache when the
//     mask is at most STROKE_CACHE_MAX_PIXELS (render/renderer_stroke.x).
// Bounds use zeno's BoundsBuilder rule (control-point hull of the path or
// stroke outline, transformed to device pixels), floor/ceil to IRect and the
// CPUI MAX_COORDINATE=8,000,000 finite guard.

f32 FRAME_PATH_MAX_COORDINATE = 8000000.0

fn frame_path_bounds_near(ptr<f32> b):bool {
    var i = 0
    for i < 4 {
        var v = *( (b as anyptr as int + i * 4) as anyptr as ptr<f32> )
        if !(v >= -FRAME_PATH_MAX_COORDINATE && v <= FRAME_PATH_MAX_COORDINATE) { return false }
        i += 1
    }
    return true
}

fn frame_path_points_bounds(path_t path, ptr<f32> out):bool {
    if path.points.len() <= 0 { return false }
    var minx = 340282346638528859811704183484516925440.0 as f32
    var miny = minx
    var maxx = -minx
    var maxy = -minx
    var i = 0
    for i < path.points.len() {
        var p = path.points[i]
        if p.x < minx { minx = p.x }
        if p.x > maxx { maxx = p.x }
        if p.y < miny { miny = p.y }
        if p.y > maxy { maxy = p.y }
        i += 1
    }
    *out = minx
    var p1 = (out as anyptr as int + 4) as anyptr as ptr<f32>
    *p1 = miny
    var p2 = (out as anyptr as int + 8) as anyptr as ptr<f32>
    *p2 = maxx
    var p3 = (out as anyptr as int + 12) as anyptr as ptr<f32>
    *p3 = maxy
    return true
}

// CPUI raster_bounds: pixel(floor(min)) .. pixel(ceil(max)), rejecting empty
// and far/non-finite coordinates. Bounds are already in physical pixels.
fn frame_path_area_of_bounds(f32 minx, f32 miny, f32 maxx, f32 maxy, i32 shift_x, i32 shift_y):irect_t {
    var area = irect_t{
        x0: pixel(libc.floorf(minx)) + shift_x,
        y0: pixel(libc.floorf(miny)) + shift_y,
        x1: pixel(libc.ceilf(maxx)) + shift_x,
        y1: pixel(libc.ceilf(maxy)) + shift_y,
    }
    return area
}

// vector.rs stroke_coverage: rasterizes `shapes` one at a time into `mask`, which is clear and
// covers `area` (physical pixels, without the frame shift), keeping the larger coverage where they
// meet. Each shape is rasterized over its own bounds (raster_bounds ∩ area), the first straight into
// `mask` and the others into the scratch `piece`. The scratch's verbs, points, device path, outline
// and rasterizer are reused, so nothing is allocated once they are large enough.
pub fn frame_stroke_shapes_mask(ptr<vector_scratch_t> vs, ptr<stroke_t> shapes, int count, f32 width, f32 scale, irect_t area, ptr<u8> mask) {
    var stride = area.width()
    if stride <= 0 || area.height() <= 0 { return }
    var first = true
    var si = 0
    for si < count {
        var shape_ptr = (shapes as anyptr as int + si * @sizeof(stroke_t)) as anyptr as ptr<stroke_t>
        renderer_stroke_write(*shape_ptr, scale, &vs.verbs, &vs.points)
        var own = irect_t{}
        if frame_stroke_raster_bounds(vs, width, scale, &own) {
            own = own.intersect(area)
        } else {
            own = irect_t{}
        }
        if !own.is_empty() {
            var w = own.width()
            var h = own.height()
            var corner = (own.y0 - area.y0) as int * stride + (own.x0 - area.x0) as int
            var tx = 0.0 as f32 - (own.x0 as f32)
            var ty = 0.0 as f32 - (own.y0 as f32)
            if first {
                first = false
                var at = (mask as anyptr as int + corner) as anyptr as ptr<u8>
                zeno_fill_path_mask_rows(&vs.raster, vs.outline, 1.0 as f32, tx, ty, w, h, stride, ZENO_FILL_NON_ZERO, at, false)
            } else {
                var len = w * h
                if vs.piece.len() < len {
                    vs.piece.deinit()
                    vs.piece = vec<u8>.alloc(&ac.heap, 0 as u8, len)
                }
                var piece = vs.piece
                libc.memset(&piece[0] as anyptr, 0, len as u64)
                zeno_fill_path_mask_with(&vs.raster, vs.outline, 1.0 as f32, tx, ty, w, h, ZENO_FILL_NON_ZERO, &piece[0], false)
                var row = 0
                for row < h {
                    var to = mask as anyptr as int + corner + row * stride
                    var from = row * w
                    var col = 0
                    for col < w {
                        var mp = (to + col) as anyptr as ptr<u8>
                        var covered = piece[from + col]
                        if covered > *mp { *mp = covered }
                        col += 1
                    }
                    row += 1
                }
            }
        }
        si += 1
    }
}

// vector.rs raster_bounds of the shape in the scratch verbs and points under round_stroke(width,
// scale) and Transform(scale): its stroke outline is left in `vs.outline`, the exact physical
// bounds of it in `out`. False with no verbs, far or non-finite bounds, or empty bounds.
fn frame_stroke_raster_bounds(ptr<vector_scratch_t> vs, f32 width, f32 scale, ptr<irect_t> out):bool {
    if vs.verbs.len() == 0 { return false }
    var points = null as anyptr as ptr<vpoint_t>
    if vs.points.len() > 0 { points = &vs.points[0] }
    frame_path_device(&vs.device, points, vs.points.len(), &vs.verbs[0], vs.verbs.len(), scale, 0.0, 0.0)
    zeno_stroke_outline_with(&vs.stroke, vs.device, width * scale, ZS_CAP_ROUND, ZS_JOIN_ROUND, 4.0 as f32, null, 0 as int, 0.0 as f32, &vs.outline)
    [f32; 4] b = [0.0 as f32, 0.0, 0.0, 0.0]
    if !frame_path_points_bounds(vs.outline, &b[0]) || !frame_path_bounds_near(&b[0]) { return false }
    var area = frame_path_area_of_bounds(b[0], b[1], b[2], b[3], 0 as i32, 0 as i32)
    if area.is_empty() { return false }
    *out = area
    return true
}

// Frame::stroke: round-pen Stroke primitives with CPUI StrokeCache. The cache
// key is relative to the area origin, so whole-pixel translations hit it.
pub fn frame_t.stroke(*self, ptr<stroke_t> shapes, int count, f32 width, color_t color_in, rect_t clip_rect) {
    if count <= 0 { return }
    if !(width > 0.0) { return }
    var color = (*self).faded(color_in)
    if color.a <= 0.0 { return }
    var scale = self.scale
    var clip = (*self).clip(clip_rect)
    // frame.rs stroke: the glyphs queued under the stroke's area (or the clip) blend first
    var settle_at = clip
    [irect_t; 1] sb = [irect_t{}]
    var has_area = stroke_area(&sb[0], shapes, count, width, scale)
    if has_area {
        settle_at = sb[0].translate((*self).shift_x, (*self).shift_y).intersect(clip)
    }
    var sc = self.scratch_of()
    var vs = &sc.vector
    if (*self).has_strokes {
        var cached = renderer_stroke_cache_get((*self).strokes, shapes, count, width, scale, vs)
        if cached.ok {
            self.mask(cached.area.translate((*self).shift_x, (*self).shift_y), cached.mask as anyptr, color.argb(), clip)
            return
        }
    }
    self.settle(settle_at)
    // vector.rs draw_strokes_direct: shapes too large to cache (or a bare frame_new) are
    // rasterized over their visible area into the scratch mask.
    (*self).canvas.stroke(shapes, count, width, scale, (*self).shift_x, (*self).shift_y, color.argb(), clip, vs)
}

// The largest mask frame_t.stroke_place keeps, in pixels.
const STROKE_PLACED_MOST = 16384

// Where strokes were drawn and which mask they have, for those drawn there again and again; no hash until they are.
pub type stroke_placed_t = struct {
    u64 hash
    irect_t area
}

// Draws the strokes `placed` tells of, in `color`. False when their mask is no longer kept.
pub fn frame_t.stroke_placed(*self, ptr<stroke_placed_t> placed, color_t color_in, rect_t clip_rect):bool {
    if placed.hash == 0 || !(*self).has_strokes { return false }
    var mask = renderer_stroke_cache_known((*self).strokes, placed.hash, placed.area.width(), placed.area.height())
    if (mask as anyptr) == null { return false }
    var color = (*self).faded(color_in)
    if color.a <= 0.0 { return true }
    self.mask(placed.area.translate((*self).shift_x, (*self).shift_y), mask as anyptr, color.argb(), (*self).clip(clip_rect))
    return true
}

// Draws a mask of `area`, which lasts as long as the frame, a coverage for each pixel.
fn frame_t.mask(*self, irect_t area, anyptr mask, u32 color, irect_t clip) {
    var canvas = &self.canvas
    var v = canvas.seen(area, clip)
    if v.is_empty() || (color >> 24) == 0 { return }
    var under = 0 as u32
    // As wide as mix_over_flat takes.
    var flat = v.width() >= 8 && canvas.over_one(v, color, &under)
    if self.pending != null {
        self.pending.push_mask(canvas, area, mask, color, v, flat, under)
        return
    }
    if !flat {
        canvas.coverage(area, mask, color, v)
        return
    }
    canvas.surface.cover(v)
    canvas.glyph_flat(area, mask, color, under, v)
}

// Frame::stroke, telling stroke_placed how to draw the same shapes again.
pub fn frame_t.stroke_place(*self, ptr<stroke_t> shapes, int count, f32 width, color_t color, rect_t clip_rect, ptr<stroke_placed_t> placed) {
    *placed = stroke_placed_t{}
    if (*self).has_strokes && count > 0 && width > 0.0 {
        var vs = &self.scratch_of().vector
        var cached = renderer_stroke_cache_get((*self).strokes, shapes, count, width, self.scale, vs)
        if !cached.ok {
            [irect_t; 1] sb = [irect_t{}]
            if stroke_area(&sb[0], shapes, count, width, self.scale) && !sb[0].is_empty() && sb[0].pixels() <= STROKE_PLACED_MOST {
                cached = renderer_stroke_cache_exact((*self).strokes, shapes, count, width, self.scale, sb[0], vs)
            }
        }
        if cached.ok {
            *placed = stroke_placed_t{hash: cached.hash, area: cached.area}
            if self.stroke_placed(placed, color, clip_rect) { return }
        }
    }
    self.stroke(shapes, count, width, color, clip_rect)
}

// canvas.rs Canvas::stroke (vector.rs draw_strokes_direct): `shapes` moved by whole physical
// pixels (shift_x, shift_y), rasterized over their visible area into the scratch mask, which is
// reused, and drawn in `color`.
pub fn canvas_t.stroke(*self, ptr<stroke_t> shapes, int count, f32 width, f32 scale, i32 shift_x, i32 shift_y, u32 color, irect_t clip, ptr<vector_scratch_t> vs) {
    [irect_t; 1] sb = [irect_t{}]
    if !stroke_area(&sb[0], shapes, count, width, scale) { return }
    var v = self.visible(sb[0].translate(shift_x, shift_y), clip)
    if v.is_empty() { return }
    var len = v.width() * v.height()
    if vs.mask.len() < len {
        vs.mask.deinit()
        vs.mask = vec<u8>.alloc(&ac.heap, 0 as u8, len)
    }
    var mask = vs.mask
    libc.memset(&mask[0] as anyptr, 0, len as u64)
    frame_stroke_shapes_mask(vs, shapes, count, width, scale, v.translate(-shift_x, -shift_y), &mask[0])
    self.coverage(v, &mask[0] as anyptr, color, v)
}

// Frame::fill_path: fills path_t (logical pixels) with color inside clip, using rule
// (FILL_RULE_NON_ZERO / FILL_RULE_EVEN_ODD); Frame::draw_path at no offset (frame_path_draw.x).
pub fn frame_t.fill_path(*self, path_t path, int rule, color_t color, rect_t clip_rect) {
    if path.verbs.len() <= 0 { return }
    var points = null as anyptr as ptr<vpoint_t>
    if path.points.len() > 0 { points = &path.points[0] }
    (*self).draw_path(points, path.points.len(), &path.verbs[0], path.verbs.len(), 0.0, 0.0, paint_fill(rule), color, clip_rect)
}

// Frame::stroke_path: strokes path_t (logical pixels) with style and color inside clip; Frame::draw_path
// at no offset, which strokes zeno's outline with caps, joins, miters and dashes.
pub fn frame_t.stroke_path(*self, path_t path, stroke_style_t style, color_t color, rect_t clip_rect) {
    if path.verbs.len() <= 0 { return }
    var points = null as anyptr as ptr<vpoint_t>
    if path.points.len() > 0 { points = &path.points[0] }
    (*self).draw_path(points, path.points.len(), &path.verbs[0], path.verbs.len(), 0.0, 0.0, paint_stroke(style), color, clip_rect)
}

// Frame::stroke_rounded: strokes the outline of `rect` rounded by `radius` as one closed path, so
// dashes run on around the corners.
pub fn frame_t.stroke_rounded(*self, rect_t rect, corners_t radius, stroke_style_t style, color_t color_in, rect_t clip_rect) {
    var color = (*self).faded(color_in)
    if color.a <= 0.0 || rect.w < 0.0 || rect.h < 0.0 { return }
    // The outline is built in the scratch verbs and points, emptied first.
    var sc = self.scratch_of()
    var vs = &sc.vector
    vector_vec_empty(&vs.verbs as anyptr)
    vector_vec_empty(&vs.points as anyptr)
    vector_push_rounded_rect(rect, radius, &vs.verbs, &vs.points)
    var verbs = vs.verbs
    var points = vs.points
    var ink = path_ink_t{color: color.argb()}
    (*self).raster_path(&points[0], points.len(), &verbs[0], verbs.len(), 0.0, 0.0, paint_stroke(style), &ink, clip_rect)
}
