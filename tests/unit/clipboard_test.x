import allocator as ac
import cpui.src.core
import cpui.src.image.{png_decode, png_decode_result_t}
import cpui.src.testkit as tk

// Unit tests of crates/cpui/src/clipboard (tests.rs): bitmaps as Windows keeps them read as the
// same pixels in PNG and are written so, and PNG files are taken as they are.

const BI_RGB = 0
const BI_BITFIELDS = 3

fn bytes():vec<u8> {
    return vec<u8>.alloc(&ac.heap, 0 as u8, 0)
}

fn push_u16(ptr<vec<u8>> v, int x) {
    v.push((x & 255) as u8)
    v.push(((x >> 8) & 255) as u8)
}

fn push_u32(ptr<vec<u8>> v, i64 x) {
    v.push((x & 255) as u8)
    v.push(((x >> 8) & 255) as u8)
    v.push(((x >> 16) & 255) as u8)
    v.push(((x >> 24) & 255) as u8)
}

fn set_u32(ptr<vec<u8>> v, int at, i64 x) {
    (*v)[at] = (x & 255) as u8
    (*v)[at + 1] = ((x >> 8) & 255) as u8
    (*v)[at + 2] = ((x >> 16) & 255) as u8
    (*v)[at + 3] = ((x >> 24) & 255) as u8
}

// A 40-byte bitmap header.
fn header(int width, int height, int bits, int compression):vec<u8> {
    var h = bytes()
    push_u32(&h, 40)
    push_u32(&h, width as i64)
    push_u32(&h, height as i64)
    push_u16(&h, 1)
    push_u16(&h, bits)
    push_u32(&h, compression as i64)
    var i = h.len()
    for i < 40 {
        h.push(0 as u8)
        i += 1
    }
    return h
}

// The bitmap `dib` as a clipboard image.
fn from_dib(vec<u8> dib):core.clipboard_image_result_t {
    var none = core.clipboard_image_result_t{}
    if dib.len() == 0 { return none }
    var rgba = core.clipboard_dib_rgba(&dib[0] as anyptr, dib.len())
    if !rgba.ok { return none }
    return core.clipboard_image_from_rgba(rgba.width, rgba.height, &rgba.rgba[0] as anyptr, rgba.rgba.len())
}

// The RGBA pixels of a PNG.
fn decoded(vec<u8> png):png_decode_result_t {
    return png_decode(&png[0] as anyptr, png.len(), 1 << 40)
}

fn same_bytes(vec<u8> a, [u8; 16] b, int n):bool {
    if a.len() != n { return false }
    var i = 0
    for i < n {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn bitmaps_read_as_the_same_pixels_in_png() {
    // Each is 2 × 2: red and green on top, blue and white below.
    [u8; 16] colors = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 255]

    // 24 bits, bottom row first, each row padded to 4 bytes.
    var rows = header(2, 2, 24, BI_RGB)
    // Blue, white; then red, green: B, G, R.
    [u8; 16] bottom_up = [255, 0, 0, 255, 255, 255, 0, 0, 0, 0, 255, 0, 255, 0, 0, 0]
    var i = 0
    for i < 16 {
        rows.push(bottom_up[i])
        i += 1
    }
    // 32 bits, top row first, the fourth byte left zero: opaque.
    var zero_alpha = header(2, -2, 32, BI_RGB)
    i = 0
    for i < 4 {
        zero_alpha.push(colors[i * 4 + 2])
        zero_alpha.push(colors[i * 4 + 1])
        zero_alpha.push(colors[i * 4])
        zero_alpha.push(0 as u8)
        i += 1
    }
    // 4 bits from a palette of 4, bottom row first.
    var palette = header(2, 2, 4, BI_RGB)
    set_u32(&palette, 32, 4)
    i = 0
    for i < 4 {
        palette.push(colors[i * 4 + 2])
        palette.push(colors[i * 4 + 1])
        palette.push(colors[i * 4])
        palette.push(0 as u8)
        i += 1
    }
    [u8; 8] indices = [0x23, 0, 0, 0, 0x01, 0, 0, 0]
    i = 0
    for i < 8 {
        palette.push(indices[i])
        i += 1
    }
    // 16 bits as 5, 6 and 5 with the masks after the header.
    var masked = header(2, -2, 16, BI_BITFIELDS)
    push_u32(&masked, 0xf800)
    push_u32(&masked, 0x07e0)
    push_u32(&masked, 0x001f)
    push_u16(&masked, 0xf800)
    push_u16(&masked, 0x07e0)
    push_u16(&masked, 0x001f)
    push_u16(&masked, 0xffff)

    [string; 4] names = ['24 bits', '32 bits without alpha', 'a palette', '16 bits with masks']
    var dibs = vec<vec<u8>>.alloc(&ac.heap, bytes(), 0)
    dibs.push(rows)
    dibs.push(zero_alpha)
    dibs.push(palette)
    dibs.push(masked)
    i = 0
    for i < 4 {
        var image = from_dib(dibs[i])
        tk.check(image.ok, tk.cat('bitmaps: read, ', names[i]))
        if image.ok {
            var size = image.image.size()
            tk.check(size[0] == 2 && size[1] == 2, tk.cat('bitmaps: 2 × 2, ', names[i]))
            var png = decoded(image.image.png_data)
            tk.check(png.ok && png.width == 2 && png.height == 2 && same_bytes(png.rgba, colors, 16), tk.cat('bitmaps: the same pixels, ', names[i]))
        }
        i += 1
    }

    // A 124-byte header with an alpha mask keeps the alpha, also as Windows makes it from
    // another bitmap: with the color masks repeated after it.
    var alpha = header(1, 1, 32, BI_BITFIELDS)
    set_u32(&alpha, 0, 124)
    for alpha.len() < 124 {
        alpha.push(0 as u8)
    }
    [i64; 4] masks = [0xff0000, 0xff00, 0xff, 0xff000000]
    i = 0
    for i < 4 {
        set_u32(&alpha, 40 + i * 4, masks[i])
        i += 1
    }
    var repeated = bytes()
    i = 0
    for i < alpha.len() {
        repeated.push(alpha[i])
        i += 1
    }
    i = 0
    for i < 3 {
        push_u32(&repeated, masks[i])
        i += 1
    }
    [u8; 4] pixel = [0, 0, 255, 128]
    [u8; 16] translucent_red = [255, 0, 0, 128, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var both = vec<vec<u8>>.alloc(&ac.heap, bytes(), 0)
    both.push(alpha)
    both.push(repeated)
    i = 0
    for i < 2 {
        var dib = both[i]
        var j = 0
        for j < 4 {
            dib.push(pixel[j])
            j += 1
        }
        var image = from_dib(dib)
        tk.check(image.ok, 'bitmaps: an alpha mask reads')
        if image.ok {
            var png = decoded(image.image.png_data)
            tk.check(png.ok && same_bytes(png.rgba, translucent_red, 4), 'bitmaps: the alpha is kept')
        }
        i += 1
    }

    // Compressed with run lengths: refused.
    tk.check(!from_dib(header(2, 2, 8, 1)).ok, 'bitmaps: run lengths are refused')

    // A copied image reads back the same, alpha too.
    [u8; 16] translucent = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 128]
    var copied = core.clipboard_rgba_dib(2, 2, &translucent[0] as anyptr)
    var back = core.clipboard_dib_rgba(&copied[0] as anyptr, copied.len())
    tk.check(back.ok && back.width == 2 && back.height == 2 && same_bytes(back.rgba, translucent, 16), 'bitmaps: a copied image reads back the same')
}

fn png_files_are_taken_without_padding_and_refused_when_cut() {
    var dib = header(1, 1, 24, BI_RGB)
    var i = 0
    for i < 4 {
        dib.push(0 as u8)
        i += 1
    }
    var png = from_dib(dib).image.into_png()
    var padded = bytes()
    i = 0
    for i < png.len() {
        padded.push(png[i])
        i += 1
    }
    i = 0
    for i < 64 {
        padded.push(0 as u8)
        i += 1
    }
    var image = core.clipboard_image_from_png(padded)
    var size = image.image.size()
    var same = image.ok && image.image.png_data.len() == png.len()
    i = 0
    for same && i < png.len() {
        if image.image.png_data[i] != png[i] { same = false }
        i += 1
    }
    tk.check(same && size[0] == 1 && size[1] == 1, 'png: taken without the padding')
    var cut = bytes()
    i = 0
    for i < png.len() - 1 {
        cut.push(png[i])
        i += 1
    }
    tk.check(!core.clipboard_image_from_png(cut).ok, 'png: refused when cut')
    var gif = 'GIF89a'
    var not_png = bytes()
    i = 0
    for i < gif.len() {
        not_png.push(gif[i])
        i += 1
    }
    tk.check(!core.clipboard_image_from_png(not_png).ok, 'png: a GIF is refused')
}

fn main() {
    bitmaps_read_as_the_same_pixels_in_png()
    png_files_are_taken_without_padding_and_refused_when_cut()
    tk.report('u_clipboard')
}
