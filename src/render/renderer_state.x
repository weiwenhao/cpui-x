mod render

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{text_antialias_grayscale, text_antialias_system, text_antialias_t}

// Port of the target-independent state and planning logic of
// cpui-render/src/renderer.rs:
//
//   * Renderer options (background, transparency, text antialias, scale,
//     zoom, threads),
//   * damage_next_frame / scroll_next_frame / cover_next_frame /
//     base_next_frame declarations and their per-frame state,
//   * plan(), left_behind(), thread_count() and the history / stale
//     bookkeeping draw_frame() performs around painting.
//
// Native presentation (winit Window, Presenter, offscreen image rotation,
// GPU surfaces) and the glyph cache are deliberately NOT in this file: they
// are backend hooks. A caller drives one frame as:
//
//   plan = r.take_frame_plan(width, height, wall, has_age, age, true)
//   if plan.skip { return }              // nothing to paint, buffers kept
//   cover = r.take_cover()               // what the background leaves out
//   ... paint plan.region / move plan.moved with the canvas ...
//   r.finish_frame(plan, true, true)
//
// where `plan.region` is the damage to redraw when `plan.partial`, and the
// whole canvas is redrawn otherwise. `plan.moved` is the rectangle to move
// first, in physical pixels.

// At least the number of presentation buffers (renderer.rs HISTORY).
pub const RENDERER_HISTORY = 4

// Damage reaching this many tenths of the window redraws it whole.
pub const RENDERER_PARTIAL_LIMIT = 6

// Smallest redrawn area, in physical pixels, that uses helper threads.
pub const RENDERER_PARALLEL_PIXELS = 2097152

// What a drawn frame changed: the pixels it moved, then the areas it redrew.
// (Rust: Change { damage: Region, moved: Option<Move> }.)
pub type renderer_change_t = struct {
    bool valid
    region_t damage
    bool has_moved
    renderer_move_t moved
}

// The pixels of a rectangle moved by (dx, dy), in physical pixels.
// (Rust: type Move = (IRect, (i32, i32)).)
pub type renderer_move_t = struct {
    irect_t rect
    i32 dx
    i32 dy
}

// Result of plan(): either no partial plan (`valid == false`, redraw whole),
// or the region to redraw plus an optional rectangle to move first.
pub type renderer_plan_t = struct {
    bool valid
    region_t region
    bool has_move
    renderer_move_t moved
}

// A base rectangle declared with base_next_frame: physical area and ARGB.
pub type renderer_base_t = rect_color_t

// What draw_frame() decided for the next frame before painting.
pub type renderer_frame_plan_t = struct {
    // draw_frame returns true without painting: no buffer free / unchanged.
    bool skip
    // Whether the frame was stale (whole redraw).
    bool stale
    // Damage declared and not stale; stored in history on success.
    bool requested
    region_t damage
    // Declared move after the stale filter; stored in history on success.
    bool has_moved
    renderer_move_t moved
    // Whether the partial plan below was chosen (damage under the limit).
    bool partial
    region_t region
    bool has_move
    renderer_move_t plan_move
}

// Renderer state that does not depend on the presentation target or fonts.
pub type renderer_t = struct {
    // Keeps per-pixel alpha in drawn frames.
    bool transparent
    text_antialias_t antialias
    // Physical pixels per logical pixel, including zoom.
    f32 scale
    // The system scale factor, kept apart from zoom to avoid drift.
    f32 display
    f32 zoom
    // 0xAARRGGBB of the background.
    u32 background
    // See cover_next_frame.
    bool has_cover
    rect_t cover
    // Base rectangles for the next frame.
    vec<renderer_base_t> base
    // 0 chooses automatically.
    int threads
    // Declared damage in physical pixels; has_damage false means none.
    bool has_damage
    region_t damage
    // Pixels declared to move next frame.
    bool has_moved_state
    renderer_move_t moved_state
    // Changes of recent frames, [0] the last; valid false means a whole frame.
    [renderer_change_t; 4] history
    // The next frame must be redrawn whole.
    bool stale
    // Physical size of the presentation buffer (image or window surface).
    i32 width
    i32 height
    // See set_wallpaper; windows may share one. Null for none.
    ptr<wallpaper_t> wallpaper
    // The wallpaper's image column of each canvas column and row of each row, the canvas area it
    // covers and the scale they were made for (renderer.rs wall_map, wall_span).
    vec<u32> wall_xmap
    vec<u32> wall_ymap
    irect_t wall_span
    f32 wall_scale
    // The base rectangles with their tinted colors, and a row of colors (wall_rects, row).
    vec<rect_color_t> wall_rects
    vec<u32> wall_row
}

fn renderer_f32_bits(f32 v):u32 {
    var p = &v as anyptr as ptr<u32>
    return *p
}

fn renderer_f32_finite(f32 v):bool {
    var bits = renderer_f32_bits(v)
    return (bits & 0x7f800000) != 0x7f800000
}

fn renderer_abs_f32(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn renderer_abs_i32(i32 v):int {
    if v < 0 { return (-v) as int }
    return v as int
}

fn renderer_irect_eq(irect_t a, irect_t b):bool {
    return a.x0 == b.x0 && a.y0 == b.y0 && a.x1 == b.x1 && a.y1 == b.y1
}

fn renderer_antialias_eq(text_antialias_t a, text_antialias_t b):bool {
    return a.kind == b.kind && a.order == b.order
}

// ---------------------------------------------------------------------------
// Construction and options.
// ---------------------------------------------------------------------------

fn renderer_change_at(ptr<renderer_change_t> history, int i):renderer_change_t {
    var p = (history as anyptr as int + i * @sizeof(renderer_change_t)) as anyptr as ptr<renderer_change_t>
    return *p
}

// Vec::clear: emptied, keeping its memory for the next frame's declarations.
fn renderer_t.clear_base_vec(*self) {
    (&self.base as anyptr as ptr<vec_t>).length = 0
}

// Renderer::with_target state, minus the target. `window_target` selects the
// default text antialias: System for a window, Grayscale for an image.
// `width` x `height` are physical pixels of the presentation buffer.
pub fn renderer_new(color_t background, f32 scale, i32 width, i32 height, bool window_target):renderer_t {
    var r = renderer_t{}
    r.transparent = false
    if window_target {
        r.antialias = text_antialias_system()
    } else {
        r.antialias = text_antialias_grayscale()
    }
    r.scale = scale
    r.display = scale
    r.zoom = 1.0
    r.background = background.argb()
    r.has_cover = false
    r.base = vec<renderer_base_t>.alloc(&ac.heap, renderer_base_t{}, 0)
    r.threads = 0
    r.has_damage = false
    r.damage = region_fine()
    r.has_moved_state = false
    var i = 0
    for i < RENDERER_HISTORY {
        r.history[i] = renderer_change_t{}
        i += 1
    }
    // The first frame draws whole.
    r.stale = true
    r.width = width
    r.height = height
    r.wall_xmap = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    r.wall_ymap = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    r.wall_rects = vec<rect_color_t>.alloc(&ac.heap, rect_color_t{}, 0)
    r.wall_row = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    return r
}

// Renderer::offscreen's state: `(width * scale) as u32` physical pixels,
// grayscale text, whole first frame.
pub fn renderer_offscreen(f32 width, f32 height, f32 scale, color_t background):renderer_t {
    var w = (width * scale) as i32
    var h = (height * scale) as i32
    if w < 0 { w = 0 }
    if h < 0 { h = 0 }
    return renderer_new(background, scale, w, h, false)
}

// Renderer::is_transparent.
pub fn renderer_t.is_transparent(self):bool { return self.transparent }

// Renderer::is_invalidated.
pub fn renderer_t.is_invalidated(self):bool { return self.stale }

// Renderer::invalidate: redraws the whole next frame.
pub fn renderer_t.invalidate(*self) { self.stale = true }

// Whether the frame declared changes nothing, so that a target that has the last one needs none.
pub fn renderer_t.keeps_frame(*self):bool { return !self.stale && self.has_damage && self.damage.area() == 0 }

// Renderer::set_transparent (Image target arm; the presenter's effective
// transparency is a backend concern).
pub fn renderer_t.set_transparent(*self, bool transparent) {
    if transparent != self.transparent { self.stale = true }
    self.transparent = transparent
}

// Renderer::set_background: cheap when unchanged, so it may be set every
// frame.
pub fn renderer_t.set_background(*self, color_t background) {
    var argb = background.argb()
    if self.background != argb {
        self.stale = true
        self.background = argb
    }
}

// Renderer::set_text_antialias.
pub fn renderer_t.set_text_antialias(*self, text_antialias_t antialias) {
    if !renderer_antialias_eq(antialias, self.antialias) { self.stale = true }
    self.antialias = antialias
}

// Renderer::text_antialias.
pub fn renderer_t.text_antialias_value(self):text_antialias_t { return self.antialias }

// Renderer::scale: physical pixels per logical pixel, including the zoom.
pub fn renderer_t.scale_factor(self):f32 { return self.scale }

// Renderer::zoom.
pub fn renderer_t.zoom_factor(self):f32 { return self.zoom }

// Renderer::set_zoom: scales everything drawn; glyphs at the new size.
pub fn renderer_t.set_zoom(*self, f32 zoom) {
    var v = zoom
    if !renderer_f32_finite(v) || v <= 0.0 { v = 1.0 }
    if v == self.zoom { return }
    self.stale = true
    self.scale = self.display * v
    self.zoom = v
}

// The window arm of Renderer::resize: the display scale changes, the zoom is
// kept, and the presentation buffer size is updated. (The presenter's own
// resize and purgeable bookkeeping are backend concerns; offscreen targets
// leave the renderer unchanged in the Rust source.)
pub fn renderer_t.resize_presented(*self, i32 width, i32 height, f32 display_scale) {
    var new_scale = display_scale * self.zoom
    if width != self.width || height != self.height || new_scale != self.scale { self.stale = true }
    self.display = display_scale
    self.scale = new_scale
    self.width = width
    self.height = height
}

// Renderer::with_threads.
pub fn renderer_t.with_threads(*self, int threads) { self.threads = threads }

// Renderer::logical_size: the size of the window or offscreen image in
// logical pixels.
pub fn renderer_t.logical_size(*self):(f32, f32) {
    return ((self.width as f32) / self.scale, (self.height as f32) / self.scale)
}

// ---------------------------------------------------------------------------
// Per-frame declarations.
// ---------------------------------------------------------------------------

// Renderer::cover_next_frame: the next draw covers `rect` with opaque
// content, so the background fill skips it (less one pixel per side).
// Renderer::set_wallpaper: the image surfaces show through (Frame::surface, Frame::base and the
// background), null for none. The next frame draws whole.
pub fn renderer_t.set_wallpaper(*self, ptr<wallpaper_t> wallpaper) {
    self.wallpaper = wallpaper
    self.wall_xmap.deinit()
    self.wall_xmap = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    self.stale = true
}

// Renderer::wallpaper: the background image, null for none.
pub fn renderer_t.wallpaper_of(self):ptr<wallpaper_t> {
    return self.wallpaper
}

// draw_frame's Wall for a `width` x `height` canvas: none when transparent or without an image.
// The map is made again only when the size or the scale changes.
pub fn renderer_t.wall(*self, int width, int height):(bool, wall_t) {
    if self.transparent || self.wallpaper == null || width <= 0 || height <= 0 { return (false, wall_t{}) }
    var wp = self.wallpaper
    if self.wall_xmap.len() != width || self.wall_ymap.len() != height || self.wall_scale != self.scale {
        var map = wp.map(width, height, self.scale)
        self.wall_xmap.deinit()
        self.wall_ymap.deinit()
        self.wall_xmap = map.xs
        self.wall_ymap = map.ys
        self.wall_span = irect_t{x0: map.x0, y0: map.y0, x1: map.x1, y1: map.y1}
        self.wall_scale = self.scale
    }
    return (true, wall_t{px: &wp.px[0], width: wp.width, xmap: &self.wall_xmap[0], ymap: &self.wall_ymap[0], span: self.wall_span, keep: wp.keep()})
}

pub fn renderer_t.cover_next_frame(*self, rect_t rect) {
    self.has_cover = true
    self.cover = rect
}

// Renderer::base_next_frame: declare rectangles Frame::base draws next frame,
// filled with the background. Ignored if any color is not opaque.
pub fn renderer_t.base_next_frame(*self, ptr<frame_base_rect_t> rects, int count) {
    self.clear_base_vec()
    var i = 0
    for i < count {
        var p = (rects as anyptr as int + i * @sizeof(frame_base_rect_t)) as anyptr as ptr<frame_base_rect_t>
        if (*p).color.a < 1.0 { return }
        i += 1
    }
    var scale = self.scale
    i = 0
    for i < count {
        var p = (rects as anyptr as int + i * @sizeof(frame_base_rect_t)) as anyptr as ptr<frame_base_rect_t>
        var item = *p
        self.base.push(renderer_base_t{area: item.rect.to_pixels(scale), color: item.color.argb()})
        i += 1
    }
}

// Renderer::damage_next_frame: only `rect` (logical pixels) changes next
// frame; calls accumulate. Without a declaration the whole frame is redrawn.
pub fn renderer_t.damage_next_frame(*self, rect_t rect) {
    var area = rect.to_pixels_outer(self.scale)
    if !self.has_damage {
        self.has_damage = true
        self.damage = region_fine()
    }
    self.damage.add(area)
}

// Declared base rectangles, as stored (physical area and ARGB).
pub fn renderer_t.base_len(self):int {
    return self.base.len()
}

pub fn renderer_t.base_at(self, int i):renderer_base_t {
    return self.base[i]
}

// Renderer::scroll_next_frame: the pixels in `area` move by `(dx, dy)` next
// frame so they are copied instead of drawn again. Falls back to declaring
// `area` damaged when the move is not whole physical pixels, would not shrink
// the area, a wallpaper shows, or an area was already declared to move.
pub fn renderer_t.scroll_next_frame(*self, rect_t area, f32 dx, f32 dy) {
    if (dx == 0.0 && dy == 0.0) || area.w <= 0.0 || area.h <= 0.0 { return }
    var scale = self.scale
    var sx = dx * scale
    var sy = dy * scale
    var whole_x = renderer_abs_f32(sx - libc.roundf(sx)) < 0.001
    var whole_y = renderer_abs_f32(sy - libc.roundf(sy)) < 0.001
    // Edges between pixels, within rounding error, or the nearest one inside
    // the area.
    var x0 = renderer_scroll_edge(area.x, scale, true)
    var y0 = renderer_scroll_edge(area.y, scale, true)
    var x1 = renderer_scroll_edge(area.right(), scale, false)
    var y1 = renderer_scroll_edge(area.bottom(), scale, false)
    var inner = irect_t{x0: x0, y0: y0, x1: x1, y1: y1}
    var byx = libc.roundf(sx) as i32
    var byy = libc.roundf(sy) as i32
    var copied = !self.has_moved_state && whole_x && whole_y &&
        renderer_abs_i32(byx) < inner.width() && renderer_abs_i32(byy) < inner.height()
    if !copied {
        self.damage_next_frame(area)
        return
    }
    self.has_moved_state = true
    self.moved_state = renderer_move_t{rect: inner, dx: byx, dy: byy}
    var outer = area.to_pixels_outer(scale)
    var part_top = irect_t{x0: outer.x0, y0: outer.y0, x1: outer.x1, y1: inner.y0}
    var part_bottom = irect_t{x0: outer.x0, y0: inner.y1, x1: outer.x1, y1: outer.y1}
    var part_left = irect_t{x0: outer.x0, y0: outer.y0, x1: inner.x0, y1: outer.y1}
    var part_right = irect_t{x0: inner.x1, y0: outer.y0, x1: outer.x1, y1: outer.y1}
    [irect_t; 2] behind = [irect_t{}, irect_t{}]
    renderer_left_behind(inner, byx, byy, &behind[0])
    var k = 0
    for k < 2 {
        var strip = behind[k]
        if !strip.is_empty() { self.add_damage(strip) }
        k += 1
    }
    if !part_top.is_empty() { self.add_damage(part_top) }
    if !part_bottom.is_empty() { self.add_damage(part_bottom) }
    if !part_left.is_empty() { self.add_damage(part_left) }
    if !part_right.is_empty() { self.add_damage(part_right) }
}

fn renderer_t.add_damage(*self, irect_t strip) {
    if !self.has_damage {
        self.has_damage = true
        self.damage = region_fine()
    }
    self.damage.add(strip)
}

// `edge` in scroll_next_frame: an edge on a pixel boundary is rounded; one
// inside a pixel is the nearest boundary inside the area (ceil for the start,
// floor for the end).
fn renderer_scroll_edge(f32 v, f32 scale, bool ceil_in):i32 {
    var scaled = v * scale
    if renderer_abs_f32(scaled - libc.roundf(scaled)) < 0.001 {
        return pixel_round(scaled)
    }
    if ceil_in { return pixel(libc.ceilf(scaled)) }
    return pixel(libc.floorf(scaled))
}

// ---------------------------------------------------------------------------
// Planning (renderer.rs::plan, left_behind, thread_count).
// ---------------------------------------------------------------------------

// The parts of `rect` that moving its pixels by `(dx, dy)` leaves behind:
// out[0] the rows, out[1] the columns. Fixed-array returns are avoided
// because this Nax version miscompiles them.
pub fn renderer_left_behind(irect_t rect, i32 dx, i32 dy, ptr<irect_t> out) {
    var rows = irect_t{}
    if dy > 0 {
        rows = irect_t{x0: rect.x0, y0: rect.y0, x1: rect.x1, y1: rect.y0 + dy}
    } else {
        rows = irect_t{x0: rect.x0, y0: rect.y1 + dy, x1: rect.x1, y1: rect.y1}
    }
    var columns = irect_t{}
    if dx > 0 {
        columns = irect_t{x0: rect.x0, y0: rect.y0, x1: rect.x0 + dx, y1: rect.y1}
    } else {
        columns = irect_t{x0: rect.x1 + dx, y0: rect.y0, x1: rect.x1, y1: rect.y1}
    }
    var p0 = (out as anyptr as int) as anyptr as ptr<irect_t>
    var p1 = (out as anyptr as int + @sizeof(irect_t)) as anyptr as ptr<irect_t>
    *p0 = rows
    *p1 = columns
}

// Threads to draw `pixels` with: `threads` if set, else helpers for a large
// enough area. Nax has no helper-thread pool yet (parallel_bands.x only
// models the band math), so the pool count defaults to the caller alone; the
// `_with` form takes the pool's usable thread count explicitly.
pub fn renderer_parallel_threads():int { return parallel_threads_count() }

pub fn renderer_thread_count(int threads, int pixels):int {
    return renderer_thread_count_with(threads, pixels, renderer_parallel_threads())
}

pub fn renderer_thread_count_with(int threads, int pixels, int pool_threads):int {
    if threads != 0 { return threads }
    if pixels >= RENDERER_PARALLEL_PIXELS {
        if pool_threads < 1 { return 1 }
        return pool_threads
    }
    return 1
}

// Plans how to bring a buffer `age` frames old up to a frame that moves
// `moved` and redraws `damage`: the areas to redraw, and the pixels to move
// first. `valid == false` redraws everything.
//
// When every frame that moves pixels moves the same rectangle, their moves add
// up to one, and what an earlier frame redrew inside it moves along with the
// later frames. Otherwise, and with a wallpaper, which stays in place behind
// the content, the moved rectangles are redrawn.
//
// `age` counts frames: has_age false (no age, the buffer was never drawn) and
// age <= 1 (already up to date) redraw everything, as does an age older than
// the history. History is newest first.
pub fn renderer_plan(region_t damage, bool has_moved, renderer_move_t moved, bool has_age, u32 age, bool wall, irect_t all, ptr<renderer_change_t> history, int history_count):renderer_plan_t {
    var out = renderer_plan_t{}
    if !has_age { return out }
    if age < 1 { return out }
    var missed = age - 1
    if missed > (history_count as u32) { return out }
    var missed_count = missed as int
    var i = 0
    for i < missed_count {
        if !renderer_change_at(history, i).valid { return out }
        i += 1
    }
    var region = damage
    // Moves of this frame then of the missed frames, in that order.
    var has_any_move = false
    var first_rect = irect_t{}
    if has_moved {
        has_any_move = true
        first_rect = moved.rect
    }
    i = 0
    for i < missed_count {
        var change = renderer_change_at(history, i)
        if change.has_moved && !has_any_move {
            has_any_move = true
            first_rect = change.moved.rect
        }
        i += 1
    }
    var shared = false
    var shared_rect = irect_t{}
    if has_any_move && !wall {
        var same = true
        if has_moved && !renderer_irect_eq(moved.rect, first_rect) { same = false }
        i = 0
        for i < missed_count {
            var change = renderer_change_at(history, i)
            if change.has_moved && !renderer_irect_eq(change.moved.rect, first_rect) { same = false }
            i += 1
        }
        if same {
            shared = true
            shared_rect = first_rect.intersect(all)
        }
    }
    if has_any_move && !shared {
        // Different rectangles (or a wallpaper): redraw every moved rect.
        if has_moved { region.add(moved.rect) }
        i = 0
        for i < missed_count {
            var change = renderer_change_at(history, i)
            if change.has_moved { region.add(change.moved.rect) }
            i += 1
        }
    }
    if !has_any_move || !shared || shared_rect.is_empty() {
        i = 0
        for i < missed_count {
            var change = renderer_change_at(history, i)
            var d = change.damage
            region.merge(d)
            i += 1
        }
        out.valid = true
        out.region = region
        return out
    }
    // Every move shares one rectangle: earlier damage moves along with this
    // frame's move and later ones.
    var byx = 0 as i32
    var byy = 0 as i32
    if has_moved {
        byx = moved.dx
        byy = moved.dy
    }
    i = 0
    for i < missed_count {
        var change = renderer_change_at(history, i)
        var dm = change.damage
        var j = 0
        for j < dm.count {
            var area = dm.rect_at(j)
            var inside = area.intersect(shared_rect)
            if !renderer_irect_eq(inside, area) { region.add(area) }
            region.add(inside.translate(byx, byy).intersect(shared_rect))
            j += 1
        }
        if change.has_moved {
            byx += change.moved.dx
            byy += change.moved.dy
        }
        i += 1
    }
    if renderer_abs_i32(byx) >= shared_rect.width() || renderer_abs_i32(byy) >= shared_rect.height() {
        region.add(shared_rect)
        out.valid = true
        out.region = region
        return out
    }
    out.valid = true
    out.region = region
    if byx != 0 || byy != 0 {
        out.has_move = true
        out.moved = renderer_move_t{rect: shared_rect, dx: byx, dy: byy}
    }
    return out
}

// ---------------------------------------------------------------------------
// Frame planning / finishing (the parts of Renderer::draw_frame around the
// actual paint closure).
// ---------------------------------------------------------------------------

// Takes the frame's damage and move declarations and decides whether to
// redraw partially. `age` / `has_age` describe the target buffer about to be
// painted (offscreen image serial bookkeeping or presenter bufferage);
// `wall` is true when a wallpaper is shown; `target_retains` is true when the
// target can keep an unchanged frame (offscreen images do).
//
// Consumes damage, moved and cover state, exactly like draw_frame's
// `take()` calls. On `skip` the caller returns true without painting; the
// buffer already holds the right pixels.
pub fn renderer_t.take_frame_plan(*self, i32 width, i32 height, bool wall, bool has_age, u32 age, bool target_retains):renderer_frame_plan_t {
    var out = renderer_frame_plan_t{}
    out.stale = self.stale
    if target_retains && self.keeps_frame() {
        self.has_damage = false
        self.damage = region_fine()
        self.has_cover = false
        self.has_moved_state = false
        self.clear_base_vec()
        out.skip = true
        return out
    }
    var declared = self.damage
    var has_declared = self.has_damage
    var declared_moved = self.moved_state
    var has_declared_moved = self.has_moved_state
    self.has_damage = false
    self.damage = region_fine()
    self.has_moved_state = false
    // Declarations are ignored when the whole frame is redrawn anyway.
    if self.stale {
        has_declared = false
        has_declared_moved = false
    }
    out.requested = has_declared
    out.damage = declared
    if has_declared_moved {
        out.has_moved = true
        out.moved = declared_moved
    }
    if has_declared {
        var all = irect_t{x0: 0, y0: 0, x1: width, y1: height}
        var plan = renderer_plan(declared, has_declared_moved, declared_moved, has_age, age, wall, all, &self.history[0], RENDERER_HISTORY)
        var total = (all.x1 as i64) * (all.y1 as i64)
        var area = plan.region.area() as i64
        if plan.valid && area * 10 < total * (RENDERER_PARTIAL_LIMIT as i64) {
            out.partial = true
            out.region = plan.region
            out.has_move = plan.has_move
            out.plan_move = plan.moved
        }
    }
    return out
}

// Takes cover_next_frame's declaration as a canvas Covered: the physical area
// inset by one pixel per side, with square corners. Transparent frames never
// skip the background, so they get no cover. `covered_new` expectations:
// covered_opt_t with `has` false when absent.
pub fn renderer_t.take_cover(*self):covered_opt_t {
    if !self.has_cover { return covered_none() }
    self.has_cover = false
    if self.transparent { return covered_none() }
    var area = self.cover.to_pixels(self.scale)
    area.x0 += 1
    area.y0 += 1
    area.x1 -= 1
    area.y1 -= 1
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    return covered_some(covered_new(area, &radii[0]))
}

// Ends a draw_frame: clears the one-frame base declarations and records the
// change in the history when the frame reached a buffer (`drawn`). `ran` is
// false when the target had no buffer to paint (then the frame stays stale).
pub fn renderer_t.finish_frame(*self, renderer_frame_plan_t plan, bool drawn, bool ran) {
    self.clear_base_vec()
    if drawn && ran {
        var i = RENDERER_HISTORY - 1
        for i > 0 {
            self.history[i] = self.history[i - 1]
            i -= 1
        }
        var change = renderer_change_t{}
        if plan.requested {
            change.valid = true
            change.damage = plan.damage
            change.has_moved = plan.has_moved
            change.moved = plan.moved
        }
        self.history[0] = change
        self.stale = false
    } else if drawn {
        // Nothing of this frame reached a buffer: the next one draws all.
        self.stale = true
    }
}

// History accessors for tests and callers that need to inspect the record.
pub fn renderer_t.history_at(self, int i):renderer_change_t {
    return self.history[i]
}
