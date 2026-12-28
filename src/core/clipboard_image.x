mod core

import allocator as ac
import libc
import cpui.src.image.{png_encode, png_extent}

// Port of ClipboardImage (clipboard.rs) for the PNG-backed path.
pub type clipboard_image_t = struct {
    u32 width
    u32 height
    vec<u8> png_data
}
pub fn clipboard_image_empty():clipboard_image_t {
    return clipboard_image_t{png_data: vec<u8>.alloc(&ac.heap, 0, 0)}
}
// No image (Option::None, beside a has_clipboard_image flag): nothing to allocate. Its PNG bytes
// are an empty vec that owns no memory, so nothing may be pushed to it.
pub fn clipboard_image_none():clipboard_image_t {
    return clipboard_image_t{}
}
pub fn clipboard_image_t.size(self):(u32, u32) { return (self.width, self.height) }
// ClipboardImage::png: the PNG file.
pub fn clipboard_image_t.png(self):vec<u8> { return self.png_data }
pub fn clipboard_image_t.into_png(self):vec<u8> { return self.png_data }

pub type clipboard_image_result_t = struct {
    bool ok
    clipboard_image_t image
}

// Takes ownership of `input`; trailing bytes after IEND are dropped.
pub fn clipboard_image_from_png(vec<u8> input):clipboard_image_result_t {
    var none = clipboard_image_result_t{image: clipboard_image_empty()}
    if input.len() < 8 { input.deinit(); return none }
    var ext = png_extent(&input[0] as anyptr, input.len())
    if !ext[0] { input.deinit(); return none }
    var length = ext[3]
    var data = vec<u8>.alloc(&ac.heap, 0, length)
    libc.memmove(&data[0] as anyptr, &input[0] as anyptr, length as u64)
    input.deinit()
    return clipboard_image_result_t{ok: true, image: clipboard_image_t{width: ext[1], height: ext[2], png_data: data}}
}

// Port of ClipboardImage::from_rgba: non-premultiplied RGBA -> PNG ClipboardImage.
pub fn clipboard_image_from_rgba(u32 width, u32 height, anyptr rgba, int rgba_len):clipboard_image_result_t {
    var expected = (width as int) * (height as int) * 4
    if width == 0 || height == 0 || rgba_len != expected {
        return clipboard_image_result_t{image: clipboard_image_empty()}
    }
    var png = png_encode(width, height, rgba, rgba_len)
    if png.len() == 0 { return clipboard_image_result_t{image: clipboard_image_empty()} }
    return clipboard_image_result_t{ok: true, image: clipboard_image_t{width: width, height: height, png_data: png}}
}

pub fn clipboard_image_from_bitmap(bitmap_t bitmap):clipboard_image_result_t {
    if bitmap.width == 0 || bitmap.height == 0 || bitmap.rgba.len() == 0 {
        return clipboard_image_result_t{image: clipboard_image_empty()}
    }
    return clipboard_image_from_rgba(bitmap.width, bitmap.height, &bitmap.rgba[0] as anyptr, bitmap.rgba.len())
}
