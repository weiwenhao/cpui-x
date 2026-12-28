mod core

import allocator as ac
import libc
import cpui.src.image.{jpeg_decoder_new, png_decode}
import cpui.src.render

// Port of crates/cpui/src/ui/image.rs Bitmap: an image's size and 8-bit RGBA pixels, made from pixels
// (from_rgba) or a PNG (from_png), drawn with ui.image. Bitmap::rgba is the `rgba` field: a method of
// that name would be hidden by it.
//
// Bitmap::from_jpeg decodes with a port of the zune-jpeg crate (image/jpeg_decoder.x). Bitmap::from_webp,
// behind cpui's optional webp feature, decodes with a port of the image-webp crate (core/bitmap_webp.x,
// render/webp_*.x).
pub type bitmap_t = struct {
    u32 width
    u32 height
    vec<u8> rgba
    u64 key
}

// Option<Bitmap> of from_rgba (`ok`), or Result<Bitmap, ImageError> of from_png: `error` is the
// ImageError's message, which displays as 'cannot decode the image: ' and the message.
pub type bitmap_result_t = struct {
    bool ok
    bitmap_t bitmap
    string error
}

// The key of the next bitmap made: each bitmap has its own, which its copies drawn smaller are
// cached by (core/context_images.x) and its damage is hashed with.
u64 bitmap_next_key = 0

fn bitmap_none():bitmap_result_t {
    return bitmap_result_t{bitmap: bitmap_t{rgba: vec<u8>.alloc(&ac.heap, 0, 0)}, error: ''}
}

// Bitmap::from_rgba: a bitmap `width` × `height` of the RGBA pixels at `rgba`, row by row from the top
// left, copied; not `ok` unless `len` is width × height × 4.
pub fn bitmap_from_rgba(u32 width, u32 height, anyptr rgba, int len):bitmap_result_t {
    // (width as usize).checked_mul(height as usize)?.checked_mul(4)?
    var pixels = (width as u64) * (height as u64)
    if pixels > (0x3fffffffffffffff as u64) || len < 0 || (len as u64) != pixels * 4 { return bitmap_none() }
    var data = vec<u8>.alloc(&ac.heap, 0, len)
    if len > 0 { libc.memmove(&data[0] as anyptr, rgba, len as u64) }
    return bitmap_of(width, height, data)
}

// The bitmap that takes over decoded pixels, as Bitmap::from_rgba takes the Vec.
fn bitmap_of(u32 width, u32 height, vec<u8> rgba):bitmap_result_t {
    var key = bitmap_next_key
    bitmap_next_key += 1
    return bitmap_result_t{ok: true, bitmap: bitmap_t{width: width, height: height, rgba: rgba, key: key}, error: ''}
}

pub fn bitmap_t.size(self):(u32, u32) { return (self.width, self.height) }

// Bitmap::from_png: decodes a PNG of any color type and bit depth, interlaced or not, to 8-bit RGBA,
// up to 64M pixels (256 MB decoded). Its color profile and gamma are ignored.
pub fn bitmap_from_png(anyptr data, int len):bitmap_result_t {
    var d = png_decode(data, len, 64 * 1024 * 1024)
    if !d.ok {
        var failed = bitmap_none()
        failed.error = d.error
        return failed
    }
    return bitmap_of(d.width, d.height, d.rgba)
}

// Bitmap::from_jpeg: decodes a baseline or progressive JPEG to 8-bit RGBA with zune-jpeg's default
// options, up to 256 MB decoded. The metadata orientation is not applied. The error is zune-jpeg's
// DecodeErrors as it displays.
pub fn bitmap_from_jpeg(anyptr data, int len):bitmap_result_t {
    var d = jpeg_decoder_new(data, len)
    if !d.decode_headers() {
        var failed = bitmap_none()
        failed.error = d.error
        d.free()
        return failed
    }
    var width = d.width as u32
    var height = d.height as u32
    if (width as u64) * (height as u64) * 4 > 256 * 1024 * 1024 {
        d.free()
        var large = bitmap_none()
        large.error = 'the image is too large'
        return large
    }
    var n = (width as int) * (height as int) * 4
    var rgba = vec<u8>.alloc(&ac.heap, 0, n)
    if !d.decode_into(&rgba[0] as anyptr, n) {
        var failed = bitmap_none()
        failed.error = d.error
        d.free()
        rgba.deinit()
        return failed
    }
    d.free()
    return bitmap_of(width, height, rgba)
}

// ImageError's Display: 'cannot decode the image: ' and the message.
pub fn bitmap_result_t.message(self):string {
    var prefix = 'cannot decode the image: '
    var n = prefix.len() + self.error.len()
    var bytes = vec<u8>.alloc(&ac.heap, 0, n)
    libc.memmove(&bytes[0] as anyptr, prefix.ref(), prefix.len() as u64)
    if self.error.len() > 0 {
        libc.memmove((&bytes[0] as anyptr as int + prefix.len()) as anyptr, self.error.ref(), self.error.len() as u64)
    }
    var text = string.alloc(&ac.heap, &bytes[0] as anyptr, n)
    bytes.deinit()
    return text
}

// Bitmap::scaled(area, size): scaled RGBA area via cpui_render::scale_rgba.
pub fn bitmap_t.scaled(self, u32 x, u32 y, u32 w, u32 h, u32 out_w, u32 out_h):bitmap_result_t {
    var made = self.scaled_later(x, y, w, h, out_w, out_h)
    render.scale_finish()
    return made
}

// Bitmap::scaled whose pixels are made by the time of the next render.scale_finish; until then this bitmap has to stay.
pub fn bitmap_t.scaled_later(self, u32 x, u32 y, u32 w, u32 h, u32 out_w, u32 out_h):bitmap_result_t {
    if out_w == 0 || out_h == 0 || self.rgba.len() == 0 {
        return bitmap_none()
    }
    var out = render.scale_later(&self.rgba[0] as anyptr, self.width, x as int, y as int, w as int, h as int, out_w as int, out_h as int)
    var key = bitmap_next_key
    bitmap_next_key += 1
    return bitmap_result_t{ok: true, bitmap: bitmap_t{width: out_w, height: out_h, rgba: out, key: key}, error: ''}
}

pub fn bitmap_t.rgba_len(self):int { return self.rgba.len() }
pub fn bitmap_t.rgba_at(self, int i):u8 { return self.rgba[i] }
pub fn bitmap_t.equals(self, bitmap_t other):bool {
    if self.width != other.width || self.height != other.height || self.rgba.len() != other.rgba.len() { return false }
    var i = 0
    for i < self.rgba.len() {
        if self.rgba[i] != other.rgba[i] { return false }
        i += 1
    }
    return true
}
