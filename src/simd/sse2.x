mod simd

// The SSE2 instructions of amd64, which every x86-64 has. What arm64 has under the same name is in neon.x.

// An SSE op on two xmm registers: the 66 prefix, rex, 0f, op, modrm.
const fn sse_code(u8 op, u8 reg, u8 rm): [u8] {
    [u8] code = [0x66]
    code.push(0x40 | ((reg >> 3) << 2) | (rm >> 3))
    code.push(0x0f)
    code.push(op)
    code.push(0xc0 | ((reg & 7) << 3) | (rm & 7))
    return code
}

const fn code_cat([u8] a, [u8] b): [u8] {
    for v in b {
        a.push(v)
    }
    return a
}

// d = a op b: SSE writes its first operand, so movdqa d, a, then op d, b. When d is b and not a, b goes through
// xmm15, which the insts below claim, or the op is done in xmm15 when a is there: an input may be in it.
const fn sse2_code(u8 op, u8 d, u8 a, u8 b): [u8] {
    if d == a {
        return sse_code(op, d, b)
    }
    if d != b {
        return code_cat(sse_code(0x6f, d, a), sse_code(op, d, b))
    }
    if a == 15 {
        return code_cat(sse_code(op, 15, b), sse_code(0x6f, d, 15))
    }
    return code_cat(code_cat(sse_code(0x6f, 15, b), sse_code(0x6f, d, a)), sse_code(op, d, 15))
}

// An SSE op on two xmm registers: the prefix (0 for none), rex, 0f, op, modrm, then imm when it takes one (0..255).
const fn sse_imm_code(u8 prefix, u8 op, u8 reg, u8 rm, int imm): [u8] {
    [u8] code = []
    if prefix != 0 {
        code.push(prefix)
    }
    code.push(0x40 | ((reg >> 3) << 2) | (rm >> 3))
    code.push(0x0f)
    code.push(op)
    code.push(0xc0 | ((reg & 7) << 3) | (rm & 7))
    if imm >= 0 {
        code.push(imm as u8)
    }
    return code
}

// d = a op b as sse2_code builds it, for an op of any prefix.
const fn sse_bin_code(u8 prefix, u8 op, u8 d, u8 a, u8 b, int imm): [u8] {
    if d == a {
        return sse_imm_code(prefix, op, d, b, imm)
    }
    if d != b {
        return code_cat(sse_code(0x6f, d, a), sse_imm_code(prefix, op, d, b, imm))
    }
    if a == 15 {
        return code_cat(sse_imm_code(prefix, op, 15, b, imm), sse_code(0x6f, d, 15))
    }
    return code_cat(code_cat(sse_code(0x6f, 15, b), sse_code(0x6f, d, a)), sse_imm_code(prefix, op, d, 15, imm))
}

// d = a shifted by n in each lane: the shift writes its operand, so movdqa d, a first. ext is the reg field of op.
const fn sse_shift_code(u8 op, u8 ext, u8 d, u8 a, u8 n): [u8] {
    [u8] code = []
    if d != a {
        code = sse_code(0x6f, d, a)
    }
    [u8] shift = [0x66, 0x40 | (d >> 3), 0x0f, op, 0xc0 | (ext << 3) | (d & 7), n]
    return code_cat(code, shift)
}

// movntdq [base + off], v (off 0..127): 16 bytes to a 16 byte aligned address, past the caches.
const fn stnt_code(u8 v, u8 base, int off): [u8] {
    [u8] code = [0x66]
    code.push(0x40 | ((v >> 3) << 2) | (base >> 3))
    code.push(0x0f)
    code.push(0xe7)
    code.push(0x40 | ((v & 7) << 3) | (base & 7))
    if (base & 7) == 4 {
        code.push(0x24)
    }
    code.push(off as u8)
    return code
}

#target amd64
pub inst PUNPCKLBW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x60, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst PUNPCKHBW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x68, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst PUNPCKLWD(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x61, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst PUNPCKHWD(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x69, d.id as u8, a.id as u8, b.id as u8)
}

// the unsigned u16 lanes of a and b to bytes, saturated: a's eight then b's
#target amd64
pub inst PACKUSWB(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x67, d.id as u8, a.id as u8, b.id as u8)
}

// the high 16 bits of each u16 lane product
#target amd64
pub inst PMULHUW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0xe4, d.id as u8, a.id as u8, b.id as u8)
}

// movd d, x: x in the low 32 bits, the rest of d zero
#target amd64
pub inst VINS4S(reg x):(vreg d) -> {
    u8 r = (0x40 | ((d.id >> 3) << 2) | (x.id >> 3)) as u8
    u8 m = (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8
    return [0x66, r, 0x0f, 0x6e, m]
}

// movd d, s: the low 32 bits of s
#target amd64
pub inst VGETS(vreg s):(reg d) -> {
    u8 r = (0x40 | ((s.id >> 3) << 2) | (d.id >> 3)) as u8
    u8 m = (0xc0 | ((s.id & 7) << 3) | (d.id & 7)) as u8
    return [0x66, r, 0x0f, 0x7e, m]
}

// movq d, x: x in the low 64 bits, the rest of d zero
#target amd64
pub inst VMOVQ(reg64 x):(vreg d) -> {
    u8 r = (0x48 | ((d.id >> 3) << 2) | (x.id >> 3)) as u8
    u8 m = (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8
    return [0x66, r, 0x0f, 0x6e, m]
}

// movd d, x; pshufd d, d, 0: x in every 32 bit lane
#target amd64
pub inst VSPLAT(reg x):(vreg d) -> {
    u8 r = (0x40 | ((d.id >> 3) << 2) | (x.id >> 3)) as u8
    u8 m = (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8
    return code_cat([0x66, r, 0x0f, 0x6e, m], code_cat(sse_code(0x70, d.id as u8, d.id as u8), [0x00]))
}

// rep stosd: `n` times `v` from `p` on.
#target amd64
pub inst REP_STOSD(amd64.RDI p, amd64.RCX n, amd64.RAX v):(amd64.RDI end, amd64.RCX _) -> {
    return [0xf3 as u8, 0xab]
}

// The float lanes of the signed i32 lanes of a (cvtdq2ps).
#target amd64
pub inst VCVTIF(vreg a):(vreg d) -> {
    return sse_imm_code(0, 0x5b, d.id as u8, a.id as u8, -1)
}

// The i32 lanes of the float lanes of a, toward zero (cvttps2dq).
#target amd64
pub inst VCVTFI(vreg a):(vreg d) -> {
    return sse_imm_code(0xf3, 0x5b, d.id as u8, a.id as u8, -1)
}

#target amd64
pub inst VFSQRT(vreg a):(vreg d) -> {
    return sse_imm_code(0, 0x51, d.id as u8, a.id as u8, -1)
}

// a > b ? a : b in each float lane, max_f32: b when they are equal or either is NaN (maxps).
#target amd64
pub inst VFMAX(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0x5f, d.id as u8, a.id as u8, b.id as u8, -1)
}

// a < b ? a : b in each float lane, min_f32 (minps).
#target amd64
pub inst VFMIN(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0x5d, d.id as u8, a.id as u8, b.id as u8, -1)
}

// All ones in the lanes where a < b, zero elsewhere and for NaN (cmpltps).
#target amd64
pub inst VFLT(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0xc2, d.id as u8, a.id as u8, b.id as u8, 1)
}

// All ones in the lanes of a that are not NaN (cmpordps a, a).
#target amd64
pub inst VFORD(vreg a):(vreg d) -> {
    return sse_bin_code(0, 0xc2, d.id as u8, a.id as u8, a.id as u8, 7)
}

// ~a & b (pandn).
#target amd64
pub inst VANDN(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0xdf, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst VSHR16(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x71, 2, d.id as u8, a.id as u8, n.val as u8)
}

#target amd64
pub inst VSHL16(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x71, 6, d.id as u8, a.id as u8, n.val as u8)
}

#target amd64
pub inst VSHL32(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x72, 6, d.id as u8, a.id as u8, n.val as u8)
}

// The low two 32 bit lanes of a and b interleaved: a0, b0, a1, b1.
#target amd64
pub inst PUNPCKLDQ(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x62, d.id as u8, a.id as u8, b.id as u8)
}

// The low 64 bits of a, then those of b.
#target amd64
pub inst PUNPCKLQDQ(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x6c, d.id as u8, a.id as u8, b.id as u8)
}

// Bytes shifted right by n over the whole register (psrldq).
#target amd64
pub inst PSRLDQ(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x73, 3, d.id as u8, a.id as u8, n.val as u8)
}

// Bytes shifted left by n over the whole register (pslldq).
#target amd64
pub inst PSLLDQ(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x73, 7, d.id as u8, a.id as u8, n.val as u8)
}

// Signed 32 bit lanes shifted right by n (psrad).
#target amd64
pub inst PSRAD(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x72, 4, d.id as u8, a.id as u8, n.val as u8)
}

// d's low lanes are two of a that `n` picks, its high ones two of b, two bits each (shufps).
#target amd64
pub inst SHUFPS(vreg a, vreg b, imm n):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0xc6, d.id as u8, a.id as u8, b.id as u8, n.val)
}

#target amd64
pub inst VSHR32(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x72, 2, d.id as u8, a.id as u8, n.val as u8)
}

// All ones in the 32 bit lanes where a and b are equal, zero elsewhere (pcmpeqd).
#target amd64
pub inst PCMPEQD(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x76, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst STNT(vreg v, reg64 base, imm off) -> {
    return stnt_code(v.id as u8, base.id as u8, off.val)
}

// Orders the movntdq stores before the stores after it (sfence).
#target amd64
pub inst SFENCE() -> {
    return [0x0f, 0xae, 0xf8]
}

// d's words are those of a that `n` picks, two bits each, in either half (pshuflw, pshufhw).
#target amd64
pub inst PSHUFLHW(vreg a, imm n):(vreg d) -> {
    return code_cat(sse_imm_code(0xf2, 0x70, d.id as u8, a.id as u8, n.val), sse_imm_code(0xf3, 0x70, d.id as u8, d.id as u8, n.val))
}

#target amd64
pub inst PSHUFD(vreg a, imm n):(vreg d) -> {
    return code_cat(sse_code(0x70, d.id as u8, a.id as u8), [n.val as u8])
}

#target amd64
pub inst PUNPCKHDQ(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x6a, d.id as u8, a.id as u8, b.id as u8)
}

// The signed i32 lanes of a and b to i16, saturated.
#target amd64
pub inst PACKSSDW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x6b, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst VGETD0(vreg s):(reg64 d) -> {
    // movq d, s
    u8 r = (0x48 | ((s.id >> 3) << 2) | (d.id >> 3)) as u8
    u8 m = (0xc0 | ((s.id & 7) << 3) | (d.id & 7)) as u8
    return [0x66, r, 0x0f, 0x7e, m]
}

// pmovmskb d, s: the high bit of every byte
#target amd64
pub inst PMOVMSKB(vreg s):(reg64 d) -> {
    return sse_code(0xd7, d.id as u8, s.id as u8)
}
