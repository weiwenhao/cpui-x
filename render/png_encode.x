mod render

import allocator as ac

// PNG encoder for the clipboard path. CPUI filters each row and zlib-compresses;
// this port uses valid stored Deflate blocks (same PNG structure: IHDR, IDAT,
// IEND, CRC-32 and Adler-32).

pub type png_buf_t = struct {
    vec<u8> data
}
fn png_buf_new():png_buf_t { return png_buf_t{data: vec<u8>.alloc(&ac.heap, 0, 0)} }
fn png_buf_t.push_u32be(*self, u32 x):void {
    self.data.push(((x >> 24) & 255) as u8)
    self.data.push(((x >> 16) & 255) as u8)
    self.data.push(((x >> 8) & 255) as u8)
    self.data.push((x & 255) as u8)
}

fn png_crc32(anyptr p, int len):u32 {
    var c = 0xffffffff as u32
    var i = 0
    for i < len {
        var b = *( (p as int + i) as anyptr as ptr<u8> )
        c = c ^ (b as u32)
        var j = 0
        for j < 8 {
            if (c & 1) != 0 { c = (c >> 1) ^ 0xedb88320 } else { c = c >> 1 }
            j += 1
        }
        i += 1
    }
    return c ^ 0xffffffff
}

fn png_buf_t.chunk(*self, string kind, anyptr data, int data_len):void {
    self.push_u32be(data_len as u32)
    var start = self.data.len()
    var i = 0
    for i < 4 {
        self.data.push(kind[i] as u8)
        i += 1
    }
    i = 0
    for i < data_len {
        var b = *( (data as int + i) as anyptr as ptr<u8> )
        self.data.push(b)
        i += 1
    }
    var crc = png_crc32(&self.data[start] as anyptr, 4 + data_len)
    self.push_u32be(crc)
}

fn png_adler32(anyptr p, int len):u32 {
    var s1 = 1
    var s2 = 0
    var i = 0
    for i < len {
        // The sums of so many bytes stay far below 64 bits.
        var stop = i + 65536
        if stop > len { stop = len }
        for i < stop {
            s1 += *( (p as int + i) as anyptr as ptr<u8> ) as int
            s2 += s1
            i += 1
        }
        s1 = s1 % 65521
        s2 = s2 % 65521
    }
    return ((s2 << 16) | s1) as u32
}

pub fn png_encode(u32 width, u32 height, anyptr rgba, int rgba_len):vec<u8> {
    var expected = (width as int) * (height as int) * 4
    if rgba_len != expected || width == 0 || height == 0 {
        return vec<u8>.alloc(&ac.heap, 0, 0)
    }
    var opaque = true
    var k = 3
    for k < rgba_len {
        var a = *( (rgba as int + k) as anyptr as ptr<u8> )
        if a != 255 { opaque = false; break }
        k += 4
    }
    var channels = 4
    var color_type = 6
    if opaque { channels = 3; color_type = 2 }
    var raw = vec<u8>.alloc(&ac.heap, 0, 0)
    var y = 0
    for y < height as int {
        raw.push(0)
        var x = 0
        for x < width as int {
            var off = (y * (width as int) + x) * 4
            var c = 0
            for c < channels {
                var b = *( (rgba as int + off + c) as anyptr as ptr<u8> )
                raw.push(b)
                c += 1
            }
            x += 1
        }
        y += 1
    }
    var z = png_buf_new()
    z.data.push(120); z.data.push(1)
    var off2 = 0
    var total = raw.len()
    for off2 < total {
        var n = total - off2
        if n > 65535 { n = 65535 }
        var final = 0
        if off2 + n >= total { final = 1 }
        z.data.push(final as u8)
        z.data.push((n & 255) as u8)
        z.data.push(((n >> 8) & 255) as u8)
        var nl = n ^ 65535
        z.data.push((nl & 255) as u8)
        z.data.push(((nl >> 8) & 255) as u8)
        var q = 0
        for q < n {
            z.data.push(raw[off2 + q])
            q += 1
        }
        off2 += n
    }
    var ad = png_adler32(&raw[0] as anyptr, total)
    z.push_u32be(ad)
    var b = png_buf_new()
    [u8; 8] sig = [137,80,78,71,13,10,26,10]
    var i = 0
    for i < 8 {
        b.data.push(sig[i] as u8)
        i += 1
    }
    [u8; 13] ihdr = [0,0,0,0,0,0,0,0,8,6,0,0,0]
    ihdr[0] = ((width >> 24) & 255) as u8
    ihdr[1] = ((width >> 16) & 255) as u8
    ihdr[2] = ((width >> 8) & 255) as u8
    ihdr[3] = (width & 255) as u8
    ihdr[4] = ((height >> 24) & 255) as u8
    ihdr[5] = ((height >> 16) & 255) as u8
    ihdr[6] = ((height >> 8) & 255) as u8
    ihdr[7] = (height & 255) as u8
    ihdr[9] = color_type as u8
    b.chunk('IHDR', &ihdr[0] as anyptr, 13)
    b.chunk('IDAT', &z.data[0] as anyptr, z.data.len())
    b.chunk('IEND', 0 as anyptr, 0)
    raw.deinit(); z.data.deinit()
    return b.data
}
