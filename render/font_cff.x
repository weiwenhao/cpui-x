mod render

import allocator as ac

// CFF and CFF2 outlines: Type 2 charstrings evaluated as read-fonts (0.47)
// evaluates them for cpui's skrifa scalers (model/glyph/outline/cff.rs,
// ps/cff/font.rs, ps/charstring.rs). The arithmetic is FreeType's 16.16
// fixed point; points are taken to whole font units, through the font
// matrix, and scaled through 26.6 as TransformSink does, and empty contours
// and lines that go nowhere are dropped as NopFilterSink does, so the
// outlines are the ones cpui draws.
//
// The font is read as CffFontRef reads it: the INDEXes are lazy, the DICTs
// go through the same operand stack (stale slots included), FontMatrix is
// parsed with FreeType's dynamic scaling, CFF2 blends use the item variation
// store at the location, and `seac` finds its components through the
// standard encoding and the charset.

const CFF_MAX_STACK = 513
const CFF_NESTING_LIMIT = 10
const CFF_MAX_OPERATIONS = 1000000
const CFF_STORAGE = 32

// cff_dict_t.next results other than an operator.
const CFF_DICT_DONE = -1
const CFF_DICT_ERR = -2

// A lazily computed blend scalar that cannot be read.
const CFF_NO_SCALAR = -0x100000000

// Point modes of emit_curves.
const CFF_DXDY = 0
const CFF_XDY = 1
const CFF_DXY = 2
const CFF_DX_INITIAL_Y = 3
const CFF_DLARGER = 4
const CFF_DX_DY = 5
const CFF_DX_NO_DY = 6
const CFF_DY_DX = 7
const CFF_DY_NO_DX = 8

fn cff_wrap(int v):int { return (v << 32) >> 32 }

fn cff_fixed(int i):int { return cff_wrap(i << 16) }

// font-types Mul for Fixed.
fn cff_mul(int a, int b):int {
    var ab = a * b
    var adjust = 0x8000
    if ab < 0 { adjust = 0x7FFF }
    return cff_wrap((ab + adjust) >> 16)
}

// font-types Div for Fixed.
fn cff_div(int a, int b):int {
    var negative = (a < 0) != (b < 0)
    var au = a
    if au < 0 { au = -au }
    var bu = b
    if bu < 0 { bu = -bu }
    var q = 0x7FFFFFFF
    if bu != 0 { q = ((au << 16) + (bu >> 1)) / bu }
    q = cff_wrap(q)
    if negative { return cff_wrap(-q) }
    return q
}

// Fixed::mul_div: s * a / b with one rounding.
fn cff_mul_div(int s, int a, int b):int {
    var sign = 1
    var su = s
    var au = a
    var bu = b
    if su < 0 {
        su = -su
        sign = -sign
    }
    if au < 0 {
        au = -au
        sign = -sign
    }
    if bu < 0 {
        bu = -bu
        sign = -sign
    }
    var result = 0x7FFFFFFF
    if bu > 0 { result = (su * au + (bu >> 1)) / bu }
    result = cff_wrap(result)
    if sign < 0 { return cff_wrap(-result) }
    return result
}

fn cff_abs(int a):int {
    if a < 0 { return cff_wrap(-a) }
    return a
}

// BCD_POWER_TENS[n].
fn cff_pow10i(int n):int {
    var r = 1
    var i = 0
    for i < n {
        r = r * 10
        i += 1
    }
    return r
}

// The square root by FreeType's method (charstring.rs fixed_sqrt).
fn cff_sqrt(int value):int {
    if value <= 0 { return 0 }
    var root = value
    if value >= 10 { root = value >> 1 }
    for true {
        var next = (root + cff_div(value, root) + 1) >> 1
        if next == root { return next }
        root = next
    }
    return root
}

fn cff_u8(anyptr data, int len, int off):int { return font_sfnt_u8(data, len, off) }
fn cff_u16(anyptr data, int len, int off):int { return font_sfnt_u16(data, len, off) }

fn cff_offset(anyptr data, int len, int at, int size):int {
    var v = 0
    var i = 0
    for i < size {
        var b = font_sfnt_u8(data, len, at + i)
        if b < 0 { return -1 }
        v = (v << 8) | b
        i += 1
    }
    return v
}

fn cff_zero(vec<int> values, vec<bool> fixed) {
    var i = 0
    for i < CFF_MAX_STACK {
        values[i] = 0
        fixed[i] = false
        i += 1
    }
}

// ---------------------------------------------------------------------------
// Numbers (ps/num.rs)
// ---------------------------------------------------------------------------

// Bytes a cursor walks: [base, base + size) of the font data.
type cff_bytes_t = struct {
    anyptr data
    int len
    int base
    int size
}

// Cursor::read of an n-byte big-endian value; -1 past the end. The
// position moves on either way, as read-fonts' cursor does.
fn cff_read(cff_bytes_t s, ptr<int> pos, int n):int {
    var at = *pos
    *pos = at + n
    if at + n > s.size { return -1 }
    return cff_offset(s.data, s.len, s.base + at, n)
}

type cff_num_t = struct {
    bool ok
    int v
    int s
}

// num::parse_int.
fn cff_parse_int(cff_bytes_t s, ptr<int> pos, int b0):cff_num_t {
    if b0 >= 32 && b0 <= 246 { return cff_num_t{ok: true, v: b0 - 139} }
    if b0 >= 247 && b0 <= 250 {
        var b1 = cff_read(s, pos, 1)
        if b1 < 0 { return cff_num_t{} }
        return cff_num_t{ok: true, v: (b0 - 247) * 256 + b1 + 108}
    }
    if b0 >= 251 && b0 <= 254 {
        var b2 = cff_read(s, pos, 1)
        if b2 < 0 { return cff_num_t{} }
        return cff_num_t{ok: true, v: -(b0 - 251) * 256 - b2 - 108}
    }
    if b0 == 28 {
        var v = cff_read(s, pos, 2)
        if v < 0 { return cff_num_t{} }
        if v >= 0x8000 { v -= 0x10000 }
        return cff_num_t{ok: true, v: v}
    }
    if b0 == 29 {
        var w = cff_read(s, pos, 4)
        if w < 0 { return cff_num_t{} }
        return cff_num_t{ok: true, v: cff_wrap(w)}
    }
    return cff_num_t{}
}

// BcdComponents.
type cff_bcd_t = struct {
    bool ok
    bool has_error
    int error
    int number
    int sign
    int exponent
    int exponent_add
    int integer_len
    int fraction_len
}

// BcdComponents::parse (FreeType's cff_parse_real).
fn cff_bcd_parse(cff_bytes_t s, ptr<int> pos):cff_bcd_t {
    var phase = 0
    var sign = 1
    var exponent_sign = 1
    var number = 0
    var exponent = 0
    var exponent_add = 0
    var integer_len = 0
    var fraction_len = 0
    var have_overflow = false
    var done = false
    for !done {
        var b = cff_read(s, pos, 1)
        if b < 0 { return cff_bcd_t{} }
        var k = 0
        for k < 2 && !done {
            var nibble = (b >> 4) & 15
            if k == 1 { nibble = b & 15 }
            if phase == 0 {
                if nibble <= 9 {
                    if number >= 0xCCCCCCC {
                        exponent_add += 1
                    } else if nibble != 0 || number != 0 {
                        number = number * 10 + nibble
                        integer_len += 1
                    }
                } else if nibble == 14 {
                    sign = -1
                } else if nibble == 10 {
                    phase = 1
                } else if nibble == 11 {
                    phase = 2
                } else if nibble == 12 {
                    phase = 2
                    exponent_sign = -1
                } else {
                    done = true
                }
            } else if phase == 1 {
                if nibble <= 9 {
                    if nibble == 0 && number == 0 {
                        exponent_add -= 1
                    } else if number < 0xCCCCCCC && fraction_len < 9 {
                        number = number * 10 + nibble
                        fraction_len += 1
                    }
                } else if nibble == 11 {
                    phase = 2
                } else if nibble == 12 {
                    phase = 2
                    exponent_sign = -1
                } else {
                    done = true
                }
            } else {
                if nibble <= 9 {
                    if exponent > 1000 {
                        have_overflow = true
                    } else {
                        exponent = exponent * 10 + nibble
                    }
                } else {
                    done = true
                }
            }
            k += 1
        }
    }
    if have_overflow && number != 0 {
        var error = 0
        if exponent_sign != -1 { error = 0x7FFFFFFF * sign }
        return cff_bcd_t{ok: true, has_error: true, error: error}
    }
    return cff_bcd_t{ok: true, number: number, sign: sign, exponent: exponent * exponent_sign, exponent_add: exponent_add, integer_len: integer_len, fraction_len: fraction_len}
}

// BcdComponents::value.
fn cff_bcd_value(cff_bcd_t c, bool scale_by_1000):int {
    if c.has_error { return c.error }
    var number = c.number
    if number == 0 { return 0 }
    var exponent = c.exponent + c.exponent_add
    if scale_by_1000 { exponent += 3 }
    var integer_len = c.integer_len + exponent
    var fraction_len = c.fraction_len - exponent
    if integer_len > 5 { return 0x7FFFFFFF }
    if integer_len < -5 { return 0 }
    if integer_len < 0 {
        number = number / cff_pow10i(-integer_len)
        fraction_len += integer_len
    }
    if fraction_len == 10 {
        number = number / 10
        fraction_len -= 1
    }
    var result = 0
    if fraction_len > 0 {
        var b = cff_pow10i(fraction_len)
        if number / b <= 0x7FFF { result = cff_div(number, b) }
    } else {
        number = cff_wrap(number * cff_pow10i(-fraction_len))
        if number > 0x7FFF { return 0x7FFFFFFF }
        result = cff_wrap(number << 16)
    }
    if scale_by_1000 { result = cff_div(result, cff_fixed(1000)) }
    return cff_wrap(result * c.sign)
}

// BcdComponents::dynamically_scaled_value: the value and its scaling.
fn cff_bcd_dynamic(cff_bcd_t c):cff_num_t {
    if c.has_error { return cff_num_t{ok: true, v: c.error} }
    var number = c.number
    if number == 0 { return cff_num_t{ok: true} }
    var exponent = c.exponent + c.exponent_add
    var integer_len = c.integer_len
    var fraction_len = c.fraction_len + integer_len
    exponent += integer_len
    var result = 0
    var scaling = 0
    if fraction_len <= 5 {
        if number > 0x7FFF {
            result = cff_div(number, 10)
            scaling = exponent - fraction_len + 1
        } else {
            if exponent > 0 {
                var new_fraction_len = exponent
                if new_fraction_len > 5 { new_fraction_len = 5 }
                var shift = new_fraction_len - fraction_len
                if shift > 0 {
                    exponent -= new_fraction_len
                    number = cff_wrap(number * cff_pow10i(shift))
                    if number > 0x7FFF {
                        number = number / 10
                        exponent += 1
                    }
                } else {
                    exponent -= fraction_len
                }
            } else {
                exponent -= fraction_len
            }
            result = cff_wrap(number << 16)
            scaling = exponent
        }
    } else if number / cff_pow10i(fraction_len - 5) > 0x7FFF {
        result = cff_div(number, cff_pow10i(fraction_len - 4))
        scaling = exponent - 4
    } else {
        result = cff_div(number, cff_pow10i(fraction_len - 5))
        scaling = exponent - 5
    }
    return cff_num_t{ok: true, v: cff_wrap(result * c.sign), s: scaling}
}

// num::parse_fixed_dynamic.
fn cff_fixed_dynamic(cff_bytes_t s, ptr<int> pos):cff_num_t {
    var b0 = cff_read(s, pos, 1)
    if b0 < 0 { return cff_num_t{} }
    if b0 == 30 {
        var bcd = cff_bcd_parse(s, pos)
        if !bcd.ok { return cff_num_t{} }
        return cff_bcd_dynamic(bcd)
    }
    if b0 == 28 || b0 == 29 || (b0 >= 32 && b0 <= 254) {
        var n = cff_parse_int(s, pos, b0)
        if !n.ok { return cff_num_t{} }
        var num = n.v
        if num > 0x7FFF {
            var int_len = 10
            var i = 5
            for i < 10 {
                if num < cff_pow10i(i) {
                    int_len = i
                    break
                }
                i += 1
            }
            var scaling = int_len - 5
            if num - cff_pow10i(int_len - 5) > 0x7FFF { scaling = int_len - 4 }
            return cff_num_t{ok: true, v: cff_div(num, cff_pow10i(scaling)), s: scaling}
        }
        return cff_num_t{ok: true, v: cff_wrap(num << 16)}
    }
    return cff_num_t{}
}

// ---------------------------------------------------------------------------
// Font matrix (ps/transform.rs)
// ---------------------------------------------------------------------------

// ScaledFontMatrix: [xx, yx, xy, yy, dx, dy] and its scale.
type cff_matrix_t = struct {
    bool ok
    [int; 6] m
    int scale
}

fn cff_abs64(int v):int {
    if v < 0 { return -v }
    return v
}

// transform::is_degenerate.
fn cff_degenerate([int; 6] m):bool {
    var xx = m[0]
    var yx = m[1]
    var xy = m[2]
    var yy = m[3]
    var val = cff_abs64(xx) | cff_abs64(yx) | cff_abs64(xy) | cff_abs64(yy)
    if val == 0 || val > 0x7FFFFFFF { return true }
    var msb = 0
    var t = val
    for t > 1 {
        t = t >> 1
        msb += 1
    }
    var shift = msb - 12
    if shift > 0 {
        xx = xx >> shift
        xy = xy >> shift
        yx = yx >> shift
        yy = yy >> shift
    }
    var temp1 = 32 * cff_abs64(xx * yy - xy * yx)
    var temp2 = xx * xx + xy * xy + yx * yx + yy * yy
    return temp1 <= temp2
}

// ScaledFontMatrix::parse from `pos`.
fn cff_matrix_parse(cff_bytes_t s, ptr<int> pos):cff_matrix_t {
    var out = cff_matrix_t{}
    [int; 6] scalings = [0, 0, 0, 0, 0, 0]
    var max_scaling = -2147483648
    var min_scaling = 2147483647
    var i = 0
    for i < 6 {
        var n = cff_fixed_dynamic(s, pos)
        if !n.ok { return cff_matrix_t{} }
        if n.v != 0 {
            if n.s > max_scaling { max_scaling = n.s }
            if n.s < min_scaling { min_scaling = n.s }
        }
        out.m[i] = n.v
        scalings[i] = n.s
        i += 1
    }
    if max_scaling < -9 || max_scaling > 0 || max_scaling - min_scaling < 0 || max_scaling - min_scaling > 9 { return cff_matrix_t{} }
    i = 0
    for i < 6 {
        var v = out.m[i]
        if v != 0 {
            var divisor = cff_pow10i(max_scaling - scalings[i])
            var half = divisor >> 1
            if v < 0 {
                if -2147483648 + half < v {
                    v = (v - half) / divisor
                } else {
                    v = -2147483648 / divisor
                }
            } else if 2147483647 - half > v {
                v = (v + half) / divisor
            } else {
                v = 2147483647 / divisor
            }
            out.m[i] = v
        }
        i += 1
    }
    if cff_degenerate(out.m) { return cff_matrix_t{} }
    out.scale = cff_pow10i(-max_scaling)
    out.ok = true
    return out
}

// ScaledFontMatrix::normalize: a y scale of one, the UPEM it stood for.
fn cff_matrix_normalize(cff_matrix_t s):cff_matrix_t {
    var out = s
    var factor = cff_abs(s.m[3])
    if s.m[3] == 0 { factor = cff_abs(s.m[1]) }
    if factor != 0x10000 {
        out.scale = cff_div(s.scale, factor)
        var i = 0
        for i < 6 {
            out.m[i] = cff_div(out.m[i], factor)
            i += 1
        }
    }
    out.m[4] = out.m[4] >> 16
    out.m[5] = out.m[5] >> 16
    return out
}

// ScaledFontMatrix::combine: the top DICT matrix with a font DICT's.
fn cff_matrix_combine(cff_matrix_t top, cff_matrix_t sub):cff_matrix_t {
    var scaling = 1
    if top.scale > 1 && sub.scale > 1 {
        scaling = top.scale
        if sub.scale < scaling { scaling = sub.scale }
    }
    var val = cff_fixed(scaling)
    var a = top.m
    var b = sub.m
    var out = cff_matrix_t{ok: true}
    out.m[0] = cff_wrap(cff_mul_div(a[0], b[0], val) + cff_mul_div(a[2], b[1], val))
    out.m[1] = cff_wrap(cff_mul_div(a[1], b[0], val) + cff_mul_div(a[3], b[1], val))
    out.m[2] = cff_wrap(cff_mul_div(a[0], b[2], val) + cff_mul_div(a[2], b[3], val))
    out.m[3] = cff_wrap(cff_mul_div(a[1], b[2], val) + cff_mul_div(a[3], b[3], val))
    out.m[4] = cff_wrap(cff_mul_div(b[4], a[0], val) + cff_mul_div(b[5], a[2], val))
    out.m[5] = cff_wrap(cff_mul_div(b[4], a[1], val) + cff_mul_div(b[5], a[3], val))
    out.scale = cff_mul_div(sub.scale, top.scale, scaling)
    return cff_matrix_normalize(out)
}

// ---------------------------------------------------------------------------
// INDEX (ps/cff/index.rs)
// ---------------------------------------------------------------------------

// A CFF (count u16) or CFF2 (count u32) INDEX, read lazily: item i is
// [data_start + offset[i] - 1, data_start + offset[i + 1] - 1).
pub type cff_index_t = struct {
    bool ok
    bool empty
    int count
    int off_size
    int offsets
    bool offsets_ok
    int data_start
    int limit
}

// Index1::read / Index2::read at `at`, in a table ending at `limit`.
fn cff_index_read(anyptr data, int len, int at, int limit, bool is_cff2):cff_index_t {
    var header = 3
    if is_cff2 { header = 5 }
    if at < 0 || at + header > limit { return cff_index_t{} }
    var count = 0
    var size = 0
    if is_cff2 {
        count = font_sfnt_u32(data, len, at)
        size = cff_u8(data, len, at + 4)
    } else {
        count = cff_u16(data, len, at)
        size = cff_u8(data, len, at + 2)
    }
    if count < 0 || size < 0 { return cff_index_t{} }
    var offsets = at + header
    var end = offsets + (count + 1) * size
    return cff_index_t{ok: true, count: count, off_size: size, offsets: offsets, offsets_ok: end <= limit, data_start: end, limit: limit}
}

// Index::new: a lone zero count is the empty INDEX.
fn cff_index_new(anyptr data, int len, int at, int limit, bool is_cff2):cff_index_t {
    if is_cff2 {
        if limit - at == 4 && font_sfnt_u32(data, len, at) == 0 { return cff_index_t{ok: true, empty: true, limit: limit} }
    } else if limit - at == 2 && cff_u16(data, len, at) == 0 {
        return cff_index_t{ok: true, empty: true, limit: limit}
    }
    return cff_index_read(data, len, at, limit, is_cff2)
}

// read_offset: offset `i` less one; -1 when there is none.
fn cff_index_offset(anyptr data, int len, cff_index_t idx, int i):int {
    if !idx.ok || idx.empty || !idx.offsets_ok || i < 0 || i > idx.count { return -1 }
    if idx.off_size < 1 || idx.off_size > 4 { return -1 }
    var v = cff_offset(data, len, idx.offsets + i * idx.off_size, idx.off_size)
    if v < 1 { return -1 }
    return v - 1
}

// [start, end) of item `i`; start is -1 when there is none.
fn cff_index_get(anyptr data, int len, cff_index_t idx, int i):(int, int) {
    var a = cff_index_offset(data, len, idx, i)
    if a < 0 { return (-1, -1) }
    var b = cff_index_offset(data, len, idx, i + 1)
    if b < a || idx.data_start + b > idx.limit { return (-1, -1) }
    return (idx.data_start + a, idx.data_start + b)
}

// Index1::size_in_bytes; -1 when the last offset cannot be read.
fn cff_index_size(anyptr data, int len, cff_index_t idx):int {
    if idx.count == 0 { return 2 }
    var offsets_len = 0
    if idx.offsets_ok { offsets_len = (idx.count + 1) * idx.off_size }
    var last = cff_index_offset(data, len, idx, idx.count)
    if last < 0 { return -1 }
    return 3 + offsets_len + last
}

// Index::subr_bias.
fn cff_subr_bias(int count):int {
    if count < 1240 { return 107 }
    if count < 33900 { return 1131 }
    return 32768
}

// ---------------------------------------------------------------------------
// Blending (ps/cff/blend.rs)
// ---------------------------------------------------------------------------

// BlendState: the regions of one item variation data at a location.
type cff_blend_t = struct {
    bool ok
    font_sfnt_t f
    int store
    int limit
    font_coords_t coords
    int store_index
    int list
    int regions
    int indices
    int count
    [int; 16] scalars
}

// BlendState::update_precomputed_scalars.
fn cff_blend_t.update(*self):bool {
    self.count = 0
    var data = self.f.data
    var len = self.f.len
    var store = self.store
    var limit = self.limit
    var data_count = cff_u16(data, len, store + 6)
    if data_count < 0 || store + 8 + data_count * 4 > limit || self.store_index >= data_count { return false }
    var off = font_sfnt_u32(data, len, store + 8 + self.store_index * 4)
    if off <= 0 || off > limit - store { return false }
    var item = store + off
    if item + 6 > limit { return false }
    var n = cff_u16(data, len, item + 4)
    var indices = item + 6
    if indices + n * 2 > limit { n = 0 }
    // variation_region_list(): a null or unreadable list fails.
    var list_off = font_sfnt_u32(data, len, store + 2)
    if list_off <= 0 || list_off > limit - store { return false }
    var list = store + list_off
    if list + 4 > limit { return false }
    var axes = cff_u16(data, len, list)
    var regions = cff_u16(data, len, list + 2)
    if axes <= 0 || list + 4 + regions * axes * 6 > limit { regions = 0 }
    self.list = list
    self.regions = regions
    var i = 0
    for i < n && i < 16 {
        var ix = cff_u16(data, len, indices + 2 * i)
        if ix >= regions { return false }
        self.scalars[i] = fv_region_scalar(self.f, list, ix, self.coords)
        i += 1
    }
    self.indices = indices
    self.count = n
    return true
}

fn cff_blend_t.set_store_index(*self, int store_index):bool {
    if self.store_index != store_index {
        self.store_index = store_index
        return self.update()
    }
    return true
}

// The scalar of region `r`; CFF_NO_SCALAR when its region is missing.
fn cff_blend_t.scalar(self, int r):int {
    if r < 16 { return self.scalars[r] }
    var ix = cff_u16(self.f.data, self.f.len, self.indices + 2 * r)
    if ix < 0 || ix >= self.regions { return CFF_NO_SCALAR }
    return fv_region_scalar(self.f, self.list, ix, self.coords)
}

// Stack::apply_blend on `values` up to `top`: the new top, -1 on failure.
fn cff_apply_blend(vec<int> values, vec<bool> fixed, int top, cff_blend_t b):int {
    var t = top
    var at = 0
    if t > 0 {
        t -= 1
        at = t
    }
    if fixed[at] { return -1 }
    var target = values[at]
    if target < 0 || target > t { return -1 }
    var region_count = b.count
    var operands = target * (region_count + 1)
    if t < operands { return -1 }
    var start = t - operands
    var k = start
    for k < start + operands {
        if !fixed[k] {
            values[k] = cff_fixed(values[k])
            fixed[k] = true
        }
        k += 1
    }
    var r = 0
    for r < region_count {
        var scalar = b.scalar(r)
        if scalar == CFF_NO_SCALAR { return -1 }
        if scalar != 0 {
            var v = 0
            for v < target {
                var delta = values[start + target + region_count * v + r]
                values[start + v] = cff_wrap(values[start + v] + cff_mul(delta, scalar))
                v += 1
            }
        }
        r += 1
    }
    return start + target
}

// ---------------------------------------------------------------------------
// DICT (ps/cff/dict.rs)
// ---------------------------------------------------------------------------

// dict::entries over one DICT: next() gives each operator whose entry
// parsed (its operands in a and b, or matrix), CFF_DICT_ERR for an entry
// that did not, and CFF_DICT_DONE at the end.
type cff_dict_t = struct {
    cff_bytes_t s
    int pos
    int cursor_pos
    vec<int> values
    vec<bool> fixed
    int top
    bool unhinted
    bool has_blend
    cff_blend_t blend
    int a
    int b
    cff_matrix_t matrix
    // The last number when it was a binary coded decimal, which BlueScale reads again.
    bool has_bcd
    cff_bcd_t bcd
    // The values a blues entry read (6 to 9, 1212, 1213).
    int argc
}

fn cff_dict_open(anyptr data, int len, int start, int size, vec<int> values, vec<bool> fixed, bool unhinted):cff_dict_t {
    cff_zero(values, fixed)
    return cff_dict_t{s: cff_bytes_t{data: data, len: len, base: start, size: size}, values: values, fixed: fixed, unhinted: unhinted}
}

fn cff_dict_t.push(*self, int value, bool is_fixed):bool {
    if self.top >= CFF_MAX_STACK { return false }
    self.values[self.top] = value
    self.fixed[self.top] = is_fixed
    self.top += 1
    return true
}

// Stack::pop: the slot popped; 0 on an empty stack.
fn cff_dict_t.pop(*self):int {
    if self.top > 0 {
        self.top -= 1
        return self.top
    }
    return 0
}

// The operators whose entry is a pop_i32.
fn cff_dict_pops_i32(int op):bool {
    if op <= 4 || op == 13 || op == 15 || op == 16 || op == 17 || op == 19 || op == 22 || op == 24 { return true }
    return op == 1200 || op == 1201 || op == 1205 || op == 1206 || op == 1214 || op == 1217 || (op >= 1219 && op <= 1222) || (op >= 1233 && op <= 1238)
}

// parse_entry: the operator, or CFF_DICT_ERR.
fn cff_dict_t.parse_entry(*self, int op):int {
    if cff_dict_pops_i32(op) {
        var i = self.pop()
        if self.fixed[i] { return CFF_DICT_ERR }
        self.a = self.values[i]
        if op == 22 { self.a = self.a & 0xFFFF }
        return op
    }
    if op == 18 || op == 1230 {
        if self.fixed[0] || self.fixed[1] { return CFF_DICT_ERR }
        if op == 18 {
            // PrivateDictRange: start.checked_add(len) as usize.
            var size = self.values[0]
            var start = self.values[1]
            if (start < 0 && size < 0) || ((start < 0) != (size < 0) && start + size >= 0) { return CFF_DICT_ERR }
            self.a = size
            self.b = start
        }
        return op
    }
    if op == 1209 || op == 1210 || op == 1211 {
        // BlueScale, BlueShift, BlueFuzz: pop_fixed.
        var at = self.pop()
        self.a = self.values[at]
        if !self.fixed[at] { self.a = cff_fixed(self.a) }
        return op
    }
    if op == 6 || op == 7 || op == 8 || op == 9 || op == 1212 || op == 1213 {
        self.argc = self.top
        // apply_delta_prefix_sum
        if self.top > 1 {
            var sum = 0
            var k = 0
            for k < self.top {
                var v = self.values[k]
                if !self.fixed[k] { v = cff_fixed(v) }
                sum = cff_wrap(sum + v)
                self.values[k] = sum
                self.fixed[k] = true
                k += 1
            }
        }
    }
    return op
}

fn cff_dict_t.next(*self):int {
    var s = self.s
    for true {
        if self.pos >= s.size { return CFF_DICT_DONE }
        var pos = self.pos
        var b0 = cff_read(s, &pos, 1)
        if b0 == 28 || b0 == 29 || (b0 >= 32 && b0 <= 254) {
            self.has_bcd = false
            var n = cff_parse_int(s, &pos, b0)
            self.pos = pos
            if !n.ok { return CFF_DICT_ERR }
            if !self.push(n.v, false) { return CFF_DICT_ERR }
            continue
        }
        if b0 == 30 {
            var bcd = cff_bcd_parse(s, &pos)
            self.pos = pos
            if !bcd.ok { return CFF_DICT_ERR }
            if !self.push(cff_bcd_value(bcd, false), true) { return CFF_DICT_ERR }
            self.has_bcd = true
            self.bcd = bcd
            continue
        }
        var op = -1
        if b0 == 12 {
            var b1 = cff_read(s, &pos, 1)
            self.pos = pos
            if b1 < 0 { return CFF_DICT_ERR }
            if b1 <= 14 || (b1 >= 17 && b1 <= 23) || (b1 >= 30 && b1 <= 38) { op = 1200 + b1 }
        } else {
            self.pos = pos
            if b0 <= 11 || (b0 >= 13 && b0 <= 24) { op = b0 }
        }
        if op < 0 {
            // Unknown operators clear the stack.
            self.top = 0
            continue
        }
        if op == 22 || op == 23 {
            if !self.has_blend { return CFF_DICT_ERR }
            if op == 22 {
                if self.fixed[0] { return CFF_DICT_ERR }
                var bl = self.blend
                var ok = bl.set_store_index(self.values[0] & 0xFFFF)
                self.blend = bl
                if !ok { return CFF_DICT_ERR }
            } else {
                var t = cff_apply_blend(self.values, self.fixed, self.top, self.blend)
                if t < 0 { return CFF_DICT_ERR }
                self.top = t
                continue
            }
        }
        var keep = !self.unhinted || op == 19 || op == 22 || op == 20 || op == 21
        if op == 1209 && self.has_bcd {
            // BlueScale: FreeType reads a decimal one scaled by 1000.
            self.has_bcd = false
            self.pop()
            if !self.push(cff_bcd_value(self.bcd, true), true) { return CFF_DICT_DONE }
        }
        if op == 1207 {
            // FontMatrix: parsed again from the last entry with dynamic
            // scaling.
            self.top = 0
            self.has_bcd = false
            var mpos = self.cursor_pos
            var m = cff_matrix_parse(s, &mpos)
            if m.ok && keep {
                self.matrix = m
                return op
            }
            continue
        }
        self.has_bcd = false
        var result = op
        if keep { result = self.parse_entry(op) }
        self.top = 0
        self.cursor_pos = self.pos
        if keep { return result }
    }
    return CFF_DICT_DONE
}

// ---------------------------------------------------------------------------
// FDSelect (ps/cff/fd_select.rs)
// ---------------------------------------------------------------------------

// FdSelect::read succeeds.
fn cff_fdselect_ok(anyptr data, int len, int at, int limit):bool {
    if at >= limit { return false }
    var format = cff_u8(data, len, at)
    var avail = limit - at
    if format == 0 { return avail >= 1 }
    if format == 3 { return avail >= 5 }
    if format == 4 { return avail >= 9 }
    return false
}

// FdSelect::font_index; -1 for none.
fn cff_fdselect_index(anyptr data, int len, int at, int limit, int gid):int {
    var format = cff_u8(data, len, at)
    if format == 0 {
        if gid < limit - (at + 1) { return cff_u8(data, len, at + 1 + gid) }
        return -1
    }
    var is4 = format == 4
    var n = 0
    var ranges = 0
    var rsize = 3
    var ssize = 2
    if is4 {
        n = font_sfnt_u32(data, len, at + 1)
        ranges = at + 5
        rsize = 6
        ssize = 4
    } else {
        n = cff_u16(data, len, at + 1)
        ranges = at + 3
    }
    if n <= 0 { return -1 }
    var ranges_end = ranges + n * rsize
    if ranges_end > limit { return -1 }
    var sentinel = 0
    if ranges_end + ssize <= limit { sentinel = cff_offset(data, len, ranges_end, ssize) }
    // slice::binary_search_by, then Err(ix) -> ix - 1.
    var size = n
    var base = 0
    for size > 1 {
        var half = size / 2
        var mid = base + half
        if cff_offset(data, len, ranges + mid * rsize, ssize) <= gid { base = mid }
        size -= half
    }
    var ix = base
    if cff_offset(data, len, ranges + base * rsize, ssize) > gid && base > 0 { ix = base - 1 }
    var r = ranges + ix * rsize
    var first = cff_offset(data, len, r, ssize)
    if gid < first || gid >= sentinel { return -1 }
    if is4 { return cff_u16(data, len, r + 4) }
    return cff_u8(data, len, r + 2)
}

// ---------------------------------------------------------------------------
// Font (ps/cff/font.rs CffFontRef)
// ---------------------------------------------------------------------------

// The parts of a CFF or CFF2 table one glyph draws from. Offsets are
// absolute in the font data.
pub type cff_font_t = struct {
    bool ok
    bool is_cff2
    int table
    int limit
    int upem
    cff_index_t gsubrs
    cff_index_t charstrings
    // 0 name-keyed, 1 CID-keyed, 2 CFF2.
    int kind
    int private_start
    int private_end
    cff_index_t fdarray
    // A readable FDSelect; 0 when none.
    int fdselect
    bool has_matrix
    cff_matrix_t matrix
    // The item variation store; 0 when none.
    int var_store
}

// tables::cff::Cff: the INDEXes after the header.
type cff_v1_t = struct {
    bool ok
    cff_index_t top_dicts
    cff_index_t gsubrs
}

// Cff::read.
fn cff_v1_read(anyptr data, int len, int table, int limit):cff_v1_t {
    if limit - table < 4 { return cff_v1_t{} }
    var pad = cff_u8(data, len, table + 2) - 4
    if pad < 0 { pad = 0 }
    var at = table + 4 + pad
    if at > limit { at = limit }
    var tops = cff_index_t{}
    var k = 0
    for k < 3 {
        var idx = cff_index_read(data, len, at, limit, false)
        if !idx.ok { return cff_v1_t{} }
        var size = cff_index_size(data, len, idx)
        if size < 0 || at + size > limit { return cff_v1_t{} }
        if k == 1 { tops = idx }
        at += size
        k += 1
    }
    var gsubrs = cff_index_read(data, len, at, limit, false)
    if !gsubrs.ok { return cff_v1_t{} }
    return cff_v1_t{ok: true, top_dicts: tops, gsubrs: gsubrs}
}

// tables::cff2::Cff2.
type cff_v2_t = struct {
    bool ok
    int top_start
    int top_end
    cff_index_t gsubrs
}

// Cff2::read.
fn cff_v2_read(anyptr data, int len, int table, int limit):cff_v2_t {
    if limit - table < 5 { return cff_v2_t{} }
    var pad = cff_u8(data, len, table + 2) - 5
    if pad < 0 { pad = 0 }
    var top_start = table + 5 + pad
    var top_end = top_start + cff_u16(data, len, table + 3)
    if top_end > limit { return cff_v2_t{} }
    var gsubrs = cff_index_read(data, len, top_end, limit, true)
    if !gsubrs.ok { return cff_v2_t{} }
    return cff_v2_t{ok: true, top_start: top_start, top_end: top_end, gsubrs: gsubrs}
}

// TopDict::new over [start, end).
fn cff_top_dict(font_sfnt_t f, cff_font_t c, int start, int end, vec<int> values, vec<bool> fixed):cff_font_t {
    var out = c
    var data = f.data
    var len = f.len
    var table_len = c.limit - c.table
    var has_ros = false
    var has_charstrings = false
    var has_fdarray = false
    var d = cff_dict_open(data, len, start, end - start, values, fixed, false)
    for true {
        var op = d.next()
        if op == CFF_DICT_DONE { break }
        if op == CFF_DICT_ERR { continue }
        if op == 1230 {
            has_ros = true
        } else if op == 17 || op == 1236 {
            var idx = cff_index_t{}
            if d.a >= 0 && d.a <= table_len { idx = cff_index_new(data, len, c.table + d.a, c.limit, c.is_cff2) }
            if op == 17 {
                out.charstrings = idx
                has_charstrings = idx.ok
            } else {
                out.fdarray = idx
                has_fdarray = idx.ok
            }
        } else if op == 1237 {
            out.fdselect = 0
            if d.a >= 0 && d.a <= table_len && cff_fdselect_ok(data, len, c.table + d.a, c.limit) { out.fdselect = c.table + d.a }
        } else if op == 18 {
            // An out of bounds private DICT fails the font.
            if d.b < 0 || d.a < 0 || d.b + d.a > table_len { return cff_font_t{} }
            out.private_start = c.table + d.b
            out.private_end = c.table + d.b + d.a
        } else if op == 1207 {
            out.has_matrix = true
            out.matrix = cff_matrix_normalize(d.matrix)
        } else if op == 24 && c.is_cff2 {
            // The store follows a two byte length.
            if d.a < 0 || d.a + 2 > table_len || table_len - (d.a + 2) < 8 { return cff_font_t{} }
            out.var_store = c.table + d.a + 2
        }
    }
    if !has_charstrings { return cff_font_t{} }
    if has_fdarray {
        out.kind = 1
        if c.is_cff2 { out.kind = 2 }
    } else {
        // CID-keyed and CFF2 fonts need their font DICTs.
        if has_ros || c.is_cff2 { return cff_font_t{} }
        out.kind = 0
    }
    return out
}

// CffFontRef::new for the table [table, limit).
fn cff_new(font_sfnt_t f, int table, int limit, vec<int> values, vec<bool> fixed):cff_font_t {
    var data = f.data
    var len = f.len
    if limit - table < 1 { return cff_font_t{} }
    var upem = f.units_per_em
    if upem < 16 || upem > 16384 { upem = 1000 }
    var c = cff_font_t{ok: true, table: table, limit: limit, upem: upem, private_start: table, private_end: table}
    var version = cff_u8(data, len, table)
    if version == 1 {
        var v1 = cff_v1_read(data, len, table, limit)
        if !v1.ok { return cff_font_t{} }
        var top = cff_index_get(data, len, v1.top_dicts, 0)
        if top[0] < 0 { return cff_font_t{} }
        c.gsubrs = v1.gsubrs
        return cff_top_dict(f, c, top[0], top[1], values, fixed)
    }
    if version == 2 {
        var v2 = cff_v2_read(data, len, table, limit)
        if !v2.ok { return cff_font_t{} }
        c.is_cff2 = true
        c.gsubrs = v2.gsubrs
        return cff_top_dict(f, c, v2.top_start, v2.top_end, values, fixed)
    }
    return cff_font_t{}
}

// Cff2Font::read / CffFont::read: the table reads as its tag says, then as
// its version byte says.
fn cff_open_table(font_sfnt_t f, int off, int size, bool cff2_table, vec<int> values, vec<bool> fixed):cff_font_t {
    if off <= 0 || size <= 0 { return cff_font_t{} }
    var limit = off + size
    if cff2_table {
        if !cff_v2_read(f.data, f.len, off, limit).ok { return cff_font_t{} }
    } else if !cff_v1_read(f.data, f.len, off, limit).ok {
        return cff_font_t{}
    }
    return cff_new(f, off, limit, values, fixed)
}

// The charstrings read-fonts draws when the face has no glyf: CFF2 before
// CFF (GlyphSourceOrder).
fn cff_open(font_sfnt_t f, vec<int> values, vec<bool> fixed):cff_font_t {
    if !f.ok { return cff_font_t{} }
    if f.cff2_off > 0 {
        var c = cff_open_table(f, f.cff2_off, f.cff2_len, true, values, fixed)
        if c.ok { return c }
    }
    if f.cff_off > 0 { return cff_open_table(f, f.cff_off, f.cff_len, false, values, fixed) }
    return cff_font_t{}
}

// CffFontRef::subfont_index; -1 for none.
fn cff_subfont_index(font_sfnt_t f, cff_font_t c, int gid):int {
    if c.kind == 0 || c.fdselect <= 0 { return 0 }
    return cff_fdselect_index(f.data, f.len, c.fdselect, c.limit, gid)
}

// CffFontRef::blend_state.
fn cff_blend_state(font_sfnt_t f, cff_font_t c, int store_index, font_coords_t coords):cff_blend_t {
    if c.var_store <= 0 { return cff_blend_t{} }
    var b = cff_blend_t{f: f, store: c.var_store, limit: c.limit, coords: coords, store_index: store_index}
    b.ok = b.update()
    return b
}

// Subfont: what a glyph's private DICT and font DICT give it.
type cff_sub_t = struct {
    bool ok
    // Local subrs from the table start (u32); 0 when none.
    int subrs
    int vs_index
    bool has_matrix
    cff_matrix_t matrix
}

// CffFontRef::subfont (FontDict::new, Subfont::new).
fn cff_subfont(font_sfnt_t f, cff_font_t c, int index, font_coords_t coords, vec<int> values, vec<bool> fixed):cff_sub_t {
    var data = f.data
    var len = f.len
    var table_len = c.limit - c.table
    var sub = cff_sub_t{}
    var start = c.private_start
    var end = c.private_end
    if c.kind != 0 {
        var dict = cff_index_get(data, len, c.fdarray, index)
        if dict[0] < 0 { return cff_sub_t{} }
        var has_range = false
        var pstart = 0
        var psize = 0
        var d = cff_dict_open(data, len, dict[0], dict[1] - dict[0], values, fixed, false)
        for true {
            var op = d.next()
            if op == CFF_DICT_DONE { break }
            if op == CFF_DICT_ERR { return cff_sub_t{} }
            if op == 18 {
                has_range = true
                pstart = d.b
                psize = d.a
            } else if op == 1207 {
                sub.has_matrix = true
                sub.matrix = d.matrix
            }
        }
        if !has_range || pstart < 0 || psize < 0 || pstart + psize > table_len { return cff_sub_t{} }
        start = c.table + pstart
        end = start + psize
    }
    var p = cff_dict_open(data, len, start, end - start, values, fixed, true)
    p.blend = cff_blend_state(f, c, 0, coords)
    p.has_blend = p.blend.ok
    var rel = start - c.table
    for true {
        var op = p.next()
        if op == CFF_DICT_DONE { break }
        if op == 19 {
            // range.start.checked_add(offset as usize) as u32.
            if p.a < 0 && rel + p.a >= 0 { return cff_sub_t{} }
            sub.subrs = (rel + p.a) & 0xFFFFFFFF
        } else if op == 22 {
            sub.vs_index = p.a
        }
    }
    sub.ok = true
    return sub
}

// Transform: the font matrix (when not the identity) and the scale.
type cff_transform_t = struct {
    bool has_matrix
    [int; 6] m
    bool scaled
    int scale
}

// CffFontRef::transform; ppem 0 for none.
fn cff_transform(cff_font_t c, cff_sub_t sub, f32 ppem):cff_transform_t {
    var t = cff_transform_t{}
    var upem = c.upem
    if ppem > (0.0 as f32) {
        var u = upem
        if u < 1 { u = 1 }
        t.scaled = true
        t.scale = cff_div(cff_wrap((ppem * (64.0 as f32)) as int), u)
    }
    var has = false
    var m = cff_matrix_t{}
    if c.has_matrix {
        has = true
        if sub.has_matrix { m = cff_matrix_combine(c.matrix, sub.matrix) } else { m = c.matrix }
    } else if sub.has_matrix {
        has = true
        m = cff_matrix_normalize(sub.matrix)
    }
    if has {
        if m.scale != upem {
            var original = cff_fixed(64)
            if t.scaled { original = t.scale }
            t.scale = cff_mul_div(original, upem, m.scale)
            t.scaled = true
        }
        var mm = m.m
        if !(mm[0] == 0x10000 && mm[1] == 0 && mm[2] == 0 && mm[3] == 0x10000 && mm[4] == 0 && mm[5] == 0) {
            t.has_matrix = true
            t.m = mm
        }
    }
    return t
}

// ---------------------------------------------------------------------------
// seac components (charstring.rs seac_components, ps/cff/charset.rs)
// ---------------------------------------------------------------------------

// STANDARD_ENCODING: the string id of a standard encoding code.
fn cff_standard_sid(int code):int {
    if code < 32 { return 0 }
    if code <= 126 { return code - 31 }
    if code <= 160 { return 0 }
    if code <= 175 { return code - 65 }
    if code == 176 || code == 181 || code == 190 || code == 192 || code == 201 || code == 204 { return 0 }
    if code <= 180 { return code - 66 }
    if code <= 189 { return code - 67 }
    if code == 191 { return 123 }
    if code <= 200 { return code - 69 }
    if code <= 203 { return code - 70 }
    if code <= 207 { return code - 71 }
    if code == 208 { return 137 }
    if code == 225 { return 138 }
    if code == 227 { return 139 }
    if code >= 232 && code <= 235 { return code - 92 }
    if code == 241 { return 144 }
    if code == 245 { return 145 }
    if code >= 248 && code <= 251 { return code - 102 }
    return 0
}

// The glyph of a standard string (sid <= 149) in the Expert charsets.
fn cff_expert_gid(int sid, bool subset):int {
    if sid == 0 || sid == 1 { return sid }
    if subset {
        if sid >= 13 && sid <= 15 { return sid - 5 }
        if sid == 99 { return 11 }
        if sid == 27 || sid == 28 { return sid - 5 }
        if sid == 109 || sid == 110 { return sid - 68 }
        return -1
    }
    if sid >= 13 && sid <= 15 { return sid - 1 }
    if sid == 99 { return 15 }
    if sid == 27 || sid == 28 { return sid - 1 }
    if sid == 109 || sid == 110 { return sid - 63 }
    return -1
}

// Charset::glyph_id: kind 0 ISOAdobe, 1 Expert, 2 Expert subset, 3 the
// custom charset at `at`; -1 for none.
fn cff_charset_gid(anyptr data, int len, int kind, int at, int limit, int num_glyphs, int sid):int {
    var gid = -1
    if kind == 0 {
        if sid <= 228 { gid = sid }
    } else if kind == 1 || kind == 2 {
        gid = cff_expert_gid(sid, kind == 2)
    } else if sid == 0 {
        gid = 0
    } else {
        var format = cff_u8(data, len, at)
        if format == 0 {
            var take = num_glyphs - 1
            var n = (limit - (at + 1)) / 2
            if take > n { take = n }
            var i = 0
            for i < take {
                if cff_u16(data, len, at + 1 + 2 * i) == sid {
                    gid = i + 1
                    break
                }
                i += 1
            }
        } else {
            var rsize = 3
            if format == 2 { rsize = 4 }
            var count = (limit - (at + 1)) / rsize
            var g = 1
            var j = 0
            for j < count {
                var r = at + 1 + j * rsize
                var first = cff_u16(data, len, r)
                var n_left = cff_u8(data, len, r + 2)
                if format == 2 { n_left = cff_u16(data, len, r + 2) }
                if first <= sid && sid <= first + n_left {
                    gid = g + (sid - first)
                    if gid > 0xFFFFFFFF { gid = -1 }
                    break
                }
                g = g + n_left + 1
                if g > 0xFFFFFFFF { break }
                j += 1
            }
        }
    }
    if gid < 0 || gid >= num_glyphs { return -1 }
    return gid
}

// The charset Cff::charset(0) finds: kind (as cff_charset_gid), the custom
// data and the glyph count; kind -1 when it finds none.
type cff_charset_t = struct {
    int kind
    int at
    int num_glyphs
}

// Cff::charset(0) of the CFF table [table, limit).
fn cff_v1_charset(anyptr data, int len, int table, int limit, cff_v1_t v1):cff_charset_t {
    var none = cff_charset_t{kind: -1}
    var top = cff_index_get(data, len, v1.top_dicts, 0)
    if top[0] < 0 { return none }
    var table_len = limit - table
    var charset = -1
    var has_charset = false
    var num_glyphs = -1
    var values = vec<int>.alloc(&ac.heap, 0, CFF_MAX_STACK)
    var fixed = vec<bool>.alloc(&ac.heap, false, CFF_MAX_STACK)
    var d = cff_dict_open(data, len, top[0], top[1] - top[0], values, fixed, false)
    var found = true
    for true {
        var op = d.next()
        if op == CFF_DICT_DONE { break }
        if op == 15 {
            charset = d.a
            has_charset = true
        } else if op == 17 {
            if d.a < 0 || d.a > table_len {
                found = false
                break
            }
            var idx = cff_index_read(data, len, table + d.a, limit, false)
            if !idx.ok {
                found = false
                break
            }
            num_glyphs = idx.count
        } else if op == 1230 {
            found = false
            break
        }
    }
    values.deinit()
    fixed.deinit()
    if !found || !has_charset || num_glyphs < 0 { return none }
    if charset >= 0 && charset <= 2 { return cff_charset_t{kind: charset, num_glyphs: num_glyphs} }
    // A custom charset: CustomCharset::read.
    if charset < 0 || charset >= table_len { return none }
    var format = cff_u8(data, len, table + charset)
    if format < 0 || format > 2 { return none }
    return cff_charset_t{kind: 3, at: table + charset, num_glyphs: num_glyphs}
}

// The charstrings of a seac's base and accent.
type cff_seac_t = struct {
    bool ok
    int base_start
    int base_end
    int accent_start
    int accent_end
}

// CharstringContext::seac_components.
fn cff_seac_components(anyptr data, int len, cff_font_t c, int base_code, int accent_code):cff_seac_t {
    var v1 = cff_v1_read(data, len, c.table, c.limit)
    if !v1.ok { return cff_seac_t{} }
    var cs = cff_v1_charset(data, len, c.table, c.limit, v1)
    if cs.kind < 0 { cs = cff_charset_t{kind: 0, num_glyphs: c.charstrings.count} }
    if accent_code < 0 || accent_code > 255 || base_code < 0 || base_code > 255 { return cff_seac_t{} }
    var accent = cff_charset_gid(data, len, cs.kind, cs.at, c.limit, cs.num_glyphs, cff_standard_sid(accent_code))
    if accent < 0 { return cff_seac_t{} }
    var base = cff_charset_gid(data, len, cs.kind, cs.at, c.limit, cs.num_glyphs, cff_standard_sid(base_code))
    if base < 0 { return cff_seac_t{} }
    var a = cff_index_get(data, len, c.charstrings, accent)
    if a[0] < 0 { return cff_seac_t{} }
    var b = cff_index_get(data, len, c.charstrings, base)
    if b[0] < 0 { return cff_seac_t{} }
    return cff_seac_t{ok: true, base_start: b[0], base_end: b[1], accent_start: a[0], accent_end: a[1]}
}

// ---------------------------------------------------------------------------
// Charstrings (ps/charstring.rs)
// ---------------------------------------------------------------------------

// Charstring evaluation with the TransformSink and NopFilterSink adapters
// folded in.
type cff_eval_t = struct {
    anyptr data
    int len
    cff_font_t font
    cff_index_t gsubrs
    cff_index_t subrs
    int gsubr_bias
    int subr_bias
    bool has_blend
    cff_blend_t blend
    vec<int> values
    vec<bool> fixed
    int top
    int stack_ix
    bool is_open
    bool is_flexing
    bool seen_width
    bool in_seac
    int stem_count
    int x
    int y
    int ops
    [int; 32] storage
    bool failed
    // TransformSink: the font matrix, then scaled to 26.6 by `scale` or
    // whole font units.
    bool has_matrix
    [int; 6] m
    bool scaled
    int scale
    // NopFilterSink.
    bool f_open
    bool f_has_start
    int f_sx
    int f_sy
    int pending
    [int; 6] pv
    vec<outline_command_t> out
    // HintingSink (font_cff_hint.x) when hinted, between the charstring and the filter.
    ptr<cff_hint_sink_t> hint
}

fn cff_eval_t.fail(*self):bool {
    self.failed = true
    return false
}

fn cff_eval_t.push_raw(*self, int value, bool is_fixed):bool {
    if self.top >= CFF_MAX_STACK { return self.fail() }
    self.values[self.top] = cff_wrap(value)
    self.fixed[self.top] = is_fixed
    self.top += 1
    return true
}

fn cff_eval_t.push_int(*self, int value):bool { return self.push_raw(value, false) }
fn cff_eval_t.push_fixed(*self, int value):bool { return self.push_raw(value, true) }

// Stack::get_fixed: any slot of the array, past the top included.
fn cff_eval_t.get_fixed(self, int i):int {
    if i < 0 || i >= CFF_MAX_STACK { return 0 }
    if self.fixed[i] { return self.values[i] }
    return cff_fixed(self.values[i])
}

// Stack::pop: the index popped; 0 on an empty stack.
fn cff_eval_t.pop(*self):int {
    if self.top > 0 {
        self.top -= 1
        return self.top
    }
    return 0
}

fn cff_eval_t.pop_fixed(*self):int { return self.get_fixed(self.pop()) }

// Stack::pop_i32; a fixed value fails the glyph.
fn cff_eval_t.pop_i32(*self):int {
    var i = self.pop()
    if self.fixed[i] {
        self.failed = true
        return 0
    }
    return self.values[i]
}

// Stack::fixed_array: two values from `first`, zero past the top.
fn cff_eval_t.pair(self, int first):(int, int) {
    var a = 0
    var b = 0
    if first < self.top { a = self.get_fixed(first) }
    if first + 1 < self.top { b = self.get_fixed(first + 1) }
    return (a, b)
}

fn cff_eval_t.reset_stack(*self) {
    self.top = 0
    self.stack_ix = 0
}

// TransformSink::transform.
fn cff_eval_t.map(self, int x, int y):(int, int) {
    var cx = cff_mul(x, 0x400) >> 10
    var cy = cff_mul(y, 0x400) >> 10
    if self.has_matrix {
        var bx = cx
        var by = cy
        cx = cff_wrap(cff_wrap(cff_mul(self.m[0], bx) + cff_mul(self.m[2], by)) + self.m[4])
        cy = cff_wrap(cff_wrap(cff_mul(self.m[1], bx) + cff_mul(self.m[3], by)) + self.m[5])
    }
    if self.scaled { return (cff_wrap(cff_mul(cx, self.scale) << 10), cff_wrap(cff_mul(cy, self.scale) << 10)) }
    return (cff_wrap(cx << 16), cff_wrap(cy << 16))
}

fn cff_to_f32(int bits):f32 { return (bits as f32) * ((1.0 / 65536.0) as f32) }

fn cff_eval_t.flush(*self, bool for_close) {
    var kind = self.pending
    self.pending = 0
    if kind == 1 {
        if !for_close {
            self.f_open = true
            self.out.push(outline_move(cff_to_f32(self.pv[0]), cff_to_f32(self.pv[1])))
            self.f_has_start = true
            self.f_sx = self.pv[0]
            self.f_sy = self.pv[1]
        }
    } else if kind == 2 {
        if !for_close || !self.f_has_start || self.f_sx != self.pv[0] || self.f_sy != self.pv[1] {
            self.out.push(outline_line(cff_to_f32(self.pv[0]), cff_to_f32(self.pv[1])))
        }
    } else if kind == 3 {
        self.out.push(outline_cubic(cff_to_f32(self.pv[0]), cff_to_f32(self.pv[1]), cff_to_f32(self.pv[2]), cff_to_f32(self.pv[3]), cff_to_f32(self.pv[4]), cff_to_f32(self.pv[5])))
    }
}

fn cff_eval_t.target_is(self, int x, int y):bool {
    if self.pending == 1 || self.pending == 2 { return self.pv[0] == x && self.pv[1] == y }
    if self.pending == 3 { return self.pv[4] == x && self.pv[5] == y }
    return false
}

fn cff_eval_t.sink_move(*self, int x, int y) {
    if self.hint != null {
        self.hint_move(x, y)
        return
    }
    var p = self.map(x, y)
    self.nop_move(p[0], p[1])
}

fn cff_eval_t.nop_move(*self, int x, int y) {
    self.pending = 1
    self.pv[0] = x
    self.pv[1] = y
}

fn cff_eval_t.sink_line(*self, int x, int y) {
    if self.hint != null {
        self.hint_line(x, y)
        return
    }
    var p = self.map(x, y)
    self.nop_line(p[0], p[1])
}

fn cff_eval_t.nop_line(*self, int x, int y) {
    if self.target_is(x, y) { return }
    self.flush(false)
    self.pending = 2
    self.pv[0] = x
    self.pv[1] = y
}

fn cff_eval_t.sink_curve(*self, int x0, int y0, int x1, int y1, int x, int y) {
    if self.hint != null {
        self.hint_curve(x0, y0, x1, y1, x, y)
        return
    }
    var a = self.map(x0, y0)
    var b = self.map(x1, y1)
    var e = self.map(x, y)
    self.nop_curve(a[0], a[1], b[0], b[1], e[0], e[1])
}

fn cff_eval_t.nop_curve(*self, int x0, int y0, int x1, int y1, int x, int y) {
    self.flush(false)
    self.pending = 3
    self.pv[0] = x0
    self.pv[1] = y0
    self.pv[2] = x1
    self.pv[3] = y1
    self.pv[4] = x
    self.pv[5] = y
}

// HintingSink::close does nothing: it closes a subpath at the next move or the end.
fn cff_eval_t.sink_close(*self) {
    if self.hint != null { return }
    self.nop_close()
}

fn cff_eval_t.nop_close(*self) {
    self.flush(true)
    if self.f_open {
        self.out.push(outline_close())
        self.f_open = false
    }
}

fn cff_eval_t.ensure_open(*self) {
    if !self.is_open {
        self.sink_move(0, 0)
        self.is_open = true
    }
}

fn cff_eval_t.emit_line(*self) {
    self.ensure_open()
    self.sink_line(self.x, self.y)
}

fn cff_eval_t.read_width(*self) {
    self.seen_width = true
}

// Evaluator::emit_curves: `n` points by `modes`, a curve for each three.
fn cff_eval_t.emit_curves(*self, [int; 6] modes, int n) {
    var ix = self.x
    var iy = self.y
    var count = 0
    var p0x = 0
    var p0y = 0
    var p1x = 0
    var p1y = 0
    self.ensure_open()
    var k = 0
    for k < n {
        var mode = modes[k]
        var at = self.stack_ix
        var used = 1
        if mode == CFF_DXDY {
            self.x = cff_wrap(self.x + self.get_fixed(at))
            self.y = cff_wrap(self.y + self.get_fixed(at + 1))
            used = 2
        } else if mode == CFF_XDY {
            self.y = cff_wrap(self.y + self.get_fixed(at))
        } else if mode == CFF_DXY {
            self.x = cff_wrap(self.x + self.get_fixed(at))
        } else if mode == CFF_DX_INITIAL_Y {
            self.x = cff_wrap(self.x + self.get_fixed(at))
            self.y = iy
        } else if mode == CFF_DLARGER {
            var delta = self.get_fixed(at)
            if cff_abs(cff_wrap(self.x - ix)) > cff_abs(cff_wrap(self.y - iy)) {
                self.x = cff_wrap(self.x + delta)
                self.y = iy
            } else {
                self.y = cff_wrap(self.y + delta)
                self.x = ix
            }
        } else if mode == CFF_DX_DY || mode == CFF_DX_NO_DY {
            self.x = cff_wrap(self.x + self.get_fixed(at))
            if mode == CFF_DX_DY {
                self.y = cff_wrap(self.y + self.get_fixed(at + 1))
                used = 2
            }
        } else {
            self.y = cff_wrap(self.y + self.get_fixed(at))
            if mode == CFF_DY_DX {
                self.x = cff_wrap(self.x + self.get_fixed(at + 1))
                used = 2
            }
        }
        self.stack_ix += used
        if count == 2 {
            self.sink_curve(p0x, p0y, p1x, p1y, self.x, self.y)
            count = 0
        } else if count == 0 {
            p0x = self.x
            p0y = self.y
            count = 1
        } else {
            p1x = self.x
            p1y = self.y
            count = 2
        }
        k += 1
    }
}

fn cff_modes(int a, int b, int c):[int; 6] {
    [int; 6] m = [a, b, c, 0, 0, 0]
    return m
}

fn cff_modes6(int a, int b, int c, int d, int e, int f):[int; 6] {
    [int; 6] m = [a, b, c, d, e, f]
    return m
}

fn cff_eval_t.coords_remaining(self):int {
    if self.stack_ix >= self.top { return 0 }
    return self.top - self.stack_ix
}

// Hint operators: an odd count starts with the width.
fn cff_eval_t.stems(*self) {
    var count = self.top
    if (self.top & 1) != 0 && !self.seen_width {
        self.read_width()
        count = self.top - 1
    }
    self.seen_width = true
    self.stem_count += count / 2
}

fn cff_eval_t.handle_flex(*self) {
    var final_y = self.pop_fixed()
    var final_x = self.pop_fixed()
    self.pop_fixed()
    var p3y = self.pop_fixed()
    var p3x = self.pop_fixed()
    var bcp4y = self.pop_fixed()
    var bcp4x = self.pop_fixed()
    var bcp3y = self.pop_fixed()
    var bcp3x = self.pop_fixed()
    var p2y = self.pop_fixed()
    var p2x = self.pop_fixed()
    var bcp2y = self.pop_fixed()
    var bcp2x = self.pop_fixed()
    var bcp1y = self.pop_fixed()
    var bcp1x = self.pop_fixed()
    var rpy = self.pop_fixed()
    var rpx = self.pop_fixed()
    self.reset_stack()
    self.push_fixed(bcp1x + rpx)
    self.push_fixed(bcp1y + rpy)
    self.push_fixed(bcp2x)
    self.push_fixed(bcp2y)
    self.push_fixed(p2x)
    self.push_fixed(p2y)
    self.emit_curves(cff_modes(CFF_DXDY, CFF_DXDY, CFF_DXDY), 3)
    self.reset_stack()
    self.push_fixed(bcp3x)
    self.push_fixed(bcp3y)
    self.push_fixed(bcp4x)
    self.push_fixed(bcp4y)
    self.push_fixed(p3x)
    self.push_fixed(p3y)
    self.emit_curves(cff_modes(CFF_DXDY, CFF_DXDY, CFF_DXDY), 3)
    self.reset_stack()
    self.push_fixed(final_x)
    self.push_fixed(final_y)
}

fn cff_eval_t.subr(self, bool global, int index):(int, int) {
    if global { return cff_index_get(self.data, self.len, self.gsubrs, index + self.gsubr_bias) }
    return cff_index_get(self.data, self.len, self.subrs, index + self.subr_bias)
}

// Evaluator::handle_seac: an accented glyph from two others. The implicit
// form (endchar) draws the accent first, the explicit one (seac) the base.
fn cff_eval_t.handle_seac(*self, bool is_explicit, int depth):bool {
    if self.in_seac { return self.fail() }
    self.in_seac = true
    var accent_code = self.pop_i32()
    if self.failed { return false }
    var base_code = self.pop_i32()
    if self.failed { return false }
    var comps = cff_seac_components(self.data, self.len, self.font, base_code, accent_code)
    if !comps.ok { return self.fail() }
    var dy = self.pop_fixed()
    var dx = self.pop_fixed()
    if self.top > 0 && !self.seen_width {
        self.pop_fixed()
        self.seen_width = true
    }
    var seen_width = self.seen_width
    var bx = self.x
    var by = self.y
    if is_explicit {
        bx = 0
        by = 0
    }
    var k = 0
    for k < 2 {
        var start = comps.accent_start
        var end = comps.accent_end
        var cx = dx
        var cy = dy
        if (k == 0) == is_explicit {
            start = comps.base_start
            end = comps.base_end
            cx = bx
            cy = by
        }
        self.reset_stack()
        self.seen_width = false
        if self.hint != null { self.hint.clear_hints() }
        self.stem_count = 0
        self.x = cx
        self.y = cy
        self.run(start, end, depth + 1)
        if self.failed { return false }
        k += 1
    }
    self.seen_width = seen_width
    self.in_seac = false
    return true
}

// Evaluator::evaluate_operator for Type 2; false stops the charstring.
fn cff_eval_t.operator(*self, int op, ptr<int> cursor, int end, int depth):bool {
    if op == 14 {
        // endchar
        var n = self.top
        if (n == 1 || n == 5) && !self.seen_width { self.read_width() }
        self.seen_width = true
        if n > 1 { self.handle_seac(false, depth) }
        return false
    }
    if op == 11 { return false }
    if op == 1 || op == 3 || op == 18 || op == 23 {
        if self.hint != null && (op == 1 || op == 18) { self.hint_stems() }
        self.stems()
        self.reset_stack()
        return true
    }
    if op == 19 || op == 20 {
        self.stems()
        var bytes = (self.stem_count + 7) / 8
        if *cursor + bytes > end { return self.fail() }
        if self.hint != null { self.hint_mask_at(op == 19, *cursor, bytes) }
        *cursor = *cursor + bytes
        self.reset_stack()
        return true
    }
    if op == 21 {
        if self.top > 2 && !self.seen_width { self.read_width() }
        self.seen_width = true
        if !self.is_flexing {
            var dy = self.pop_fixed()
            var dx = self.pop_fixed()
            self.x = cff_wrap(self.x + dx)
            self.y = cff_wrap(self.y + dy)
            if !self.is_open { self.is_open = true } else { self.sink_close() }
            self.sink_move(self.x, self.y)
            self.reset_stack()
        }
        return true
    }
    if op == 22 || op == 4 {
        if self.top > 1 && !self.seen_width { self.read_width() }
        self.seen_width = true
        if self.is_flexing {
            if !self.push_int(0) { return false }
            if op == 4 {
                if self.top < 2 { return self.fail() }
                var a = self.top - 1
                var tv = self.values[a]
                var tf = self.fixed[a]
                self.values[a] = self.values[a - 1]
                self.fixed[a] = self.fixed[a - 1]
                self.values[a - 1] = tv
                self.fixed[a - 1] = tf
            }
        } else {
            var delta = self.pop_fixed()
            if op == 22 { self.x = cff_wrap(self.x + delta) } else { self.y = cff_wrap(self.y + delta) }
            if !self.is_open { self.is_open = true } else { self.sink_close() }
            self.sink_move(self.x, self.y)
            self.reset_stack()
        }
        return true
    }
    if op == 5 {
        var i = 0
        for i < self.top {
            var d = self.pair(i)
            self.x = cff_wrap(self.x + d[0])
            self.y = cff_wrap(self.y + d[1])
            self.emit_line()
            i += 2
        }
        self.reset_stack()
        return true
    }
    if op == 6 || op == 7 {
        var is_x = op == 6
        var j = 0
        for j < self.top {
            var delta = self.get_fixed(j)
            if is_x { self.x = cff_wrap(self.x + delta) } else { self.y = cff_wrap(self.y + delta) }
            is_x = !is_x
            self.emit_line()
            j += 1
        }
        self.reset_stack()
        return true
    }
    if op == 27 || op == 26 {
        // hhcurveto, vvcurveto
        var count1 = self.top
        var count = count1 & ~2
        self.stack_ix = count1 - count
        for self.stack_ix < count {
            if ((count - self.stack_ix) & 1) != 0 {
                if op == 27 { self.y = cff_wrap(self.y + self.get_fixed(self.stack_ix)) } else { self.x = cff_wrap(self.x + self.get_fixed(self.stack_ix)) }
                self.stack_ix += 1
            }
            if op == 27 {
                self.emit_curves(cff_modes(CFF_DXY, CFF_DXDY, CFF_DXY), 3)
            } else {
                self.emit_curves(cff_modes(CFF_XDY, CFF_DXDY, CFF_XDY), 3)
            }
        }
        self.reset_stack()
        return true
    }
    if op == 31 || op == 30 {
        // hvcurveto, vhcurveto
        var count1 = self.top
        var count = count1 & ~2
        var horizontal = op == 31
        self.stack_ix = count1 - count
        for self.stack_ix < count {
            var last = count - self.stack_ix == 5
            if horizontal {
                var m3 = CFF_DY_NO_DX
                if last { m3 = CFF_DY_DX }
                self.emit_curves(cff_modes(CFF_DXY, CFF_DXDY, m3), 3)
            } else {
                var m3b = CFF_DX_NO_DY
                if last { m3b = CFF_DX_DY }
                self.emit_curves(cff_modes(CFF_XDY, CFF_DXDY, m3b), 3)
            }
            horizontal = !horizontal
        }
        self.reset_stack()
        return true
    }
    if op == 8 || op == 24 {
        // rrcurveto, rcurveline
        for self.coords_remaining() >= 6 {
            self.emit_curves(cff_modes(CFF_DXDY, CFF_DXDY, CFF_DXDY), 3)
        }
        if op == 24 {
            var d2 = self.pair(self.stack_ix)
            self.x = cff_wrap(self.x + d2[0])
            self.y = cff_wrap(self.y + d2[1])
            self.emit_line()
        }
        self.reset_stack()
        return true
    }
    if op == 25 {
        // rlinecurve
        for self.coords_remaining() > 6 {
            var d3 = self.pair(self.stack_ix)
            self.x = cff_wrap(self.x + d3[0])
            self.y = cff_wrap(self.y + d3[1])
            self.emit_line()
            self.stack_ix += 2
        }
        for self.coords_remaining() >= 6 {
            self.emit_curves(cff_modes(CFF_DXDY, CFF_DXDY, CFF_DXDY), 3)
        }
        self.reset_stack()
        return true
    }
    if op == 10 || op == 29 {
        var index = self.pop_i32()
        if self.failed { return false }
        var range = self.subr(op == 29, index)
        if range[0] < 0 { return self.fail() }
        self.run(range[0], range[1], depth + 1)
        return !self.failed
    }
    if op == 15 {
        // vsindex
        if !self.has_blend { return self.fail() }
        var store_index = self.pop_i32()
        if self.failed { return false }
        var bl = self.blend
        var set = bl.set_store_index(store_index & 0xFFFF)
        self.blend = bl
        if !set { return self.fail() }
        return true
    }
    if op == 16 {
        // blend
        if !self.has_blend { return self.fail() }
        var blended = cff_apply_blend(self.values, self.fixed, self.top, self.blend)
        if blended < 0 { return self.fail() }
        self.top = blended
        return true
    }
    if op == 1206 {
        // seac
        return self.handle_seac(true, depth)
    }
    if op == 13 || op == 1233 || op == 1217 || op == 1200 {
        // hsbw, setcurrentpoint, pop: Type 1 only; dotsection: nothing.
        return true
    }
    if op == 1207 { return true }
    if op == 1201 || op == 1202 {
        self.reset_stack()
        return true
    }
    if op == 1235 {
        // flex
        self.emit_curves(cff_modes6(CFF_DXDY, CFF_DXDY, CFF_DXDY, CFF_DXDY, CFF_DXDY, CFF_DXDY), 6)
        self.reset_stack()
        return true
    }
    if op == 1234 {
        // hflex
        self.emit_curves(cff_modes6(CFF_DXY, CFF_DXDY, CFF_DXY, CFF_DXY, CFF_DX_INITIAL_Y, CFF_DXY), 6)
        self.reset_stack()
        return true
    }
    if op == 1236 {
        // hflex1
        self.emit_curves(cff_modes6(CFF_DXDY, CFF_DXDY, CFF_DXY, CFF_DXY, CFF_DXDY, CFF_DX_INITIAL_Y), 6)
        self.reset_stack()
        return true
    }
    if op == 1237 {
        // flex1
        self.emit_curves(cff_modes6(CFF_DXDY, CFF_DXDY, CFF_DXDY, CFF_DXDY, CFF_DXDY, CFF_DLARGER), 6)
        self.reset_stack()
        return true
    }
    if op == 1203 || op == 1204 || op == 1215 {
        // and, or, eq
        var b = self.pop_fixed()
        var a = self.pop_fixed()
        var answer = false
        if op == 1203 {
            answer = a != 0 && b != 0
        } else if op == 1204 {
            answer = a != 0 || b != 0
        } else {
            answer = a == b
        }
        var v = 0
        if answer { v = 1 }
        return self.push_int(v)
    }
    if op == 1205 {
        var a1 = self.pop_fixed()
        var v1 = 0
        if a1 == 0 { v1 = 1 }
        return self.push_int(v1)
    }
    if op == 1209 || op == 1214 {
        // abs, neg
        var a2 = self.pop_fixed()
        var r = 0
        if a2 < -0x7FFFFFFF {
            r = 0x7FFFFFFF
        } else if op == 1209 {
            r = cff_abs(a2)
        } else {
            r = cff_wrap(-a2)
        }
        return self.push_fixed(r)
    }
    if op == 1210 || op == 1211 {
        var b2 = self.pop_fixed()
        var a3 = self.pop_fixed()
        if op == 1210 { return self.push_fixed(a3 + b2) }
        return self.push_fixed(a3 - b2)
    }
    if op == 1224 {
        var b3 = self.pop_fixed()
        var a4 = self.pop_fixed()
        return self.push_fixed(cff_mul(a4, b3))
    }
    if op == 1212 {
        // div (Type 2: both as fixed)
        var bi = self.pop()
        var ai = self.pop()
        var a5 = self.get_fixed(ai)
        var b5 = self.get_fixed(bi)
        return self.push_fixed(cff_div(a5, b5))
    }
    if op == 1226 {
        return self.push_fixed(cff_sqrt(self.pop_fixed()))
    }
    if op == 1218 {
        self.pop_fixed()
        return true
    }
    if op == 1227 {
        var a6 = self.pop_fixed()
        if !self.push_fixed(a6) { return false }
        return self.push_fixed(a6)
    }
    if op == 1228 {
        if self.top < 2 { return self.fail() }
        var t = self.top - 1
        var sv = self.values[t]
        var sf = self.fixed[t]
        self.values[t] = self.values[t - 1]
        self.fixed[t] = self.fixed[t - 1]
        self.values[t - 1] = sv
        self.fixed[t - 1] = sf
        return true
    }
    if op == 1229 {
        // index
        var idx = self.pop_i32()
        if self.failed { return false }
        var n2 = self.top
        if n2 > 0 {
            var from_bottom = 0
            if idx < 0 {
                from_bottom = n2 - 1
            } else if idx >= n2 {
                from_bottom = 0
            } else {
                from_bottom = n2 - 1 - idx
            }
            return self.push_fixed(self.get_fixed(from_bottom))
        }
        return true
    }
    if op == 1230 {
        // roll
        var shift = self.pop_i32()
        var cnt = self.pop_i32()
        if self.failed { return false }
        if cnt < 2 { return true }
        if cnt > self.top { return self.fail() }
        var offset = self.top - cnt
        // -(shift.wrapping_neg() % n): i32::MIN stays negative.
        var sh = shift % cnt
        if shift == -2147483648 { sh = -sh }
        if sh == 0 { return true }
        var start_idx = -1
        var at = -1
        var lv = 0
        var lf = false
        var r2 = 0
        for r2 < cnt {
            if start_idx == at {
                start_idx += 1
                at = start_idx
                lv = self.values[offset + at]
                lf = self.fixed[offset + at]
            }
            at += sh
            if at >= cnt { at -= cnt } else if at < 0 { at += cnt }
            var u = offset + at
            var tv2 = self.values[u]
            var tf2 = self.fixed[u]
            self.values[u] = lv
            self.fixed[u] = lf
            lv = tv2
            lf = tf2
            r2 += 1
        }
        return true
    }
    if op == 1220 {
        // put
        var pi = self.pop_i32()
        var pv = self.pop_fixed()
        if self.failed { return false }
        if pi >= 0 && pi < CFF_STORAGE { self.storage[pi] = pv }
        return true
    }
    if op == 1221 {
        // get
        var gi = self.pop_i32()
        if self.failed { return false }
        if gi >= 0 && gi < CFF_STORAGE { return self.push_fixed(self.storage[gi]) }
        return true
    }
    if op == 1222 {
        // ifelse
        var c2 = self.pop_fixed()
        var c1 = self.pop_fixed()
        var g2 = self.pop_fixed()
        var g1 = self.pop_fixed()
        if c1 <= c2 { return self.push_fixed(g1) }
        return self.push_fixed(g2)
    }
    if op == 1216 {
        // callothersubr
        var subr_idx = self.pop_i32()
        if self.failed { return false }
        var num_args = self.pop_i32()
        if self.failed { return false }
        if subr_idx == 0 && num_args == 3 {
            self.is_flexing = false
            self.ensure_open()
            self.handle_flex()
            return !self.failed
        }
        if subr_idx == 1 && num_args == 0 {
            self.is_flexing = true
            return true
        }
        if subr_idx == 12 || subr_idx == 13 {
            self.reset_stack()
            return true
        }
        // Multiple master blends: no weight vector, so the glyph fails.
        if subr_idx >= 14 && subr_idx <= 18 { return self.fail() }
        if (subr_idx >= 19 && subr_idx <= 25) || subr_idx == 27 {
            // handle_build_char without a weight vector.
            if subr_idx >= 20 && subr_idx <= 23 && num_args == 2 {
                var ob = self.pop_fixed()
                var oa = self.pop_fixed()
                var res = 0
                if subr_idx == 20 {
                    res = cff_wrap(oa + ob)
                } else if subr_idx == 21 {
                    res = cff_wrap(oa - ob)
                } else if subr_idx == 22 {
                    res = cff_mul(oa, ob)
                } else {
                    if ob == 0 { return self.fail() }
                    res = cff_div(oa, ob)
                }
                return self.push_fixed(res)
            }
            if subr_idx == 27 && num_args == 4 {
                var od = self.pop_fixed()
                var oc = self.pop_fixed()
                var ob2 = self.pop_fixed()
                var oa2 = self.pop_fixed()
                if oc <= od { return self.push_fixed(oa2) }
                return self.push_fixed(ob2)
            }
            return self.fail()
        }
        // Stack::drop; a count below zero reads as a huge usize.
        if num_args < 0 || num_args >= self.top {
            self.top = 0
        } else {
            self.top -= num_args
        }
        return true
    }
    // Unknown operators clear the stack.
    self.reset_stack()
    return true
}

// Operators read-fonts knows; others clear the stack.
fn cff_known_operator(int op):bool {
    if op < 1200 {
        return op == 1 || (op >= 3 && op <= 8) || op == 10 || op == 11 || (op >= 13 && op <= 16) || (op >= 18 && op <= 27) || (op >= 29 && op <= 31)
    }
    var x = op - 1200
    if x <= 7 || (x >= 9 && x <= 12) || x == 14 || x == 15 || (x >= 16 && x <= 18) || (x >= 20 && x <= 22) || x == 24 || (x >= 26 && x <= 30) || (x >= 33 && x <= 37) { return true }
    return false
}

// Evaluator::evaluate_impl: true when the charstring reached endchar.
fn cff_eval_t.run(*self, int start, int end, int depth):bool {
    if depth > CFF_NESTING_LIMIT {
        self.failed = true
        return false
    }
    var p = start
    var seen_endchar = false
    for p < end && !self.failed {
        self.ops += 1
        if self.ops > CFF_MAX_OPERATIONS {
            self.failed = true
            return false
        }
        var b0 = cff_u8(self.data, self.len, p)
        p += 1
        if b0 >= 32 && b0 <= 246 {
            if !self.push_int(b0 - 139) { return false }
        } else if b0 >= 247 && b0 <= 250 {
            if p >= end { return self.fail() }
            if !self.push_int((b0 - 247) * 256 + cff_u8(self.data, self.len, p) + 108) { return false }
            p += 1
        } else if b0 >= 251 && b0 <= 254 {
            if p >= end { return self.fail() }
            if !self.push_int(-(b0 - 251) * 256 - cff_u8(self.data, self.len, p) - 108) { return false }
            p += 1
        } else if b0 == 28 {
            if p + 2 > end { return self.fail() }
            if !self.push_int(font_sfnt_i16(self.data, self.len, p)) { return false }
            p += 2
        } else if b0 == 255 {
            if p + 4 > end { return self.fail() }
            if !self.push_fixed(cff_wrap(font_sfnt_u32(self.data, self.len, p))) { return false }
            p += 4
        } else {
            var op = b0
            var known = true
            if b0 == 12 {
                if p >= end {
                    known = false
                } else {
                    op = 1200 + cff_u8(self.data, self.len, p)
                    p += 1
                }
            }
            if known && cff_known_operator(op) {
                if op == 14 { seen_endchar = true }
                if !self.operator(op, &p, end, depth) { break }
            } else {
                self.reset_stack()
            }
        }
    }
    return seen_endchar
}

// CffGlyph::draw for `gid` at `coords`: CffFontRef::subfont_index,
// subfont, transform and evaluate_charstring. False when it fails.
fn cff_eval_t.draw(*self, font_sfnt_t f, int gid, f32 ppem, font_coords_t coords):bool {
    var c = cff_open(f, self.values, self.fixed)
    if !c.ok { return false }
    var fd = cff_subfont_index(f, c, gid)
    if fd < 0 { return false }
    var sub = cff_subfont(f, c, fd, coords, self.values, self.fixed)
    if !sub.ok { return false }
    var t = cff_transform(c, sub, ppem)
    self.has_matrix = t.has_matrix
    self.m = t.m
    self.scaled = t.scaled
    self.scale = t.scale
    self.font = c
    self.blend = cff_blend_state(f, c, sub.vs_index, coords)
    self.has_blend = self.blend.ok
    if sub.subrs != 0 {
        if sub.subrs > c.limit - c.table { return false }
        self.subrs = cff_index_new(f.data, f.len, c.table + sub.subrs, c.limit, c.is_cff2)
        if !self.subrs.ok { return false }
    }
    self.subr_bias = cff_subr_bias(self.subrs.count)
    self.gsubrs = c.gsubrs
    self.gsubr_bias = cff_subr_bias(c.gsubrs.count)
    var cs = cff_index_get(f.data, f.len, c.charstrings, gid)
    if cs[0] < 0 { return false }
    cff_zero(self.values, self.fixed)
    var seen = self.run(cs[0], cs[1], 0)
    if !self.failed && !seen {
        // FreeType ends a CFF charstring with an implied endchar.
        var none = 0
        self.operator(14, &none, 0, 0)
    }
    return self.finish()
}

// evaluate's end: the open subpath closed, then the sinks finished.
fn cff_eval_t.finish(*self):bool {
    if self.failed { return false }
    if self.is_open { self.sink_close() }
    if self.hint != null { self.hint_close_subpath() }
    self.nop_close()
    return true
}

// The outline of `glyph` at `coords`, y up: in pixels at `ppem` (26.6 points
// as cpui scales them), or in whole font units when `ppem` is 0. `ok` is
// false when the face has no CFF or CFF2 outline for the glyph.
pub fn font_cff_commands_at(font_sfnt_t f, u16 glyph, f32 ppem, font_coords_t coords):font_sfnt_outline_units_t {
    var gid = glyph as int
    var none = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    if !f.ok || gid >= f.num_glyphs { return font_sfnt_outline_units_t{ok: false, commands: none} }
    var values = vec<int>.alloc(&ac.heap, 0, CFF_MAX_STACK)
    var fixed = vec<bool>.alloc(&ac.heap, false, CFF_MAX_STACK)
    var e = cff_eval_t{data: f.data, len: f.len, values: values, fixed: fixed, out: none}
    var drawn = e.draw(f, gid, ppem, coords)
    values.deinit()
    fixed.deinit()
    if !drawn {
        e.out.deinit()
        return font_sfnt_outline_units_t{ok: false, commands: vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)}
    }
    return font_sfnt_outline_units_t{ok: true, commands: e.out}
}

// The outline in em, y down, with the advance in em (font_sfnt_outline), at
// `coords`.
pub fn font_cff_outline_at(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 skew):outline_glyph_option_t {
    if f.units_per_em <= 0 { return outline_glyph_option_t{} }
    var got = font_cff_commands_at(f, glyph, 0.0 as f32, coords)
    if !got.ok { return outline_glyph_option_t{} }
    return outline_glyph_of_units(got.commands, font_var_advance(f, glyph, coords), f.units_per_em as f32, skew)
}

// The outline in pixels at `ppem`, y down, as the rasterizer draws it
// (`pixels`: not scaled again), at `coords`.
pub fn font_cff_outline_px_at(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 ppem):outline_glyph_option_t {
    if f.units_per_em <= 0 || ppem <= (0.0 as f32) { return outline_glyph_option_t{} }
    var got = font_cff_commands_at(f, glyph, ppem, coords)
    if !got.ok { return outline_glyph_option_t{} }
    var cmds = got.commands
    var i = 0
    for i < cmds.len() {
        var c = cmds[i]
        c.y0 = -c.y0
        c.y1 = -c.y1
        c.y2 = -c.y2
        cmds[i] = c
        i += 1
    }
    var advance = font_var_advance(f, glyph, coords) / (f.units_per_em as f32)
    return outline_glyph_option_t{ok: true, value: outline_glyph_t{outline: cmds, advance: advance, pixels: true}}
}
