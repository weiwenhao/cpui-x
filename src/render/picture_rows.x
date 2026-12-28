mod render

import libc
import cpui.src.simd

// Pictures: rectangles of straight RGBA pixels drawn over a canvas, all rows in one call. Four pixels in turn are looked
// at first: where all of them are clear nothing is blended, and where all are opaque nothing is read. The rest come out as
// (color * w + under * (255 - w) + 128) * 257 >> 16 in every channel, w the alpha of the color, or that times `opacity` in
// the same way; the color's own alpha counts as 255.
//
// The last pixels of a row that four do not divide are done with others of the row, which were read before anything was
// stored there.

// Pixels that canvas_t.rgba_scaled picks before it draws them.
const PICTURE_PICKED = 512

// Draws `rows` rows of `count` pixels of `src`, `pitch` bytes apart, over those at `dst`, `stride` bytes apart. `force`
// is what the pixels have in common after that: 0xff000000 where the canvas has no alpha.
fn picture_rows(anyptr dst, anyptr src, int count, int rows, int stride, int pitch, u32 opacity, u32 force):void {
    if count >= 4 {
        picture_rows_4(dst, src, count, rows, stride, pitch, opacity, force)
        return
    }
    [u32; 4] over = [0, 0, 0, 0]
    [u32; 4] under = [0, 0, 0, 0]
    var y = 0
    for y < rows {
        var to = (dst as int + y * stride) as anyptr
        libc.memcpy(&over[0] as anyptr, (src as int + y * pitch) as anyptr, (count * 4) as u64)
        libc.memcpy(&under[0] as anyptr, to, (count * 4) as u64)
        picture_rows_4(&under[0] as anyptr, &over[0] as anyptr, 4, 1, 0, 0, opacity, force)
        libc.memcpy(to, &under[0] as anyptr, (count * 4) as u64)
        y += 1
    }
}

#target arm64
asm picture_rows_4(anyptr dst, anyptr src, int count, int rows, int stride, int pitch, u32 opacity, u32 force):int {
    // RGBA to the order of the canvas, and the alpha of each pixel to all of its bytes
    i64 lo = 0x0704050603000102
    i64 hi = 0x0f0c0d0e0b08090a
    u32x4 t0 = simd.VINSD0 lo
    u32x4 t1 = simd.VINSD0 hi
    u32x4 v_order = simd.VZIP1D t0, t1
    lo = 0x0707070703030303
    hi = 0x0f0f0f0f0b0b0b0b
    t0 = simd.VINSD0 lo
    t1 = simd.VINSD0 hi
    u32x4 v_alphas = simd.VZIP1D t0, t1
    u32 c = 0xff000000
    u32x4 v_solid = simd.VDUP4S c
    u32x4 v_force = simd.VDUP4S force
    c = MUL opacity, 0x01010101
    u32x4 v_opacity = simd.VDUP4S c
    c = 0x00800080
    u16x8 v_half = simd.VDUP4S c
    i64 all = -1
    i64 last = SHL count, 2
    last = SUB last, 16
    // sixteen opaque ones in turn are written as they are, where so many are left before the last four
    i64 last_wide = SUB last, 64
    BEQ opacity, 255, next_row
    last_wide = -1
next_row:
    BLE rows, 0, done
    u32x4 kept = VLD [dst + last]
    i64 at = 0
    BLE at, last_wide, wide
    BLT at, last, step
tail:
    at = MOV last
    u32x4 d = VOR kept, kept
    JMP draw
wide:
    anyptr from = ADD src, at
    u32x4 p0 = VLD [from]
    u32x4 p1 = VLD [from + 16]
    u32x4 p2 = VLD [from + 32]
    u32x4 p3 = VLD [from + 48]
    u32x4 both = VAND p0, p1
    u32x4 more = VAND p2, p3
    both = VAND both, more
    both = simd.VTBL both, v_alphas
    both = simd.VUZP1B both, both
    i64 found = simd.VGETD0 both
    BNE found, all, step
    p0 = simd.VTBL p0, v_order
    p1 = simd.VTBL p1, v_order
    p2 = simd.VTBL p2, v_order
    p3 = simd.VTBL p3, v_order
    anyptr to = ADD dst, at
    simd.VSTP p0, p1, to, 0
    simd.VSTP p2, p3, to, 32
    at = ADD at, 64
    BLE at, last_wide, wide
    BGE at, last, tail
step:
    d = VLD [dst + at]
draw:
    u32x4 s = VLD [src + at]
    u32x4 w = simd.VTBL s, v_alphas
    u32x4 n = simd.VUZP1B w, w
    i64 some = simd.VGETD0 n
    BEQ some, 0, nothing
    s = simd.VTBL s, v_order
    BNE opacity, 255, faded
    BEQ some, all, solid
blend:
    s = VOR s, v_solid
    u32x4 rest = simd.VMVN w
    u16x8 a0 = simd.VUMLAL v_half, s, w
    u16x8 a1 = simd.VUMLAL2 v_half, s, w
    a0 = simd.VUMLAL a0, d, rest
    a1 = simd.VUMLAL2 a1, d, rest
    a0 = simd.VUSRA8 a0
    a1 = simd.VUSRA8 a1
    s = simd.VUZP2 a0, a1
    s = VOR s, v_force
store:
    [dst + at] = VST s
next:
    BEQ at, last, end_row
    at = ADD at, 16
    BLT at, last, step
    JMP tail
solid:
    [dst + at] = VST s
    BEQ at, last, end_row
    at = ADD at, 16
    BLE at, last_wide, wide
    BLT at, last, step
    JMP tail
faded:
    a0 = simd.VUMLAL v_half, w, v_opacity
    a1 = simd.VUMLAL2 v_half, w, v_opacity
    a0 = simd.VUSRA8 a0
    a1 = simd.VUSRA8 a1
    w = simd.VUZP2 a0, a1
    JMP blend
nothing:
    BEQ force, 0, next
    s = VOR d, v_force
    JMP store
end_row:
    dst = ADD dst, stride
    src = ADD src, pitch
    rows = SUB rows, 1
    JMP next_row
done:
    RET count
}

#target amd64
asm picture_rows_4(anyptr dst, anyptr src, int count, int rows, int stride, int pitch, u32 opacity, u32 force):int {
    u32 c = 0x00ff00ff
    u16x8 v_low = simd.VSPLAT c
    c = 0xff000000
    u16x8 v_solid = simd.VSPLAT c
    u16x8 v_force = simd.VSPLAT force
    c = MUL opacity, 0x10001
    u16x8 v_opacity = simd.VSPLAT c
    c = 0x00800080
    u16x8 v_half = simd.VSPLAT c
    c = 0x01010101
    u16x8 v_257 = simd.VSPLAT c
    u16x8 v_zero = 0
    i64 last = SHL count, 2
    last = SUB last, 16
next_row:
    BLE rows, 0, done
    u16x8 kept = VLD [dst + last]
    i64 at = 0
    BLT at, last, step
tail:
    at = MOV last
    u16x8 d = VOR kept, kept
    JMP draw
step:
    d = VLD [dst + at]
draw:
    u16x8 s = VLD [src + at]
    u16x8 a = VAND s, v_solid
    u16x8 e = simd.PCMPEQD a, v_zero
    i64 mask = simd.PMOVMSKB e
    BEQ mask, 0xffff, nothing
    // red and blue change places
    u16x8 rb = VAND s, v_low
    s = simd.VANDN v_low, s
    e = simd.VSHR32 rb, 16
    rb = simd.VSHL32 rb, 16
    s = VOR s, e
    s = VOR s, rb
    u16x8 w0 = simd.PUNPCKLBW s, v_zero
    u16x8 w1 = simd.PUNPCKHBW s, v_zero
    w0 = simd.PSHUFLHW w0, 0xff
    w1 = simd.PSHUFLHW w1, 0xff
    BNE opacity, 255, faded
    a = simd.PCMPEQD a, v_solid
    mask = simd.PMOVMSKB a
    BEQ mask, 0xffff, store
blend:
    s = VOR s, v_solid
    u16x8 s0 = simd.PUNPCKLBW s, v_zero
    u16x8 s1 = simd.PUNPCKHBW s, v_zero
    u16x8 d0 = simd.PUNPCKLBW d, v_zero
    u16x8 d1 = simd.PUNPCKHBW d, v_zero
    s0 = VMUL s0, w0
    s1 = VMUL s1, w1
    w0 = VXOR w0, v_low
    w1 = VXOR w1, v_low
    d0 = VMUL d0, w0
    d1 = VMUL d1, w1
    s0 = VADD s0, d0
    s1 = VADD s1, d1
    s0 = VADD s0, v_half
    s1 = VADD s1, v_half
    s0 = simd.PMULHUW s0, v_257
    s1 = simd.PMULHUW s1, v_257
    s = simd.PACKUSWB s0, s1
    s = VOR s, v_force
store:
    [dst + at] = VST s
next:
    BEQ at, last, end_row
    at = ADD at, 16
    BLT at, last, step
    JMP tail
faded:
    w0 = VMUL w0, v_opacity
    w1 = VMUL w1, v_opacity
    w0 = VADD w0, v_half
    w1 = VADD w1, v_half
    w0 = simd.PMULHUW w0, v_257
    w1 = simd.PMULHUW w1, v_257
    JMP blend
nothing:
    BEQ force, 0, next
    s = VOR d, v_force
    JMP store
end_row:
    dst = ADD dst, stride
    src = ADD src, pitch
    rows = SUB rows, 1
    JMP next_row
done:
    RET count
}

#target riscv64
fn picture_rows_4(anyptr dst, anyptr src, int count, int rows, int stride, int pitch, u32 opacity, u32 force):int {
    var y = 0
    for y < rows {
        var i = 0
        for i < count {
            var c = *((src as int + y * pitch + i * 4) as anyptr as ptr<u32>)
            var p = (dst as int + y * stride + i * 4) as anyptr as ptr<u32>
            c = (c & 0xff00ff00) | ((c & 0xff) << 16) | ((c >> 16) & 0xff)
            *p = mix_premul(*p, c | 0xff000000, div255((c >> 24) * opacity)) | force
            i += 1
        }
        y += 1
    }
    return count
}

// Which pixels of a line some columns show, in order: how many bytes from the start of the line each lies.
type picture_columns_t = struct {
    int count
    [u32; 256] places
    // With `near`, each four of them lie within eight pixels from one of these on, and `places` says which bytes of the
    // eight they are.
    bool near
    [u32; 64] bases
}

const PICTURE_COLUMNS = 256

// Copies them from `line` to `out`, which has room for a multiple of four.
fn picture_columns_t.pick(*self, anyptr out, anyptr line):void {
    if self.near {
        picture_pick_near(out, line, &self.places[0] as anyptr, &self.bases[0] as anyptr, self.count)
    } else {
        picture_pick(out, line, &self.places[0] as anyptr, self.count)
    }
}

asm picture_pick(anyptr out, anyptr line, anyptr places, int count):int {
    i64 pairs = SHR count, 1
    i64 i = 0
two:
    BGE i, pairs, last
    u64 at = LD [places + i * 8]
    u64 far = SHR at, 32
    at = AND at, 0xffffffff
    u32 a = LD [line + at]
    u32 b = LD [line + far]
    u64 low = UEXT a
    u64 high = UEXT b
    high = SHL high, 32
    low = OR low, high
    [out + i * 8] = ST low
    i = ADD i, 1
    JMP two
last:
    i = SHL pairs, 1
    BGE i, count, done
    u32 one = LD [places + i * 4]
    i64 where = UEXT one
    u32 c = LD [line + where]
    [out + i * 4] = ST c
done:
    RET count
}

// Makes `places` near where it can be, in a line of `width` pixels.
#target arm64
fn picture_columns_t.gather(*self, int width):void {
    self.near = false
    if width < 8 { return }
    var most = ((width - 8) * 4) as u32
    var k = 0
    for k < self.count {
        var base = self.places[k]
        if base > most { base = most }
        var last = k + 3
        if last > self.count - 1 { last = self.count - 1 }
        if self.places[last] - base > 28 { return }
        self.bases[k / 4] = base
        k += 4
    }
    k = 0
    for k < self.count {
        self.places[k] = (self.places[k] - self.bases[k / 4]) * 0x01010101 + 0x03020100
        k += 1
    }
    self.near = true
}

#target amd64, riscv64
fn picture_columns_t.gather(*self, int width):void {}

// The bytes that `idx` picks of the 32 from p on.
#target arm64
inst VPICK32(reg64 p, vreg idx):(vreg d, arm64.V28 _, arm64.V29 _, arm64.V30 _, arm64.V31 _) -> {
    // ldp qt, qt+1, [p]; tbl d.16b, {vt.16b, vt+1.16b}, idx.16b
    u32 t = 28
    if idx.id == 28 || idx.id == 29 { t = 30 }
    return [0xad400000 | ((t + 1) << 10) | (p.id << 5) | t, 0x4e002000 | (idx.id << 16) | (t << 5) | d.id]
}

#target arm64
asm picture_pick_near(anyptr out, anyptr line, anyptr places, anyptr bases, int count):int {
    i64 i = 0
four:
    u32 base = LD [bases + i]
    i64 far = UEXT base
    anyptr p = ADD line, far
    u32x4 idx = VLD [places + i * 4]
    u32x4 px = VPICK32 p, idx
    [out + i * 4] = VST px
    i = ADD i, 4
    BLT i, count, four
    RET count
}

#target amd64, riscv64
fn picture_pick_near(anyptr out, anyptr line, anyptr places, anyptr bases, int count):int { return 0 }
