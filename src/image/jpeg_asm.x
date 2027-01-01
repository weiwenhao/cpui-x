mod image

import cpui.src.simd

// The arm64 hot loops of the zune-jpeg port in nax x-mode asm: the IDCTs, color conversion, the up-samplers,
// gray to RGBA, the Huffman decoding of a baseline block and of a progressive AC refinement, and the
// dequantization of a progressive block. Each gives the bytes of the scalar code in
// jpeg_kernels.x and jpeg_mcu.x, which amd64 and riscv64 run. The Huffman decoders and all
// below them are written by scripts/gen/jpeg.py: the IDCT passes repeat, and so does refill in the decoders.

// ---------------------------------------------------------------------------
// color_convert/neon64.rs, worker.rs color_convert_ycbcr
// ---------------------------------------------------------------------------

// A row of `width` (>= 16) pixels: ycbcr_to_rgba_neon on each 16, then on the last 16 again from width - 16,
// as color_convert_ycbcr does. Each channel is (y * 16384 + 8191 + c * k) >> 14 by a widening multiply-add,
// saturated to 0..65535 then 0..255, which is the scalar clamp to 0..255.
#target arm64
asm jp_ycbcr_to_rgba_row(anyptr y, anyptr cb, anyptr cr, i64 width, anyptr out):i64 {
    i32 k128 = 128
    i16x8 v128 = simd.VDUP8H k128
    i32 krnd = 8191
    i32x4 vrnd = simd.VDUP4S krnd
    i32 ky = 16384
    i16x8 vy = simd.VDUP8H ky
    i32 kcr = 22970
    i16x8 vcr = simd.VDUP8H kcr
    i32 kcb = 29032
    i16x8 vcb = simd.VDUP8H kcb
    i32 kg1 = -11700
    i16x8 vg1 = simd.VDUP8H kg1
    i32 kg2 = -5638
    i16x8 vg2 = simd.VDUP8H kg2
    i32 kff = 255
    u8x16 vff = simd.VDUP16B kff
    i64 full = USHR width, 4
    full = SHL full, 4
    i64 i = 0
    i64 tail = 0
next:
    BLT i, full, body
    BNE tail, 0, done
    tail = 1
    i = SUB width, 16
body:
    anyptr py = LEA [y + i * 2]
    i16x8 y0 = VLD [py]
    i16x8 y1 = VLD [py + 16]
    anyptr pb = LEA [cb + i * 2]
    i16x8 b0 = VLD [pb]
    i16x8 b1 = VLD [pb + 16]
    anyptr pr = LEA [cr + i * 2]
    i16x8 r0 = VLD [pr]
    i16x8 r1 = VLD [pr + 16]
    b0 = VSUB b0, v128
    b1 = VSUB b1, v128
    r0 = VSUB r0, v128
    r1 = VSUB r1, v128
    i32x4 a0 = simd.VSMULLH y0, vy
    i32x4 a1 = simd.VSMULLH2 y0, vy
    i32x4 a2 = simd.VSMULLH y1, vy
    i32x4 a3 = simd.VSMULLH2 y1, vy
    a0 = VADD a0, vrnd
    a1 = VADD a1, vrnd
    a2 = VADD a2, vrnd
    a3 = VADD a3, vrnd
    // red
    i32x4 t0 = simd.VSMLALH a0, r0, vcr
    i32x4 t1 = simd.VSMLALH2 a1, r0, vcr
    i32x4 t2 = simd.VSMLALH a2, r1, vcr
    i32x4 t3 = simd.VSMLALH2 a3, r1, vcr
    u16x8 h0 = simd.VSQSHRUN t0, 14
    h0 = simd.VSQSHRUN2 h0, t1, 14
    u16x8 h1 = simd.VSQSHRUN t2, 14
    h1 = simd.VSQSHRUN2 h1, t3, 14
    u8x16 vr = simd.VUQXTN h0
    vr = simd.VUQXTN2 vr, h1
    // blue
    t0 = simd.VSMLALH a0, b0, vcb
    t1 = simd.VSMLALH2 a1, b0, vcb
    t2 = simd.VSMLALH a2, b1, vcb
    t3 = simd.VSMLALH2 a3, b1, vcb
    h0 = simd.VSQSHRUN t0, 14
    h0 = simd.VSQSHRUN2 h0, t1, 14
    h1 = simd.VSQSHRUN t2, 14
    h1 = simd.VSQSHRUN2 h1, t3, 14
    u8x16 vb = simd.VUQXTN h0
    vb = simd.VUQXTN2 vb, h1
    // green
    t0 = simd.VSMLALH a0, b0, vg2
    t1 = simd.VSMLALH2 a1, b0, vg2
    t2 = simd.VSMLALH a2, b1, vg2
    t3 = simd.VSMLALH2 a3, b1, vg2
    t0 = simd.VSMLALH t0, r0, vg1
    t1 = simd.VSMLALH2 t1, r0, vg1
    t2 = simd.VSMLALH t2, r1, vg1
    t3 = simd.VSMLALH2 t3, r1, vg1
    h0 = simd.VSQSHRUN t0, 14
    h0 = simd.VSQSHRUN2 h0, t1, 14
    h1 = simd.VSQSHRUN t2, 14
    h1 = simd.VSQSHRUN2 h1, t3, 14
    u8x16 vg = simd.VUQXTN h0
    vg = simd.VUQXTN2 vg, h1
    // r g b 255 interleaved
    u8x16 rg0 = simd.VZIP1B vr, vg
    u8x16 rg1 = simd.VZIP2B vr, vg
    u8x16 ba0 = simd.VZIP1B vb, vff
    u8x16 ba1 = simd.VZIP2B vb, vff
    u8x16 o0 = simd.VZIP1H rg0, ba0
    u8x16 o1 = simd.VZIP2H rg0, ba0
    u8x16 o2 = simd.VZIP1H rg1, ba1
    u8x16 o3 = simd.VZIP2H rg1, ba1
    anyptr po = LEA [out + i * 4]
    [po] = VST o0
    [po + 16] = VST o1
    [po + 32] = VST o2
    [po + 48] = VST o3
    i = ADD i, 16
    JMP next
done:
    RET i
}

// convert_luma_to_rgba of one row: each sample truncated to a byte in red, green and blue, alpha 255
#target arm64
asm jp_luma_row(anyptr y, i64 width, anyptr out):i64 {
    i32 kff = 255
    u8x16 vff = simd.VDUP16B kff
    i64 full = USHR width, 4
    full = SHL full, 4
    i64 i = 0
vec:
    BGE i, full, tail
    anyptr py = LEA [y + i * 2]
    i16x8 y0 = VLD [py]
    i16x8 y1 = VLD [py + 16]
    u8x16 v = simd.VXTN y0
    v = simd.VXTN2 v, y1
    u8x16 vv0 = simd.VZIP1B v, v
    u8x16 vv1 = simd.VZIP2B v, v
    u8x16 va0 = simd.VZIP1B v, vff
    u8x16 va1 = simd.VZIP2B v, vff
    u8x16 o0 = simd.VZIP1H vv0, va0
    u8x16 o1 = simd.VZIP2H vv0, va0
    u8x16 o2 = simd.VZIP1H vv1, va1
    u8x16 o3 = simd.VZIP2H vv1, va1
    anyptr po = LEA [out + i * 4]
    [po] = VST o0
    [po + 16] = VST o1
    [po + 32] = VST o2
    [po + 48] = VST o3
    i = ADD i, 16
    JMP vec
tail:
    BGE i, width, done
    u16 s = LD [y + i * 2]
    u32 c = UEXT s
    c = AND c, 255
    u32 px = MUL c, 0x010101
    px = OR px, 0xff000000
    [out + i * 4] = ST px
    i = ADD i, 1
    JMP tail
done:
    RET i
}

// ---------------------------------------------------------------------------
// upsampler/neon.rs
// ---------------------------------------------------------------------------

// upsample_horizontal_neon without its first and last two outputs: for len >= 10, the windows of 10 samples
// 8 apart, then the last 10, each giving 16 outputs: (3 * in[x + 1] + 2 + in[x]) >> 2 and the same with
// in[x + 2], in i16 lanes
#target arm64
asm jp_upsample_h_asm(anyptr input, i64 len, anyptr output):i64 {
    i32 k3 = 3
    i16x8 v3 = simd.VDUP8H k3
    i32 k2 = 2
    i16x8 v2 = simd.VDUP8H k2
    i64 lim = SUB len, 10
    i64 s = 0
    i64 last = 0
next:
    BLE s, lim, body
    BNE last, 0, done
    last = 1
    s = lim
body:
    anyptr p = LEA [input + s * 2]
    i16x8 prev = VLD [p]
    i16x8 curr = VLD [p + 2]
    i16x8 nxt = VLD [p + 4]
    curr = VMUL curr, v3
    curr = VADD curr, v2
    prev = VADD curr, prev
    nxt = VADD curr, nxt
    prev = simd.VSSHR8H prev, 2
    nxt = simd.VSSHR8H nxt, 2
    i16x8 lo = simd.VZIP1H prev, nxt
    i16x8 hi = simd.VZIP2H prev, nxt
    anyptr q = LEA [output + s * 4]
    [q + 4] = VST lo
    [q + 20] = VST hi
    s = ADD s, 8
    JMP next
done:
    RET s
}

// upsample_vertical_neon for len >= 16: (3 * in + 2 + near) >> 2 into the first len outputs and the same with
// far into the next len, 8 at a time, then the last 8 again
#target arm64
asm jp_upsample_v_asm(anyptr input, anyptr near, anyptr far, i64 len, anyptr output):i64 {
    i32 k3 = 3
    i16x8 v3 = simd.VDUP8H k3
    i32 k2 = 2
    i16x8 v2 = simd.VDUP8H k2
    anyptr bottom = LEA [output + len * 2]
    i64 lim = SUB len, 8
    i64 x = 0
    i64 last = 0
next:
    BLE x, lim, body
    BNE last, 0, done
    last = 1
    x = lim
body:
    i16x8 c = VLD [input + x * 2]
    i16x8 n = VLD [near + x * 2]
    i16x8 f = VLD [far + x * 2]
    c = VMUL c, v3
    c = VADD c, v2
    n = VADD c, n
    f = VADD c, f
    n = simd.VSSHR8H n, 2
    f = simd.VSSHR8H f, 2
    [output + x * 2] = VST n
    [bottom + x * 2] = VST f
    x = ADD x, 8
    JMP next
done:
    RET x
}

// ---------------------------------------------------------------------------
// Huffman decoding, progressive dequantization and IDCT (generated)
// ---------------------------------------------------------------------------

// decode_mcu_block after its first check: the DC (decode_dc), then the AC coefficients by the fast AC table
// or the lookup table, dequantized into `block` at jp_un_zigzag (`zz`). `resume` is pos * 4 + how to go on:
// 0 from the start of pos (0 the DC), 1 after a refill, 2 with `sym` the symbol decode_huff! gave, 3 with `sym`
// the DC difference. Returns the position after the last coefficient, or -1 - code for a step left to the
// nax code, code = payload * 4 + step: 0 refill at pos, 1 decode_huff! at pos, 2 get_bits and huff_extend of
// the DC size `payload`.
#target arm64
asm jp_decode_block_asm(anyptr bits, anyptr d, anyptr dct, anyptr act, anyptr c, anyptr block, anyptr zz, i64 resume, i64 sym_in):i64 {
    u64 ab = LD [bits + @offsetof(jp_bits_t, aligned_buffer)]
    u8 bl8 = LD [bits + @offsetof(jp_bits_t, bits_left)]
    i64 bl = UEXT bl8
    i64 mode = AND resume, 3
    i64 pos = USHR resume, 2
    i64 sym = MOV sym_in
    i64 entry = MOV sym_in
    BEQ mode, 0, start
    BEQ mode, 1, after_refill
    BEQ mode, 2, with_sym
    JMP dc_add
start:
    BNE pos, 0, ac_loop
    BLT bl, 32, dc_refill
dc_go:
    i64 look = USHR ab, 55
    i32 e1 = LD [dct + look * 4 + @offsetof(jp_huff_t, lookup)]
    entry = SEXT e1
    i64 cl = USHR entry, 9
    BGT cl, 9, huff_slow
    BGT cl, bl, huff_slow
    sym = AND entry, 511
    bl = SUB bl, cl
    ab = SHL ab, cl
dc_have:
    BEQ sym, 0, dc_add
    BGT sym, 15, dc_wide
    i64 d_neg = NEG sym
    ab = simd.ROR64 ab, d_neg
    i64 d_mask = 1
    d_mask = SHL d_mask, sym
    d_mask = SUB d_mask, 1
    i64 dx = AND ab, d_mask
    bl = SUB bl, sym
    bl = AND bl, 255
    i64 d_s1 = SUB sym, 1
    i64 d_half = 1
    d_half = SHL d_half, d_s1
    i64 d_sign = SUB dx, d_half
    d_sign = SSHR d_sign, 63
    i64 d_adj = -1
    d_adj = SHL d_adj, sym
    d_adj = ADD d_adj, 1
    d_adj = AND d_adj, d_sign
    dx = ADD dx, d_adj
    sym = MOV dx
dc_add:
    i32 pred = LD [c + @offsetof(jp_comp_t, dc_pred)]
    i32 sym32 = TRUNC sym
    pred = ADD pred, sym32
    [c + @offsetof(jp_comp_t, dc_pred)] = ST pred
    i32 q0 = LD [c + @offsetof(jp_comp_t, quantization_table)]
    i32 v0 = MUL pred, q0
    [block] = ST v0
    pos = ADD pos, 1
ac_loop:
    BGE pos, 64, done64
    BLT bl, 32, ac_refill
ac_go:
    look = USHR ab, 55
    i16 f16 = LD [act + look * 2 + @offsetof(jp_huff_t, ac_lookup)]
    i64 fac = SEXT f16
    BEQ fac, 0, ac_sym
    i64 run = USHR fac, 4
    run = AND run, 15
    pos = ADD pos, run
    i64 zp = MOV pos
    BLE zp, 63, ac_zz
    zp = 63
ac_zz:
    i64 tp = LD [zz + zp * 8]
    tp = AND tp, 63
    i32 q = LD [c + tp * 4 + @offsetof(jp_comp_t, quantization_table)]
    i64 val = SSHR fac, 8
    i32 v32 = TRUNC val
    i32 prod = MUL v32, q
    [block + tp * 4] = ST prod
    i64 n = AND fac, 15
    ab = SHL ab, n
    bl = SUB bl, n
    pos = ADD pos, 1
    BGE bl, 0, ac_loop
    bl = SUB bl, bl
    JMP ac_loop
ac_sym:
    i32 e2 = LD [act + look * 4 + @offsetof(jp_huff_t, lookup)]
    entry = SEXT e2
    cl = USHR entry, 9
    BGT cl, 9, huff_slow
    BGT cl, bl, huff_slow
    sym = AND entry, 511
    bl = SUB bl, cl
    ab = SHL ab, cl
ac_have:
    i64 r = USHR sym, 4
    i64 s = AND sym, 15
    BEQ s, 0, ac_zero
    pos = ADD pos, r
    i64 a_neg = NEG s
    ab = simd.ROR64 ab, a_neg
    i64 a_mask = 1
    a_mask = SHL a_mask, s
    a_mask = SUB a_mask, 1
    i64 ax = AND ab, a_mask
    bl = SUB bl, s
    bl = AND bl, 255
    i64 a_s1 = SUB s, 1
    i64 a_half = 1
    a_half = SHL a_half, a_s1
    i64 a_sign = SUB ax, a_half
    a_sign = SSHR a_sign, 63
    i64 a_adj = -1
    a_adj = SHL a_adj, s
    a_adj = ADD a_adj, 1
    a_adj = AND a_adj, a_sign
    ax = ADD ax, a_adj
    i64 pm = AND pos, 63
    tp = LD [zz + pm * 8]
    tp = AND tp, 63
    i32 q2 = LD [c + tp * 4 + @offsetof(jp_comp_t, quantization_table)]
    i32 x32 = TRUNC ax
    i32 prod2 = MUL x32, q2
    [block + tp * 4] = ST prod2
    pos = ADD pos, 1
    JMP ac_loop
ac_zero:
    BNE r, 15, done
    pos = ADD pos, 16
    JMP ac_loop
after_refill:
    BEQ pos, 0, dc_go
    JMP ac_go
with_sym:
    BEQ pos, 0, dc_have
    JMP ac_have
done64:
    pos = 64
done:
    u8 blw = TRUNC bl
    [bits + @offsetof(jp_bits_t, bits_left)] = ST blw
    [bits + @offsetof(jp_bits_t, aligned_buffer)] = ST ab
    RET pos
dc_refill:
    u8 hm = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BNE hm, 0, refill_slow
    u8 eo = LD [bits + @offsetof(jp_bits_t, seen_eoi)]
    BNE eo, 0, refill_slow
    i64 ov = LD [bits + @offsetof(jp_bits_t, overread_by)]
    BNE ov, 0, refill_slow
    i64 dpos = LD [d + @offsetof(jpeg_decoder_t, pos)]
    i64 dlen = LD [d + @offsetof(jpeg_decoder_t, len)]
    i64 room = SUB dlen, dpos
    BLT room, 4, refill_slow
    anyptr dp = LD [d + @offsetof(jpeg_decoder_t, data)]
    anyptr src = ADD dp, dpos
    u32 wd = simd.LDBE32 src
    u32 nv = NOT wd
    u32 hz = SUB nv, 0x01010101
    hz = AND hz, wd
    hz = AND hz, 0x80808080
    BNE hz, 0, refill_slow
    dpos = ADD dpos, 4
    [d + @offsetof(jpeg_decoder_t, pos)] = ST dpos
    u64 buf = LD [bits + @offsetof(jp_bits_t, buffer)]
    buf = SHL buf, 32
    u64 w64 = UEXT wd
    buf = OR buf, w64
    [bits + @offsetof(jp_bits_t, buffer)] = ST buf
    bl = ADD bl, 32
    i64 sh = NEG bl
    sh = ADD sh, 64
    ab = SHL buf, sh
    JMP dc_go
ac_refill:
    hm = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BNE hm, 0, refill_slow
    eo = LD [bits + @offsetof(jp_bits_t, seen_eoi)]
    BNE eo, 0, refill_slow
    ov = LD [bits + @offsetof(jp_bits_t, overread_by)]
    BNE ov, 0, refill_slow
    dpos = LD [d + @offsetof(jpeg_decoder_t, pos)]
    dlen = LD [d + @offsetof(jpeg_decoder_t, len)]
    room = SUB dlen, dpos
    BLT room, 4, refill_slow
    dp = LD [d + @offsetof(jpeg_decoder_t, data)]
    src = ADD dp, dpos
    wd = simd.LDBE32 src
    nv = NOT wd
    hz = SUB nv, 0x01010101
    hz = AND hz, wd
    hz = AND hz, 0x80808080
    BNE hz, 0, refill_slow
    dpos = ADD dpos, 4
    [d + @offsetof(jpeg_decoder_t, pos)] = ST dpos
    buf = LD [bits + @offsetof(jp_bits_t, buffer)]
    buf = SHL buf, 32
    w64 = UEXT wd
    buf = OR buf, w64
    [bits + @offsetof(jp_bits_t, buffer)] = ST buf
    bl = ADD bl, 32
    sh = NEG bl
    sh = ADD sh, 64
    ab = SHL buf, sh
    JMP ac_go
refill_slow:
    blw = TRUNC bl
    [bits + @offsetof(jp_bits_t, bits_left)] = ST blw
    [bits + @offsetof(jp_bits_t, aligned_buffer)] = ST ab
    i64 code = SHL pos, 2
    i64 ret = NOT code
    RET ret
huff_slow:
    blw = TRUNC bl
    [bits + @offsetof(jp_bits_t, bits_left)] = ST blw
    [bits + @offsetof(jp_bits_t, aligned_buffer)] = ST ab
    code = SHL pos, 2
    code = ADD code, 1
    ret = NOT code
    RET ret
dc_wide:
    blw = TRUNC bl
    [bits + @offsetof(jp_bits_t, bits_left)] = ST blw
    [bits + @offsetof(jp_bits_t, aligned_buffer)] = ST ab
    code = SHL sym, 2
    code = ADD code, 2
    ret = NOT code
    RET ret
}

// decode_mcu_ac_refine: the correction bits of the nonzero coefficients of `block` (64 i16) from spec_start to
// spec_end, the new ones, and the EOB run, whose test for a block with a nonzero AC is 16 bytes at a time.
// `st` is a jp_refine_t, which keeps k, r and the new coefficient across a step left to the nax code.
// `mode` is how to go on: 0 from the start, 1 to 4 after the refill at place 0 to 3 (the next symbol, a
// correction bit, the EOB run, the bit after one in the run), 5 with `sym` the symbol decode_huff! gave.
// Returns 1, or -1 - code for a step left to the nax code: 0 to 3 refill at place 0 to 3, 4 decode_huff!,
// 5 the error of a marker where a correction bit should be.
#target arm64
asm jp_ac_refine_asm(anyptr bits, anyptr d, anyptr t, anyptr block, anyptr zz, anyptr st, i64 mode, i64 sym_in):i64 {
    u64 ab = LD [bits + @offsetof(jp_bits_t, aligned_buffer)]
    u8 bl8 = LD [bits + @offsetof(jp_bits_t, bits_left)]
    i64 bl = UEXT bl8
    i16 bit16 = LD [bits + @offsetof(jp_bits_t, successive_low_mask)]
    i64 bit = SEXT bit16
    i64 se = LD [bits + @offsetof(jp_bits_t, spec_end)]
    i32 eob32 = LD [bits + @offsetof(jp_bits_t, eob_run)]
    i64 eob = SEXT eob32
    i64 k = LD [st + @offsetof(jp_refine_t, k)]
    i64 r = LD [st + @offsetof(jp_refine_t, r)]
    i64 sym = LD [st + @offsetof(jp_refine_t, sym)]
    i64 code = MOV mode
    BEQ mode, 0, start
    BEQ mode, 1, sym_go
    BEQ mode, 2, rb_back
    BEQ mode, 3, e_loop
    BEQ mode, 4, e_next
    sym = MOV sym_in
    JMP have
start:
    k = LD [bits + @offsetof(jp_bits_t, spec_start)]
    BNE eob, 0, eob_part
next_sym:
    BLT bl, 32, ra
sym_go:
    i64 look = USHR ab, 55
    i32 e1 = LD [t + look * 4 + @offsetof(jp_huff_t, lookup)]
    i64 entry = SEXT e1
    i64 cl = USHR entry, 9
    BGT cl, 9, huff_slow
    BGT cl, bl, huff_slow
    sym = AND entry, 511
    bl = SUB bl, cl
    ab = SHL ab, cl
have:
    r = USHR sym, 4
    sym = AND sym, 15
    BNE sym, 0, sign
    BEQ r, 15, advance
    // eob_run = (1 << r) + get_bits(r)
    i64 nr = NEG r
    ab = simd.ROR64 ab, nr
    i64 run = 1
    run = SHL run, r
    i64 rmask = SUB run, 1
    rmask = AND rmask, ab
    eob = ADD run, rmask
    bl = SUB bl, r
    bl = AND bl, 255
    JMP eob_part
sign:
    i64 top = USHR ab, 63
    ab = SHL ab, 1
    bl = SUB bl, 1
    BGE bl, 0, sign_dropped
    bl = ADD bl, 1
sign_dropped:
    sym = MOV bit
    BNE top, 0, advance
    sym = NEG bit
advance:
    BGT k, se, place
adv_loop:
    i64 km = AND k, 63
    i64 zi = LD [zz + km * 8]
    zi = AND zi, 63
    i16 c16 = LD [block + zi * 2]
    i64 coef = SEXT c16
    BEQ coef, 0, adv_zero
    BLT bl, 1, rb
adv_bit:
    top = USHR ab, 63
    ab = SHL ab, 1
    bl = SUB bl, 1
    BGE bl, 0, adv_dropped
    bl = ADD bl, 1
adv_dropped:
    BEQ top, 0, adv_next
    i64 cb = AND coef, bit
    BNE cb, 0, adv_next
    BGT coef, 0, adv_plus
    coef = SUB coef, bit
    JMP adv_store
adv_plus:
    coef = ADD coef, bit
adv_store:
    i16 cw = TRUNC coef
    [block + zi * 2] = ST cw
    JMP adv_next
adv_zero:
    r = SUB r, 1
    BLT r, 0, place
adv_next:
    BEQ k, se, place
    k = ADD k, 1
    JMP adv_loop
rb_back:
    // back from the refill of a correction bit: the coefficient again, then the marker check
    km = AND k, 63
    zi = LD [zz + km * 8]
    zi = AND zi, 63
    c16 = LD [block + zi * 2]
    coef = SEXT c16
    BGE bl, 1, adv_bit
    u8 mk = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BEQ mk, 0, adv_bit
    code = 5
    JMP ask
place:
    BEQ sym, 0, inc
    km = AND k, 63
    zi = LD [zz + km * 8]
    zi = AND zi, 63
    i16 sw = TRUNC sym
    [block + zi * 2] = ST sw
inc:
    k = ADD k, 1
    BLE k, se, next_sym
eob_part:
    BLE eob, 0, finish
    // block[1..] != [0; 63]
    i16x8 n0 = VLD [block + 2]
    i16x8 n1 = VLD [block + 16]
    i16x8 n2 = VLD [block + 32]
    i16x8 n3 = VLD [block + 48]
    i16x8 n4 = VLD [block + 64]
    i16x8 n5 = VLD [block + 80]
    i16x8 n6 = VLD [block + 96]
    i16x8 n7 = VLD [block + 112]
    n0 = VOR n0, n1
    n2 = VOR n2, n3
    n4 = VOR n4, n5
    n6 = VOR n6, n7
    n0 = VOR n0, n2
    n4 = VOR n4, n6
    n0 = VOR n0, n4
    i64 lo = simd.VGETD0 n0
    i64 hi = simd.VGETD1 n0
    lo = OR lo, hi
    BEQ lo, 0, dec
    BLT bl, 32, rc
e_loop:
    BGT k, se, dec
    km = AND k, 63
    zi = LD [zz + km * 8]
    zi = AND zi, 63
    c16 = LD [block + zi * 2]
    coef = SEXT c16
    BEQ coef, 0, e_after
    top = USHR ab, 63
    ab = SHL ab, 1
    bl = SUB bl, 1
    BGE bl, 0, e_dropped
    bl = ADD bl, 1
e_dropped:
    BEQ top, 0, e_after
    cb = AND coef, bit
    BNE cb, 0, e_after
    BGE coef, 0, e_plus
    coef = SUB coef, bit
    JMP e_store
e_plus:
    coef = ADD coef, bit
e_store:
    cw = TRUNC coef
    [block + zi * 2] = ST cw
e_after:
    BLT bl, 1, rd
e_next:
    k = ADD k, 1
    JMP e_loop
dec:
    eob = SUB eob, 1
finish:
    i32 eobw = TRUNC eob
    [bits + @offsetof(jp_bits_t, eob_run)] = ST eobw
    u8 blw = TRUNC bl
    [bits + @offsetof(jp_bits_t, bits_left)] = ST blw
    [bits + @offsetof(jp_bits_t, aligned_buffer)] = ST ab
    i64 okret = 1
    RET okret
huff_slow:
    code = 4
    JMP ask
ra:
    u8 hm = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BNE hm, 0, ra_slow
    u8 eo = LD [bits + @offsetof(jp_bits_t, seen_eoi)]
    BNE eo, 0, ra_slow
    i64 ov = LD [bits + @offsetof(jp_bits_t, overread_by)]
    BNE ov, 0, ra_slow
    i64 dpos = LD [d + @offsetof(jpeg_decoder_t, pos)]
    i64 dlen = LD [d + @offsetof(jpeg_decoder_t, len)]
    i64 room = SUB dlen, dpos
    BLT room, 4, ra_slow
    anyptr dp = LD [d + @offsetof(jpeg_decoder_t, data)]
    anyptr src = ADD dp, dpos
    u32 wd = simd.LDBE32 src
    u32 nv = NOT wd
    u32 hz = SUB nv, 0x01010101
    hz = AND hz, wd
    hz = AND hz, 0x80808080
    BNE hz, 0, ra_slow
    dpos = ADD dpos, 4
    [d + @offsetof(jpeg_decoder_t, pos)] = ST dpos
    u64 buf = LD [bits + @offsetof(jp_bits_t, buffer)]
    buf = SHL buf, 32
    u64 w64 = UEXT wd
    buf = OR buf, w64
    [bits + @offsetof(jp_bits_t, buffer)] = ST buf
    bl = ADD bl, 32
    i64 sh = NEG bl
    sh = ADD sh, 64
    ab = SHL buf, sh
    JMP sym_go
rb:
    hm = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BNE hm, 0, rb_slow
    eo = LD [bits + @offsetof(jp_bits_t, seen_eoi)]
    BNE eo, 0, rb_slow
    ov = LD [bits + @offsetof(jp_bits_t, overread_by)]
    BNE ov, 0, rb_slow
    dpos = LD [d + @offsetof(jpeg_decoder_t, pos)]
    dlen = LD [d + @offsetof(jpeg_decoder_t, len)]
    room = SUB dlen, dpos
    BLT room, 4, rb_slow
    dp = LD [d + @offsetof(jpeg_decoder_t, data)]
    src = ADD dp, dpos
    wd = simd.LDBE32 src
    nv = NOT wd
    hz = SUB nv, 0x01010101
    hz = AND hz, wd
    hz = AND hz, 0x80808080
    BNE hz, 0, rb_slow
    dpos = ADD dpos, 4
    [d + @offsetof(jpeg_decoder_t, pos)] = ST dpos
    buf = LD [bits + @offsetof(jp_bits_t, buffer)]
    buf = SHL buf, 32
    w64 = UEXT wd
    buf = OR buf, w64
    [bits + @offsetof(jp_bits_t, buffer)] = ST buf
    bl = ADD bl, 32
    sh = NEG bl
    sh = ADD sh, 64
    ab = SHL buf, sh
    JMP rb_back
rc:
    hm = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BNE hm, 0, rc_slow
    eo = LD [bits + @offsetof(jp_bits_t, seen_eoi)]
    BNE eo, 0, rc_slow
    ov = LD [bits + @offsetof(jp_bits_t, overread_by)]
    BNE ov, 0, rc_slow
    dpos = LD [d + @offsetof(jpeg_decoder_t, pos)]
    dlen = LD [d + @offsetof(jpeg_decoder_t, len)]
    room = SUB dlen, dpos
    BLT room, 4, rc_slow
    dp = LD [d + @offsetof(jpeg_decoder_t, data)]
    src = ADD dp, dpos
    wd = simd.LDBE32 src
    nv = NOT wd
    hz = SUB nv, 0x01010101
    hz = AND hz, wd
    hz = AND hz, 0x80808080
    BNE hz, 0, rc_slow
    dpos = ADD dpos, 4
    [d + @offsetof(jpeg_decoder_t, pos)] = ST dpos
    buf = LD [bits + @offsetof(jp_bits_t, buffer)]
    buf = SHL buf, 32
    w64 = UEXT wd
    buf = OR buf, w64
    [bits + @offsetof(jp_bits_t, buffer)] = ST buf
    bl = ADD bl, 32
    sh = NEG bl
    sh = ADD sh, 64
    ab = SHL buf, sh
    JMP e_loop
rd:
    hm = LD [bits + @offsetof(jp_bits_t, has_marker)]
    BNE hm, 0, rd_slow
    eo = LD [bits + @offsetof(jp_bits_t, seen_eoi)]
    BNE eo, 0, rd_slow
    ov = LD [bits + @offsetof(jp_bits_t, overread_by)]
    BNE ov, 0, rd_slow
    dpos = LD [d + @offsetof(jpeg_decoder_t, pos)]
    dlen = LD [d + @offsetof(jpeg_decoder_t, len)]
    room = SUB dlen, dpos
    BLT room, 4, rd_slow
    dp = LD [d + @offsetof(jpeg_decoder_t, data)]
    src = ADD dp, dpos
    wd = simd.LDBE32 src
    nv = NOT wd
    hz = SUB nv, 0x01010101
    hz = AND hz, wd
    hz = AND hz, 0x80808080
    BNE hz, 0, rd_slow
    dpos = ADD dpos, 4
    [d + @offsetof(jpeg_decoder_t, pos)] = ST dpos
    buf = LD [bits + @offsetof(jp_bits_t, buffer)]
    buf = SHL buf, 32
    w64 = UEXT wd
    buf = OR buf, w64
    [bits + @offsetof(jp_bits_t, buffer)] = ST buf
    bl = ADD bl, 32
    sh = NEG bl
    sh = ADD sh, 64
    ab = SHL buf, sh
    JMP e_next
ra_slow:
    code = 0
    JMP ask
rb_slow:
    code = 1
    JMP ask
rc_slow:
    code = 2
    JMP ask
rd_slow:
    code = 3
ask:
    eobw = TRUNC eob
    [bits + @offsetof(jp_bits_t, eob_run)] = ST eobw
    [st + @offsetof(jp_refine_t, k)] = ST k
    [st + @offsetof(jp_refine_t, r)] = ST r
    [st + @offsetof(jp_refine_t, sym)] = ST sym
    blw = TRUNC bl
    [bits + @offsetof(jp_bits_t, bits_left)] = ST blw
    [bits + @offsetof(jp_bits_t, aligned_buffer)] = ST ab
    i64 ret = NOT code
    RET ret
}

// finish_progressive_decoding's dequantization of a block: 64 i16 coefficients times the quantization table
// (64 i32) into 64 i32
#target arm64
asm jp_dequant_asm(anyptr src, anyptr qt, anyptr dst):i64 {
    i16x8 s0 = VLD [src + 0]
    i32x4 l0 = simd.VSXTLH s0
    i32x4 h0 = simd.VSXTLH2 s0
    i32x4 q0 = VLD [qt + 0]
    i32x4 p0 = VLD [qt + 16]
    l0 = VMUL l0, q0
    h0 = VMUL h0, p0
    [dst + 0] = VST l0
    [dst + 16] = VST h0
    i16x8 s1 = VLD [src + 16]
    i32x4 l1 = simd.VSXTLH s1
    i32x4 h1 = simd.VSXTLH2 s1
    i32x4 q1 = VLD [qt + 32]
    i32x4 p1 = VLD [qt + 48]
    l1 = VMUL l1, q1
    h1 = VMUL h1, p1
    [dst + 32] = VST l1
    [dst + 48] = VST h1
    i16x8 s2 = VLD [src + 32]
    i32x4 l2 = simd.VSXTLH s2
    i32x4 h2 = simd.VSXTLH2 s2
    i32x4 q2 = VLD [qt + 64]
    i32x4 p2 = VLD [qt + 80]
    l2 = VMUL l2, q2
    h2 = VMUL h2, p2
    [dst + 64] = VST l2
    [dst + 80] = VST h2
    i16x8 s3 = VLD [src + 48]
    i32x4 l3 = simd.VSXTLH s3
    i32x4 h3 = simd.VSXTLH2 s3
    i32x4 q3 = VLD [qt + 96]
    i32x4 p3 = VLD [qt + 112]
    l3 = VMUL l3, q3
    h3 = VMUL h3, p3
    [dst + 96] = VST l3
    [dst + 112] = VST h3
    i16x8 s4 = VLD [src + 64]
    i32x4 l4 = simd.VSXTLH s4
    i32x4 h4 = simd.VSXTLH2 s4
    i32x4 q4 = VLD [qt + 128]
    i32x4 p4 = VLD [qt + 144]
    l4 = VMUL l4, q4
    h4 = VMUL h4, p4
    [dst + 128] = VST l4
    [dst + 144] = VST h4
    i16x8 s5 = VLD [src + 80]
    i32x4 l5 = simd.VSXTLH s5
    i32x4 h5 = simd.VSXTLH2 s5
    i32x4 q5 = VLD [qt + 160]
    i32x4 p5 = VLD [qt + 176]
    l5 = VMUL l5, q5
    h5 = VMUL h5, p5
    [dst + 160] = VST l5
    [dst + 176] = VST h5
    i16x8 s6 = VLD [src + 96]
    i32x4 l6 = simd.VSXTLH s6
    i32x4 h6 = simd.VSXTLH2 s6
    i32x4 q6 = VLD [qt + 192]
    i32x4 p6 = VLD [qt + 208]
    l6 = VMUL l6, q6
    h6 = VMUL h6, p6
    [dst + 192] = VST l6
    [dst + 208] = VST h6
    i16x8 s7 = VLD [src + 112]
    i32x4 l7 = simd.VSXTLH s7
    i32x4 h7 = simd.VSXTLH2 s7
    i32x4 q7 = VLD [qt + 224]
    i32x4 p7 = VLD [qt + 240]
    l7 = VMUL l7, q7
    h7 = VMUL h7, p7
    [dst + 224] = VST l7
    [dst + 240] = VST h7
    RET 0
}

// idct_int_1x1: (in[0] + 4 + 1024) >> 3 clamped to 0..255, in all 64 places; a row past the end of `out`
// is not written
#target arm64
asm jp_idct_1x1_asm(anyptr inp, anyptr out, i64 out_len, i64 stride):i64 {
    i32 dc = LD [inp]
    dc = ADD dc, 1028
    dc = SSHR dc, 3
    i64 dcx = SEXT dc
    BGE dcx, 0, one_pos
    dcx = 0
one_pos:
    BLE dcx, 255, one_ok
    dcx = 255
one_ok:
    i16x8 dv = simd.VDUP8H dcx
    i64 one_st_lim = SUB out_len, 8
    i64 one_st_at = 0
    BGT one_st_at, one_st_lim, one_st0
    [out + one_st_at * 2] = VST dv
one_st0:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st1
    [out + one_st_at * 2] = VST dv
one_st1:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st2
    [out + one_st_at * 2] = VST dv
one_st2:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st3
    [out + one_st_at * 2] = VST dv
one_st3:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st4
    [out + one_st_at * 2] = VST dv
one_st4:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st5
    [out + one_st_at * 2] = VST dv
one_st5:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st6
    [out + one_st_at * 2] = VST dv
one_st6:
    one_st_at = ADD one_st_at, stride
    BGT one_st_at, one_st_lim, one_st7
    [out + one_st_at * 2] = VST dv
one_st7:
    RET 0
}

// idct_neon: a block whose AC are all zero takes the 1x1 path; else the columns pass (bias 512, >> 10), a
// transpose, the rows pass (bias SCALE_BITS) and >> 17, clamped to 0..255 and stored row by row. `k` is
// jp_idct_k. `inp` is not written.
#target arm64
asm jp_idct_full_asm(anyptr inp, anyptr out, i64 out_len, i64 stride, anyptr k):i64 {
    i32x4 r0a = VLD [inp + 0]
    i32x4 r0b = VLD [inp + 16]
    i32x4 r1a = VLD [inp + 32]
    i32x4 r1b = VLD [inp + 48]
    i32x4 r2a = VLD [inp + 64]
    i32x4 r2b = VLD [inp + 80]
    i32x4 r3a = VLD [inp + 96]
    i32x4 r3b = VLD [inp + 112]
    i32x4 r4a = VLD [inp + 128]
    i32x4 r4b = VLD [inp + 144]
    i32x4 r5a = VLD [inp + 160]
    i32x4 r5b = VLD [inp + 176]
    i32x4 r6a = VLD [inp + 192]
    i32x4 r6b = VLD [inp + 208]
    i32x4 r7a = VLD [inp + 224]
    i32x4 r7b = VLD [inp + 240]
    i32x4 e0 = VLD [inp + 4]
    i32x4 e1 = VLD [inp + 20]
    i32x4 nz = VOR e0, e1
    nz = VOR nz, r1a
    nz = VOR nz, r1b
    nz = VOR nz, r2a
    nz = VOR nz, r2b
    nz = VOR nz, r3a
    nz = VOR nz, r3b
    nz = VOR nz, r4a
    nz = VOR nz, r4b
    nz = VOR nz, r5a
    nz = VOR nz, r5b
    nz = VOR nz, r6a
    nz = VOR nz, r6b
    nz = VOR nz, r7a
    nz = VOR nz, r7b
    i64 lo = simd.VGETD0 nz
    i64 hi = simd.VGETD1 nz
    lo = OR lo, hi
    BEQ lo, 0, dc_only
    i32x4 k0 = VLD [k]
    i32x4 k1 = VLD [k + 16]
    i32x4 k2 = VLD [k + 32]
    i32 b1 = 512
    i32x4 vb1 = simd.VDUP4S b1
    i32x4 pa_p1 = VADD r2a, r6a
    pa_p1 = simd.VMUL4SE pa_p1, k0, 0
    i32x4 pa_t2 = simd.VMUL4SE r6a, k0, 1
    pa_t2 = VADD pa_p1, pa_t2
    i32x4 pa_t3 = simd.VMUL4SE r2a, k0, 2
    pa_t3 = VADD pa_p1, pa_t3
    i32x4 pa_t0 = VADD r0a, r4a
    pa_t0 = simd.VSHL4S pa_t0, 12
    pa_t0 = VADD pa_t0, vb1
    i32x4 pa_t1 = VSUB r0a, r4a
    pa_t1 = simd.VSHL4S pa_t1, 12
    pa_t1 = VADD pa_t1, vb1
    i32x4 pa_x0 = VADD pa_t0, pa_t3
    i32x4 pa_x3 = VSUB pa_t0, pa_t3
    i32x4 pa_x1 = VADD pa_t1, pa_t2
    i32x4 pa_x2 = VSUB pa_t1, pa_t2
    i32x4 pa_q3 = VADD r7a, r3a
    i32x4 pa_q4 = VADD r5a, r1a
    i32x4 pa_q1 = VADD r7a, r1a
    i32x4 pa_q2 = VADD r5a, r3a
    i32x4 pa_p5 = VADD pa_q3, pa_q4
    pa_p5 = simd.VMUL4SE pa_p5, k0, 3
    i32x4 pa_u0 = simd.VMUL4SE r7a, k1, 0
    i32x4 pa_u1 = simd.VMUL4SE r5a, k1, 1
    i32x4 pa_u2 = simd.VMUL4SE r3a, k1, 2
    i32x4 pa_u3 = simd.VMUL4SE r1a, k1, 3
    pa_q1 = simd.VMUL4SE pa_q1, k2, 0
    pa_q1 = VADD pa_p5, pa_q1
    pa_q2 = simd.VMUL4SE pa_q2, k2, 1
    pa_q2 = VADD pa_p5, pa_q2
    pa_q3 = simd.VMUL4SE pa_q3, k2, 2
    pa_q4 = simd.VMUL4SE pa_q4, k2, 3
    i32x4 pa_s = VADD pa_q1, pa_q4
    pa_u3 = VADD pa_u3, pa_s
    pa_s = VADD pa_q2, pa_q3
    pa_u2 = VADD pa_u2, pa_s
    pa_s = VADD pa_q2, pa_q4
    pa_u1 = VADD pa_u1, pa_s
    pa_s = VADD pa_q1, pa_q3
    pa_u0 = VADD pa_u0, pa_s
    r0a = VADD pa_x0, pa_u3
    r7a = VSUB pa_x0, pa_u3
    r1a = VADD pa_x1, pa_u2
    r6a = VSUB pa_x1, pa_u2
    r2a = VADD pa_x2, pa_u1
    r5a = VSUB pa_x2, pa_u1
    r3a = VADD pa_x3, pa_u0
    r4a = VSUB pa_x3, pa_u0
    r0a = simd.VSSHR4S r0a, 10
    r1a = simd.VSSHR4S r1a, 10
    r2a = simd.VSSHR4S r2a, 10
    r3a = simd.VSSHR4S r3a, 10
    r4a = simd.VSSHR4S r4a, 10
    r5a = simd.VSSHR4S r5a, 10
    r6a = simd.VSSHR4S r6a, 10
    r7a = simd.VSSHR4S r7a, 10
    i32x4 pb_p1 = VADD r2b, r6b
    pb_p1 = simd.VMUL4SE pb_p1, k0, 0
    i32x4 pb_t2 = simd.VMUL4SE r6b, k0, 1
    pb_t2 = VADD pb_p1, pb_t2
    i32x4 pb_t3 = simd.VMUL4SE r2b, k0, 2
    pb_t3 = VADD pb_p1, pb_t3
    i32x4 pb_t0 = VADD r0b, r4b
    pb_t0 = simd.VSHL4S pb_t0, 12
    pb_t0 = VADD pb_t0, vb1
    i32x4 pb_t1 = VSUB r0b, r4b
    pb_t1 = simd.VSHL4S pb_t1, 12
    pb_t1 = VADD pb_t1, vb1
    i32x4 pb_x0 = VADD pb_t0, pb_t3
    i32x4 pb_x3 = VSUB pb_t0, pb_t3
    i32x4 pb_x1 = VADD pb_t1, pb_t2
    i32x4 pb_x2 = VSUB pb_t1, pb_t2
    i32x4 pb_q3 = VADD r7b, r3b
    i32x4 pb_q4 = VADD r5b, r1b
    i32x4 pb_q1 = VADD r7b, r1b
    i32x4 pb_q2 = VADD r5b, r3b
    i32x4 pb_p5 = VADD pb_q3, pb_q4
    pb_p5 = simd.VMUL4SE pb_p5, k0, 3
    i32x4 pb_u0 = simd.VMUL4SE r7b, k1, 0
    i32x4 pb_u1 = simd.VMUL4SE r5b, k1, 1
    i32x4 pb_u2 = simd.VMUL4SE r3b, k1, 2
    i32x4 pb_u3 = simd.VMUL4SE r1b, k1, 3
    pb_q1 = simd.VMUL4SE pb_q1, k2, 0
    pb_q1 = VADD pb_p5, pb_q1
    pb_q2 = simd.VMUL4SE pb_q2, k2, 1
    pb_q2 = VADD pb_p5, pb_q2
    pb_q3 = simd.VMUL4SE pb_q3, k2, 2
    pb_q4 = simd.VMUL4SE pb_q4, k2, 3
    i32x4 pb_s = VADD pb_q1, pb_q4
    pb_u3 = VADD pb_u3, pb_s
    pb_s = VADD pb_q2, pb_q3
    pb_u2 = VADD pb_u2, pb_s
    pb_s = VADD pb_q2, pb_q4
    pb_u1 = VADD pb_u1, pb_s
    pb_s = VADD pb_q1, pb_q3
    pb_u0 = VADD pb_u0, pb_s
    r0b = VADD pb_x0, pb_u3
    r7b = VSUB pb_x0, pb_u3
    r1b = VADD pb_x1, pb_u2
    r6b = VSUB pb_x1, pb_u2
    r2b = VADD pb_x2, pb_u1
    r5b = VSUB pb_x2, pb_u1
    r3b = VADD pb_x3, pb_u0
    r4b = VSUB pb_x3, pb_u0
    r0b = simd.VSSHR4S r0b, 10
    r1b = simd.VSSHR4S r1b, 10
    r2b = simd.VSSHR4S r2b, 10
    r3b = simd.VSSHR4S r3b, 10
    r4b = simd.VSSHR4S r4b, 10
    r5b = simd.VSSHR4S r5b, 10
    r6b = simd.VSSHR4S r6b, 10
    r7b = simd.VSSHR4S r7b, 10
    i32x4 ta0 = simd.VTRN1S r0a, r1a
    i32x4 ta1 = simd.VTRN2S r0a, r1a
    i32x4 ta2 = simd.VTRN1S r2a, r3a
    i32x4 ta3 = simd.VTRN2S r2a, r3a
    i32x4 s0a = simd.VTRN1D ta0, ta2
    i32x4 s1a = simd.VTRN1D ta1, ta3
    i32x4 s2a = simd.VTRN2D ta0, ta2
    i32x4 s3a = simd.VTRN2D ta1, ta3
    i32x4 tb0 = simd.VTRN1S r4a, r5a
    i32x4 tb1 = simd.VTRN2S r4a, r5a
    i32x4 tb2 = simd.VTRN1S r6a, r7a
    i32x4 tb3 = simd.VTRN2S r6a, r7a
    i32x4 s0b = simd.VTRN1D tb0, tb2
    i32x4 s1b = simd.VTRN1D tb1, tb3
    i32x4 s2b = simd.VTRN2D tb0, tb2
    i32x4 s3b = simd.VTRN2D tb1, tb3
    i32x4 tc0 = simd.VTRN1S r0b, r1b
    i32x4 tc1 = simd.VTRN2S r0b, r1b
    i32x4 tc2 = simd.VTRN1S r2b, r3b
    i32x4 tc3 = simd.VTRN2S r2b, r3b
    i32x4 s4a = simd.VTRN1D tc0, tc2
    i32x4 s5a = simd.VTRN1D tc1, tc3
    i32x4 s6a = simd.VTRN2D tc0, tc2
    i32x4 s7a = simd.VTRN2D tc1, tc3
    i32x4 td0 = simd.VTRN1S r4b, r5b
    i32x4 td1 = simd.VTRN2S r4b, r5b
    i32x4 td2 = simd.VTRN1S r6b, r7b
    i32x4 td3 = simd.VTRN2S r6b, r7b
    i32x4 s4b = simd.VTRN1D td0, td2
    i32x4 s5b = simd.VTRN1D td1, td3
    i32x4 s6b = simd.VTRN2D td0, td2
    i32x4 s7b = simd.VTRN2D td1, td3
    i32 b2 = 16843264
    i32x4 vb2 = simd.VDUP4S b2
    i32x4 qa_p1 = VADD s2a, s6a
    qa_p1 = simd.VMUL4SE qa_p1, k0, 0
    i32x4 qa_t2 = simd.VMUL4SE s6a, k0, 1
    qa_t2 = VADD qa_p1, qa_t2
    i32x4 qa_t3 = simd.VMUL4SE s2a, k0, 2
    qa_t3 = VADD qa_p1, qa_t3
    i32x4 qa_t0 = VADD s0a, s4a
    qa_t0 = simd.VSHL4S qa_t0, 12
    qa_t0 = VADD qa_t0, vb2
    i32x4 qa_t1 = VSUB s0a, s4a
    qa_t1 = simd.VSHL4S qa_t1, 12
    qa_t1 = VADD qa_t1, vb2
    i32x4 qa_x0 = VADD qa_t0, qa_t3
    i32x4 qa_x3 = VSUB qa_t0, qa_t3
    i32x4 qa_x1 = VADD qa_t1, qa_t2
    i32x4 qa_x2 = VSUB qa_t1, qa_t2
    i32x4 qa_q3 = VADD s7a, s3a
    i32x4 qa_q4 = VADD s5a, s1a
    i32x4 qa_q1 = VADD s7a, s1a
    i32x4 qa_q2 = VADD s5a, s3a
    i32x4 qa_p5 = VADD qa_q3, qa_q4
    qa_p5 = simd.VMUL4SE qa_p5, k0, 3
    i32x4 qa_u0 = simd.VMUL4SE s7a, k1, 0
    i32x4 qa_u1 = simd.VMUL4SE s5a, k1, 1
    i32x4 qa_u2 = simd.VMUL4SE s3a, k1, 2
    i32x4 qa_u3 = simd.VMUL4SE s1a, k1, 3
    qa_q1 = simd.VMUL4SE qa_q1, k2, 0
    qa_q1 = VADD qa_p5, qa_q1
    qa_q2 = simd.VMUL4SE qa_q2, k2, 1
    qa_q2 = VADD qa_p5, qa_q2
    qa_q3 = simd.VMUL4SE qa_q3, k2, 2
    qa_q4 = simd.VMUL4SE qa_q4, k2, 3
    i32x4 qa_s = VADD qa_q1, qa_q4
    qa_u3 = VADD qa_u3, qa_s
    qa_s = VADD qa_q2, qa_q3
    qa_u2 = VADD qa_u2, qa_s
    qa_s = VADD qa_q2, qa_q4
    qa_u1 = VADD qa_u1, qa_s
    qa_s = VADD qa_q1, qa_q3
    qa_u0 = VADD qa_u0, qa_s
    s0a = VADD qa_x0, qa_u3
    s7a = VSUB qa_x0, qa_u3
    s1a = VADD qa_x1, qa_u2
    s6a = VSUB qa_x1, qa_u2
    s2a = VADD qa_x2, qa_u1
    s5a = VSUB qa_x2, qa_u1
    s3a = VADD qa_x3, qa_u0
    s4a = VSUB qa_x3, qa_u0
    i32x4 qb_p1 = VADD s2b, s6b
    qb_p1 = simd.VMUL4SE qb_p1, k0, 0
    i32x4 qb_t2 = simd.VMUL4SE s6b, k0, 1
    qb_t2 = VADD qb_p1, qb_t2
    i32x4 qb_t3 = simd.VMUL4SE s2b, k0, 2
    qb_t3 = VADD qb_p1, qb_t3
    i32x4 qb_t0 = VADD s0b, s4b
    qb_t0 = simd.VSHL4S qb_t0, 12
    qb_t0 = VADD qb_t0, vb2
    i32x4 qb_t1 = VSUB s0b, s4b
    qb_t1 = simd.VSHL4S qb_t1, 12
    qb_t1 = VADD qb_t1, vb2
    i32x4 qb_x0 = VADD qb_t0, qb_t3
    i32x4 qb_x3 = VSUB qb_t0, qb_t3
    i32x4 qb_x1 = VADD qb_t1, qb_t2
    i32x4 qb_x2 = VSUB qb_t1, qb_t2
    i32x4 qb_q3 = VADD s7b, s3b
    i32x4 qb_q4 = VADD s5b, s1b
    i32x4 qb_q1 = VADD s7b, s1b
    i32x4 qb_q2 = VADD s5b, s3b
    i32x4 qb_p5 = VADD qb_q3, qb_q4
    qb_p5 = simd.VMUL4SE qb_p5, k0, 3
    i32x4 qb_u0 = simd.VMUL4SE s7b, k1, 0
    i32x4 qb_u1 = simd.VMUL4SE s5b, k1, 1
    i32x4 qb_u2 = simd.VMUL4SE s3b, k1, 2
    i32x4 qb_u3 = simd.VMUL4SE s1b, k1, 3
    qb_q1 = simd.VMUL4SE qb_q1, k2, 0
    qb_q1 = VADD qb_p5, qb_q1
    qb_q2 = simd.VMUL4SE qb_q2, k2, 1
    qb_q2 = VADD qb_p5, qb_q2
    qb_q3 = simd.VMUL4SE qb_q3, k2, 2
    qb_q4 = simd.VMUL4SE qb_q4, k2, 3
    i32x4 qb_s = VADD qb_q1, qb_q4
    qb_u3 = VADD qb_u3, qb_s
    qb_s = VADD qb_q2, qb_q3
    qb_u2 = VADD qb_u2, qb_s
    qb_s = VADD qb_q2, qb_q4
    qb_u1 = VADD qb_u1, qb_s
    qb_s = VADD qb_q1, qb_q3
    qb_u0 = VADD qb_u0, qb_s
    s0b = VADD qb_x0, qb_u3
    s7b = VSUB qb_x0, qb_u3
    s1b = VADD qb_x1, qb_u2
    s6b = VSUB qb_x1, qb_u2
    s2b = VADD qb_x2, qb_u1
    s5b = VSUB qb_x2, qb_u1
    s3b = VADD qb_x3, qb_u0
    s4b = VSUB qb_x3, qb_u0
    i32 k255 = 255
    i16x8 v255 = simd.VDUP8H k255
    s0a = simd.VSSHR4S s0a, 17
    s0b = simd.VSSHR4S s0b, 17
    i16x8 n0 = simd.VSQXTUNS s0a
    n0 = simd.VSQXTUNS2 n0, s0b
    n0 = simd.VUMIN8H n0, v255
    s1a = simd.VSSHR4S s1a, 17
    s1b = simd.VSSHR4S s1b, 17
    i16x8 n1 = simd.VSQXTUNS s1a
    n1 = simd.VSQXTUNS2 n1, s1b
    n1 = simd.VUMIN8H n1, v255
    s2a = simd.VSSHR4S s2a, 17
    s2b = simd.VSSHR4S s2b, 17
    i16x8 n2 = simd.VSQXTUNS s2a
    n2 = simd.VSQXTUNS2 n2, s2b
    n2 = simd.VUMIN8H n2, v255
    s3a = simd.VSSHR4S s3a, 17
    s3b = simd.VSSHR4S s3b, 17
    i16x8 n3 = simd.VSQXTUNS s3a
    n3 = simd.VSQXTUNS2 n3, s3b
    n3 = simd.VUMIN8H n3, v255
    s4a = simd.VSSHR4S s4a, 17
    s4b = simd.VSSHR4S s4b, 17
    i16x8 n4 = simd.VSQXTUNS s4a
    n4 = simd.VSQXTUNS2 n4, s4b
    n4 = simd.VUMIN8H n4, v255
    s5a = simd.VSSHR4S s5a, 17
    s5b = simd.VSSHR4S s5b, 17
    i16x8 n5 = simd.VSQXTUNS s5a
    n5 = simd.VSQXTUNS2 n5, s5b
    n5 = simd.VUMIN8H n5, v255
    s6a = simd.VSSHR4S s6a, 17
    s6b = simd.VSSHR4S s6b, 17
    i16x8 n6 = simd.VSQXTUNS s6a
    n6 = simd.VSQXTUNS2 n6, s6b
    n6 = simd.VUMIN8H n6, v255
    s7a = simd.VSSHR4S s7a, 17
    s7b = simd.VSSHR4S s7b, 17
    i16x8 n7 = simd.VSQXTUNS s7a
    n7 = simd.VSQXTUNS2 n7, s7b
    n7 = simd.VUMIN8H n7, v255
    i16x8 h0 = simd.VTRN1H n0, n1
    i16x8 h1 = simd.VTRN2H n0, n1
    i16x8 h2 = simd.VTRN1H n2, n3
    i16x8 h3 = simd.VTRN2H n2, n3
    i16x8 h4 = simd.VTRN1H n4, n5
    i16x8 h5 = simd.VTRN2H n4, n5
    i16x8 h6 = simd.VTRN1H n6, n7
    i16x8 h7 = simd.VTRN2H n6, n7
    i16x8 g0 = simd.VTRN1S h0, h2
    i16x8 g2 = simd.VTRN2S h0, h2
    i16x8 g1 = simd.VTRN1S h1, h3
    i16x8 g3 = simd.VTRN2S h1, h3
    i16x8 g4 = simd.VTRN1S h4, h6
    i16x8 g6 = simd.VTRN2S h4, h6
    i16x8 g5 = simd.VTRN1S h5, h7
    i16x8 g7 = simd.VTRN2S h5, h7
    i16x8 o0 = simd.VTRN1D g0, g4
    i16x8 o4 = simd.VTRN2D g0, g4
    i16x8 o1 = simd.VTRN1D g1, g5
    i16x8 o5 = simd.VTRN2D g1, g5
    i16x8 o2 = simd.VTRN1D g2, g6
    i16x8 o6 = simd.VTRN2D g2, g6
    i16x8 o3 = simd.VTRN1D g3, g7
    i16x8 o7 = simd.VTRN2D g3, g7
    i64 st_lim = SUB out_len, 8
    i64 st_at = 0
    BGT st_at, st_lim, st0
    [out + st_at * 2] = VST o0
st0:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st1
    [out + st_at * 2] = VST o1
st1:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st2
    [out + st_at * 2] = VST o2
st2:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st3
    [out + st_at * 2] = VST o3
st3:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st4
    [out + st_at * 2] = VST o4
st4:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st5
    [out + st_at * 2] = VST o5
st5:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st6
    [out + st_at * 2] = VST o6
st6:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st7
    [out + st_at * 2] = VST o7
st7:
    RET 0
dc_only:
    i32 dc = LD [inp]
    dc = ADD dc, 1028
    dc = SSHR dc, 3
    i64 dcx = SEXT dc
    BGE dcx, 0, dco_pos
    dcx = 0
dco_pos:
    BLE dcx, 255, dco_ok
    dcx = 255
dco_ok:
    i16x8 dv = simd.VDUP8H dcx
    i64 dco_st_lim = SUB out_len, 8
    i64 dco_st_at = 0
    BGT dco_st_at, dco_st_lim, dco_st0
    [out + dco_st_at * 2] = VST dv
dco_st0:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st1
    [out + dco_st_at * 2] = VST dv
dco_st1:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st2
    [out + dco_st_at * 2] = VST dv
dco_st2:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st3
    [out + dco_st_at * 2] = VST dv
dco_st3:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st4
    [out + dco_st_at * 2] = VST dv
dco_st4:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st5
    [out + dco_st_at * 2] = VST dv
dco_st5:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st6
    [out + dco_st_at * 2] = VST dv
dco_st6:
    dco_st_at = ADD dco_st_at, stride
    BGT dco_st_at, dco_st_lim, dco_st7
    [out + dco_st_at * 2] = VST dv
dco_st7:
    RET 0
}

// idct4x4: a block whose coefficients are all in the top left 4 x 4, by the formulas of zune-jpeg's scalar
// idct4x4, the columns pass on the four columns at once, then the rows pass on four rows at once. `inp` is
// not written: rows 4 to 7 of its columns 0 to 3, which the scalar code zeroes after using them, stay zero.
#target arm64
asm jp_idct_4x4_asm(anyptr inp, anyptr out, i64 out_len, i64 stride, anyptr k):i64 {
    i32x4 r0 = VLD [inp + 0]
    i32x4 r1 = VLD [inp + 32]
    i32x4 r2 = VLD [inp + 64]
    i32x4 r3 = VLD [inp + 96]
    i32x4 k3 = VLD [k + 48]
    i32x4 k4 = VLD [k + 64]
    i32x4 k5 = VLD [k + 80]
    i32 b1 = 512
    i32x4 vb1 = simd.VDUP4S b1
    i32x4 c_i0 = simd.VSHL4S r0, 12
    c_i0 = VADD c_i0, vb1
    i32x4 c_p1 = simd.VMUL4SE r2, k3, 0
    i32x4 c_p3 = simd.VMUL4SE r2, k3, 1
    i32x4 c_x0 = VADD c_i0, c_p3
    i32x4 c_x1 = VADD c_i0, c_p1
    i32x4 c_x2 = VSUB c_i0, c_p1
    i32x4 c_x3 = VSUB c_i0, c_p3
    i32x4 c_p5 = VADD r3, r1
    c_p5 = simd.VMUL4SE c_p5, k3, 2
    i32x4 c_m = simd.VMUL4SE r1, k3, 3
    i32x4 c_q1 = VADD c_p5, c_m
    c_m = simd.VMUL4SE r3, k4, 0
    i32x4 c_q2 = VADD c_p5, c_m
    c_m = simd.VMUL4SE r1, k4, 1
    i32x4 c_t3 = VADD c_p5, c_m
    c_m = simd.VMUL4SE r3, k4, 2
    i32x4 c_t2 = VADD c_p5, c_m
    c_m = simd.VMUL4SE r1, k4, 3
    i32x4 c_t1 = VADD c_q2, c_m
    c_m = simd.VMUL4SE r3, k5, 0
    i32x4 c_t0 = VADD c_q1, c_m
    i32x4 c0 = VADD c_x0, c_t3
    c0 = simd.VSSHR4S c0, 10
    i32x4 c7 = VSUB c_x0, c_t3
    c7 = simd.VSSHR4S c7, 10
    i32x4 c1 = VADD c_x1, c_t2
    c1 = simd.VSSHR4S c1, 10
    i32x4 c6 = VSUB c_x1, c_t2
    c6 = simd.VSSHR4S c6, 10
    i32x4 c2 = VADD c_x2, c_t1
    c2 = simd.VSSHR4S c2, 10
    i32x4 c5 = VSUB c_x2, c_t1
    c5 = simd.VSSHR4S c5, 10
    i32x4 c3 = VADD c_x3, c_t0
    c3 = simd.VSSHR4S c3, 10
    i32x4 c4 = VSUB c_x3, c_t0
    c4 = simd.VSSHR4S c4, 10
    i32x4 ta0 = simd.VTRN1S c0, c1
    i32x4 ta1 = simd.VTRN2S c0, c1
    i32x4 ta2 = simd.VTRN1S c2, c3
    i32x4 ta3 = simd.VTRN2S c2, c3
    i32x4 d0a = simd.VTRN1D ta0, ta2
    i32x4 d1a = simd.VTRN1D ta1, ta3
    i32x4 d2a = simd.VTRN2D ta0, ta2
    i32x4 d3a = simd.VTRN2D ta1, ta3
    i32x4 tb0 = simd.VTRN1S c4, c5
    i32x4 tb1 = simd.VTRN2S c4, c5
    i32x4 tb2 = simd.VTRN1S c6, c7
    i32x4 tb3 = simd.VTRN2S c6, c7
    i32x4 d0b = simd.VTRN1D tb0, tb2
    i32x4 d1b = simd.VTRN1D tb1, tb3
    i32x4 d2b = simd.VTRN2D tb0, tb2
    i32x4 d3b = simd.VTRN2D tb1, tb3
    i32 b2 = 16843264
    i32x4 vb2 = simd.VDUP4S b2
    i32x4 a_t0 = simd.VSHL4S d0a, 12
    a_t0 = VADD a_t0, vb2
    i32x4 a_t2 = simd.VMUL4SE d2a, k3, 0
    i32x4 a_t3 = simd.VMUL4SE d2a, k3, 1
    i32x4 a_x0 = VADD a_t0, a_t3
    i32x4 a_x3 = VSUB a_t0, a_t3
    i32x4 a_x1 = VADD a_t0, a_t2
    i32x4 a_x2 = VSUB a_t0, a_t2
    i32x4 a_p5 = VADD d3a, d1a
    a_p5 = simd.VMUL4SE a_p5, k3, 2
    i32x4 a_m = simd.VMUL4SE d1a, k3, 3
    i32x4 a_q1 = VADD a_p5, a_m
    a_m = simd.VMUL4SE d3a, k4, 0
    i32x4 a_q2 = VADD a_p5, a_m
    a_m = simd.VMUL4SE d1a, k4, 1
    a_t3 = VADD a_p5, a_m
    a_m = simd.VMUL4SE d3a, k4, 2
    a_t2 = VADD a_p5, a_m
    a_m = simd.VMUL4SE d1a, k4, 3
    i32x4 a_t1 = VADD a_q2, a_m
    a_m = simd.VMUL4SE d3a, k5, 0
    a_t0 = VADD a_q1, a_m
    i32x4 y0a = VADD a_x0, a_t3
    i32x4 y7a = VSUB a_x0, a_t3
    i32x4 y1a = VADD a_x1, a_t2
    i32x4 y6a = VSUB a_x1, a_t2
    i32x4 y2a = VADD a_x2, a_t1
    i32x4 y5a = VSUB a_x2, a_t1
    i32x4 y3a = VADD a_x3, a_t0
    i32x4 y4a = VSUB a_x3, a_t0
    i32x4 b_t0 = simd.VSHL4S d0b, 12
    b_t0 = VADD b_t0, vb2
    i32x4 b_t2 = simd.VMUL4SE d2b, k3, 0
    i32x4 b_t3 = simd.VMUL4SE d2b, k3, 1
    i32x4 b_x0 = VADD b_t0, b_t3
    i32x4 b_x3 = VSUB b_t0, b_t3
    i32x4 b_x1 = VADD b_t0, b_t2
    i32x4 b_x2 = VSUB b_t0, b_t2
    i32x4 b_p5 = VADD d3b, d1b
    b_p5 = simd.VMUL4SE b_p5, k3, 2
    i32x4 b_m = simd.VMUL4SE d1b, k3, 3
    i32x4 b_q1 = VADD b_p5, b_m
    b_m = simd.VMUL4SE d3b, k4, 0
    i32x4 b_q2 = VADD b_p5, b_m
    b_m = simd.VMUL4SE d1b, k4, 1
    b_t3 = VADD b_p5, b_m
    b_m = simd.VMUL4SE d3b, k4, 2
    b_t2 = VADD b_p5, b_m
    b_m = simd.VMUL4SE d1b, k4, 3
    i32x4 b_t1 = VADD b_q2, b_m
    b_m = simd.VMUL4SE d3b, k5, 0
    b_t0 = VADD b_q1, b_m
    i32x4 y0b = VADD b_x0, b_t3
    i32x4 y7b = VSUB b_x0, b_t3
    i32x4 y1b = VADD b_x1, b_t2
    i32x4 y6b = VSUB b_x1, b_t2
    i32x4 y2b = VADD b_x2, b_t1
    i32x4 y5b = VSUB b_x2, b_t1
    i32x4 y3b = VADD b_x3, b_t0
    i32x4 y4b = VSUB b_x3, b_t0
    i32 k255 = 255
    i16x8 v255 = simd.VDUP8H k255
    y0a = simd.VSSHR4S y0a, 17
    y0b = simd.VSSHR4S y0b, 17
    i16x8 n0 = simd.VSQXTUNS y0a
    n0 = simd.VSQXTUNS2 n0, y0b
    n0 = simd.VUMIN8H n0, v255
    y1a = simd.VSSHR4S y1a, 17
    y1b = simd.VSSHR4S y1b, 17
    i16x8 n1 = simd.VSQXTUNS y1a
    n1 = simd.VSQXTUNS2 n1, y1b
    n1 = simd.VUMIN8H n1, v255
    y2a = simd.VSSHR4S y2a, 17
    y2b = simd.VSSHR4S y2b, 17
    i16x8 n2 = simd.VSQXTUNS y2a
    n2 = simd.VSQXTUNS2 n2, y2b
    n2 = simd.VUMIN8H n2, v255
    y3a = simd.VSSHR4S y3a, 17
    y3b = simd.VSSHR4S y3b, 17
    i16x8 n3 = simd.VSQXTUNS y3a
    n3 = simd.VSQXTUNS2 n3, y3b
    n3 = simd.VUMIN8H n3, v255
    y4a = simd.VSSHR4S y4a, 17
    y4b = simd.VSSHR4S y4b, 17
    i16x8 n4 = simd.VSQXTUNS y4a
    n4 = simd.VSQXTUNS2 n4, y4b
    n4 = simd.VUMIN8H n4, v255
    y5a = simd.VSSHR4S y5a, 17
    y5b = simd.VSSHR4S y5b, 17
    i16x8 n5 = simd.VSQXTUNS y5a
    n5 = simd.VSQXTUNS2 n5, y5b
    n5 = simd.VUMIN8H n5, v255
    y6a = simd.VSSHR4S y6a, 17
    y6b = simd.VSSHR4S y6b, 17
    i16x8 n6 = simd.VSQXTUNS y6a
    n6 = simd.VSQXTUNS2 n6, y6b
    n6 = simd.VUMIN8H n6, v255
    y7a = simd.VSSHR4S y7a, 17
    y7b = simd.VSSHR4S y7b, 17
    i16x8 n7 = simd.VSQXTUNS y7a
    n7 = simd.VSQXTUNS2 n7, y7b
    n7 = simd.VUMIN8H n7, v255
    i16x8 h0 = simd.VTRN1H n0, n1
    i16x8 h1 = simd.VTRN2H n0, n1
    i16x8 h2 = simd.VTRN1H n2, n3
    i16x8 h3 = simd.VTRN2H n2, n3
    i16x8 h4 = simd.VTRN1H n4, n5
    i16x8 h5 = simd.VTRN2H n4, n5
    i16x8 h6 = simd.VTRN1H n6, n7
    i16x8 h7 = simd.VTRN2H n6, n7
    i16x8 g0 = simd.VTRN1S h0, h2
    i16x8 g2 = simd.VTRN2S h0, h2
    i16x8 g1 = simd.VTRN1S h1, h3
    i16x8 g3 = simd.VTRN2S h1, h3
    i16x8 g4 = simd.VTRN1S h4, h6
    i16x8 g6 = simd.VTRN2S h4, h6
    i16x8 g5 = simd.VTRN1S h5, h7
    i16x8 g7 = simd.VTRN2S h5, h7
    i16x8 o0 = simd.VTRN1D g0, g4
    i16x8 o4 = simd.VTRN2D g0, g4
    i16x8 o1 = simd.VTRN1D g1, g5
    i16x8 o5 = simd.VTRN2D g1, g5
    i16x8 o2 = simd.VTRN1D g2, g6
    i16x8 o6 = simd.VTRN2D g2, g6
    i16x8 o3 = simd.VTRN1D g3, g7
    i16x8 o7 = simd.VTRN2D g3, g7
    i64 st_lim = SUB out_len, 8
    i64 st_at = 0
    BGT st_at, st_lim, st0
    [out + st_at * 2] = VST o0
st0:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st1
    [out + st_at * 2] = VST o1
st1:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st2
    [out + st_at * 2] = VST o2
st2:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st3
    [out + st_at * 2] = VST o3
st3:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st4
    [out + st_at * 2] = VST o4
st4:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st5
    [out + st_at * 2] = VST o5
st5:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st6
    [out + st_at * 2] = VST o6
st6:
    st_at = ADD st_at, stride
    BGT st_at, st_lim, st7
    [out + st_at * 2] = VST o7
st7:
    RET 0
}
