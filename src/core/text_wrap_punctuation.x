mod core


import cpui.src.font.{punctuation_contextual, punctuation_is_cjk, punctuation_letter_or_digit, punctuation_line_break}

// Port of cpui-render/src/text/punctuation.rs contextual punctuation state:
// quote pairing, neighbour scanning, repeated-mark caching and the neighbour
// choice passed to the font resolver. The font-system lookup itself is behind
// text_wrap_punct_resolve_fn_t (slot/glyph/widen returned by the caller).

pub const TEXT_WRAP_PUNCT_SCAN_LIMIT = 256

pub type text_wrap_glyph_t = struct {
    bool ok
    int slot
    int glyph
    int widen
}

pub type text_wrap_punct_resolve_fn_t = fn(anyptr, int, int, int, bool):text_wrap_glyph_t

pub type text_wrap_neighbour_t = struct {
    bool has_char
    int character
    int distance
    int repeated
}

pub type text_wrap_punctuation_context_t = struct {
    string text
    int repeated_start
    int repeated_end
    text_wrap_glyph_t repeated_glyph
    anyptr resolver_ctx
    text_wrap_punct_resolve_fn_t resolver_fn
}

fn text_wrap_punct_empty_glyph():text_wrap_glyph_t {
    return text_wrap_glyph_t{ok: false, slot: 0, glyph: 0, widen: 0}
}

// punctuation.rs `cjk`: non-ASCII and `is_cjk`.
fn text_wrap_punct_is_cjk(int cp):bool {
    return cp >= 128 && punctuation_is_cjk(cp)
}

// punctuation.rs `letter_or_digit`: ASCII alphanumerics, else L* or Nd.
fn text_wrap_punct_letter_or_digit(int cp):bool {
    return punctuation_letter_or_digit(cp)
}

fn text_wrap_punct_is_line_break(int cp):bool {
    return punctuation_line_break(cp)
}

pub fn text_wrap_punctuation_neighbour_backward(string text, int at, int mark):text_wrap_neighbour_t {
    var p = at
    var distance = 0
    var repeated = 0
    var count = 0
    for count < TEXT_WRAP_PUNCT_SCAN_LIMIT {
        var info = text_edit_codepoint_before(text, p)
        if info.len <= 0 { break }
        p -= info.len
        distance += 1
        var c = info.cp
        if text_wrap_punct_is_line_break(c) {
            return text_wrap_neighbour_t{has_char: false, character: 0, distance: distance, repeated: repeated}
        }
        if !punctuation_contextual(c) && !text_edit_is_whitespace_cp(c) {
            return text_wrap_neighbour_t{has_char: true, character: c, distance: distance, repeated: repeated}
        }
        if c == mark && repeated == distance - 1 { repeated += 1 }
        count += 1
    }
    return text_wrap_neighbour_t{has_char: false, character: 0, distance: distance + 1, repeated: repeated}
}

pub fn text_wrap_punctuation_neighbour_forward(string text, int at, int mark):text_wrap_neighbour_t {
    var p = at
    var distance = 0
    var repeated = 0
    var count = 0
    for count < TEXT_WRAP_PUNCT_SCAN_LIMIT {
        var info = text_edit_decode_at(text, p)
        if info.len <= 0 { break }
        p += info.len
        distance += 1
        var c = info.cp
        if text_wrap_punct_is_line_break(c) {
            return text_wrap_neighbour_t{has_char: false, character: 0, distance: distance, repeated: repeated}
        }
        if !punctuation_contextual(c) && !text_edit_is_whitespace_cp(c) {
            return text_wrap_neighbour_t{has_char: true, character: c, distance: distance, repeated: repeated}
        }
        if c == mark && repeated == distance - 1 { repeated += 1 }
        count += 1
    }
    return text_wrap_neighbour_t{has_char: false, character: 0, distance: distance + 1, repeated: repeated}
}

pub fn text_wrap_punctuation_context_new(string text, anyptr resolver_ctx, text_wrap_punct_resolve_fn_t resolver_fn):text_wrap_punctuation_context_t {
    return text_wrap_punctuation_context_t{text: text, repeated_start: 0, repeated_end: 0, repeated_glyph: text_wrap_punct_empty_glyph(), resolver_ctx: resolver_ctx, resolver_fn: resolver_fn}
}

pub fn text_wrap_punctuation_context_t.reset(*self, string text, anyptr resolver_ctx, text_wrap_punct_resolve_fn_t resolver_fn):void {
    self.text = text
    self.repeated_start = 0
    self.repeated_end = 0
    self.repeated_glyph = text_wrap_punct_empty_glyph()
    self.resolver_ctx = resolver_ctx
    self.resolver_fn = resolver_fn
}

fn text_wrap_punctuation_context_t.apostrophe(self, int at):bool {
    var before = text_edit_codepoint_before(self.text, at)
    if !before.valid { return false }
    var after = text_edit_decode_at(self.text, at + 3)
    if !after.valid { return false }
    return text_wrap_punct_letter_or_digit(before.cp) && text_wrap_punct_letter_or_digit(after.cp)
}

fn text_wrap_punctuation_context_t.mate_forward(self, int from, int c, int mate):int {
    var p = from
    var depth = 0
    var count = 0
    for count < TEXT_WRAP_PUNCT_SCAN_LIMIT && p < self.text.len() {
        var info = text_edit_decode_at(self.text, p)
        if info.len <= 0 { break }
        var near = info.cp
        if text_wrap_punct_is_line_break(near) { break }
        if near == 0x2019 && (near == c || near == mate) && self.apostrophe(p) {
            p += info.len
            count += 1
            continue
        }
        if near == c {
            depth += 1
        } else if near == mate {
            if depth == 0 { return p }
            depth -= 1
        }
        p += info.len
        count += 1
    }
    return -1
}

fn text_wrap_punctuation_context_t.mate_backward(self, int before, int c, int mate):int {
    var p = before
    var depth = 0
    var count = 0
    for count < TEXT_WRAP_PUNCT_SCAN_LIMIT && p > 0 {
        var info = text_edit_codepoint_before(self.text, p)
        if info.len <= 0 { break }
        var pos = p - info.len
        var near = info.cp
        if text_wrap_punct_is_line_break(near) { break }
        if near == 0x2019 && (near == c || near == mate) && self.apostrophe(pos) {
            p = pos
            count += 1
            continue
        }
        if near == c {
            depth += 1
        } else if near == mate {
            if depth == 0 { return pos }
            depth -= 1
        }
        p = pos
        count += 1
    }
    return -1
}

fn text_wrap_punctuation_context_t.resolve_near(self, int near, int mark, int other, bool has_other):text_wrap_glyph_t {
    return self.resolver_fn(self.resolver_ctx, near, mark, other, has_other)
}

// The first CJK character inside a quote pair whose font has both quotes, as
// `select = |near| from_font(near, c, Some(other))` finds it.
fn text_wrap_punctuation_context_t.first_cjk_in(*self, int start, int end, int mark, int other):text_wrap_glyph_t {
    var p = start
    for p < end {
        var info = text_edit_decode_at(self.text, p)
        if info.len <= 0 { break }
        if text_wrap_punct_is_cjk(info.cp) {
            var g = self.resolve_near(info.cp, mark, other, true)
            if g.ok { return g }
        }
        p += info.len
    }
    return text_wrap_punct_empty_glyph()
}

pub fn text_wrap_punctuation_context_t.glyph(*self, int at, int c):text_wrap_glyph_t {
    if self.repeated_start <= at && at < self.repeated_end {
        return self.repeated_glyph
    }
    var c_len = text_edit_utf8_len(c)
    if c_len <= 0 { c_len = 1 }
    var end = at + c_len
    var other = 0
    var is_quote = false
    var opening = false
    if c == 0x2018 {
        other = 0x2019
        is_quote = true
        opening = true
    } else if c == 0x201c {
        other = 0x201d
        is_quote = true
        opening = true
    } else if c == 0x2019 {
        if !self.apostrophe(at) {
            other = 0x2018
            is_quote = true
            opening = false
        }
    } else if c == 0x201d {
        other = 0x201c
        is_quote = true
        opening = false
    }
    if is_quote {
        var mate = -1
        if opening {
            mate = self.mate_forward(end, c, other)
        } else {
            mate = self.mate_backward(at, c, other)
        }
        if mate >= 0 {
            var left = at
            var inside_start = end
            var inside_end = mate
            var right_end = mate + text_edit_utf8_len(other)
            if !opening {
                left = mate
                inside_start = mate + text_edit_utf8_len(other)
                inside_end = at
                right_end = end
            }
            var nb = text_wrap_punctuation_neighbour_backward(self.text, left, c)
            var na = text_wrap_punctuation_neighbour_forward(self.text, right_end, c)
            if !nb.has_char && !na.has_char {
                return self.first_cjk_in(inside_start, inside_end, c, other)
            }
            if nb.has_char && text_wrap_punct_is_cjk(nb.character) {
                var g = self.resolve_near(nb.character, c, other, true)
                if g.ok { return g }
            }
            if na.has_char && text_wrap_punct_is_cjk(na.character) {
                var g = self.resolve_near(na.character, c, other, true)
                if g.ok { return g }
            }
            return text_wrap_punct_empty_glyph()
        }
        var mb = text_wrap_punctuation_neighbour_backward(self.text, at, c)
        var ma = text_wrap_punctuation_neighbour_forward(self.text, end, c)
        var has_near = false
        var near = 0
        if opening {
            if mb.has_char { has_near = true; near = mb.character } else if ma.has_char { has_near = true; near = ma.character }
        } else {
            if ma.has_char { has_near = true; near = ma.character } else if mb.has_char { has_near = true; near = mb.character }
        }
        if has_near && text_wrap_punct_is_cjk(near) {
            return self.resolve_near(near, c, 0, false)
        }
        return text_wrap_punct_empty_glyph()
    }
    var before = text_wrap_punctuation_neighbour_backward(self.text, at, c)
    var after = text_wrap_punctuation_neighbour_forward(self.text, end, c)
    var repeated = (c == 0x2013 || c == 0x2014 || c == 0x2015 || c == 0x2025 || c == 0x2026) && (before.repeated > 0 || after.repeated > 0)
    var any_cjk = repeated || c == 0xb7 || c == 0x2027
    var latin_neighbour = false
    if before.has_char && !text_wrap_punct_is_cjk(before.character) { latin_neighbour = true }
    if after.has_char && !text_wrap_punct_is_cjk(after.character) { latin_neighbour = true }
    var glyph = text_wrap_punct_empty_glyph()
    if any_cjk || !latin_neighbour {
        // find_map: the after neighbour is tried when the before one's font lacks the mark.
        if before.has_char && text_wrap_punct_is_cjk(before.character) {
            glyph = self.resolve_near(before.character, c, 0, false)
        }
        if !glyph.ok && after.has_char && text_wrap_punct_is_cjk(after.character) {
            glyph = self.resolve_near(after.character, c, 0, false)
        }
    }
    if after.distance <= TEXT_WRAP_PUNCT_SCAN_LIMIT && after.repeated > 0 {
        var remaining = TEXT_WRAP_PUNCT_SCAN_LIMIT - before.distance
        if remaining < 0 { remaining = 0 }
        var extra = after.repeated
        if extra > remaining { extra = remaining }
        self.repeated_start = at
        self.repeated_end = end + extra * c_len
        self.repeated_glyph = glyph
    }
    return glyph
}
