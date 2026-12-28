import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac
import libc

// tests/integration/webp.rs: Bitmap::from_webp decodes lossy, lossless and animated WebP images to
// 8-bit RGBA.

type show_t:core.app_t = struct {
    core.bitmap_t bitmap
}

pub fn show_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.image(self.bitmap).size(core.sizing_fixed(16.0), core.sizing_fixed(16.0)).show()
}

// 8 × 8 lossy translucent red (VP8X + ALPH + VP8, alpha 128).
fn lossy_alpha():vec<u8> {
    [u8; 108] bytes = [
        82, 73, 70, 70, 100, 0, 0, 0, 87, 69, 66, 80, 86, 80, 56, 88, 10, 0, 0, 0, 16, 0, 0, 0, 7,
        0, 0, 7, 0, 0, 65, 76, 80, 72, 10, 0, 0, 0, 1, 7, 80, 192, 136, 8, 68, 68, 255, 3, 86, 80,
        56, 32, 52, 0, 0, 0, 48, 2, 0, 157, 1, 42, 8, 0, 8, 0, 0, 192, 18, 37, 160, 2, 116, 186, 1,
        248, 1, 248, 0, 4, 104, 0, 0, 254, 250, 33, 151, 255, 119, 154, 176, 211, 119, 245, 173,
        255, 245, 163, 159, 174, 137, 254, 180, 115, 255, 89, 88, 0]
    var out = vec<u8>.alloc(&ac.heap, 0, 108)
    libc.memmove(&out[0] as anyptr, &bytes[0] as anyptr, 108)
    return out
}

// 2 × 1 lossless RGBA (VP8L): opaque red then translucent blue (0, 128, 255, 128).
fn lossless_rgba():vec<u8> {
    [u8; 40] bytes = [
        82, 73, 70, 70, 32, 0, 0, 0, 87, 69, 66, 80, 86, 80, 56, 76, 20, 0, 0, 0, 47, 1, 0, 0, 16,
        15, 48, 128, 251, 63, 255, 15, 252, 15, 45, 84, 32, 162, 255, 1]
    var out = vec<u8>.alloc(&ac.heap, 0, 40)
    libc.memmove(&out[0] as anyptr, &bytes[0] as anyptr, 40)
    return out
}

// 2 × 2 animated WebP: frame 1 pure green, frame 2 pure blue.
fn animated():vec<u8> {
    [u8; 140] bytes = [
        82, 73, 70, 70, 132, 0, 0, 0, 87, 69, 66, 80, 86, 80, 56, 88, 10, 0, 0, 0, 2, 0, 0, 0, 1, 0,
        0, 1, 0, 0, 65, 78, 73, 77, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 65, 78, 77, 70, 40, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 100, 0, 0, 2, 86, 80, 56, 76, 15, 0, 0, 0, 47, 1, 64, 0, 0, 7,
        208, 255, 136, 254, 7, 34, 162, 255, 1, 0, 65, 78, 77, 70, 40, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
        0, 0, 1, 0, 0, 100, 0, 0, 0, 86, 80, 56, 76, 15, 0, 0, 0, 47, 1, 64, 0, 0, 7, 16, 209, 255,
        254, 7, 34, 162, 255, 1, 0]
    var out = vec<u8>.alloc(&ac.heap, 0, 140)
    libc.memmove(&out[0] as anyptr, &bytes[0] as anyptr, 140)
    return out
}

fn decode(vec<u8> data, int len):core.bitmap_result_t {
    return core.bitmap_from_webp(&data[0] as anyptr, len)
}

fn starts_with(string s, string prefix):bool {
    return s.len() >= prefix.len() && libc.memcmp(s.ref(), prefix.ref(), prefix.len() as u64) == 0
}

fn contains(string s, string part):bool {
    var i = 0
    for i + part.len() <= s.len() {
        if libc.memcmp((s.ref() as int + i) as anyptr, part.ref(), part.len() as u64) == 0 { return true }
        i += 1
    }
    return false
}

fn lossy_lossless_and_animated_webp_decode_to_their_sizes_and_colors() {
    var data = lossy_alpha()
    var alpha = decode(data, data.len())
    tk.check(alpha.ok, 'webp: lossy with alpha decodes')
    var size = alpha.bitmap.size()
    tk.check(size[0] == 8 && size[1] == 8, 'webp: lossy is 8 × 8')
    // Drawn over the light background, 50% red blends halfway between red and white.
    var app = show_t{bitmap: alpha.bitmap}
    var h = tk.sized(core.app_runner_app_for(&app), 16.0, 16.0)
    h.frame()
    var image = h.snapshot()
    var p = image.pixels[(8 * image.width + 8) as int]
    var cr = (p >> 16) & 0xff
    var cg = (p >> 8) & 0xff
    var cb = p & 0xff
    tk.check(cr > 235 && cg >= 110 && cg <= 145 && cb >= 110 && cb <= 145, 'webp: half red over white')

    [u8; 8] two = [255, 0, 0, 255, 0, 128, 255, 128]
    var expected = core.bitmap_from_rgba(2, 1, &two[0] as anyptr, 8)
    var lossless = lossless_rgba()
    var got = decode(lossless, lossless.len())
    tk.check(got.ok && got.bitmap.equals(expected.bitmap), 'webp: lossless RGBA')

    [u8; 16] green = [0, 255, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255]
    var first_frame = core.bitmap_from_rgba(2, 2, &green[0] as anyptr, 16)
    var moving = animated()
    var frame = decode(moving, moving.len())
    tk.check(frame.ok && frame.bitmap.equals(first_frame.bitmap), 'webp: the first frame of an animation')
}

fn invalid_and_oversized_data_return_an_error() {
    var text = 'not a webp'
    tk.check(!core.bitmap_from_webp(text.ref(), text.len()).ok, 'webp: text is an error')
    var data = lossy_alpha()
    tk.check(!decode(data, data.len() / 2).ok, 'webp: half a file is an error')
    var error = decode(data, 0)
    tk.check(!error.ok && starts_with(error.message(), 'cannot decode the image'), 'webp: nothing is an error')

    // Patch VP8X canvas width & height to 16,384 × 16,384 (1 GB decoded > 256 MB limit).
    var huge = lossy_alpha()
    u32 dim = 16384 - 1
    var k = 0
    for k < 3 {
        huge[24 + k] = ((dim >> ((k * 8) as u32)) & 0xff) as u8
        huge[27 + k] = ((dim >> ((k * 8) as u32)) & 0xff) as u8
        k += 1
    }
    var large = decode(huge, huge.len())
    tk.check(!large.ok && contains(large.message(), 'too large'), 'webp: too large is an error')
}

fn main() {
    lossy_lossless_and_animated_webp_decode_to_their_sizes_and_colors()
    invalid_and_oversized_data_return_an_error()
    tk.report('webp')
}
