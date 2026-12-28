mod core

import cpui.render as render

// Bitmap::from_webp (crates/cpui/src/ui/image.rs, cpui's webp feature): decodes a lossy, lossless or
// animated WebP, an animation to its first frame, with image-webp's decoder (render/webp_decode.x).
// Images over 256 MB decoded are refused with 'the image is too large'; the other errors are image-webp's
// DecodingError messages, such as 'Invalid WebP signature: [57, 45, 42, 51]'. The RGBA pixels are the
// bitmap's own, as from_rgba takes the Vec.
pub fn bitmap_from_webp(anyptr data, int len):bitmap_result_t {
    var d = render.webp_decode(data, len, 256 * 1024 * 1024)
    if !d.ok {
        var failed = bitmap_none()
        failed.error = d.error
        return failed
    }
    var key = bitmap_next_key
    bitmap_next_key += 1
    return bitmap_result_t{ok: true, bitmap: bitmap_t{width: d.width, height: d.height, rgba: d.rgba, key: key}, error: ''}
}
