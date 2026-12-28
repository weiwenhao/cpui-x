mod render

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

pub asm fx_hash_bytes(u64 hash, anyptr data, int count):u64 {
    u64 seed = 0x517cc1b727220a95
    i64 index = 0
next_byte:
    BGE index, count, done
    u64 left = ROTL64 hash, 5
    u8 octet = LD [data + index]
    u64 right = UEXT octet
    left = XOR left, right
    hash = MUL left, seed
    index = ADD index, 1
    JMP next_byte
done:
    RET hash
}

pub asm fx_hash_u32s(u64 hash, anyptr data, int count):u64 {
    u64 seed = 0x517cc1b727220a95
    i64 index = 0
next_word:
    BGE index, count, done
    u64 left = ROTL64 hash, 5
    u32 bits = LD [data + index * 4]
    u64 right = UEXT bits
    left = XOR left, right
    hash = MUL left, seed
    index = ADD index, 1
    JMP next_word
done:
    RET hash
}

pub asm fx_hash_u64s(u64 hash, anyptr data, int count):u64 {
    u64 seed = 0x517cc1b727220a95
    i64 index = 0
next_word:
    BGE index, count, done
    u64 left = ROTL64 hash, 5
    u64 right = LD [data + index * 8]
    left = XOR left, right
    hash = MUL left, seed
    index = ADD index, 1
    JMP next_word
done:
    RET hash
}

// FxHasher::write of `count` bytes (8-byte words, then the bytes left one at a time) and then
// write_usize(count): a string's hash in one call.
pub asm fx_hash_str(u64 hash, anyptr data, int count):u64 {
    u64 seed = 0x517cc1b727220a95
    i64 words = SAR count, 3
    i64 index = 0
next_word:
    BGE index, words, bytes
    u64 left = ROTL64 hash, 5
    u64 word = LD [data + index * 8]
    left = XOR left, word
    hash = MUL left, seed
    index = ADD index, 1
    JMP next_word
bytes:
    i64 at = SHL words, 3
next_byte:
    BGE at, count, done
    u64 bl = ROTL64 hash, 5
    u8 octet = LD [data + at]
    u64 wide = UEXT octet
    bl = XOR bl, wide
    hash = MUL bl, seed
    at = ADD at, 1
    JMP next_byte
done:
    u64 ll = ROTL64 hash, 5
    ll = XOR ll, count
    hash = MUL ll, seed
    RET hash
}

// The same of a long text, for one that is only compared with hashes from here: four hashes side by side, each of every
// fourth word, so that no word waits for the one before it, as xxHash does; `out` takes them. Whole blocks of 32 bytes
// are read, and how many bytes those are is returned.
asm fx_hash_lanes(anyptr data, int count, anyptr out):int {
    u64 seed = 0x517cc1b727220a95
    u64 a = LD [out]
    u64 b = LD [out + 8]
    u64 c = LD [out + 16]
    u64 d = LD [out + 24]
    i64 at = 0
    i64 last = SUB count, 32
next_block:
    BGT at, last, done
    anyptr p = ADD data, at
    u64 w = LD [p]
    a = ROTL64 a, 5
    a = XOR a, w
    a = MUL a, seed
    w = LD [p + 8]
    b = ROTL64 b, 5
    b = XOR b, w
    b = MUL b, seed
    w = LD [p + 16]
    c = ROTL64 c, 5
    c = XOR c, w
    c = MUL c, seed
    w = LD [p + 24]
    d = ROTL64 d, 5
    d = XOR d, w
    d = MUL d, seed
    at = ADD at, 32
    JMP next_block
done:
    [out] = ST a
    [out + 8] = ST b
    [out + 16] = ST c
    [out + 24] = ST d
    RET at
}

pub fn fx_hash_text(anyptr data, int count):u64 {
    [u64; 4] lanes = [0, 1, 2, 3]
    var read = 0
    if count >= 256 { read = fx_hash_lanes(data, count, &lanes[0] as anyptr) }
    var hash = fx_hash_u64s(count as u64, &lanes[0] as anyptr, 4)
    return fx_hash_str(hash, (data as int + read) as anyptr, count - read)
}

asm fnv1a_font_slots(u64 hash, anyptr loaded, anyptr data, anyptr units, int stride, int count):u64 {
    u64 prime = 1099511628211
    i64 offset = 0
next_slot:
    BLE count, 0, done
    u8 present = LD [loaded + offset]
    u64 flag = UEXT present
    hash = XOR hash, flag
    hash = MUL hash, prime
    BEQ flag, 0, advance
    anyptr face = LEA [data + offset]
    u64 address = LD [face]
    u64 length = LD [face + 8]
    anyptr metrics = LEA [units + offset]
    u64 scale = LD [metrics]
    u64 glyphs = LD [metrics + 8]
    hash = XOR hash, address
    hash = MUL hash, prime
    hash = XOR hash, length
    hash = MUL hash, prime
    hash = XOR hash, scale
    hash = MUL hash, prime
    hash = XOR hash, glyphs
    hash = MUL hash, prime
advance:
    offset = ADD offset, stride
    count = SUB count, 1
    JMP next_slot
done:
    RET hash
}

// Nax x-mode inline asm hot path for the canvas raster pipeline.
// Writes count u32 pixels at dst, using 128-bit vector stores (u32x4) for
// groups of four pixels plus a scalar tail. This is the same kernel shape as
// CPUI's wide::fill spans, used by every opaque canvas fill/rect/rounded fill.
#target riscv64
asm fill_row(anyptr dst, int count, u32 value):int {
    stack [u32; 4] spread
    anyptr sp = LEA spread
    [sp] = ST value
    [sp + 4] = ST value
    [sp + 8] = ST value
    [sp + 12] = ST value
    u32x4 v = VLD [sp]
    i64 i = 0
bulk:
    i64 remaining = SUB count, i
    BLT remaining, 16, vec
    anyptr block = LEA [dst + i * 4]
    [block] = VST v
    [block + 16] = VST v
    [block + 32] = VST v
    [block + 48] = VST v
    i = ADD i, 16
    JMP bulk
vec:
    i64 left = SUB count, i
    BLT left, 4, tail
    [dst + i * 4] = VST v
    i = ADD i, 4
    JMP vec
tail:
    BGE i, count, done
    [dst + i * 4] = ST value
    i = ADD i, 1
    JMP tail
done:
    RET i
}

// `rows` rows of fill_u32, `stride` bytes apart.
#target riscv64
pub fn fill_rows(anyptr dst, int count, u32 value, int rows, int stride):int {
    var y = 0
    for y < rows {
        fill_row((dst as int + y * stride) as anyptr, count, value)
        y += 1
    }
    return count
}

pub fn fill_u32(anyptr dst, int count, u32 value):int {
    return fill_rows(dst, count, value, 1, 0)
}

pub fn mix_coverage(anyptr row, anyptr coverage, int count, u32 color, int keep_alpha):int {
    return mix_coverage_rows(row, coverage, count, color, keep_alpha, 1, count, count)
}

// fill_rows on arm64: the first 64 bytes of a row, those between lines of the cache from the next one on, and the last 64
// over pixels already written, each in two stp of the color in all four lanes. Rows of 768 pixels and more take stnp: on an
// M4 that writes 100 GB a second instead of 72, and shorter rows more slowly. Rows without anything between them are one.
// Fewer than sixteen pixels take two stores that overlap: no count of a row's last pixels to branch on.
#target arm64
pub asm fill_rows(anyptr dst, int count, u32 value, int rows, int stride):int {
    u32x4 v = VDUP4S value
    i64 y = 0
    BLE count, 0, done
    i64 nbytes = SHL count, 2
    BLT count, 4, few
    BLT count, 8, four
    BLT count, 16, eight
    BNE nbytes, stride, apart
    BLE rows, 0, done
    nbytes = MUL nbytes, rows
    rows = MOV 1
    i64 last = SUB nbytes, 64
    JMP wide
apart:
    last = SUB nbytes, 64
    BGE count, 768, long
wide:
    BGE y, rows, done
    anyptr end = ADD dst, last
    VSTP v, v, dst, 0
    VSTP v, v, dst, 32
    anyptr p = ADD dst, 64
    p = AND p, -64
    BUGE p, end, final
step:
    VSTP v, v, p, 0
    VSTP v, v, p, 32
    p = ADD p, 64
    BULT p, end, step
final:
    VSTP v, v, end, 0
    VSTP v, v, end, 32
    dst = ADD dst, stride
    y = ADD y, 1
    JMP wide
long:
    BGE y, rows, done
    end = ADD dst, last
    VSTP v, v, dst, 0
    VSTP v, v, dst, 32
    p = ADD dst, 64
    p = AND p, -64
longer:
    VSTNP v, v, p, 0
    VSTNP v, v, p, 32
    p = ADD p, 64
    BULT p, end, longer
    VSTP v, v, end, 0
    VSTP v, v, end, 32
    dst = ADD dst, stride
    y = ADD y, 1
    JMP long
eight:
    BGE y, rows, done
    anyptr half = ADD dst, nbytes
    half = SUB half, 32
    VSTP v, v, dst, 0
    VSTP v, v, half, 0
    dst = ADD dst, stride
    y = ADD y, 1
    JMP eight
four:
    BGE y, rows, done
    anyptr quarter = ADD dst, nbytes
    quarter = SUB quarter, 16
    [dst] = VST v
    [quarter] = VST v
    dst = ADD dst, stride
    y = ADD y, 1
    JMP four
few:
    BGE y, rows, done
    i64 i = 0
pixel:
    [dst + i * 4] = ST value
    i = ADD i, 1
    BLT i, count, pixel
    dst = ADD dst, stride
    y = ADD y, 1
    JMP few
done:
    RET count
}

#target arm64
inst VINS4S(reg x):(vreg d) -> {
    // fmov sD, wN: zeroes the rest of d, so it does not wait for the last write of d as mov d.s[0] does
    return 0x1e270000 | (x.id << 5) | d.id
}

#target arm64
inst VGETS(vreg s):(reg d) -> {
    // mov wd, s.s[0]
    return 0x0e043c00 | (s.id << 5) | d.id
}

// One channel is (source * w + dest * (255 - w) + 128), then v + (v >> 8) and the high byte: the packed 32 bit
// red/blue and alpha/green words of the scalar path hold exactly these 16 bit fields, so every lane here is the
// same arithmetic on u16 lanes, two pixels (eight channels) to a vector.
#target arm64
asm mix_coverage_rows(anyptr row, anyptr coverage, int count, u32 color, int keep_alpha, int rows, int stride, int pitch):int {
    u32 mask = 0x00ff00ff
    u32 bias = 0x00800080
    u32 opaque = 0xff000000
    u32 opacity = SHR color, 24
    u32 source = OR color, opaque
    u32 force = 0
    i64 index = 0
    BLE rows, 0, done
    BLE count, 0, done
    BNE keep_alpha, 0, vecs
    force = OR force, opaque
vecs:
    u32x4 v_force = VDUP4S force
    u32x4 v_src = VDUP4S source
    u16x8 v_s16 = VUXTL8 v_src
    u32x4 v_solid = VOR v_src, v_force
    u16x8 v_255 = VDUP4S mask
    u16x8 v_bias = VDUP4S bias
    u32 opacity16 = MUL opacity, 0x10001
    u16x8 v_opacity = VDUP4S opacity16
    // tbl indices that spread the coverage byte of each pixel over its four u16 channels, 0xff gives zero
    u32 i0 = 0xff00ff00
    u32 i1 = 0xff01ff01
    u32 i2 = 0xff02ff02
    u32 i3 = 0xff03ff03
    u32x4 x0 = VDUP4S i0
    u32x4 x1 = VDUP4S i1
    u32x4 x2 = VDUP4S i2
    u32x4 x3 = VDUP4S i3
    u32x4 v_idx_lo = VZIP1D x0, x1
    u32x4 v_idx_hi = VZIP1D x2, x3
    i64 end4 = SHR count, 2
    end4 = SHL end4, 2
    i64 end8 = SHR count, 3
    end8 = SHL end8, 3
    i64 all_ones = -1
start:
    index = 0
    BNE opacity, 255, bulk
    BLT count, 8, opaque_short
    // The row's last eight pixels, blended now from the row as it is and stored after the loop: they overlap its
    // last block, which stores the same values there, so no pixel of the row is left to blend one at a time.
    i64 last8 = SUB count, 8
    i64 lq = LD [coverage + last8]
    u32x4 lw = VINSD0 lq
    u32x4 lz = VZIP1B lw, lw
    u32x4 llo = VZIP1H lz, lz
    u32x4 lhi = VZIP2H lz, lz
    anyptr lp = LEA [row + last8 * 4]
    u32x4 ld0 = VLD [lp]
    u32x4 ld1 = VLD [lp + 16]
    u32x4 li0 = VMVN llo
    u32x4 li1 = VMVN lhi
    u16x8 la0 = VUMULL v_src, llo
    u16x8 la1 = VUMULL2 v_src, llo
    la0 = VUMLAL la0, ld0, li0
    la1 = VUMLAL2 la1, ld0, li0
    u16x8 lk0 = VURSHR8H la0, 8
    u16x8 lk1 = VURSHR8H la1, 8
    u32x4 lr0lo = VRADDHN la0, lk0
    u32x4 lr0hi = VRADDHN la1, lk1
    u32x4 last_lo = VZIP1D lr0lo, lr0hi
    last_lo = VOR last_lo, v_force
    u16x8 lc0 = VUMULL v_src, lhi
    u16x8 lc1 = VUMULL2 v_src, lhi
    lc0 = VUMLAL lc0, ld1, li1
    lc1 = VUMLAL2 lc1, ld1, li1
    u16x8 lm0 = VURSHR8H lc0, 8
    u16x8 lm1 = VURSHR8H lc1, 8
    u32x4 lr1lo = VRADDHN lc0, lm0
    u32x4 lr1hi = VRADDHN lc1, lm1
    u32x4 last_hi = VZIP1D lr1lo, lr1hi
    last_hi = VOR last_hi, v_force
bulk8:
    BGE index, end8, last8_store
    i64 oq8 = LD [coverage + index]
    BEQ oq8, 0, zero8
    BEQ oq8, all_ones, solid8
    u32x4 ow8 = VINSD0 oq8
    u32x4 oz = VZIP1B ow8, ow8
    u32x4 w8lo = VZIP1H oz, oz
    u32x4 w8hi = VZIP2H oz, oz
    anyptr odp8 = LEA [row + index * 4]
    u32x4 od0 = VLD [odp8]
    u32x4 od1 = VLD [odp8 + 16]
    u32x4 oi0 = VMVN w8lo
    u32x4 oi1 = VMVN w8hi
    // u = s * w + d * (255 - w), the channel is the high byte of u + ((u + 128) >> 8) + 128
    u16x8 a0 = VUMULL v_src, w8lo
    u16x8 a1 = VUMULL2 v_src, w8lo
    a0 = VUMLAL a0, od0, oi0
    a1 = VUMLAL2 a1, od0, oi0
    u16x8 k0 = VURSHR8H a0, 8
    u16x8 k1 = VURSHR8H a1, 8
    u32x4 r0lo = VRADDHN a0, k0
    u32x4 r0hi = VRADDHN a1, k1
    u32x4 r0 = VZIP1D r0lo, r0hi
    r0 = VOR r0, v_force
    [odp8] = VST r0
    u16x8 c0 = VUMULL v_src, w8hi
    u16x8 c1 = VUMULL2 v_src, w8hi
    c0 = VUMLAL c0, od1, oi1
    c1 = VUMLAL2 c1, od1, oi1
    u16x8 m0 = VURSHR8H c0, 8
    u16x8 m1 = VURSHR8H c1, 8
    u32x4 r1lo = VRADDHN c0, m0
    u32x4 r1hi = VRADDHN c1, m1
    u32x4 r1 = VZIP1D r1lo, r1hi
    r1 = VOR r1, v_force
    [odp8 + 16] = VST r1
    index = ADD index, 8
    JMP bulk8
solid8:
    anyptr osp8 = LEA [row + index * 4]
    [osp8] = VST v_solid
    [osp8 + 16] = VST v_solid
    index = ADD index, 8
    JMP bulk8
zero8:
    BEQ force, 0, zero8_next
    anyptr ozp8 = LEA [row + index * 4]
    u32x4 ozd0 = VLD [ozp8]
    u32x4 ozd1 = VLD [ozp8 + 16]
    ozd0 = VOR ozd0, v_force
    ozd1 = VOR ozd1, v_force
    [ozp8] = VST ozd0
    [ozp8 + 16] = VST ozd1
zero8_next:
    index = ADD index, 8
    JMP bulk8
last8_store:
    index = count
    [lp] = VST last_lo
    [lp + 16] = VST last_hi
    JMP next_row
opaque_short:
    // Four to seven pixels: the first four and the last four, both blended from the row as it is, so the pixels
    // where they overlap are stored twice with the same values.
    BLT count, 4, pixel
    i64 last4 = SUB count, 4
    u32 sq0 = LD [coverage]
    u32 sq1 = LD [coverage + last4]
    u32x4 sw0 = VINS4S sq0
    u32x4 sw1 = VINS4S sq1
    u32x4 sz0 = VZIP1B sw0, sw0
    u32x4 sz1 = VZIP1B sw1, sw1
    u32x4 sl0 = VZIP1H sz0, sz0
    u32x4 sl1 = VZIP1H sz1, sz1
    anyptr sp1 = LEA [row + last4 * 4]
    u32x4 sd0 = VLD [row]
    u32x4 sd1 = VLD [sp1]
    u32x4 si0 = VMVN sl0
    u32x4 si1 = VMVN sl1
    u16x8 sa0 = VUMULL v_src, sl0
    u16x8 sa1 = VUMULL2 v_src, sl0
    sa0 = VUMLAL sa0, sd0, si0
    sa1 = VUMLAL2 sa1, sd0, si0
    u16x8 sk0 = VURSHR8H sa0, 8
    u16x8 sk1 = VURSHR8H sa1, 8
    u32x4 sr0lo = VRADDHN sa0, sk0
    u32x4 sr0hi = VRADDHN sa1, sk1
    u32x4 first4 = VZIP1D sr0lo, sr0hi
    first4 = VOR first4, v_force
    u16x8 sb0 = VUMULL v_src, sl1
    u16x8 sb1 = VUMULL2 v_src, sl1
    sb0 = VUMLAL sb0, sd1, si1
    sb1 = VUMLAL2 sb1, sd1, si1
    u16x8 sm0 = VURSHR8H sb0, 8
    u16x8 sm1 = VURSHR8H sb1, 8
    u32x4 sr1lo = VRADDHN sb0, sm0
    u32x4 sr1hi = VRADDHN sb1, sm1
    u32x4 final4 = VZIP1D sr1lo, sr1hi
    final4 = VOR final4, v_force
    [row] = VST first4
    [sp1] = VST final4
    index = count
    JMP next_row
bulk:
    BGE index, end4, pixel
    u32 quad = LD [coverage + index]
    BNE quad, 0, scaled
    BEQ force, 0, quad_next
    anyptr zp = LEA [row + index * 4]
    u32x4 zd = VLD [zp]
    zd = VOR zd, v_force
    [zp] = VST zd
quad_next:
    index = ADD index, 4
    JMP bulk
scaled:
    u32x4 w = VINS4S quad
    u16x8 wlo = VTBL w, v_idx_lo
    u16x8 whi = VTBL w, v_idx_hi
    wlo = VMUL wlo, v_opacity
    whi = VMUL whi, v_opacity
    wlo = VADD wlo, v_bias
    whi = VADD whi, v_bias
    u16x8 klo = VUSHR8H wlo, 8
    u16x8 khi = VUSHR8H whi, 8
    wlo = VADD wlo, klo
    whi = VADD whi, khi
    wlo = VUSHR8H wlo, 8
    whi = VUSHR8H whi, 8
    anyptr dp = LEA [row + index * 4]
    u32x4 d = VLD [dp]
    u16x8 dlo = VUXTL8 d
    u16x8 dhi = VUXTL2 d
    u16x8 ilo = VSUB v_255, wlo
    u16x8 ihi = VSUB v_255, whi
    u16x8 slo = VMUL v_s16, wlo
    u16x8 shi = VMUL v_s16, whi
    dlo = VMUL dlo, ilo
    dhi = VMUL dhi, ihi
    slo = VADD slo, dlo
    shi = VADD shi, dhi
    slo = VADD slo, v_bias
    shi = VADD shi, v_bias
    u16x8 clo = VUSHR8H slo, 8
    u16x8 chi = VUSHR8H shi, 8
    slo = VADD slo, clo
    shi = VADD shi, chi
    u32x4 res = VUZP2 slo, shi
    res = VOR res, v_force
    [dp] = VST res
    index = ADD index, 4
    JMP bulk
pixel:
    BGE index, count, next_row
    u8 octet = LD [coverage + index]
    u32 weight = UEXT octet
    BEQ weight, 0, empty
    BEQ opacity, 255, blend
    weight = MUL weight, opacity
    weight = ADD weight, 128
    u32 correction = SHR weight, 8
    weight = ADD weight, correction
    weight = SHR weight, 8
blend:
    BEQ weight, 255, solid
    u32x4 tw = VINS4S weight
    u16x8 twl = VTBL tw, v_idx_lo
    u32 dst = LD [row + index * 4]
    u32x4 td = VINS4S dst
    u16x8 tdl = VUXTL8 td
    u16x8 til = VSUB v_255, twl
    u16x8 tsl = VMUL v_s16, twl
    tdl = VMUL tdl, til
    tsl = VADD tsl, tdl
    tsl = VADD tsl, v_bias
    u16x8 tcl = VUSHR8H tsl, 8
    tsl = VADD tsl, tcl
    u32x4 tr = VUZP2 tsl, tsl
    u32 result = VGETS tr
    result = OR result, force
    JMP store
empty:
    BEQ force, 0, advance
    result = LD [row + index * 4]
    result = OR result, force
    JMP store
solid:
    result = VGETS v_solid
store:
    [row + index * 4] = ST result
advance:
    index = ADD index, 1
    JMP pixel
next_row:
    rows = SUB rows, 1
    BEQ rows, 0, done
    row = LEA [row + stride * 4]
    coverage = LEA [coverage + pitch]
    JMP start
done:
    RET index
}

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

// The SSE2 ops of the amd64 pixel loops, which every x86-64 has.
#target amd64
inst PUNPCKLBW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x60, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst PUNPCKHBW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x68, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst PUNPCKLWD(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x61, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst PUNPCKHWD(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x69, d.id as u8, a.id as u8, b.id as u8)
}

// the unsigned u16 lanes of a and b to bytes, saturated: a's eight then b's
#target amd64
inst PACKUSWB(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x67, d.id as u8, a.id as u8, b.id as u8)
}

// the high 16 bits of each u16 lane product
#target amd64
inst PMULHUW(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0xe4, d.id as u8, a.id as u8, b.id as u8)
}

// movd d, x: x in the low 32 bits, the rest of d zero
#target amd64
inst VINS4S(reg x):(vreg d) -> {
    u8 r = (0x40 | ((d.id >> 3) << 2) | (x.id >> 3)) as u8
    u8 m = (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8
    return [0x66, r, 0x0f, 0x6e, m]
}

// movd d, s: the low 32 bits of s
#target amd64
inst VGETS(vreg s):(reg d) -> {
    u8 r = (0x40 | ((s.id >> 3) << 2) | (d.id >> 3)) as u8
    u8 m = (0xc0 | ((s.id & 7) << 3) | (d.id & 7)) as u8
    return [0x66, r, 0x0f, 0x7e, m]
}

// movq d, x: x in the low 64 bits, the rest of d zero
#target amd64
inst VMOVQ(reg64 x):(vreg d) -> {
    u8 r = (0x48 | ((d.id >> 3) << 2) | (x.id >> 3)) as u8
    u8 m = (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8
    return [0x66, r, 0x0f, 0x6e, m]
}

// movd d, x; pshufd d, d, 0: x in every 32 bit lane
#target amd64
inst VSPLAT(reg x):(vreg d) -> {
    u8 r = (0x40 | ((d.id >> 3) << 2) | (x.id >> 3)) as u8
    u8 m = (0xc0 | ((d.id & 7) << 3) | (x.id & 7)) as u8
    return code_cat([0x66, r, 0x0f, 0x6e, m], code_cat(sse_code(0x70, d.id as u8, d.id as u8), [0x00]))
}

// rep stosd: `n` times `v` from `p` on.
#target amd64
inst REP_STOSD(amd64.RDI p, amd64.RCX n, amd64.RAX v):(amd64.RDI end, amd64.RCX _) -> {
    return [0xf3 as u8, 0xab]
}

// fill_rows on amd64: rows of 512 pixels and more go to rep stosd, which takes cache lines over without reading them
// first (half the time where the rows are in no cache). Others: the color in all four lanes from a register (four stores and a 16 byte load of them would
// wait for the stores to reach the cache), 64 bytes a step, then the last 64 over pixels already written; fewer than
// sixteen pixels take stores that overlap, fewer than four go one by one.
#target amd64
pub asm fill_rows(anyptr dst, int count, u32 value, int rows, int stride):int {
    u32x4 v = VSPLAT value
    i64 y = 0
    BLE count, 0, done
    i64 nbytes = SHL count, 2
    BLT count, 4, few
    BLT count, 8, four
    BLT count, 16, eight
    BGE count, 512, long
    i64 last = SUB nbytes, 64
wide:
    BGE y, rows, done
    i64 at = 0
    BEQ last, 0, final
step:
    anyptr block = ADD dst, at
    [block] = VST v
    [block + 16] = VST v
    [block + 32] = VST v
    [block + 48] = VST v
    at = ADD at, 64
    BLT at, last, step
final:
    anyptr end = ADD dst, last
    [end] = VST v
    [end + 16] = VST v
    [end + 32] = VST v
    [end + 48] = VST v
    dst = ADD dst, stride
    y = ADD y, 1
    JMP wide
eight:
    BGE y, rows, done
    anyptr half = ADD dst, nbytes
    half = SUB half, 32
    [dst] = VST v
    [dst + 16] = VST v
    [half] = VST v
    [half + 16] = VST v
    dst = ADD dst, stride
    y = ADD y, 1
    JMP eight
four:
    BGE y, rows, done
    anyptr quarter = ADD dst, nbytes
    quarter = SUB quarter, 16
    [dst] = VST v
    [quarter] = VST v
    dst = ADD dst, stride
    y = ADD y, 1
    JMP four
long:
    i64 dwords = UEXT value
longer:
    BGE y, rows, done
    anyptr past = REP_STOSD dst, count, dwords
    dst = ADD dst, stride
    y = ADD y, 1
    JMP longer
few:
    BGE y, rows, done
    i64 i = 0
pixel:
    [dst + i * 4] = ST value
    i = ADD i, 1
    BLT i, count, pixel
    dst = ADD dst, stride
    y = ADD y, 1
    JMP few
done:
    RET count
}

// amd64: four pixels a step, every channel a u16 lane, two pixels to a vector. A channel is
// t = s * w + d * (255 - w) + 128, then (t * 257) >> 16 (pmulhuw), which is the (t + (t >> 8)) >> 8 of the scalar
// path for every t below 65536. 255 - w is w ^ 255 in a lane that holds no more than 255.
#target amd64
asm mix_coverage_rows_4(anyptr row, anyptr coverage, int count, u32 color, int keep_alpha, int rows, int stride, int pitch):int {
    u32 opaque = 0xff000000
    u32 opacity = SHR color, 24
    u32 source = OR color, opaque
    u32 full = 255
    u32 mask = 0x00ff00ff
    u32 bias = 0x00800080
    u32 source_rb = AND source, mask
    u32 source_ag = SHR source, 8
    source_ag = AND source_ag, mask
    u32 force = 0
    i64 index = 0
    BLE rows, 0, done
    BLE count, 0, done
    BNE keep_alpha, 0, vecs
    force = OR force, opaque
vecs:
    u32 zero = 0
    u32x4 v_zero = VINS4S zero
    u32x4 v_force = VSPLAT force
    u32x4 v_src = VSPLAT source
    u16x8 v_s16 = PUNPCKLBW v_src, v_zero
    u32x4 v_solid = VOR v_src, v_force
    u16x8 v_255 = VSPLAT mask
    u16x8 v_bias = VSPLAT bias
    u32 c257 = 0x01010101
    u16x8 v_257 = VSPLAT c257
    u32 opacity16 = MUL opacity, 0x10001
    u16x8 v_opacity = VSPLAT opacity16
    i64 end4 = SHR count, 2
    end4 = SHL end4, 2
    i64 end8 = SHR count, 3
    end8 = SHL end8, 3
    i64 all_ones = -1
start:
    index = 0
    BNE opacity, 255, bulk
bulk8:
    BGE index, end8, tail8
    i64 q8 = LD [coverage + index]
    BEQ q8, 0, zero8
    BEQ q8, all_ones, solid8
whole8:
    // the coverage byte of each pixel over its four channels
    u32x4 c8 = VMOVQ q8
    c8 = PUNPCKLBW c8, c8
    u32x4 w8lo = PUNPCKLWD c8, c8
    u32x4 w8hi = PUNPCKHWD c8, c8
    anyptr p8 = LEA [row + index * 4]
    u16x8 aw0 = PUNPCKLBW w8lo, v_zero
    u16x8 aw1 = PUNPCKHBW w8lo, v_zero
    u32x4 ad = VLD [p8]
    u16x8 ad0 = PUNPCKLBW ad, v_zero
    u16x8 ad1 = PUNPCKHBW ad, v_zero
    u16x8 ai0 = VXOR aw0, v_255
    u16x8 ai1 = VXOR aw1, v_255
    aw0 = VMUL aw0, v_s16
    aw1 = VMUL aw1, v_s16
    ad0 = VMUL ad0, ai0
    ad1 = VMUL ad1, ai1
    aw0 = VADD aw0, ad0
    aw1 = VADD aw1, ad1
    aw0 = VADD aw0, v_bias
    aw1 = VADD aw1, v_bias
    aw0 = PMULHUW aw0, v_257
    aw1 = PMULHUW aw1, v_257
    u32x4 ar = PACKUSWB aw0, aw1
    ar = VOR ar, v_force
    [p8] = VST ar
    u16x8 bw0 = PUNPCKLBW w8hi, v_zero
    u16x8 bw1 = PUNPCKHBW w8hi, v_zero
    u32x4 bd = VLD [p8 + 16]
    u16x8 bd0 = PUNPCKLBW bd, v_zero
    u16x8 bd1 = PUNPCKHBW bd, v_zero
    u16x8 bi0 = VXOR bw0, v_255
    u16x8 bi1 = VXOR bw1, v_255
    bw0 = VMUL bw0, v_s16
    bw1 = VMUL bw1, v_s16
    bd0 = VMUL bd0, bi0
    bd1 = VMUL bd1, bi1
    bw0 = VADD bw0, bd0
    bw1 = VADD bw1, bd1
    bw0 = VADD bw0, v_bias
    bw1 = VADD bw1, v_bias
    bw0 = PMULHUW bw0, v_257
    bw1 = PMULHUW bw1, v_257
    u32x4 br = PACKUSWB bw0, bw1
    br = VOR br, v_force
    [p8 + 16] = VST br
    index = ADD index, 8
    JMP bulk8
solid8:
    anyptr s8 = LEA [row + index * 4]
    [s8] = VST v_solid
    [s8 + 16] = VST v_solid
    index = ADD index, 8
    JMP bulk8
zero8:
    BEQ force, 0, zero8_next
    anyptr z8 = LEA [row + index * 4]
    u32x4 zd0 = VLD [z8]
    u32x4 zd1 = VLD [z8 + 16]
    zd0 = VOR zd0, v_force
    zd1 = VOR zd1, v_force
    [z8] = VST zd0
    [z8 + 16] = VST zd1
zero8_next:
    index = ADD index, 8
    JMP bulk8
// The last pixels of a row that eight do not divide: the last eight again, those done already without coverage,
// which leaves them as they are.
tail8:
    BGE index, count, next_row
    BLT count, 8, bulk4
    i64 back = SUB count, 8
    i64 past = SUB index, back
    past = SHL past, 3
    q8 = LD [coverage + back]
    q8 = SHR q8, past
    q8 = SHL q8, past
    index = back
    JMP whole8
// the coverage of four pixels a step, as a weight or scaled by the opacity
bulk4:
    BGE index, end4, tail4
    u32 q4 = LD [coverage + index]
    BEQ q4, 0, zero4
whole4:
    u32x4 c4 = VINS4S q4
    c4 = PUNPCKLBW c4, c4
    c4 = PUNPCKLWD c4, c4
    u16x8 w0 = PUNPCKLBW c4, v_zero
    u16x8 w1 = PUNPCKHBW c4, v_zero
    JMP blend4
tail4:
    BGE index, count, next_row
    BLT count, 4, pixel
    i64 back4 = SUB count, 4
    i64 past4 = SUB index, back4
    past4 = SHL past4, 3
    u32 shift4 = TRUNC past4
    q4 = LD [coverage + back4]
    q4 = SHR q4, shift4
    q4 = SHL q4, shift4
    index = back4
    JMP whole4
bulk:
    BGE index, end4, pixel
    u32 q = LD [coverage + index]
    BEQ q, 0, zero4
    u32x4 c = VINS4S q
    c = PUNPCKLBW c, c
    c = PUNPCKLWD c, c
    w0 = PUNPCKLBW c, v_zero
    w1 = PUNPCKHBW c, v_zero
    w0 = VMUL w0, v_opacity
    w1 = VMUL w1, v_opacity
    w0 = VADD w0, v_bias
    w1 = VADD w1, v_bias
    w0 = PMULHUW w0, v_257
    w1 = PMULHUW w1, v_257
blend4:
    anyptr p = LEA [row + index * 4]
    u32x4 d = VLD [p]
    u16x8 d0 = PUNPCKLBW d, v_zero
    u16x8 d1 = PUNPCKHBW d, v_zero
    u16x8 i0 = VXOR w0, v_255
    u16x8 i1 = VXOR w1, v_255
    w0 = VMUL w0, v_s16
    w1 = VMUL w1, v_s16
    d0 = VMUL d0, i0
    d1 = VMUL d1, i1
    w0 = VADD w0, d0
    w1 = VADD w1, d1
    w0 = VADD w0, v_bias
    w1 = VADD w1, v_bias
    w0 = PMULHUW w0, v_257
    w1 = PMULHUW w1, v_257
    u32x4 r = PACKUSWB w0, w1
    r = VOR r, v_force
    [p] = VST r
    index = ADD index, 4
    BEQ opacity, 255, bulk4
    JMP bulk
zero4:
    BEQ force, 0, zero4_next
    anyptr z = LEA [row + index * 4]
    u32x4 zd = VLD [z]
    zd = VOR zd, v_force
    [z] = VST zd
zero4_next:
    index = ADD index, 4
    BEQ opacity, 255, bulk4
    JMP bulk
pixel:
    BGE index, count, next_row
    u8 octet = LD [coverage + index]
    u32 weight = UEXT octet
    BEQ weight, 0, empty
    BEQ opacity, 255, blend
    weight = MUL weight, opacity
    weight = ADD weight, 128
    u32 correction = SHR weight, 8
    weight = ADD weight, correction
    weight = SHR weight, 8
blend:
    BEQ weight, 255, solid
    u32 inverse = SUB full, weight
    u32 dst = LD [row + index * 4]
    u32 dest_rb = AND dst, mask
    u32 dest_ag = SHR dst, 8
    dest_ag = AND dest_ag, mask
    u32 red_blue = MUL source_rb, weight
    u32 alpha_green = MUL source_ag, weight
    dest_rb = MUL dest_rb, inverse
    dest_ag = MUL dest_ag, inverse
    red_blue = ADD red_blue, dest_rb
    alpha_green = ADD alpha_green, dest_ag
    red_blue = ADD red_blue, bias
    alpha_green = ADD alpha_green, bias
    u32 carry_rb = SHR red_blue, 8
    u32 carry_ag = SHR alpha_green, 8
    carry_rb = AND carry_rb, mask
    carry_ag = AND carry_ag, mask
    red_blue = ADD red_blue, carry_rb
    alpha_green = ADD alpha_green, carry_ag
    red_blue = SHR red_blue, 8
    red_blue = AND red_blue, mask
    u32 high_mask = 0xff00ff00
    alpha_green = AND alpha_green, high_mask
    u32 result = OR alpha_green, red_blue
    result = OR result, force
    JMP store
empty:
    BEQ force, 0, advance
    result = LD [row + index * 4]
    result = OR result, force
    JMP store
solid:
    result = OR source, force
store:
    [row + index * 4] = ST result
advance:
    index = ADD index, 1
    JMP pixel
next_row:
    rows = SUB rows, 1
    BEQ rows, 0, done
    row = LEA [row + stride * 4]
    coverage = LEA [coverage + pitch]
    JMP start
done:
    RET index
}

#target riscv64
asm mix_coverage_rows(anyptr row, anyptr coverage, int count, u32 color, int keep_alpha, int rows, int stride, int pitch):int {
    u32 mask = 0x00ff00ff
    u32 bias = 0x00800080
    u32 opaque = 0xff000000
    u32 full = 255
    u32 opacity = SHR color, 24
    u32 source = OR color, opaque
    u32 source_rb = AND source, mask
    u32 source_ag = SHR source, 8
    source_ag = AND source_ag, mask
    u32 force = 0
    i64 index = 0
    BLE rows, 0, done
    BLE count, 0, done
    BNE keep_alpha, 0, start
    force = OR force, opaque
start:
    index = 0
pixel:
    BGE index, count, next_row
    u8 octet = LD [coverage + index]
    u32 weight = UEXT octet
    BEQ weight, 0, empty
    BEQ opacity, 255, blend
    weight = MUL weight, opacity
    weight = ADD weight, 128
    u32 correction = SHR weight, 8
    weight = ADD weight, correction
    weight = SHR weight, 8
blend:
    BEQ weight, 255, solid
    u32 inverse = SUB full, weight
    u32 dst = LD [row + index * 4]
    u32 dest_rb = AND dst, mask
    u32 dest_ag = SHR dst, 8
    dest_ag = AND dest_ag, mask
    u32 red_blue = MUL source_rb, weight
    u32 alpha_green = MUL source_ag, weight
    dest_rb = MUL dest_rb, inverse
    dest_ag = MUL dest_ag, inverse
    red_blue = ADD red_blue, dest_rb
    alpha_green = ADD alpha_green, dest_ag
    red_blue = ADD red_blue, bias
    alpha_green = ADD alpha_green, bias
    u32 carry_rb = SHR red_blue, 8
    u32 carry_ag = SHR alpha_green, 8
    carry_rb = AND carry_rb, mask
    carry_ag = AND carry_ag, mask
    red_blue = ADD red_blue, carry_rb
    alpha_green = ADD alpha_green, carry_ag
    red_blue = SHR red_blue, 8
    red_blue = AND red_blue, mask
    u32 high_mask = 0xff00ff00
    alpha_green = AND alpha_green, high_mask
    u32 result = OR alpha_green, red_blue
    result = OR result, force
    JMP store
empty:
    BEQ force, 0, advance
    result = LD [row + index * 4]
    result = OR result, force
    JMP store
solid:
    result = OR source, force
store:
    [row + index * 4] = ST result
advance:
    index = ADD index, 1
    JMP pixel
next_row:
    rows = SUB rows, 1
    BEQ rows, 0, done
    row = LEA [row + stride * 4]
    coverage = LEA [coverage + pitch]
    JMP start
done:
    RET index
}

#target arm64, riscv64
pub asm mix_subpixel_rows(anyptr row, anyptr coverage, int count, u32 color, int rows, int stride, int pitch):int {
    u32 full = 255
    u32 opaque = 0xff000000
    u32 opacity = SHR color, 24
    u32 source_red = SHR color, 16
    source_red = AND source_red, full
    u32 source_green = SHR color, 8
    source_green = AND source_green, full
    u32 source_blue = AND color, full
    u32 lanes = 0x00ff00ff
    u32 lane_round = 0x00800080
    i64 index = 0
    BLE rows, 0, done
    BLE count, 0, done
start:
    anyptr sample = MOV coverage
    index = 0
pixel:
    u8 red_byte = LD [sample]
    u8 green_byte = LD [sample + 1]
    u8 blue_byte = LD [sample + 2]
    u32 red = UEXT red_byte
    u32 green = UEXT green_byte
    u32 blue = UEXT blue_byte
    BEQ opacity, 255, blend
    red = MUL red, opacity
    green = MUL green, opacity
    blue = MUL blue, opacity
    red = ADD red, 128
    green = ADD green, 128
    blue = ADD blue, 128
    u32 correction = SHR red, 8
    red = ADD red, correction
    red = SHR red, 8
    correction = SHR green, 8
    green = ADD green, correction
    green = SHR green, 8
    correction = SHR blue, 8
    blue = ADD blue, correction
    blue = SHR blue, 8
blend:
    u32 active = OR red, green
    active = OR active, blue
    BEQ active, 0, advance
    u32 dst = LD [row + index * 4]
    // one coverage for all three is the same per channel blend canvas.rs mix gives, so every pixel takes it: no branch
    // on what the coverage of a pixel is
    u32 dest_red = SHR dst, 16
    dest_red = AND dest_red, full
    u32 dest_green = SHR dst, 8
    dest_green = AND dest_green, full
    u32 dest_blue = AND dst, full
    u32 inverse = SUB full, red
    dest_red = MUL dest_red, inverse
    red = MUL source_red, red
    red = ADD red, dest_red
    inverse = SUB full, green
    dest_green = MUL dest_green, inverse
    green = MUL source_green, green
    green = ADD green, dest_green
    inverse = SUB full, blue
    dest_blue = MUL dest_blue, inverse
    blue = MUL source_blue, blue
    blue = ADD blue, dest_blue
    red = ADD red, 128
    green = ADD green, 128
    blue = ADD blue, 128
    correction = SHR red, 8
    red = ADD red, correction
    red = SHR red, 8
    correction = SHR green, 8
    green = ADD green, correction
    green = SHR green, 8
    correction = SHR blue, 8
    blue = ADD blue, correction
    blue = SHR blue, 8
    red = SHL red, 16
    green = SHL green, 8
    u32 result = OR opaque, red
    result = OR result, green
    result = OR result, blue
    [row + index * 4] = ST result
advance:
    sample = ADD sample, 3
    index = ADD index, 1
    BLT index, count, pixel
    rows = SUB rows, 1
    BEQ rows, 0, done
    row = LEA [row + stride * 4]
    coverage = LEA [coverage + pitch]
    JMP start
done:
    RET index
}

// sqrt on one float register.
#target arm64
inst FSQRT(freg a):(freg d) -> {
    // fsqrt d, a
    u32 sz = (d.size == 8) ? 1 : 0
    return 0x1e21c000 | (sz << 22) | (a.id << 5) | d.id
}

#target amd64
inst FSQRT(freg a):(freg d) -> {
    // sqrtss d, a
    u8 rex = (0x40 | ((d.id >> 3) << 2) | (a.id >> 3)) as u8
    u8 modrm = (0xc0 | ((d.id & 7) << 3) | (a.id & 7)) as u8
    return [0xf3, rex, 0x0f, 0x51, modrm]
}

#target riscv64
inst FSQRT(freg a):(freg d) -> {
    // fsqrt.s d, a with the dynamic rounding mode
    return 0x58000053 | (a.id << 15) | (7 << 12) | (d.id << 7)
}

// rounded_coverage (canvas.rs) of a run of pixels on one side of one row of a rounded rectangle, blended as
// rounded_rect does without a tint: the distance at the pixel's center decides a pixel well inside (255; an opaque
// color is stored) or well outside (skipped), and one straddling the arc averages (0.5 - 2 d).clamp(0, 1) at four
// samples, a quarter pixel in from its corners. `side` is a rounded_side_t. Each float operation is the one of
// rounded_distance in its order, none fused, so the coverage is Rust's to the bit. `flags` bit 0 is the canvas keeping
// alpha, bit 1 an opaque color.
#target arm64
pub asm rounded_edge_span(anyptr span, int len, i32 start, u32 color, int flags, anyptr side):int {
    f32 middle = LD [side]
    f32 inner = LD [side + 4]
    f32 qy = LD [side + 8]
    f32 qy_lo = LD [side + 12]
    f32 qy_hi = LD [side + 16]
    f32 radius = LD [side + 20]
    f32 zero = 0.0
    f32 one = 1.0
    f32 half = 0.5
    f32 quarter = 0.25
    f32 three_quarters = 0.75
    f32 neg_three_quarters = -0.75
    f32 k6375 = 63.75
    // max(qy, 0) squared of the center and the two sample rows, the same for every pixel of the row
    f32 oy2 = FMAXS qy, zero
    oy2 = FMUL oy2, oy2
    f32 oy2_lo = FMAXS qy_lo, zero
    oy2_lo = FMUL oy2_lo, oy2_lo
    f32 oy2_hi = FMAXS qy_hi, zero
    oy2_hi = FMUL oy2_hi, oy2_hi
    u32 mask = 0x00ff00ff
    u32 bias = 0x00800080
    u32 full = 255
    u32 opaque = 0xff000000
    u32 a = SHR color, 24
    u32 src_rb = AND color, mask
    u32 src_g = SHR color, 8
    src_g = AND src_g, full
    i64 alpha_canvas = AND flags, 1
    i64 solid_flag = SHR flags, 1
    i64 base = SEXT start
    i64 i = 0
loop:
    BGE i, len, done
    i64 xi = ADD base, i
    f32 fx = SITOF xi
    f32 dist = FADD fx, half
    dist = FSUB dist, middle
    dist = FABSS dist
    dist = FSUB dist, inner
    f32 inside = FMAXS dist, qy
    inside = FMINS inside, zero
    dist = FMAXS dist, zero
    dist = FMUL dist, dist
    dist = FADD dist, oy2
    dist = FSQRT dist
    dist = FADD dist, inside
    dist = FSUB dist, radius
    u32 cov = 255
    FBGT dist, neg_three_quarters, edge
    BEQ solid_flag, 0, blend
    [span + i * 4] = ST color
    JMP next
edge:
    FBGE dist, three_quarters, next
    f32 sum = zero
    // sample 0: rounded_distance at (x + quarter, y + 0.25), then (0.5 - 2 d).clamp(0, 1)
    f32 sx0 = FADD fx, quarter
    sx0 = FSUB sx0, middle
    sx0 = FABSS sx0
    sx0 = FSUB sx0, inner
    f32 si0 = FMAXS sx0, qy_lo
    si0 = FMINS si0, zero
    sx0 = FMAXS sx0, zero
    sx0 = FMUL sx0, sx0
    sx0 = FADD sx0, oy2_lo
    sx0 = FSQRT sx0
    sx0 = FADD sx0, si0
    sx0 = FSUB sx0, radius
    sx0 = FADD sx0, sx0
    sx0 = FSUB half, sx0
    sx0 = FMAXS sx0, zero
    sx0 = FMINS sx0, one
    sum = FADD sum, sx0
    // sample 1: rounded_distance at (x + three_quarters, y + 0.25), then (0.5 - 2 d).clamp(0, 1)
    f32 sx1 = FADD fx, three_quarters
    sx1 = FSUB sx1, middle
    sx1 = FABSS sx1
    sx1 = FSUB sx1, inner
    f32 si1 = FMAXS sx1, qy_lo
    si1 = FMINS si1, zero
    sx1 = FMAXS sx1, zero
    sx1 = FMUL sx1, sx1
    sx1 = FADD sx1, oy2_lo
    sx1 = FSQRT sx1
    sx1 = FADD sx1, si1
    sx1 = FSUB sx1, radius
    sx1 = FADD sx1, sx1
    sx1 = FSUB half, sx1
    sx1 = FMAXS sx1, zero
    sx1 = FMINS sx1, one
    sum = FADD sum, sx1
    // sample 2: rounded_distance at (x + quarter, y + 0.75), then (0.5 - 2 d).clamp(0, 1)
    f32 sx2 = FADD fx, quarter
    sx2 = FSUB sx2, middle
    sx2 = FABSS sx2
    sx2 = FSUB sx2, inner
    f32 si2 = FMAXS sx2, qy_hi
    si2 = FMINS si2, zero
    sx2 = FMAXS sx2, zero
    sx2 = FMUL sx2, sx2
    sx2 = FADD sx2, oy2_hi
    sx2 = FSQRT sx2
    sx2 = FADD sx2, si2
    sx2 = FSUB sx2, radius
    sx2 = FADD sx2, sx2
    sx2 = FSUB half, sx2
    sx2 = FMAXS sx2, zero
    sx2 = FMINS sx2, one
    sum = FADD sum, sx2
    // sample 3: rounded_distance at (x + three_quarters, y + 0.75), then (0.5 - 2 d).clamp(0, 1)
    f32 sx3 = FADD fx, three_quarters
    sx3 = FSUB sx3, middle
    sx3 = FABSS sx3
    sx3 = FSUB sx3, inner
    f32 si3 = FMAXS sx3, qy_hi
    si3 = FMINS si3, zero
    sx3 = FMAXS sx3, zero
    sx3 = FMUL sx3, sx3
    sx3 = FADD sx3, oy2_hi
    sx3 = FSQRT sx3
    sx3 = FADD sx3, si3
    sx3 = FSUB sx3, radius
    sx3 = FADD sx3, sx3
    sx3 = FSUB half, sx3
    sx3 = FMAXS sx3, zero
    sx3 = FMINS sx3, one
    sum = FADD sum, sx3
    sum = FMUL sum, k6375
    sum = FADD sum, half
    cov = FTOUI sum
blend:
    BEQ a, 0, next
    BEQ cov, 0, next
    u32 sa = MUL a, cov
    sa = ADD sa, 128
    u32 carry = SHR sa, 8
    sa = ADD sa, carry
    sa = SHR sa, 8
    BULT sa, 255, mixed
    u32 solid_px = OR color, opaque
    [span + i * 4] = ST solid_px
    JMP next
mixed:
    u32 dst = LD [span + i * 4]
    u32 da = SUB full, sa
    u32 rb = MUL src_rb, sa
    u32 dst_rb = AND dst, mask
    dst_rb = MUL dst_rb, da
    rb = ADD rb, dst_rb
    rb = ADD rb, bias
    u32 rb_carry = SHR rb, 8
    rb_carry = AND rb_carry, mask
    rb = ADD rb, rb_carry
    rb = SHR rb, 8
    rb = AND rb, mask
    u32 dst_g = SHR dst, 8
    dst_g = AND dst_g, full
    dst_g = MUL dst_g, da
    u32 g = MUL src_g, sa
    g = ADD g, dst_g
    g = ADD g, 128
    u32 g_carry = SHR g, 8
    g = ADD g, g_carry
    g = SHR g, 8
    g = SHL g, 8
    u32 res = OR rb, g
    BNE alpha_canvas, 0, with_alpha
    res = OR res, opaque
    JMP put
with_alpha:
    u32 dst_a = SHR dst, 24
    dst_a = MUL dst_a, da
    dst_a = ADD dst_a, 128
    u32 a_carry = SHR dst_a, 8
    dst_a = ADD dst_a, a_carry
    dst_a = SHR dst_a, 8
    dst_a = ADD dst_a, sa
    dst_a = SHL dst_a, 24
    res = OR res, dst_a
put:
    [span + i * 4] = ST res
next:
    i = ADD i, 1
    JMP loop
done:
    RET i
}

// rounded_edge_span with branches for max, min and abs, and the side's terms read where they are used, so that few
// floats stay live: amd64 and riscv64 draw with it, and arm64 tests it against the same reference.
pub asm rounded_edge_span_scalar(anyptr span, int len, i32 start, u32 color, int flags, anyptr side):int {
    f32 zero = 0.0
    f32 one = 1.0
    f32 half = 0.5
    f32 quarter = 0.25
    f32 three_quarters = 0.75
    u32 mask = 0x00ff00ff
    u32 bias = 0x00800080
    u32 full = 255
    u32 opaque = 0xff000000
    u32 a = SHR color, 24
    u32 src_rb = AND color, mask
    u32 src_g = SHR color, 8
    src_g = AND src_g, full
    i64 alpha_canvas = AND flags, 1
    i64 solid_flag = SHR flags, 1
    i64 base = SEXT start
    i64 i = 0
loop:
    BGE i, len, done
    i64 xi = ADD base, i
    f32 fx = SITOF xi
    f32 dist = FADD fx, half
    f32 middle = LD [side]
    dist = FSUB dist, middle
    FBGE dist, zero, c_abs
    dist = FNEG dist
c_abs:
    f32 inner = LD [side + 4]
    dist = FSUB dist, inner
    f32 qy = LD [side + 8]
    f32 inside = dist
    FBGE inside, qy, c_max
    inside = qy
c_max:
    FBLE inside, zero, c_min
    inside = zero
c_min:
    FBGE dist, zero, c_ox
    dist = zero
c_ox:
    FBGE qy, zero, c_oy
    qy = zero
c_oy:
    dist = FMUL dist, dist
    qy = FMUL qy, qy
    dist = FADD dist, qy
    dist = FSQRT dist
    dist = FADD dist, inside
    f32 radius = LD [side + 20]
    dist = FSUB dist, radius
    u32 cov = 255
    f32 bound = -0.75
    FBGT dist, bound, edge
    BEQ solid_flag, 0, blend
    [span + i * 4] = ST color
    JMP next
edge:
    bound = FNEG bound
    FBGE dist, bound, next
    // the four samples, rows y + 0.25 then y + 0.75, each at x + 0.25 then x + 0.75: rounded_distance, then
    // (0.5 - 2 d).clamp(0, 1) added up in that order
    f32 sum = zero
    anyptr rows = ADD side, 12
    i64 k = 0
sample:
    f32 sx = FADD fx, quarter
    i64 odd = AND k, 1
    BEQ odd, 0, s_x
    sx = FADD fx, three_quarters
s_x:
    f32 m = LD [side]
    sx = FSUB sx, m
    FBGE sx, zero, s_abs
    sx = FNEG sx
s_abs:
    f32 s_inner = LD [side + 4]
    sx = FSUB sx, s_inner
    i64 row = SHR k, 1
    f32 sy = LD [rows + row * 4]
    f32 si = sx
    FBGE si, sy, s_max
    si = sy
s_max:
    FBLE si, zero, s_min
    si = zero
s_min:
    FBGE sx, zero, s_ox
    sx = zero
s_ox:
    FBGE sy, zero, s_oy
    sy = zero
s_oy:
    sx = FMUL sx, sx
    sy = FMUL sy, sy
    sx = FADD sx, sy
    sx = FSQRT sx
    sx = FADD sx, si
    f32 r = LD [side + 20]
    sx = FSUB sx, r
    sx = FADD sx, sx
    sx = FSUB half, sx
    FBGE sx, zero, s_lo
    sx = zero
s_lo:
    FBLE sx, one, s_hi
    sx = one
s_hi:
    sum = FADD sum, sx
    k = ADD k, 1
    BLT k, 4, sample
    f32 k6375 = 63.75
    sum = FMUL sum, k6375
    sum = FADD sum, half
    cov = FTOUI sum
blend:
    BEQ a, 0, next
    BEQ cov, 0, next
    u32 sa = MUL a, cov
    sa = ADD sa, 128
    u32 carry = SHR sa, 8
    sa = ADD sa, carry
    sa = SHR sa, 8
    BULT sa, 255, mixed
    u32 solid_px = OR color, opaque
    [span + i * 4] = ST solid_px
    JMP next
mixed:
    u32 dst = LD [span + i * 4]
    u32 da = SUB full, sa
    u32 rb = MUL src_rb, sa
    u32 dst_rb = AND dst, mask
    dst_rb = MUL dst_rb, da
    rb = ADD rb, dst_rb
    rb = ADD rb, bias
    u32 rb_carry = SHR rb, 8
    rb_carry = AND rb_carry, mask
    rb = ADD rb, rb_carry
    rb = SHR rb, 8
    rb = AND rb, mask
    u32 dst_g = SHR dst, 8
    dst_g = AND dst_g, full
    dst_g = MUL dst_g, da
    u32 g = MUL src_g, sa
    g = ADD g, dst_g
    g = ADD g, 128
    u32 g_carry = SHR g, 8
    g = ADD g, g_carry
    g = SHR g, 8
    g = SHL g, 8
    u32 res = OR rb, g
    BNE alpha_canvas, 0, with_alpha
    res = OR res, opaque
    JMP put
with_alpha:
    u32 dst_a = SHR dst, 24
    dst_a = MUL dst_a, da
    dst_a = ADD dst_a, 128
    u32 a_carry = SHR dst_a, 8
    dst_a = ADD dst_a, a_carry
    dst_a = SHR dst_a, 8
    dst_a = ADD dst_a, sa
    dst_a = SHL dst_a, 24
    res = OR res, dst_a
put:
    [span + i * 4] = ST res
next:
    i = ADD i, 1
    JMP loop
done:
    RET i
}

#target amd64, riscv64
pub fn rounded_edge_span(anyptr span, int len, i32 start, u32 color, int flags, anyptr side):int {
    return rounded_edge_span_scalar(span, len, start, color, flags, side)
}

// canvas.rs rounded_coverage at column `x` of the row and side `side` (a rounded_side_t) describes: 255 well inside the
// arc, 0 well outside, else the average of (0.5 - 2 d).clamp(0, 1) at four samples, a quarter pixel in from the
// pixel's corners, times 255 / 4, rounded. Each float operation is the one of rounded_distance in its order, none
// fused, as rounded_edge_span's; the loops that are not hot (a tint, round_corners, restore_rounded_corners, shade)
// call it per pixel.
pub asm rounded_coverage_at(anyptr side, i32 x):u32 {
    f32 zero = 0.0
    f32 one = 1.0
    f32 half = 0.5
    f32 quarter = 0.25
    f32 three_quarters = 0.75
    i64 xi = SEXT x
    f32 fx = SITOF xi
    f32 dist = FADD fx, half
    f32 middle = LD [side]
    dist = FSUB dist, middle
    FBGE dist, zero, c_abs
    dist = FNEG dist
c_abs:
    f32 inner = LD [side + 4]
    dist = FSUB dist, inner
    f32 qy = LD [side + 8]
    f32 inside = dist
    FBGE inside, qy, c_max
    inside = qy
c_max:
    FBLE inside, zero, c_min
    inside = zero
c_min:
    FBGE dist, zero, c_ox
    dist = zero
c_ox:
    FBGE qy, zero, c_oy
    qy = zero
c_oy:
    dist = FMUL dist, dist
    qy = FMUL qy, qy
    dist = FADD dist, qy
    dist = FSQRT dist
    dist = FADD dist, inside
    f32 radius = LD [side + 20]
    dist = FSUB dist, radius
    u32 cov = 255
    f32 bound = -0.75
    FBLE dist, bound, done
    cov = 0
    bound = FNEG bound
    FBGE dist, bound, done
    // the four samples, rows y + 0.25 then y + 0.75, each at x + 0.25 then x + 0.75: rounded_distance, then
    // (0.5 - 2 d).clamp(0, 1) added up in that order
    f32 sum = zero
    anyptr rows = ADD side, 12
    i64 k = 0
sample:
    f32 sx = FADD fx, quarter
    i64 odd = AND k, 1
    BEQ odd, 0, s_x
    sx = FADD fx, three_quarters
s_x:
    f32 m = LD [side]
    sx = FSUB sx, m
    FBGE sx, zero, s_abs
    sx = FNEG sx
s_abs:
    f32 s_inner = LD [side + 4]
    sx = FSUB sx, s_inner
    i64 row = SHR k, 1
    f32 sy = LD [rows + row * 4]
    f32 si = sx
    FBGE si, sy, s_max
    si = sy
s_max:
    FBLE si, zero, s_min
    si = zero
s_min:
    FBGE sx, zero, s_ox
    sx = zero
s_ox:
    FBGE sy, zero, s_oy
    sy = zero
s_oy:
    sx = FMUL sx, sx
    sy = FMUL sy, sy
    sx = FADD sx, sy
    sx = FSQRT sx
    sx = FADD sx, si
    f32 r = LD [side + 20]
    sx = FSUB sx, r
    sx = FADD sx, sx
    sx = FSUB half, sx
    FBGE sx, zero, s_lo
    sx = zero
s_lo:
    FBLE sx, one, s_hi
    sx = one
s_hi:
    sum = FADD sum, sx
    k = ADD k, 1
    BLT k, 4, sample
    f32 k6375 = 63.75
    sum = FMUL sum, k6375
    sum = FADD sum, half
    cov = FTOUI sum
done:
    RET cov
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

// The float lanes of the signed i32 lanes of a (cvtdq2ps).
#target amd64
inst VCVTIF(vreg a):(vreg d) -> {
    return sse_imm_code(0, 0x5b, d.id as u8, a.id as u8, -1)
}

// The i32 lanes of the float lanes of a, toward zero (cvttps2dq).
#target amd64
inst VCVTFI(vreg a):(vreg d) -> {
    return sse_imm_code(0xf3, 0x5b, d.id as u8, a.id as u8, -1)
}

#target amd64
inst VFSQRT(vreg a):(vreg d) -> {
    return sse_imm_code(0, 0x51, d.id as u8, a.id as u8, -1)
}

// a > b ? a : b in each float lane, max_f32: b when they are equal or either is NaN (maxps).
#target amd64
inst VFMAX(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0x5f, d.id as u8, a.id as u8, b.id as u8, -1)
}

// a < b ? a : b in each float lane, min_f32 (minps).
#target amd64
inst VFMIN(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0x5d, d.id as u8, a.id as u8, b.id as u8, -1)
}

// All ones in the lanes where a < b, zero elsewhere and for NaN (cmpltps).
#target amd64
inst VFLT(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse_bin_code(0, 0xc2, d.id as u8, a.id as u8, b.id as u8, 1)
}

// All ones in the lanes of a that are not NaN (cmpordps a, a).
#target amd64
inst VFORD(vreg a):(vreg d) -> {
    return sse_bin_code(0, 0xc2, d.id as u8, a.id as u8, a.id as u8, 7)
}

// ~a & b (pandn).
#target amd64
inst VANDN(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0xdf, d.id as u8, a.id as u8, b.id as u8)
}

#target amd64
inst VSHR16(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x71, 2, d.id as u8, a.id as u8, n.val as u8)
}

#target amd64
inst VSHL16(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x71, 6, d.id as u8, a.id as u8, n.val as u8)
}

#target amd64
inst VSHL32(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x72, 6, d.id as u8, a.id as u8, n.val as u8)
}

// The low two 32 bit lanes of a and b interleaved: a0, b0, a1, b1.
#target amd64
inst PUNPCKLDQ(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x62, d.id as u8, a.id as u8, b.id as u8)
}

// The low 64 bits of a, then those of b.
#target amd64
inst PUNPCKLQDQ(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x6c, d.id as u8, a.id as u8, b.id as u8)
}

// wide_mix_falloff and wide_mix_falloff_alpha on amd64: four pixels a step, falloff_t.at and mix_pixel (or
// mix_pixel_alpha, keep_alpha) on four lanes, as CPUI's vectorized loop computes them. The float math keeps the
// operations, their order and the operands of each max and min of the scalar code, so each pixel is the one it
// gives. k holds the row's constants (falloff_mix_quads): the sum of the area's x edges, its x center, half its
// width less r0 and r1, the distance in y less half its height less r0 and r1, r0, r1, blur and strength. The
// channels are u16 lanes, as in mix_span. The last four pixels are read before the first store: when len is not a
// multiple of four, they are blended from the same pixels again and the ones already done take the same value.
// len is at least four.
#target amd64
asm falloff_mix4(anyptr row, int len, i32 x, anyptr k, u32 color, int keep_alpha):int {
    u32 c = LD [k]
    f32x4 v_sumx = VSPLAT c
    c = LD [k + 4]
    f32x4 v_cx = VSPLAT c
    c = LD [k + 8]
    f32x4 v_hw0 = VSPLAT c
    c = LD [k + 12]
    f32x4 v_hw1 = VSPLAT c
    c = LD [k + 16]
    f32x4 v_qy0 = VSPLAT c
    c = LD [k + 20]
    f32x4 v_qy1 = VSPLAT c
    c = LD [k + 24]
    f32x4 v_r0 = VSPLAT c
    c = LD [k + 28]
    f32x4 v_r1 = VSPLAT c
    c = LD [k + 32]
    f32x4 v_blur = VSPLAT c
    c = LD [k + 36]
    f32x4 v_strength = VSPLAT c
    // 0.5, 2.0, 1.0, 3.0 and the bits but the sign
    c = 0x3f000000
    f32x4 v_half = VSPLAT c
    c = 0x40000000
    f32x4 v_two = VSPLAT c
    c = 0x3f800000
    f32x4 v_one = VSPLAT c
    c = 0x40400000
    f32x4 v_three = VSPLAT c
    c = 0x7fffffff
    f32x4 v_abs = VSPLAT c
    f32x4 v_zero = 0
    c = 4
    i32x4 v_four = VSPLAT c
    // the color's red and blue, its green and alpha (green alone when the alpha is kept: the alpha lane is then
    // sa + div255(dst alpha * da), the sa that v_hi adds to it)
    u32 mask = 0x00ff00ff
    u32 src_rb = AND color, mask
    u32 src_ga = SHR color, 8
    u32 ga_mask = 0x00ff00ff
    u32 hi = 0
    u32 opaque = 0xff000000
    BEQ keep_alpha, 0, colors
    ga_mask = 255
    hi = 0xffff0000
    opaque = 0
colors:
    src_ga = AND src_ga, ga_mask
    u16x8 v_src_rb = VSPLAT src_rb
    u16x8 v_src_ga = VSPLAT src_ga
    u16x8 v_ff = VSPLAT mask
    u32 bias = 0x00800080
    u16x8 v_bias = VSPLAT bias
    u16x8 v_hi = VSPLAT hi
    u16x8 v_opaque = VSPLAT opaque
    i64 last = SUB len, 4
    u16x8 tail = VLD [row + last * 4]
    i64 i = 0
    i32 lane = x
lanes:
    // x + i to x + i + 3 in the lanes
    i32 x1 = ADD lane, 1
    i32 x2 = ADD lane, 2
    i32 x3 = ADD lane, 3
    i32x4 l0 = VINS4S lane
    i32x4 l1 = VINS4S x1
    i32x4 l2 = VINS4S x2
    i32x4 l3 = VINS4S x3
    l0 = PUNPCKLDQ l0, l1
    l2 = PUNPCKLDQ l2, l3
    i32x4 xs = PUNPCKLQDQ l0, l2
quad:
    anyptr p = LEA [row + i * 4]
    u16x8 dv = tail
    BEQ i, last, body
    dv = VLD [p]
body:
    // falloff_t.at: px, the corner radius on its side, rounded_distance
    f32x4 px = VCVTIF xs
    px = VADD px, v_half
    f32x4 px2 = VMUL px, v_two
    f32x4 left = VFLT px2, v_sumx
    f32x4 s0 = VAND left, v_hw0
    f32x4 s1 = VANDN left, v_hw1
    f32x4 hw = VOR s0, s1
    s0 = VAND left, v_qy0
    s1 = VANDN left, v_qy1
    f32x4 qy = VOR s0, s1
    s0 = VAND left, v_r0
    s1 = VANDN left, v_r1
    f32x4 r = VOR s0, s1
    f32x4 dx = VSUB px, v_cx
    dx = VAND dx, v_abs
    f32x4 qx = VSUB dx, hw
    f32x4 ox = VFMAX qx, v_zero
    f32x4 oy = VFMAX qy, v_zero
    ox = VMUL ox, ox
    oy = VMUL oy, oy
    f32x4 sq = VADD ox, oy
    f32x4 d = VFSQRT sq
    f32x4 m = VFMAX qx, qy
    m = VFMIN m, v_zero
    d = VADD d, m
    d = VSUB d, r
    // the smoothstep of clamp_f32((d / blur + 1) / 2, 0, 1): 0 > v ? 0 : v, then 1 < u ? 1 : u, NaN kept
    d = VDIV d, v_blur
    d = VADD d, v_one
    d = VDIV d, v_two
    f32x4 u = VFMAX v_zero, d
    u = VFMIN v_one, u
    f32x4 uu = VMUL u, u
    f32x4 w = VMUL v_two, u
    w = VSUB v_three, w
    uu = VMUL uu, w
    f32x4 smooth = VSUB v_one, uu
    f32x4 op = VMUL v_strength, smooth
    // NaN is 0, as `op as u32` of Rust
    f32x4 ok = VFORD op
    op = VAND op, ok
    // sa in both u16 halves of each pixel, da = 255 - sa
    u16x8 sa = VCVTFI op
    u16x8 sh = VSHL32 sa, 16
    sa = VOR sa, sh
    u16x8 da = VSUB v_ff, sa
    // red and blue, then green and alpha: s * sa + d * da + 128, then (v + (v >> 8)) >> 8
    u16x8 drb = VAND dv, v_ff
    u16x8 dga = VSHR16 dv, 8
    u16x8 rb = VMUL v_src_rb, sa
    u16x8 t = VMUL drb, da
    rb = VADD rb, t
    rb = VADD rb, v_bias
    t = VSHR16 rb, 8
    rb = VADD rb, t
    rb = VSHR16 rb, 8
    u16x8 ga = VMUL v_src_ga, sa
    t = VMUL dga, da
    ga = VADD ga, t
    ga = VADD ga, v_bias
    t = VSHR16 ga, 8
    ga = VADD ga, t
    ga = VSHR16 ga, 8
    t = VAND sa, v_hi
    ga = VADD ga, t
    ga = VSHL16 ga, 8
    rb = VOR rb, ga
    rb = VOR rb, v_opaque
    [p] = VST rb
    BEQ i, last, done
    i = ADD i, 4
    xs = VADD xs, v_four
    BLE i, last, quad
    // the last four pixels, some of them done
    i = last
    i32 back = TRUNC last
    lane = ADD x, back
    JMP lanes
done:
    RET len
}

// sqrt in each float lane, correctly rounded as the scalar fsqrt (fsqrt).
#target arm64
inst VFSQRT(vreg a):(vreg d) -> {
    return 0x6ea1f800 | (a.id << 5) | d.id
}

// The float lanes of the signed i32 lanes of a (scvtf).
#target arm64
inst VCVTIF(vreg a):(vreg d) -> {
    return 0x4e21d800 | (a.id << 5) | d.id
}

// falloff_mix4 on arm64: the amd64 interface and steps, four pixels a step in NEON, as LLVM vectorizes CPUI's loop.
// The float math keeps the operations and their order, with no fused multiply-add, and each max and min is the
// select of the scalar code: max_f32(a, b) is a > b ? a : b, a fcmgt mask and bsl, or and with the mask when b is
// 0 (+0.0 is all zero bits); fmax and fmin would differ on NaN and -0. The other changes give the same bits:
// px * 2 and 2 * u are px + px and u + u, v / 2 is v * 0.5, the same real value rounded once; fabs only differs
// from fabs_f32 on -0 and NaN, and px - cx is neither (px is x + 0.5, never 0); max_f32(qy, 0) squared is the same
// in every lane of a side, so it is squared once. `op as u32` is fcvtzs on the scalar path; op is at most strength
// (255) and above -1, where fcvtzu truncates the same way, and fcvtzu takes NaN to 0 as the scalar check does. The
// blend is mix_span's with a weight per pixel: the color counts as opaque, so the alpha of mix_pixel_alpha is
// div255(255 * sa + dst alpha * da), which is sa + div255(dst alpha * da), and mix_pixel forces it opaque. The last
// four pixels are read before the first store and blended last from them, as on amd64. len is at least four.
#target arm64
asm falloff_mix4(anyptr row, int len, i32 x, anyptr k, u32 color, int keep_alpha):int {
    u32 c = LD [k]
    f32x4 v_sumx = VDUP4S c
    c = LD [k + 4]
    f32x4 v_cx = VDUP4S c
    c = LD [k + 8]
    f32x4 v_hw0 = VDUP4S c
    c = LD [k + 12]
    f32x4 v_hw1 = VDUP4S c
    c = LD [k + 16]
    f32x4 v_qy0 = VDUP4S c
    c = LD [k + 20]
    f32x4 v_qy1 = VDUP4S c
    c = LD [k + 24]
    f32x4 v_r0 = VDUP4S c
    c = LD [k + 28]
    f32x4 v_r1 = VDUP4S c
    c = LD [k + 32]
    f32x4 v_blur = VDUP4S c
    c = LD [k + 36]
    f32x4 v_strength = VDUP4S c
    // max_f32(qy, 0) squared on each side: qy > 0 ? qy : 0
    f32x4 pos = VFCMGTZ v_qy0
    f32x4 v_oy0 = VAND v_qy0, pos
    v_oy0 = VMUL v_oy0, v_oy0
    pos = VFCMGTZ v_qy1
    f32x4 v_oy1 = VAND v_qy1, pos
    v_oy1 = VMUL v_oy1, v_oy1
    // 0.5, 1.0 and 3.0
    c = 0x3f000000
    f32x4 v_half = VDUP4S c
    c = 0x3f800000
    f32x4 v_one = VDUP4S c
    c = 0x40400000
    f32x4 v_three = VDUP4S c
    c = 4
    i32x4 v_four = VDUP4S c
    // the color with alpha 255, the alpha mix_pixel forces
    u32 opaque = 0xff000000
    u32 solid = OR color, opaque
    u32 force = 0
    BNE keep_alpha, 0, colors
    force = OR force, opaque
colors:
    u32x4 v_src = VDUP4S solid
    u32x4 v_force = VDUP4S force
    u32 bytes = 0x01010101
    u32x4 v_bytes = VDUP4S bytes
    i64 last = SUB len, 4
    u32x4 tail = VLD [row + last * 4]
    i64 i = 0
    i32 lane = x
lanes:
    // x + i to x + i + 3 in the lanes
    i64 lo = 0x100000000
    i64 hi = 0x300000002
    i32x4 il = VINSD0 lo
    i32x4 ih = VINSD0 hi
    i32x4 iota = VZIP1D il, ih
    i32x4 xs = VDUP4S lane
    xs = VADD xs, iota
quad:
    anyptr p = LEA [row + i * 4]
    u32x4 dv = tail
    BEQ i, last, body
    dv = VLD [p]
body:
    // falloff_t.at: px, the side of the area and its corner radius, rounded_distance
    f32x4 px = VCVTIF xs
    px = VADD px, v_half
    f32x4 px2 = VADD px, px
    f32x4 left = VFCMGT v_sumx, px2
    f32x4 hw = VBSL left, v_hw0, v_hw1
    f32x4 qy = VBSL left, v_qy0, v_qy1
    f32x4 oy = VBSL left, v_oy0, v_oy1
    f32x4 r = VBSL left, v_r0, v_r1
    f32x4 dx = VSUB px, v_cx
    dx = VFABS dx
    f32x4 qx = VSUB dx, hw
    // max_f32(qx, 0) squared plus max_f32(qy, 0) squared
    f32x4 mk = VFCMGTZ qx
    f32x4 ox = VAND qx, mk
    ox = VMUL ox, ox
    f32x4 sq = VADD ox, oy
    f32x4 d = VFSQRT sq
    // min_f32(max_f32(qx, qy), 0): qx > qy ? qx : qy, then m < 0 ? m : 0
    mk = VFCMGT qx, qy
    f32x4 m = VBSL mk, qx, qy
    mk = VFCMLTZ m
    m = VAND m, mk
    d = VADD d, m
    d = VSUB d, r
    // the smoothstep of clamp_f32((d / blur + 1) / 2, 0, 1): v < 0 ? 0 : v, then u > 1 ? 1 : u, NaN kept
    d = VDIV d, v_blur
    d = VADD d, v_one
    d = VMUL d, v_half
    mk = VFCMLTZ d
    f32x4 u = VBIC d, mk
    mk = VFCMGT u, v_one
    u = VBSL mk, v_one, u
    f32x4 uu = VMUL u, u
    f32x4 w = VADD u, u
    w = VSUB v_three, w
    uu = VMUL uu, w
    f32x4 smooth = VSUB v_one, uu
    f32x4 op = VMUL v_strength, smooth
    u32x4 sa = VCVTFU op
    // sa in every byte of its pixel, 255 - sa in every byte of the other weight
    u32x4 wa = VMUL sa, v_bytes
    u32x4 wd = VMVN wa
    // u = s * sa + d * da per channel, the channel is the high byte of u + ((u + 128) >> 8) + 128: div255(u)
    u16x8 a0 = VUMULL v_src, wa
    u16x8 a1 = VUMULL2 v_src, wa
    a0 = VUMLAL a0, dv, wd
    a1 = VUMLAL2 a1, dv, wd
    u16x8 k0 = VURSHR8H a0, 8
    u16x8 k1 = VURSHR8H a1, 8
    u32x4 rlo = VRADDHN a0, k0
    u32x4 rhi = VRADDHN a1, k1
    u32x4 res = VZIP1D rlo, rhi
    res = VOR res, v_force
    [p] = VST res
    BEQ i, last, done
    i = ADD i, 4
    xs = VADD xs, v_four
    BLE i, last, quad
    // the last four pixels, some of them done
    i = last
    i32 back = TRUNC last
    lane = ADD x, back
    JMP lanes
done:
    RET len
}

// 128 bytes from src to dst: four ldnp of two q registers, then four stp. All of it is loaded before the first store,
// so the copy is right whenever the 128 bytes at dst start below those at src or 128 bytes or more above them. ldnp
// hints that the source lines are not read again: unlike memmove, a band move then leaves the rest of the frame's data
// in the caches.
#target arm64
inst COPY128(reg64 dst, reg64 src):(arm64.V24 _, arm64.V25 _, arm64.V26 _, arm64.V27 _, arm64.V28 _, arm64.V29 _, arm64.V30 _, arm64.V31 _) -> {
    u32 s = src.id << 5
    u32 d = dst.id << 5
    return [0xac406418 | s, 0xac416c1a | s, 0xac42741c | s, 0xac437c1e | s,
        0xad006418 | d, 0xad016c1a | d, 0xad02741c | d, 0xad037c1e | d]
}

// n bytes, a multiple of 128, from src to dst in steps of 128 from the start: for dst below src or the ranges apart.
#target arm64
pub asm copy_forward(anyptr dst, anyptr src, int n):int {
    BLE n, 0, done
    anyptr d = MOV dst
    anyptr s = MOV src
    anyptr end = ADD dst, n
step:
    COPY128 d, s
    d = ADD d, 128
    s = ADD s, 128
    BULT d, end, step
done:
    RET n
}

// n bytes, a multiple of 128, from src to dst in steps of 128 from the end: for dst above src or the ranges apart.
#target arm64
pub asm copy_backward(anyptr dst, anyptr src, int n):int {
    BLE n, 0, done
    anyptr d = ADD dst, n
    anyptr s = ADD src, n
step:
    d = SUB d, 128
    s = SUB s, 128
    COPY128 d, s
    BUGT d, dst, step
done:
    RET n
}

// Bytes shifted right by n over the whole register (psrldq).
#target amd64
inst PSRLDQ(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x73, 3, d.id as u8, a.id as u8, n.val as u8)
}

#target amd64
inst VSHR32(vreg a, imm n):(vreg d) -> {
    return sse_shift_code(0x72, 2, d.id as u8, a.id as u8, n.val as u8)
}

// All ones in the 32 bit lanes where a and b are equal, zero elsewhere (pcmpeqd).
#target amd64
inst PCMPEQD(vreg a, vreg b):(vreg d, amd64.XMM15 _) -> {
    return sse2_code(0x76, d.id as u8, a.id as u8, b.id as u8)
}

// mix_subpixel_rows on amd64: four pixels a step. The twelve coverage bytes of four pixels go to a 32 bit lane each
// (psrldq and punpckldq), red and blue swap places to match the pixel's bytes, and every channel is then the u16
// lane arithmetic of mix_coverage_rows: t = s * w + d * (255 - w) + 128, then (t * 257) >> 16, which is div255.
// Per channel that is mix_channels of Rust's canvas.rs; mix, for one coverage in all three, gives the same. The
// alpha weight is 255 for a pixel with any coverage, so its alpha becomes 255 as both make it, and 0 for one with
// none, which keeps all its bytes (div255(d * 255) is d): the [0, 0, 0] case of canvas.rs. Below full opacity each
// coverage is first div255(opacity * coverage) in the lanes, before the test for none. Four pixels without coverage
// are left alone and four of full coverage at full opacity take the color. The last four pixels are read before
// the first store of a row: when count is not a multiple of four they are blended from those values again, and the
// ones already done take the same value. Coverage is read 16 bytes at a time up to the end of the last row's, past
// it from the 12 bytes of the quad. Fewer than four pixels a row go one by one.
#target amd64
pub asm mix_subpixel_rows(anyptr row, anyptr coverage, int count, u32 color, int rows, int stride, int pitch):int {
    u32 opaque = 0xff000000
    u32 opacity = SHR color, 24
    u32 source = OR color, opaque
    i64 index = 0
    BLE rows, 0, done
    BLE count, 0, done
    BLT count, 4, narrow
    u32 zero = 0
    u32x4 v_zero = VINS4S zero
    u32x4 v_solid = VSPLAT source
    u16x8 v_s16 = PUNPCKLBW v_solid, v_zero
    // 255 in each u16 lane, and the red and blue bytes of each pixel
    u32 mask = 0x00ff00ff
    u16x8 v_255 = VSPLAT mask
    u32x4 v_rb = VSPLAT mask
    u32 green = 0x0000ff00
    u32x4 v_green = VSPLAT green
    u32x4 v_alpha = VSPLAT opaque
    u32 bias = 0x00800080
    u16x8 v_bias = VSPLAT bias
    u32 c257 = 0x01010101
    u16x8 v_257 = VSPLAT c257
    u32 opacity16 = MUL opacity, 0x10001
    i64 last = SUB count, 4
    i64 last3 = MUL last, 3
    // limit: the last sample a 16 byte load may start at
    i64 limit = SUB rows, 1
    limit = MUL limit, pitch
    i64 span = MUL count, 3
    limit = ADD limit, span
    limit = SUB limit, 16
    anyptr end = LEA [coverage + limit]
    i64 all_ones = -1
    u32 full_bytes = 0xffffffff
row_start:
    u32x4 tail = VLD [row + last * 4]
    index = 0
    anyptr sample = MOV coverage
quad:
    i64 q = LD [sample]
    u32 qd = LD [sample + 8]
    BNE q, 0, some
    BEQ qd, 0, next_quad
some:
    BNE opacity, 255, mixed
    BNE q, all_ones, mixed
    BNE qd, full_bytes, mixed
    [row + index * 4] = VST v_solid
    JMP next_quad
mixed:
    u32x4 dv = tail
    BEQ index, last, loaded
    dv = VLD [row + index * 4]
loaded:
    BUGT sample, end, split
    u32x4 c = VLD [sample]
    JMP gather
split:
    c = VMOVQ q
    u32x4 c8 = VINS4S qd
    c = PUNPCKLQDQ c, c8
gather:
    // pixel k's red, green and blue bytes, then a byte of the next, in lane k
    u32x4 c3 = PSRLDQ c, 3
    u32x4 c6 = PSRLDQ c, 6
    u32x4 c9 = PSRLDQ c, 9
    u32x4 lo = PUNPCKLDQ c, c3
    u32x4 hi = PUNPCKLDQ c6, c9
    u32x4 w = PUNPCKLQDQ lo, hi
    // blue, green, red and 0, as the pixel's bytes
    u32x4 wg = VAND w, v_green
    u32x4 wrb = VAND w, v_rb
    u32x4 wr = VSHL32 wrb, 16
    u32x4 wb = VSHR32 wrb, 16
    w = VOR wr, wb
    w = VOR w, wg
    BEQ opacity, 255, weights
    u16x8 v_opacity = VSPLAT opacity16
    u16x8 s0 = PUNPCKLBW w, v_zero
    u16x8 s1 = PUNPCKHBW w, v_zero
    s0 = VMUL s0, v_opacity
    s1 = VMUL s1, v_opacity
    s0 = VADD s0, v_bias
    s1 = VADD s1, v_bias
    s0 = PMULHUW s0, v_257
    s1 = PMULHUW s1, v_257
    w = PACKUSWB s0, s1
weights:
    // alpha weight 255 for a pixel with coverage, 0 for one without
    u32x4 none = PCMPEQD w, v_zero
    u32x4 wa = VANDN none, v_alpha
    w = VOR w, wa
    u16x8 w0 = PUNPCKLBW w, v_zero
    u16x8 w1 = PUNPCKHBW w, v_zero
    u16x8 d0 = PUNPCKLBW dv, v_zero
    u16x8 d1 = PUNPCKHBW dv, v_zero
    u16x8 i0 = VXOR w0, v_255
    u16x8 i1 = VXOR w1, v_255
    w0 = VMUL w0, v_s16
    w1 = VMUL w1, v_s16
    d0 = VMUL d0, i0
    d1 = VMUL d1, i1
    w0 = VADD w0, d0
    w1 = VADD w1, d1
    w0 = VADD w0, v_bias
    w1 = VADD w1, v_bias
    w0 = PMULHUW w0, v_257
    w1 = PMULHUW w1, v_257
    u32x4 result = PACKUSWB w0, w1
    [row + index * 4] = VST result
next_quad:
    BEQ index, last, next_row
    index = ADD index, 4
    sample = ADD sample, 12
    BLE index, last, quad
    // the last four pixels, some of them done
    index = MOV last
    sample = LEA [coverage + last3]
    JMP quad
next_row:
    rows = SUB rows, 1
    BEQ rows, 0, finish
    row = LEA [row + stride * 4]
    coverage = LEA [coverage + pitch]
    JMP row_start
finish:
    RET count
narrow:
    u32 full = 255
    u32 source_red = SHR color, 16
    source_red = AND source_red, full
    u32 source_green = SHR color, 8
    source_green = AND source_green, full
    u32 source_blue = AND color, full
narrow_row:
    anyptr at = MOV coverage
    index = 0
pixel:
    u8 red_byte = LD [at]
    u8 green_byte = LD [at + 1]
    u8 blue_byte = LD [at + 2]
    u32 red = UEXT red_byte
    u32 green_w = UEXT green_byte
    u32 blue = UEXT blue_byte
    BEQ opacity, 255, blend
    red = MUL red, opacity
    green_w = MUL green_w, opacity
    blue = MUL blue, opacity
    red = ADD red, 128
    green_w = ADD green_w, 128
    blue = ADD blue, 128
    u32 correction = SHR red, 8
    red = ADD red, correction
    red = SHR red, 8
    correction = SHR green_w, 8
    green_w = ADD green_w, correction
    green_w = SHR green_w, 8
    correction = SHR blue, 8
    blue = ADD blue, correction
    blue = SHR blue, 8
blend:
    u32 active = OR red, green_w
    active = OR active, blue
    BEQ active, 0, advance
    u32 dst = LD [row + index * 4]
    u32 dest_red = SHR dst, 16
    dest_red = AND dest_red, full
    u32 dest_green = SHR dst, 8
    dest_green = AND dest_green, full
    u32 dest_blue = AND dst, full
    u32 inverse = SUB full, red
    dest_red = MUL dest_red, inverse
    red = MUL source_red, red
    red = ADD red, dest_red
    inverse = SUB full, green_w
    dest_green = MUL dest_green, inverse
    green_w = MUL source_green, green_w
    green_w = ADD green_w, dest_green
    inverse = SUB full, blue
    dest_blue = MUL dest_blue, inverse
    blue = MUL source_blue, blue
    blue = ADD blue, dest_blue
    red = ADD red, 128
    green_w = ADD green_w, 128
    blue = ADD blue, 128
    correction = SHR red, 8
    red = ADD red, correction
    red = SHR red, 8
    correction = SHR green_w, 8
    green_w = ADD green_w, correction
    green_w = SHR green_w, 8
    correction = SHR blue, 8
    blue = ADD blue, correction
    blue = SHR blue, 8
    red = SHL red, 16
    green_w = SHL green_w, 8
    u32 out = OR opaque, red
    out = OR out, green_w
    out = OR out, blue
    [row + index * 4] = ST out
advance:
    at = ADD at, 3
    index = ADD index, 1
    BLT index, count, pixel
    rows = SUB rows, 1
    BEQ rows, 0, done
    row = LEA [row + stride * 4]
    coverage = LEA [coverage + pitch]
    JMP narrow_row
done:
    RET index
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
inst STNT(vreg v, reg64 base, imm off) -> {
    return stnt_code(v.id as u8, base.id as u8, off.val)
}

// Orders the movntdq stores before the stores after it (sfence).
#target amd64
inst SFENCE() -> {
    return [0x0f, 0xae, 0xf8]
}

// The n bytes at src to dst as memmove moves them: forward when dst is below src, backward when it is above, so
// that each byte is read before a store can change it. n is at least 128, dst and src are at least 64 bytes apart
// and skip is the bytes from dst to its first cache line boundary (0..63). The whole lines of dst go with movntdq,
// which writes a line to memory without reading it first, as an ordinary store does to own it: a frame larger than
// the caches moves to memory sooner. The partial first and last 64 bytes go with ordinary stores, over lines the
// loop also writes with the same bytes: first the one outside src, last the one src holds until the loop has read
// it. stream_fence must follow before another thread reads dst.
#target amd64
pub asm move_stream(anyptr dst, anyptr src, int n, int skip):int {
    i64 last = SUB n, 64
    anyptr src_last = LEA [src + last]
    anyptr dst_last = LEA [dst + last]
    u32x4 h0 = VLD [src]
    u32x4 h1 = VLD [src + 16]
    u32x4 h2 = VLD [src + 32]
    u32x4 h3 = VLD [src + 48]
    u32x4 t0 = VLD [src_last]
    u32x4 t1 = VLD [src_last + 16]
    u32x4 t2 = VLD [src_last + 32]
    u32x4 t3 = VLD [src_last + 48]
    i64 i = MOV skip
    BUGT dst, src, backward
    [dst] = VST h0
    [dst + 16] = VST h1
    [dst + 32] = VST h2
    [dst + 48] = VST h3
forward:
    BGT i, last, forward_done
    anyptr s = LEA [src + i]
    anyptr d = LEA [dst + i]
    u32x4 v0 = VLD [s]
    u32x4 v1 = VLD [s + 16]
    u32x4 v2 = VLD [s + 32]
    u32x4 v3 = VLD [s + 48]
    STNT v0, d, 0
    STNT v1, d, 16
    STNT v2, d, 32
    STNT v3, d, 48
    i = ADD i, 64
    JMP forward
forward_done:
    [dst_last] = VST t0
    [dst_last + 16] = VST t1
    [dst_last + 32] = VST t2
    [dst_last + 48] = VST t3
    RET n
backward:
    [dst_last] = VST t0
    [dst_last + 16] = VST t1
    [dst_last + 32] = VST t2
    [dst_last + 48] = VST t3
    // the last whole line
    i64 whole = SUB last, skip
    i64 lines = -64
    whole = AND whole, lines
    i = ADD i, whole
back:
    BLT i, skip, backward_done
    s = LEA [src + i]
    d = LEA [dst + i]
    v0 = VLD [s]
    v1 = VLD [s + 16]
    v2 = VLD [s + 32]
    v3 = VLD [s + 48]
    STNT v0, d, 0
    STNT v1, d, 16
    STNT v2, d, 32
    STNT v3, d, 48
    i = SUB i, 64
    JMP back
backward_done:
    [dst] = VST h0
    [dst + 16] = VST h1
    [dst + 32] = VST h2
    [dst + 48] = VST h3
    RET n
}

// The movntdq stores of move_stream before any store after it, which another thread may wait on to read them.
#target amd64
pub asm stream_fence():int {
    SFENCE
    RET 0
}
