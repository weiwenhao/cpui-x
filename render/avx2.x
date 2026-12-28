mod render

// The blend of text on a processor with AVX2, sixteen pixels a step instead of eight. Asked for as the program runs: x86-64
// itself has SSE2 alone. arm64 has nothing wider than what line_mask.x uses.

// d = a op b in 32 byte vectors: VEX with prefix `pp` and opcode map `map`.
const fn avx2_code(u8 map, u8 pp, u8 op, u8 d, u8 a, u8 b):[u8] {
    [u8] code = [0xc4]
    code.push(((1 - (d >> 3)) << 7) | 0x40 | ((1 - (b >> 3)) << 5) | map)
    code.push(((15 - a) << 3) | 4 | pp)
    code.push(op)
    code.push(0xc0 | ((d & 7) << 3) | (b & 7))
    return code
}

// The same of register v and the memory `at` bytes, below 128, from `base`.
const fn avx2_memory(u8 map, u8 pp, u8 op, u8 v, u8 base, u8 at):[u8] {
    [u8] code = [0xc4]
    code.push(((1 - (v >> 3)) << 7) | 0x40 | ((1 - (base >> 3)) << 5) | map)
    code.push(0x7c | pp)
    code.push(op)
    code.push(0x40 | ((v & 7) << 3) | (base & 7))
    if (base & 7) == 4 { code.push(0x24) }
    code.push(at)
    return code
}

#target amd64
inst Y_MUL(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xd5, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_MULHUW(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xe4, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_ADD(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xfd, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_OR(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xeb, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_PUNPCKLBW(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x60, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_PUNPCKHBW(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x68, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_PACKUSWB(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x67, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_PUNPCKLWD(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x61, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst Y_PUNPCKHWD(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x69, d.id as u8, a.id as u8, b.id as u8)
}

// vpbroadcastw d, s: the lowest u16 lane of s in all of d
#target amd64
inst Y_SPLAT(vreg s):(vreg d) -> {
    return avx2_code(2, 1, 0x79, d.id as u8, 0, s.id as u8)
}

// vpsllw d, s, 8: every u16 lane times 256
#target amd64
inst Y_UP8(vreg s):(vreg d) -> {
    return code_cat(avx2_code(1, 1, 0x71, 6, d.id as u8, s.id as u8), [0x08])
}

// vpmovzxbw d, [p]; vpermq d, d, 0xd8: sixteen bytes as u16 lanes, in the order that Y_PUNPCKLWD and Y_PUNPCKHWD, which
// take each half of a vector on its own, bring back into that of the bytes
#target amd64
inst Y_BYTES(reg64 p):(vreg d) -> {
    u8 to = d.id as u8
    [u8] order = [0xc4]
    order.push(((1 - (to >> 3)) << 7) | 0x40 | ((1 - (to >> 3)) << 5) | 3)
    order.push(0xfd)
    order.push(0x00)
    order.push(0xc0 | ((to & 7) << 3) | (to & 7))
    order.push(0xd8)
    return code_cat(avx2_memory(2, 1, 0x30, to, p.id as u8, 0), order)
}

// vmovdqu d, [p + at]
#target amd64
inst Y_LOAD {
    (reg64 p):(vreg d) -> {
        return avx2_memory(1, 2, 0x6f, d.id as u8, p.id as u8, 0)
    }
    (reg64 p, imm at):(vreg d) -> {
        @assert(at.val >= 0 && at.val < 128, 'at must be in 0..127')
        return avx2_memory(1, 2, 0x6f, d.id as u8, p.id as u8, at.val as u8)
    }
}

// vmovdqu [p + at], s
#target amd64
inst Y_STORE {
    (vreg s, reg64 p) -> {
        return avx2_memory(1, 2, 0x7f, s.id as u8, p.id as u8, 0)
    }
    (vreg s, reg64 p, imm at) -> {
        @assert(at.val >= 0 && at.val < 128, 'at must be in 0..127')
        return avx2_memory(1, 2, 0x7f, s.id as u8, p.id as u8, at.val as u8)
    }
}

// vzeroupper: SSE code would wait for the upper halves otherwise.
#target amd64
inst Y_END() -> {
    return [0xc5, 0xf8, 0x77]
}

// push rbx; cpuid; pop rbx: ecx
#target amd64
inst CPUID_ECX(amd64.RAX leaf):(amd64.RCX ecx, amd64.RAX _, amd64.RDX _) -> {
    return [0x53, 0x0f, 0xa2, 0x5b]
}

// push rbx; cpuid; mov edx, ebx; pop rbx: ebx, as edx
#target amd64
inst CPUID_EBX(amd64.RAX leaf, amd64.RCX part):(amd64.RDX ebx, amd64.RAX _, amd64.RCX _) -> {
    return [0x53, 0x0f, 0xa2, 0x89, 0xda, 0x5b]
}

#target amd64
inst XGETBV(amd64.RCX which):(amd64.RAX kept, amd64.RDX _) -> {
    return [0x0f, 0x01, 0xd0]
}

// 1 when the processor has AVX2 and the system keeps its registers for each thread.
#target amd64
asm avx2_ask():int {
    i64 one = 1
    i64 ecx = CPUID_ECX one
    ecx = SHR ecx, 27
    ecx = AND ecx, 3
    BNE ecx, 3, none
    i64 first = 0
    i64 kept = XGETBV first
    kept = AND kept, 6
    BNE kept, 6, none
    i64 seven = 7
    i64 part = 0
    i64 ebx = CPUID_EBX seven, part
    ebx = SHR ebx, 5
    ebx = AND ebx, 1
    RET ebx
none:
    RET 0
}

// 0 until asked, 1 without it, 2 with it.
int g_avx2 = 0

#target amd64
fn avx2_here():bool {
    if g_avx2 == 0 { g_avx2 = 1 + avx2_ask() }
    return g_avx2 == 2
}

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
    u16x8 x_db = VINS4S cb
    u16x8 x_dg = VINS4S cg
    u16x8 x_dr = VINS4S cr
    u16x8 x_bb = VINS4S ub
    u16x8 x_bg = VINS4S ug
    u16x8 x_br = VINS4S ur
    u16x8 x_257 = VINS4S c257
    u16x8 x_above = VINS4S above
    u16x8 db = Y_SPLAT x_db
    u16x8 dg = Y_SPLAT x_dg
    u16x8 dr = Y_SPLAT x_dr
    u16x8 bb = Y_SPLAT x_bb
    u16x8 bg = Y_SPLAT x_bg
    u16x8 br = Y_SPLAT x_br
    u16x8 v_257 = Y_SPLAT x_257
    u16x8 v_above = Y_SPLAT x_above
    i64 last = SUB count, 16
    i64 row = 0
next_row:
    BGE row, rows, done
    i64 at = 0
next:
    anyptr from = ADD coverage, at
    anyptr p = LEA [dst + at * 4]
    anyptr q = ADD p, 32
    u16x8 w = Y_BYTES from
    u16x8 b = Y_MUL w, db
    u16x8 g = Y_MUL w, dg
    u16x8 r = Y_MUL w, dr
    b = Y_ADD b, bb
    g = Y_ADD g, bg
    r = Y_ADD r, br
    b = Y_MULHUW b, v_257
    g = Y_MULHUW g, v_257
    r = Y_MULHUW r, v_257
    g = Y_UP8 g
    u16x8 lo2 = Y_OR b, g
    u16x8 hi2 = Y_OR r, v_above
    u16x8 lo = Y_PUNPCKLWD lo2, hi2
    u16x8 hi = Y_PUNPCKHWD lo2, hi2
    Y_STORE lo, p
    Y_STORE hi, q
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
    Y_END
    RET row
}

#target amd64
inst Y_XOR(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xef, d.id as u8, a.id as u8, b.id as u8)
}

// vpshufb d, a, order: in each half the bytes of a that `order` names, 0 for 0x80
#target amd64
inst Y_SHUFB(vreg a, vreg order):(vreg d) -> {
    return avx2_code(2, 1, 0x00, d.id as u8, a.id as u8, order.id as u8)
}

// vpbroadcastd d, s and vpbroadcastq d, s: the lowest lane of s in all of d
#target amd64
inst Y_SPLAT32(vreg s):(vreg d) -> {
    return avx2_code(2, 1, 0x58, d.id as u8, 0, s.id as u8)
}
#target amd64
inst Y_SPLAT64(vreg s):(vreg d) -> {
    return avx2_code(2, 1, 0x59, d.id as u8, 0, s.id as u8)
}

// vmovq d, x: x in the low 64 bits, the rest of all 32 bytes zero. The movq of SSE would leave the upper half as it is, and so
// wait for what was last in the register.
#target amd64
inst Y_MOVQ(reg64 x):(vreg d) -> {
    return [0xc4 as u8, (((1 - (d.id >> 3)) << 7) | 0x40 | ((1 - (x.id >> 3)) << 5) | 1) as u8, 0xf9, 0x6e, (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8]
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
    u16x8 first = Y_LOAD sp
    anyptr sp2 = ADD sp, 32
    u16x8 second = Y_LOAD sp2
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
    u32x4 x_none = VINS4S none
    u16x8 v_none = Y_SPLAT x_none
    u32x4 x_source = VINS4S source
    u16x8 v_src = Y_SPLAT32 x_source
    v_src = Y_PUNPCKLBW v_src, v_none
    u32x4 x_force = VINS4S force
    u16x8 v_force = Y_SPLAT32 x_force
    u32x4 x_255 = VINS4S c255
    u16x8 v_255 = Y_SPLAT x_255
    u32x4 x_128 = VINS4S c128
    u16x8 v_128 = Y_SPLAT x_128
    u32x4 x_257 = VINS4S c257
    u16x8 v_257 = Y_SPLAT x_257
    u32x4 x_opacity = VINS4S opacity
    u16x8 v_opacity = Y_SPLAT x_opacity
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
    u32x4 x = Y_MOVQ q
    u16x8 c = Y_SPLAT64 x
    u16x8 a = Y_SHUFB c, first
    c = Y_SHUFB c, second
    u16x8 d0 = Y_LOAD p
    u16x8 d1 = Y_PUNPCKHBW d0, v_none
    d0 = Y_PUNPCKLBW d0, v_none
    u16x8 i = Y_XOR a, v_255
    d0 = Y_MUL d0, i
    i = Y_XOR c, v_255
    d1 = Y_MUL d1, i
    a = Y_MUL a, v_src
    c = Y_MUL c, v_src
    a = Y_ADD a, d0
    c = Y_ADD c, d1
    a = Y_ADD a, v_128
    c = Y_ADD c, v_128
    a = Y_MULHUW a, v_257
    c = Y_MULHUW c, v_257
    a = Y_PACKUSWB a, c
    a = Y_OR a, v_force
    Y_STORE a, p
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
    u16x8 z = Y_LOAD p
    z = Y_OR z, v_force
    Y_STORE z, p
    JMP on
faint:
    u32x4 fx = Y_MOVQ q
    u16x8 fc = Y_SPLAT64 fx
    u16x8 fa = Y_SHUFB fc, first
    fc = Y_SHUFB fc, second
    fa = Y_MUL fa, v_opacity
    fc = Y_MUL fc, v_opacity
    fa = Y_ADD fa, v_128
    fc = Y_ADD fc, v_128
    fa = Y_MULHUW fa, v_257
    fc = Y_MULHUW fc, v_257
    u16x8 fd0 = Y_LOAD p
    u16x8 fd1 = Y_PUNPCKHBW fd0, v_none
    fd0 = Y_PUNPCKLBW fd0, v_none
    u16x8 fi = Y_XOR fa, v_255
    fd0 = Y_MUL fd0, fi
    fi = Y_XOR fc, v_255
    fd1 = Y_MUL fd1, fi
    fa = Y_MUL fa, v_src
    fc = Y_MUL fc, v_src
    fa = Y_ADD fa, fd0
    fc = Y_ADD fc, fd1
    fa = Y_ADD fa, v_128
    fc = Y_ADD fc, v_128
    fa = Y_MULHUW fa, v_257
    fc = Y_MULHUW fc, v_257
    fa = Y_PACKUSWB fa, fc
    fa = Y_OR fa, v_force
    Y_STORE fa, p
    JMP on
end_row:
    row = ADD row, stride
    coverage = ADD coverage, pitch
    rows = SUB rows, 1
    JMP next_row
done:
    Y_END
    RET count
}
