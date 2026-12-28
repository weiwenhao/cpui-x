import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac
import libc

// tests/integration/jpeg.rs: Bitmap::from_jpeg decodes to 8-bit RGBA.

type show_t:core.app_t = struct {
    core.bitmap_t bitmap
}

pub fn show_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.image(self.bitmap).size(core.sizing_fixed(16.0), core.sizing_fixed(16.0)).show()
}

// 8 × 8 pure red, quality 90 (tests/fixtures/red.jpg).
fn red():vec<u8> {
    [u8; 777] bytes = [
        255, 216, 255, 224, 0, 16, 74, 70, 73, 70, 0, 1, 1, 0, 0, 72, 0, 72, 0, 0, 255, 225, 0, 76,
        69, 120, 105, 102, 0, 0, 77, 77, 0, 42, 0, 0, 0, 8, 0, 1, 135, 105, 0, 4, 0, 0, 0, 1, 0, 0,
        0, 26, 0, 0, 0, 0, 0, 3, 160, 1, 0, 3, 0, 0, 0, 1, 0, 1, 0, 0, 160, 2, 0, 4, 0, 0, 0, 1, 0,
        0, 0, 8, 160, 3, 0, 4, 0, 0, 0, 1, 0, 0, 0, 8, 0, 0, 0, 0, 255, 237, 0, 56, 80, 104, 111,
        116, 111, 115, 104, 111, 112, 32, 51, 46, 48, 0, 56, 66, 73, 77, 4, 4, 0, 0, 0, 0, 0, 0, 56,
        66, 73, 77, 4, 37, 0, 0, 0, 0, 0, 16, 212, 29, 140, 217, 143, 0, 178, 4, 233, 128, 9, 152,
        236, 248, 66, 126, 255, 192, 0, 17, 8, 0, 8, 0, 8, 3, 1, 34, 0, 2, 17, 1, 3, 17, 1, 255,
        196, 0, 31, 0, 0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,
        10, 11, 255, 196, 0, 181, 16, 0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 125, 1, 2, 3, 0,
        4, 17, 5, 18, 33, 49, 65, 6, 19, 81, 97, 7, 34, 113, 20, 50, 129, 145, 161, 8, 35, 66, 177,
        193, 21, 82, 209, 240, 36, 51, 98, 114, 130, 9, 10, 22, 23, 24, 25, 26, 37, 38, 39, 40, 41,
        42, 52, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72, 73, 74, 83, 84, 85, 86, 87, 88, 89,
        90, 99, 100, 101, 102, 103, 104, 105, 106, 115, 116, 117, 118, 119, 120, 121, 122, 131, 132,
        133, 134, 135, 136, 137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162, 163, 164,
        165, 166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194, 195, 196,
        197, 198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216, 217, 218, 225, 226, 227,
        228, 229, 230, 231, 232, 233, 234, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250, 255,
        196, 0, 31, 1, 0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,
        10, 11, 255, 196, 0, 181, 17, 0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 119, 0, 1, 2, 3,
        17, 4, 5, 33, 49, 6, 18, 65, 81, 7, 97, 113, 19, 34, 50, 129, 8, 20, 66, 145, 161, 177, 193,
        9, 35, 51, 82, 240, 21, 98, 114, 209, 10, 22, 36, 52, 225, 37, 241, 23, 24, 25, 26, 38, 39,
        40, 41, 42, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72, 73, 74, 83, 84, 85, 86, 87, 88,
        89, 90, 99, 100, 101, 102, 103, 104, 105, 106, 115, 116, 117, 118, 119, 120, 121, 122, 130,
        131, 132, 133, 134, 135, 136, 137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162,
        163, 164, 165, 166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194,
        195, 196, 197, 198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216, 217, 218, 226,
        227, 228, 229, 230, 231, 232, 233, 234, 242, 243, 244, 245, 246, 247, 248, 249, 250, 255,
        219, 0, 67, 0, 1, 1, 1, 1, 1, 1, 2, 1, 1, 2, 3, 2, 2, 2, 3, 4, 3, 3, 3, 3, 4, 5, 4, 4, 4, 4,
        4, 5, 6, 5, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, 8, 8, 8, 8, 8, 9, 9, 9,
        9, 9, 9, 9, 9, 9, 9, 255, 219, 0, 67, 1, 1, 1, 1, 2, 2, 2, 4, 2, 2, 4, 9, 6, 5, 6, 9, 9, 9,
        9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
        9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 255, 221, 0, 4, 0, 1, 255, 218, 0, 12, 3, 1,
        0, 2, 17, 3, 17, 0, 63, 0, 252, 95, 162, 138, 43, 252, 167, 63, 239, 224, 255, 217]
    var out = vec<u8>.alloc(&ac.heap, 0, 777)
    libc.memmove(&out[0] as anyptr, &bytes[0] as anyptr, 777)
    return out
}

fn a_jpeg_decodes_to_its_size_and_colors() {
    var data = red()
    var bitmap = core.bitmap_from_jpeg(&data[0] as anyptr, data.len())
    tk.check(bitmap.ok, 'jpeg: decodes')
    var size = bitmap.bitmap.size()
    tk.check(size[0] == 8 && size[1] == 8, 'jpeg: 8 × 8')
    // Lossy compression keeps it near pure red.
    var app = show_t{bitmap: bitmap.bitmap}
    var h = tk.sized(core.app_runner_app_for(&app), 16.0, 16.0)
    h.frame()
    var image = h.snapshot()
    var p = image.pixels[(8 * image.width + 8) as int]
    var cr = (p >> 16) & 0xff
    var cg = (p >> 8) & 0xff
    var cb = p & 0xff
    tk.check(cr > 240 && cg < 16 && cb < 16, 'jpeg: near pure red')
}

fn invalid_data_is_an_error() {
    var text = 'not a jpeg'
    tk.check(!core.bitmap_from_jpeg(text.ref(), text.len()).ok, 'jpeg: text is an error')
    var data = red()
    tk.check(!core.bitmap_from_jpeg(&data[0] as anyptr, data.len() / 2).ok, 'jpeg: half a file is an error')
    var error = core.bitmap_from_jpeg(&data[0] as anyptr, 0)
    tk.check(!error.ok, 'jpeg: nothing is an error')
    var message = error.message()
    var prefix = 'cannot decode the image'
    tk.check(message.len() >= prefix.len() && libc.memcmp(message.ref(), prefix.ref(), prefix.len() as u64) == 0, 'jpeg: the message says it cannot decode')
}

fn main() {
    a_jpeg_decodes_to_its_size_and_colors()
    invalid_data_is_an_error()
    tk.report('jpeg')
}
