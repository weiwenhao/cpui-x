mod render

import libc
import allocator as ac
import cpui.src.font.{
    OT_GC_ND, OT_GC_NO, OT_SCRIPT_ARABIC, OT_SCRIPT_HAN, char_is_alphanumeric, font_style_t, font_system_t, font_tracking, ot_gc, ot_script,
    ot_use_has_arabic_joining, text_direction_is_rtl, text_grapheme_boundary_in, text_grapheme_next_in, text_utf8_at,
}

// Starting chunk of cpui-render/src/text/line.rs: tab_stop and the line cluster
// data structs (LineGlyph, LineCluster, TextCluster, Cut). ShapedLine/GlyphCache
// line building follows.

pub fn text_tab_size():f32 { return 4.0 as f32 }
pub fn text_tab_stop(f32 x, f32 digit):f32 {
    var tab = text_tab_size() * digit
    if tab > (0.0 as f32) { return (libc.floorf((x + digit / (2.0 as f32)) / tab) + (1.0 as f32)) * tab }
    return x
}

pub type line_glyph_t = struct {
    u8 slot
    // Synthesized widening in hundreds of weight units (frame.rs draw_glyphs:
    // the style's heavier step for a slot that is neither emoji nor derived).
    u8 widen
    // Synthesized italic (frame.rs Frame::slanted): italic asked for in an upright font.
    bool oblique
    u16 id
    f32 x
    f32 y
    int base
}
pub type line_cluster_t = struct {
    u32 start
    u32 end
    f32 x
    f32 w
    bool rtl
    f32 pen
    u32 glyph
}
pub type text_cluster_t = struct {
    int start
    int end
    f32 x
    f32 width
    bool rtl
}
pub type line_cut_t = struct {
    int cluster_start
    int cluster_end
    int glyph_start
    int glyph_end
    f32 start
    f32 end
}

// Heuristic port of text::is_complex/complex_char (full Unicode tables not
// available in Nax std; ranges are marked partial). ASCII letters always need
// shaping (kerning/ligatures).
fn text_line_complex_char(int c):bool {
    if c < 0x80 { return false }
    if (c >= 0x300 && c <= 0x36f) || (c >= 0x302a && c <= 0x3030) || (c >= 0x3099 && c <= 0x309b) || (c >= 0xe0100 && c <= 0xe01ef) { return true }
    if (c >= 0xc0 && c <= 0x2ff) { return true }
    if (c >= 0x370 && c <= 0x1fff) { return true }
    if (c >= 0x2e80 && c <= 0xa000) { return false }
    if (c >= 0xac00 && c <= 0xd7af) { return false }
    if (c >= 0xf900 && c <= 0xfb00) { return false }
    if (c >= 0xfe30 && c <= 0xfe50) { return false }
    if (c >= 0xff00 && c <= 0xfff0) { return false }
    if (c >= 0x1f000 && c <= 0x1fb00) { return false }
    if (c >= 0x20000 && c <= 0x40000) { return false }
    if (c >= 0xe00 && c <= 0xf00) { return true }
    if (c >= 0x2000 && c <= 0x2070) { return c == 0x200e || c == 0x200f || (c >= 0x202a && c <= 0x202f) || (c >= 0x2066 && c <= 0x206a) }
    if (c >= 0x590 && c <= 0x7bf) { return true }
    if (c >= 0x8a0 && c <= 0x8ff) { return true }
    return (c >= 0xfb1d && c <= 0xfdff)
}

fn text_line_ascii_alpha(int c):bool { return (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }

pub fn text_is_complex(string text):bool {
    var i = 0
    var ascii_alpha = false
    var non_ascii = false
    for i < text.len() {
        var cp = text_utf8_at(text, i)
        var c = cp[0]
        i = cp[1]
        if text_line_ascii_alpha(c) { ascii_alpha = true; break }
        if text_line_complex_char(c) { non_ascii = true }
    }
    return ascii_alpha || non_ascii
}

fn text_line_has_ascii_digit(string text):bool {
    for var i = 0; i < text.len(); i += 1 {
        if text[i] >= 48 && text[i] <= 57 { return true }
    }
    return false
}
fn text_line_has_tab(string text):bool {
    for var i = 0; i < text.len(); i += 1 {
        if text[i] == 9 { return true }
    }
    return false
}

pub fn text_needs_shaping(string text, font_style_t style):bool {
    if text_is_complex(text) { return true }
    if style.tabular && text_line_has_ascii_digit(text) { return true }
    return text_line_has_tab(text)
}

pub fn text_needs_line(string text, font_style_t style, int dir):bool {
    if text.len() == 0 { return false }
    if style.spacing != (0.0 as f32) { return true }
    if text_direction_is_rtl(dir) { return true }
    return text_needs_shaping(text, style)
}

// ShapedLine data subset needed by line consumers (context decisions are not
// represented yet). `cut` is CPUI's partition_point cut for non-RTL lines.
pub type shaped_line_t = struct {
    int dir
    f32 width
    vec<line_glyph_t> glyphs
    vec<line_cluster_t> clusters
    bool rtl
    // Told apart from every other line kept (line_strip.x); 0 for one that is not kept.
    u64 id
}
pub fn shaped_line_new(int dir):shaped_line_t {
    return shaped_line_t{dir: dir, glyphs: vec<line_glyph_t>.alloc(&ac.heap, line_glyph_t{}, 0), clusters: vec<line_cluster_t>.alloc(&ac.heap, line_cluster_t{}, 0)}
}
fn shaped_line_t.cut_index(self, int at):int {
    var lo = 0
    var hi = self.clusters.len()
    for lo < hi {
        var mid = lo + (hi - lo) / 2
        if (self.clusters[mid].start as int) < at { lo = mid + 1 } else { hi = mid }
    }
    return lo
}
pub fn shaped_line_t.cut(self, int start, int end):line_cut_t {
    var first = self.cut_index(start)
    var last = self.cut_index(end)
    var g0 = self.glyphs.len()
    if first < self.clusters.len() { g0 = self.clusters[first].glyph as int }
    var g1 = self.glyphs.len()
    if last < self.clusters.len() { g1 = self.clusters[last].glyph as int }
    var p0 = self.width
    if first < self.clusters.len() { p0 = self.clusters[first].pen }
    var p1 = self.width
    if last < self.clusters.len() { p1 = self.clusters[last].pen }
    return line_cut_t{cluster_start: first, cluster_end: last, glyph_start: g0, glyph_end: g1, start: p0, end: p1}
}

// The grapheme clusters of text[start..end] (unicode_segmentation graphemes(true)): how many
// (at least 1), how many start before `index`, and where the k-th starts (`end` past the last).
fn text_line_count_units(string text, int start, int end):int {
    var n = 0
    var i = start
    for i < end {
        i = text_grapheme_next_in(text, start, end, i)
        n += 1
    }
    if n < 1 { return 1 }
    return n
}
fn text_line_units_before(string text, int start, int end, int index):int {
    var n = 0
    var i = start
    for i < end && i < index {
        i = text_grapheme_next_in(text, start, end, i)
        n += 1
    }
    return n
}
fn text_line_unit_boundary(string text, int start, int end, int k):int {
    var n = 0
    var i = start
    for i < end {
        if n == k { return i }
        i = text_grapheme_next_in(text, start, end, i)
        n += 1
    }
    return end
}
pub fn shaped_line_edge(string text, line_cluster_t c, int index):f32 {
    var start = c.start as int
    var end = c.end as int
    var clamped = index
    // Either end of it, whatever stands between them.
    if clamped <= start {
        if c.rtl { return c.x + c.w }
        return c.x
    }
    if clamped >= end {
        if c.rtl { return c.x }
        return c.x + c.w
    }
    var total = text_line_count_units(text, start, end)
    var before = text_line_units_before(text, start, end, clamped)
    var f = (before as f32) / (total as f32)
    if c.rtl { return c.x + c.w * ((1.0 as f32) - f) }
    return c.x + c.w * f
}
pub fn shaped_line_t.caret_x(self, string text, int index):f32 {
    for var i = 0; i < self.clusters.len(); i += 1 {
        var c = self.clusters[i]
        if (c.start as int) < index && index <= (c.end as int) { return shaped_line_edge(text, c, index) }
    }
    for var i = 0; i < self.clusters.len(); i += 1 {
        var c2 = self.clusters[i]
        if (c2.start as int) == index { return shaped_line_edge(text, c2, index) }
    }
    if text_direction_is_rtl(self.dir) { return self.width }
    return 0.0 as f32
}
pub fn shaped_line_t.index_at(self, string text, f32 x):int {
    var found = -1
    for var i = 0; i < self.clusters.len(); i += 1 {
        var c = self.clusters[i]
        if x < c.x + c.w { found = i; break }
    }
    if found < 0 {
        if self.clusters.len() > 0 { found = self.clusters.len() - 1 } else { return 0 }
    }
    var c2 = self.clusters[found]
    var f = 0.0 as f32
    if c2.w > (0.0 as f32) {
        f = (x - c2.x) / c2.w
        if f < (0.0 as f32) { f = 0.0 as f32 }
        if f > (1.0 as f32) { f = 1.0 as f32 }
    }
    if c2.rtl { f = (1.0 as f32) - f }
    var total = text_line_count_units(text, c2.start as int, c2.end as int)
    var k = libc.roundf(f * (total as f32)) as int
    return text_line_unit_boundary(text, c2.start as int, c2.end as int, k)
}

pub type text_span_t = struct {
    f32 x0
    f32 x1
}
// ShapedLine::spans with callback replaced by a returned vec.
pub fn shaped_line_t.spans(self, string text, int start, int end):vec<text_span_t> {
    var out = vec<text_span_t>.alloc(&ac.heap, text_span_t{}, 0)
    var has_open = false
    var ox0 = 0.0 as f32
    var ox1 = 0.0 as f32
    for var i = 0; i < self.clusters.len(); i += 1 {
        var c = self.clusters[i]
        var lo = start
        if (c.start as int) > lo { lo = c.start as int }
        var hi = end
        if (c.end as int) < hi { hi = c.end as int }
        if lo < hi {
            var a = shaped_line_edge(text, c, lo)
            var b = shaped_line_edge(text, c, hi)
            if a > b { var tmp = a; a = b; b = tmp }
            if has_open && (a - ox1) < (0.01 as f32) && (ox1 - a) < (0.01 as f32) {
                ox1 = b
            } else {
                if has_open { out.push(text_span_t{x0: ox0, x1: ox1}) }
                ox0 = a; ox1 = b; has_open = true
            }
        }
    }
    if has_open { out.push(text_span_t{x0: ox0, x1: ox1}) }
    return out
}

// Cache sizing constants from text/line.rs.
pub fn text_line_entries():int { return 512 }
pub fn text_line_hard_limit():int { return 2048 }
// As many words as in the 2 MB there, which take a quarter of it here.
pub fn text_word_cache_bytes():int { return 524288 }

// char::is_alphabetic
fn text_line_alphabetic(int c):bool {
    if !char_is_alphanumeric(c) { return false }
    if c < 0x80 { return !(c >= 48 && c <= 57) }
    var gc = ot_gc(c)
    return gc != OT_GC_ND && gc != OT_GC_NO
}

// unicode::connected: letters of a joining script that shaping connects, which letter spacing
// keeps together.
fn text_line_connected(int a, int b):bool {
    if a < 0x80 || b < 0x80 || !text_line_alphabetic(a) || !text_line_alphabetic(b) { return false }
    // Tatweel has Script=Common but takes part in joined Arabic lettering.
    var sa = ot_script(a)
    if a == 0x640 { sa = OT_SCRIPT_ARABIC as u32 }
    var sb = ot_script(b)
    if b == 0x640 { sb = OT_SCRIPT_ARABIC as u32 }
    return ot_use_has_arabic_joining(sa) && sa == sb
}
pub fn shaped_line_t.apply_spacing(*self, string text, f32 spacing, f32 digit):void {
    var ascii = true
    for var i0 = 0; i0 < text.len(); i0 += 1 {
        if text[i0] >= 128 { ascii = false; break }
    }
    var prev_idx = -1
    var prev_c = 0
    var shift = 0.0 as f32
    for var i = 0; i < self.clusters.len(); i += 1 {
        var c = self.clusters[i]
        var start = c.start as int
        var cp = text_utf8_at(text, start)
        var first = cp[0]
        var tab = first == 9
        var advance = c.w
        if tab || first == 13 || first == 10 {
            prev_idx = -1
        } else if advance > (0.0 as f32) && !(first < 32 || (first >= 0x7f && first <= 0x9f)) {
            if prev_idx >= 0 {
                var p = self.clusters[prev_idx]
                // Even when fallback fonts split a grapheme, its parts must stay together.
                var from = start
                if (p.start as int) > from { from = p.start as int }
                var separated = ascii || text_grapheme_boundary_in(text, 0, text.len(), from)
                if separated && !text_line_connected(prev_c, first) {
                    var gap = spacing
                    var half = (0.0 as f32) - (0.5 as f32) * p.w
                    if advance < p.w { half = (0.0 as f32) - (0.5 as f32) * advance }
                    if gap < half { gap = half }
                    p.w = p.w + gap
                    self.clusters[prev_idx] = p
                    shift += gap
                }
            }
            prev_idx = i
            prev_c = first
        }
        var end = self.glyphs.len()
        if i + 1 < self.clusters.len() { end = self.clusters[i + 1].glyph as int }
        c = self.clusters[i]
        c.x += shift
        c.pen += shift
        self.clusters[i] = c
        for var g = c.glyph as int; g < end; g += 1 {
            var gl = self.glyphs[g]
            gl.x += shift
            self.glyphs[g] = gl
        }
        if tab {
            var width = text_tab_stop(c.x, digit) - c.x
            shift += width - c.w
            c.w = width
            self.clusters[i] = c
        }
    }
    self.width += shift
}

// The characters that macOS parts from Latin letters: Han, kana and bopomofo, without the marks among them.
fn text_is_wide(int c):bool {
    if c >= 0x3400 { return ot_script(c) == (OT_SCRIPT_HAN as u32) }
    return c == 0x3006 || c == 0x3007 || (c >= 0x3021 && c <= 0x3029) || (c >= 0x3041 && c <= 0x3096) || (c >= 0x309f && c <= 0x30fb) || c == 0x30ff || (c >= 0x3105 && c <= 0x312f) || (c >= 0x31a0 && c <= 0x31bf) || (c >= 0x31f0 && c <= 0x31ff)
}

// What it parts them from: letters and digits but those of Hebrew, Arabic and Hangul, and some marks; of the parentheses
// `bracket`, the one that is open toward the other side.
fn text_is_narrow(int c, int bracket):bool {
    if c == bracket || c == 37 || c == 43 || c == 47 || c == 64 || (c >= 123 && c <= 126) { return true }
    return char_is_alphanumeric(c) && c < 0x2e80 && !(c >= 0x590 && c <= 0x8ff) && !(c >= 0x1100 && c <= 0x11ff)
}

// Each cluster wider by what its font's `trak` table has for `size` (font_set_t.native), also the last one, as CoreText does,
// and by an eighth of the size between Han and a letter or digit where the system leaves that.
fn shaped_line_t.track(*self, ptr<font_system_t> system, string text, f32 size):void {
    var slot = -1
    var each = 0.0 as f32
    var shift = 0.0 as f32
    var n = self.clusters.len()
    for i in 0..n {
        var c = &self.clusters[i]
        var g = c.glyph as int
        var end = self.glyphs.len()
        if i + 1 < n { end = self.clusters[i + 1].glyph as int }
        c.x += shift
        c.pen += shift
        for k in g..end { self.glyphs[k].x += shift }
        if g >= end || c.w <= (0.0 as f32) { continue }
        if self.glyphs[g].slot as int != slot {
            slot = self.glyphs[g].slot as int
            each = font_tracking(system.slots[slot].sfnt, size) * size
        }
        var more = each
        // The wide ones begin with 0xe3 or a higher byte, the others with a lower one.
        if (c.end as int) < text.len() && (text[c.start as int] < (0xe3 as u8)) != (text[c.end as int] < (0xe3 as u8)) {
            var one = text_utf8_at(text, c.start as int)[0]
            var other = text_utf8_at(text, c.end as int)[0]
            if ((text_is_narrow(one, 41) && text_is_wide(other)) || (text_is_wide(one) && text_is_narrow(other, 40))) && system.parts_han() { more += size / 8.0 }
        }
        c.w += more
        shift += more
    }
    self.width += shift
}

// ---------------------------------------------------------------------------
// Line measurement APIs (text/line.rs)
// ---------------------------------------------------------------------------
// Measures a byte range of an LTR shaped line: the cut spans from where the
// cluster at `start` is placed to where the one at `end` is placed. For
// right-to-left lines callers shape the range alone (as Rust's range_line does).
pub fn shaped_line_t.measure_range(self, int start, int end):f32 {
    var c = self.cut(start, end)
    return c.end - c.start
}

fn text_scalar_count(string text, int start, int end):int {
    var n = 0
    for var i = start; i < end; i += 1 {
        var b = text[i]
        if (b & 192) != 128 { n += 1 }
    }
    return n
}

fn text_scalar_starts(string text, int start, int end):vec<int> {
    var n = text_scalar_count(text, start, end)
    var out = vec<int>.alloc(&ac.heap, 0, n)
    var k = 0
    for var i = start; i < end; i += 1 {
        var b = text[i]
        if (b & 192) != 128 {
            if k < n { out[k] = i }
            k += 1
        }
    }
    return out
}

// Port of the RangeLine::Cut branch of GlyphCache::fill_advances: each
// character entry gets the cluster's advance from its pen to the next
// cluster's pen (the line width for the last one). A ligature's advance goes
// to its first character and the later characters stay 0. Returns a vec with
// one entry per UTF-8 scalar in the whole text.
pub fn shaped_line_t.char_advances(self, string text):vec<f32> {
    var n = text_scalar_count(text, 0, text.len())
    var entries = vec<f32>.alloc(&ac.heap, 0.0 as f32, n)
    var starts = text_scalar_starts(text, 0, text.len())
    var c = self.cut(0, text.len())
    var index = 0
    for var i = c.cluster_start; i < c.cluster_end; i += 1 {
        var cluster = self.clusters[i]
        for index < n && starts[index] < (cluster.start as int) {
            index += 1
        }
        var next = self.width
        if i + 1 < self.clusters.len() { next = self.clusters[i + 1].pen }
        if index < n { entries[index] = entries[index] + (next - cluster.pen) }
    }
    starts.deinit()
    return entries
}
