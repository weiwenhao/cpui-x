import allocator as ac
import cpui.src.core
import cpui.src.image.{png_extent}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var v = vec<u8>.alloc(&ac.heap, 0, 0)
    [u8; 8] sig = [137,80,78,71,13,10,26,10]
    var i = 0
    for i < 8 {
        v.push(sig[i] as u8)
        i += 1
    }
    v.push(((13 >> 24) & 255) as u8); v.push(((13 >> 16) & 255) as u8); v.push(((13 >> 8) & 255) as u8); v.push(((13) & 255) as u8)
    v.push(73); v.push(72); v.push(68); v.push(82)
    v.push(((7 >> 24) & 255) as u8); v.push(((7 >> 16) & 255) as u8); v.push(((7 >> 8) & 255) as u8); v.push(((7) & 255) as u8)
    v.push(((9 >> 24) & 255) as u8); v.push(((9 >> 16) & 255) as u8); v.push(((9 >> 8) & 255) as u8); v.push(((9) & 255) as u8)
    v.push(8); v.push(6); v.push(0); v.push(0); v.push(0)
    v.push(((0 >> 24) & 255) as u8); v.push(((0 >> 16) & 255) as u8); v.push(((0 >> 8) & 255) as u8); v.push(((0) & 255) as u8)
    v.push(((0 >> 24) & 255) as u8); v.push(((0 >> 16) & 255) as u8); v.push(((0 >> 8) & 255) as u8); v.push(((0) & 255) as u8)
    v.push(73); v.push(69); v.push(78); v.push(68)
    v.push(((0 >> 24) & 255) as u8); v.push(((0 >> 16) & 255) as u8); v.push(((0 >> 8) & 255) as u8); v.push(((0) & 255) as u8)
    var valid = v.len()
    v.push(1); v.push(2); v.push(3)
    var r = core.clipboard_image_from_png(v)
    check(r.ok && r.image.width == 7 && r.image.height == 9, 'ClipboardImage::from_png extent')
    check(r.image.png_data.len() == valid, 'from_png drops trailing bytes')
    var sz = r.image.size()
    check(sz[0] == 7 && sz[1] == 9, 'image size')
    var out = r.image.into_png()
    check(out.len() == valid && out[0] == 137, 'into_png returns owned bytes')
    out.deinit()
    var bad = vec<u8>.alloc(&ac.heap, 0, 0); bad.push(1); bad.push(2); bad.push(3)
    var r2 = core.clipboard_image_from_png(bad)
    check(!r2.ok, 'from_png rejects non-PNG')
    [u8; 4] red = [255,0,0,255]
    var im = core.clipboard_image_from_rgba(1, 1, &red[0] as anyptr, 4)
    check(im.ok && im.image.width == 1 && im.image.height == 1, 'from_rgba image')
    var ee = png_extent(&im.image.png_data[0] as anyptr, im.image.png_data.len())
    check(ee[0] && ee[1] == 1 && ee[2] == 1, 'from_rgba png extent')
    var imbad = core.clipboard_image_from_rgba(2, 1, &red[0] as anyptr, 4)
    check(!imbad.ok, 'from_rgba rejects wrong length')
    im.image.png_data.deinit()
    var bm = core.bitmap_from_rgba(1, 1, &red[0] as anyptr, 4)
    var ib = core.clipboard_image_from_bitmap(bm.bitmap)
    check(ib.ok && ib.image.width == 1, 'from_bitmap image')
    ib.image.png_data.deinit(); bm.bitmap.rgba.deinit()
    println('core_clipboard_image tests:', g_pass, 'passed,', g_fail, 'failed')
}
