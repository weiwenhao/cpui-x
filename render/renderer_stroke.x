mod render

import libc
import allocator as ac

// Port of the stroke geometry helpers of cpui-render/src/vector.rs and the
// StrokeCache key of cpui-render/src/cache.rs that do not need a native
// rasterizer:
//
//   * push_arc / push_dot / dot / write_stroke: turning the Stroke primitives
//     (Line, Circle, Arc) of draw/canvas.rs into path verbs and points, with
//     round caps and joins at `width * scale` (Frame::stroke always strokes
//     with zeno::Cap::Round / zeno::Join::Round, see vector.rs::round_stroke),
//   * StrokeCache::get's quantization key and FxHash, relative to the mask
//     origin, so cached coverage masks match direct strokes,
//   * the cache limits (STROKE_CACHE_BYTES / STROKE_CACHE_MAX_PIXELS).
//
// Native zeno rasterization (zeno::Mask / zeno::Stroke, stroke_coverage,
// rasterize_stroke_mask, draw_strokes_direct) is the remaining backend hook,
// as is the HashMap-backed Generations store: `renderer_stroke_cache_key`
// produces the exact key those would use.

// Largest cached mask in pixels; larger strokes rarely repeat.
pub const RENDERER_STROKE_CACHE_MAX_PIXELS = 4096

// Soft byte limit of a stroke mask generation.
pub const RENDERER_STROKE_CACHE_BYTES = 524288

// Steps per physical pixel when quantizing coordinates.
pub const RENDERER_STROKE_CACHE_QUANTUM = 64

// Steps per radian: under 1/64 pixel apart at radius 64.
pub const RENDERER_STROKE_CACHE_ANGLE_QUANTUM = 4096

// Strokes reaching no further than this from where they start, in physical
// pixels, are dots (vector.rs::DOT).
pub fn renderer_stroke_dot_reach():f32 { return 0.05 }

fn renderer_stroke_tau():f32 { return 6.2831855 }
fn renderer_stroke_frac_pi_2():f32 { return 1.5707964 }

fn renderer_stroke_abs(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn renderer_stroke_f32_bits(f32 v):u32 {
    var p = &v as anyptr as ptr<u32>
    return *p
}

fn renderer_stroke_finite(f32 v):bool {
    var bits = renderer_stroke_f32_bits(v)
    return (bits & 0x7f800000) != 0x7f800000
}

fn renderer_stroke_rem_euclid(f32 a, f32 b):f32 {
    var r = libc.fmodf(a, b)
    if r < 0.0 { r += b }
    return r
}

// vector.rs::near: within `reach` in both axes.
fn renderer_stroke_near(vpoint_t a, vpoint_t b, f32 reach):bool {
    return renderer_stroke_abs(a.x - b.x) <= reach && renderer_stroke_abs(a.y - b.y) <= reach
}

// vector.rs::push_dot: a subpath of no length, closed, which strokes as its
// caps: a dot with round ones, a square with square ones and nothing with
// butt ones. The rasterizer drops segments shorter than a hundredth of a
// pixel, and the caps of a subpath made of them.
pub fn renderer_stroke_push_dot(ptr<vec<u8>> verbs, ptr<vec<vpoint_t>> points, vpoint_t at) {
    (*verbs).push(PATH_VERB_MOVE_TO)
    (*verbs).push(PATH_VERB_CLOSE)
    (*points).push(at)
}

// Appends a circular arc approximated with at most 4 cubic Bezier segments
// (max 90 degrees each), exactly as vector.rs::push_arc (also used by
// Path::arc and rounded rectangles in vector.x).
//
// When `connect` is true, connects with LineTo from the current point;
// otherwise starts a new subpath with MoveTo. When `close_full` is true and
// the arc covers a full turn, closes the loop so stroked circles have no cap
// seam.
pub fn renderer_stroke_push_arc(ptr<vec<u8>> verbs, ptr<vec<vpoint_t>> points, f32 cx, f32 cy, f32 radius, f32 from, f32 to, bool connect, bool close_full) {
    if !renderer_stroke_finite(radius) || radius < 0.0 || !renderer_stroke_finite(from) || !renderer_stroke_finite(to) {
        return
    }
    if radius == 0.0 {
        var p = vpoint_new(cx, cy)
        if connect {
            (*verbs).push(PATH_VERB_LINE_TO)
            (*points).push(p)
        } else {
            (*verbs).push(PATH_VERB_MOVE_TO)
            (*points).push(p)
            (*verbs).push(PATH_VERB_LINE_TO)
            (*points).push(p)
        }
        return
    }
    var tau = renderer_stroke_tau()
    var span = to - from
    var from_mod = renderer_stroke_rem_euclid(renderer_stroke_rem_euclid(from, tau), tau)
    var full = renderer_stroke_abs(span) >= tau - 0.0001
    if full {
        if span >= 0.0 { span = tau } else { span = -tau }
    }
    var sc0 = sin_cos(from_mod)
    var s0 = sc0[0]
    var c0 = sc0[1]
    var start = vpoint_new(cx + radius * c0, cy + radius * s0)
    if connect {
        (*verbs).push(PATH_VERB_LINE_TO)
    } else {
        (*verbs).push(PATH_VERB_MOVE_TO)
    }
    (*points).push(start)

    if span == 0.0 {
        if !connect {
            (*verbs).push(PATH_VERB_LINE_TO)
            (*points).push(start)
        }
        return
    }

    // ceil of a positive value; the expression is positive here.
    var fseg = renderer_stroke_abs(span) / renderer_stroke_frac_pi_2() - 0.0001
    var cseg = libc.ceilf(fseg) as int
    if cseg < 1 { cseg = 1 }
    var segments = cseg
    var step = span / (segments as f32)
    f32 k = (4.0 / 3.0) * libc.tanf(step / 4.0)

    var sin0 = s0
    var cos0 = c0
    var p0 = start
    var i = 0
    for i < segments {
        var last = i + 1 == segments
        var a1 = from_mod + ((i + 1) as f32) * step
        var sin1 = s0
        var cos1 = c0
        if !(full && last) {
            var sc1 = sin_cos(a1)
            sin1 = sc1[0]
            cos1 = sc1[1]
        }
        var p3 = vpoint_new(cx + radius * cos1, cy + radius * sin1)
        if full && last {
            p3 = start
        }
        var cp1 = vpoint_new(p0.x - k * radius * sin0, p0.y + k * radius * cos0)
        var cp2 = vpoint_new(p3.x + k * radius * sin1, p3.y - k * radius * cos1)
        (*verbs).push(PATH_VERB_CURVE_TO)
        (*points).push(cp1)
        (*points).push(cp2)
        (*points).push(p3)
        sin0 = sin1
        cos0 = cos1
        p0 = p3
        i += 1
    }
    if full && close_full {
        (*verbs).push(PATH_VERB_CLOSE)
    }
}

// vector.rs::dot: the point of `shape` if it is no more than `reach` across.
// Returns (found, point); `point` is meaningless when found is false.
pub fn renderer_stroke_dot(stroke_t shape, f32 reach):(bool, vpoint_t) {
    if shape.kind == STROKE_LINE {
        var from = vpoint_new(shape.x0, shape.y0)
        var to = vpoint_new(shape.x1, shape.y1)
        if renderer_stroke_near(from, to, reach) { return (true, from) }
        return (false, vpoint_t{})
    }
    if shape.kind == STROKE_CIRCLE {
        if shape.r >= 0.0 && shape.r <= reach { return (true, vpoint_new(shape.x0, shape.y0)) }
        return (false, vpoint_t{})
    }
    // Stroke::Arc: a circle small enough, or an arc short enough.
    var small = (shape.r >= 0.0 && shape.r <= reach) || shape.r * (shape.to - shape.from) <= reach
    var scf = sin_cos(shape.from)
    var s = scf[0]
    var c = scf[1]
    var at = vpoint_new(shape.x0 + shape.r * c, shape.y0 + shape.r * s)
    if shape.to >= shape.from && shape.r >= 0.0 && small { return (true, at) }
    return (false, vpoint_t{})
}

fn renderer_stroke_at(ptr<stroke_t> shapes, int i):stroke_t {
    var p = (shapes as anyptr as int + i * @sizeof(stroke_t)) as anyptr as ptr<stroke_t>
    return *p
}

// Vec::clear: emptied, the storage kept.
fn renderer_stroke_clear_verbs(ptr<vec<u8>> verbs) {
    vector_vec_empty(verbs as anyptr)
}

fn renderer_stroke_clear_points(ptr<vec<vpoint_t>> points) {
    vector_vec_empty(points as anyptr)
}

// vector.rs::write_stroke: converts a Stroke primitive into verbs/points,
// drawn at `scale`. The output vectors are replaced (as Rust's clear does).
// Caps and joins are round (Frame::stroke uses round_stroke).
pub fn renderer_stroke_write(stroke_t shape, f32 scale, ptr<vec<u8>> verbs, ptr<vec<vpoint_t>> points) {
    renderer_stroke_clear_verbs(verbs)
    renderer_stroke_clear_points(points)
    var dot = renderer_stroke_dot(shape, renderer_stroke_dot_reach() / scale)
    if dot[0] {
        renderer_stroke_push_dot(verbs, points, dot[1])
        return
    }
    if shape.kind == STROKE_LINE {
        (*verbs).push(PATH_VERB_MOVE_TO)
        (*points).push(vpoint_new(shape.x0, shape.y0))
        (*verbs).push(PATH_VERB_LINE_TO)
        (*points).push(vpoint_new(shape.x1, shape.y1))
        return
    }
    if shape.kind == STROKE_CIRCLE {
        renderer_stroke_push_arc(verbs, points, shape.x0, shape.y0, shape.r, 0.0, renderer_stroke_tau(), false, true)
        return
    }
    if shape.to >= shape.from {
        renderer_stroke_push_arc(verbs, points, shape.x0, shape.y0, shape.r, shape.from, shape.to, false, true)
    }
}

fn renderer_stroke_q(f32 v):i32 {
    return libc.roundf(v * (RENDERER_STROKE_CACHE_QUANTUM as f32)) as i32
}

fn renderer_stroke_a(f32 v):i32 {
    return libc.roundf(v * (RENDERER_STROKE_CACHE_ANGLE_QUANTUM as f32)) as i32
}

// StrokeCache::get's key computation: quantizes width and shapes relative to
// the mask origin (the top left of `stroke_area`) and hashes them with the
// FxHasher of cache.rs. Returns (cacheable, hash).
//
// The mask coordinates are physical pixels: width and radius are multiplied
// by scale; coordinates are multiplied by scale and offset by the area origin.
// `area_out` receives the physical mask area and `key_out` the quantized key
// (width, then 5 or 6 entries per shape: Line = 0 + 4 coordinates, Circle =
// 1 + center + radius, Arc = 2 + center + radius + quantized start and
// clamped span). Not cacheable when `shapes` is empty or `area.pixels()` is
// over RENDERER_STROKE_CACHE_MAX_PIXELS.
pub fn renderer_stroke_cache_key(ptr<stroke_t> shapes, int count, f32 width, f32 scale, ptr<irect_t> area_out, ptr<vec<i32>> key_out):(bool, u64) {
    [irect_t; 1] area_box = [irect_t{}]
    if !stroke_area(&area_box[0], shapes, count, width, scale) { return (false, 0 as u64) }
    var area = area_box[0]
    if area.pixels() > RENDERER_STROKE_CACHE_MAX_PIXELS { return (false, 0 as u64) }
    var ox = area.x0 as f32
    var oy = area.y0 as f32
    // StrokeCache::scratch: cleared, not made again.
    var key = key_out
    vector_vec_empty(key as anyptr)
    key.push(renderer_stroke_q(width * scale))
    var i = 0
    for i < count {
        var s = renderer_stroke_at(shapes, i).wrapped()
        if s.kind == STROKE_LINE {
            key.push(0)
            key.push(renderer_stroke_q(s.x0 * scale - ox))
            key.push(renderer_stroke_q(s.y0 * scale - oy))
            key.push(renderer_stroke_q(s.x1 * scale - ox))
            key.push(renderer_stroke_q(s.y1 * scale - oy))
        } else if s.kind == STROKE_CIRCLE {
            key.push(1)
            key.push(renderer_stroke_q(s.x0 * scale - ox))
            key.push(renderer_stroke_q(s.y0 * scale - oy))
            key.push(renderer_stroke_q(s.r * scale))
        } else {
            var tau = renderer_stroke_tau()
            var span = s.to - s.from
            if span < 0.0 { span = 0.0 }
            if span > tau { span = tau }
            key.push(2)
            key.push(renderer_stroke_q(s.x0 * scale - ox))
            key.push(renderer_stroke_q(s.y0 * scale - oy))
            key.push(renderer_stroke_q(s.r * scale))
            key.push(renderer_stroke_a(s.from))
            key.push(renderer_stroke_a(span))
        }
        i += 1
    }
    var hasher = fx_hasher_new()
    hasher.write_usize(key.len())
    if key.len() > 0 { hasher.write(&(*key)[0] as anyptr, key.len() * 4) }
    var hash = hasher.finish()
    (*area_out).x0 = area.x0
    (*area_out).y0 = area.y0
    (*area_out).x1 = area.x1
    (*area_out).y1 = area.y1
    return (true, hash)
}

// ---------------------------------------------------------------------------
// Stroke mask cache (cache.rs StrokeCache + Generations<u64, StrokeMask>)
// ---------------------------------------------------------------------------

pub type renderer_stroke_cache_entry_t = struct {
    u64 hash
    irect_t area       // stores mask width/height in x1/y1 semantics via width()/height()
    vec<i32> key
    vec<u8> data
}

// Where the entries of a generation are by their hash: open addressed, an entry's index + 1, 0 for none.
type renderer_stroke_index_t = struct {
    vec<i32> slots
    int used
}

fn renderer_stroke_index_new():renderer_stroke_index_t {
    return renderer_stroke_index_t{slots: vec<i32>.alloc(&ac.heap, 0 as i32, 0)}
}

fn renderer_stroke_index_first(u64 hash, int mask):int {
    return ((hash ^ (hash >> 32)) & (mask as u64)) as int
}

// The entry of `hash` with `key`, or with any when it is null; -1 for none.
fn renderer_stroke_index_t.find(*self, ptr<vec<renderer_stroke_cache_entry_t>> entries, u64 hash, ptr<vec<i32>> key):int {
    if self.used == 0 { return -1 }
    var mask = self.slots.len() - 1
    var at = renderer_stroke_index_first(hash, mask)
    for self.slots[at] != 0 {
        var i = self.slots[at] as int - 1
        var e = &(*entries)[i]
        if e.hash == hash && e.key.len() > 0 && ((key as anyptr) == null || renderer_stroke_key_eq(&e.key, key)) { return i }
        at = (at + 1) & mask
    }
    return -1
}

fn renderer_stroke_index_t.place(*self, u64 hash, int i):void {
    var mask = self.slots.len() - 1
    var at = renderer_stroke_index_first(hash, mask)
    for self.slots[at] != 0 {
        at = (at + 1) & mask
    }
    self.slots[at] = (i + 1) as i32
    self.used += 1
}

// Adds the last of `entries`.
fn renderer_stroke_index_t.add(*self, ptr<vec<renderer_stroke_cache_entry_t>> entries):void {
    var last = (*entries).len() - 1
    if (self.used + 1) * 2 > self.slots.len() {
        var n = self.slots.len() * 2
        if n < 64 { n = 64 }
        self.slots.deinit()
        self.slots = vec<i32>.alloc(&ac.heap, 0 as i32, n)
        self.used = 0
        var i = 0
        for i < last {
            self.place((*entries)[i].hash, i)
            i += 1
        }
    }
    self.place((*entries)[last].hash, last)
}

pub type renderer_stroke_cache_t = struct {
    vec<renderer_stroke_cache_entry_t> new_entries
    vec<renderer_stroke_cache_entry_t> old_entries
    renderer_stroke_index_t new_index
    renderer_stroke_index_t old_index
    // StrokeCache::scratch: the quantized shape of the call.
    vec<i32> scratch
    int bytes
    int cap
    int hard
    // Where masks may wait to be drawn, a ptr<frame_pending_t>, or null.
    anyptr queue
}

pub type renderer_stroke_mask_result_t = struct {
    bool ok
    // renderer_stroke_cache_known finds the mask by it.
    u64 hash
    irect_t area
    ptr<u8> mask
}

pub fn renderer_stroke_cache_new():renderer_stroke_cache_t {
    var c = renderer_stroke_cache_t{}
    c.new_entries = vec<renderer_stroke_cache_entry_t>.alloc(&ac.heap, renderer_stroke_cache_entry_t{}, 0)
    c.old_entries = vec<renderer_stroke_cache_entry_t>.alloc(&ac.heap, renderer_stroke_cache_entry_t{}, 0)
    c.new_index = renderer_stroke_index_new()
    c.old_index = renderer_stroke_index_new()
    c.scratch = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    c.bytes = 0
    c.cap = RENDERER_STROKE_CACHE_BYTES
    c.hard = RENDERER_STROKE_CACHE_BYTES
    return c
}

fn renderer_stroke_cache_clear_vec(ptr<vec<renderer_stroke_cache_entry_t>> v) {
    var i = 0
    for i < (*v).len() {
        var e = (*v)[i]
        e.key.deinit()
        e.data.deinit()
        i += 1
    }
    (*v).deinit()
    *v = vec<renderer_stroke_cache_entry_t>.alloc(&ac.heap, renderer_stroke_cache_entry_t{}, 0)
}

// Before masks go: what is queued with them is drawn.
fn renderer_stroke_cache_t.flush(*self) {
    if self.queue == null { return }
    var queue = self.queue as ptr<frame_pending_t>
    queue.flush()
}

fn renderer_stroke_cache_swap(ptr<renderer_stroke_cache_t> cache) {
    cache.flush()
    renderer_stroke_cache_clear_vec(&(*cache).old_entries)
    (*cache).old_entries = (*cache).new_entries
    (*cache).new_entries = vec<renderer_stroke_cache_entry_t>.alloc(&ac.heap, renderer_stroke_cache_entry_t{}, 0)
    (*cache).old_index.slots.deinit()
    (*cache).old_index = (*cache).new_index
    (*cache).new_index = renderer_stroke_index_new()
    (*cache).bytes = 0
}

fn renderer_stroke_key_eq(ptr<vec<i32>> a, ptr<vec<i32>> b):bool {
    if (*a).len() != (*b).len() { return false }
    var i = 0
    for i < (*a).len() {
        if (*a)[i] != (*b)[i] { return false }
        i += 1
    }
    return true
}

fn renderer_stroke_entry_cost(ptr<renderer_stroke_cache_entry_t> e):int {
    return (*e).data.len() + (*e).key.len() * 4 + 48
}

fn renderer_stroke_cache_add(ptr<renderer_stroke_cache_t> cache, renderer_stroke_cache_entry_t entry):int {
    (*cache).new_entries.push(entry)
    (*cache).new_index.add(&(*cache).new_entries)
    (*cache).bytes += renderer_stroke_entry_cost(&entry)
    return (*cache).new_entries.len() - 1
}

// Where the mask of `hash` is in the new generation, moved there from the old one (Generations::get_or_insert_with);
// -1 for none. `key` is its own, or null for any.
fn renderer_stroke_cache_find(ptr<renderer_stroke_cache_t> cache, u64 hash, ptr<vec<i32>> key):int {
    var at = (*cache).new_index.find(&(*cache).new_entries, hash, key)
    if at >= 0 { return at }
    at = (*cache).old_index.find(&(*cache).old_entries, hash, key)
    if at < 0 { return -1 }
    var entry = (*cache).old_entries[at]
    // The slot keeps an empty entry, which is never found (no key is empty).
    (*cache).old_entries[at] = renderer_stroke_cache_entry_t{}
    return renderer_stroke_cache_add(cache, entry)
}

// The mask renderer_stroke_cache_get gave with `hash`, `width` by `height`, or null.
fn renderer_stroke_cache_known(ptr<renderer_stroke_cache_t> cache, u64 hash, int width, int height):ptr<u8> {
    if (*cache).bytes > (*cache).hard { renderer_stroke_cache_swap(cache) }
    var at = renderer_stroke_cache_find(cache, hash, null)
    if at < 0 { return null }
    var e = &(*cache).new_entries[at]
    if e.data.len() == 0 || e.area.width() != width || e.area.height() != height { return null }
    return &e.data[0]
}

// Keeps a mask larger than renderer_stroke_cache_get keeps, of the very same strokes only: at `area` for these
// coordinates, not for those a whole number of pixels away.
fn renderer_stroke_cache_exact(ptr<renderer_stroke_cache_t> cache, ptr<stroke_t> shapes, int count, f32 width, f32 scale, irect_t area, ptr<vector_scratch_t> vector):renderer_stroke_mask_result_t {
    if (*cache).bytes > (*cache).hard { renderer_stroke_cache_swap(cache) }
    var hasher = fx_hasher_new()
    hasher.write(shapes as anyptr, count * @sizeof(stroke_t))
    hasher.write_u32(renderer_stroke_f32_bits(width))
    hasher.write_u32(renderer_stroke_f32_bits(scale))
    var hash = hasher.finish()
    var key = vec<i32>.alloc(&ac.heap, -1 as i32, 1)
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, area.width() * area.height())
    frame_stroke_shapes_mask(vector, shapes, count, width, scale, area, &data[0])
    var at = renderer_stroke_cache_add(cache, renderer_stroke_cache_entry_t{hash: hash, area: irect_new(0, 0, area.width() as i32, area.height() as i32), key: key, data: data})
    return renderer_stroke_mask_result_t{ok: true, hash: hash, area: area, mask: &(*cache).new_entries[at].data[0]}
}

// CPUI StrokeCache::get. Returns ok=false when shapes are empty / too large
// (caller rasterizes directly). The returned mask pointer is owned by the
// cache until the next insertion; callers use it immediately for coverage.
pub fn renderer_stroke_cache_get(ptr<renderer_stroke_cache_t> cache, ptr<stroke_t> shapes, int count, f32 width, f32 scale, ptr<vector_scratch_t> vector):renderer_stroke_mask_result_t {
    var out = renderer_stroke_mask_result_t{}
    out.ok = false
    var area = irect_t{}
    var key = &(*cache).scratch
    var kres = renderer_stroke_cache_key(shapes, count, width, scale, &area, key)
    var cacheable = kres[0]
    var hash = kres[1]
    if !cacheable { return out }
    if (*cache).bytes > (*cache).hard { renderer_stroke_cache_swap(cache) }
    var idx = renderer_stroke_cache_find(cache, hash, key)
    if idx < 0 {
        // rasterize_stroke_mask: the key copied, the mask made for `area`.
        var w = area.width()
        var h = area.height()
        var data = vec<u8>.alloc(&ac.heap, 0 as u8, w * h)
        if w > 0 && h > 0 { frame_stroke_shapes_mask(vector, shapes, count, width, scale, area, &data[0]) }
        var copy = vec<i32>.alloc(&ac.heap, 0 as i32, key.len())
        var k = 0
        for k < key.len() {
            copy[k] = (*key)[k]
            k += 1
        }
        var entry = renderer_stroke_cache_entry_t{}
        entry.hash = hash
        entry.area = irect_new(0, 0, w as i32, h as i32)
        entry.key = copy
        entry.data = data
        idx = renderer_stroke_cache_add(cache, entry)
    }
    var hit = &(*cache).new_entries[idx]
    var res = renderer_stroke_mask_result_t{}
    res.ok = true
    res.hash = hash
    res.area = irect_new(area.x0, area.y0, hit.area.width() as i32, hit.area.height() as i32)
    if hit.data.len() > 0 { res.mask = &hit.data[0] as anyptr as ptr<u8> }
    return res
}

pub fn renderer_stroke_cache_new_len(ptr<renderer_stroke_cache_t> cache):int {
    return (*cache).new_entries.len()
}