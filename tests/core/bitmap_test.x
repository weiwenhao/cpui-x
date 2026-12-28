import cpui.src.core
import cpui.src.image.{png_encode}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    [u8; 8] px = [255,0,0,255, 0,255,0,255]
    var b = core.bitmap_from_rgba(2, 1, &px[0] as anyptr, 8)
    check(b.ok && b.bitmap.width == 2 && b.bitmap.height == 1, 'Bitmap::from_rgba')
    var sz = b.bitmap.size()
    check(sz[0] == 2 && sz[1] == 1, 'bitmap size')
    check(b.bitmap.rgba[0] == 255 && b.bitmap.rgba[5] == 255 && b.bitmap.rgba[6] == 0, 'bitmap rgba copied')
    var b2 = core.bitmap_from_rgba(2, 1, &px[0] as anyptr, 7)
    check(!b2.ok, 'bitmap rejects wrong length')
    var b3 = core.bitmap_from_rgba(1, 1, &px[0] as anyptr, 4)
    check(b3.ok && b3.bitmap.key == b.bitmap.key + 1, 'bitmap key increments')
    var png = png_encode(2, 1, &px[0] as anyptr, 8)
    var bp = core.bitmap_from_png(&png[0] as anyptr, png.len())
    check(bp.ok && bp.bitmap.width == 2 && bp.bitmap.height == 1 && bp.bitmap.rgba[0] == 255 && bp.bitmap.rgba[5] == 255, 'Bitmap::from_png roundtrip')
    // image.rs: from_png's errors are ImageError, which names what is wrong.
    [u8; 9] not_png = [110, 111, 116, 32, 97, 32, 112, 110, 103]
    var wrong = core.bitmap_from_png(&not_png[0] as anyptr, 9)
    check(!wrong.ok && wrong.error == 'not a PNG image', 'Bitmap::from_png rejects what is not a PNG')
    check(wrong.message() == 'cannot decode the image: not a PNG image', 'ImageError display')
    var cut = core.bitmap_from_png(&png[0] as anyptr, png.len() - 30)
    check(!cut.ok && cut.error == 'the image data is damaged', 'Bitmap::from_png rejects a cut-short PNG')
    // widgets.rs bitmaps_check_their_size: a length other than width × height × 4 makes none.
    [u8; 15] short = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    check(!core.bitmap_from_rgba(2, 2, &short[0] as anyptr, 15).ok, 'Bitmap::from_rgba checks the length')
    check(!core.bitmap_from_rgba(0xffffffff as u32, 0xffffffff as u32, &short[0] as anyptr, 12).ok, 'Bitmap::from_rgba size overflow')
    var sc = b.bitmap.scaled(0, 0, 2, 1, 1, 1)
    check(sc.ok && sc.bitmap.width == 1 && sc.bitmap.height == 1 && sc.bitmap.rgba.len() == 4, 'Bitmap::scaled downsample')
    check(sc.bitmap.rgba[3] == 255 && sc.bitmap.rgba[0] > 100 && sc.bitmap.rgba[1] > 100, 'Bitmap::scaled averages colors')
    sc.bitmap.rgba.deinit()
    check(b.bitmap.rgba_len() == 8 && b.bitmap.rgba_at(0) == 255, 'Bitmap rgba accessors')
    var same = core.bitmap_from_rgba(2, 1, &px[0] as anyptr, 8)
    check(b.bitmap.equals(same.bitmap), 'Bitmap equality by pixels')
    var diff = core.bitmap_from_rgba(1, 1, &px[0] as anyptr, 4)
    check(!b.bitmap.equals(diff.bitmap), 'Bitmap equality rejects different size')
    same.bitmap.rgba.deinit(); diff.bitmap.rgba.deinit()
    bp.bitmap.rgba.deinit(); png.deinit()
    b.bitmap.rgba.deinit(); b3.bitmap.rgba.deinit()
    println('core_bitmap tests:', g_pass, 'passed,', g_fail, 'failed')
}
