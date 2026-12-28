mod simd

// Instructions of the processors that nax has no name for, written as `inst`: neon.x for arm64, sse2.x and avx2.x for
// amd64, here those on general and float registers. The loops over pixels in render and image are made of them.

// rotl(src, n) of a 64-bit register, FxHash's rotate: one instruction on arm64 instead of a shift each way and an or.
#target arm64
pub inst ROTL64(reg64 src, imm n):(reg64 dst) -> {
    // ror dst, src, #(64 - n), which is extr dst, src, src, #(64 - n)
    @assert(n.val > 0 && n.val < 64, 'n must be 1..63')
    u32 sh = (64 - n.val) as u32
    return 0x93c00000 | (src.id << 16) | (sh << 10) | (src.id << 5) | dst.id
}

#target amd64
pub inst ROTL64(reg64 src, imm n):(reg64 dst) -> {
    // mov dst, src; rol dst, n
    @assert(n.val > 0 && n.val < 64, 'n must be 1..63')
    u8 r1 = (0x48 | ((src.id >> 3) << 2) | (dst.id >> 3)) as u8
    u8 m1 = (0xc0 | ((src.id & 7) << 3) | (dst.id & 7)) as u8
    u8 r2 = (0x48 | (dst.id >> 3)) as u8
    u8 m2 = (0xc0 | (dst.id & 7)) as u8
    return [r1, 0x89, m1, r2, 0xc1, m2, n.val as u8]
}

#target riscv64
pub inst ROTL64(reg src, imm n):(reg dst, riscv64.T6 _) -> {
    // slli dst, src, n; srli t6, src, 64 - n; or dst, dst, t6: src is read before it is written, so when dst is
    // src the srli goes first
    @assert(n.val > 0 && n.val < 64, 'n must be 1..63')
    u32 sh = n.val as u32
    u32 sll = (sh << 20) | (src.id << 15) | (1 << 12) | (dst.id << 7) | 0x13
    u32 srl = ((64 - sh) << 20) | (src.id << 15) | (5 << 12) | (31 << 7) | 0x13
    u32 orr = (31 << 20) | (dst.id << 15) | (6 << 12) | (dst.id << 7) | 0x33
    if dst.id == src.id {
        return [srl, sll, orr]
    }
    return [sll, srl, orr]
}

// sqrt on one float register.
#target arm64
pub inst FSQRT(freg a):(freg d) -> {
    // fsqrt d, a
    u32 sz = (d.size == 8) ? 1 : 0
    return 0x1e21c000 | (sz << 22) | (a.id << 5) | d.id
}

#target amd64
pub inst FSQRT(freg a):(freg d) -> {
    // sqrtss d, a
    u8 rex = (0x40 | ((d.id >> 3) << 2) | (a.id >> 3)) as u8
    u8 modrm = (0xc0 | ((d.id & 7) << 3) | (a.id & 7)) as u8
    return [0xf3, rex, 0x0f, 0x51, modrm]
}

#target riscv64
pub inst FSQRT(freg a):(freg d) -> {
    // fsqrt.s d, a with the dynamic rounding mode
    return 0x58000053 | (a.id << 15) | (7 << 12) | (d.id << 7)
}
