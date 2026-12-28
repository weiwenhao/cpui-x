mod render

import libc
import allocator as ac

// The values a shaped line is measured with (text/line.rs), and glyph outlines: their commands, and rasterizing them
// (text/outline.rs). Shaping itself is ot_run.x and the files it names.

// Settings derives PartialEq/Eq/Hash in Rust; the plan cache compares each field.
pub fn shaper_settings_eq(shaper_settings_t a, shaper_settings_t b):bool {
    return a.slot == b.slot && a.optical == b.optical && a.script == b.script && a.rtl == b.rtl && a.ligatures == b.ligatures && a.tabular == b.tabular && a.kerning == b.kerning && font_features_equal(a.features, b.features)
}

// The glyphs and positions shaping gives for one buffer.
pub type shaper_glyph_info_t = struct {
    u16 id
    u32 cluster
    int codepoint
}
pub type shaper_glyph_position_t = struct {
    i32 advance
    i32 x_offset
    i32 y_offset
}

// ---------------------------------------------------------------------------
// Line measurement APIs (text/line.rs)
// ---------------------------------------------------------------------------
// Measures a byte range of an LTR shaped line: the cut spans from where the
// cluster at `start` is placed to where the one at `end` is placed. For
// right-to-left lines callers shape the range alone (as Rust's range_line does).
pub fn shaped_line_t.measure_range(self, int start, int end):f32 {
    var c = self.cut(start, end)
    return c.end - c.start
}

fn text_scalar_count(string text, int start, int end):int {
    var n = 0
    var i = start
    for i < end {
        var b = text[i]
        if (b & 192) != 128 { n += 1 }
        i += 1
    }
    return n
}

fn text_scalar_starts(string text, int start, int end):vec<int> {
    var n = text_scalar_count(text, start, end)
    var out = vec<int>.alloc(&ac.heap, 0, n)
    var k = 0
    var i = start
    for i < end {
        var b = text[i]
        if (b & 192) != 128 {
            if k < n { out[k] = i }
            k += 1
        }
        i += 1
    }
    return out
}

// Port of the RangeLine::Cut branch of GlyphCache::fill_advances: each
// character entry gets the cluster's advance from its pen to the next
// cluster's pen (the line width for the last one). A ligature's advance goes
// to its first character and the later characters stay 0. Returns a vec with
// one entry per UTF-8 scalar in the whole text.
pub fn shaped_line_t.char_advances(self, string text):vec<f32> {
    var n = text_scalar_count(text, 0, text.len())
    var entries = vec<f32>.alloc(&ac.heap, 0.0 as f32, n)
    var starts = text_scalar_starts(text, 0, text.len())
    var c = self.cut(0, text.len())
    var index = 0
    var i = c.cluster_start
    for i < c.cluster_end {
        var cluster = self.clusters[i]
        for index < n && starts[index] < (cluster.start as int) {
            index += 1
        }
        var next = self.width
        if i + 1 < self.clusters.len() { next = self.clusters[i + 1].pen }
        if index < n { entries[index] = entries[index] + (next - cluster.pen) }
        i += 1
    }
    return entries
}

// ---------------------------------------------------------------------------
// Outline types (text/outline.rs)
// ---------------------------------------------------------------------------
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

// ---------------------------------------------------------------------------
// Software outline rasterizer (glyphs.rs rasterize_mask / mask / embolden)
// ---------------------------------------------------------------------------
// Coverage rasterizer for glyph outlines expressed as the outline types above
// (em, y down). It ports the geometry stages of glyphs.rs:
//   * size_px scaling and the point transform `x = x * squeeze + y * slant`
//     (glyphs.rs rasterize_mask), with slant = tan(OBLIQUE_DEGREES) for
//     synthesized oblique and squeeze from key.squeeze or key.fit/advance;
//   * subpixel x offset in quarter pixels, added after the transform;
//   * FILL: the shared zeno 0.3.3 analytic fixed-point area/cover rasterizer
//     in render/zeno_raster.x (direct port of zeno Rasterizer / Mask). Bounds
//     use all transformed bezier control points as zeno BoundsBuilder does;
//     curves subdivide with zeno's own quad/cubic fixed-point thresholds.
//     NonZero coverage is zeno's `area >> 9` mapping (no supersampling).
//   * widened fills: fill mask unioned (max) with a zeno Stroke(miter join,
//     miter limit 4, butt caps) mask, per glyphs.rs embolden. render/zeno_stroke.x
//     zeno_stroke_outline is used; the stroke is built before the subpixel
//     stripe scale so Stroke.scale=true matches CPUI's anisotropic transform.
//     No supersampling remains in glyph rasterization; params.supersample is
//     accepted only for API compatibility and has no effect.
//
// REMAINING SIMPLIFICATIONS (not CPUI-exact):
//  - face.embolden (font-driven synthetic weight beyond glyph_widening) is not
//    modelled; only widen from the key is stroked.
//  - Hinting: a GlyphKey.hinted glyph runs the TrueType font's instructions
//    (render/glyf_hint*.x) or the CFF hinter (render/font_cff_hint.x), kept
//    per size in render/glyph_scalers.x as skrifa's ScalerFont. A TrueType
//    font without instructions, which skrifa autohints, still draws unhinted.
//  - Subpixel LCD: outline_rasterize_subpixel ports glyphs.rs rasterize_subpixel
//    (3x resolution across RGB/BGR stripes, vertical or horizontal, then
//    antialias.subpixel_mask with Default/Light/None LCD filters) and returns
//    GLYPH_FORMAT_SUBPIXEL (3 bytes per pixel). outline_rasterize itself is
//    the grayscale/coverage entry point.
//  - Colour glyphs are handled before this outline path by
//    render/color_glyph.x: COLR v0 solid layers + CPAL palette, and sbix PNG
//    strikes, composited to GLYPH_FORMAT_COLOR. COLR v1 paint graphs,
//    CBDT/EBLC bitmaps and SVG glyphs are not produced here. Monochrome
//    thresholding is applied in the glyph cache before CPUI's gamma table
//    (text_gamma_table_dark by key.dark, also applied to subpixel channels).
//  - Outline ink bounds: outline_ink_x_bounds evaluates exact quadratic/cubic
//    x extrema (derivative roots) for squeeze/blank classification; skrifa's
//    glyph_metrics.extents also accounts for variable-font/format bbox rules.
//  - A native outline parser (skrifa/ttf parser) feeds OutlineGlyph directly;
//    no parser is required by this module and synthetic paths exercise the
//    same entry points.

pub type outline_raster_point_t = struct {
    f32 x
    f32 y
}

// Rasterization parameters mirroring the fields of GlyphKey that affect the
// coverage mask (glyphs.rs rasterize_mask), plus the supersampling factor.
// `size_px` is the physical pixel size, `advance_px` the unscaled physical
// advance of the glyph (only used when `fit != 0`). `supersample` is clamped
// to 1..=8; 4 is the default (16 samples per pixel).
pub type outline_raster_params_t = struct {
    f32 size_px
    u8 subpixel
    bool oblique
    u8 widen
    u8 squeeze
    u16 fit
    f32 advance_px
    int supersample
    // Face::embolden: widening for weight the font cannot reach, added to
    // the synthesized `widen`.
    f32 embolden
}

// glyphs.rs rasterize_mask: total widening in physical pixels, weight the
// font lacks plus synthesized bold.
pub fn outline_raster_widen_px(outline_raster_params_t params):f32 {
    return params.size_px * (params.embolden + glyph_widening(params.widen))
}

pub const OUTLINE_RASTER_EMPTY = 0
pub const OUTLINE_RASTER_OK = 1

pub type outline_raster_mask_t = struct {
    int width
    int height
    int left
    int top
    vec<u8> data
}

// int status (not a bool field) to stay clear of the Windows sret/setcc bug.
pub type outline_raster_result_t = struct {
    int status
    glyph_sprite_t sprite
}

pub fn outline_raster_params_default(f32 size_px):outline_raster_params_t {
    return outline_raster_params_t{size_px: size_px, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, advance_px: 0.0, supersample: 4}
}

// Builds the rasterization parameters from a GlyphKey, as GlyphCache::get
// would hand them to rasterize_mask.
pub fn outline_raster_params_for_key(glyph_key_t key, f32 size_px, f32 advance_px):outline_raster_params_t {
    return outline_raster_params_t{size_px: size_px, subpixel: key.subpixel, oblique: key.oblique, widen: key.widen, squeeze: key.squeeze, fit: key.fit, advance_px: advance_px, supersample: 4}
}

type outline_raster_affine_t = struct {
    f32 scale
    f32 slant
    f32 squeeze
    f32 dx
}

fn outline_raster_finite(f32 v):bool {
    if v != v { return false }
    if v > (1.0e30 as f32) || v < (-1.0e30 as f32) { return false }
    return true
}

// glyphs.rs rasterize_mask: slant = tan(OBLIQUE_DEGREES) for oblique;
// squeeze = 1 - squeeze/16, or fit / advance when a fit width is requested.
fn outline_raster_affine(outline_raster_params_t p):outline_raster_affine_t {
    var slant = 0.0 as f32
    if p.oblique {
        var deg = text_oblique_degrees()
        slant = libc.tanf(deg * (3.141592653589793 as f32) / (180.0 as f32))
    }
    var squeeze = 1.0 as f32
    if p.fit != (0 as u16) {
        if p.advance_px > (0.0 as f32) { squeeze = (p.fit as f32) / p.advance_px }
    } else {
        squeeze = 1.0 as f32 - ((p.squeeze as f32) / (16.0 as f32))
    }
    var dx = (p.subpixel as f32) / (4.0 as f32)
    return outline_raster_affine_t{scale: p.size_px, slant: slant, squeeze: squeeze, dx: dx}
}

// The point transform of `glyph`: an outline already in pixels is not
// scaled again.
fn outline_raster_affine_of(outline_glyph_t glyph, outline_raster_params_t p):outline_raster_affine_t {
    var a = outline_raster_affine(p)
    if glyph.pixels { a.scale = 1.0 as f32 }
    return a
}

// Maps an outline point (em, y down from the baseline) to pixel space (y up),
// applying the squeeze/shear transform of rasterize_mask and the subpixel
// offset. The order matches Rust: outline -> scale to px -> x' = x*squeeze +
// y*slant -> offset x by subpixel/4.
fn outline_raster_map(f32 x, f32 y, outline_raster_affine_t a):outline_raster_point_t {
    var py = (0.0 as f32) - y * a.scale
    var px = x * a.scale
    return outline_raster_point_t{x: px * a.squeeze + py * a.slant + a.dx, y: py}
}

// Exact ink x bounds in em (for punctuation blank classification: CPUI uses
// skrifa glyph_metrics().extents x_bearing/width). Instead of flattening and
// taking sampled edge endpoints, evaluate the true quadratic/cubic x extrema
// (derivative roots) together with segment endpoints. Returns (0,0) when the
// path has no drawing segment.
fn outline_ink_x_add(f32 x, ptr<f32> lo, ptr<f32> hi, ptr<bool> has):void {
    if !(*has) {
        *lo = x
        *hi = x
        *has = true
        return
    }
    if x < *lo { *lo = x }
    if x > *hi { *hi = x }
}

fn outline_ink_quad_x(f32 x0, f32 cx, f32 x1, ptr<f32> lo, ptr<f32> hi, ptr<bool> has):void {
    outline_ink_x_add(x0, lo, hi, has)
    outline_ink_x_add(x1, lo, hi, has)
    var a = x1 - (2.0 as f32) * cx + x0
    var b = cx - x0
    if a != (0.0 as f32) {
        var t = (0.0 as f32) - b / a
        if t > (0.0 as f32) && t < (1.0 as f32) {
            var mt = (1.0 as f32) - t
            var x = mt * mt * x0 + (2.0 as f32) * mt * t * cx + t * t * x1
            outline_ink_x_add(x, lo, hi, has)
        }
    }
}

fn outline_ink_cubic_x(f32 x0, f32 c1, f32 c2, f32 x3, ptr<f32> lo, ptr<f32> hi, ptr<bool> has):void {
    outline_ink_x_add(x0, lo, hi, has)
    outline_ink_x_add(x3, lo, hi, has)
    var a = (0.0 as f32) - x0 + (3.0 as f32) * c1 - (3.0 as f32) * c2 + x3
    var b = (2.0 as f32) * (x0 - (2.0 as f32) * c1 + c2)
    var c = c1 - x0
    if libc.fabsf(a) < (1.0e-12 as f32) {
        if libc.fabsf(b) > (1.0e-12 as f32) {
            var t0 = (0.0 as f32) - c / b
            if t0 > (0.0 as f32) && t0 < (1.0 as f32) {
                var mt0 = (1.0 as f32) - t0
                var xx0 = mt0 * mt0 * mt0 * x0 + (3.0 as f32) * mt0 * mt0 * t0 * c1 + (3.0 as f32) * mt0 * t0 * t0 * c2 + t0 * t0 * t0 * x3
                outline_ink_x_add(xx0, lo, hi, has)
            }
        }
        return
    }
    var disc = b * b - (4.0 as f32) * a * c
    if disc < (0.0 as f32) { return }
    var sq = libc.sqrtf(disc)
    var t1 = ((0.0 as f32) - b + sq) / ((2.0 as f32) * a)
    var t2 = ((0.0 as f32) - b - sq) / ((2.0 as f32) * a)
    if t1 > (0.0 as f32) && t1 < (1.0 as f32) {
        var mt1 = (1.0 as f32) - t1
        var xx1 = mt1 * mt1 * mt1 * x0 + (3.0 as f32) * mt1 * mt1 * t1 * c1 + (3.0 as f32) * mt1 * t1 * t1 * c2 + t1 * t1 * t1 * x3
        outline_ink_x_add(xx1, lo, hi, has)
    }
    if t2 > (0.0 as f32) && t2 < (1.0 as f32) {
        var mt2 = (1.0 as f32) - t2
        var xx2 = mt2 * mt2 * mt2 * x0 + (3.0 as f32) * mt2 * mt2 * t2 * c1 + (3.0 as f32) * mt2 * t2 * t2 * c2 + t2 * t2 * t2 * x3
        outline_ink_x_add(xx2, lo, hi, has)
    }
}

pub fn outline_ink_x_bounds(outline_glyph_t glyph):(f32, f32) {
    var lo = 0.0 as f32
    var hi = 0.0 as f32
    var has = false
    var has_cur = false
    var curx = 0.0 as f32
    var cury = 0.0 as f32
    var startx = 0.0 as f32
    var starty = 0.0 as f32
    var i = 0
    for i < glyph.outline.len() {
        var c = glyph.outline[i]
        if c.kind == OUTLINE_CMD_MOVE {
            curx = c.x0
            cury = c.y0
            startx = curx
            starty = cury
            has_cur = true
        } else if c.kind == OUTLINE_CMD_LINE {
            if !has_cur {
                curx = c.x0
                cury = c.y0
                startx = curx
                starty = cury
                has_cur = true
            } else {
                outline_ink_x_add(curx, &lo, &hi, &has)
                outline_ink_x_add(c.x0, &lo, &hi, &has)
                curx = c.x0
                cury = c.y0
            }
        } else if c.kind == OUTLINE_CMD_QUAD {
            if !has_cur {
                curx = c.x1
                cury = c.y1
                startx = curx
                starty = cury
                has_cur = true
            } else {
                outline_ink_quad_x(curx, c.x0, c.x1, &lo, &hi, &has)
                curx = c.x1
                cury = c.y1
            }
        } else if c.kind == OUTLINE_CMD_CUBIC {
            if !has_cur {
                curx = c.x2
                cury = c.y2
                startx = curx
                starty = cury
                has_cur = true
            } else {
                outline_ink_cubic_x(curx, c.x0, c.x1, c.x2, &lo, &hi, &has)
                curx = c.x2
                cury = c.y2
            }
        } else if c.kind == OUTLINE_CMD_CLOSE {
            if has_cur {
                outline_ink_x_add(curx, &lo, &hi, &has)
                outline_ink_x_add(startx, &lo, &hi, &has)
                curx = startx
                cury = starty
            }
        }
        i += 1
    }
    if !has { return (0.0 as f32, 0.0 as f32) }
    return (lo, hi)
}

// merge_coverage by maximum over the union placement: used to merge the fill
// and stroke masks of the embolden pass without coordinate drift.
fn outline_raster_mask_merge(outline_raster_mask_t a, outline_raster_mask_t b):outline_raster_mask_t {
    if a.width == 0 || a.height == 0 { return b }
    if b.width == 0 || b.height == 0 { return a }
    var left = a.left
    if b.left < left { left = b.left }
    var right = a.left + a.width
    if b.left + b.width > right { right = b.left + b.width }
    var top = a.top
    if b.top > top { top = b.top }
    var bottom = a.top - a.height
    if b.top - b.height < bottom { bottom = b.top - b.height }
    var w = right - left
    var h = top - bottom
    var data = vec<u8>.alloc(&ac.heap, 0, w * h)
    var row = 0
    for row < a.height {
        var dx = a.left - left
        var dy = top - a.top + row
        var col = 0
        for col < a.width {
            data[dy * w + dx + col] = a.data[row * a.width + col]
            col += 1
        }
        row += 1
    }
    row = 0
    for row < b.height {
        var dx2 = b.left - left
        var dy2 = top - b.top + row
        var col2 = 0
        for col2 < b.width {
            var at = dy2 * w + dx2 + col2
            var val = b.data[row * b.width + col2]
            if val > data[at] { data[at] = val }
            col2 += 1
        }
        row += 1
    }
    return outline_raster_mask_t{width: w, height: h, left: left, top: top, data: data}
}

// Rasterizes `glyph` (em, y down) to coverage. Returns status
// OUTLINE_RASTER_OK with a GLYPH_FORMAT_COVERAGE sprite, or
// OUTLINE_RASTER_EMPTY for an empty/degenerate/oversized path or non-positive
// size. Bounds are clamped to 8192 px per side.
// ---------------------------------------------------------------------------
// Glyph fill via the shared zeno_raster.x analytic kernel (CPUI glyphs.rs mask)
// ---------------------------------------------------------------------------
// CPUI glyphs.rs calls zeno's `Mask::render` (Style::Fill(NonZero)) for the
// fill mask. render/zeno_raster.x ports that kernel (24.8 fixed-point signed
// area/cover cell accumulation, zeno's quad/cubic fixed-point subdivision).
// Here the transformed glyph path (outline_raster_map: scale, squeeze/shear,
// subpixel dx; y up) is converted to a top-left path in mask pixel coordinates
// (x-left, top-y) and fed to zeno_fill_path_mask at scale 1. Bounds include
// bezier control points, as zeno's BoundsBuilder does. Supersampling is NOT
// used for fills; `params.supersample` only remains for the embolden stroke
// fallback until a zeno Stroke port is wired.
fn outline_raster_map_scaled(f32 x, f32 y, outline_raster_affine_t a, f32 sx, f32 sy):outline_raster_point_t {
    var p = outline_raster_map(x, y, a)
    return outline_raster_point_t{x: p.x * sx, y: p.y * sy}
}

// Bounds over transformed bezier control points (zeno BoundsBuilder), with
// the optional subpixel rasterize_subpixel transform scale (sx,sy).
fn outline_raster_fill_bounds(outline_glyph_t glyph, outline_raster_affine_t a, f32 sx, f32 sy):(f32, f32, f32, f32, bool) {
    var minx = (1.0e30 as f32)
    var maxx = (0.0 as f32) - (1.0e30 as f32)
    var miny = (1.0e30 as f32)
    var maxy = (0.0 as f32) - (1.0e30 as f32)
    var has_point = false
    var has_draw = false
    var i = 0
    for i < glyph.outline.len() {
        var c = glyph.outline[i]
        if c.kind == OUTLINE_CMD_MOVE || c.kind == OUTLINE_CMD_LINE || c.kind == OUTLINE_CMD_QUAD || c.kind == OUTLINE_CMD_CUBIC {
            var p0 = outline_raster_map_scaled(c.x0, c.y0, a, sx, sy)
            if p0.x < minx { minx = p0.x }
            if p0.x > maxx { maxx = p0.x }
            if p0.y < miny { miny = p0.y }
            if p0.y > maxy { maxy = p0.y }
            has_point = true
            if c.kind != OUTLINE_CMD_MOVE { has_draw = true }
            if c.kind == OUTLINE_CMD_QUAD {
                var p1 = outline_raster_map_scaled(c.x1, c.y1, a, sx, sy)
                if p1.x < minx { minx = p1.x }
                if p1.x > maxx { maxx = p1.x }
                if p1.y < miny { miny = p1.y }
                if p1.y > maxy { maxy = p1.y }
            } else if c.kind == OUTLINE_CMD_CUBIC {
                var q1 = outline_raster_map_scaled(c.x1, c.y1, a, sx, sy)
                if q1.x < minx { minx = q1.x }
                if q1.x > maxx { maxx = q1.x }
                if q1.y < miny { miny = q1.y }
                if q1.y > maxy { maxy = q1.y }
                var q2 = outline_raster_map_scaled(c.x2, c.y2, a, sx, sy)
                if q2.x < minx { minx = q2.x }
                if q2.x > maxx { maxx = q2.x }
                if q2.y < miny { miny = q2.y }
                if q2.y > maxy { maxy = q2.y }
            }
        }
        i += 1
    }
    return (minx, maxx, miny, maxy, has_point && has_draw)
}

fn outline_rasterize_fill_analytic_scaled(outline_glyph_t glyph, outline_raster_params_t params, f32 sx, f32 sy):outline_raster_mask_t {
    var empty = outline_raster_mask_t{data: vec<u8>.alloc(&ac.heap, 0, 0)}
    var a = outline_raster_affine_of(glyph, params)
    var bb = outline_raster_fill_bounds(glyph, a, sx, sy)
    if !bb[4] { return empty }
    var minx = bb[0]
    var maxx = bb[1]
    var miny = bb[2]
    var maxy = bb[3]
    if !outline_raster_finite(minx) || !outline_raster_finite(maxx) || !outline_raster_finite(miny) || !outline_raster_finite(maxy) { return empty }
    var left = libc.floorf(minx) as int
    var right = libc.ceilf(maxx) as int
    var top = libc.ceilf(maxy) as int
    var bottom = libc.floorf(miny) as int
    var width = right - left
    var height = top - bottom
    if width <= 0 || height <= 0 { return empty }
    if width > 8192 || height > 8192 { return empty }
    // zeno Origin::BottomLeft: points y up from the bottom edge, rows
    // flipped as they are written.
    var path = path_new()
    var leftf = left as f32
    var bottomf = bottom as f32
    // zeno mask render: unscaled, the path keeps its own coordinates and the rasterizer adds
    // shift = (-left + dx, -bottom) to each point (Mask::placement + render_offset), so the
    // subpixel offset is added after `-left`, as Rust rounds it.
    if sx == (1.0 as f32) && sy == (1.0 as f32) {
        var dx = a.dx
        a.dx = 0.0 as f32
        leftf = ((0.0 as f32) - leftf) + dx
        leftf = (0.0 as f32) - leftf
    }
    var i = 0
    for i < glyph.outline.len() {
        var c = glyph.outline[i]
        if c.kind == OUTLINE_CMD_MOVE {
            var p = outline_raster_map_scaled(c.x0, c.y0, a, sx, sy)
            path.move_to(p.x - leftf, p.y - bottomf)
        } else if c.kind == OUTLINE_CMD_LINE {
            var p1 = outline_raster_map_scaled(c.x0, c.y0, a, sx, sy)
            path.line_to(p1.x - leftf, p1.y - bottomf)
        } else if c.kind == OUTLINE_CMD_QUAD {
            var c1 = outline_raster_map_scaled(c.x0, c.y0, a, sx, sy)
            var e1 = outline_raster_map_scaled(c.x1, c.y1, a, sx, sy)
            path.quad_to(c1.x - leftf, c1.y - bottomf, e1.x - leftf, e1.y - bottomf)
        } else if c.kind == OUTLINE_CMD_CUBIC {
            var q1 = outline_raster_map_scaled(c.x0, c.y0, a, sx, sy)
            var q2 = outline_raster_map_scaled(c.x1, c.y1, a, sx, sy)
            var q3 = outline_raster_map_scaled(c.x2, c.y2, a, sx, sy)
            path.cubic_to(q1.x - leftf, q1.y - bottomf, q2.x - leftf, q2.y - bottomf, q3.x - leftf, q3.y - bottomf)
        } else if c.kind == OUTLINE_CMD_CLOSE {
            path.close()
        }
        i += 1
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, width * height)
    zeno_fill_path_mask_up(path, width, height, ZENO_FILL_NON_ZERO, &data[0])
    path.verbs.deinit()
    path.points.deinit()
    return outline_raster_mask_t{width: width, height: height, left: left, top: top, data: data}
}

fn outline_rasterize_fill_analytic(outline_glyph_t glyph, outline_raster_params_t params):outline_raster_mask_t {
    return outline_rasterize_fill_analytic_scaled(glyph, params, 1.0 as f32, 1.0 as f32)
}

fn outline_raster_build_glyph_path(outline_glyph_t glyph, outline_raster_affine_t a):path_t {
    var path = path_new()
    var i = 0
    for i < glyph.outline.len() {
        var c = glyph.outline[i]
        if c.kind == OUTLINE_CMD_MOVE {
            var p = outline_raster_map(c.x0, c.y0, a)
            path.move_to(p.x, p.y)
        } else if c.kind == OUTLINE_CMD_LINE {
            var p1 = outline_raster_map(c.x0, c.y0, a)
            path.line_to(p1.x, p1.y)
        } else if c.kind == OUTLINE_CMD_QUAD {
            var c1 = outline_raster_map(c.x0, c.y0, a)
            var e1 = outline_raster_map(c.x1, c.y1, a)
            path.quad_to(c1.x, c1.y, e1.x, e1.y)
        } else if c.kind == OUTLINE_CMD_CUBIC {
            var q1 = outline_raster_map(c.x0, c.y0, a)
            var q2 = outline_raster_map(c.x1, c.y1, a)
            var q3 = outline_raster_map(c.x2, c.y2, a)
            path.cubic_to(q1.x, q1.y, q2.x, q2.y, q3.x, q3.y)
        } else if c.kind == OUTLINE_CMD_CLOSE {
            path.close()
        }
        i += 1
    }
    return path
}

// zeno Mask::offset(dx) + render_offset(dx) over a path: bounds of the path moved by dx, then
// each point moved by shift = (-left + dx, -bottom) as the rasterizer adds it (mask.rs placement
// and render, raster.rs `to + self.shift`).
fn outline_rasterize_zeno_path_offset(path_t path, f32 dx):outline_raster_mask_t {
    var empty = outline_raster_mask_t{data: vec<u8>.alloc(&ac.heap, 0, 0)}
    if path.points.len() == 0 { return empty }
    var minx = (1.0e30 as f32)
    var maxx = (0.0 as f32) - (1.0e30 as f32)
    var miny = (1.0e30 as f32)
    var maxy = (0.0 as f32) - (1.0e30 as f32)
    var i = 0
    for i < path.points.len() {
        var p = path.points[i]
        if p.x < minx { minx = p.x }
        if p.x > maxx { maxx = p.x }
        if p.y < miny { miny = p.y }
        if p.y > maxy { maxy = p.y }
        i += 1
    }
    if !outline_raster_finite(minx) || !outline_raster_finite(maxx) || !outline_raster_finite(miny) || !outline_raster_finite(maxy) { return empty }
    var left = libc.floorf(minx + dx) as int
    var right = libc.ceilf(maxx + dx) as int
    var top = libc.ceilf(maxy) as int
    var bottom = libc.floorf(miny) as int
    var width = right - left
    var height = top - bottom
    if width <= 0 || height <= 0 { return empty }
    if width > 8192 || height > 8192 { return empty }
    var shift_x = ((0.0 as f32) - (left as f32)) + dx
    var shift_y = (0.0 as f32) - (bottom as f32)
    var local = path_t{verbs: path.verbs, points: vec<vpoint_t>.alloc(&ac.heap, vpoint_t{}, 0), open: false}
    i = 0
    for i < path.points.len() {
        var p2 = path.points[i]
        local.points.push(vpoint_new(p2.x + shift_x, p2.y + shift_y))
        i += 1
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, width * height)
    zeno_fill_path_mask_up(local, width, height, ZENO_FILL_NON_ZERO, &data[0])
    local.points.deinit()
    return outline_raster_mask_t{width: width, height: height, left: left, top: top, data: data}
}

// Rasterizes a generated path (e.g. zeno_stroke_outline result) into a mask.
// The path is in glyph device coordinates (y up); sx/sy apply the subpixel
// stripe scale. Placement uses zeno BoundsBuilder rules over all points.
fn outline_rasterize_zeno_path(path_t path, f32 sx, f32 sy):outline_raster_mask_t {
    var empty = outline_raster_mask_t{data: vec<u8>.alloc(&ac.heap, 0, 0)}
    if path.points.len() == 0 { return empty }
    var minx = (1.0e30 as f32)
    var maxx = (0.0 as f32) - (1.0e30 as f32)
    var miny = (1.0e30 as f32)
    var maxy = (0.0 as f32) - (1.0e30 as f32)
    var i = 0
    for i < path.points.len() {
        var p = path.points[i]
        var x = p.x * sx
        var y = p.y * sy
        if x < minx { minx = x }
        if x > maxx { maxx = x }
        if y < miny { miny = y }
        if y > maxy { maxy = y }
        i += 1
    }
    if !outline_raster_finite(minx) || !outline_raster_finite(maxx) || !outline_raster_finite(miny) || !outline_raster_finite(maxy) { return empty }
    var left = libc.floorf(minx) as int
    var right = libc.ceilf(maxx) as int
    var top = libc.ceilf(maxy) as int
    var bottom = libc.floorf(miny) as int
    var width = right - left
    var height = top - bottom
    if width <= 0 || height <= 0 { return empty }
    if width > 8192 || height > 8192 { return empty }
    var local = path_t{verbs: path.verbs, points: vec<vpoint_t>.alloc(&ac.heap, vpoint_t{}, 0), open: false}
    var leftf = left as f32
    var bottomf = bottom as f32
    i = 0
    for i < path.points.len() {
        var p2 = path.points[i]
        local.points.push(vpoint_new(p2.x * sx - leftf, p2.y * sy - bottomf))
        i += 1
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, width * height)
    zeno_fill_path_mask_up(local, width, height, ZENO_FILL_NON_ZERO, &data[0])
    local.points.deinit()
    return outline_raster_mask_t{width: width, height: height, left: left, top: top, data: data}
}

// CPUI glyphs.rs rasterize_subpixel: render at 3x resolution across the
// stripes of `order`, then antialias.subpixel_mask filters the stripes into
// RGB coverage with the 5-tap LCD filter. Returns a GLYPH_FORMAT_SUBPIXEL
// sprite (3 bytes per pixel). Widen uses the existing fallback stroke mask in
// the scaled stripe grid (approximate until zeno Stroke is ported).
pub fn outline_rasterize_subpixel(outline_glyph_t glyph, outline_raster_params_t params, int order, int filter):outline_raster_result_t {
    var empty = outline_raster_result_t{status: OUTLINE_RASTER_EMPTY, sprite: glyph_sprite_t{width: 0, height: 0, left: 0, top: 0, format: GLYPH_FORMAT_SUBPIXEL, data: vec<u8>.alloc(&ac.heap, 0, 0)}}
    if !outline_raster_finite(params.size_px) || params.size_px <= (0.0 as f32) { return empty }
    if params.size_px > (4096.0 as f32) { return empty }
    var sx = 3.0 as f32
    var sy = 1.0 as f32
    if subpixel_order_vertical(order) {
        sx = 1.0 as f32
        sy = 3.0 as f32
    }
    var fill = outline_rasterize_fill_analytic_scaled(glyph, params, sx, sy)
    if outline_raster_widen_px(params) > (0.0 as f32) && fill.width > 0 && fill.height > 0 {
        // CPUI rasterize_subpixel embolden with Transform::scale(sx,sy) and
        // Stroke.scale=true: build the miter stroke before scaling, then
        // transform the stroked outline into the stripe grid and rasterize.
        var wp = outline_raster_widen_px(params)
        if wp > (0.0 as f32) {
            var a = outline_raster_affine_of(glyph, params)
            var glyph_path = outline_raster_build_glyph_path(glyph, a)
            var stroked = zeno_stroke_outline(glyph_path, wp, ZS_CAP_BUTT, ZS_JOIN_MITER, 4.0 as f32, null, 0 as int, 0.0 as f32)
            glyph_path.verbs.deinit()
            glyph_path.points.deinit()
            var sm = outline_rasterize_zeno_path(stroked, sx, sy)
            stroked.verbs.deinit()
            stroked.points.deinit()
            if sm.width > 0 && sm.height > 0 {
                var merged = outline_raster_mask_merge(fill, sm)
                fill.data.deinit()
                fill = merged
            }
            sm.data.deinit()
        }
    }
    if fill.width <= 0 || fill.height <= 0 { return empty }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var out_at = placement_t{}
    var at = placement_t{left: fill.left, top: fill.top, width: fill.width, height: fill.height}
    var ok = subpixel_mask(&fill.data[0] as anyptr, fill.data.len(), at, order, filter, &out, &out_at)
    fill.data.deinit()
    if !ok { return empty }
    return outline_raster_result_t{status: OUTLINE_RASTER_OK, sprite: glyph_sprite_t{width: out_at.width as u16, height: out_at.height as u16, left: out_at.left as i16, top: out_at.top as i16, format: GLYPH_FORMAT_SUBPIXEL, data: out}}
}

pub fn outline_rasterize(outline_glyph_t glyph, outline_raster_params_t params):outline_raster_result_t {
    var empty = outline_raster_result_t{status: OUTLINE_RASTER_EMPTY, sprite: glyph_sprite_t{width: 0, height: 0, left: 0, top: 0, format: GLYPH_FORMAT_COVERAGE, data: vec<u8>.alloc(&ac.heap, 0, 0)}}
    if !outline_raster_finite(params.size_px) || params.size_px <= (0.0 as f32) { return empty }
    if params.size_px > (4096.0 as f32) { return empty }
    // Fill: zeno 0.3.3 analytic fixed-point coverage (CPUI glyphs.rs mask).
    var mask = outline_rasterize_fill_analytic(glyph, params)
    var widen_px = outline_raster_widen_px(params)
    if widen_px > (0.0 as f32) {
        // CPUI embolden: zeno Stroke::new(widen) + join Miter + miter_limit 4,
        // mask both fill and stroke and max-merge coverage. The stroke path is
        // generated in glyph device pixels (already slant/squeezed/scaled).
        // zeno strokes the path as it is and adds the subpixel offset as it rasterizes
        // (Mask::offset + render_offset), so the stroke is built without it.
        var a = outline_raster_affine_of(glyph, params)
        var dx = a.dx
        a.dx = 0.0 as f32
        var glyph_path = outline_raster_build_glyph_path(glyph, a)
        var stroked = zeno_stroke_outline(glyph_path, widen_px, ZS_CAP_BUTT, ZS_JOIN_MITER, 4.0 as f32, null, 0 as int, 0.0 as f32)
        glyph_path.verbs.deinit()
        glyph_path.points.deinit()
        var stroke_mask = outline_rasterize_zeno_path_offset(stroked, dx)
        stroked.verbs.deinit()
        stroked.points.deinit()
        // The merge of two masks is a third, but for one without pixels, whose other half it is.
        if stroke_mask.width > 0 && stroke_mask.height > 0 && mask.width > 0 && mask.height > 0 {
            var merged = outline_raster_mask_merge(mask, stroke_mask)
            mask.data.deinit()
            stroke_mask.data.deinit()
            mask = merged
        } else if stroke_mask.width > 0 && stroke_mask.height > 0 {
            mask = stroke_mask
        }
    }
    if mask.width == 0 || mask.height == 0 { return empty }
    return outline_raster_result_t{status: OUTLINE_RASTER_OK, sprite: glyph_sprite_t{width: mask.width as u16, height: mask.height as u16, left: mask.left as i16, top: mask.top as i16, format: GLYPH_FORMAT_COVERAGE, data: mask.data}}
}
