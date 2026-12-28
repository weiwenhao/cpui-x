mod render

import cpui.src.simd
import cpui.src.simd.{avx2_here}

// The blend of text on a processor with AVX2, sixteen pixels a step instead of eight. Asked for as the program runs: x86-64
// itself has SSE2 alone. arm64 has nothing wider than what line_mask.x uses.

#target amd64
fn mix_over_flat(anyptr dst, anyptr coverage, int count, int rows, int stride, int pitch, u32 color, u32 under):int {
    if count >= 16 && avx2_here() { return mix_over_flat_16(dst, coverage, count, rows, stride, pitch, color, under) }
    return mix_over_flat_8(dst, coverage, count, rows, stride, pitch, color, under)
}

// mix_over_flat_8 (line_mask.x) for sixteen pixels or more a row.
#target amd64
asm mix_over_flat_16(anyptr dst, anyptr coverage, int count, int rows, int stride, int pitch, u32 color, u32 under):int {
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
    u32 c257 = 257
    u32 above = 0xff00
    u16x8 x_db = simd.VINS4S cb
    u16x8 x_dg = simd.VINS4S cg
    u16x8 x_dr = simd.VINS4S cr
    u16x8 x_bb = simd.VINS4S ub
    u16x8 x_bg = simd.VINS4S ug
    u16x8 x_br = simd.VINS4S ur
    u16x8 x_257 = simd.VINS4S c257
    u16x8 x_above = simd.VINS4S above
    u16x8 db = simd.Y_SPLAT x_db
    u16x8 dg = simd.Y_SPLAT x_dg
    u16x8 dr = simd.Y_SPLAT x_dr
    u16x8 bb = simd.Y_SPLAT x_bb
    u16x8 bg = simd.Y_SPLAT x_bg
    u16x8 br = simd.Y_SPLAT x_br
    u16x8 v_257 = simd.Y_SPLAT x_257
    u16x8 v_above = simd.Y_SPLAT x_above
    i64 last = SUB count, 16
    i64 row = 0
next_row:
    BGE row, rows, done
    i64 at = 0
next:
    anyptr from = ADD coverage, at
    anyptr p = LEA [dst + at * 4]
    anyptr q = ADD p, 32
    u16x8 w = simd.Y_BYTES from
    u16x8 b = simd.Y_MUL w, db
    u16x8 g = simd.Y_MUL w, dg
    u16x8 r = simd.Y_MUL w, dr
    b = simd.Y_ADD b, bb
    g = simd.Y_ADD g, bg
    r = simd.Y_ADD r, br
    b = simd.Y_MULHUW b, v_257
    g = simd.Y_MULHUW g, v_257
    r = simd.Y_MULHUW r, v_257
    g = simd.Y_UP8 g
    u16x8 lo2 = simd.Y_OR b, g
    u16x8 hi2 = simd.Y_OR r, v_above
    u16x8 lo = simd.Y_PUNPCKLWD lo2, hi2
    u16x8 hi = simd.Y_PUNPCKHWD lo2, hi2
    simd.Y_STORE lo, p
    simd.Y_STORE hi, q
    BGE at, last, end_row
    at = ADD at, 16
    BLE at, last, next
    at = MOV last
    JMP next
end_row:
    dst = ADD dst, stride
    coverage = ADD coverage, pitch
    row = ADD row, 1
    JMP next_row
done:
    simd.Y_END
    RET row
}

#target amd64
fn mix_coverage_rows(anyptr row, anyptr coverage, int count, u32 color, int keep_alpha, int rows, int stride, int pitch):int {
    if count >= 8 && avx2_here() { return mix_coverage_rows_8(row, coverage, count, color, keep_alpha, rows, stride, pitch) }
    return mix_coverage_rows_4(row, coverage, count, color, keep_alpha, rows, stride, pitch)
}

// mix_coverage_rows_4 (asm.x) for eight pixels or more a row, eight a step. The pixels 0, 1, 4 and 5 are in one vector and
// the others in the other, a u16 lane a channel, so that Y_PACKUSWB, which takes each half on its own, brings them back in
// order. No vector has one value on one way to a place and another on another: the compiler would move it there without its
// upper half. So a color that is not opaque has a loop of its own.
#target amd64
asm mix_coverage_rows_8(anyptr row, anyptr coverage, int count, u32 color, int keep_alpha, int rows, int stride, int pitch):int {
    stack [u64; 8] orders
    anyptr sp = LEA orders
    i64 lanes = 0x0001000100010001
    i64 one = 0x8000
    one = MUL one, lanes
    [sp] = ST one
    one = ADD one, lanes
    [sp + 8] = ST one
    one = ADD one, lanes
    [sp + 32] = ST one
    one = ADD one, lanes
    [sp + 40] = ST one
    one = ADD one, lanes
    [sp + 16] = ST one
    one = ADD one, lanes
    [sp + 24] = ST one
    one = ADD one, lanes
    [sp + 48] = ST one
    one = ADD one, lanes
    [sp + 56] = ST one
    u16x8 first = simd.Y_LOAD sp
    anyptr sp2 = ADD sp, 32
    u16x8 second = simd.Y_LOAD sp2
    u32 opaque = 0xff000000
    u32 opacity = SHR color, 24
    u32 source = OR color, opaque
    u32 force = 0
    BNE keep_alpha, 0, vecs
    force = OR force, opaque
vecs:
    u32 none = 0
    u32 c255 = 255
    u32 c128 = 128
    u32 c257 = 257
    u32x4 x_none = simd.VINS4S none
    u16x8 v_none = simd.Y_SPLAT x_none
    u32x4 x_source = simd.VINS4S source
    u16x8 v_src = simd.Y_SPLAT32 x_source
    v_src = simd.Y_PUNPCKLBW v_src, v_none
    u32x4 x_force = simd.VINS4S force
    u16x8 v_force = simd.Y_SPLAT32 x_force
    u32x4 x_255 = simd.VINS4S c255
    u16x8 v_255 = simd.Y_SPLAT x_255
    u32x4 x_128 = simd.VINS4S c128
    u16x8 v_128 = simd.Y_SPLAT x_128
    u32x4 x_257 = simd.VINS4S c257
    u16x8 v_257 = simd.Y_SPLAT x_257
    u32x4 x_opacity = simd.VINS4S opacity
    u16x8 v_opacity = simd.Y_SPLAT x_opacity
    i64 last = SUB count, 8
    stride = SHL stride, 2
next_row:
    BLE rows, 0, done
    i64 index = 0
next:
    i64 q = LD [coverage + index]
blend:
    anyptr p = LEA [row + index * 4]
    BEQ q, 0, blank
    BNE opacity, 255, faint
    u32x4 x = simd.Y_MOVQ q
    u16x8 c = simd.Y_SPLAT64 x
    u16x8 a = simd.Y_SHUFB c, first
    c = simd.Y_SHUFB c, second
    u16x8 d0 = simd.Y_LOAD p
    u16x8 d1 = simd.Y_PUNPCKHBW d0, v_none
    d0 = simd.Y_PUNPCKLBW d0, v_none
    u16x8 i = simd.Y_XOR a, v_255
    d0 = simd.Y_MUL d0, i
    i = simd.Y_XOR c, v_255
    d1 = simd.Y_MUL d1, i
    a = simd.Y_MUL a, v_src
    c = simd.Y_MUL c, v_src
    a = simd.Y_ADD a, d0
    c = simd.Y_ADD c, d1
    a = simd.Y_ADD a, v_128
    c = simd.Y_ADD c, v_128
    a = simd.Y_MULHUW a, v_257
    c = simd.Y_MULHUW c, v_257
    a = simd.Y_PACKUSWB a, c
    a = simd.Y_OR a, v_force
    simd.Y_STORE a, p
on:
    BGE index, last, end_row
    index = ADD index, 8
    BLE index, last, next
    // The last eight again, those done already without coverage, which leaves them as they are.
    i64 past = SUB index, last
    past = SHL past, 3
    index = MOV last
    q = LD [coverage + index]
    q = SHR q, past
    q = SHL q, past
    JMP blend
blank:
    BEQ force, 0, on
    u16x8 z = simd.Y_LOAD p
    z = simd.Y_OR z, v_force
    simd.Y_STORE z, p
    JMP on
faint:
    u32x4 fx = simd.Y_MOVQ q
    u16x8 fc = simd.Y_SPLAT64 fx
    u16x8 fa = simd.Y_SHUFB fc, first
    fc = simd.Y_SHUFB fc, second
    fa = simd.Y_MUL fa, v_opacity
    fc = simd.Y_MUL fc, v_opacity
    fa = simd.Y_ADD fa, v_128
    fc = simd.Y_ADD fc, v_128
    fa = simd.Y_MULHUW fa, v_257
    fc = simd.Y_MULHUW fc, v_257
    u16x8 fd0 = simd.Y_LOAD p
    u16x8 fd1 = simd.Y_PUNPCKHBW fd0, v_none
    fd0 = simd.Y_PUNPCKLBW fd0, v_none
    u16x8 fi = simd.Y_XOR fa, v_255
    fd0 = simd.Y_MUL fd0, fi
    fi = simd.Y_XOR fc, v_255
    fd1 = simd.Y_MUL fd1, fi
    fa = simd.Y_MUL fa, v_src
    fc = simd.Y_MUL fc, v_src
    fa = simd.Y_ADD fa, fd0
    fc = simd.Y_ADD fc, fd1
    fa = simd.Y_ADD fa, v_128
    fc = simd.Y_ADD fc, v_128
    fa = simd.Y_MULHUW fa, v_257
    fc = simd.Y_MULHUW fc, v_257
    fa = simd.Y_PACKUSWB fa, fc
    fa = simd.Y_OR fa, v_force
    simd.Y_STORE fa, p
    JMP on
end_row:
    row = ADD row, stride
    coverage = ADD coverage, pitch
    rows = SUB rows, 1
    JMP next_row
done:
    simd.Y_END
    RET count
}
