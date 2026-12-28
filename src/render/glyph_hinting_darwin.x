#!target darwin
mod render

// glyphs.rs GlyphCache::new: no hinting on Apple platforms, so nothing here may refer to use_hinting.
pub fn glyph_cache_t.use_platform_hinting(*self) { self.hinting = false }
