mod render

import allocator as ac
import libc

// Shadows already worked out. How strong the shadow of a box is at a pixel does not depend on where the box lies: kept is
// the strength of the pixels at the left and at the right end of its rows, where it fades, and the one between them,
// for the rows at the top and at the bottom; the rows in the middle are all alike. Over a flat color the pixels
// themselves are kept, and copied. Rust works out the distance to the box for every pixel, each time.

type shadow_key_t = struct {
    int width
    int height
    f32 r0
    f32 r1
    f32 r2
    f32 r3
    f32 blur
    // What the pixels kept are made of, or only the opacity of the color when it is their strength that is kept.
    u32 color
    u32 under
    u32 strength
}

// Whether the slope is the same for a larger box: all sums are exact, and the middle is as deep in it as it gets.
fn shadow_key_t.any_size(*self):bool {
    var steps = self.r0 * 256.0
    if self.blur <= 0.0 || steps != libc.floorf(steps) || self.r1 != self.r0 || self.r2 != self.r0 || self.r3 != self.r0 { return false }
    var deep = (libc.ceilf(max_f32(self.r0, self.blur)) as int) + 1
    return self.width / 2 >= deep && self.height > deep * 2 + 1
}

type shadow_ring_t = struct {
    shadow_key_t key
    // The frames it was asked for and drawn in last, and worked out in.
    u32 asked
    u32 used
    u32 made
    // Pixels it reaches beyond the box, and its own size.
    int spread
    int width
    int height
    // Rows at the top and at the bottom that are not as those in the middle, of which one is kept between them.
    int top
    int bottom
    // Pixels kept at the left and at the right end of a row, and from a row to the next.
    int left
    int right
    int cols
    // rows * cols of them, null until it was asked for a second time; and the one between, for each row.
    anyptr ends
    ptr<u32> between
    int bytes
}

const SHADOW_RINGS = 32
// Past so many bytes the ones drawn longest ago go; those not drawn for so many frames go in any case. A panel that opens
// or grows has another shadow each frame.
const SHADOW_RINGS_BYTES = 524288
const SHADOW_RING_AGE = 64
// Pixels of the largest shadow worked out to be kept.
const SHADOW_RING_LARGEST = 4194304

// glyph_op_t.format of a part of one, `area` of which is the box.
const GLYPH_FORMAT_SHADOW = 96

pub type shadow_rings_t = struct {
    vec<shadow_ring_t> places
    int bytes
    u32 frame
    bool off
    // Of the shadow that changed its opacity last.
    shadow_slope_t slope
}

pub fn shadow_rings_new():ptr<shadow_rings_t> {
    var t = libc.malloc(@sizeof(shadow_rings_t) as u64) as ptr<shadow_rings_t>
    *t = shadow_rings_t{places: vec<shadow_ring_t>.alloc(&ac.heap, shadow_ring_t{}, SHADOW_RINGS), frame: 1}
    return t
}

// Off works out every shadow anew (a check that the copies change no pixel).
pub fn shadow_rings_t.set_off(*self, bool off):void { self.off = off }

pub fn shadow_rings_t.kept(*self):int {
    var n = 0
    for var i = 0; i < SHADOW_RINGS; i += 1 {
        if self.places[i].ends != null { n += 1 }
    }
    return n
}

fn shadow_rings_t.new_frame(*self):void {
    self.frame += 1
    var s = &self.places[(self.frame as int) % SHADOW_RINGS]
    if s.ends != null && self.frame - s.used > SHADOW_RING_AGE as u32 { self.drop(s) }
    if self.frame - self.slope.used > SHADOW_RING_AGE as u32 { self.drop_slope() }
}

fn shadow_rings_t.drop_slope(*self):void {
    libc.free(self.slope.at as anyptr)
    self.bytes -= self.slope.bytes()
    self.slope = shadow_slope_t{}
}

fn shadow_rings_t.drop(*self, ptr<shadow_ring_t> s):void {
    if s.ends != null {
        libc.free(s.ends)
        libc.free(s.between as anyptr)
        self.bytes -= s.bytes
    }
    *s = shadow_ring_t{}
}

fn shadow_rings_t.deinit(*self):void {
    for i in 0..SHADOW_RINGS { self.drop(&self.places[i]) }
    self.drop_slope()
    self.places.deinit()
    libc.free(self as anyptr)
}

// Works `s` out, for which others make room. `fades`: it is there in another opacity already.
fn shadow_rings_t.keep(*self, ptr<shadow_ring_t> s, bool fades):void {
    // A shadow that grows is another one each frame: those that only one frame drew, and not the last, go first.
    for i in 0..SHADOW_RINGS {
        var other = &self.places[i]
        if other.ends != null && other.made == other.used && self.frame - other.used > 1 { self.drop(other) }
    }
    s.work_out(self, fades)
    s.made = self.frame
    self.bytes += s.bytes
    for self.bytes > SHADOW_RINGS_BYTES {
        ptr<shadow_ring_t> oldest = null
        var i = 0
        for i < SHADOW_RINGS {
            var other = &self.places[i]
            i += 1
            // One drawn in this frame may be waiting in the queue.
            if other.ends == null || other.used == self.frame || other as anyptr == s as anyptr { continue }
            if oldest == null || other.used < oldest.used { oldest = other }
        }
        if oldest == null { return }
        self.drop(oldest)
    }
}

// The shadow kept for `key`, or null the first time it is asked for.
fn shadow_rings_t.find(*self, ptr<shadow_key_t> key):ptr<shadow_ring_t> {
    ptr<shadow_ring_t> oldest = null
    var fades = false
    // One that grows or shrinks, of a slope that is the same in every size: the one there is, or none is in use.
    var fits = key.strength != 0 && key.any_size()
    if self.slope.at != null && self.frame - self.slope.used <= 1 { fits = fits && self.slope.radius == key.r0 && self.slope.blur == key.blur }
    var i = 0
    for i < SHADOW_RINGS {
        var s = &self.places[i]
        i += 1
        // One that fades in or out: the frame before asked for the same in another opacity.
        if key.strength != 0 && s.key.strength != 0 && s.key.color != key.color && self.frame - s.asked <= 1 {
            var same = s.key
            same.color = key.color
            if libc.memcmp(&same as anyptr, key as anyptr, @sizeof(shadow_key_t) as u64) == 0 { fades = true }
        }
        if fits && self.frame - s.asked == 1 && s.key.strength != 0 && s.key.blur == key.blur && s.key.r0 == key.r0 { fades = true }
        if s.key.color == key.color && s.key.under == key.under && s.key.width == key.width && s.key.height == key.height && libc.memcmp(&s.key as anyptr, key as anyptr, @sizeof(shadow_key_t) as u64) == 0 {
            if s.ends == null { self.keep(s, fades) }
            s.asked = self.frame
            if s.ends == null { return null }
            s.used = self.frame
            return s
        }
        // One drawn in this frame may be waiting in the queue.
        if s.used != self.frame && s.asked != self.frame && (oldest == null || s.asked < oldest.asked) { oldest = s }
    }
    if oldest == null { return null }
    self.drop(oldest)
    oldest.key = *key
    oldest.asked = self.frame
    if !fades { return null }
    self.keep(oldest, true)
    if oldest.ends == null { return null }
    oldest.used = self.frame
    return oldest
}

// The strength of every row at both ends, and in between; then the pixels, if those are to be kept.
fn shadow_ring_t.work_out(*self, ptr<shadow_rings_t> rings, bool fades):void {
    var k = &self.key
    var spread = pixel(libc.ceilf(k.blur)) as int
    var w = k.width + spread * 2
    var h = k.height + spread * 2
    if w * h > SHADOW_RING_LARGEST || w < 8 || h < 3 || k.blur <= 0.0 { return }
    var area = irect_new(spread as i32, spread as i32, k.width as i32, k.height as i32)
    var limit = area.max_radius()
    [f32; 4] radii = [k.r0, k.r1, k.r2, k.r3]
    for var i = 0; i < 4; i += 1 {
        radii[i] = max_f32(min_f32(radii[i], limit), 0.0)
    }
    var center = ((area.y0 + area.y1) as f32) / 2.0
    var falloff = falloff_t{area: area, blur: k.blur, strength: (k.color >> 24) as f32}
    var found = shadow_fade_t{}
    var even = radii[0] == radii[1] && radii[1] == radii[2] && radii[2] == radii[3]
    // Rows further than this from the top and the bottom are deep enough in the box to be as the one in the middle.
    var deep = spread + (libc.ceilf(max_f32(radii[0], k.blur)) as int) + 1
    var done = false
    if even && deep * 2 + 1 < h {
        var slope = rings.slope
        var known = slope.at != null && slope.is_of(&falloff, radii[0], deep, w, h)
        if !known { slope = shadow_slope_new(&falloff, &radii[0], w, h, deep) }
        done = slope.fade(falloff.strength, w, &found)
        if fades && !known {
            rings.drop_slope()
            rings.slope = slope
            rings.bytes += slope.bytes()
        }
        if fades || known { rings.slope.used = rings.frame } else { libc.free(slope.at as anyptr) }
    }
    if !done { shadow_fade_of(&falloff, &radii[0], center, w, h, &found) }
    var strength = found.strength
    var between = found.between
    var top = found.top
    var bottom = found.bottom
    var left = found.left
    var right = found.right
    var cols = left + right
    var rows = top + 1 + bottom
    self.spread = spread
    self.width = w
    self.height = h
    self.top = top
    self.bottom = bottom
    self.left = left
    self.right = right
    self.cols = cols
    self.between = between
    self.ends = strength as anyptr
    self.bytes = rows * (cols + 4)
    if k.strength != 0 { return }
    self.bytes = rows * (cols + 1) * 4
    var ends = libc.malloc((rows * cols * 4) as u64)
    for var i = 0; i < rows * cols; i += 1 {
        var a = *((strength as anyptr as int + i) as anyptr as ptr<u8>)
        *((ends as int + i * 4) as anyptr as ptr<u32>) = mix_pixel(k.under, k.color, a as u32)
    }
    for var i = 0; i < rows; i += 1 {
        var p = (between as anyptr as int + i * 4) as anyptr as ptr<u32>
        *p = mix_pixel(k.under, k.color, *p)
    }
    libc.free(strength as anyptr)
    self.ends = ends
}

// The strength of a shadow where it fades: `left` and `right` pixels at the ends of its rows and the one between them,
// for `top` rows, one of those in the middle and `bottom` rows.
type shadow_fade_t = struct {
    ptr<u8> strength
    ptr<u32> between
    int top
    int bottom
    int left
    int right
}

fn shadow_middle(ptr<falloff_t> falloff):i32 {
    var area = &falloff.area
    return libc.floorf((area.x0 as f32) + ((area.x1 - area.x0) as f32) / 2.0) as i32
}

// Of any shadow `w` by `h` with what it spreads, from all of its rows.
fn shadow_fade_of(ptr<falloff_t> falloff, ptr<f32> radii, f32 center, int w, int h, ptr<shadow_fade_t> out):void {
    var middle = shadow_middle(falloff)
    // How far the ends reach that are not as strong as the middle of the row. At least a vector, to copy whole ones.
    var left = 4
    var right = 4
    for var y = 0; y < h; y += 1 {
        shadow_ring_row(falloff, radii, center, y)
        var peak = falloff.at(middle)
        var first = shadow_partition_lt(*falloff, 0, middle, peak) as int
        var last = shadow_partition_eq(*falloff, middle + 1, w as i32, peak) as int
        if first > left { left = first }
        if w - last > right { right = w - last }
    }
    if left + right > w {
        left = w / 2
        right = w - left
    }
    var cols = left + right
    var strength = libc.malloc((h * cols) as u64) as ptr<u8>
    var between = libc.malloc((h * 4) as u64) as ptr<u32>
    for var y = 0; y < h; y += 1 {
        shadow_ring_row(falloff, radii, center, y)
        for var x = 0; x < cols; x += 1 {
            var at = x
            if x >= left { at = w - cols + x }
            shadow_strength_set(strength, y * cols + x, falloff.at(at as i32))
        }
        *((between as anyptr as int + y * 4) as anyptr as ptr<u32>) = falloff.at(middle)
    }
    // The rows like the one in the middle, of which one is kept.
    var half = h / 2
    var top = half
    for top > 0 && shadow_rows_alike(strength, between, cols, top - 1, half) {
        top -= 1
    }
    var past = half + 1
    for past < h && shadow_rows_alike(strength, between, cols, past, half) {
        past += 1
    }
    libc.memmove((strength as anyptr as int + (top + 1) * cols) as anyptr, (strength as anyptr as int + past * cols) as anyptr, ((h - past) * cols) as u64)
    libc.memmove((between as anyptr as int + (top + 1) * 4) as anyptr, (between as anyptr as int + past * 4) as anyptr, ((h - past) * 4) as u64)
    *out = shadow_fade_t{strength: strength, between: between, top: top, bottom: h - past, left: left, right: right}
}

// What is left of the color of a shadow with the same corners all around, at the pixels of its top left corner: `deep` rows
// and one of those in the middle, each up to where it stays the same. It is the same for every opacity, and for every box
// that is large enough: what fades in is another shadow each frame, of one slope.
type shadow_slope_t = struct {
    ptr<f32> at
    f32 radius
    f32 blur
    int deep
    int cols
    // The box it was worked out for, with its shadow.
    int width
    int height
    u32 used
}

// Whether it is that of a box, `w` by `h` with its shadow. The size does not matter where all sums are exact.
fn shadow_slope_t.is_of(*self, ptr<falloff_t> falloff, f32 radius, int deep, int w, int h):bool {
    if self.radius != radius || self.blur != falloff.blur || self.deep != deep { return false }
    if self.width == w && self.height == h { return true }
    var steps = radius * 256.0
    return steps == libc.floorf(steps) && self.cols == deep + 1 && shadow_middle(falloff) as int >= deep
}

fn shadow_slope_t.bytes(*self):int { return (self.deep + 1) * self.cols * 4 }

fn shadow_slope_new(ptr<falloff_t> falloff, ptr<f32> radii, int w, int h, int deep):shadow_slope_t {
    var middle = shadow_middle(falloff) as int
    var cols = deep + 1
    if middle < deep { cols = middle + 1 }
    var at = libc.malloc(((deep + 1) * cols * 4) as u64) as ptr<f32>
    var i = 0
    for var y = 0; y <= deep; y += 1 {
        var row = y
        if y == deep { row = h / 2 }
        shadow_ring_row(falloff, radii, 0.0, row)
        for var x = 0; x < cols; x += 1 {
            var column = x
            if x == cols - 1 { column = middle }
            *((at as anyptr as int + i * 4) as anyptr as ptr<f32>) = falloff.slope(column as i32)
            i += 1
        }
    }
    return shadow_slope_t{at: at, radius: canvas_f32_at(radii, 0), blur: falloff.blur, deep: deep, cols: cols, width: w, height: h}
}

// The strength for an opacity: the right halves of the rows and the rows at the bottom are mirror images. False when it is
// too narrow for that.
fn shadow_slope_t.fade(*self, f32 opacity, int w, ptr<shadow_fade_t> out):bool {
    var deep = self.deep
    var left = 4
    for var y = 0; y <= deep; y += 1 {
        var peak = falloff_of(opacity, self.get(y, self.cols - 1))
        // The first column as strong as the middle.
        var from = 0
        var to = self.cols - 1
        for from < to {
            var half = (from + to) / 2
            if falloff_of(opacity, self.get(y, half)) < peak { from = half + 1 } else { to = half }
        }
        if from > left { left = from }
    }
    if left * 2 > w || left > self.cols { return false }
    var cols = left * 2
    var most = deep * 2 + 1
    var strength = libc.malloc((most * cols) as u64) as ptr<u8>
    var between = libc.malloc((most * 4) as u64) as ptr<u32>
    for var y = 0; y <= deep; y += 1 {
        for var x = 0; x < left; x += 1 {
            var a = falloff_of(opacity, self.get(y, x))
            shadow_strength_set(strength, y * cols + x, a)
            shadow_strength_set(strength, y * cols + cols - 1 - x, a)
        }
        *((between as anyptr as int + y * 4) as anyptr as ptr<u32>) = falloff_of(opacity, self.get(y, self.cols - 1))
    }
    var top = deep
    for top > 0 && shadow_rows_alike(strength, between, cols, top - 1, deep) {
        top -= 1
    }
    // The row at `top` is as the one in the middle; the others follow it from the inside out.
    for var y = 1; y <= top; y += 1 {
        libc.memcpy((strength as anyptr as int + (top + y) * cols) as anyptr, (strength as anyptr as int + (top - y) * cols) as anyptr, cols as u64)
        *((between as anyptr as int + (top + y) * 4) as anyptr as ptr<u32>) = canvas_u32_at(between, top - y)
    }
    *out = shadow_fade_t{strength: strength, between: between, top: top, bottom: top, left: left, right: left}
    return true
}

fn shadow_slope_t.get(*self, int y, int x):f32 {
    return *((self.at as anyptr as int + (y * self.cols + x) * 4) as anyptr as ptr<f32>)
}

fn shadow_strength_set(ptr<u8> strength, int i, u32 a):void {
    *((strength as anyptr as int + i) as anyptr as ptr<u8>) = a as u8
}

// Turns `falloff` to row `y`, as canvas_t.shadow does.
fn shadow_ring_row(ptr<falloff_t> falloff, ptr<f32> radii, f32 center, int y):void {
    f32 py = (y as f32) + 0.5
    falloff.y = py
    falloff.r0 = corner_radius_ptr(radii, true, py < center)
    falloff.r1 = corner_radius_ptr(radii, false, py < center)
}

fn shadow_rows_alike(ptr<u8> strength, ptr<u32> between, int cols, int a, int b):bool {
    if canvas_u32_at(between, a) != canvas_u32_at(between, b) { return false }
    var p = strength as anyptr as int
    return libc.memcmp((p + a * cols) as anyptr, (p + b * cols) as anyptr, cols as u64) == 0
}

fn canvas_u32_at(ptr<u32> p, int i):u32 {
    return *((p as anyptr as int + i * 4) as anyptr as ptr<u32>)
}

// Draws the part `v` of the shadow of the box `area` on `canvas`: in `color`, unless it has pixels of its own.
fn shadow_ring_t.draw(*self, ptr<canvas_t> canvas, irect_t area, irect_t v, u32 color):void {
    var x = (area.x0 as int) - self.spread
    var y = (area.y0 as int) - self.spread
    var a = v.x0 as int
    var b = v.x1 as int
    var y1 = v.y1 as int
    var stride = canvas.stride
    var inner0 = x + self.left
    var inner1 = x + self.width - self.right
    var mixes = self.key.strength != 0
    var solid = color | 0xff000000
    var size = 4
    if mixes { size = 1 }
    var row = v.y0 as int
    for row < y1 {
        // The rows from here on that are kept as they are, or are all like the one in the middle.
        var at = row - y
        var rows = 0
        var step = self.cols
        if at < self.top {
            rows = self.top - at
        } else if at < self.height - self.bottom {
            rows = self.height - self.bottom - at
            at = self.top
            step = 0
        } else {
            rows = self.height - at
            at = at - (self.height - self.bottom) + self.top + 1
        }
        if rows > y1 - row { rows = y1 - row }
        var kept = self.ends as int + at * self.cols * size
        if a < inner0 {
            var end = b
            if end > inner0 { end = inner0 }
            var to = canvas.span(row as i32, a as i32, end as i32) as anyptr
            var from = (kept + (a - x) * size) as anyptr
            if mixes { mix_coverage_rows(to, from, end - a, solid, 0, rows, stride, step) } else { shadow_ring_copy(to, from, end - a, rows, stride * 4, step * 4) }
        }
        if b > inner1 {
            var start = a
            if start < inner1 { start = inner1 }
            var to = canvas.span(row as i32, start as i32, b as i32) as anyptr
            var from = (kept + (self.left + start - inner1) * size) as anyptr
            if mixes { mix_coverage_rows(to, from, b - start, solid, 0, rows, stride, step) } else { shadow_ring_copy(to, from, b - start, rows, stride * 4, step * 4) }
        }
        var m0 = a
        var m1 = b
        if m0 < inner0 { m0 = inner0 }
        if m1 > inner1 { m1 = inner1 }
        if m0 < m1 {
            // The rows like the one in the middle in one call, the others one by one.
            var each = 1
            if step == 0 { each = rows }
            var i = 0
            for i < rows {
                var line = canvas.span((row + i) as i32, m0 as i32, m1 as i32) as anyptr
                var value = canvas_u32_at(self.between, at + i)
                if mixes { mix_rows(line, m1 - m0, color, value, 0, each, stride * 4) } else { fill_rows(line, m1 - m0, value, each, stride * 4) }
                i += each
            }
        }
        row += rows
    }
}

fn shadow_ring_copy(anyptr to, anyptr from, int count, int rows, int stride, int step):void {
    if count >= 4 {
        copy_rows(to, from, count * 4, rows, stride, step)
        return
    }
    for var y = 0; y < rows; y += 1 {
        for var x = 0; x < count; x += 1 {
            *((to as int + y * stride + x * 4) as anyptr as ptr<u32>) = canvas_u32_at((from as int + y * step) as anyptr as ptr<u32>, x)
        }
    }
}

type shadow_part_t = struct {
    irect_t area
    bool flat
}

// Rows with the same parts covered are at most seven, with two parts beside what is covered.
const SHADOW_PARTS = 14

// Draws a shadow from what is kept of it; false when it has to be worked out.
fn frame_t.draw_kept_shadow(*self, irect_t area, ptr<f32> radii, f32 blur, u32 color, irect_t clip, ptr<covered_opt_t> covered):bool {
    var rings = self.rings
    var surface = self.canvas.surface
    if rings == null || rings.off || surface == null || self.canvas.alpha { return false }
    var spread = pixel(libc.ceilf(blur))
    var v = self.canvas.seen(irect_t{x0: area.x0 - spread, y0: area.y0 - spread, x1: area.x1 + spread, y1: area.y1 + spread}, clip)
    if v.is_empty() { return true }
    [shadow_part_t; 14] parts = [shadow_part_t{}; 14]
    var count = 0
    var under = 0 as u32
    var flat = false
    var rough = false
    var row = v.y0
    for row < v.y1 {
        var next = uncovered_until(covered, row, v.y1)
        var u = uncovered(v, *covered, row)
        var side = 0
        for side < 2 {
            var p = irect_t{x0: u.first.a, y0: row, x1: u.first.b, y1: next}
            if side == 1 {
                p.x0 = u.second.a
                p.x1 = u.second.b
            }
            side += 1
            if p.x0 >= p.x1 { continue }
            if count == SHADOW_PARTS { return false }
            var here = 0 as u32
            var one = surface.flat(p, &here) && (!flat || here == under)
            if one {
                under = here
                flat = true
            } else {
                rough = true
            }
            parts[count].area = p
            parts[count].flat = one
            count += 1
        }
        row = next
    }
    var key = shadow_key_t{
        width: area.width(),
        height: area.height(),
        r0: canvas_f32_at(radii, 0),
        r1: canvas_f32_at(radii, 1),
        r2: canvas_f32_at(radii, 2),
        r3: canvas_f32_at(radii, 3),
        blur: blur,
        color: color,
        under: under,
        strength: 0,
    }
    ptr<shadow_ring_t> pixels = null
    ptr<shadow_ring_t> strength = null
    if flat { pixels = rings.find(&key) }
    // While it fades its pixels are others in each frame, and blended from how strong it is.
    if pixels == null { rough = true }
    if rough {
        key.color = color & 0xff000000
        key.under = 0
        key.strength = 1
        strength = rings.find(&key)
    }
    if rough && strength == null { return false }
    var i = 0
    for i < count {
        var part = &parts[i]
        i += 1
        var ring = strength
        if pixels == null { part.flat = false }
        if part.flat { ring = pixels }
        if self.pending != null {
            self.pending.push_shadow(&self.canvas, ring as anyptr, area, part.area, color, part.flat)
            continue
        }
        if part.flat { surface.cover(part.area) } else { surface.touch(part.area) }
        ring.draw(&self.canvas, area, part.area, color)
    }
    return true
}
