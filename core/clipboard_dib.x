mod core

import allocator as ac

// Port of crates/cpui/src/clipboard.rs rgba_dib: uncompressed BITMAPV5 header
// with alpha masks + bottom-up BGRA rows. Used by the Windows clipboard adapter.

pub fn clipboard_rgba_dib(u32 width, u32 height, anyptr rgba):vec<u8> {
    var dib = vec<u8>.alloc(&ac.heap, 0, 0)
    dib.push(((124) & 255) as u8)
    dib.push((((124) >> 8) & 255) as u8)
    dib.push((((124) >> 16) & 255) as u8)
    dib.push((((124) >> 24) & 255) as u8)
    dib.push(((width) & 255) as u8)
    dib.push((((width) >> 8) & 255) as u8)
    dib.push((((width) >> 16) & 255) as u8)
    dib.push((((width) >> 24) & 255) as u8)
    dib.push(((height) & 255) as u8)
    dib.push((((height) >> 8) & 255) as u8)
    dib.push((((height) >> 16) & 255) as u8)
    dib.push((((height) >> 24) & 255) as u8)
    dib.push(1); dib.push(0); dib.push(32); dib.push(0)
    dib.push(((3) & 255) as u8)
    dib.push((((3) >> 8) & 255) as u8)
    dib.push((((3) >> 16) & 255) as u8)
    dib.push((((3) >> 24) & 255) as u8)
    dib.push(((width * height * 4) & 255) as u8)
    dib.push((((width * height * 4) >> 8) & 255) as u8)
    dib.push((((width * height * 4) >> 16) & 255) as u8)
    dib.push((((width * height * 4) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    dib.push(((0xff0000) & 255) as u8)
    dib.push((((0xff0000) >> 8) & 255) as u8)
    dib.push((((0xff0000) >> 16) & 255) as u8)
    dib.push((((0xff0000) >> 24) & 255) as u8)
    dib.push(((0xff00) & 255) as u8)
    dib.push((((0xff00) >> 8) & 255) as u8)
    dib.push((((0xff00) >> 16) & 255) as u8)
    dib.push((((0xff00) >> 24) & 255) as u8)
    dib.push(((0xff) & 255) as u8)
    dib.push((((0xff) >> 8) & 255) as u8)
    dib.push((((0xff) >> 16) & 255) as u8)
    dib.push((((0xff) >> 24) & 255) as u8)
    dib.push(((0xff000000) & 255) as u8)
    dib.push((((0xff000000) >> 8) & 255) as u8)
    dib.push((((0xff000000) >> 16) & 255) as u8)
    dib.push((((0xff000000) >> 24) & 255) as u8)
    dib.push(((0x73524742) & 255) as u8)
    dib.push((((0x73524742) >> 8) & 255) as u8)
    dib.push((((0x73524742) >> 16) & 255) as u8)
    dib.push((((0x73524742) >> 24) & 255) as u8)
    var z = 0
    for z < 48 {
        dib.push(0)
        z += 1
    }
    dib.push(((4) & 255) as u8)
    dib.push((((4) >> 8) & 255) as u8)
    dib.push((((4) >> 16) & 255) as u8)
    dib.push((((4) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    dib.push(((0) & 255) as u8)
    dib.push((((0) >> 8) & 255) as u8)
    dib.push((((0) >> 16) & 255) as u8)
    dib.push((((0) >> 24) & 255) as u8)
    var roww = height as int
    for roww > 0 {
        roww -= 1
        var x = 0
        for x < width as int {
            var off = (roww * (width as int) + x) * 4
            var r = *( (rgba as int + off) as anyptr as ptr<u8> )
            var g = *( (rgba as int + off + 1) as anyptr as ptr<u8> )
            var b = *( (rgba as int + off + 2) as anyptr as ptr<u8> )
            var a = *( (rgba as int + off + 3) as anyptr as ptr<u8> )
            dib.push(b); dib.push(g); dib.push(r); dib.push(a)
            x += 1
        }
    }
    return dib
}

pub type clipboard_dib_result_t = struct {
    bool ok
    u32 width
    u32 height
    vec<u8> rgba
}

fn dib_u16(anyptr p, int len, int at):int {
    if at < 0 || at + 2 > len { return -1 }
    var b0 = *( (p as int + at) as anyptr as ptr<u8> )
    var b1 = *( (p as int + at + 1) as anyptr as ptr<u8> )
    return (b0 as int) | ((b1 as int) << 8)
}
fn dib_u32(anyptr p, int len, int at):int {
    if at < 0 || at + 4 > len { return -1 }
    var b0 = *( (p as int + at) as anyptr as ptr<u8> )
    var b1 = *( (p as int + at + 1) as anyptr as ptr<u8> )
    var b2 = *( (p as int + at + 2) as anyptr as ptr<u8> )
    var b3 = *( (p as int + at + 3) as anyptr as ptr<u8> )
    return (b0 as int) | ((b1 as int) << 8) | ((b2 as int) << 16) | ((b3 as int) << 24)
}
fn dib_u8(anyptr p, int at):int { return *( (p as int + at) as anyptr as ptr<u8> ) as int }
fn dib_channel(int value, int mask):int {
    var shift = 0
    var m = mask
    for (m & 1) == 0 {
        m = m >> 1
        shift += 1
    }
    var max = mask >> shift
    var v = (value & mask) >> shift
    return (v * 255 + max / 2) / max
}

// The u32 at `at` as an i32 (`as i32`).
fn dib_i32(anyptr p, int len, int at):int {
    var v = dib_u32(p, len, at)
    if v >= 0x80000000 { v -= 0x100000000 }
    return v
}

// Port of clipboard.rs dib_rgba: the pixels of an uncompressed bitmap as RGBA rows, top first;
// ok=false for compressed, malformed or over-256MB bitmaps.
pub fn clipboard_dib_rgba(anyptr dib, int len):clipboard_dib_result_t {
    var bad = clipboard_dib_result_t{rgba: vec<u8>.alloc(&ac.heap, 0, 0)}
    var header = dib_u32(dib, len, 0)
    if header < 0 { return bad }
    // The first header has 16-bit sizes; the later ones extend the 40-byte one.
    var width = 0
    var height = 0
    var bits = 0
    var compression = 0
    var used = 0
    if header == 12 {
        width = dib_u16(dib, len, 4)
        height = dib_u16(dib, len, 6)
        bits = dib_u16(dib, len, 10)
        if width < 0 || height < 0 || bits < 0 { return bad }
    } else if header >= 40 {
        if dib_u32(dib, len, 4) < 0 || dib_u32(dib, len, 8) < 0 { return bad }
        width = dib_i32(dib, len, 4)
        height = dib_i32(dib, len, 8)
        bits = dib_u16(dib, len, 14)
        compression = dib_u32(dib, len, 16)
        used = dib_u32(dib, len, 32)
        if bits < 0 || compression < 0 || used < 0 { return bad }
    } else { return bad }
    var top_down = height < 0
    if width < 0 { return bad }
    if top_down { height = -height }
    // At most 256 MB of pixels. The product of the two may be more than 63 bits hold.
    if width == 0 || height == 0 || width > 67108864 / height { return bad }
    // Red, green, blue and alpha masks: from byte 40, in the header from its second version on,
    // else right after it.
    var masks_after = 0
    [int; 4] masks = [0, 0, 0, 0]
    if compression == 0 && bits == 32 {
        masks[0] = 0xff0000
        masks[1] = 0xff00
        masks[2] = 0xff
        masks[3] = 0xff000000
    } else if compression == 0 && bits == 16 {
        masks[0] = 0x7c00
        masks[1] = 0x3e0
        masks[2] = 0x1f
    } else if compression == 0 && (bits == 1 || bits == 4 || bits == 8 || bits == 24) {
    } else if (compression == 3 || compression == 6) && (bits == 16 || bits == 32) {
        var with_alpha = header >= 56 || compression == 6
        var alpha = 0
        if with_alpha {
            alpha = dib_u32(dib, len, 52)
            if alpha < 0 { return bad }
        }
        var i = 0
        for i < 3 {
            masks[i] = dib_u32(dib, len, 40 + 4 * i)
            if masks[i] < 0 { return bad }
            i += 1
        }
        masks[3] = alpha
        if header == 40 {
            masks_after = 12
            if with_alpha { masks_after = 16 }
        } else {
            // Windows, making a later header from another, repeats the masks after it.
            var repeated = true
            i = 0
            for i < 3 {
                if dib_u32(dib, len, header + 4 * i) != masks[i] { repeated = false }
                i += 1
            }
            if repeated { masks_after = 12 }
        }
    } else {
        // Run-length, JPEG and PNG compression.
        return bad
    }
    var colors = 0
    if bits == 1 || bits == 4 || bits == 8 {
        colors = used
        if used == 0 || used > (1 << bits) { colors = 1 << bits }
    }
    var entry = 4
    if header == 12 { entry = 3 }
    var palette_at = header + masks_after
    var palette_len = colors * entry
    if palette_at + palette_len > len { return bad }
    var stride = (width * bits + 31) / 32 * 4
    var pixels_at = palette_at + palette_len
    if pixels_at + stride * height > len { return bad }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var y = 0
    for y < height {
        var row = height - 1 - y
        if top_down { row = y }
        var row_at = pixels_at + row * stride
        var x = 0
        for x < width {
            var r = 0
            var g = 0
            var b = 0
            var a = 255
            if bits == 32 || bits == 16 {
                var value = 0
                if bits == 16 { value = dib_u16(dib, len, row_at + x * 2) } else { value = dib_u32(dib, len, row_at + x * 4) }
                if masks[0] != 0 { r = dib_channel(value, masks[0]) }
                if masks[1] != 0 { g = dib_channel(value, masks[1]) }
                if masks[2] != 0 { b = dib_channel(value, masks[2]) }
                // Without an alpha mask, opaque.
                if masks[3] != 0 { a = dib_channel(value, masks[3]) }
            } else if bits == 24 {
                b = dib_u8(dib, row_at + x * 3)
                g = dib_u8(dib, row_at + x * 3 + 1)
                r = dib_u8(dib, row_at + x * 3 + 2)
            } else {
                var bit = x * bits
                var index = (dib_u8(dib, row_at + bit / 8) >> (8 - bits - bit % 8)) & ((1 << bits) - 1)
                if index * entry + 3 > palette_len {
                    out.deinit()
                    return bad
                }
                var c = palette_at + index * entry
                b = dib_u8(dib, c)
                g = dib_u8(dib, c + 1)
                r = dib_u8(dib, c + 2)
            }
            out.push(r as u8)
            out.push(g as u8)
            out.push(b as u8)
            out.push(a as u8)
            x += 1
        }
        y += 1
    }
    // The fourth byte of a 32-bit bitmap without an alpha mask is often left zero: opaque.
    if bits == 32 {
        var all_zero = true
        var k = 0
        for k < out.len() {
            if out[k + 3] != 0 {
                all_zero = false
                break
            }
            k += 4
        }
        if all_zero {
            k = 0
            for k < out.len() {
                out[k + 3] = 255
                k += 4
            }
        }
    }
    return clipboard_dib_result_t{ok: true, width: width as u32, height: height as u32, rgba: out}
}
