import allocator as ac

// Port of crates/cpui-render/src/png/tests.rs: 5 × 5 images of each color type, several bit depths,
// every filter and interlacing, decoded to the pixels each was made from; and encoded images decoded
// back to the same pixels.

import cpui.src.testkit as tk
import cpui.src.image.{png_decode, png_encode}

fn check(bool ok, string name) { tk.check(ok, name) }

// The pixel (x, y) of case `which`, as tests.rs's closures give it.
fn png_rust_pixel(int which, int x, int y):(int, int, int, int) {
    if which == 0 { return (x * 50, y * 50, (x + y) * 25, 255 - x * y * 10) }
    if which == 1 { return (x * 50, y * 50, (x + y) * 25, 255) }
    if which == 2 {
        var k = (x + y) % 4
        if k == 0 { return (255, 0, 0, 255) }
        if k == 1 { return (0, 255, 0, 128) }
        if k == 2 { return (0, 0, 255, 255) }
        return (255, 255, 255, 255)
    }
    if which == 3 {
        var gray = (x * 3 + y) % 16
        var alpha = 255
        if gray == 0 { alpha = 0 }
        return (gray * 17, gray * 17, gray * 17, alpha)
    }
    return (x * 60, x * 60, x * 60, y * 60)
}

fn png_rust_case(int which, anyptr data, int len, string name) {
    var d = png_decode(data, len, 25)
    check(d.ok && d.width == 5 && d.height == 5 && d.rgba.len() == 100, name)
    if d.rgba.len() != 100 { return }
    var same = true
    var y = 0
    for y < 5 {
        var x = 0
        for x < 5 {
            var p = png_rust_pixel(which, x, y)
            var at = (y * 5 + x) * 4
            if d.rgba[at] as int != p[0] || d.rgba[at + 1] as int != p[1] || d.rgba[at + 2] as int != p[2] || d.rgba[at + 3] as int != p[3] {
                same = false
            }
            x += 1
        }
        y += 1
    }
    check(same, name)
    d.rgba.deinit()
}

/// Decodes 5 × 5 images of each color type, several bit depths, every filter and interlacing.
/// Each case gives the pixels its image below was made from.
fn decodes_color_types_depths_filters_and_interlacing() {
    [u8; 154] rgba_interlaced = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 5, 0, 0, 0, 5, 8, 6, 0, 0, 1, 250, 104, 22, 115, 0, 0, 0, 97, 73, 68, 65, 84, 120, 156, 77, 137, 171, 17, 128, 80, 12, 4, 143, 79, 19, 175, 141, 180, 65, 3, 56, 102, 152, 107, 3, 77, 7, 215, 1, 26, 52, 22, 68, 58, 64, 227, 209, 216, 16, 137, 88, 177, 187, 0, 16, 149, 131, 81, 195, 25, 238, 62, 52, 132, 69, 155, 182, 1, 180, 32, 121, 57, 181, 86, 134, 18, 185, 80, 103, 125, 146, 179, 41, 234, 71, 51, 219, 91, 88, 137, 220, 239, 31, 64, 93, 152, 120, 83, 211, 33, 105, 113, 173, 243, 7, 209, 97, 42, 128, 4, 87, 87, 173, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    png_rust_case(0, &rgba_interlaced[0] as anyptr, 154, 'rgba_interlaced')
    [u8; 117] rgb16 = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 5, 0, 0, 0, 5, 16, 2, 0, 0, 0, 82, 157, 109, 241, 0, 0, 0, 60, 73, 68, 65, 84, 120, 156, 99, 96, 0, 3, 35, 35, 6, 6, 73, 201, 148, 20, 16, 107, 218, 52, 6, 6, 111, 239, 19, 39, 24, 24, 82, 82, 24, 65, 2, 146, 146, 16, 105, 76, 146, 9, 34, 141, 139, 100, 6, 25, 1, 98, 96, 7, 44, 48, 181, 32, 163, 48, 73, 0, 247, 63, 16, 165, 27, 156, 106, 29, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    png_rust_case(1, &rgb16[0] as anyptr, 117, 'rgb16')
    [u8; 118] palette2 = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 5, 0, 0, 0, 5, 2, 3, 0, 0, 0, 240, 1, 206, 118, 0, 0, 0, 12, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255, 251, 0, 96, 246, 0, 0, 0, 2, 116, 82, 78, 83, 255, 128, 8, 15, 179, 106, 0, 0, 0, 23, 73, 68, 65, 84, 120, 156, 99, 144, 102, 96, 204, 185, 194, 228, 234, 192, 156, 39, 203, 18, 250, 20, 0, 22, 194, 3, 176, 138, 3, 72, 253, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    png_rust_case(2, &palette2[0] as anyptr, 118, 'palette2')
    [u8; 97] gray4_keyed = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 5, 0, 0, 0, 5, 4, 0, 0, 0, 0, 109, 244, 148, 56, 0, 0, 0, 2, 116, 82, 78, 83, 0, 0, 118, 147, 205, 56, 0, 0, 0, 26, 73, 68, 65, 84, 120, 156, 99, 96, 206, 60, 192, 40, 146, 22, 198, 36, 40, 40, 192, 172, 98, 99, 196, 2, 164, 1, 37, 149, 2, 253, 88, 179, 155, 220, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    png_rust_case(3, &gray4_keyed[0] as anyptr, 97, 'gray4_keyed')
    [u8; 97] gray_alpha = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 5, 0, 0, 0, 5, 8, 4, 0, 0, 0, 39, 102, 238, 110, 0, 0, 0, 40, 73, 68, 65, 84, 120, 156, 99, 96, 96, 176, 97, 168, 96, 216, 194, 240, 129, 129, 145, 193, 198, 134, 1, 2, 153, 24, 96, 44, 27, 102, 134, 10, 57, 40, 96, 1, 242, 161, 0, 0, 216, 179, 6, 95, 72, 137, 25, 198, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    png_rust_case(4, &gray_alpha[0] as anyptr, 97, 'gray_alpha')
    var cut = png_decode(&rgba_interlaced[0] as anyptr, 124, 25)
    check(!cut.ok && cut.error == 'the image data is damaged', 'cut short')
    var large = png_decode(&rgba_interlaced[0] as anyptr, 154, 24)
    check(!large.ok && large.error == 'the image is too large', 'larger than allowed')
    [u8; 6] gif = [71, 73, 70, 56, 57, 97]
    var not_png = png_decode(&gif[0] as anyptr, 6, 25)
    check(!not_png.ok && not_png.error == 'not a PNG image', 'not a PNG')
}

/// Encoded images decode to the same pixels, without alpha when all are opaque.
fn encoded_images_decode_to_the_same_pixels() {
    var pass = 0
    for pass < 2 {
        var rgba = vec<u8>.alloc(&ac.heap, 0 as u8, 84)
        var i = 0
        for i < 21 {
            rgba[i * 4] = (i * 12) as u8
            rgba[i * 4 + 1] = (255 - i * 9) as u8
            rgba[i * 4 + 2] = (i * 5) as u8
            rgba[i * 4 + 3] = 255 as u8
            i += 1
        }
        if pass == 1 { rgba[3] = 0 as u8 }
        var png = png_encode(7, 3, &rgba[0] as anyptr, 84)
        var d = png_decode(&png[0] as anyptr, png.len(), 21)
        var same = d.ok && d.width == 7 && d.height == 3 && d.rgba.len() == 84
        if same {
            var j = 0
            for j < 84 {
                if d.rgba[j] != rgba[j] { same = false }
                j += 1
            }
        }
        check(same, 'encoded pixels decode back')
        // Color type 2 is RGB, 6 RGBA.
        var kind = 6
        if rgba[3] == 255 { kind = 2 }
        check(png[25] as int == kind, 'encoded color type')
        d.rgba.deinit()
        png.deinit()
        rgba.deinit()
        pass += 1
    }
}

fn main() {
    decodes_color_types_depths_filters_and_interlacing()
    encoded_images_decode_to_the_same_pixels()
    tk.report('u_png')
}
