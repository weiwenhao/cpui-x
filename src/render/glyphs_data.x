mod render

import allocator as ac

// Data structs from cpui-render/src/text/glyphs.rs: GlyphFormat tags, Shaped
// emoji-sequence glyph run (advance = max(pen+dx+advance)), Resolved glyph.
pub const GLYPH_FORMAT_COVERAGE = 0
pub const GLYPH_FORMAT_SUBPIXEL = 1
pub const GLYPH_FORMAT_COLOR = 2
pub fn glyph_sequence_entries():int { return 1024 }
pub fn glyph_optical_entries():int { return 256 }

pub type shaped_glyph_pos_t = struct {
    u16 id
    f32 dx
    f32 dy
    f32 advance
}
pub type shaped_glyphs_t = struct {
    u8 slot
    vec<shaped_glyph_pos_t> glyphs
}
pub fn shaped_glyphs_new():shaped_glyphs_t {
    return shaped_glyphs_t{glyphs: vec<shaped_glyph_pos_t>.alloc(&ac.heap, shaped_glyph_pos_t{}, 0)}
}
pub fn shaped_glyphs_t.advance(self):f32 {
    var pen = 0.0 as f32
    var right = 0.0 as f32
    var i = 0
    for i < self.glyphs.len() {
        var g = self.glyphs[i]
        var edge = pen + g.dx + g.advance
        if edge > right { right = edge }
        pen += g.advance
        i += 1
    }
    return right
}
pub type resolved_glyph_t = struct {
    u8 slot
    u16 glyph
    f32 advance
    f32 font_advance
    u8 widen
}
