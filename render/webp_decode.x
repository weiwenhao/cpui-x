mod render

import allocator as ac
import libc

// Port of image-webp 0.2.5 src/decoder.rs, extended.rs and alpha_blending.rs, as cpui's
// Bitmap::from_webp (crates/cpui/src/ui/image.rs) drives them: WebPDecoder::new on the bytes, the
// dimensions, read_image into a buffer of output_buffer_size bytes, which for an animation is its first
// frame composited on a transparent canvas, and RGB expanded to RGBA.
//
// The image is decoded straight into RGBA: an image without alpha gets alpha 255, which is what
// from_webp's expansion of the RGB that read_image gives makes of it.

pub type webp_decode_result_t = struct {
    bool ok
    u32 width
    u32 height
    vec<u8> rgba
    // ImageError's message: DecodingError::to_string(), or 'the image is too large'.
    string error
    // Where image-webp panics (an ALPH frame of an animation whose VP8 frame does not match it, or a
    // Huffman code whose second level tables are too long), from_webp would panic; this fails instead.
    bool panicked
}

// WebPRiffChunk, as an index into wp_dec_t.chunks; -1 is Unknown.
const WP_VP8 = 0
const WP_VP8L = 1
const WP_VP8X = 2
const WP_ANIM = 3
const WP_ANMF = 4
const WP_ALPH = 5
const WP_ICCP = 6
const WP_EXIF = 7
const WP_XMP = 8
const WP_RIFF = 9
const WP_WEBP = 10

// fourccs, little endian
const WP_FOURCC_RIFF = 0x46464952
const WP_FOURCC_ANMF = 0x464d4e41

type wp_range_t = struct {
    bool has
    int start
    int end
}

type wp_dec_t = struct {
    anyptr data
    int len
    // the Cursor's position, which may be past the end
    int pos
    int err
    u32 err_arg
    int width
    int height
    bool extended
    bool animation
    bool has_alpha
    bool is_lossy
    [wp_range_t; 11] chunks
}

fn wp_kind(u32 fourcc):int {
    if fourcc == 0x46464952 {
        return WP_RIFF
    }
    if fourcc == 0x50424557 {
        return WP_WEBP
    }
    if fourcc == 0x20385056 {
        return WP_VP8
    }
    if fourcc == 0x4c385056 {
        return WP_VP8L
    }
    if fourcc == 0x58385056 {
        return WP_VP8X
    }
    if fourcc == 0x4d494e41 {
        return WP_ANIM
    }
    if fourcc == 0x464d4e41 {
        return WP_ANMF
    }
    if fourcc == 0x48504c41 {
        return WP_ALPH
    }
    if fourcc == 0x50434349 {
        return WP_ICCP
    }
    if fourcc == 0x46495845 {
        return WP_EXIF
    }
    if fourcc == 0x20504d58 {
        return WP_XMP
    }
    return -1
}

fn wp_dec_t.fail(*self, int err, u32 arg):bool {
    self.err = err
    self.err_arg = arg
    return false
}

// read_exact of `n` bytes at the cursor: their offset, or -1 with an IO error.
fn wp_dec_t.read(*self, int n):int {
    if self.pos > self.len || self.len - self.pos < n {
        self.pos = self.len
        self.fail(WP_ERR_IO, 0)
        return -1
    }
    var at = self.pos
    self.pos += n
    return at
}

fn wp_dec_t.u8_at(*self, int at):int {
    return *((self.data as int + at) as anyptr as ptr<u8>) as int
}

fn wp_dec_t.u32_at(*self, int at):u32 {
    return (self.u8_at(at) | (self.u8_at(at + 1) << 8) | (self.u8_at(at + 2) << 16) | (self.u8_at(at + 3) << 24)) as u32
}

fn wp_dec_t.u24_at(*self, int at):int {
    return self.u8_at(at) | (self.u8_at(at + 1) << 8) | (self.u8_at(at + 2) << 16)
}

// read_chunk_header: (fourcc, size, rounded size), or false with an IO error.
fn wp_dec_t.chunk_header(*self, ptr<u32> fourcc, ptr<int> size, ptr<int> rounded):bool {
    var at = self.read(4)
    if at < 0 {
        return false
    }
    var s = self.read(4)
    if s < 0 {
        return false
    }
    *fourcc = self.u32_at(at)
    var n = self.u32_at(s) as int
    *size = n
    // chunk_size.saturating_add(chunk_size & 1)
    var r = n + (n & 1)
    if r > 0xffffffff {
        r = 0xffffffff
    }
    *rounded = r
    return true
}

// The bytes a Take of `n` bytes from `at` reads: how many of them there are.
fn wp_dec_t.avail(*self, int at, int n):int {
    if at >= self.len {
        return 0
    }
    var left = self.len - at
    if n < left {
        return n
    }
    return left
}

fn wp_dec_t.or_insert(*self, int kind, int start, int end) {
    if kind < 0 || self.chunks[kind].has {
        return
    }
    self.chunks[kind] = wp_range_t{has: true, start: start, end: end}
}

// WebPDecoder::new's read_data.
fn wp_dec_t.read_data(*self):bool {
    u32 fourcc = 0
    var size = 0
    var rounded = 0
    if !self.chunk_header(&fourcc, &size, &rounded) {
        return false
    }
    if fourcc != WP_FOURCC_RIFF {
        return self.fail(WP_ERR_CHUNK_HEADER, WP_FOURCC_RIFF)
    }
    var riff_size = size
    var w = self.read(4)
    if w < 0 {
        return false
    }
    var webp = self.u32_at(w)
    if webp != 0x50424557 {
        return self.fail(WP_ERR_WEBP_SIGNATURE, webp)
    }
    if !self.chunk_header(&fourcc, &size, &rounded) {
        return false
    }
    var start = self.pos
    var kind = wp_kind(fourcc)
    if kind == WP_VP8 {
        var t = self.read(3)
        if t < 0 {
            return false
        }
        if (self.u8_at(t) & 1) != 0 {
            return self.fail(WP_ERR_NON_KEYFRAME, 0)
        }
        var m = self.read(3)
        if m < 0 {
            return false
        }
        var magic = self.u24_at(m) as u32
        if magic != 0x2a019d {
            return self.fail(WP_ERR_VP8_MAGIC, magic)
        }
        var d = self.read(4)
        if d < 0 {
            return false
        }
        self.width = (self.u8_at(d) | (self.u8_at(d + 1) << 8)) & 0x3fff
        self.height = (self.u8_at(d + 2) | (self.u8_at(d + 3) << 8)) & 0x3fff
        if self.width == 0 || self.height == 0 {
            return self.fail(WP_ERR_SIZES, 0)
        }
        self.chunks[WP_VP8] = wp_range_t{has: true, start: start, end: start + size}
        self.is_lossy = true
        return true
    }
    if kind == WP_VP8L {
        var s = self.read(1)
        if s < 0 {
            return false
        }
        var signature = self.u8_at(s)
        if signature != 0x2f {
            return self.fail(WP_ERR_LOSSLESS_SIGNATURE, signature as u32)
        }
        var h = self.read(4)
        if h < 0 {
            return false
        }
        var header = self.u32_at(h) as int
        var version = header >> 29
        if version != 0 {
            return self.fail(WP_ERR_VERSION, version as u32)
        }
        self.width = (header & 0x3fff) + 1
        self.height = ((header >> 14) & 0x3fff) + 1
        self.chunks[WP_VP8L] = wp_range_t{has: true, start: start, end: start + size}
        self.has_alpha = ((header >> 28) & 1) != 0
        return true
    }
    if kind != WP_VP8X {
        return self.fail(WP_ERR_CHUNK_HEADER, fourcc)
    }
    // read_extended_header
    var x = self.read(1)
    if x < 0 {
        return false
    }
    var flags = self.u8_at(x)
    if self.read(3) < 0 {
        return false
    }
    var cw = self.read(3)
    if cw < 0 {
        return false
    }
    var ch = self.read(3)
    if ch < 0 {
        return false
    }
    var alpha = (flags & 0x10) != 0
    var exif = (flags & 0x08) != 0
    var xmp = (flags & 0x04) != 0
    var animation = (flags & 0x02) != 0
    self.width = self.u24_at(cw) + 1
    self.height = self.u24_at(ch) + 1
    if self.width * self.height > 0xffffffff {
        return self.fail(WP_ERR_TOO_LARGE, 0)
    }
    self.extended = true
    var position = start + rounded
    var riff_rest = riff_size - 12
    if riff_rest < 0 {
        riff_rest = 0
    }
    var max_position = position + riff_rest
    self.pos = position
    for position < max_position {
        var before = self.pos
        if !self.chunk_header(&fourcc, &size, &rounded) {
            // an UnexpectedEof ends the chunks
            self.err = WP_OK
            break
        }
        var ck = wp_kind(fourcc)
        var range_start = position + 8
        position += 8 + rounded
        self.or_insert(ck, range_start, range_start + size)
        if ck == WP_ANMF {
            if size < 24 {
                return self.fail(WP_ERR_CHUNK_SIZE, 0)
            }
            self.pos += 12
            if self.read(4) < 0 {
                return false
            }
            if !self.is_lossy {
                u32 sub = 0
                var sub_size = 0
                var sub_rounded = 0
                if !self.chunk_header(&sub, &sub_size, &sub_rounded) {
                    return false
                }
                var sk = wp_kind(sub)
                if sk == WP_VP8 || sk == WP_ALPH {
                    self.is_lossy = true
                }
                self.pos += rounded - 24
            } else {
                self.pos += rounded - 16
            }
            continue
        }
        self.pos += rounded
    }
    if (animation && (!self.chunks[WP_ANIM].has || !self.chunks[WP_ANMF].has)) || (exif && !self.chunks[WP_EXIF].has) || (xmp && !self.chunks[WP_XMP].has) || (!animation && self.chunks[WP_VP8].has == self.chunks[WP_VP8L].has) {
        return self.fail(WP_ERR_CHUNK_MISSING, 0)
    }
    if animation {
        // read_chunk(ANIM, 6): the background colour and the loop count
        var anim = self.chunks[WP_ANIM]
        var n = anim.end - anim.start
        if n > 6 {
            return self.fail(WP_ERR_CHUNK_SIZE, 0)
        }
        self.pos = anim.start
        if self.read(n) < 0 {
            return false
        }
        if n < 6 {
            return self.fail(WP_ERR_IO, 0)
        }
    }
    if self.chunks[WP_ANMF].has {
        var anmf = self.chunks[WP_ANMF]
        var p = anmf.start + 16
        self.pos = p
        var i = 0
        for i < 2 {
            u32 sub = 0
            var sub_size = 0
            var sub_rounded = 0
            if !self.chunk_header(&sub, &sub_size, &sub_rounded) {
                return false
            }
            self.or_insert(wp_kind(sub), p + 8, p + 8 + sub_size)
            p += 8 + sub_rounded
            if p + 8 > anmf.end {
                break
            }
            i += 1
        }
    }
    self.has_alpha = alpha
    self.animation = animation
    return true
}

// read_alpha_chunk on the `n` bytes at `at`, then the alpha of the `width` x `height` pixels of `buf` that
// read_image and read_frame set from it with get_alpha_predictor. `count` is the number of pixels the
// chunk was read for (width and height as u16), which the loop may run past only where Rust panics.
fn wp_dec_t.apply_alpha(*self, int at, int n, int chunk_w, int chunk_h, anyptr buf, int width, int height):bool {
    var avail = self.avail(at, n)
    if avail < 1 {
        return self.fail(WP_ERR_IO, 0)
    }
    var info = self.u8_at(at)
    var preprocessing = (info >> 4) & 3
    var filtering = (info >> 2) & 3
    var compression = info & 3
    if preprocessing > 1 {
        return self.fail(WP_ERR_ALPHA_PREPROCESSING, 0)
    }
    if compression > 1 {
        return self.fail(WP_ERR_COMPRESSION, 0)
    }
    var count = (chunk_w & 0xffff) * (chunk_h & 0xffff)
    var alpha = vec<u8>.alloc(&ac.heap, 0, count)
    if compression == 1 {
        var rgba = vec<u8>.alloc(&ac.heap, 0, count * 4)
        var p = 0 as anyptr
        if count > 0 {
            p = &rgba[0] as anyptr
        }
        int e = 0
        u32 ea = 0
        if !wp_lossless_decode((self.data as int + at + 1) as anyptr, avail - 1, chunk_w, chunk_h, true, p, &e, &ea) {
            rgba.deinit()
            alpha.deinit()
            return self.fail(e, ea)
        }
        var i = 0
        for i < count {
            alpha[i] = rgba[i * 4 + 1]
            i += 1
        }
        rgba.deinit()
    } else {
        if avail - 1 < count {
            alpha.deinit()
            return self.fail(WP_ERR_IO, 0)
        }
        if count > 0 {
            libc.memcpy(&alpha[0] as anyptr, (self.data as int + at + 1) as anyptr, count as u64)
        }
    }
    var pixels = width * height
    if pixels > count {
        alpha.deinit()
        return self.fail(WP_ERR_PANIC, 0)
    }
    if pixels > 0 {
        wp_unfilter_alpha(buf, &alpha[0] as anyptr, width, height, filtering)
    }
    alpha.deinit()
    return true
}

// get_alpha_predictor wrapping_add the alpha data, pixel by pixel in raster order.
fn wp_unfilter_alpha(anyptr buf, anyptr alpha, int width, int height, int filtering) {
    var out = buf as int + 3
    var src = alpha as int
    var y = 0
    for y < height {
        var row = out + y * width * 4
        var up = row - width * 4
        var a = src + y * width
        var x = 0
        for x < width {
            var pred = 0
            if filtering == 1 {
                if x > 0 {
                    pred = wp_ldb(row, (x - 1) * 4)
                } else if y > 0 {
                    pred = wp_ldb(up, 0)
                }
            } else if filtering == 2 {
                if y > 0 {
                    pred = wp_ldb(up, x * 4)
                } else if x > 0 {
                    pred = wp_ldb(row, (x - 1) * 4)
                }
            } else if filtering == 3 {
                if x > 0 && y > 0 {
                    pred = wp_ldb(row, (x - 1) * 4) + wp_ldb(up, x * 4) - wp_ldb(up, (x - 1) * 4)
                    if pred < 0 {
                        pred = 0
                    }
                    if pred > 255 {
                        pred = 255
                    }
                } else if y > 0 {
                    pred = wp_ldb(up, 0)
                } else if x > 0 {
                    pred = wp_ldb(row, (x - 1) * 4)
                }
            }
            *((row + x * 4) as anyptr as ptr<u8>) = ((pred + wp_ldb(a, x)) & 0xff) as u8
            x += 1
        }
        y += 1
    }
}

// Vp8Decoder::decode_frame on the `n` bytes a Take reads from `at`.
fn wp_dec_t.vp8(*self, int at, int n, ptr<wp_frame_t> frame):bool {
    int e = 0
    u32 ea = 0
    if !wp_vp8_decode((self.data as int + at) as anyptr, self.avail(at, n), frame, &e, &ea) {
        return self.fail(e, ea)
    }
    return true
}

fn wp_dec_t.lossless_into(*self, int at, int n, int width, int height, anyptr buf):bool {
    int e = 0
    u32 ea = 0
    if !wp_lossless_decode((self.data as int + at) as anyptr, self.avail(at, n), width, height, false, buf, &e, &ea) {
        return self.fail(e, ea)
    }
    return true
}

// read_image into `buf`, width * height RGBA pixels, zero.
fn wp_dec_t.read_image(*self, anyptr buf):bool {
    if self.extended && self.animation {
        return self.read_frame(buf)
    }
    if self.chunks[WP_VP8L].has {
        var r = self.chunks[WP_VP8L]
        if !self.lossless_into(r.start, r.end - r.start, self.width, self.height, buf) {
            return false
        }
        if !self.has_alpha {
            wp_alpha_255(buf, self.width * self.height)
        }
        return true
    }
    if !self.chunks[WP_VP8].has {
        return self.fail(WP_ERR_CHUNK_MISSING, 0)
    }
    var r = self.chunks[WP_VP8]
    var frame = wp_frame_t{}
    if !self.vp8(r.start, r.end - r.start, &frame) {
        return false
    }
    if frame.width != self.width || frame.height != self.height {
        frame.deinit()
        return self.fail(WP_ERR_SIZES, 0)
    }
    if self.has_alpha {
        wp_fill_rgba(&frame, buf, false)
        frame.deinit()
        if !self.chunks[WP_ALPH].has {
            return self.fail(WP_ERR_CHUNK_MISSING, 0)
        }
        var a = self.chunks[WP_ALPH]
        return self.apply_alpha(a.start, a.end - a.start, self.width, self.height, buf, self.width, self.height)
    }
    wp_fill_rgba(&frame, buf, true)
    frame.deinit()
    return true
}

fn wp_alpha_255(anyptr buf, int pixels) {
    var p = buf as int + 3
    var i = 0
    for i < pixels {
        *((p + i * 4) as anyptr as ptr<u8>) = 255
        i += 1
    }
}

// read_frame of the first frame, composited on the zero canvas `buf`.
fn wp_dec_t.read_frame(*self, anyptr buf):bool {
    self.pos = self.chunks[WP_ANMF].start - 8
    u32 fourcc = 0
    var size = 0
    var rounded = 0
    if !self.chunk_header(&fourcc, &size, &rounded) {
        return false
    }
    if fourcc != WP_FOURCC_ANMF || size < 32 {
        return self.fail(WP_ERR_CHUNK_HEADER, WP_FOURCC_ANMF)
    }
    var anmf_size = size
    var f = self.read(12)
    if f < 0 {
        return false
    }
    var fx = self.u24_at(f) * 2
    var fy = self.u24_at(f + 3) * 2
    var fw = self.u24_at(f + 6) + 1
    var fh = self.u24_at(f + 9) + 1
    if fw > 16384 || fh > 16384 {
        return self.fail(WP_ERR_TOO_LARGE, 0)
    }
    if fx + fw > self.width || fy + fh > self.height {
        return self.fail(WP_ERR_OUTSIDE, 0)
    }
    var t = self.read(4)
    if t < 0 {
        return false
    }
    var frame_info = self.u8_at(t + 3)
    var blend = (frame_info & 2) == 0
    if !self.chunk_header(&fourcc, &size, &rounded) {
        return false
    }
    if rounded + 24 > anmf_size {
        return self.fail(WP_ERR_CHUNK_HEADER, fourcc)
    }
    var kind = wp_kind(fourcc)
    var frame_rgba = vec<u8>.alloc(&ac.heap, 0, fw * fh * 4)
    var fbuf = &frame_rgba[0] as anyptr
    var frame_alpha = true
    if kind == WP_VP8 {
        var frame = wp_frame_t{}
        if !self.vp8(self.pos, size, &frame) {
            frame_rgba.deinit()
            return false
        }
        if frame.width != fw || frame.height != fh {
            frame.deinit()
            frame_rgba.deinit()
            return self.fail(WP_ERR_SIZES, 0)
        }
        wp_fill_rgba(&frame, fbuf, true)
        frame.deinit()
        frame_alpha = false
    } else if kind == WP_VP8L {
        if !self.lossless_into(self.pos, size, fw, fh, fbuf) {
            frame_rgba.deinit()
            return false
        }
    } else if kind == WP_ALPH {
        if rounded + 32 > anmf_size {
            frame_rgba.deinit()
            return self.fail(WP_ERR_CHUNK_HEADER, fourcc)
        }
        var alpha_at = self.pos
        var alpha_size = size
        var next = self.pos + rounded
        // the alpha chunk is read before the VP8 frame but applied after it: read its header first
        var avail = self.avail(alpha_at, alpha_size)
        if avail < 1 {
            frame_rgba.deinit()
            return self.fail(WP_ERR_IO, 0)
        }
        var info = self.u8_at(alpha_at)
        if ((info >> 4) & 3) > 1 {
            frame_rgba.deinit()
            return self.fail(WP_ERR_ALPHA_PREPROCESSING, 0)
        }
        if (info & 3) > 1 {
            frame_rgba.deinit()
            return self.fail(WP_ERR_COMPRESSION, 0)
        }
        // the alpha data, decoded now as Rust does, to get its errors first
        var alpha = wp_alpha_t{}
        if !self.read_alpha(alpha_at, alpha_size, fw, fh, &alpha) {
            frame_rgba.deinit()
            return false
        }
        self.pos = next
        u32 next_fourcc = 0
        var next_size = 0
        var next_rounded = 0
        if !self.chunk_header(&next_fourcc, &next_size, &next_rounded) {
            alpha.data.deinit()
            frame_rgba.deinit()
            return false
        }
        if alpha_size + next_size + 32 > anmf_size {
            alpha.data.deinit()
            frame_rgba.deinit()
            return self.fail(WP_ERR_CHUNK_HEADER, next_fourcc)
        }
        var frame = wp_frame_t{}
        if !self.vp8(self.pos, next_size, &frame) {
            alpha.data.deinit()
            frame_rgba.deinit()
            return false
        }
        if frame.width == fw && frame.height == fh {
            wp_fill_rgba(&frame, fbuf, false)
        } else if !wp_fill_rgba_general(&frame, fbuf, fw * fh * 4) {
            frame.deinit()
            alpha.data.deinit()
            frame_rgba.deinit()
            return self.fail(WP_ERR_PANIC, 0)
        }
        var pixels = frame.width * frame.height
        var w = frame.width
        var h = frame.height
        frame.deinit()
        if pixels > fw * fh {
            alpha.data.deinit()
            frame_rgba.deinit()
            return self.fail(WP_ERR_PANIC, 0)
        }
        if pixels > 0 {
            wp_unfilter_alpha(fbuf, &alpha.data[0] as anyptr, w, h, alpha.filtering)
        }
        alpha.data.deinit()
    } else {
        frame_rgba.deinit()
        return self.fail(WP_ERR_CHUNK_HEADER, fourcc)
    }
    wp_composite(buf, self.width, fbuf, fx, fy, fw, fh, frame_alpha, blend)
    frame_rgba.deinit()
    if !self.has_alpha {
        wp_alpha_255(buf, self.width * self.height)
    }
    return true
}

type wp_alpha_t = struct {
    int filtering
    vec<u8> data
}

// read_alpha_chunk on the `n` bytes a Take reads from `at`, for a `width` x `height` image.
fn wp_dec_t.read_alpha(*self, int at, int n, int width, int height, ptr<wp_alpha_t> out):bool {
    var avail = self.avail(at, n)
    var info = self.u8_at(at)
    out.filtering = (info >> 2) & 3
    var count = (width & 0xffff) * (height & 0xffff)
    out.data = vec<u8>.alloc(&ac.heap, 0, count)
    if (info & 3) == 1 {
        var rgba = vec<u8>.alloc(&ac.heap, 0, count * 4)
        var p = 0 as anyptr
        if count > 0 {
            p = &rgba[0] as anyptr
        }
        int e = 0
        u32 ea = 0
        if !wp_lossless_decode((self.data as int + at + 1) as anyptr, avail - 1, width, height, true, p, &e, &ea) {
            rgba.deinit()
            out.data.deinit()
            return self.fail(e, ea)
        }
        var i = 0
        for i < count {
            out.data[i] = rgba[i * 4 + 1]
            i += 1
        }
        rgba.deinit()
        return true
    }
    if avail - 1 < count {
        out.data.deinit()
        return self.fail(WP_ERR_IO, 0)
    }
    if count > 0 {
        libc.memcpy(&out.data[0] as anyptr, (self.data as int + at + 1) as anyptr, count as u64)
    }
    return true
}

// composite_frame of the first frame: the canvas is all zero and nothing is disposed of yet.
fn wp_composite(anyptr canvas, int canvas_w, anyptr frame, int fx, int fy, int fw, int fh, bool alpha, bool blend) {
    var c = canvas as int
    var f = frame as int
    var y = 0
    for y < fh {
        var dst = c + ((fy + y) * canvas_w + fx) * 4
        var src = f + y * fw * 4
        if alpha && blend {
            var x = 0
            for x < fw {
                var px = *((src + x * 4) as anyptr as ptr<u32>)
                var d = (dst + x * 4) as anyptr as ptr<u32>
                *d = wp_blend(px, *d)
                x += 1
            }
        } else {
            libc.memcpy(dst as anyptr, src as anyptr, (fw * 4) as u64)
        }
        y += 1
    }
}

fn wp_div255(int v):int {
    return (((v + 0x80) >> 8) + v + 0x80) >> 8
}

// blend_pixel_nonpremult, on little endian RGBA words.
fn wp_blend(u32 src, u32 dst):u32 {
    var src_a = (src >> 24) as int
    if src_a == 255 {
        return src
    }
    if src_a == 0 {
        return dst
    }
    var dst_a = (dst >> 24) as int
    var dst_factor = wp_div255(dst_a * (255 - src_a))
    var blend_a = src_a + dst_factor
    var scale = (1 << 24) / blend_a + 1
    u32 out = (blend_a as u32) << 24
    var shift = 0
    for shift < 24 {
        var s = ((src >> (shift as u32)) & 0xff) as int
        var d = ((dst >> (shift as u32)) & 0xff) as int
        var unscaled = (s * src_a + d * (dst_factor & 0xff)) as u32
        var ch = ((unscaled * (scale as u32)) >> 24) & 0xff
        out = out | (ch << (shift as u32))
        shift += 8
    }
    return out
}

// The text of a DecodingError.
fn wp_error_text(int err, u32 arg):string {
    if err == WP_ERR_IO {
        return 'IO Error: failed to fill whole buffer'
    }
    if err == WP_ERR_WEBP_SIGNATURE {
        return wp_text_bytes('Invalid WebP signature: ', arg, 4)
    }
    if err == WP_ERR_CHUNK_MISSING {
        return 'An expected chunk was missing'
    }
    if err == WP_ERR_CHUNK_HEADER {
        return wp_text_bytes('Invalid Chunk header: ', arg, 4)
    }
    if err == WP_ERR_ALPHA_PREPROCESSING {
        return 'Alpha chunk preprocessing flag invalid'
    }
    if err == WP_ERR_COMPRESSION {
        return 'Invalid compression method'
    }
    if err == WP_ERR_TOO_LARGE {
        return 'Image too large'
    }
    if err == WP_ERR_OUTSIDE {
        return 'Frame outside image'
    }
    if err == WP_ERR_LOSSLESS_SIGNATURE {
        return wp_text_number('Invalid lossless signature: ', arg, 16)
    }
    if err == WP_ERR_VERSION {
        return wp_text_number('Invalid lossless version number: ', arg, 10)
    }
    if err == WP_ERR_CACHE_BITS {
        return wp_text_number('Invalid color cache bits: ', arg, 10)
    }
    if err == WP_ERR_HUFFMAN {
        return 'Invalid Huffman code'
    }
    if err == WP_ERR_BITSTREAM {
        return 'Corrupt bitstream'
    }
    if err == WP_ERR_TRANSFORM {
        return 'Invalid transform'
    }
    if err == WP_ERR_VP8_MAGIC {
        return wp_text_bytes('Invalid VP8 magic: ', arg, 3)
    }
    if err == WP_ERR_COLOR_SPACE {
        return wp_text_number('Invalid VP8 color space: ', arg, 10)
    }
    if err == WP_ERR_SIZES {
        return 'Inconsistent image sizes'
    }
    if err == WP_ERR_NON_KEYFRAME {
        return 'Unsupported feature: Non-keyframe frames'
    }
    if err == WP_ERR_CHUNK_SIZE {
        return 'Invalid chunk size'
    }
    return 'the decoder panicked'
}

fn wp_push_text(ptr<webp_text_t> t, string s) {
    var i = 0
    for i < s.len() {
        t.bytes.push(s[i] as u8)
        i += 1
    }
}

type webp_text_t = struct {
    vec<u8> bytes
}

// `n` (in `base`), lowercase hex without a prefix as {:x?} has it.
fn wp_push_number(ptr<webp_text_t> t, int n, int base) {
    [u8; 24] digits = [0; 24]
    var count = 0
    for true {
        var d = n % base
        if d < 10 {
            digits[count] = (48 + d) as u8
        } else {
            digits[count] = (87 + d) as u8
        }
        count += 1
        n = n / base
        if n == 0 {
            break
        }
    }
    for count > 0 {
        count -= 1
        t.bytes.push(digits[count])
    }
}

fn wp_text_done(ptr<webp_text_t> t):string {
    var s = string.alloc(&ac.heap, &t.bytes[0] as anyptr, t.bytes.len())
    t.bytes.deinit()
    return s
}

fn wp_text_number(string prefix, u32 n, int base):string {
    var t = webp_text_t{bytes: vec<u8>.alloc(&ac.heap, 0, 0)}
    wp_push_text(&t, prefix)
    wp_push_number(&t, n as int, base)
    return wp_text_done(&t)
}

// `count` bytes of `arg`, low first, as {:x?} prints a byte array: [52, 49, 46, 46].
fn wp_text_bytes(string prefix, u32 arg, int count):string {
    var t = webp_text_t{bytes: vec<u8>.alloc(&ac.heap, 0, 0)}
    wp_push_text(&t, prefix)
    t.bytes.push(91)
    var i = 0
    for i < count {
        if i > 0 {
            t.bytes.push(44)
            t.bytes.push(32)
        }
        wp_push_number(&t, ((arg >> ((i * 8) as u32)) & 0xff) as int, 16)
        i += 1
    }
    t.bytes.push(93)
    return wp_text_done(&t)
}

fn webp_failed(string error, bool panicked):webp_decode_result_t {
    return webp_decode_result_t{rgba: vec<u8>.alloc(&ac.heap, 0, 0), error: error, panicked: panicked}
}

// Bitmap::from_webp up to Bitmap::from_rgba: the RGBA pixels of the image, or of the first frame of an
// animation, or why it cannot be decoded. Images whose RGBA pixels take more than `max_bytes` bytes are
// refused before they are decoded.
pub fn webp_decode(anyptr data, int len, int max_bytes):webp_decode_result_t {
    var d = libc.malloc(@sizeof(wp_dec_t) as u64) as ptr<wp_dec_t>
    libc.memset(d as anyptr, 0, @sizeof(wp_dec_t) as u64)
    d.data = data
    d.len = len
    if !d.read_data() {
        var e = d.err
        var a = d.err_arg
        libc.free(d as anyptr)
        return webp_failed(wp_error_text(e, a), e == WP_ERR_PANIC)
    }
    var width = d.width
    var height = d.height
    if width * height * 4 > max_bytes {
        libc.free(d as anyptr)
        return webp_failed('the image is too large', false)
    }
    var rgba = vec<u8>.alloc(&ac.heap, 0, width * height * 4)
    var ok = d.read_image(&rgba[0] as anyptr)
    var e = d.err
    var a = d.err_arg
    libc.free(d as anyptr)
    if !ok {
        rgba.deinit()
        return webp_failed(wp_error_text(e, a), e == WP_ERR_PANIC)
    }
    return webp_decode_result_t{ok: true, width: width as u32, height: height as u32, rgba: rgba, error: ''}
}
