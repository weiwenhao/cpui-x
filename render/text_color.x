mod render

import libc
import allocator as ac

// frame.rs is_light_ink: whether `color` has light Rec. 709 luminance (typically drawn on a dark
// surface). GlyphKey.dark of a glyph drawn in `color`, faded: it picks the coverage table.
pub fn text_is_light_ink(color_t color):bool {
    f32 lum = (0.2126 as f32) * color.r + (0.7152 as f32) * color.g + (0.0722 as f32) * color.b
    return lum >= (0.5 as f32)
}

// Coverage table (renderer.rs gammas_for): a higher exponent thickens text. Returns a 256-byte
// vec; `dark` (GlyphKey.dark, light ink) picks 1.25, dark ink 1.1.
pub fn text_gamma_table_dark(bool dark):vec<u8> {
    f32 exponent = 1.1 as f32
    if dark { exponent = 1.25 as f32 }
    return text_gamma_table_of(exponent)
}

// The coverage table of `exponent`: entry i is (1 - (1 - i/255)^exponent) * 255, rounded.
fn text_gamma_table_of(f32 exponent):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 256)
    var i = 0
    for i < 256 {
        var coverage = (i as f32) / (255.0 as f32)
        f32 one = 1.0 as f32
        f32 v = (one - libc.powf(one - coverage, exponent)) * (255.0 as f32) + (0.5 as f32)
        out[i] = v as u8
        i += 1
    }
    return out
}

// renderer.rs gammas_for: both coverage tables, dark ink (1.1) then light ink (1.25), with a
// ClearType `contrast` (1000..=2200, Windows default 1400) when `has` scaling the base exponents
// in proportion, so that stock Windows matches the defaults.
pub fn text_gamma_tables_for(bool has, u16 contrast):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 512)
    var t = 0
    for t < 2 {
        f32 base = 1.1 as f32
        if t == 1 { base = 1.25 as f32 }
        var exponent = base
        if has {
            var value = contrast as f32
            if value < 1000.0 { value = 1000.0 }
            if value > 2200.0 { value = 2200.0 }
            exponent = base * (value / (1400.0 as f32))
            if exponent < (0.85 as f32) { exponent = 0.85 as f32 }
            if exponent > (2.2 as f32) { exponent = 2.2 as f32 }
        }
        var table = text_gamma_table_of(exponent)
        var i = 0
        for i < 256 {
            out[t * 256 + i] = table[i]
            i += 1
        }
        table.deinit()
        t += 1
    }
    return out
}

// Maps `len` coverage bytes at `data` in place through the table of `tables` (512 bytes, from
// text_gamma_tables_for) that GlyphKey.dark selects.
pub fn text_gamma_apply_tables(anyptr tables, bool dark, anyptr data, int len) {
    var table = tables as int
    if dark { table += 256 }
    var at = data as int
    var j = 0
    for j < len {
        var p = (at + j) as anyptr as ptr<u8>
        *p = *((table + (*p as int)) as anyptr as ptr<u8>)
        j += 1
    }
}

// Both tables of text_gamma_table_dark, light then dark, built on first use:
// renderer.rs computes its table once and GlyphCache::get maps every new glyph
// through it, so inserting a glyph computes no powers.
anyptr g_text_gamma_tables = null

// Maps `len` coverage bytes at `data` in place through the table GlyphKey.dark
// selects.
pub fn text_gamma_apply(bool dark, anyptr data, int len) {
    if g_text_gamma_tables == null {
        var tables = vec<u8>.alloc(&ac.heap, 0, 512)
        var light = text_gamma_table_dark(false)
        var heavy = text_gamma_table_dark(true)
        var i = 0
        for i < 256 {
            tables[i] = light[i]
            tables[256 + i] = heavy[i]
            i += 1
        }
        light.deinit()
        heavy.deinit()
        g_text_gamma_tables = &tables[0] as anyptr
    }
    var table = g_text_gamma_tables as int
    if dark { table += 256 }
    var at = data as int
    var j = 0
    for j < len {
        var p = (at + j) as anyptr as ptr<u8>
        *p = *((table + (*p as int)) as anyptr as ptr<u8>)
        j += 1
    }
}
