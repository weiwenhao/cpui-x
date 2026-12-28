mod render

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
    ab = VUMAXP ab, ab
    i64 $some = VGETD0 ab
}

#target arm64
macro MIX_READY(reg c, reg w, reg k, reg z, reg color, reg rest, imm step) -> quote {
    u16x8 $c = VINSD0 $color
    $c = VZIP1D $c, $c
    // the weights as bytes
    u16x8 $w = VINSD0 $rest
    $w = VZIP1D $w, $w
    $w = VUZP1B $w, $w
}

#target arm64
macro MIX(reg d, reg c, reg w, reg k, reg z, imm step) -> {
    if step.val == 8 {
        return quote {
            u16x8 lo = VUMLAL $c, $d, $w
            lo = VUSRA8 lo
            $d = VUZP2 lo, lo
        }
    }
    return quote {
        u16x8 lo = VUMLAL $c, $d, $w
        u16x8 hi = VUMLAL2 $c, $d, $w
        lo = VUSRA8 lo
        hi = VUSRA8 hi
        $d = VUZP2 lo, hi
    }
}

#target amd64
macro PIXELS_LD(reg d, reg p, imm at, imm step) -> {
    if step.val == 32 { return quote { u32x4 $d = Y_LOAD $p, $at } }
    return quote { u32x4 $d = VLD [$p + $at] }
}

#target amd64
macro PIXELS_ST(reg d, reg p, imm at, imm step) -> {
    if step.val == 32 { return quote { Y_STORE $d, $p, $at } }
    return quote { [$p + $at] = VST $d }
}

#target amd64
macro PIXELS_SOME(reg some, reg a, reg b, reg c, reg d, reg z, imm step) -> {
    if step.val == 32 {
        return quote {
            u32x4 ab = Y_OR $a, $b
            u32x4 cd = Y_OR $c, $d
            ab = Y_OR ab, cd
            i64 $some = Y_SOME ab
        }
    }
    return quote {
        u32x4 ab = VOR $a, $b
        u32x4 cd = VOR $c, $d
        ab = VOR ab, cd
        ab = PCMPEQD ab, $z
        i64 $some = PMOVMSKB ab
        $some = XOR $some, 0xffff
    }
}

#target amd64
macro MIX_READY(reg c, reg w, reg k, reg z, reg color, reg rest, imm step) -> {
    var made = quote {
        u16x8 $c = VMOVQ $color
        $c = PUNPCKLQDQ $c, $c
        u16x8 $w = VMOVQ $rest
        $w = PUNPCKLQDQ $w, $w
        u32 c257 = 0x01010101
        u16x8 $k = VSPLAT c257
        u32 zero = 0
        u16x8 $z = VINS4S zero
    }
    if step.val == 16 { return made }
    return quote {
        $made
        $c = Y_SPLAT64 $c
        $w = Y_SPLAT64 $w
        $k = Y_SPLAT64 $k
        $z = Y_SPLAT64 $z
    }
}

#target amd64
macro MIX(reg d, reg c, reg w, reg k, reg z, imm step) -> {
    if step.val == 32 {
        return quote {
            u16x8 lo = Y_PUNPCKLBW $d, $z
            u16x8 hi = Y_PUNPCKHBW $d, $z
            lo = Y_MUL lo, $w
            hi = Y_MUL hi, $w
            lo = Y_ADD lo, $c
            hi = Y_ADD hi, $c
            lo = Y_MULHUW lo, $k
            hi = Y_MULHUW hi, $k
            $d = Y_PACKUSWB lo, hi
        }
    }
    if step.val == 8 {
        return quote {
            u16x8 lo = PUNPCKLBW $d, $z
            lo = VMUL lo, $w
            lo = VADD lo, $c
            lo = PMULHUW lo, $k
            $d = PACKUSWB lo, lo
        }
    }
    return quote {
        u16x8 lo = PUNPCKLBW $d, $z
        u16x8 hi = PUNPCKHBW $d, $z
        lo = VMUL lo, $w
        hi = VMUL hi, $w
        lo = VADD lo, $c
        hi = VADD hi, $c
        lo = PMULHUW lo, $k
        hi = PMULHUW hi, $k
        $d = PACKUSWB lo, hi
    }
}

// `count` pixels at p, fewer than a step has.
#target arm64, amd64
macro MIX_FEW(reg p, reg count, reg c, reg w, reg k, reg z) -> quote {
    i64 i = 0
next:
    u32 one = LD [$p + i * 4]
    u32x4 d = VINS4S one
    @MIX(d, $c, $w, $k, $z, 8)
    one = VGETS d
    [$p + i * 4] = ST one
    i = ADD i, 1
    BLT i, $count, next
}
