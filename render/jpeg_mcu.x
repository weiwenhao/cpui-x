mod render

import libc

// Port of zune-jpeg 0.5.15's bitstream.rs (BitStream), mcu.rs (baseline decoding and post_process),
// mcu_prog.rs (progressive decoding) and worker.rs (color_convert and upsample). See jpeg_decoder.x.

// Four Vec<i16>, or four slices of them.
type jp_bufs4_t = struct {
    [jp_buf_t; 4] b
}

fn jp_bufs4_release(ptr<jp_bufs4_t> s) {
    for k in 0..4 {
        jp_buf_release(&s.b[k])
    }
}

// Marker::UNKNOWN: the bytes Marker::from_u8 does not name
fn jp_marker_unknown(int m):bool {
    if m == 0xfe || m == 0xc0 || m == 0xc1 || m == 0xc2 || m == 0xc4 || m == 0xcc {
        return false
    }
    if m >= 0xd0 && m <= 0xdd {
        return false
    }
    if m == 0xe0 || m == 0xe1 || m == 0xe2 || m == 0xed || m == 0xee {
        return false
    }
    return true
}

// Marker::APP(_): the APP markers Marker::from_u8 names
fn jp_marker_app(int m):bool {
    return m == 0xe0 || m == 0xe1 || m == 0xe2 || m == 0xed || m == 0xee
}

fn jp_component_name(ptr<jp_msg_t> m, int id) {
    if id == 0 {
        m.s('Y')
    } else if id == 1 {
        m.s('Cb')
    } else if id == 2 {
        m.s('Cr')
    } else {
        m.s('Q')
    }
}

// ---------------------------------------------------------------------------
// bitstream.rs
// ---------------------------------------------------------------------------

fn jp_bits_t.reset(*self) {
    self.bits_left = 0
    self.has_marker = false
    self.marker = 0
    self.buffer = 0
    self.aligned_buffer = 0
    self.eob_run = 0
}

// refill: at least 32 bits in the buffer, stopping at a marker
fn jp_bits_t.refill(*self, ptr<jpeg_decoder_t> d):bool {
    if self.bits_left >= 32 {
        return true
    }
    // a marker or EOI was seen: pad with zeros
    if self.has_marker || self.seen_eoi {
        self.buffer = self.buffer << 32
        self.bits_left += 32
        self.aligned_buffer = self.buffer << ((64 - (self.bits_left as int)) as u64)
        return true
    }
    if self.overread_by > 0 {
        if self.bits_left == 0 {
            return d.fail_exhausted()
        }
        return true
    }
    // four bytes at once when none is 0xFF
    var at = d.pos
    if d.len - at >= 4 {
        var b0 = jp_u8(d.data, at)
        var b1 = jp_u8(d.data, at + 1)
        var b2 = jp_u8(d.data, at + 2)
        var b3 = jp_u8(d.data, at + 3)
        if b0 != 255 && b1 != 255 && b2 != 255 && b3 != 255 {
            d.pos = at + 4
            self.bits_left += 32
            self.buffer = (self.buffer << 32) | (((b0 << 24) | (b1 << 16) | (b2 << 8) | b3) as u64)
            self.aligned_buffer = self.buffer << ((64 - (self.bits_left as int)) as u64)
            return true
        }
    }
    for n in 0..4 {
        var byte = d.u8n()
        if d.pos >= d.len {
            self.overread_by += 1
        }
        self.buffer = (self.buffer << 8) | (byte as u64)
        self.bits_left += 8
        if byte == 0xff {
            var next = d.u8n()
            if next != 0 {
                for next == 0xff {
                    next = d.u8n()
                }
                if next != 0 {
                    self.buffer = self.buffer >> 8
                    self.bits_left -= 8
                    if self.bits_left != 0 {
                        self.aligned_buffer = self.buffer << ((64 - (self.bits_left as int)) as u64)
                    }
                    self.marker = next
                    self.has_marker = true
                    if jp_marker_unknown(next) {
                        return d.fail('Unknown marker in bit stream')
                    }
                    if next == 0xd9 {
                        self.buffer = self.buffer << 8
                        self.bits_left += 8
                        self.aligned_buffer = self.buffer << ((64 - (self.bits_left as int)) as u64)
                    }
                    return true
                }
            }
        }
    }
    self.aligned_buffer = self.buffer << ((64 - (self.bits_left as int)) as u64)
    return true
}

#inline always
fn jp_bits_t.drop_bits(*self, int n) {
    if (self.bits_left as int) > n {
        self.bits_left = self.bits_left - (n as u8)
    } else {
        self.bits_left = 0
    }
    self.aligned_buffer = self.aligned_buffer << (n as u64)
}

// get_bits: rotates the bits in; bits_left wraps when fewer are left, as in zune-jpeg
#inline always
fn jp_bits_t.get_bits(*self, int n):int {
    if n == 0 {
        return 0
    }
    u64 a = self.aligned_buffer
    a = (a << (n as u64)) | (a >> ((64 - n) as u64))
    self.aligned_buffer = a
    self.bits_left = self.bits_left - (n as u8)
    return (a & (((1 as u64) << (n as u64)) - 1)) as int
}

#inline always
fn jp_bits_t.get_bit(*self):int {
    var k = (self.aligned_buffer >> 63) as int
    self.drop_bits(1)
    return k
}

// huff_extend on get_bits' i32: (x) + (((x - (1 << (s - 1))) >> 31) & ((-1 << s) + 1)), the shifts of
// an i32 by s & 31 as in a release build
#inline always
fn jp_extend(int x, int s):int {
    i32 xi = x as i32
    i32 one = 1
    i32 half = one << (((s - 1) & 31) as i32)
    i32 sign = (xi - half) >> 31
    i32 minus = -1
    i32 adj = (minus << ((s & 31) as i32)) + 1
    return (xi + (sign & adj)) as int
}

// decode_huff!: the symbol of the lookup entry of the next 9 bits, or -1 with the error set
fn jp_bits_t.huff(*self, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, int entry):int {
    var code_length = entry >> 9
    var symbol = entry & 511
    if code_length > 9 {
        symbol = (self.aligned_buffer >> 48) as int
        for code_length < 17 {
            if symbol < (t.maxcode[code_length] as int) {
                break
            }
            code_length += 1
        }
        if code_length == 17 {
            var m = jp_msg_t{}
            m.s('Bad Huffman Code 0x')
            m.x(symbol)
            m.s(', corrupt JPEG')
            d.fail_quoted(&m)
            return -1
        }
        symbol = symbol >> (16 - code_length)
        symbol = t.values[(symbol + (t.offset[code_length] as int)) & 255] as int
    }
    if code_length > (self.bits_left as int) {
        var m = jp_msg_t{}
        m.s('Code length ')
        m.i(code_length)
        m.s('  more than bits left ')
        m.i(self.bits_left as int)
        d.fail_quoted(&m)
        return -1
    }
    self.drop_bits(code_length)
    return symbol
}

// decode_dc: adds the DC difference to the component's prediction
fn jp_bits_t.decode_dc(*self, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, ptr<jp_comp_t> c):bool {
    if self.bits_left < 32 {
        if !self.refill(d) {
            return false
        }
    }
    var symbol = self.huff(d, t, t.lookup[(self.aligned_buffer >> 55) as int] as int)
    if symbol < 0 {
        return false
    }
    if symbol != 0 {
        var r = self.get_bits(symbol)
        symbol = jp_extend(r, symbol)
    }
    c.dc_pred = c.dc_pred + (symbol as i32)
    return true
}

// decode_mcu_block: the dequantized coefficients of a block into `block` (64 i32, zero where none),
// and the zig-zag position after the last one, or -1 with the error set
fn jp_bits_t.decode_mcu_block(*self, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> dc, ptr<jp_huff_t> ac, ptr<jp_comp_t> c, anyptr block):int {
    if self.bits_left < 1 && self.has_marker {
        d.fail('No more bytes left in stream before marker')
        return -1
    }
    return jp_decode_block(self, d, dc, ac, c, block)
}

#target arm64
fn jp_decode_block(ptr<jp_bits_t> b, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> dc, ptr<jp_huff_t> ac, ptr<jp_comp_t> c, anyptr block):int {
    var zz = &jp_un_zigzag[0] as anyptr
    var resume = 0
    var sym = 0
    for true {
        var got = jp_decode_block_asm(b as anyptr, d as anyptr, dc as anyptr, ac as anyptr, c as anyptr, block, zz, resume, sym)
        if got >= 0 {
            return got
        }
        var code = -1 - got
        var payload = code >> 2
        var step = code & 3
        if step == 0 {
            if !b.refill(d) {
                return -1
            }
            resume = payload * 4 + 1
        } else if step == 1 {
            var t = ac
            if payload == 0 {
                t = dc
            }
            sym = b.huff(d, t, t.lookup[(b.aligned_buffer >> 55) as int] as int)
            if sym < 0 {
                return -1
            }
            resume = payload * 4 + 2
        } else {
            sym = jp_extend(b.get_bits(payload), payload)
            resume = 3
        }
    }
    return -1
}

#target amd64, riscv64
fn jp_decode_block(ptr<jp_bits_t> b, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> dc, ptr<jp_huff_t> ac, ptr<jp_comp_t> c, anyptr block):int {
    if !b.decode_dc(d, dc, c) {
        return -1
    }
    jp_set32(block, 0, c.dc_pred * c.quantization_table[0])
    var pos = 1
    for pos < 64 {
        if !b.refill(d) {
            return -1
        }
        var look = (b.aligned_buffer >> 55) as int
        var fast_ac = ac.ac_lookup[look] as int
        if fast_ac != 0 {
            pos += (fast_ac >> 4) & 15
            var zz = pos
            if zz > 63 {
                zz = 63
            }
            var t_pos = jp_un_zigzag[zz] & 63
            jp_set32(block, t_pos, ((fast_ac >> 8) as i32) * c.quantization_table[t_pos])
            b.drop_bits(fast_ac & 15)
            pos += 1
        } else {
            var symbol = b.huff(d, ac, ac.lookup[look] as int)
            if symbol < 0 {
                return -1
            }
            var r = symbol >> 4
            symbol = symbol & 15
            if symbol != 0 {
                pos += r
                var bits = b.get_bits(symbol)
                var v = jp_extend(bits, symbol)
                var t_pos = jp_un_zigzag[pos & 63] & 63
                jp_set32(block, t_pos, (v as i32) * c.quantization_table[t_pos])
                pos += 1
            } else if r != 15 {
                return pos
            } else {
                pos += 16
            }
        }
    }
    return 64
}

fn jp_bits_t.decode_prog_dc_first(*self, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, anyptr block, ptr<jp_comp_t> c):bool {
    if !self.decode_dc(d, t, c) {
        return false
    }
    jp_set(block, 0, (c.dc_pred as i16) * self.successive_low_mask)
    return true
}

fn jp_bits_t.decode_prog_dc_refine(*self, ptr<jpeg_decoder_t> d, anyptr block):bool {
    if self.bits_left < 1 {
        if !self.refill(d) {
            return false
        }
        if self.bits_left < 1 {
            return d.fail('Marker found where not expected in refine bit')
        }
    }
    if self.get_bit() == 1 {
        jp_set(block, 0, jp_get(block, 0) + self.successive_low_mask)
    }
    return true
}

fn jp_bits_t.decode_mcu_ac_first(*self, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, anyptr block):bool {
    var bit = self.successive_low_mask
    var k = self.spec_start
    for true {
        if !self.refill(d) {
            return false
        }
        var look = (self.aligned_buffer >> 55) as int
        var fac = t.ac_lookup[look] as int
        if fac != 0 {
            k += (fac >> 4) & 15
            var zz = k
            if zz > 63 {
                zz = 63
            }
            jp_set(block, jp_un_zigzag[zz] & 63, ((fac >> 8) as i16) * bit)
            self.drop_bits(fac & 15)
            k += 1
        } else {
            var symbol = self.huff(d, t, t.lookup[look] as int)
            if symbol < 0 {
                return false
            }
            var r = symbol >> 4
            symbol = symbol & 15
            if symbol != 0 {
                k += r
                var rb = self.get_bits(symbol)
                symbol = jp_extend(rb, symbol)
                jp_set(block, jp_un_zigzag[k & 63] & 63, (symbol as i16) * bit)
                k += 1
            } else {
                if r != 15 {
                    var run = 1 << r
                    run += self.get_bits(r)
                    self.eob_run = (run - 1) as i32
                    break
                }
                k += 16
            }
        }
        if k > self.spec_end {
            break
        }
    }
    return true
}

fn jp_bits_t.decode_mcu_ac_refine(*self, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, anyptr block):bool {
    return jp_ac_refine(self, d, t, block)
}

// What jp_ac_refine_asm keeps across a step it leaves to the nax code
type jp_refine_t = struct {
    int k
    int r
    int sym
}

#target arm64
fn jp_ac_refine(ptr<jp_bits_t> b, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, anyptr block):bool {
    var zz = &jp_un_zigzag[0] as anyptr
    var st = jp_refine_t{}
    var mode = 0
    var sym = 0
    for true {
        var got = jp_ac_refine_asm(b as anyptr, d as anyptr, t as anyptr, block, zz, &st as anyptr, mode, sym)
        if got >= 0 {
            return true
        }
        var step = -1 - got
        if step <= 3 {
            if !b.refill(d) {
                return false
            }
            mode = step + 1
        } else if step == 4 {
            sym = b.huff(d, t, t.lookup[(b.aligned_buffer >> 55) as int] as int)
            if sym < 0 {
                return false
            }
            mode = 5
        } else {
            return d.fail('Marker found where not expected in refine bit')
        }
    }
    return false
}

#target amd64, riscv64
fn jp_ac_refine(ptr<jp_bits_t> b, ptr<jpeg_decoder_t> d, ptr<jp_huff_t> t, anyptr block):bool {
    var bit = b.successive_low_mask
    var k = b.spec_start
    if b.eob_run == 0 {
        for true {
            if !b.refill(d) {
                return false
            }
            var symbol = b.huff(d, t, t.lookup[(b.aligned_buffer >> 55) as int] as int)
            if symbol < 0 {
                return false
            }
            var r = symbol >> 4
            symbol = symbol & 15
            if symbol == 0 {
                if r != 15 {
                    var run = 1 << r
                    run += b.get_bits(r)
                    b.eob_run = run as i32
                    break
                }
            } else {
                if b.get_bit() == 1 {
                    symbol = bit as int
                } else {
                    symbol = -(bit as int)
                }
            }
            if k <= b.spec_end {
                for true {
                    var zi = jp_un_zigzag[k & 63] & 63
                    var coefficient = jp_get(block, zi)
                    if coefficient != 0 {
                        if b.bits_left < 1 {
                            if !b.refill(d) {
                                return false
                            }
                            if b.bits_left < 1 && b.has_marker {
                                return d.fail('Marker found where not expected in refine bit')
                            }
                        }
                        if b.get_bit() == 1 && (coefficient & bit) == 0 {
                            if coefficient > 0 {
                                jp_set(block, zi, coefficient + bit)
                            } else {
                                jp_set(block, zi, coefficient - bit)
                            }
                        }
                    } else {
                        r -= 1
                        if r < 0 {
                            break
                        }
                    }
                    if k == b.spec_end {
                        break
                    }
                    k += 1
                }
            }
            if symbol != 0 {
                jp_set(block, jp_un_zigzag[k & 63] & 63, symbol as i16)
            }
            k += 1
            if k > b.spec_end {
                break
            }
        }
    }
    if b.eob_run > 0 {
        var nonzero = false
        for i in 1..64 {
            if jp_get(block, i) != 0 {
                nonzero = true
            }
        }
        if nonzero {
            if !b.refill(d) {
                return false
            }
            for k <= b.spec_end {
                var zi = jp_un_zigzag[k & 63] & 63
                var coefficient = jp_get(block, zi)
                if coefficient != 0 {
                    if b.get_bit() == 1 {
                        if (coefficient & bit) == 0 {
                            if coefficient >= 0 {
                                jp_set(block, zi, coefficient + bit)
                            } else {
                                jp_set(block, zi, coefficient - bit)
                            }
                        }
                    }
                }
                if b.bits_left < 1 {
                    if !b.refill(d) {
                        return false
                    }
                }
                k += 1
            }
        }
        b.eob_run -= 1
    }
    return true
}

// mcu_prog.rs get_marker: the next marker, or -1 with the error set
fn jpeg_decoder_t.get_marker(*self, ptr<jp_bits_t> stream):int {
    if stream.has_marker {
        stream.has_marker = false
        return stream.marker
    }
    for self.pos < self.len {
        var marker = self.u8e()
        if marker == 255 {
            var r = self.u8e()
            if r < 0 {
                return -1
            }
            for r == 0xff {
                r = self.u8e()
                if r < 0 {
                    return -1
                }
            }
            if r != 0 {
                return r
            }
        }
    }
    self.fail_exhausted()
    return -1
}

// ---------------------------------------------------------------------------
// mcu.rs
// ---------------------------------------------------------------------------

fn jpeg_decoder_t.check_tables(*self):bool {
    for k in 0..self.ncomp {
        ptr<jp_comp_t> c = &self.components[k]
        if c.dc_huff_table >= 4 || !self.dc_present[c.dc_huff_table] {
            var m = jp_msg_t{}
            if c.dc_huff_table >= 4 {
                m.s('Error decoding huffman values: No Huffman DC table for component ')
                jp_component_name(&m, c.component_id)
                m.s(' ')
            } else {
                m.s('Error decoding huffman values: No DC table for component ')
                jp_component_name(&m, c.component_id)
            }
            return self.fail_plain(&m)
        }
        if c.ac_huff_table >= 4 || !self.ac_present[c.ac_huff_table] {
            var m = jp_msg_t{}
            if c.ac_huff_table >= 4 {
                m.s('Error decoding huffman values: No Huffman AC table for component ')
                jp_component_name(&m, c.component_id)
                m.s(' ')
            } else {
                m.s('Error decoding huffman values: No AC table for component ')
                jp_component_name(&m, c.component_id)
            }
            return self.fail_plain(&m)
        }
    }
    return true
}

// Where zune-jpeg would panic (an index out of bounds) from_jpeg does not return; any error stands in.
fn jpeg_decoder_t.fail_panic(*self):bool {
    return self.fail('internal error: zune-jpeg panics on this image')
}

fn jp_fill_128(anyptr pixels, int plen, int from) {
    if from < plen {
        libc.memset((pixels as int + from) as anyptr, 128, (plen - from) as u64)
    }
}

fn jpeg_decoder_t.decode_mcu_ycbcr_baseline(*self, anyptr pixels, int plen):bool {
    if !self.setup_component_params() {
        return false
    }
    if !self.check_tables() {
        return false
    }
    var mcu_width = 0
    var mcu_height = 0
    if self.is_interleaved {
        self.set_upsampling()
        mcu_width = self.mcu_x
        mcu_height = self.mcu_y
    } else {
        mcu_width = (self.width + 7) / 8
        mcu_height = (self.height + 7) / 8
    }
    if self.input_colorspace == JPEG_CS_LUMA && self.is_interleaved {
        self.reset_params()
        mcu_width = (self.width + 7) / 8
        mcu_height = (self.height + 7) / 8
    }
    var width = self.width
    var padded_width = jp_padded_width(width, self.info_sample_ratio, self.info_sr_h)
    var stream = jp_bits_t{successive_low_mask: 1}
    var tmp = jp_qt_t{}
    for k in 0..self.ncomp {
        ptr<jp_comp_t> c = &self.components[k]
        jp_buf_fill(&c.raw_coeff, c.width_stride * c.vertical_sample * 8, 0)
    }
    var all_components_in_first_scan = self.num_scans == self.ncomp
    var progressive_mcus = jp_bufs4_t{}
    if !all_components_in_first_scan {
        for k in 0..self.ncomp {
            ptr<jp_comp_t> c = &self.components[k]
            jp_buf_fill(&progressive_mcus.b[k], mcu_width * c.vertical_sample * c.horizontal_sample * mcu_height * 64, 0)
        }
    }
    var pixels_written = 0
    var scratch = jp_buf_t{}
    var scratch_size = 0
    if self.is_interleaved {
        for k in 0..self.ncomp {
            if self.components[k].width_stride * 8 > scratch_size {
                scratch_size = self.components[k].width_stride * 8
            }
        }
    }
    jp_buf_fill(&scratch, scratch_size, 0)
    var ok = true
    var done = false
    for !done {
        var again = false
        for i in 0..mcu_height {
            if stream.overread_by > 0 {
                jp_fill_128(pixels, plen, pixels_written)
                break
            }
            var terminate = self.decode_mcu_width(mcu_width, i, &tmp.v[0] as anyptr, &stream, !all_components_in_first_scan, &progressive_mcus)
            if terminate < 0 {
                ok = false
                done = true
                break
            }
            if all_components_in_first_scan {
                if !self.post_process(pixels, plen, i, mcu_height, width, padded_width, &pixels_written, &scratch) {
                    ok = false
                    done = true
                    break
                }
            }
            if terminate == JP_MC_ANOTHER_SOS {
                if all_components_in_first_scan {
                    done = true
                    break
                }
                again = true
                break
            }
            if terminate == JP_MC_INTER_SCAN {
                var found = self.advance_to_next_sos(self.inter_scan_marker, &stream)
                if found < 0 {
                    ok = false
                    done = true
                    break
                }
                if found == 1 {
                    again = true
                }
                break
            }
            if terminate == JP_MC_TERMINATE {
                jp_fill_128(pixels, plen, pixels_written)
                done = true
                break
            }
        }
        if !again {
            break
        }
    }
    if ok && !done && !all_components_in_first_scan {
        ok = self.finish_baseline_decoding(&progressive_mcus, pixels, plen)
    }
    jp_buf_release(&scratch)
    jp_bufs4_release(&progressive_mcus)
    return ok
}

// finish_baseline_decoding: post-processes the components that a scan each decoded
fn jpeg_decoder_t.finish_baseline_decoding(*self, ptr<jp_bufs4_t> block, anyptr pixels, int plen):bool {
    var mcu_height = self.mcu_y
    var width = self.width
    var padded_width = jp_padded_width(width, self.info_sample_ratio, self.info_sr_h)
    var scratch = jp_buf_t{}
    var scratch_size = 0
    if self.is_interleaved {
        // zune-jpeg sizes it by the first component; a larger one only keeps a panic away
        for k in 0..self.ncomp {
            if self.components[k].width_stride * 2 > scratch_size {
                scratch_size = self.components[k].width_stride * 2
            }
        }
    }
    jp_buf_fill(&scratch, scratch_size, 0)
    var pixels_written = 0
    var ok = true
    for i in 0..mcu_height {
        for k in 0..self.ncomp {
            ptr<jp_comp_t> c = &self.components[k]
            var step = block.b[k].len / mcu_height
            if step > c.raw_coeff.len {
                ok = self.fail_panic()
                break
            }
            if step > 0 {
                libc.memmove(c.raw_coeff.p, (block.b[k].p as int + i * step * 2) as anyptr, (step * 2) as u64)
            }
        }
        if !ok {
            break
        }
        if !self.post_process(pixels, plen, i, mcu_height, width, padded_width, &pixels_written, &scratch) {
            ok = false
            break
        }
    }
    jp_buf_release(&scratch)
    return ok
}

// decode_mcu_width / inner_decode_mcu_width: one row of MCUs; an McuContinuation or -1 for an error
fn jpeg_decoder_t.decode_mcu_width(*self, int mcu_width, int mcu_row, anyptr tmp, ptr<jp_bits_t> stream, bool progressive, ptr<jp_bufs4_t> progressive_mcus):int {
    var sampled = self.scan_subsampled
    var clobber_more_than_4x4 = true
    var scan_du_width = mcu_width
    if progressive {
        ptr<jp_comp_t> first = &self.components[self.z_order[0]]
        scan_du_width = (self.width * first.horizontal_sample + self.h_max * 8 - 1) / (self.h_max * 8)
        if self.num_scans > 1 {
            var min_du = -1
            for s in 0..self.num_scans {
                var du = self.components[self.z_order[s]].width_stride / 8
                if min_du < 0 || du < min_du {
                    min_du = du
                }
            }
            if min_du < scan_du_width {
                scan_du_width = min_du
            }
        }
    }
    for j in 0..scan_du_width {
        for s in 0..self.num_scans {
            var k = self.z_order[s]
            ptr<jp_comp_t> c = &self.components[k]
            var dc_index = c.dc_huff_table % 4
            if !self.dc_present[dc_index] {
                self.fail('DC table not found')
                return -1
            }
            var ac_index = c.ac_huff_table % 4
            if !self.ac_present[ac_index] {
                self.fail('AC table not found')
                return -1
            }
            ptr<jp_huff_t> dc_table = &self.dc_huffman_tables[dc_index]
            ptr<jp_huff_t> ac_table = &self.ac_huffman_tables[ac_index]
            var channel = c.raw_coeff.p
            var channel_len = c.raw_coeff.len
            if progressive {
                var offset = mcu_row * c.width_stride * 8 * c.vertical_sample
                if offset >= progressive_mcus.b[k].len {
                    self.fail('Would panic on slice iteration')
                    return -1
                }
                channel = (progressive_mcus.b[k].p as int + offset * 2) as anyptr
                channel_len = progressive_mcus.b[k].len - offset
            }
            var v_count = 1
            var h_count = 1
            if sampled && !progressive {
                v_count = c.vertical_sample
                h_count = c.horizontal_sample
            }
            for v_samp in 0..v_count {
                for h_samp in 0..h_count {
                    var clobber_len = 64
                    if !clobber_more_than_4x4 {
                        clobber_len = 32
                    }
                    libc.memset(tmp, 0, (clobber_len * 4) as u64)
                    var len = stream.decode_mcu_block(self, dc_table, ac_table, c, tmp)
                    if len < 0 {
                        // not strict: stop decoding and keep what was decoded
                        return JP_MC_TERMINATE
                    }
                    clobber_more_than_4x4 = len > 10
                    var idct_position = 0
                    if progressive {
                        idct_position = j * 8
                    } else {
                        idct_position = c.width_stride * v_samp * 8 + ((j * c.horizontal_sample) + h_samp) * 8
                    }
                    if idct_position > channel_len {
                        self.fail_panic()
                        return -1
                    }
                    var out = (channel as int + idct_position * 2) as anyptr
                    var out_len = channel_len - idct_position
                    if len <= 1 {
                        jp_idct_1x1(tmp, out, out_len, c.width_stride)
                    } else if len <= 10 {
                        jp_idct_4x4(tmp, out, out_len, c.width_stride)
                    } else {
                        jp_idct_full(tmp, out, out_len, c.width_stride)
                    }
                }
            }
        }
        self.todo = self.todo - 1
        if self.todo == 0 {
            if !self.handle_rst_main(stream) {
                return -1
            }
            continue
        }
        if stream.has_marker && stream.bits_left == 0 {
            break
        }
    }
    return self.check_stream_marker_after_mcu_width(stream)
}

fn jpeg_decoder_t.check_stream_marker_after_mcu_width(*self, ptr<jp_bits_t> stream):int {
    if !stream.has_marker {
        return JP_MC_OK
    }
    var m = stream.marker
    if m == 0xd9 {
        stream.has_marker = false
        stream.seen_eoi = true
        return JP_MC_OK
    }
    if m >= 0xd0 && m <= 0xd7 {
        if self.todo == 0 {
            self.handle_rst(stream)
        }
        return JP_MC_OK
    }
    if m == 0xda {
        if !self.parse_marker_inner(m) {
            return -1
        }
        stream.reset()
        return JP_MC_ANOTHER_SOS
    }
    if m == 0xc4 || m == 0xdb || m == 0xdd || m == 0xfe || jp_marker_app(m) {
        stream.has_marker = false
        self.inter_scan_marker = m
        return JP_MC_INTER_SCAN
    }
    // a marker within the Huffman stream
    if !self.parse_marker_inner(m) {
        return -1
    }
    stream.reset()
    return JP_MC_TERMINATE
}

// advance_to_next_sos: 1 at a SOS, 0 at EOI, -1 for an error
fn jpeg_decoder_t.advance_to_next_sos(*self, int first_marker, ptr<jp_bits_t> stream):int {
    if !self.parse_marker_inner(first_marker) {
        return -1
    }
    stream.reset()
    for n in 0..64 {
        var marker = self.get_marker(stream)
        if marker < 0 {
            return -1
        }
        if marker == 0xda {
            if !self.parse_marker_inner(marker) {
                return -1
            }
            stream.reset()
            return 1
        }
        if marker == 0xd9 {
            stream.seen_eoi = true
            return 0
        }
        if marker == 0xc4 || marker == 0xdb || marker == 0xdd || marker == 0xfe || jp_marker_app(marker) {
            if !self.parse_marker_inner(marker) {
                return -1
            }
        } else {
            var length = self.u16e()
            if length < 0 {
                return -1
            }
            if length >= 2 {
                self.pos += length - 2
            }
        }
    }
    self.fail('Too many markers between scans (exceeded limit of 64)')
    return -1
}

fn jpeg_decoder_t.handle_rst(*self, ptr<jp_bits_t> stream) {
    self.todo = self.restart_interval as u64
    if stream.has_marker {
        var m = stream.marker
        if m >= 0xd0 && m <= 0xd7 {
            stream.reset()
            for k in 0..self.ncomp {
                self.components[k].dc_pred = 0
            }
        }
    }
}

fn jpeg_decoder_t.handle_rst_main(*self, ptr<jp_bits_t> stream):bool {
    if self.todo == 0 {
        if !stream.refill(self) {
            return false
        }
    }
    if self.todo == 0 && self.restart_interval != 0 && !stream.has_marker && !stream.seen_eoi {
        var marker = self.get_marker(stream)
        if marker >= 0 {
            stream.marker = marker
            stream.has_marker = true
        } else {
            self.error = ''
        }
    }
    if self.todo == 0 {
        self.handle_rst(stream)
    }
    return true
}

// post_process: up-samples and color converts the rows of MCU row i
fn jpeg_decoder_t.post_process(*self, anyptr pixels, int plen, int i, int mcu_height, int width, int padded_width, ptr<int> pixels_written, ptr<jp_buf_t> scratch):bool {
    var px = *pixels_written
    var is_vertically_sampled = false
    for k in 0..self.ncomp {
        var r = self.components[k].sample_ratio
        if r == JP_SR_HV || r == JP_SR_V {
            is_vertically_sampled = true
        }
    }
    var comp_len = self.ncomp
    var samples = jp_bufs4_t{}
    if self.is_interleaved {
        for k in 0..self.ncomp {
            if !self.upsample(&self.components[k], mcu_height, i, scratch, is_vertically_sampled) {
                return false
            }
        }
        if is_vertically_sampled {
            if i > 0 {
                for k in 0..self.ncomp {
                    samples.b[k] = self.components[k].first_row_upsample_dest
                }
                if !self.color_conv(pixels, plen, &px, self.coeff * self.v_max, &samples, comp_len, width, padded_width) {
                    return false
                }
            }
            // keep the last row for the up-sampling of the next MCU row
            for k in 0..self.ncomp {
                ptr<jp_comp_t> c = &self.components[k]
                if c.sample_ratio != JP_SR_H {
                    var size = c.vertical_sample * c.width_stride * jp_sample_count(c.sample_ratio, c.sr_h, c.sr_v)
                    if size > c.raw_coeff.len || size != c.first_row_upsample_dest.len || size == 0 {
                        return self.fail_panic()
                    }
                    var start = c.raw_coeff.len - size
                    libc.memmove(c.first_row_upsample_dest.p, (c.raw_coeff.p as int + start * 2) as anyptr, (size * 2) as u64)
                }
            }
        }
        for k in 0..self.ncomp {
            ptr<jp_comp_t> c = &self.components[k]
            if c.sample_ratio == JP_SR_NONE {
                samples.b[k] = c.raw_coeff
            } else {
                samples.b[k] = c.upsample_dest
            }
        }
        var less = 0
        var last = mcu_height - 1
        if last < 0 {
            last = 0
        }
        if is_vertically_sampled && i != last {
            less = 1
        }
        if !self.color_conv(pixels, plen, &px, (8 - less) * self.coeff * self.v_max, &samples, comp_len, width, padded_width) {
            return false
        }
    } else {
        for k in 0..self.ncomp {
            samples.b[k] = self.components[k].raw_coeff
        }
        var rows = 8 * self.coeff
        if self.info_sample_ratio == JP_SR_GENERIC {
            rows = 8 * self.info_sr_v * self.coeff
        }
        if !self.color_conv(pixels, plen, &px, rows, &samples, comp_len, width, padded_width) {
            return false
        }
    }
    *pixels_written = px
    return true
}

// the color_conv_function closure of post_process: num_iters rows of the samples into the pixels
fn jpeg_decoder_t.color_conv(*self, anyptr pixels, int plen, ptr<int> px, int num_iters, ptr<jp_bufs4_t> samples, int comp_len, int width, int padded_width):bool {
    var stride = width * 4
    var rows = (plen - *px) / stride
    if num_iters < rows {
        rows = num_iters
    }
    var raw = jp_bufs4_t{}
    for pos in 0..rows {
        for j in 0..comp_len {
            if samples.b[j].len < (pos + 1) * padded_width {
                return self.fail('Missing samples')
            }
            raw.b[j].p = (samples.b[j].p as int + pos * padded_width * 2) as anyptr
            raw.b[j].len = padded_width
        }
        if !self.color_convert(&raw, width, (pixels as int + *px) as anyptr) {
            return false
        }
        *px = *px + stride
    }
    return true
}

// blinn_8x8
#inline always
fn jp_blinn(int a, int b):int {
    var t = a * b + 128
    return ((t + (t >> 8)) >> 8) & 255
}

// worker.rs color_convert of one row to RGBA
fn jpeg_decoder_t.color_convert(*self, ptr<jp_bufs4_t> raw, int width, anyptr out):bool {
    var cs = self.input_colorspace
    if cs == JPEG_CS_YCBCR || cs == JPEG_CS_YCCK {
        if raw.b[0].len > 0 && raw.b[1].len > 0 && raw.b[2].len > 0 {
            jp_color_ycbcr_row(raw.b[0].p, raw.b[1].p, raw.b[2].p, raw.b[0].len, width, out)
        }
        if cs == JPEG_CS_YCCK && raw.b[3].len > 0 {
            var n = (width * 3) / 4
            var k = raw.b[3].p
            for x in 0..n {
                var m = (jp_get(k, x) as int) & 255
                for ch in 0..3 {
                    var at = x * 4 + ch
                    jp_set8(out, at, jp_blinn(255 - jp_u8(out, at), m) as u8)
                }
            }
        }
        return true
    }
    if cs == JPEG_CS_CMYK {
        if raw.b[0].len > 0 && raw.b[1].len > 0 && raw.b[2].len > 0 && raw.b[3].len > 0 {
            var n = (width * 4) / 3
            if raw.b[0].len < n {
                n = raw.b[0].len
            }
            for t in 0..n {
                var k = (jp_get(raw.b[3].p, t) as int) & 255
                jp_set8(out, t * 3, jp_blinn((jp_get(raw.b[0].p, t) as int) & 255, k) as u8)
                jp_set8(out, t * 3 + 1, jp_blinn((jp_get(raw.b[1].p, t) as int) & 255, k) as u8)
                jp_set8(out, t * 3 + 2, jp_blinn((jp_get(raw.b[2].p, t) as int) & 255, k) as u8)
            }
        }
        return true
    }
    if cs == JPEG_CS_MULTIBAND {
        if self.multiband != 2 {
            var m = jp_msg_t{}
            m.s('Unknown multiband sample (')
            m.i(self.multiband)
            m.s('), please share sample')
            return self.fail_quoted(&m)
        }
        if raw.b[0].len > 0 && raw.b[1].len > 0 {
            for x in 0..width {
                jp_set8(out, x * 2, jp_get(raw.b[0].p, x) as u8)
                jp_set8(out, x * 2 + 1, jp_get(raw.b[1].p, x) as u8)
            }
        }
        return true
    }
    if cs == JPEG_CS_LUMA {
        if raw.b[0].len > 0 {
            jp_luma_row(raw.b[0].p, width, out)
        }
        return true
    }
    return self.fail('Unimplemented colorspace mapping from RGB to RGBA')
}

// color_convert_ycbcr of one row: 16 pixels at a time, the last 16 again from width - 16
fn jp_color_ycbcr_row(anyptr y, anyptr cb, anyptr cr, int padded_width, int width, anyptr out) {
    if width < 16 {
        var small = jp_qt_t{}
        var n = padded_width
        if n > 16 {
            n = 16
        }
        // y, cb and cr as 16 i16 each in the first 96 bytes; the 64 RGBA bytes after them
        var at = &small.v[0] as anyptr
        for i in 0..n {
            jp_set(at, i, jp_get(y, i))
            jp_set(at, 16 + i, jp_get(cb, i))
            jp_set(at, 32 + i, jp_get(cr, i))
        }
        var temp = (at as int + 96) as anyptr
        jp_ycbcr_to_rgba16(at, (at as int + 32) as anyptr, (at as int + 64) as anyptr, temp)
        libc.memmove(out, temp, (width * 4) as u64)
        return
    }
    jp_ycbcr_to_rgba_row(y, cb, cr, width, out)
}

// convert_luma_to_rgba of one row
#target amd64, riscv64
fn jp_luma_row(anyptr y, int width, anyptr out):int {
    for x in 0..width {
        var c = jp_get(y, x) as u8
        jp_set8(out, x * 4, c)
        jp_set8(out, x * 4 + 1, c)
        jp_set8(out, x * 4 + 2, c)
        jp_set8(out, x * 4 + 3, 255)
    }
    return width
}

// finish_progressive_decoding's dequantization: 64 i16 coefficients times the quantization table into 64 i32
#target arm64
fn jp_dequant(anyptr src, anyptr qt, anyptr dst) {
    jp_dequant_asm(src, qt, dst)
}

#target amd64, riscv64
fn jp_dequant(anyptr src, anyptr qt, anyptr dst) {
    for x in 0..64 {
        jp_set32(dst, x, (jp_get(src, x) as i32) * jp_get32(qt, x))
    }
}

// worker.rs upsample
fn jpeg_decoder_t.upsample(*self, ptr<jp_comp_t> c, int mcu_height, int i, ptr<jp_buf_t> scratch, bool has_vertical_sample):bool {
    var ratio = c.sample_ratio
    var ws = c.width_stride
    if ratio == JP_SR_V || ratio == JP_SR_HV {
        var dest_start = 0
        var stride_bytes_written = ws * jp_sample_count(ratio, c.sr_h, c.sr_v)
        if i > 0 {
            if c.row.len != ws || c.row_up.len != ws || ws > c.raw_coeff.len || stride_bytes_written > c.first_row_upsample_dest.len {
                return self.fail_panic()
            }
            jp_upsample_vh(ratio, c.row.p, c.row_up.p, c.raw_coeff.p, ws, scratch, c.first_row_upsample_dest.p)
        }
        var stride = ws * c.vertical_sample
        var stop_offset = c.raw_coeff.len / ws
        if c.raw_coeff.len != stop_offset * stride {
            return self.fail('Invalid component dimensions, would panic')
        }
        var raw = c.raw_coeff.p
        var last = mcu_height - 1
        if last < 0 {
            last = 0
        }
        for pos in 0..stop_offset {
            var curr = (raw as int + pos * ws * 2) as anyptr
            var row_up = null as anyptr
            var row_down = null as anyptr
            if i == 0 && pos == 0 {
                row_up = (raw as int + pos * stride * 2) as anyptr
                row_down = (raw as int + (pos + 1) * stride * 2) as anyptr
            } else if i > 0 && pos == 0 {
                row_up = c.row.p
                row_down = (raw as int + (pos + 1) * stride * 2) as anyptr
            } else if i == last && pos == stop_offset - 1 {
                row_up = (raw as int + (pos - 1) * stride * 2) as anyptr
                row_down = (raw as int + pos * stride * 2) as anyptr
            } else if pos > 0 && pos < stop_offset - 1 {
                row_up = (raw as int + (pos - 1) * stride * 2) as anyptr
                row_down = (raw as int + (pos + 1) * stride * 2) as anyptr
            } else {
                // the last row of the MCU row: kept, with the one above, for the next MCU row
                libc.memmove(c.row_up.p, (raw as int + (pos - 1) * stride * 2) as anyptr, (stride * 2) as u64)
                libc.memmove(c.row.p, curr, (ws * 2) as u64)
                continue
            }
            if dest_start + stride_bytes_written > c.upsample_dest.len {
                return self.fail_panic()
            }
            jp_upsample_vh(ratio, curr, row_up, row_down, ws, scratch, (c.upsample_dest.p as int + dest_start * 2) as anyptr)
            dest_start += stride_bytes_written
        }
        return true
    }
    if ratio == JP_SR_H {
        jp_buf_resize(&c.upsample_dest, c.raw_coeff.len * 2)
        if has_vertical_sample {
            var length = c.first_row_upsample_dest.len
            if length > c.upsample_dest.len {
                return self.fail_panic()
            }
            if length > 0 {
                var start = c.upsample_dest.len - length
                libc.memmove(c.first_row_upsample_dest.p, (c.upsample_dest.p as int + start * 2) as anyptr, (length * 2) as u64)
            }
        }
        var rows = c.raw_coeff.len / ws
        for r in 0..rows {
            jp_upsample_h((c.raw_coeff.p as int + r * ws * 2) as anyptr, ws, (c.upsample_dest.p as int + r * ws * 4) as anyptr)
        }
        return true
    }
    if ratio == JP_SR_GENERIC {
        var h = c.sr_h
        var v = c.sr_v
        var rows = c.raw_coeff.len / ws
        var out_rows = c.upsample_dest.len / (ws * h * v)
        if out_rows < rows {
            rows = out_rows
        }
        for r in 0..rows {
            for q in 0..v {
                jp_upsample_generic((c.raw_coeff.p as int + r * ws * 2) as anyptr, ws, (c.upsample_dest.p as int + (r * h * v + q * h) * ws * 2) as anyptr, ws * h)
            }
        }
    }
    return true
}

// the V or HV up-sampler
fn jp_upsample_vh(int ratio, anyptr input, anyptr near, anyptr far, int len, ptr<jp_buf_t> scratch, anyptr out) {
    if ratio == JP_SR_V {
        jp_upsample_v(input, near, far, len, out)
    } else {
        jp_upsample_hv(input, near, far, len, scratch.p, out)
    }
}

// ---------------------------------------------------------------------------
// mcu_prog.rs
// ---------------------------------------------------------------------------

fn jpeg_decoder_t.decode_mcu_ycbcr_progressive(*self, anyptr pixels, int plen):bool {
    if !self.setup_component_params() {
        return false
    }
    if self.input_colorspace == JPEG_CS_LUMA && self.is_interleaved {
        self.reset_params()
    }
    if self.is_interleaved {
        self.set_upsampling()
    }
    var mcu_width = 0
    var mcu_height = 0
    if self.is_interleaved {
        mcu_width = self.mcu_x
        mcu_height = self.mcu_y
    } else {
        mcu_width = (self.width + 7) / 8
        mcu_height = (self.height + 7) / 8
    }
    mcu_width = mcu_width * 64
    var block = jp_bufs4_t{}
    var n = self.input_components()
    if n > self.ncomp || n > 4 {
        return self.fail_panic()
    }
    for i in 0..n {
        ptr<jp_comp_t> c = &self.components[i]
        jp_buf_fill(&block.b[i], mcu_width * c.vertical_sample * c.horizontal_sample * mcu_height, 0)
    }
    var stream = jp_bits_t{}
    stream.successive_low_mask = (1 as i16) << (self.succ_low as i16)
    stream.spec_start = self.spec_start
    stream.spec_end = self.spec_end
    var ok = self.decode_progressive_scans(&stream, &block)
    if ok {
        ok = self.finish_progressive_decoding(&block, pixels, plen)
    }
    jp_bufs4_release(&block)
    return ok
}

// the scans of decode_mcu_ycbcr_progressive, up to EOI; an error in entropy-coded data ends them
fn jpeg_decoder_t.decode_progressive_scans(*self, ptr<jp_bits_t> stream, ptr<jp_bufs4_t> block):bool {
    var seen_scans = 1
    if !self.parse_entropy_coded_data(stream, block) {
        self.error = ''
        return true
    }
    if !stream.has_marker {
        return self.fail('Marker missing where expected')
    }
    var marker = stream.marker
    stream.has_marker = false
    for marker != 0xd9 {
        if marker == 0xda {
            if !self.parse_sos() {
                return false
            }
            stream.successive_low_mask = (1 as i16) << (self.succ_low as i16)
            stream.spec_start = self.spec_start
            stream.spec_end = self.spec_end
            if !self.parse_entropy_coded_data(stream, block) {
                self.error = ''
                break
            }
            var next = self.get_marker(stream)
            if next < 0 {
                self.error = ''
                break
            }
            marker = next
            seen_scans += 1
            if seen_scans > 100 {
                return self.fail('Too many scans, exceeded limit of 100')
            }
            stream.reset()
            continue
        }
        if marker >= 0xd0 && marker <= 0xd7 {
            self.handle_rst(stream)
        } else {
            if !self.parse_marker_inner(marker) {
                return false
            }
        }
        var next = self.get_marker(stream)
        if next < 0 {
            self.error = ''
            break
        }
        marker = next
    }
    return true
}

fn jpeg_decoder_t.reset_prog_params(*self, ptr<jp_bits_t> stream) {
    stream.reset()
    for k in 0..self.ncomp {
        self.components[k].dc_pred = 0
    }
    if self.restart_interval != 0 {
        self.todo = self.restart_interval as u64
    } else {
        self.todo = 0xffffffffffffffff as u64
    }
}

fn jpeg_decoder_t.parse_entropy_coded_data(*self, ptr<jp_bits_t> stream, ptr<jp_bufs4_t> buffer):bool {
    self.reset_prog_params(stream)
    if self.num_scans > self.input_components() {
        var m = jp_msg_t{}
        m.s('Number of scans ')
        m.i(self.num_scans)
        m.s(' cannot be greater than number of components, ')
        m.i(self.input_components())
        return self.fail_quoted(&m)
    }
    if self.num_scans == 1 {
        if self.spec_end != 0 && self.spec_start == 0 {
            return self.fail('Can\'t merge DC and AC corrupt jpeg')
        }
        var k = self.z_order[0]
        if k >= self.ncomp {
            var m = jp_msg_t{}
            m.s('Cannot find component ')
            m.i(k)
            m.s(', corrupt image')
            return self.fail_quoted(&m)
        }
        ptr<jp_comp_t> c = &self.components[k]
        var hm = self.h_max * 8
        var vm = self.v_max * 8
        var mcu_width = (self.width * c.horizontal_sample + hm - 1) / hm
        var mcu_height = (self.height * c.vertical_sample + vm - 1) / vm
        ptr<jp_buf_t> buf = &buffer.b[k]
        for i in 0..mcu_height {
            for j in 0..mcu_width {
                if self.spec_start != 0 && self.succ_high == 0 && stream.eob_run > 0 {
                    stream.eob_run -= 1
                } else {
                    var start = 64 * (j + i * (c.width_stride / 8))
                    if start + 64 > buf.len {
                        return self.fail('Slice to Small')
                    }
                    var data = (buf.p as int + start * 2) as anyptr
                    if self.spec_start == 0 {
                        var pos = c.dc_huff_table & 3
                        if !self.dc_present[pos] {
                            return self.fail('Huffman table at index  {} not initialized')
                        }
                        ptr<jp_huff_t> dc_table = &self.dc_huffman_tables[pos]
                        if self.succ_high == 0 {
                            if !stream.decode_prog_dc_first(self, dc_table, data, c) {
                                return false
                            }
                        } else {
                            if !stream.decode_prog_dc_refine(self, data) {
                                return false
                            }
                        }
                    } else {
                        var pos = c.ac_huff_table
                        if pos >= 4 {
                            var m = jp_msg_t{}
                            m.s('No huffman table for component:')
                            m.i(pos)
                            return self.fail_quoted(&m)
                        }
                        if !self.ac_present[pos] {
                            var m = jp_msg_t{}
                            m.s('Huffman table at index  ')
                            m.i(pos)
                            m.s(' not initialized')
                            return self.fail_quoted(&m)
                        }
                        ptr<jp_huff_t> ac_table = &self.ac_huffman_tables[pos]
                        if self.succ_high == 0 {
                            if !stream.decode_mcu_ac_first(self, ac_table, data) {
                                return false
                            }
                        } else {
                            if !stream.decode_mcu_ac_refine(self, ac_table, data) {
                                return false
                            }
                        }
                    }
                }
                self.todo = self.todo - 1
                if !self.handle_rst_main(stream) {
                    return false
                }
            }
        }
        return true
    }
    if self.spec_end != 0 {
        return self.fail_huffman('Can\'t merge dc and AC corrupt jpeg')
    }
    for s in 0..self.num_scans {
        var n = self.z_order[s]
        if n >= self.ncomp {
            var m = jp_msg_t{}
            m.s('Cannot find component ')
            m.i(n)
            m.s(', corrupt image')
            return self.fail_quoted(&m)
        }
        var t = self.components[n].dc_huff_table
        if t >= 4 {
            var m = jp_msg_t{}
            m.s('No huffman table for component:')
            m.i(t)
            return self.fail_quoted(&m)
        }
        if !self.dc_present[t] {
            var m = jp_msg_t{}
            m.s('Huffman table at index  ')
            m.i(t)
            m.s(' not initialized')
            return self.fail_quoted(&m)
        }
    }
    for i in 0..self.mcu_y {
        for j in 0..self.mcu_x {
            for s in 0..self.num_scans {
                var n = self.z_order[s]
                ptr<jp_comp_t> c = &self.components[n]
                ptr<jp_huff_t> huff_table = &self.dc_huffman_tables[c.dc_huff_table]
                ptr<jp_buf_t> buf = &buffer.b[n]
                for v_samp in 0..c.vertical_sample {
                    for h_samp in 0..c.horizontal_sample {
                        var x2 = j * c.horizontal_sample + h_samp
                        var y2 = i * c.vertical_sample + v_samp
                        var position = 64 * (x2 + y2 * c.width_stride / 8)
                        if position >= buf.len {
                            return self.fail('Invalid image')
                        }
                        var data = (buf.p as int + position * 2) as anyptr
                        if self.succ_high == 0 {
                            if !stream.decode_prog_dc_first(self, huff_table, data, c) {
                                return false
                            }
                        } else {
                            if !stream.decode_prog_dc_refine(self, data) {
                                return false
                            }
                        }
                    }
                }
            }
            self.todo = self.todo - 1
            if !self.handle_rst_main(stream) {
                return false
            }
        }
    }
    return true
}

fn jpeg_decoder_t.finish_progressive_decoding(*self, ptr<jp_bufs4_t> block, anyptr pixels, int plen):bool {
    var mcu_height = 0
    if self.is_interleaved {
        mcu_height = self.mcu_y
    } else {
        mcu_height = (self.height + 7) / 8
    }
    var width = self.width
    var padded_width = jp_padded_width(width, self.info_sample_ratio, self.info_sr_h)
    var scratch = jp_buf_t{}
    var scratch_size = 0
    if self.is_interleaved {
        for k in 0..self.ncomp {
            if self.components[k].width_stride * 2 > scratch_size {
                scratch_size = self.components[k].width_stride * 2
            }
        }
    }
    jp_buf_fill(&scratch, scratch_size, 0)
    var work = jp_qt_t{}
    for k in 0..self.ncomp {
        ptr<jp_comp_t> c = &self.components[k]
        jp_buf_fill(&c.raw_coeff, c.width_stride * c.vertical_sample * 8, 0)
    }
    var pixels_written = 0
    var ok = true
    for i in 0..mcu_height {
        for k in 0..self.ncomp {
            ptr<jp_comp_t> c = &self.components[k]
            var step = block.b[k].len / mcu_height
            var slice = (block.b[k].p as int + i * step * 2) as anyptr
            var mcu_x = c.width_stride / 8
            for v in 0..c.vertical_sample {
                for j in 0..mcu_x {
                    var at = j * 64 + v * 8 * c.width_stride
                    if at + 64 > step {
                        ok = self.fail('Invalid slice , would panic, invalid image')
                        break
                    }
                    jp_dequant((slice as int + at * 2) as anyptr, &c.quantization_table[0] as anyptr, &work.v[0] as anyptr)
                    if c.idct_pos > c.raw_coeff.len {
                        ok = self.fail_panic()
                        break
                    }
                    var out = (c.raw_coeff.p as int + c.idct_pos * 2) as anyptr
                    var out_len = c.raw_coeff.len - c.idct_pos
                    c.idct_pos += 8
                    jp_idct_full(&work.v[0] as anyptr, out, out_len, c.width_stride)
                }
                if !ok {
                    break
                }
                c.idct_pos += 7 * c.width_stride
            }
            c.idct_pos = 0
            if !ok {
                break
            }
        }
        if !ok {
            break
        }
        if !self.post_process(pixels, plen, i, mcu_height, width, padded_width, &pixels_written, &scratch) {
            ok = false
            break
        }
    }
    jp_buf_release(&scratch)
    return ok
}
