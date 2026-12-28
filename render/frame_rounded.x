mod render

import allocator as ac
import libc
import reflect.{vec_t}

// Port of draw/frame.rs Frame::within_rounded, as a begin and end pair around what is painted
// clipped (paint.rs paint_rounded_clip), and of draw/canvas/layer.rs Canvas::copy_append.
//
// Only the four corner squares are saved before the paint, in Scratch::corners, and blended back
// outside the corner arcs after it, so nesting allocates nothing once that buffer has grown.

// What Frame::within_rounded keeps across `paint`.
pub type frame_rounded_t = struct {
    // The limit before.
    irect_t outer
    // corner_tiles was Some: the radii, the visible corner squares, their union and where their
    // pixels start in Scratch::corners.
    bool has_corners
    irect_t area
    [f32; 4] radii
    [irect_t; 4] tiles
    irect_t bounds
    int base
    // Where threads draw: what they keep instead of Scratch::corners.
    ptr<frame_kept_t> kept
}

// The corner squares of a rounded clip in a frame that is queued: what was under them is taken down and put back in its
// turn, by the threads that draw there, so that nothing waits for them.
type frame_kept_t = struct {
    irect_t area
    [f32; 4] radii
    [irect_t; 4] tiles
    vec<u32> pixels
}

// The rows of the squares that `band` holds are copied from it.
fn frame_kept_t.take(*self, ptr<canvas_t> band) {
    var at = &self.pixels[0] as anyptr as int
    var k = 0
    for k < 4 {
        var tile = self.tiles[k]
        k += 1
        var bytes = tile.width() * 4
        var y = max_i32(tile.y0, band.region.y0)
        var end = min_i32(tile.y1, band.region.y1)
        for y < end {
            libc.memmove((at + ((y - tile.y0) as int) * bytes) as anyptr, band.span(y, tile.x0, tile.x1) as anyptr, bytes as u64)
            y += 1
        }
        at += bytes * tile.height()
    }
}

// Canvas::copy_append: appends the pixels of `area`, row by row.
pub fn canvas_t.copy_append(*self, irect_t area, ptr<vec<u32>> out) {
    var w = area.width()
    var header = out as anyptr as ptr<vec_t>
    var need = header.length + (w * area.height()) as i64
    for header.capacity < need {
        (*out).grow()
    }
    var y = area.y0
    for y < area.y1 {
        var row = self.span(y, area.x0, area.x1)
        libc.memmove((header.data as int + header.length * 4) as anyptr, row as anyptr, (w * 4) as u64)
        header.length += w as i64
        y += 1
    }
}

// Frame::within_rounded, before `paint`: clips drawing to the rounded rectangle `rect` (moved by
// `shift` whole physical pixels) with corner `radius` (logical pixels), within `clip` (physical
// pixels). Pass what it returns to within_rounded_end after the paint.
pub fn frame_t.within_rounded_begin(*self, rect_t rect, corners_t radius, i32 shift_x, i32 shift_y, irect_t clip_px):frame_rounded_t {
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    self.physical(radius, &radii[0] as anyptr as ptr<f32>)
    var saved = frame_rounded_t{outer: self.limit}
    var area = rect.to_pixels(self.scale).translate(self.shift_x + shift_x, self.shift_y + shift_y)
    var clip = saved.outer.intersect(clip_px).intersect(area)
    saved.area = area
    // The corners as they are before `paint`, to be put back outside the arcs after it.
    if corner_tiles(area, &radii[0] as anyptr as ptr<f32>, &saved.radii[0] as anyptr as ptr<f32>, &saved.tiles[0] as anyptr as ptr<irect_t>) {
        saved.has_corners = true
        var none = irect_t{x0: 0, y0: 0, x1: 0, y1: 0}
        var bounds = none
        var k = 0
        for k < 4 {
            var tile = self.canvas.seen(saved.tiles[k], clip)
            if tile.is_empty() { tile = none }
            saved.tiles[k] = tile
            bounds = bounds.union_rect(tile)
            k += 1
        }
        saved.bounds = bounds
        if bounds.is_empty() { saved.has_corners = false }
        if self.pending != null && saved.has_corners { saved.kept = self.pending.push_keep(&self.canvas, &saved) }
    }
    if saved.has_corners && saved.kept == null {
        // Glyphs not yet drawn there go under the corners.
        self.settle(saved.bounds)
        var sc = self.scratch_of()
        if !sc.has_corners {
            sc.corners = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
            sc.has_corners = true
        }
        saved.base = sc.corners.len()
        var k = 0
        for k < 4 {
            if !saved.tiles[k].is_empty() {
                if self.canvas.surface != null { self.canvas.surface.touch(saved.tiles[k]) }
                self.canvas.copy_append(saved.tiles[k], &sc.corners)
            }
            k += 1
        }
    }
    self.limit = clip
    return saved
}

// Frame::within_rounded, after `paint`: the corners saved go back outside the arcs.
pub fn frame_t.within_rounded_end(*self, ptr<frame_rounded_t> saved) {
    self.limit = saved.outer
    if !saved.has_corners { return }
    if saved.kept != null {
        self.pending.push_put_back(&self.canvas, saved)
        return
    }
    // As do the glyphs drawn inside.
    self.settle(saved.bounds)
    var sc = self.scratch_of()
    var header = &sc.corners as anyptr as ptr<vec_t>
    var at = (header.data as int + saved.base * 4) as anyptr as ptr<u32>
    self.canvas.restore_rounded_corners(saved.area, &saved.radii[0] as anyptr as ptr<f32>, &saved.tiles[0] as anyptr as ptr<irect_t>, at)
    // Scratch::corners.truncate(base)
    header.length = saved.base as i64
}
