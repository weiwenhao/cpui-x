mod render

import allocator as ac
import libc

// Port of image-webp 0.2.5 src/lossless/decoder (mod.rs, huffman.rs, reverse_transform.rs): the VP8L
// decoder of lossless WebP and of compressed alpha.
//
// Pixels are RGBA bytes, as Rust keeps them. The bit reader works on the chunk in place and fills as
// BitReader::fill does from a Cursor (eight bytes at once while eight are left, then one at a time), so
// the bits it holds past `nbits`, which a Huffman peek can see, are the same.

pub type wp_bits_t = struct {
    anyptr data
    int len
    int pos
    u64 buffer
    int nbits
}

fn wp_bits_t.fill(*self) {
    if self.len - self.pos >= 8 {
        var look = *((self.data as int + self.pos) as anyptr as ptr<u64>)
        self.pos += (63 - self.nbits) / 8
        self.buffer = self.buffer | (look << (self.nbits as u64))
        self.nbits = self.nbits | 56
        return
    }
    for self.pos < self.len && self.nbits < 56 {
        var b = *((self.data as int + self.pos) as anyptr as ptr<u8>) as u64
        self.buffer = self.buffer | (b << (self.nbits as u64))
        self.nbits += 8
        self.pos += 1
    }
}

// read_bits: the value, or -1 (a BitStreamError) when the data ran out.
fn wp_bits_t.read(*self, int num):int {
    if self.nbits < num {
        self.fill()
    }
    if self.nbits < num {
        return -1
    }
    var v = (self.buffer & ((1 as u64 << (num as u64)) - 1)) as int
    self.buffer = self.buffer >> (num as u64)
    self.nbits -= num
    return v
}

// A HuffmanTree: a single symbol, or a primary table of `mask + 1` entries at `primary` in the pool of its
// group and a secondary table at `secondary`.
type wp_htree_t = struct {
    int single
    int mask
    int primary
    int secondary
}

// The state of one decode_image_stream, the Huffman groups and the colour cache of one image.
type wp_huff_info_t = struct {
    int xsize
    int bits
    int mask
    vec<u16> image
    vec<wp_htree_t> trees
    vec<u16> pool
    int cache_bits
    vec<u32> cache
}

fn wp_huff_info_t.deinit(*self) {
    self.image.deinit()
    self.trees.deinit()
    self.pool.deinit()
    self.cache.deinit()
}

pub type wp_ll_t = struct {
    wp_bits_t br
    int err
    u32 err_arg
    int width
    int height
    // transforms[type]: present, size_bits, data (and table size for colour indexing)
    [bool; 4] has
    [int; 4] size_bits
    [int; 4] table_size
    [vec<u8>; 4] data
    [int; 4] order
    int order_len
    // build_implicit's scratch: sorted symbols and the secondary table being built
    vec<u16> sorted
    vec<u16> second
    vec<u16> lengths
}

fn wp_ll_t.fail(*self, int err, u32 arg):bool {
    self.err = err
    self.err_arg = arg
    return false
}

fn wp_ll_t.bits(*self, int num):int {
    var v = self.br.read(num)
    if v < 0 {
        self.fail(WP_ERR_BITSTREAM, 0)
    }
    return v
}

// LosslessDecoder::decode_frame of the `len` bytes at `data` into `buf`, `width` * `height` RGBA pixels.
pub fn wp_lossless_decode(anyptr data, int len, int width, int height, bool implicit, anyptr buf, ptr<int> err, ptr<u32> err_arg):bool {
    var d = libc.malloc(@sizeof(wp_ll_t) as u64) as ptr<wp_ll_t>
    libc.memset(d as anyptr, 0, @sizeof(wp_ll_t) as u64)
    d.br = wp_bits_t{data: data, len: len}
    d.sorted = vec<u16>.alloc(&ac.heap, 0, 0)
    d.second = vec<u16>.alloc(&ac.heap, 0, 0)
    d.lengths = vec<u16>.alloc(&ac.heap, 0, 0)
    var ok = d.decode_frame(width, height, implicit, buf)
    *err = d.err
    *err_arg = d.err_arg
    var i = 0
    for i < 4 {
        if d.has[i] && i != 2 {
            d.data[i].deinit()
        }
        i += 1
    }
    d.sorted.deinit()
    d.second.deinit()
    d.lengths.deinit()
    libc.free(d as anyptr)
    return ok
}

fn wp_ll_t.decode_frame(*self, int width, int height, bool implicit, anyptr buf):bool {
    if implicit {
        // width as u16
        self.width = width & 0xffff
        self.height = height & 0xffff
    } else {
        var signature = self.bits(8)
        if signature < 0 {
            return false
        }
        if signature != 0x2f {
            return self.fail(WP_ERR_LOSSLESS_SIGNATURE, signature as u32)
        }
        var w = self.bits(14)
        if w < 0 {
            return false
        }
        var h = self.bits(14)
        if h < 0 {
            return false
        }
        self.width = w + 1
        self.height = h + 1
        if self.width != width || self.height != height {
            return self.fail(WP_ERR_SIZES, 0)
        }
        if self.bits(1) < 0 {
            return false
        }
        var version = self.bits(3)
        if version < 0 {
            return false
        }
        if version != 0 {
            return self.fail(WP_ERR_VERSION, version as u32)
        }
    }
    var tw = self.read_transforms()
    if tw < 0 {
        return false
    }
    if !self.decode_image_stream(tw, self.height, true, buf) {
        return false
    }
    var image_size = tw * self.height * 4
    var w = tw
    var k = self.order_len - 1
    for k >= 0 {
        var t = self.order[k]
        if t == 0 {
            wp_predictor_transform(buf, w, self.height, self.size_bits[0], &self.data[0][0] as anyptr)
        } else if t == 1 {
            wp_color_transform(buf, image_size, w, self.size_bits[1], &self.data[1][0] as anyptr)
        } else if t == 2 {
            wp_subtract_green(buf, image_size)
        } else {
            w = self.width
            image_size = w * self.height * 4
            wp_color_indexing(buf, w, self.height, self.table_size[3], &self.data[3][0] as anyptr)
        }
        k -= 1
    }
    return true
}

fn wp_subsample(int size, int bits):int {
    return (size + (1 << bits) - 1) >> bits
}

// read_transforms: the width of the transformed image, or -1.
fn wp_ll_t.read_transforms(*self):int {
    var xsize = self.width
    for true {
        var more = self.bits(1)
        if more < 0 {
            return -1
        }
        if more != 1 {
            break
        }
        var t = self.bits(2)
        if t < 0 {
            return -1
        }
        if self.has[t] {
            self.fail(WP_ERR_TRANSFORM, 0)
            return -1
        }
        self.order[self.order_len] = t
        self.order_len += 1
        if t == 0 || t == 1 {
            var b = self.bits(3)
            if b < 0 {
                return -1
            }
            var size_bits = b + 2
            var bw = wp_subsample(xsize, size_bits)
            var bh = wp_subsample(self.height, size_bits)
            var data = vec<u8>.alloc(&ac.heap, 0, bw * bh * 4)
            if !self.decode_image_stream(bw, bh, false, &data[0] as anyptr) {
                data.deinit()
                return -1
            }
            self.size_bits[t] = size_bits
            self.data[t] = data
        } else if t == 3 {
            var n = self.bits(8)
            if n < 0 {
                return -1
            }
            var table_size = n + 1
            var cmap = vec<u8>.alloc(&ac.heap, 0, table_size * 4)
            if !self.decode_image_stream(table_size, 1, false, &cmap[0] as anyptr) {
                cmap.deinit()
                return -1
            }
            var bits = 0
            if table_size <= 2 {
                bits = 3
            } else if table_size <= 4 {
                bits = 2
            } else if table_size <= 16 {
                bits = 1
            }
            xsize = wp_subsample(xsize, bits)
            // adjust_color_map
            var i = 4
            var m = &cmap[0] as anyptr as int
            for i < table_size * 4 {
                wp_setb(m, i, wp_b(m, i) + wp_b(m, i - 4))
                i += 1
            }
            self.table_size[3] = table_size
            self.data[3] = cmap
        }
        self.has[t] = true
    }
    return xsize
}

fn wp_ll_t.decode_image_stream(*self, int xsize, int ysize, bool argb, anyptr data):bool {
    var info = wp_huff_info_t{}
    info.image = vec<u16>.alloc(&ac.heap, 0, 0)
    info.trees = vec<wp_htree_t>.alloc(&ac.heap, wp_htree_t{}, 0)
    info.pool = vec<u16>.alloc(&ac.heap, 0, 0)
    info.cache = vec<u32>.alloc(&ac.heap, 0, 0)
    var ok = self.decode_stream(xsize, ysize, argb, data, &info)
    info.deinit()
    return ok
}

fn wp_ll_t.decode_stream(*self, int xsize, int ysize, bool argb, anyptr data, ptr<wp_huff_info_t> info):bool {
    // read_color_cache
    var has_cache = self.bits(1)
    if has_cache < 0 {
        return false
    }
    if has_cache == 1 {
        var cache_bits = self.bits(4)
        if cache_bits < 0 {
            return false
        }
        if cache_bits < 1 || cache_bits > 11 {
            return self.fail(WP_ERR_CACHE_BITS, cache_bits as u32)
        }
        info.cache_bits = cache_bits
        info.cache.deinit()
        info.cache = vec<u32>.alloc(&ac.heap, 0, 1 << cache_bits)
    }
    if !self.read_huffman_codes(argb, xsize, ysize, info) {
        return false
    }
    return self.decode_image_data(xsize, ysize, info, data)
}

[int; 5] g_wp_alphabet = [280, 256, 256, 256, 40]

fn wp_ll_t.read_huffman_codes(*self, bool meta, int xsize, int ysize, ptr<wp_huff_info_t> info):bool {
    var groups = 1
    info.bits = 0
    info.xsize = 1
    if meta {
        var m = self.bits(1)
        if m < 0 {
            return false
        }
        if m == 1 {
            var b = self.bits(3)
            if b < 0 {
                return false
            }
            info.bits = b + 2
            var hx = wp_subsample(xsize, info.bits)
            var hy = wp_subsample(ysize, info.bits)
            info.xsize = hx
            var data = vec<u8>.alloc(&ac.heap, 0, hx * hy * 4)
            if !self.decode_image_stream(hx, hy, false, &data[0] as anyptr) {
                data.deinit()
                return false
            }
            info.image.deinit()
            info.image = vec<u16>.alloc(&ac.heap, 0, hx * hy)
            var i = 0
            for i < hx * hy {
                var code = ((data[i * 4] as int) << 8) | (data[i * 4 + 1] as int)
                if code >= groups {
                    groups = code + 1
                }
                info.image[i] = code as u16
                i += 1
            }
            data.deinit()
        }
    }
    var g = 0
    for g < groups {
        var j = 0
        for j < 5 {
            var alphabet = g_wp_alphabet[j]
            if j == 0 && info.cache_bits > 0 {
                alphabet += 1 << info.cache_bits
            }
            if !self.read_huffman_code(alphabet, info) {
                return false
            }
            j += 1
        }
        g += 1
    }
    info.mask = 0xffff
    if info.bits != 0 {
        info.mask = (1 << info.bits) - 1
    }
    return true
}

fn wp_ll_t.read_huffman_code(*self, int alphabet, ptr<wp_huff_info_t> info):bool {
    var simple = self.bits(1)
    if simple < 0 {
        return false
    }
    if simple == 1 {
        var n = self.bits(1)
        if n < 0 {
            return false
        }
        var first8 = self.bits(1)
        if first8 < 0 {
            return false
        }
        var zero = self.bits(1 + 7 * first8)
        if zero < 0 {
            return false
        }
        if zero >= alphabet {
            return self.fail(WP_ERR_BITSTREAM, 0)
        }
        if n == 0 {
            info.trees.push(wp_htree_t{single: zero})
            return true
        }
        var one = self.bits(8)
        if one < 0 {
            return false
        }
        if one >= alphabet {
            return self.fail(WP_ERR_BITSTREAM, 0)
        }
        var at = info.pool.len()
        info.pool.push(((1 << 12) | zero) as u16)
        info.pool.push(((1 << 12) | one) as u16)
        info.trees.push(wp_htree_t{single: -1, mask: 1, primary: at, secondary: at + 2})
        return true
    }
    [u16; 19] cl = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var nb = self.bits(4)
    if nb < 0 {
        return false
    }
    var num = 4 + nb
    var i = 0
    for i < num {
        var v = self.bits(3)
        if v < 0 {
            return false
        }
        cl[g_wp_cl_order[i] as int] = v as u16
        i += 1
    }
    // read_huffman_code_lengths, with the code length code in a pool of its own
    var clinfo = wp_huff_info_t{}
    clinfo.pool = vec<u16>.alloc(&ac.heap, 0, 0)
    var ok = self.read_code_lengths(&cl[0] as anyptr, alphabet, &clinfo)
    clinfo.pool.deinit()
    if !ok {
        return false
    }
    var tree = self.build(&self.lengths[0] as anyptr, alphabet, info)
    if tree.single == -2 {
        return false
    }
    info.trees.push(tree)
    return true
}

[u8; 19] g_wp_cl_order = [17, 18, 0, 1, 2, 3, 4, 5, 16, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]

// read_huffman_code_lengths into self.lengths, `num_symbols` of them.
fn wp_ll_t.read_code_lengths(*self, anyptr cl, int num_symbols, ptr<wp_huff_info_t> clinfo):bool {
    var table = self.build(cl, 19, clinfo)
    if table.single == -2 {
        return false
    }
    var max_symbol = num_symbols
    var has_max = self.bits(1)
    if has_max < 0 {
        return false
    }
    if has_max == 1 {
        var lb = self.bits(3)
        if lb < 0 {
            return false
        }
        var length_nbits = 2 + 2 * lb
        var max_minus_two = self.bits(length_nbits)
        if max_minus_two < 0 {
            return false
        }
        if max_minus_two > num_symbols - 2 {
            return self.fail(WP_ERR_BITSTREAM, 0)
        }
        max_symbol = 2 + max_minus_two
    }
    self.lengths.deinit()
    self.lengths = vec<u16>.alloc(&ac.heap, 0, num_symbols)
    var lengths = &self.lengths[0] as anyptr as int
    var prev = 8
    var symbol = 0
    var pool = 0 as anyptr
    if clinfo.pool.len() > 0 {
        pool = &clinfo.pool[0] as anyptr
    }
    for symbol < num_symbols {
        if max_symbol == 0 {
            break
        }
        max_symbol -= 1
        self.br.fill()
        var code_len = wp_read_symbol(&self.br, table, pool)
        if code_len < 0 {
            return self.fail(WP_ERR_BITSTREAM, 0)
        }
        if code_len < 16 {
            *((lengths + symbol * 2) as anyptr as ptr<u16>) = code_len as u16
            symbol += 1
            if code_len != 0 {
                prev = code_len
            }
        } else {
            var slot = code_len - 16
            var extra_bits = 2
            var offset = 3
            if slot == 1 {
                extra_bits = 3
            } else if slot == 2 {
                extra_bits = 7
                offset = 11
            } else if slot != 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var r = self.bits(extra_bits)
            if r < 0 {
                return false
            }
            var repeat = r + offset
            if symbol + repeat > num_symbols {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var length = 0
            if code_len == 16 {
                length = prev
            }
            for repeat > 0 {
                repeat -= 1
                *((lengths + symbol * 2) as anyptr as ptr<u16>) = length as u16
                symbol += 1
            }
        }
    }
    return true
}

// HuffmanTree::read_symbol on the tables in `pool`: the symbol, or -1 when there were too few bits.
fn wp_read_symbol(ptr<wp_bits_t> br, wp_htree_t t, anyptr pool):int {
    if t.single >= 0 {
        return t.single
    }
    var v = (br.buffer & 0xffff) as int
    var entry = *((pool as int + (t.primary + (v & t.mask)) * 2) as anyptr as ptr<u16>) as int
    var length = entry >> 12
    if length <= 10 {
        if br.nbits < length {
            return -1
        }
        br.buffer = br.buffer >> (length as u64)
        br.nbits -= length
        return entry & 0xfff
    }
    var mask = (1 << (length - 10)) - 1
    var index = (entry & 0xfff) + ((v >> 10) & mask)
    var second = *((pool as int + (t.secondary + index) * 2) as anyptr as ptr<u16>) as int
    var n = second & 0xf
    if br.nbits < n {
        return -1
    }
    br.buffer = br.buffer >> (n as u64)
    br.nbits -= n
    return second >> 4
}

// HuffmanTree::build_implicit of the `count` code lengths at `lengths`, its tables added to `pool`. A tree
// with `single` -2 is an error, set in self.
fn wp_ll_t.build(*self, anyptr lengths, int count, ptr<wp_huff_info_t> info):wp_htree_t {
    [int; 16] histogram = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var num_symbols = 0
    var root = 0
    var i = 0
    for i < count {
        var length = *((lengths as int + i * 2) as anyptr as ptr<u16>) as int
        histogram[length] += 1
        if length != 0 {
            if num_symbols == 0 {
                root = i
            }
            num_symbols += 1
        }
        i += 1
    }
    if num_symbols == 0 {
        self.fail(WP_ERR_HUFFMAN, 0)
        return wp_htree_t{single: -2}
    }
    if num_symbols == 1 {
        return wp_htree_t{single: root}
    }
    var max_length = 15
    for max_length > 1 && histogram[max_length] == 0 {
        max_length -= 1
    }
    [int; 16] offsets = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var used = 0
    offsets[1] = histogram[0]
    i = 1
    for i < max_length {
        offsets[i + 1] = offsets[i] + histogram[i]
        used = (used << 1) + histogram[i]
        i += 1
    }
    used = (used << 1) + histogram[max_length]
    if used != (1 << max_length) {
        self.fail(WP_ERR_HUFFMAN, 0)
        return wp_htree_t{single: -2}
    }
    var table_bits = max_length
    if table_bits > 10 {
        table_bits = 10
    }
    var table_size = 1 << table_bits
    var primary_at = info.pool.len()
    i = 0
    for i < table_size {
        info.pool.push(0)
        i += 1
    }
    var primary = &info.pool[primary_at] as anyptr as int
    if self.sorted.len() < count {
        self.sorted.deinit()
        self.sorted = vec<u16>.alloc(&ac.heap, 0, count)
    }
    var sorted = &self.sorted[0] as anyptr as int
    i = 0
    for i < count {
        var length = *((lengths as int + i * 2) as anyptr as ptr<u16>) as int
        *((sorted + offsets[length] * 2) as anyptr as ptr<u16>) = i as u16
        offsets[length] += 1
        i += 1
    }
    var codeword = 0
    var next = histogram[0]
    var length = 1
    for length <= table_bits {
        var end = 1 << length
        var k = 0
        for k < histogram[length] {
            var symbol = *((sorted + next * 2) as anyptr as ptr<u16>) as int
            next += 1
            *((primary + codeword * 2) as anyptr as ptr<u16>) = ((length << 12) | symbol) as u16
            codeword = wp_next_codeword(codeword, end)
            k += 1
        }
        if length < table_bits {
            libc.memmove((primary + end * 2) as anyptr, primary as anyptr, (end * 2) as u64)
        }
        length += 1
    }
    var second_len = 0
    if max_length > table_bits {
        var primary_mask = table_size - 1
        var sub_start = 0
        var sub_prefix = -1
        length = table_bits + 1
        for length <= max_length {
            var sub_size = 1 << (length - table_bits)
            var k = 0
            for k < histogram[length] {
                if (codeword & primary_mask) != sub_prefix {
                    sub_prefix = codeword & primary_mask
                    sub_start = second_len
                    *((primary + sub_prefix * 2) as anyptr as ptr<u16>) = ((length << 12) | sub_start) as u16
                    second_len = self.second_resize(second_len, sub_start + sub_size)
                }
                var symbol = *((sorted + next * 2) as anyptr as ptr<u16>) as int
                next += 1
                self.second[sub_start + (codeword >> table_bits)] = ((symbol << 4) | length) as u16
                codeword = wp_next_codeword(codeword, 1 << length)
                k += 1
            }
            if length < max_length && (codeword & primary_mask) == sub_prefix {
                // extend_from_within(sub_start..)
                var n = second_len - sub_start
                second_len = self.second_resize(second_len, second_len + n)
                var s = &self.second[0] as anyptr as int
                libc.memcpy((s + (second_len - n) * 2) as anyptr, (s + sub_start * 2) as anyptr, (n * 2) as u64)
                *((primary + sub_prefix * 2) as anyptr as ptr<u16>) = (((length + 1) << 12) | sub_start) as u16
            }
            length += 1
        }
    }
    if second_len > 4096 {
        // assert!(secondary_table.len() <= 4096): Rust panics here
        self.fail(WP_ERR_PANIC, 0)
        return wp_htree_t{single: -2}
    }
    var second_at = info.pool.len()
    i = 0
    for i < second_len {
        info.pool.push(self.second[i])
        i += 1
    }
    return wp_htree_t{single: -1, mask: table_size - 1, primary: primary_at, secondary: second_at}
}

// Resizes the secondary table being built from `old` to `n` entries, the new ones zero; n.
fn wp_ll_t.second_resize(*self, int old, int n):int {
    for self.second.len() < n {
        self.second.push(0)
    }
    var i = old
    for i < n {
        self.second[i] = 0
        i += 1
    }
    return n
}

fn wp_next_codeword(int codeword, int table_size):int {
    if codeword == table_size - 1 {
        return codeword
    }
    // (u16::BITS - 1) - (codeword ^ (table_size - 1)).leading_zeros(): the highest set bit
    var x = codeword ^ (table_size - 1)
    var adv = 0
    for (x >> (adv + 1)) != 0 {
        adv += 1
    }
    var bit = 1 << adv
    return (codeword & (bit - 1)) | bit
}

[i8; 240] g_wp_distance_map = [
    0, 1, 1, 0, 1, 1, -1, 1, 0, 2, 2, 0, 1, 2, -1, 2,
    2, 1, -2, 1, 2, 2, -2, 2, 0, 3, 3, 0, 1, 3, -1, 3,
    3, 1, -3, 1, 2, 3, -2, 3, 3, 2, -3, 2, 0, 4, 4, 0,
    1, 4, -1, 4, 4, 1, -4, 1, 3, 3, -3, 3, 2, 4, -2, 4,
    4, 2, -4, 2, 0, 5, 3, 4, -3, 4, 4, 3, -4, 3, 5, 0,
    1, 5, -1, 5, 5, 1, -5, 1, 2, 5, -2, 5, 5, 2, -5, 2,
    4, 4, -4, 4, 3, 5, -3, 5, 5, 3, -5, 3, 0, 6, 6, 0,
    1, 6, -1, 6, 6, 1, -6, 1, 2, 6, -2, 6, 6, 2, -6, 2,
    4, 5, -4, 5, 5, 4, -5, 4, 3, 6, -3, 6, 6, 3, -6, 3,
    0, 7, 7, 0, 1, 7, -1, 7, 5, 5, -5, 5, 7, 1, -7, 1,
    4, 6, -4, 6, 6, 4, -6, 4, 2, 7, -2, 7, 7, 2, -7, 2,
    3, 7, -3, 7, 7, 3, -7, 3, 5, 6, -5, 6, 6, 5, -6, 5,
    8, 0, 4, 7, -4, 7, 7, 4, -7, 4, 8, 1, 8, 2, 6, 6,
    -6, 6, 8, 3, 5, 7, -5, 7, 7, 5, -7, 5, 8, 4, 6, 7,
    -6, 7, 7, 6, -7, 6, 8, 5, 7, 7, -7, 7, 8, 6, 8, 7,
]

fn wp_plane_code_to_distance(int xsize, int code):int {
    if code > 120 {
        return code - 120
    }
    var xo = g_wp_distance_map[(code - 1) * 2] as int
    var yo = g_wp_distance_map[(code - 1) * 2 + 1] as int
    var dist = xo + yo * xsize
    if dist < 1 {
        return 1
    }
    return dist
}

// get_copy_distance: the length or distance of prefix code `prefix`, or -1.
fn wp_copy_distance(ptr<wp_bits_t> br, int prefix):int {
    if prefix < 4 {
        return prefix + 1
    }
    var extra = (prefix - 2) >> 1
    var offset = (2 + (prefix & 1)) << extra
    var bits = (br.buffer & ((1 as u64 << (extra as u64)) - 1)) as int
    if br.nbits < extra {
        return -1
    }
    br.buffer = br.buffer >> (extra as u64)
    br.nbits -= extra
    return offset + bits + 1
}

fn wp_cache_insert(anyptr cache, int bits, u32 color) {
    // the colour as ARGB: color holds the RGBA bytes little endian
    var argb = ((color & 0xff) << 16) | (color & 0xff00) | ((color >> 16) & 0xff) | (color & 0xff000000)
    var index = ((0x1e35a7bd as u32) * argb) >> ((32 - bits) as u32)
    *((cache as int + (index as int) * 4) as anyptr as ptr<u32>) = color
}

fn wp_ll_t.decode_image_data(*self, int width, int height, ptr<wp_huff_info_t> info, anyptr data):bool {
    var num_values = width * height
    var trees = &info.trees[0] as anyptr as ptr<wp_htree_t>
    var pool = 0 as anyptr
    if info.pool.len() > 0 {
        pool = &info.pool[0] as anyptr
    }
    var cache = 0 as anyptr
    var cache_bits = info.cache_bits
    if cache_bits > 0 {
        cache = &info.cache[0] as anyptr
    }
    var group = 0
    var index = 0
    var next_block_start = 0
    var br = &self.br
    var out = data as int
    for index < num_values {
        br.fill()
        if index >= next_block_start {
            var x = index % width
            var y = index / width
            var bx = x | info.mask
            if bx > width - 1 {
                bx = width - 1
            }
            next_block_start = bx + y * width + 1
            group = 0
            if info.bits != 0 {
                group = info.image[(y >> info.bits) * info.xsize + (x >> info.bits)] as int
            }
            var t = (trees as anyptr as int + group * 5 * @sizeof(wp_htree_t)) as anyptr as ptr<wp_htree_t>
            if wp_tree_at(t, 0).single >= 0 && wp_tree_at(t, 1).single >= 0 && wp_tree_at(t, 2).single >= 0 && wp_tree_at(t, 3).single >= 0 {
                var code = wp_tree_at(t, 0).single
                if code < 256 {
                    var n = next_block_start - index
                    if info.bits == 0 {
                        n = num_values
                    }
                    var value = (wp_tree_at(t, 1).single as u32) | ((code as u32) << 8) | ((wp_tree_at(t, 2).single as u32) << 16) | ((wp_tree_at(t, 3).single as u32) << 24)
                    var i = 0
                    for i < n {
                        *((out + (index + i) * 4) as anyptr as ptr<u32>) = value
                        i += 1
                    }
                    if cache_bits > 0 {
                        wp_cache_insert(cache, cache_bits, value)
                    }
                    index += n
                    continue
                }
            }
        }
        var t = (trees as anyptr as int + group * 5 * @sizeof(wp_htree_t)) as anyptr as ptr<wp_htree_t>
        var code = wp_read_symbol(br, wp_tree_at(t, 0), pool)
        if code < 0 {
            return self.fail(WP_ERR_BITSTREAM, 0)
        }
        if code < 256 {
            var red = wp_read_symbol(br, wp_tree_at(t, 1), pool)
            if red < 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var blue = wp_read_symbol(br, wp_tree_at(t, 2), pool)
            if blue < 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            if br.nbits < 15 {
                br.fill()
            }
            var alpha = wp_read_symbol(br, wp_tree_at(t, 3), pool)
            if alpha < 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var value = ((red & 0xff) as u32) | ((code as u32) << 8) | (((blue & 0xff) as u32) << 16) | (((alpha & 0xff) as u32) << 24)
            *((out + index * 4) as anyptr as ptr<u32>) = value
            if cache_bits > 0 {
                wp_cache_insert(cache, cache_bits, value)
            }
            index += 1
        } else if code < 280 {
            var length = wp_copy_distance(br, code - 256)
            if length < 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var dist_symbol = wp_read_symbol(br, wp_tree_at(t, 4), pool)
            if dist_symbol < 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var dist_code = wp_copy_distance(br, dist_symbol)
            if dist_code < 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            var dist = wp_plane_code_to_distance(width, dist_code)
            if index < dist || num_values - index < length {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            if dist == 1 {
                var value = *((out + (index - 1) * 4) as anyptr as ptr<u32>)
                var i = 0
                for i < length {
                    *((out + (index + i) * 4) as anyptr as ptr<u32>) = value
                    i += 1
                }
            } else {
                wp_copy_pixels(out, index, dist, length)
                if cache_bits > 0 {
                    var i = 0
                    for i < length {
                        wp_cache_insert(cache, cache_bits, *((out + (index + i) * 4) as anyptr as ptr<u32>))
                        i += 1
                    }
                }
            }
            index += length
        } else {
            if cache_bits == 0 {
                return self.fail(WP_ERR_BITSTREAM, 0)
            }
            *((out + index * 4) as anyptr as ptr<u32>) = *((cache as int + (code - 280) * 4) as anyptr as ptr<u32>)
            index += 1
            if index < next_block_start {
                // peek_symbol, without a fill
                var g = wp_tree_at(t, 0)
                var bits = 0
                var c = -1
                if g.single >= 0 {
                    c = g.single
                } else {
                    var v = (br.buffer & 0xffff) as int
                    var entry = *((pool as int + (g.primary + (v & g.mask)) * 2) as anyptr as ptr<u16>) as int
                    if (entry >> 12) <= 10 {
                        bits = entry >> 12
                        c = entry & 0xfff
                    }
                }
                if c >= 280 {
                    if br.nbits < bits {
                        return self.fail(WP_ERR_BITSTREAM, 0)
                    }
                    br.buffer = br.buffer >> (bits as u64)
                    br.nbits -= bits
                    *((out + index * 4) as anyptr as ptr<u32>) = *((cache as int + (c - 280) * 4) as anyptr as ptr<u32>)
                    index += 1
                }
            }
        }
    }
    return true
}

fn wp_tree_at(ptr<wp_htree_t> t, int i):wp_htree_t {
    return *((t as anyptr as int + i * @sizeof(wp_htree_t)) as anyptr as ptr<wp_htree_t>)
}

// A backward reference: `length` pixels from `dist` pixels back, one at a time as the copy reads what it wrote.
fn wp_copy_pixels(int out, int index, int dist, int length) {
    var dst = out + index * 4
    var src = dst - dist * 4
    if dist >= length {
        libc.memcpy(dst as anyptr, src as anyptr, (length * 4) as u64)
        return
    }
    var i = 0
    for i < length {
        *((dst + i * 4) as anyptr as ptr<u32>) = *((src + i * 4) as anyptr as ptr<u32>)
        i += 1
    }
}

// ---------------------------------------------------------------------------
// reverse_transform.rs
// ---------------------------------------------------------------------------

fn wp_b(int p, int i):int {
    return *((p + i) as anyptr as ptr<u8>) as int
}

fn wp_setb(int p, int i, int v) {
    *((p + i) as anyptr as ptr<u8>) = (v & 0xff) as u8
}

fn wp_avg2u(int a, int b):int {
    return (a + b) >> 1
}

fn wp_clamp_full(int a, int b, int c):int {
    var v = a + b - c
    if v < 0 {
        return 0
    }
    if v > 255 {
        return 255
    }
    return v
}

fn wp_clamp_half(int a, int b):int {
    // (a + (a - b) / 2) in i16, the division truncating
    var d = a - b
    var h = d / 2
    if d < 0 {
        h = -((-d) / 2)
    }
    var v = a + h
    if v < 0 {
        return 0
    }
    if v > 255 {
        return 255
    }
    return v
}

pub fn wp_predictor_transform(anyptr data, int width, int height, int size_bits, anyptr pred) {
    var p = data as int
    var block_xsize = wp_subsample(width, size_bits)
    wp_setb(p, 3, wp_b(p, 3) + 255)
    wp_predict_run(p, 4, width * 4, width, 1)
    var row = width * 4
    var y = 1
    for y < height {
        var i = 0
        for i < 4 {
            wp_setb(p, y * row + i, wp_b(p, y * row + i) + wp_b(p, (y - 1) * row + i))
            i += 1
        }
        y += 1
    }
    y = 1
    for y < height {
        var bx = 0
        for bx < block_xsize {
            var block_index = (y >> size_bits) * block_xsize + bx
            var mode = wp_b(pred as int, block_index * 4 + 1)
            var x0 = bx << size_bits
            if x0 < 1 {
                x0 = 1
            }
            var x1 = (bx + 1) << size_bits
            if x1 > width {
                x1 = width
            }
            wp_predict_run(p, (y * width + x0) * 4, (y * width + x1) * 4, width, mode)
            bx += 1
        }
        y += 1
    }
}

// apply_predictor_transform_<mode> over the bytes start..end.
fn wp_predict_row(int p, int start, int end, int width, int mode) {
    if start >= end || mode > 13 {
        return
    }
    var up = width * 4
    var i = start
    if mode == 0 {
        i = start + 3
        for i < end {
            wp_setb(p, i, wp_b(p, i) + 0xff)
            i += 4
        }
        return
    }
    if mode == 11 {
        // select, per pixel
        for i < end {
            var predict_left = 0
            var predict_top = 0
            var c = 0
            for c < 4 {
                var l = wp_b(p, i + c - 4)
                var t = wp_b(p, i + c - up)
                var tl = wp_b(p, i + c - up - 4)
                var predict = l + t - tl
                var dl = predict - l
                if dl < 0 {
                    dl = -dl
                }
                var dt = predict - t
                if dt < 0 {
                    dt = -dt
                }
                predict_left += dl
                predict_top += dt
                c += 1
            }
            var off = -up
            if predict_left < predict_top {
                off = -4
            }
            c = 0
            for c < 4 {
                wp_setb(p, i + c, wp_b(p, i + c) + wp_b(p, i + c + off))
                c += 1
            }
            i += 4
        }
        return
    }
    for i < end {
        var l = wp_b(p, i - 4)
        var t = 0
        if mode >= 2 {
            // the first row is predicted from the left only
            t = wp_b(p, i - up)
        }
        var v = 0
        if mode == 1 {
            v = l
        } else if mode == 2 {
            v = t
        } else if mode == 3 {
            v = wp_b(p, i - up + 4)
        } else if mode == 4 {
            v = wp_b(p, i - up - 4)
        } else if mode == 5 {
            v = wp_avg2u(wp_avg2u(l, wp_b(p, i - up + 4)), t)
        } else if mode == 6 {
            v = wp_avg2u(l, wp_b(p, i - up - 4))
        } else if mode == 7 {
            v = wp_avg2u(l, t)
        } else if mode == 8 {
            v = wp_avg2u(wp_b(p, i - up - 4), t)
        } else if mode == 9 {
            v = wp_avg2u(t, wp_b(p, i - up + 4))
        } else if mode == 10 {
            v = wp_avg2u(wp_avg2u(l, wp_b(p, i - up - 4)), wp_avg2u(t, wp_b(p, i - up + 4)))
        } else if mode == 12 {
            v = wp_clamp_full(l, t, wp_b(p, i - up - 4))
        } else {
            v = wp_clamp_half((l + t) / 2, wp_b(p, i - up - 4))
        }
        wp_setb(p, i, wp_b(p, i) + v)
        i += 1
    }
}

fn wp_delta(int t, int c):int {
    // color_transform_delta: (t as i8) * (c as i8) >> 5, of which the low byte counts
    var a = ((t & 0xff) as u8 as i8) as int
    var b = ((c & 0xff) as u8 as i8) as int
    return (a * b) >> 5
}

pub fn wp_color_transform(anyptr data, int size, int width, int size_bits, anyptr tf) {
    var p = data as int
    var block_xsize = wp_subsample(width, size_bits)
    var rows = size / (width * 4)
    var y = 0
    for y < rows {
        wp_color_run(p + y * width * 4, width, tf as int + (y >> size_bits) * block_xsize * 4, size_bits)
        y += 1
    }
}

// apply_color_transform on pixels x0..x1 of a row.
fn wp_color_pixels(int row, int x0, int x1, int tf_row, int size_bits) {
    var x = x0
    for x < x1 {
        var t = tf_row + (x >> size_bits) * 4
        var red_to_blue = wp_b(t, 0)
        var green_to_blue = wp_b(t, 1)
        var green_to_red = wp_b(t, 2)
        var px = row + x * 4
        var green = wp_b(px, 1)
        var red = wp_b(px, 0) + wp_delta(green_to_red, green)
        var blue = wp_b(px, 2) + wp_delta(green_to_blue, green)
        blue += wp_delta(red_to_blue, red)
        wp_setb(px, 0, red)
        wp_setb(px, 2, blue)
        x += 1
    }
}

pub fn wp_subtract_green(anyptr data, int size) {
    var p = data as int
    var i = 0
    for i < size {
        var g = wp_b(p, i + 1)
        wp_setb(p, i, wp_b(p, i) + g)
        wp_setb(p, i + 2, wp_b(p, i + 2) + g)
        i += 4
    }
}

pub fn wp_color_indexing(anyptr data, int width, int height, int table_size, anyptr table) {
    var p = data as int
    [u32; 256] colors = [0; 256]
    var i = 0
    for i < 256 {
        colors[i] = 0
        if i < table_size {
            colors[i] = *((table as int + i * 4) as anyptr as ptr<u32>)
        }
        i += 1
    }
    if table_size > 16 {
        i = 0
        for i < width * height {
            var at = (p + i * 4) as anyptr as ptr<u32>
            *at = colors[((*at >> 8) & 0xff) as int]
            i += 1
        }
        return
    }
    var wbits = 1
    if table_size <= 2 {
        wbits = 3
    } else if table_size <= 4 {
        wbits = 2
    }
    var per = 1 << wbits
    var bits = 8 / per
    var mask = (1 << bits) - 1
    var packed_w = (width + per - 1) / per
    var y = height - 1
    for y >= 0 {
        var src = p + y * packed_w * 4
        var dst = p + y * width * 4
        // the packed row is read before it is written: right to left, as the packed byte of x sits at or before x
        var x = width - 1
        for x >= 0 {
            var packed = wp_b(src, (x / per) * 4 + 1)
            var k = (packed >> ((x % per) * bits)) & mask
            *((dst + x * 4) as anyptr as ptr<u32>) = colors[k]
            x -= 1
        }
        y -= 1
    }
}
