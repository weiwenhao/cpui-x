mod core

import allocator as ac
import libc

// Pure Fluent 1.0 subset port for the i18n layer (no external Fluent/ICU).
//
// Parsed: message and term entries, values, attributes, indented multiline
// patterns, comments, escapes in text/quoted strings, placeables with
// variable/message/term references, string/number literals, function calls
// (CPUI does not call add_builtins, so function calls are unresolved and
// write the Fluent error placeholder form {FUNC()}),
// select expressions with variant keys and the default (*) variant.
// Validation reports syntax errors with line numbers and extracts variables
// from real placeable expressions (not raw `$` text). Number arguments accept
// i64/f32/f64 and render with exact Rust f64 Display semantics
// (i18n_number.x). Plural selection uses the complete generated CLDR cardinal
// table in i18n_plural.x (212 locales) with CLDR operands (n, i, v, f, t).
// Remaining gaps: ordinal rules, term parameters, full Fluent error wording.

pub type fluent_attribute_t = struct {
    string id
    string pattern
    int line
}

pub type fluent_message_t = struct {
    string id
    bool is_term
    bool has_value
    string value
    vec<fluent_attribute_t> attributes
    int line
}

pub fn fluent_message_t.deinit(*self):void {
    self.id.deinit()
    self.value.deinit()
    for i in 0..self.attributes.len() {
        self.attributes[i].id.deinit()
        self.attributes[i].pattern.deinit()
    }
    self.attributes.deinit()
}

pub fn fluent_messages_deinit(vec<fluent_message_t> messages):void {
    for i in 0..messages.len() { messages[i].deinit() }
    messages.deinit()
}

pub type fluent_error_t = struct {
    int line
    string message
}

pub type fluent_resource_t = struct {
    vec<fluent_message_t> messages
    vec<fluent_error_t> errors
}

pub type i18n_arg_t = struct {
    string name
    // 0 = text, 1 = number (FluentValue::Number/FluentNumber value f64).
    int kind
    string text
    i64 number
    f64 number_value
    bool has_min_fraction
    int min_fraction
}

pub const I18N_ARG_TEXT = 0
pub const I18N_ARG_NUMBER = 1

pub fn i18n_arg_text(string name, string text):i18n_arg_t {
    return i18n_arg_t{name: name, kind: I18N_ARG_TEXT, text: text}
}

// CPUI Arg From<i64>: FluentValue::from(n) stores FluentNumber value n as f64.
pub fn i18n_arg_number(string name, i64 number):i18n_arg_t {
    return i18n_arg_t{name: name, kind: I18N_ARG_NUMBER, number: number, number_value: number as f64}
}

// CPUI Arg From<f32>/From<f64>: FluentValue::from(n) with default options.
pub fn i18n_arg_f32(string name, f32 number):i18n_arg_t {
    var v = number as f64
    return i18n_arg_t{name: name, kind: I18N_ARG_NUMBER, number: number as i64, number_value: v}
}

pub fn i18n_arg_f64(string name, f64 number):i18n_arg_t {
    return i18n_arg_t{name: name, kind: I18N_ARG_NUMBER, number: number as i64, number_value: number}
}

fn fluent_arg_from_value(string name, fluent_value_t v):i18n_arg_t {
    if v.kind == 1 {
        return i18n_arg_t{name: name, kind: I18N_ARG_NUMBER, number: v.num as i64, number_value: v.num, has_min_fraction: v.has_min_fraction, min_fraction: v.min_fraction}
    }
    // The argument outlives `v`, so a text only lent to it is copied.
    var text = v.text
    if v.lent { text = i18n_slice(text, 0, text.len()) }
    return i18n_arg_t{name: name, kind: I18N_ARG_TEXT, text: text}
}

// Frees the arguments fluent_eval_named_args made, with their names and texts.
fn fluent_named_args_deinit(vec<i18n_arg_t> args):void {
    for var i = 0; i < args.len(); i += 1 {
        args[i].name.deinit()
        args[i].text.deinit()
    }
    args.deinit()
}

pub fn i18n_arg_find(vec<i18n_arg_t> args, string name):int {
    for var i = 0; i < args.len(); i += 1 {
        if args[i].name == name { return i }
    }
    return -1
}

// `a` and `b` joined: a new string, or one of them as it is when the other is empty.
pub fn i18n_concat(string a, string b):string {
    if a.len() == 0 { return b }
    if b.len() == 0 { return a }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < a.len(); i += 1 {
        buf.push(a[i])
    }
    for var i = 0; i < b.len(); i += 1 {
        buf.push(b[i])
    }
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
    buf.deinit()
    return out
}

pub fn i18n_concat3(string a, string b, string c):string {
    var ab = i18n_concat(a, b)
    var out = i18n_concat(ab, c)
    if a.len() > 0 && b.len() > 0 && c.len() > 0 { ab.deinit() }
    return out
}

pub fn i18n_i64_str(i64 n):string {
    if n == 0 { return '0' }
    var negative = n < 0
    var v = n
    if negative { v = -v }
    var rev = vec<u8>.alloc(&ac.heap, 0, 0)
    for v > 0 {
        rev.push((48 + (v % 10)) as u8)
        v = v / 10
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    if negative { out.push(45) }
    var i = rev.len() - 1
    for i >= 0 {
        out.push(rev[i])
        i -= 1
    }
    var s = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    rev.deinit()
    out.deinit()
    return s
}

pub fn i18n_slice(string s, int a, int b):string {
    if b <= a {
        [u8; 1] zero = [0]
        return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    }
    return string.alloc(&ac.heap, (s.ref() as int + a) as anyptr, b - a)
}

fn i18n_is_space(u8 c):bool {
    return c == 32 || c == 9 || c == 10 || c == 13
}

fn fluent_is_id_char(u8 c):bool {
    if i18n_lang_alpha(c) { return true }
    if c >= 48 && c <= 57 { return true }
    return c == 95 || c == 45
}

fn fluent_trim_range(string s, int a, int b):(int, int) {
    var lo = a
    var hi = b
    for lo < hi {
        if !i18n_is_space(s[lo]) { break }
        lo += 1
    }
    for hi > lo {
        if !i18n_is_space(s[hi - 1]) { break }
        hi -= 1
    }
    return (lo, hi)
}

fn fluent_trim(string s):string {
    var t = fluent_trim_range(s, 0, s.len())
    return i18n_slice(s, t[0], t[1])
}

fn fluent_bytes_string(vec<u8> buf):string {
    if buf.len() == 0 {
        [u8; 1] zero = [0]
        return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    }
    return string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
}

fn fluent_buf_append(ptr<vec<u8>> buf, string s, int a, int b):void {
    for var i = a; i < b; i += 1 {
        (*buf).push(s[i])
    }
}

fn fluent_reset_buf(ptr<vec<u8>> buf):void {
    (*buf).deinit()
    *buf = vec<u8>.alloc(&ac.heap, 0, 0)
}

fn fluent_valid_id(string s):bool {
    if s.len() == 0 { return false }
    if !i18n_lang_alpha(s[0]) { return false }
    for var i = 1; i < s.len(); i += 1 {
        if !fluent_is_id_char(s[i]) { return false }
    }
    return true
}

pub fn fluent_str_cmp(string a, string b):int {
    var n = a.len()
    if b.len() < n { n = b.len() }
    for var i = 0; i < n; i += 1 {
        if a[i] < b[i] { return -1 }
        if a[i] > b[i] { return 1 }
    }
    if a.len() < b.len() { return -1 }
    if a.len() > b.len() { return 1 }
    return 0
}

pub fn fluent_vars_equal(vec<string> a, vec<string> b):bool {
    if a.len() != b.len() { return false }
    for var i = 0; i < a.len(); i += 1 {
        if a[i] != b[i] { return false }
    }
    return true
}

fn fluent_error(ptr<vec<fluent_error_t>> errors, int line, string message):void {
    (*errors).push(fluent_error_t{line: line, message: message})
}

fn fluent_line_at(string s, int idx, int base):int {
    var line = base
    for var i = 0; i < idx && i < s.len(); i += 1 {
        if s[i] == 10 { line += 1 }
    }
    return line
}

// ---- Resource parser ----

fn fluent_emit_message(ptr<vec<fluent_message_t>> out, ptr<vec<fluent_error_t>> errors, int cur_kind, string cur_id, int cur_line, ptr<bool> has_value, ptr<vec<u8>> value_buf, ptr<vec<fluent_attribute_t>> attrs, ptr<bool> attr_active, string attr_id, int attr_line, ptr<vec<u8>> attr_buf):void {
    if cur_kind == 0 { return }
    var is_term = cur_kind == 2
    if (*attr_active) {
        var pat = fluent_bytes_string(*attr_buf)
        (*attrs).push(fluent_attribute_t{id: attr_id, pattern: pat, line: attr_line})
        *attr_active = false
        fluent_reset_buf(attr_buf)
    }
    var dup = false
    for var i = 0; i < (*out).len(); i += 1 {
        if (*out)[i].id == cur_id && (*out)[i].is_term == is_term { dup = true; break }
    }
    if dup {
        if is_term {
            fluent_error(errors, cur_line, 'duplicate term')
        } else {
            fluent_error(errors, cur_line, 'duplicate message')
        }
    }
    var attrs_owned = *attrs
    *attrs = vec<fluent_attribute_t>.alloc(&ac.heap, fluent_attribute_t{}, 0)
    var msg = fluent_message_t{
        id: cur_id,
        is_term: is_term,
        has_value: *has_value,
        value: fluent_bytes_string(*value_buf),
        attributes: attrs_owned,
        line: cur_line,
    }
    (*out).push(msg)
    *has_value = false
    fluent_reset_buf(value_buf)
}

fn fluent_brace_balance(string s, int a, int b, int depth_in):int {
    var d = depth_in
    var i = a
    var in_str = false
    for i < b {
        var c = s[i]
        if in_str {
            if c == 92 {
                i += 2
                continue
            }
            if c == 34 { in_str = false }
            i += 1
            continue
        }
        if c == 92 {
            i += 2
            continue
        }
        if c == 34 && d > 0 {
            in_str = true
            i += 1
            continue
        }
        if c == 123 { d += 1 }
        if c == 125 && d > 0 { d -= 1 }
        i += 1
    }
    return d
}

pub fn fluent_parse(string source):fluent_resource_t {
    var out = fluent_resource_t{
        messages: vec<fluent_message_t>.alloc(&ac.heap, fluent_message_t{}, 0),
        errors: vec<fluent_error_t>.alloc(&ac.heap, fluent_error_t{}, 0),
    }
    var entries_ptr = &out.messages
    var errors_ptr = &out.errors
    var cur_kind = 0
    var cur_id = ''
    var cur_line = 0
    var brace_depth = 0
    var has_value = false
    var value_buf = vec<u8>.alloc(&ac.heap, 0, 0)
    var attrs = vec<fluent_attribute_t>.alloc(&ac.heap, fluent_attribute_t{}, 0)
    var attr_active = false
    var attr_id = ''
    var attr_line = 0
    var attr_buf = vec<u8>.alloc(&ac.heap, 0, 0)
    var pos = 0
    var line_no = 0
    var source_end = source.len()
    for pos < source_end {
        line_no += 1
        var end = pos
        for end < source_end {
            if source[end] == 10 { break }
            end += 1
        }
        var line_end = end
        if line_end > pos && source[line_end - 1] == 13 { line_end -= 1 }
        var first = pos
        for first < line_end {
            if !i18n_is_space(source[first]) { break }
            first += 1
        }
        var blank = first == line_end
        var indented = first > pos

        if blank {
            if cur_kind != 0 && brace_depth > 0 {
                if attr_active {
                    attr_buf.push(10)
                } else {
                    value_buf.push(10)
                }
                if end < source_end { pos = end + 1 } else { pos = source_end }
                continue
            }
            var had = cur_kind != 0
            if had {
                fluent_emit_message(entries_ptr, errors_ptr, cur_kind, cur_id, cur_line, &has_value, &value_buf, &attrs, &attr_active, attr_id, attr_line, &attr_buf)
                cur_kind = 0
                brace_depth = 0
            }
            if end < source_end { pos = end + 1 } else { pos = source_end }
            continue
        }
        if !indented && brace_depth == 0 && source[first] == 35 {
            if cur_kind != 0 {
                fluent_emit_message(entries_ptr, errors_ptr, cur_kind, cur_id, cur_line, &has_value, &value_buf, &attrs, &attr_active, attr_id, attr_line, &attr_buf)
                cur_kind = 0
                brace_depth = 0
            }
            if end < source_end { pos = end + 1 } else { pos = source_end }
            continue
        }

        if !indented && brace_depth == 0 {
            if cur_kind != 0 {
                fluent_emit_message(entries_ptr, errors_ptr, cur_kind, cur_id, cur_line, &has_value, &value_buf, &attrs, &attr_active, attr_id, attr_line, &attr_buf)
                cur_kind = 0
                brace_depth = 0
            }
            var eq = -1
            for var i = first; i < line_end; i += 1 {
                if source[i] == 61 { eq = i; break }
            }
            if eq < 0 {
                fluent_error(errors_ptr, line_no, 'expected a message')
            } else {
                var nr = fluent_trim_range(source, first, eq)
                var raw_id = i18n_slice(source, nr[0], nr[1])
                var is_term = false
                var id = raw_id
                if raw_id.len() > 0 && raw_id[0] == 45 {
                    is_term = true
                    id = i18n_slice(raw_id, 1, raw_id.len())
                    raw_id.deinit()
                }
                if !fluent_valid_id(id) {
                    fluent_error(errors_ptr, line_no, 'invalid message id')
                    id.deinit()
                } else {
                    cur_kind = 1
                    if is_term { cur_kind = 2 }
                    cur_id = id
                    cur_line = line_no
                    has_value = false
                    var pr = fluent_trim_range(source, eq + 1, line_end)
                    if pr[0] < pr[1] {
                        fluent_buf_append(&value_buf, source, pr[0], pr[1])
                        has_value = true
                        brace_depth = fluent_brace_balance(source, pr[0], pr[1], 0)
                    } else {
                        brace_depth = 0
                    }
                }
            }
            if end < source_end { pos = end + 1 } else { pos = source_end }
            continue
        }

        if cur_kind == 0 {
            fluent_error(errors_ptr, line_no, 'unexpected indentation')
            if end < source_end { pos = end + 1 } else { pos = source_end }
            continue
        }
        var handled_attr = false
        if source[first] == 46 {
            var eq = -1
            for var i = first + 1; i < line_end; i += 1 {
                if source[i] == 61 { eq = i; break }
            }
            if eq > first {
                var ar = fluent_trim_range(source, first + 1, eq)
                var aname = i18n_slice(source, ar[0], ar[1])
                if fluent_valid_id(aname) {
                    if attr_active {
                        var pat = fluent_bytes_string(attr_buf)
                        attrs.push(fluent_attribute_t{id: attr_id, pattern: pat, line: attr_line})
                        attr_active = false
                        fluent_reset_buf(&attr_buf)
                    }
                    attr_id = aname
                    attr_line = line_no
                    attr_active = true
                    var pr = fluent_trim_range(source, eq + 1, line_end)
                    brace_depth = 0
                    if pr[0] < pr[1] {
                        fluent_buf_append(&attr_buf, source, pr[0], pr[1])
                        brace_depth = fluent_brace_balance(source, pr[0], pr[1], 0)
                    }
                    handled_attr = true
                } else {
                    aname.deinit()
                }
            }
        }
        if !handled_attr {
            var tr = fluent_trim_range(source, first, line_end)
            if attr_active {
                if attr_buf.len() > 0 { attr_buf.push(10) }
                fluent_buf_append(&attr_buf, source, tr[0], tr[1])
            } else {
                if value_buf.len() > 0 { value_buf.push(10) }
                fluent_buf_append(&value_buf, source, tr[0], tr[1])
                has_value = true
            }
            brace_depth = fluent_brace_balance(source, tr[0], tr[1], brace_depth)
        }
        if end < source_end { pos = end + 1 } else { pos = source_end }
    }
    if cur_kind != 0 {
        fluent_emit_message(entries_ptr, errors_ptr, cur_kind, cur_id, cur_line, &has_value, &value_buf, &attrs, &attr_active, attr_id, attr_line, &attr_buf)
    }
    value_buf.deinit()
    attrs.deinit()
    attr_buf.deinit()

    // Syntax-check every pattern with real placeable parsing; collect errors.
    for var mi = 0; mi < out.messages.len(); mi += 1 {
        var m = out.messages[mi]
        var dummy = vec<string>.alloc(&ac.heap, '', 0)
        if m.has_value { fluent_validate_pattern(m.value, &dummy, errors_ptr, m.line) }
        for var ai = 0; ai < m.attributes.len(); ai += 1 {
            var a = m.attributes[ai]
            fluent_validate_pattern(a.pattern, &dummy, errors_ptr, a.line)
        }
        i18n_strings_deinit(dummy)
    }
    return out
}

// ---- Pattern validation and variable collection ----

fn fluent_find_placeable_end(string s, int open, int end):int {
    var depth = 0
    var in_str = false
    var i = open
    for i < end {
        var c = s[i]
        if in_str {
            if c == 92 {
                i += 2
                continue
            }
            if c == 34 { in_str = false }
            i += 1
            continue
        }
        if c == 34 {
            in_str = true
            i += 1
            continue
        }
        if c == 123 { depth += 1 }
        if c == 125 {
            depth -= 1
            if depth == 0 { return i }
        }
        i += 1
    }
    return -1
}

fn fluent_find_arrow(string s, int a, int b):int {
    var braces = 0
    var parens = 0
    var in_str = false
    var i = a
    for i + 1 < b {
        var c = s[i]
        if in_str {
            if c == 92 {
                i += 2
                continue
            }
            if c == 34 { in_str = false }
            i += 1
            continue
        }
        if c == 34 {
            in_str = true
            i += 1
            continue
        }
        if c == 123 { braces += 1 }
        if c == 125 && braces > 0 { braces -= 1 }
        if c == 40 { parens += 1 }
        if c == 41 && parens > 0 { parens -= 1 }
        if braces == 0 && parens == 0 && c == 45 && s[i + 1] == 62 { return i }
        i += 1
    }
    return -1
}

fn fluent_parse_quoted_string(string s, int a, int b, ptr<int> out_next, ptr<string> out_text, ptr<bool> ok):void {
    *ok = false
    if a >= b || s[a] != 34 { return }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = a + 1
    for i < b {
        var c = s[i]
        if c == 34 {
            *ok = true
            *out_text = fluent_bytes_string(buf)
            buf.deinit()
            *out_next = i + 1
            return
        }
        if c == 92 {
            if i + 1 >= b { break }
            var e = s[i + 1]
            if e == 34 || e == 92 {
                buf.push(e)
                i += 2
                continue
            }
            if e == 117 || e == 85 {
                var n = 4
                if e == 85 { n = 6 }
                if i + 2 + n > b { break }
                var cp = 0
                var good = true
                for var k = 0; k < n; k += 1 {
                    var d = s[i + 2 + k]
                    var val = 0
                    if d >= 48 && d <= 57 { val = (d as i64) - 48 } else if d >= 65 && d <= 70 { val = (d as i64) - 55 } else if d >= 97 && d <= 102 { val = (d as i64) - 87 } else { good = false; break }
                    cp = cp * 16 + val
                }
                if !good { break }
                // encode UTF-8 scalar
                if cp < 128 {
                    buf.push(cp as u8)
                } else if cp < 2048 {
                    buf.push((192 + cp / 64) as u8)
                    buf.push((128 + cp % 64) as u8)
                } else if cp < 65536 {
                    buf.push((224 + cp / 4096) as u8)
                    buf.push((128 + (cp / 64) % 64) as u8)
                    buf.push((128 + cp % 64) as u8)
                } else {
                    buf.push((240 + cp / 262144) as u8)
                    buf.push((128 + (cp / 4096) % 64) as u8)
                    buf.push((128 + (cp / 64) % 64) as u8)
                    buf.push((128 + cp % 64) as u8)
                }
                i += 2 + n
                continue
            }
            break
        }
        buf.push(c)
        i += 1
    }
    buf.deinit()
    return
}

fn fluent_id_parse(string s, int a, int b, ptr<int> out_next, ptr<string> out_id):void {
    *out_next = a
    *out_id = ''
    if a >= b { return }
    if !i18n_lang_alpha(s[a]) { return }
    var i = a + 1
    for i < b {
        if !fluent_is_id_char(s[i]) { break }
        i += 1
    }
    *out_next = i
    *out_id = i18n_slice(s, a, i)
}

fn fluent_is_digit(u8 c):bool {
    return c >= 48 && c <= 57
}

fn fluent_number_parse(string s, int a, int b, ptr<int> out_next, ptr<bool> out_is_int, ptr<i64> out_value):void {
    *out_next = a
    *out_is_int = true
    *out_value = 0
    var i = a
    var neg = false
    if i < b && (s[i] == 45 || s[i] == 43) {
        if s[i] == 45 { neg = true }
        i += 1
    }
    var start_digits = i
    var v = 0
    for i < b && fluent_is_digit(s[i]) {
        v = v * 10 + ((s[i] as i64) - 48)
        i += 1
    }
    if i == start_digits { return }
    if i < b && s[i] == 46 {
        *out_is_int = false
        i += 1
        var fd = i
        for i < b && fluent_is_digit(s[i]) {
            i += 1
        }
        if i == fd { return }
    }
    if neg { v = -v }
    *out_next = i
    *out_value = v
}

fn fluent_validate_variant_key(string s, int a, int b, ptr<bool> ok):void {
    *ok = false
    var t = fluent_trim_range(s, a, b)
    if t[0] >= t[1] { return }
    if s[t[0]] == 34 {
        var next = t[0]
        var str = ''
        var qok = false
        fluent_parse_quoted_string(s, t[0], t[1], &next, &str, &qok)
        if qok && next == t[1] { *ok = true }
        str.deinit()
        return
    }
    if fluent_is_digit(s[t[0]]) || ((s[t[0]] == 45 || s[t[0]] == 43) && t[0] + 1 < t[1] && fluent_is_digit(s[t[0] + 1])) {
        var next2 = t[0]
        var is_int = false
        var val = 0 as i64
        fluent_number_parse(s, t[0], t[1], &next2, &is_int, &val)
        if next2 == t[1] { *ok = true }
        return
    }
    for var i = t[0]; i < t[1]; i += 1 {
        if !fluent_is_id_char(s[i]) { return }
    }
    *ok = true
}

fn fluent_validate_call_args(string s, int open, int close, ptr<vec<string>> vars, ptr<vec<fluent_error_t>> errors, int line, ptr<bool> ok):void {
    *ok = false
    var i = open + 1
    var seg_start = i
    var depth = 0
    var parens = 0
    var in_str = false
    for i <= close {
        var c = 0 as u8
        if i < close { c = s[i] }
        var split = i == close
        if !in_str && i < close {
            if c == 34 { in_str = true } else if c == 123 { depth += 1 } else if c == 125 && depth > 0 { depth -= 1 } else if c == 40 { parens += 1 } else if c == 41 && parens > 0 { parens -= 1 } else if c == 44 && depth == 0 && parens == 0 { split = true }
        } else if in_str && i < close {
            if c == 92 { i += 2; continue }
            if c == 34 { in_str = false }
            i += 1
            continue
        }
        if split {
            var tr = fluent_trim_range(s, seg_start, i)
            if tr[0] < tr[1] {
                // Named argument "name: value" or positional expression.
                var colon = -1
                var k = tr[0]
                var pdepth = 0
                for k < tr[1] {
                    var cc = s[k]
                    if cc == 40 || cc == 123 { pdepth += 1 }
                    if cc == 41 || cc == 125 { if pdepth > 0 { pdepth -= 1 } }
                    if cc == 58 && pdepth == 0 { colon = k; break }
                    k += 1
                }
                var expr_a = tr[0]
                if colon >= 0 {
                    var nr = fluent_trim_range(s, tr[0], colon)
                    var valid_name = false
                    if nr[0] < nr[1] && i18n_lang_alpha(s[nr[0]]) {
                        var q = nr[0] + 1
                        for q < nr[1] {
                            if !fluent_is_id_char(s[q]) { break }
                            q += 1
                        }
                        if q == nr[1] { valid_name = true }
                    }
                    if !valid_name {
                        fluent_error(errors, line, 'invalid named argument')
                        return
                    }
                    expr_a = colon + 1
                }
                var er = fluent_trim_range(s, expr_a, tr[1])
                fluent_validate_inline(s, er[0], er[1], vars, errors, line)
            }
            seg_start = i + 1
        }
        if i == close { break }
        i += 1
    }
    *ok = true
}

fn fluent_validate_inline(string s, int a, int b, ptr<vec<string>> vars, ptr<vec<fluent_error_t>> errors, int line) {
    var t = fluent_trim_range(s, a, b)
    if t[0] >= t[1] {
        fluent_error(errors, line, 'empty placeable')
        return
    }
    var c = s[t[0]]
    if c == 34 {
        var next = t[0]
        var text = ''
        var ok = false
        fluent_parse_quoted_string(s, t[0], t[1], &next, &text, &ok)
        if !ok || next != t[1] { fluent_error(errors, line, 'unterminated string literal') }
        text.deinit()
        return
    }
    if c == 36 {
        var next2 = 0
        var name = ''
        fluent_id_parse(s, t[0] + 1, t[1], &next2, &name)
        if name.len() == 0 {
            fluent_error(errors, line, 'invalid variable reference')
            return
        }
        var rr = fluent_trim_range(s, next2, t[1])
        if rr[0] < rr[1] { fluent_error(errors, line, 'expected end of placeable') }
        if i18n_ids_has(*vars, name) { name.deinit() } else { i18n_ids_insert(vars, name) }
        return
    }
    if c == 45 && !(t[0] + 1 < t[1] && fluent_is_digit(s[t[0] + 1])) {
        var next3 = 0
        var name2 = ''
        fluent_id_parse(s, t[0] + 1, t[1], &next3, &name2)
        defer name2.deinit()
        if name2.len() == 0 {
            fluent_error(errors, line, 'invalid term reference')
            return
        }
        var endpos = next3
        if endpos < t[1] && s[endpos] == 46 {
            var attr_next = 0
            var attr_name = ''
            fluent_id_parse(s, endpos + 1, t[1], &attr_next, &attr_name)
            defer attr_name.deinit()
            if attr_name.len() == 0 {
                fluent_error(errors, line, 'invalid term attribute')
                return
            }
            endpos = attr_next
        }
        if endpos < t[1] && s[endpos] == 40 {
            var pd = 0
            var in_str = false
            var close = -1
            var kk = endpos
            for kk < t[1] {
                var cc = s[kk]
                if in_str {
                    if cc == 92 { kk += 2; continue }
                    if cc == 34 { in_str = false }
                    kk += 1
                    continue
                }
                if cc == 34 { in_str = true } else if cc == 40 { pd += 1 } else if cc == 41 { pd -= 1; if pd == 0 { close = kk; break } }
                kk += 1
            }
            if close < 0 {
                fluent_error(errors, line, 'unterminated term arguments')
                return
            }
            var call_ok = false
            fluent_validate_call_args(s, endpos, close, vars, errors, line, &call_ok)
            endpos = close + 1
        }
        var rr2 = fluent_trim_range(s, endpos, t[1])
        if rr2[0] < rr2[1] { fluent_error(errors, line, 'expected end of placeable') }
        return
    }
    if fluent_is_digit(c) || ((c == 45 || c == 43) && t[0] + 1 < t[1] && fluent_is_digit(s[t[0] + 1])) {
        var next4 = t[0]
        var is_int = false
        var val = 0 as i64
        fluent_number_parse(s, t[0], t[1], &next4, &is_int, &val)
        var rr3 = fluent_trim_range(s, next4, t[1])
        if rr3[0] < rr3[1] { fluent_error(errors, line, 'invalid number literal') }
        return
    }
    if c == 123 {
        var close = fluent_find_placeable_end(s, t[0], t[1])
        if close < 0 || close != t[1] - 1 {
            fluent_error(errors, line, 'invalid nested placeable')
            return
        }
        var inner = fluent_trim_range(s, t[0] + 1, close)
        fluent_validate_inline(s, inner[0], inner[1], vars, errors, line)
        return
    }
    if i18n_lang_alpha(c) {
        var next5 = 0
        var name3 = ''
        fluent_id_parse(s, t[0], t[1], &next5, &name3)
        defer name3.deinit()
        if next5 < t[1] && s[next5] == 46 {
            var attr_next2 = 0
            var attr_name2 = ''
            fluent_id_parse(s, next5 + 1, t[1], &attr_next2, &attr_name2)
            defer attr_name2.deinit()
            if attr_name2.len() == 0 {
                fluent_error(errors, line, 'invalid message attribute')
                return
            }
            var rr4 = fluent_trim_range(s, attr_next2, t[1])
            if rr4[0] < rr4[1] { fluent_error(errors, line, 'expected end of placeable') }
            return
        }
        if next5 < t[1] && s[next5] == 40 {
            // Function call: find matching close paren.
            var depth = 0
            var in_str = false
            var close = -1
            var k = next5
            for k < t[1] {
                var cc = s[k]
                if in_str {
                    if cc == 92 { k += 2; continue }
                    if cc == 34 { in_str = false }
                    k += 1
                    continue
                }
                if cc == 34 { in_str = true } else if cc == 40 { depth += 1 } else if cc == 41 {
                    depth -= 1
                    if depth == 0 { close = k; break }
                }
                k += 1
            }
            if close < 0 {
                fluent_error(errors, line, 'unterminated function call')
                return
            }
            var rr5 = fluent_trim_range(s, close + 1, t[1])
            if rr5[0] < rr5[1] { fluent_error(errors, line, 'expected end of placeable') }
            var call_ok = false
            fluent_validate_call_args(s, next5, close, vars, errors, line, &call_ok)
            return
        }
        var rr6 = fluent_trim_range(s, next5, t[1])
        if rr6[0] < rr6[1] { fluent_error(errors, line, 'expected end of placeable') }
        return
    }
    fluent_error(errors, line, 'invalid placeable')
}

fn fluent_validate_pattern(string s, ptr<vec<string>> vars, ptr<vec<fluent_error_t>> errors, int base_line):void {
    var i = 0
    var end = s.len()
    for i < end {
        var c = s[i]
        if c == 92 {
            if i + 1 >= end || (s[i + 1] != 92 && s[i + 1] != 123) {
                fluent_error(errors, fluent_line_at(s, i, base_line), 'invalid escape')
            }
            i += 2
            continue
        }
        if c == 125 {
            fluent_error(errors, fluent_line_at(s, i, base_line), 'unmatched closing brace')
            i += 1
            continue
        }
        if c != 123 {
            i += 1
            continue
        }
        var close = fluent_find_placeable_end(s, i, end)
        if close < 0 {
            fluent_error(errors, fluent_line_at(s, i, base_line), 'unclosed placeable')
            return
        }
        var er = fluent_trim_range(s, i + 1, close)
        if er[0] >= er[1] {
            fluent_error(errors, fluent_line_at(s, i, base_line), 'empty placeable')
            i = close + 1
            continue
        }
        var arrow = fluent_find_arrow(s, er[0], er[1])
        var line = fluent_line_at(s, i, base_line)
        if arrow < 0 {
            fluent_validate_inline(s, er[0], er[1], vars, errors, line)
        } else {
            var sel_r = fluent_trim_range(s, er[0], arrow)
            fluent_validate_inline(s, sel_r[0], sel_r[1], vars, errors, line)
            // variants after ->
            var pos = arrow + 2
            var default_count = 0
            var variant_count = 0
            for pos < er[1] {
                for pos < er[1] {
                    if i18n_is_space(s[pos]) { pos += 1 } else { break }
                }
                if pos >= er[1] { break }
                var is_default = false
                if s[pos] == 42 {
                    is_default = true
                    pos += 1
                }
                if pos >= er[1] || s[pos] != 91 {
                    fluent_error(errors, fluent_line_at(s, pos, base_line), 'expected a variant')
                    break
                }
                pos += 1
                var kb = pos
                for kb < er[1] {
                    if s[kb] == 93 { break }
                    kb += 1
                }
                if kb >= er[1] {
                    fluent_error(errors, fluent_line_at(s, pos, base_line), 'unterminated variant key')
                    break
                }
                var key_ok = false
                fluent_validate_variant_key(s, pos, kb, &key_ok)
                if !key_ok { fluent_error(errors, fluent_line_at(s, pos, base_line), 'invalid variant key') }
                if is_default { default_count += 1 }
                variant_count += 1
                var value_start = kb + 1
                // Find next variant marker at top-level of nested placeables.
                var scan = value_start
                var depth = 0
                var in_str = false
                var marker = er[1]
                for scan < er[1] {
                    var cc = s[scan]
                    if in_str {
                        if cc == 92 { scan += 2; continue }
                        if cc == 34 { in_str = false }
                        scan += 1
                        continue
                    }
                    if cc == 34 { in_str = true; scan += 1; continue }
                    if cc == 123 { depth += 1; scan += 1; continue }
                    if cc == 125 && depth > 0 { depth -= 1; scan += 1; continue }
                    if depth == 0 {
                        if cc == 91 {
                            marker = scan
                            break
                        }
                        if cc == 42 && scan + 1 < er[1] && s[scan + 1] == 91 {
                            marker = scan
                            break
                        }
                    }
                    scan += 1
                }
                // Validate this variant's pattern (relative line computed by full prefix).
                var vbase = fluent_line_at(s, value_start, base_line)
                var value = i18n_slice(s, value_start, marker)
                fluent_validate_pattern(value, vars, errors, vbase)
                value.deinit()
                // For simplicity relative error lines inside variant patterns are
                // adjusted by counting newlines from value_start; the slice call
                // above gives a clean range for validation.
                pos = marker
                if marker < er[1] && s[marker] == 42 { pos = marker }
            }
            if variant_count == 0 {
                fluent_error(errors, line, 'expected variants after ->')
            } else if default_count == 0 {
                fluent_error(errors, line, 'expected a default variant')
            } else if default_count > 1 {
                fluent_error(errors, line, 'multiple default variants')
            }
        }
        i = close + 1
    }
}

pub fn fluent_pattern_vars(string pattern):vec<string> {
    var vars = vec<string>.alloc(&ac.heap, '', 0)
    var errors = vec<fluent_error_t>.alloc(&ac.heap, fluent_error_t{}, 0)
    fluent_validate_pattern(pattern, &vars, &errors, 1)
    errors.deinit()
    return vars
}

// ---- Evaluation ----

pub type fluent_value_t = struct {
    int kind // 0 text, 1 number (FluentNumber: f64 value + minimum fraction digits)
    string text
    f64 num
    bool has_min_fraction
    int min_fraction
    bool ok
    // The text is an argument's, which keeps it; any other text goes with the value.
    bool lent
}

fn fluent_value_text(string text):fluent_value_t {
    return fluent_value_t{kind: 0, text: text, ok: true}
}

fn fluent_value_number(f64 n):fluent_value_t {
    return fluent_value_t{kind: 1, num: n, ok: true}
}

// FluentNumber::from_str: minimum_fraction_digits is the number of digits
// after '.' in the literal (if any), applied by as_string.
fn fluent_value_literal(string s, int a, int b):fluent_value_t {
    var lit = i18n_slice(s, a, b)
    var value = libc.strtod(lit.to_cstr(), 0 as anyptr)
    var dot = -1
    for var i = 0; i < lit.len(); i += 1 {
        if lit[i] == 46 { dot = i; break }
    }
    var out = fluent_value_t{kind: 1, num: value, ok: true}
    if dot >= 0 {
        out.has_min_fraction = true
        out.min_fraction = lit.len() - dot - 1
    }
    lit.deinit()
    return out
}

// The text of `v`: its own, or a new one for a number.
fn fluent_value_display(fluent_value_t v):string {
    if v.kind != 1 { return v.text }
    var val = i18n_f64_to_string(v.num)
    if v.has_min_fraction {
        var dot = -1
        for var i = 0; i < val.len(); i += 1 {
            if val[i] == 46 { dot = i; break }
        }
        var frac = 0
        if dot >= 0 { frac = val.len() - dot - 1 }
        var missing = v.min_fraction - frac
        if dot < 0 {
            var pointed = i18n_concat(val, '.')
            val.deinit()
            val = pointed
            missing = v.min_fraction
        }
        if missing > 0 {
            var z = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
            for var k = 0; k < missing; k += 1 {
                z.push(48 as u8)
            }
            var zeros = string.alloc(&ac.heap, &z[0] as anyptr, z.len())
            z.deinit()
            var padded = i18n_concat(val, zeros)
            val.deinit()
            zeros.deinit()
            val = padded
        }
    }
    return val
}

fn fluent_find_message(vec<fluent_message_t> messages, string id, bool is_term):int {
    for var i = 0; i < messages.len(); i += 1 {
        if messages[i].id == id && messages[i].is_term == is_term { return i }
    }
    return -1
}

fn fluent_find_attribute(vec<fluent_attribute_t> attrs, string id):int {
    for var i = 0; i < attrs.len(); i += 1 {
        if attrs[i].id == id { return i }
    }
    return -1
}

fn fluent_message_pattern(vec<fluent_message_t> messages, string id, bool has_attr, string attr):(bool, string) {
    var at = fluent_find_message(messages, id, false)
    if at < 0 { return (false, '') }
    if has_attr {
        var ai = fluent_find_attribute(messages[at].attributes, attr)
        if ai < 0 { return (false, '') }
        return (true, messages[at].attributes[ai].pattern)
    }
    if !messages[at].has_value { return (false, '') }
    return (true, messages[at].value)
}

fn fluent_term_pattern(vec<fluent_message_t> messages, string id, bool has_attr, string attr):(bool, string) {
    var at = fluent_find_message(messages, id, true)
    if at < 0 { return (false, '') }
    if has_attr {
        var ai = fluent_find_attribute(messages[at].attributes, attr)
        if ai < 0 { return (false, '') }
        return (true, messages[at].attributes[ai].pattern)
    }
    if !messages[at].has_value { return (false, '') }
    return (true, messages[at].value)
}

// CLDR plural operands from FluentNumber: value.to_string(), then the
// FluentNumber minimum_fraction_digits adjustment (f multiplied, v raised).
fn fluent_value_operands(fluent_value_t v):(f64, i64, i64, i64, i64) {
    var a = v.num
    if a < 0.0 { a = -a }
    var s = i18n_f64_to_string(a)
    defer s.deinit()
    var dot = -1
    for var i = 0; i < s.len(); i += 1 {
        if s[i] == 46 { dot = i; break }
    }
    var ilen = s.len()
    if dot >= 0 { ilen = dot }
    var ival = 0 as i64
    for var i = 0; i < ilen; i += 1 {
        if s[i] >= 48 && s[i] <= 57 { ival = ival * 10 + ((s[i] as i64) - 48) }
    }
    var vlen = 0
    var fval = 0 as i64
    var tval = 0 as i64
    if dot >= 0 {
        vlen = s.len() - dot - 1
        for var j = dot + 1; j < s.len(); j += 1 {
            if s[j] >= 48 && s[j] <= 57 { fval = fval * 10 + ((s[j] as i64) - 48) }
        }
        var end = s.len()
        for end > dot + 1 && s[end - 1] == 48 {
            end -= 1
        }
        for var j = dot + 1; j < end; j += 1 {
            if s[j] >= 48 && s[j] <= 57 { tval = tval * 10 + ((s[j] as i64) - 48) }
        }
    }
    if v.has_min_fraction && v.min_fraction > vlen {
        var extra = v.min_fraction - vlen
        for var k = 0; k < extra; k += 1 {
            fval = fval * 10
        }
        vlen = v.min_fraction
    }
    return (a, ival, vlen as i64, fval, tval)
}

fn fluent_error_placeholder(string expr):string {
    var t = fluent_trim(expr)
    defer t.deinit()
    if t.len() == 0 { return '{}' }
    var c = t[0]
    if c == 36 {
        var next = 0
        var name = ''
        fluent_id_parse(t, 1, t.len(), &next, &name)
        defer name.deinit()
        if name.len() > 0 { return i18n_concat3('{$', name, '}') }
        return i18n_concat3('{', t, '}')
    }
    if c == 45 {
        var next2 = 0
        var name2 = ''
        fluent_id_parse(t, 1, t.len(), &next2, &name2)
        defer name2.deinit()
        if name2.len() > 0 {
            if next2 < t.len() && t[next2] == 46 {
                var an = 0
                var attr = ''
                fluent_id_parse(t, next2 + 1, t.len(), &an, &attr)
                defer attr.deinit()
                if attr.len() > 0 {
                    var path = i18n_concat3(name2, '.', attr)
                    defer path.deinit()
                    return i18n_concat3('{-', path, '}')
                }
            }
            return i18n_concat3('{-', name2, '}')
        }
        return i18n_concat3('{', t, '}')
    }
    if i18n_lang_alpha(c) {
        var next3 = 0
        var name3 = ''
        fluent_id_parse(t, 0, t.len(), &next3, &name3)
        defer name3.deinit()
        if next3 < t.len() && t[next3] == 40 {
            return i18n_concat3('{', name3, '()}')
        }
        if next3 < t.len() && t[next3] == 46 {
            var an2 = 0
            var attr2 = ''
            fluent_id_parse(t, next3 + 1, t.len(), &an2, &attr2)
            defer attr2.deinit()
            if attr2.len() > 0 {
                var path = i18n_concat3(name3, '.', attr2)
                defer path.deinit()
                return i18n_concat3('{', path, '}')
            }
        }
        return i18n_concat3('{', name3, '}')
    }
    if c == 123 {
        var en = fluent_find_placeable_end(t, 0, t.len())
        if en > 0 {
            var inner = i18n_slice(t, 1, en)
            defer inner.deinit()
            return fluent_error_placeholder(inner)
        }
    }
    return i18n_concat3('{', t, '}')
}

fn fluent_eval_named_args(vec<fluent_message_t> messages, string s, int open, int close, vec<i18n_arg_t> outer, string lang, int depth, ptr<int> counter, ptr<vec<i18n_arg_t>> out):void {
    var i = open + 1
    var seg_start = i
    var depth_brace = 0
    var depth_paren = 0
    var in_str = false
    for i <= close {
        var c = 0 as u8
        if i < close { c = s[i] }
        var split = i == close
        if !in_str && i < close {
            if c == 34 { in_str = true } else if c == 123 { depth_brace += 1 } else if c == 125 && depth_brace > 0 { depth_brace -= 1 } else if c == 40 { depth_paren += 1 } else if c == 41 && depth_paren > 0 { depth_paren -= 1 } else if c == 44 && depth_brace == 0 && depth_paren == 0 { split = true }
        } else if in_str && i < close {
            if c == 92 { i += 2; continue }
            if c == 34 { in_str = false }
            i += 1
            continue
        }
        if split {
            var tr = fluent_trim_range(s, seg_start, i)
            if tr[0] < tr[1] {
                // Find a top-level ':' separating a named argument.
                var colon = -1
                var k = tr[0]
                var pd = 0
                var bd = 0
                var q = false
                for k < tr[1] {
                    var cc = s[k]
                    if q {
                        if cc == 92 { k += 2; continue }
                        if cc == 34 { q = false }
                        k += 1
                        continue
                    }
                    if cc == 34 { q = true } else if cc == 40 { pd += 1 } else if cc == 41 && pd > 0 { pd -= 1 } else if cc == 123 { bd += 1 } else if cc == 125 && bd > 0 { bd -= 1 } else if cc == 58 && pd == 0 && bd == 0 { colon = k; break }
                    k += 1
                }
                if colon >= 0 {
                    var nr = fluent_trim_range(s, tr[0], colon)
                    var name = i18n_slice(s, nr[0], nr[1])
                    var er = fluent_trim_range(s, colon + 1, tr[1])
                    var vok = false
                    var v = fluent_eval_inline(messages, s, er[0], er[1], outer, lang, depth, counter, &vok)
                    if vok {
                        (*out).push(fluent_arg_from_value(name, v))
                    } else {
                        (*out).push(i18n_arg_t{name: name, kind: 2})
                    }
                }
                // Positional arguments are resolved by Fluent but terms only
                // expose named arguments via local_args.
            }
            seg_start = i + 1
        }
        if i == close { break }
        i += 1
    }
}

fn fluent_format_range(vec<fluent_message_t> messages, string s, int a, int b, vec<i18n_arg_t> args, string lang, int depth, ptr<int> counter):string {
    if depth > 24 { return '' }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = a
    for i < b {
        if *counter > 100 { break }
        var c = s[i]
        if c == 92 {
            if i + 1 < b && (s[i + 1] == 92 || s[i + 1] == 123) {
                out.push(s[i + 1])
                i += 2
                continue
            }
            out.push(c)
            i += 1
            continue
        }
        if c != 123 {
            out.push(c)
            i += 1
            continue
        }
        var close = fluent_find_placeable_end(s, i, b)
        if close < 0 {
            fluent_buf_append(&out, s, i, b)
            i = b
            continue
        }
        (*counter) += 1
        if *counter > 100 { break }
        var er = fluent_trim_range(s, i + 1, close)
        var arrow = fluent_find_arrow(s, er[0], er[1])
        var handled = false
        var value_text = ''
        var value_lent = false
        if arrow < 0 {
            var evok = false
            var v = fluent_eval_inline(messages, s, er[0], er[1], args, lang, depth, counter, &evok)
            if evok {
                value_text = fluent_value_display(v)
                value_lent = v.lent
                handled = true
            }
        } else {
            // Select expression: parse variants independent of selector status;
            // like Fluent, default variant is written even if the selector is
            // missing, and a missing default writes nothing.
            var sel_r = fluent_trim_range(s, er[0], arrow)
            var sok = false
            var selector = fluent_eval_inline(messages, s, sel_r[0], sel_r[1], args, lang, depth, counter, &sok)
            var pos = arrow + 2
            var has_chosen = false
            var chosen_a = 0
            var chosen_b = 0
            var def_a = 0
            var def_b = 0
            var has_default = false
            for pos < er[1] {
                for pos < er[1] {
                    if i18n_is_space(s[pos]) { pos += 1 } else { break }
                }
                if pos >= er[1] { break }
                var is_default = false
                if s[pos] == 42 {
                    is_default = true
                    pos += 1
                }
                if pos >= er[1] || s[pos] != 91 { break }
                pos += 1
                var kb = pos
                for kb < er[1] {
                    if s[kb] == 93 { break }
                    kb += 1
                }
                if kb >= er[1] { break }
                var kt = fluent_trim_range(s, pos, kb)
                var key = fluent_value_t{}
                var key_is_quoted = false
                if kt[0] < kt[1] && s[kt[0]] == 34 {
                    var nextq = 0
                    var str = ''
                    var qok = false
                    fluent_parse_quoted_string(s, kt[0], kt[1], &nextq, &str, &qok)
                    if qok {
                        key = fluent_value_text(str)
                        key_is_quoted = true
                    }
                }
                if !key_is_quoted {
                    var k0 = kt[0]
                    if k0 < kt[1] && (fluent_is_digit(s[k0]) || ((s[k0] == 45 || s[k0] == 43) && k0 + 1 < kt[1] && fluent_is_digit(s[k0 + 1]))) {
                        key = fluent_value_literal(s, kt[0], kt[1])
                    } else {
                        key = fluent_value_text(i18n_slice(s, kt[0], kt[1]))
                    }
                }
                var value_start = kb + 1
                var scan = value_start
                var nest = 0
                var in_str = false
                var marker = er[1]
                for scan < er[1] {
                    var cc = s[scan]
                    if in_str {
                        if cc == 92 { scan += 2; continue }
                        if cc == 34 { in_str = false }
                        scan += 1
                        continue
                    }
                    if cc == 34 { in_str = true; scan += 1; continue }
                    if cc == 123 { nest += 1; scan += 1; continue }
                    if cc == 125 && nest > 0 { nest -= 1; scan += 1; continue }
                    if nest == 0 {
                        if cc == 91 { marker = scan; break }
                        if cc == 42 && scan + 1 < er[1] && s[scan + 1] == 91 { marker = scan; break }
                    }
                    scan += 1
                }
                var matched = false
                if sok {
                    if selector.kind == 1 && key.kind == 1 {
                        if selector.num == key.num && selector.has_min_fraction == key.has_min_fraction && (!selector.has_min_fraction || selector.min_fraction == key.min_fraction) {
                            matched = true
                        }
                    } else if selector.kind == 1 && key.kind == 0 {
                        var oper = fluent_value_operands(selector)
                        var cat = i18n_cldr_plural_category(lang, oper[0], oper[1], oper[2], oper[3], oper[4])
                        if key.text == cat { matched = true }
                    } else if selector.kind == 0 && key.kind == 0 {
                        if selector.text == key.text { matched = true }
                    }
                }
                key.text.deinit()
                var vr = fluent_trim_range(s, value_start, marker)
                if is_default {
                    has_default = true
                    def_a = vr[0]
                    def_b = vr[1]
                } else if matched && !has_chosen {
                    has_chosen = true
                    chosen_a = vr[0]
                    chosen_b = vr[1]
                }
                if marker >= er[1] { pos = er[1] } else { pos = marker }
            }
            if !selector.lent { selector.text.deinit() }
            handled = true
            if has_chosen {
                value_text = fluent_format_range(messages, s, chosen_a, chosen_b, args, lang, depth + 1, counter)
            } else if has_default {
                value_text = fluent_format_range(messages, s, def_a, def_b, args, lang, depth + 1, counter)
            }
        }
        if handled {
            fluent_buf_append(&out, value_text, 0, value_text.len())
            if !value_lent { value_text.deinit() }
        } else {
            var expr = i18n_slice(s, er[0], er[1])
            var ph = fluent_error_placeholder(expr)
            fluent_buf_append(&out, ph, 0, ph.len())
            expr.deinit()
            ph.deinit()
        }
        i = close + 1
    }
    var result = fluent_bytes_string(out)
    out.deinit()
    return result
}

fn fluent_eval_inline(vec<fluent_message_t> messages, string s, int a, int b, vec<i18n_arg_t> args, string lang, int depth, ptr<int> counter, ptr<bool> ok):fluent_value_t {
    *ok = false
    var t = fluent_trim_range(s, a, b)
    if t[0] >= t[1] { return fluent_value_t{} }
    var c = s[t[0]]
    if c == 34 {
        var next = t[0]
        var text = ''
        var qok = false
        fluent_parse_quoted_string(s, t[0], t[1], &next, &text, &qok)
        if qok && next == t[1] {
            *ok = true
            return fluent_value_text(text)
        }
        text.deinit()
        return fluent_value_t{}
    }
    if c == 36 {
        var next2 = 0
        var name = ''
        fluent_id_parse(s, t[0] + 1, t[1], &next2, &name)
        defer name.deinit()
        if name.len() == 0 { return fluent_value_t{} }
        var rr = fluent_trim_range(s, next2, t[1])
        if rr[0] < rr[1] { return fluent_value_t{} }
        var at = i18n_arg_find(args, name)
        if at < 0 { return fluent_value_t{} }
        *ok = true
        if args[at].kind == I18N_ARG_NUMBER {
            var nv = fluent_value_number(args[at].number_value)
            nv.has_min_fraction = args[at].has_min_fraction
            nv.min_fraction = args[at].min_fraction
            return nv
        }
        return fluent_value_t{kind: 0, text: args[at].text, ok: true, lent: true}
    }
    if c == 45 && !(t[0] + 1 < t[1] && fluent_is_digit(s[t[0] + 1])) {
        var next3 = 0
        var name2 = ''
        fluent_id_parse(s, t[0] + 1, t[1], &next3, &name2)
        defer name2.deinit()
        if name2.len() == 0 { return fluent_value_t{} }
        var has_attr = false
        var attr_name = ''
        defer attr_name.deinit()
        if next3 < t[1] && s[next3] == 46 {
            var an = 0
            fluent_id_parse(s, next3 + 1, t[1], &an, &attr_name)
            if attr_name.len() == 0 { return fluent_value_t{} }
            has_attr = true
            next3 = an
        }
        // Terms always shadow outer arguments with local_args (empty when no
        // call arguments are written), and only named arguments are exposed.
        var local_args = vec<i18n_arg_t>.alloc(&ac.heap, i18n_arg_t{}, 0)
        defer fluent_named_args_deinit(local_args)
        if next3 < t[1] && s[next3] == 40 {
            var close = -1
            var pd = 0
            var in_str = false
            var k = next3
            for k < t[1] {
                var cc = s[k]
                if in_str {
                    if cc == 92 { k += 2; continue }
                    if cc == 34 { in_str = false }
                    k += 1
                    continue
                }
                if cc == 34 { in_str = true } else if cc == 40 { pd += 1 } else if cc == 41 { pd -= 1; if pd == 0 { close = k; break } }
                k += 1
            }
            if close < 0 { return fluent_value_t{} }
            var rest = fluent_trim_range(s, close + 1, t[1])
            if rest[0] < rest[1] { return fluent_value_t{} }
            fluent_eval_named_args(messages, s, next3, close, args, lang, depth, counter, &local_args)
            next3 = close + 1
        } else {
            var rr2 = fluent_trim_range(s, next3, t[1])
            if rr2[0] < rr2[1] { return fluent_value_t{} }
        }
        var pat = fluent_term_pattern(messages, name2, has_attr, attr_name)
        if !pat[0] { return fluent_value_t{} }
        *ok = true
        return fluent_value_text(fluent_format_range(messages, pat[1], 0, pat[1].len(), local_args, lang, depth + 1, counter))
    }
    if fluent_is_digit(c) || ((c == 45 || c == 43) && t[0] + 1 < t[1] && fluent_is_digit(s[t[0] + 1])) {
        var next4 = t[0]
        var is_int = false
        var val = 0 as i64
        fluent_number_parse(s, t[0], t[1], &next4, &is_int, &val)
        var rr3 = fluent_trim_range(s, next4, t[1])
        if rr3[0] < rr3[1] { return fluent_value_t{} }
        var lv = fluent_value_literal(s, t[0], t[1])
        if !lv.ok { return fluent_value_t{} }
        *ok = true
        return lv
    }
    if c == 123 {
        var close = fluent_find_placeable_end(s, t[0], t[1])
        if close < 0 || close != t[1] - 1 { return fluent_value_t{} }
        var inner = fluent_trim_range(s, t[0] + 1, close)
        var arrow = fluent_find_arrow(s, inner[0], inner[1])
        if arrow < 0 { return fluent_eval_inline(messages, s, inner[0], inner[1], args, lang, depth, counter, ok) }
        var text2 = fluent_format_range(messages, s, t[0], close + 1, args, lang, depth, counter)
        *ok = true
        return fluent_value_text(text2)
    }
    if i18n_lang_alpha(c) {
        var next5 = 0
        var name3 = ''
        fluent_id_parse(s, t[0], t[1], &next5, &name3)
        defer name3.deinit()
        if next5 < t[1] && s[next5] == 40 {
            // CPUI's translations create FluentBundle::new_concurrent without
            // add_builtins(), so every function reference is unresolved.
            return fluent_value_t{}
        }
        if next5 < t[1] && s[next5] == 46 {
            var an2 = 0
            var attr_name2 = ''
            fluent_id_parse(s, next5 + 1, t[1], &an2, &attr_name2)
            defer attr_name2.deinit()
            if attr_name2.len() == 0 { return fluent_value_t{} }
            var rr4 = fluent_trim_range(s, an2, t[1])
            if rr4[0] < rr4[1] { return fluent_value_t{} }
            var pat2 = fluent_message_pattern(messages, name3, true, attr_name2)
            if !pat2[0] { return fluent_value_t{} }
            *ok = true
            return fluent_value_text(fluent_format_range(messages, pat2[1], 0, pat2[1].len(), args, lang, depth + 1, counter))
        }
        var rr6 = fluent_trim_range(s, next5, t[1])
        if rr6[0] < rr6[1] { return fluent_value_t{} }
        var pat3 = fluent_message_pattern(messages, name3, false, '')
        if !pat3[0] { return fluent_value_t{} }
        *ok = true
        return fluent_value_text(fluent_format_range(messages, pat3[1], 0, pat3[1].len(), args, lang, depth + 1, counter))
    }
    return fluent_value_t{}
}

pub fn fluent_format_lang(vec<fluent_message_t> messages, string pattern, vec<i18n_arg_t> args, string language):string {
    var counter = 0
    return fluent_format_range(messages, pattern, 0, pattern.len(), args, language, 0, &counter)
}

// Evaluates a message pattern with arguments. Unknown/malformed placeables
// keep CPUI's Fluent error placeholder form (e.g. {$name}, {FUNC()}).
pub fn fluent_format(string pattern, vec<i18n_arg_t> args):string {
    var empty = vec<fluent_message_t>.alloc(&ac.heap, fluent_message_t{}, 0)
    return fluent_format_lang(empty, pattern, args, 'en')
}
