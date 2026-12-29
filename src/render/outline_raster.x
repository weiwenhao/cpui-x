mod render

import libc
import allocator as ac
import cpui.src.font.{
    OUTLINE_CMD_CLOSE, OUTLINE_CMD_CUBIC, OUTLINE_CMD_LINE, OUTLINE_CMD_MOVE, OUTLINE_CMD_QUAD, outline_glyph_t,
    placement_t, subpixel_mask, subpixel_order_vertical, text_oblique_degrees,
}

// Rasterizing the outlines of glyphs (text/outline.rs).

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
//    (render/glyf_hint*.x) or the CFF hinter (font/font_cff_hint.x), kept
//    per size in font/glyph_scalers.x as skrifa's ScalerFont. A TrueType
//    font without instructions, which skrifa autohints, still draws unhinted.
//  - Subpixel LCD: outline_rasterize_subpixel ports glyphs.rs rasterize_subpixel
//    (3x resolution across RGB/BGR stripes, vertical or horizontal, then
//    antialias.subpixel_mask with Default/Light/None LCD filters) and returns
//    GLYPH_FORMAT_SUBPIXEL (3 bytes per pixel). outline_rasterize itself is
//    the grayscale/coverage entry point.
//  - Colour glyphs are handled before this outline path by
//    render/color_glyph.x: COLR layers + CPAL palette, and sbix and CBDT PNG
//    strikes, composited to GLYPH_FORMAT_COLOR. EBLC bitmaps and SVG
//    glyphs are not produced here. Monochrome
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
    // Physical pixels the edges move outwards on every side (font_smoothing).
    f32 grow
}

// How far the system's font smoothing moves the edges of glyphs of `size_px` outwards, on average over the directions, in
// physical pixels: light ink more than dark ink. Fitted to what CoreText draws of San Francisco and PingFang with smoothing
// and without at 20, 26 and 40 pixels.
pub fn font_smoothing(bool light, f32 size_px):f32 {
    if light { return size_px * 0.0043 + 0.17 }
    return size_px * 0.0046 + 0.035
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
    for var i = 0; i < glyph.outline.len(); i += 1 {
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
    }
    if !has { return (0.0 as f32, 0.0 as f32) }
    return (lo, hi)
}

// merge_coverage by maximum over the union placement: used to merge the fill
// and stroke masks of the embolden pass without coordinate drift. A `thin` stroke covers less than the pixels at the edge: the half
// of it that is outside is added to the fill, or all of it where there is less fill than the inner half.
fn outline_raster_mask_merge(outline_raster_mask_t a, outline_raster_mask_t b, bool thin):outline_raster_mask_t {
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
    for var row = 0; row < a.height; row += 1 {
        var dx = a.left - left
        var dy = top - a.top + row
        for var col = 0; col < a.width; col += 1 {
            data[dy * w + dx + col] = a.data[row * a.width + col]
        }
    }
    for var row = 0; row < b.height; row += 1 {
        var dx2 = b.left - left
        var dy2 = top - b.top + row
        for var col2 = 0; col2 < b.width; col2 += 1 {
            var at = dy2 * w + dx2 + col2
            var val = b.data[row * b.width + col2]
            if thin {
                var sum = data[at] as int + (val as int + 1) / 2
                if sum > 255 { sum = 255 }
                if sum > val as int { val = sum as u8 }
            }
            if val > data[at] { data[at] = val }
        }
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

// What outlines are filled with, kept from one glyph to the next until the frame ends (outline_scratch_free).
type outline_scratch_t = struct {
    zeno_raster_t raster
    path_t path
}

ptr<outline_scratch_t> outline_scratch = null

fn outline_scratch_of():ptr<outline_scratch_t> {
    if outline_scratch == null { outline_scratch = ac.new(outline_scratch_t{raster: zeno_raster_scratch_new(), path: path_new()}) }
    return outline_scratch
}

fn outline_scratch_free():void {
    if outline_scratch == null { return }
    outline_scratch.raster.free()
    outline_scratch.path.verbs.deinit()
    outline_scratch.path.points.deinit()
    ac.free(outline_scratch)
    outline_scratch = null
}

// `glyph` in pixels, y up, with the optional subpixel rasterize_subpixel transform scale (sx,sy); false when it draws nothing.
fn outline_raster_path(outline_glyph_t glyph, outline_raster_affine_t a, f32 sx, f32 sy, ptr<path_t> path):bool {
    vector_vec_empty(&path.verbs as anyptr)
    vector_vec_empty(&path.points as anyptr)
    path.open = false
    var draws = false
    for i in 0..glyph.outline.len() {
        var c = &glyph.outline[i]
        if c.kind == OUTLINE_CMD_CLOSE {
            path.close()
            continue
        }
        var p0 = outline_raster_map_scaled(c.x0, c.y0, a, sx, sy)
        if c.kind == OUTLINE_CMD_MOVE {
            path.move_to(p0.x, p0.y)
            continue
        }
        if c.kind == OUTLINE_CMD_LINE {
            path.line_to(p0.x, p0.y)
            draws = true
            continue
        }
        var p1 = outline_raster_map_scaled(c.x1, c.y1, a, sx, sy)
        if c.kind == OUTLINE_CMD_QUAD {
            path.quad_to(p0.x, p0.y, p1.x, p1.y)
            draws = true
        } else if c.kind == OUTLINE_CMD_CUBIC {
            var p2 = outline_raster_map_scaled(c.x2, c.y2, a, sx, sy)
            path.cubic_to(p0.x, p0.y, p1.x, p1.y, p2.x, p2.y)
            draws = true
        }
    }
    return draws
}

fn outline_rasterize_fill_analytic_scaled(outline_glyph_t glyph, outline_raster_params_t params, f32 sx, f32 sy):outline_raster_mask_t {
    var empty = outline_raster_mask_t{data: vec<u8>.alloc(&ac.heap, 0, 0)}
    var a = outline_raster_affine_of(glyph, params)
    // zeno mask render: unscaled, the path keeps its own coordinates and the rasterizer adds
    // shift = (-left + dx, -bottom) to each point (Mask::placement + render_offset), so the
    // subpixel offset is added after `-left`, as Rust rounds it.
    var dx = 0.0 as f32
    if sx == (1.0 as f32) && sy == (1.0 as f32) {
        dx = a.dx
        a.dx = 0.0 as f32
    }
    var scratch = outline_scratch_of()
    if !outline_raster_path(glyph, a, sx, sy, &scratch.path) { return empty }
    // Bounds over the transformed control points (zeno BoundsBuilder).
    var points = &scratch.path.points
    var low = (*points)[0]
    var high = low
    for i in 1..(*points).len() {
        var p = (*points)[i]
        if p.x < low.x { low.x = p.x }
        if p.x > high.x { high.x = p.x }
        if p.y < low.y { low.y = p.y }
        if p.y > high.y { high.y = p.y }
    }
    low.x += dx
    high.x += dx
    if !outline_raster_finite(low.x) || !outline_raster_finite(high.x) || !outline_raster_finite(low.y) || !outline_raster_finite(high.y) { return empty }
    var left = libc.floorf(low.x) as int
    var right = libc.ceilf(high.x) as int
    var top = libc.ceilf(high.y) as int
    var bottom = libc.floorf(low.y) as int
    var width = right - left
    var height = top - bottom
    if width <= 0 || height <= 0 { return empty }
    if width > 8192 || height > 8192 { return empty }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, width * height)
    // zeno Origin::BottomLeft: points y up from the bottom edge, rows
    // flipped as they are written.
    scratch.raster.fill_inside(&scratch.path, ((0.0 as f32) - (left as f32)) + dx, (0.0 as f32) - (bottom as f32), width, height, &data[0])
    return outline_raster_mask_t{width: width, height: height, left: left, top: top, data: data}
}

fn outline_rasterize_fill_analytic(outline_glyph_t glyph, outline_raster_params_t params):outline_raster_mask_t {
    return outline_rasterize_fill_analytic_scaled(glyph, params, 1.0 as f32, 1.0 as f32)
}

fn outline_raster_build_glyph_path(outline_glyph_t glyph, outline_raster_affine_t a):path_t {
    var path = path_new()
    for var i = 0; i < glyph.outline.len(); i += 1 {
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
    for var i = 0; i < path.points.len(); i += 1 {
        var p = path.points[i]
        if p.x < minx { minx = p.x }
        if p.x > maxx { maxx = p.x }
        if p.y < miny { miny = p.y }
        if p.y > maxy { maxy = p.y }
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
    for var i = 0; i < path.points.len(); i += 1 {
        var p2 = path.points[i]
        local.points.push(vpoint_new(p2.x + shift_x, p2.y + shift_y))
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
    for var i = 0; i < path.points.len(); i += 1 {
        var p = path.points[i]
        var x = p.x * sx
        var y = p.y * sy
        if x < minx { minx = x }
        if x > maxx { maxx = x }
        if y < miny { miny = y }
        if y > maxy { maxy = y }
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
    for var i = 0; i < path.points.len(); i += 1 {
        var p2 = path.points[i]
        local.points.push(vpoint_new(p2.x * sx - leftf, p2.y * sy - bottomf))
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
                var merged = outline_raster_mask_merge(fill, sm, false)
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
    if widen_px > (0.0 as f32) { widen_px += params.grow * 2.0 }
    if widen_px > (0.0 as f32) || params.grow > (0.0 as f32) {
        var thin = widen_px <= (0.0 as f32)
        if thin { widen_px = params.grow * 2.0 }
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
            var merged = outline_raster_mask_merge(mask, stroke_mask, thin)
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
