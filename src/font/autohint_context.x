mod font

// skrifa 0.50's outline/autohint/context.rs: FontContext, what the automatic
// hinter reads from a font at a location (glyph count, units per em, style,
// the Unicode charmap of read-fonts 0.47's model/charmap.rs, GSUB, advances
// and outlines in font units).

pub type ah_context_t = struct {
    font_sfnt_t f
    font_coords_t coords
    int glyph_count
    int units_per_em
    // style() != Style::Normal.
    bool is_italic
    bool is_fixed_pitch
    // The Unicode subtable cmap::best_subtable picks: offset, format,
    // whether its record is (3, 0) and whether it is (1, 0).
    int cmap_off
    int cmap_format
    bool cmap_symbol
    bool cmap_mac_roman
    ah_glyf_t scratch
}

// best_subtable's preference: (platform, encoding) in order.
fn ah_cmap_find(font_sfnt_t f, int platform, int encoding):(int, int) {
    var table = f.cmap_table_off
    var count = font_sfnt_u16(f.data, f.len, table + 2)
    var i = 0
    for i < count {
        var rec = table + 4 + 8 * i
        if font_sfnt_u16(f.data, f.len, rec) == platform && font_sfnt_u16(f.data, f.len, rec + 2) == encoding {
            var sub = font_sfnt_u32(f.data, f.len, rec + 4)
            if sub > 0 {
                var off = table + sub
                var format = font_sfnt_u16(f.data, f.len, off)
                if format == 0 || format == 4 || format == 6 || format == 12 || format == 13 { return (off, format) }
            }
        }
        i += 1
    }
    return (-1, 0)
}

fn ah_context_t.select_cmap(*self) {
    self.cmap_off = -1
    var f = self.f
    if f.cmap_table_off <= 0 { return }
    [int; 20] prefs = [3, 0, 3, 10, 0, 6, 0, 4, 3, 1, 0, 3, 0, 2, 0, 1, 0, 0, 1, 0]
    var k = 0
    for k < 10 {
        var found = ah_cmap_find(f, prefs[2 * k], prefs[2 * k + 1])
        if found[0] > 0 {
            self.cmap_off = found[0]
            self.cmap_format = found[1]
            self.cmap_symbol = k == 0
            self.cmap_mac_roman = k == 9
            return
        }
        k += 1
    }
}

// FontContext::new for `f` at `coords`.
pub fn ah_context_new(font_sfnt_t f, font_coords_t coords):ah_context_t {
    var c = ah_context_t{f: f, coords: coords, units_per_em: f.units_per_em, scratch: ah_glyf_new()}
    // glyph_count: the outlines, at most the glyphs loca has.
    var entries = f.loca_len / 2
    if f.index_to_loc_format != 0 { entries = f.loca_len / 4 }
    var loca = entries - 1
    if loca < 0 { loca = 0 }
    c.glyph_count = f.num_glyphs
    if loca < c.glyph_count { c.glyph_count = loca }
    // default_attributes().style: OS/2 fsSelection ITALIC or OBLIQUE, else
    // head macStyle ITALIC.
    if f.os2_off > 0 && f.os2_len >= 64 {
        var sel = font_sfnt_u16(f.data, f.len, f.os2_off + 62)
        c.is_italic = (sel & 1) != 0 || (sel & 0x200) != 0
    } else if f.head_off > 0 {
        c.is_italic = (font_sfnt_u16(f.data, f.len, f.head_off + 44) & 2) != 0
    }
    // style_metrics().is_fixed_pitch: post.isFixedPitch.
    if f.post_off > 0 && f.post_len >= 16 { c.is_fixed_pitch = font_sfnt_u32(f.data, f.len, f.post_off + 12) != 0 }
    c.select_cmap()
    return c
}

pub fn ah_context_t.release(*self) {
    self.scratch.release()
}

// The subtable's own lookup (map_codepoint).
fn ah_context_t.lookup(*self, int cp):int {
    if self.cmap_off <= 0 { return 0 }
    var f = self.f
    f.cmap_off = self.cmap_off
    f.cmap_format = self.cmap_format
    return font_sfnt_glyph(f, cp) as int
}

// map_unicode: the glyph of `ch`, 0 when unmapped (map_with: Mac Roman
// encoding, then the Microsoft symbol fallback).
pub fn ah_context_t.map(*self, int ch):int {
    if self.cmap_off <= 0 { return 0 }
    var cp = ch
    // A codepoint Mac Roman cannot encode maps to nothing; only ASCII is
    // encoded here.
    if self.cmap_mac_roman && cp > 0x7f { return 0 }
    var gid = self.lookup(cp)
    if gid == 0 && self.cmap_symbol && cp <= 0xff { gid = self.lookup(0xf000 + cp) }
    return gid
}

// unicode_is_symbol.
pub fn ah_context_t.is_symbol(*self):bool { return self.cmap_off > 0 && self.cmap_symbol }

// for_each_mapping (Charmap::unicodes): every (codepoint, glyph) of the
// subtable in its order, glyph 0 left out.
pub fn ah_context_t.mappings(*self, ptr<vec<int>> chars, ptr<vec<int>> glyphs) {
    if self.cmap_off <= 0 { return }
    var f = self.f
    var off = self.cmap_off
    var fmt = self.cmap_format
    if self.cmap_mac_roman {
        var code = 0
        for code < 128 {
            var g = self.map(code)
            if g != 0 {
                (*chars).push(code)
                (*glyphs).push(g)
            }
            code += 1
        }
        return
    }
    if fmt == 4 {
        var seg2 = font_sfnt_u16(f.data, f.len, off + 6)
        if seg2 <= 0 { return }
        var seg = seg2 / 2
        var end_base = off + 14
        var start_base = end_base + seg2 + 2
        var cur_end = 0
        var i = 0
        for i < seg {
            var start = font_sfnt_u16(f.data, f.len, start_base + 2 * i)
            var end = font_sfnt_u16(f.data, f.len, end_base + 2 * i) + 1
            if i > 0 {
                if start < cur_end { start = cur_end }
                if end < cur_end { end = cur_end }
            }
            var cp = start
            for cp < end {
                var g = self.lookup(cp)
                if g != 0 {
                    (*chars).push(cp)
                    (*glyphs).push(g)
                }
                cp += 1
            }
            cur_end = end
            i += 1
        }
        return
    }
    if fmt == 12 || fmt == 13 {
        var groups = font_sfnt_u32(f.data, f.len, off + 12)
        // no more than the file has room for, whatever number it says
        var room = (f.len - off - 16) / 12
        if groups > room { groups = room }
        var prev_end = 0
        var i = 0
        for i < groups {
            var at = off + 16 + 12 * i
            var start = font_sfnt_u32(f.data, f.len, at)
            var end = font_sfnt_u32(f.data, f.len, at + 4) + 1
            var glyph0 = font_sfnt_u32(f.data, f.len, at + 8)
            if end > 0x110000 { end = 0x110000 }
            if fmt == 12 {
                var glyph_limit = f.num_glyphs - glyph0
                if glyph_limit < 0 { glyph_limit = 0 }
                if start + glyph_limit < end { end = start + glyph_limit }
            }
            if i > 0 {
                if start < prev_end { start = prev_end }
                if end < prev_end { end = prev_end }
            }
            var cp = start
            for cp < end {
                var g = glyph0
                // compute_glyph_id uses the group's own start code.
                if fmt == 12 { g = glyph0 + (cp - font_sfnt_u32(f.data, f.len, at)) }
                if g != 0 {
                    (*chars).push(cp)
                    (*glyphs).push(g)
                }
                cp += 1
            }
            prev_end = end
            i += 1
        }
        return
    }
    if fmt == 6 {
        var first = font_sfnt_u16(f.data, f.len, off + 6)
        var count = font_sfnt_u16(f.data, f.len, off + 8)
        var i = 0
        for i < count {
            var g = font_sfnt_u16(f.data, f.len, off + 10 + 2 * i)
            if g > 0 {
                (*chars).push(first + i)
                (*glyphs).push(g)
            }
            i += 1
        }
        return
    }
    if fmt == 0 {
        var code = 0
        for code < 256 {
            var g = font_sfnt_u8(f.data, f.len, off + 6 + code)
            if g > 0 {
                (*chars).push(code)
                (*glyphs).push(g)
            }
            code += 1
        }
    }
}

// advance_width: the horizontal advance at the context's location.
pub fn ah_context_t.advance_width(*self, int glyph):(bool, f32) {
    if glyph < 0 || glyph >= self.f.num_glyphs { return (false, 0.0 as f32) }
    return (true, font_var_advance(self.f, glyph as u16, self.coords))
}

// fill_outline: the glyph drawn in font units into `outline`, then
// analyzed. False when the glyph is missing or cannot be drawn.
pub fn ah_context_t.fill_outline(*self, int glyph, ptr<ah_outline_t> outline):bool {
    outline.clear()
    if glyph < 0 || glyph >= self.f.num_glyphs { return false }
    var scratch = &self.scratch
    var drawn = ah_glyf_draw_unscaled(self.f, self.coords, glyph, scratch)
    if !drawn[0] { return false }
    outline.units_per_em = self.units_per_em
    outline.advance = drawn[1]
    outline.fill_points(self.scratch)
    return outline.analyze_and_validate()
}

// draw_unscaled into the blue scan's buffer.
pub fn ah_context_t.draw_unscaled(*self, int glyph, ptr<ah_unscaled_buf_t> buf):bool {
    if glyph < 0 || glyph >= self.f.num_glyphs { return false }
    var scratch = &self.scratch
    var drawn = ah_glyf_draw_unscaled(self.f, self.coords, glyph, scratch)
    if !drawn[0] { return false }
    buf.fill_from(self.scratch)
    return true
}
