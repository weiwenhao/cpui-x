mod render

// Every channel of a row's pixels times m / 255, which fades what was drawn there: (channel * m + 128) * 257 >> 16. Much of
// such a row is often nothing, on a clear window: four steps of 0 are only read.
//
// The last pixels of a row that a step does not divide are made first, from the row as it is, and stored last: they
// overlap others, which come out the same.

// vptest a, a; setne d; movzx d, d: 0 when all of a is
#target amd64
inst Y_SOME(vreg a):(reg64 d) -> {
    u8 high = (d.id >> 3) as u8
    u8 low = (d.id & 7) as u8
    [u8] flag = [0x40 | high, 0x0f, 0x95, 0xc0 | low, 0x40 | (high << 2) | high, 0x0f, 0xb6, 0xc0 | (low << 3) | low]
    return code_cat(avx2_code(2, 1, 0x17, a.id as u8, 0, a.id as u8), flag)
}

#target arm64
pub fn fade_row(anyptr row, int count, u32 m):int {
    return fade_row_4(row, count, 0x0080008000800080, m as u64 * 0x0001000100010001)
}

#target amd64
pub fn fade_row(anyptr row, int count, u32 m):int {
    var rest = m as u64 * 0x0001000100010001
    if count >= 16 && avx2_here() { return fade_row_8(row, count, 0x0080008000800080, rest) }
    return fade_row_4(row, count, 0x0080008000800080, rest)
}

#target riscv64
pub fn fade_row(anyptr row, int count, u32 m):int {
    return mix_rows_4(row, count, 0x0080008000800080, m as u64 * 0x0001000100010001, 1, 0)
}

// The row, of as many pixels as a step has or more.
#target arm64, amd64
macro FADE_ROW(reg row, reg count, reg c, reg w, reg k, reg z, imm step) -> quote {
    i64 bytes = SHL $count, 2
    anyptr end = ADD $row, bytes
    end = SUB end, $step
    @PIXELS_LD(e, end, 0, $step)
    @MIX(e, $c, $w, $k, $z, $step)
    anyptr p = MOV $row
    anyptr four = SUB end, $(step.val * 3)
    BUGT p, four, rest
next:
    @PIXELS_LD(d0, p, 0, $step)
    @PIXELS_LD(d1, p, $step, $step)
    @PIXELS_LD(d2, p, $(step.val * 2), $step)
    @PIXELS_LD(d3, p, $(step.val * 3), $step)
    @PIXELS_SOME(some, d0, d1, d2, d3, $z, $step)
    BEQ some, 0, nothing
    @MIX(d0, $c, $w, $k, $z, $step)
    @MIX(d1, $c, $w, $k, $z, $step)
    @MIX(d2, $c, $w, $k, $z, $step)
    @MIX(d3, $c, $w, $k, $z, $step)
    @PIXELS_ST(d0, p, 0, $step)
    @PIXELS_ST(d1, p, $step, $step)
    @PIXELS_ST(d2, p, $(step.val * 2), $step)
    @PIXELS_ST(d3, p, $(step.val * 3), $step)
nothing:
    p = ADD p, $(step.val * 4)
    BULE p, four, next
rest:
    BUGE p, end, final
    @PIXELS_LD(d, p, 0, $step)
    @MIX(d, $c, $w, $k, $z, $step)
    @PIXELS_ST(d, p, 0, $step)
    p = ADD p, $step
    JMP rest
final:
    @PIXELS_ST(e, end, 0, $step)
}

#target arm64, amd64
asm fade_row_4(anyptr row, int count, u64 half, u64 rest):int {
    BLE count, 0, done
    @MIX_READY(c, w, k, z, half, rest, 16)
    BLT count, 4, few
    @FADE_ROW(row, count, c, w, k, z, 16)
    RET count
few:
    @MIX_FEW(row, count, c, w, k, z)
done:
    RET count
}

// fade_row_4 for sixteen pixels or more, with AVX2.
#target amd64
asm fade_row_8(anyptr row, int count, u64 half, u64 rest):int {
    @MIX_READY(c, w, k, z, half, rest, 32)
    @FADE_ROW(row, count, c, w, k, z, 32)
    Y_END
    RET count
}
