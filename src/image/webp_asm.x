mod image

import cpui.src.simd

// The hot loops of the WebP decoder: arm64 asm and NEON, the scalar code on the other targets.

// ---- read_coefficients: the token tree with the boolean decoder in registers ----

// COEFF_BANDS at 0, ZIGZAG at 16, DCT_CAT_BASE at 32 and PROB_DCT_CAT (each list ending in 0) at 40.
[u8; 112] g_wp_coeff_tables = [
    0, 1, 2, 3, 6, 4, 5, 6, 6, 6, 6, 6, 6, 6, 6, 7,
    0, 1, 4, 8, 5, 2, 3, 6, 9, 12, 13, 10, 7, 11, 14, 15,
    5, 7, 11, 19, 35, 67, 0, 0,
    159, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    165, 145, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    173, 148, 140, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    176, 155, 140, 135, 0, 0, 0, 0, 0, 0, 0, 0,
    180, 157, 141, 134, 130, 0, 0, 0, 0, 0, 0, 0,
    254, 254, 243, 230, 196, 177, 153, 140, 133, 130, 129, 0,
]

#target arm64
fn wp_coeffs(ptr<wp_bool_t> d, anyptr probs, int first, int ctx, anyptr block, int dcq, int acq):int {
    return wp_coeffs_arm64(d as anyptr, probs, first, ctx, block, dcq, acq, &g_wp_coeff_tables[0] as anyptr)
}

#target amd64, riscv64
fn wp_coeffs(ptr<wp_bool_t> d, anyptr probs, int first, int ctx, anyptr block, int dcq, int acq):int {
    return wp_coeffs_scalar(d, probs, first, ctx, block, dcq, acq)
}

#target arm64
inst WPNORM(reg range):(reg64 d) -> {
    // clz wD, wR; sub xD, xD, #24: the shift that brings a range of 1..255 to 128..255
    return [0x5ac01000 | (range.id << 5) | d.id, 0xd1000000 | (24 << 10) | (d.id << 5) | d.id]
}

// wp_bool_t.bit(prob) on the decoder state in registers, `d` the wp_bool_t for the final bytes:
// to `one` or `zero`, and to `zero` with nothing read past the end.
#target arm64
macro WP_BIT(reg d, reg data, reg chunks, reg index, reg value, reg range, reg bits, reg prob, label one, label zero) -> quote {
    BGE $bits, 0, ready
    BGE $index, $chunks, tail
    u32 w = LD [$data + $index * 4]
    u32 wr = simd.REV32 w
    u64 wx = UEXT wr
    $value = SHL $value, 32
    $value = OR $value, wx
    $index = ADD $index, 1
    $bits = ADD $bits, 32
    JMP ready
tail:
    i64 left = LD [$d + 56]
    BLT left, 0, eof
    $value = SHL $value, 8
    $bits = ADD $bits, 8
    BEQ left, 0, last
    i64 fb = LD [$d + 48]
    u64 byte = AND fb, 255
    $value = OR $value, byte
    fb = SHR fb, 8
    [$d + 48] = ST fb
    left = SUB left, 1
    [$d + 56] = ST left
    JMP ready
last:
    i64 gone = -1
    [$d + 56] = ST gone
    JMP ready
eof:
    i64 past = -14
    [$d + 56] = ST past
    JMP $zero
ready:
    i64 split = SUB $range, 1
    split = MUL split, $prob
    split = SHR split, 8
    split = ADD split, 1
    u64 big = SHL split, $bits
    BUGE $value, big, taken
    $range = MOV split
    i64 sh0 = WPNORM $range
    $range = SHL $range, sh0
    $bits = SUB $bits, sh0
    JMP $zero
taken:
    $range = SUB $range, split
    $value = SUB $value, big
    i64 sh1 = WPNORM $range
    $range = SHL $range, sh1
    $bits = SUB $bits, sh1
    JMP $one
}

// wp_coeffs_scalar with the decoder fields (wp_bool_t is eight-byte fields) in registers.
#target arm64
asm wp_coeffs_arm64(anyptr d, anyptr probs, int first, int ctx, anyptr block, int dcq, int acq, anyptr tables):int {
    anyptr data = LD [d]
    i64 chunks = LD [d + 8]
    i64 index = LD [d + 16]
    u64 value = LD [d + 24]
    i64 range = LD [d + 32]
    i64 bits = LD [d + 40]
    i64 has = 0
    i64 half = 128
    i64 i = MOV first
    i64 c11 = MUL ctx, 11
    i64 prob = 0
    i64 v = 0
    i64 cat = 0
    anyptr p = MOV probs
token:
    BGE i, 16, done
    u8 band8 = LD [tables + i]
    i64 band = UEXT band8
    i64 boff = MUL band, 33
    boff = ADD boff, c11
    p = ADD probs, boff
    u8 b0 = LD [p]
    prob = UEXT b0
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node1, done)
node1:
    u8 b1 = LD [p + 1]
    prob = UEXT b1
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node2, zero)
zero:
    // a zero: the next token starts at the second node
    has = 1
    c11 = 0
    i = ADD i, 1
    BGE i, 16, done
    u8 zband8 = LD [tables + i]
    i64 zband = UEXT zband8
    i64 zoff = MUL zband, 33
    p = ADD probs, zoff
    JMP node1
node2:
    u8 b2 = LD [p + 2]
    prob = UEXT b2
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node3, one)
one:
    v = 1
    c11 = 11
    JMP sign
node3:
    u8 b3 = LD [p + 3]
    prob = UEXT b3
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node6, node4)
node4:
    u8 b4 = LD [p + 4]
    prob = UEXT b4
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node5, two)
two:
    v = 2
    JMP large
node5:
    u8 b5 = LD [p + 5]
    prob = UEXT b5
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, four, three)
three:
    v = 3
    JMP large
four:
    v = 4
    JMP large
node6:
    u8 b6 = LD [p + 6]
    prob = UEXT b6
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node8, node7)
node7:
    u8 b7 = LD [p + 7]
    prob = UEXT b7
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, cat1, cat0)
cat0:
    cat = 0
    JMP extra
cat1:
    cat = 1
    JMP extra
node8:
    u8 b8 = LD [p + 8]
    prob = UEXT b8
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, node10, node9)
node9:
    u8 b9 = LD [p + 9]
    prob = UEXT b9
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, cat3, cat2)
cat2:
    cat = 2
    JMP extra
cat3:
    cat = 3
    JMP extra
node10:
    u8 b10 = LD [p + 10]
    prob = UEXT b10
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, cat5, cat4)
cat4:
    cat = 4
    JMP extra
cat5:
    cat = 5
extra:
    // DCT_CAT_BASE[cat] plus the extra bits of PROB_DCT_CAT[cat], high bit first
    i64 kat = MUL cat, 12
    anyptr cp = ADD tables, kat
    cp = ADD cp, 40
    v = 0
extra_bit:
    u8 eb = LD [cp]
    prob = UEXT eb
    BEQ prob, 0, extra_done
    v = ADD v, v
    @WP_BIT(d, data, chunks, index, value, range, bits, prob, extra_one, extra_next)
extra_one:
    v = ADD v, 1
extra_next:
    cp = ADD cp, 1
    JMP extra_bit
extra_done:
    anyptr cbp = ADD tables, cat
    u8 cb = LD [cbp + 32]
    i64 cbase = UEXT cb
    v = ADD v, cbase
large:
    c11 = 22
sign:
    @WP_BIT(d, data, chunks, index, value, range, bits, half, negative, store)
negative:
    v = NEG v
store:
    anyptr zp = ADD tables, i
    u8 z8 = LD [zp + 16]
    i64 z = UEXT z8
    i64 q = MOV acq
    BNE z, 0, scaled
    q = MOV dcq
scaled:
    i64 coef = MUL v, q
    i32 c32 = TRUNC coef
    [block + z * 4] = ST c32
    has = 1
    i = ADD i, 1
    JMP token
done:
    [d + 16] = ST index
    [d + 24] = ST value
    [d + 32] = ST range
    [d + 40] = ST bits
    RET has
}

// ---- the inverse DCT and add_residue ----
//
// idct4x4 computes in i64 and keeps each pass as i32; every value of a valid stream fits an i32
// (the coefficients are at most 2114 * 440 before the Walsh-Hadamard transform), and (x * c) >> 16
// is sqdmulh(x, c << 15), whose product is exact. add_residue clamps pixel + residue to 0..255,
// which the residue saturated to i16 first does not change.

#target arm64
fn wp_idct4x4(anyptr block) {
    wp_idct4x4_arm64(block)
}

#target arm64
fn wp_add_residue(anyptr p, int stride, anyptr r) {
    wp_add_residue_arm64(p, stride, r)
}

#target arm64
fn wp_add_residue_16x16(anyptr ws, int stride, anyptr res) {
    wp_add_residue_16x16_arm64((ws as int + stride + 1) as anyptr, stride, res)
}

// The 8x8 residues of u at `ru` and v at `rv` (each four 4x4 blocks) added to u at `u` and v at `v`.
#target arm64
fn wp_add_residue_uv(anyptr u, anyptr v, int stride, anyptr ru, anyptr rv) {
    wp_add_residue_uv_arm64(u, v, stride, ru, rv)
}

#target amd64, riscv64
fn wp_idct4x4(anyptr block) {
    wp_idct4x4_scalar(block)
}

#target amd64, riscv64
fn wp_add_residue(anyptr p, int stride, anyptr r) {
    wp_add_residue_scalar(p, stride, r)
}

#target amd64, riscv64
fn wp_add_residue_16x16(anyptr ws, int stride, anyptr res) {
    var y = 0
    for y < 4 {
        var x = 0
        for x < 4 {
            var i = x + y * 4
            wp_add_residue_scalar((ws as int + (1 + y * 4) * stride + 1 + x * 4) as anyptr, stride, (res as int + i * 64) as anyptr)
            x += 1
        }
        y += 1
    }
}

#target amd64, riscv64
fn wp_add_residue_uv(anyptr u, anyptr v, int stride, anyptr ru, anyptr rv) {
    var y = 0
    for y < 2 {
        var x = 0
        for x < 2 {
            var i = x + y * 2
            var at = y * 4 * stride + x * 4
            wp_add_residue_scalar((u as int + at) as anyptr, stride, (ru as int + i * 64) as anyptr)
            wp_add_residue_scalar((v as int + at) as anyptr, stride, (rv as int + i * 64) as anyptr)
            x += 1
        }
        y += 1
    }
}

// One pass of idct4x4 on the four lanes: x0..x3 in, the outputs 0..3 (a1 + d1, b1 + c1, b1 - c1,
// a1 - d1) back in them.
#target arm64
macro WP_IDCT_PASS(reg x0, reg x1, reg x2, reg x3, reg k35, reg k20) -> quote {
    i32x4 a1 = VADD $x0, $x2
    i32x4 b1 = VSUB $x0, $x2
    i32x4 m1 = simd.VSQDMULH4S $x1, $k35
    i32x4 n3 = simd.VSQDMULH4S $x3, $k20
    n3 = VADD n3, $x3
    i32x4 c1 = VSUB m1, n3
    i32x4 n1 = simd.VSQDMULH4S $x1, $k20
    n1 = VADD n1, $x1
    i32x4 m3 = simd.VSQDMULH4S $x3, $k35
    i32x4 d1 = VADD n1, m3
    $x0 = VADD a1, d1
    $x1 = VADD b1, c1
    $x2 = VSUB b1, c1
    $x3 = VSUB a1, d1
}

#target arm64
macro WP_TRANSPOSE4S(reg r0, reg r1, reg r2, reg r3) -> quote {
    i32x4 t0 = simd.VTRN1S $r0, $r1
    i32x4 t1 = simd.VTRN2S $r0, $r1
    i32x4 t2 = simd.VTRN1S $r2, $r3
    i32x4 t3 = simd.VTRN2S $r2, $r3
    $r0 = simd.VZIP1D t0, t2
    $r2 = simd.VZIP2D t0, t2
    $r1 = simd.VZIP1D t1, t3
    $r3 = simd.VZIP2D t1, t3
}

#target arm64
asm wp_idct4x4_arm64(anyptr block) {
    i64 c35 = 1162215424
    i64 c20 = 658341888
    i32x4 k35 = simd.VDUP4S c35
    i32x4 k20 = simd.VDUP4S c20
    i32x4 r0 = VLD [block]
    i32x4 r1 = VLD [block + 16]
    i32x4 r2 = VLD [block + 32]
    i32x4 r3 = VLD [block + 48]
    @WP_IDCT_PASS(r0, r1, r2, r3, k35, k20)
    @WP_TRANSPOSE4S(r0, r1, r2, r3)
    @WP_IDCT_PASS(r0, r1, r2, r3, k35, k20)
    r0 = simd.VSRSHR4S r0, 3
    r1 = simd.VSRSHR4S r1, 3
    r2 = simd.VSRSHR4S r2, 3
    r3 = simd.VSRSHR4S r3, 3
    @WP_TRANSPOSE4S(r0, r1, r2, r3)
    [block] = VST r0
    [block + 16] = VST r1
    [block + 32] = VST r2
    [block + 48] = VST r3
    RET
}

#target arm64
asm wp_add_residue_arm64(anyptr p, int stride, anyptr r) {
    i32x4 a0 = VLD [r]
    i32x4 a1 = VLD [r + 16]
    i32x4 a2 = VLD [r + 32]
    i32x4 a3 = VLD [r + 48]
    i16x8 lo = simd.VSQXTNP a0, a1
    i16x8 hi = simd.VSQXTNP a2, a3
    anyptr p1 = ADD p, stride
    anyptr p2 = ADD p1, stride
    anyptr p3 = ADD p2, stride
    u32 w0 = LD [p]
    u32 w1 = LD [p1]
    u32 w2 = LD [p2]
    u32 w3 = LD [p3]
    u64 x0 = UEXT w0
    u64 x1 = UEXT w1
    x1 = SHL x1, 32
    x0 = OR x0, x1
    u64 x2 = UEXT w2
    u64 x3 = UEXT w3
    x3 = SHL x3, 32
    x2 = OR x2, x3
    u8x16 v01 = simd.VINSD0 x0
    u8x16 v23 = simd.VINSD0 x2
    i16x8 pl = simd.VUXTL8 v01
    i16x8 ph = simd.VUXTL8 v23
    lo = simd.VSQADD8H lo, pl
    hi = simd.VSQADD8H hi, ph
    u8x16 out = simd.VSQXTUNP lo, hi
    u64 o01 = simd.VGETD0 out
    u64 o23 = simd.VGETD1 out
    u32 s0 = TRUNC o01
    [p] = ST s0
    o01 = SHR o01, 32
    u32 s1 = TRUNC o01
    [p1] = ST s1
    u32 s2 = TRUNC o23
    [p2] = ST s2
    o23 = SHR o23, 32
    u32 s3 = TRUNC o23
    [p3] = ST s3
    RET
}

// The 16 rows of 16 pixels at `p`, row y taking row y % 4 of blocks 4 * (y / 4) .. + 3.
#target arm64
asm wp_add_residue_16x16_arm64(anyptr p, int stride, anyptr res) {
    i64 y = 0
    anyptr rb = MOV res
row:
    i32x4 a0 = VLD [rb]
    i32x4 a1 = VLD [rb + 64]
    i32x4 a2 = VLD [rb + 128]
    i32x4 a3 = VLD [rb + 192]
    i16x8 lo = simd.VSQXTNP a0, a1
    i16x8 hi = simd.VSQXTNP a2, a3
    u8x16 px = VLD [p]
    i16x8 pl = simd.VUXTL8 px
    i16x8 ph = simd.VUXTL2 px
    lo = simd.VSQADD8H lo, pl
    hi = simd.VSQADD8H hi, ph
    u8x16 out = simd.VSQXTUNP lo, hi
    [p] = VST out
    p = ADD p, stride
    y = ADD y, 1
    rb = ADD rb, 16
    i64 m = AND y, 3
    BNE m, 0, next
    rb = ADD rb, 192
next:
    BLT y, 16, row
    RET
}

// The 8 rows of 8 pixels of u and of v, row y taking row y % 4 of blocks 2 * (y / 4) and + 1.
#target arm64
asm wp_add_residue_uv_arm64(anyptr u, anyptr v, int stride, anyptr ru, anyptr rv) {
    i64 y = 0
    anyptr pu = MOV u
    anyptr pv = MOV v
    anyptr bu = MOV ru
    anyptr bv = MOV rv
row:
    i32x4 a0 = VLD [bu]
    i32x4 a1 = VLD [bu + 64]
    i32x4 a2 = VLD [bv]
    i32x4 a3 = VLD [bv + 64]
    i16x8 lo = simd.VSQXTNP a0, a1
    i16x8 hi = simd.VSQXTNP a2, a3
    u8x16 l = simd.VLDD pu
    u8x16 px = simd.VLDHI l, pv
    i16x8 pl = simd.VUXTL8 px
    i16x8 ph = simd.VUXTL2 px
    lo = simd.VSQADD8H lo, pl
    hi = simd.VSQADD8H hi, ph
    u8x16 out = simd.VSQXTUNP lo, hi
    simd.VSTD out, pu
    simd.VSTHI out, pv
    pu = ADD pu, stride
    pv = ADD pv, stride
    y = ADD y, 1
    bu = ADD bu, 16
    bv = ADD bv, 16
    i64 m = AND y, 3
    BNE m, 0, next
    bu = ADD bu, 64
    bv = ADD bv, 64
next:
    BLT y, 8, row
    RET
}

fn wp_predict_4x4(anyptr ws, int stride, anyptr modes, anyptr res) {
    wp_predict_4x4_scalar(ws, stride, modes, res)
}

// ---- the loop filter: the 16 pixels along an edge in the lanes of a vector ----
//
// An edge is 16 pixels along it: a luma edge, or the edges of u (lanes 0..7) and v (lanes 8..15) at
// once. The pixels along an edge do not depend on each other, so the lanes are each the filter of
// one of them. A horizontal edge (between two rows) takes each row as a vector; a vertical edge
// loads 16 rows of the 8 pixels around it and transposes them.
//
// The NEON arithmetic is the scalar's: c(outer + 3 * (q0 - p0)) is sqadd(sqadd(sqadd(outer, d), d),
// d) with d = sqsub(q0, p0); the edge threshold (at most 193) compares with the u8-saturated sum
// abd(p0, q0) * 2 + abd(p1, q1) / 2; c((27 * w + 63) >> 7) is sqshrn of the i16 27 * w + 63; a
// lane the filter skips gets a w of 0, which adjusts no pixel.

// Vertical edges: rows 0..7 of the edge at `a`, rows 8..15 at `b`, `a` and `b` the first pixel
// right of the edge (q0).
#target arm64
fn wp_lf_mb_v(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_lf_mb_v_arm64(a, b, stride, hev, interior, edge)
}

#target arm64
fn wp_lf_sub_v(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_lf_sub_v_arm64(a, b, stride, hev, interior, edge)
}

#target arm64
fn wp_lf_simple_v(anyptr a, int stride, int limit) {
    wp_lf_simple_v_arm64(a, stride, limit)
}

// Horizontal edges: `a` the q0 row, 16 pixels; the 2 forms the 8 of `a` and the 8 of `b`.
#target arm64
fn wp_lf_mb_h(anyptr a, int stride, int hev, int interior, int edge) {
    wp_lf_mb_h_arm64(a, stride, hev, interior, edge)
}

#target arm64
fn wp_lf_mb_h2(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_lf_mb_h2_arm64(a, b, stride, hev, interior, edge)
}

#target arm64
fn wp_lf_sub_h(anyptr a, int stride, int hev, int interior, int edge) {
    wp_lf_sub_h_arm64(a, stride, hev, interior, edge)
}

#target arm64
fn wp_lf_sub_h2(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_lf_sub_h2_arm64(a, b, stride, hev, interior, edge)
}

#target arm64
fn wp_lf_simple_h(anyptr a, int stride, int limit) {
    wp_lf_simple_h_arm64(a, stride, limit)
}

#target amd64, riscv64
fn wp_lf_mb_v(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_mb_edge_scalar(a, 1, stride, 8, hev, interior, edge)
    wp_mb_edge_scalar(b, 1, stride, 8, hev, interior, edge)
}

#target amd64, riscv64
fn wp_lf_sub_v(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_sub_edge_scalar(a, 1, stride, 8, hev, interior, edge)
    wp_sub_edge_scalar(b, 1, stride, 8, hev, interior, edge)
}

#target amd64, riscv64
fn wp_lf_simple_v(anyptr a, int stride, int limit) {
    wp_simple_edge_scalar(a, 1, stride, limit)
}

#target amd64, riscv64
fn wp_lf_mb_h(anyptr a, int stride, int hev, int interior, int edge) {
    wp_mb_edge_scalar(a, stride, 1, 16, hev, interior, edge)
}

#target amd64, riscv64
fn wp_lf_mb_h2(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_mb_edge_scalar(a, stride, 1, 8, hev, interior, edge)
    wp_mb_edge_scalar(b, stride, 1, 8, hev, interior, edge)
}

#target amd64, riscv64
fn wp_lf_sub_h(anyptr a, int stride, int hev, int interior, int edge) {
    wp_sub_edge_scalar(a, stride, 1, 16, hev, interior, edge)
}

#target amd64, riscv64
fn wp_lf_sub_h2(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    wp_sub_edge_scalar(a, stride, 1, 8, hev, interior, edge)
    wp_sub_edge_scalar(b, stride, 1, 8, hev, interior, edge)
}

#target amd64, riscv64
fn wp_lf_simple_h(anyptr a, int stride, int limit) {
    wp_simple_edge_scalar(a, stride, 1, limit)
}

// Eight vectors of the rows at a, a + stride, ... in the low halves and those at b, ... in the high.
#target arm64
macro WP_LD8(reg a, reg b, reg stride, reg v0, reg v1, reg v2, reg v3, reg v4, reg v5, reg v6, reg v7) -> quote {
    anyptr pa = MOV $a
    anyptr pb = MOV $b
    u8x16 l0 = simd.VLDD pa
    $v0 = simd.VLDHI l0, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l1 = simd.VLDD pa
    $v1 = simd.VLDHI l1, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l2 = simd.VLDD pa
    $v2 = simd.VLDHI l2, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l3 = simd.VLDD pa
    $v3 = simd.VLDHI l3, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l4 = simd.VLDD pa
    $v4 = simd.VLDHI l4, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l5 = simd.VLDD pa
    $v5 = simd.VLDHI l5, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l6 = simd.VLDD pa
    $v6 = simd.VLDHI l6, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    u8x16 l7 = simd.VLDD pa
    $v7 = simd.VLDHI l7, pb
}

#target arm64
macro WP_ST8(reg a, reg b, reg stride, reg v0, reg v1, reg v2, reg v3, reg v4, reg v5, reg v6, reg v7) -> quote {
    anyptr pa = MOV $a
    anyptr pb = MOV $b
    simd.VSTD $v0, pa
    simd.VSTHI $v0, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v1, pa
    simd.VSTHI $v1, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v2, pa
    simd.VSTHI $v2, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v3, pa
    simd.VSTHI $v3, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v4, pa
    simd.VSTHI $v4, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v5, pa
    simd.VSTHI $v5, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v6, pa
    simd.VSTHI $v6, pb
    pa = ADD pa, $stride
    pb = ADD pb, $stride
    simd.VSTD $v7, pa
    simd.VSTHI $v7, pb
}

// The 8x8 byte transpose of each half of v0..v7, in place: trn of bytes, then of halfwords, then of
// words.
#target arm64
macro WP_TRANSPOSE8(reg v0, reg v1, reg v2, reg v3, reg v4, reg v5, reg v6, reg v7) -> quote {
    u8x16 t0 = simd.VTRN1B $v0, $v1
    u8x16 t1 = simd.VTRN2B $v0, $v1
    u8x16 t2 = simd.VTRN1B $v2, $v3
    u8x16 t3 = simd.VTRN2B $v2, $v3
    u8x16 t4 = simd.VTRN1B $v4, $v5
    u8x16 t5 = simd.VTRN2B $v4, $v5
    u8x16 t6 = simd.VTRN1B $v6, $v7
    u8x16 t7 = simd.VTRN2B $v6, $v7
    u8x16 u0 = simd.VTRN1H t0, t2
    u8x16 u2 = simd.VTRN2H t0, t2
    u8x16 u1 = simd.VTRN1H t1, t3
    u8x16 u3 = simd.VTRN2H t1, t3
    u8x16 u4 = simd.VTRN1H t4, t6
    u8x16 u6 = simd.VTRN2H t4, t6
    u8x16 u5 = simd.VTRN1H t5, t7
    u8x16 u7 = simd.VTRN2H t5, t7
    $v0 = simd.VTRN1S u0, u4
    $v4 = simd.VTRN2S u0, u4
    $v1 = simd.VTRN1S u1, u5
    $v5 = simd.VTRN2S u1, u5
    $v2 = simd.VTRN1S u2, u6
    $v6 = simd.VTRN2S u2, u6
    $v3 = simd.VTRN1S u3, u7
    $v7 = simd.VTRN2S u3, u7
}

// should_filter of each lane into `mask` and high_edge_variance into `hv`, all ones or zero.
#target arm64
macro WP_LF_MASKS(reg p3, reg p2, reg p1, reg p0, reg q0, reg q1, reg q2, reg q3, reg hev, reg interior, reg edge, reg mask, reg hv) -> quote {
    u8x16 vi = simd.VDUP16B $interior
    u8x16 ve = simd.VDUP16B $edge
    u8x16 vh = simd.VDUP16B $hev
    u8x16 m = simd.VUABD $p3, $p2
    u8x16 m2 = simd.VUABD $p2, $p1
    m = simd.VUMAX16B m, m2
    u8x16 d1 = simd.VUABD $p1, $p0
    u8x16 e1 = simd.VUABD $q1, $q0
    u8x16 h = simd.VUMAX16B d1, e1
    m = simd.VUMAX16B m, h
    u8x16 m3 = simd.VUABD $q3, $q2
    m = simd.VUMAX16B m, m3
    u8x16 m4 = simd.VUABD $q2, $q1
    m = simd.VUMAX16B m, m4
    u8x16 inner = simd.VCMHS vi, m
    u8x16 a0 = simd.VUABD $p0, $q0
    a0 = simd.VUQADD a0, a0
    u8x16 a1 = simd.VUABD $p1, $q1
    a1 = simd.VUSHR16B a1, 1
    a0 = simd.VUQADD a0, a1
    u8x16 outer = simd.VCMHS ve, a0
    $mask = VAND inner, outer
    $hv = simd.VCMHI h, vh
}

// The pixels as i8 (each minus 128) and back.
#target arm64
macro WP_FLIP(reg k, reg v) -> quote {
    $v = VXOR $v, $k
}

// macroblock_filter on the lanes of `mask`: common_adjust with the outer taps where `hv`, the 27,
// 18 and 9 taps elsewhere. The pixels are i8.
#target arm64
macro WP_LF_MB(reg p2, reg p1, reg p0, reg q0, reg q1, reg q2, reg mask, reg hv) -> quote {
    i64 n3 = 3
    i64 n4 = 4
    i64 n27 = 27
    i64 n18 = 18
    i64 n9 = 9
    i64 n63 = 63
    u8x16 k3 = simd.VDUP16B n3
    u8x16 k4 = simd.VDUP16B n4
    u8x16 w = simd.VSQSUB $p1, $q1
    u8x16 dd = simd.VSQSUB $q0, $p0
    w = simd.VSQADD16B w, dd
    w = simd.VSQADD16B w, dd
    w = simd.VSQADD16B w, dd
    w = VAND w, $mask
    u8x16 wh = VAND w, $hv
    u8x16 fa = simd.VSQADD16B wh, k4
    fa = simd.VSSHR16B fa, 3
    u8x16 fb = simd.VSQADD16B wh, k3
    fb = simd.VSSHR16B fb, 3
    $q0 = simd.VSQSUB $q0, fa
    $p0 = simd.VSQADD16B $p0, fb
    u8x16 wn = simd.VBIC w, $hv
    i16x8 k63 = simd.VDUP8H n63
    u8x16 k27 = simd.VDUP16B n27
    i16x8 lo27 = simd.VSMULLB wn, k27
    i16x8 hi27 = simd.VSMULLB2 wn, k27
    lo27 = VADD lo27, k63
    hi27 = VADD hi27, k63
    u8x16 a27 = simd.VSQSHRNP lo27, hi27, 7
    $q0 = simd.VSQSUB $q0, a27
    $p0 = simd.VSQADD16B $p0, a27
    u8x16 k18 = simd.VDUP16B n18
    i16x8 lo18 = simd.VSMULLB wn, k18
    i16x8 hi18 = simd.VSMULLB2 wn, k18
    lo18 = VADD lo18, k63
    hi18 = VADD hi18, k63
    u8x16 a18 = simd.VSQSHRNP lo18, hi18, 7
    $q1 = simd.VSQSUB $q1, a18
    $p1 = simd.VSQADD16B $p1, a18
    u8x16 k9 = simd.VDUP16B n9
    i16x8 lo9 = simd.VSMULLB wn, k9
    i16x8 hi9 = simd.VSMULLB2 wn, k9
    lo9 = VADD lo9, k63
    hi9 = VADD hi9, k63
    u8x16 a9 = simd.VSQSHRNP lo9, hi9, 7
    $q2 = simd.VSQSUB $q2, a9
    $p2 = simd.VSQADD16B $p2, a9
}

// subblock_filter on the lanes of `mask`: common_adjust, with the outer taps where `hv`, and half
// its `a` on p1 and q1 elsewhere. The pixels are i8.
#target arm64
macro WP_LF_SUB(reg p1, reg p0, reg q0, reg q1, reg mask, reg hv) -> quote {
    i64 n3 = 3
    i64 n4 = 4
    u8x16 k3 = simd.VDUP16B n3
    u8x16 k4 = simd.VDUP16B n4
    u8x16 w = simd.VSQSUB $p1, $q1
    w = VAND w, $hv
    u8x16 dd = simd.VSQSUB $q0, $p0
    w = simd.VSQADD16B w, dd
    w = simd.VSQADD16B w, dd
    w = simd.VSQADD16B w, dd
    w = VAND w, $mask
    u8x16 fa = simd.VSQADD16B w, k4
    fa = simd.VSSHR16B fa, 3
    u8x16 fb = simd.VSQADD16B w, k3
    fb = simd.VSSHR16B fb, 3
    $q0 = simd.VSQSUB $q0, fa
    $p0 = simd.VSQADD16B $p0, fb
    u8x16 a2 = simd.VSRSHR16B fa, 1
    a2 = simd.VBIC a2, $hv
    $q1 = simd.VSQSUB $q1, a2
    $p1 = simd.VSQADD16B $p1, a2
}

// simple_segment: common_adjust with the outer taps where abd(p0, q0) * 2 + abd(p1, q1) / 2 is at
// most `limit`. The pixels are u8 in and out.
#target arm64
macro WP_LF_SIMPLE(reg p1, reg p0, reg q0, reg q1, reg limit) -> quote {
    u8x16 vl = simd.VDUP16B $limit
    u8x16 a0 = simd.VUABD $p0, $q0
    a0 = simd.VUQADD a0, a0
    u8x16 a1 = simd.VUABD $p1, $q1
    a1 = simd.VUSHR16B a1, 1
    a0 = simd.VUQADD a0, a1
    u8x16 mask = simd.VCMHS vl, a0
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, $p1)
    @WP_FLIP(k80, $p0)
    @WP_FLIP(k80, $q0)
    @WP_FLIP(k80, $q1)
    i64 n3 = 3
    i64 n4 = 4
    u8x16 k3 = simd.VDUP16B n3
    u8x16 k4 = simd.VDUP16B n4
    u8x16 w = simd.VSQSUB $p1, $q1
    u8x16 dd = simd.VSQSUB $q0, $p0
    w = simd.VSQADD16B w, dd
    w = simd.VSQADD16B w, dd
    w = simd.VSQADD16B w, dd
    w = VAND w, mask
    u8x16 fa = simd.VSQADD16B w, k4
    fa = simd.VSSHR16B fa, 3
    u8x16 fb = simd.VSQADD16B w, k3
    fb = simd.VSSHR16B fb, 3
    $q0 = simd.VSQSUB $q0, fa
    $p0 = simd.VSQADD16B $p0, fb
    @WP_FLIP(k80, $p1)
    @WP_FLIP(k80, $p0)
    @WP_FLIP(k80, $q0)
    @WP_FLIP(k80, $q1)
}

#target arm64
asm wp_lf_mb_v_arm64(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    anyptr ra = SUB a, 4
    anyptr rb = SUB b, 4
    u8x16 p3 = 0
    u8x16 p2 = 0
    u8x16 p1 = 0
    u8x16 p0 = 0
    u8x16 q0 = 0
    u8x16 q1 = 0
    u8x16 q2 = 0
    u8x16 q3 = 0
    @WP_LD8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_TRANSPOSE8(p3, p2, p1, p0, q0, q1, q2, q3)
    u8x16 mask = 0
    u8x16 hv = 0
    @WP_LF_MASKS(p3, p2, p1, p0, q0, q1, q2, q3, hev, interior, edge, mask, hv)
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, p2)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_FLIP(k80, q2)
    @WP_LF_MB(p2, p1, p0, q0, q1, q2, mask, hv)
    @WP_FLIP(k80, p2)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_FLIP(k80, q2)
    @WP_TRANSPOSE8(p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_ST8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    RET
}

#target arm64
asm wp_lf_sub_v_arm64(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    anyptr ra = SUB a, 4
    anyptr rb = SUB b, 4
    u8x16 p3 = 0
    u8x16 p2 = 0
    u8x16 p1 = 0
    u8x16 p0 = 0
    u8x16 q0 = 0
    u8x16 q1 = 0
    u8x16 q2 = 0
    u8x16 q3 = 0
    @WP_LD8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_TRANSPOSE8(p3, p2, p1, p0, q0, q1, q2, q3)
    u8x16 mask = 0
    u8x16 hv = 0
    @WP_LF_MASKS(p3, p2, p1, p0, q0, q1, q2, q3, hev, interior, edge, mask, hv)
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_LF_SUB(p1, p0, q0, q1, mask, hv)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_TRANSPOSE8(p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_ST8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    RET
}

#target arm64
asm wp_lf_simple_v_arm64(anyptr a, int stride, int limit) {
    anyptr ra = SUB a, 4
    i64 s8 = SHL stride, 3
    anyptr rb = ADD ra, s8
    u8x16 p3 = 0
    u8x16 p2 = 0
    u8x16 p1 = 0
    u8x16 p0 = 0
    u8x16 q0 = 0
    u8x16 q1 = 0
    u8x16 q2 = 0
    u8x16 q3 = 0
    @WP_LD8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_TRANSPOSE8(p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_LF_SIMPLE(p1, p0, q0, q1, limit)
    @WP_TRANSPOSE8(p3, p2, p1, p0, q0, q1, q2, q3)
    @WP_ST8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    RET
}

#target arm64
asm wp_lf_mb_h_arm64(anyptr a, int stride, int hev, int interior, int edge) {
    i64 s4 = SHL stride, 2
    anyptr r = SUB a, s4
    u8x16 p3 = VLD [r]
    r = ADD r, stride
    u8x16 p2 = VLD [r]
    r = ADD r, stride
    u8x16 p1 = VLD [r]
    r = ADD r, stride
    u8x16 p0 = VLD [r]
    u8x16 q0 = VLD [a]
    r = ADD a, stride
    u8x16 q1 = VLD [r]
    r = ADD r, stride
    u8x16 q2 = VLD [r]
    r = ADD r, stride
    u8x16 q3 = VLD [r]
    u8x16 mask = 0
    u8x16 hv = 0
    @WP_LF_MASKS(p3, p2, p1, p0, q0, q1, q2, q3, hev, interior, edge, mask, hv)
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, p2)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_FLIP(k80, q2)
    @WP_LF_MB(p2, p1, p0, q0, q1, q2, mask, hv)
    @WP_FLIP(k80, p2)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_FLIP(k80, q2)
    i64 s3 = MUL stride, 3
    r = SUB a, s3
    [r] = VST p2
    r = ADD r, stride
    [r] = VST p1
    r = ADD r, stride
    [r] = VST p0
    [a] = VST q0
    r = ADD a, stride
    [r] = VST q1
    r = ADD r, stride
    [r] = VST q2
    RET
}

#target arm64
asm wp_lf_mb_h2_arm64(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    i64 s4 = SHL stride, 2
    anyptr ra = SUB a, s4
    anyptr rb = SUB b, s4
    u8x16 p3 = 0
    u8x16 p2 = 0
    u8x16 p1 = 0
    u8x16 p0 = 0
    u8x16 q0 = 0
    u8x16 q1 = 0
    u8x16 q2 = 0
    u8x16 q3 = 0
    @WP_LD8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    u8x16 mask = 0
    u8x16 hv = 0
    @WP_LF_MASKS(p3, p2, p1, p0, q0, q1, q2, q3, hev, interior, edge, mask, hv)
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, p2)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_FLIP(k80, q2)
    @WP_LF_MB(p2, p1, p0, q0, q1, q2, mask, hv)
    @WP_FLIP(k80, p2)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_FLIP(k80, q2)
    @WP_ST8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    RET
}

#target arm64
asm wp_lf_sub_h_arm64(anyptr a, int stride, int hev, int interior, int edge) {
    i64 s4 = SHL stride, 2
    anyptr r = SUB a, s4
    u8x16 p3 = VLD [r]
    r = ADD r, stride
    u8x16 p2 = VLD [r]
    r = ADD r, stride
    u8x16 p1 = VLD [r]
    r = ADD r, stride
    u8x16 p0 = VLD [r]
    u8x16 q0 = VLD [a]
    r = ADD a, stride
    u8x16 q1 = VLD [r]
    r = ADD r, stride
    u8x16 q2 = VLD [r]
    r = ADD r, stride
    u8x16 q3 = VLD [r]
    u8x16 mask = 0
    u8x16 hv = 0
    @WP_LF_MASKS(p3, p2, p1, p0, q0, q1, q2, q3, hev, interior, edge, mask, hv)
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_LF_SUB(p1, p0, q0, q1, mask, hv)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    i64 s2 = SHL stride, 1
    r = SUB a, s2
    [r] = VST p1
    r = ADD r, stride
    [r] = VST p0
    [a] = VST q0
    r = ADD a, stride
    [r] = VST q1
    RET
}

#target arm64
asm wp_lf_sub_h2_arm64(anyptr a, anyptr b, int stride, int hev, int interior, int edge) {
    i64 s4 = SHL stride, 2
    anyptr ra = SUB a, s4
    anyptr rb = SUB b, s4
    u8x16 p3 = 0
    u8x16 p2 = 0
    u8x16 p1 = 0
    u8x16 p0 = 0
    u8x16 q0 = 0
    u8x16 q1 = 0
    u8x16 q2 = 0
    u8x16 q3 = 0
    @WP_LD8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    u8x16 mask = 0
    u8x16 hv = 0
    @WP_LF_MASKS(p3, p2, p1, p0, q0, q1, q2, q3, hev, interior, edge, mask, hv)
    i64 n128 = 128
    u8x16 k80 = simd.VDUP16B n128
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_LF_SUB(p1, p0, q0, q1, mask, hv)
    @WP_FLIP(k80, p1)
    @WP_FLIP(k80, p0)
    @WP_FLIP(k80, q0)
    @WP_FLIP(k80, q1)
    @WP_ST8(ra, rb, stride, p3, p2, p1, p0, q0, q1, q2, q3)
    RET
}

#target arm64
asm wp_lf_simple_h_arm64(anyptr a, int stride, int limit) {
    i64 s2 = SHL stride, 1
    anyptr r = SUB a, s2
    u8x16 p1 = VLD [r]
    r = ADD r, stride
    u8x16 p0 = VLD [r]
    u8x16 q0 = VLD [a]
    r = ADD a, stride
    u8x16 q1 = VLD [r]
    @WP_LF_SIMPLE(p1, p0, q0, q1, limit)
    r = SUB a, stride
    [r] = VST p0
    [a] = VST q0
    RET
}

// ---- YUV to RGBA: fill_row_fancy, 16 pixels a step ----
//
// The rows write RGBA with alpha 255. A row with one chroma row is the one with two equal ones:
// (9a + 3b + 3a + b + 8) >> 4 is (12a + 4b + 8) >> 4 either way. With col(k) = 3 * near[k] +
// far[k], pixel 1 + 2k is (3 col(k) + col(k + 1) + 8) >> 4 and pixel 2 + 2k (3 col(k + 1) +
// col(k) + 8) >> 4. Then set_pixel in i16 lanes: mulhi(x, c) = (x * c) >> 8 is sqdmulh(x << 7,
// c) for c < 32768; mulhi(u, 33050) is u << 7 plus mulhi(u, 282), added last with saturation,
// which only saturates a blue that clips to 255 anyway; clip(v) is sqshrun(v, 6).

#target arm64
fn wp_yuv_row1(int dst, int y, int u, int v, int width) {
    wp_yuv_row2(dst, y, u, u, v, v, width)
}

#target arm64
fn wp_yuv_row2(int dst, int y, int u1, int u2, int v1, int v2, int width) {
    var a = wp_ldb(u1, 0)
    var b = wp_ldb(u2, 0)
    var c = wp_ldb(v1, 0)
    var d = wp_ldb(v2, 0)
    wp_set_pixel(dst, wp_ldb(y, 0), wp_fancy(a, a, b, b), wp_fancy(c, c, d, d))
    *((dst + 3) as anyptr as ptr<u8>) = 255
    // pixels 1 .. 16n; pixel 16n reads chroma 8n, which is below the chroma width
    var n = (width - 1) / 16
    if n > 0 {
        wp_yuv_fancy16_arm64(dst as anyptr, y as anyptr, u1 as anyptr, u2 as anyptr, v1 as anyptr, v2 as anyptr, n)
    }
    wp_yuv_row2_from(dst, y, u1, u2, v1, v2, width, n * 8)
    wp_alpha_fill(dst + (1 + n * 16) * 4, width - 1 - n * 16)
}

#target amd64, riscv64
fn wp_yuv_row1(int dst, int y, int u, int v, int width) {
    wp_yuv_row1_scalar(dst, y, u, v, width)
    wp_alpha_fill(dst, width)
}

#target amd64, riscv64
fn wp_yuv_row2(int dst, int y, int u1, int u2, int v1, int v2, int width) {
    wp_yuv_row2_scalar(dst, y, u1, u2, v1, v2, width)
    wp_alpha_fill(dst, width)
}

// The chroma of 16 pixels from the 9 values at `near` and at `far`.
#target arm64
macro WP_UPSAMPLE(reg near, reg far, reg k3, reg out) -> quote {
    u8x16 a0 = simd.VLDD $near
    anyptr n1 = ADD $near, 1
    u8x16 a1 = simd.VLDD n1
    u8x16 b0 = simd.VLDD $far
    anyptr f1 = ADD $far, 1
    u8x16 b1 = simd.VLDD f1
    u16x8 ca = simd.VUMULL a0, $k3
    ca = simd.VUADDW ca, b0
    u16x8 cb = simd.VUMULL a1, $k3
    cb = simd.VUADDW cb, b1
    u16x8 s = VADD ca, cb
    u16x8 ca2 = VADD ca, ca
    u16x8 cb2 = VADD cb, cb
    u16x8 e = VADD s, ca2
    u16x8 o = VADD s, cb2
    u8x16 en = simd.VRSHRN e, 4
    u8x16 on = simd.VRSHRN o, 4
    $out = simd.VZIP1B en, on
}

// set_pixel of 8 pixels, y, u and v each shifted left by 7, into i16 lanes before the clip.
#target arm64
macro WP_RGB8(reg y7, reg u7, reg v7, reg kyy, reg kvr, reg kug, reg kvg, reg kub, reg kr, reg kg, reg kb, reg r, reg g, reg b) -> quote {
    i16x8 yy = simd.VSQDMULH8H $y7, $kyy
    i16x8 vr = simd.VSQDMULH8H $v7, $kvr
    $r = VADD yy, vr
    $r = VSUB $r, $kr
    i16x8 ug = simd.VSQDMULH8H $u7, $kug
    i16x8 vg = simd.VSQDMULH8H $v7, $kvg
    $g = VSUB yy, ug
    $g = VSUB $g, vg
    $g = VADD $g, $kg
    i16x8 ub = simd.VSQDMULH8H $u7, $kub
    $b = VSUB yy, $kb
    $b = VADD $b, ub
    $b = simd.VSQADD8H $b, $u7
}

// Pixels 1 .. 16n of a row into dst, RGBA.
#target arm64
asm wp_yuv_fancy16_arm64(anyptr dst, anyptr y, anyptr u1, anyptr u2, anyptr v1, anyptr v2, int n) {
    i64 n3 = 3
    u8x16 k3 = simd.VDUP16B n3
    i64 n255 = 255
    u8x16 ka = simd.VDUP16B n255
    i64 c19077 = 19077
    i16x8 kyy = simd.VDUP8H c19077
    i64 c26149 = 26149
    i16x8 kvr = simd.VDUP8H c26149
    i64 c6419 = 6419
    i16x8 kug = simd.VDUP8H c6419
    i64 c13320 = 13320
    i16x8 kvg = simd.VDUP8H c13320
    i64 c282 = 282
    i16x8 kub = simd.VDUP8H c282
    i64 c14234 = 14234
    i16x8 kr = simd.VDUP8H c14234
    i64 c8708 = 8708
    i16x8 kg = simd.VDUP8H c8708
    i64 c17685 = 17685
    i16x8 kb = simd.VDUP8H c17685
    i64 j = 0
    anyptr pu1 = MOV u1
    anyptr pu2 = MOV u2
    anyptr pv1 = MOV v1
    anyptr pv2 = MOV v2
    anyptr py = ADD y, 1
    anyptr pd = ADD dst, 4
    u8x16 uu = MOV ka
    u8x16 vv = MOV ka
    i16x8 r0 = MOV kr
    i16x8 g0 = MOV kr
    i16x8 b0 = MOV kr
    i16x8 r1 = MOV kr
    i16x8 g1 = MOV kr
    i16x8 b1 = MOV kr
step:
    BGE j, n, done
    @WP_UPSAMPLE(pu1, pu2, k3, uu)
    @WP_UPSAMPLE(pv1, pv2, k3, vv)
    u8x16 yv = VLD [py]
    i16x8 yl = simd.VUSHLL yv, 7
    i16x8 ul = simd.VUSHLL uu, 7
    i16x8 vl = simd.VUSHLL vv, 7
    @WP_RGB8(yl, ul, vl, kyy, kvr, kug, kvg, kub, kr, kg, kb, r0, g0, b0)
    i16x8 yh = simd.VUSHLL2 yv, 7
    i16x8 uh = simd.VUSHLL2 uu, 7
    i16x8 vh = simd.VUSHLL2 vv, 7
    @WP_RGB8(yh, uh, vh, kyy, kvr, kug, kvg, kub, kr, kg, kb, r1, g1, b1)
    u8x16 rr = simd.VSQSHRUNP r0, r1, 6
    u8x16 gg = simd.VSQSHRUNP g0, g1, 6
    u8x16 bb = simd.VSQSHRUNP b0, b1, 6
    u8x16 rg0 = simd.VZIP1B rr, gg
    u8x16 rg1 = simd.VZIP2B rr, gg
    u8x16 ba0 = simd.VZIP1B bb, ka
    u8x16 ba1 = simd.VZIP2B bb, ka
    u8x16 px0 = simd.VZIP1H rg0, ba0
    u8x16 px1 = simd.VZIP2H rg0, ba0
    u8x16 px2 = simd.VZIP1H rg1, ba1
    u8x16 px3 = simd.VZIP2H rg1, ba1
    [pd] = VST px0
    [pd + 16] = VST px1
    [pd + 32] = VST px2
    [pd + 48] = VST px3
    pu1 = ADD pu1, 8
    pu2 = ADD pu2, 8
    pv1 = ADD pv1, 8
    pv2 = ADD pv2, 8
    py = ADD py, 16
    pd = ADD pd, 64
    j = ADD j, 1
    JMP step
done:
    RET
}

// ---- lossless: the predictor and colour transforms ----
//
// A predictor run is the pixels start..end (byte offsets) of one row under one mode. Modes that
// read only the row above (2, 3, 4, 8, 9 and 0) take four pixels a step; the others chain through
// the left pixel, one pixel a step in the low four lanes of a vector: avg2 is uhadd, the clamps are
// in i16 lanes then sqxtun, and select sums |top - top_left| and |left - top_left| with uaddlv.

#target arm64
fn wp_predict_run(int p, int start, int end, int width, int mode) {
    wp_predict_run_arm64(p as anyptr, start, end, width * 4, mode)
}

#target amd64, riscv64
fn wp_predict_run(int p, int start, int end, int width, int mode) {
    wp_predict_row(p, start, end, width, mode)
}

#target arm64
fn wp_color_run(int row, int width, int tf_row, int size_bits) {
    var n = width & ~3
    if n > 0 {
        wp_color_row_arm64(row as anyptr, n, tf_row as anyptr, size_bits)
    }
    if n < width {
        wp_color_pixels(row, n, width, tf_row, size_bits)
    }
}

#target amd64, riscv64
fn wp_color_run(int row, int width, int tf_row, int size_bits) {
    wp_color_pixels(row, 0, width, tf_row, size_bits)
}

// One pixel of a left-chained mode: `pred` from l, t (top), tr, tl, then l = in + pred stored.
#target arm64
macro WP_PRED_STEP(reg q, reg t, reg e, reg l, label again) -> quote {
    simd.VSTS $l, $q
    $q = ADD $q, 4
    $t = ADD $t, 4
    BULT $q, $e, $again
    RET
}

#target arm64
asm wp_predict_run_arm64(anyptr p, int start, int end, int up, int mode) {
    BGE start, end, done
    i64 m13 = 13
    BLT m13, mode, done
    anyptr q = ADD p, start
    anyptr e = ADD p, end
    anyptr t = SUB q, up
    anyptr ql = SUB q, 4
    u8x16 l = simd.VLDS ql
    anyptr e16 = SUB e, 16
    BEQ mode, 1, m1
    BEQ mode, 2, m2
    BEQ mode, 3, m3
    BEQ mode, 4, m4
    BEQ mode, 5, m5
    BEQ mode, 6, m6
    BEQ mode, 7, m7
    BEQ mode, 8, m8
    BEQ mode, 9, m9
    BEQ mode, 10, m10
    BEQ mode, 11, m11
    BEQ mode, 12, m12
    BEQ mode, 13, m13l
    // mode 0: alpha + 255
    u32 aff = 0xff000000
    u8x16 ka = simd.VDUP4S aff
m0v:
    BULT e16, q, m0s
    u8x16 a0 = VLD [q]
    a0 = VADD a0, ka
    [q] = VST a0
    q = ADD q, 16
    JMP m0v
m0s:
    BUGE q, e, done
    u8x16 s0 = simd.VLDS q
    s0 = VADD s0, ka
    simd.VSTS s0, q
    q = ADD q, 4
    JMP m0s
m1:
    u8x16 i1 = simd.VLDS q
    l = VADD i1, l
    @WP_PRED_STEP(q, t, e, l, m1)
m2:
    BULT e16, q, m2s
    u8x16 a2 = VLD [q]
    u8x16 b2 = VLD [t]
    a2 = VADD a2, b2
    [q] = VST a2
    q = ADD q, 16
    t = ADD t, 16
    JMP m2
m2s:
    BUGE q, e, done
    u8x16 s2 = simd.VLDS q
    u8x16 u2 = simd.VLDS t
    s2 = VADD s2, u2
    simd.VSTS s2, q
    q = ADD q, 4
    t = ADD t, 4
    JMP m2s
m3:
    BULT e16, q, m3s
    u8x16 a3 = VLD [q]
    u8x16 b3 = VLD [t + 4]
    a3 = VADD a3, b3
    [q] = VST a3
    q = ADD q, 16
    t = ADD t, 16
    JMP m3
m3s:
    BUGE q, e, done
    u8x16 s3 = simd.VLDS q
    anyptr r3 = ADD t, 4
    u8x16 u3 = simd.VLDS r3
    s3 = VADD s3, u3
    simd.VSTS s3, q
    q = ADD q, 4
    t = ADD t, 4
    JMP m3s
m4:
    BULT e16, q, m4s
    u8x16 a4 = VLD [q]
    anyptr tm4 = SUB t, 4
    u8x16 b4 = VLD [tm4]
    a4 = VADD a4, b4
    [q] = VST a4
    q = ADD q, 16
    t = ADD t, 16
    JMP m4
m4s:
    BUGE q, e, done
    u8x16 s4 = simd.VLDS q
    anyptr r4 = SUB t, 4
    u8x16 u4 = simd.VLDS r4
    s4 = VADD s4, u4
    simd.VSTS s4, q
    q = ADD q, 4
    t = ADD t, 4
    JMP m4s
m5:
    u8x16 i5 = simd.VLDS q
    u8x16 t5 = simd.VLDS t
    anyptr r5 = ADD t, 4
    u8x16 tr5 = simd.VLDS r5
    u8x16 h5 = simd.VUHADD l, tr5
    h5 = simd.VUHADD h5, t5
    l = VADD i5, h5
    @WP_PRED_STEP(q, t, e, l, m5)
m6:
    u8x16 i6 = simd.VLDS q
    anyptr r6 = SUB t, 4
    u8x16 tl6 = simd.VLDS r6
    u8x16 h6 = simd.VUHADD l, tl6
    l = VADD i6, h6
    @WP_PRED_STEP(q, t, e, l, m6)
m7:
    u8x16 i7 = simd.VLDS q
    u8x16 t7 = simd.VLDS t
    u8x16 h7 = simd.VUHADD l, t7
    l = VADD i7, h7
    @WP_PRED_STEP(q, t, e, l, m7)
m8:
    BULT e16, q, m8s
    u8x16 a8 = VLD [q]
    u8x16 b8 = VLD [t]
    anyptr tm8 = SUB t, 4
    u8x16 c8 = VLD [tm8]
    b8 = simd.VUHADD c8, b8
    a8 = VADD a8, b8
    [q] = VST a8
    q = ADD q, 16
    t = ADD t, 16
    JMP m8
m8s:
    BUGE q, e, done
    u8x16 s8 = simd.VLDS q
    u8x16 v8 = simd.VLDS t
    anyptr r8 = SUB t, 4
    u8x16 w8 = simd.VLDS r8
    v8 = simd.VUHADD w8, v8
    s8 = VADD s8, v8
    simd.VSTS s8, q
    q = ADD q, 4
    t = ADD t, 4
    JMP m8s
m9:
    BULT e16, q, m9s
    u8x16 a9 = VLD [q]
    u8x16 b9 = VLD [t]
    u8x16 c9 = VLD [t + 4]
    b9 = simd.VUHADD b9, c9
    a9 = VADD a9, b9
    [q] = VST a9
    q = ADD q, 16
    t = ADD t, 16
    JMP m9
m9s:
    BUGE q, e, done
    u8x16 s9 = simd.VLDS q
    u8x16 u9 = simd.VLDS t
    anyptr r9 = ADD t, 4
    u8x16 w9 = simd.VLDS r9
    u9 = simd.VUHADD u9, w9
    s9 = VADD s9, u9
    simd.VSTS s9, q
    q = ADD q, 4
    t = ADD t, 4
    JMP m9s
m10:
    u8x16 i10 = simd.VLDS q
    u8x16 t10 = simd.VLDS t
    anyptr r10 = ADD t, 4
    u8x16 tr10 = simd.VLDS r10
    anyptr k10 = SUB t, 4
    u8x16 tl10 = simd.VLDS k10
    u8x16 g10 = simd.VUHADD t10, tr10
    u8x16 h10 = simd.VUHADD l, tl10
    h10 = simd.VUHADD h10, g10
    l = VADD i10, h10
    @WP_PRED_STEP(q, t, e, l, m10)
m11:
    u8x16 i11 = simd.VLDS q
    u8x16 t11 = simd.VLDS t
    anyptr k11 = SUB t, 4
    u8x16 tl11 = simd.VLDS k11
    // choose the left pixel when sum |t - tl| < sum |l - tl|
    u8x16 dl = simd.VUABD t11, tl11
    u8x16 pl = simd.VUADDLV dl
    u8x16 dt = simd.VUABD l, tl11
    u8x16 pt = simd.VUADDLV dt
    u8x16 c11 = simd.VCMHI4H pt, pl
    u8x16 m11v = simd.VDUPB0 c11
    u8x16 sl = VAND l, m11v
    u8x16 st = simd.VBIC t11, m11v
    sl = VOR sl, st
    l = VADD i11, sl
    @WP_PRED_STEP(q, t, e, l, m11)
m12:
    u8x16 i12 = simd.VLDS q
    u8x16 t12 = simd.VLDS t
    anyptr k12 = SUB t, 4
    u8x16 tl12 = simd.VLDS k12
    i16x8 w12 = simd.VUADDL l, t12
    w12 = simd.VUSUBW w12, tl12
    u8x16 v12 = simd.VSQXTUNH w12
    l = VADD i12, v12
    @WP_PRED_STEP(q, t, e, l, m12)
m13l:
    u8x16 i13 = simd.VLDS q
    u8x16 t13 = simd.VLDS t
    anyptr k13 = SUB t, 4
    u8x16 tl13 = simd.VLDS k13
    // a = avg2(l, t), then a + (a - tl) / 2, the division truncating, clamped
    u8x16 a13 = simd.VUHADD l, t13
    i16x8 d13 = simd.VUSUBL a13, tl13
    i16x8 s13 = simd.VUSHR8H d13, 15
    d13 = VADD d13, s13
    d13 = simd.VSSHR8H d13, 1
    d13 = simd.VUADDW d13, a13
    u8x16 v13 = simd.VSQXTUNH d13
    l = VADD i13, v13
    @WP_PRED_STEP(q, t, e, l, m13l)
done:
    RET
}

// apply_color_transform on the first `n` pixels of a row (n a multiple of 4), four pixels a step:
// the four share a block, as blocks are at least four pixels wide. delta(t, c) = (t * c) >> 5 is
// sqdmulh(c << 8, t << 2); its low byte lands on red (or blue) and is added byte-wise.
#target arm64
asm wp_color_row_arm64(anyptr row, int n, anyptr tf_row, int size_bits) {
    u64 ilo = 0x05ff05ff01ff01ff
    u64 ihi = 0x0dff0dff09ff09ff
    u8x16 xlo = simd.VINSD0 ilo
    u8x16 xhi = simd.VINSD0 ihi
    u8x16 idx = simd.VZIP1D xlo, xhi
    u32 lowmask = 0x00ff00ff
    u8x16 km = simd.VDUP4S lowmask
    i64 x = 0
    anyptr px = MOV row
step:
    BGE x, n, done
    i64 b = SHR x, size_bits
    b = SHL b, 2
    anyptr tp = ADD tf_row, b
    i8 r2bs = LD [tp]
    i8 g2bs = LD [tp + 1]
    i8 g2rs = LD [tp + 2]
    i64 r2b = SEXT r2bs
    i64 g2b = SEXT g2bs
    i64 g2r = SEXT g2rs
    r2b = SHL r2b, 2
    g2b = SHL g2b, 2
    g2r = SHL g2r, 2
    r2b = AND r2b, 0xffff
    g2r = AND g2r, 0xffff
    g2b = SHL g2b, 16
    g2r = OR g2r, g2b
    u8x16 mrb = simd.VDUP4S g2r
    u8x16 mb2 = simd.VDUP4S r2b
    u8x16 v = VLD [px]
    u8x16 greens = simd.VTBL v, idx
    u8x16 d1 = simd.VSQDMULH8H greens, mrb
    d1 = VAND d1, km
    v = VADD v, d1
    u8x16 reds = simd.VSHL8H v, 8
    u8x16 d2 = simd.VSQDMULH8H reds, mb2
    d2 = simd.VSHL4S d2, 16
    d2 = VAND d2, km
    v = VADD v, d2
    [px] = VST v
    px = ADD px, 16
    x = ADD x, 4
    JMP step
done:
    RET
}
