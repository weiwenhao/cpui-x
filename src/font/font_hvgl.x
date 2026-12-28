#!target linux, windows
mod font

// font_hvgl_darwin.x for the platforms without fonts of Apple: no table is read, and `hvgl_off` of a font is 0.

fn font_hvgl_readable(anyptr data, int off, int size):bool { return false }
fn font_hvgl_in(anyptr data, int len, u32 index):bool { return false }
fn font_hvgl_commands(font_sfnt_t f, u16 glyph, font_coords_t coords):font_sfnt_outline_units_t { return font_sfnt_outline_units_t{} }
fn font_hvgl_outline(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 skew):outline_glyph_option_t { return outline_glyph_option_t{} }
