mod render

import allocator.types.{allocatable, vec_header_t}
import libc

// The memory of a software renderer's pixels, and what is known of each row.
//
// Two things keep a frame from touching pixels that do not change:
//
//   * The rows live in a ring mapped twice in a row (mirror_map), so the frame is a contiguous run of memory
//     wherever it starts. A vertical scroll moves the start; only what did not scroll (a header, a side bar) is put
//     back, instead of every row that did.
//   * Every row has a record: the color of its background and the columns something was drawn over. Clearing a row
//     to the color it has already writes those columns only, as a GPU's fast clear does.
//   * Even those are not written at once: they are owed until something is drawn there. What writes every pixel of its
//     area (cover) writes them once instead of twice; settle, at the end of the frame, writes what nothing covered.
//
// Everything that reads or writes pixels must go through canvas_t.visible (which calls touch) or the functions here.

// A row: outside the columns set in lo (0..63) and hi (64..127) all its pixels are `color`. Nothing holds while
// `known` is 0; all columns are set then.
pub type surface_row_t = struct {
    u32 color
    u32 known
    u64 lo
    u64 hi
    // Columns that are to be `color` but are not written yet.
    u64 owed_lo
    u64 owed_hi
}

pub type surface_t:allocatable = struct {
    // The ring, or with size 0 a block that cannot turn: of the heap, or `lent` by someone else.
    anyptr base
    int size
    bool lent
    // See rest.
    bool resting
    // Byte of the ring where row 0 starts.
    int offset
    int width
    int height
    // Bytes a row takes.
    int pitch
    // Rows that have a record, at least `height`: those the ring holds. `exact` when it holds no more than those, so
    // that a row leaving at one end comes back at the other with its record.
    int ring
    bool exact
    // The record of row 0.
    int first
    // A column is 1 << shift pixels wide.
    int shift
    int columns
    ptr<surface_row_t> rows
    // What touch marked last: drawing inside it marks nothing new.
    irect_t touched
    // Where what is owed goes when threads draw the frame: written in its turn, by the thread that draws there. Only
    // the thread that has the surface looks at the records, which would travel between the caches of all otherwise.
    // A ptr<frame_pending_t>, whose canvas has a surface: the compiler does not get through a circle of types.
    anyptr queue
    // The queue of the frame that is drawn, or null: what is drawn past it, by an application on the canvas itself, waits
    // for what is queued under it.
    anyptr waiting
    // Pixels of all that was drawn since the renderer last looked, those drawn over again counted again.
    int drawn
    // No row outside it owes anything.
    irect_t owed
    // The area painted last, its color, and what was drawn in it since.
    irect_t painted
    u32 under
    ptr<surface_band_t> bands
    // Rows saved while the ring turns.
    anyptr saved
    int saved_len
    ptr<surface_row_t> saved_rows
}

// Something drawn since the last paint: it holds anything when `flat` is 0, else all of its area is `color` but for
// squares of `flat` - 1 pixels in the corners.
type surface_note_t = struct {
    irect_t area
    u32 color
    i32 flat
}

// What was drawn in SURFACE_BAND rows, in order; `over` when there was more than fits.
type surface_band_t = struct {
    int count
    bool over
    [surface_note_t; 28] notes
}

type surface_mask_t = struct {
    u64 lo
    u64 hi
}

type surface_span_t = struct {
    i32 x0
    i32 x1
    u32 color
}

const SURFACE_SPANS = 24
const SURFACE_BAND = 32
const SURFACE_NOTES = 28

// The number of zeros below the lowest one of `v`, which is not 0.
#target arm64
inst CTZ64(reg64 src):(reg64 dst) -> {
    // rbit dst, src; clz dst, dst
    return [0xdac00000 | (src.id << 5) | dst.id, 0xdac01000 | (dst.id << 5) | dst.id]
}

#target amd64
inst CTZ64(reg64 src):(reg64 dst) -> {
    // tzcnt dst, src (bsf where there is none, the same for a value that is not 0)
    u8 rex = (0x48 | ((dst.id >> 3) << 2) | (src.id >> 3)) as u8
    u8 modrm = (0xc0 | ((dst.id & 7) << 3) | (src.id & 7)) as u8
    return [0xf3, rex, 0x0f, 0xbc, modrm]
}

#target arm64, amd64
asm surface_ctz(u64 v):i64 {
    u64 n = CTZ64 v
    RET n
}

#target riscv64
fn surface_ctz(u64 v):int {
    var n = 0
    u64 bit = 1
    for true {
        if (v & bit) != 0 { break }
        bit = bit << 1
        n += 1
    }
    return n
}

fn surface_gcd(int a, int b):int {
    var x = a
    var y = b
    for y != 0 {
        var t = x % y
        x = y
        y = t
    }
    return x
}

pub fn surface_new(int width, int height):ptr<surface_t> {
    var s = libc.malloc(@sizeof(surface_t) as u64) as ptr<surface_t>
    *s = surface_t{}
    s.width = width
    s.height = height
    s.pitch = width * 4
    s.shift = 4
    s.columns = (width + 15) >> 4
    for s.columns > 128 {
        s.shift += 1
        s.columns = (s.columns + 1) >> 1
    }
    s.ring = height
    return s
}

// A surface over the pixels at `base`, `stride` a row, which stay when it goes.
fn surface_over(anyptr base, int stride, int width, int height):ptr<surface_t> {
    var s = surface_new(width, height)
    s.base = base
    s.lent = true
    s.pitch = stride * 4
    return s
}

// The pixels of the surface, as the storage of its vec<u32>: the vec's allocator is the surface.
fn surface_t.alloc(*self, int size):anyptr {
    var page = mirror_page()
    if !self.lent && page > 0 && size >= page * 4 {
        // The fewest rows that fill whole pages; when those are too many, whole pages that end inside a row.
        var step = page / surface_gcd(self.pitch, page)
        var rows = (self.height + step - 1) / step * step
        self.exact = step <= 128 || step * 4 <= self.height
        var bytes = rows * self.pitch
        if !self.exact { bytes = (self.height * self.pitch + page - 1) / page * page }
        self.base = mirror_map(bytes)
        if self.base != null {
            self.size = bytes
            self.ring = bytes / self.pitch
        }
    }
    if self.base == null { self.base = libc.calloc(1, size as u64) }
    if self.base == null { panic('surface: out of memory') }
    self.make_records()
    return self.base
}

fn surface_t.make_records(*self):void {
    // Zeroed records are not known; every column is set in them.
    self.rows = libc.calloc(self.ring as u64, @sizeof(surface_row_t) as u64) as ptr<surface_row_t>
    self.bands = libc.calloc((self.height / SURFACE_BAND + 1) as u64, @sizeof(surface_band_t) as u64) as ptr<surface_band_t>
    self.forget()
}

// Frees what is known of the rows; make_records comes before the next frame.
fn surface_t.drop_records(*self):void {
    libc.free(self.rows as anyptr)
    libc.free(self.bands as anyptr)
    self.rows = null
    self.bands = null
}

fn surface_t.alloc_zeroed(*self, int size):anyptr {
    return self.alloc(size)
}

// Frees the surface with its pixels.
fn surface_t.dealloc(*self, anyptr p) {
    if self.size > 0 {
        mirror_unmap(self.base, self.size)
    } else if !self.lent {
        libc.free(self.base)
    }
    libc.free(self.rows as anyptr)
    libc.free(self.bands as anyptr)
    libc.free(self.saved)
    libc.free(self.saved_rows as anyptr)
    libc.free(self as anyptr)
}

pub fn surface_t.can_turn(*self):bool { return self.size > 0 }

// Nothing is drawn for a while: the system may have the memory of the pixels.
pub fn surface_t.rest(*self) {
    if self.can_rest() { self.resting = mirror_give(self.base) }
}
pub fn surface_t.can_rest(*self):bool { return MIRROR_GIVES && self.size > 0 && !self.resting }

// Call before the pixels are used again. False when they are gone.
pub fn surface_t.wake(*self):bool {
    if !self.resting { return true }
    self.resting = false
    if mirror_take(self.base) { return true }
    self.forget()
    return false
}

// The columns a..b.
fn surface_low(int n):u64 {
    if n <= 0 { return 0 }
    if n >= 64 { return ~(0 as u64) }
    return ((1 as u64) << (n as u64)) - 1
}
fn surface_mask(int a, int b):surface_mask_t {
    return surface_mask_t{lo: surface_low(b) & ~surface_low(a), hi: surface_low(b - 64) & ~surface_low(a - 64)}
}

fn surface_t.row(*self, int y):ptr<surface_row_t> {
    var i = self.first + y
    if i >= self.ring { i -= self.ring }
    return (self.rows as anyptr as int + i * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
}

// Nothing is known of any row: its pixels were written by something else.
pub fn surface_t.forget(*self):void {
    var all = surface_mask(0, self.columns)
    for var i = 0; i < self.ring; i += 1 {
        var r = (self.rows as anyptr as int + i * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
        r.known = 0
        r.lo = all.lo
        r.hi = all.hi
        r.owed_lo = 0
        r.owed_hi = 0
    }
    self.touched = irect_t{}
    self.owed = irect_t{}
    self.painted = irect_t{}
}

fn surface_t.band(*self, int i):ptr<surface_band_t> {
    return (self.bands as anyptr as int + i * @sizeof(surface_band_t)) as anyptr as ptr<surface_band_t>
}

// Notes that `v` is drawn over; `flat` as in surface_note_t.
fn surface_t.note(*self, irect_t v, u32 color, i32 flat):void {
    var i = (v.y0 as int) / SURFACE_BAND
    var last = ((v.y1 as int) - 1) / SURFACE_BAND
    for i <= last {
        var b = self.band(i)
        i += 1
        if b.count == SURFACE_NOTES {
            b.over = true
            continue
        }
        var n = &b.notes[b.count]
        n.area = v
        n.color = color
        n.flat = flat
        b.count += 1
    }
}

// Writes `color` to the pixels a..b of `rows` rows from row `y` on, which starts at `line`: now, or when its turn comes.
fn surface_t.put(*self, int line, int y, int rows, int a, int b, u32 color):void {
    self.drawn += (b - a) * rows
    if self.queue != null {
        var queue = self.queue as ptr<frame_pending_t>
        queue.fill(irect_t{x0: a as i32, y0: y as i32, x1: b as i32, y1: (y + rows) as i32}, color)
        return
    }
    fill_rows((line + a * 4) as anyptr, b - a, color, rows, self.pitch)
}

// Rows in turn of which the same columns take the same color, still to be written: `rows` from row `y` on, at `line`.
type surface_run_t = struct {
    int line
    int y
    int rows
    u64 lo
    u64 hi
    u32 color
    // The color is blended with what is there (veil).
    bool over
}

// The next `rows` rows of `run`: the columns lo, hi of them, or none, take `color`, of which the pixels x0..x1 are
// written.
fn surface_t.next_rows(*self, ptr<surface_run_t> run, int line, int y, int rows, u64 lo, u64 hi, u32 color, int x0, int x1):void {
    if run.rows > 0 {
        if run.y + run.rows == y && run.lo == lo && run.hi == hi && run.color == color {
            run.rows += rows
            return
        }
        self.end_run(run, x0, x1)
    }
    if (lo | hi) == 0 { return }
    run.line = line
    run.y = y
    run.rows = rows
    run.lo = lo
    run.hi = hi
    run.color = color
}

// What take_owed and take_known ask of a row and leave in it.
type surface_take_t = struct {
    // The columns that go.
    u64 out_lo
    u64 out_hi
    // Those that decide whether a row is like the one before.
    u64 ask_lo
    u64 ask_hi
    // Those that are marked as drawn over.
    u64 mark_lo
    u64 mark_hi
}

// Of `count` rows from `row` on, those that owe the same as the first in the columns asked for, in the same color:
// they owe nothing in the columns that go any more, and others are marked. How many there are, at least 1.
asm take_owed(anyptr row, i64 count, anyptr take):i64 {
    u64 out_lo = LD [take + @offsetof(surface_take_t, out_lo)]
    u64 out_hi = LD [take + @offsetof(surface_take_t, out_hi)]
    u64 ask_lo = LD [take + @offsetof(surface_take_t, ask_lo)]
    u64 ask_hi = LD [take + @offsetof(surface_take_t, ask_hi)]
    u64 mark_lo = LD [take + @offsetof(surface_take_t, mark_lo)]
    u64 mark_hi = LD [take + @offsetof(surface_take_t, mark_hi)]
    out_lo = XOR out_lo, -1
    out_hi = XOR out_hi, -1
    u64 head = LD [row]
    u64 want_lo = LD [row + @offsetof(surface_row_t, owed_lo)]
    u64 want_hi = LD [row + @offsetof(surface_row_t, owed_hi)]
    want_lo = AND want_lo, ask_lo
    want_hi = AND want_hi, ask_hi
    i64 n = 0
next_row:
    BGE n, count, done
    u64 has = LD [row]
    BNE has, head, done
    u64 lo = LD [row + @offsetof(surface_row_t, owed_lo)]
    u64 hi = LD [row + @offsetof(surface_row_t, owed_hi)]
    u64 t = AND lo, ask_lo
    BNE t, want_lo, done
    t = AND hi, ask_hi
    BNE t, want_hi, done
    lo = AND lo, out_lo
    hi = AND hi, out_hi
    [row + @offsetof(surface_row_t, owed_lo)] = ST lo
    [row + @offsetof(surface_row_t, owed_hi)] = ST hi
    lo = LD [row + @offsetof(surface_row_t, lo)]
    hi = LD [row + @offsetof(surface_row_t, hi)]
    lo = OR lo, mark_lo
    hi = OR hi, mark_hi
    [row + @offsetof(surface_row_t, lo)] = ST lo
    [row + @offsetof(surface_row_t, hi)] = ST hi
    row = ADD row, @sizeof(surface_row_t)
    n = ADD n, 1
    JMP next_row
done:
    RET n
}

// Of `count` rows from `row` on, those of which `head` is the color, known, and that were drawn over in the same of
// the columns asked for as the first: what was drawn over in the columns that go is owed from here on. How many there
// are, 0 when the first has another color.
asm take_known(anyptr row, i64 count, anyptr take, u64 head):i64 {
    u64 out_lo = LD [take + @offsetof(surface_take_t, out_lo)]
    u64 out_hi = LD [take + @offsetof(surface_take_t, out_hi)]
    u64 ask_lo = LD [take + @offsetof(surface_take_t, ask_lo)]
    u64 ask_hi = LD [take + @offsetof(surface_take_t, ask_hi)]
    u64 want_lo = LD [row + @offsetof(surface_row_t, lo)]
    u64 want_hi = LD [row + @offsetof(surface_row_t, hi)]
    want_lo = AND want_lo, ask_lo
    want_hi = AND want_hi, ask_hi
    i64 n = 0
next_row:
    BGE n, count, done
    u64 has = LD [row]
    BNE has, head, done
    u64 lo = LD [row + @offsetof(surface_row_t, lo)]
    u64 hi = LD [row + @offsetof(surface_row_t, hi)]
    u64 t = AND lo, ask_lo
    BNE t, want_lo, done
    t = AND hi, ask_hi
    BNE t, want_hi, done
    // The columns that go, off those drawn over and on to those owed.
    t = AND lo, out_lo
    lo = XOR lo, t
    u64 owed = LD [row + @offsetof(surface_row_t, owed_lo)]
    owed = OR owed, t
    [row + @offsetof(surface_row_t, lo)] = ST lo
    [row + @offsetof(surface_row_t, owed_lo)] = ST owed
    t = AND hi, out_hi
    hi = XOR hi, t
    owed = LD [row + @offsetof(surface_row_t, owed_hi)]
    owed = OR owed, t
    [row + @offsetof(surface_row_t, hi)] = ST hi
    [row + @offsetof(surface_row_t, owed_hi)] = ST owed
    row = ADD row, @sizeof(surface_row_t)
    n = ADD n, 1
    JMP next_row
done:
    RET n
}

fn surface_t.end_run(*self, ptr<surface_run_t> run, int x0, int x1):void {
    if run.rows == 0 { return }
    if run.lo != 0 { self.fill_bits(run, run.lo, 0, x0, x1) }
    if run.hi != 0 { self.fill_bits(run, run.hi, 64, x0, x1) }
    run.rows = 0
}

// Something is about to be drawn over `v` at once.
fn surface_t.go_first(*self, irect_t v):void {
    if self.waiting == null || self.queue != null { return }
    var queue = self.waiting as ptr<frame_pending_t>
    queue.settle(v)
}

// Something draws inside `v`, which lies in the frame: what is owed there is written.
pub fn surface_t.touch(*self, irect_t v):void {
    self.go_first(v)
    var t = &self.touched
    if v.x0 >= t.x0 && v.x1 <= t.x1 && v.y0 >= t.y0 && v.y1 <= t.y1 { return }
    if v.x0 >= v.x1 || v.y0 >= v.y1 { return }
    self.drawn += v.pixels()
    self.touched = v
    self.note(v, 0, 0)
    var m = surface_mask((v.x0 as int) >> self.shift, (((v.x1 as int) - 1) >> self.shift) + 1)
    var line = self.base as int + self.offset + (v.y0 as int) * self.pitch
    var i = self.first + (v.y0 as int)
    if i >= self.ring { i -= self.ring }
    var take = surface_take_t{out_lo: m.lo, out_hi: m.hi, ask_lo: m.lo, ask_hi: m.hi, mark_lo: m.lo, mark_hi: m.hi}
    var run = surface_run_t{}
    var y = v.y0 as int
    var left = (v.y1 - v.y0) as int
    for left > 0 {
        var count = self.ring - i
        if count > left { count = left }
        var at = 0
        for at < count {
            var row = (self.rows as anyptr as int + (i + at) * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
            var lo = row.owed_lo & m.lo
            var hi = row.owed_hi & m.hi
            var n = take_owed(row as anyptr, count - at, &take as anyptr)
            if (lo | hi) != 0 || run.rows > 0 { self.next_rows(&run, line, y, n, lo, hi, row.color, 0, self.width) }
            at += n
            line += n * self.pitch
            y += n
        }
        left -= count
        i = 0
    }
    self.end_run(&run, 0, self.width)
}

// Every pixel of `v`, which lies in the frame, is about to be written, whatever is there.
pub fn surface_t.cover(*self, irect_t v):void {
    if v.x0 >= v.x1 || v.y0 >= v.y1 { return }
    self.go_first(v)
    self.drawn += v.pixels()
    self.touched = v
    self.note(v, 0, 0)
    self.cover_rows(v, v.x0 as int, v.x1 as int)
}

// The same with `color`.
pub fn surface_t.cover_flat(*self, irect_t v, u32 color):void {
    if v.x0 >= v.x1 || v.y0 >= v.y1 { return }
    self.go_first(v)
    self.drawn += v.pixels()
    // What is drawn over it next has to be noted.
    self.touched = irect_t{}
    self.note(v, color, 1)
    self.cover_rows(v, v.x0 as int, v.x1 as int)
}

// The same but for the corners of `area`, of which `v` is a part: there something is drawn over what is owed.
pub fn surface_t.cover_round(*self, irect_t v, irect_t area, ptr<i32> radii, u32 color):void {
    if v.x0 >= v.x1 || v.y0 >= v.y1 { return }
    self.go_first(v)
    self.drawn += v.pixels()
    var left = max_i32(canvas_i32_at(radii, 0), canvas_i32_at(radii, 3))
    var right = max_i32(canvas_i32_at(radii, 1), canvas_i32_at(radii, 2))
    var top = max_i32(canvas_i32_at(radii, 0), canvas_i32_at(radii, 1))
    var bottom = max_i32(canvas_i32_at(radii, 2), canvas_i32_at(radii, 3))
    self.touched = irect_t{}
    self.note(v, color, 1 + max_i32(max_i32(left, right), max_i32(top, bottom)))
    // The rows beside the corners, and those between.
    var y0 = clamp_i32(area.y0 + top, v.y0, v.y1)
    var y1 = clamp_i32(area.y1 - bottom, y0, v.y1)
    var x0 = clamp_i32(area.x0 + left, v.x0, v.x1) as int
    var x1 = clamp_i32(area.x1 - right, x0 as i32, v.x1) as int
    self.cover_rows(irect_t{x0: v.x0, y0: v.y0, x1: v.x1, y1: y0}, x0, x1)
    self.cover_rows(irect_t{x0: v.x0, y0: y0, x1: v.x1, y1: y1}, v.x0 as int, v.x1 as int)
    self.cover_rows(irect_t{x0: v.x0, y0: y1, x1: v.x1, y1: v.y1}, x0, x1)
}

// Queues the translucent `color` over the rows of `v`, which is as wide as the frame. Only where something was drawn is it
// blended: elsewhere a row takes what the color gives over its own, and owes that instead.
fn surface_t.veil(*self, irect_t v, u32 color):void {
    self.drawn += v.pixels()
    self.touched = irect_t{}
    self.note(v, 0, 0)
    if self.owed.y0 >= self.owed.y1 { self.owed = v } else { self.owed = self.owed.union_rect(v) }
    var all = surface_mask(0, self.columns)
    var weight = color >> 24
    var run = surface_run_t{over: true}
    // What the color gave over the last row, and over what.
    u32 under = 0
    u32 mixed = 0
    var i = self.first + (v.y0 as int)
    if i >= self.ring { i -= self.ring }
    for var y = v.y0 as int; y < (v.y1 as int); y += 1 {
        var row = (self.rows as anyptr as int + i * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
        if row.known != 0 {
            if row.color != under || mixed == 0 {
                under = row.color
                mixed = mix_pixel(under, color, weight)
            }
            row.color = mixed
            row.owed_lo = all.lo & ~row.lo
            row.owed_hi = all.hi & ~row.hi
        }
        self.next_rows(&run, 0, y, 1, row.lo, row.hi, color, 0, self.width)
        i += 1
        if i == self.ring { i = 0 }
    }
    self.end_run(&run, 0, self.width)
}

// The columns a..b lie in, but for those that lie between x0 and x1 as a whole: on the left and on the right, and
// where the first of them starts and the last ends.
type surface_edges_t = struct {
    surface_mask_t first
    surface_mask_t last
    int before
    int after
}

fn surface_t.edges(*self, int a, int b, int x0, int x1):surface_edges_t {
    var from = a >> self.shift
    var to = ((b - 1) >> self.shift) + 1
    var e = surface_edges_t{before: from << self.shift, after: to << self.shift}
    if e.after > self.width { e.after = self.width }
    if e.before != x0 { e.first = surface_mask(from, ((x0 - 1) >> self.shift) + 1) }
    if e.after != x1 { e.last = surface_mask(x1 >> self.shift, to) }
    return e
}

// Of the columns that `v` lies in, the pixels x0..x1 are about to be written: what is owed beside them is written.
fn surface_t.cover_rows(*self, irect_t v, int x0, int x1):void {
    if v.y0 >= v.y1 { return }
    var m = surface_mask((v.x0 as int) >> self.shift, (((v.x1 as int) - 1) >> self.shift) + 1)
    var e = self.edges(v.x0 as int, v.x1 as int, x0, x1)
    var line = self.base as int + self.offset + (v.y0 as int) * self.pitch
    var i = self.first + (v.y0 as int)
    if i >= self.ring { i -= self.ring }
    // Only what is owed beside the pixels written is told apart.
    var take = surface_take_t{out_lo: m.lo, out_hi: m.hi, ask_lo: e.first.lo | e.last.lo, ask_hi: e.first.hi | e.last.hi, mark_lo: m.lo, mark_hi: m.hi}
    var left_run = surface_run_t{}
    var right_run = surface_run_t{}
    var y = v.y0 as int
    var left = (v.y1 - v.y0) as int
    for left > 0 {
        var count = self.ring - i
        if count > left { count = left }
        var at = 0
        for at < count {
            var row = (self.rows as anyptr as int + (i + at) * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
            var lo = row.owed_lo & take.ask_lo
            var hi = row.owed_hi & take.ask_hi
            var n = take_owed(row as anyptr, count - at, &take as anyptr)
            if (lo | hi) != 0 || (left_run.rows | right_run.rows) != 0 {
                self.next_rows(&left_run, line, y, n, lo & e.first.lo, hi & e.first.hi, row.color, e.before, x0)
                self.next_rows(&right_run, line, y, n, lo & e.last.lo, hi & e.last.hi, row.color, x1, e.after)
            }
            at += n
            line += n * self.pitch
            y += n
        }
        left -= count
        i = 0
    }
    self.end_run(&left_run, e.before, x0)
    self.end_run(&right_run, x1, e.after)
}

// Whether all pixels of `v`, which lies in the frame, are one color for what was painted and drawn since: then `color`
// is it.
pub fn surface_t.flat(*self, irect_t v, ptr<u32> color):bool {
    var p = &self.painted
    if v.x0 >= v.x1 || v.y0 >= v.y1 || v.x0 < p.x0 || v.x1 > p.x1 || v.y0 < p.y0 || v.y1 > p.y1 { return false }
    var i = (v.y0 as int) / SURFACE_BAND
    var last = ((v.y1 as int) - 1) / SURFACE_BAND
    var found = false
    for i <= last {
        var b = self.band(i)
        if b.over { return false }
        // The rows of `v` in the band.
        var y0 = max_i32(v.y0, (i * SURFACE_BAND) as i32)
        var y1 = min_i32(v.y1, ((i + 1) * SURFACE_BAND) as i32)
        var c = self.under
        var k = b.count - 1
        for k >= 0 {
            var n = &b.notes[k]
            if n.area.x0 < v.x1 && n.area.x1 > v.x0 && n.area.y0 < y1 && n.area.y1 > y0 {
                // The last thing drawn there decides.
                if n.flat == 0 || n.area.x0 > v.x0 || n.area.x1 < v.x1 || n.area.y0 > y0 || n.area.y1 < y1 { return false }
                if n.flat > 1 {
                    var corner = n.flat - 1
                    var beside = v.x0 < n.area.x0 + corner || v.x1 > n.area.x1 - corner
                    if beside && (y0 < n.area.y0 + corner || y1 > n.area.y1 - corner) { return false }
                }
                c = n.color
                break
            }
            k -= 1
        }
        if found && c != *color { return false }
        *color = c
        found = true
        i += 1
    }
    return true
}

// Writes all that is owed.
pub fn surface_t.settle(*self):void {
    var area = self.owed
    if area.y0 >= area.y1 { return }
    self.owed = irect_t{}
    var all = ~(0 as u64)
    var take = surface_take_t{out_lo: all, out_hi: all, ask_lo: all, ask_hi: all}
    var run = surface_run_t{}
    var y = area.y0 as int
    var line = self.base as int + self.offset + y * self.pitch
    for y < (area.y1 as int) {
        // The rows up to the end of the ring.
        var i = self.first + y
        if i >= self.ring { i -= self.ring }
        var count = (area.y1 as int) - y
        if count > self.ring - i { count = self.ring - i }
        var at = 0
        for at < count {
            var row = (self.rows as anyptr as int + (i + at) * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
            var lo = row.owed_lo
            var hi = row.owed_hi
            var n = take_owed(row as anyptr, count - at, &take as anyptr)
            if (lo | hi) != 0 || run.rows > 0 { self.next_rows(&run, line, y, n, lo, hi, row.color, 0, self.width) }
            at += n
            y += n
            line += n * self.pitch
        }
    }
    self.end_run(&run, 0, self.width)
}

// `area` is painted with `color`: its rows may owe something from here on, and nothing is drawn over it.
fn surface_t.owe(*self, irect_t area, u32 color):void {
    self.touched = irect_t{}
    self.painted = area
    self.under = color
    var i = (area.y0 as int) / SURFACE_BAND
    var last = ((area.y1 as int) - 1) / SURFACE_BAND
    for i <= last {
        var b = self.band(i)
        b.count = 0
        b.over = false
        i += 1
    }
    if self.owed.y0 >= self.owed.y1 { self.owed = area } else { self.owed = self.owed.union_rect(area) }
}

// Writes the pixels x0..x1 of the rows of `run` that lie in the columns of `bits`, whose first is column `base`.
fn surface_t.fill_bits(*self, ptr<surface_run_t> run, u64 bits, int base, int x0, int x1):void {
    var rest = bits
    var at = base
    for rest != 0 {
        var skip = surface_ctz(rest)
        rest = rest >> (skip as u64)
        at += skip
        var many = 64
        if ~rest != 0 { many = surface_ctz(~rest) }
        var a = at << self.shift
        var b = (at + many) << self.shift
        if a < x0 { a = x0 }
        if b > x1 { b = x1 }
        if a < b && run.over {
            var queue = self.queue as ptr<frame_pending_t>
            queue.blend(irect_t{x0: a as i32, y0: run.y as i32, x1: b as i32, y1: (run.y + run.rows) as i32}, run.color)
        } else if a < b {
            self.put(run.line, run.y, run.rows, a, b, run.color)
        }
        if many >= 64 { return }
        rest = rest >> (many as u64)
        at += many
    }
}

// The same columns copied from the row at `from`.
fn surface_t.copy_bits(*self, int line, int from, u64 bits, int base, int x0, int x1):void {
    var rest = bits
    var at = base
    for rest != 0 {
        var skip = surface_ctz(rest)
        rest = rest >> (skip as u64)
        at += skip
        var run = 64
        if ~rest != 0 { run = surface_ctz(~rest) }
        var a = at << self.shift
        var b = (at + run) << self.shift
        if a < x0 { a = x0 }
        if b > x1 { b = x1 }
        if a < b { libc.memcpy((line + a * 4) as anyptr, (from + a * 4) as anyptr, ((b - a) * 4) as u64) }
        if run >= 64 { return }
        rest = rest >> (run as u64)
        at += run
    }
}

// Every pixel of `area` is `color` after this; those known to be already are not written, and others owed until
// settle. `px` is the first pixel of the frame.
pub fn surface_t.paint(*self, ptr<u32> px, irect_t area_in, u32 color):void {
    var area = area_in.intersect(irect_new(0, 0, self.width as i32, self.height as i32))
    if area.is_empty() { return }
    self.owe(area, color)
    self.paint_rows(px, area, color)
}

// A part of the area painted.
fn surface_t.paint_rows(*self, ptr<u32> px, irect_t area_in, u32 color):void {
    var area = area_in.intersect(irect_t{x0: 0, y0: 0, x1: self.width as i32, y1: self.height as i32})
    if area.is_empty() { return }
    var x0 = area.x0 as int
    var x1 = area.x1 as int
    var whole = x0 == 0 && x1 == self.width
    var from = x0 >> self.shift
    var to = ((x1 - 1) >> self.shift) + 1
    // The columns that lie in the area as a whole; the last one of the frame may be narrower.
    var inner_from = (x0 + (1 << self.shift) - 1) >> self.shift
    var inner_to = x1 >> self.shift
    if x1 == self.width { inner_to = to }
    var range = surface_mask(from, to)
    var inner = surface_mask(inner_from, inner_to)
    var mostly = (inner_to - inner_from) * 2 > self.columns
    var all = surface_mask(0, self.columns)
    var e = self.edges(x0, x1, x0, x1)
    var take = surface_take_t{out_lo: inner.lo & range.lo, out_hi: inner.hi & range.hi, ask_lo: range.lo & ~inner.lo, ask_hi: range.hi & ~inner.hi}
    // The color of a row and that it is known, as they lie in its record.
    var head = ((1 as u64) << 32) | (color as u64)
    // The pixels of the area written now, and those beside it that owe the color the row had.
    var run = surface_run_t{}
    var left_run = surface_run_t{}
    var right_run = surface_run_t{}
    var line = px as anyptr as int + (area.y0 as int) * self.pitch
    var i = self.first + (area.y0 as int)
    if i >= self.ring { i -= self.ring }
    var y = area.y0 as int
    var left = (area.y1 - area.y0) as int
    for left > 0 {
        var count = self.ring - i
        if count > left { count = left }
        var at = self.rows as anyptr as int + i * @sizeof(surface_row_t)
        var end = at + count * @sizeof(surface_row_t)
        for at < end {
            var row = at as anyptr as ptr<surface_row_t>
            var lo = row.lo & take.ask_lo
            var hi = row.hi & take.ask_hi
            var n = take_known(row as anyptr, (end - at) / @sizeof(surface_row_t), &take as anyptr, head)
            if n > 0 {
                // Columns that lie in the area only in part are written now.
                if (lo | hi) != 0 || run.rows != 0 { self.next_rows(&run, line, y, n, lo, hi, color, x0, x1) }
                at += n * @sizeof(surface_row_t)
                line += n * self.pitch
                y += n
                continue
            }
            if whole {
                row.known = 1
                row.color = color
                row.lo = 0
                row.hi = 0
                row.owed_lo = all.lo
                row.owed_hi = all.hi
            } else {
                // What the edges owe is of the color the row had.
                self.next_rows(&left_run, line, y, 1, row.owed_lo & e.first.lo, row.owed_hi & e.first.hi, row.color, e.before, x0)
                self.next_rows(&right_run, line, y, 1, row.owed_lo & e.last.lo, row.owed_hi & e.last.hi, row.color, x1, e.after)
                self.next_rows(&run, line, y, 1, range.lo, range.hi, color, x0, x1)
                row.owed_lo = row.owed_lo & ~range.lo
                row.owed_hi = row.owed_hi & ~range.hi
                if row.known == 0 && mostly {
                    row.known = 1
                    row.color = color
                    row.lo = all.lo & ~inner.lo
                    row.hi = all.hi & ~inner.hi
                } else {
                    row.lo = row.lo | range.lo
                    row.hi = row.hi | range.hi
                }
            }
            at += @sizeof(surface_row_t)
            line += self.pitch
            y += 1
        }
        left -= count
        i = 0
    }
    self.end_run(&left_run, e.before, x0)
    self.end_run(&right_run, x1, e.after)
    self.end_run(&run, x0, x1)
}

// paint without the pixels `covered` holds: something opaque is drawn over those in this frame.
pub fn surface_t.paint_except(*self, ptr<u32> px, irect_t area_in, u32 color, covered_opt_t covered):void {
    var area = area_in.intersect(irect_new(0, 0, self.width as i32, self.height as i32))
    if area.is_empty() { return }
    self.owe(area, color)
    if !covered.has {
        self.paint_rows(px, area, color)
        return
    }
    var left_out = covered.value.area.intersect(area)
    if !left_out.is_empty() { self.note(left_out, 0, 0) }
    var y = area.y0
    for y < area.y1 {
        var u = uncovered(area, covered, y)
        // The rows after it with the same spans.
        var next = y + 1
        for next < area.y1 {
            var v = uncovered(area, covered, next)
            if v.first.b != u.first.b || v.second.a != u.second.a { break }
            next += 1
        }
        if u.first.a < u.first.b { self.paint_rows(px, irect_t{x0: u.first.a, y0: y, x1: u.first.b, y1: next}, color) }
        if u.second.a < u.second.b { self.paint_rows(px, irect_t{x0: u.second.a, y0: y, x1: u.second.b, y1: next}, color) }
        y = next
    }
}

// A fill of `area` with `background` and then `layers` in order, whose colors take the alpha bits of `force`.
type surface_layers_t = struct {
    ptr<surface_t> surface
    ptr<u32> px
    irect_t area
    u32 background
    ptr<rect_color_t> layers
    int count
    u32 force
}

// Fills `area` with `background`, then `layers` over it in order; no pixel is written twice.
pub fn surface_t.paint_layers(*self, ptr<u32> px, irect_t area_in, u32 background, ptr<rect_color_t> layers, int count, u32 force):void {
    var area = area_in.intersect(irect_new(0, 0, self.width as i32, self.height as i32))
    if area.is_empty() { return }
    self.owe(area, background | force)
    var layer = 0
    for layer < count {
        var one = canvas_rect_color_at(layers, layer)
        layer += 1
        one.area = one.area.intersect(area)
        if !one.area.is_empty() { self.note(one.area, one.color | force, 1) }
    }
    var fill = surface_layers_t{surface: self, px: px, area: area, background: background | force, layers: layers, count: count, force: force}
    fill.rows(area.y0, area.y1)
}

// The rows from..to of the fill.
fn surface_layers_t.rows(*self, i32 from, i32 to):void {
    [surface_span_t; 24] spans = [surface_span_t{}; 24]
    [surface_span_t; 24] cut = [surface_span_t{}; 24]
    // Layers that all start lower than the one before, as the rows of a list do: those after the first that starts
    // below a row are of no use to it, and those that end above it have been passed.
    var falling = true
    var passed = 1
    for passed < self.count {
        if canvas_rect_color_at(self.layers, passed).area.y0 < canvas_rect_color_at(self.layers, passed - 1).area.y0 { falling = false }
        passed += 1
    }
    passed = 0
    var y = from
    for y < to {
        // The rows y..next have the same layers.
        var next = to
        var n = 1
        spans[0] = surface_span_t{x0: self.area.x0, x1: self.area.x1, color: self.background}
        for passed < self.count && canvas_rect_color_at(self.layers, passed).area.y1 <= y {
            passed += 1
        }
        var i = passed
        for i < self.count {
            var layer = canvas_rect_color_at(self.layers, i)
            i += 1
            if layer.area.y0 > y {
                if layer.area.y0 < next { next = layer.area.y0 }
                if falling { break }
                continue
            }
            if layer.area.y1 <= y { continue }
            if layer.area.y1 < next { next = layer.area.y1 }
            var x0 = clamp_i32(layer.area.x0, self.area.x0, self.area.x1)
            var x1 = clamp_i32(layer.area.x1, self.area.x0, self.area.x1)
            if x0 >= x1 { continue }
            if n + 2 > SURFACE_SPANS {
                // Too many pieces: write what there is, and the other layers of this row over it.
                next = y + 1
                self.spans(&spans[0], n, y, next)
                n = 0
                i -= 1
                for i < self.count {
                    var over = canvas_rect_color_at(self.layers, i)
                    i += 1
                    var row = over.area.intersect(irect_t{x0: self.area.x0, y0: y, x1: self.area.x1, y1: next})
                    if !row.is_empty() { self.surface.paint_rows(self.px, row, over.color | self.force) }
                }
                break
            }
            // Cut x0..x1 out of the pieces, and put the layer's own there.
            var m = 0
            var k = 0
            for k < n {
                var s = spans[k]
                k += 1
                if s.x0 < x0 {
                    var before = s
                    if before.x1 > x0 { before.x1 = x0 }
                    cut[m] = before
                    m += 1
                }
                if s.x1 > x1 {
                    var after = s
                    if after.x0 < x1 { after.x0 = x1 }
                    cut[m] = after
                    m += 1
                }
            }
            cut[m] = surface_span_t{x0: x0, x1: x1, color: layer.color | self.force}
            m += 1
            k = 0
            for k < m {
                spans[k] = cut[k]
                k += 1
            }
            n = m
        }
        if n > 0 { self.spans(&spans[0], n, y, next) }
        y = next
    }
}

fn surface_span_at(ptr<surface_span_t> spans, int i):ptr<surface_span_t> {
    return (spans as anyptr as int + i * @sizeof(surface_span_t)) as anyptr as ptr<surface_span_t>
}

// The widest piece first: a row not known takes its color.
fn surface_layers_t.spans(*self, ptr<surface_span_t> spans, int n, i32 y0, i32 y1):void {
    var widest = 0
    for var i = 1; i < n; i += 1 {
        var s = surface_span_at(spans, i)
        var w = surface_span_at(spans, widest)
        if s.x1 - s.x0 > w.x1 - w.x0 { widest = i }
    }
    var first = surface_span_at(spans, widest)
    self.surface.paint_rows(self.px, irect_t{x0: first.x0, y0: y0, x1: first.x1, y1: y1}, first.color)
    for var i = 0; i < n; i += 1 {
        if i != widest {
            var s = surface_span_at(spans, i)
            self.surface.paint_rows(self.px, irect_t{x0: s.x0, y0: y0, x1: s.x1, y1: y1}, s.color)
        }
    }
}

// Of `count` rows from `row` on, `step` bytes from one record to the next, those that are in the columns asked for what the
// rows from `source` on are: the same color with nothing drawn over it. How many there are before the first that is not.
asm rows_still(anyptr row, anyptr source, i64 count, i64 step, u64 ask_lo, u64 ask_hi):i64 {
    i64 n = 0
next_row:
    BGE n, count, done
    u64 head = LD [row]
    u64 other = LD [source]
    BNE head, other, done
    // Neither is known.
    head = USHR head, 32
    BEQ head, 0, done
    u64 a = LD [row + @offsetof(surface_row_t, lo)]
    u64 b = LD [source + @offsetof(surface_row_t, lo)]
    a = OR a, b
    a = AND a, ask_lo
    BNE a, 0, done
    a = LD [row + @offsetof(surface_row_t, hi)]
    b = LD [source + @offsetof(surface_row_t, hi)]
    a = OR a, b
    a = AND a, ask_hi
    BNE a, 0, done
    row = ADD row, step
    source = ADD source, step
    n = ADD n, 1
    JMP next_row
done:
    RET n
}

// Pixels of a row that are put back: x0..x1, the columns they lie in, and those of them that they cover.
type surface_part_t = struct {
    int x0
    int x1
    surface_mask_t range
    surface_mask_t inner
}

fn surface_t.part(*self, int x0, int x1):surface_part_t {
    var p = surface_part_t{x0: x0, x1: x1}
    if x0 >= x1 { return p }
    var to = ((x1 - 1) >> self.shift) + 1
    var inner_to = x1 >> self.shift
    if x1 == self.width { inner_to = to }
    p.range = surface_mask(x0 >> self.shift, to)
    p.inner = surface_mask((x0 + (1 << self.shift) - 1) >> self.shift, inner_to)
    return p
}

// The pixels `p` of the row at `from`, whose record is `source`, to the row at `line`, whose record is `row`. With `kept`
// only those columns are at `from` that something was drawn in (save). False when there was nothing to write.
fn surface_t.put_back(*self, int line, ptr<surface_row_t> row, int from, ptr<surface_row_t> source, ptr<surface_part_t> p, bool kept):bool {
    if p.x0 >= p.x1 { return false }
    var lo = source.lo & p.range.lo
    var hi = source.hi & p.range.hi
    if row.known != 0 && source.known != 0 && row.color == source.color {
        // What was drawn here alone gets the color back, which the pixels at `from` have.
        var own_lo = row.lo & ~lo & p.range.lo
        var own_hi = row.hi & ~hi & p.range.hi
        if (lo | hi | own_lo | own_hi) == 0 { return false }
        if kept {
            var run = surface_run_t{line: line, rows: 1, color: row.color}
            self.fill_bits(&run, own_lo, 0, p.x0, p.x1)
            self.fill_bits(&run, own_hi, 64, p.x0, p.x1)
            own_lo = 0
            own_hi = 0
        }
        self.copy_bits(line, from, lo | own_lo, 0, p.x0, p.x1)
        self.copy_bits(line, from, hi | own_hi, 64, p.x0, p.x1)
        row.lo = (row.lo & ~p.inner.lo) | lo
        row.hi = (row.hi & ~p.inner.hi) | hi
        return true
    }
    var flat = source.known != 0 && (kept || (lo | hi) == 0)
    if flat { fill_u32((line + p.x0 * 4) as anyptr, p.x1 - p.x0, source.color) }
    if !flat {
        libc.memcpy((line + p.x0 * 4) as anyptr, (from + p.x0 * 4) as anyptr, ((p.x1 - p.x0) * 4) as u64)
    } else if (lo | hi) != 0 {
        self.copy_bits(line, from, lo, 0, p.x0, p.x1)
        self.copy_bits(line, from, hi, 64, p.x0, p.x1)
    }
    if p.x0 == 0 && p.x1 == self.width {
        *row = *source
        return true
    }
    row.lo = row.lo | p.range.lo
    row.hi = row.hi | p.range.hi
    return true
}

// After the ring turned by `by` rows: how many of the rows from row `y` on, in the order they are put back in and up to the
// next of `ends`, are what they were in the columns asked for. Row `y` is.
fn surface_t.still(*self, int y, int by, [int; 5] ends, surface_mask_t ask):int {
    var row = self.first + y
    if row >= self.ring { row -= self.ring }
    var source = row - by
    if source < 0 { source += self.ring }
    if source >= self.ring { source -= self.ring }
    var up = by > 0
    var count = self.ring
    var step = @sizeof(surface_row_t)
    if up {
        // Down to row 0 or the first record.
        count = y + 1
        if row + 1 < count { count = row + 1 }
        if source + 1 < count { count = source + 1 }
        step = 0 - step
    } else {
        if self.ring - row < count { count = self.ring - row }
        if self.ring - source < count { count = self.ring - source }
    }
    var i = 0
    for i < 5 {
        var end = ends[i]
        i += 1
        var before = end - y
        if up { before = y - end + 1 }
        if before > 0 && before < count { count = before }
    }
    var at = self.rows as anyptr as int
    return rows_still((at + row * @sizeof(surface_row_t)) as anyptr, (at + source * @sizeof(surface_row_t)) as anyptr, count, step, ask.lo, ask.hi)
}

// Moves the pixels in `rect` by `dy` rows as canvas_t.move_rect does, by turning the ring and putting back what lies
// outside `rect`. The rows the move leaves behind hold anything. `pixels` is the frame, whose start moves. False,
// with nothing done, when there is no ring or more lies outside `rect` than inside.
pub fn surface_t.scroll(*self, ptr<vec<u32>> pixels, irect_t rect_in, i32 dy):bool {
    var rect = rect_in.intersect(irect_new(0, 0, self.width as i32, self.height as i32))
    var by = 0 - (dy as int)
    var far = by
    if far < 0 { far = 0 - far }
    self.settle()
    self.painted = irect_t{}
    if self.size == 0 || by == 0 || rect.is_empty() || far >= rect.height() { return false }
    var y0 = rect.y0 as int
    var y1 = rect.y1 as int
    var x0 = rect.x0 as int
    var x1 = rect.x1 as int
    if rect.pixels() * 2 < self.width * self.height { return false }
    self.touched = irect_t{}
    var before = self.offset
    var first = self.first
    var last = self.height
    var keeps = y0 > 0 || y1 < last || x0 > 0 || x1 < self.width
    // Putting rows back writes up to `far` rows past an end of the frame, over rows at the other end when the ring
    // has no room for them: those are read from a copy.
    var lost = 0
    if keeps { lost = ((last + far) * self.pitch - self.size + self.pitch - 1) / self.pitch }
    if lost < 0 { lost = 0 }
    var lost_from = 0
    if by < 0 { lost_from = last - lost }
    if lost > 0 { self.save(before, first, lost_from, lost, rect) }
    self.offset = self.around(before + by * self.pitch)
    self.first = first + by
    if self.first < 0 { self.first += self.ring }
    if self.first >= self.ring { self.first -= self.ring }
    if !self.exact {
        // The rows that come in are other memory than their records tell of.
        var all = surface_mask(0, self.columns)
        for var i = 0; i < far; i += 1 {
            var row = self.row(i)
            if by > 0 { row = self.row(last - 1 - i) }
            row.known = 0
            row.lo = all.lo
            row.hi = all.hi
            row.owed_lo = 0
            row.owed_hi = 0
        }
    }
    (pixels as anyptr as ptr<vec_header_t>).data = (self.base as int + self.offset) as anyptr
    if !keeps { return true }
    // What is put back beside `rect`, and of the rows above and below.
    var left = self.part(0, x0)
    var right = self.part(x1, self.width)
    var all = self.part(0, self.width)
    var beside = surface_mask_t{lo: left.range.lo | right.range.lo, hi: left.range.hi | right.range.hi}
    // From the last row up when rows go to later memory, from the first down when they go to earlier.
    var n = 0
    for n < last {
        var y = n
        if by > 0 { y = last - 1 - n }
        var outside = y < y0 || y >= y1
        if !outside && x0 == 0 && x1 == self.width {
            n += y1 - y0
            continue
        }
        n += 1
        var line = self.base as int + self.offset + y * self.pitch
        var from = self.base as int + self.around(before + y * self.pitch)
        var at = first + y
        if at >= self.ring { at -= self.ring }
        var source = (self.rows as anyptr as int + at * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
        var kept = y >= lost_from && y < lost_from + lost
        if kept {
            from = self.saved as int + (y - lost_from) * self.pitch
            source = (self.saved_rows as anyptr as int + (y - lost_from) * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
        }
        var row = self.row(y)
        if outside {
            if self.put_back(line, row, from, source, &all, kept) || kept { continue }
            n += self.still(y, by, [y0, y1, lost_from, lost_from + lost, last], all.range) - 1
        } else {
            var wrote = self.put_back(line, row, from, source, &left, kept)
            if self.put_back(line, row, from, source, &right, kept) || wrote || kept { continue }
            n += self.still(y, by, [y0, y1, lost_from, lost_from + lost, last], beside) - 1
        }
    }
    return true
}

// Moves the pixels in `rect` by `dy` rows, as canvas_t.move_rect does, copying only the columns that differ.
pub fn surface_t.shift_rows(*self, ptr<u32> px, irect_t rect_in, i32 dy):void {
    var rect = rect_in.intersect(irect_new(0, 0, self.width as i32, self.height as i32))
    var by = dy as int
    var y0 = rect.y0 as int
    var y1 = rect.y1 as int
    if by > 0 { y0 += by } else { y1 += by }
    if rect.is_empty() || by == 0 || y0 >= y1 { return }
    self.settle()
    self.painted = irect_t{}
    self.touched = irect_t{}
    var part = self.part(rect.x0 as int, rect.x1 as int)
    var n = y1 - y0
    var i = 0
    for i < n {
        var y = y0 + i
        if by > 0 { y = y1 - 1 - i }
        i += 1
        var line = px as anyptr as int + y * self.pitch
        self.put_back(line, self.row(y), line - by * self.pitch, self.row(y - by), &part, false)
    }
}

fn surface_t.around(*self, int offset):int {
    var o = offset
    if o < 0 { o += self.size }
    if o >= self.size { o -= self.size }
    return o
}

// The pixels x0..x1 of the row at `from`, whose record is `source`, to the row at `line`: those of the columns something was
// drawn in, or all when nothing is known of it.
fn surface_t.keep_row(*self, int line, int from, ptr<surface_row_t> source, int x0, int x1):void {
    if source.known != 0 {
        self.copy_bits(line, from, source.lo, 0, x0, x1)
        self.copy_bits(line, from, source.hi, 64, x0, x1)
    } else if x0 < x1 {
        libc.memcpy((line + x0 * 4) as anyptr, (from + x0 * 4) as anyptr, ((x1 - x0) * 4) as u64)
    }
}

// Copies what lies outside `rect` in `count` rows from row `from` on, of the frame that starts at byte `offset` with its
// records at `first`.
fn surface_t.save(*self, int offset, int first, int from, int count, irect_t rect):void {
    if count > self.saved_len {
        self.saved = libc.realloc(self.saved, (count * self.pitch) as u64)
        self.saved_rows = libc.realloc(self.saved_rows as anyptr, (count * @sizeof(surface_row_t)) as u64) as ptr<surface_row_t>
        self.saved_len = count
    }
    for var i = 0; i < count; i += 1 {
        var y = (from + i) as i32
        var to = self.saved as int + i * self.pitch
        var line = self.base as int + self.around(offset + (from + i) * self.pitch)
        var at = first + from + i
        if at >= self.ring { at -= self.ring }
        var row = (self.rows as anyptr as int + at * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>
        if y < rect.y0 || y >= rect.y1 {
            self.keep_row(to, line, row, 0, self.width)
        } else {
            self.keep_row(to, line, row, 0, rect.x0 as int)
            self.keep_row(to, line, row, rect.x1 as int, self.width)
        }
        *((self.saved_rows as anyptr as int + i * @sizeof(surface_row_t)) as anyptr as ptr<surface_row_t>) = *row
    }
}
