mod bench

import allocator as ac
import libc

// Nax x mode cannot call .n functions (so std/fmt is off limits). These small
// helpers reproduce the pieces of Rust formatting the benchmark report needs:
// UTF-8-aware column padding, decimal integer/fixed-point formatting, f64 parse,
// and immutable-string slicing. Results returned as string are ac.heap owned.

pub type bench_buf_t = struct {
    vec<u8> bytes
}

pub type bench_f64_parse_t = struct {
    bool ok
    f64 value
}

pub fn bench_buf_new():bench_buf_t {
    return bench_buf_t{bytes: vec<u8>.alloc(&ac.heap, 0, 0)}
}

pub fn bench_buf_t.push_byte(*self, u8 b):void {
    self.bytes.push(b)
}

pub fn bench_buf_t.push_str(*self, string s):void {
    var i = 0
    for i < s.len() {
        self.bytes.push(s[i])
        i += 1
    }
}

// Consumes the buffer: copies the bytes into an ac.heap string and frees the
// working vector. Do not use the builder after finish.
pub fn bench_buf_t.finish(*self):string {
    var n = self.bytes.len()
    var out = ''
    if n == 0 {
        [u8; 1] zero = [0]
        out = string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    } else {
        out = string.alloc(&ac.heap, &self.bytes[0] as anyptr, n)
    }
    self.bytes.deinit()
    return out
}

// Unicode scalar count from UTF-8 continuation bytes; Rust's {:<W} counts
// scalar values, not bytes, which matters for the ×, ≤ and — in the report.
pub fn bench_text_codepoints(string s):int {
    var count = 0
    var i = 0
    for i < s.len() {
        var b = s[i] as int
        if (b & 192) != 128 {
            count += 1
        }
        i += 1
    }
    return count
}

pub fn bench_buf_t.pad_left(*self, string s, int width):void {
    var pad = width - bench_text_codepoints(s)
    var i = 0
    for i < pad {
        self.bytes.push(32 as u8)
        i += 1
    }
    self.push_str(s)
}

pub fn bench_buf_t.pad_right(*self, string s, int width):void {
    self.push_str(s)
    var pad = width - bench_text_codepoints(s)
    var i = 0
    for i < pad {
        self.bytes.push(32 as u8)
        i += 1
    }
}

pub fn bench_buf_t.push_int(*self, int v):void {
    var n = v
    if n == 0 {
        self.bytes.push(48 as u8)
        return
    }
    if n < 0 {
        self.bytes.push(45 as u8)
        n = -n
    }
    var digits = vec<u8>.alloc(&ac.heap, 0, 0)
    for n > 0 {
        digits.push((48 + (n % 10)) as u8)
        n = n / 10
    }
    var k = digits.len()
    for k > 0 {
        k -= 1
        self.bytes.push(digits[k])
    }
    digits.deinit()
}

// Fixed-point decimal, rounded half away from zero (C round) with no padding.
pub fn bench_buf_t.push_fixed(*self, f64 v, int precision):void {
    var neg = v < 0.0
    var a = v
    if neg {
        a = -a
    }
    var scale_i = 1
    var scale = 1.0
    var i = 0
    for i < precision {
        scale_i = scale_i * 10
        scale = scale * 10.0
        i += 1
    }
    var scaled = libc.round(a * scale)
    var n = scaled as int
    if neg {
        self.bytes.push(45 as u8)
    }
    self.push_int(n / scale_i)
    if precision > 0 {
        self.bytes.push(46 as u8)
        var frac = n % scale_i
        var div = scale_i / 10
        var d = 0
        for d < precision {
            var digit = (frac / div) % 10
            self.bytes.push((48 + digit) as u8)
            div = div / 10
            d += 1
        }
    }
}

pub fn bench_buf_t.push_fixed_width(*self, f64 v, int precision, int width):void {
    var tmp = bench_buf_new()
    tmp.push_fixed(v, precision)
    var s = tmp.finish()
    self.pad_left(s, width)
    s.deinit()
}

pub fn bench_buf_t.push_int_width(*self, int v, int width):void {
    var tmp = bench_buf_new()
    tmp.push_int(v)
    var s = tmp.finish()
    self.pad_left(s, width)
    s.deinit()
}

pub fn bench_text_int(int v):string {
    var b = bench_buf_new()
    b.push_int(v)
    return b.finish()
}

pub fn bench_text_fixed(f64 v, int precision):string {
    var b = bench_buf_new()
    b.push_fixed(v, precision)
    return b.finish()
}

pub fn bench_text_pad_left(string s, int width):string {
    var b = bench_buf_new()
    b.pad_left(s, width)
    return b.finish()
}

pub fn bench_text_pad_right(string s, int width):string {
    var b = bench_buf_new()
    b.pad_right(s, width)
    return b.finish()
}

pub fn bench_text_slice(string s, int start, int end):string {
    if end <= start {
        [u8; 1] zero = [0]
        return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    }
    return string.alloc(&ac.heap, (s.ref() as int + start) as anyptr, end - start)
}

pub fn bench_text_starts_with(string s, string prefix):bool {
    if s.len() < prefix.len() {
        return false
    }
    var i = 0
    for i < prefix.len() {
        if s[i] != prefix[i] {
            return false
        }
        i += 1
    }
    return true
}

pub fn bench_text_contains(string s, string needle):bool {
    if needle.len() == 0 {
        return true
    }
    if s.len() < needle.len() {
        return false
    }
    var i = 0
    for i + needle.len() <= s.len() {
        var j = 0
        var same = true
        for j < needle.len() {
            if s[i + j] != needle[j] {
                same = false
                break
            }
            j += 1
        }
        if same {
            return true
        }
        i += 1
    }
    return false
}

// Decimal f64 parser covering signs, fraction and exponent; no whitespace or
// inf/nan (command-line coordinates and CPUI_TRACE timings only need decimals).
pub fn bench_text_parse_f64(string s):bench_f64_parse_t {
    var n = s.len()
    var i = 0
    if n == 0 {
        return bench_f64_parse_t{ok: false, value: 0.0}
    }
    var sign = 1.0
    if s[i] == 43 {
        i += 1
    } else if s[i] == 45 {
        sign = -1.0
        i += 1
    }
    var value = 0.0
    var digits = 0
    for i < n && s[i] >= 48 && s[i] <= 57 {
        value = value * 10.0 + (s[i] - 48) as f64
        digits += 1
        i += 1
    }
    if i < n && s[i] == 46 {
        i += 1
        var scale = 0.1
        for i < n && s[i] >= 48 && s[i] <= 57 {
            value = value + ((s[i] - 48) as f64) * scale
            scale = scale * 0.1
            digits += 1
            i += 1
        }
    }
    if digits == 0 {
        return bench_f64_parse_t{ok: false, value: 0.0}
    }
    var exp = 0
    if i < n && (s[i] == 101 || s[i] == 69) {
        i += 1
        var exp_sign = 1
        if i < n && s[i] == 43 {
            i += 1
        } else if i < n && s[i] == 45 {
            exp_sign = -1
            i += 1
        }
        var exp_digits = 0
        var exp_value = 0
        for i < n && s[i] >= 48 && s[i] <= 57 {
            exp_value = exp_value * 10 + (s[i] - 48) as int
            exp_digits += 1
            i += 1
        }
        if exp_digits == 0 {
            return bench_f64_parse_t{ok: false, value: 0.0}
        }
        exp = exp_sign * exp_value
    }
    if i != n {
        return bench_f64_parse_t{ok: false, value: 0.0}
    }
    var k = 0
    for k < exp {
        value = value * 10.0
        k += 1
    }
    if exp < 0 {
        k = 0
        for k < -exp {
            value = value / 10.0
            k += 1
        }
    }
    return bench_f64_parse_t{ok: true, value: sign * value}
}
