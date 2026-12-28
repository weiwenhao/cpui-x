mod render

import libc
import cpui.src.simd

// Lines of text kept as one mask: what the glyphs of a line cover, put together once and blended in one go, by the blocks
// of line_blocks.x. It is the same in every color and over everything, and takes a fraction of the pixels themselves
// (line_strip.x), which text with a coverage for each of red, green and blue is still kept as.
//
// Where two glyphs share a pixel, both blend into it, one after the other, and rounding leaves something else than one of
// their sum would: those pixels are told apart, with what the later glyphs cover.

type line_twice_t = struct {
    i32 x
    i32 y
    u32 cover
}

// The number that line `line` has in line_strips_t when it is kept as a mask.
fn line_mask_id(u64 line):u64 { return line | ((1 as u64) << 63) }

// The most pixels covered twice, as joined letters have them.
const LINE_TWICE_MOST = 1024

// glyph_op_t.format of a mask over anything, and over what is all of the color `under`.
const GLYPH_FORMAT_LINE = 87
const GLYPH_FORMAT_LINE_FLAT = 86
// And of a glyph's coverage over that.
const GLYPH_FORMAT_FLAT = 85

// What a mask depends on besides its line and place: light text may have other glyphs.
fn frame_t.line_mask_key(*self):u32 {
    if self.dark { return 1 }
    return 0
}

// Draws a line from its mask if there is one.
fn frame_t.draw_mask(*self, u64 line, f32 origin, f32 baseline, i32 base_row, u32 color, irect_t clip):bool {
    var strips = self.glyphs.strips
    if strips == null || strips.off || line == 0 { return false }
    var below = f32_bits(baseline * self.scale - libc.floorf(baseline * self.scale))
    var s = strips.find(line_mask_id(line), f32_bits(self.scale), f32_bits(origin), below, self.line_mask_key(), false, 0)
    if s == null { return false }
    s.used = strips.frame
    var area = irect_new(s.left + self.shift_x, base_row + s.top, s.width, s.height)
    var v = self.canvas.seen(area, clip)
    if v.is_empty() { return true }
    var surface = self.canvas.surface
    var under = 0 as u32
    var flat = self.canvas.over_one(v, color, &under)
    if self.pending != null {
        self.pending.push_line(&self.canvas, s, area, color, v, flat, under)
        return true
    }
    if surface != null { if flat { surface.cover(v) } else { surface.touch(v) } }
    self.canvas.line_mask(s, area, v, color, flat, under)
    return true
}

// Blends the part `v` of the line `s`, which lies over `area`, in `color`; with `flat` over the color `under`, whatever is
// there.
fn canvas_t.line_mask(*self, ptr<line_strip_t> s, irect_t area, irect_t v, u32 color, bool flat, u32 under):void {
    var ink = line_ink_t{base: (self.span(area.y0, area.x0, area.x0)) as anyptr, stride: self.stride, color: color, flat: flat, under: under}
    if self.alpha { ink.keep_alpha = 1 }
    ink.draw(s.px, area.width(), area.height(), (v.x0 - area.x0) as int, (v.y0 - area.y0) as int, (v.x1 - area.x0) as int, (v.y1 - area.y0) as int)
    var twice = s.px as int + s.cols
    var i = 0
    for i < s.twice {
        var t = (twice + i * @sizeof(line_twice_t)) as anyptr as ptr<line_twice_t>
        i += 1
        var x = area.x0 + t.x
        var y = area.y0 + t.y
        if x < v.x0 || x >= v.x1 || y < v.y0 || y >= v.y1 { continue }
        var p = self.pixel_ptr(y, x)
        if self.alpha { *p = blend_pixel_alpha(*p, color, t.cover) } else { *p = blend_pixel(*p, color, t.cover) }
    }
}

// Draws the coverage of a glyph of `area` in the opaque `color` over pixels that are all of the color `under`.
fn canvas_t.glyph_flat(*self, irect_t area, anyptr data, u32 color, u32 under, irect_t clip):void {
    var v = self.visible(area, clip)
    if v.width() < 8 {
        self.coverage(area, data, color, clip)
        return
    }
    if v.height() <= 0 { return }
    var w = area.width()
    var from = (data as int + ((v.y0 - area.y0) as int) * w + (v.x0 - area.x0) as int) as anyptr
    mix_over_flat(self.span(v.y0, v.x0, v.x1) as anyptr, from, v.width(), v.height(), self.stride * 4, w, color, under)
}

// Keeps a line just found in the glyph cache, whose `count` glyphs lie in `ink` as a whole, as a mask, once it was asked
// for before. False when its glyphs are not made of coverage alone.
fn frame_t.keep_mask(*self, u64 line, f32 origin, f32 baseline, i32 base_row, bool lifted, irect_t ink, int count):bool {
    var visible = self.glyphs.visible
    var i = 0
    for i < count {
        var sprite = visible[i].sprite as anyptr as ptr<glyph_sprite_t>
        if sprite.format != GLYPH_FORMAT_COVERAGE { return false }
        i += 1
    }
    var strips = self.glyphs.strips
    if strips == null || strips.off || line == 0 || ink.pixels() > LINE_STRIP_LARGEST { return true }
    var width = ink.width()
    var height = ink.height()
    if width > LINE_BLOCKS_REACH || height > LINE_BLOCKS_REACH { return true }
    var below = f32_bits(baseline * self.scale - libc.floorf(baseline * self.scale))
    var s = strips.ask(line_mask_id(line), f32_bits(self.scale), f32_bits(origin), below, self.line_mask_key(), 0)
    if s == null { return true }
    // Too narrow for a block: it is drawn from its glyphs.
    if width < 8 {
        s.cols = -1
        return true
    }
    // Room for as many blocks as there can be, then for the mask and what is covered twice in it: all but what is found is
    // given back below.
    var cols = ((width + 7) & -8) + 8
    var size = @sizeof(line_twice_t)
    var most = (line_blocks_most(width, height) + 7) & -8
    var px = strips.take(s, most + cols * height + LINE_TWICE_MOST * size)
    if px == null { return true }
    var mask = px as int + most
    libc.memset(mask as anyptr, 0, (cols * height) as u64)
    var twice = 0
    i = 0
    for i < count {
        var v = &visible[i]
        i += 1
        var sprite = v.sprite as anyptr as ptr<glyph_sprite_t>
        var to = mask + ((v.area.y0 - ink.y0) as int) * cols + ((v.area.x0 - ink.x0) as int)
        twice = line_mask_add(mask, to, cols, height, &sprite.data[0] as anyptr as int, v.area.width(), v.area.height(), twice)
        if twice > LINE_TWICE_MOST {
            // Drawn from its glyphs from now on.
            strips.keep_only(px, 0)
            s.cols = -1
            return true
        }
    }
    var bytes = line_blocks_cut(mask, cols, width, height, px)
    libc.memmove((px as int + bytes) as anyptr, (mask + cols * height) as anyptr, (twice * size) as u64)
    strips.keep_only(px, bytes + twice * size)
    s.px = px
    s.cols = bytes
    s.twice = twice
    s.lifted = lifted
    s.used = strips.frame
    s.left = ink.x0 - self.shift_x
    s.top = ink.y0 - base_row
    s.width = ink.x1 - ink.x0
    s.height = ink.y1 - ink.y0
    return true
}

// The highest bit of each byte of `v` that is not 0.
fn line_bytes_set(u64 v):u64 { return (((v & 0x7f7f7f7f7f7f7f7f) + 0x7f7f7f7f7f7f7f7f) | v) & (0x8080808080808080 as u64) }

// Adds a glyph of `width` by `rows` bytes to the mask `px`, at `to`. Returns how many pixels are covered twice by now, more
// than LINE_TWICE_MOST when there is no room for them.
fn line_mask_add(int px, int to, int cols, int height, int from, int width, int rows, int twice_before):int {
    var twice = twice_before
    var end = px + cols * height
    var data_end = from + width * rows
    var y = 0
    for y < rows {
        var x = 0
        for x < width {
            // Eight pixels at a time; there is room for as many after the end of a row of the mask.
            u64 more = 0
            if from + x + 8 <= data_end {
                more = *((from + x) as anyptr as ptr<u64>)
                if width - x < 8 { more = more & surface_low((width - x) * 8) }
            } else {
                var last = width - 1
                for last >= x {
                    more = (more << 8) | (*((from + last) as anyptr as ptr<u8>) as u64)
                    last -= 1
                }
            }
            var has = (to + x) as anyptr as ptr<u64>
            var at = to + x - px
            x += 8
            if (line_bytes_set(more) & line_bytes_set(*has)) == 0 {
                *has = *has | more
                continue
            }
            var k = 0
            for k < 8 {
                var cover = ((more >> ((k * 8) as u64)) & 255) as u32
                var p = (px + at + k) as anyptr as ptr<u8>
                k += 1
                if cover == 0 { continue }
                if *p == 0 {
                    *p = cover as u8
                    continue
                }
                if twice == LINE_TWICE_MOST { return twice + 1 }
                *((end + twice * @sizeof(line_twice_t)) as anyptr as ptr<line_twice_t>) = line_twice_t{x: ((at + k - 1) % cols) as i32, y: ((at + k - 1) / cols) as i32, cover: cover}
                twice += 1
            }
        }
        from += width
        to += cols
        y += 1
    }
    return twice
}

// `rows` rows of `count` pixels, eight or more, that are all of the color `under` are blended with the opaque `color` by the
// coverage of `pitch` bytes a row, as mix_coverage_rows does; they are not read. A channel is
// (color * w + under * (255 - w) + 128) * 257 >> 16, and of that under * 255 + 128 and color - under are the same for all.
// The last eight pixels of a row are written over some that are done.
#target arm64
asm mix_over_flat(anyptr dst, anyptr coverage, int count, int rows, int stride, int pitch, u32 color, u32 under):int {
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
    i64 last = SUB count, 8
    i64 row = 0
next_row:
    BGE row, rows, done
    i64 at = 0
next:
    i64 q = LD [coverage + at]
    anyptr p = LEA [dst + at * 4]
    u32x4 w8 = simd.VINSD0 q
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
    BGE at, last, end_row
    at = ADD at, 8
    BLE at, last, next
    at = MOV last
    JMP next
end_row:
    dst = ADD dst, stride
    coverage = ADD coverage, pitch
    row = ADD row, 1
    JMP next_row
done:
    RET row
}

// Whether eight pixels are all covered or none is not asked here: a branch that goes wrong costs more than they do.
#target amd64
asm mix_over_flat_8(anyptr dst, anyptr coverage, int count, int rows, int stride, int pitch, u32 color, u32 under):int {
    stack [u32; 8] lanes
    anyptr sp = LEA lanes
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
    cb = AND cb, 0xffff
    cb = MUL cb, 0x10001
    cg = SUB cg, ug
    cg = AND cg, 0xffff
    cg = MUL cg, 0x10001
    cr = SUB cr, ur
    cr = AND cr, 0xffff
    cr = MUL cr, 0x10001
    ub = MUL ub, 255
    ub = ADD ub, 128
    ub = MUL ub, 0x10001
    ug = MUL ug, 255
    ug = ADD ug, 128
    ug = MUL ug, 0x10001
    ur = MUL ur, 255
    ur = ADD ur, 128
    ur = MUL ur, 0x10001
    u16x8 db = simd.VSPLAT cb
    u16x8 dg = simd.VSPLAT cg
    u16x8 dr = simd.VSPLAT cr
    u16x8 bb = simd.VSPLAT ub
    u16x8 bg = simd.VSPLAT ug
    u16x8 br = simd.VSPLAT ur
    u32 zero = 0
    u32x4 v_zero = simd.VINS4S zero
    u32 c257 = 0x01010101
    u16x8 v_257 = simd.VSPLAT c257
    u32 c256 = 0x01000100
    u16x8 v_256 = simd.VSPLAT c256
    [sp] = VST v_256
    u32 above = 0xff00ff00
    u32x4 v_above = simd.VSPLAT above
    [sp + 16] = VST v_above
    i64 last = SUB count, 8
    i64 row = 0
next_row:
    BGE row, rows, done
    i64 at = 0
next:
    i64 q = LD [coverage + at]
    anyptr p = LEA [dst + at * 4]
    u32x4 w8 = simd.VMOVQ q
    u16x8 w = simd.PUNPCKLBW w8, v_zero
    u16x8 b = VMUL w, db
    u16x8 g = VMUL w, dg
    u16x8 r = VMUL w, dr
    b = VADD b, bb
    g = VADD g, bg
    r = VADD r, br
    b = simd.PMULHUW b, v_257
    g = simd.PMULHUW g, v_257
    r = simd.PMULHUW r, v_257
    // Green and alpha in the high bytes: only what has to be is shuffled, which one unit of the processor alone does.
    u16x8 v256 = VLD [sp]
    g = VMUL g, v256
    u16x8 lo2 = VOR b, g
    u16x8 vabove = VLD [sp + 16]
    u16x8 hi2 = VOR r, vabove
    u32x4 lo = simd.PUNPCKLWD lo2, hi2
    u32x4 hi = simd.PUNPCKHWD lo2, hi2
    [p] = VST lo
    [p + 16] = VST hi
    BGE at, last, end_row
    at = ADD at, 8
    BLE at, last, next
    at = MOV last
    JMP next
end_row:
    dst = ADD dst, stride
    coverage = ADD coverage, pitch
    row = ADD row, 1
    JMP next_row
done:
    RET row
}

#target riscv64
fn mix_over_flat(anyptr dst, anyptr coverage, int count, int rows, int stride, int pitch, u32 color, u32 under):int {
    fill_rows(dst, count, under | 0xff000000, rows, stride)
    mix_coverage_rows(dst, coverage, count, color, 0, rows, stride / 4, pitch)
    return rows
}
