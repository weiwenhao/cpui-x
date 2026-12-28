mod render

import libc
import cpui.src.simd

// How the mask of a line is kept, and blended. On an amd64 processor it is kept as it is: AVX2 blends sixteen pixels a step,
// and what decides there is how fast the pixels go to memory, once each and in order.
//
// On arm64 only the pixels that glyphs cover at all are kept, eight in a row at a time: more than half of the box around a
// line is blank, and a glyph is not looked for where the row ends.
//
// The blocks stand row by row, and in a row from left to right but for one: that at the end of a row starts eight pixels
// before it, is blank where the block before it is, and comes first, so that it can be written with its blanks.
//
// What is kept starts with four bytes for each LINE_COLUMN pixels of each row: the first block that reaches into them, or
// the first of the row. After those of the last row comes the number of blocks, then the blocks.

// Read by the kernels below, which know its size: how much each pixel is covered, the first in the lowest byte, and where
// the first is, x in the lower half of `at` and y in the upper.
type line_block_t = struct {
    u32 cover_lo
    u32 cover_hi
    u32 at
}

const LINE_COLUMN = 256
// A line is at most so wide and high.
const LINE_BLOCKS_REACH = 65535

#target arm64
fn line_block_at(anyptr blocks, int i):ptr<line_block_t> {
    return (blocks as int + i * @sizeof(line_block_t)) as anyptr as ptr<line_block_t>
}

#target arm64
fn line_columns(int width):int { return (width + LINE_COLUMN - 1) / LINE_COLUMN }
#target arm64
fn line_start(anyptr kept, int i):ptr<u32> { return (kept as int + i * 4) as anyptr as ptr<u32> }
#target arm64
fn line_blocks_of(anyptr kept, int width, int height):anyptr { return line_start(kept, line_columns(width) * height + 1) as anyptr }

// The bytes that a line of `width` by `height` may take.
#target arm64
pub fn line_blocks_most(int width, int height):int {
    return (line_columns(width) * height + 1) * 4 + (width + 7) / 8 * height * @sizeof(line_block_t)
}

// Cuts a mask of `width`, eight or more, by `height` into blocks, written to `kept`. After the end of a row of the mask
// there are eight blank bytes at least. Returns the bytes it takes.
#target arm64
pub fn line_blocks_cut(int mask, int cols, int width, int height, anyptr kept):int {
    var blocks = line_blocks_of(kept, width, height)
    var columns = line_columns(width)
    var count = 0
    var y = 0
    for y < height {
        var row = mask + y * cols
        var first = count
        *line_start(kept, y * columns) = first as u32
        var column = 1
        var x = 0
        for x < width {
            var cover = *((row + x) as anyptr as ptr<u64>)
            if cover == 0 {
                x += 8
                continue
            }
            // The block before it ends here, or there is a blank.
            var past = x
            x += surface_ctz(cover) >> 3
            var b = line_block_at(blocks, count)
            if x + 8 > width {
                cover = *((row + width - 8) as anyptr as ptr<u64>)
                if past > width - 8 { cover = cover & ~surface_low((past - width + 8) * 8) }
                b = line_block_at(blocks, first)
                libc.memmove(line_block_at(blocks, first + 1) as anyptr, b as anyptr, ((count - first) * @sizeof(line_block_t)) as u64)
                for k in 1..column { *line_start(kept, y * columns + k) += 1 }
                x = width - 8
            } else {
                for column * LINE_COLUMN < x + 8 {
                    *line_start(kept, y * columns + column) = count as u32
                    column += 1
                }
                cover = *((row + x) as anyptr as ptr<u64>)
            }
            b.cover_lo = cover as u32
            b.cover_hi = (cover >> 32) as u32
            b.at = ((y as u32) << 16) | (x as u32)
            count += 1
            x += 8
        }
        for column < columns {
            *line_start(kept, y * columns + column) = count as u32
            column += 1
        }
        y += 1
    }
    *line_start(kept, columns * height) = count as u32
    return line_block_at(blocks, count) as anyptr as int - (kept as int)
}

// The color a line is blended in, and how: over the color `under`, whatever is there, with `flat`. `base` is where the
// first pixel of its box is, `stride` the pixels of a row.
pub type line_ink_t = struct {
    anyptr base
    int stride
    u32 color
    int keep_alpha
    bool flat
    u32 under
}

// Blends of the line of `width` by `height` kept at `kept` the pixels from x0 to x1 and from y0 to y1.
#target arm64
pub fn line_ink_t.draw(*self, anyptr kept, int width, int height, int x0, int y0, int x1, int y1):void {
    var blocks = line_blocks_of(kept, width, height)
    var columns = line_columns(width)
    if x0 > 0 || x1 < width {
        var left = x0
        for left < x1 {
            var right = left + LINE_WINDOW
            if right + 8 > x1 { right = x1 }
            self.window(kept, blocks, columns, left, y0, right, y1)
            left = right
        }
        return
    }
    var starts = line_start(kept, y0 * columns)
    if self.flat {
        mix_rows_flat((self.base as int + y0 * self.stride * 4) as anyptr, self.stride * 4, starts as anyptr, columns, blocks, width, y1 - y0, self.color, self.under)
        return
    }
    var from = *starts as int
    var count = *line_start(kept, y1 * columns) as int - from
    if count > 0 { mix_blocks(self.base, self.stride * 4, line_block_at(blocks, from) as anyptr, count, self.color, self.keep_alpha) }
}

// Some rows of the mask of a part of a line, which is up to eight pixels wider than LINE_WINDOW, with eight bytes before
// and after it for the blocks that reach over its ends.
const LINE_WINDOW = 128
const LINE_WINDOW_ROWS = 8
const LINE_WINDOW_WORDS = 19
type line_window_t = struct {
    [u64; 152] words
}

// The same for a part no wider than that: it is put together to a mask again.
#target arm64
fn line_ink_t.window(*self, anyptr kept, anyptr blocks, int columns, int x0, int y0, int x1, int y1):void {
    var pitch = LINE_WINDOW_WORDS * 8
    var window = line_window_t{}
    var mask = &window as anyptr as int + 8
    var column = x0 / LINE_COLUMN
    var y = y0
    for y < y1 {
        var rows = y1 - y
        if rows > LINE_WINDOW_ROWS { rows = LINE_WINDOW_ROWS }
        if y > y0 { libc.memset(&window as anyptr, 0, (LINE_WINDOW_ROWS * pitch) as u64) }
        var k = 0
        for k < rows {
            var first = *line_start(kept, (y + k) * columns) as int
            var end = *line_start(kept, (y + k + 1) * columns) as int
            var to = mask + k * pitch - x0
            k += 1
            if first == end { continue }
            // The first of a row may be its last.
            line_window_add(to, line_block_at(blocks, first), x0, x1)
            var i = *line_start(kept, (y + k - 1) * columns + column) as int
            if i == first { i += 1 }
            for i < end && line_window_add(to, line_block_at(blocks, i), x0, x1) { i += 1 }
        }
        var line = (self.base as int + (y * self.stride + x0) * 4) as anyptr
        if self.flat && x1 - x0 >= 8 {
            mix_over_flat(line, mask as anyptr, x1 - x0, rows, self.stride * 4, pitch, self.color, self.under)
        } else {
            if self.flat { fill_rows(line, x1 - x0, self.under, rows, self.stride * 4) }
            mix_coverage_rows(line, mask as anyptr, x1 - x0, self.color, self.keep_alpha, rows, self.stride, pitch)
        }
        y += rows
    }
}

// Adds a block to a row of a mask whose first column would be at `to`, when it is between x0 and x1. False from the first
// on that comes after.
#target arm64
fn line_window_add(int to, ptr<line_block_t> b, int x0, int x1):bool {
    var x = (b.at & 0xffff) as int
    if x >= x1 { return false }
    if x + 8 > x0 {
        var p = (to + x) as anyptr as ptr<u64>
        *p = *p | (b.cover_lo as u64) | ((b.cover_hi as u64) << 32)
    }
    return true
}

#target amd64, riscv64
pub fn line_blocks_most(int width, int height):int { return ((width + 7) & -8) * height }

#target amd64, riscv64
pub fn line_blocks_cut(int mask, int cols, int width, int height, anyptr kept):int {
    var pitch = (width + 7) & -8
    var y = 0
    for y < height {
        libc.memcpy((kept as int + y * pitch) as anyptr, (mask + y * cols) as anyptr, pitch as u64)
        y += 1
    }
    return pitch * height
}

#target amd64, riscv64
pub fn line_ink_t.draw(*self, anyptr kept, int width, int height, int x0, int y0, int x1, int y1):void {
    var pitch = (width + 7) & -8
    var from = (kept as int + y0 * pitch + x0) as anyptr
    var to = (self.base as int + (y0 * self.stride + x0) * 4) as anyptr
    if self.flat && x1 - x0 >= 8 {
        mix_over_flat(to, from, x1 - x0, y1 - y0, self.stride * 4, pitch, self.color, self.under)
        return
    }
    if self.flat { fill_rows(to, x1 - x0, self.under, y1 - y0, self.stride * 4) }
    mix_coverage_rows(to, from, x1 - x0, self.color, self.keep_alpha, y1 - y0, self.stride, pitch)
}

// The smaller and the greater of two addresses.
#target arm64
inst UMIN(reg64 a, reg64 b):(reg64 d) -> {
    // cmp a, b; csel d, a, b, lo
    return [0xeb00001f | (b.id << 16) | (a.id << 5), 0x9a803000 | (b.id << 16) | (a.id << 5) | d.id]
}

#target arm64
inst UMAX(reg64 a, reg64 b):(reg64 d) -> {
    // cmp a, b; csel d, a, b, hi
    return [0xeb00001f | (b.id << 16) | (a.id << 5), 0x9a808000 | (b.id << 16) | (a.id << 5) | d.id]
}

// Writes `rows` rows of a line, `width` pixels from `base` on, `stride` bytes apart, in the opaque `color` over `under`,
// whatever is there, as mix_over_flat does: its blocks and the color between them, in one go, for lines of text are more
// than the nearest cache holds. The blocks of a row are those from `starts` on up to the number `step` places later.
#target arm64
asm mix_rows_flat(anyptr base, int stride, anyptr starts, int step, anyptr blocks, int width, int rows, u32 color, u32 under):int {
    u32 cb = AND color, 255
    u32 cg = SHR color, 8
    cg = AND cg, 255
    u32 cr = SHR color, 16
    cr = AND cr, 255
    u32 ub = AND under, 255
    u32 ug = SHR under, 8
    ug = AND ug, 255
    u32 ur = SHR under, 16
    ur = AND ur, 255
    cb = SUB cb, ub
    cg = SUB cg, ug
    cr = SUB cr, ur
    ub = MUL ub, 255
    ub = ADD ub, 128
    ug = MUL ug, 255
    ug = ADD ug, 128
    ur = MUL ur, 255
    ur = ADD ur, 128
    u16x8 db = simd.VDUP8H cb
    u16x8 dg = simd.VDUP8H cg
    u16x8 dr = simd.VDUP8H cr
    u16x8 bb = simd.VDUP8H ub
    u16x8 bg = simd.VDUP8H ug
    u16x8 br = simd.VDUP8H ur
    u32 ones = 0xffffffff
    u32x4 v_ones = simd.VDUP4S ones
    u32 opaque = 0xff000000
    u32 ground = OR under, opaque
    u32x4 v_under = simd.VDUP4S ground
    i64 last = SUB width, 8
    last = SHL last, 2
    u32 number = LD [starts]
    i64 n = UEXT number
    n = MUL n, 12
    anyptr block = ADD blocks, n
    i64 row = 0
next_row:
    BGE row, rows, done
    starts = LEA [starts + step * 4]
    number = LD [starts]
    n = UEXT number
    n = MUL n, 12
    anyptr end = ADD blocks, n
    // The last eight pixels first: from here on what is written before a block may reach into it, and nothing has to stop
    // short of the end.
    anyptr edge = ADD base, last
    simd.VSTP v_under, v_under, edge, 0
    // Up to here all is written.
    anyptr at = MOV base
    BGE block, end, rest
next:
    u16 column = LD [block + 8]
    i64 x = UEXT column
    anyptr p = LEA [base + x * 4]
    anyptr q = UMIN at, p
    simd.VSTP v_under, v_under, q, 0
    q = ADD q, 32
    BULT q, p, gap
mix:
    u32x4 w8 = simd.VLDD block
    block = ADD block, 12
    u16x8 w = simd.VUXTL8 w8
    u16x8 b = simd.VMLA16 bb, w, db
    u16x8 g = simd.VMLA16 bg, w, dg
    u16x8 r = simd.VMLA16 br, w, dr
    b = simd.VUSRA8 b
    g = simd.VUSRA8 g
    r = simd.VUSRA8 r
    u16x8 lo2 = simd.VTRN2B b, g
    u16x8 hi2 = simd.VTRN2B r, v_ones
    u32x4 lo = simd.VZIP1H lo2, hi2
    u32x4 hi = simd.VZIP2H lo2, hi2
    simd.VSTP lo, hi, p, 0
    p = ADD p, 32
    at = UMAX at, p
    BULT block, end, next
rest:
    BGE at, edge, end_row
    simd.VSTP v_under, v_under, at, 0
    at = ADD at, 32
    JMP rest
gap:
    simd.VSTP v_under, v_under, q, 0
    q = ADD q, 32
    BULT q, p, gap
    JMP mix
end_row:
    base = ADD base, stride
    row = ADD row, 1
    JMP next_row
done:
    RET row
}

// Blends `count` blocks, one or more, in `color` over what is there, as mix_coverage_rows does; `base` is where the first
// pixel of the line is.
#target arm64
asm mix_blocks(anyptr base, int stride, anyptr blocks, int count, u32 color, int keep_alpha):int {
    u32 opaque = 0xff000000
    u32 opacity = SHR color, 24
    u32 source = OR color, opaque
    u32 force = 0
    BNE keep_alpha, 0, vecs
    force = OR force, opaque
vecs:
    u32x4 v_force = simd.VDUP4S force
    u32x4 v_src = simd.VDUP4S source
    u16x8 v_opacity = simd.VDUP8H opacity
    u32 half = 128
    u16x8 v_half = simd.VDUP8H half
    i64 bytes = MUL count, 12
    anyptr end = ADD blocks, bytes
next:
    u32x4 w8 = simd.VLDD blocks
    u32 at = LD [blocks + 8]
    blocks = ADD blocks, 12
    i64 x = UEXT at
    i64 y = SHR x, 16
    x = AND x, 0xffff
    y = MUL y, stride
    anyptr p = ADD base, y
    p = LEA [p + x * 4]
    BEQ opacity, 255, whole
    u16x8 s = simd.VUXTL8 w8
    s = simd.VMLA16 v_half, s, v_opacity
    s = simd.VUSRA8 s
    w8 = simd.VUZP2 s, s
whole:
    u32x4 z = simd.VZIP1B w8, w8
    u32x4 wlo = simd.VZIP1H z, z
    u32x4 whi = simd.VZIP2H z, z
    u32x4 d0 = VLD [p]
    u32x4 d1 = VLD [p + 16]
    u32x4 i0 = simd.VMVN wlo
    u32x4 i1 = simd.VMVN whi
    // u = s * w + d * (255 - w), the channel is the high byte of u + ((u + 128) >> 8) + 128
    u16x8 a0 = simd.VUMULL v_src, wlo
    u16x8 a1 = simd.VUMULL2 v_src, wlo
    a0 = simd.VUMLAL a0, d0, i0
    a1 = simd.VUMLAL2 a1, d0, i0
    u16x8 k0 = simd.VURSHR8H a0, 8
    u16x8 k1 = simd.VURSHR8H a1, 8
    u32x4 r0lo = simd.VRADDHN a0, k0
    u32x4 r0hi = simd.VRADDHN a1, k1
    u32x4 r0 = simd.VZIP1D r0lo, r0hi
    r0 = VOR r0, v_force
    u16x8 c0 = simd.VUMULL v_src, whi
    u16x8 c1 = simd.VUMULL2 v_src, whi
    c0 = simd.VUMLAL c0, d1, i1
    c1 = simd.VUMLAL2 c1, d1, i1
    u16x8 m0 = simd.VURSHR8H c0, 8
    u16x8 m1 = simd.VURSHR8H c1, 8
    u32x4 r1lo = simd.VRADDHN c0, m0
    u32x4 r1hi = simd.VRADDHN c1, m1
    u32x4 r1 = simd.VZIP1D r1lo, r1hi
    r1 = VOR r1, v_force
    simd.VSTP r0, r1, p, 0
    BULT blocks, end, next
    RET count
}
