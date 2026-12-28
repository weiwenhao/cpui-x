mod render

import libc
import cpui.src.font.{text_bold_ratio}

// Pure helpers from cpui-render/src/text/glyphs.rs: cache constants, GlyphKey,
// squeeze_for, widening, and gasp grid_fits_at.
pub fn glyph_cache_bytes():int { return 2097152 }

// Fields in the order Rust lays GlyphKey out (largest first), raster as its three bytes: 20 bytes, not 48.
pub type glyph_key_t = struct {
    u32 size
    u16 glyph
    u16 fit
    u8 slot
    u8 subpixel
    bool oblique
    u8 widen
    u8 squeeze
    bool dark
    u8 raster
    u8 raster_order
    u8 raster_filter
    bool hinted
}

// Sixteenths to narrow by so room of width is enough, at least 1 and at most MAX_SQUEEZE.
pub fn glyph_squeeze_for(i32 room, i32 width):u8 {
    var missing = (1.0 as f32) - (room as f32) / (width as f32)
    var v = libc.ceilf(missing * (16.0 as f32)) as i32
    if v < 1 { v = 1 }
    if v > 5 { v = 5 }
    return v as u8
}

// Stroke widening share for weight units in hundreds.
pub fn glyph_widening(u8 hundreds):f32 {
    return (hundreds as f32) * text_bold_ratio() / (3.0 as f32)
}

fn glyph_gasp_u16(anyptr p, int len, int at):int {
    if at < 0 || at + 2 > len { return -1 }
    var a = *( (p as int + at) as anyptr as ptr<u8> ) as int
    var b = *( (p as int + at + 1) as anyptr as ptr<u8> ) as int
    return (a << 8) | b
}

pub fn glyph_grid_fits_at(anyptr gasp, int len, u32 ppem_in):bool {
    if len < 4 { return true }
    var version = glyph_gasp_u16(gasp, len, 0)
    var count = glyph_gasp_u16(gasp, len, 2)
    if version < 0 || count < 0 { return true }
    var bit = 1
    if version != 0 { bit = 4 }
    var i = 0
    for i < count {
        var max = glyph_gasp_u16(gasp, len, 4 + 4 * i)
        var behavior = glyph_gasp_u16(gasp, len, 6 + 4 * i)
        if max < 0 || behavior < 0 { break }
        if ppem_in <= (max as u32) { return (behavior & bit) != 0 }
        i += 1
    }
    return true
}
