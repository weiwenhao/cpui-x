import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    // 1. Stored DEFLATE roundtrip (RGBA & RGB opaque)
    [u8; 8] px = [255,0,0,255, 0,255,0,128]
    var p = r.png_encode(2, 1, &px[0] as anyptr, 8)
    var d = r.png_decode(&p[0] as anyptr, p.len(), 100)
    check(d.ok && d.width == 2 && d.height == 1, 'decode RGBA extent')
    check(d.rgba.len() == 8 && d.rgba[0] == 255 && d.rgba[3] == 255, 'decode pixel 0')
    check(d.rgba[4] == 0 && d.rgba[5] == 255 && d.rgba[7] == 128, 'decode pixel 1 alpha')
    [u8; 8] one = [1,2,3,255, 4,5,6,255]
    var op = r.png_encode(1, 2, &one[0] as anyptr, 8)
    var od = r.png_decode(&op[0] as anyptr, op.len(), 100)
    check(od.ok && od.width == 1 && od.height == 2 && od.rgba.len() == 8, 'decode RGB opaque')
    check(!r.png_decode(&p[0] as anyptr, p.len(), 1).ok, 'max_pixels rejects')
    // png.rs: a chunk cut short ends the chunks, as IEND does: here the IEND's CRC.
    check(r.png_decode(&p[0] as anyptr, p.len() - 1, 100).ok, 'cut-short IEND still decodes')
    check(!r.png_decode(&p[0] as anyptr, p.len() - 30, 100).ok, 'truncated rejects')
    d.rgba.deinit(); od.rgba.deinit(); p.deinit(); op.deinit()

    // 2. Fixed Huffman DEFLATE (BTYPE=1) with LZ77 back-reference
    [u8; 75] fixed_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 4, 0, 0, 0, 1, 8, 6, 0, 0, 0, 249, 60, 15, 205, 0, 0, 0, 18, 73, 68, 65, 84, 120, 156, 99, 224, 18, 145, 251, 15, 195, 26, 70, 54, 13, 0, 36, 164, 4, 200, 237, 238, 63, 7, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var df = r.png_decode(&fixed_png[0] as anyptr, 75, 100)
    check(df.ok && df.width == 4 && df.height == 1 && df.rgba.len() == 16, 'decode fixed Huffman compressed RGBA')
    check(df.rgba[0] == 10 && df.rgba[4] == 10 && df.rgba[8] == 10 && df.rgba[12] == 40 && df.rgba[15] == 128, 'decode fixed Huffman LZ77 repeated pixels exact')
    df.rgba.deinit()

    // Corrupt Adler-32 byte in fixed_png -> must reject!
    fixed_png[58] = fixed_png[58] ^ 1
    var bad_adler = r.png_decode(&fixed_png[0] as anyptr, 75, 100)
    check(!bad_adler.ok, 'corrupted zlib Adler-32 rejected')
    bad_adler.rgba.deinit()

    // 3. Dynamic Huffman DEFLATE (BTYPE=2) 16x16 RGBA
    [u8; 482] dyn_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 16, 0, 0, 0, 16, 8, 6, 0, 0, 0, 31, 243, 255, 97, 0, 0, 1, 169, 73, 68, 65, 84, 120, 218, 213, 211, 33, 78, 32, 49, 0, 133, 225, 106, 70, 146, 76, 178, 178, 6, 76, 253, 4, 91, 129, 218, 74, 146, 58, 196, 88, 82, 1, 106, 124, 87, 215, 146, 241, 171, 80, 92, 128, 27, 144, 192, 29, 112, 220, 129, 238, 119, 141, 245, 223, 251, 221, 11, 225, 46, 204, 155, 135, 101, 62, 94, 175, 243, 229, 39, 206, 175, 215, 52, 175, 158, 182, 121, 127, 145, 231, 243, 123, 153, 159, 189, 206, 203, 219, 125, 254, 254, 213, 230, 159, 143, 99, 190, 125, 247, 25, 238, 134, 205, 105, 243, 119, 134, 251, 139, 0, 46, 224, 10, 70, 48, 129, 27, 152, 193, 2, 86, 112, 23, 111, 226, 135, 120, 23, 31, 54, 167, 141, 192, 219, 119, 0, 23, 112, 5, 35, 152, 192, 13, 204, 96, 1, 43, 184, 139, 55, 241, 67, 188, 139, 15, 155, 211, 70, 224, 234, 41, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 231, 35, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 245, 26, 192, 5, 92, 193, 8, 38, 112, 3, 51, 88, 192, 10, 238, 226, 77, 252, 16, 239, 226, 195, 230, 180, 17, 248, 253, 43, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 242, 19, 192, 5, 92, 193, 8, 38, 112, 3, 51, 88, 192, 10, 238, 226, 77, 252, 16, 239, 226, 195, 230, 180, 17, 184, 188, 13, 224, 2, 174, 96, 4, 19, 184, 129, 25, 44, 96, 5, 119, 241, 38, 126, 136, 119, 241, 97, 115, 218, 8, 60, 94, 7, 112, 1, 87, 48, 130, 9, 220, 192, 12, 22, 176, 130, 187, 120, 19, 63, 196, 187, 248, 176, 57, 109, 4, 62, 123, 0, 23, 112, 5, 35, 152, 192, 13, 204, 96, 1, 43, 184, 139, 55, 241, 67, 188, 139, 15, 155, 211, 70, 224, 230, 33, 128, 11, 184, 130, 17, 76, 224, 6, 102, 176, 128, 21, 220, 197, 155, 248, 33, 222, 197, 135, 205, 105, 35, 240, 252, 30, 192, 5, 92, 193, 8, 38, 112, 3, 51, 88, 192, 10, 238, 226, 77, 252, 16, 239, 226, 195, 230, 180, 17, 248, 255, 207, 244, 15, 236, 131, 66, 99, 10, 67, 22, 36, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var dd = r.png_decode(&dyn_png[0] as anyptr, 482, 1024)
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
    var dp = r.png_decode(&plte_png[0] as anyptr, 105, 100)
    check(dp.ok && dp.width == 4 && dp.height == 1 && dp.rgba.len() == 16, 'decode 2-bit PLTE + tRNS extent')
    check(dp.rgba[0] == 255 && dp.rgba[3] == 255 && dp.rgba[5] == 255 && dp.rgba[7] == 64 && dp.rgba[10] == 255 && dp.rgba[11] == 255 && dp.rgba[12] == 255 && dp.rgba[13] == 255 && dp.rgba[14] == 0, 'decode 2-bit PLTE + tRNS pixels exact')
    dp.rgba.deinit()

    // 5. 16-bit Grayscale + tRNS transparent key
    [u8; 84] gray16_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 1, 16, 0, 0, 0, 0, 129, 217, 252, 21, 0, 0, 0, 2, 116, 82, 78, 83, 18, 52, 47, 211, 73, 94, 0, 0, 0, 13, 73, 68, 65, 84, 120, 218, 99, 16, 50, 105, 248, 15, 0, 2, 232, 1, 198, 245, 83, 199, 183, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var dg = r.png_decode(&gray16_png[0] as anyptr, 84, 100)
    check(dg.ok && dg.width == 2 && dg.height == 1 && dg.rgba.len() == 8, 'decode 16-bit gray + tRNS extent')
    check(dg.rgba[0] == 0x12 && dg.rgba[3] == 0 && dg.rgba[4] == 0x80 && dg.rgba[7] == 255, 'decode 16-bit gray + tRNS pixels exact')
    dg.rgba.deinit()

    // 6. Adam7 interlaced 3x2 RGB
    [u8; 87] adam7_png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 3, 0, 0, 0, 2, 8, 2, 0, 0, 1, 101, 17, 193, 219, 0, 0, 0, 30, 73, 68, 65, 84, 120, 218, 99, 96, 100, 98, 102, 96, 231, 224, 100, 96, 97, 101, 99, 224, 226, 230, 225, 229, 227, 23, 16, 20, 2, 0, 4, 246, 0, 172, 220, 56, 54, 234, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    var da = r.png_decode(&adam7_png[0] as anyptr, 87, 100)
    check(da.ok && da.width == 3 && da.height == 2 && da.rgba.len() == 24, 'decode Adam7 interlaced RGB extent')
    check(da.rgba[0] == 1 && da.rgba[4] == 4 && da.rgba[8] == 7 && da.rgba[12] == 10 && da.rgba[16] == 13 && da.rgba[20] == 16 && da.rgba[22] == 18 && da.rgba[23] == 255, 'decode Adam7 interlaced pixels exact')
    da.rgba.deinit()

    println('png_decode tests:', g_pass, 'passed,', g_fail, 'failed')
}
