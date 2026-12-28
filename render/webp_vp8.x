mod render

import allocator as ac
import libc

// Port of image-webp 0.2.5 src/lossy: the VP8 key frame decoder (mod.rs, arithmetic_decoder.rs,
// prediction.rs, transform.rs, loop_filter.rs) that Bitmap::from_webp decodes lossy WebP with.
//
// The boolean decoder reads the partition in place. Rust's fast path, which reads ahead as if the
// partition went on with zeros and falls back to the cold path when it did read past the end, gives
// the same bits as its cold path, which is what wp_bool_t does: four bytes at a time, then the
// last one to three bytes one at a time, then one zero byte, then past the end.
//
// The hot loops (prediction with the residue, the inverse transforms and the loop filter) are in
// render/webp_asm.x.

// ArithmeticDecoder::FINAL_BYTES_REMAINING_EOF
const WP_EOF = -14

// Every field is eight bytes: the asm in render/webp_asm.x reads them at 0, 8, ... 56.
pub type wp_bool_t = struct {
    anyptr data
    // The whole four-byte chunks of the partition, and the next one to load.
    int chunks
    int index
    u64 value
    int range
    int bits
    // The one to three bytes after the chunks, the next one in the low byte.
    int final_bytes
    // final_bytes_remaining: bytes left in final_bytes, 0 for the one zero byte read past the end,
    // -1 after it and WP_EOF past the end.
    int final_left
}

// ArithmeticDecoder::new: no data, past the end.
fn wp_bool_none():wp_bool_t {
    return wp_bool_t{range: 255, bits: -8, final_left: WP_EOF}
}

// ArithmeticDecoder::init on the `len` bytes at `data`.
fn wp_bool_t.init(*self, anyptr data, int len) {
    self.data = data
    self.chunks = len / 4
    self.index = 0
    self.value = 0
    self.range = 255
    self.bits = -8
    var rest = len % 4
    self.final_bytes = 0
    var i = 0
    for i < rest {
        var b = *((data as int + self.chunks * 4 + i) as anyptr as ptr<u8>)
        self.final_bytes = self.final_bytes | ((b as int) << (8 * i))
        i += 1
    }
    self.final_left = rest
}

// cold_read_bit's load: a chunk, else load_from_final_bytes; false past the end.
fn wp_bool_t.load(*self):bool {
    if self.index < self.chunks {
        var p = (self.data as int + self.index * 4) as anyptr as ptr<u32>
        var v = *p
        // u32::from_be_bytes
        v = ((v & 0xff) << 24) | ((v & 0xff00) << 8) | ((v >> 8) & 0xff00) | (v >> 24)
        self.index += 1
        self.value = (self.value << 32) | (v as u64)
        self.bits += 32
        return true
    }
    if self.final_left >= 1 {
        self.final_left -= 1
        var byte = self.final_bytes & 0xff
        self.final_bytes = self.final_bytes >> 8
        self.value = (self.value << 8) | (byte as u64)
        self.bits += 8
        return true
    }
    if self.final_left == 0 {
        self.final_left = -1
        self.value = self.value << 8
        self.bits += 8
        return true
    }
    self.final_left = WP_EOF
    return false
}

// read_bool(probability): false, and nothing read, past the end.
fn wp_bool_t.bit(*self, int prob):bool {
    if self.bits < 0 {
        if !self.load() {
            return false
        }
    }
    var split = 1 + (((self.range - 1) * prob) >> 8)
    u64 big = (split as u64) << (self.bits as u64)
    bool r = false
    if self.value >= big {
        self.range -= split
        self.value -= big
        r = true
    } else {
        self.range = split
    }
    var shift = g_wp_norm[self.range] as int
    self.range = self.range << shift
    self.bits -= shift
    return r
}

fn wp_bool_t.literal(*self, int n):int {
    var v = 0
    var i = 0
    for i < n {
        v = (v << 1) & 0xff
        if self.bit(128) {
            v += 1
        }
        i += 1
    }
    return v
}

fn wp_bool_t.optional_signed(*self, int n):int {
    if !self.bit(128) {
        return 0
    }
    var magnitude = self.literal(n)
    if self.bit(128) {
        return -magnitude
    }
    return magnitude
}

fn wp_bool_t.past_eof(*self):bool {
    return self.final_left == WP_EOF
}

// The shift that brings a range of 1..255 to 128..255: leading_zeros - 24.
[u8; 256] g_wp_norm = [
    7, 7, 6, 6, 5, 5, 5, 5, 4, 4, 4, 4, 4, 4, 4, 4,
    3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,
    2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
]

// read_with_tree on one of the fixed trees below: a pair (left, right) per node, a branch below 0x80
// being the next node and 0x80 | v the value v. `probs` holds the probability of each node.
fn wp_bool_t.tree(*self, ptr<u8> tree, ptr<u8> probs, int start):int {
    var node = start
    for true {
        var prob = *((probs as anyptr as int + node) as anyptr as ptr<u8>) as int
        var at = node * 2
        if self.bit(prob) {
            at += 1
        }
        var t = *((tree as anyptr as int + at) as anyptr as ptr<u8>) as int
        if t >= 0x80 {
            return t & 0x7f
        }
        node = t
    }
    return 0
}

// TreeNode::prepare_branch of SEGMENT_ID_TREE, KEYFRAME_YMODE_TREE, KEYFRAME_BPRED_MODE_TREE and
// KEYFRAME_UV_MODE_TREE.
[u8; 6] g_wp_segment_tree = [1, 2, 0x80, 0x81, 0x82, 0x83]
[u8; 8] g_wp_ymode_tree = [0x84, 1, 2, 3, 0x80, 0x81, 0x82, 0x83]
[u8; 4] g_wp_ymode_probs = [145, 156, 163, 128]
[u8; 18] g_wp_bpred_tree = [0x80, 1, 0x81, 2, 0x82, 3, 4, 6, 0x83, 5, 0x85, 0x86, 0x84, 7, 0x87, 8, 0x88, 0x89]
[u8; 6] g_wp_uv_tree = [0x80, 1, 0x81, 2, 0x82, 0x83]
[u8; 3] g_wp_uv_probs = [142, 114, 183]

[u8; 16] g_wp_zigzag = [0, 1, 4, 8, 5, 2, 3, 6, 9, 12, 13, 10, 7, 11, 14, 15]
[u8; 17] g_wp_bands = [0, 1, 2, 3, 6, 4, 5, 6, 6, 6, 6, 6, 6, 6, 6, 7, 0]
// PROB_DCT_CAT, each list ending in 0, and DCT_CAT_BASE
[u8; 72] g_wp_cat_probs = [
    159, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    165, 145, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    173, 148, 140, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    176, 155, 140, 135, 0, 0, 0, 0, 0, 0, 0, 0,
    180, 157, 141, 134, 130, 0, 0, 0, 0, 0, 0, 0,
    254, 254, 243, 230, 196, 177, 153, 140, 133, 130, 129, 0,
]
[u8; 6] g_wp_cat_base = [5, 7, 11, 19, 35, 67]

pub type wp_segment_t = struct {
    i32 ydc
    i32 yac
    i32 y2dc
    i32 y2ac
    i32 uvdc
    i32 uvac
    bool delta_values
    i32 quantizer_level
    i32 loopfilter_level
}

// The part of MacroBlock the loop filter needs.
pub type wp_mb_t = struct {
    u8 luma_mode
    u8 segment
    bool skipped
    bool non_zero_dct
}

// LumaMode and IntraMode values
const WP_DC = 0
const WP_V = 1
const WP_H = 2
const WP_TM = 3
const WP_B = 4
// IntraMode::{DC, TM, VE, HE, ...} is 0, 1, 2, 3...; LumaMode::into_intra of DC, V, H and TM
[u8; 4] g_wp_luma_intra = [0, 2, 3, 1]

pub type wp_frame_t = struct {
    int width
    int height
    vec<u8> ybuf
    vec<u8> ubuf
    vec<u8> vbuf
}

pub fn wp_frame_t.deinit(*self) {
    self.ybuf.deinit()
    self.ubuf.deinit()
    self.vbuf.deinit()
}

// buffer_width: the width rounded up to whole macroblocks.
pub fn wp_frame_t.buffer_width(*self):int {
    return (self.width + 15) / 16 * 16
}

pub type wp_vp8_t = struct {
    // The VP8 data, `len` bytes from `data`, and how far it is read.
    anyptr data
    int len
    int pos
    int err
    u32 err_arg

    int width
    int height
    int mbw
    int mbh
    bool filter_type
    int filter_level
    int sharpness
    bool segments_enabled
    bool segments_update_map
    [wp_segment_t; 4] segment
    bool lf_adj
    [i32; 4] ref_delta
    [i32; 4] mode_delta
    [u8; 3] segment_probs
    [u8; 1056] token_probs
    int prob_skip
    int num_partitions
    wp_bool_t b
    [wp_bool_t; 8] parts

    // PreviousMacroBlock of the macroblocks above (bpred[4], complexity[9] each) and to the left.
    vec<u8> top
    [u8; 13] left
    vec<u8> top_y
    [u8; 17] left_y
    vec<u8> top_u
    [u8; 9] left_u
    vec<u8> top_v
    [u8; 9] left_v
    vec<u8> ybuf
    vec<u8> ubuf
    vec<u8> vbuf
    vec<wp_mb_t> mbs

    // The macroblock being decoded: its modes, its residue, and the prediction blocks with their borders.
    [u8; 16] bpred
    int luma_mode
    int chroma_mode
    int segment_id
    bool skipped
    bool non_zero_dct
    [i32; 384] blocks
    [u8; 357] ws
    [u8; 81] uws
    [u8; 81] vws
}

// Error codes of DecodingError, rendered by wp_error_text.
pub const WP_OK = 0
pub const WP_ERR_IO = 1
pub const WP_ERR_WEBP_SIGNATURE = 2
pub const WP_ERR_CHUNK_MISSING = 3
pub const WP_ERR_CHUNK_HEADER = 4
pub const WP_ERR_ALPHA_PREPROCESSING = 5
pub const WP_ERR_COMPRESSION = 6
pub const WP_ERR_TOO_LARGE = 7
pub const WP_ERR_OUTSIDE = 8
pub const WP_ERR_LOSSLESS_SIGNATURE = 9
pub const WP_ERR_VERSION = 10
pub const WP_ERR_CACHE_BITS = 11
pub const WP_ERR_HUFFMAN = 12
pub const WP_ERR_BITSTREAM = 13
pub const WP_ERR_TRANSFORM = 14
pub const WP_ERR_VP8_MAGIC = 15
pub const WP_ERR_COLOR_SPACE = 16
pub const WP_ERR_SIZES = 17
pub const WP_ERR_NON_KEYFRAME = 18
pub const WP_ERR_CHUNK_SIZE = 19
pub const WP_ERR_PANIC = 20

fn wp_vp8_t.fail(*self, int err, u32 arg):bool {
    self.err = err
    self.err_arg = arg
    return false
}

fn wp_vp8_t.byte_at(*self, int at):int {
    return *((self.data as int + at) as anyptr as ptr<u8>) as int
}

// read_exact of `n` bytes: their offset, or -1 (an IO error) when fewer are left.
fn wp_vp8_t.take(*self, int n):int {
    if self.len - self.pos < n {
        self.pos = self.len
        self.fail(WP_ERR_IO, 0)
        return -1
    }
    var at = self.pos
    self.pos += n
    return at
}

fn wp_vp8_t.check(*self, ptr<wp_bool_t> b):bool {
    if b.past_eof() {
        return self.fail(WP_ERR_BITSTREAM, 0)
    }
    return true
}

fn wp_vp8_t.update_token_probabilities(*self):bool {
    var i = 0
    for i < 1056 {
        if self.b.bit(g_wp_coeff_update_probs[i] as int) {
            self.token_probs[i] = self.b.literal(8) as u8
        }
        i += 1
    }
    return self.check(&self.b)
}

fn wp_vp8_t.init_partitions(*self, int n):bool {
    if n > 1 {
        var sizes = self.take(3 * n - 3)
        if sizes < 0 {
            return false
        }
        var i = 0
        for i < n - 1 {
            var s = sizes + i * 3
            var size = self.byte_at(s) | (self.byte_at(s + 1) << 8) | (self.byte_at(s + 2) << 16)
            var at = self.take(size)
            if at < 0 {
                return false
            }
            self.parts[i].init((self.data as int + at) as anyptr, size)
            i += 1
        }
    }
    // read_to_end
    var rest = self.len - self.pos
    if rest < 0 {
        rest = 0
    }
    self.parts[n - 1].init((self.data as int + self.pos) as anyptr, rest)
    self.pos += rest
    return true
}

fn wp_dc_quant(int index):i32 {
    if index < 0 {
        index = 0
    }
    if index > 127 {
        index = 127
    }
    return g_wp_dc_quant[index] as i32
}

fn wp_ac_quant(int index):i32 {
    if index < 0 {
        index = 0
    }
    if index > 127 {
        index = 127
    }
    return g_wp_ac_quant[index] as i32
}

fn wp_vp8_t.read_quantization_indices(*self):bool {
    var yac_abs = self.b.literal(7)
    var ydc_delta = self.b.optional_signed(4)
    var y2dc_delta = self.b.optional_signed(4)
    var y2ac_delta = self.b.optional_signed(4)
    var uvdc_delta = self.b.optional_signed(4)
    var uvac_delta = self.b.optional_signed(4)
    var n = 1
    if self.segments_enabled {
        n = 4
    }
    var i = 0
    for i < n {
        var base = yac_abs
        if self.segments_enabled {
            base = self.segment[i].quantizer_level as int
            if self.segment[i].delta_values {
                base += yac_abs
            }
        }
        self.segment[i].ydc = wp_dc_quant(base + ydc_delta)
        self.segment[i].yac = wp_ac_quant(base)
        // dc_quant(..) * 2 in i16, which cannot overflow: at most 157 * 2
        self.segment[i].y2dc = wp_dc_quant(base + y2dc_delta) * 2
        self.segment[i].y2ac = wp_ac_quant(base + y2ac_delta) * 155 / 100
        self.segment[i].uvdc = wp_dc_quant(base + uvdc_delta)
        self.segment[i].uvac = wp_ac_quant(base + uvac_delta)
        if self.segment[i].y2ac < 8 {
            self.segment[i].y2ac = 8
        }
        if self.segment[i].uvdc > 132 {
            self.segment[i].uvdc = 132
        }
        i += 1
    }
    return self.check(&self.b)
}

fn wp_vp8_t.read_loop_filter_adjustments(*self):bool {
    if self.b.bit(128) {
        var i = 0
        for i < 4 {
            self.ref_delta[i] = self.b.optional_signed(6) as i32
            i += 1
        }
        i = 0
        for i < 4 {
            self.mode_delta[i] = self.b.optional_signed(6) as i32
            i += 1
        }
    }
    return self.check(&self.b)
}

// `as i8` of a value read with read_optional_signed_value
fn wp_i8(int v):i32 {
    return ((v & 0xff) as u8 as i8) as i32
}

fn wp_vp8_t.read_segment_updates(*self):bool {
    self.segments_update_map = self.b.bit(128)
    var update_data = self.b.bit(128)
    if update_data {
        var mode = self.b.bit(128)
        var i = 0
        for i < 4 {
            self.segment[i].delta_values = !mode
            i += 1
        }
        i = 0
        for i < 4 {
            self.segment[i].quantizer_level = wp_i8(self.b.optional_signed(7))
            i += 1
        }
        i = 0
        for i < 4 {
            self.segment[i].loopfilter_level = wp_i8(self.b.optional_signed(6))
            i += 1
        }
    }
    if self.segments_update_map {
        var i = 0
        for i < 3 {
            var prob = 255
            if self.b.bit(128) {
                prob = self.b.literal(8)
            }
            self.segment_probs[i] = prob as u8
            i += 1
        }
    }
    return self.check(&self.b)
}

fn wp_vp8_t.read_frame_header(*self):bool {
    var t = self.take(3)
    if t < 0 {
        return false
    }
    var tag = self.byte_at(t) | (self.byte_at(t + 1) << 8) | (self.byte_at(t + 2) << 16)
    if (tag & 1) != 0 {
        return self.fail(WP_ERR_NON_KEYFRAME, 0)
    }
    var first_partition_size = tag >> 5
    var m = self.take(3)
    if m < 0 {
        return false
    }
    var magic = (self.byte_at(m) | (self.byte_at(m + 1) << 8) | (self.byte_at(m + 2) << 16)) as u32
    if magic != 0x2a019d {
        return self.fail(WP_ERR_VP8_MAGIC, magic)
    }
    var d = self.take(4)
    if d < 0 {
        return false
    }
    self.width = (self.byte_at(d) | (self.byte_at(d + 1) << 8)) & 0x3fff
    self.height = (self.byte_at(d + 2) | (self.byte_at(d + 3) << 8)) & 0x3fff
    self.mbw = (self.width + 15) / 16
    self.mbh = (self.height + 15) / 16

    self.top = vec<u8>.alloc(&ac.heap, 0, self.mbw * 13)
    self.ybuf = vec<u8>.alloc(&ac.heap, 0, self.mbw * 16 * self.mbh * 16)
    self.ubuf = vec<u8>.alloc(&ac.heap, 0, self.mbw * 8 * self.mbh * 8)
    self.vbuf = vec<u8>.alloc(&ac.heap, 0, self.mbw * 8 * self.mbh * 8)
    self.top_y = vec<u8>.alloc(&ac.heap, 127, self.width + 4 + 16)
    self.top_u = vec<u8>.alloc(&ac.heap, 127, 8 * self.mbw)
    self.top_v = vec<u8>.alloc(&ac.heap, 127, 8 * self.mbw)
    self.mbs = vec<wp_mb_t>.alloc(&ac.heap, wp_mb_t{}, 0)
    self.reset_left()

    var f = self.take(first_partition_size)
    if f < 0 {
        return false
    }
    self.b.init((self.data as int + f) as anyptr, first_partition_size)

    var color_space = self.b.literal(1)
    self.b.literal(1)
    if color_space != 0 {
        return self.fail(WP_ERR_COLOR_SPACE, color_space as u32)
    }
    self.segments_enabled = self.b.bit(128)
    if self.segments_enabled {
        if !self.read_segment_updates() {
            return false
        }
    }
    self.filter_type = self.b.bit(128)
    self.filter_level = self.b.literal(6)
    self.sharpness = self.b.literal(3)
    self.lf_adj = self.b.bit(128)
    if self.lf_adj {
        if !self.read_loop_filter_adjustments() {
            return false
        }
    }
    var num_partitions = 1 << self.b.literal(2)
    if !self.check(&self.b) {
        return false
    }
    self.num_partitions = num_partitions
    if !self.init_partitions(num_partitions) {
        return false
    }
    if !self.read_quantization_indices() {
        return false
    }
    // Refresh entropy probs
    self.b.literal(1)
    if !self.update_token_probabilities() {
        return false
    }
    var no_skip_coeff = self.b.literal(1)
    self.prob_skip = -1
    if no_skip_coeff == 1 {
        self.prob_skip = self.b.literal(8)
    }
    return self.check(&self.b)
}

fn wp_vp8_t.reset_left(*self) {
    var i = 0
    for i < 13 {
        self.left[i] = 0
        i += 1
    }
    i = 0
    for i < 17 {
        self.left_y[i] = 129
        i += 1
    }
    i = 0
    for i < 9 {
        self.left_u[i] = 129
        self.left_v[i] = 129
        i += 1
    }
}

fn wp_vp8_t.read_macroblock_header(*self, int mbx):bool {
    self.segment_id = 0
    if self.segments_enabled && self.segments_update_map {
        self.segment_id = self.b.tree(&g_wp_segment_tree[0], &self.segment_probs[0], 0)
    }
    self.skipped = false
    if self.prob_skip >= 0 {
        self.skipped = self.b.bit(self.prob_skip)
    }
    self.non_zero_dct = false
    self.luma_mode = self.b.tree(&g_wp_ymode_tree[0], &g_wp_ymode_probs[0], 0)
    var t = mbx * 13
    if self.luma_mode == WP_B {
        var y = 0
        for y < 4 {
            var x = 0
            for x < 4 {
                var top = self.top[t + x] as int
                var left = self.left[y] as int
                var mode = self.b.tree(&g_wp_bpred_tree[0], &g_wp_bpred_probs[(top * 10 + left) * 9], 0)
                self.bpred[x + y * 4] = mode as u8
                self.top[t + x] = mode as u8
                self.left[y] = mode as u8
                x += 1
            }
            y += 1
        }
    } else {
        var mode = g_wp_luma_intra[self.luma_mode]
        // MacroBlock::default(): bpred is all DC but its last row
        var i = 0
        for i < 12 {
            self.bpred[i] = 0
            i += 1
        }
        i = 0
        for i < 4 {
            self.bpred[12 + i] = mode
            self.left[i] = mode
            i += 1
        }
    }
    self.chroma_mode = self.b.tree(&g_wp_uv_tree[0], &g_wp_uv_probs[0], 0)
    var i = 0
    for i < 4 {
        self.top[t + i] = self.bpred[12 + i]
        i += 1
    }
    return self.check(&self.b)
}

// read_coefficients into the 16 values of block `index`: whether any token but an end of block was
// read, or -1 past the end of the partition.
fn wp_vp8_t.read_coefficients(*self, ptr<wp_bool_t> d, int index, int plane, int complexity, int dcq, int acq):int {
    var first = 0
    if plane == 0 {
        first = 1
    }
    var probs = &self.token_probs[plane * 264] as anyptr
    var has = wp_coeffs(d, probs, first, complexity, &self.blocks[index * 16] as anyptr, dcq, acq)
    if d.past_eof() {
        self.fail(WP_ERR_BITSTREAM, 0)
        return -1
    }
    return has
}

// The token loop of read_coefficients from coefficient `first` with context `complexity`, the
// dequantized values into the 16 i32 of `block`: 1 when a token but an end of block was read.
fn wp_coeffs_scalar(ptr<wp_bool_t> d, anyptr probs, int first, int complexity, anyptr block, int dcq, int acq):int {
    var has = false
    var skip = false
    var i = first
    for i < 16 {
        var p = (probs as int + (g_wp_bands[i] as int) * 33 + complexity * 11) as anyptr as ptr<u8>
        // the token tree, from its first node or, after a zero, its second
        if !skip {
            if !d.bit(wp_pb(p, 0)) {
                break
            }
        }
        if !d.bit(wp_pb(p, 1)) {
            skip = true
            has = true
            complexity = 0
            i += 1
            continue
        }
        var v = 0
        if !d.bit(wp_pb(p, 2)) {
            v = 1
        } else {
            if !d.bit(wp_pb(p, 3)) {
                if !d.bit(wp_pb(p, 4)) {
                    v = 2
                } else if !d.bit(wp_pb(p, 5)) {
                    v = 3
                } else {
                    v = 4
                }
            } else {
                var cat = 0
                if !d.bit(wp_pb(p, 6)) {
                    if d.bit(wp_pb(p, 7)) {
                        cat = 1
                    }
                } else if !d.bit(wp_pb(p, 8)) {
                    cat = 2
                    if d.bit(wp_pb(p, 9)) {
                        cat = 3
                    }
                } else {
                    cat = 4
                    if d.bit(wp_pb(p, 10)) {
                        cat = 5
                    }
                }
                var extra = 0
                var k = 0
                for true {
                    var t = g_wp_cat_probs[cat * 12 + k] as int
                    if t == 0 {
                        break
                    }
                    extra = extra + extra
                    if d.bit(t) {
                        extra += 1
                    }
                    k += 1
                }
                // i16 arithmetic: the base plus up to 11 bits
                v = (g_wp_cat_base[cat] as int) + extra
            }
        }
        skip = false
        complexity = 2
        if v == 1 {
            complexity = 1
        }
        if d.bit(128) {
            v = -v
        }
        var z = g_wp_zigzag[i] as int
        var q = acq
        if z == 0 {
            q = dcq
        }
        *((block as int + z * 4) as anyptr as ptr<i32>) = (v * q) as i32
        has = true
        i += 1
    }
    if has {
        return 1
    }
    return 0
}

fn wp_pb(ptr<u8> p, int i):int {
    return *((p as anyptr as int + i) as anyptr as ptr<u8>) as int
}

fn wp_vp8_t.read_residual_data(*self, int mbx, int p):bool {
    var s = self.segment_id
    var i = 0
    for i < 384 {
        self.blocks[i] = 0
        i += 1
    }
    var d = &self.parts[p]
    var t = mbx * 13 + 4
    var plane = 3
    if self.luma_mode != WP_B {
        plane = 0
        // the Y2 block, first in a block of its own
        [i32; 16] y2 = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        var complexity = (self.top[t] as int) + (self.left[4] as int)
        var n = self.read_y2(d, &y2, complexity, self.segment[s].y2dc as int, self.segment[s].y2ac as int)
        if n < 0 {
            return false
        }
        self.left[4] = n as u8
        self.top[t] = n as u8
        wp_iwht4x4(&y2[0] as anyptr)
        var k = 0
        for k < 16 {
            self.blocks[16 * k] = y2[k]
            k += 1
        }
    }
    var y = 0
    for y < 4 {
        var left = self.left[4 + y + 1] as int
        var x = 0
        for x < 4 {
            var index = x + y * 4
            var complexity = (self.top[t + x + 1] as int) + left
            var n = self.read_coefficients(d, index, plane, complexity, self.segment[s].ydc as int, self.segment[s].yac as int)
            if n < 0 {
                return false
            }
            if self.blocks[index * 16] != 0 || n == 1 {
                self.non_zero_dct = true
                wp_idct4x4(&self.blocks[index * 16] as anyptr)
            }
            left = n
            self.top[t + x + 1] = n as u8
            x += 1
        }
        self.left[4 + y + 1] = left as u8
        y += 1
    }
    var j = 5
    for j <= 7 {
        y = 0
        for y < 2 {
            var left = self.left[4 + y + j] as int
            var x = 0
            for x < 2 {
                var base = 20
                if j == 5 {
                    base = 16
                }
                var index = x + y * 2 + base
                var complexity = (self.top[t + x + j] as int) + left
                var n = self.read_coefficients(d, index, 2, complexity, self.segment[s].uvdc as int, self.segment[s].uvac as int)
                if n < 0 {
                    return false
                }
                if self.blocks[index * 16] != 0 || n == 1 {
                    self.non_zero_dct = true
                    wp_idct4x4(&self.blocks[index * 16] as anyptr)
                }
                left = n
                self.top[t + x + j] = n as u8
                x += 1
            }
            self.left[4 + y + j] = left as u8
            y += 1
        }
        j += 2
    }
    return true
}

// read_coefficients of the Y2 block (plane 1) into `y2`.
fn wp_vp8_t.read_y2(*self, ptr<wp_bool_t> d, ptr<[i32; 16]> y2, int complexity, int dcq, int acq):int {
    // borrow block 0 of `blocks`, which is all zero yet
    var n = self.read_coefficients(d, 0, 1, complexity, dcq, acq)
    var k = 0
    for k < 16 {
        (*y2)[k] = self.blocks[k]
        self.blocks[k] = 0
        k += 1
    }
    return n
}

// Clears the complexity of a macroblock without coefficients, as decode_frame_ does.
fn wp_vp8_t.skip_residual(*self, int mbx) {
    var t = mbx * 13 + 4
    if self.luma_mode != WP_B {
        self.left[4] = 0
        self.top[t] = 0
    }
    var i = 1
    for i < 9 {
        self.left[4 + i] = 0
        self.top[t + i] = 0
        i += 1
    }
    i = 0
    for i < 384 {
        self.blocks[i] = 0
        i += 1
    }
}

// Vp8Decoder::decode_frame: false with `err` set on an error.
pub fn wp_vp8_decode(anyptr data, int len, ptr<wp_frame_t> out, ptr<int> err, ptr<u32> err_arg):bool {
    var d = libc.malloc(@sizeof(wp_vp8_t) as u64) as ptr<wp_vp8_t>
    libc.memset(d as anyptr, 0, @sizeof(wp_vp8_t) as u64)
    d.data = data
    d.len = len
    d.b = wp_bool_none()
    var i = 0
    for i < 8 {
        d.parts[i] = wp_bool_none()
        i += 1
    }
    d.num_partitions = 1
    d.segment_probs[0] = 255
    d.segment_probs[1] = 255
    d.segment_probs[2] = 255
    libc.memcpy(&d.token_probs[0] as anyptr, &g_wp_coeff_probs[0] as anyptr, 1056)
    var ok = d.decode_frame()
    *err = d.err
    *err_arg = d.err_arg
    if d.top.len() > 0 || d.mbw > 0 {
        d.top.deinit()
        d.top_y.deinit()
        d.top_u.deinit()
        d.top_v.deinit()
        d.mbs.deinit()
    }
    if ok {
        *out = wp_frame_t{width: d.width, height: d.height, ybuf: d.ybuf, ubuf: d.ubuf, vbuf: d.vbuf}
    } else if d.mbw > 0 || d.ybuf.len() > 0 {
        d.ybuf.deinit()
        d.ubuf.deinit()
        d.vbuf.deinit()
    }
    libc.free(d as anyptr)
    return ok
}

fn wp_vp8_t.decode_frame(*self):bool {
    if !self.read_frame_header() {
        return false
    }
    var mby = 0
    for mby < self.mbh {
        var p = mby % self.num_partitions
        var i = 0
        for i < 13 {
            self.left[i] = 0
            i += 1
        }
        var mbx = 0
        for mbx < self.mbw {
            if !self.read_macroblock_header(mbx) {
                return false
            }
            if !self.skipped {
                if !self.read_residual_data(mbx, p) {
                    return false
                }
            } else {
                self.skip_residual(mbx)
            }
            self.intra_predict_luma(mbx, mby)
            self.intra_predict_chroma(mbx, mby)
            self.mbs.push(wp_mb_t{luma_mode: self.luma_mode as u8, segment: self.segment_id as u8, skipped: self.skipped, non_zero_dct: self.non_zero_dct})
            mbx += 1
        }
        i = 0
        for i < 17 {
            self.left_y[i] = 129
            i += 1
        }
        i = 0
        for i < 9 {
            self.left_u[i] = 129
            self.left_v[i] = 129
            i += 1
        }
        mby += 1
    }
    mby = 0
    for mby < self.mbh {
        var mbx = 0
        for mbx < self.mbw {
            self.loop_filter(mbx, mby, self.mbs[mby * self.mbw + mbx])
            mbx += 1
        }
        mby += 1
    }
    return true
}

// ---------------------------------------------------------------------------
// prediction.rs
// ---------------------------------------------------------------------------

const WP_LUMA_STRIDE = 21

fn wp_vp8_t.intra_predict_luma(*self, int mbx, int mby) {
    var stride = WP_LUMA_STRIDE
    var ws = &self.ws[0] as anyptr
    // create_border_luma
    if mby == 0 {
        var i = 1
        for i < stride {
            self.ws[i] = 127
            i += 1
        }
    } else {
        var i = 0
        for i < 16 {
            self.ws[1 + i] = self.top_y[mbx * 16 + i]
            i += 1
        }
        if mbx == self.mbw - 1 {
            var v = self.top_y[mbx * 16 + 15]
            i = 16
            for i < 20 {
                self.ws[1 + i] = v
                i += 1
            }
        } else {
            i = 16
            for i < 20 {
                self.ws[1 + i] = self.top_y[mbx * 16 + i]
                i += 1
            }
        }
    }
    var i = 17
    for i < stride {
        self.ws[4 * stride + i] = self.ws[i]
        self.ws[8 * stride + i] = self.ws[i]
        self.ws[12 * stride + i] = self.ws[i]
        i += 1
    }
    i = 0
    for i < 16 {
        if mbx == 0 {
            self.ws[(i + 1) * stride] = 129
        } else {
            self.ws[(i + 1) * stride] = self.left_y[1 + i]
        }
        i += 1
    }
    if mby == 0 {
        self.ws[0] = 127
    } else if mbx == 0 {
        self.ws[0] = 129
    } else {
        self.ws[0] = self.left_y[0]
    }

    var res = &self.blocks[0] as anyptr
    if self.luma_mode == WP_B {
        wp_predict_4x4(ws, stride, &self.bpred[0] as anyptr, res)
    } else {
        if self.luma_mode == WP_V {
            wp_predict_vpred(ws, 16, stride)
        } else if self.luma_mode == WP_H {
            wp_predict_hpred(ws, 16, stride)
        } else if self.luma_mode == WP_TM {
            wp_predict_tmpred(ws, 16, 1, 1, stride)
        } else {
            wp_predict_dcpred(ws, 16, stride, mby != 0, mbx != 0)
        }
        wp_add_residue_16x16(ws, stride, res)
    }

    self.left_y[0] = self.ws[16]
    i = 0
    for i < 16 {
        self.left_y[1 + i] = self.ws[(i + 1) * stride + 16]
        self.top_y[mbx * 16 + i] = self.ws[16 * stride + 1 + i]
        i += 1
    }
    var mw = self.mbw
    var y = 0
    for y < 16 {
        var dst = &self.ybuf[(mby * 16 + y) * mw * 16 + mbx * 16] as anyptr
        libc.memcpy(dst, (ws as int + (1 + y) * stride + 1) as anyptr, 16)
        y += 1
    }
}

fn wp_vp8_t.intra_predict_chroma(*self, int mbx, int mby) {
    var stride = 9
    var uws = &self.uws[0] as anyptr
    var vws = &self.vws[0] as anyptr
    wp_border_chroma(uws, mbx, mby, &self.top_u[0] as anyptr, &self.left_u[0] as anyptr)
    wp_border_chroma(vws, mbx, mby, &self.top_v[0] as anyptr, &self.left_v[0] as anyptr)
    var mode = self.chroma_mode
    if mode == WP_DC {
        wp_predict_dcpred(uws, 8, stride, mby != 0, mbx != 0)
        wp_predict_dcpred(vws, 8, stride, mby != 0, mbx != 0)
    } else if mode == WP_V {
        wp_predict_vpred(uws, 8, stride)
        wp_predict_vpred(vws, 8, stride)
    } else if mode == WP_H {
        wp_predict_hpred(uws, 8, stride)
        wp_predict_hpred(vws, 8, stride)
    } else {
        wp_predict_tmpred(uws, 8, 1, 1, stride)
        wp_predict_tmpred(vws, 8, 1, 1, stride)
    }
    var res = &self.blocks[0] as anyptr as int
    wp_add_residue_uv((uws as int + stride + 1) as anyptr, (vws as int + stride + 1) as anyptr, stride, (res + 16 * 16 * 4) as anyptr, (res + 20 * 16 * 4) as anyptr)
    var y = 0
    wp_set_chroma_border(&self.left_u[0] as anyptr, &self.top_u[0] as anyptr, uws, mbx)
    wp_set_chroma_border(&self.left_v[0] as anyptr, &self.top_v[0] as anyptr, vws, mbx)
    var mw = self.mbw
    for y < 8 {
        var at = (mby * 8 + y) * mw * 8 + mbx * 8
        libc.memcpy(&self.ubuf[at] as anyptr, (uws as int + (1 + y) * stride + 1) as anyptr, 8)
        libc.memcpy(&self.vbuf[at] as anyptr, (vws as int + (1 + y) * stride + 1) as anyptr, 8)
        y += 1
    }
}

fn wp_set_chroma_border(anyptr left, anyptr top, anyptr block, int mbx) {
    var stride = 9
    wp_st(left, 0, wp_ld(block, 8))
    var i = 0
    for i < 8 {
        wp_st(left, 1 + i, wp_ld(block, (i + 1) * stride + 8))
        wp_st(top, mbx * 8 + i, wp_ld(block, 8 * stride + 1 + i))
        i += 1
    }
}

fn wp_border_chroma(anyptr b, int mbx, int mby, anyptr top, anyptr left) {
    var stride = 9
    var i = 0
    for i < 8 {
        if mby == 0 {
            wp_st(b, 1 + i, 127)
        } else {
            wp_st(b, 1 + i, wp_ld(top, mbx * 8 + i))
        }
        if mbx == 0 {
            wp_st(b, (i + 1) * stride, 129)
        } else {
            wp_st(b, (i + 1) * stride, wp_ld(left, 1 + i))
        }
        i += 1
    }
    if mby == 0 {
        wp_st(b, 0, 127)
    } else if mbx == 0 {
        wp_st(b, 0, 129)
    } else {
        wp_st(b, 0, wp_ld(left, 0))
    }
}

fn wp_ld(anyptr p, int i):int {
    return *((p as int + i) as anyptr as ptr<u8>) as int
}

fn wp_st(anyptr p, int i, int v) {
    *((p as int + i) as anyptr as ptr<u8>) = v as u8
}

fn wp_clamp255(int v):int {
    if v < 0 {
        return 0
    }
    if v > 255 {
        return 255
    }
    return v
}

// add_residue of a 4x4 block of i32 at `r` to the pixels at `p`.
fn wp_add_residue_scalar(anyptr p, int stride, anyptr r) {
    var y = 0
    for y < 4 {
        var x = 0
        for x < 4 {
            var a = *((r as int + (y * 4 + x) * 4) as anyptr as ptr<i32>) as int
            var at = y * stride + x
            wp_st(p, at, wp_clamp255(a + wp_ld(p, at)))
            x += 1
        }
        y += 1
    }
}

// predict_vpred: the row above copied to the `size` rows below, all `stride - 1` columns.
fn wp_predict_vpred(anyptr a, int size, int stride) {
    var y = 1
    for y <= size {
        libc.memcpy((a as int + y * stride + 1) as anyptr, (a as int + 1) as anyptr, (stride - 1) as u64)
        y += 1
    }
}

// predict_hpred: the column to the left copied to the right, to the end of the row.
fn wp_predict_hpred(anyptr a, int size, int stride) {
    var y = 1
    for y <= size {
        var left = wp_ld(a, y * stride)
        libc.memset((a as int + y * stride + 1) as anyptr, (left) as i32, (stride - 1) as u64)
        y += 1
    }
}

fn wp_predict_dcpred(anyptr a, int size, int stride, bool above, bool left) {
    var sum = 0
    var shf = 3
    if size == 8 {
        shf = 2
    }
    if left {
        var y = 0
        for y < size {
            sum += wp_ld(a, (y + 1) * stride)
            y += 1
        }
        shf += 1
    }
    if above {
        var x = 1
        for x <= size {
            sum += wp_ld(a, x)
            x += 1
        }
        shf += 1
    }
    var dc = 128
    if left || above {
        dc = (sum + (1 << (shf - 1))) >> shf
    }
    var y = 0
    for y < size {
        libc.memset((a as int + 1 + stride * (y + 1)) as anyptr, (dc) as i32, size as u64)
        y += 1
    }
}

fn wp_predict_tmpred(anyptr a, int size, int x0, int y0, int stride) {
    var p = wp_ld(a, (y0 - 1) * stride + x0 - 1)
    var y = 0
    for y < size {
        var left_minus_p = wp_ld(a, (y0 + y) * stride + x0 - 1) - p
        var x = 0
        for x < size {
            var abv = wp_ld(a, (y0 - 1) * stride + x0 + x)
            wp_st(a, (y0 + y) * stride + x0 + x, wp_clamp255(left_minus_p + abv))
            x += 1
        }
        y += 1
    }
}

fn wp_avg3(int l, int t, int r):int {
    return (l + 2 * t + r + 2) >> 2
}

fn wp_avg2(int t, int r):int {
    return (t + r + 1) >> 1
}

// predict_4x4: each subblock predicted from its border and its residue added, in raster order.
fn wp_predict_4x4_scalar(anyptr ws, int stride, anyptr modes, anyptr res) {
    var sby = 0
    for sby < 4 {
        var sbx = 0
        for sbx < 4 {
            var i = sbx + sby * 4
            var y0 = sby * 4 + 1
            var x0 = sbx * 4 + 1
            wp_predict_sub(ws, wp_ld(modes, i), x0, y0, stride)
            wp_add_residue((ws as int + y0 * stride + x0) as anyptr, stride, (res as int + i * 64) as anyptr)
            sbx += 1
        }
        sby += 1
    }
}

fn wp_predict_sub(anyptr a, int mode, int x0, int y0, int stride) {
    var pos = y0 * stride + x0
    var top = pos - stride
    if mode == 1 {
        wp_predict_tmpred(a, 4, x0, y0, stride)
        return
    }
    if mode == 0 {
        // predict_bdcpred
        var v = 4
        var i = 0
        for i < 4 {
            v += wp_ld(a, top + i)
            v += wp_ld(a, pos + i * stride - 1)
            i += 1
        }
        v = v >> 3
        i = 0
        for i < 4 {
            libc.memset((a as int + pos + i * stride) as anyptr, (v) as i32, 4)
            i += 1
        }
        return
    }
    var p = wp_ld(a, top - 1)
    var a0 = wp_ld(a, top)
    var a1 = wp_ld(a, top + 1)
    var a2 = wp_ld(a, top + 2)
    var a3 = wp_ld(a, top + 3)
    var a4 = wp_ld(a, top + 4)
    var a5 = wp_ld(a, top + 5)
    var a6 = wp_ld(a, top + 6)
    var a7 = wp_ld(a, top + 7)
    var l0 = wp_ld(a, pos - 1)
    var l1 = wp_ld(a, pos + stride - 1)
    var l2 = wp_ld(a, pos + 2 * stride - 1)
    var l3 = wp_ld(a, pos + 3 * stride - 1)
    var r0 = pos
    var r1 = pos + stride
    var r2 = pos + 2 * stride
    var r3 = pos + 3 * stride
    if mode == 2 {
        // VE
        var i = 0
        for i < 4 {
            var at = pos + i * stride
            wp_st(a, at, wp_avg3(p, a0, a1))
            wp_st(a, at + 1, wp_avg3(a0, a1, a2))
            wp_st(a, at + 2, wp_avg3(a1, a2, a3))
            wp_st(a, at + 3, wp_avg3(a2, a3, a4))
            i += 1
        }
    } else if mode == 3 {
        // HE
        libc.memset((a as int + r0) as anyptr, (wp_avg3(p, l0, l1)) as i32, 4)
        libc.memset((a as int + r1) as anyptr, (wp_avg3(l0, l1, l2)) as i32, 4)
        libc.memset((a as int + r2) as anyptr, (wp_avg3(l1, l2, l3)) as i32, 4)
        libc.memset((a as int + r3) as anyptr, (wp_avg3(l2, l3, l3)) as i32, 4)
    } else if mode == 4 {
        // LD
        [int; 7] v = [wp_avg3(a0, a1, a2), wp_avg3(a1, a2, a3), wp_avg3(a2, a3, a4), wp_avg3(a3, a4, a5), wp_avg3(a4, a5, a6), wp_avg3(a5, a6, a7), wp_avg3(a6, a7, a7)]
        var i = 0
        for i < 4 {
            var at = pos + i * stride
            wp_st(a, at, v[i])
            wp_st(a, at + 1, v[i + 1])
            wp_st(a, at + 2, v[i + 2])
            wp_st(a, at + 3, v[i + 3])
            i += 1
        }
    } else if mode == 5 {
        // RD: e0..e8 are l3, l2, l1, l0, p, a0, a1, a2, a3
        [int; 7] v = [wp_avg3(l3, l2, l1), wp_avg3(l2, l1, l0), wp_avg3(l1, l0, p), wp_avg3(l0, p, a0), wp_avg3(p, a0, a1), wp_avg3(a0, a1, a2), wp_avg3(a1, a2, a3)]
        var i = 0
        for i < 4 {
            var at = pos + i * stride
            wp_st(a, at, v[3 - i])
            wp_st(a, at + 1, v[4 - i])
            wp_st(a, at + 2, v[5 - i])
            wp_st(a, at + 3, v[6 - i])
            i += 1
        }
    } else if mode == 6 {
        // VR
        var e1 = l2
        var e2 = l1
        var e3 = l0
        var e4 = p
        var e5 = a0
        var e6 = a1
        var e7 = a2
        var e8 = a3
        wp_st(a, r3, wp_avg3(e1, e2, e3))
        wp_st(a, r2, wp_avg3(e2, e3, e4))
        wp_st(a, r3 + 1, wp_avg3(e3, e4, e5))
        wp_st(a, r1, wp_avg3(e3, e4, e5))
        wp_st(a, r2 + 1, wp_avg2(e4, e5))
        wp_st(a, r0, wp_avg2(e4, e5))
        wp_st(a, r3 + 2, wp_avg3(e4, e5, e6))
        wp_st(a, r1 + 1, wp_avg3(e4, e5, e6))
        wp_st(a, r2 + 2, wp_avg2(e5, e6))
        wp_st(a, r0 + 1, wp_avg2(e5, e6))
        wp_st(a, r3 + 3, wp_avg3(e5, e6, e7))
        wp_st(a, r1 + 2, wp_avg3(e5, e6, e7))
        wp_st(a, r2 + 3, wp_avg2(e6, e7))
        wp_st(a, r0 + 2, wp_avg2(e6, e7))
        wp_st(a, r1 + 3, wp_avg3(e6, e7, e8))
        wp_st(a, r0 + 3, wp_avg2(e7, e8))
    } else if mode == 7 {
        // VL
        wp_st(a, r0, wp_avg2(a0, a1))
        wp_st(a, r1, wp_avg3(a0, a1, a2))
        wp_st(a, r2, wp_avg2(a1, a2))
        wp_st(a, r0 + 1, wp_avg2(a1, a2))
        wp_st(a, r1 + 1, wp_avg3(a1, a2, a3))
        wp_st(a, r3, wp_avg3(a1, a2, a3))
        wp_st(a, r2 + 1, wp_avg2(a2, a3))
        wp_st(a, r0 + 2, wp_avg2(a2, a3))
        wp_st(a, r3 + 1, wp_avg3(a2, a3, a4))
        wp_st(a, r1 + 2, wp_avg3(a2, a3, a4))
        wp_st(a, r2 + 2, wp_avg2(a3, a4))
        wp_st(a, r0 + 3, wp_avg2(a3, a4))
        wp_st(a, r3 + 2, wp_avg3(a3, a4, a5))
        wp_st(a, r1 + 3, wp_avg3(a3, a4, a5))
        wp_st(a, r2 + 3, wp_avg3(a4, a5, a6))
        wp_st(a, r3 + 3, wp_avg3(a5, a6, a7))
    } else if mode == 8 {
        // HD
        var e0 = l3
        var e1 = l2
        var e2 = l1
        var e3 = l0
        var e4 = p
        var e5 = a0
        var e6 = a1
        var e7 = a2
        wp_st(a, r3, wp_avg2(e0, e1))
        wp_st(a, r3 + 1, wp_avg3(e0, e1, e2))
        wp_st(a, r2, wp_avg2(e1, e2))
        wp_st(a, r3 + 2, wp_avg2(e1, e2))
        wp_st(a, r2 + 1, wp_avg3(e1, e2, e3))
        wp_st(a, r3 + 3, wp_avg3(e1, e2, e3))
        wp_st(a, r2 + 2, wp_avg2(e2, e3))
        wp_st(a, r1, wp_avg2(e2, e3))
        wp_st(a, r2 + 3, wp_avg3(e2, e3, e4))
        wp_st(a, r1 + 1, wp_avg3(e2, e3, e4))
        wp_st(a, r1 + 2, wp_avg2(e3, e4))
        wp_st(a, r0, wp_avg2(e3, e4))
        wp_st(a, r1 + 3, wp_avg3(e3, e4, e5))
        wp_st(a, r0 + 1, wp_avg3(e3, e4, e5))
        wp_st(a, r0 + 2, wp_avg3(e4, e5, e6))
        wp_st(a, r0 + 3, wp_avg3(e5, e6, e7))
    } else {
        // HU
        wp_st(a, r0, wp_avg2(l0, l1))
        wp_st(a, r0 + 1, wp_avg3(l0, l1, l2))
        wp_st(a, r0 + 2, wp_avg2(l1, l2))
        wp_st(a, r1, wp_avg2(l1, l2))
        wp_st(a, r0 + 3, wp_avg3(l1, l2, l3))
        wp_st(a, r1 + 1, wp_avg3(l1, l2, l3))
        wp_st(a, r1 + 2, wp_avg2(l2, l3))
        wp_st(a, r2, wp_avg2(l2, l3))
        wp_st(a, r1 + 3, wp_avg3(l2, l3, l3))
        wp_st(a, r2 + 1, wp_avg3(l2, l3, l3))
        wp_st(a, r2 + 2, l3)
        wp_st(a, r2 + 3, l3)
        libc.memset((a as int + r3) as anyptr, (l3) as i32, 4)
    }
}

// ---------------------------------------------------------------------------
// transform.rs
// ---------------------------------------------------------------------------

fn wp_ldi(anyptr b, int i):int {
    return *((b as int + i * 4) as anyptr as ptr<i32>) as int
}

fn wp_sti(anyptr b, int i, int v) {
    *((b as int + i * 4) as anyptr as ptr<i32>) = v as i32
}

// idct4x4 in i64, each pass's results kept as i32.
fn wp_idct4x4_scalar(anyptr block) {
    var i = 0
    for i < 4 {
        var x0 = wp_ldi(block, i)
        var x1 = wp_ldi(block, 4 + i)
        var x2 = wp_ldi(block, 8 + i)
        var x3 = wp_ldi(block, 12 + i)
        var a1 = x0 + x2
        var b1 = x0 - x2
        var c1 = ((x1 * 35468) >> 16) - (x3 + ((x3 * 20091) >> 16))
        var d1 = (x1 + ((x1 * 20091) >> 16)) + ((x3 * 35468) >> 16)
        wp_sti(block, i, a1 + d1)
        wp_sti(block, 4 + i, b1 + c1)
        wp_sti(block, 12 + i, a1 - d1)
        wp_sti(block, 8 + i, b1 - c1)
        i += 1
    }
    i = 0
    for i < 4 {
        var x0 = wp_ldi(block, 4 * i)
        var x1 = wp_ldi(block, 4 * i + 1)
        var x2 = wp_ldi(block, 4 * i + 2)
        var x3 = wp_ldi(block, 4 * i + 3)
        var a1 = x0 + x2
        var b1 = x0 - x2
        var c1 = ((x1 * 35468) >> 16) - (x3 + ((x3 * 20091) >> 16))
        var d1 = (x1 + ((x1 * 20091) >> 16)) + ((x3 * 35468) >> 16)
        wp_sti(block, 4 * i, (a1 + d1 + 4) >> 3)
        wp_sti(block, 4 * i + 3, (a1 - d1 + 4) >> 3)
        wp_sti(block, 4 * i + 1, (b1 + c1 + 4) >> 3)
        wp_sti(block, 4 * i + 2, (b1 - c1 + 4) >> 3)
        i += 1
    }
}

// iwht4x4, in i32 as Rust has it (its values cannot overflow: at most 16 coefficients of 2114 * 440).
fn wp_iwht4x4(anyptr block) {
    var i = 0
    for i < 4 {
        var a1 = wp_ldi(block, i) + wp_ldi(block, 12 + i)
        var b1 = wp_ldi(block, 4 + i) + wp_ldi(block, 8 + i)
        var c1 = wp_ldi(block, 4 + i) - wp_ldi(block, 8 + i)
        var d1 = wp_ldi(block, i) - wp_ldi(block, 12 + i)
        wp_sti(block, i, a1 + b1)
        wp_sti(block, 4 + i, c1 + d1)
        wp_sti(block, 8 + i, a1 - b1)
        wp_sti(block, 12 + i, d1 - c1)
        i += 1
    }
    i = 0
    for i < 4 {
        var at = i * 4
        var a1 = wp_ldi(block, at) + wp_ldi(block, at + 3)
        var b1 = wp_ldi(block, at + 1) + wp_ldi(block, at + 2)
        var c1 = wp_ldi(block, at + 1) - wp_ldi(block, at + 2)
        var d1 = wp_ldi(block, at) - wp_ldi(block, at + 3)
        wp_sti(block, at, (a1 + b1 + 3) >> 3)
        wp_sti(block, at + 1, (c1 + d1 + 3) >> 3)
        wp_sti(block, at + 2, (a1 - b1 + 3) >> 3)
        wp_sti(block, at + 3, (d1 - c1 + 3) >> 3)
        i += 1
    }
}

// ---------------------------------------------------------------------------
// loop_filter.rs and Vp8Decoder::loop_filter
// ---------------------------------------------------------------------------

// calculate_filter_parameters: (filter_level, interior_limit, hev_threshold)
fn wp_vp8_t.filter_parameters(*self, wp_mb_t mb):(int, int, int) {
    var level = self.filter_level
    if level == 0 {
        return (0, 0, 0)
    }
    var seg = self.segment[mb.segment as int]
    if self.segments_enabled {
        if seg.delta_values {
            level += seg.loopfilter_level as int
        } else {
            level = seg.loopfilter_level as int
        }
    }
    if level < 0 {
        level = 0
    }
    if level > 63 {
        level = 63
    }
    if self.lf_adj {
        level += self.ref_delta[0] as int
        if mb.luma_mode as int == WP_B {
            level += self.mode_delta[0] as int
        }
    }
    if level < 0 {
        level = 0
    }
    if level > 63 {
        level = 63
    }
    var interior = level
    if self.sharpness > 0 {
        if self.sharpness > 4 {
            interior = interior >> 2
        } else {
            interior = interior >> 1
        }
        if interior > 9 - self.sharpness {
            interior = 9 - self.sharpness
        }
    }
    if interior == 0 {
        interior = 1
    }
    var hev = 0
    if level >= 40 {
        hev = 2
    } else if level >= 15 {
        hev = 1
    }
    return (level, interior, hev)
}

fn wp_vp8_t.loop_filter(*self, int mbx, int mby, wp_mb_t mb) {
    var params = self.filter_parameters(mb)
    var level = params[0]
    if level == 0 {
        return
    }
    var interior = params[1]
    var hev = params[2]
    var luma_w = self.mbw * 16
    var chroma_w = self.mbw * 8
    var mbedge = (level + 2) * 2 + interior
    var subedge = level * 2 + interior
    var sub = mb.luma_mode as int == WP_B || (!mb.skipped && mb.non_zero_dct)
    var y = &self.ybuf[0] as anyptr
    var u = &self.ubuf[0] as anyptr
    var v = &self.vbuf[0] as anyptr
    var ly = (y as int + mby * 16 * luma_w + mbx * 16) as anyptr
    var lu = (u as int + mby * 8 * chroma_w + mbx * 8) as anyptr
    var lv = (v as int + mby * 8 * chroma_w + mbx * 8) as anyptr
    // each plane in Rust's order: the left edge, the vertical subblock edges, the top edge, the
    // horizontal subblock edges; u and v together
    if self.filter_type {
        // the simple filter, luma only
        if mbx > 0 {
            wp_lf_simple_v(ly, luma_w, mbedge)
        }
        if sub {
            wp_lf_simple_v((ly as int + 4) as anyptr, luma_w, subedge)
            wp_lf_simple_v((ly as int + 8) as anyptr, luma_w, subedge)
            wp_lf_simple_v((ly as int + 12) as anyptr, luma_w, subedge)
        }
        if mby > 0 {
            wp_lf_simple_h(ly, luma_w, mbedge)
        }
        if sub {
            wp_lf_simple_h((ly as int + 4 * luma_w) as anyptr, luma_w, subedge)
            wp_lf_simple_h((ly as int + 8 * luma_w) as anyptr, luma_w, subedge)
            wp_lf_simple_h((ly as int + 12 * luma_w) as anyptr, luma_w, subedge)
        }
        return
    }
    var ly8 = (ly as int + 8 * luma_w) as anyptr
    if mbx > 0 {
        wp_lf_mb_v(ly, ly8, luma_w, hev, interior, mbedge)
        wp_lf_mb_v(lu, lv, chroma_w, hev, interior, mbedge)
    }
    if sub {
        wp_lf_sub_v((ly as int + 4) as anyptr, (ly8 as int + 4) as anyptr, luma_w, hev, interior, subedge)
        wp_lf_sub_v((ly as int + 8) as anyptr, (ly8 as int + 8) as anyptr, luma_w, hev, interior, subedge)
        wp_lf_sub_v((ly as int + 12) as anyptr, (ly8 as int + 12) as anyptr, luma_w, hev, interior, subedge)
        wp_lf_sub_v((lu as int + 4) as anyptr, (lv as int + 4) as anyptr, chroma_w, hev, interior, subedge)
    }
    if mby > 0 {
        wp_lf_mb_h(ly, luma_w, hev, interior, mbedge)
        wp_lf_mb_h2(lu, lv, chroma_w, hev, interior, mbedge)
    }
    if sub {
        wp_lf_sub_h((ly as int + 4 * luma_w) as anyptr, luma_w, hev, interior, subedge)
        wp_lf_sub_h((ly as int + 8 * luma_w) as anyptr, luma_w, hev, interior, subedge)
        wp_lf_sub_h((ly as int + 12 * luma_w) as anyptr, luma_w, hev, interior, subedge)
        wp_lf_sub_h2((lu as int + 4 * chroma_w) as anyptr, (lv as int + 4 * chroma_w) as anyptr, chroma_w, hev, interior, subedge)
    }
}

fn wp_c(int v):int {
    if v < -128 {
        return -128
    }
    if v > 127 {
        return 127
    }
    return v
}

fn wp_u2s(int v):int {
    return v - 128
}

fn wp_s2u(int v):int {
    return wp_c(v) + 128
}

fn wp_diff(int a, int b):int {
    if a > b {
        return a - b
    }
    return b - a
}

// The 16 (or 8) pixels of an edge at `p`: across the edge pixels are `step` apart (p0 at -step, q0 at 0),
// along it `along`. simple_segment_*: the simple filter, `count` 16.
fn wp_simple_edge_scalar(anyptr e, int step, int along, int limit) {
    var i = 0
    for i < 16 {
        var p = (e as int + i * along) as anyptr
        var p1 = wp_ld(p, -2 * step)
        var p0 = wp_ld(p, -step)
        var q0 = wp_ld(p, 0)
        var q1 = wp_ld(p, step)
        if wp_diff(p0, q0) * 2 + wp_diff(p1, q1) / 2 <= limit {
            wp_common_adjust(p, step, true)
        }
        i += 1
    }
}

// common_adjust: the two middle pixels, returning `a`.
fn wp_common_adjust(anyptr p, int step, bool outer_taps):int {
    var p1 = wp_u2s(wp_ld(p, -2 * step))
    var p0 = wp_u2s(wp_ld(p, -step))
    var q0 = wp_u2s(wp_ld(p, 0))
    var q1 = wp_u2s(wp_ld(p, step))
    var outer = 0
    if outer_taps {
        outer = wp_c(p1 - q1)
    }
    var a = wp_c(outer + 3 * (q0 - p0))
    var b = wp_c(a + 3) >> 3
    a = wp_c(a + 4) >> 3
    wp_st(p, 0, wp_s2u(q0 - a))
    wp_st(p, -step, wp_s2u(p0 + b))
    return a
}

fn wp_should_filter(anyptr p, int step, int interior, int edge):bool {
    var p3 = wp_ld(p, -4 * step)
    var p2 = wp_ld(p, -3 * step)
    var p1 = wp_ld(p, -2 * step)
    var p0 = wp_ld(p, -step)
    var q0 = wp_ld(p, 0)
    var q1 = wp_ld(p, step)
    var q2 = wp_ld(p, 2 * step)
    var q3 = wp_ld(p, 3 * step)
    return wp_diff(p0, q0) * 2 + wp_diff(p1, q1) / 2 <= edge && wp_diff(p3, p2) <= interior && wp_diff(p2, p1) <= interior && wp_diff(p1, p0) <= interior && wp_diff(q3, q2) <= interior && wp_diff(q2, q1) <= interior && wp_diff(q1, q0) <= interior
}

fn wp_hev(anyptr p, int step, int threshold):bool {
    return wp_diff(wp_ld(p, -2 * step), wp_ld(p, -step)) > threshold || wp_diff(wp_ld(p, step), wp_ld(p, 0)) > threshold
}

// subblock_filter_*, `count` pixels along the edge.
fn wp_sub_edge_scalar(anyptr e, int step, int along, int count, int hev_threshold, int interior, int edge) {
    var i = 0
    for i < count {
        var p = (e as int + i * along) as anyptr
        if wp_should_filter(p, step, interior, edge) {
            var hv = wp_hev(p, step, hev_threshold)
            var a = (wp_common_adjust(p, step, hv) + 1) >> 1
            if !hv {
                wp_st(p, step, wp_s2u(wp_u2s(wp_ld(p, step)) - a))
                wp_st(p, -2 * step, wp_s2u(wp_u2s(wp_ld(p, -2 * step)) + a))
            }
        }
        i += 1
    }
}

// macroblock_filter_*, `count` pixels along the edge.
fn wp_mb_edge_scalar(anyptr e, int step, int along, int count, int hev_threshold, int interior, int edge) {
    var i = 0
    for i < count {
        var p = (e as int + i * along) as anyptr
        if wp_should_filter(p, step, interior, edge) {
            if !wp_hev(p, step, hev_threshold) {
                var p2 = wp_u2s(wp_ld(p, -3 * step))
                var p1 = wp_u2s(wp_ld(p, -2 * step))
                var p0 = wp_u2s(wp_ld(p, -step))
                var q0 = wp_u2s(wp_ld(p, 0))
                var q1 = wp_u2s(wp_ld(p, step))
                var q2 = wp_u2s(wp_ld(p, 2 * step))
                var w = wp_c(wp_c(p1 - q1) + 3 * (q0 - p0))
                var a = wp_c((27 * w + 63) >> 7)
                wp_st(p, 0, wp_s2u(q0 - a))
                wp_st(p, -step, wp_s2u(p0 + a))
                a = wp_c((18 * w + 63) >> 7)
                wp_st(p, step, wp_s2u(q1 - a))
                wp_st(p, -2 * step, wp_s2u(p1 + a))
                a = wp_c((9 * w + 63) >> 7)
                wp_st(p, 2 * step, wp_s2u(q2 - a))
                wp_st(p, -3 * step, wp_s2u(p2 + a))
            } else {
                wp_common_adjust(p, step, true)
            }
        }
        i += 1
    }
}
