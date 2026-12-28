mod render

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{font_system_t}
import cpui.src.image.{png_encode}

// Software Renderer target: owns pixel buffers, glyph cache and StrokeCache;
// applies Renderer state (background, base rectangles, transparent canvas,
// scale, text antialias) and hands out a frame_t for the caller to
// draw. It implements the declared-damage path from renderer_state: partial
// clipping to a dirty region, scroll/move copy via canvas.move_rect, skip on
// empty damage, and state history commit in end(). renderer_software_with_buffers
// adds CPUI Images-style multi-buffer rotation: the next buffer receives the
// age since it was last drawn so renderer_state's history plan can merge
// missed damage/moves (bufferage). Still not CPUI's full draw_frame: no
// window presenter/bufferage, wallpaper tiles, helper thread bands or pending
// glyph bands. Damage/move declarations come from callers or core/paint_software's
// Ui signature tracker (a heuristic fallback to full redraw on structural
// changes), not CPUI's Context damage tree.

pub type renderer_software_t = struct {
    renderer_t state
    // The current frame, in the memory of `surface`.
    vec<u32> pixels
    ptr<surface_t> surface
    // turn_next_frame's move, for a frame drawn in full.
    bool has_turn
    renderer_move_t turn
    i32 width
    i32 height
    glyph_cache_t glyphs
    renderer_stroke_cache_t strokes
    // Renderer::scratch: the buffers its frames reuse (render/frame_scratch.x), made on first use.
    frame_scratch_t scratch
    // Optional CPUI Images-style rotation (renderer.with_buffers). Empty means
    // the default single-buffer offscreen renderer. `pixels` is a view of the
    // active logical buffer (initial buffer 0 until the first actual draw).
    vec<vec<u32>> buffers
    vec<ptr<surface_t>> surfaces
    vec<u64> buffer_drawn
    int buffer_last
    int pending_buffer
    // The buffers are memory lent for a frame at a time (draw_into), `lent` the one for the next frame or -1. The renderer has
    // no pixels of its own meanwhile.
    bool lends
    int lent
    renderer_frame_plan_t plan
    // Glyphs queued for parallel blending (renderer.rs Renderer::pending), made on the first frame that has threads.
    ptr<frame_pending_t> glyph_queue
    // This rectangle draws through it.
    bool queued
    ptr<shadow_rings_t> rings
    canvas_share_t share
    // What the last frame drew (surface_t.drawn), and the pixels it was asked to draw again.
    int drawn_before
    int dirty_before
    // How many threads draw this one.
    int pass_threads
    u64 serial
    // Result of the last begin() / begin_planned(), exposed for damage tests/diagnostics.
    bool last_partial
    bool last_skipped
    bool last_had_move
    renderer_move_t last_move
    irect_t last_dirty
    int last_dirty_count
    [irect_t; 12] last_dirty_rects
    bool pass_partial
    covered_opt_t pass_cover
    u32 pass_bg
}

pub fn renderer_software_new(f32 width, f32 height, f32 scale, color_t background):renderer_software_t {
    var r = renderer_software_unhinted(width, height, scale, background)
    r.glyphs.use_hinting()
    return r
}

// Renderer::offscreen with its image buffer and glyph cache owned, which does not hint before use_hinting.
pub fn renderer_software_unhinted(f32 width, f32 height, f32 scale, color_t background):renderer_software_t {
    var state = renderer_offscreen(width, height, scale, background)
    var r = renderer_software_t{}
    r.state = state
    r.width = state.width
    r.height = state.height
    var n = (r.width as int) * (r.height as int)
    if n < 0 { n = 0 }
    r.surface = surface_new(r.width as int, r.height as int)
    r.pixels = vec<u32>.alloc(r.surface, 0 as u32, n)
    r.glyphs = glyph_cache_unhinted()
    r.strokes = renderer_stroke_cache_new()
    var emptyv = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    r.buffers = vec<vec<u32>>.alloc(&ac.heap, emptyv, 0)
    r.surfaces = vec<ptr<surface_t>>.alloc(&ac.heap, r.surface, 0)
    r.buffer_drawn = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
    r.buffer_last = 0
    r.pending_buffer = -1
    r.lent = -1
    r.serial = 0 as u64
    r.last_partial = false
    r.last_skipped = false
    r.last_had_move = false
    return r
}

// Renderer::with_buffers for the offscreen software target. 0/1 keeps the
// default single buffer; N>1 rotates N images and passes the age since the
// next buffer was last drawn (bufferage) to renderer_state's history plan.
pub fn renderer_software_with_buffers(f32 width, f32 height, f32 scale, color_t background, int buffers):renderer_software_t {
    var r = renderer_software_new(width, height, scale, background)
    if buffers > 1 {
        var n = (r.width as int) * (r.height as int)
        var emptyv = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
        var bvec = vec<vec<u32>>.alloc(&ac.heap, emptyv, buffers)
        r.pixels.deinit()
        var i = 0
        for i < buffers {
            var surface = surface_new(r.width as int, r.height as int)
            r.surfaces.push(surface)
            bvec[i] = vec<u32>.alloc(surface, 0 as u32, n)
            i += 1
        }
        r.buffers = bvec
        r.pixels = bvec[0]
        r.surface = r.surfaces[0]
        r.buffer_drawn = vec<u64>.alloc(&ac.heap, 0 as u64, buffers)
        r.buffer_last = 0
        r.pending_buffer = -1
    }
    return r
}

// Snapshot result over the current pixels (shares the buffer, like
// Renderer::snapshot borrowing the last image); copied from a buffer that was lent.
pub fn renderer_software_t.snapshot(*self):snapshot_t {
    self.wake()
    var pixels = self.pixels
    if self.lends {
        var width = self.width as int
        pixels = vec<u32>.alloc(&ac.heap, 0 as u32, width * (self.height as int))
        var y = 0
        for y < self.height as int {
            libc.memcpy(&pixels[y * width] as anyptr, &self.pixels[y * self.stride()] as anyptr, (width * 4) as u64)
            y += 1
        }
    }
    return snapshot_t{pixels: pixels, width: self.width as u32, height: self.height as u32}
}

// Renderer::release_scratch: releases the buffers a peak frame grew (the seam's row, the base
// rectangles, the queued glyphs and the frames' scratch), which an idle or hidden renderer needs
// no longer. They are made again by the next frame that needs them.
pub fn renderer_software_t.release_scratch(*self):void {
    self.state.wall_rects.deinit()
    self.state.wall_rects = vec<rect_color_t>.alloc(&ac.heap, rect_color_t{}, 0)
    self.state.wall_row.deinit()
    self.state.wall_row = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    if self.glyph_queue != null {
        self.glyph_queue.release()
    }
    if self.glyphs.strips != null { self.glyphs.strips.clear() }
    self.scratch.release()
}

// Renderer::set_occluded's part outside the presenter: an invisible window releases what its
// frames grew. The presenter's part is the platform's (platform_native_present_set_occluded).
pub fn renderer_software_t.set_occluded(*self, bool occluded):void {
    if occluded {
        self.release_scratch()
        self.rest()
    }
}

// Nothing is drawn for a while: the system may take the pixels when it needs memory. A frame that finds them gone is
// drawn in full.
pub fn renderer_software_t.rest(*self) {
    if self.buffers.len() <= 1 { self.surface.rest() }
}

pub fn renderer_software_t.wake(*self) {
    if !self.surface.wake() { self.state.stale = true }
}

// Presenter::frame's `paint`: the next frame is drawn into `base`, `stride` pixels a row, the memory of buffer `index` of a
// window. It is as the frame drawn there last left it unless `kept` is false. The renderer's own pixels go with the first.
pub fn renderer_software_t.draw_into(*self, int index, anyptr base, int stride, bool kept):void {
    if !self.lends {
        self.lends = true
        self.pixels.deinit()
    }
    for self.buffers.len() <= index {
        self.buffers.push(vec<u32>.alloc(&ac.heap, 0 as u32, 0))
        self.surfaces.push(null)
        self.buffer_drawn.push(0 as u64)
    }
    var surface = self.surfaces[index]
    if surface == null || surface.base != base || surface.pitch != stride * 4 {
        self.buffers[index].deinit()
        surface = surface_over(base, stride, self.width as int, self.height as int)
        self.take_surface(index, surface, stride * (self.height as int))
        self.buffer_drawn[index] = 0 as u64
    }
    if !kept {
        surface.forget()
        self.buffer_drawn[index] = 0 as u64
    }
    self.pixels = self.buffers[index]
    self.surface = surface
    self.lent = index
}

// Buffer `index` is the `count` pixels of `surface` from now on.
fn renderer_software_t.take_surface(*self, int index, ptr<surface_t> surface, int count):void {
    // `self.surfaces[index] = surface` stores nothing: the compiler's assignment to an element that is a pointer.
    var at = &self.surfaces[index]
    *at = surface
    self.buffers[index] = vec<u32>.alloc(surface, 0 as u32, count)
}

// The end of lending: pixels of its own again, which hold nothing yet.
fn renderer_software_t.own(*self):void {
    var i = 0
    for i < self.buffers.len() {
        self.buffers[i].deinit()
        i += 1
    }
    (&self.buffers as anyptr as ptr<vec_t>).length = 0
    (&self.surfaces as anyptr as ptr<vec_t>).length = 0
    (&self.buffer_drawn as anyptr as ptr<vec_t>).length = 0
    self.lends = false
    self.lent = -1
    self.surface = surface_new(self.width as int, self.height as int)
    self.pixels = vec<u32>.alloc(self.surface, 0 as u32, (self.width as int) * (self.height as int))
    self.state.stale = true
}

// Renderer::draw_frame when no buffer can be had: nothing is drawn, and all of the next frame.
pub fn renderer_software_t.miss_frame(*self):void {
    var plan = self.state.take_frame_plan(self.width, self.height, false, false, 0 as u32, false)
    self.state.take_cover()
    self.state.finish_frame(plan, true, false)
    self.last_skipped = false
}

// Pixels from one row to the next.
fn renderer_software_t.stride(*self):int { return self.surface.pitch / 4 }

// The buffer the next frame goes to, -1 for the renderer's only one.
fn renderer_software_t.next_buffer(*self):int {
    if self.lends && self.lent < 0 && !self.state.keeps_frame() { self.own() }
    if self.lends { return self.lent }
    if self.buffers.len() > 1 { return (self.buffer_last + 1) % self.buffers.len() }
    return -1
}

pub fn renderer_software_t.resize_surface(*self, i32 width, i32 height, f32 scale):void {
    if width <= 0 || height <= 0 || scale <= 0.0 { return }
    self.state.resize_presented(width, height, scale)
    if self.width == width && self.height == height { return }
    self.width = width
    self.height = height
    var count = (width as int) * (height as int)
    if self.lends {
        self.own()
    } else if self.buffers.len() > 1 {
        var index = 0
        for index < self.buffers.len() {
            self.buffers[index].deinit()
            self.take_surface(index, surface_new(width as int, height as int), count)
            self.buffer_drawn[index] = 0 as u64
            index += 1
        }
        self.pixels = self.buffers[self.buffer_last]
        self.surface = self.surfaces[self.buffer_last]
    } else {
        self.pixels.deinit()
        self.surface = surface_new(width as int, height as int)
        self.pixels = vec<u32>.alloc(self.surface, 0 as u32, count)
    }
}

pub fn renderer_software_t.pixel_at(*self, int x, int y):u32 {
    return self.pixels[y * self.stride() + x]
}

// Starts a frame: takes the renderer's per-frame declarations and plans the
// frame through renderer_state. With declared
// damage on an up-to-date target (single-buffer age 1) the partial plan clips
// background/base/painting to the dirty region; a declared scroll/move copies
// pixels with canvas.move_rect before the dirty region is repainted. Without
// damage (or when the plan chooses a full redraw) the whole buffer is cleared
// and repainted as before.
pub fn renderer_software_t.begin(*self):frame_t {
    self.wake()
    var target_buffer = self.next_buffer()
    var use_age = false
    var age = 0 as u32
    if target_buffer >= 0 {
        var drawn = self.buffer_drawn[target_buffer]
        if drawn != 0 as u64 {
            var a = (self.serial + 1 as u64) - drawn
            if a > 0 as u64 {
                age = a as u32
                if !self.state.stale && self.state.has_damage { use_age = true }
            }
        }
    } else if !self.state.stale && self.state.has_damage {
        use_age = true
        age = 1 as u32
    }
    if use_age {
        self.plan = self.state.take_frame_plan(self.width, self.height, self.has_wall(), true, age, true)
    } else if target_buffer >= 0 {
        self.plan = self.state.take_frame_plan(self.width, self.height, self.has_wall(), false, 0 as u32, true)
    } else {
        self.plan = self.state.take_frame_plan(self.width, self.height, self.has_wall(), false, 0 as u32, false)
    }
    self.last_partial = false
    self.last_skipped = false
    self.last_had_move = false
    self.pending_buffer = -1
    var all = irect_new(0, 0, self.width, self.height)
    var dirty = all
    var bg = self.state.background
    if self.state.transparent { bg = 0 as u32 }
    var cover = self.state.take_cover()
    if !self.plan.skip && target_buffer >= 0 {
        self.pixels = self.buffers[target_buffer]
        self.surface = self.surfaces[target_buffer]
        self.pending_buffer = target_buffer
    }
    var canvas = self.canvas()
    if self.plan.skip {
        self.last_skipped = true
        var empty = irect_new(0, 0, 0, 0)
        canvas = canvas.limited(empty)
        var fs = frame_t{}
        fs.canvas = canvas
        fs.antialias = self.state.antialias
        fs.opaque = !self.state.transparent
        fs.scale = self.state.scale
        fs.bounds = rect_new(0.0, 0.0, (self.width as f32) / self.state.scale, (self.height as f32) / self.state.scale)
        fs.limit = empty
        fs.opacity = 1.0
        fs.background = bg
        fs.has_glyphs = true
        fs.glyphs = &self.glyphs
        fs.has_strokes = true
        fs.strokes = &self.strokes
        fs.scratch = &self.scratch
        return fs
    }
    // Renderer::draw_frame starts a glyph cache frame only for a frame it draws.
    self.glyphs.note_scale(self.state.scale)
    self.glyphs.new_frame()
    if self.rings != null { self.rings.new_frame() }
    var partial = false
    if self.plan.partial {
        var region = self.plan.region
        var dirty_union = irect_new(0, 0, 0, 0)
        var ri = 0
        for ri < region.count {
            var area = region.rect_at(ri)
            if ri == 0 { dirty_union = area } else { dirty_union = dirty_union.union_rect(area) }
            ri += 1
        }
        if !dirty_union.is_empty() {
            partial = true
            self.last_partial = true
            dirty = dirty_union.intersect(all)
            self.last_dirty = dirty
            if self.plan.has_move {
                self.move_pixels(self.plan.plan_move)
                canvas = self.canvas()
            }
            canvas = canvas.limited(dirty)
        }
    }
    self.fill_background(dirty, bg, cover)
    var f = frame_t{}
    f.canvas = canvas
    f.antialias = self.state.antialias
    f.opaque = !self.state.transparent
    f.scale = self.state.scale
    f.bounds = rect_new(0.0, 0.0, (self.width as f32) / self.state.scale, (self.height as f32) / self.state.scale)
    f.limit = dirty
    f.shift_x = 0
    f.shift_y = 0
    f.opacity = 1.0
    f.background = bg
    f.has_glyphs = true
    f.glyphs = &self.glyphs
    f.has_strokes = true
    f.strokes = &self.strokes
    f.scratch = &self.scratch
    self.frame_extras(&f)
    return f
}

// Multi-rect planned frame start (matching CPUI Renderer::draw_frame):
// prepares buffer rotation, scroll move copy, and up to 3 separate dirty rects
// without merging disjoint dirty rects into a single union bounding box.
// Returns the number of rects to paint (0 when skipped, 1 for full redraw,
// 1..3 for partial redraw). Call frame_for_rect(i) for each i in 0..count,
// then end(true).
pub fn renderer_software_t.begin_planned(*self):int {
    self.wake()
    var target_buffer = self.next_buffer()
    var use_age = false
    var age = 0 as u32
    if target_buffer >= 0 {
        var drawn = self.buffer_drawn[target_buffer]
        if drawn != 0 as u64 {
            var a = (self.serial + 1 as u64) - drawn
            if a > 0 as u64 {
                age = a as u32
                if !self.state.stale && self.state.has_damage { use_age = true }
            }
        }
    } else if !self.state.stale && self.state.has_damage {
        use_age = true
        age = 1 as u32
    }
    if use_age {
        self.plan = self.state.take_frame_plan(self.width, self.height, self.has_wall(), true, age, true)
    } else if target_buffer >= 0 {
        self.plan = self.state.take_frame_plan(self.width, self.height, self.has_wall(), false, 0 as u32, true)
    } else {
        self.plan = self.state.take_frame_plan(self.width, self.height, self.has_wall(), false, 0 as u32, false)
    }
    self.last_partial = false
    self.last_skipped = false
    self.last_had_move = false
    self.last_dirty_count = 0
    self.pass_partial = false
    self.pending_buffer = -1
    var all = irect_new(0, 0, self.width, self.height)
    var bg = self.state.background
    if self.state.transparent { bg = 0 as u32 }
    self.pass_bg = bg
    self.pass_cover = self.state.take_cover()
    if !self.plan.skip && target_buffer >= 0 {
        self.pixels = self.buffers[target_buffer]
        self.surface = self.surfaces[target_buffer]
        self.pending_buffer = target_buffer
    }
    if self.plan.skip {
        self.last_skipped = true
        self.last_dirty = irect_new(0, 0, 0, 0)
        return 0
    }
    // Renderer::draw_frame starts a glyph cache frame only for a frame it draws.
    self.glyphs.note_scale(self.state.scale)
    self.glyphs.new_frame()
    if self.rings != null { self.rings.new_frame() }
    var threads = self.state.threads
    if threads == 0 { threads = renderer_parallel_threads() }
    self.share.next_frame(threads)
    parallel_drawing(true)
    if self.plan.partial {
        var region = self.plan.region
        region.simplify()
        var dirty_union = irect_new(0, 0, 0, 0)
        var count = 0
        var ri = 0
        for ri < region.count && count < REGION_ROOM {
            var area = region.rect_at(ri).intersect(all)
            if !area.is_empty() {
                self.last_dirty_rects[count] = area
                if count == 0 { dirty_union = area } else { dirty_union = dirty_union.union_rect(area) }
                count += 1
            }
            ri += 1
        }
        if count > 0 {
            self.last_partial = true
            self.pass_partial = true
            self.last_dirty_count = count
            self.last_dirty = dirty_union
            if self.plan.has_move {
                self.move_pixels(self.plan.plan_move)
            }
            var pixels = 0
            ri = 0
            for ri < count {
                pixels += self.last_dirty_rects[ri].pixels()
                ri += 1
            }
            self.pass_threads = self.threads_for(pixels)
            return count
        }
    }
    self.take_turn()
    self.last_dirty_rects[0] = all
    self.last_dirty_count = 1
    self.last_dirty = all
    self.pass_threads = self.threads_for(all.pixels())
    self.pass_partial = false
    return 1
}

// Whether the next frame shows a wallpaper (draw_frame's `wall.is_some()`).
fn renderer_software_t.has_wall(*self):bool {
    return !self.state.transparent && self.state.wallpaper != null
}

// Points the frame at the wallpaper and at the base rectangles already filled (Frame::wall,
// Frame::based).
fn renderer_software_t.frame_extras(*self, ptr<frame_t> f) {
    var wall = self.state.wall(self.width as int, self.height as int)
    f.has_wall = wall[0]
    f.wall = wall[1]
    f.based_len = 0
    if !self.state.transparent && self.state.base.len() > 0 {
        f.based = &self.state.base[0] as anyptr as ptr<rect_color_t>
        f.based_len = self.state.base.len()
    }
}

// The background and the base rectangles over `area` with the wallpaper showing through them, but for what `cover`
// hides. The surface knows colors, not images: to it all of this is something drawn over the background.
fn renderer_software_t.fill_wall(*self, irect_t area, u32 background, covered_opt_t cover, wall_t wall) {
    var all = irect_new(0, 0, self.width, self.height)
    self.surface.touch(area)
    var canvas = self.canvas()
    canvas.surface = null
    canvas.threads = renderer_thread_count(self.state.threads, area.pixels())
    var fill = wall.tinted(color_hex(background & 0x00ffffff))
    if area.x0 != 0 || area.y0 != 0 || area.x1 != self.width || area.y1 != self.height {
        canvas = canvas.limited(area)
        canvas.rect(area, background | 0xff000000, area, cover, fill)
        var i = 0
        for i < self.state.base.len() {
            var b = self.state.base[i]
            canvas.rect(b.area, b.color, area, covered_none(), wall.tinted(color_hex(b.color & 0x00ffffff)))
            i += 1
        }
        return
    }
    // With the image, the buffer is still written once.
    var k = fill.k
    var rects = &self.state.wall_rects
    (rects as anyptr as ptr<vec_t>).length = 0
    var bi = 0
    for bi < self.state.base.len() {
        var b = self.state.base[bi]
        rects.push(rect_color_t{area: b.area, color: wall.tinted(color_hex(b.color & 0x00ffffff)).k})
        bi += 1
    }
    if self.state.base.len() == 0 && cover.has {
        canvas.rect(all, k, all, cover, fill)
        return
    }
    // Where the image does not reach, fill as without it first.
    var span = wall.span
    if span.x0 != all.x0 || span.y0 != all.y0 || span.x1 != all.x1 || span.y1 != all.y1 {
        if self.state.base.len() > 0 {
            canvas.fill_layered(background, &self.state.base[0] as anyptr as ptr<rect_color_t>, self.state.base.len())
        } else {
            canvas.fill_layered(background, 0 as anyptr as ptr<rect_color_t>, 0)
        }
    }
    if self.state.wall_row.len() < canvas.width { self.state.wall_row = vec<u32>.alloc(&ac.heap, 0 as u32, canvas.width) }
    var first = 0 as anyptr as ptr<rect_color_t>
    if rects.len() > 0 { first = &(*rects)[0] as anyptr as ptr<rect_color_t> }
    canvas.wall_layered(wall, k, first, rects.len(), &self.state.wall_row[0])
}

// A canvas over the whole frame.
fn renderer_software_t.canvas(*self):canvas_t {
    var canvas = canvas_new(&self.pixels[0], self.width as int, self.height as int, self.stride())
    canvas.alpha = self.state.transparent
    canvas.surface = self.surface
    return canvas
}

// Whether a scroll of `area` (logical pixels) by `dx` and any number of rows copies little: the surface turns, or
// the area is small enough that one thread copies only the columns that differ from row to row.
pub fn renderer_software_t.moves_free(*self, rect_t area, i32 dx):bool {
    if dx != 0 { return false }
    var pixels = area.to_pixels(self.state.scale).intersect(irect_new(0, 0, self.width, self.height)).pixels()
    if self.surface.can_turn() && pixels * 2 >= (self.width as int) * (self.height as int) { return true }
    return renderer_thread_count(self.state.threads, pixels) <= 1
}

// What the next frame draws in `area` (logical pixels) is what this one drew there, `dy` physical rows on. A hint: a
// frame drawn in full turns the surface by as much before it is, so that each row finds its background in place and
// only what was drawn over it is cleared.
pub fn renderer_software_t.turn_next_frame(*self, rect_t area, i32 dy):void {
    self.has_turn = true
    self.turn = renderer_move_t{rect: area.to_pixels(self.state.scale), dx: 0, dy: dy}
}

fn renderer_software_t.take_turn(*self):void {
    if !self.has_turn { return }
    self.has_turn = false
    if self.plan.partial || self.plan.skip { return }
    if self.surface.scroll(&self.pixels, self.turn.rect, self.turn.dy) && self.pending_buffer >= 0 {
        self.buffers[self.pending_buffer] = self.pixels
    }
}

// Moves the pixels of the plan's move: by turning the surface where it can, so that they stay where they are.
fn renderer_software_t.move_pixels(*self, renderer_move_t mv):void {
    self.last_had_move = true
    self.last_move = mv
    if mv.dx == 0 && self.surface.scroll(&self.pixels, mv.rect, mv.dy) {
        if self.pending_buffer >= 0 { self.buffers[self.pending_buffer] = self.pixels }
        return
    }
    var threads = renderer_thread_count(self.state.threads, mv.rect.pixels())
    if mv.dx == 0 && threads <= 1 {
        self.surface.shift_rows(&self.pixels[0], mv.rect, mv.dy)
        return
    }
    self.surface.settle()
    var canvas = self.canvas()
    canvas.threads = threads
    canvas.move_rect(mv.rect, mv.dx, mv.dy)
    self.surface.touch(mv.rect.intersect(irect_new(0, 0, self.width, self.height)))
}

// The background and the base rectangles over `area`, but for what `cover` hides.
fn renderer_software_t.fill_background(*self, irect_t area, u32 background, covered_opt_t cover) {
    if self.has_wall() {
        var wall = self.state.wall(self.width as int, self.height as int)
        if wall[0] {
            self.fill_wall(area, background, cover, wall[1])
            return
        }
    }
    u32 force = 0
    if !self.state.transparent { force = 0xff000000 }
    var px = &self.pixels[0]
    var count = self.state.base.len()
    if count > 0 {
        var layers = &self.state.base[0] as anyptr as ptr<rect_color_t>
        self.surface.paint_layers(px, area, background, layers, count, force)
        return
    }
    if !cover.has || self.state.transparent {
        [rect_color_t; 1] none = [rect_color_t{}]
        self.surface.paint_layers(px, area, background, &none[0], 0, force)
        return
    }
    self.surface.paint_except(px, area, background | force, cover)
}

// Drawing so many pixels, those drawn over again counted again, takes one thread some hundred microseconds. Less than that
// others hardly draw sooner: at 600000 thirteen screens took an M4 0.63 of the time of one before, but 1.5 of the
// processor time, and here 0.70 and 1.08.
const RENDERER_WORTH = 1500000

// How many threads draw a frame that draws `pixels` again: more than one for few of them too when as much is drawn over
// each as in the last frame and that is a lot. Rust goes by the pixels of each rectangle.
fn renderer_software_t.threads_for(*self, int pixels):int {
    var threads = renderer_thread_count(self.state.threads, pixels)
    if threads > 1 || self.state.threads != 0 || self.dirty_before == 0 { return threads }
    if self.drawn_before * pixels / self.dirty_before < RENDERER_WORTH { return threads }
    return renderer_parallel_threads()
}

// The queue that `canvas` draws through, or null when no other thread helps.
fn renderer_software_t.queue_for(*self, ptr<canvas_t> canvas):ptr<frame_pending_t> {
    if canvas.threads <= 1 { return null }
    if self.glyph_queue == null { self.glyph_queue = frame_pending_new() }
    self.glyphs.pending = self.glyph_queue
    self.strokes.queue = self.glyph_queue as anyptr
    return self.glyph_queue
}

// A rectangle is drawn: what the background still owes is written, or queued as all of it.
fn renderer_software_t.finish_rect(*self):void {
    if self.queued {
        self.queued = false
        self.surface.queue = self.glyph_queue as anyptr
        self.surface.settle()
        self.glyph_queue.leave()
    }
    self.surface.settle()
}

// Writes what is queued.
fn renderer_software_t.finish_queue(*self):void {
    self.finish_rect()
    var queue = self.glyph_queue
    if queue != null { queue.land() }
    // What is queued now is the last the helpers are asked for: who is done with it goes to sleep.
    parallel_drawing(false)
    if queue != null {
        queue.flush()
        queue.kept_used = 0
    }
}

// What besides the nodes decides on the pixels of the frame.
fn renderer_software_t.look(*self):u64 {
    var look = text_cache_mix(self.glyphs.revision, f32_bits(self.state.scale) as u64)
    look = text_cache_mix(look, (self.state.antialias.kind * 16 + self.state.antialias.order) as u64)
    var flags = 0
    if !self.state.transparent { flags = 2 }
    return text_cache_mix(look, flags as u64)
}

// Prepares and clears one dirty rectangle from begin_planned(), returning a
// frame_t clipped to that rectangle (exact match with CPUI's per-rect loop).
pub fn renderer_software_t.frame_for_rect(*self, int idx):frame_t {
    // What is queued for the rectangle before stays so: none overlaps another.
    self.finish_rect()
    var all = irect_new(0, 0, self.width, self.height)
    var dirty = self.last_dirty_rects[idx]
    var bg = self.pass_bg
    var cover = self.pass_cover
    var canvas = self.canvas()
    canvas.threads = self.pass_threads
    canvas.share = &self.share
    if self.pass_partial { canvas = canvas.limited(dirty) } else { dirty = all }
    var queue = self.queue_for(&canvas)
    self.surface.waiting = queue as anyptr
    if queue != null {
        self.queued = true
        queue.begin()
        queue.enter(&canvas)
    }
    self.fill_background(dirty, bg, cover)
    if queue != null {
        queue.leave()
        // A large background is written while the frame is gone through.
        queue.queued()
    }
    var f = frame_t{}
    f.canvas = canvas
    f.antialias = self.state.antialias
    f.opaque = !self.state.transparent
    f.scale = self.state.scale
    f.bounds = rect_new(0.0, 0.0, (self.width as f32) / self.state.scale, (self.height as f32) / self.state.scale)
    f.limit = dirty
    f.shift_x = 0
    f.shift_y = 0
    f.opacity = 1.0
    f.background = bg
    f.has_glyphs = true
    if self.glyphs.strips == null { self.glyphs.strips = line_strips_new() }
    // A sixteenth of what the frame takes: with eight times as much no screen is drawn faster (M4), with half of it lists of
    // small text are slower.
    self.glyphs.strip_bytes = (self.width as int) * (self.height as int) / 4
    self.glyphs.strips.follow(self.look())
    f.glyphs = &self.glyphs
    if self.rings == null { self.rings = shadow_rings_new() }
    f.rings = self.rings
    f.has_strokes = true
    f.strokes = &self.strokes
    f.scratch = &self.scratch
    self.frame_extras(&f)
    // renderer.rs draw: `pending: (canvas.threads > 1).then_some(..)`
    f.pending = queue
    return f
}

// A frame that draws nothing, to ask where the text of the next one goes.
pub fn renderer_software_t.measuring_frame(*self, ptr<font_system_t> fonts):frame_t {
    var f = frame_t{}
    f.antialias = self.state.antialias
    f.opaque = !self.state.transparent
    f.scale = self.state.scale
    f.opacity = 1.0
    f.has_glyphs = true
    f.glyphs = &self.glyphs
    f.fonts = fonts
    return f
}

// Renderer::draw_transparent: draws `paint` once on a clear canvas of `width` × `height` logical
// pixels that keeps alpha, at the renderer's scale, and returns it premultiplied. Text is shaped
// with `fonts` (null: none), whose changes the glyphs take up first.
pub fn renderer_software_t.draw_transparent(*self, f32 width, f32 height, ptr<font_system_t> fonts, fn(ptr<frame_t>):void paint):snapshot_t {
    var s = self.state.scale
    var fw = libc.roundf(width * s)
    if !(fw > 0.0) { fw = 0.0 }
    var fh = libc.roundf(height * s)
    if !(fh > 0.0) { fh = 0.0 }
    var w = fw as int
    var h = fh as int
    // Clear, and drawn once: the canvas keeps alpha.
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, w * h)
    if fonts != null && self.glyphs.sync_fonts(fonts) { self.state.stale = true }
    self.glyphs.note_scale(self.state.scale)
    self.glyphs.new_frame()
    if w > 0 && h > 0 {
        var canvas = canvas_new_len(&pixels[0], w * h, w, h, w)
        canvas.alpha = true
        canvas.threads = renderer_thread_count(self.state.threads, w * h)
        var f = frame_t{}
        f.canvas = canvas
        f.antialias = self.state.antialias
        f.opaque = false
        f.scale = s
        f.bounds = rect_new(0.0, 0.0, width, height)
        f.limit = irect_new(0, 0, w as i32, h as i32)
        f.opacity = 1.0
        f.background = 0
        f.has_glyphs = true
        f.glyphs = &self.glyphs
        f.has_strokes = true
        f.strokes = &self.strokes
        f.scratch = &self.scratch
        f.fonts = fonts
        if canvas.threads > 1 {
            if self.glyph_queue == null { self.glyph_queue = frame_pending_new() }
            self.glyphs.pending = self.glyph_queue
            f.pending = self.glyph_queue
        }
        paint(&f)
        f.flush()
        if self.glyph_queue != null { self.glyph_queue.flush() }
        self.glyphs.free_outlines()
    }
    return snapshot_t{pixels: pixels, width: w as u32, height: h as u32}
}

// Commits the frame started by begin(): clears one-frame base declarations,
// records history, and clears stale when the frame painted (`ran`). A skipped
// frame (empty damage on a retained buffer) does no history rotation, like
// draw_frame's early return.
pub fn renderer_software_t.end(*self, bool ran) {
    self.finish_queue()
    self.glyphs.free_outlines()
    self.surface.waiting = null
    if self.plan.skip {
        return
    }
    self.drawn_before = self.surface.drawn
    self.surface.drawn = 0
    self.dirty_before = 0
    var i = 0
    for i < self.last_dirty_count {
        self.dirty_before += self.last_dirty_rects[i].pixels()
        i += 1
    }
    self.state.finish_frame(self.plan, true, ran)
    self.serial += 1 as u64
    if self.pending_buffer >= 0 {
        var k = self.pending_buffer
        self.buffer_drawn[k] = self.serial
        self.buffer_last = k
        self.pending_buffer = -1
        self.lent = -1
    }
}

// Presentation copy: a snapshot with its own pixel vector (the caller may keep
// it after the next frame overwrites the live buffer).
pub fn renderer_software_t.present_copy(*self):snapshot_t {
    if self.lends { return self.snapshot() }
    var n = (self.width as int) * (self.height as int)
    var copy = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var i = 0
    for i < n {
        copy[i] = self.pixels[i]
        i += 1
    }
    return snapshot_t{pixels: copy, width: self.width as u32, height: self.height as u32}
}

// Straight RGBA8 bytes (not premultiplied) of the current live pixels, for
// png_encode / clipboard-style callers: 0xAARRGGBB -> R,G,B,A.
pub fn renderer_software_t.snapshot_rgba(*self):vec<u8> {
    var shot = self.snapshot()
    var n = shot.pixels.len()
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, n * 4)
    var i = 0
    for i < n {
        var p = shot.pixels[i]
        out[i * 4] = ((p >> 16) & 255) as u8
        out[i * 4 + 1] = ((p >> 8) & 255) as u8
        out[i * 4 + 2] = (p & 255) as u8
        out[i * 4 + 3] = ((p >> 24) & 255) as u8
        i += 1
    }
    if self.lends { shot.pixels.deinit() }
    return out
}

// PNG bytes of the current frame through image/png_encode.x.
pub fn renderer_software_t.snapshot_png(*self):vec<u8> {
    var rgba = self.snapshot_rgba()
    var png = png_encode(self.width as u32, self.height as u32, &rgba[0] as anyptr, rgba.len())
    rgba.deinit()
    return png
}
