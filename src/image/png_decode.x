mod image

import allocator as ac
import libc
import reflect.{vec_t}

// Port of cpui-render/src/png.rs decode, which reads the chunks, unfilters the rows of each pass and
// unpacks them as Header::pixel does. Rust inflates with miniz_oxide::inflate::decompress_to_vec_zlib;
// here an RFC 1950 zlib + RFC 1951 DEFLATE inflater (stored, fixed and dynamic Huffman blocks, with
// the Adler-32 check miniz_oxide makes) stands in for it.

pub type png_decode_result_t = struct {
    bool ok
    u32 width
    u32 height
    vec<u8> rgba
    // Why it failed: one of PNG_NOT_PNG, PNG_DAMAGED and PNG_TOO_LARGE.
    string error
}

fn pg_u32be(anyptr p, int len, int at):int {
    if at < 0 || at + 4 > len { return -1 }
    var a = *((p as int + at) as anyptr as ptr<u8>)
    var b = *((p as int + at + 1) as anyptr as ptr<u8>)
    var c = *((p as int + at + 2) as anyptr as ptr<u8>)
    var d = *((p as int + at + 3) as anyptr as ptr<u8>)
    return ((a as int) << 24) | ((b as int) << 16) | ((c as int) << 8) | (d as int)
}

fn pg_byte(anyptr p, int at):int { return *((p as int + at) as anyptr as ptr<u8>) as int }

fn pg_kind(anyptr p, int at, string kind):bool {
    var i = 0
    for i < 4 {
        if pg_byte(p, at + i) != kind[i] as int { return false }
        i += 1
    }
    return true
}

fn pg_paeth(int a, int b, int c):int {
    var p = a + b - c
    var pa = p - a
    if pa < 0 { pa = -pa }
    var pb = p - b
    if pb < 0 { pb = -pb }
    var pc = p - c
    if pc < 0 { pc = -pc }
    if pa <= pb && pa <= pc { return a }
    if pb <= pc { return b }
    return c
}

// ---------------------------------------------------------------------------
// RFC 1950 / RFC 1951 zlib + DEFLATE inflater
// ---------------------------------------------------------------------------

type pg_bits_t = struct {
    anyptr src
    int len
    int pos
    // Up to 63 bits read ahead, the next one lowest.
    u64 buf
    int bits
}

// Reads ahead while there is something to read: 56 bits or more unless the data ends.
fn pg_bits_fill(ptr<pg_bits_t> br):void {
    for br.bits < 56 && br.pos < br.len {
        br.buf = br.buf | ((pg_byte(br.src, br.pos) as u64) << (br.bits as u64))
        br.pos += 1
        br.bits += 8
    }
}

fn pg_bits_read(ptr<pg_bits_t> br, int n):(bool, int) {
    if br.bits < n { pg_bits_fill(br) }
    if br.bits < n { return (false, 0) }
    var val = (br.buf & (((1 as u64) << (n as u64)) - (1 as u64))) as int
    br.buf = br.buf >> (n as u64)
    br.bits -= n
    return (true, val)
}

// Back to the byte after the last one that a bit was taken of.
fn pg_bits_align(ptr<pg_bits_t> br):void {
    br.pos -= br.bits / 8
    br.buf = 0 as u64
    br.bits = 0
}

// Codes of up to so many bits are looked up at once.
const PG_HUFF_FAST = 9

type pg_huff_t = struct {
    [int; 16] count
    [int; 16] first_code
    [int; 16] first_sym
    [u16; 320] syms
    // By the next PG_HUFF_FAST bits: the symbol times sixteen plus the bits of its code; 0 for longer ones and none.
    [u16; 512] fast
}

// The codes of the symbols whose lengths are given; false when they are no code.
fn pg_huff_build(ptr<pg_huff_t> h, ptr<u8> lengths, int num_syms, bool allow_incomplete):bool {
    libc.memset(h as anyptr, 0, @sizeof(pg_huff_t) as u64)
    if num_syms <= 0 || num_syms > 320 { return false }
    var i = 0
    for i < num_syms {
        var l = pg_byte(lengths as anyptr, i)
        if l > 15 { return false }
        if l > 0 { h.count[l] += 1 }
        i += 1
    }
    var left = 1
    var used = 0
    var b = 1
    for b <= 15 {
        left = (left << 1) - h.count[b]
        if left < 0 { return false }
        used += h.count[b]
        b += 1
    }
    // Complete code required unless single-symbol / empty tree.
    if left > 0 && !allow_incomplete && used > 1 { return false }
    var code = 0
    var sym_off = 0
    [int; 16] next_off = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    b = 1
    for b <= 15 {
        h.first_code[b] = code
        h.first_sym[b] = sym_off
        next_off[b] = sym_off
        code = (code + h.count[b]) << 1
        sym_off += h.count[b]
        b += 1
    }
    i = 0
    for i < num_syms {
        var l = pg_byte(lengths as anyptr, i)
        if l > 0 {
            var at = next_off[l]
            next_off[l] = at + 1
            h.syms[at] = i as u16
            if l <= PG_HUFF_FAST {
                // The first bit of a code is the lowest of those read.
                var bits = h.first_code[l] + at - h.first_sym[l]
                var turned = 0
                var k = 0
                for k < l {
                    turned = (turned << 1) | ((bits >> k) & 1)
                    k += 1
                }
                for turned < 512 {
                    h.fast[turned] = ((i << 4) | l) as u16
                    turned += 1 << l
                }
            }
        }
        i += 1
    }
    return true
}

// The next symbol, -1 for no code or when the data ends within it.
fn pg_huff_decode(ptr<pg_bits_t> br, ptr<pg_huff_t> h):int {
    if br.bits < 15 { pg_bits_fill(br) }
    var known = h.fast[(br.buf & (511 as u64)) as int] as int
    if known != 0 {
        var size = known & 15
        if size > br.bits { return -1 }
        br.buf = br.buf >> (size as u64)
        br.bits -= size
        return known >> 4
    }
    var code = 0
    var b = 1
    for b <= 15 && b <= br.bits {
        code = (code << 1) | (((br.buf >> ((b - 1) as u64)) & (1 as u64)) as int)
        var diff = code - h.first_code[b]
        if diff >= 0 && diff < h.count[b] {
            br.buf = br.buf >> (b as u64)
            br.bits -= b
            return h.syms[h.first_sym[b] + diff] as int
        }
        b += 1
    }
    return -1
}

// The most a copy writes: 258 bytes, eight at a time.
const PG_COPY_ROOM = 264

// Where the inflated bytes go: from `from` to `end` of a block, which has PG_COPY_ROOM more for a copy that starts at `end`.
// Nothing is written once `len` is past `end`.
type pg_out_t = struct {
    int at
    int from
    int len
    int end
}

fn pg_inflate_codes(ptr<pg_bits_t> br, ptr<pg_huff_t> lit_h, ptr<pg_huff_t> dist_h, ptr<pg_out_t> out):bool {
    [int; 29] len_base = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
    [int; 29] len_extra = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0]
    [int; 30] dist_base = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
    [int; 30] dist_extra = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13]
    for true {
        var sym = pg_huff_decode(br, lit_h)
        // More than the rows need.
        if out.len > out.end { return true }
        if sym < 256 {
            if sym < 0 { return false }
            *((out.at + out.len) as anyptr as ptr<u8>) = sym as u8
            out.len += 1
            continue
        }
        if sym == 256 { return true }
        if sym > 285 { return false }
        var ex = pg_bits_read(br, len_extra[sym - 257])
        if !ex[0] { return false }
        var length = len_base[sym - 257] + ex[1]
        var dsym = pg_huff_decode(br, dist_h)
        if dsym < 0 || dsym >= 30 { return false }
        var dex = pg_bits_read(br, dist_extra[dsym])
        if !dex[0] { return false }
        var dist = dist_base[dsym] + dex[1]
        if dist > out.len - out.from { return false }
        var to = out.at + out.len
        var end = to + length
        out.len += length
        if dist >= 8 {
            for to < end {
                *(to as anyptr as ptr<u64>) = *((to - dist) as anyptr as ptr<u64>)
                to += 8
            }
        } else {
            for to < end {
                *(to as anyptr as ptr<u8>) = *((to - dist) as anyptr as ptr<u8>)
                to += 1
            }
        }
    }
    return false
}

fn pg_inflate_fixed(ptr<pg_bits_t> br, ptr<pg_out_t> out):bool {
    [u8; 288] lit_lens = [8]
    libc.memset(&lit_lens[0] as anyptr, 8, 288)
    libc.memset(&lit_lens[144] as anyptr, 9, 112)
    libc.memset(&lit_lens[256] as anyptr, 7, 24)
    [u8; 32] dist_lens = [5]
    libc.memset(&dist_lens[0] as anyptr, 5, 32)
    var lit_tree = pg_huff_t{}
    var dist_tree = pg_huff_t{}
    if !pg_huff_build(&lit_tree, &lit_lens[0], 288, false) || !pg_huff_build(&dist_tree, &dist_lens[0], 32, true) { return false }
    return pg_inflate_codes(br, &lit_tree, &dist_tree, out)
}

fn pg_inflate_dynamic(ptr<pg_bits_t> br, ptr<pg_out_t> out):bool {
    var r_hlit = pg_bits_read(br, 5)
    var r_hdist = pg_bits_read(br, 5)
    var r_hclen = pg_bits_read(br, 4)
    if !r_hlit[0] || !r_hdist[0] || !r_hclen[0] { return false }
    var hlit = r_hlit[1] + 257
    var hdist = r_hdist[1] + 1
    var hclen = r_hclen[1] + 4
    if hlit > 286 || hdist > 30 { return false }
    [int; 19] order = [16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15]
    [u8; 320] all_lens = [0]
    var i = 0
    for i < hclen {
        var v = pg_bits_read(br, 3)
        if !v[0] { return false }
        all_lens[order[i]] = v[1] as u8
        i += 1
    }
    // The tree of the lengths is done with before those of the symbols and distances are made.
    var lit_tree = pg_huff_t{}
    if !pg_huff_build(&lit_tree, &all_lens[0], 19, true) { return false }
    libc.memset(&all_lens[0] as anyptr, 0, 19)
    var total = hlit + hdist
    var idx = 0
    for idx < total {
        var sym = pg_huff_decode(br, &lit_tree)
        if sym < 0 || sym > 18 { return false }
        if sym < 16 {
            all_lens[idx] = sym as u8
            idx += 1
            continue
        }
        var value = 0 as u8
        var least = 3
        var bits = 3
        if sym == 16 {
            if idx == 0 { return false }
            value = all_lens[idx - 1]
            bits = 2
        } else if sym == 18 {
            least = 11
            bits = 7
        }
        var rep = pg_bits_read(br, bits)
        if !rep[0] || idx + least + rep[1] > total { return false }
        libc.memset(&all_lens[idx] as anyptr, value as i32, (least + rep[1]) as u64)
        idx += least + rep[1]
    }
    if all_lens[256] == 0 { return false }
    var dist_tree = pg_huff_t{}
    if !pg_huff_build(&lit_tree, &all_lens[0], hlit, false) || !pg_huff_build(&dist_tree, &all_lens[hlit], hdist, true) { return false }
    return pg_inflate_codes(br, &lit_tree, &dist_tree, out)
}

// Inflates zlib data; false when it is damaged. It stops when there is more than the rows need, as there may be gigabytes
// of it. Some images in use have a little more, and libpng takes them too. The checksum, which is that of all the data, is
// not looked at then.
fn pg_inflate(anyptr src, int len, ptr<pg_out_t> out):bool {
    if len < 6 { return false }
    var cmf = pg_byte(src, 0)
    var flg = pg_byte(src, 1)
    if (cmf & 15) != 8 || (cmf >> 4) > 7 || ((cmf << 8) | flg) % 31 != 0 || (flg & 32) != 0 { return false }
    var br = pg_bits_t{src: src, len: len - 4, pos: 2}
    var last = false
    for !last && out.len <= out.end {
        var r_final = pg_bits_read(&br, 1)
        var r_btype = pg_bits_read(&br, 2)
        if !r_final[0] || !r_btype[0] { return false }
        last = r_final[1] != 0
        if r_btype[1] == 0 {
            pg_bits_align(&br)
            if br.pos + 4 > br.len { return false }
            var n = pg_byte(src, br.pos) | (pg_byte(src, br.pos + 1) << 8)
            var nn = pg_byte(src, br.pos + 2) | (pg_byte(src, br.pos + 3) << 8)
            br.pos += 4
            if (n ^ nn) != 65535 || br.pos + n > br.len { return false }
            // One byte past the rows says that there are more.
            if n > out.end + 1 - out.len { n = out.end + 1 - out.len }
            libc.memcpy((out.at + out.len) as anyptr, (src as int + br.pos) as anyptr, n as u64)
            out.len += n
            br.pos += n
        } else if r_btype[1] == 1 {
            if !pg_inflate_fixed(&br, out) { return false }
        } else if r_btype[1] != 2 || !pg_inflate_dynamic(&br, out) {
            return false
        }
    }
    if out.len > out.end { return true }
    pg_bits_align(&br)
    if br.pos + 4 > len { return false }
    return png_adler32((out.at + out.from) as anyptr, out.len - out.from) == pg_u32be(src, len, br.pos) as u32
}

// ---------------------------------------------------------------------------
// png.rs decode: chunks, Header, passes, unfilter and Header::pixel
// ---------------------------------------------------------------------------

// The errors of png.rs decode.
pub const PNG_NOT_PNG = 'not a PNG image'
pub const PNG_DAMAGED = 'the image data is damaged'
pub const PNG_TOO_LARGE = 'the image is too large'

fn png_failed(string error):png_decode_result_t {
    return png_decode_result_t{rgba: vec<u8>.alloc(&ac.heap, 0, 0), error: error}
}

// Header: IHDR's size, bit depth, color type and interlacing.
type pg_header_t = struct {
    int width
    int height
    int depth
    int color
    bool interlaced
}

// Header::read: None (false) for data too short, an invalid depth for the color type, or no pixels.
fn pg_header_read(anyptr data, int len, ptr<pg_header_t> out):bool {
    if len < 13 { return false }
    var h = pg_header_t{
        width: pg_u32be(data, len, 0),
        height: pg_u32be(data, len, 4),
        depth: pg_byte(data, 8),
        color: pg_byte(data, 9),
        interlaced: pg_byte(data, 12) == 1,
    }
    if !pg_valid_header(h.color, h.depth) || h.width <= 0 || h.height <= 0 { return false }
    *out = h
    return true
}

fn pg_valid_header(int ctype, int depth):bool {
    if ctype == 0 { return depth == 1 || depth == 2 || depth == 4 || depth == 8 || depth == 16 }
    if ctype == 3 { return depth == 1 || depth == 2 || depth == 4 || depth == 8 }
    if ctype == 2 || ctype == 4 || ctype == 6 { return depth == 8 || depth == 16 }
    return false
}

fn pg_channels(int ctype):int {
    if ctype == 2 { return 3 }
    if ctype == 4 { return 2 }
    if ctype == 6 { return 4 }
    return 1
}

// Header::pixel's sample: the 16-bit value or the bits of sample `index` of `line`; false past its end.
fn pg_sample(ptr<u8> line, int stride, int depth, int index, ptr<int> out):bool {
    if depth == 16 {
        var at = index * 2
        if at + 1 >= stride { return false }
        *out = (pg_byte(line as anyptr, at) << 8) | pg_byte(line as anyptr, at + 1)
        return true
    }
    var bit = index * depth
    if bit / 8 >= stride { return false }
    var b = pg_byte(line as anyptr, bit / 8)
    *out = (b >> (8 - depth - bit % 8)) & ((1 << depth) - 1)
    return true
}

// Header::pixel's to_8: the high byte of 16 bits, or bits scaled to 8.
fn pg_to_8(int depth, int value):u8 {
    if depth == 16 { return (value >> 8) as u8 }
    return ((value * 255) / ((1 << depth) - 1)) as u8
}

// Header::pixel's keyed: tRNS gives one transparent color for gray and RGB images, in their bit depth.
fn pg_keyed(anyptr alpha, int alpha_len, ptr<int> values, int count):bool {
    if alpha_len != count * 2 { return false }
    var i = 0
    for i < count {
        var key = (pg_byte(alpha, i * 2) << 8) | pg_byte(alpha, i * 2 + 1)
        if key != *((values as anyptr as int + i * @sizeof(int)) as anyptr as ptr<int>) { return false }
        i += 1
    }
    return true
}

// Header::pixel: pixel `column` of the unfiltered `line` as straight 8-bit RGBA at `out`; false when
// the line or the palette is too short.
fn pg_pixel(ptr<pg_header_t> h, ptr<u8> line, int stride, int column, anyptr palette, int palette_len, anyptr alpha, int alpha_len, ptr<u8> out):bool {
    var depth = h.depth
    var first = column * pg_channels(h.color)
    [int; 4] v = [0, 0, 0, 0]
    [u8; 4] px = [0, 0, 0, 255]
    if h.color == 0 {
        if !pg_sample(line, stride, depth, first, &v[0]) { return false }
        var g = pg_to_8(depth, v[0])
        px[0] = g
        px[1] = g
        px[2] = g
        if pg_keyed(alpha, alpha_len, &v[0], 1) { px[3] = 0 }
    } else if h.color == 2 {
        if !pg_sample(line, stride, depth, first, &v[0]) { return false }
        if !pg_sample(line, stride, depth, first + 1, &v[1]) { return false }
        if !pg_sample(line, stride, depth, first + 2, &v[2]) { return false }
        px[0] = pg_to_8(depth, v[0])
        px[1] = pg_to_8(depth, v[1])
        px[2] = pg_to_8(depth, v[2])
        if pg_keyed(alpha, alpha_len, &v[0], 3) { px[3] = 0 }
    } else if h.color == 3 {
        if !pg_sample(line, stride, depth, first, &v[0]) { return false }
        var index = v[0]
        if index * 3 + 3 > palette_len { return false }
        px[0] = pg_byte(palette, index * 3) as u8
        px[1] = pg_byte(palette, index * 3 + 1) as u8
        px[2] = pg_byte(palette, index * 3 + 2) as u8
        if index < alpha_len { px[3] = pg_byte(alpha, index) as u8 }
    } else if h.color == 4 {
        if !pg_sample(line, stride, depth, first, &v[0]) { return false }
        if !pg_sample(line, stride, depth, first + 1, &v[1]) { return false }
        var g2 = pg_to_8(depth, v[0])
        px[0] = g2
        px[1] = g2
        px[2] = g2
        px[3] = pg_to_8(depth, v[1])
    } else {
        var c = 0
        for c < 4 {
            if !pg_sample(line, stride, depth, first + c, &v[c]) { return false }
            c += 1
        }
        c = 0
        for c < 4 {
            px[c] = pg_to_8(depth, v[c])
            c += 1
        }
    }
    libc.memcpy(out as anyptr, &px[0] as anyptr, 4)
    return true
}

// Header::copies: an 8-bit RGBA row, or an 8-bit RGB one without a transparent color, written to the
// image row at `rgba` whole.
fn pg_copies(ptr<pg_header_t> h, ptr<u8> line, int width, bool keyed, ptr<u8> rgba):bool {
    if h.color == 6 && h.depth == 8 {
        libc.memmove(rgba as anyptr, line as anyptr, (width * 4) as u64)
        return true
    }
    if h.color == 2 && h.depth == 8 && !keyed {
        png_rgb_to_rgba(line, rgba, width)
        return true
    }
    return false
}

fn png_rgb_to_rgba(ptr<u8> line, ptr<u8> rgba, int width) {
    var src = line as anyptr as int
    var dst = rgba as anyptr as int
    var end = dst + width * 4
    for dst < end {
        *(dst as anyptr as ptr<u8>) = *(src as anyptr as ptr<u8>)
        *((dst + 1) as anyptr as ptr<u8>) = *((src + 1) as anyptr as ptr<u8>)
        *((dst + 2) as anyptr as ptr<u8>) = *((src + 2) as anyptr as ptr<u8>)
        *((dst + 3) as anyptr as ptr<u8>) = 255
        src += 3
        dst += 4
    }
}

// unfilter: undoes filter `kind` of `line` with `above`, the unfiltered line before; false for an
// unknown filter. `step` is the bytes of a pixel.
fn pg_unfilter(int kind, ptr<u8> line, ptr<u8> above, int len, int step):bool {
    if kind > 4 { return false }
    if kind == 0 { return true }
    var l = line as anyptr as int
    var u = above as anyptr as int
    var end = l + len
    var first = l + step
    if first > end { first = end }
    if kind == 1 {
        l = first
        for l < end {
            *(l as anyptr as ptr<u8>) = ((pg_byte(l as anyptr, 0) + pg_byte(l as anyptr, -step)) & 255) as u8
            l += 1
        }
        return true
    }
    if kind == 2 {
        // Eight sums at once, whose carries stay in their bytes.
        var low = 0x7f7f7f7f7f7f7f7f as u64
        for l + 8 <= end {
            var a = *(l as anyptr as ptr<u64>)
            var b = *(u as anyptr as ptr<u64>)
            *(l as anyptr as ptr<u64>) = ((a & low) + (b & low)) ^ ((a ^ b) & ~low)
            l += 8
            u += 8
        }
        for l < end {
            *(l as anyptr as ptr<u8>) = ((pg_byte(l as anyptr, 0) + pg_byte(u as anyptr, 0)) & 255) as u8
            l += 1
            u += 1
        }
        return true
    }
    // Nothing is to the left of the first pixel: Average takes half of what is above, Paeth all.
    for l < first {
        var up = pg_byte(u as anyptr, 0)
        if kind == 3 { up = up / 2 }
        *(l as anyptr as ptr<u8>) = ((pg_byte(l as anyptr, 0) + up) & 255) as u8
        l += 1
        u += 1
    }
    for l < end {
        var predict = pg_byte(l as anyptr, -step)
        if kind == 3 {
            predict = (predict + pg_byte(u as anyptr, 0)) / 2
        } else {
            predict = pg_paeth(predict, pg_byte(u as anyptr, 0), pg_byte(u as anyptr, -step))
        }
        *(l as anyptr as ptr<u8>) = ((pg_byte(l as anyptr, 0) + predict) & 255) as u8
        l += 1
        u += 1
    }
    return true
}

// Pass::size's count: length.saturating_sub(start).div_ceil(step).
fn png_pass_count(int length, int start, int step):int {
    if length <= start { return 0 }
    return (length - start + step - 1) / step
}

// The bytes of the rows of `columns` pixels of `bits` each, with the filter before each.
fn png_pass_bytes(int columns, int rows, int bits):int {
    if columns == 0 { return 0 }
    return ((columns * bits + 7) / 8 + 1) * rows
}

// ADAM7, or the whole image in one pass: where each pass starts and its step, in x and y.
type png_pass_t = struct {
    int x0
    int y0
    int dx
    int dy
}

fn png_pass(bool interlaced, int pass):png_pass_t {
    if !interlaced { return png_pass_t{dx: 1, dy: 1} }
    [int; 7] x0 = [0, 4, 0, 2, 0, 1, 0]
    [int; 7] y0 = [0, 0, 4, 0, 2, 0, 1]
    [int; 7] dx = [8, 8, 4, 4, 2, 2, 1]
    [int; 7] dy = [8, 8, 8, 4, 4, 2, 2]
    return png_pass_t{x0: x0[pass], y0: y0[pass], dx: dx[pass], dy: dy[pass]}
}

// png.rs decode: a PNG of any color type and bit depth, interlaced or not, to its size and straight
// 8-bit RGBA, of at most `max_pixels` pixels. Otherwise `ok` is false and `error` says why.
pub fn png_decode(anyptr data, int len, int max_pixels):png_decode_result_t {
    [u8; 8] sig = [137, 80, 78, 71, 13, 10, 26, 10]
    if len < 8 || libc.memcmp(data, &sig[0] as anyptr, 8) != 0 { return png_failed(PNG_NOT_PNG) }
    var header = pg_header_t{}
    var has_header = false
    var palette = null as anyptr
    var palette_len = 0
    var alpha = null as anyptr
    var alpha_len = 0
    // The compressed data: that of the image when it is all in one chunk, else a copy of the chunks.
    var src = null as anyptr
    var src_len = 0
    var joined = null as anyptr
    // chunks: after the signature, up to the end chunk or the first one cut short.
    var at = 8
    var ended = false
    for at + 8 <= len {
        var length = pg_u32be(data, len, at)
        var end = at + 12 + length
        if end > len || ended { break }
        var body = (data as int + at + 8) as anyptr
        if pg_kind(data, at + 4, 'IHDR') {
            if !pg_header_read(body, length, &header) {
                libc.free(joined)
                return png_failed(PNG_DAMAGED)
            }
            has_header = true
        } else if pg_kind(data, at + 4, 'PLTE') {
            palette = body
            palette_len = length
        } else if pg_kind(data, at + 4, 'tRNS') {
            alpha = body
            alpha_len = length
        } else if pg_kind(data, at + 4, 'IDAT') {
            if src_len == 0 {
                src = body
            } else {
                if joined == null {
                    joined = libc.malloc(len as u64)
                    libc.memcpy(joined, src, src_len as u64)
                    src = joined
                }
                libc.memcpy((joined as int + src_len) as anyptr, body, length as u64)
            }
            src_len += length
        }
        ended = pg_kind(data, at + 4, 'IEND')
        at = end
    }
    if !has_header {
        libc.free(joined)
        return png_failed(PNG_DAMAGED)
    }
    var width = header.width
    var height = header.height
    // width * height may be more than 63 bits hold: both are up to 2^32 - 1.
    if width > max_pixels / height {
        libc.free(joined)
        return png_failed(PNG_TOO_LARGE)
    }
    var bits = pg_channels(header.color) * header.depth
    var passes = 1
    if header.interlaced { passes = 7 }
    var rows_len = 0
    var pass = 0
    for pass < passes {
        var a = png_pass(header.interlaced, pass)
        rows_len += png_pass_bytes(png_pass_count(width, a.x0, a.dx), png_pass_count(height, a.y0, a.dy), bits)
        pass += 1
    }
    // Deflate makes at most 1032 bytes of one: rows that the data cannot fill get no memory.
    if rows_len > src_len * 1032 {
        libc.free(joined)
        return png_failed(PNG_DAMAGED)
    }
    // One block holds the rows and then the image: the rows are inflated to its end, and what a row becomes ends before
    // the next one starts. Those of an interlaced image become pixels all over it, so they have a block of their own.
    var size = width * height * 4
    var out = pg_out_t{end: rows_len}
    if !header.interlaced && size > rows_len {
        out.from = size - rows_len
        out.end = size
    }
    out.len = out.from
    var cap = out.end + PG_COPY_ROOM
    out.at = libc.malloc(cap as u64) as int
    if out.at == 0 {
        libc.free(joined)
        return png_failed(PNG_TOO_LARGE)
    }
    var ok = pg_inflate(src, src_len, &out)
    libc.free(joined)
    ok = ok && out.len >= out.end
    var image = out.at
    if header.interlaced && ok { image = libc.calloc(1, size as u64) as int }
    var above = libc.calloc(1, ((width * bits + 7) / 8) as u64)
    var rest = out.at + out.from
    pass = 0
    for ok && pass < passes {
        var a = png_pass(header.interlaced, pass)
        pass += 1
        var columns = png_pass_count(width, a.x0, a.dx)
        var rows = png_pass_count(height, a.y0, a.dy)
        if columns == 0 || rows == 0 { continue }
        var stride = (columns * bits + 7) / 8
        var row = 0
        var before = above
        for ok && row < rows {
            var line = rest + row * (stride + 1)
            ok = pg_unfilter(pg_byte(line as anyptr, 0), (line + 1) as anyptr as ptr<u8>, before as ptr<u8>, stride, (bits + 7) / 8)
            before = (line + 1) as anyptr
            row += 1
        }
        row = 0
        for ok && row < rows {
            var line = (rest + row * (stride + 1) + 1) as anyptr as ptr<u8>
            var to = image + (a.y0 + row * a.dy) * width * 4
            if header.interlaced || !pg_copies(&header, line, width, alpha_len > 0, to as anyptr as ptr<u8>) {
                var column = 0
                for ok && column < columns {
                    ok = pg_pixel(&header, line, stride, column, palette, palette_len, alpha, alpha_len, (to + (a.x0 + column * a.dx) * 4) as anyptr as ptr<u8>)
                    column += 1
                }
            }
            row += 1
        }
        rest += (stride + 1) * rows
    }
    libc.free(above)
    if header.interlaced || !ok { libc.free(out.at as anyptr) }
    if !ok {
        if image != out.at { libc.free(image as anyptr) }
        return png_failed(PNG_DAMAGED)
    }
    // Rows of sixteen bits a sample were twice as long.
    var held = size
    if !header.interlaced { held = cap }
    if held > size + size / 8 + 4096 {
        image = libc.realloc(image as anyptr, size as u64) as int
        held = size
    }
    var rgba = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var v = &rgba as anyptr as ptr<vec_t>
    v.data = image as anyptr
    v.length = size
    v.capacity = held
    return png_decode_result_t{ok: true, width: width as u32, height: height as u32, rgba: rgba}
}
