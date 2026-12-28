mod render

import allocator as ac

// skrifa 0.50's outline/autohint/style.rs: GlyphStyle and GlyphStyleMap,
// the style (script and feature) of every glyph, from the charmap's ranges
// and the glyphs GSUB reaches. The tables are in autohint_styles.x.

// GlyphStyle bits.
pub const AH_GLYPH_STYLE_INDEX_MASK = 0xFF
pub const AH_GLYPH_UNASSIGNED = 0xFF
pub const AH_GLYPH_NON_BASE = 0x100
pub const AH_GLYPH_DIGIT = 0x200
pub const AH_GLYPH_FROM_GSUB_OUTPUT = 0x8000

pub fn ah_glyph_style_is_unassigned(int s):bool { return (s & AH_GLYPH_STYLE_INDEX_MASK) == AH_GLYPH_UNASSIGNED }
pub fn ah_glyph_style_is_non_base(int s):bool { return (s & AH_GLYPH_NON_BASE) != 0 }
pub fn ah_glyph_style_is_digit(int s):bool { return (s & AH_GLYPH_DIGIT) != 0 }

// style_index: the style class, -1 when unassigned.
pub fn ah_glyph_style_index(int s):int {
    var ix = s & AH_GLYPH_STYLE_INDEX_MASK
    if ix == AH_GLYPH_UNASSIGNED { return -1 }
    return ix
}

// GlyphStyle::maybe_assign.
fn ah_glyph_style_maybe_assign(ptr<int> s, int other) {
    if (other & AH_GLYPH_STYLE_INDEX_MASK) <= (*s & AH_GLYPH_STYLE_INDEX_MASK) {
        *s = (*s & ~AH_GLYPH_STYLE_INDEX_MASK) | other
    }
}

// GlyphStyle::maybe_assign_gsub_output_style.
fn ah_glyph_style_assign_gsub_output(ptr<int> s, int style):bool {
    if (*s & AH_GLYPH_FROM_GSUB_OUTPUT) != 0 && ah_glyph_style_is_unassigned(*s) {
        *s = *s & ~AH_GLYPH_FROM_GSUB_OUTPUT
        *s = (*s & ~AH_GLYPH_STYLE_INDEX_MASK) | style
        return true
    }
    return false
}

pub type ah_glyph_style_map_t = struct {
    vec<int> styles
    // metrics_map: whether a style class is used (it has metrics).
    [bool; 91] used
}

pub fn ah_glyph_style_map_t.release(*self) {
    self.styles.deinit()
}

fn ah_glyph_style_map_t.use_style(*self, int style_ix) {
    self.used[style_ix] = true
}

// GlyphStyleMap::style: -1 past the glyphs.
pub fn ah_glyph_style_map_t.style(*self, int glyph):int {
    if glyph < 0 || glyph >= self.styles.len() { return -1 }
    return self.styles[glyph]
}

// GlyphStyleMap::metrics_index: whether the style of `style` has metrics.
pub fn ah_glyph_style_map_t.has_metrics(*self, int style):bool {
    var ix = ah_glyph_style_index(style)
    if ix < 0 || ix >= AH_STYLE_COUNT { return false }
    return self.used[ix]
}

// The STYLE_RANGES entry holding `ch`, -1 for none (binary search on the
// first codepoint, then the range before).
fn ah_style_range_of(int ch):int {
    var lo = 0
    var hi = AH_STYLE_RANGE_COUNT
    var found = -1
    for lo < hi {
        var mid = (lo + hi) / 2
        var first = ah_range_first[mid] as int
        if first < ch {
            lo = mid + 1
        } else if first > ch {
            hi = mid
        } else {
            found = mid
            break
        }
    }
    var ix = found
    if ix < 0 {
        ix = lo - 1
        if ix < 0 { ix = 0 }
    }
    if ix >= AH_STYLE_RANGE_COUNT { return -1 }
    if ch >= (ah_range_first[ix] as int) && ch <= (ah_range_last[ix] as int) { return ix }
    return -1
}

// GlyphStyleMap::new.
pub fn ah_glyph_style_map_new(int glyph_count, ptr<ah_shaper_t> shaper):ah_glyph_style_map_t {
    var sm = ah_glyph_style_map_t{styles: vec<int>.alloc(&ac.heap, AH_GLYPH_UNASSIGNED, glyph_count)}
    var lookup_count = shaper.lookup_count()
    var visited = vec<u8>.alloc(&ac.heap, 0 as u8, (lookup_count + 7) / 8)
    var styles = &sm.styles
    // Styles with a feature first.
    var s = 0
    for s < AH_STYLE_COUNT {
        if ah_style_feature[s] != 0 && shaper.compute_coverage(s, AH_COVERAGE_SCRIPT, styles, &visited) { sm.use_style(s) }
        s += 1
    }
    // The charmap's ranges.
    var chars = vec<int>.alloc(&ac.heap, 0, 0)
    var glyphs = vec<int>.alloc(&ac.heap, 0, 0)
    var ctx = shaper.ctx
    ctx.mappings(&chars, &glyphs)
    var v = sm.styles
    var i = 0
    for i < chars.len() {
        var gid = glyphs[i]
        if gid >= 0 && gid < v.len() {
            var r = ah_style_range_of(chars[i])
            if r >= 0 {
                var range_style = ah_range_style[r] as int
                ah_glyph_style_maybe_assign(&v[gid], range_style)
                var ix = ah_glyph_style_index(range_style)
                if ix >= 0 { sm.use_style(ix) }
            }
        }
        i += 1
    }
    chars.deinit()
    glyphs.deinit()
    // Styles without a feature.
    s = 0
    for s < AH_STYLE_COUNT {
        if ah_style_feature[s] == 0 && shaper.compute_coverage(s, AH_COVERAGE_SCRIPT, styles, &visited) { sm.use_style(s) }
        s += 1
    }
    if shaper.compute_coverage(AH_STYLE_LATN, AH_COVERAGE_DEFAULT, styles, &visited) { sm.use_style(AH_STYLE_LATN) }
    visited.deinit()
    // What is left is CJK.
    v = sm.styles
    var need_hani = false
    i = 0
    for i < v.len() {
        if ah_glyph_style_is_unassigned(v[i]) {
            v[i] = (v[i] & ~AH_GLYPH_STYLE_INDEX_MASK) | AH_STYLE_HANI
            need_hani = true
        }
        i += 1
    }
    if need_hani { sm.use_style(AH_STYLE_HANI) }
    var d = 48
    for d <= 57 {
        var gid = ctx.map(d)
        if gid > 0 && gid < v.len() { v[gid] = v[gid] | AH_GLYPH_DIGIT }
        d += 1
    }
    return sm
}
