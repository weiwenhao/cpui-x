mod simd

// The NEON instructions of arm64, each here once. A name is V, the instruction, and the lanes it works on where there are
// several: B, H, S and D are lanes of 8, 16, 32 and 64 bits, a 2 at the end takes the high halves of its operands or fills the high
// half of its result. What amd64 has under the same name is in sse2.x.

// mov d.16b, s.16b
const fn neon_mov(u32 d, u32 s): u32 {
    return 0x4ea01c00 | (s << 16) | (s << 5) | d
}

// The instruction `op`, which reads what is in d, over a copy of `from`; through v31 where d is another operand of it.
const fn neon_over(u32 op, u32 d, u32 from, bool operand): [u32] {
    if d == from { return [op | d] }
    if !operand { return [neon_mov(d, from), op | d] }
    return [neon_mov(31, from), op | 31, neon_mov(d, 31)]
}

// The low half of d by `low` and the high one by `high`; through v31 where d is the operand of the second.
const fn neon_halves(u32 low, u32 high, u32 d, bool operand): [u32] {
    if !operand { return [low | d, high | d] }
    return [low | 31, high | 31, neon_mov(d, 31)]
}

// --- general registers ---------------------------------------------------------------------------------------------

#target arm64
pub inst FMAXS(freg a, freg b):(freg d) -> {
    // fmax d, a, b
    return 0x1e204800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst FMINS(freg a, freg b):(freg d) -> {
    // fmin d, a, b
    return 0x1e205800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst FABSS(freg a):(freg d) -> {
    // fabs d, a
    return 0x1e20c000 | (a.id << 5) | d.id
}

#target arm64
pub inst ROR64(reg64 a, reg64 s):(reg64 d) -> {
    // ror d, a, s
    return 0x9ac02c00 | (s.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst REV32(reg a):(reg d) -> {
    // rev d, a: the four bytes in the other order
    return 0x5ac00800 | (a.id << 5) | d.id
}

#target arm64
pub inst LDBE32(reg64 p):(reg d) -> {
    // ldr d, [p]; rev d, d: four bytes at p, big endian
    return [0xb9400000 | (p.id << 5) | d.id, 0x5ac00800 | (d.id << 5) | d.id]
}

// --- loads and stores ----------------------------------------------------------------------------------------------

#target arm64
pub inst VSTP(vreg a, vreg b, reg64 base, imm off) -> {
    // stp a, b, [base, #off]: 32 bytes from two registers
    @assert((off.val & 15) == 0 && off.val >= 0 && off.val <= 1008, 'off must be a multiple of 16 in 0..1008')
    return 0xad000000 | (((off.val >> 4) as u32) << 15) | (b.id << 10) | (base.id << 5) | a.id
}

#target arm64
pub inst VSTNP(vreg a, vreg b, reg64 base, imm off) -> {
    // stnp a, b, [base, #off]: the same, for bytes that are not read again soon
    @assert((off.val & 15) == 0 && off.val >= 0 && off.val <= 1008, 'off must be a multiple of 16 in 0..1008')
    return 0xac000000 | (((off.val >> 4) as u32) << 15) | (b.id << 10) | (base.id << 5) | a.id
}

#target arm64
pub inst VLDS(reg64 base):(vreg d) -> {
    // ldr d.s, [base]: four bytes, the rest zero
    return 0xbd400000 | (base.id << 5) | d.id
}

#target arm64
pub inst VLDD(reg64 base):(vreg d) -> {
    // ldr d.d, [base]: eight bytes, the rest zero
    return 0xfd400000 | (base.id << 5) | d.id
}

#target arm64
pub inst VLDHI(vreg lo, reg64 base):(vreg d) -> {
    // ld1 {d.d}[1], [base]: the high eight bytes, the low ones those of lo
    return neon_over(0x4d408400 | (base.id << 5), d.id, lo.id, false)
}

#target arm64
pub inst VLD1R4S(reg64 p):(vreg d) -> {
    // ld1r {d.4s}, [p]: four bytes in every lane
    return 0x4d40c800 | (p.id << 5) | d.id
}

#target arm64
pub inst VSTS(vreg s, reg64 base) -> {
    // str s.s, [base]: the low four bytes
    return 0xbd000000 | (base.id << 5) | s.id
}

#target arm64
pub inst VSTD(vreg s, reg64 base) -> {
    // str s.d, [base]: the low eight bytes
    return 0xfd000000 | (base.id << 5) | s.id
}

#target arm64
pub inst VSTHI(vreg s, reg64 base) -> {
    // st1 {s.d}[1], [base]: the high eight bytes
    return 0x4d008400 | (base.id << 5) | s.id
}

// --- lanes from and to other registers -----------------------------------------------------------------------------

#target arm64
pub inst VDUP16B(reg x):(vreg d) -> {
    // dup d.16b, x
    return 0x4e010c00 | (x.id << 5) | d.id
}

#target arm64
pub inst VDUP8H(reg x):(vreg d) -> {
    // dup d.8h, x
    return 0x4e020c00 | (x.id << 5) | d.id
}

#target arm64
pub inst VDUP4S(reg x):(vreg d) -> {
    // dup d.4s, x
    return 0x4e040c00 | (x.id << 5) | d.id
}

#target arm64
pub inst VDUPS(freg a):(vreg d) -> {
    // dup d.4s, a.s[0]: a float in every lane
    return 0x4e040400 | (a.id << 5) | d.id
}

#target arm64
pub inst VDUPS3(vreg a):(vreg d) -> {
    // dup d.4s, a.s[3]
    return 0x4e1c0400 | (a.id << 5) | d.id
}

#target arm64
pub inst VDUPB0(vreg a):(vreg d) -> {
    // dup d.8b, a.b[0]
    return 0x0e010400 | (a.id << 5) | d.id
}

#target arm64
pub inst VINSD0(reg x):(vreg d) -> {
    // fmov d.d, x: zeroes the rest of d, so it does not wait for the last value of d
    return 0x9e670000 | (x.id << 5) | d.id
}

#target arm64
pub inst VGETD1(vreg a):(reg64 d) -> {
    // mov d, a.d[1]
    return 0x4e183c00 | (a.id << 5) | d.id
}

// --- order of the lanes --------------------------------------------------------------------------------------------

#target arm64
pub inst VZIP1B(vreg a, vreg b):(vreg d) -> {
    // zip1 d.16b, a.16b, b.16b
    return 0x4e003800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VZIP1H(vreg a, vreg b):(vreg d) -> {
    // zip1 d.8h, a.8h, b.8h
    return 0x4e403800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VZIP1D(vreg a, vreg b):(vreg d) -> {
    // zip1 d.2d, a.2d, b.2d
    return 0x4ec03800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VZIP2B(vreg a, vreg b):(vreg d) -> {
    // zip2 d.16b, a.16b, b.16b
    return 0x4e007800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VZIP2H(vreg a, vreg b):(vreg d) -> {
    // zip2 d.8h, a.8h, b.8h
    return 0x4e407800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VZIP2D(vreg a, vreg b):(vreg d) -> {
    // zip2 d.2d, a.2d, b.2d
    return 0x4ec07800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUZP1B(vreg a, vreg b):(vreg d) -> {
    // uzp1 d.16b, a.16b, b.16b
    return 0x4e001800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUZP1H(vreg a, vreg b):(vreg d) -> {
    // uzp1 d.8h, a.8h, b.8h
    return 0x4e401800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUZP2(vreg a, vreg b):(vreg d) -> {
    // uzp2 d.16b, a.16b, b.16b
    return 0x4e005800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUZP1S(vreg a, vreg b):(vreg d) -> {
    // uzp1 d.4s, a.4s, b.4s
    return 0x4e801800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUZP2S(vreg a, vreg b):(vreg d) -> {
    // uzp2 d.4s, a.4s, b.4s
    return 0x4e805800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VEXT(vreg a, vreg b, imm n):(vreg d) -> {
    // ext d.16b, a.16b, b.16b, #n: the bytes from n on of a, then those of b
    return 0x6e000000 | (b.id << 16) | (n.val as u32 << 11) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN1B(vreg a, vreg b):(vreg d) -> {
    // trn1 d.16b, a.16b, b.16b
    return 0x4e002800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN1H(vreg a, vreg b):(vreg d) -> {
    // trn1 d.8h, a.8h, b.8h
    return 0x4e402800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN1S(vreg a, vreg b):(vreg d) -> {
    // trn1 d.4s, a.4s, b.4s
    return 0x4e802800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN1D(vreg a, vreg b):(vreg d) -> {
    // trn1 d.2d, a.2d, b.2d
    return 0x4ec02800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN2B(vreg a, vreg b):(vreg d) -> {
    // trn2 d.16b, a.16b, b.16b
    return 0x4e006800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN2H(vreg a, vreg b):(vreg d) -> {
    // trn2 d.8h, a.8h, b.8h
    return 0x4e406800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN2S(vreg a, vreg b):(vreg d) -> {
    // trn2 d.4s, a.4s, b.4s
    return 0x4e806800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTRN2D(vreg a, vreg b):(vreg d) -> {
    // trn2 d.2d, a.2d, b.2d
    return 0x4ec06800 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VTBL(vreg t, vreg idx):(vreg d) -> {
    // tbl d.16b, {t.16b}, idx.16b: the bytes of t that idx names
    return 0x4e000000 | (idx.id << 16) | (t.id << 5) | d.id
}

// --- wider and narrower lanes --------------------------------------------------------------------------------------

#target arm64
pub inst VUXTL8(vreg a):(vreg d) -> {
    // uxtl d.8h, a.8b
    return 0x2f08a400 | (a.id << 5) | d.id
}

#target arm64
pub inst VUXTL2(vreg a):(vreg d) -> {
    // uxtl2 d.8h, a.16b
    return 0x6f08a400 | (a.id << 5) | d.id
}

#target arm64
pub inst VUXTL16(vreg a):(vreg d) -> {
    // uxtl d.4s, a.4h
    return 0x2f10a400 | (a.id << 5) | d.id
}

#target arm64
pub inst VUXTL16H(vreg a):(vreg d) -> {
    // uxtl2 d.4s, a.8h
    return 0x6f10a400 | (a.id << 5) | d.id
}

#target arm64
pub inst VSXTLH(vreg a):(vreg d) -> {
    // sxtl d.4s, a.4h
    return 0x0f10a400 | (a.id << 5) | d.id
}

#target arm64
pub inst VSXTLH2(vreg a):(vreg d) -> {
    // sxtl2 d.4s, a.8h
    return 0x4f10a400 | (a.id << 5) | d.id
}

#target arm64
pub inst VUSHLL(vreg a, imm n):(vreg d) -> {
    // ushll d.8h, a.8b, #n
    return 0x2f00a400 | ((8 + n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUSHLL2(vreg a, imm n):(vreg d) -> {
    // ushll2 d.8h, a.16b, #n
    return 0x6f00a400 | ((8 + n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VXTN(vreg a):(vreg d) -> {
    // xtn d.8b, a.8h
    return 0x0e212800 | (a.id << 5) | d.id
}

#target arm64
pub inst VXTN2(vreg acc, vreg a):(vreg d, arm64.V31 _) -> {
    // xtn2 d.16b, a.8h, the low half kept from acc
    return neon_over(0x4e212800 | (a.id << 5), d.id, acc.id, d.id == a.id)
}

#target arm64
pub inst VUQXTN(vreg a):(vreg d) -> {
    // uqxtn d.8b, a.8h
    return 0x2e214800 | (a.id << 5) | d.id
}

#target arm64
pub inst VUQXTN2(vreg acc, vreg a):(vreg d, arm64.V31 _) -> {
    // uqxtn2 d.16b, a.8h, the low half kept from acc
    return neon_over(0x6e214800 | (a.id << 5), d.id, acc.id, d.id == a.id)
}

#target arm64
pub inst VSQXTUNH(vreg a):(vreg d) -> {
    // sqxtun d.8b, a.8h
    return 0x2e212800 | (a.id << 5) | d.id
}

#target arm64
pub inst VSQXTUNS(vreg a):(vreg d) -> {
    // sqxtun d.4h, a.4s
    return 0x2e612800 | (a.id << 5) | d.id
}

#target arm64
pub inst VSQXTUNS2(vreg acc, vreg a):(vreg d, arm64.V31 _) -> {
    // sqxtun2 d.8h, a.4s, the low half kept from acc
    return neon_over(0x6e612800 | (a.id << 5), d.id, acc.id, d.id == a.id)
}

#target arm64
pub inst VRSHRN(vreg a, imm n):(vreg d) -> {
    // rshrn d.8b, a.8h, #n: (a + half) >> n
    return 0x0f008c00 | ((16 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQSHRUN(vreg a, imm n):(vreg d) -> {
    // sqshrun d.4h, a.4s, #n
    return 0x2f008400 | ((32 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQSHRUN2(vreg acc, vreg a, imm n):(vreg d, arm64.V31 _) -> {
    // sqshrun2 d.8h, a.4s, #n, the low half kept from acc
    return neon_over(0x6f008400 | ((32 - n.val as u32) << 16) | (a.id << 5), d.id, acc.id, d.id == a.id)
}

#target arm64
pub inst VSQXTNP(vreg lo, vreg hi):(vreg d, arm64.V31 _) -> {
    // sqxtn d.4h, lo.4s; sqxtn2 d.8h, hi.4s
    return neon_halves(0x0e614800 | (lo.id << 5), 0x4e614800 | (hi.id << 5), d.id, d.id == hi.id)
}

#target arm64
pub inst VSQXTUNP(vreg lo, vreg hi):(vreg d, arm64.V31 _) -> {
    // sqxtun d.8b, lo.8h; sqxtun2 d.16b, hi.8h
    return neon_halves(0x2e212800 | (lo.id << 5), 0x6e212800 | (hi.id << 5), d.id, d.id == hi.id)
}

#target arm64
pub inst VSQSHRNP(vreg lo, vreg hi, imm n):(vreg d, arm64.V31 _) -> {
    // sqshrn d.8b, lo.8h, #n; sqshrn2 d.16b, hi.8h, #n
    u32 shift = (16 - n.val as u32) << 16
    return neon_halves(0x0f009400 | shift | (lo.id << 5), 0x4f009400 | shift | (hi.id << 5), d.id, d.id == hi.id)
}

#target arm64
pub inst VSQSHRUNP(vreg lo, vreg hi, imm n):(vreg d, arm64.V31 _) -> {
    // sqshrun d.8b, lo.8h, #n; sqshrun2 d.16b, hi.8h, #n
    u32 shift = (16 - n.val as u32) << 16
    return neon_halves(0x2f008400 | shift | (lo.id << 5), 0x6f008400 | shift | (hi.id << 5), d.id, d.id == hi.id)
}

#target arm64
pub inst VRADDHN(vreg a, vreg b):(vreg d) -> {
    // raddhn d.8b, a.8h, b.8h: the high byte of a + b + 128, the upper half of d is zero
    return 0x2e204000 | (b.id << 16) | (a.id << 5) | d.id
}

// --- shifts --------------------------------------------------------------------------------------------------------

#target arm64
pub inst VSHL8H(vreg a, imm n):(vreg d) -> {
    // shl d.8h, a.8h, #n
    return 0x4f005400 | ((16 + n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSHL4S(vreg a, imm n):(vreg d) -> {
    // shl d.4s, a.4s, #n
    return 0x4f005400 | ((32 + n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUSHR16B(vreg a, imm n):(vreg d) -> {
    // ushr d.16b, a.16b, #n
    return 0x6f000400 | ((16 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUSHR8H(vreg a, imm n):(vreg d) -> {
    // ushr d.8h, a.8h, #n
    return 0x6f000400 | ((32 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSSHR16B(vreg a, imm n):(vreg d) -> {
    // sshr d.16b, a.16b, #n
    return 0x4f000400 | ((16 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSSHR8H(vreg a, imm n):(vreg d) -> {
    // sshr d.8h, a.8h, #n
    return 0x4f000400 | ((32 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSSHR4S(vreg a, imm n):(vreg d) -> {
    // sshr d.4s, a.4s, #n
    return 0x4f000400 | ((64 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSRSHR16B(vreg a, imm n):(vreg d) -> {
    // srshr d.16b, a.16b, #n: (a + half) >> n
    return 0x4f002400 | ((16 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSRSHR4S(vreg a, imm n):(vreg d) -> {
    // srshr d.4s, a.4s, #n: (a + half) >> n
    return 0x4f002400 | ((64 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VURSHR8H(vreg a, imm n):(vreg d) -> {
    // urshr d.8h, a.8h, #n: (a + half) >> n
    return 0x6f002400 | ((32 - n.val as u32) << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUSRA8(vreg a):(vreg d) -> {
    // d = a + (a >> 8) in lanes of 16 bits: usra d.8h, a.8h, #8 when d is a
    if d.id == a.id { return 0x6f181400 | (a.id << 5) | d.id }
    return [0x6f180400 | (a.id << 5) | d.id, 0x4e608400 | (a.id << 16) | (d.id << 5) | d.id]
}

// --- sums and products ---------------------------------------------------------------------------------------------

#target arm64
pub inst VUADDL(vreg a, vreg b):(vreg d) -> {
    // uaddl d.8h, a.8b, b.8b
    return 0x2e200000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUADDW(vreg a, vreg b):(vreg d) -> {
    // uaddw d.8h, a.8h, b.8b
    return 0x2e201000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUSUBL(vreg a, vreg b):(vreg d) -> {
    // usubl d.8h, a.8b, b.8b
    return 0x2e202000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUSUBW(vreg a, vreg b):(vreg d) -> {
    // usubw d.8h, a.8h, b.8b
    return 0x2e203000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUADDLV(vreg a):(vreg d) -> {
    // uaddlv d.h, a.8b: the sum of the eight bytes
    return 0x2e303800 | (a.id << 5) | d.id
}

#target arm64
pub inst VUHADD(vreg a, vreg b):(vreg d) -> {
    // uhadd d.16b, a.16b, b.16b: (a + b) >> 1
    return 0x6e200400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUQADD(vreg a, vreg b):(vreg d) -> {
    // uqadd d.16b, a.16b, b.16b
    return 0x6e200c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQADD16B(vreg a, vreg b):(vreg d) -> {
    // sqadd d.16b, a.16b, b.16b
    return 0x4e200c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQADD8H(vreg a, vreg b):(vreg d) -> {
    // sqadd d.8h, a.8h, b.8h
    return 0x4e600c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQSUB(vreg a, vreg b):(vreg d) -> {
    // sqsub d.16b, a.16b, b.16b
    return 0x4e202c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUMULL(vreg a, vreg b):(vreg d) -> {
    // umull d.8h, a.8b, b.8b
    return 0x2e20c000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUMULL2(vreg a, vreg b):(vreg d) -> {
    // umull2 d.8h, a.16b, b.16b
    return 0x6e20c000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSMULLB(vreg a, vreg b):(vreg d) -> {
    // smull d.8h, a.8b, b.8b
    return 0x0e20c000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSMULLB2(vreg a, vreg b):(vreg d) -> {
    // smull2 d.8h, a.16b, b.16b
    return 0x4e20c000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSMULLH(vreg a, vreg b):(vreg d) -> {
    // smull d.4s, a.4h, b.4h
    return 0x0e60c000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSMULLH2(vreg a, vreg b):(vreg d) -> {
    // smull2 d.4s, a.8h, b.8h
    return 0x4e60c000 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQDMULH8H(vreg a, vreg b):(vreg d) -> {
    // sqdmulh d.8h, a.8h, b.8h: a * b * 2 >> 16
    return 0x4e60b400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VSQDMULH4S(vreg a, vreg b):(vreg d) -> {
    // sqdmulh d.4s, a.4s, b.4s: a * b * 2 >> 32
    return 0x4ea0b400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VMUL4SE(vreg a, vreg k, imm i):(vreg d) -> {
    // mul d.4s, a.4s, k.s[i]
    @assert(i.val >= 0 && i.val < 4, 'i must be 0..3')
    u32 lane = i.val as u32
    return 0x4f808000 | ((lane & 1) << 21) | (k.id << 16) | ((lane >> 1) << 11) | (a.id << 5) | d.id
}

#target arm64
pub inst VUMLAL(vreg acc, vreg a, vreg b):(vreg d, arm64.V31 _) -> {
    // d = acc + a * b: umlal d.8h, a.8b, b.8b
    return neon_over(0x2e208000 | (b.id << 16) | (a.id << 5), d.id, acc.id, d.id == a.id || d.id == b.id)
}

#target arm64
pub inst VUMLAL2(vreg acc, vreg a, vreg b):(vreg d, arm64.V31 _) -> {
    // d = acc + a * b: umlal2 d.8h, a.16b, b.16b
    return neon_over(0x6e208000 | (b.id << 16) | (a.id << 5), d.id, acc.id, d.id == a.id || d.id == b.id)
}

#target arm64
pub inst VSMLALH(vreg acc, vreg a, vreg b):(vreg d, arm64.V31 _) -> {
    // d = acc + a * b: smlal d.4s, a.4h, b.4h
    return neon_over(0x0e608000 | (b.id << 16) | (a.id << 5), d.id, acc.id, d.id == a.id || d.id == b.id)
}

#target arm64
pub inst VSMLALH2(vreg acc, vreg a, vreg b):(vreg d, arm64.V31 _) -> {
    // d = acc + a * b: smlal2 d.4s, a.8h, b.8h
    return neon_over(0x4e608000 | (b.id << 16) | (a.id << 5), d.id, acc.id, d.id == a.id || d.id == b.id)
}

#target arm64
pub inst VMLA16(vreg acc, vreg a, vreg b):(vreg d) -> {
    // d = acc + a * b in lanes of 16 bits: mla d.8h, a.8h, b.8h when d is acc
    if d.id == acc.id { return 0x4e609400 | (b.id << 16) | (a.id << 5) | d.id }
    return [0x4e609c00 | (b.id << 16) | (a.id << 5) | d.id, 0x4e608400 | (acc.id << 16) | (d.id << 5) | d.id]
}

// --- comparisons and bits ------------------------------------------------------------------------------------------

#target arm64
pub inst VUMAX16B(vreg a, vreg b):(vreg d) -> {
    // umax d.16b, a.16b, b.16b
    return 0x6e206400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUMIN8H(vreg a, vreg b):(vreg d) -> {
    // umin d.8h, a.8h, b.8h
    return 0x6e606c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUMIN4S(vreg a, vreg b):(vreg d) -> {
    // umin d.4s, a.4s, b.4s
    return 0x6ea06c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUMAXP(vreg a, vreg b):(vreg d) -> {
    // umaxp d.4s, a.4s, b.4s: the larger of each two lanes, those of a in the lower half
    return 0x6ea0a400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VUABD(vreg a, vreg b):(vreg d) -> {
    // uabd d.16b, a.16b, b.16b: the difference without its sign
    return 0x6e207400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VCMHS(vreg a, vreg b):(vreg d) -> {
    // cmhs d.16b, a.16b, b.16b: a >= b, unsigned
    return 0x6e203c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VCMHI(vreg a, vreg b):(vreg d) -> {
    // cmhi d.16b, a.16b, b.16b: a > b, unsigned
    return 0x6e203400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VCMHI4H(vreg a, vreg b):(vreg d) -> {
    // cmhi d.4h, a.4h, b.4h: a > b, unsigned
    return 0x2e603400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VMVN(vreg a):(vreg d) -> {
    // mvn d.16b, a.16b
    return 0x6e205800 | (a.id << 5) | d.id
}

#target arm64
pub inst VBIC(vreg a, vreg b):(vreg d) -> {
    // bic d.16b, a.16b, b.16b: a & ~b
    return 0x4e601c00 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VBSL(vreg mask, vreg a, vreg b):(vreg d) -> {
    // the bits of a where mask is set and of b elsewhere: bsl over the mask, bif over a or bit over b
    if d.id == a.id { return 0x6ee01c00 | (mask.id << 16) | (b.id << 5) | d.id }
    if d.id == b.id { return 0x6ea01c00 | (mask.id << 16) | (a.id << 5) | d.id }
    return neon_over(0x6e601c00 | (b.id << 16) | (a.id << 5), d.id, mask.id, false)
}

// --- floats, four in a register ------------------------------------------------------------------------------------

#target arm64
pub inst VFMAX4S(vreg a, vreg b):(vreg d) -> {
    // fmax d.4s, a.4s, b.4s: keeps a NaN, as f32::clamp does
    return 0x4e20f400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VFMIN4S(vreg a, vreg b):(vreg d) -> {
    // fmin d.4s, a.4s, b.4s: keeps a NaN
    return 0x4ea0f400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VFMAXNM(vreg a, vreg b):(vreg d) -> {
    // fmaxnm d.4s, a.4s, b.4s: a NaN gives the other operand, as f32::max does
    return 0x4e20c400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VFMINNM(vreg a, vreg b):(vreg d) -> {
    // fminnm d.4s, a.4s, b.4s: a NaN gives the other operand, as f32::min does
    return 0x4ea0c400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VFABS(vreg a):(vreg d) -> {
    // fabs d.4s, a.4s
    return 0x4ea0f800 | (a.id << 5) | d.id
}

#target arm64
pub inst VFCMGT(vreg a, vreg b):(vreg d) -> {
    // fcmgt d.4s, a.4s, b.4s: all bits of the lanes where a > b, none elsewhere and for NaN
    return 0x6ea0e400 | (b.id << 16) | (a.id << 5) | d.id
}

#target arm64
pub inst VFCMGTZ(vreg a):(vreg d) -> {
    // fcmgt d.4s, a.4s, #0.0
    return 0x4ea0c800 | (a.id << 5) | d.id
}

#target arm64
pub inst VFCMLTZ(vreg a):(vreg d) -> {
    // fcmlt d.4s, a.4s, #0.0
    return 0x4ea0e800 | (a.id << 5) | d.id
}

#target arm64
pub inst VCVTFU(vreg a):(vreg d) -> {
    // fcvtzu d.4s, a.4s: toward zero, saturating, NaN gives 0, as Rust's `as u32`
    return 0x6ea1b800 | (a.id << 5) | d.id
}

#target arm64
pub inst VCVTAU(vreg a):(vreg d) -> {
    // fcvtau d.4s, a.4s: to the nearest, halves up, as roundf; NaN gives 0
    return 0x6e21c800 | (a.id << 5) | d.id
}

// --- lanes and general registers, copies --------------------------------------------------------------------------

#target arm64
pub inst VINS4S(reg x):(vreg d) -> {
    // fmov sD, wN: zeroes the rest of d, so it does not wait for the last write of d as mov d.s[0] does
    return 0x1e270000 | (x.id << 5) | d.id
}

#target arm64
pub inst VGETS(vreg s):(reg d) -> {
    // mov wd, s.s[0]
    return 0x0e043c00 | (s.id << 5) | d.id
}

// sqrt in each float lane, correctly rounded as the scalar fsqrt (fsqrt).
#target arm64
pub inst VFSQRT(vreg a):(vreg d) -> {
    return 0x6ea1f800 | (a.id << 5) | d.id
}

// The float lanes of the signed i32 lanes of a (scvtf).
#target arm64
pub inst VCVTIF(vreg a):(vreg d) -> {
    return 0x4e21d800 | (a.id << 5) | d.id
}

// 128 bytes from src to dst: four ldnp of two q registers, then four stp. All of it is loaded before the first store,
// so the copy is right whenever the 128 bytes at dst start below those at src or 128 bytes or more above them. ldnp
// hints that the source lines are not read again: unlike memmove, a band move then leaves the rest of the frame's data
// in the caches.
#target arm64
pub inst COPY128(reg64 dst, reg64 src):(arm64.V24 _, arm64.V25 _, arm64.V26 _, arm64.V27 _, arm64.V28 _, arm64.V29 _, arm64.V30 _, arm64.V31 _) -> {
    u32 s = src.id << 5
    u32 d = dst.id << 5
    return [0xac406418 | s, 0xac416c1a | s, 0xac42741c | s, 0xac437c1e | s,
        0xad006418 | d, 0xad016c1a | d, 0xad02741c | d, 0xad037c1e | d]
}

#target arm64
pub inst VGETD0(vreg s):(reg64 d) -> {
    // fmov xd, ds
    return 0x9e660000 | (s.id << 5) | d.id
}
