mod font

import allocator as ac

// The outline of a glyph as its commands (text/outline.rs).

// zeno::Command as a flat tagged struct. Only the coordinate slots the kind
// uses are live: Move/Line use (x0,y0), Quad (x0,y0) control + (x1,y1) end,
// Cubic (x0,y0)+(x1,y1) controls + (x2,y2) end, Close none. Coordinates are
// in em, y down, from the start of the baseline (see outline.rs).
pub const OUTLINE_CMD_MOVE = 0
pub const OUTLINE_CMD_LINE = 1
pub const OUTLINE_CMD_QUAD = 2
pub const OUTLINE_CMD_CUBIC = 3
pub const OUTLINE_CMD_CLOSE = 4

pub type outline_command_t = struct {
    int kind
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    f32 x2
    f32 y2
}

pub fn outline_move(f32 x, f32 y):outline_command_t {
    return outline_command_t{kind: OUTLINE_CMD_MOVE, x0: x, y0: y}
}
pub fn outline_line(f32 x, f32 y):outline_command_t {
    return outline_command_t{kind: OUTLINE_CMD_LINE, x0: x, y0: y}
}
pub fn outline_quad(f32 cx, f32 cy, f32 x, f32 y):outline_command_t {
    return outline_command_t{kind: OUTLINE_CMD_QUAD, x0: cx, y0: cy, x1: x, y1: y}
}
pub fn outline_cubic(f32 c1x, f32 c1y, f32 c2x, f32 c2y, f32 x, f32 y):outline_command_t {
    return outline_command_t{kind: OUTLINE_CMD_CUBIC, x0: c1x, y0: c1y, x1: c2x, y1: c2y, x2: x, y2: y}
}
pub fn outline_close():outline_command_t {
    return outline_command_t{kind: OUTLINE_CMD_CLOSE}
}

// OutlineGlyph: commands in em and the horizontal advance in em.
pub type outline_glyph_t = struct {
    vec<outline_command_t> outline
    f32 advance
    // Commands already in pixels at the raster size (y down), as CFF
    // outlines are scaled through 26.6 (font_cff.x); not scaled again.
    bool pixels
}
pub type outline_glyph_option_t = struct {
    bool ok
    outline_glyph_t value
}

pub fn outline_glyph_make(vec<outline_command_t> outline, f32 advance):outline_glyph_t {
    return outline_glyph_t{outline: outline, advance: advance}
}

// OutlineMetrics in em, all positive.
pub type outline_metrics_t = struct {
    f32 ascent
    f32 descent
    f32 x_height
}

// Used when no requested font opens: ascent 0.8, descent 0.2, x-height 0.5.
pub fn outline_metrics_default():outline_metrics_t {
    return outline_metrics_t{ascent: 0.8 as f32, descent: 0.2 as f32, x_height: 0.5 as f32}
}

// OutlineMetrics::metrics uses the font's hhea/OS2 ascent and descent divided
// by units_per_em; x-height falls back to 0.5 when the OS/2 table has none.
// `descender_units` is the raw signed descender (usually negative), as skrifa
// reports it. Pure arithmetic strip of the metrics computation.
pub fn outline_metrics_from_units(f32 ascender_units, f32 descender_units, f32 x_height_units, f32 upem, bool has_x_height):outline_metrics_t {
    if upem <= (0.0 as f32) { return outline_metrics_default() }
    f32 xh = 0.5 as f32
    if has_x_height && x_height_units > (0.0 as f32) { xh = x_height_units / upem }
    return outline_metrics_t{ascent: ascender_units / upem, descent: (0.0 as f32) - descender_units / upem, x_height: xh}
}

// OutlineFont: the weight in hundreds (rounded and clamped by the resolver)
// plus italic. The requested FontSpec list itself stays in font_list/FontSet.
pub type outline_font_t = struct {
    u16 weight
    bool italic
    // The fonts, tried in order for each character; the platform's fallbacks follow, then the
    // font the system picks for it (outline_fonts.x).
    vec<font_spec_t> fonts
}
pub fn outline_font_new():outline_font_t {
    return outline_font_t{weight: font_weight_normal(), italic: false, fonts: vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0)}
}
pub fn outline_font_with_weight(outline_font_t font, u16 weight):outline_font_t {
    var f = font
    f.weight = weight
    return f
}
pub fn outline_font_bold(outline_font_t font):outline_font_t {
    return outline_font_with_weight(font, font_weight_bold())
}
pub fn outline_font_italic(outline_font_t font):outline_font_t {
    var f = font
    f.italic = true
    return f
}

// outline.rs::Inner::first: weights are rounded to a hundred after clamping
// to 100..=900 (weights come from untrusted files).
pub fn outline_font_round_weight(u16 weight):u16 {
    var w = weight as int
    if w < 100 { w = 100 }
    if w > 900 { w = 900 }
    return (((w + 50) / 100) * 100) as u16
}

// outline.rs::Inner::outline map: font units, y up -> em, y down, with a
// synthesized-italic shear of 0.25 (about 14 degrees) when `fake_italic`.
pub fn outline_map_point(f32 x, f32 y, f32 upem, f32 skew):(f32, f32) {
    if upem <= (0.0 as f32) { return (0.0 as f32, 0.0 as f32) }
    f32 mx = (x + y * skew) / upem
    f32 my = ((0.0 as f32) - y) / upem
    return (mx, my)
}

// Transforms a path in font units to em/y-down, shearing for a fake italic.
pub fn outline_transform_commands(vec<outline_command_t> commands, f32 upem, f32 skew):vec<outline_command_t> {
    var out = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, commands.len())
    var i = 0
    for i < commands.len() {
        var c = commands[i]
        if c.kind == OUTLINE_CMD_CLOSE {
            out[i] = outline_close()
        } else if c.kind == OUTLINE_CMD_MOVE || c.kind == OUTLINE_CMD_LINE {
            var p = outline_map_point(c.x0, c.y0, upem, skew)
            c.x0 = p[0]
            c.y0 = p[1]
            out[i] = c
        } else if c.kind == OUTLINE_CMD_QUAD {
            var a = outline_map_point(c.x0, c.y0, upem, skew)
            var p2 = outline_map_point(c.x1, c.y1, upem, skew)
            c.x0 = a[0]
            c.y0 = a[1]
            c.x1 = p2[0]
            c.y1 = p2[1]
            out[i] = c
        } else {
            var a2 = outline_map_point(c.x0, c.y0, upem, skew)
            var b = outline_map_point(c.x1, c.y1, upem, skew)
            var p3 = outline_map_point(c.x2, c.y2, upem, skew)
            c.x0 = a2[0]
            c.y0 = a2[1]
            c.x1 = b[0]
            c.y1 = b[1]
            c.x2 = p3[0]
            c.y2 = p3[1]
            out[i] = c
        }
        i += 1
    }
    return out
}

// Builds an OutlineGlyph from a path already in font units (y up) and the
// horizontal advance in font units.
pub fn outline_glyph_from_units(vec<outline_command_t> commands_units, f32 advance_units, f32 upem, f32 skew):outline_glyph_option_t {
    if upem <= (0.0 as f32) { return outline_glyph_option_t{} }
    var mapped = outline_transform_commands(commands_units, upem, skew)
    return outline_glyph_option_t{ok: true, value: outline_glyph_t{outline: mapped, advance: advance_units / upem}}
}

// outline_glyph_from_units of commands made for it, which it frees.
fn outline_glyph_of_units(vec<outline_command_t> commands_units, f32 advance_units, f32 upem, f32 skew):outline_glyph_option_t {
    var got = outline_glyph_from_units(commands_units, advance_units, upem, skew)
    commands_units.deinit()
    return got
}

// Soft limit of the outline cache in bytes (outline.rs GLYPH_CACHE_BYTES).
pub fn outline_cache_bytes_limit():int { return 8388608 }
// Maximum lookups remembered; clearing faces/outlines when exceeded.
pub fn outline_cache_max_lookups():int { return 256 }
// Maximum characters whose system fallback font is remembered.
pub fn outline_cache_max_system_chars():int { return 1024 }

// The outline of `glyph` at `coords` in em, y down, from the table the font has it in: glyf before CFF2 and CFF, as
// read-fonts has it, then hvgl.
pub fn font_outline_at(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 skew):outline_glyph_option_t {
    if f.hvgl_off > 0 { return font_hvgl_outline(f, glyph, coords, skew) }
    if (f.cff_off > 0 || f.cff2_off > 0) && (f.glyf_off <= 0 || f.loca_off <= 0) { return font_cff_outline_at(f, glyph, coords, skew) }
    return font_var_outline(f, glyph, coords, skew)
}
