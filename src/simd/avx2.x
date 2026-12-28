mod simd

// The AVX2 instructions of amd64, on 32 byte vectors. Not every x86-64 has them: ask avx2_here first.

// 0 until asked, 1 without it, 2 with it.
int g_avx2 = 0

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

#target amd64
pub fn avx2_here():bool {
    if g_avx2 == 0 { g_avx2 = 1 + avx2_ask() }
    return g_avx2 == 2
}

// push rbx; cpuid; pop rbx: ecx
#target amd64
pub inst CPUID_ECX(amd64.RAX leaf):(amd64.RCX ecx, amd64.RAX _, amd64.RDX _) -> {
    return [0x53, 0x0f, 0xa2, 0x5b]
}

// push rbx; cpuid; mov edx, ebx; pop rbx: ebx, as edx
#target amd64
pub inst CPUID_EBX(amd64.RAX leaf, amd64.RCX part):(amd64.RDX ebx, amd64.RAX _, amd64.RCX _) -> {
    return [0x53, 0x0f, 0xa2, 0x89, 0xda, 0x5b]
}

#target amd64
pub inst XGETBV(amd64.RCX which):(amd64.RAX kept, amd64.RDX _) -> {
    return [0x0f, 0x01, 0xd0]
}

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
pub inst Y_MUL(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xd5, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_MULHUW(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xe4, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_ADD(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xfd, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_OR(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xeb, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_PUNPCKLBW(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x60, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_PUNPCKHBW(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x68, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_PACKUSWB(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x67, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_PUNPCKLWD(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x61, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
pub inst Y_PUNPCKHWD(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0x69, d.id as u8, a.id as u8, b.id as u8)
}

// vpbroadcastw d, s: the lowest u16 lane of s in all of d
#target amd64
pub inst Y_SPLAT(vreg s):(vreg d) -> {
    return avx2_code(2, 1, 0x79, d.id as u8, 0, s.id as u8)
}

// vpsllw d, s, 8: every u16 lane times 256
#target amd64
pub inst Y_UP8(vreg s):(vreg d) -> {
    return code_cat(avx2_code(1, 1, 0x71, 6, d.id as u8, s.id as u8), [0x08])
}

// vpmovzxbw d, [p]; vpermq d, d, 0xd8: sixteen bytes as u16 lanes, in the order that Y_PUNPCKLWD and Y_PUNPCKHWD, which
// take each half of a vector on its own, bring back into that of the bytes
#target amd64
pub inst Y_BYTES(reg64 p):(vreg d) -> {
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
pub inst Y_LOAD {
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
pub inst Y_STORE {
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
pub inst Y_END() -> {
    return [0xc5, 0xf8, 0x77]
}

#target amd64
pub inst Y_XOR(vreg a, vreg b):(vreg d) -> {
    return avx2_code(1, 1, 0xef, d.id as u8, a.id as u8, b.id as u8)
}

// vpshufb d, a, order: in each half the bytes of a that `order` names, 0 for 0x80
#target amd64
pub inst Y_SHUFB(vreg a, vreg order):(vreg d) -> {
    return avx2_code(2, 1, 0x00, d.id as u8, a.id as u8, order.id as u8)
}

// vpbroadcastd d, s and vpbroadcastq d, s: the lowest lane of s in all of d
#target amd64
pub inst Y_SPLAT32(vreg s):(vreg d) -> {
    return avx2_code(2, 1, 0x58, d.id as u8, 0, s.id as u8)
}

#target amd64
pub inst Y_SPLAT64(vreg s):(vreg d) -> {
    return avx2_code(2, 1, 0x59, d.id as u8, 0, s.id as u8)
}

// vmovq d, x: x in the low 64 bits, the rest of all 32 bytes zero. The movq of SSE would leave the upper half as it is, and so
// wait for what was last in the register.
#target amd64
pub inst Y_MOVQ(reg64 x):(vreg d) -> {
    return [0xc4 as u8, (((1 - (d.id >> 3)) << 7) | 0x40 | ((1 - (x.id >> 3)) << 5) | 1) as u8, 0xf9, 0x6e, (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8]
}

// vptest a, a; setne d; movzx d, d: 0 when all of a is
#target amd64
pub inst Y_SOME(vreg a):(reg64 d) -> {
    u8 high = (d.id >> 3) as u8
    u8 low = (d.id & 7) as u8
    [u8] flag = [0x40 | high, 0x0f, 0x95, 0xc0 | low, 0x40 | (high << 2) | high, 0x0f, 0xb6, 0xc0 | (low << 3) | low]
    return code_cat(avx2_code(2, 1, 0x17, a.id as u8, 0, a.id as u8), flag)
}
