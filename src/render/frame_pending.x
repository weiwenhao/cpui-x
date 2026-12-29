mod render

import allocator as ac
import reflect.{vec_t}
import libc

// Port of frame.rs Pending / Frame::flush / Frame::settle: with more than one
// thread a frame queues its glyphs and blends them in parallel row bands, at the
// end of the frame or before anything that overlaps them is drawn. A queued op
// keeps the sprite's bytes by address: the glyph cache flushes the queue before
// it stores, rotates or drops a sprite (text_glyphs.x), as Rust keeps them alive
// with an Arc.
//
// The threads do not wait for the end of the frame: once enough is queued they draw it while the frame queues the rest
// in a second batch. A batch is drawn after the one before it, so what overlaps comes out in order.

// Pending glyphs are blended on reaching this count (frame.rs PENDING_LIMIT).
pub const FRAME_PENDING_LIMIT = 4096

pub type glyph_op_t = struct {
    anyptr data
    // Bitmap area in physical pixels.
    irect_t area
    irect_t clip
    // 0xAARRGGBB, or opacity (0-255) for color glyphs.
    u32 color
    i32 format
    // Of a line or a glyph over one color, that color.
    u32 under
}

// What a rectangle has besides an area, a color and a clip.
type frame_shape_t = struct {
    [f32; 4] radii
    covered_opt_t covered
    // The color away from its corners (canvas_t.rounded_over).
    u32 solid
    // The gradient that fills it, for GLYPH_FORMAT_SHADE.
    shade_t shade
    // The box that casts a shadow, and how far that is blurred, for GLYPH_FORMAT_FALLOFF.
    irect_t box
    f32 blur
}

// An image, `width` x `height` RGBA pixels, which lasts as long as the frame.
type frame_image_t = struct {
    int width
    int height
    anyptr data
}

// A path: where its verbs and points, in pixels, lie in the batch, and how it is filled.
type frame_outline_t = struct {
    int verbs
    int verbs_end
    int points
    int points_end
    int fill
    f32 tx
    f32 ty
}

// What is queued, or being drawn by the threads.
type frame_batch_t = struct {
    vec<glyph_op_t> ops
    vec<frame_shape_t> shapes
    vec<frame_image_t> images
    vec<frame_outline_t> outlines
    path_t paths
    // Bounds of the visible parts.
    bool has_bounds
    irect_t bounds
    // Pixels to write; a blended one counts for FRAME_BLEND.
    int work
}

pub type frame_pending_t = struct {
    ptr<frame_batch_t> batch
    // Drawn by other threads now when `flying`, else empty.
    ptr<frame_batch_t> other
    bool flying
    // The frame before this one had threads draw while it queued.
    bool eager
    bool launched
    // What they work from: a frame_flush_band_t and a parallel_job_t.
    ptr<frame_flush_band_t> bands
    ptr<parallel_job_t> job
    // The canvas the queued glyphs blend into (the frame that queued them).
    canvas_t canvas
    // Rasterizers for the paths of a batch, one for each band.
    vec<zeno_raster_t> lanes
    // ptr<frame_kept_t>, the first `kept_used` of them those of this frame.
    vec<anyptr> kept
    int kept_used
}

const FRAME_BLEND = 4
const FRAME_SHADE = 8
// The work that makes it worth to have threads start while the frame still queues, and what each is to have at least.
const FRAME_LAUNCH = 196608
const FRAME_SHARE = 98304
// The work that is shared when frames are calm (parallel_calm).
const FRAME_CALM = 8388608
// Bands of a batch per thread: one that wakes late, or has little to do in its rows, leaves the rest to the others.
const FRAME_BANDS = 4

fn frame_batch_new():ptr<frame_batch_t> {
    var b = libc.malloc(@sizeof(frame_batch_t) as u64) as ptr<frame_batch_t>
    *b = frame_batch_t{}
    b.make()
    return b
}

fn frame_batch_t.make(*self):void {
    self.ops = vec<glyph_op_t>.alloc(&ac.heap, glyph_op_t{}, 0)
    self.shapes = vec<frame_shape_t>.alloc(&ac.heap, frame_shape_t{}, 0)
    self.images = vec<frame_image_t>.alloc(&ac.heap, frame_image_t{}, 0)
    self.outlines = vec<frame_outline_t>.alloc(&ac.heap, frame_outline_t{}, 0)
    self.paths = path_new()
}

// Everything in it is drawn.
fn frame_batch_t.clear(*self):void {
    vector_vec_empty(&self.ops as anyptr)
    vector_vec_empty(&self.shapes as anyptr)
    vector_vec_empty(&self.images as anyptr)
    vector_vec_empty(&self.outlines as anyptr)
    self.paths.clear()
    self.work = 0
    self.has_bounds = false
}

pub fn frame_pending_new():ptr<frame_pending_t> {
    var p = libc.malloc(@sizeof(frame_pending_t) as u64) as ptr<frame_pending_t>
    *p = frame_pending_t{batch: frame_batch_new(), other: frame_batch_new(), lanes: vec<zeno_raster_t>.alloc(&ac.heap, zeno_raster_t{}, 0), kept: vec<anyptr>.alloc(&ac.heap, null as anyptr, 0)}
    p.bands = libc.malloc(@sizeof(frame_flush_band_t) as u64) as ptr<frame_flush_band_t>
    *p.bands = frame_flush_band_t{}
    p.job = libc.malloc(@sizeof(parallel_job_t) as u64) as ptr<parallel_job_t>
    *p.job = parallel_job_t{run: frame_flush_band as parallel_job_fn_t, ctx: p.bands as anyptr}
    return p
}

type frame_flush_band_t = struct {
    ptr<frame_batch_t> batch
    // Of `lanes`, null without paths.
    ptr<zeno_raster_t> lanes
    shape_t shape
    ptr<u32> px
    int len
    int top
    int per
    int count
}

fn frame_flush_band(anyptr ctx, int index):void {
    var b = ctx as ptr<frame_flush_band_t>
    var stride = b.shape.stride
    var start = index * b.per * stride
    // The last band takes the remainder.
    var end = b.len
    if index + 1 != b.count {
        end = (index + 1) * b.per * stride
        if end > b.len { end = b.len }
    }
    if start >= end { return }
    var px = (b.px as anyptr as int + start * 4) as anyptr as ptr<u32>
    var band = canvas_band(px, end - start, b.top + index * b.per, b.shape)
    var batch = b.batch
    var n = batch.ops.len()
    var i = 0
    for i < n {
        var op = &batch.ops[i]
        i += 1
        var format = op.format as int
        var seen = op.clip.intersect(band.region)
        // The area of a shadow is that of the box.
        if format != GLYPH_FORMAT_SHADOW { seen = seen.intersect(op.area) }
        if seen.is_empty() { continue }
        if format == GLYPH_FORMAT_FILL {
            fill_rows(band.span(seen.y0, seen.x0, seen.x1) as anyptr, seen.width(), op.color, seen.height(), band.stride * 4)
            continue
        }
        if format == GLYPH_FORMAT_BLEND {
            band.fill_block(seen.y0, seen.y1, span_t{a: seen.x0, b: seen.x1}, op.color)
            continue
        }
        if format == GLYPH_FORMAT_SHAPE {
            var shape = &batch.shapes[op.data as int]
            band.rounded_over(op.area, &shape.radii[0], op.color, shape.solid, op.clip, shape.covered)
            continue
        }
        if format == GLYPH_FORMAT_SHADOW {
            var ring = op.data as ptr<shadow_ring_t>
            ring.draw(&band, op.area, seen, op.color)
            continue
        }
        if format == GLYPH_FORMAT_STRIP {
            strip_copy(&band, op.area, op.data, op.color as int, seen)
            continue
        }
        if format == GLYPH_FORMAT_LINE || format == GLYPH_FORMAT_LINE_FLAT {
            band.line_mask(op.data as ptr<line_strip_t>, op.area, seen, op.color, format == GLYPH_FORMAT_LINE_FLAT, op.under)
            continue
        }
        if format == GLYPH_FORMAT_MASK {
            band.coverage(op.area, op.data, op.color, op.clip)
            continue
        }
        if format == GLYPH_FORMAT_FALLOFF {
            var cast = &batch.shapes[op.data as int]
            band.shadow(cast.box, &cast.radii[0], cast.blur, op.color, op.clip, cast.covered)
            continue
        }
        if format == GLYPH_FORMAT_CORNERS {
            band.round_corners(op.area, &batch.shapes[op.data as int].radii[0], op.color, op.clip, tint_none())
            continue
        }
        if format == GLYPH_FORMAT_SHADE {
            var filled = &batch.shapes[op.data as int]
            band.shade_rect(op.area, &filled.radii[0], filled.shade, op.clip)
            continue
        }
        if format == GLYPH_FORMAT_IMAGE {
            var image = &batch.images[op.data as int]
            band.rgba_scaled(op.area, image.width, image.height, image.data, op.color, op.clip)
            continue
        }
        if format == GLYPH_FORMAT_KEEP {
            var under = op.data as ptr<frame_kept_t>
            under.take(&band)
            continue
        }
        if format == GLYPH_FORMAT_PUT_BACK {
            var kept = op.data as ptr<frame_kept_t>
            band.restore_rounded_corners(kept.area, &kept.radii[0], &kept.tiles[0], &kept.pixels[0])
            continue
        }
        if format == GLYPH_FORMAT_PATH {
            var lane = (b.lanes as anyptr as int + index * @sizeof(zeno_raster_t)) as anyptr as ptr<zeno_raster_t>
            batch.draw_path(&batch.outlines[op.data as int], &band, op.area, op.color, lane)
            continue
        }
        if format == GLYPH_FORMAT_FADE {
            var ends = &batch.shapes[op.data as int].radii
            band.dissolve(op.area, (*ends)[0], (*ends)[1], op.color, op.clip)
            continue
        }
        if format == GLYPH_FORMAT_FLAT {
            band.glyph_flat(op.area, op.data, op.color, op.under, op.clip)
            continue
        }
        band.glyph(format, op.area, op.data, op.color, op.clip)
    }
}

// Cuts the rows of `batch` into bands, as many as `threads` have work for. Returns how many.
fn frame_pending_t.cut(*self, ptr<frame_batch_t> batch, int threads):int {
    var bounds = batch.bounds
    var canvas = &self.canvas
    var b = self.bands
    b.batch = batch
    b.shape = canvas.shape()
    // Of several rectangles: each piece is clipped to its own.
    b.shape.region = irect_new(0, 0, canvas.width as i32, canvas.height as i32)
    b.px = canvas.lines(bounds.y0 as int, bounds.y1 as int)
    b.len = canvas.lines_len(bounds.y0 as int, bounds.y1 as int)
    b.top = bounds.y0 as int
    var rows = 0
    if b.shape.stride > 0 { rows = b.len / b.shape.stride }
    var count = batch.work / FRAME_SHARE
    if count > threads { count = threads }
    if count > 1 {
        count *= FRAME_BANDS
        if count > rows / 8 { count = rows / 8 }
    }
    if count < 1 { count = 1 }
    b.per = (rows + count - 1) / count
    b.count = count
    b.lanes = null
    if batch.outlines.len() > 0 {
        for self.lanes.len() < count {
            self.lanes.push(zeno_raster_scratch_new())
        }
        b.lanes = &self.lanes[0]
    }
    return count
}

// Has the threads draw what is queued, when that is enough and they are done with what they had.
fn frame_pending_t.launch(*self):void {
    if self.flying {
        if parallel_busy() { return }
        self.land()
    }
    // This thread goes on.
    var count = self.cut(self.batch, self.canvas.threads - 1)
    if !parallel_start(count, self.job) { return }
    self.flying = true
    self.launched = true
    var batch = self.batch
    self.batch = self.other
    self.other = batch
}

// Helps with what the threads draw, until it is done.
fn frame_pending_t.land(*self):void {
    if !self.flying { return }
    parallel_join()
    self.flying = false
    self.other.clear()
}

// Frame::flush: blends the queued glyphs in row bands of their bounds.
pub fn frame_pending_t.flush(*self):void {
    self.land()
    if !self.batch.has_bounds { return }
    var count = self.cut(self.batch, self.canvas.threads)
    if g_pp_calm && self.batch.work < FRAME_CALM {
        // One band after another: the pixels of each stay in the cache meanwhile.
        parallel_run_here(count, self.job)
    } else {
        parallel_run(count, self.job)
    }
    self.batch.clear()
}

// Queues a fill of `area` with `color`.
// Frees what the largest frame queued.
fn frame_pending_t.release(*self):void {
    self.flush()
    self.batch.release()
    self.other.release()
    for var i = 0; i < self.lanes.len(); i += 1 {
        self.lanes[i].free()
    }
    self.lanes.deinit()
    self.lanes = vec<zeno_raster_t>.alloc(&ac.heap, zeno_raster_t{}, 0)
    for var i = 0; i < self.kept.len(); i += 1 {
        var kept = self.kept[i] as ptr<frame_kept_t>
        kept.pixels.deinit()
        libc.free(kept as anyptr)
    }
    self.kept.deinit()
    self.kept = vec<anyptr>.alloc(&ac.heap, null as anyptr, 0)
    self.kept_used = 0
}

fn frame_pending_t.deinit(*self):void {
    self.release()
    libc.free(self.batch as anyptr)
    libc.free(self.other as anyptr)
    libc.free(self.bands as anyptr)
    libc.free(self.job as anyptr)
    libc.free(self as anyptr)
}

fn frame_batch_t.release(*self):void {
    self.ops.deinit()
    self.shapes.deinit()
    self.images.deinit()
    self.outlines.deinit()
    self.paths.verbs.deinit()
    self.paths.points.deinit()
    self.make()
}

fn frame_pending_t.fill(*self, irect_t area, u32 color):void {
    self.reach(area)
    self.batch.work += area.pixels()
    self.batch.ops.push(glyph_op_t{data: null, area: area, clip: area, color: color, format: GLYPH_FORMAT_FILL as i32})
}

// The same, blended with what is there.
fn frame_pending_t.blend(*self, irect_t area, u32 color):void {
    self.reach(area)
    self.batch.work += area.pixels() * FRAME_BLEND
    self.batch.ops.push(glyph_op_t{data: null, area: area, clip: area, color: color, format: GLYPH_FORMAT_BLEND as i32})
}

// A frame starts to queue.
fn frame_pending_t.begin(*self):void {
    self.eager = self.launched
    self.launched = false
    if self.eager { parallel_wake() }
}

// Something was queued.
fn frame_pending_t.queued(*self):void {
    if self.batch.ops.len() >= FRAME_PENDING_LIMIT {
        self.flush()
    } else if self.batch.work >= FRAME_LAUNCH && self.canvas.threads > 2 && (!g_pp_calm || self.batch.work >= FRAME_CALM) {
        self.launch()
    }
}

// `area` has something queued.
fn frame_pending_t.reach(*self, irect_t area):void {
    var b = self.batch
    if b.has_bounds {
        b.bounds = b.bounds.union_rect(area)
        return
    }
    b.bounds = area
    b.has_bounds = true
}

// Lets the surface of `canvas` queue here what it writes, until leave().
pub fn frame_pending_t.enter(*self, ptr<canvas_t> canvas):void {
    self.canvas = *canvas
    if canvas.surface != null { canvas.surface.queue = self as anyptr }
}

pub fn frame_pending_t.leave(*self):void {
    if self.canvas.surface != null { self.canvas.surface.queue = null }
}

// Before glyphs are queued over `area`, which lies in the frame: what is owed there goes first.
fn frame_pending_t.ground(*self, ptr<canvas_t> canvas, irect_t area):void {
    if !self.batch.has_bounds { self.canvas = *canvas }
    var s = canvas.surface
    if s == null { return }
    s.queue = self as anyptr
    s.touch(area)
    s.queue = null
}

// Queues canvas_t.rounded_rect.
fn frame_pending_t.push_shape(*self, ptr<canvas_t> canvas, irect_t area, ptr<f32> radii, u32 color, irect_t clip, ptr<covered_opt_t> covered):void {
    var seen = canvas.seen(area, clip)
    if seen.is_empty() { return }
    // The threads find the corners there, and take none away.
    if corner_masks_near_full() { self.flush() }
    corner_masks_for(radii, area.max_radius())
    if !self.batch.has_bounds { self.canvas = *canvas }
    // The threads do not know what lies under it.
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    var limit = area.max_radius()
    for var i = 0; i < 4; i += 1 {
        rs[i] = clamp_f32(canvas_f32_at(radii, i), 0.0, limit)
    }
    var solid = color
    if corner_masks_fit(area, &rs[0] as anyptr as ptr<f32>) { solid = canvas.over_flat(seen, color) }
    if (solid >> 24) != 0xff && !covered.has && rs[0] + rs[1] + rs[2] + rs[3] == 0.0 && canvas.can_veil(seen) {
        canvas.surface.queue = self as anyptr
        canvas.surface.veil(seen, color)
        canvas.surface.queue = null
        self.queued()
        return
    }
    if canvas.surface != null {
        canvas.surface.queue = self as anyptr
        canvas.tell_rounded(seen, area, radii, solid, covered)
        canvas.surface.queue = null
    }
    self.reach(seen)
    if (solid >> 24) == 0xff { self.batch.work += seen.pixels() } else { self.batch.work += seen.pixels() * FRAME_BLEND }
    var shape = frame_shape_t{covered: *covered, solid: solid}
    for var i = 0; i < 4; i += 1 {
        shape.radii[i] = canvas_f32_at(radii, i)
    }
    self.batch.shapes.push(shape)
    self.batch.ops.push(glyph_op_t{data: (self.batch.shapes.len() - 1) as anyptr, area: area, clip: clip.intersect(canvas.region), color: color, format: GLYPH_FORMAT_SHAPE as i32})
    self.queued()
}

// Queues the part `part` of a kept shadow of the box `area`; `whole` when every pixel of it is written.
fn frame_pending_t.push_shadow(*self, ptr<canvas_t> canvas, anyptr ring, irect_t area, irect_t part, u32 color, bool whole):void {
    if !self.batch.has_bounds { self.canvas = *canvas }
    canvas.surface.queue = self as anyptr
    if whole { canvas.surface.cover(part) } else { canvas.surface.touch(part) }
    canvas.surface.queue = null
    self.reach(part)
    if whole { self.batch.work += part.pixels() } else { self.batch.work += part.pixels() * FRAME_BLEND }
    self.batch.ops.push(glyph_op_t{data: ring, area: area, clip: part, color: color, format: GLYPH_FORMAT_SHADOW as i32})
    self.queued()
}

// Queues `op`, which draws over what is in `seen`, part of the frame, `weight` times the work of writing its pixels.
fn frame_pending_t.push_over(*self, ptr<canvas_t> canvas, irect_t seen, int weight, glyph_op_t op):void {
    self.ground(canvas, seen)
    self.reach(seen)
    self.batch.work += seen.pixels() * weight
    self.batch.ops.push(op)
    self.queued()
}

// Queues `op`, which writes every pixel of `seen`.
fn frame_pending_t.push_whole(*self, ptr<canvas_t> canvas, irect_t seen, int weight, glyph_op_t op):void {
    if !self.batch.has_bounds { self.canvas = *canvas }
    canvas.surface.queue = self as anyptr
    canvas.surface.cover(seen)
    canvas.surface.queue = null
    self.reach(seen)
    self.batch.work += seen.pixels() * weight
    self.batch.ops.push(op)
    self.queued()
}

// Queues canvas_t.round_corners.
fn frame_pending_t.push_corners(*self, ptr<canvas_t> canvas, irect_t area, ptr<f32> radii, u32 color, irect_t clip):void {
    var shape = frame_shape_t{}
    [irect_t; 4] tiles = [irect_t{}, irect_t{}, irect_t{}, irect_t{}]
    if !corner_tiles(area, radii, &shape.radii[0], &tiles[0] as anyptr as ptr<irect_t>) { return }
    if corner_masks_near_full() { self.flush() }
    corner_masks_for(&shape.radii[0], area.max_radius())
    var some = false
    var i = 0
    for i < 4 {
        var seen = canvas.seen(tiles[i], clip)
        i += 1
        if seen.is_empty() { continue }
        some = true
        self.ground(canvas, seen)
        self.reach(seen)
        self.batch.work += seen.pixels() * FRAME_BLEND
    }
    if !some { return }
    i = 0
    for i < 4 {
        shape.radii[i] = canvas_f32_at(radii, i)
        i += 1
    }
    self.batch.shapes.push(shape)
    self.batch.ops.push(glyph_op_t{data: (self.batch.shapes.len() - 1) as anyptr, area: area, clip: clip.intersect(canvas.region), color: color, format: GLYPH_FORMAT_CORNERS as i32})
    self.queued()
}

// Queues what within_rounded_begin copies of the squares `saved` tells of, and returns where it goes.
fn frame_pending_t.push_keep(*self, ptr<canvas_t> canvas, ptr<frame_rounded_t> saved):ptr<frame_kept_t> {
    if self.kept_used == self.kept.len() {
        var fresh = libc.malloc(@sizeof(frame_kept_t) as u64) as ptr<frame_kept_t>
        *fresh = frame_kept_t{pixels: vec<u32>.alloc(&ac.heap, 0 as u32, 0)}
        self.kept.push(fresh as anyptr)
    }
    var kept = self.kept[self.kept_used] as ptr<frame_kept_t>
    self.kept_used += 1
    kept.area = saved.area
    kept.radii = saved.radii
    kept.tiles = saved.tiles
    var pixels = 0
    for var i = 0; i < 4; i += 1 {
        pixels += saved.tiles[i].pixels()
    }
    var room = &kept.pixels as anyptr as ptr<vec_t>
    for room.capacity < pixels as i64 {
        kept.pixels.grow()
    }
    room.length = pixels as i64
    saved.kept = kept
    self.push_squares(canvas, saved, GLYPH_FORMAT_KEEP)
    return kept
}

// Queues canvas_t.restore_rounded_corners.
fn frame_pending_t.push_put_back(*self, ptr<canvas_t> canvas, ptr<frame_rounded_t> saved):void {
    self.push_squares(canvas, saved, GLYPH_FORMAT_PUT_BACK)
}

fn frame_pending_t.push_squares(*self, ptr<canvas_t> canvas, ptr<frame_rounded_t> saved, int format):void {
    if format == GLYPH_FORMAT_PUT_BACK {
        if corner_masks_near_full() { self.flush() }
        corner_masks_for(&saved.kept.radii[0], saved.area.max_radius())
    }
    var i = 0
    for i < 4 {
        var tile = saved.tiles[i]
        i += 1
        if tile.is_empty() { continue }
        self.ground(canvas, tile)
        self.reach(tile)
        self.batch.work += tile.pixels() * FRAME_BLEND
    }
    self.batch.ops.push(glyph_op_t{data: saved.kept as anyptr, area: saved.bounds, clip: saved.bounds, format: format as i32})
    self.queued()
}

// Queues canvas_t.shade_rect. The ramp of `shade` has to last until the queue is empty (frame_t.ramp_of).
fn frame_pending_t.push_shade(*self, ptr<canvas_t> canvas, irect_t area, ptr<f32> radii, shade_t shade, irect_t clip):void {
    var seen = canvas.seen(area, clip)
    if seen.is_empty() { return }
    if corner_masks_near_full() { self.flush() }
    corner_masks_for(radii, area.max_radius())
    var shape = frame_shape_t{shade: shade}
    for var i = 0; i < 4; i += 1 {
        shape.radii[i] = canvas_f32_at(radii, i)
    }
    self.batch.shapes.push(shape)
    self.push_over(canvas, seen, FRAME_SHADE, glyph_op_t{data: (self.batch.shapes.len() - 1) as anyptr, area: area, clip: clip.intersect(canvas.region), format: GLYPH_FORMAT_SHADE as i32})
}

// Queues canvas_t.dissolve.
fn frame_pending_t.push_fade(*self, ptr<canvas_t> canvas, irect_t area, f32 from, f32 to, u32 into, irect_t clip):void {
    var seen = canvas.seen(area, clip)
    if seen.is_empty() { return }
    self.batch.shapes.push(frame_shape_t{radii: [from, to, 0.0, 0.0]})
    self.push_over(canvas, seen, 2, glyph_op_t{data: (self.batch.shapes.len() - 1) as anyptr, area: area, clip: seen, color: into, format: GLYPH_FORMAT_FADE as i32})
}

// Queues canvas_t.shadow.
fn frame_pending_t.push_falloff(*self, ptr<canvas_t> canvas, irect_t box, ptr<f32> radii, f32 blur, u32 color, irect_t clip, ptr<covered_opt_t> covered):void {
    var spread = pixel(libc.ceilf(blur))
    var area = irect_t{x0: box.x0 - spread, y0: box.y0 - spread, x1: box.x1 + spread, y1: box.y1 + spread}
    var seen = canvas.seen(area, clip)
    if seen.is_empty() { return }
    if !self.batch.has_bounds { self.canvas = *canvas }
    if canvas.surface != null {
        canvas.surface.queue = self as anyptr
        canvas.touch_around(seen, covered)
        canvas.surface.queue = null
    }
    self.reach(seen)
    self.batch.work += seen.pixels() * FRAME_BLEND
    var shape = frame_shape_t{covered: *covered, box: box, blur: blur}
    for var i = 0; i < 4; i += 1 {
        shape.radii[i] = canvas_f32_at(radii, i)
    }
    self.batch.shapes.push(shape)
    self.batch.ops.push(glyph_op_t{data: (self.batch.shapes.len() - 1) as anyptr, area: area, clip: clip.intersect(canvas.region), color: color, format: GLYPH_FORMAT_FALLOFF as i32})
    self.queued()
}

// Queues canvas_t.rgba_scaled.
fn frame_pending_t.push_image(*self, ptr<canvas_t> canvas, irect_t area, int width, int height, anyptr data, u32 opacity, irect_t clip):void {
    var seen = canvas.seen(area, clip)
    if seen.is_empty() { return }
    self.batch.images.push(frame_image_t{width: width, height: height, data: data})
    self.push_over(canvas, seen, FRAME_BLEND, glyph_op_t{data: (self.batch.images.len() - 1) as anyptr, area: area, clip: clip.intersect(canvas.region), color: opacity, format: GLYPH_FORMAT_IMAGE as i32})
}

// Queues the part `seen` of a mask that is flushed before it goes (renderer_stroke_cache_t.queue, glyph_cache_t), with
// `flat` over what is all of the color `under`.
fn frame_pending_t.push_mask(*self, ptr<canvas_t> canvas, irect_t area, anyptr mask, u32 color, irect_t seen, bool flat, u32 under):void {
    var op = glyph_op_t{data: mask, area: area, clip: seen, color: color, format: GLYPH_FORMAT_MASK as i32, under: under}
    if !flat {
        self.push_over(canvas, seen, FRAME_BLEND, op)
        return
    }
    op.format = GLYPH_FORMAT_FLAT as i32
    self.push_whole(canvas, seen, 2, op)
}

// Queues path_rows_draw: `area` lies in what can be drawn to.
fn frame_pending_t.push_path(*self, ptr<canvas_t> canvas, ptr<path_t> path, int fill, f32 tx, f32 ty, u32 color, irect_t area):void {
    if area.is_empty() || (color >> 24) == 0 { return }
    var paths = &self.batch.paths
    var outline = frame_outline_t{verbs: paths.verbs.len(), points: paths.points.len(), fill: fill, tx: tx, ty: ty}
    for var i = 0; i < path.verbs.len(); i += 1 {
        paths.verbs.push(path.verbs[i])
    }
    for var i = 0; i < path.points.len(); i += 1 {
        paths.points.push(path.points[i])
    }
    outline.verbs_end = paths.verbs.len()
    outline.points_end = paths.points.len()
    self.batch.outlines.push(outline)
    self.push_over(canvas, area, FRAME_BLEND, glyph_op_t{data: (self.batch.outlines.len() - 1) as anyptr, area: area, clip: area, color: color, format: GLYPH_FORMAT_PATH as i32})
}

// The rows of `area` that `band` holds, of a path that was queued.
fn frame_batch_t.draw_path(*self, ptr<frame_outline_t> outline, ptr<canvas_t> band, irect_t area, u32 color, ptr<zeno_raster_t> lane):void {
    var from = max_i32(area.y0, band.region.y0) - area.y0
    var to = min_i32(area.y1, band.region.y1) - area.y0
    if from >= to { return }
    var verbs = null as anyptr as ptr<u8>
    if outline.verbs_end > outline.verbs { verbs = &self.paths.verbs[outline.verbs] }
    var points = null as anyptr as ptr<vpoint_t>
    if outline.points_end > outline.points { points = &self.paths.points[outline.points] }
    lane.reset(area.width(), from as int, to as int)
    lane.trace(verbs, outline.verbs_end - outline.verbs, points, outline.points_end - outline.points, 1.0 as f32, outline.tx, outline.ty)
    lane.draw(band, area, outline.fill, color)
}

// Queues a glyph of `format` over `area` (clipped to `clip`) on `canvas`.
pub fn frame_pending_t.push(*self, ptr<canvas_t> canvas, int format, irect_t area, anyptr data, u32 color, irect_t clip):void {
    self.push_glyph(canvas, format, area, data, color, 0, clip)
}

// push; `under` is what GLYPH_FORMAT_FLAT needs.
fn frame_pending_t.push_glyph(*self, ptr<canvas_t> canvas, int format, irect_t area, anyptr data, u32 color, u32 under, irect_t clip):void {
    var seen = area.intersect(clip).intersect(canvas.region)
    if seen.is_empty() { return }
    self.ground(canvas, seen)
    self.reach(seen)
    self.batch.work += seen.pixels() * FRAME_BLEND
    self.batch.ops.push(glyph_op_t{data: data, area: area, clip: clip.intersect(canvas.region), color: color, format: format as i32, under: under})
    self.queued()
}

// Queues a kept line over `area`, of which `seen` is to be drawn: the background is flat there.
fn frame_pending_t.push_strip(*self, ptr<canvas_t> canvas, irect_t area, anyptr px, int cols, irect_t seen):void {
    self.push_whole(canvas, seen, 1, glyph_op_t{data: px, area: area, clip: seen, color: cols as u32, format: GLYPH_FORMAT_STRIP as i32})
}

// Queues canvas_t.line_mask for the part `seen` of the line `s`, which stays until the next frame.
fn frame_pending_t.push_line(*self, ptr<canvas_t> canvas, ptr<line_strip_t> s, irect_t area, u32 color, irect_t seen, bool flat, u32 under):void {
    var op = glyph_op_t{data: s as anyptr, area: area, clip: seen, color: color, format: GLYPH_FORMAT_LINE as i32, under: under}
    if !flat {
        self.push_over(canvas, seen, FRAME_BLEND, op)
        return
    }
    op.format = GLYPH_FORMAT_LINE_FLAT as i32
    self.push_whole(canvas, seen, 2, op)
}

pub fn frame_t.flush(*self):void {
    if self.pending != null { self.pending.flush() }
}

// Frame::settle: blends the queued glyphs that overlap `area`, preserving draw order.
pub fn frame_t.settle(*self, irect_t area):void {
    if self.pending != null { self.pending.settle(area) }
}

fn frame_pending_t.settle(*self, irect_t area):void {
    if self.batch.has_bounds && !self.batch.bounds.intersect(area).is_empty() {
        self.flush()
    } else if self.flying && !self.other.bounds.intersect(area).is_empty() {
        self.land()
    }
}
