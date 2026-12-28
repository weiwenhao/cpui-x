mod render

import cpui.src.simd

// The coverage of 64 columns of a row at once. A row of a chart changes from pixel to pixel all along, and going from one
// column that has a cell to the next takes a jump for each that no processor guesses: here every column is added up, with a
// cell or without, four side by side.

// Columns with a cell among 64 from which on this is the shorter way.
const PATH_WORD_BUSY = 10

// The coverage `s` of the four columns `at` bytes from p on, whose covers add to that of the columns before them, `carry`,
// which becomes that of the last (zeno_coverage of a path filled where it winds, in 32 bits, not yet cut at 255).
#target arm64
macro PATH_FOUR(reg s, reg p, imm at, imm next, reg carry, reg zero) -> quote {
    u32x4 a = VLD [$p + $at]
    u32x4 b = VLD [$p + $next]
    u32x4 c = simd.VUZP1S a, b
    u32x4 $s = simd.VUZP2S a, b
    u32x4 t = simd.VEXT $zero, c, 12
    c = VADD c, t
    t = simd.VEXT $zero, c, 8
    c = VADD c, t
    c = VADD c, $carry
    $carry = simd.VDUPS3 c
    $s = VSUB $zero, $s
    $s = simd.VSSHR4S $s, 9
    $s = VADD $s, c
    t = simd.VSSHR4S $s, 31
    $s = VXOR $s, t
}

#target amd64
macro PATH_FOUR(reg s, reg p, imm at, imm next, reg carry, reg zero) -> quote {
    u32x4 a = VLD [$p + $at]
    u32x4 b = VLD [$p + $next]
    u32x4 c = simd.SHUFPS a, b, 0x88
    u32x4 $s = simd.SHUFPS a, b, 0xdd
    u32x4 t = simd.PSLLDQ c, 4
    c = VADD c, t
    t = simd.PSLLDQ c, 8
    c = VADD c, t
    c = VADD c, $carry
    $carry = simd.PSHUFD c, 0xff
    $s = VSUB $zero, $s
    $s = simd.PSRAD $s, 9
    $s = VADD $s, c
    t = simd.PSRAD $s, 31
    $s = VXOR $s, t
}

#target arm64
macro PATH_BYTES(reg d, reg a, reg b, reg c, reg e) -> quote {
    u16x8 lo = simd.VSQXTNP $a, $b
    u16x8 hi = simd.VSQXTNP $c, $e
    u8x16 $d = simd.VSQXTUNP lo, hi
}

#target amd64
macro PATH_BYTES(reg d, reg a, reg b, reg c, reg e) -> quote {
    u16x8 lo = simd.PACKSSDW $a, $b
    u16x8 hi = simd.PACKSSDW $c, $e
    u8x16 $d = simd.PACKUSWB lo, hi
}

#target arm64
macro PATH_SPLAT(reg d, reg x) -> quote { u32x4 $d = simd.VDUP4S $x }

#target amd64
macro PATH_SPLAT(reg d, reg x) -> quote { u32x4 $d = simd.VSPLAT $x }

// Writes the coverage of `times` 16 columns, whose cover and area lie at `sums` (path_sum_t), to `out`, and makes those 0.
// `cover` is what the columns before them add up to; returns that with theirs.
#target arm64, amd64
asm path_word(anyptr sums, anyptr out, i32 cover, int times):i32 {
    u32 none = 0
    u32x4 zero = simd.VINS4S none
    @PATH_SPLAT(carry, cover)
    i64 left = MOV times
next:
    @PATH_FOUR(a, sums, 0, 16, carry, zero)
    @PATH_FOUR(b, sums, 32, 48, carry, zero)
    @PATH_FOUR(c, sums, 64, 80, carry, zero)
    @PATH_FOUR(e, sums, 96, 112, carry, zero)
    @PATH_BYTES(d, a, b, c, e)
    [out] = VST d
    [sums] = VST zero
    [sums + 16] = VST zero
    [sums + 32] = VST zero
    [sums + 48] = VST zero
    [sums + 64] = VST zero
    [sums + 80] = VST zero
    [sums + 96] = VST zero
    [sums + 112] = VST zero
    sums = ADD sums, 128
    out = ADD out, 16
    left = SUB left, 1
    BGT left, 0, next
    i32 end = simd.VGETS carry
    RET end
}

#target riscv64
fn path_word(anyptr sums, anyptr out, i32 cover, int times):i32 {
    var i = 0
    for i < times * 16 {
        var sum = (sums as int + i * 8) as anyptr as ptr<path_sum_t>
        cover += sum.cover
        zeno_byte_set(out as ptr<u8>, i, zeno_coverage(ZENO_FILL_NON_ZERO, cover * (512 as i32) - sum.area))
        sum.cover = 0
        sum.area = 0
        i += 1
    }
    return cover
}

// How many bits of `v` are set.
fn path_bits(u64 v):int {
    v = v - ((v >> 1) & 0x5555555555555555)
    v = (v & 0x3333333333333333) + ((v >> 2) & 0x3333333333333333)
    v = (v + (v >> 4)) & 0x0f0f0f0f0f0f0f0f
    return ((v * 0x0101010101010101) >> 56) as int
}
