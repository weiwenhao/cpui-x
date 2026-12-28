mod render

// Synthesized italic of the system text path: font.rs Fonts::is_italic_slot and frame.rs
// Frame::slanted / draw_glyphs. A line laid out in italic (text_system_layout_style) marks the
// glyphs to slant, line_glyph_t.oblique, which drawing and rasterizing key their sprites by.

// Fonts::is_italic_slot: `slot` holds italic glyphs: a font's own italic or a weight derived
// from one.
pub fn font_system_t.is_italic_slot(*self, u8 slot):bool {
    var i = 0
    for i < self.italics.len() {
        if self.italics[i].italic == slot { return true }
        i += 1
    }
    var sid = slot as int
    return sid < self.slots.len() && self.slots[sid].has_loaded && self.slots[sid].slanted
}

// Whether glyphs of `slot` lean when italic is asked for: upright fonts, so that fallback fonts
// lean with the rest of the line, but not color emoji (frame.rs draw_glyphs).
pub fn font_system_t.slanted_slot(*self, u8 slot):bool {
    return !self.is_emoji_slot(slot) && !self.is_italic_slot(slot)
}
