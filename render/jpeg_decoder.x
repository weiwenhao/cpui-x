mod render

import allocator as ac
import libc

// Port of zune-jpeg 0.5.15 (with zune-core 0.5.3's ZCursor reader), the decoder behind cpui's
// Bitmap::from_jpeg, which decodes with DecoderOptions::default() and the RGBA output colorspace.
// This file holds decoder.rs (the header loop and parse_marker_inner), headers.rs (DHT, DQT, SOF, SOS
// and the APP segments), huffman.rs (make_derived_table), components.rs and misc.rs
// (setup_component_params, calculate_padded_width, the default MJPEG tables). jpeg_mcu.x has the
// baseline and progressive decoding (mcu.rs, mcu_prog.rs, bitstream.rs, worker.rs) and jpeg_kernels.x
// the IDCT, upsampling and color conversion (idct, upsampler and color_convert, scalar and NEON).
//
// Only the paths the default options reach are here: strict mode is off, the output always has four
// components, so every component is needed, discard_mcu_block and the Luma output never run, and
// coeff stays 1. The metadata the headers carry (EXIF, XMP, ICC, IPTC, gain maps) is read past as
// zune-jpeg reads it, with the same errors, but not kept, as from_jpeg does not use it.
//
// Errors are the strings of DecodeErrors' Display (its Debug): Format and FormatStatic print their
// text Debug-quoted, the others a prefix and the text.

// ColorSpace, of the input
pub const JPEG_CS_YCBCR = 0
pub const JPEG_CS_LUMA = 1
pub const JPEG_CS_RGB = 2
pub const JPEG_CS_CMYK = 3
pub const JPEG_CS_YCCK = 4
pub const JPEG_CS_MULTIBAND = 5

// SampleRatios
const JP_SR_NONE = 0
const JP_SR_H = 1
const JP_SR_V = 2
const JP_SR_HV = 3
const JP_SR_GENERIC = 4

// McuContinuation, and -1 for an error
const JP_MC_OK = 0
const JP_MC_ANOTHER_SOS = 1
const JP_MC_INTER_SCAN = 2
const JP_MC_TERMINATE = 3

// misc.rs UN_ZIGZAG: zig-zag order to natural order, with 16 entries of 63 past the end.
[int; 80] jp_un_zigzag = [
    0, 1, 8, 16, 9, 2, 3, 10,
    17, 24, 32, 25, 18, 11, 4, 5,
    12, 19, 26, 33, 40, 48, 41, 34,
    27, 20, 13, 6, 7, 14, 21, 28,
    35, 42, 49, 56, 57, 50, 43, 36,
    29, 22, 15, 23, 30, 37, 44, 51,
    58, 59, 52, 45, 38, 31, 39, 46,
    53, 60, 61, 54, 47, 55, 62, 63,
    63, 63, 63, 63, 63, 63, 63, 63,
    63, 63, 63, 63, 63, 63, 63, 63]

// A Vec<i16>: `len` elements at `p`.
type jp_buf_t = struct {
    anyptr p
    int len
}

// huffman.rs HuffmanTable; ac_lookup is only filled for AC tables.
type jp_huff_t = struct {
    [i32; 18] maxcode
    [i32; 18] offset
    [i32; 512] lookup
    [i16; 512] ac_lookup
    [u8; 256] values
}

// The code lengths (bits[1..=16]) and symbols of a DHT table.
type jp_dht_t = struct {
    [u8; 17] bits
    [u8; 256] vals
}

type jp_huff_work_t = struct {
    [u8; 257] huff_size
    [u32; 257] huff_code
    [i16; 512] fast
}

type jp_qt_t = struct {
    [i32; 64] v
}

// components.rs Components
type jp_comp_t = struct {
    // ComponentID: 0 Y, 1 Cb, 2 Cr, 3 Q
    int component_id
    int vertical_sample
    int horizontal_sample
    int dc_huff_table
    int ac_huff_table
    int quantization_table_number
    [i32; 64] quantization_table
    i32 dc_pred
    // the SampleRatios set_upsampling chose, which also picks the up-sampler
    int sample_ratio
    int sr_h
    int sr_v
    int width_stride
    int id
    jp_buf_t raw_coeff
    jp_buf_t upsample_dest
    jp_buf_t row_up
    jp_buf_t row
    jp_buf_t first_row_upsample_dest
    int idct_pos
    int x
    int y
    int fix_an_annoying_bug
}

// bitstream.rs BitStream. The marker is its byte (Marker::from_u8 maps every byte to a marker).
type jp_bits_t = struct {
    u64 buffer
    u64 aligned_buffer
    u8 bits_left
    bool has_marker
    int marker
    i16 successive_low_mask
    int spec_start
    int spec_end
    i32 eob_run
    int overread_by
    bool seen_eoi
}

// decoder.rs JpegDecoder over a ZCursor of `len` bytes at `data`.
pub type jpeg_decoder_t = struct {
    anyptr data
    int len
    // ZCursor's position, which a skip may move past the end
    int pos
    // why decode_headers or decode failed
    string error
    // ImageInfo
    int width
    int height
    int info_components
    int info_sample_ratio
    int info_sr_h
    int info_sr_v
    [jp_qt_t; 4] qt_tables
    [bool; 4] qt_present
    [jp_huff_t; 4] dc_huffman_tables
    [bool; 4] dc_present
    [jp_huff_t; 4] ac_huffman_tables
    [bool; 4] ac_present
    [jp_comp_t; 4] components
    int ncomp
    int h_max
    int v_max
    int mcu_width
    int mcu_height
    int mcu_x
    int mcu_y
    bool is_interleaved
    int input_colorspace
    // n of ColorSpace::MultiBand(n)
    int multiband
    bool is_progressive
    int spec_start
    int spec_end
    int succ_high
    int succ_low
    int num_scans
    bool scan_subsampled
    [int; 4] z_order
    int restart_interval
    u64 todo
    bool headers_decoded
    bool seen_sof
    bool is_mjpeg
    int coeff
    // the marker an McuContinuation::InterScanMarker carries
    int inter_scan_marker
}

// ---------------------------------------------------------------------------
// memory
// ---------------------------------------------------------------------------

#inline always
fn jp_u8(anyptr p, int i):int {
    return (*((p as int + i) as anyptr as ptr<u8>)) as int
}

#inline always
fn jp_get(anyptr p, int i):i16 {
    return *((p as int + i * 2) as anyptr as ptr<i16>)
}

#inline always
fn jp_set(anyptr p, int i, i16 v) {
    *((p as int + i * 2) as anyptr as ptr<i16>) = v
}

#inline always
fn jp_get32(anyptr p, int i):i32 {
    return *((p as int + i * 4) as anyptr as ptr<i32>)
}

#inline always
fn jp_set32(anyptr p, int i, i32 v) {
    *((p as int + i * 4) as anyptr as ptr<i32>) = v
}

#inline always
fn jp_set8(anyptr p, int i, u8 v) {
    *((p as int + i) as anyptr as ptr<u8>) = v
}

// vec![v; n]
fn jp_buf_fill(ptr<jp_buf_t> self, int n, i16 v) {
    if self.p != null {
        libc.free(self.p)
    }
    self.p = libc.calloc((n + 8) as u64, 2)
    self.len = n
    if v != 0 {
        for i in 0..n {
            jp_set(self.p, i, v)
        }
    }
}

// Vec::resize(n, 0)
fn jp_buf_resize(ptr<jp_buf_t> self, int n) {
    if n == self.len {
        return
    }
    var q = libc.calloc((n + 8) as u64, 2)
    var keep = self.len
    if n < keep {
        keep = n
    }
    if keep > 0 {
        libc.memmove(q, self.p, (keep * 2) as u64)
    }
    if self.p != null {
        libc.free(self.p)
    }
    self.p = q
    self.len = n
}

fn jp_buf_release(ptr<jp_buf_t> self) {
    if self.p != null {
        libc.free(self.p)
    }
    self.p = null
    self.len = 0
}

// ---------------------------------------------------------------------------
// error text
// ---------------------------------------------------------------------------

type jp_msg_t = struct {
    [u8; 400] b
    int n
}

fn jp_msg_t.c(*self, int ch) {
    if self.n < 400 {
        self.b[self.n] = ch as u8
        self.n += 1
    }
}

fn jp_msg_t.s(*self, string t) {
    var i = 0
    for i < t.len() {
        self.c(t[i] as int)
        i += 1
    }
}

// {} of an integer
fn jp_msg_t.i(*self, int v) {
    var x = v
    if x < 0 {
        self.c(45)
        x = -x
    }
    [u8; 24] digits = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var n = 0
    for true {
        digits[n] = (48 + x % 10) as u8
        n += 1
        x = x / 10
        if x == 0 {
            break
        }
    }
    for n > 0 {
        n -= 1
        self.c(digits[n] as int)
    }
}

// {:X} of a non-negative integer
fn jp_msg_t.x(*self, int v) {
    var x = v
    [u8; 24] digits = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var n = 0
    for true {
        var d = x % 16
        if d < 10 {
            digits[n] = (48 + d) as u8
        } else {
            digits[n] = (55 + d) as u8
        }
        n += 1
        x = x / 16
        if x == 0 {
            break
        }
    }
    for n > 0 {
        n -= 1
        self.c(digits[n] as int)
    }
}

fn jp_msg_t.text(*self):string {
    return string.alloc(&ac.heap, &self.b[0] as anyptr, self.n)
}

// {:?} of the text: in quotes, with ", \ and the control characters escaped as Rust escapes them
fn jp_msg_t.quoted(*self):string {
    var q = jp_msg_t{}
    q.c(34)
    for i in 0..self.n {
        var ch = self.b[i] as int
        if ch == 34 || ch == 92 {
            q.c(92)
            q.c(ch)
        } else if ch == 10 {
            q.c(92)
            q.c(110)
        } else if ch == 13 {
            q.c(92)
            q.c(114)
        } else if ch == 9 {
            q.c(92)
            q.c(116)
        } else {
            q.c(ch)
        }
    }
    q.c(34)
    return q.text()
}

// DecodeErrors::Format / FormatStatic
fn jpeg_decoder_t.fail(*self, string text):bool {
    var m = jp_msg_t{}
    m.s(text)
    self.error = m.quoted()
    return false
}

fn jpeg_decoder_t.fail_quoted(*self, ptr<jp_msg_t> m):bool {
    self.error = m.quoted()
    return false
}

// the variants that print a prefix and their text unquoted
fn jpeg_decoder_t.fail_plain(*self, ptr<jp_msg_t> m):bool {
    self.error = m.text()
    return false
}

// DecodeErrors::IoErrors(ZByteIoError::NotEnoughBytes(found, expected))
fn jpeg_decoder_t.fail_io(*self, int found, int expected):bool {
    var m = jp_msg_t{}
    m.s('I/O errors Not enough bytes, expected ')
    m.i(expected)
    m.s(' but found ')
    m.i(found)
    m.c(10)
    self.error = m.text()
    return false
}

fn jpeg_decoder_t.fail_huffman(*self, string text):bool {
    var m = jp_msg_t{}
    m.s('Error decoding huffman values: ')
    m.s(text)
    return self.fail_plain(&m)
}

fn jpeg_decoder_t.fail_exhausted(*self):bool {
    self.error = 'Exhausted data in the image'
    return false
}

// ---------------------------------------------------------------------------
// ZReader over ZCursor (zune-core's std readers)
// ---------------------------------------------------------------------------

// read_u8_err: the byte, or -1 with the error set
fn jpeg_decoder_t.u8e(*self):int {
    if self.pos < self.len {
        var v = jp_u8(self.data, self.pos)
        self.pos += 1
        return v
    }
    self.fail_io(0, 1)
    return -1
}

// get_u16_be_err: the big-endian u16, or -1 with the error set
fn jpeg_decoder_t.u16e(*self):int {
    var left = self.len - self.pos
    if left >= 2 {
        var v = (jp_u8(self.data, self.pos) << 8) | jp_u8(self.data, self.pos + 1)
        self.pos += 2
        return v
    }
    if left < 0 {
        left = 0
    }
    self.fail_io(left, 2)
    return -1
}

// read_u8: 0 at the end, where the position stays
fn jpeg_decoder_t.u8n(*self):int {
    if self.pos < self.len {
        var v = jp_u8(self.data, self.pos)
        self.pos += 1
        return v
    }
    return 0
}

// get_u16_be: reads what is there of the two bytes, the missing ones as 0
fn jpeg_decoder_t.u16n(*self):int {
    var hi = 0
    var lo = 0
    if self.pos < self.len {
        hi = jp_u8(self.data, self.pos)
        self.pos += 1
        if self.pos < self.len {
            lo = jp_u8(self.data, self.pos)
            self.pos += 1
        }
    }
    return (hi << 8) | lo
}

// read_exact_bytes: all n bytes, or the error with the position kept
fn jpeg_decoder_t.read_exact(*self, anyptr dst, int n):bool {
    if n == 0 {
        return true
    }
    var left = self.len - self.pos
    if left >= n {
        libc.memmove(dst, (self.data as int + self.pos) as anyptr, n as u64)
        self.pos += n
        return true
    }
    if left < 0 {
        left = 0
    }
    return self.fail_io(left, n)
}

// peek_at(position, n)'s error: whether n bytes follow `position` bytes on
fn jpeg_decoder_t.peek_ok(*self, int position, int n):bool {
    if n == 0 {
        return true
    }
    var left = self.len - self.pos - position
    if left >= n {
        return true
    }
    if left < 0 {
        left = 0
    }
    return self.fail_io(left, n)
}

// whether the bytes at the position are `s`, then a NUL when `nul`; peek_ok has checked they are there
fn jpeg_decoder_t.peek_eq(*self, string s, bool nul):bool {
    for i in 0..s.len() {
        if jp_u8(self.data, self.pos + i) != (s[i] as int) {
            return false
        }
    }
    if nul && jp_u8(self.data, self.pos + s.len()) != 0 {
        return false
    }
    return true
}

// ---------------------------------------------------------------------------
// the decoder
// ---------------------------------------------------------------------------

// JpegDecoder::new_with_options(ZCursor::new(bytes), options) with the default options and RGBA out.
pub fn jpeg_decoder_new(anyptr data, int len):ptr<jpeg_decoder_t> {
    ptr<jpeg_decoder_t> d = libc.calloc(1, @sizeof(jpeg_decoder_t) as u64) as ptr<jpeg_decoder_t>
    d.data = data
    d.len = len
    d.error = ''
    d.h_max = 1
    d.v_max = 1
    d.input_colorspace = JPEG_CS_YCBCR
    d.todo = 0x7fffffff as u64
    d.coeff = 1
    return d
}

pub fn jpeg_decoder_t.free(*self) {
    for k in 0..4 {
        ptr<jp_comp_t> c = &self.components[k]
        jp_buf_release(&c.raw_coeff)
        jp_buf_release(&c.upsample_dest)
        jp_buf_release(&c.row_up)
        jp_buf_release(&c.row)
        jp_buf_release(&c.first_row_upsample_dest)
    }
    libc.free(self as anyptr)
}

// ColorSpace::num_components of the input colorspace
fn jpeg_decoder_t.input_components(*self):int {
    var cs = self.input_colorspace
    if cs == JPEG_CS_LUMA {
        return 1
    }
    if cs == JPEG_CS_CMYK || cs == JPEG_CS_YCCK {
        return 4
    }
    if cs == JPEG_CS_MULTIBAND {
        return self.multiband
    }
    return 3
}

// decode_headers_internal: the markers up to the first SOS
pub fn jpeg_decoder_t.decode_headers(*self):bool {
    if self.headers_decoded {
        return true
    }
    var magic = self.u16e()
    if magic < 0 {
        return false
    }
    if magic != 0xffd8 {
        var m = jp_msg_t{}
        m.s('Error parsing image. Illegal start bytes:')
        m.x(magic)
        return self.fail_plain(&m)
    }
    var last_byte = 0
    for true {
        var m = self.u8e()
        if m < 0 {
            return false
        }
        // fill bytes (0xFF) or stuffing (0) between 0xFF and the marker
        if (m == 0xff || m == 0) && last_byte == 0xff {
            for m == 0xff || m == 0 {
                last_byte = m
                m = self.u8e()
                if m < 0 {
                    return false
                }
            }
        }
        if last_byte == 0xff {
            if !self.parse_marker_inner(m) {
                return false
            }
            if m == 0xda {
                self.headers_decoded = true
                // jpegli marks RGB images with the component ids 'R', 'G' and 'B'
                if self.ncomp == 3 && self.components[0].id == 82 && self.components[1].id == 71 && self.components[2].id == 66 {
                    self.input_colorspace = JPEG_CS_RGB
                }
                return true
            }
        }
        last_byte = m
    }
    return false
}

// parse_marker_inner(Marker::from_u8(m))
fn jpeg_decoder_t.parse_marker_inner(*self, int m):bool {
    if m == 0xc0 || m == 0xc1 || m == 0xc2 {
        if m == 0xc2 {
            self.is_progressive = true
        }
        return self.parse_start_of_frame()
    }
    if m == 0xe0 {
        var length = self.u16e()
        if length < 0 {
            return false
        }
        if length < 2 {
            return self.fail_marker_length(length)
        }
        if length > 5 {
            [u8; 5] buffer = [0, 0, 0, 0, 0]
            if !self.read_exact(&buffer[0] as anyptr, 5) {
                return false
            }
            if buffer[0] == 65 && buffer[1] == 86 && buffer[2] == 73 && buffer[3] == 49 && buffer[4] == 0 {
                self.is_mjpeg = true
            }
            length -= 5
        }
        if length > 2 {
            self.pos += length - 2
        }
        return true
    }
    if m == 0xe1 {
        return self.parse_app1()
    }
    if m == 0xe2 {
        return self.parse_app2()
    }
    if m == 0xdb {
        return self.parse_dqt()
    }
    if m == 0xc4 {
        return self.parse_huffman()
    }
    if m == 0xda {
        return self.parse_sos()
    }
    if m == 0xd9 {
        return self.fail('Premature End of image')
    }
    if m == 0xcc {
        return self.fail('Parsing of the following header `DAC` is not supported,cannot continue')
    }
    if m == 0xdc {
        return self.fail('Parsing of the following header `DNL` is not supported,cannot continue')
    }
    if m == 0xdd {
        var length = self.u16e()
        if length < 0 {
            return false
        }
        if length != 4 {
            return self.fail('Bad DRI length, Corrupt JPEG')
        }
        var interval = self.u16e()
        if interval < 0 {
            return false
        }
        self.restart_interval = interval
        self.todo = interval as u64
        return true
    }
    if m == 0xee {
        return self.parse_app14()
    }
    if m == 0xed {
        return self.parse_app13()
    }
    var length = self.u16e()
    if length < 0 {
        return false
    }
    if length < 2 {
        return self.fail_marker_length(length)
    }
    self.pos += length - 2
    return true
}

fn jpeg_decoder_t.fail_marker_length(*self, int length):bool {
    var m = jp_msg_t{}
    m.s('Found a marker with invalid length:')
    m.i(length)
    m.c(10)
    return self.fail_quoted(&m)
}

// ---------------------------------------------------------------------------
// headers.rs
// ---------------------------------------------------------------------------

// B.2.4.2 Huffman table-specification syntax
fn jpeg_decoder_t.parse_huffman(*self):bool {
    var length = self.u16e()
    if length < 0 {
        return false
    }
    if length < 2 {
        return self.fail('Invalid Huffman length in image')
    }
    var dht_length = length - 2
    var src = jp_dht_t{}
    for dht_length > 16 {
        var ht_info = self.u8e()
        if ht_info < 0 {
            return false
        }
        var dc_or_ac = (ht_info >> 4) & 15
        var index = ht_info & 15
        if index >= 4 {
            var m = jp_msg_t{}
            m.s('Error decoding huffman values: Invalid DHT index ')
            m.i(index)
            m.s(', expected between 0 and 3')
            return self.fail_plain(&m)
        }
        if dc_or_ac > 1 {
            var m = jp_msg_t{}
            m.s('Error decoding huffman values: Invalid DHT position ')
            m.i(dc_or_ac)
            m.s(', should be 0 or 1')
            return self.fail_plain(&m)
        }
        src.bits[0] = 0
        if !self.read_exact(&src.bits[1] as anyptr, 16) {
            return false
        }
        dht_length -= 17
        var symbols_sum = 0
        for i in 1..17 {
            symbols_sum += src.bits[i] as int
        }
        if symbols_sum > 256 {
            return self.fail('Encountered Huffman table with excessive length in DHT')
        }
        if symbols_sum > dht_length {
            var m = jp_msg_t{}
            m.s('Error decoding huffman values: Excessive Huffman table of length ')
            m.i(symbols_sum)
            m.s(' found when header length is ')
            m.i(dht_length)
            return self.fail_plain(&m)
        }
        dht_length -= symbols_sum
        for i in 0..256 {
            src.vals[i] = 0
        }
        if !self.read_exact(&src.vals[0] as anyptr, symbols_sum) {
            return false
        }
        if dc_or_ac == 0 {
            ptr<jp_huff_t> table = &self.dc_huffman_tables[index]
            if !table.build(&src, true) {
                return self.fail_huffman('Bad Huffman Table')
            }
            self.dc_present[index] = true
        } else {
            ptr<jp_huff_t> table = &self.ac_huffman_tables[index]
            if !table.build(&src, false) {
                return self.fail_huffman('Bad Huffman Table')
            }
            self.ac_present[index] = true
        }
    }
    if dht_length > 0 {
        return self.fail('Bogus Huffman table definition')
    }
    return true
}

// HuffmanTable::new and make_derived_table; false for a bad table.
fn jp_huff_t.build(*self, ptr<jp_dht_t> src, bool is_dc):bool {
    for i in 0..512 {
        self.lookup[i] = (10 << 9) as i32
        self.ac_lookup[i] = 0
    }
    for i in 0..18 {
        self.maxcode[i] = 0
        self.offset[i] = 0
    }
    for i in 0..256 {
        self.values[i] = src.vals[i]
    }
    var w = jp_huff_work_t{}
    var p = 0
    for l in 1..17 {
        var count = src.bits[l] as int
        for count != 0 {
            w.huff_size[p] = l as u8
            p += 1
            count -= 1
        }
    }
    w.huff_size[p] = 0
    var num_symbols = p
    u32 code = 0
    var si = w.huff_size[0] as int
    p = 0
    for w.huff_size[p] != 0 {
        for (w.huff_size[p] as int) == si {
            w.huff_code[p] = code
            code += 1
            p += 1
        }
        self.maxcode[si] = (code << ((16 - si) as u32)) as i32
        if (code as i32) >= ((1 as i32) << (si as i32)) {
            return false
        }
        code = code << 1
        si += 1
    }
    p = 0
    for l in 0..17 {
        if src.bits[l] == 0 {
            self.maxcode[l] = -1
        } else {
            self.offset[l] = (p as i32) - (w.huff_code[p] as i32)
            p += src.bits[l] as int
        }
    }
    self.offset[17] = 0
    self.maxcode[17] = 0xfffff
    p = 0
    for l in 1..10 {
        var count = src.bits[l] as int
        for k in 0..count {
            var look_bits = (w.huff_code[p] as int) << (9 - l)
            var reps = 1 << (9 - l)
            for r in 0..reps {
                self.lookup[look_bits] = ((l << 9) | (self.values[p] as int)) as i32
                look_bits += 1
            }
            p += 1
        }
    }
    if !is_dc {
        for i in 0..512 {
            w.fast[i] = 255
        }
        for i in 0..num_symbols {
            var s = w.huff_size[i] as int
            if s <= 9 {
                var c = (w.huff_code[i] as int) << (9 - s)
                var m = 1 << (9 - s)
                for j in 0..m {
                    w.fast[c + j] = i as i16
                }
            }
        }
        for i in 0..512 {
            var fast_v = w.fast[i] as int
            if fast_v < 255 {
                var rs = self.values[fast_v] as int
                var run = (rs >> 4) & 15
                var mag_bits = rs & 15
                var len = w.huff_size[fast_v] as int
                if mag_bits != 0 && len + mag_bits <= 9 {
                    var k = ((i << len) & 511) >> (9 - mag_bits)
                    var m = 1 << (mag_bits - 1)
                    if k < m {
                        k += (-1 << mag_bits) + 1
                    }
                    if k >= -128 && k <= 127 {
                        self.ac_lookup[i] = ((k << 8) + (run << 4) + (len + mag_bits)) as i16
                    }
                }
            }
        }
    }
    if is_dc {
        for i in 0..num_symbols {
            if self.values[i] > 15 {
                return false
            }
        }
    }
    return true
}

// B.2.4.1 Quantization table-specification syntax
fn jpeg_decoder_t.parse_dqt(*self):bool {
    var length = self.u16e()
    if length < 0 {
        return false
    }
    if length < 2 {
        return self.fail('Invalid DQT length. Length should be greater than 2')
    }
    var qt_length = length - 2
    [u8; 64] raw = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var table = jp_qt_t{}
    for qt_length > 0 {
        var qt_info = self.u8e()
        if qt_info < 0 {
            return false
        }
        var precision = qt_info >> 4
        var table_position = qt_info & 15
        var precision_value = 64 * (precision + 1)
        if precision_value + 1 > qt_length {
            var m = jp_msg_t{}
            m.s('Error parsing DQT segment. Reason:Invalid QT table bytes left :')
            m.i(qt_length)
            m.s('. Too small to construct a valid qt table which should be ')
            m.i(precision_value + 1)
            m.s(' long')
            return self.fail_plain(&m)
        }
        if precision == 0 {
            if !self.read_exact(&raw[0] as anyptr, 64) {
                return false
            }
            qt_length -= precision_value + 1
            for i in 0..64 {
                table.v[jp_un_zigzag[i]] = raw[i] as i32
            }
        } else if precision == 1 {
            for i in 0..64 {
                var v = self.u16e()
                if v < 0 {
                    return false
                }
                table.v[jp_un_zigzag[i]] = v as i32
            }
            qt_length -= precision_value + 1
        } else {
            var m = jp_msg_t{}
            m.s('Error parsing DQT segment. Reason:Expected QT precision value of either 0 or 1, found ')
            m.i(precision)
            return self.fail_plain(&m)
        }
        if table_position >= 4 {
            var m = jp_msg_t{}
            m.s('Error parsing DQT segment. Reason:Too large table position for QT :')
            m.i(table_position)
            m.s(', expected between 0 and 3')
            return self.fail_plain(&m)
        }
        for i in 0..64 {
            self.qt_tables[table_position].v[i] = table.v[i]
        }
        self.qt_present[table_position] = true
    }
    return true
}

fn jpeg_decoder_t.fail_sof(*self, ptr<jp_msg_t> reason):bool {
    var m = jp_msg_t{}
    m.s('Error parsing SOF segment. Reason:')
    for i in 0..reason.n {
        m.c(reason.b[i] as int)
    }
    return self.fail_plain(&m)
}

fn jpeg_decoder_t.fail_sos(*self, ptr<jp_msg_t> reason):bool {
    var m = jp_msg_t{}
    m.s('Error parsing SOS Segment. Reason:')
    for i in 0..reason.n {
        m.c(reason.b[i] as int)
    }
    return self.fail_plain(&m)
}

// B.2.2 Frame header syntax
fn jpeg_decoder_t.parse_start_of_frame(*self):bool {
    if self.seen_sof {
        var r = jp_msg_t{}
        r.s('Two Start of Frame Markers')
        return self.fail_sof(&r)
    }
    var length = self.u16e()
    if length < 0 {
        return false
    }
    var dt_precision = self.u8e()
    if dt_precision < 0 {
        return false
    }
    if dt_precision != 8 {
        var r = jp_msg_t{}
        r.s('The library can only parse 8-bit images, the image has ')
        r.i(dt_precision)
        r.s(' bits of precision')
        return self.fail_sof(&r)
    }
    var img_height = self.u16e()
    if img_height < 0 {
        return false
    }
    self.height = img_height
    var img_width = self.u16e()
    if img_width < 0 {
        return false
    }
    self.width = img_width
    if img_width > 16384 {
        var m = jp_msg_t{}
        m.s('Image width ')
        m.i(img_width)
        m.s(' greater than width limit 16384. If use `set_limits` if you want to support huge images')
        return self.fail_quoted(&m)
    }
    if img_height > 16384 {
        var m = jp_msg_t{}
        m.s('Image height ')
        m.i(img_height)
        m.s(' greater than height limit 16384. If use `set_limits` if you want to support huge images')
        return self.fail_quoted(&m)
    }
    if img_width == 0 || img_height == 0 {
        self.error = 'Image width or height is set to zero, cannot continue'
        return false
    }
    var num_components = self.u8e()
    if num_components < 0 {
        return false
    }
    if num_components == 0 {
        var r = jp_msg_t{}
        r.s('Number of components cannot be zero.')
        return self.fail_sof(&r)
    }
    var expected = 8 + 3 * num_components
    if length != expected {
        var r = jp_msg_t{}
        r.s('Length of start of frame differs from expected ')
        r.i(expected)
        r.s(',value is ')
        r.i(length)
        return self.fail_sof(&r)
    }
    if num_components == 1 {
        self.input_colorspace = JPEG_CS_LUMA
    }
    if num_components == 4 && self.input_colorspace == JPEG_CS_YCBCR {
        self.input_colorspace = JPEG_CS_CMYK
    }
    self.info_components = num_components
    [u8; 3] temp = [0, 0, 0]
    for pos in 0..num_components {
        if !self.read_exact(&temp[0] as anyptr, 3) {
            return false
        }
        // Components::from(temp, pos)
        if pos > 3 {
            var m = jp_msg_t{}
            m.s('Unknown component id found,')
            m.i(pos)
            m.s(', expected value between 1 and 4')
            return self.fail_quoted(&m)
        }
        var horizontal_sample = (temp[1] >> 4) as int
        var vertical_sample = (temp[1] & 15) as int
        if horizontal_sample > 4 {
            var m = jp_msg_t{}
            m.s('Bogus Horizontal Sampling Factor ')
            m.i(horizontal_sample)
            return self.fail_quoted(&m)
        }
        if vertical_sample > 4 {
            var m = jp_msg_t{}
            m.s('Bogus Vertical Sampling Factor ')
            m.i(vertical_sample)
            return self.fail_quoted(&m)
        }
        var qt_number = temp[2] as int
        if qt_number >= 4 {
            var m = jp_msg_t{}
            m.s('Too large quantization number :')
            m.i(qt_number)
            m.s(', expected value between 0 and 4')
            return self.fail_quoted(&m)
        }
        if horizontal_sample == 0 || horizontal_sample == 3 {
            var m = jp_msg_t{}
            m.s('Horizontal sample is not a power of two(')
            m.i(horizontal_sample)
            m.s(') cannot decode')
            return self.fail_quoted(&m)
        }
        if vertical_sample == 0 {
            return self.fail('Vertical sample is zero')
        }
        ptr<jp_comp_t> c = &self.components[pos]
        c.component_id = pos
        c.vertical_sample = vertical_sample
        c.horizontal_sample = horizontal_sample
        c.quantization_table_number = qt_number
        c.dc_huff_table = 0
        c.ac_huff_table = 0
        c.dc_pred = 0
        c.width_stride = horizontal_sample
        c.id = temp[0] as int
        c.idct_pos = 0
        c.x = 0
        c.y = 0
        c.sample_ratio = JP_SR_NONE
        c.fix_an_annoying_bug = 1
        self.ncomp = pos + 1
    }
    self.seen_sof = true
    var h_max = 1
    var v_max = 1
    for k in 0..self.ncomp {
        if self.components[k].horizontal_sample > h_max {
            h_max = self.components[k].horizontal_sample
        }
        if self.components[k].vertical_sample > v_max {
            v_max = self.components[k].vertical_sample
        }
    }
    self.info_sample_ratio = jp_sample_ratio(h_max, v_max)
    self.info_sr_h = h_max
    self.info_sr_v = v_max
    return true
}

fn jp_sample_ratio(int h, int v):int {
    if h == 1 && v == 1 {
        return JP_SR_NONE
    }
    if h == 1 && v == 2 {
        return JP_SR_V
    }
    if h == 2 && v == 1 {
        return JP_SR_H
    }
    if h == 2 && v == 2 {
        return JP_SR_HV
    }
    return JP_SR_GENERIC
}

// SampleRatios::sample
fn jp_sample_count(int ratio, int h, int v):int {
    if ratio == JP_SR_HV {
        return 4
    }
    if ratio == JP_SR_V || ratio == JP_SR_H {
        return 2
    }
    if ratio == JP_SR_GENERIC {
        return h * v
    }
    return 1
}

// Start of scan
fn jpeg_decoder_t.parse_sos(*self):bool {
    var ls = self.u16e()
    if ls < 0 {
        return false
    }
    var ns = self.u8e()
    if ns < 0 {
        return false
    }
    [int; 5] seen = [-1, -1, -1, -1, -1]
    self.num_scans = ns
    var smallest_size = 6 + 2 * ns
    if ls != smallest_size {
        var r = jp_msg_t{}
        r.s('Bad SOS length ')
        r.i(ls)
        r.s(',corrupt jpeg')
        return self.fail_sos(&r)
    }
    if ns < 1 || ns >= 5 {
        var r = jp_msg_t{}
        r.s('Invalid number of components in start of scan ')
        r.i(ns)
        r.s(', expected in range 1..5')
        return self.fail_sos(&r)
    }
    if self.info_components == 0 {
        return self.fail('Error decoding SOF Marker, Number of components cannot be zero.')
    }
    self.scan_subsampled = false
    for i in 0..ns {
        var id = self.u8e()
        if id < 0 {
            return false
        }
        for s in 0..5 {
            if seen[s] == id {
                var r = jp_msg_t{}
                r.s('Duplicate ID ')
                r.i(id)
                r.s(' seen twice in the same component')
                return self.fail_sof(&r)
            }
        }
        seen[i] = id
        var y = self.u8e()
        if y < 0 {
            return false
        }
        var j = 0
        for j < self.info_components {
            if self.components[j].id == id {
                break
            }
            j += 1
        }
        if j == self.info_components {
            var r = jp_msg_t{}
            r.s('Invalid component id ')
            r.i(id)
            r.s(', expected one one of [')
            for k in 0..self.ncomp {
                if k > 0 {
                    r.s(', ')
                }
                r.i(self.components[k].id)
            }
            r.s(']')
            return self.fail_sof(&r)
        }
        ptr<jp_comp_t> c = &self.components[j]
        c.dc_huff_table = (y >> 4) & 15
        c.ac_huff_table = y & 15
        self.z_order[i] = j
        if c.vertical_sample != 1 || c.horizontal_sample != 1 {
            self.scan_subsampled = true
        }
    }
    var ss = self.u8e()
    if ss < 0 {
        return false
    }
    self.spec_start = ss
    var se = self.u8e()
    if se < 0 {
        return false
    }
    self.spec_end = se
    var bit_approx = self.u8e()
    if bit_approx < 0 {
        return false
    }
    self.succ_high = bit_approx >> 4
    if self.spec_end > 63 {
        var r = jp_msg_t{}
        r.s('Invalid Se parameter ')
        r.i(self.spec_end)
        r.s(', range should be 0-63')
        return self.fail_sos(&r)
    }
    if self.spec_start > 63 {
        var r = jp_msg_t{}
        r.s('Invalid Ss parameter ')
        r.i(self.spec_start)
        r.s(', range should be 0-63')
        return self.fail_sos(&r)
    }
    if self.succ_high > 13 {
        // zune-jpeg prints the Al of the scan before
        var r = jp_msg_t{}
        r.s('Invalid Ah parameter ')
        r.i(self.succ_low)
        r.s(', range should be 0-13')
        return self.fail_sos(&r)
    }
    self.succ_low = bit_approx & 15
    if self.succ_low > 13 {
        var r = jp_msg_t{}
        r.s('Invalid Al parameter ')
        r.i(self.succ_low)
        r.s(', range should be 0-13')
        return self.fail_sos(&r)
    }
    return true
}

// The APP13 (IPTC) segment
fn jpeg_decoder_t.parse_app13(*self):bool {
    var length = self.u16n()
    if length < 2 {
        return self.fail('Too small APP13 length')
    }
    length -= 2
    if length > 14 {
        if !self.peek_ok(0, 14) {
            return false
        }
        if self.peek_eq('Photoshop 3.0', true) {
            self.pos += 14
            length -= 14
            if !self.peek_ok(0, length) {
                return false
            }
        }
    }
    self.pos += length
    return true
}

// The Adobe APP14 segment, whose transform says the colorspace
fn jpeg_decoder_t.parse_app14(*self):bool {
    var length = self.u16n()
    if length < 2 {
        return self.fail('Too small APP14 length')
    }
    if !self.peek_ok(0, 5) {
        return false
    }
    if self.peek_eq('Adobe', false) {
        if length < 14 {
            return self.fail('Too short of a length for App14 segment')
        }
        self.pos += 11
        var transform = self.u8n()
        if transform == 0 {
            self.input_colorspace = JPEG_CS_CMYK
        } else if transform == 1 {
            self.input_colorspace = JPEG_CS_YCBCR
        } else if transform == 2 {
            self.input_colorspace = JPEG_CS_YCCK
        } else {
            var m = jp_msg_t{}
            m.s('Unknown Adobe colorspace ')
            m.i(transform)
            return self.fail_quoted(&m)
        }
        length -= 14
    } else {
        length -= 2
    }
    self.pos += length
    return true
}

// The APP1 segment: EXIF, XMP or extended XMP
fn jpeg_decoder_t.parse_app1(*self):bool {
    var length = self.u16n()
    if length < 2 {
        return self.fail('Too small app1 length')
    }
    length -= 2
    var exif = 0
    if length > 6 {
        exif = self.peek_match(6, 'Exif', true)
        if exif == 1 && jp_u8(self.data, self.pos + 5) != 0 {
            exif = 0
        }
    }
    if exif < 0 {
        return false
    }
    if exif == 1 {
        self.pos += 6
        length -= 6
        if !self.peek_ok(0, length) {
            return false
        }
        self.pos += length
        return true
    }
    var xmp = 0
    if length > 29 {
        xmp = self.peek_match(29, 'http://ns.adobe.com/xap/1.0/', true)
    }
    if xmp < 0 {
        return false
    }
    if xmp == 1 {
        self.pos += 29
        length -= 29
        if !self.peek_ok(0, length) {
            return false
        }
        self.pos += length
        return true
    }
    var extended = 0
    if length > 35 {
        extended = self.peek_match(35, 'http://ns.adobe.com/xmp/extension/', true)
    }
    if extended < 0 {
        return false
    }
    if extended == 1 {
        self.pos += 35
        length -= 35
        if length < 40 {
            return self.fail('Too small Extended XMP segment')
        }
        if !self.peek_ok(0, 40) {
            return false
        }
        if !self.peek_ok(40, length - 40) {
            return false
        }
    }
    self.pos += length
    return true
}

// peek_at(0, n)? == prefix (and a NUL): 1 when it is, 0 when not, -1 when the n bytes are not there
fn jpeg_decoder_t.peek_match(*self, int n, string prefix, bool nul):int {
    if !self.peek_ok(0, n) {
        return -1
    }
    if self.peek_eq(prefix, nul) {
        return 1
    }
    return 0
}

// The APP2 segment: ICC profile, gain map metadata or MPF
fn jpeg_decoder_t.parse_app2(*self):bool {
    var length = self.u16n()
    if length < 2 {
        return self.fail('Too small app2 segment')
    }
    length -= 2
    var icc = 0
    if length > 14 {
        icc = self.peek_match(12, 'ICC_PROFILE', true)
    }
    if icc < 0 {
        return false
    }
    if icc == 1 {
        length -= 12
        self.pos += 12
        self.u8n()
        self.u8n()
        length -= 2
        if !self.peek_ok(0, length) {
            return false
        }
        self.pos += length
        return true
    }
    var gain = 0
    if length > 28 {
        gain = self.peek_match(28, 'urn:iso:std:iso:ts:21496:-1', true)
    }
    if gain < 0 {
        return false
    }
    if gain == 1 {
        length -= 28
        self.pos += 28
        if length == 4 {
            self.u16n()
            self.u16n()
            length -= 4
        } else if length > 4 {
            if !self.peek_ok(0, length) {
                return false
            }
            self.pos += length
            length = 0
        }
        self.pos += length
        return true
    }
    var mpf = 0
    if length > 4 {
        mpf = self.peek_match(4, 'MPF', true)
    }
    if mpf < 0 {
        return false
    }
    if mpf == 1 {
        length -= 4
        self.pos += 4
        if !self.peek_ok(0, length) {
            return false
        }
        self.pos += length
        length = 0
    }
    self.pos += length
    return true
}

// ---------------------------------------------------------------------------
// misc.rs
// ---------------------------------------------------------------------------

fn jpeg_decoder_t.setup_component_params(*self):bool {
    var img_width = self.width
    var img_height = self.height
    if self.ncomp == 3 && self.input_colorspace == JPEG_CS_CMYK {
        self.input_colorspace = JPEG_CS_RGB
    }
    for k in 0..self.ncomp {
        ptr<jp_comp_t> c = &self.components[k]
        if c.horizontal_sample > self.h_max {
            self.h_max = c.horizontal_sample
        }
        if c.vertical_sample > self.v_max {
            self.v_max = c.vertical_sample
        }
        self.mcu_width = self.h_max * 8
        self.mcu_height = self.v_max * 8
        self.mcu_x = (self.width + self.mcu_width - 1) / self.mcu_width
        self.mcu_y = (self.height + self.mcu_height - 1) / self.mcu_height
        if self.h_max != 1 || self.v_max != 1 {
            self.is_interleaved = true
        }
        if !self.qt_present[c.quantization_table_number] {
            var m = jp_msg_t{}
            m.s('Error parsing DQT segment. Reason:No quantization table for component ')
            if c.component_id == 0 {
                m.s('Y')
            } else if c.component_id == 1 {
                m.s('Cb')
            } else if c.component_id == 2 {
                m.s('Cr')
            } else {
                m.s('Q')
            }
            return self.fail_plain(&m)
        }
        c.x = (img_width * c.horizontal_sample + self.h_max - 1) / self.h_max
        c.y = (img_height * c.horizontal_sample + self.h_max - 1) / self.v_max
        for i in 0..64 {
            c.quantization_table[i] = self.qt_tables[c.quantization_table_number].v[i]
        }
        c.width_stride = c.width_stride * self.mcu_x * 8
    }
    if self.ncomp > 0 && (self.components[0].horizontal_sample == 2 || self.components[0].vertical_sample == 2) {
        for k in 1..self.ncomp {
            ptr<jp_comp_t> c = &self.components[k]
            if c.horizontal_sample != 1 || c.vertical_sample != 1 {
                c.fix_an_annoying_bug = 2
            }
        }
    }
    if self.is_mjpeg {
        self.fill_default_mjpeg_tables()
    }
    if self.input_components() > self.ncomp {
        if self.input_colorspace == JPEG_CS_YCCK {
            self.input_colorspace = JPEG_CS_YCBCR
        } else if self.ncomp > 0 {
            self.input_colorspace = JPEG_CS_MULTIBAND
            self.multiband = self.ncomp
        }
    }
    return true
}

fn jp_padded_width(int actual_width, int ratio, int h):int {
    if ratio == JP_SR_NONE || ratio == JP_SR_V {
        return ((actual_width + 7) / 8) * 8
    }
    if ratio == JP_SR_H || ratio == JP_SR_HV {
        return ((actual_width + 15) / 16) * 16
    }
    var unit = h * 8
    var less = unit - 1
    if less < 0 {
        less = 0
    }
    return ((actual_width + less) / unit) * unit
}


fn jpeg_decoder_t.fill_default_mjpeg_tables(*self) {
    var t = jp_dht_t{}
    if !self.dc_present[0] {
        [u8; 17] bits = [0, 0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0]
        for i in 0..17 {
            t.bits[i] = bits[i]
        }
        for i in 0..256 {
            t.vals[i] = 0
        }
        for i in 0..12 {
            t.vals[i] = i as u8
        }
        ptr<jp_huff_t> table = &self.dc_huffman_tables[0]
        table.build(&t, true)
        self.dc_present[0] = true
    }
    if !self.dc_present[1] {
        [u8; 17] bits = [0, 0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0]
        for i in 0..17 {
            t.bits[i] = bits[i]
        }
        for i in 0..256 {
            t.vals[i] = 0
        }
        for i in 0..12 {
            t.vals[i] = i as u8
        }
        ptr<jp_huff_t> table = &self.dc_huffman_tables[1]
        table.build(&t, true)
        self.dc_present[1] = true
    }
    if !self.ac_present[0] {
        [u8; 17] bits = [0, 0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 0x7d]
        for i in 0..17 {
            t.bits[i] = bits[i]
        }
        for i in 0..256 {
            t.vals[i] = 0
        }
        [u8; 162] v = [
            0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06, 0x13,
            0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xA1, 0x08, 0x23, 0x42,
            0xB1, 0xC1, 0x15, 0x52, 0xD1, 0xF0, 0x24, 0x33, 0x62, 0x72, 0x82, 0x09, 0x0A,
            0x16, 0x17, 0x18, 0x19, 0x1A, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x34, 0x35,
            0x36, 0x37, 0x38, 0x39, 0x3A, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49, 0x4A,
            0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59, 0x5A, 0x63, 0x64, 0x65, 0x66, 0x67,
            0x68, 0x69, 0x6A, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79, 0x7A, 0x83, 0x84,
            0x85, 0x86, 0x87, 0x88, 0x89, 0x8A, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98,
            0x99, 0x9A, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xB2, 0xB3,
            0xB4, 0xB5, 0xB6, 0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7,
            0xC8, 0xC9, 0xCA, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDA, 0xE1,
            0xE2, 0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9, 0xEA, 0xF1, 0xF2, 0xF3, 0xF4,
            0xF5, 0xF6, 0xF7, 0xF8, 0xF9, 0xFA]
        for i in 0..162 {
            t.vals[i] = v[i]
        }
        ptr<jp_huff_t> table = &self.ac_huffman_tables[0]
        table.build(&t, false)
        self.ac_present[0] = true
    }
    if !self.ac_present[1] {
        [u8; 17] bits = [0, 0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 0x77]
        for i in 0..17 {
            t.bits[i] = bits[i]
        }
        for i in 0..256 {
            t.vals[i] = 0
        }
        [u8; 162] v = [
            0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, 0x31, 0x06, 0x12, 0x41, 0x51,
            0x07, 0x61, 0x71, 0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91, 0xA1, 0xB1,
            0xC1, 0x09, 0x23, 0x33, 0x52, 0xF0, 0x15, 0x62, 0x72, 0xD1, 0x0A, 0x16, 0x24,
            0x34, 0xE1, 0x25, 0xF1, 0x17, 0x18, 0x19, 0x1A, 0x26, 0x27, 0x28, 0x29, 0x2A,
            0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49,
            0x4A, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59, 0x5A, 0x63, 0x64, 0x65, 0x66,
            0x67, 0x68, 0x69, 0x6A, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79, 0x7A, 0x82,
            0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89, 0x8A, 0x92, 0x93, 0x94, 0x95, 0x96,
            0x97, 0x98, 0x99, 0x9A, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA,
            0xB2, 0xB3, 0xB4, 0xB5, 0xB6, 0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3, 0xC4, 0xC5,
            0xC6, 0xC7, 0xC8, 0xC9, 0xCA, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9,
            0xDA, 0xE2, 0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9, 0xEA, 0xF2, 0xF3, 0xF4,
            0xF5, 0xF6, 0xF7, 0xF8, 0xF9, 0xFA]
        for i in 0..162 {
            t.vals[i] = v[i]
        }
        ptr<jp_huff_t> table = &self.ac_huffman_tables[1]
        table.build(&t, false)
        self.ac_present[1] = true
    }
}

// decoder.rs set_upsampling
fn jpeg_decoder_t.set_upsampling(*self) {
    if self.h_max == self.v_max && self.h_max == 1 {
        return
    }
    for k in 0..self.ncomp {
        ptr<jp_comp_t> c = &self.components[k]
        var hs = self.h_max / c.horizontal_sample
        var vs = self.v_max / c.vertical_sample
        if hs == 1 && vs == 1 {
            c.sample_ratio = JP_SR_NONE
        } else if hs == 2 && vs == 1 {
            c.sample_ratio = JP_SR_H
        } else if hs == 1 && vs == 2 {
            c.sample_ratio = JP_SR_V
        } else if hs == 2 && vs == 2 {
            c.sample_ratio = JP_SR_HV
        } else {
            c.sample_ratio = JP_SR_GENERIC
        }
        c.sr_h = hs
        c.sr_v = vs
        // setup_upsample_scanline
        var sample = jp_sample_count(c.sample_ratio, hs, vs)
        jp_buf_fill(&c.row, c.width_stride * c.vertical_sample, 0)
        jp_buf_fill(&c.row_up, c.width_stride * c.vertical_sample, 0)
        jp_buf_fill(&c.first_row_upsample_dest, c.vertical_sample * c.width_stride * sample, 128)
        jp_buf_fill(&c.upsample_dest, c.width_stride * sample * c.fix_an_annoying_bug * 8, 0)
    }
}

// mcu_prog.rs reset_params: a grayscale image with a down-sampled component
fn jpeg_decoder_t.reset_params(*self) {
    self.h_max = 1
    self.v_max = 1
    self.info_sample_ratio = JP_SR_NONE
    self.is_interleaved = false
    self.components[0].vertical_sample = 1
    self.components[0].width_stride = ((self.width + 7) / 8) * 8
    self.components[0].horizontal_sample = 1
}

// decode_into: the RGBA pixels, width × height × 4 bytes at `out`, which are zero.
pub fn jpeg_decoder_t.decode_into(*self, anyptr out, int out_len):bool {
    if !self.decode_headers() {
        return false
    }
    var ok = false
    if self.is_progressive {
        ok = self.decode_mcu_ycbcr_progressive(out, out_len)
    } else {
        ok = self.decode_mcu_ycbcr_baseline(out, out_len)
    }
    if ok {
        self.error = ''
    }
    return ok
}
