mod core

import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{TEXT_DIRECTION_LTR, text_direction_of, text_view}
import cpui.src.render

// Port of crates/cpui/src/wrap.rs: Measure adaptation, truncate, measure
// (single-line/shrink width), break_lines, clamp_lines, editable wrapping and
// Paragraphs direction cache. The Rust closure-based Measure becomes a struct
// with a context pointer and function-pointer callbacks; line callbacks become
// a vec<text_wrap_range_t> result. LabelMeasure (font system) stays with the
// font-system caller.

pub const TEXT_WRAP_MEASURE_CUSTOM = 0
pub const TEXT_WRAP_MEASURE_UNIFORM = 1

pub type text_wrap_width_fn_t = fn(anyptr,string,int,int):f32
pub type text_wrap_glued_fn_t = fn(anyptr,int):bool
pub type text_wrap_whole_fn_t = fn(anyptr):bool

pub type text_wrap_measure_t = struct {
    int kind
    anyptr context
    text_wrap_width_fn_t width_fn
    text_wrap_glued_fn_t glued_fn
    text_wrap_whole_fn_t whole_fn
    f32 unit
    // Names what width_fn gives for a text by itself, wherever it stands: two measures of the same key give the same
    // widths. The widths of the units of a paragraph are then kept with its breaks. 0: they are measured each time.
    u64 key
    // The widths are those of a text at its place in this paragraph only, so they are not those of the same word
    // elsewhere.
    bool placed
}

pub type text_wrap_extent_t = struct {
    f32 widest_line
    f32 min_width
}

pub type text_wrap_clamp_result_t = struct {
    bool clamped
    vec<text_wrap_range_t> lines
}

pub type text_wrap_paragraphs_t = struct {
    string text
    bool has_cache
    int cache_start
    int cache_end
    int cache_dir
}

fn text_wrap_unused_width(anyptr context, string text, int start, int end):f32 { return 0.0 as f32 }
fn text_wrap_no_glued(anyptr context, int at):bool { return false }
fn text_wrap_no_whole(anyptr context):bool { return false }

// text_wrap_measure_custom, its widths named by `key` (text_wrap_measure_t.key).
pub fn text_wrap_measure_keyed(anyptr context, text_wrap_width_fn_t width_fn, u64 key):text_wrap_measure_t {
    var out = text_wrap_measure_custom(context, width_fn)
    out.key = key
    return out
}

pub fn text_wrap_measure_uniform(f32 unit):text_wrap_measure_t {
    return text_wrap_measure_t{kind: TEXT_WRAP_MEASURE_UNIFORM, context: 0 as anyptr, width_fn: text_wrap_unused_width as text_wrap_width_fn_t, glued_fn: text_wrap_no_glued as text_wrap_glued_fn_t, whole_fn: text_wrap_no_whole as text_wrap_whole_fn_t, unit: unit, key: 0}
}

pub fn text_wrap_measure_custom(anyptr context, text_wrap_width_fn_t width_fn):text_wrap_measure_t {
    return text_wrap_measure_t{kind: TEXT_WRAP_MEASURE_CUSTOM, context: context, width_fn: width_fn, glued_fn: text_wrap_no_glued as text_wrap_glued_fn_t, whole_fn: text_wrap_no_whole as text_wrap_whole_fn_t, unit: 0.0, key: 0}
}

pub fn text_wrap_measure_custom_full(anyptr context, text_wrap_width_fn_t width_fn, text_wrap_glued_fn_t glued_fn, text_wrap_whole_fn_t whole_fn):text_wrap_measure_t {
    return text_wrap_measure_t{kind: TEXT_WRAP_MEASURE_CUSTOM, context: context, width_fn: width_fn, glued_fn: glued_fn, whole_fn: whole_fn, unit: 0.0, key: 0}
}

pub fn text_wrap_measure_with_glued(text_wrap_measure_t m, text_wrap_glued_fn_t glued_fn):text_wrap_measure_t {
    var out = m
    out.glued_fn = glued_fn
    out.key = 0
    return out
}

pub fn text_wrap_measure_with_whole_line(text_wrap_measure_t m, text_wrap_whole_fn_t whole_fn):text_wrap_measure_t {
    var out = m
    out.whole_fn = whole_fn
    out.key = 0
    return out
}

fn text_wrap_count_cps(string text, int start, int end):int {
    var count = 0
    var at = text_edit_fit_boundary(text, start)
    for at < end {
        var info = text_edit_decode_at(text, at)
        if info.len <= 0 { break }
        at += info.len
        count += 1
    }
    return count
}

pub fn text_wrap_measure_width(text_wrap_measure_t m, string text, int start, int end):f32 {
    if end <= start { return 0.0 as f32 }
    if m.kind == TEXT_WRAP_MEASURE_UNIFORM {
        var count = text_wrap_count_cps(text, start, end)
        return (count as f32) * m.unit
    }
    return m.width_fn(m.context, text, start, end)
}

pub fn text_wrap_measure_is_glued(text_wrap_measure_t m, int at):bool {
    return m.glued_fn(m.context, at)
}

pub fn text_wrap_measure_whole_line(text_wrap_measure_t m):bool {
    return m.whole_fn(m.context)
}

// --- whitespace and range helpers ------------------------------------------

// End offset of text[start..end) without trailing spaces/tabs.
pub fn text_wrap_trim_end(string text, int start, int end_in):int {
    var end = end_in
    if end > text.len() { end = text.len() }
    if end < start { return start }
    for end > start {
        var b = text[end - 1]
        if b != 32 && b != 9 { break }
        end -= 1
    }
    return end
}

// Start offset after leading spaces/tabs.
pub fn text_wrap_trim_start(string text, int start_in, int end):int {
    var start = start_in
    for start < end && start < text.len() {
        var b = text[start]
        if b != 32 && b != 9 { break }
        start += 1
    }
    return start
}

fn text_wrap_range_contains_tab(string text, int start, int end):bool {
    var i = start
    for i < end && i < text.len() {
        if text[i] == 9 { return true }
        i += 1
    }
    return false
}

fn text_wrap_measure_finite(f32 x):bool {
    return (x * 0.0) == 0.0
}

fn text_wrap_grapheme_visible(string text, int start, int end):bool {
    var at = start
    for at < end {
        var info = text_edit_decode_at(text, at)
        if info.len <= 0 { return true }
        if info.valid && !text_edit_is_whitespace_cp(info.cp) { return true }
        if !info.valid { return true }
        at += info.len
    }
    return false
}

fn text_wrap_only_whitespace(string text, int start, int end):bool {
    var at = text_edit_fit_boundary(text, start)
    for at < end && at < text.len() {
        var info = text_edit_decode_at(text, at)
        if info.len <= 0 { return false }
        if !info.valid { return false }
        if !text_edit_is_whitespace_cp(info.cp) { return false }
        at += info.len
    }
    return true
}

// How much wider (usually negative) joining ranges a and b is than measuring
// them apart, when both sides are squeezable punctuation.
fn text_wrap_byte(anyptr data, int at):int {
    return *((data as int + at) as anyptr as ptr<u8>) as int
}

// Whether one of the eight bytes at `at` is a line feed.
fn text_wrap_feed_near(anyptr data, int at):bool {
    var x = *((data as int + at) as anyptr as ptr<u64>) ^ 0x0a0a0a0a0a0a0a0a
    return ((x - 0x0101010101010101) & ~x & (0x8080808080808080 as u64)) != 0
}

// Where the first line feed at or after `at` is, or `len`.
fn text_wrap_line_end(anyptr data, int at, int len):int {
    var i = at
    for i + 8 <= len && !text_wrap_feed_near(data, i) {
        i += 8
    }
    for i < len && text_wrap_byte(data, i) != 10 {
        i += 1
    }
    return i
}

// Where the line that byte `at` is in starts: after the last line feed before it, or at 0.
fn text_wrap_line_start(anyptr data, int at):int {
    var i = at
    for i >= 8 && !text_wrap_feed_near(data, i - 8) {
        i -= 8
    }
    for i > 0 && text_wrap_byte(data, i - 1) != 10 {
        i -= 1
    }
    return i
}

// The code point of the three-byte UTF-8 sequence at `at`, or -1 when the bytes there are not one.
fn text_wrap_cp3(anyptr data, int at):int {
    var b0 = text_wrap_byte(data, at)
    if (b0 & 240) != 224 { return -1 }
    var b1 = text_wrap_byte(data, at + 1)
    var b2 = text_wrap_byte(data, at + 2)
    if (b1 & 192) != 128 || (b2 & 192) != 128 { return -1 }
    return ((b0 & 15) << 12) | ((b1 & 63) << 6) | (b2 & 63)
}

fn text_wrap_joint(string text, int a_start, int a_end, int b_start, int b_end, text_wrap_measure_t m):f32 {
    // wrap::joint: the last character of a and the first of b, when both are squeezable
    // punctuation. Every such character (render.squeeze_candidate) is three bytes long in UTF-8,
    // so only a three-byte sequence ending a and one starting b can be them.
    if a_end - a_start < 3 || b_end - b_start < 3 { return 0.0 }
    var data = text.ref()
    var p = text_wrap_cp3(data, a_end - 3)
    if p < 0 || !render.squeeze_candidate(p) { return 0.0 }
    var n = text_wrap_cp3(data, b_start)
    if n < 0 || !render.squeeze_candidate(n) { return 0.0 }
    var from = a_end - 3
    var to = b_start + 3
    var whole = text_wrap_measure_width(m, text, from, to)
    var left = text_wrap_measure_width(m, text, from, a_end)
    var right = text_wrap_measure_width(m, text, b_start, to)
    return whole - left - right
}

// What is known of the paragraph at start_in..end_in of the text, borrowed from it: it holds until the next call.
fn text_wrap_paragraph(string text, int start_in, int end_in, u64 key):ptr<text_wrap_memo_t> {
    var start = start_in
    var end = end_in
    if start < 0 { start = 0 }
    if end > text.len() { end = text.len() }
    if end < start { end = start }
    var header = vec_t{}
    var para = text_view(&header, (text.ref() as int + start) as anyptr, end - start)
    return text_wrap_memo(para, key)
}

// --- marks that may not start a line ---------------------------------------

// wrap::no_break_before: characters that may not begin a line: closing brackets and quotes, the
// punctuation that follows what it closes, small kana and marks that sit on the character before
// them.
fn text_wrap_no_break_before(int c):bool {
    if c == 0x29 || c == 0x5d || c == 0x7d || c == 0xbb || c == 0x203a || c == 0x2019 || c == 0x201d { return true }
    // 、。々
    if (c >= 0x3001 && c <= 0x3002) || c == 0x3005 { return true }
    // 〉》」』】〕〗〙〛
    if c == 0x3009 || c == 0x300b || c == 0x300d || c == 0x300f || c == 0x3011 { return true }
    if c == 0x3015 || c == 0x3017 || c == 0x3019 || c == 0x301b { return true }
    // 〜〞〟
    if c == 0x301c || (c >= 0x301e && c <= 0x301f) { return true }
    // ぁぃぅぇぉっゃゅょゎゕゖ゛゜ゝゞ
    if c == 0x3041 || c == 0x3043 || c == 0x3045 || c == 0x3047 || c == 0x3049 { return true }
    if c == 0x3063 || c == 0x3083 || c == 0x3085 || c == 0x3087 || c == 0x308e { return true }
    if (c >= 0x3095 && c <= 0x3096) || (c >= 0x309b && c <= 0x309e) { return true }
    // ァィゥェォッャュョヮヵヶ・ーヽヾ
    if c == 0x30a1 || c == 0x30a3 || c == 0x30a5 || c == 0x30a7 || c == 0x30a9 { return true }
    if c == 0x30c3 || c == 0x30e3 || c == 0x30e5 || c == 0x30e7 || c == 0x30ee { return true }
    if (c >= 0x30f5 && c <= 0x30f6) || (c >= 0x30fb && c <= 0x30fc) || (c >= 0x30fd && c <= 0x30fe) { return true }
    // ！），．：；？］｝
    if c == 0xff01 || c == 0xff09 || (c >= 0xff0c && c <= 0xff0e) { return true }
    if (c >= 0xff1a && c <= 0xff1b) || c == 0xff1f || c == 0xff3d || c == 0xff5d { return true }
    // ｡｣､･
    if c == 0xff61 || (c >= 0xff63 && c <= 0xff65) { return true }
    return false
}

// wrap::first_ink: the end of the first grapheme of text[start..end) that shows ink, or -1.
fn text_wrap_first_ink(string text, int start, int end):int {
    var at = start
    for at < end {
        var nxt = text_edit_next_grapheme(text, at)
        if nxt > end || nxt <= at { nxt = end }
        if text_wrap_grapheme_visible(text, at, nxt) { return nxt }
        at = nxt
    }
    return -1
}

// wrap::break_before_marks: moves a break at `at` back over the marks that may not start a line,
// so that each stays with the character it closes. It moves no further back than `least`, the end
// of the line's first visible grapheme, which a line keeps.
fn text_wrap_break_before_marks(string text, int least, int at):int {
    var cut = at
    for cut > least && cut < text.len() {
        var info = text_edit_decode_at(text, cut)
        if info.len <= 0 || !info.valid || !text_wrap_no_break_before(info.cp) { break }
        var prev = text_edit_prev_grapheme(text, cut)
        if prev < least || prev >= cut { break }
        cut = prev
    }
    return cut
}

// --- fit/truncate ----------------------------------------------------------

fn text_wrap_snap_grapheme(string text, int range_start, int at_in):int {
    var at = text_edit_fit_boundary(text, at_in)
    if at <= range_start { return range_start }
    var scan = range_start
    for scan < at {
        var nxt = text_edit_next_grapheme(text, scan)
        if nxt <= scan { nxt = scan + 1 }
        if nxt > at { return scan }
        if nxt == at { return at }
        scan = nxt
    }
    return at
}

// Finds a measured prefix ending at a grapheme boundary.
pub fn text_wrap_fit_graphemes(string text, int range_start, int range_end, f32 width, text_wrap_measure_t m):int {
    var limit = range_end - range_start
    if limit <= 0 { return range_start }
    var lo = 0
    var hi = 1
    if hi > limit { hi = limit }
    for lo < hi {
        var e = text_wrap_snap_grapheme(text, range_start, range_start + hi)
        var te = text_wrap_trim_end(text, range_start, e)
        if text_wrap_measure_width(m, text, range_start, te) <= width {
            lo = hi
            hi = hi * 2
            if hi > limit { hi = limit }
        } else {
            break
        }
    }
    for hi - lo > 1 {
        var mid = lo + (hi - lo) / 2
        var e = text_wrap_snap_grapheme(text, range_start, range_start + mid)
        var te = text_wrap_trim_end(text, range_start, e)
        if text_wrap_measure_width(m, text, range_start, te) <= width {
            lo = mid
        } else {
            hi = mid
        }
    }
    return text_wrap_snap_grapheme(text, range_start, range_start + lo)
}

// End of the bytes of text[start..end) kept when truncating to width, without
// trailing spaces.
pub fn text_wrap_truncate(string text, int range_start, int range_end, f32 width, text_wrap_measure_t m):int {
    if text_wrap_measure_whole_line(m) {
        var end = text_wrap_fit_graphemes(text, range_start, range_end, width, m)
        return text_wrap_trim_end(text, range_start, end)
    }
    f32 used = 0.0
    var end = range_start
    var has_prev = false
    var prev_start = 0
    var prev_end = 0
    var tabbed = text_wrap_range_contains_tab(text, range_start, range_end)
    var at = range_start
    for at < range_end {
        var nxt = text_edit_next_grapheme(text, at)
        if nxt > range_end || nxt <= at { nxt = range_end }
        if tabbed {
            used = text_wrap_measure_width(m, text, range_start, nxt)
        } else {
            f32 seam = 0.0
            if has_prev { seam = text_wrap_joint(text, prev_start, prev_end, at, nxt, m) }
            f32 own = 0.0
            if m.key != 0 && !m.placed && nxt - at <= TEXT_WRAP_KNOWN_BYTES { own = text_wrap_known(text, at, nxt - at, m).alone } else { own = text_wrap_measure_width(m, text, at, nxt) }
            used = used + own + seam
        }
        if used > width { break }
        end = nxt
        has_prev = true
        prev_start = at
        prev_end = nxt
        at = nxt
    }
    return text_wrap_trim_end(text, range_start, end)
}

// --- measure ---------------------------------------------------------------

// Single-line width (widest paragraph) and minimum width (widest unbreakable
// unit, including leading indent): the numbers a shrinkable text lays out with.
pub fn text_wrap_measure_extent(string text, text_wrap_measure_t m):text_wrap_extent_t {
    var out = text_wrap_extent_t{}
    var whole = text_wrap_measure_whole_line(m)
    var data = text.ref()
    var len = text.len()
    var base = 0
    for base <= len {
        var pend = text_wrap_line_end(data, base, len)
        var line = 0.0 as f32
        if m.key != 0 { line = text_wrap_known_extent(text, base, pend, m, &out) } else { line = text_wrap_asked_extent(text, base, pend, whole, m, &out) }
        if whole || text_wrap_range_contains_tab(text, base, pend) {
            line = text_wrap_measure_width(m, text, base, pend)
        }
        if line > out.widest_line { out.widest_line = line }
        if pend >= len { break }
        base = pend + 1
    }
    return out
}

// The width of the paragraph base..pend in one line, and in `out` that of its widest unit: from the widths kept.
fn text_wrap_known_extent(string text, int base, int pend, text_wrap_measure_t m, ptr<text_wrap_extent_t> out):f32 {
    var memo = text_wrap_paragraph(text, base, pend, m.key)
    var units = memo.breaks.len() - 1
    text_wrap_memo_measure(memo, units, text, base, m)
    f32 line = 0.0
    f32 indent = 0.0
    var has_indent = true
    var i = 0
    for i < units {
        var known = text_wrap_width_at(memo, i)
        line = line + known.seam
        if has_indent && known.alone == 0.0 {
            indent = indent + known.full
        } else {
            var visible = known.alone
            if has_indent { visible = indent + visible }
            if visible > out.min_width { out.min_width = visible }
            has_indent = false
        }
        line = line + known.full
        i += 1
    }
    return line
}

// The same for a measure that is asked of every unit.
fn text_wrap_asked_extent(string text, int base, int pend, bool whole, text_wrap_measure_t m, ptr<text_wrap_extent_t> out):f32 {
    var memo = text_wrap_paragraph(text, base, pend, m.key)
    var units = memo.breaks.len() - 1
    f32 line = 0.0
    f32 indent = 0.0
    var has_indent = true
    var has_prev = false
    var prev_start = 0
    var prev_end = 0
    var i = 0
    for i < units {
        var unit = text_wrap_range_t{start: base + memo.breaks[i], end: base + memo.breaks[i + 1]}
        i += 1
        for i < units && text_wrap_measure_is_glued(m, base + memo.breaks[i]) {
            unit.end = base + memo.breaks[i + 1]
            i += 1
        }
        if !whole && has_prev {
            line = line + text_wrap_joint(text, prev_start, prev_end, unit.start, unit.end, m)
        }
        var trimmed_end = text_wrap_trim_end(text, unit.start, unit.end)
        var full = text_wrap_measure_width(m, text, unit.start, unit.end)
        f32 visible = full
        if trimmed_end != unit.end { visible = text_wrap_measure_width(m, text, unit.start, trimmed_end) }
        if has_indent && visible == 0.0 {
            indent = indent + full
        } else if has_indent {
            f32 first = indent + visible
            if whole && indent > 0.0 {
                first = text_wrap_measure_width(m, text, base, trimmed_end)
            }
            if first > out.min_width { out.min_width = first }
            has_indent = false
        } else if visible > out.min_width {
            out.min_width = visible
        }
        line = line + full
        has_prev = true
        prev_start = unit.start
        prev_end = unit.end
    }
    return line
}

pub fn text_wrap_shrink_width(string text, text_wrap_measure_t m):f32 {
    var e = text_wrap_measure_extent(text, m)
    return e.min_width
}

// --- wrapping --------------------------------------------------------------

// wrap::wrap_tracked: wraps one tracked paragraph by measuring candidates as they will be drawn;
// `trim` and `max` are what the emit of wrap_lines applies. Returns whether `max` lines are out.
pub fn text_wrap_wrap_tracked(ptr<vec<text_wrap_range_t>> out, string text, int range_start, int range_end, f32 width, text_wrap_measure_t m, bool trim, int max):bool {
    var whole_end = text_wrap_trim_end(text, range_start, range_end)
    if text_wrap_measure_width(m, text, range_start, whole_end) <= width {
        var emit_end = range_end
        if trim { emit_end = whole_end }
        (*out).push(text_wrap_range_t{start: range_start, end: emit_end})
        return (*out).len() >= max
    }
    var memo = text_wrap_paragraph(text, range_start, range_end, m.key)
    // The units, of which the ends are read (wrap_tracked's `ends`).
    var ends = text_wrap_units_take()
    var ui = 1
    for ui < memo.breaks.len() {
        ends.push(text_wrap_range_t{start: range_start + memo.breaks[ui - 1], end: range_start + memo.breaks[ui]})
        ui += 1
    }
    var start = range_start
    var next_idx = 0
    for start < range_end {
        for next_idx < ends.len() && ends[next_idx].end <= start {
            next_idx += 1
        }
        var blanks = next_idx
        for blanks < ends.len() && text_wrap_trim_end(text, start, ends[blanks].end) <= start {
            blanks += 1
        }
        var avail = ends.len() - blanks
        var next_end = range_end
        if avail <= 0 {
            next_end = range_end
        } else {
            var lo = 0
            var hi = 1
            if hi > avail { hi = avail }
            for lo < hi {
                var cand_end = ends[blanks + hi - 1].end
                var te = text_wrap_trim_end(text, start, cand_end)
                if text_wrap_measure_width(m, text, start, te) <= width {
                    lo = hi
                    hi = hi * 2
                    if hi > avail { hi = avail }
                } else {
                    break
                }
            }
            for hi - lo > 1 {
                var mid = lo + (hi - lo) / 2
                var cand_end = ends[blanks + mid - 1].end
                var te = text_wrap_trim_end(text, start, cand_end)
                if text_wrap_measure_width(m, text, start, te) <= width {
                    lo = mid
                } else {
                    hi = mid
                }
            }
            if lo > 0 {
                next_end = ends[blanks + lo - 1].end
            } else {
                var first = ends[blanks].end
                var fit = text_wrap_fit_graphemes(text, start, first, width, m)
                var vis_start = text_wrap_trim_start(text, start, first)
                var ink_end = text_edit_next_grapheme(text, vis_start)
                if ink_end > first || ink_end < vis_start { ink_end = first }
                var keep = fit
                if ink_end > keep { keep = ink_end }
                var k = keep
                if k < start { k = start }
                if k > first { k = first }
                for k < first && (text[k] == 32 || text[k] == 9) {
                    k += 1
                }
                // A mark that may not start a row moves the row's end back with what it closes.
                next_end = text_wrap_break_before_marks(text, ink_end, k)
                if next_end <= start { next_end = first }
                if next_end <= start { next_end = range_end }
            }
        }
        var emit_end = next_end
        if trim { emit_end = text_wrap_trim_end(text, start, next_end) }
        (*out).push(text_wrap_range_t{start: start, end: emit_end})
        if (*out).len() >= max {
            text_wrap_units_give(ends)
            return true
        }
        start = next_end
    }
    text_wrap_units_give(ends)
    return false
}

fn text_wrap_wrap_lines(string text, f32 width, text_wrap_measure_t m, bool trim, int max):vec<text_wrap_range_t> {
    var out = vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{}, 0)
    text_wrap_wrap_lines_into(&out, text, width, m, trim, max)
    return out
}

// wrap.rs wrap_lines: the lines appended to `out` (Rust passes each to a closure).
fn text_wrap_wrap_lines_into(ptr<vec<text_wrap_range_t>> out_p, string text, f32 width, text_wrap_measure_t m, bool trim, int max):void {
    var out = out_p
    if max <= 0 { return }
    var whole = text_wrap_measure_whole_line(m)
    var base = 0
    for base <= text.len() {
        var pend = text_wrap_line_end(text.ref(), base, text.len())
        if whole {
            if text_wrap_wrap_tracked(out, text, base, pend, width, m, trim, max) { return }
            if pend >= text.len() { break }
            base = pend + 1
            continue
        }
        var start = base
        f32 used = 0.0
        bool ink = false
        bool has_prev = false
        var prev_start = 0
        var prev_end = 0
        var tabbed = text_wrap_measure_finite(width) && text_wrap_range_contains_tab(text, base, pend)
        var anchor = base
        f32 anchored = 0.0
        var memo = text_wrap_paragraph(text, base, pend, m.key)
        var units = memo.breaks.len() - 1
        var i = 0
        // The lines it was broken into the last time at this width stay, but for the last one, and those after an edit.
        var keeps = m.key != 0 && !tabbed
        if keeps {
            if memo.width != width { text_wrap_keep(&memo.rows, 0) }
            memo.width = width
            text_wrap_rows_keep(&memo.rows, units)
            var r = 1
            for r < memo.rows.len() {
                var next = base + (memo.rows[r].start as int)
                var row_end = next
                if trim { row_end = text_wrap_trim_end(text, start, next) }
                (*out).push(text_wrap_range_t{start: start, end: row_end})
                if (*out).len() >= max { return }
                start = next
                i = memo.rows[r].unit as int
                r += 1
            }
            if memo.rows.len() == 0 { memo.rows.push(text_wrap_row_t{}) }
        }
        for i < units {
            var unit = text_wrap_range_t{start: base + memo.breaks[i], end: base + memo.breaks[i + 1]}
            var first_unit = i
            i += 1
            for m.key == 0 && i < units && text_wrap_measure_is_glued(m, base + memo.breaks[i]) {
                unit.end = base + memo.breaks[i + 1]
                i += 1
            }
            var trimmed_end = text_wrap_trim_end(text, unit.start, unit.end)
            var trimmed_empty = trimmed_end <= unit.start
            f32 alone = 0.0
            var known = text_wrap_unit_width_t{}
            if m.key != 0 {
                known = text_wrap_memo_width(memo, first_unit, text, base, m)
                alone = known.alone
            } else {
                alone = text_wrap_measure_width(m, text, unit.start, trimmed_end)
            }
            f32 visible = alone
            f32 seam = 0.0
            if m.key != 0 {
                if has_prev { seam = known.seam }
            } else if has_prev {
                seam = text_wrap_joint(text, prev_start, prev_end, unit.start, unit.end, m)
            }
            has_prev = true
            prev_start = unit.start
            prev_end = unit.end
            if tabbed && !trimmed_empty {
                var endw = anchored + text_wrap_measure_width(m, text, anchor, trimmed_end)
                visible = endw - used
                seam = 0.0
            }
            if ink && !trimmed_empty && used + seam + visible > width {
                var emit_end = unit.start
                if trim { emit_end = text_wrap_trim_end(text, start, unit.start) }
                (*out).push(text_wrap_range_t{start: start, end: emit_end})
                if (*out).len() >= max { return }
                start = unit.start
                if keeps { memo.rows.push(text_wrap_row_t{start: (start - base) as i32, unit: first_unit as i32}) }
                used = 0.0
                ink = false
                seam = 0.0
                visible = alone
                anchor = start
                anchored = 0.0
            }
            if !ink && visible > 0.0 && used + visible > width {
                var at = unit.start
                for at < unit.end {
                    var nxt = text_edit_next_grapheme(text, at)
                    if nxt > unit.end || nxt <= at { nxt = unit.end }
                    var w = text_wrap_measure_width(m, text, at, nxt)
                    var gvis = text_wrap_grapheme_visible(text, at, nxt)
                    if ink && gvis && used + w > width {
                        // A mark that may not start a line moves the break back with what it
                        // closes, and comes down to the next line with it.
                        var least = text_wrap_first_ink(text, start, at)
                        if least < 0 { least = at }
                        var cut = text_wrap_break_before_marks(text, least, at)
                        var ee = cut
                        if trim { ee = text_wrap_trim_end(text, start, cut) }
                        (*out).push(text_wrap_range_t{start: start, end: ee})
                        if (*out).len() >= max { return }
                        start = cut
                        if keeps { memo.rows.push(text_wrap_row_t{start: (start - base) as i32, unit: -1}) }
                        used = text_wrap_measure_width(m, text, cut, at)
                        ink = text_wrap_first_ink(text, cut, at) >= 0
                    }
                    used = used + w
                    if gvis { ink = true }
                    at = nxt
                }
                anchor = start
                anchored = 0.0
                continue
            }
            f32 full = 0.0
            if tabbed {
                full = anchored + text_wrap_measure_width(m, text, anchor, unit.end) - used
            } else if trimmed_end == unit.end {
                full = visible
            } else if m.key != 0 {
                full = known.full
            } else {
                full = text_wrap_measure_width(m, text, unit.start, unit.end)
            }
            used = used + full + seam
            if visible > 0.0 { ink = true }
            if tabbed && unit.end > 0 && text[unit.end - 1] == 9 {
                anchor = unit.end
                anchored = used
            }
        }
        var pe = pend
        if trim { pe = text_wrap_trim_end(text, start, pend) }
        (*out).push(text_wrap_range_t{start: start, end: pe})
        if (*out).len() >= max { return }
        if pend >= text.len() { break }
        base = pend + 1
    }
    return
}

pub fn text_wrap_break_lines(string text, f32 width, text_wrap_measure_t m):vec<text_wrap_range_t> {
    return text_wrap_wrap_lines(text, width, m, true, 2147483647)
}

// break_lines with the lines appended to an empty `out`, which a caller keeps between frames.
pub fn text_wrap_break_lines_into(ptr<vec<text_wrap_range_t>> out, string text, f32 width, text_wrap_measure_t m):void {
    text_wrap_wrap_lines_into(out, text, width, m, true, 2147483647)
}

pub fn text_wrap_break_editable_lines(string text, f32 width, text_wrap_measure_t m):vec<text_wrap_range_t> {
    return text_wrap_wrap_lines(text, width, m, false, 2147483647)
}

pub fn text_wrap_clamp_lines(string text, f32 width, int max, f32 room, text_wrap_measure_t m):text_wrap_clamp_result_t {
    var lines = vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{}, 0)
    var clamped = text_wrap_clamp_lines_into(&lines, text, width, max, room, m)
    return text_wrap_clamp_result_t{clamped: clamped, lines: lines}
}

// clamp_lines with the lines appended to an empty `out`; returns whether the text was cut.
pub fn text_wrap_clamp_lines_into(ptr<vec<text_wrap_range_t>> out, string text, f32 width, int max, f32 room, text_wrap_measure_t m):bool {
    text_wrap_wrap_lines_into(out, text, width, m, true, max)
    var n = (*out).len()
    var last_start = 0
    var last_end = 0
    if n > 0 {
        last_start = (*out)[n - 1].start
        last_end = (*out)[n - 1].end
    }
    if text_wrap_only_whitespace(text, last_end, text.len()) { return false }
    var pend = text_wrap_line_end(text.ref(), last_start, text.len())
    var cut = text_wrap_truncate(text, last_start, pend, width - room, m)
    if n > 0 {
        (*out)[n - 1] = text_wrap_range_t{start: last_start, end: cut}
    } else {
        (*out).push(text_wrap_range_t{start: last_start, end: cut})
    }
    return true
}

// --- paragraph direction cache ---------------------------------------------

pub fn text_wrap_paragraphs_new(string text):text_wrap_paragraphs_t {
    return text_wrap_paragraphs_t{text: text, has_cache: false, cache_start: 0, cache_end: 0, cache_dir: TEXT_DIRECTION_LTR}
}

pub fn text_wrap_paragraphs_t.dir(*self, int at_in):int {
    var at = at_in
    if at < 0 { at = 0 }
    if at > self.text.len() { at = self.text.len() }
    if self.has_cache && at >= self.cache_start && at < self.cache_end {
        return self.cache_dir
    }
    // the paragraph around `at`: from after the '\n' before it to the next one
    var data = self.text.ref()
    var len = self.text.len()
    var start = text_wrap_line_start(data, at)
    var end = text_wrap_line_end(data, at, len)
    var header = vec_t{}
    var dir = text_direction_of(text_view(&header, (data as int + start) as anyptr, end - start))
    self.has_cache = true
    self.cache_start = start
    self.cache_end = end + 1
    self.cache_dir = dir
    return dir
}

// Paragraphs::range: the paragraph around byte `at`, without its line feed. The end position
// belongs to the paragraph too, even an empty one.
pub fn text_wrap_paragraphs_t.range(*self, int at):(int, int) {
    self.dir(at)
    return (self.cache_start, self.cache_end - 1)
}

// wrap.rs PARAGRAPH_LIMIT: the longest paragraph whose rows are drawn in its context: shaped as
// one line, so that its neighbours resolve their direction across the rows. A longer one draws
// each row on its own, so that a huge paragraph is not shaped and cached as a single line.
pub const TEXT_WRAP_PARAGRAPH_LIMIT = 4096

pub fn text_wrap_paragraph_dir_at(string text, int at):int {
    var scope = text_wrap_paragraphs_new(text)
    return scope.dir(at)
}
