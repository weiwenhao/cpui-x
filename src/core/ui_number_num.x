mod core

import libc

// Port of the Num trait of crates/cpui/src/ui/number.rs for each of its types: i8, i16, i32, i64,
// u8, u16, u32, u64, f32 and f64. A value is kept as its own type would hold it, so that integers
// past 2^53 stay exact: `i` for the signed types, `u` for the unsigned ones, `f` for the floats.
// `ty` names the type (UI_NUM_*), Rust's monomorphization made a value.
//
// The f64-with-an-integer-flag helpers of ui_number.x stay for the widgets that use them; an f64
// bound as an integer reads as an i64 here and is written back as an f64.

pub const UI_NUM_F64 = 0
pub const UI_NUM_F32 = 1
pub const UI_NUM_I8 = 2
pub const UI_NUM_I16 = 3
pub const UI_NUM_I32 = 4
pub const UI_NUM_I64 = 5
pub const UI_NUM_U8 = 6
pub const UI_NUM_U16 = 7
pub const UI_NUM_U32 = 8
pub const UI_NUM_U64 = 9

pub type ui_num_t = struct {
    int ty
    f64 f
    i64 i
    u64 u
}

// The UI_NUM_* of N, the type of `sample`.
pub fn ui_num_type_of<N>(N sample):int {
    var h = @reflect_hash(N)
    if h == @reflect_hash(f64) { return UI_NUM_F64 }
    if h == @reflect_hash(f32) { return UI_NUM_F32 }
    if h == @reflect_hash(i8) { return UI_NUM_I8 }
    if h == @reflect_hash(i16) { return UI_NUM_I16 }
    if h == @reflect_hash(i32) { return UI_NUM_I32 }
    if h == @reflect_hash(u8) { return UI_NUM_U8 }
    if h == @reflect_hash(u16) { return UI_NUM_U16 }
    if h == @reflect_hash(u32) { return UI_NUM_U32 }
    if h == @reflect_hash(u64) { return UI_NUM_U64 }
    // i64, int and isize.
    return UI_NUM_I64
}

// Num::INTEGER
pub fn ui_num_integer(int ty):bool {
    return ty != UI_NUM_F64 && ty != UI_NUM_F32
}

fn ui_num_signed(int ty):bool {
    return ty >= UI_NUM_I8 && ty <= UI_NUM_I64
}

// The value of `v`, of N.
pub fn ui_num_of<N>(N v):ui_num_t {
    var ty = ui_num_type_of(v)
    var n = ui_num_t{ty: ty}
    if ty == UI_NUM_F64 || ty == UI_NUM_F32 {
        n.f = v as f64
    } else if ui_num_signed(ty) {
        n.i = v as i64
    } else {
        n.u = v as u64
    }
    return n
}

// The value as N, which it was made for.
pub fn ui_num_t.to<N>(self):N {
    if self.ty == UI_NUM_F64 || self.ty == UI_NUM_F32 { return self.f as N }
    if ui_num_signed(self.ty) { return self.i as N }
    return self.u as N
}

// Reads the N at `at`, `ty` being N's UI_NUM_*.
pub fn ui_num_read(anyptr at, int ty):ui_num_t {
    var n = ui_num_t{ty: ty}
    if ty == UI_NUM_F64 {
        n.f = *(at as ptr<f64>)
    } else if ty == UI_NUM_F32 {
        n.f = (*(at as ptr<f32>)) as f64
    } else if ty == UI_NUM_I8 {
        n.i = (*(at as ptr<i8>)) as i64
    } else if ty == UI_NUM_I16 {
        n.i = (*(at as ptr<i16>)) as i64
    } else if ty == UI_NUM_I32 {
        n.i = (*(at as ptr<i32>)) as i64
    } else if ty == UI_NUM_I64 {
        n.i = *(at as ptr<i64>)
    } else if ty == UI_NUM_U8 {
        n.u = (*(at as ptr<u8>)) as u64
    } else if ty == UI_NUM_U16 {
        n.u = (*(at as ptr<u16>)) as u64
    } else if ty == UI_NUM_U32 {
        n.u = (*(at as ptr<u32>)) as u64
    } else {
        n.u = *(at as ptr<u64>)
    }
    return n
}

// Writes `n` as the N at `at`.
pub fn ui_num_write_at(anyptr at, ui_num_t n):void {
    var ty = n.ty
    if ty == UI_NUM_F64 {
        *(at as ptr<f64>) = n.f
    } else if ty == UI_NUM_F32 {
        *(at as ptr<f32>) = n.f as f32
    } else if ty == UI_NUM_I8 {
        *(at as ptr<i8>) = n.i as i8
    } else if ty == UI_NUM_I16 {
        *(at as ptr<i16>) = n.i as i16
    } else if ty == UI_NUM_I32 {
        *(at as ptr<i32>) = n.i as i32
    } else if ty == UI_NUM_I64 {
        *(at as ptr<i64>) = n.i
    } else if ty == UI_NUM_U8 {
        *(at as ptr<u8>) = n.u as u8
    } else if ty == UI_NUM_U16 {
        *(at as ptr<u16>) = n.u as u16
    } else if ty == UI_NUM_U32 {
        *(at as ptr<u32>) = n.u as u32
    } else {
        *(at as ptr<u64>) = n.u
    }
}

// The least and greatest value of an integer type.
fn ui_num_signed_min(int ty):i64 {
    if ty == UI_NUM_I8 { return -128 }
    if ty == UI_NUM_I16 { return -32768 }
    if ty == UI_NUM_I32 { return -2147483648 }
    return (-9223372036854775807 as i64) - 1
}

fn ui_num_signed_max(int ty):i64 {
    if ty == UI_NUM_I8 { return 127 }
    if ty == UI_NUM_I16 { return 32767 }
    if ty == UI_NUM_I32 { return 2147483647 }
    return 9223372036854775807
}

fn ui_num_unsigned_max(int ty):u64 {
    if ty == UI_NUM_U8 { return 255 }
    if ty == UI_NUM_U16 { return 65535 }
    if ty == UI_NUM_U32 { return 4294967295 }
    return 18446744073709551615 as u64
}

// Num::to_f64
pub fn ui_num_t.to_f64(self):f64 {
    if !ui_num_integer(self.ty) { return self.f }
    if ui_num_signed(self.ty) { return self.i as f64 }
    return self.u as f64
}

// 2^63 and 2^64, where float-to-integer `as` saturates.
const UI_NUM_TWO_63 = 9223372036854775808.0
const UI_NUM_TWO_64 = 18446744073709551616.0

// Num::from_f64: rounds for integers and saturates out of range (float-to-integer `as`); NaN is 0.
pub fn ui_num_from_f64(int ty, f64 value):ui_num_t {
    var n = ui_num_t{ty: ty}
    if ty == UI_NUM_F64 {
        n.f = value
        return n
    }
    if ty == UI_NUM_F32 {
        n.f = (value as f32) as f64
        return n
    }
    var r = libc.round(value)
    if r != r { return n }
    if ui_num_signed(ty) {
        var lo = ui_num_signed_min(ty)
        var hi = ui_num_signed_max(ty)
        if r <= (lo as f64) {
            n.i = lo
        } else if r >= UI_NUM_TWO_63 || r >= (hi as f64) {
            n.i = hi
        } else {
            n.i = r as i64
        }
        return n
    }
    var max = ui_num_unsigned_max(ty)
    if r <= 0.0 {
        n.u = 0
    } else if r >= UI_NUM_TWO_64 || r >= (max as f64) {
        n.u = max
    } else {
        n.u = r as u64
    }
    return n
}

// self < other, within one type; false when either is NaN.
pub fn ui_num_t.less(self, ui_num_t other):bool {
    if !ui_num_integer(self.ty) { return self.f < other.f }
    if ui_num_signed(self.ty) { return self.i < other.i }
    return self.u < other.u
}

// a <= b, as PartialOrd has it: false when either is NaN.
pub fn ui_num_at_or_before(ui_num_t a, ui_num_t b):bool {
    if !ui_num_integer(a.ty) { return a.f <= b.f }
    return !b.less(a)
}

fn ui_num_is_nan(ui_num_t n):bool {
    return !ui_num_integer(n.ty) && n.f != n.f
}

// Num::bounds: lo <= hi; a reversed range is swapped and a NaN float end takes the other end.
pub fn ui_num_bounds(ui_num_t a_in, ui_num_t b_in):(ui_num_t, ui_num_t) {
    var a = a_in
    var b = b_in
    if !ui_num_integer(a.ty) {
        var an = a.f != a.f
        var bn = b.f != b.f
        if an && bn {
            a.f = 0.0
            b.f = 0.0
        } else if an {
            a.f = b.f
        } else if bn {
            b.f = a.f
        }
    }
    if b.less(a) { return (b, a) }
    return (a, b)
}

// Num::clamp_to: self.max(lo).min(hi); float NaN becomes lo. Never panics.
pub fn ui_num_t.clamp_to(self, ui_num_t lo, ui_num_t hi):ui_num_t {
    if ui_num_is_nan(self) { return lo }
    var v = self
    if v.less(lo) { v = lo }
    if hi.less(v) { v = hi }
    return v
}

// Num::offset: integers saturate at the type's limits.
pub fn ui_num_t.offset(self, ui_num_t step, bool up):ui_num_t {
    var n = self
    if !ui_num_integer(n.ty) {
        if up { n.f = self.f + step.f } else { n.f = self.f - step.f }
        if n.ty == UI_NUM_F32 { n.f = (n.f as f32) as f64 }
        return n
    }
    if ui_num_signed(n.ty) {
        var lo = ui_num_signed_min(n.ty)
        var hi = ui_num_signed_max(n.ty)
        var s = step.i
        if !up {
            // saturating_sub: self - s, as self + (-s) without overflowing -s.
            if s > 0 && self.i < lo + s {
                n.i = lo
            } else if s < 0 && self.i > hi + s {
                n.i = hi
            } else {
                n.i = self.i - s
            }
            return n
        }
        if s > 0 && self.i > hi - s {
            n.i = hi
        } else if s < 0 && self.i < lo - s {
            n.i = lo
        } else {
            n.i = self.i + s
        }
        return n
    }
    var max = ui_num_unsigned_max(n.ty)
    if up {
        if self.u > max - step.u { n.u = max } else { n.u = self.u + step.u }
    } else {
        if self.u < step.u { n.u = 0 } else { n.u = self.u - step.u }
    }
    return n
}

// Num::same: two NaNs are equal, or a widget bound to NaN would report a change every frame.
pub fn ui_num_t.same(self, ui_num_t other):bool {
    if !ui_num_integer(self.ty) { return ui_number_same(self.f, other.f) }
    if ui_num_signed(self.ty) { return self.i == other.i }
    return self.u == other.u
}

// `text.parse::<T>()` of an integer type: an optional sign and decimal digits, within the type.
fn ui_num_parse_strict(int ty, string text):(bool, ui_num_t) {
    var n = ui_num_t{ty: ty}
    var len = text.len()
    if len == 0 { return (false, n) }
    var i = 0
    var negative = false
    if text[0] == 43 {
        i = 1
    } else if text[0] == 45 {
        negative = true
        i = 1
    }
    if i >= len { return (false, n) }
    // The magnitude, as a u64, failing past it.
    var mag = 0 as u64
    var limit = 18446744073709551615 as u64
    for i < len {
        var c = text[i] as int
        if c < 48 || c > 57 { return (false, n) }
        var d = (c - 48) as u64
        if mag > (limit - d) / 10 { return (false, n) }
        mag = mag * 10 + d
        i += 1
    }
    if ui_num_signed(ty) {
        var hi = ui_num_signed_max(ty) as u64
        if negative {
            // The least value's magnitude is one more than the greatest.
            if mag > hi + 1 { return (false, n) }
            if mag == hi + 1 {
                n.i = ui_num_signed_min(ty)
            } else {
                n.i = -(mag as i64)
            }
        } else {
            if mag > hi { return (false, n) }
            n.i = mag as i64
        }
        return (true, n)
    }
    // "-0" parses for an unsigned type; any other negative does not.
    if negative && mag != 0 { return (false, n) }
    if mag > ui_num_unsigned_max(ty) { return (false, n) }
    n.u = mag
    return (true, n)
}

// Num::parse: integers also accept decimals, rounded; floats are finite only.
pub fn ui_num_parse(int ty, string text):(bool, ui_num_t) {
    if ui_num_integer(ty) {
        var strict = ui_num_parse_strict(ty, text)
        if strict[0] { return strict }
    }
    var parsed = ui_number_parse_float(text)
    if !parsed.ok { return (false, ui_num_t{ty: ty}) }
    return (true, ui_num_from_f64(ty, parsed.value))
}

// Num::write_to: integers as `{self}`, floats with `decimals` places.
pub fn ui_num_t.write_to(self, ptr<ui_number_text_t> out, int decimals):void {
    if !ui_num_integer(self.ty) {
        ui_number_write(out, false, self.f, decimals)
        return
    }
    out.len = 0
    if ui_num_signed(self.ty) {
        if self.i < 0 {
            out.push(45 as u8)
            // The magnitude of the least i64 is past i64.
            out.push_digits((-(self.i + 1)) as u64 + 1, 1)
            return
        }
        out.push_digits(self.i as u64, 1)
        return
    }
    out.push_digits(self.u, 1)
}

// text.clear(); value.write_to(decimals, &mut text), allocating only when the text changes.
fn ui_num_set_text(ptr<string> text, ui_num_t value, int decimals):void {
    var shown = ui_number_text_t{}
    value.write_to(&shown, decimals)
    if shown.same_as(*text) { return }
    (*text).deinit()
    *text = shown.to_string()
}

// ---------------------------------------------------------------------------
// sealed::Sealed: interpolate and fraction, which Ui::slider places its thumb with.
// ---------------------------------------------------------------------------
//
// Rust's integers compute these in i128. Every quantity they take is the distance between two
// values of one 64-bit type (at most 2^64 - 1) or a positive step, so a u64 holds it exactly; the
// one product that can pass 2^64 before it is clamped, the snapped offset, is kept in two u64
// halves.

// The integer's bits: the two's complement of a signed type, so that the wrapping difference of two
// values is their distance.
fn ui_num_bits(ui_num_t n):u64 {
    if ui_num_signed(n.ty) { return n.i as u64 }
    return n.u
}

// The integer of type `ty` whose bits are `bits`.
fn ui_num_of_bits(int ty, u64 bits):ui_num_t {
    var n = ui_num_t{ty: ty}
    if ui_num_signed(ty) {
        n.i = bits as i64
    } else {
        n.u = bits
    }
    return n
}

// a * b as 128 bits: (high, low).
fn ui_num_mul_wide(u64 a, u64 b):(u64, u64) {
    u64 mask = 0xFFFFFFFF
    var a0 = a & mask
    var a1 = a >> 32
    var b0 = b & mask
    var b1 = b >> 32
    var p00 = a0 * b0
    var p01 = a0 * b1
    var p10 = a1 * b0
    var p11 = a1 * b1
    var mid = (p00 >> 32) + (p01 & mask) + (p10 & mask)
    var low = (p00 & mask) | (mid << 32)
    var high = p11 + (p01 >> 32) + (p10 >> 32) + (mid >> 32)
    return (high, low)
}

// `x as i128 * step` clamped to 0..=span, for an x that is a whole number at or above 0 (a rounded
// quotient, below 2^65 here): the low 64 bits of x times step, plus its high bits times step.
fn ui_num_snapped_offset(f64 x, u64 step, u64 span):u64 {
    if x <= 0.0 { return 0 }
    u64 x_high = 0
    var rest = x
    if x >= UI_NUM_TWO_64 {
        var h = libc.floor(x / UI_NUM_TWO_64)
        // Past 2^128 the offset is past any span.
        if h >= UI_NUM_TWO_64 { return span }
        x_high = h as u64
        rest = x - h * UI_NUM_TWO_64
    }
    var x_low = rest as u64
    var product = ui_num_mul_wide(x_low, step)
    if product[0] != 0 { return span }
    if x_high != 0 {
        // x_high * step lands at or above 2^64.
        return span
    }
    if product[1] > span { return span }
    return product[1]
}

// Sealed::interpolate for the integer types: `lo` and `hi` in order, `at` strictly between 0 and
// 1, and `step` positive.
fn ui_num_int_interpolate(ui_num_t lo, ui_num_t hi, f64 at, bool has_step, ui_num_t step):ui_num_t {
    // Only relative distances go through f64; adjacent large integers stay distinct.
    var span = ui_num_bits(hi) - ui_num_bits(lo)
    u64 step_u = 1
    if has_step { step_u = ui_num_bits(step) }
    var span_f = span as f64
    var raw = at * span_f
    // The range can end between steps. Give that final, shorter interval its own midpoint, just
    // like the intervals between full steps.
    var tail = span % step_u
    if raw >= span_f - (tail as f64) * 0.5 { return hi }
    var steps = libc.round(raw / (step_u as f64))
    var offset = ui_num_snapped_offset(steps, step_u, span)
    return ui_num_of_bits(lo.ty, ui_num_bits(lo) + offset)
}

// Sealed::interpolate for f32 and f64.
fn ui_num_float_interpolate(ui_num_t lo, ui_num_t hi, f64 at, bool has_step, ui_num_t step):ui_num_t {
    var start = lo.to_f64()
    var end = hi.to_f64()
    var span = end - start
    var offset = at * span
    if !has_step {
        return ui_num_from_f64(lo.ty, start + offset).clamp_to(lo, hi)
    }
    var s = step.to_f64()
    // f64 `%` is fmod.
    if offset >= span - libc.fmod(span, s) * 0.5 { return hi }
    var snapped = libc.round(offset / s) * s
    return ui_num_from_f64(lo.ty, start + snapped).clamp_to(lo, hi)
}

// Sealed::interpolate: the value `at` (0–1) of the way from `lo` to `hi`, snapped to `step` from
// `lo`, both ends reachable.
pub fn ui_num_interpolate(ui_num_t lo, ui_num_t hi, f64 at, bool has_step, ui_num_t step):ui_num_t {
    if ui_num_integer(lo.ty) { return ui_num_int_interpolate(lo, hi, at, has_step, step) }
    return ui_num_float_interpolate(lo, hi, at, has_step, step)
}

// Sealed::fraction: where self is from lo (0) to hi (1); not finite for an empty range. Integers
// divide their exact distances, each rounded to f64 once.
pub fn ui_num_t.fraction(self, ui_num_t lo, ui_num_t hi):f64 {
    if !ui_num_integer(self.ty) { return (self.f - lo.f) / (hi.f - lo.f) }
    var span = (ui_num_bits(hi) - ui_num_bits(lo)) as f64
    if self.less(lo) {
        var below = (ui_num_bits(lo) - ui_num_bits(self)) as f64
        return -below / span
    }
    var past = (ui_num_bits(self) - ui_num_bits(lo)) as f64
    return past / span
}
