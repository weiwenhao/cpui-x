mod render

import cpui.src.simd

// What loops over pixels are made of (mix_rows.x, fade_row.x), so that each is written once for arm64 and amd64: here is what
// the processors do in different ways. `step` is how many bytes at a time: 16, or 32 with AVX2.
//
// PIXELS_LD loads the pixels `at` bytes from p, PIXELS_ST stores them, and PIXELS_SOME makes `some` 0 when a to d are
// nothing.
//
// MIX makes the pixels `d` (c + d * w) * 257 >> 16 in every channel, the first two of them in a step of 8. MIX_READY fills
// the registers it takes from c and w of four channels, 16 bits each; k and z are left alone on arm64.

#target arm64
macro PIXELS_LD(reg d, reg p, imm at, imm step) -> quote { u32x4 $d = VLD [$p + $at] }

#target arm64
macro PIXELS_ST(reg d, reg p, imm at, imm step) -> quote { [$p + $at] = VST $d }

#target arm64
macro PIXELS_SOME(reg some, reg a, reg b, reg c, reg d, reg z, imm step) -> quote {
    u32x4 ab = VOR $a, $b
    u32x4 cd = VOR $c, $d
    ab = VOR ab, cd
    ab = simd.VUMAXP ab, ab
    i64 $some = simd.VGETD0 ab
}

#target arm64
macro MIX_READY(reg c, reg w, reg k, reg z, reg color, reg rest, imm step) -> quote {
    u16x8 $c = simd.VINSD0 $color
    $c = simd.VZIP1D $c, $c
    // the weights as bytes
    u16x8 $w = simd.VINSD0 $rest
    $w = simd.VZIP1D $w, $w
    $w = simd.VUZP1B $w, $w
}

#target arm64
macro MIX(reg d, reg c, reg w, reg k, reg z, imm step) -> {
    if step.val == 8 {
        return quote {
            u16x8 lo = simd.VUMLAL $c, $d, $w
            lo = simd.VUSRA8 lo
            $d = simd.VUZP2 lo, lo
        }
    }
    return quote {
        u16x8 lo = simd.VUMLAL $c, $d, $w
        u16x8 hi = simd.VUMLAL2 $c, $d, $w
        lo = simd.VUSRA8 lo
        hi = simd.VUSRA8 hi
        $d = simd.VUZP2 lo, hi
    }
}

#target amd64
macro PIXELS_LD(reg d, reg p, imm at, imm step) -> {
    if step.val == 32 { return quote { u32x8 $d = VLD [$p + $at] } }
    return quote { u32x4 $d = VLD [$p + $at] }
}

#target amd64
macro PIXELS_ST(reg d, reg p, imm at, imm step) -> quote { [$p + $at] = VST $d }

#target amd64
macro PIXELS_SOME(reg some, reg a, reg b, reg c, reg d, reg z, imm step) -> {
    if step.val == 32 {
        return quote {
            u32x8 ab = simd.Y_OR $a, $b
            u32x8 cd = simd.Y_OR $c, $d
            ab = simd.Y_OR ab, cd
            i64 $some = simd.Y_SOME ab
        }
    }
    return quote {
        u32x4 ab = VOR $a, $b
        u32x4 cd = VOR $c, $d
        ab = VOR ab, cd
        ab = simd.PCMPEQD ab, $z
        i64 $some = simd.PMOVMSKB ab
        $some = XOR $some, 0xffff
    }
}

#target amd64
macro MIX_READY(reg c, reg w, reg k, reg z, reg color, reg rest, imm step) -> {
    if step.val == 32 {
        return quote {
            u16x8 low = simd.VMOVQ $color
            u16x16 $c = simd.Y_SPLAT64 low
            low = simd.VMOVQ $rest
            u16x16 $w = simd.Y_SPLAT64 low
            u64 c257 = 0x0101010101010101
            low = simd.VMOVQ c257
            u16x16 $k = simd.Y_SPLAT64 low
            u16x16 $z = simd.Y_XOR $k, $k
        }
    }
    return quote {
        u16x8 $c = simd.VMOVQ $color
        $c = simd.PUNPCKLQDQ $c, $c
        u16x8 $w = simd.VMOVQ $rest
        $w = simd.PUNPCKLQDQ $w, $w
        u32 c257 = 0x01010101
        u16x8 $k = simd.VSPLAT c257
        u32 zero = 0
        u16x8 $z = simd.VINS4S zero
    }
}

#target amd64
macro MIX(reg d, reg c, reg w, reg k, reg z, imm step) -> {
    if step.val == 32 {
        return quote {
            u16x16 lo = simd.Y_PUNPCKLBW $d, $z
            u16x16 hi = simd.Y_PUNPCKHBW $d, $z
            lo = simd.Y_MUL lo, $w
            hi = simd.Y_MUL hi, $w
            lo = simd.Y_ADD lo, $c
            hi = simd.Y_ADD hi, $c
            lo = simd.Y_MULHUW lo, $k
            hi = simd.Y_MULHUW hi, $k
            $d = simd.Y_PACKUSWB lo, hi
        }
    }
    if step.val == 8 {
        return quote {
            u16x8 lo = simd.PUNPCKLBW $d, $z
            lo = VMUL lo, $w
            lo = VADD lo, $c
            lo = simd.PMULHUW lo, $k
            $d = simd.PACKUSWB lo, lo
        }
    }
    return quote {
        u16x8 lo = simd.PUNPCKLBW $d, $z
        u16x8 hi = simd.PUNPCKHBW $d, $z
        lo = VMUL lo, $w
        hi = VMUL hi, $w
        lo = VADD lo, $c
        hi = VADD hi, $c
        lo = simd.PMULHUW lo, $k
        hi = simd.PMULHUW hi, $k
        $d = simd.PACKUSWB lo, hi
    }
}

// `count` pixels at p, fewer than a step has.
#target arm64, amd64
macro MIX_FEW(reg p, reg count, reg c, reg w, reg k, reg z) -> quote {
    i64 i = 0
next:
    u32 one = LD [$p + i * 4]
    u32x4 d = simd.VINS4S one
    @MIX(d, $c, $w, $k, $z, 8)
    one = simd.VGETS d
    [$p + i * 4] = ST one
    i = ADD i, 1
    BLT i, $count, next
}
