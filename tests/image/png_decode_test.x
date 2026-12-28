import allocator as ac
import cpui.src.image.{PNG_DAMAGED, PNG_TOO_LARGE, png_decode, png_encode}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn push_u32be(ptr<vec<u8>> out, int value) {
    out.push(((value >> 24) & 255) as u8)
    out.push(((value >> 16) & 255) as u8)
    out.push(((value >> 8) & 255) as u8)
    out.push((value & 255) as u8)
}

fn push_bytes(ptr<vec<u8>> out, ptr<u8> bytes, int len) {
    for i in 0..len { out.push(*((bytes as anyptr as int + i) as anyptr as ptr<u8>)) }
}

fn push_chunk(ptr<vec<u8>> out, string kind, int len) {
    push_u32be(out, len)
    for i in 0..4 { out.push(kind[i] as u8) }
}

// A PNG whose compressed data is `head` and then `count` times `unit`. The checksums of its chunks are zero, as decoding
// does not look at them.
fn png_repeating(int width, int height, u8 depth, u8 color, u8 interlaced, ptr<u8> head, int head_len, ptr<u8> unit, int unit_len, int count):vec<u8> {
    [u8; 8] sig = [137, 80, 78, 71, 13, 10, 26, 10]
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    push_bytes(&out, &sig[0], 8)
    push_chunk(&out, 'IHDR', 13)
    push_u32be(&out, width)
    push_u32be(&out, height)
    out.push(depth)
    out.push(color)
    out.push(0)
    out.push(0)
    out.push(interlaced)
    push_u32be(&out, 0)
    push_chunk(&out, 'IDAT', head_len + unit_len * count)
    push_bytes(&out, head, head_len)
    for i in 0..count { push_bytes(&out, unit, unit_len) }
    push_u32be(&out, 0)
    push_chunk(&out, 'IEND', 0)
    push_u32be(&out, 0)
    return out
}

// Whether `png` is the gray 4 x 4 image with 5 + 10x + 40y at (x, y).
fn is_gray_4x4(vec<u8> png):bool {
    var d = png_decode(&png[0] as anyptr, png.len(), 16)
    var same = d.ok && d.rgba.len() == 64
    if same {
        for i in 0..16 {
            var gray = (5 + (i % 4) * 10 + (i / 4) * 40) as u8
            if d.rgba[i * 4] != gray || d.rgba[i * 4 + 2] != gray || d.rgba[i * 4 + 3] != 255 { same = false }
        }
    }
    d.rgba.deinit()
    return same
}

// Data that goes on after the rows: the image is what the rows say, and the rest is not inflated, let alone kept. That of
// the bombs has no end, so that inflating all of it fails.
fn data_past_the_rows() {
    // Seven zeros more than the rows, and the right checksum.
    [u8; 30] surplus = [120, 218, 99, 96, 229, 151, 84, 102, 208, 53, 119, 244, 102, 8, 141, 207, 44, 102, 168, 109, 159, 56, 155, 1, 2, 0, 68, 179, 5, 1]
    check(is_gray_4x4(png_repeating(4, 4, 8, 0, 0, &surplus[0], 30, &surplus[0], 0, 0)), 'a little surplus data')
    // One byte less than the rows, and the right checksum.
    [u8; 27] short = [120, 218, 99, 96, 229, 151, 84, 102, 208, 53, 119, 244, 102, 8, 141, 207, 44, 102, 168, 109, 159, 8, 0, 28, 171, 4, 102]
    var short_png = png_repeating(4, 4, 8, 0, 0, &short[0], 27, &surplus[0], 0, 0)
    var ds = png_decode(&short_png[0] as anyptr, short_png.len(), 16)
    check(!ds.ok && ds.error == PNG_DAMAGED, 'a byte less than the rows need')
    // The rows end within a stored block.
    [u8; 27] stored = [120, 1, 0, 255, 255, 0, 0, 0, 5, 15, 25, 35, 0, 45, 55, 65, 75, 0, 85, 95, 105, 115, 0, 125, 135, 145, 155]
    [u8; 1] zero = [0]
    check(is_gray_4x4(png_repeating(4, 4, 8, 0, 0, &stored[0], 27, &zero[0], 1, 65535 - 20 + 4)), 'stored block longer than the rows')
    // Fixed codes: the rows, then copies of 258 bytes from 8 before, 200 MB of them. The first one starts where the rows end.
    [u8; 23] fixed = [120, 1, 99, 96, 229, 151, 84, 102, 208, 53, 119, 244, 102, 8, 141, 207, 44, 102, 168, 109, 159, 56, 123]
    [u8; 7] copies = [148, 30, 165, 71, 233, 81, 122]
    check(is_gray_4x4(png_repeating(4, 4, 8, 0, 0, &fixed[0], 23, &copies[0], 7, 200000)), 'fixed bomb')
    // Dynamic codes: the rows of the seven passes, then 200 MB of copies of two bits each, which are zero.
    [u8; 46] adam7 = [120, 1, 237, 224, 177, 1, 128, 32, 0, 0, 32, 184, 56, 59, 59, 59, 59, 59, 59, 59, 59, 59, 59, 59, 59, 55, 55, 247, 108, 143, 64, 136, 33, 135, 185, 67, 42, 97, 157, 80, 91, 31, 225, 62, 239, 7]
    check(is_gray_4x4(png_repeating(4, 4, 8, 0, 1, &adam7[0], 46, &zero[0], 1, 200000)), 'dynamic bomb, interlaced')
    // The same with 16 bits a sample, whose rows are longer than the image: 2 x 2 RGBA.
    [u8; 48] deep = [120, 1, 237, 224, 177, 9, 192, 48, 0, 0, 32, 36, 73, 150, 144, 36, 127, 36, 233, 214, 182, 255, 159, 214, 71, 52, 196, 154, 106, 174, 165, 182, 218, 235, 168, 179, 134, 85, 119, 61, 245, 170, 119, 125, 234, 91, 191, 10]
    var deep_png = png_repeating(2, 2, 16, 6, 0, &deep[0], 48, &zero[0], 1, 200000)
    var dd = png_decode(&deep_png[0] as anyptr, deep_png.len(), 4)
    check(dd.ok && dd.rgba.len() == 16 && dd.rgba[0] == 1 && dd.rgba[7] == 14 && dd.rgba[15] == 54, 'dynamic bomb, 16 bits')
    // More pixels than 63 bits count, whose rows and image seem to take a few bytes.
    var wide_png = png_repeating(3613536834, 3828674977, 16, 6, 0, &deep[0], 48, &zero[0], 1, 1000)
    var dw = png_decode(&wide_png[0] as anyptr, wide_png.len(), 64 * 1024 * 1024)
    check(!dw.ok && dw.error == PNG_TOO_LARGE, 'a pixel count past 63 bits')
}

fn size_without_data(ptr<u8> png, int len) {
    var size = png as anyptr as int + 16
    *(size as anyptr as ptr<u64>) = 0x0000000100000001
    var d = png_decode(png as anyptr, len, 1 << 50)
    check(!d.ok && d.error == PNG_DAMAGED, 'a size that the data cannot fill')
}

fn main() {
    // 1. Stored DEFLATE roundtrip (RGBA & RGB opaque)
    [u8; 8] px = [255,0,0,255, 0,255,0,128]
    var p = png_encode(2, 1, &px[0] as anyptr, 8)
    var d = png_decode(&p[0] as anyptr, p.len(), 100)
    check(d.ok && d.width == 2 && d.height == 1, 'decode RGBA extent')
    check(d.rgba.len() == 8 && d.rgba[0] == 255 && d.rgba[3] == 255, 'decode pixel 0')
    check(d.rgba[4] == 0 && d.rgba[5] == 255 && d.rgba[7] == 128, 'decode pixel 1 alpha')
    [u8; 8] one = [1,2,3,255, 4,5,6,255]
    var op = png_encode(1, 2, &one[0] as anyptr, 8)
    var od = png_decode(&op[0] as anyptr, op.len(), 100)
    check(od.ok && od.width == 1 && od.height == 2 && od.rgba.len() == 8, 'decode RGB opaque')
    check(!png_decode(&p[0] as anyptr, p.len(), 1).ok, 'max_pixels rejects')
    // png.rs: a chunk cut short ends the chunks, as IEND does: here the IEND's CRC.
    check(png_decode(&p[0] as anyptr, p.len() - 1, 100).ok, 'cut-short IEND still decodes')
    check(!png_decode(&p[0] as anyptr, p.len() - 30, 100).ok, 'truncated rejects')
    d.rgba.deinit(); od.rgba.deinit(); p.deinit(); op.deinit()

    // 2. Fixed Huffman DEFLATE (BTYPE=1) with LZ77 back-reference
    [u8; 75] fixed_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 4, 0, 0, 0, 1, 8, 6, 0, 0, 0, 249, 60, 15, 205, 0, 0, 0, 18, 73, 68, 65, 84, 120, 156, 99, 224, 18, 145, 251, 15, 195, 26, 70, 54, 13, 0, 36, 164, 4, 200, 237, 238, 63, 7, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var df = png_decode(&fixed_png[0] as anyptr, 75, 100)
    check(df.ok && df.width == 4 && df.height == 1 && df.rgba.len() == 16, 'decode fixed Huffman compressed RGBA')
    check(df.rgba[0] == 10 && df.rgba[4] == 10 && df.rgba[8] == 10 && df.rgba[12] == 40 && df.rgba[15] == 128, 'decode fixed Huffman LZ77 repeated pixels exact')
    df.rgba.deinit()

    // Corrupt Adler-32 byte in fixed_png -> must reject!
    fixed_png[58] = fixed_png[58] ^ 1
    var bad_adler = png_decode(&fixed_png[0] as anyptr, 75, 100)
    check(!bad_adler.ok, 'corrupted zlib Adler-32 rejected')
    bad_adler.rgba.deinit()

    // 3. Dynamic Huffman DEFLATE (BTYPE=2) 16x16 RGBA
    [u8; 482] dyn_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 16, 0, 0, 0, 16, 8, 6, 0, 0, 0, 31, 243, 255, 97, 0, 0, 1, 169, 73, 68, 65, 84, 120, 218, 213, 211, 33, 78, 32, 49, 0, 133, 225, 106, 70, 146, 76, 178, 178, 6, 76, 253, 4, 91, 129, 218, 74, 146, 58, 196, 88, 82, 1, 106, 124, 87, 215, 146, 241, 171, 80, 92, 128, 27, 144, 192, 29, 112, 220, 129, 238, 119, 141, 245, 223, 251, 221, 11, 225, 46, 204, 155, 135, 101, 62, 94, 175, 243, 229, 39, 206, 175, 215, 52, 175, 158, 182, 121, 127, 145, 231, 243, 123, 153, 159, 189, 206, 203, 219, 125, 254, 254, 213, 230, 159, 143, 99, 190, 125, 247, 25, 238, 134, 205, 105, 243, 119, 134, 251, 139, 0, 46, 224, 10, 70, 48, 129, 27, 152, 193, 2, 86, 112, 23, 111, 226, 135, 120, 23, 31, 54, 167, 141, 192, 219, 119, 0, 23, 112, 5, 35, 152, 192, 13, 204, 96, 1, 43, 184, 139, 55, 241, 67, 188, 139, 15, 155, 211, 70, 224, 234, 41, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 231, 35, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 245, 26, 192, 5, 92, 193, 8, 38, 112, 3, 51, 88, 192, 10, 238, 226, 77, 252, 16, 239, 226, 195, 230, 180, 17, 248, 253, 43, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 242, 19, 192, 5, 92, 193, 8, 38, 112, 3, 51, 88, 192, 10, 238, 226, 77, 252, 16, 239, 226, 195, 230, 180, 17, 184, 188, 13, 224, 2, 174, 96, 4, 19, 184, 129, 25, 44, 96, 5, 119, 241, 38, 126, 136, 119, 241, 97, 115, 218, 8, 60, 94, 7, 112, 1, 87, 48, 130, 9, 220, 192, 12, 22, 176, 130, 187, 120, 19, 63, 196, 187, 248, 176, 57, 109, 4, 62, 123, 0, 23, 112, 5, 35, 152, 192, 13, 204, 96, 1, 43, 184, 139, 55, 241, 67, 188, 139, 15, 155, 211, 70, 224, 230, 33, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 252, 30, 192, 5, 92, 193, 8, 38, 112, 3, 51, 88, 192, 10, 238, 226, 77, 252, 16, 239, 226, 195, 230, 180, 17, 248, 255, 207, 244, 15, 236, 131, 66, 99, 10, 67, 22, 36, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var dd = png_decode(&dyn_png[0] as anyptr, 482, 1024)
    var dyn_ok = dd.ok && dd.width == 16 && dd.height == 16 && dd.rgba.len() == 1024
    if dyn_ok {
        var y = 0
        for y < 16 {
            var x = 0
            for x < 16 {
                var v = (((x * 3 + y * 5) % 13) * 19) as u8
                var off = (y * 16 + x) * 4
                if dd.rgba[off] != v || dd.rgba[off + 1] != ((v ^ 0x55) & 255) || dd.rgba[off + 2] != ((x * 11) & 255) as u8 || dd.rgba[off + 3] != 255 {
                    dyn_ok = false
                }
                x += 1
            }
            y += 1
        }
    }
    check(dyn_ok, 'decode dynamic Huffman (BTYPE=2) 16x16 RGBA all 256 pixels exact')
    dd.rgba.deinit()

    // 4. 2-bit Indexed Palette (PLTE) + tRNS alpha table
    [u8; 105] plte_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 4, 0, 0, 0, 1, 2, 3, 0, 0, 0, 132, 82, 231, 94, 0, 0, 0, 12, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0, 214, 2, 143, 123, 0, 0, 0, 2, 116, 82, 78, 83, 255, 64, 147, 107, 113, 218, 0, 0, 0, 10, 73, 68, 65, 84, 120, 218, 99, 144, 6, 0, 0, 29, 0, 28, 35, 124, 143, 172, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var dp = png_decode(&plte_png[0] as anyptr, 105, 100)
    check(dp.ok && dp.width == 4 && dp.height == 1 && dp.rgba.len() == 16, 'decode 2-bit PLTE + tRNS extent')
    check(dp.rgba[0] == 255 && dp.rgba[3] == 255 && dp.rgba[5] == 255 && dp.rgba[7] == 64 && dp.rgba[10] == 255 && dp.rgba[11] == 255 && dp.rgba[12] == 255 && dp.rgba[13] == 255 && dp.rgba[14] == 0, 'decode 2-bit PLTE + tRNS pixels exact')
    dp.rgba.deinit()

    // 5. 16-bit Grayscale + tRNS transparent key
    [u8; 84] gray16_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 1, 16, 0, 0, 0, 0, 129, 217, 252, 21, 0, 0, 0, 2, 116, 82, 78, 83, 18, 52, 47, 211, 73, 94, 0, 0, 0, 13, 73, 68, 65, 84, 120, 218, 99, 16, 50, 105, 248, 15, 0, 2, 232, 1, 198, 245, 83, 199, 183, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var dg = png_decode(&gray16_png[0] as anyptr, 84, 100)
    check(dg.ok && dg.width == 2 && dg.height == 1 && dg.rgba.len() == 8, 'decode 16-bit gray + tRNS extent')
    check(dg.rgba[0] == 0x12 && dg.rgba[3] == 0 && dg.rgba[4] == 0x80 && dg.rgba[7] == 255, 'decode 16-bit gray + tRNS pixels exact')
    dg.rgba.deinit()

    // 6. Adam7 interlaced 3x2 RGB
    [u8; 87] adam7_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 3, 0, 0, 0, 2, 8, 2, 0, 0, 1, 101, 17, 193, 219, 0, 0, 0, 30, 73, 68, 65, 84, 120, 218, 99, 96, 100, 98, 102, 96, 231, 224, 100, 96, 97, 101, 99, 224, 226, 230, 225, 229, 227, 23, 16, 20, 2, 0, 4, 246, 0, 172, 220, 56, 54, 234, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var da = png_decode(&adam7_png[0] as anyptr, 87, 100)
    check(da.ok && da.width == 3 && da.height == 2 && da.rgba.len() == 24, 'decode Adam7 interlaced RGB extent')
    check(da.rgba[0] == 1 && da.rgba[4] == 4 && da.rgba[8] == 7 && da.rgba[12] == 10 && da.rgba[16] == 13 && da.rgba[20] == 16 && da.rgba[22] == 18 && da.rgba[23] == 255, 'decode Adam7 interlaced pixels exact')
    da.rgba.deinit()

    // 7. More data than the rows need
    data_past_the_rows()

    // 8. A few bytes that say they are 2^24 x 2^24 pixels: no memory is taken for them
    size_without_data(&gray16_png[0], 84)

    println('png_decode tests:', g_pass, 'passed,', g_fail, 'failed')
}
