mod render

// The inner loops of the zune-jpeg 0.5.15 port (jpeg_decoder.x): idct/scalar.rs and idct/neon.rs,
// upsampler/scalar.rs and color_convert/scalar.rs. zune-jpeg's NEON IDCT, up-samplers and color
// conversion give the same bytes as its scalar code (the same wrapping i32 arithmetic, and a saturating
// narrow then a clamp equals the clamp). On arm64 the asm of jpeg_asm.x runs them; amd64 and riscv64 run
// the scalar code here.

// The multipliers of the IDCTs in jpeg_asm.x, four to a vector: idct_neon's, then idct4x4's.
[i32; 24] jp_idct_k = [2217, -7567, 3135, 4816, 1223, 8410, 12586, 6149, -3685, -10497, -8034, -1597, 2217, 5352, 4816, -3685, -10497, 867, -5945, -1597, -8034, 0, 0, 0]

#target arm64
fn jp_idct_1x1(anyptr inp, anyptr out, int out_len, int stride) {
    jp_idct_1x1_asm(inp, out, out_len, stride)
}

#target amd64, riscv64
fn jp_idct_1x1(anyptr inp, anyptr out, int out_len, int stride) {
    jp_idct_1x1_scalar(inp, out, out_len, stride)
}

#target arm64
fn jp_idct_full(anyptr inp, anyptr out, int out_len, int stride) {
    jp_idct_full_asm(inp, out, out_len, stride, &jp_idct_k[0] as anyptr)
}

#target amd64, riscv64
fn jp_idct_full(anyptr inp, anyptr out, int out_len, int stride) {
    jp_idct_full_scalar(inp, out, out_len, stride)
}

#target arm64
fn jp_idct_4x4(anyptr inp, anyptr out, int out_len, int stride) {
    jp_idct_4x4_asm(inp, out, out_len, stride, &jp_idct_k[0] as anyptr)
}

#target amd64, riscv64
fn jp_idct_4x4(anyptr inp, anyptr out, int out_len, int stride) {
    jp_idct_4x4_scalar(inp, out, out_len, stride)
}

// upsample_horizontal_neon: the scalar code under 10 samples
#target arm64
fn jp_upsample_h(anyptr input, int len, anyptr output) {
    if len < 10 {
        jp_upsample_h_scalar(input, len, output)
        return
    }
    var i0 = jp_get(input, 0) as int
    var i1 = jp_get(input, 1) as int
    jp_set(output, 0, i0 as i16)
    jp_set(output, 1, ((i0 * 3 + i1 + 2) >> 2) as i16)
    jp_upsample_h_asm(input, len, output)
    var last = jp_get(input, len - 1) as int
    var before = jp_get(input, len - 2) as int
    jp_set(output, 2 * len - 2, ((3 * last + before + 2) >> 2) as i16)
    jp_set(output, 2 * len - 1, last as i16)
}

#target amd64, riscv64
fn jp_upsample_h(anyptr input, int len, anyptr output) {
    jp_upsample_h_scalar(input, len, output)
}

// upsample_vertical_neon: the scalar code under 16 samples
#target arm64
fn jp_upsample_v(anyptr input, anyptr near, anyptr far, int len, anyptr output) {
    if len < 16 {
        jp_upsample_v_scalar(input, near, far, len, output)
        return
    }
    jp_upsample_v_asm(input, near, far, len, output)
}

#target amd64, riscv64
fn jp_upsample_v(anyptr input, anyptr near, anyptr far, int len, anyptr output) {
    jp_upsample_v_scalar(input, near, far, len, output)
}

#inline always
fn jp_clamp(i32 v):i16 {
    if v < 0 {
        return 0
    }
    if v > 255 {
        return 255
    }
    return v as i16
}

// idct_int_1x1: the DC value in 8 rows of 8; a row past the end of `out` is not written, as idct_neon's
fn jp_idct_1x1_scalar(anyptr inp, anyptr out, int out_len, int stride) {
    i32 dc = jp_get32(inp, 0)
    var coeff = jp_clamp((dc + 4 + 1024) >> 3)
    var at = 0
    for r in 0..8 {
        if at + 8 <= out_len {
            for x in 0..8 {
                jp_set(out, at + x, coeff)
            }
        }
        at += stride
    }
}

#inline always
fn jp_store_row(anyptr out, int out_len, int at, i32 v0, i32 v1, i32 v2, i32 v3, i32 v4, i32 v5, i32 v6, i32 v7) {
    if at + 8 > out_len {
        return
    }
    jp_set(out, at, jp_clamp(v0 >> 17))
    jp_set(out, at + 1, jp_clamp(v1 >> 17))
    jp_set(out, at + 2, jp_clamp(v2 >> 17))
    jp_set(out, at + 3, jp_clamp(v3 >> 17))
    jp_set(out, at + 4, jp_clamp(v4 >> 17))
    jp_set(out, at + 5, jp_clamp(v5 >> 17))
    jp_set(out, at + 6, jp_clamp(v6 >> 17))
    jp_set(out, at + 7, jp_clamp(v7 >> 17))
}

// idct_neon (= idct_int): the dequantized block `inp` (64 i32) to 8 rows of 8 pixels, stride apart.
// The columns pass is written back into `inp`, as idct_int does.
fn jp_idct_full_scalar(anyptr inp, anyptr out, int out_len, int stride) {
    var ac_zero = true
    for i in 1..64 {
        if jp_get32(inp, i) != 0 {
            ac_zero = false
            break
        }
    }
    if ac_zero {
        jp_idct_1x1_scalar(inp, out, out_len, stride)
        return
    }
    for col in 0..8 {
        i32 p2 = jp_get32(inp, col + 16)
        i32 p3 = jp_get32(inp, col + 48)
        i32 p1 = (p2 + p3) * 2217
        i32 t2 = p1 + p3 * -7567
        i32 t3 = p1 + p2 * 3135
        p2 = jp_get32(inp, col)
        p3 = jp_get32(inp, col + 32)
        i32 t0 = (p2 + p3) << 12
        i32 t1 = (p2 - p3) << 12
        i32 x0 = t0 + t3 + 512
        i32 x3 = t0 - t3 + 512
        i32 x1 = t1 + t2 + 512
        i32 x2 = t1 - t2 + 512
        t0 = jp_get32(inp, col + 56)
        t1 = jp_get32(inp, col + 40)
        t2 = jp_get32(inp, col + 24)
        t3 = jp_get32(inp, col + 8)
        i32 q3 = t0 + t2
        i32 q4 = t1 + t3
        i32 q1 = t0 + t3
        i32 q2 = t1 + t2
        i32 p5 = (q3 + q4) * 4816
        t0 = t0 * 1223
        t1 = t1 * 8410
        t2 = t2 * 12586
        t3 = t3 * 6149
        q1 = p5 + q1 * -3685
        q2 = p5 + q2 * -10497
        q3 = q3 * -8034
        q4 = q4 * -1597
        t3 = t3 + (q1 + q4)
        t2 = t2 + (q2 + q3)
        t1 = t1 + (q2 + q4)
        t0 = t0 + (q1 + q3)
        jp_set32(inp, col, (x0 + t3) >> 10)
        jp_set32(inp, col + 8, (x1 + t2) >> 10)
        jp_set32(inp, col + 16, (x2 + t1) >> 10)
        jp_set32(inp, col + 24, (x3 + t0) >> 10)
        jp_set32(inp, col + 32, (x3 - t0) >> 10)
        jp_set32(inp, col + 40, (x2 - t1) >> 10)
        jp_set32(inp, col + 48, (x1 - t2) >> 10)
        jp_set32(inp, col + 56, (x0 - t3) >> 10)
    }
    i32 scale = 512 + 65536 + (128 << 17)
    var at = 0
    for row in 0..8 {
        var i = row * 8
        i32 p2 = jp_get32(inp, i + 2)
        i32 p3 = jp_get32(inp, i + 6)
        i32 p1 = (p2 + p3) * 2217
        i32 t2 = p1 + p3 * -7567
        i32 t3 = p1 + p2 * 3135
        p2 = jp_get32(inp, i)
        p3 = jp_get32(inp, i + 4)
        i32 t0 = (p2 + p3) << 12
        i32 t1 = (p2 - p3) << 12
        i32 x0 = t0 + t3 + scale
        i32 x3 = t0 - t3 + scale
        i32 x1 = t1 + t2 + scale
        i32 x2 = t1 - t2 + scale
        t0 = jp_get32(inp, i + 7)
        t1 = jp_get32(inp, i + 5)
        t2 = jp_get32(inp, i + 3)
        t3 = jp_get32(inp, i + 1)
        i32 q3 = t0 + t2
        i32 q4 = t1 + t3
        i32 q1 = t0 + t3
        i32 q2 = t1 + t2
        i32 p5 = (q3 + q4) * 4816
        t0 = t0 * 1223
        t1 = t1 * 8410
        t2 = t2 * 12586
        t3 = t3 * 6149
        q1 = p5 + q1 * -3685
        q2 = p5 + q2 * -10497
        q3 = q3 * -8034
        q4 = q4 * -1597
        t3 = t3 + (q1 + q4)
        t2 = t2 + (q2 + q3)
        t1 = t1 + (q2 + q4)
        t0 = t0 + (q1 + q3)
        jp_store_row(out, out_len, at, x0 + t3, x1 + t2, x2 + t1, x3 + t0, x3 - t0, x2 - t1, x1 - t2, x0 - t3)
        at += stride
    }
}

// idct4x4: a block whose coefficients are all in the top left 4 × 4; zeroes rows 4 to 7 of its
// columns 0 to 3 afterwards, as zune-jpeg does
fn jp_idct_4x4_scalar(anyptr inp, anyptr out, int out_len, int stride) {
    for col in 0..4 {
        i32 i0 = (jp_get32(inp, col) << 12) + 512
        i32 i2 = jp_get32(inp, col + 16)
        i32 p1 = i2 * 2217
        i32 p3 = i2 * 5352
        i32 x0 = i0 + p3
        i32 x1 = i0 + p1
        i32 x2 = i0 - p1
        i32 x3 = i0 - p3
        i32 i4 = jp_get32(inp, col + 24)
        i32 i3 = jp_get32(inp, col + 8)
        i32 p5 = (i4 + i3) * 4816
        p1 = p5 + i3 * -3685
        i32 p2 = p5 + i4 * -10497
        i32 t3 = p5 + i3 * 867
        i32 t2 = p5 + i4 * -5945
        i32 t1 = p2 + i3 * -1597
        i32 t0 = p1 + i4 * -8034
        jp_set32(inp, col, (x0 + t3) >> 10)
        jp_set32(inp, col + 8, (x1 + t2) >> 10)
        jp_set32(inp, col + 16, (x2 + t1) >> 10)
        jp_set32(inp, col + 24, (x3 + t0) >> 10)
        jp_set32(inp, col + 32, (x3 - t0) >> 10)
        jp_set32(inp, col + 40, (x2 - t1) >> 10)
        jp_set32(inp, col + 48, (x1 - t2) >> 10)
        jp_set32(inp, col + 56, (x0 - t3) >> 10)
    }
    i32 scale = 512 + 65536 + (128 << 17)
    var at = 0
    for row in 0..8 {
        var i = row * 8
        i32 i2 = jp_get32(inp, i + 2)
        i32 i0 = jp_get32(inp, i)
        i32 t0 = (i0 << 12) + scale
        i32 t2 = i2 * 2217
        i32 t3 = i2 * 5352
        i32 x0 = t0 + t3
        i32 x3 = t0 - t3
        i32 x1 = t0 + t2
        i32 x2 = t0 - t2
        i32 i3 = jp_get32(inp, i + 3)
        i32 i1 = jp_get32(inp, i + 1)
        i32 p5 = (i3 + i1) * 4816
        i32 p1 = p5 + i1 * -3685
        i32 p2 = p5 + i3 * -10497
        t3 = p5 + i1 * 867
        t2 = p5 + i3 * -5945
        i32 t1 = p2 + i1 * -1597
        t0 = p1 + i3 * -8034
        jp_store_row(out, out_len, at, x0 + t3, x1 + t2, x2 + t1, x3 + t0, x3 - t0, x2 - t1, x1 - t2, x0 - t3)
        at += stride
    }
    for r in 4..8 {
        for x in 0..4 {
            jp_set32(inp, r * 8 + x, 0)
        }
    }
}

// upsample_horizontal: `len` samples to 2 × len, a 3:1 triangle filter
fn jp_upsample_h_scalar(anyptr input, int len, anyptr output) {
    var i0 = jp_get(input, 0) as int
    var i1 = jp_get(input, 1) as int
    jp_set(output, 0, i0 as i16)
    jp_set(output, 1, ((i0 * 3 + i1 + 2) >> 2) as i16)
    var inner = len - 2
    for x in 0..inner {
        var sample = 3 * (jp_get(input, x + 1) as int) + 2
        jp_set(output, 2 + 2 * x, ((sample + (jp_get(input, x) as int)) >> 2) as i16)
        jp_set(output, 3 + 2 * x, ((sample + (jp_get(input, x + 2) as int)) >> 2) as i16)
    }
    var last = jp_get(input, len - 1) as int
    var before = jp_get(input, len - 2) as int
    jp_set(output, 2 * len - 2, ((3 * last + before + 2) >> 2) as i16)
    jp_set(output, 2 * len - 1, last as i16)
}

// upsample_vertical: a row to two, each 3:1 with the row above (near) and below (far)
fn jp_upsample_v_scalar(anyptr input, anyptr near, anyptr far, int len, anyptr output) {
    for x in 0..len {
        var c = 3 * (jp_get(input, x) as int) + 2
        jp_set(output, x, ((c + (jp_get(near, x) as int)) >> 2) as i16)
        jp_set(output, len + x, ((c + (jp_get(far, x) as int)) >> 2) as i16)
    }
}

// upsample_hv: vertical into the scratch space, then each of its two rows horizontal
fn jp_upsample_hv(anyptr input, anyptr near, anyptr far, int len, anyptr scratch, anyptr output) {
    jp_upsample_v(input, near, far, len, scratch)
    jp_upsample_h(scratch, len, output)
    jp_upsample_h((scratch as int + len * 2) as anyptr, len, (output as int + len * 4) as anyptr)
}

// upsample_generic: each sample repeated out_len / len times
fn jp_upsample_generic(anyptr input, int len, anyptr output, int out_len) {
    var difference = out_len / len
    if difference <= 0 {
        return
    }
    for x in 0..len {
        var v = jp_get(input, x)
        for k in 0..difference {
            jp_set(output, x * difference + k, v)
        }
    }
}

// ycbcr_to_rgba_inner_16_scalar: 16 pixels
fn jp_ycbcr_to_rgba16(anyptr y, anyptr cb, anyptr cr, anyptr out) {
    for i in 0..16 {
        i32 crv = ((jp_get(cr, i) - 128) as i16) as i32
        i32 cbv = ((jp_get(cb, i) - 128) as i16) as i32
        i32 y0 = (jp_get(y, i) as i32) * 16384 + 8191
        i32 r = (y0 + crv * 22970) >> 14
        i32 g = (y0 + crv * -11700 + cbv * -5638) >> 14
        i32 b = (y0 + cbv * 29032) >> 14
        jp_set8(out, i * 4, jp_clamp(r) as u8)
        jp_set8(out, i * 4 + 1, jp_clamp(g) as u8)
        jp_set8(out, i * 4 + 2, jp_clamp(b) as u8)
        jp_set8(out, i * 4 + 3, 255)
    }
}

// color_convert_ycbcr of a row of at least 16 pixels
#target amd64, riscv64
fn jp_ycbcr_to_rgba_row(anyptr y, anyptr cb, anyptr cr, int width, anyptr out):int {
    var n = width / 16
    for c in 0..n {
        jp_ycbcr_to_rgba16((y as int + c * 32) as anyptr, (cb as int + c * 32) as anyptr, (cr as int + c * 32) as anyptr, (out as int + c * 64) as anyptr)
    }
    var tail = width - 16
    jp_ycbcr_to_rgba16((y as int + tail * 2) as anyptr, (cb as int + tail * 2) as anyptr, (cr as int + tail * 2) as anyptr, (out as int + tail * 4) as anyptr)
    return width
}
