mod render

import allocator as ac
import libc

// The antialiased corner of a rounded rectangle, worked out once per radius. canvas.rs takes a square root for every
// pixel of the corner columns of every row, each time a box is drawn; here a row reads where its corner starts, where
// it is solid, and the coverage of the few pixels between.

// Corners larger than this are worked out pixel by pixel.
const CORNER_MASK_MAX = 96
// Places in the table (a power of two), and how many of them are taken before it starts over.
const CORNER_MASKS = 64
const CORNER_MASKS_FULL = 56

type corner_mask_t = struct {
    u32 bits
    int n
    // Per row from the outer edge: the first pixel with any coverage and the first one fully covered.
    vec<u8> first
    vec<u8> full
    // n * n coverages, and the same with the columns the other way around, for corners on the right.
    vec<u8> coverage
    vec<u8> mirrored
}

type corner_masks_t = struct {
    vec<corner_mask_t> places
    int taken
    bool ready
}

corner_masks_t g_corner_masks = corner_masks_t{}

fn corner_mask_bits(f32 radius):u32 {
    var p = &radius as anyptr as ptr<u32>
    return *p
}

// Coverage (0-255) of the pixel `column`, `row` from the outer edges of a corner of `radius`: rounded_coverage's.
fn corner_mask_at(f32 radius, int column, int row):u32 {
    var side = (libc.ceilf(radius) as i32) * 2
    return rounded_coverage(irect_new(0, 0, side, side), radius, column as i32, row as i32)
}

// Before a rectangle asks for its masks: makes room for all four. Masks last until the next call.
// Whether four more may have the next corner_masks_begin drop them all.
fn corner_masks_near_full():bool { return g_corner_masks.taken + 4 >= CORNER_MASKS_FULL }

// Has the masks of the corners of a rectangle ready, and room so that nobody drops one while they are looked up.
fn corner_masks_for(ptr<f32> radii, f32 limit):void {
    if corner_masks_near_full() { g_corner_masks.taken = CORNER_MASKS_FULL }
    corner_masks_begin()
    var i = 0
    for i < 4 {
        var r = clamp_f32(canvas_f32_at(radii, i), 0.0, limit)
        i += 1
        if r > 0.0 && r <= (CORNER_MASK_MAX as f32) { corner_mask_of(r) }
    }
}

fn corner_masks_begin():void {
    if !g_corner_masks.ready {
        g_corner_masks.places = vec<corner_mask_t>.alloc(&ac.heap, corner_mask_t{}, CORNER_MASKS)
        g_corner_masks.ready = true
    }
    if g_corner_masks.taken < CORNER_MASKS_FULL { return }
    var i = 0
    for i < CORNER_MASKS {
        var mask = &g_corner_masks.places[i]
        if mask.n > 0 {
            mask.first.deinit()
            mask.full.deinit()
            mask.coverage.deinit()
            mask.mirrored.deinit()
            mask.n = 0
        }
        i += 1
    }
    g_corner_masks.taken = 0
}

// The mask of a corner of `radius`, more than 0 and at most CORNER_MASK_MAX.
fn corner_mask_of(f32 radius):ptr<corner_mask_t> {
    var bits = corner_mask_bits(radius)
    var slot = ((bits * (2654435761 as u32)) >> 26) as int
    var mask = &g_corner_masks.places[slot]
    for mask.n > 0 {
        if mask.bits == bits { return mask }
        slot = (slot + 1) & (CORNER_MASKS - 1)
        mask = &g_corner_masks.places[slot]
    }
    var n = libc.ceilf(radius) as int
    g_corner_masks.taken += 1
    mask.bits = bits
    mask.n = n
    mask.first = vec<u8>.alloc(&ac.heap, 0 as u8, n)
    mask.full = vec<u8>.alloc(&ac.heap, 0 as u8, n)
    mask.coverage = vec<u8>.alloc(&ac.heap, 0 as u8, n * n)
    mask.mirrored = vec<u8>.alloc(&ac.heap, 0 as u8, n * n)
    var row = 0
    for row < n {
        var first = n
        var full = n
        var column = n - 1
        for column >= 0 {
            var c = corner_mask_at(radius, column, row)
            mask.coverage[row * n + column] = c as u8
            mask.mirrored[row * n + n - 1 - column] = c as u8
            if c == 255 { full = column }
            if c > 0 { first = column }
            column -= 1
        }
        mask.first[row] = first as u8
        mask.full[row] = full as u8
        row += 1
    }
    return mask
}

// The coverages of `row`; its first and full columns are the caller's to read.
fn corner_mask_row(ptr<corner_mask_t> mask, int row):anyptr {
    return &mask.coverage[row * mask.n] as anyptr
}

// The coverages of `count` pixels from (x,y) on, which are of the square of corner `corner` of `area`, from the top left,
// clockwise.
fn corner_mask_read(ptr<corner_mask_t> mask, irect_t area, int corner, i32 y, i32 x, int count, anyptr out) {
    var row = (y - area.y0) as int
    if corner >= 2 { row = (area.y1 - 1 - y) as int }
    var bytes = corner_mask_row(mask, row)
    if corner == 0 || corner == 3 {
        libc.memmove(out, (bytes as int + (x - area.x0) as int) as anyptr, count as u64)
        return
    }
    var from = (area.x1 - 1 - x) as int
    var i = 0
    for i < count {
        *((out as int + i) as anyptr as ptr<u8>) = canvas_byte_at(bytes, from - i)
        i += 1
    }
}
