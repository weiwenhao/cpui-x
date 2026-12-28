mod image

// Port of image-webp 0.2.5 src/lossy/yuv.rs fill_rgb_buffer_fancy, the Bilinear upsampling that
// Frame::fill_rgb and fill_rgba use by default: chroma interpolated from the two nearest chroma rows and
// columns, (9a + 3b + 3c + d + 8) / 16, then the fixed-point BT.601 conversion with its exact rounding.
//
// The output is always RGBA. `opaque` writes 255 to alpha, which is fill_rgb followed by from_webp's
// RGB to RGBA expansion; otherwise alpha is left as it is, as fill_rgba does.

fn wp_mulhi(int v, int c):int {
    return (v * c) >> 8
}

fn wp_clip(int v):int {
    var c = v >> 6
    if c < 0 {
        return 0
    }
    if c > 255 {
        return 255
    }
    return c
}

// set_pixel
fn wp_set_pixel(int p, int y, int u, int v) {
    var yy = wp_mulhi(y, 19077)
    *(p as anyptr as ptr<u8>) = wp_clip(yy + wp_mulhi(v, 26149) - 14234) as u8
    *((p + 1) as anyptr as ptr<u8>) = wp_clip(yy - wp_mulhi(u, 6419) - wp_mulhi(v, 13320) + 8708) as u8
    *((p + 2) as anyptr as ptr<u8>) = wp_clip(yy + wp_mulhi(u, 33050) - 17685) as u8
}

fn wp_fancy(int a, int b, int c, int d):int {
    return (9 * a + 3 * b + 3 * c + d + 8) >> 4
}

fn wp_ldb(int p, int i):int {
    return *((p + i) as anyptr as ptr<u8>) as int
}

// fill_row_fancy_with_1_uv_row on a row of `width` pixels.
fn wp_yuv_row1_scalar(int dst, int y, int u, int v, int width) {
    wp_set_pixel(dst, wp_ldb(y, 0), wp_ldb(u, 0), wp_ldb(v, 0))
    var pairs = (width - 1) / 2
    var k = 0
    for k < pairs {
        var u0 = wp_ldb(u, k)
        var u1 = wp_ldb(u, k + 1)
        var v0 = wp_ldb(v, k)
        var v1 = wp_ldb(v, k + 1)
        var p = dst + 4 + k * 8
        wp_set_pixel(p, wp_ldb(y, 1 + 2 * k), wp_fancy(u0, u1, u0, u1), wp_fancy(v0, v1, v0, v1))
        wp_set_pixel(p + 4, wp_ldb(y, 2 + 2 * k), wp_fancy(u1, u0, u1, u0), wp_fancy(v1, v0, v1, v0))
        k += 1
    }
    if (width - 1) % 2 == 1 {
        var cw = (width + 1) / 2
        wp_set_pixel(dst + (width - 1) * 4, wp_ldb(y, width - 1), wp_ldb(u, cw - 1), wp_ldb(v, cw - 1))
    }
}

// fill_row_fancy_with_2_uv_rows on a row of `width` pixels: u1/v1 the nearer chroma row.
fn wp_yuv_row2_scalar(int dst, int y, int u1, int u2, int v1, int v2, int width) {
    var a = wp_ldb(u1, 0)
    var b = wp_ldb(u2, 0)
    var c = wp_ldb(v1, 0)
    var d = wp_ldb(v2, 0)
    wp_set_pixel(dst, wp_ldb(y, 0), wp_fancy(a, a, b, b), wp_fancy(c, c, d, d))
    wp_yuv_row2_from(dst, y, u1, u2, v1, v2, width, 0)
}

// The pixel pairs of wp_yuv_row2_scalar from pair `k0` on, and the last pixel.
fn wp_yuv_row2_from(int dst, int y, int u1, int u2, int v1, int v2, int width, int k0) {
    var pairs = (width - 1) / 2
    var k = k0
    for k < pairs {
        var u10 = wp_ldb(u1, k)
        var u11 = wp_ldb(u1, k + 1)
        var u20 = wp_ldb(u2, k)
        var u21 = wp_ldb(u2, k + 1)
        var v10 = wp_ldb(v1, k)
        var v11 = wp_ldb(v1, k + 1)
        var v20 = wp_ldb(v2, k)
        var v21 = wp_ldb(v2, k + 1)
        var p = dst + 4 + k * 8
        wp_set_pixel(p, wp_ldb(y, 1 + 2 * k), wp_fancy(u10, u11, u20, u21), wp_fancy(v10, v11, v20, v21))
        wp_set_pixel(p + 4, wp_ldb(y, 2 + 2 * k), wp_fancy(u11, u10, u21, u20), wp_fancy(v11, v10, v21, v20))
        k += 1
    }
    if (width - 1) % 2 == 1 {
        var cw = (width + 1) / 2
        var e = wp_ldb(u1, cw - 1)
        var f = wp_ldb(u2, cw - 1)
        var g = wp_ldb(v1, cw - 1)
        var h = wp_ldb(v2, cw - 1)
        wp_set_pixel(dst + (width - 1) * 4, wp_ldb(y, width - 1), wp_fancy(e, e, f, f), wp_fancy(g, g, h, h))
    }
}

fn wp_alpha_fill(int dst, int width) {
    var x = 0
    for x < width {
        *((dst + x * 4 + 3) as anyptr as ptr<u8>) = 255
        x += 1
    }
}

// fill_rgb_buffer_fancy::<4> into `buf`, exactly width * height RGBA pixels. wp_yuv_row1 and
// wp_yuv_row2 write 255 to alpha, as fill_rgb and the RGB to RGBA expansion do; where `opaque` is
// false the caller then writes every alpha byte from the ALPH data, as fill_rgba leaves it for.
pub fn wp_fill_rgba(ptr<wp_frame_t> f, anyptr buf, bool opaque) {
    var width = f.width
    var height = f.height
    var bw = f.buffer_width()
    var cbw = bw / 2
    var y = &f.ybuf[0] as anyptr as int
    var u = &f.ubuf[0] as anyptr as int
    var v = &f.vbuf[0] as anyptr as int
    var out = buf as int
    var row = width * 4
    wp_yuv_row1(out, y, u, v, width)
    var k = 0
    for k < (height - 1) / 2 {
        var dst = out + row + k * 2 * row
        var y1 = y + bw + 2 * k * bw
        var ua = u + k * cbw
        var va = v + k * cbw
        wp_yuv_row2(dst, y1, ua, ua + cbw, va, va + cbw, width)
        wp_yuv_row2(dst + row, y1 + bw, ua + cbw, ua, va + cbw, va, width)
        k += 1
    }
    if height >= 2 && height % 2 == 0 {
        var start = ((height + 1) / 2 - 1) * cbw
        var dst = out + (height - 1) * row
        wp_yuv_row1(dst, y + (height - 1) * bw, u + start, v + start, width)
    }
}

// fill_rgb_buffer_fancy::<4> into a buffer of `len` bytes that does not hold the frame's width * height
// pixels, as the frame of an ALPH chunk in an animation may not: it fills what Rust fills, and is false
// where Rust panics.
pub fn wp_fill_rgba_general(ptr<wp_frame_t> f, anyptr buf, int len):bool {
    var width = f.width
    var height = f.height
    // the size in the frame's own header, which only an image of a single frame is checked for
    if width == 0 || height == 0 {
        return false
    }
    var bw = f.buffer_width()
    var cbw = bw / 2
    var cw = (width + 1) / 2
    var y = &f.ybuf[0] as anyptr as int
    var u = &f.ubuf[0] as anyptr as int
    var v = &f.vbuf[0] as anyptr as int
    var out = buf as int
    var row = width * 4
    if len < row {
        return false
    }
    if !wp_row1_general(out, row, y, u, v, width, cw) {
        return false
    }
    var rest = len - row
    var n = rest / (2 * row)
    var ny = (height - 1) / 2
    if ny < n {
        n = ny
    }
    var nw = f.ubuf.len() / cbw - 1
    if nw < n {
        n = nw
    }
    var k = 0
    for k < n {
        var dst = out + row + k * 2 * row
        var y1 = y + bw + 2 * k * bw
        var ua = u + k * cbw
        var va = v + k * cbw
        wp_yuv_row2_scalar(dst, y1, ua, ua + cbw, va, va + cbw, width)
        wp_yuv_row2_scalar(dst + row, y1 + bw, ua + cbw, ua, va + cbw, va, width)
        k += 1
    }
    var remainder = rest % (2 * row)
    if remainder > 0 {
        // main_y_chunks.remainder(): what is left of the rows after the first in chunks of two
        var y_rest = ((height - 1) * bw) % (2 * bw)
        if y_rest < width {
            return false
        }
        var start = ((height + 1) / 2 - 1) * cbw
        var final_y = y + bw + ((height - 1) / 2) * 2 * bw
        if !wp_row1_general(out + row + (rest / (2 * row)) * 2 * row, remainder, final_y, u + start, v + start, width, cw) {
            return false
        }
    }
    return true
}

// fill_row_fancy_with_1_uv_row on a row buffer of `len` bytes.
fn wp_row1_general(int dst, int len, int y, int u, int v, int width, int cw):bool {
    if len < 4 {
        return false
    }
    wp_set_pixel(dst, wp_ldb(y, 0), wp_ldb(u, 0), wp_ldb(v, 0))
    var chunks = (len - 4) / 8
    var pairs = (width - 1) / 2
    if cw - 1 < pairs {
        pairs = cw - 1
    }
    if chunks < pairs {
        pairs = chunks
    }
    var k = 0
    for k < pairs {
        var u0 = wp_ldb(u, k)
        var u1 = wp_ldb(u, k + 1)
        var v0 = wp_ldb(v, k)
        var v1 = wp_ldb(v, k + 1)
        var p = dst + 4 + k * 8
        wp_set_pixel(p, wp_ldb(y, 1 + 2 * k), wp_fancy(u0, u1, u0, u1), wp_fancy(v0, v1, v0, v1))
        wp_set_pixel(p + 4, wp_ldb(y, 2 + 2 * k), wp_fancy(u1, u0, u1, u0), wp_fancy(v1, v0, v1, v0))
        k += 1
    }
    if (width - 1) % 2 == 1 {
        // into_remainder of the row's pixel pairs, which must hold the three bytes written
        var tail = (len - 4) % 8
        if tail < 3 {
            return false
        }
        wp_set_pixel(dst + 4 + chunks * 8, wp_ldb(y, width - 1), wp_ldb(u, cw - 1), wp_ldb(v, cw - 1))
    }
    return true
}
