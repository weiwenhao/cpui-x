mod render

import libc
import cpui.src.simd

// Rows of pixels four at a time: colors blended over a row, the colors of a gradient, and the sums of scale.x. Each
// gives the bits of the scalar code beside it, which does the last pixels of a row, and all of them on riscv64.

// Flags of blend_row.
// A color weighs as much as its alpha, and is opaque itself.
const BLEND_BY_ALPHA = 1
// The row has no alpha of its own: it stays 0xff.
const BLEND_OPAQUE = 2

// out = src * w + dst * (255 - w) in each channel, divided by 255 as div255 does, for count rounded down to a multiple
// of four, which it returns. w is the coverage, and with BLEND_BY_ALPHA div255(the color's alpha * coverage); without
// `coverage` that is 255.
#target arm64
asm blend_row4(anyptr out, anyptr dst, anyptr src, anyptr coverage, int count, int flags):int {
    i64 end = SHR count, 2
    end = SHL end, 2
    i64 i = 0
    BLE end, 0, done
    // the alpha of each color to all of its bytes
    i64 lo = 0x0707070703030303
    i64 hi = 0x0f0f0f0f0b0b0b0b
    u32x4 t0 = simd.VINSD0 lo
    u32x4 t1 = simd.VINSD0 hi
    u32x4 v_alphas = simd.VZIP1D t0, t1
    lo = 0x0101010100000000
    hi = 0x0303030302020202
    t0 = simd.VINSD0 lo
    t1 = simd.VINSD0 hi
    u32x4 v_spread = simd.VZIP1D t0, t1
    u32 full = 0xffffffff
    u32 solid = 0
    i64 bit = AND flags, 1
    BEQ bit, 0, weights
    full = 0
    solid = 0xff000000
weights:
    u32x4 v_full = simd.VDUP4S full
    u32x4 v_solid = simd.VDUP4S solid
    u32 force = 0
    bit = AND flags, 2
    BEQ bit, 0, forced
    force = 0xff000000
forced:
    u32x4 v_force = simd.VDUP4S force
step:
    u32x4 s = VLD [src + i * 4]
    u32x4 w = simd.VTBL s, v_alphas
    w = VOR w, v_full
    s = VOR s, v_solid
    BEQ coverage, 0, weighed
    u32 c4 = LD [coverage + i]
    u32x4 c = simd.VINS4S c4
    c = simd.VTBL c, v_spread
    u16x8 m0 = simd.VUMULL w, c
    u16x8 m1 = simd.VUMULL2 w, c
    u16x8 n0 = simd.VURSHR8H m0, 8
    u16x8 n1 = simd.VURSHR8H m1, 8
    u32x4 w0 = simd.VRADDHN m0, n0
    u32x4 w1 = simd.VRADDHN m1, n1
    w = simd.VZIP1D w0, w1
weighed:
    u32x4 d = VLD [dst + i * 4]
    u32x4 rest = simd.VMVN w
    u16x8 a0 = simd.VUMULL s, w
    u16x8 a1 = simd.VUMULL2 s, w
    a0 = simd.VUMLAL a0, d, rest
    a1 = simd.VUMLAL2 a1, d, rest
    u16x8 k0 = simd.VURSHR8H a0, 8
    u16x8 k1 = simd.VURSHR8H a1, 8
    u32x4 r0 = simd.VRADDHN a0, k0
    u32x4 r1 = simd.VRADDHN a1, k1
    u32x4 r = simd.VZIP1D r0, r1
    r = VOR r, v_force
    [out + i * 4] = VST r
    i = ADD i, 4
    BLT i, end, step
done:
    RET end
}

#target amd64
asm blend_row4(anyptr out, anyptr dst, anyptr src, anyptr coverage, int count, int flags):int {
    i64 end = SHR count, 2
    end = SHL end, 2
    i64 i = 0
    BLE end, 0, done
    u32 word = 0x00ff00ff
    u16x8 v_ff = simd.VSPLAT word
    u32 full = 0x00ff00ff
    u32 solid = 0
    i64 bit = AND flags, 1
    BEQ bit, 0, weights
    full = 0
    solid = 0xff000000
weights:
    u16x8 v_full = simd.VSPLAT full
    u32x4 v_solid = simd.VSPLAT solid
    u32 force = 0
    bit = AND flags, 2
    BEQ bit, 0, forced
    force = 0xff000000
forced:
    u32x4 v_force = simd.VSPLAT force
    word = 0x00800080
    u16x8 v_bias = simd.VSPLAT word
    word = 0x01010101
    u16x8 v_257 = simd.VSPLAT word
    u16x8 v_zero = 0
step:
    u32x4 s = VLD [src + i * 4]
    u16x8 w0 = simd.PUNPCKLBW s, v_zero
    u16x8 w1 = simd.PUNPCKHBW s, v_zero
    w0 = simd.PSHUFLHW w0, 0xff
    w1 = simd.PSHUFLHW w1, 0xff
    w0 = VOR w0, v_full
    w1 = VOR w1, v_full
    s = VOR s, v_solid
    u16x8 s0 = simd.PUNPCKLBW s, v_zero
    u16x8 s1 = simd.PUNPCKHBW s, v_zero
    BEQ coverage, 0, weighed
    u32 c4 = LD [coverage + i]
    u16x8 c = simd.VINS4S c4
    c = simd.PUNPCKLBW c, v_zero
    c = simd.PUNPCKLWD c, c
    u16x8 c0 = simd.PUNPCKLDQ c, c
    u16x8 c1 = simd.PUNPCKHDQ c, c
    w0 = VMUL w0, c0
    w1 = VMUL w1, c1
    w0 = VADD w0, v_bias
    w1 = VADD w1, v_bias
    w0 = simd.PMULHUW w0, v_257
    w1 = simd.PMULHUW w1, v_257
weighed:
    u32x4 d = VLD [dst + i * 4]
    u16x8 d0 = simd.PUNPCKLBW d, v_zero
    u16x8 d1 = simd.PUNPCKHBW d, v_zero
    s0 = VMUL s0, w0
    s1 = VMUL s1, w1
    w0 = VXOR w0, v_ff
    w1 = VXOR w1, v_ff
    d0 = VMUL d0, w0
    d1 = VMUL d1, w1
    s0 = VADD s0, d0
    s1 = VADD s1, d1
    s0 = VADD s0, v_bias
    s1 = VADD s1, v_bias
    s0 = simd.PMULHUW s0, v_257
    s1 = simd.PMULHUW s1, v_257
    u32x4 r = simd.PACKUSWB s0, s1
    r = VOR r, v_force
    [out + i * 4] = VST r
    i = ADD i, 4
    BLT i, end, step
done:
    RET end
}

#target riscv64
fn blend_row4(anyptr out, anyptr dst, anyptr src, anyptr coverage, int count, int flags):int { return 0 }

// Blends `count` colors of `src` over `dst` into `out`, which may be `dst`. `coverage` may be null.
fn blend_row(ptr<u32> out, ptr<u32> dst, anyptr src, anyptr coverage, int count, int flags) {
    var i = blend_row4(out as anyptr, dst as anyptr, src, coverage, count, flags)
    for i < count {
        var c = *canvas_px_ptr(src as ptr<u32>, i)
        var w = 255 as u32
        if (flags & BLEND_BY_ALPHA) != 0 {
            w = c >> 24
            c = c | 0xff000000
        }
        if coverage != null { w = div255(w * (canvas_byte_at(coverage, i) as u32)) }
        var r = mix_premul(*canvas_px_ptr(dst, i), c, w)
        if (flags & BLEND_OPAQUE) != 0 { r = r | 0xff000000 }
        *canvas_px_ptr(out, i) = r
        i += 1
    }
}

// Where a row of a gradient reads its colors: gradient_layout_index at the pixels from `x` on, and gradient_dither's
// steps for them, four levels for each of four pixels.
type gradient_row_t = struct {
    i32 x
    // Linear: dx, y * dy and t0. Radial: cx, kx, and the square of the distance in y.
    f32 a
    f32 b
    f32 c
    [u16; 16] steps
}

// The colors of a row for count rounded down to a multiple of four, which it returns. `ramp` holds 256 colors of four
// u16 levels, blue first.
#target arm64
asm gradient_row4(anyptr out, int count, ptr<gradient_row_t> row, anyptr ramp, int radial):int {
    i64 end = SHR count, 2
    end = SHL end, 2
    i64 i = 0
    BLE end, 0, done
    u32 c = LD [row]
    i32x4 xs = simd.VDUP4S c
    i64 lo = 0x100000000
    i64 hi = 0x300000002
    i32x4 il = simd.VINSD0 lo
    i32x4 ih = simd.VINSD0 hi
    i32x4 iota = simd.VZIP1D il, ih
    xs = VADD xs, iota
    c = 4
    i32x4 v_four = simd.VDUP4S c
    c = LD [row + 4]
    f32x4 v_a = simd.VDUP4S c
    c = LD [row + 8]
    f32x4 v_b = simd.VDUP4S c
    c = LD [row + 12]
    f32x4 v_c = simd.VDUP4S c
    c = 0x3f000000
    f32x4 v_half = simd.VDUP4S c
    c = 0x437f0000
    f32x4 v_scale = simd.VDUP4S c
    c = 255
    u32x4 v_last = simd.VDUP4S c
    u16x8 steps0 = VLD [row + 16]
    u16x8 steps1 = VLD [row + 32]
step:
    f32x4 t = simd.VCVTIF xs
    t = VADD t, v_half
    BNE radial, 0, ellipse
    t = VMUL t, v_a
    t = VADD t, v_b
    t = VADD t, v_c
    JMP placed
ellipse:
    t = VSUB t, v_a
    t = VMUL t, v_b
    t = VMUL t, t
    t = VADD t, v_c
    t = simd.VFSQRT t
placed:
    t = VMUL t, v_scale
    t = VADD t, v_half
    // negatives and NaN give 0
    u32x4 at = simd.VCVTFU t
    at = simd.VUMIN4S at, v_last
    i64 p01 = simd.VGETD0 at
    i64 p23 = simd.VGETD1 at
    i64 i0 = AND p01, 255
    i64 i1 = SHR p01, 32
    i64 i2 = AND p23, 255
    i64 i3 = SHR p23, 32
    i64 e0 = LD [ramp + i0 * 8]
    i64 e1 = LD [ramp + i1 * 8]
    i64 e2 = LD [ramp + i2 * 8]
    i64 e3 = LD [ramp + i3 * 8]
    u16x8 v0 = simd.VINSD0 e0
    u16x8 v1 = simd.VINSD0 e1
    u16x8 v2 = simd.VINSD0 e2
    u16x8 v3 = simd.VINSD0 e3
    v0 = simd.VZIP1D v0, v1
    v2 = simd.VZIP1D v2, v3
    v0 = VADD v0, steps0
    v2 = VADD v2, steps1
    u32x4 r = simd.VUZP2 v0, v2
    [out + i * 4] = VST r
    xs = VADD xs, v_four
    i = ADD i, 4
    BLT i, end, step
done:
    RET end
}

#target amd64
asm gradient_row4(anyptr out, int count, ptr<gradient_row_t> row, anyptr ramp, int radial):int {
    i64 end = SHR count, 2
    end = SHL end, 2
    i64 i = 0
    BLE end, 0, done
    i32 x = LD [row]
    i32 x1 = ADD x, 1
    i32 x2 = ADD x, 2
    i32 x3 = ADD x, 3
    i32x4 xs = simd.VINS4S x
    i32x4 l1 = simd.VINS4S x1
    i32x4 l2 = simd.VINS4S x2
    i32x4 l3 = simd.VINS4S x3
    xs = simd.PUNPCKLDQ xs, l1
    l2 = simd.PUNPCKLDQ l2, l3
    xs = simd.PUNPCKLQDQ xs, l2
    u32 c = 4
    i32x4 v_four = simd.VSPLAT c
    c = LD [row + 4]
    f32x4 v_a = simd.VSPLAT c
    c = LD [row + 8]
    f32x4 v_b = simd.VSPLAT c
    c = LD [row + 12]
    f32x4 v_c = simd.VSPLAT c
    c = 0x3f000000
    f32x4 v_half = simd.VSPLAT c
    c = 0x437f0000
    f32x4 v_scale = simd.VSPLAT c
    f32x4 v_zero = 0
    u16x8 steps0 = VLD [row + 16]
    u16x8 steps1 = VLD [row + 32]
step:
    f32x4 t = simd.VCVTIF xs
    t = VADD t, v_half
    BNE radial, 0, ellipse
    t = VMUL t, v_a
    t = VADD t, v_b
    t = VADD t, v_c
    JMP placed
ellipse:
    t = VSUB t, v_a
    t = VMUL t, v_b
    t = VMUL t, t
    t = VADD t, v_c
    t = simd.VFSQRT t
placed:
    t = VMUL t, v_scale
    t = VADD t, v_half
    // the second operand when either is NaN
    t = simd.VFMAX t, v_zero
    t = simd.VFMIN t, v_scale
    i32x4 at = simd.VCVTFI t
    i64 p01 = simd.VGETD0 at
    at = simd.PSHUFD at, 0xee
    i64 p23 = simd.VGETD0 at
    i64 i0 = AND p01, 255
    i64 i1 = SHR p01, 32
    i64 i2 = AND p23, 255
    i64 i3 = SHR p23, 32
    i64 e0 = LD [ramp + i0 * 8]
    i64 e1 = LD [ramp + i1 * 8]
    i64 e2 = LD [ramp + i2 * 8]
    i64 e3 = LD [ramp + i3 * 8]
    u16x8 v0 = simd.VMOVQ e0
    u16x8 v1 = simd.VMOVQ e1
    u16x8 v2 = simd.VMOVQ e2
    u16x8 v3 = simd.VMOVQ e3
    v0 = simd.PUNPCKLQDQ v0, v1
    v2 = simd.PUNPCKLQDQ v2, v3
    v0 = VADD v0, steps0
    v2 = VADD v2, steps1
    v0 = simd.VSHR16 v0, 8
    v2 = simd.VSHR16 v2, 8
    u32x4 r = simd.PACKUSWB v0, v2
    [out + i * 4] = VST r
    xs = VADD xs, v_four
    i = ADD i, 4
    BLT i, end, step
done:
    RET end
}

#target riscv64
fn gradient_row4(anyptr out, int count, ptr<gradient_row_t> row, anyptr ramp, int radial):int { return 0 }

// scale.x: `count` straight RGBA pixels as four floats each, the colors times their alpha.
#target arm64
asm scale_premultiply(anyptr out, anyptr src, int count):int {
    i64 lo = -1
    lo = SHL lo, 32
    i64 none = 0
    u32x4 m0 = simd.VINSD0 none
    u32x4 m1 = simd.VINSD0 lo
    u32x4 v_last = simd.VZIP1D m0, m1
    u32 c = 0x3f800000
    f32x4 v_one = simd.VDUP4S c
    BLT count, 4, rest
step:
    u32x4 px = VLD [src]
    u16x8 h0 = simd.VUXTL8 px
    u16x8 h1 = simd.VUXTL2 px
    u32x4 u0 = simd.VUXTL16 h0
    u32x4 u1 = simd.VUXTL16H h0
    u32x4 u2 = simd.VUXTL16 h1
    u32x4 u3 = simd.VUXTL16H h1
    f32x4 f0 = simd.VCVTIF u0
    f32x4 f1 = simd.VCVTIF u1
    f32x4 f2 = simd.VCVTIF u2
    f32x4 f3 = simd.VCVTIF u3
    f32x4 a0 = simd.VDUPS3 f0
    f32x4 a1 = simd.VDUPS3 f1
    f32x4 a2 = simd.VDUPS3 f2
    f32x4 a3 = simd.VDUPS3 f3
    a0 = simd.VBSL v_last, v_one, a0
    a1 = simd.VBSL v_last, v_one, a1
    a2 = simd.VBSL v_last, v_one, a2
    a3 = simd.VBSL v_last, v_one, a3
    f0 = VMUL f0, a0
    f1 = VMUL f1, a1
    f2 = VMUL f2, a2
    f3 = VMUL f3, a3
    [out] = VST f0
    [out + 16] = VST f1
    [out + 32] = VST f2
    [out + 48] = VST f3
    src = ADD src, 16
    out = ADD out, 64
    count = SUB count, 4
    BGE count, 4, step
rest:
    BLE count, 0, done
    c = LD [src]
    u32x4 one = simd.VINS4S c
    u16x8 h = simd.VUXTL8 one
    u32x4 u = simd.VUXTL16 h
    f32x4 f = simd.VCVTIF u
    f32x4 a = simd.VDUPS3 f
    a = simd.VBSL v_last, v_one, a
    f = VMUL f, a
    [out] = VST f
    src = ADD src, 4
    out = ADD out, 16
    count = SUB count, 1
    JMP rest
done:
    RET count
}

#target amd64
asm scale_premultiply(anyptr out, anyptr src, int count):int {
    i64 lo = -1
    lo = SHL lo, 32
    i64 none = 0
    u32x4 m0 = simd.VMOVQ none
    u32x4 m1 = simd.VMOVQ lo
    f32x4 v_last = simd.PUNPCKLQDQ m0, m1
    u32 c = 0x3f800000
    f32x4 v_one = simd.VSPLAT c
    v_one = VAND v_one, v_last
    u32x4 v_zero = 0
step:
    BLE count, 0, done
    c = LD [src]
    u32x4 u = simd.VINS4S c
    u = simd.PUNPCKLBW u, v_zero
    u = simd.PUNPCKLWD u, v_zero
    f32x4 f = simd.VCVTIF u
    f32x4 a = simd.PSHUFD f, 0xff
    a = simd.VANDN v_last, a
    a = VOR a, v_one
    f = VMUL f, a
    [out] = VST f
    src = ADD src, 4
    out = ADD out, 16
    count = SUB count, 1
    JMP step
done:
    RET count
}

// The weighted sums of a row: `spans` holds for each of `count` target pixels the first source pixel, how many come
// after that one, and the weights.
#target arm64
asm scale_columns(anyptr out, anyptr pixels, anyptr spans, int count):int {
next:
    BLE count, 0, done
    u32 first = LD [spans]
    u32 more = LD [spans + 4]
    i64 at = UEXT first
    at = SHL at, 4
    anyptr p = ADD pixels, at
    anyptr weights = ADD spans, 8
    f32x4 w = simd.VLD1R4S weights
    f32x4 sum = VLD [p]
    sum = VMUL sum, w
    spans = ADD spans, 12
    BEQ more, 0, store
again:
    p = ADD p, 16
    w = simd.VLD1R4S spans
    f32x4 v = VLD [p]
    v = VMUL v, w
    sum = VADD sum, v
    spans = ADD spans, 4
    more = SUB more, 1
    BNE more, 0, again
store:
    [out] = VST sum
    out = ADD out, 16
    count = SUB count, 1
    JMP next
done:
    RET count
}

#target amd64
asm scale_columns(anyptr out, anyptr pixels, anyptr spans, int count):int {
next:
    BLE count, 0, done
    u32 first = LD [spans]
    u32 more = LD [spans + 4]
    i64 at = UEXT first
    at = SHL at, 4
    anyptr p = ADD pixels, at
    u32 c = LD [spans + 8]
    f32x4 w = simd.VSPLAT c
    f32x4 sum = VLD [p]
    sum = VMUL sum, w
    spans = ADD spans, 12
    BEQ more, 0, store
again:
    p = ADD p, 16
    c = LD [spans]
    w = simd.VSPLAT c
    f32x4 v = VLD [p]
    v = VMUL v, w
    sum = VADD sum, v
    spans = ADD spans, 4
    more = SUB more, 1
    BNE more, 0, again
store:
    [out] = VST sum
    out = ADD out, 16
    count = SUB count, 1
    JMP next
done:
    RET count
}

// sum = row * weight, or with `more` sum + row * weight, over `count` pixels of four floats. `weight` is a float's bits.
#target arm64
asm scale_add(anyptr sum, anyptr row, u32 weight, int count, int more):int {
    f32x4 w = simd.VDUP4S weight
    BNE more, 0, add
first:
    BLE count, 0, done
    f32x4 v = VLD [row]
    v = VMUL v, w
    [sum] = VST v
    row = ADD row, 16
    sum = ADD sum, 16
    count = SUB count, 1
    JMP first
add:
    BLE count, 0, done
    f32x4 a = VLD [row]
    f32x4 b = VLD [sum]
    a = VMUL a, w
    b = VADD b, a
    [sum] = VST b
    row = ADD row, 16
    sum = ADD sum, 16
    count = SUB count, 1
    JMP add
done:
    RET count
}

#target amd64
asm scale_add(anyptr sum, anyptr row, u32 weight, int count, int more):int {
    f32x4 w = simd.VSPLAT weight
    BNE more, 0, add
first:
    BLE count, 0, done
    f32x4 v = VLD [row]
    v = VMUL v, w
    [sum] = VST v
    row = ADD row, 16
    sum = ADD sum, 16
    count = SUB count, 1
    JMP first
add:
    BLE count, 0, done
    f32x4 a = VLD [row]
    f32x4 b = VLD [sum]
    a = VMUL a, w
    b = VADD b, a
    [sum] = VST b
    row = ADD row, 16
    sum = ADD sum, 16
    count = SUB count, 1
    JMP add
done:
    RET count
}

// The sums of `count` pixels as straight RGBA bytes: the colors divided by the alpha, all rounded; 0 where that is 0.
#target arm64
asm scale_store(anyptr out, anyptr sum, int count):int {
    i64 lo = -1
    lo = SHL lo, 32
    i64 none = 0
    u32x4 m0 = simd.VINSD0 none
    u32x4 m1 = simd.VINSD0 lo
    u32x4 v_last = simd.VZIP1D m0, m1
    u32 c = 0x3f800000
    f32x4 v_one = simd.VDUP4S c
    BLT count, 4, rest
step:
    f32x4 f0 = VLD [sum]
    f32x4 f1 = VLD [sum + 16]
    f32x4 f2 = VLD [sum + 32]
    f32x4 f3 = VLD [sum + 48]
    f32x4 a0 = simd.VDUPS3 f0
    f32x4 a1 = simd.VDUPS3 f1
    f32x4 a2 = simd.VDUPS3 f2
    f32x4 a3 = simd.VDUPS3 f3
    a0 = simd.VBSL v_last, v_one, a0
    a1 = simd.VBSL v_last, v_one, a1
    a2 = simd.VBSL v_last, v_one, a2
    a3 = simd.VBSL v_last, v_one, a3
    f0 = VDIV f0, a0
    f1 = VDIV f1, a1
    f2 = VDIV f2, a2
    f3 = VDIV f3, a3
    u32x4 u0 = simd.VCVTAU f0
    u32x4 u1 = simd.VCVTAU f1
    u32x4 u2 = simd.VCVTAU f2
    u32x4 u3 = simd.VCVTAU f3
    u16x8 h0 = simd.VUZP1H u0, u1
    u16x8 h1 = simd.VUZP1H u2, u3
    u32x4 r = simd.VUZP1B h0, h1
    [out] = VST r
    out = ADD out, 16
    sum = ADD sum, 64
    count = SUB count, 4
    BGE count, 4, step
rest:
    BLE count, 0, done
    f32x4 f = VLD [sum]
    f32x4 a = simd.VDUPS3 f
    a = simd.VBSL v_last, v_one, a
    f = VDIV f, a
    u32x4 u = simd.VCVTAU f
    u16x8 h = simd.VUZP1H u, u
    u32x4 b = simd.VUZP1B h, h
    c = simd.VGETS b
    [out] = ST c
    out = ADD out, 4
    sum = ADD sum, 16
    count = SUB count, 1
    JMP rest
done:
    RET count
}

#target amd64
asm scale_store(anyptr out, anyptr sum, int count):int {
    i64 lo = -1
    lo = SHL lo, 32
    i64 none = 0
    u32x4 m0 = simd.VMOVQ none
    u32x4 m1 = simd.VMOVQ lo
    f32x4 v_last = simd.PUNPCKLQDQ m0, m1
    u32 c = 0x3f800000
    f32x4 v_one = simd.VSPLAT c
    v_one = VAND v_one, v_last
    c = 0x3f000000
    f32x4 v_half = simd.VSPLAT c
    c = 1
    i32x4 v_1 = simd.VSPLAT c
    f32x4 v_zero = 0
step:
    BLE count, 0, done
    f32x4 f = VLD [sum]
    f32x4 a = simd.PSHUFD f, 0xff
    f32x4 some = simd.VFLT v_zero, a
    a = simd.VANDN v_last, a
    a = VOR a, v_one
    f = VDIV f, a
    f = VAND f, some
    // roundf: one more than the whole part where the rest is a half or more
    i32x4 u = simd.VCVTFI f
    f32x4 whole = simd.VCVTIF u
    f = VSUB f, whole
    i32x4 less = simd.VFLT f, v_half
    u = VADD u, v_1
    u = VADD u, less
    u = simd.PACKSSDW u, u
    u = simd.PACKUSWB u, u
    i64 b = simd.VGETD0 u
    u32 px = TRUNC b
    [out] = ST px
    out = ADD out, 4
    sum = ADD sum, 16
    count = SUB count, 1
    JMP step
done:
    RET count
}

// The same without vectors.
#target riscv64
fn scale_premultiply(anyptr out, anyptr src, int count):int {
    var i = 0
    for i < count {
        var p = canvas_f32_run(out, i)
        var a = canvas_byte_at(src, i * 4 + 3) as f32
        p.r = (canvas_byte_at(src, i * 4) as f32) * a
        p.g = (canvas_byte_at(src, i * 4 + 1) as f32) * a
        p.b = (canvas_byte_at(src, i * 4 + 2) as f32) * a
        p.a = a
        i += 1
    }
    return 0
}

#target riscv64
fn scale_columns(anyptr out, anyptr pixels, anyptr spans, int count):int {
    var i = 0
    var at = 0
    for i < count {
        var first = *canvas_px_ptr(spans as ptr<u32>, at) as int
        var n = *canvas_px_ptr(spans as ptr<u32>, at + 1) as int + 1
        at += 2
        var sum = scale_premul_t{}
        var k = 0
        for k < n {
            var p = canvas_f32_run(pixels, first + k)
            var w = canvas_f32_at(spans as ptr<f32>, at + k)
            sum.r += p.r * w
            sum.g += p.g * w
            sum.b += p.b * w
            sum.a += p.a * w
            k += 1
        }
        at += n
        *canvas_f32_run(out, i) = sum
        i += 1
    }
    return 0
}

#target riscv64
fn scale_add(anyptr sum, anyptr row, u32 weight, int count, int more):int {
    var w = *(&weight as anyptr as ptr<f32>)
    var i = 0
    for i < count {
        var s = canvas_f32_run(sum, i)
        var p = canvas_f32_run(row, i)
        if more == 0 { *s = scale_premul_t{} }
        s.r += p.r * w
        s.g += p.g * w
        s.b += p.b * w
        s.a += p.a * w
        i += 1
    }
    return 0
}

#target riscv64
fn scale_store(anyptr out, anyptr sum, int count):int {
    var i = 0
    for i < count {
        var s = canvas_f32_run(sum, i)
        var px = 0 as u32
        if s.a > 0.0 {
            px = (libc.roundf(s.r / s.a) as u32) | ((libc.roundf(s.g / s.a) as u32) << 8) | ((libc.roundf(s.b / s.a) as u32) << 16) | ((libc.roundf(s.a) as u32) << 24)
        }
        *canvas_px_ptr(out as ptr<u32>, i) = px
        i += 1
    }
    return 0
}

#target riscv64
fn canvas_f32_run(anyptr base, int i):ptr<scale_premul_t> {
    return (base as int + i * 16) as anyptr as ptr<scale_premul_t>
}
