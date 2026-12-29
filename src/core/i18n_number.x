mod core

import allocator as ac
import libc

// Exact Rust `f64::to_string()` (shortest round-trip decimal, fixed notation)
// used by Fluent numeric arguments and number literals. No runtime/GC float
// formatter: the f64's exact binary value is expanded with small big-integer
// arithmetic, then the shortest significant rounding that parses back to the
// same f64 is chosen. libc strtod is used only for the round-trip check.

fn i18n_num_bits(f64 v):u64 {
    var x = v
    var p = &x as anyptr as ptr<u64>
    return *p
}

fn i18n_big_trim(ptr<vec<u32>> a):void {
    var n = (*a).len()
    for n > 0 && (*a)[n - 1] == 0 {
        n -= 1
    }
    if n < (*a).len() {
        var next = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
        for var i = 0; i < n; i += 1 {
            next.push((*a)[i])
        }
        (*a).deinit()
        *a = next
    }
}

fn i18n_big_mul_small(ptr<vec<u32>> a, u32 m):void {
    var carry = 0 as u64
    for var i = 0; i < (*a).len(); i += 1 {
        var cur = ((*a)[i] as u64) * (m as u64) + carry
        (*a)[i] = (cur & (4294967295 as u64)) as u32
        carry = cur >> (32 as u64)
    }
    for carry > 0 {
        (*a).push((carry & (4294967295 as u64)) as u32)
        carry = carry >> (32 as u64)
    }
}

fn i18n_big_from_u64(u64 m):vec<u32> {
    var a = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    a.push((m & (4294967295 as u64)) as u32)
    var hi = m >> (32 as u64)
    if hi > 0 { a.push(hi as u32) }
    return a
}

fn i18n_big_div_small(ptr<vec<u32>> a, u32 d):u32 {
    var rem = 0 as u64
    var i = (*a).len() - 1
    for i >= 0 {
        var cur = (rem << (32 as u64)) | ((*a)[i] as u64)
        (*a)[i] = (cur / (d as u64)) as u32
        rem = cur % (d as u64)
        i -= 1
    }
    i18n_big_trim(a)
    return rem as u32
}

fn i18n_big_clone(vec<u32> a):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    for var i = 0; i < a.len(); i += 1 {
        out.push(a[i])
    }
    return out
}

// Big integer -> decimal digit string.
fn i18n_big_to_dec(vec<u32> a):string {
    var work = i18n_big_clone(a)
    if work.len() == 0 { return '0' }
    var rev = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for work.len() > 0 {
        var d = i18n_big_div_small(&work, 10 as u32)
        rev.push((48 + d as i64) as u8)
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = rev.len() - 1
    for i >= 0 {
        out.push(rev[i])
        i -= 1
    }
    var s = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    work.deinit()
    rev.deinit()
    out.deinit()
    return s
}

fn i18n_push_zero(ptr<vec<u8>> buf, int n):void {
    for var i = 0; i < n; i += 1 {
        (*buf).push(48 as u8)
    }
}

// Formats a prefix of significant digits with decimal exponent `exp` (the
// power of ten of its first digit) as Rust Display fixed notation, trimming
// trailing fraction zeros.
fn i18n_format_fixed(string prefix, int exp):string {
    var end = prefix.len()
    for end > 1 && prefix[end - 1] == 48 {
        end -= 1
    }
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if exp >= end - 1 {
        for var i = 0; i < end; i += 1 {
            buf.push(prefix[i])
        }
        i18n_push_zero(&buf, exp - (end - 1))
    } else if exp >= 0 {
        for var i = 0; i < exp + 1; i += 1 {
            buf.push(prefix[i])
        }
        if exp + 1 < end {
            buf.push(46 as u8)
            for var j = exp + 1; j < end; j += 1 {
                buf.push(prefix[j])
            }
        }
    } else {
        buf.push(48 as u8)
        buf.push(46 as u8)
        i18n_push_zero(&buf, -exp - 1)
        for var i = 0; i < end; i += 1 {
            buf.push(prefix[i])
        }
    }
    var s = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
    buf.deinit()
    return s
}

fn i18n_prefix_sub(string digits, int n):string {
    return string.alloc(&ac.heap, digits.ref() as anyptr, n)
}

// Increments an n-digit decimal prefix; returns the n-digit result or '' when
// it overflowed to 10^n (caller prepends 1 and increments exponent).
fn i18n_prefix_inc(string prefix):string {
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for var i = 0; i < prefix.len(); i += 1 {
        buf.push(prefix[i])
    }
    var carry = true
    var k = buf.len() - 1
    for k >= 0 {
        if !carry { break }
        if buf[k] == 57 {
            buf[k] = 48 as u8
        } else {
            buf[k] = (buf[k] + 1) as u8
            carry = false
            break
        }
        k -= 1
    }
    var s = ''
    if !carry { s = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    return s
}

fn i18n_parsed_equal(string candidate, f64 v):bool {
    var parsed = libc.strtod(candidate.to_cstr(), 0 as anyptr)
    return parsed == v
}

pub fn i18n_f64_to_string(f64 v):string {
    var bits = i18n_num_bits(v)
    var negative = (bits >> (63 as u64)) != 0
    var abs_bits = bits & (9223372036854775807 as u64)
    var exp_bits = (abs_bits >> (52 as u64)) & (2047 as u64)
    var frac = abs_bits & (4503599627370495 as u64)
    if exp_bits == 2047 {
        if frac != 0 { return 'NaN' }
        if negative { return '-inf' }
        return 'inf'
    }
    if abs_bits == 0 {
        if negative { return '-0' }
        return '0'
    }
    var absv = v
    if negative { absv = -v }

    var mantissa = frac
    var exp2 = 0
    if exp_bits == 0 {
        exp2 = -1074
    } else {
        mantissa = frac | (4503599627370496 as u64)
        exp2 = (exp_bits as int) - 1075
    }
    var big = i18n_big_from_u64(mantissa)
    var point_pos = 0
    if exp2 >= 0 {
        var e = exp2
        for e > 0 {
            i18n_big_mul_small(&big, 2 as u32)
            e -= 1
        }
    } else {
        var k = -exp2
        var kk = k
        for kk > 0 {
            i18n_big_mul_small(&big, 5 as u32)
            kk -= 1
        }
    }
    var digits = i18n_big_to_dec(big)
    defer digits.deinit()
    big.deinit()
    if exp2 >= 0 {
        point_pos = digits.len()
    } else {
        point_pos = digits.len() - (-exp2)
    }
    var exp10 = point_pos - 1
    var chosen = ''
    var found = false
    var limit = digits.len()
    if limit > 17 { limit = 17 }
    for var s = 1; s <= limit && !found; s += 1 {
        if s >= digits.len() {
            var exact = i18n_format_fixed(digits, exp10)
            if i18n_parsed_equal(exact, absv) {
                chosen = exact
                found = true
            } else {
                exact.deinit()
            }
        } else {
            var down = i18n_prefix_sub(digits, s)
            var up_raw = i18n_prefix_inc(down)
            var up = up_raw
            var up_exp = exp10
            if up.len() == 0 {
                var zb = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
                zb.push(49 as u8)
                up = string.alloc(&ac.heap, &zb[0] as anyptr, zb.len())
                zb.deinit()
                up_exp = exp10 + 1
            }
            var next_digit = digits[s] as int
            var tail_nonzero = false
            for var t = s + 1; t < digits.len(); t += 1 {
                if digits[t] != 48 {
                    tail_nonzero = true
                    break
                }
            }
            var round_up = false
            if next_digit > 53 {
                round_up = true
            } else if next_digit == 53 {
                if tail_nonzero {
                    round_up = true
                } else if (((down[s - 1] as int) - 48) % 2 == 1) {
                    round_up = true
                }
            }
            var first = down
            var first_exp = exp10
            var second = up
            var second_exp = up_exp
            if round_up {
                first = up
                first_exp = up_exp
                second = down
                second_exp = exp10
            }
            var first_text = i18n_format_fixed(first, first_exp)
            if i18n_parsed_equal(first_text, absv) {
                chosen = first_text
                found = true
            } else {
                first_text.deinit()
                if second != first {
                    var second_text = i18n_format_fixed(second, second_exp)
                    if i18n_parsed_equal(second_text, absv) {
                        chosen = second_text
                        found = true
                    } else {
                        second_text.deinit()
                    }
                }
            }
            down.deinit()
            up.deinit()
        }
    }
    if !found { chosen = i18n_format_fixed(digits, exp10) }
    if negative {
        var out = i18n_concat('-', chosen)
        chosen.deinit()
        return out
    }
    return chosen
}

// Rust format!("{v:.0}") for an integer-valued finite f64: the exact binary
// value printed with no fractional digits (no shortest rounding), e.g.
// 1e23 -> 99999999999999991611392. Sign of -0.0 is preserved.
pub fn i18n_f64_fixed0(f64 v):string {
    var bits = i18n_num_bits(v)
    var negative = (bits >> (63 as u64)) != 0
    var abs_bits = bits & (9223372036854775807 as u64)
    if abs_bits == 0 {
        if negative { return '-0' }
        return '0'
    }
    var exp_bits = (abs_bits >> (52 as u64)) & (2047 as u64)
    var frac = abs_bits & (4503599627370495 as u64)
    var mantissa = frac
    var exp2 = 0
    if exp_bits == 0 {
        exp2 = -1074
    } else {
        mantissa = frac | (4503599627370496 as u64)
        exp2 = (exp_bits as int) - 1075
    }
    var big = i18n_big_from_u64(mantissa)
    if exp2 >= 0 {
        var e = exp2
        for e > 0 {
            i18n_big_mul_small(&big, 2 as u32)
            e -= 1
        }
    } else {
        var kk = -exp2
        for kk > 0 {
            i18n_big_mul_small(&big, 5 as u32)
            kk -= 1
        }
    }
    var digits = i18n_big_to_dec(big)
    defer digits.deinit()
    big.deinit()
    var point_pos = digits.len()
    if exp2 < 0 { point_pos = digits.len() - (-exp2) }
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if negative { buf.push(45 as u8) }
    if point_pos <= 0 {
        buf.push(48 as u8)
    } else if point_pos >= digits.len() {
        push_text(&buf, digits)
        i18n_push_zero(&buf, point_pos - digits.len())
    } else {
        for var p = 0; p < point_pos; p += 1 {
            buf.push(digits[p])
        }
    }
    var s = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
    buf.deinit()
    return s
}
