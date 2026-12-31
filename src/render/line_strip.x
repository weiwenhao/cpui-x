mod render

import allocator as ac
import libc
import cpui.src.simd

// Lines of text already drawn: a line drawn again at the same place of a pixel row, in the same color over the same
// flat color, comes out the same, whatever row it stands in. Its pixels are kept as one block and copied, without a
// look at its glyphs. Rust draws the glyphs of every line one by one.
//
// Where nothing else is drawn over the background yet (surface_t.flat) the block is copied without reading what is
// there, and the background under it is not written first. Elsewhere each row is compared with the flat color, and from
// the first row that differs on the glyphs are drawn.

// What a line looks like and where: `px` is null until it was drawn in two frames, so what shows once costs a note.
type line_strip_t = struct {
    // shaped_line_t.id, which no other line has.
    u64 line
    // The bits of the scale it is drawn at (a subtree's own may change each frame), of the x it starts at, and of the
    // part of a row its baseline is below one.
    u32 scale
    u32 origin
    u32 below
    u32 color
    u32 under
    // Some glyph stands above or below the others: `below` counts.
    bool lifted
    // The frames it was asked for and drawn in last.
    u32 asked
    u32 used
    // Where the block is, from the shift of the frame and the row of the baseline.
    i32 left
    i32 top
    i32 width
    i32 height
    // Pixels from a row to the next, of a mask (line_mask.x) the bytes of its blocks; -1 for a line that can not be kept.
    int cols
    // Of a mask: the pixels covered twice, which come after those.
    int twice
    anyptr px
}

// What stands before each block in line_strips_t.pixels.
type strip_head_t = struct {
    // From this head to the next.
    int bytes
    // Whose block it is, in line_strips_t.places, as long as `px` there says so too.
    int place
}

const LINE_STRIP_SETS = 256
const LINE_STRIP_WAYS = 4
// When there is no room: the frames a block stays without being drawn, and those from one look for such to the next.
const LINE_STRIP_AGE = 32
const LINE_STRIP_SWEEP = 16
// A line drawn again within so many frames is kept.
const LINE_STRIP_AGAIN = 24
// Pixels of the largest block kept.
const LINE_STRIP_LARGEST = 1048576

// glyph_op_t.format of a block: copied where the background is flat.
pub const GLYPH_FORMAT_STRIP = 99
// Of no glyph: the background of what comes next (frame_pending_t.fill).
const GLYPH_FORMAT_FILL = 98
// Of a rectangle: `data` counts in frame_pending_t.shapes.
const GLYPH_FORMAT_SHAPE = 97
// Of masks, corners, gradients, images, paths, shadows, what a rounded clip keeps and what dissolves, as frame_pending.x queues them.
const GLYPH_FORMAT_MASK = 95
const GLYPH_FORMAT_CORNERS = 94
const GLYPH_FORMAT_SHADE = 93
const GLYPH_FORMAT_IMAGE = 92
const GLYPH_FORMAT_PATH = 91
const GLYPH_FORMAT_FALLOFF = 90
const GLYPH_FORMAT_KEEP = 89
const GLYPH_FORMAT_PUT_BACK = 88
// 87 to 85 are in line_mask.x.
const GLYPH_FORMAT_FADE = 84
// A translucent color over all pixels of an area.
const GLYPH_FORMAT_BLEND = 83

pub type line_strips_t = struct {
    // Made for the first line: a window without text needs none.
    vec<line_strip_t> places
    // All blocks one after another, `bytes` of `room`: lines that come and go would leave the heap full of holes.
    anyptr pixels
    int room
    int bytes
    // Something was not kept for want of room; the frame of the last look for some.
    bool full
    u32 swept
    u32 frame
    // What sprites depend on besides their key.
    u64 look
    bool off
}

u64 g_shaped_line_ids = 0

// A number for a line that is kept, never given to another.
fn shaped_line_id():u64 {
    g_shaped_line_ids += 1
    return g_shaped_line_ids
}

pub fn line_strips_new():ptr<line_strips_t> {
    var t = libc.malloc(@sizeof(line_strips_t) as u64) as ptr<line_strips_t>
    *t = line_strips_t{places: vec<line_strip_t>.alloc(&ac.heap, line_strip_t{}, 0), frame: 2}
    return t
}

// Off draws every line from its glyphs (a check that the copies change no pixel).
pub fn line_strips_t.set_off(*self, bool off):void { self.off = off }

pub fn line_strips_t.kept(*self):int {
    var n = 0
    for var i = 0; i < self.places.len(); i += 1 {
        if self.places[i].px != null { n += 1 }
    }
    return n
}

pub fn line_strips_t.clear(*self):void {
    for var i = 0; i < self.places.len(); i += 1 {
        self.places[i] = line_strip_t{}
    }
    self.bytes = 0
    self.full = false
}

// Lets go of all blocks and of their memory, until the next frame asks for some.
pub fn line_strips_t.free_room(*self):void {
    self.clear()
    self.places.deinit()
    self.places = vec<line_strip_t>.alloc(&ac.heap, line_strip_t{}, 0)
    libc.free(self.pixels)
    self.pixels = null
}

fn line_strips_t.deinit(*self):void {
    self.places.deinit()
    libc.free(self.pixels)
    libc.free(self as anyptr)
}

// A frame starts, with room for `limit` bytes; the queue of glyphs is empty.
pub fn line_strips_t.new_frame(*self, int limit):void {
    self.frame += 1
    if limit > self.room || limit < self.room / 2 {
        self.clear()
        libc.free(self.pixels)
        self.pixels = null
        self.room = limit
    }
    if self.full && self.frame - self.swept >= LINE_STRIP_SWEEP as u32 { self.sweep() }
}

// Closes the gaps between the blocks. What was drawn of late stays, also when there is no room for others: to have the
// lines of a page take turns would cost more than to draw some of them from their glyphs.
fn line_strips_t.sweep(*self):void {
    self.full = false
    self.swept = self.frame
    var from = self.pixels as int
    var end = from + self.bytes
    var to = from
    for from < end {
        var head = from as anyptr as ptr<strip_head_t>
        var bytes = head.bytes
        var s = &self.places[head.place]
        if s.px as int == from + @sizeof(strip_head_t) {
            if s.used + LINE_STRIP_AGE as u32 < self.frame {
                *s = line_strip_t{}
            } else {
                if from != to {
                    libc.memmove(to as anyptr, from as anyptr, bytes as u64)
                    s.px = (to + @sizeof(strip_head_t)) as anyptr
                }
                to += bytes
            }
        }
        from += bytes
    }
    self.bytes = to - (self.pixels as int)
}

// Room for a block of `s`; null when there is none.
fn line_strips_t.take(*self, ptr<line_strip_t> s, int bytes):anyptr {
    if self.pixels == null { self.pixels = libc.malloc(self.room as u64) }
    var whole = @sizeof(strip_head_t) + ((bytes + 15) & -16)
    if self.pixels == null || self.bytes + whole > self.room {
        self.full = true
        return null
    }
    var head = (self.pixels as int + self.bytes) as anyptr as ptr<strip_head_t>
    head.bytes = whole
    head.place = (s as anyptr as int - (&self.places[0] as anyptr as int)) / @sizeof(line_strip_t)
    self.bytes += whole
    return (head as anyptr as int + @sizeof(strip_head_t)) as anyptr
}

// Gives back all but `bytes` of the block taken last; all of it for less than one.
fn line_strips_t.keep_only(*self, anyptr px, int bytes):void {
    var head = (px as int - @sizeof(strip_head_t)) as anyptr as ptr<strip_head_t>
    self.bytes -= head.bytes
    if bytes <= 0 { return }
    head.bytes = @sizeof(strip_head_t) + ((bytes + 15) & -16)
    self.bytes += head.bytes
}

// Before a line is drawn, with what its sprites depend on besides their key.
fn line_strips_t.follow(*self, u64 look):void {
    if self.look == look { return }
    self.look = look
    self.clear()
}

fn line_strip_set(u64 line, u32 scale, u32 origin, u32 color):int {
    var h = (line ^ ((origin as u64) << 32)) * 0x9e3779b97f4a7c15
    h = (h ^ (color as u64) ^ ((scale as u64) << 32)) * 0x9e3779b97f4a7c15
    return ((h >> 56) as int) * LINE_STRIP_WAYS
}

// The frame it was asked for or drawn in last.
fn line_strip_t.last(*self):u32 {
    if self.used > self.asked { return self.used }
    return self.asked
}

// One of the blocks kept of a line, the one over `under` if there is one and `over` is set; null when there is none.
fn line_strips_t.find(*self, u64 line, u32 scale, u32 origin, u32 below, u32 color, bool over, u32 under):ptr<line_strip_t> {
    if self.bytes == 0 { return null }
    var at = line_strip_set(line, scale, origin, color)
    var end = at + LINE_STRIP_WAYS
    for at < end {
        var s = &self.places[at]
        at += 1
        if s.line == line && s.scale == scale && s.origin == origin && s.color == color && s.px != null && (!s.lifted || s.below == below) && (!over || s.under == under) { return s }
    }
    return null
}

// The place to keep a line over `under` in, when it was asked for in one of the last frames; else null, with a note
// taken. What fades comes by the same colors again, once in each fade.
fn line_strips_t.ask(*self, u64 line, u32 scale, u32 origin, u32 below, u32 color, u32 under):ptr<line_strip_t> {
    if self.places.len() == 0 { self.places = vec<line_strip_t>.alloc(&ac.heap, line_strip_t{}, LINE_STRIP_SETS * LINE_STRIP_WAYS) }
    var first = line_strip_set(line, scale, origin, color)
    ptr<line_strip_t> oldest = null
    var k = 0
    for k < LINE_STRIP_WAYS {
        var s = &self.places[first + k]
        k += 1
        if s.line == line && s.scale == scale && s.origin == origin && s.color == color && s.under == under && s.below == below {
            if s.px != null || s.cols < 0 || s.asked == self.frame { return null }
            var again = self.frame - s.asked <= LINE_STRIP_AGAIN as u32
            s.asked = self.frame
            if !again { return null }
            return s
        }
        // What this frame drew may be waiting in the queue.
        if s.used != self.frame && (oldest == null || s.last() < oldest.last()) { oldest = s }
    }
    if oldest == null || oldest.asked == self.frame { return null }
    *oldest = line_strip_t{}
    oldest.line = line
    oldest.scale = scale
    oldest.origin = origin
    oldest.below = below
    oldest.color = color
    oldest.under = under
    oldest.asked = self.frame
    return null
}

// The part of a line drawn from its glyphs that is still to be drawn: rows from `y` on, none when `drawn`.
type strip_drawn_t = struct {
    bool drawn
    i32 y
}

// Draws a line from a kept block if there is one, and says what is left to do.
fn frame_t.draw_strip(*self, u64 line, f32 origin, f32 baseline, i32 base_row, u32 color, irect_t clip):strip_drawn_t {
    var left = strip_drawn_t{y: clip.y0}
    var strips = self.glyphs.strips
    var surface = self.canvas.surface
    if strips == null || strips.off || surface == null || self.canvas.alpha || line == 0 { return left }
    var scale = f32_bits(self.scale)
    var x = f32_bits(origin)
    var below = f32_bits(baseline * self.scale - libc.floorf(baseline * self.scale))
    var s = strips.find(line, scale, x, below, color, false, 0)
    if s == null { return left }
    var area = irect_new(s.left + self.shift_x, base_row + s.top, s.width, s.height)
    var v = self.canvas.seen(area, clip)
    if v.is_empty() { return strip_drawn_t{drawn: true} }
    var under = 0 as u32
    if surface.flat(v, &under) {
        if s.under != under { s = strips.find(line, scale, x, below, color, true, under) }
        if s == null { return left }
        s.used = strips.frame
        if self.pending != null {
            self.pending.push_strip(&self.canvas, area, s.px, s.cols, v)
            return strip_drawn_t{drawn: true}
        }
        surface.cover(v)
        strip_copy(&self.canvas, area, s.px, s.cols, v)
        return strip_drawn_t{drawn: true}
    }
    // Whole vectors only: what they write past the block is the color that is there.
    if self.pending != null || v.x0 != area.x0 || v.x1 != area.x1 || (area.x0 as int) + s.cols > self.canvas.width { return left }
    surface.touch(irect_t{x0: v.x0, y0: v.y0, x1: v.x0 + (s.cols as i32), y1: v.y1})
    under = *(self.canvas.span(v.y0, v.x1 - 1, v.x1))
    if s.under != under { s = strips.find(line, scale, x, below, color, true, under) }
    if s == null { return left }
    s.used = strips.frame
    [u64; 4] scratch = [0, 0, 0, 0]
    var pair = ((under as u64) << 32) | (under as u64)
    scratch[0] = pair
    scratch[1] = pair
    var from = (s.px as int + ((v.y0 - area.y0) as int) * s.cols * 4) as anyptr
    var rows = (v.y1 - v.y0) as int
    var done = copy_over_flat(self.canvas.span(v.y0, v.x0, v.x1) as anyptr, from, s.cols * 4, rows, self.canvas.stride * 4, &scratch[0] as anyptr)
    if done >= rows { return strip_drawn_t{drawn: true} }
    left.y = v.y0 + (done as i32)
    return left
}

// The pixels of a block that lies over `area` to the part `v` of it.
fn strip_copy(ptr<canvas_t> canvas, irect_t area, anyptr px, int cols, irect_t v):void {
    var from = px as int + (((v.y0 - area.y0) as int) * cols + ((v.x0 - area.x0) as int)) * 4
    var bytes = ((v.x1 - v.x0) as int) * 4
    var rows = (v.y1 - v.y0) as int
    if bytes >= 16 {
        copy_rows(canvas.span(v.y0, v.x0, v.x1) as anyptr, from as anyptr, bytes, rows, canvas.stride * 4, cols * 4)
        return
    }
    for var y = 0; y < rows; y += 1 {
        libc.memcpy(canvas.span(v.y0 + (y as i32), v.x0, v.x1) as anyptr, (from + y * cols * 4) as anyptr, bytes as u64)
    }
}

// Keeps a line just found in the glyph cache, whose `count` glyphs lie in `ink` as a whole, before it is drawn.
fn frame_t.keep_strip(*self, u64 line, f32 origin, f32 baseline, i32 base_row, bool lifted, u32 argb, f32 alpha, irect_t ink, int count):void {
    var strips = self.glyphs.strips
    var surface = self.canvas.surface
    if strips == null || strips.off || surface == null || self.canvas.alpha || line == 0 || ink.pixels() > LINE_STRIP_LARGEST { return }
    var all = irect_new(0, 0, self.canvas.width as i32, self.canvas.height as i32)
    var under = 0 as u32
    if !surface.flat(ink, &under) {
        if self.pending != null { return }
        surface.touch(ink)
        under = *(self.canvas.span(ink.y0, ink.x1 - 1, ink.x1))
    }
    var cols = (ink.width() + 3) & -4
    var below = f32_bits(baseline * self.scale - libc.floorf(baseline * self.scale))
    var s = strips.ask(line, f32_bits(self.scale), f32_bits(origin), below, argb, under)
    if s == null { return }
    var px = strips.take(s, cols * ink.height() * 4)
    if px == null { return }
    fill_u32(px, cols * ink.height(), under)
    var c = canvas_new(px as ptr<u32>, cols, ink.height(), cols)
    var visible = self.glyphs.visible
    var whole = irect_new(0, 0, cols as i32, ink.height() as i32)
    var i = 0
    for i < count {
        var v = &visible[i]
        i += 1
        var sprite = v.sprite as anyptr as ptr<glyph_kept_t>
        c.glyph(sprite.format as int, v.area.translate(0 - ink.x0, 0 - ink.y0), sprite.data, sprite_color(sprite, argb, alpha), whole)
    }
    s.px = px
    s.cols = cols
    s.lifted = lifted
    s.used = strips.frame
    s.left = ink.x0 - self.shift_x
    s.top = ink.y0 - base_row
    s.width = ink.x1 - ink.x0
    s.height = ink.y1 - ink.y0
}

// Copies `rows` rows of `bytes` (16 or more) from `src` to `dst`, whose rows are `from_stride` and `stride` bytes apart.
#target arm64
fn copy_rows(anyptr dst, anyptr src, int bytes, int rows, int stride, int from_stride):int {
    if bytes >= 3072 { return copy_rows_long(dst, src, bytes, rows, stride, from_stride) }
    return copy_rows_short(dst, src, bytes, rows, stride, from_stride)
}

#target amd64, riscv64
fn copy_rows(anyptr dst, anyptr src, int bytes, int rows, int stride, int from_stride):int {
    return copy_rows_short(dst, src, bytes, rows, stride, from_stride)
}

// Long rows, stored as fill_rows does: 56 GB a second on an M4 instead of 40.
#target arm64
asm copy_rows_long(anyptr dst, anyptr src, i64 bytes, i64 rows, i64 stride, i64 from_stride):i64 {
    i64 last = SUB bytes, 64
    i64 row = 0
next_row:
    BGE row, rows, done
    anyptr end = ADD dst, last
    u32x4 a = VLD [src]
    u32x4 b = VLD [src + 16]
    u32x4 c = VLD [src + 32]
    u32x4 d = VLD [src + 48]
    simd.VSTP a, b, dst, 0
    simd.VSTP c, d, dst, 32
    anyptr p = ADD dst, 64
    p = AND p, -64
    i64 on = SUB p, dst
    anyptr q = ADD src, on
step:
    a = VLD [q]
    b = VLD [q + 16]
    c = VLD [q + 32]
    d = VLD [q + 48]
    q = ADD q, 64
    simd.VSTNP a, b, p, 0
    simd.VSTNP c, d, p, 32
    p = ADD p, 64
    BULT p, end, step
    q = ADD src, last
    a = VLD [q]
    b = VLD [q + 16]
    c = VLD [q + 32]
    d = VLD [q + 48]
    simd.VSTP a, b, end, 0
    simd.VSTP c, d, end, 32
    dst = ADD dst, stride
    src = ADD src, from_stride
    row = ADD row, 1
    JMP next_row
done:
    RET row
}

asm copy_rows_short(anyptr dst, anyptr src, i64 bytes, i64 rows, i64 stride, i64 from_stride):i64 {
    i64 last = SUB bytes, 16
    i64 blocks = USHR bytes, 6
    blocks = SHL blocks, 6
    i64 row = 0
next_row:
    BGE row, rows, done
    i64 at = 0
wide:
    BGE at, blocks, rest
    anyptr q = ADD src, at
    anyptr p = ADD dst, at
    u32x4 a = VLD [q]
    u32x4 b = VLD [q + 16]
    u32x4 c = VLD [q + 32]
    u32x4 d = VLD [q + 48]
    [p] = VST a
    [p + 16] = VST b
    [p + 32] = VST c
    [p + 48] = VST d
    at = ADD at, 64
    JMP wide
rest:
    BGE at, last, tail
    q = ADD src, at
    p = ADD dst, at
    a = VLD [q]
    [p] = VST a
    at = ADD at, 16
    JMP rest
tail:
    q = ADD src, last
    p = ADD dst, last
    a = VLD [q]
    [p] = VST a
    dst = ADD dst, stride
    src = ADD src, from_stride
    row = ADD row, 1
    JMP next_row
done:
    RET row
}

// Copies `rows` rows of `bytes` (a multiple of 16) from `src`, whose rows are packed, to `dst`, `stride` bytes apart,
// as long as a row of `dst` is the 16 bytes at `flat` over and over. Returns the rows copied. The 16 bytes after them
// are written.
asm copy_over_flat(anyptr dst, anyptr src, i64 bytes, i64 rows, i64 stride, anyptr flat):i64 {
    i64 row = 0
    u32x4 under = VLD [flat]
    i64 pairs = USHR bytes, 5
    pairs = SHL pairs, 5
    i64 last = SUB bytes, 16
next_row:
    BGE row, rows, done
    u32x4 all = VLD [dst + last]
    all = VXOR all, under
    i64 at = 0
check:
    BGE at, pairs, decide
    anyptr p = ADD dst, at
    u32x4 a0 = VLD [p]
    u32x4 a1 = VLD [p + 16]
    a0 = VXOR a0, under
    a1 = VXOR a1, under
    a0 = VOR a0, a1
    all = VOR all, a0
    at = ADD at, 32
    JMP check
decide:
    [flat + 16] = VST all
    i64 low = LD [flat + 16]
    i64 high = LD [flat + 24]
    low = OR low, high
    BNE low, 0, done
    u32x4 tail = VLD [src + last]
    [dst + last] = VST tail
    at = 0
copy:
    BGE at, pairs, copied
    p = ADD dst, at
    anyptr q = ADD src, at
    a0 = VLD [q]
    a1 = VLD [q + 16]
    [p] = VST a0
    [p + 16] = VST a1
    at = ADD at, 32
    JMP copy
copied:
    dst = ADD dst, stride
    src = ADD src, bytes
    row = ADD row, 1
    JMP next_row
done:
    RET row
}
