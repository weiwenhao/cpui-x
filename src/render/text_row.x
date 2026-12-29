mod render

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{
    BIDI_CLASS_AL, BIDI_CLASS_AN, BIDI_CLASS_R, TEXT_DIRECTION_RTL, finite_spacing, font_quantize, font_sfnt_utf8_push,
    font_style_t, font_system_t, font_t, font_weight_step, glyph_char_is_whitespace, punctuation_context_new,
    punctuation_contextual, text_bidi_class, text_bidi_info_new, text_bidi_line_runs, text_bidi_runs_t, text_utf8_at,
    text_view,
}

// The rows of a paragraph (bidi.rs Bidi, line.rs line_row and needs_levels, and the
// *_row functions of renderer.rs and frame.rs).
//
// A row of a paragraph takes the directions the rest of it gives its letters, so a wrapped
// paragraph is resolved as a whole before any of its rows is shaped. The levels are kept of the
// paragraphs read last, so that a settled frame neither resolves nor allocates them again.

// bidi.rs PARAGRAPHS: paragraphs whose levels are kept, the least recently read replaced first.
const TEXT_BIDI_PARAGRAPHS = 256

type text_bidi_entry_t = struct {
    string text
    int dir
    // The embedding level of each byte.
    vec<u8> levels
    // When it was last read.
    u64 read
}

type text_bidi_cache_t = struct {
    vec<text_bidi_entry_t> entries
    u64 clock
    // The entry read last, checked first so rows of one paragraph avoid scanning `entries`.
    int last
    bool ready
}

text_bidi_cache_t g_text_bidi = text_bidi_cache_t{}
// The levels of the row being shaped, reused (Glyphs::row_levels).
vec<u8> g_text_row_levels = []
bool g_text_row_levels_ready = false
// While a row is shaped: its levels stand for the bidi runs of its text, and the paragraph is
// the context its punctuation is chosen in (line.rs shape_line with `levels`, line_in's context).
// While a slice is shaped as part of a larger text (line.rs line_in): its punctuation is chosen
// in `g_text_row_context` from byte `g_text_row_start`.
bool g_text_row_on = false
string g_text_row_context = ''
int g_text_row_start = 0
// While a row of a paragraph is shaped (line_row): its runs are the row's share of the levels.
bool g_text_row_levels_on = false
int g_text_row_dir = 0

fn text_bidi_entry_t.matches(*self, string text, int dir):bool {
    if self.dir != dir || self.text.len() != text.len() { return false }
    if text.len() == 0 { return true }
    return libc.memcmp(self.text.ref(), text.ref(), text.len() as u64) == 0
}

// Bidi::entry: the entry of the paragraph `text`, resolved if it was not kept. Paragraphs are
// matched by content, as a buffer can hold another at the same address.
fn text_bidi_entry_of(string text, int dir):int {
    var c = &g_text_bidi
    if !c.ready {
        c.entries = vec<text_bidi_entry_t>.alloc(&ac.heap, text_bidi_entry_t{}, 0)
        c.last = -1
        c.ready = true
    }
    c.clock += 1
    if c.last >= 0 && c.last < c.entries.len() && c.entries[c.last].matches(text, dir) {
        c.entries[c.last].read = c.clock
        return c.last
    }
    for var i = 0; i < c.entries.len(); i += 1 {
        if c.entries[i].matches(text, dir) {
            c.entries[i].read = c.clock
            c.last = i
            return i
        }
    }
    var level = 0
    if dir == TEXT_DIRECTION_RTL { level = 1 }
    var info = text_bidi_info_new(text, level)
    info.classes.deinit()
    info.paras.deinit()
    var entry = text_bidi_entry_t{text: string.alloc(&ac.heap, text.ref(), text.len()), dir: dir, levels: info.levels, read: c.clock}
    if c.entries.len() < TEXT_BIDI_PARAGRAPHS {
        c.entries.push(entry)
        c.last = c.entries.len() - 1
        return c.last
    }
    var oldest = 0
    for var i = 1; i < c.entries.len(); i += 1 {
        if c.entries[i].read < c.entries[oldest].read { oldest = i }
    }
    c.entries[oldest].text.deinit()
    c.entries[oldest].levels.deinit()
    c.entries[oldest] = entry
    c.last = oldest
    return oldest
}

// Bidi::row: fills `out` with the embedding level of each byte of start..end of the paragraph
// `text`. Whitespace ending the row takes the paragraph's level, as rule L1 of UAX#9 asks of a
// line.
pub fn text_bidi_row(string text, int dir, int start, int end, ptr<vec<u8>> out):void {
    var entry = text_bidi_entry_of(text, dir)
    var levels = g_text_bidi.entries[entry].levels
    var n = end - start
    for (*out).len() < n {
        (*out).push(0 as u8)
    }
    for var i = 0; i < n; i += 1 {
        (*out)[i] = levels[start + i]
    }
    // trim_end_matches(char::is_whitespace)
    var ink = end
    for ink > start {
        var at = ink - 1
        for at > start && (text[at] & (0xc0 as u8)) == (0x80 as u8) {
            at -= 1
        }
        var c = text_utf8_at(text, at)[0]
        if !glyph_char_is_whitespace(c) { break }
        ink = at
    }
    var para = 0 as u8
    if dir == TEXT_DIRECTION_RTL { para = 1 as u8 }
    for var i = ink - start; i < n; i += 1 {
        (*out)[i] = para
    }
}

// line.rs visual_runs: the runs of a line with the given levels (the first `n`), from left to
// right. Rule L2 of UAX#9: stretches of runs at the highest level down to the lowest odd one are
// reversed. Within a run the text keeps the direction of its level.
pub fn text_bidi_level_runs(vec<u8> levels, int n, int dir):text_bidi_runs_t {
    var out = text_bidi_runs_t{
        dir: dir,
        starts: vec<int>.alloc(&ac.heap, 0, 0),
        ends: vec<int>.alloc(&ac.heap, 0, 0),
        levels: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
    }
    if n <= 0 { return out }
    var start = 0
    var lowest = levels[0] as int
    var highest = levels[0] as int
    for var at = 1; at < n; at += 1 {
        var level = levels[at] as int
        if level != (levels[start] as int) {
            out.starts.push(start)
            out.ends.push(at)
            out.levels.push(levels[start])
            start = at
            if level < lowest { lowest = level }
            if level > highest { highest = level }
        }
    }
    out.starts.push(start)
    out.ends.push(n)
    out.levels.push(levels[start])
    // Stop at the lowest odd level: below it, everything runs left to right.
    var odd = lowest | 1
    var count = out.starts.len()
    for highest >= odd {
        var i = 0
        for i < count {
            if (out.levels[i] as int) < highest {
                i += 1
                continue
            }
            var e = i + 1
            for e < count && (out.levels[e] as int) >= highest {
                e += 1
            }
            var a = i
            var b = e - 1
            for a < b {
                var ts = out.starts[a]
                var te = out.ends[a]
                var tl = out.levels[a]
                out.starts[a] = out.starts[b]
                out.ends[a] = out.ends[b]
                out.levels[a] = out.levels[b]
                out.starts[b] = ts
                out.ends[b] = te
                out.levels[b] = tl
                a += 1
                b -= 1
            }
            i = e
        }
        highest -= 1
    }
    return out
}

// The bidi runs the pipeline shapes `text` with: a row's share of its paragraph's while a row is
// shaped, else those of the text as a line of its own.
fn text_layout_runs(string text, int dir_override):text_bidi_runs_t {
    if g_text_row_levels_on { return text_bidi_level_runs(g_text_row_levels, text.len(), g_text_row_dir) }
    return text_bidi_line_runs(text, dir_override)
}

// line.rs needs_levels: whether `text` in `dir` may be ordered differently from its own rows: it
// has a right-to-left letter, an Arabic number or an explicit direction, which the rows of a
// paragraph share. Other text resolves to the paragraph's direction throughout, so a row of it
// laid out alone stands as it does in the paragraph.
pub fn text_needs_levels(string text, int dir):bool {
    if dir == TEXT_DIRECTION_RTL { return true }
    var i = 0
    var n = text.len()
    for i < n {
        var lead = text[i]
        if lead < (0x80 as u8) {
            i += 1
            continue
        }
        // Three bytes from U+3000 on, up to the private characters: none of those, and most of what is not ASCII.
        if lead >= (0xe3 as u8) && lead <= (0xed as u8) && i + 2 < n {
            i += 3
            continue
        }
        var cp = text_utf8_at(text, i)
        var c = cp[0]
        var cls = text_bidi_class(c)
        if cls == BIDI_CLASS_R || cls == BIDI_CLASS_AL || cls == BIDI_CLASS_AN { return true }
        if c == 0x200e || c == 0x200f || (c >= 0x202a && c < 0x202f) || (c >= 0x2066 && c < 0x206a) { return true }
        i = cp[1]
    }
    return false
}

// line.rs digest: a number that changes with `levels`, so that a line shaped with others is
// shaped again.
fn text_row_digest(vec<u8> levels, int n):u64 {
    var h = 0xcbf29ce484222325 as u64
    for var i = 0; i < n; i += 1 {
        h = (h ^ (levels[i] as u64)) * (0x100000001b3 as u64)
    }
    return h
}

// Glyphs::line_row: the shaped line the row start..end of the paragraph `text` in `dir` is drawn
// with, in the order the whole paragraph gives its letters; false lays the row out as a line of
// its own (a row that is the whole paragraph resolves its own levels, and one without
// right-to-left letters in a left-to-right paragraph stands as it does in it).
pub fn text_system_layout_row(ptr<font_system_t> system, font_t font, string text, int start, int end, int dir):(bool, text_pipeline_layout_t) {
    var none = text_pipeline_layout_t{}
    if start < 0 || end > text.len() || start > end { return (false, none) }
    if start == 0 && end == text.len() { return (false, none) }
    var spacing = finite_spacing(font.letter_spacing)
    var style = font_style_t{tabular: font.tabular_nums, spacing: spacing, italic: font.italic}
    var header = vec_t{}
    var slice = text_view(&header, (text.ref() as int + start) as anyptr, end - start)
    if !text_needs_levels(slice, dir) || !text_needs_line(text, style, dir) { return (false, none) }
    if !system.ok || font.size <= (0.0 as f32) || font.size != font.size { return (false, none) }
    if !g_text_row_levels_ready {
        g_text_row_levels = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
        g_text_row_levels_ready = true
    }
    text_bidi_row(text, dir, start, end, &g_text_row_levels)
    var n = end - start
    var digest = text_row_digest(g_text_row_levels, n)
    var qz = font_quantize(font.size)
    var step = font_weight_step(font.weight)
    var code = text_system_style_code(font)
    var font_id = text_cache_mix(text_system_font_id(system, font.kind, font.custom_index), digest)
    var h = text_system_cache_hash_dir(font_id, qz[0], dir, slice)
    if step != 0 { h = text_cache_mix(h, (step + 64) as u64) }
    if code != 0 { h = text_cache_mix(h, code as u64) }
    // line.rs cached_line: a row whose punctuation took no font from the paragraph holds wherever
    // its text recurs; one that did holds where the paragraph chooses the same.
    var chosen = TEXT_CHOSEN_ANY as u64
    var hit = text_layout_cache_lookup_chosen(h, 3, font_id, system.slots.len(), step, code, dir, font.kind, font.custom_index, qz[0], slice, chosen)
    if hit != null {
        var kept = hit.chosen
        if kept != (0 as u64) {
            chosen = text_context_digest(system, font, text, start, slice)
            if chosen != kept { hit = text_layout_cache_lookup_chosen(h, 3, font_id, system.slots.len(), step, code, dir, font.kind, font.custom_index, qz[0], slice, chosen) }
        }
    }
    if hit != null {
        g_text_layout_cache_hits += 1
        return (true, hit.layout)
    }
    g_text_layout_cache_misses += 1
    g_text_row_on = true
    g_text_row_context = text
    g_text_row_start = start
    g_text_row_levels_on = true
    g_text_row_dir = dir
    var out = text_system_layout_style(system, font.kind, font.custom_index, step, font.italic, font.tabular_nums, spacing, font.size, slice, true, true, true, dir)
    g_text_row_on = false
    g_text_row_levels_on = false
    g_text_row_context = ''
    g_text_row_start = 0
    if out.status != 1 { return (false, none) }
    if chosen == (TEXT_CHOSEN_ANY as u64) { chosen = text_context_digest(system, font, text, start, slice) }
    return (true, text_layout_cache_insert_chosen(h, 3, font_id, system.slots.len(), step, code, dir, font.kind, font.custom_index, qz[0], slice, out, chosen))
}

pub fn text_row_slice(ptr<vec_t> header, string text, int start, int end):string {
    return text_view(header, (text.ref() as int + start) as anyptr, end - start)
}

// Frame::text_row: draws the row start..end of the paragraph `text` at the pen `x` and baseline
// `y`, in the order the rest of the paragraph gives its letters, and returns the pen after it.
pub fn frame_t.text_row(*self, font_t font, f32 x, f32 y, string text, int start, int end, int dir, color_t color, rect_t clip):f32 {
    if self.fonts == null { return x }
    var (ok, line) = text_system_layout_row(self.fonts, font, text, start, end, dir)
    if ok { return frame_text_draw_system_layout(self, self.fonts, line, x, y, color, clip, 4) }
    var header = vec_t{}
    return self.text_line(font, x, y, text_row_slice(&header, text, start, end), dir, color, clip)
}

// Frame::text_line: one line in a paragraph of direction `dir`, as FontSystem::measure_line
// measures it. Without fonts nothing is drawn.
pub fn frame_t.text_line(*self, font_t font, f32 x, f32 y, string text, int dir, color_t color, rect_t clip):f32 {
    if self.fonts == null { return x }
    var layout = text_system_layout_font(self.fonts, font, text, dir)
    return frame_text_draw_system_layout(self, self.fonts, layout, x, y, color, clip, 4)
}

// GlyphCache::advances (Frame::advances, FontSystem): one advance per character of `text` as it
// is drawn: shaped text gives each cluster to its first character, the others get 0, so that each
// running sum is where the next character starts.
pub fn font_system_t.advances_of(*self, font_t font, string text):vec<f32> {
    var n = text_scalar_count(text, 0, text.len())
    var layout = text_system_layout_font(self, font, text, -1)
    if layout.status != 1 { return vec<f32>.alloc(&ac.heap, 0.0 as f32, n) }
    // RangeLine::Cut: each cluster spans from where it is placed to where the next one is.
    if !layout.line.rtl { return layout.line.char_advances(text) }
    // RangeLine::Alone: a line with right-to-left runs, each cluster's own width.
    var entries = vec<f32>.alloc(&ac.heap, 0.0 as f32, n)
    var starts = text_scalar_starts(text, 0, text.len())
    for var i = 0; i < layout.line.clusters.len(); i += 1 {
        var c = layout.line.clusters[i]
        var lo = 0
        var hi = n
        for lo < hi {
            var mid = lo + (hi - lo) / 2
            if starts[mid] < (c.start as int) {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        if lo < n { entries[lo] = entries[lo] + c.w }
    }
    starts.deinit()
    return entries
}

pub fn frame_t.advances(*self, font_t font, string text):vec<f32> {
    if self.fonts == null { return vec<f32>.alloc(&ac.heap, 0.0 as f32, text_scalar_count(text, 0, text.len())) }
    return self.fonts.advances_of(font, text)
}

// line.rs cached_line's check that a line shaped from a slice holds in another text: the
// punctuation chosen for the slice at byte `start` of `context`, as a key; 0 when the slice has
// no contextual punctuation, whose line is then that of the slice alone.
fn text_context_digest(ptr<font_system_t> system, font_t font, string context, int start, string slice):u64 {
    if system.is_monospaced(font.kind, font.custom_index) { return 0 }
    var step = font_weight_step(font.weight)
    var punctuation = punctuation_context_new(context)
    var h = 0 as u64
    var i = 0
    for i < slice.len() {
        if slice[i] < (0x80 as u8) {
            i += 1
            continue
        }
        var cp = text_utf8_at(slice, i)
        if punctuation_contextual(cp[0]) {
            if h == (0 as u64) { h = 1469598103934665603 as u64 }
            var chosen = punctuation.glyph(system, font.kind, font.custom_index, font.italic, step, start + i, cp[0])
            var v = 0 as u64
            if chosen.ok { v = (1 as u64) << 48 | ((chosen.slot as u64) << 32) | ((chosen.glyph as u64) << 8) | ((chosen.widen & 0xff) as u64) }
            h = text_cache_mix(text_cache_mix(h, i as u64), v)
        }
        i = cp[1]
    }
    // Never the lookup's wildcard.
    if h == (TEXT_CHOSEN_ANY as u64) { h = 1 as u64 }
    return h
}

// GlyphCache::line_in: bytes start..end of `text` shaped as a line of their own, in the direction
// of their content, with punctuation chosen from all of `text` (RangeLine::Alone). Lines of the
// same bytes are shared where their punctuation comes out the same.
pub fn text_system_layout_in(ptr<font_system_t> system, font_t font, string text, int start, int end):text_pipeline_layout_t {
    if start <= 0 && end >= text.len() { return text_system_layout_font(system, font, text, -1) }
    var header = vec_t{}
    var slice = text_row_slice(&header, text, start, end)
    if !system.ok || font.size <= (0.0 as f32) || font.size != font.size { return text_pipeline_layout_t{} }
    var chosen = text_context_digest(system, font, text, start, slice)
    if chosen == (0 as u64) { return text_system_layout_font(system, font, slice, -1) }
    var spacing = finite_spacing(font.letter_spacing)
    var qz = font_quantize(font.size)
    var step = font_weight_step(font.weight)
    var code = text_system_style_code(font)
    var font_id = text_cache_mix(text_system_font_id(system, font.kind, font.custom_index), chosen)
    var h = text_system_cache_hash_dir(font_id, qz[0], -1, slice)
    if step != 0 { h = text_cache_mix(h, (step + 64) as u64) }
    if code != 0 { h = text_cache_mix(h, code as u64) }
    var hit = text_layout_cache_lookup(h, 4, font_id, system.slots.len(), step, code, -1, font.kind, font.custom_index, qz[0], slice)
    if hit != null {
        g_text_layout_cache_hits += 1
        return hit.layout
    }
    g_text_layout_cache_misses += 1
    g_text_row_on = true
    g_text_row_context = text
    g_text_row_start = start
    var out = text_system_layout_style(system, font.kind, font.custom_index, step, font.italic, font.tabular_nums, spacing, font.size, slice, true, true, true, -1)
    g_text_row_on = false
    g_text_row_context = ''
    g_text_row_start = 0
    if out.status != 1 { return out }
    return text_layout_cache_insert(h, 4, font_id, system.slots.len(), step, code, -1, font.kind, font.custom_index, qz[0], slice, out)
}

// The glyphs and clusters of `line` that `cut` covers, as a line from x 0 (RangeLine::Cut).
fn shaped_line_part(shaped_line_t line, line_cut_t cut):shaped_line_t {
    var part = shaped_line_new(line.dir)
    part.rtl = line.rtl
    for var gi = cut.glyph_start; gi < cut.glyph_end; gi += 1 {
        var g = line.glyphs[gi]
        g.x = g.x - cut.start
        part.glyphs.push(g)
    }
    for var ci = cut.cluster_start; ci < cut.cluster_end; ci += 1 {
        var c = line.clusters[ci]
        c.x = c.x - cut.start
        c.pen = c.pen - cut.start
        c.glyph = ((c.glyph as int) - cut.glyph_start) as u32
        part.clusters.push(c)
    }
    part.width = cut.end - cut.start
    return part
}

// The advance of each character of `line` shaped from `text` alone: a cluster's own width goes to
// its first character (GlyphCache::fill_advances, RangeLine::Alone).
fn text_alone_advances(shaped_line_t line, string text):vec<f32> {
    var n = text_scalar_count(text, 0, text.len())
    var entries = vec<f32>.alloc(&ac.heap, 0.0 as f32, n)
    var starts = text_scalar_starts(text, 0, text.len())
    for var i = 0; i < line.clusters.len(); i += 1 {
        var c = line.clusters[i]
        var lo = 0
        var hi = n
        for lo < hi {
            var mid = lo + (hi - lo) / 2
            if starts[mid] < (c.start as int) {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        if lo < n { entries[lo] = entries[lo] + c.w }
    }
    starts.deinit()
    return entries
}

// GlyphCache::fill_advances (Frame::advances_in): one advance per character of bytes start..end of
// `text` as Frame::text_in draws them, the entries of `advances` of all of `text` that the range
// covers.
pub fn font_system_t.advances_in(*self, font_t font, string text, int start, int end):vec<f32> {
    if start <= 0 && end >= text.len() { return self.advances_of(font, text) }
    var header = vec_t{}
    var slice = text_row_slice(&header, text, start, end)
    var n = text_scalar_count(slice, 0, slice.len())
    var layout = text_system_layout_font(self, font, text, -1)
    if layout.status != 1 { return vec<f32>.alloc(&ac.heap, 0.0 as f32, n) }
    if layout.line.rtl {
        var alone = text_system_layout_in(self, font, text, start, end)
        if alone.status != 1 { return vec<f32>.alloc(&ac.heap, 0.0 as f32, n) }
        return text_alone_advances(alone.line, slice)
    }
    var all = layout.line.char_advances(text)
    var first = text_scalar_count(text, 0, start)
    var out = vec<f32>.alloc(&ac.heap, 0.0 as f32, n)
    for var i = 0; i < n && first + i < all.len(); i += 1 {
        out[i] = all[first + i]
    }
    all.deinit()
    return out
}

pub fn frame_t.advances_in(*self, font_t font, string text, int start, int end):vec<f32> {
    if self.fonts == null {
        var header = vec_t{}
        var slice = text_row_slice(&header, text, start, end)
        return vec<f32>.alloc(&ac.heap, 0.0 as f32, text_scalar_count(slice, 0, slice.len()))
    }
    return self.fonts.advances_in(font, text, start, end)
}

// Frame::advance: the advance of `c` alone in `font`.
pub fn frame_t.advance(*self, font_t font, int c):f32 {
    if self.fonts == null { return 0.0 }
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer bytes.deinit()
    font_sfnt_utf8_push(&bytes, c)
    var header = vec_t{}
    return self.fonts.measure(font, text_view(&header, &bytes[0] as anyptr, bytes.len()))
}

// Frame::text_in: bytes start..end of `text` drawn as part of all of it, as Frame::text would draw
// them: cut from all of `text` shaped in `font`, so kerning, ligatures and squeezed punctuation
// across the range ends stay as in the whole and ranges drawn one after another end where all of
// `text` would. Text with a right-to-left run is shaped range by range instead, with punctuation
// chosen from all of `text`. Returns the x of its end.
pub fn frame_t.text_in(*self, font_t font, f32 x, f32 baseline, string text, int start, int end, color_t color, rect_t clip):f32 {
    if self.fonts == null || !self.has_glyphs { return x }
    // A line above or below what draws goes unshaped; glyphs can reach past the metrics by about
    // their size at worst.
    var metrics = self.fonts.metrics(font)
    var rows = self.limit_rect().intersect(clip)
    if rows.w <= 0.0 || rows.h <= 0.0 || baseline + metrics.descent + font.size < rows.y || baseline - metrics.ascent - font.size > rows.bottom() { return x }
    var layout = text_system_layout_font(self.fonts, font, text, -1)
    if layout.status != 1 { return x }
    if start <= 0 && end >= text.len() { return frame_text_draw_system_layout(self, self.fonts, layout, x, baseline, color, clip, 4) }
    if layout.line.rtl {
        var alone = text_system_layout_in(self.fonts, font, text, start, end)
        return frame_text_draw_system_layout(self, self.fonts, alone, x, baseline, color, clip, 4)
    }
    var cut = layout.line.cut(start, end)
    var part = layout
    part.line = shaped_line_part(layout.line, cut)
    part.width = part.line.width
    part.glyph_count = part.line.glyphs.len()
    var pen = frame_text_draw_system_layout(self, self.fonts, part, x, baseline, color, clip, 4)
    part.line.glyphs.deinit()
    part.line.clusters.deinit()
    return pen
}
