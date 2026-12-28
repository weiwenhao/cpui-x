mod core

import allocator as ac
import cpui.src.font.{text_grapheme_boundary_in}

// Unicode boundary helpers and string utilities for the editing/wrapping port.
// Extended grapheme clusters and UAX #29 word boundaries use generated Unicode 18
// property tables (text_edit_unicode_tables.x), matching CPUI's
// unicode-segmentation dependency.

pub type text_edit_cp_t = struct {
    int cp
    int len
    bool valid
}

pub type text_edit_range_t = struct {
    int start
    int end
}

pub type text_edit_cp_predicate_t = fn(int):bool

// --- strings ---------------------------------------------------------------

pub fn text_edit_empty():string {
    [u8; 1] zero = [0]
    return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
}

pub fn text_edit_slice(string text, int start_in, int end_in):string {
    var start = start_in
    var end = end_in
    if start < 0 { start = 0 }
    if end > text.len() { end = text.len() }
    if end <= start { return text_edit_empty() }
    return string.alloc(&ac.heap, (text.ref() as int + start) as anyptr, end - start)
}

pub fn text_edit_clone(string text):string {
    return text_edit_slice(text, 0, text.len())
}

// --- UTF-8 -----------------------------------------------------------------

pub fn text_edit_is_char_boundary(string text, int pos):bool {
    if pos <= 0 || pos >= text.len() { return true }
    return (text[pos] & 192) != 128
}

pub fn text_edit_fit_boundary(string text, int pos_in):int {
    var pos = pos_in
    if pos < 0 { return 0 }
    if pos > text.len() { return text.len() }
    for pos > 0 && !text_edit_is_char_boundary(text, pos) {
        pos -= 1
    }
    return pos
}

pub fn text_edit_decode_at(string text, int at):text_edit_cp_t {
    if at < 0 || at >= text.len() { return text_edit_cp_t{cp: -1, len: 0, valid: false} }
    var b0 = text[at] as int
    if b0 < 128 { return text_edit_cp_t{cp: b0, len: 1, valid: true} }
    if b0 >= 194 && b0 <= 223 {
        if at + 1 >= text.len() { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        var b1 = text[at + 1] as int
        if (b1 & 192) != 128 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        var cp = ((b0 & 31) << 6) | (b1 & 63)
        return text_edit_cp_t{cp: cp, len: 2, valid: true}
    }
    if b0 >= 224 && b0 <= 239 {
        if at + 2 >= text.len() { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        var b1 = text[at + 1] as int
        var b2 = text[at + 2] as int
        if (b1 & 192) != 128 || (b2 & 192) != 128 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        if b0 == 224 && b1 < 160 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        if b0 == 237 && b1 >= 160 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        var cp = ((b0 & 15) << 12) | ((b1 & 63) << 6) | (b2 & 63)
        return text_edit_cp_t{cp: cp, len: 3, valid: true}
    }
    if b0 >= 240 && b0 <= 244 {
        if at + 3 >= text.len() { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        var b1 = text[at + 1] as int
        var b2 = text[at + 2] as int
        var b3 = text[at + 3] as int
        if (b1 & 192) != 128 || (b2 & 192) != 128 || (b3 & 192) != 128 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        if b0 == 240 && b1 < 144 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        if b0 == 244 && b1 >= 144 { return text_edit_cp_t{cp: -1, len: 1, valid: false} }
        var cp = ((b0 & 7) << 18) | ((b1 & 63) << 12) | ((b2 & 63) << 6) | (b3 & 63)
        return text_edit_cp_t{cp: cp, len: 4, valid: true}
    }
    return text_edit_cp_t{cp: -1, len: 1, valid: false}
}

pub fn text_edit_codepoint_before(string text, int pos_in):text_edit_cp_t {
    var pos = text_edit_fit_boundary(text, pos_in)
    if pos <= 0 { return text_edit_cp_t{cp: -1, len: 0, valid: false} }
    var start = pos - 1
    for start > 0 && !text_edit_is_char_boundary(text, start) {
        start -= 1
    }
    var info = text_edit_decode_at(text, start)
    if info.valid && start + info.len == pos { return info }
    return text_edit_cp_t{cp: info.cp, len: pos - start, valid: false}
}

pub fn text_edit_utf8_len(int cp):int {
    if cp < 0 { return 0 }
    if cp < 128 { return 1 }
    if cp < 2048 { return 2 }
    if cp < 65536 { return 3 }
    if cp <= 1114111 { return 4 }
    return 0
}

pub fn text_edit_push_cp(ptr<vec<u8>> out, int cp):void {
    if cp < 0 || cp > 1114111 || (cp >= 55296 && cp <= 57343) { cp = 65533 }
    if cp < 128 {
        (*out).push(cp as u8)
    } else if cp < 2048 {
        (*out).push((192 | (cp >> 6)) as u8)
        (*out).push((128 | (cp & 63)) as u8)
    } else if cp < 65536 {
        (*out).push((224 | (cp >> 12)) as u8)
        (*out).push((128 | ((cp >> 6) & 63)) as u8)
        (*out).push((128 | (cp & 63)) as u8)
    } else {
        (*out).push((240 | (cp >> 18)) as u8)
        (*out).push((128 | ((cp >> 12) & 63)) as u8)
        (*out).push((128 | ((cp >> 6) & 63)) as u8)
        (*out).push((128 | (cp & 63)) as u8)
    }
}

// --- exact Unicode classification ------------------------------------------

pub fn text_edit_is_whitespace_cp(int cp):bool {
    return text_edit_is_whitespace_exact(cp)
}

pub fn text_edit_is_word_cp_approx(int cp):bool {
    return text_edit_is_alphanumeric_cp(cp)
}

// --- exact extended grapheme boundary -------------------------------------

// Exact UAX #29 extended grapheme cluster boundary (font/text_grapheme.x);
// malformed UTF-8 on either side is a boundary.
pub fn text_edit_grapheme_boundary_at(string text, int pos_in):bool {
    var pos = text_edit_fit_boundary(text, pos_in)
    if pos <= 0 || pos >= text.len() { return true }
    var after = text_edit_decode_at(text, pos)
    var before = text_edit_codepoint_before(text, pos)
    if !before.valid || !after.valid { return true }
    return text_grapheme_boundary_in(text, 0, text.len(), pos)
}

pub fn text_edit_next_grapheme(string text, int pos_in):int {
    // Between two ASCII characters only a line break of two holds together.
    if pos_in >= 0 && pos_in + 1 < text.len() {
        var c = text_wrap_byte(text.ref(), pos_in)
        if c < 128 && c != 13 && text_wrap_byte(text.ref(), pos_in + 1) < 128 { return pos_in + 1 }
        // Nor does anything hold a Han character to one after it, or to an ASCII one: these are U+4000 to U+9FFF.
        if c >= 0xe4 && c <= 0xe9 && pos_in + 3 < text.len() && text_wrap_cp3(text.ref(), pos_in) >= 0 {
            var next = text_wrap_byte(text.ref(), pos_in + 3)
            if next < 128 || (next >= 0xe4 && next <= 0xe9) { return pos_in + 3 }
        }
    }
    var pos = text_edit_fit_boundary(text, pos_in)
    if pos >= text.len() { return text.len() }
    var info = text_edit_decode_at(text, pos)
    if info.len <= 0 { return pos + 1 }
    var end = pos + info.len
    for end < text.len() {
        // Bytes that continue no character stay with the letter before them, where no caret stops.
        if !text_edit_is_char_boundary(text, end) {
            end += 1
            continue
        }
        if text_edit_grapheme_boundary_at(text, end) { break }
        var ci = text_edit_decode_at(text, end)
        if ci.len <= 0 { break }
        end += ci.len
    }
    return end
}

pub fn text_edit_prev_grapheme(string text, int pos_in):int {
    var pos = text_edit_fit_boundary(text, pos_in)
    if pos <= 0 { return 0 }
    var last = text_edit_codepoint_before(text, pos)
    if last.len <= 0 { return 0 }
    var start = pos - last.len
    for start > 0 {
        if text_edit_grapheme_boundary_at(text, start) { break }
        var prev = text_edit_codepoint_before(text, start)
        if prev.len <= 0 { break }
        start -= prev.len
    }
    return start
}

pub fn text_edit_is_grapheme_boundary(string text, int pos_in):bool {
    return text_edit_grapheme_boundary_at(text, pos_in)
}

// Word_Break category values from generated tables (unicode-segmentation order).
pub const TEXT_EDIT_WC_ALETTER = 0
pub const TEXT_EDIT_WC_ANY = 1
pub const TEXT_EDIT_WC_CR = 2
pub const TEXT_EDIT_WC_DOUBLE_QUOTE = 3
pub const TEXT_EDIT_WC_EXTEND = 4
pub const TEXT_EDIT_WC_EXTENDNUMLET = 5
pub const TEXT_EDIT_WC_FORMAT = 6
pub const TEXT_EDIT_WC_HEBREW_LETTER = 7
pub const TEXT_EDIT_WC_KATAKANA = 8
pub const TEXT_EDIT_WC_LF = 9
pub const TEXT_EDIT_WC_MIDLETTER = 10
pub const TEXT_EDIT_WC_MIDNUM = 11
pub const TEXT_EDIT_WC_MIDNUMLET = 12
pub const TEXT_EDIT_WC_NEWLINE = 13
pub const TEXT_EDIT_WC_NUMERIC = 14
pub const TEXT_EDIT_WC_RI = 15
pub const TEXT_EDIT_WC_SINGLE_QUOTE = 16
pub const TEXT_EDIT_WC_WSEGSPACE = 17
pub const TEXT_EDIT_WC_ZWJ = 18

fn text_edit_wc_is_ahletter(int c):bool {
    return c == TEXT_EDIT_WC_ALETTER || c == TEXT_EDIT_WC_HEBREW_LETTER
}
fn text_edit_wc_is_ignorable(int c):bool {
    return c == TEXT_EDIT_WC_EXTEND || c == TEXT_EDIT_WC_FORMAT || c == TEXT_EDIT_WC_ZWJ
}
fn text_edit_wc_is_mid_letter(int c):bool {
    return c == TEXT_EDIT_WC_MIDLETTER || c == TEXT_EDIT_WC_MIDNUMLET || c == TEXT_EDIT_WC_SINGLE_QUOTE
}
fn text_edit_wc_is_mid_num(int c):bool {
    return c == TEXT_EDIT_WC_MIDNUM || c == TEXT_EDIT_WC_MIDNUMLET || c == TEXT_EDIT_WC_SINGLE_QUOTE
}

// Exact UAX #29 word boundary at byte pos (rules WB3..WB16 / WB999).
pub fn text_edit_word_boundary_at(string text, int pos_in):bool {
    var pos = text_edit_fit_boundary(text, pos_in)
    if pos <= 0 || pos >= text.len() { return true }
    var right = text_edit_decode_at(text, pos)
    var left = text_edit_codepoint_before(text, pos)
    if !left.valid || !right.valid { return true }
    var lraw = text_edit_word_category(left.cp)
    var rraw = text_edit_word_category(right.cp)
    if lraw == TEXT_EDIT_WC_CR && rraw == TEXT_EDIT_WC_LF { return false }
    if lraw == TEXT_EDIT_WC_NEWLINE || lraw == TEXT_EDIT_WC_CR || lraw == TEXT_EDIT_WC_LF { return true }
    if rraw == TEXT_EDIT_WC_NEWLINE || rraw == TEXT_EDIT_WC_CR || rraw == TEXT_EDIT_WC_LF { return true }
    if lraw == TEXT_EDIT_WC_ZWJ && text_edit_is_extended_pictographic_cp(right.cp) { return false }
    if text_edit_wc_is_ignorable(rraw) { return false }
    if lraw == TEXT_EDIT_WC_WSEGSPACE && rraw == TEXT_EDIT_WC_WSEGSPACE { return false }
    // Last significant (non Extend/Format/ZWJ) category left of the boundary
    // and the significant category before it.
    var p = pos
    var lcat = TEXT_EDIT_WC_ANY
    var lhas = false
    var plcat = TEXT_EDIT_WC_ANY
    var phas = false
    var left_cp = left.cp
    for p > 0 {
        var ci = text_edit_codepoint_before(text, p)
        if ci.len <= 0 { break }
        var c = text_edit_word_category(ci.cp)
        p -= ci.len
        if text_edit_wc_is_ignorable(c) { continue }
        if !lhas {
            lcat = c
            left_cp = ci.cp
            lhas = true
            continue
        }
        plcat = c
        phas = true
        break
    }
    if !lhas { lcat = lraw }
    var rcat = rraw
    var r2cat = TEXT_EDIT_WC_ANY
    var r2has = false
    var p2 = pos + right.len
    for p2 < text.len() {
        var ci2 = text_edit_decode_at(text, p2)
        if ci2.len <= 0 { break }
        var c2 = text_edit_word_category(ci2.cp)
        p2 += ci2.len
        if text_edit_wc_is_ignorable(c2) { continue }
        r2cat = c2
        r2has = true
        break
    }
    // WB5
    if text_edit_wc_is_ahletter(lcat) && text_edit_wc_is_ahletter(rcat) { return false }
    // WB6 / WB7
    if text_edit_wc_is_ahletter(lcat) && text_edit_wc_is_mid_letter(rcat) && r2has && text_edit_wc_is_ahletter(r2cat) { return false }
    if phas && text_edit_wc_is_ahletter(plcat) && text_edit_wc_is_mid_letter(lcat) && text_edit_wc_is_ahletter(rcat) { return false }
    // WB7a / WB7b / WB7c
    if lcat == TEXT_EDIT_WC_HEBREW_LETTER && rcat == TEXT_EDIT_WC_SINGLE_QUOTE { return false }
    if lcat == TEXT_EDIT_WC_HEBREW_LETTER && rcat == TEXT_EDIT_WC_DOUBLE_QUOTE && r2has && r2cat == TEXT_EDIT_WC_HEBREW_LETTER { return false }
    if phas && plcat == TEXT_EDIT_WC_HEBREW_LETTER && lcat == TEXT_EDIT_WC_DOUBLE_QUOTE && rcat == TEXT_EDIT_WC_HEBREW_LETTER { return false }
    // WB8 / WB9 / WB10
    if lcat == TEXT_EDIT_WC_NUMERIC && rcat == TEXT_EDIT_WC_NUMERIC { return false }
    if text_edit_wc_is_ahletter(lcat) && rcat == TEXT_EDIT_WC_NUMERIC { return false }
    if lcat == TEXT_EDIT_WC_NUMERIC && text_edit_wc_is_ahletter(rcat) { return false }
    // WB11 / WB12
    if phas && plcat == TEXT_EDIT_WC_NUMERIC && text_edit_wc_is_mid_num(lcat) && rcat == TEXT_EDIT_WC_NUMERIC { return false }
    if lcat == TEXT_EDIT_WC_NUMERIC && text_edit_wc_is_mid_num(rcat) && r2has && r2cat == TEXT_EDIT_WC_NUMERIC { return false }
    // WB13 / WB13a / WB13b
    if lcat == TEXT_EDIT_WC_KATAKANA && rcat == TEXT_EDIT_WC_KATAKANA { return false }
    if (text_edit_wc_is_ahletter(lcat) || lcat == TEXT_EDIT_WC_NUMERIC || lcat == TEXT_EDIT_WC_KATAKANA || lcat == TEXT_EDIT_WC_EXTENDNUMLET) && rcat == TEXT_EDIT_WC_EXTENDNUMLET { return false }
    if lcat == TEXT_EDIT_WC_EXTENDNUMLET && (text_edit_wc_is_ahletter(rcat) || rcat == TEXT_EDIT_WC_NUMERIC || rcat == TEXT_EDIT_WC_KATAKANA) { return false }
    // WB15 / WB16: RI parity counted over significant RIs before the boundary.
    if lcat == TEXT_EDIT_WC_RI && rcat == TEXT_EDIT_WC_RI {
        var count = 0
        var p3 = pos
        for p3 > 0 {
            var ci3 = text_edit_codepoint_before(text, p3)
            if ci3.len <= 0 { break }
            var c3 = text_edit_word_category(ci3.cp)
            p3 -= ci3.len
            if text_edit_wc_is_ignorable(c3) { continue }
            if c3 != TEXT_EDIT_WC_RI { break }
            count += 1
        }
        if (count % 2) == 1 { return false }
    }
    return true
}

// --- words -----------------------------------------------------------------

pub fn text_edit_word_is_word_approx(string segment):bool {
    var at = 0
    for at < segment.len() {
        var info = text_edit_decode_at(segment, at)
        if info.len <= 0 { break }
        if text_edit_is_word_cp_approx(info.cp) { return true }
        at += info.len
    }
    return false
}

pub fn text_edit_word_is_word_with(string segment, text_edit_cp_predicate_t is_word):bool {
    var at = 0
    for at < segment.len() {
        var info = text_edit_decode_at(segment, at)
        if info.len <= 0 { break }
        if is_word(info.cp) { return true }
        at += info.len
    }
    return false
}

fn text_edit_prev_word_impl(string text, int pos_in, text_edit_cp_predicate_t is_word):int {
    var pos = text_edit_fit_boundary(text, pos_in)
    if pos <= 0 { return 0 }
    var seg_end = pos
    for seg_end > 0 {
        var ci = text_edit_codepoint_before(text, seg_end)
        if ci.len <= 0 { return 0 }
        var seg_start = seg_end - ci.len
        for seg_start > 0 {
            if text_edit_word_boundary_at(text, seg_start) { break }
            var pv = text_edit_codepoint_before(text, seg_start)
            if pv.len <= 0 { seg_start = 0; break }
            seg_start -= pv.len
        }
        var seg = text_edit_slice(text, seg_start, seg_end)
        var has = text_edit_word_is_word_with(seg, is_word)
        seg.deinit()
        if has { return seg_start }
        seg_end = seg_start
    }
    return 0
}

fn text_edit_next_word_impl(string text, int pos_in, text_edit_cp_predicate_t is_word):int {
    var pos = text_edit_fit_boundary(text, pos_in)
    var seg_start = pos
    for seg_start < text.len() {
        var ci = text_edit_decode_at(text, seg_start)
        if ci.len <= 0 { break }
        var seg_end = seg_start + ci.len
        for seg_end < text.len() {
            if text_edit_word_boundary_at(text, seg_end) { break }
            var nx = text_edit_decode_at(text, seg_end)
            if nx.len <= 0 { break }
            seg_end += nx.len
        }
        var seg = text_edit_slice(text, seg_start, seg_end)
        var has = text_edit_word_is_word_with(seg, is_word)
        seg.deinit()
        if has { return seg_end }
        seg_start = seg_end
    }
    return text.len()
}

pub fn text_edit_prev_word(string text, int pos):int {
    return text_edit_prev_word_impl(text, pos, text_edit_is_word_cp_approx as text_edit_cp_predicate_t)
}

pub fn text_edit_next_word(string text, int pos):int {
    return text_edit_next_word_impl(text, pos, text_edit_is_word_cp_approx as text_edit_cp_predicate_t)
}

pub fn text_edit_word_at(string text, int pos_in):text_edit_range_t {
    return text_edit_word_at_with(text, pos_in, text_edit_is_word_cp_approx as text_edit_cp_predicate_t)
}

pub fn text_edit_word_at_with(string text, int pos_in, text_edit_cp_predicate_t is_word):text_edit_range_t {
    var pos = pos_in
    if pos < 0 { pos = 0 }
    if pos > text.len() { pos = text.len() }
    var last = text_edit_range_t{start: 0, end: 0}
    var at = 0
    for at < text.len() {
        var ci = text_edit_decode_at(text, at)
        if ci.len <= 0 { break }
        var end = at + ci.len
        for end < text.len() {
            if text_edit_word_boundary_at(text, end) { break }
            var nx = text_edit_decode_at(text, end)
            if nx.len <= 0 { break }
            end += nx.len
        }
        last = text_edit_range_t{start: at, end: end}
        if pos < end { return last }
        at = end
    }
    return last
}

// --- full Unicode case mapping ---------------------------------------------
// Tables generated from Rust char::to_uppercase/to_lowercase (full mappings,
// including multi-codepoint expansions) plus UnicodeData simple titlecase.
