mod render

import allocator as ac
import cpui.src.font.{font_system_t, outline_glyph_option_t}

// The outlines a frame has drawn glyphs of. A line has a letter at up to four parts of a pixel, and a frame in several
// colors: each is a sprite of its own, and all of one outline, which takes longer to hint than to fill. Freed at the end
// of the frame.

type glyph_outline_kept_t = struct {
    bool has
    // GlyphKey: slot, glyph and whether hinted, with the optical size and the pixels per em.
    u64 glyph
    u32 size
    outline_glyph_option_t outline
}

// A power of two. The first frames of the screens of benchmark/screens.x have 27 to 120 outlines.
const GLYPH_OUTLINES = 64

pub type glyph_outlines_t = struct {
    [glyph_outline_kept_t; 64] kept
}

// The outline of `key`'s glyph (outline_drawn), which stays with the cache.
fn glyph_cache_t.outline_of(*self, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px):outline_glyph_option_t {
    var size = f32_bits(size_px)
    var sid = key.slot as int
    // The same at every size.
    if sid < system.slots.len() && system.slots[sid].has_loaded && system.slots[sid].sfnt.hvgl_off > 0 { size = 0 }
    var glyph = (key.glyph as u64) | ((key.slot as u64) << 16) | (((optical as u16) as u64) << 24)
    if key.hinted { glyph = glyph | ((1 as u64) << 40) }
    if self.outlines == null { self.outlines = ac.new(glyph_outlines_t{}) }
    var at = text_cache_mix(glyph, size as u64) & ((GLYPH_OUTLINES - 1) as u64)
    var kept = &self.outlines.kept[at as int]
    if kept.has {
        if kept.glyph == glyph && kept.size == size { return kept.outline }
        kept.outline.value.outline.deinit()
    }
    *kept = glyph_outline_kept_t{has: true, glyph: glyph, size: size, outline: self.outline_drawn(system, key, optical, size_px)}
    return kept.outline
}

fn glyph_cache_t.free_outlines(*self):void {
    if self.outlines == null { return }
    for i in 0..GLYPH_OUTLINES {
        if self.outlines.kept[i].has { self.outlines.kept[i].outline.value.outline.deinit() }
    }
    ac.free(self.outlines)
    self.outlines = null
    outline_scratch_free()
}
