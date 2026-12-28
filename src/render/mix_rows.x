mod render

import cpui.src.simd
import cpui.src.simd.{avx2_here}

// Rows blended with one color at one weight, all of them in one call: rectangles that are not opaque. A channel is
// (color * weight + under * (255 - weight) + 128) * 257 >> 16, as mix_pixel and mix_pixel_alpha have it, and what comes
// from the color is the same for all. The color's own alpha counts as 255. Without `keep_alpha` the pixels stay opaque:
// their alpha weighs nothing then and that of the color all.
//
// The last pixels of a row that a vector does not divide are blended first, from the row as it is, and stored last: they
// overlap others, which come out the same.

// color * weight + 128 of the four channels, 16 bits each, blue first.
fn mix_rows_color(u32 color, u32 weight, int keep_alpha):u64 {
    var w = weight as u64
    var a = w
    if keep_alpha == 0 { a = 255 }
    var c = color as u64
    return ((c & 255) * w + 128) | ((((c >> 8) & 255) * w + 128) << 16) | ((((c >> 16) & 255) * w + 128) << 32) | ((a * 255 + 128) << 48)
}

// What the pixels under it weigh, in the same way.
fn mix_rows_rest(u32 weight, int keep_alpha):u64 {
    var w = 255 - (weight as u64)
    if keep_alpha == 0 { return w * 0x100010001 }
    return w * 0x1000100010001
}

#target arm64, riscv64
pub fn mix_rows(anyptr dst, int count, u32 color, u32 weight, int keep_alpha, int rows, int stride):int {
    return mix_rows_4(dst, count, mix_rows_color(color, weight, keep_alpha), mix_rows_rest(weight, keep_alpha), rows, stride)
}

#target amd64
pub fn mix_rows(anyptr dst, int count, u32 color, u32 weight, int keep_alpha, int rows, int stride):int {
    var made = mix_rows_color(color, weight, keep_alpha)
    var rest = mix_rows_rest(weight, keep_alpha)
    if count >= 16 && avx2_here() { return mix_rows_8(dst, count, made, rest, rows, stride) }
    return mix_rows_4(dst, count, made, rest, rows, stride)
}

// `len` pixels of one row.
pub fn mix_span(anyptr row, int len, u32 color, u32 weight, int keep_alpha):int {
    return mix_rows(row, len, color, weight, keep_alpha, 1, 0)
}

// The rows, of as many pixels as a step has or more.
#target arm64, amd64
macro MIX_ROWS(reg dst, reg count, reg rows, reg stride, reg c, reg w, reg k, reg z, imm step) -> quote {
    i64 last = SHL $count, 2
    last = SUB last, $step
next_row:
    BLE $rows, 0, out
    anyptr end = ADD $dst, last
    @PIXELS_LD(e, end, 0, $step)
    @MIX(e, $c, $w, $k, $z, $step)
    BUGE $dst, end, final
    anyptr p = MOV $dst
next:
    @PIXELS_LD(d, p, 0, $step)
    @MIX(d, $c, $w, $k, $z, $step)
    @PIXELS_ST(d, p, 0, $step)
    p = ADD p, $step
    BULT p, end, next
final:
    @PIXELS_ST(e, end, 0, $step)
    $dst = ADD $dst, $stride
    $rows = SUB $rows, 1
    JMP next_row
out:
}

#target arm64, amd64
asm mix_rows_4(anyptr dst, int count, u64 color, u64 rest, int rows, int stride):int {
    BLE count, 0, done
    @MIX_READY(c, w, k, z, color, rest, 16)
    BLT count, 4, few
    @MIX_ROWS(dst, count, rows, stride, c, w, k, z, 16)
    RET count
few:
    BLE rows, 0, done
    @MIX_FEW(dst, count, c, w, k, z)
    dst = ADD dst, stride
    rows = SUB rows, 1
    JMP few
done:
    RET count
}

// mix_rows_4 for sixteen pixels or more a row, with AVX2.
#target amd64
asm mix_rows_8(anyptr dst, int count, u64 color, u64 rest, int rows, int stride):int {
    @MIX_READY(c, w, k, z, color, rest, 32)
    @MIX_ROWS(dst, count, rows, stride, c, w, k, z, 32)
    simd.Y_END
    RET count
}

#target riscv64
fn mix_rows_4(anyptr dst, int count, u64 color, u64 rest, int rows, int stride):int {
    var y = 0
    for y < rows {
        var i = 0
        for i < count {
            var p = (dst as int + y * stride + i * 4) as anyptr as ptr<u32>
            var under = *p as u64
            var made = 0 as u64
            var shift = 0 as u64
            for shift < 32 {
                var t = ((color >> (shift * 2)) & 0xffff) + ((under >> shift) & 255) * ((rest >> (shift * 2)) & 0xffff)
                made = made | (((t * 257) >> 16) << shift)
                shift += 8
            }
            *p = made as u32
            i += 1
        }
        y += 1
    }
    return count
}
