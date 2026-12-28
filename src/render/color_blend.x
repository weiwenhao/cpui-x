mod render

import libc

// Port of cpui-render/src/text/color/blend.rs. Skrifa's CompositeMode is
// represented by integer tags matching its semantic variants.

pub const COMPOSITE_CLEAR = 0
pub const COMPOSITE_SRC = 1
pub const COMPOSITE_DEST = 2
// OpenType CompositeMode numbers (read-fonts CompositeMode).
pub const COMPOSITE_SRC_OVER = 3
pub const COMPOSITE_DEST_OVER = 4
pub const COMPOSITE_SRC_IN = 5
pub const COMPOSITE_DEST_IN = 6
pub const COMPOSITE_SRC_OUT = 7
pub const COMPOSITE_DEST_OUT = 8
pub const COMPOSITE_SRC_ATOP = 9
pub const COMPOSITE_DEST_ATOP = 10
pub const COMPOSITE_XOR = 11
pub const COMPOSITE_PLUS = 12
pub const COMPOSITE_SCREEN = 13
pub const COMPOSITE_OVERLAY = 14
pub const COMPOSITE_DARKEN = 15
pub const COMPOSITE_LIGHTEN = 16
pub const COMPOSITE_COLOR_DODGE = 17
pub const COMPOSITE_COLOR_BURN = 18
pub const COMPOSITE_HARD_LIGHT = 19
pub const COMPOSITE_SOFT_LIGHT = 20
pub const COMPOSITE_DIFFERENCE = 21
pub const COMPOSITE_EXCLUSION = 22
pub const COMPOSITE_MULTIPLY = 23
pub const COMPOSITE_HSL_HUE = 24
pub const COMPOSITE_HSL_SATURATION = 25
pub const COMPOSITE_HSL_COLOR = 26
pub const COMPOSITE_HSL_LUMINOSITY = 27

pub type rgba4_t = struct {
    f32 r
    f32 g
    f32 b
    f32 a
}
pub type rgb3_t = struct {
    f32 r
    f32 g
    f32 b
}

fn max2(f32 a, f32 b):f32 { if a > b { return a }; return b }
fn min2(f32 a, f32 b):f32 { if a < b { return a }; return b }
fn max3(rgb3_t c):f32 { return max2(max2(c.r, c.g), c.b) }
fn min3(rgb3_t c):f32 { return min2(min2(c.r, c.g), c.b) }

pub fn kept_rgba(ptr<rgba4_t> s, ptr<rgba4_t> d, f32 fs, f32 fd):rgba4_t {
    return rgba4_t{r: clamp01(s.r * fs + d.r * fd), g: clamp01(s.g * fs + d.g * fd), b: clamp01(s.b * fs + d.b * fd), a: clamp01(s.a * fs + d.a * fd)}
}
fn straight(rgba4_t c):rgb3_t {
    if c.a <= 0.0 { return rgb3_t{} }
    return rgb3_t{r: c.r / c.a, g: c.g / c.a, b: c.b / c.a}
}
fn screen(f32 b, f32 s):f32 { return b + s - b * s }
fn hard_light(f32 b, f32 s):f32 {
    if s <= 0.5 { return b * 2.0 * s }
    return screen(b, 2.0 * s - 1.0)
}
fn lum(rgb3_t c):f32 { return 0.3 * c.r + 0.59 * c.g + 0.11 * c.b }
fn sat(rgb3_t c):f32 { return max3(c) - min3(c) }
fn set_lum(rgb3_t c, f32 l):rgb3_t {
    var d = l - lum(c)
    var x = rgb3_t{r: c.r + d, g: c.g + d, b: c.b + d}
    var l2 = lum(x)
    var n = min3(x)
    var xx = max3(x)
    var out = x
    if n < 0.0 {
        f32 k = l2 / (l2 - n)
        out.r = l2 + (x.r - l2) * k
        out.g = l2 + (x.g - l2) * k
        out.b = l2 + (x.b - l2) * k
    }
    if xx > 1.0 {
        f32 k2 = (1.0 - l2) / (xx - l2)
        out.r = l2 + (out.r - l2) * k2
        out.g = l2 + (out.g - l2) * k2
        out.b = l2 + (out.b - l2) * k2
    }
    return out
}
fn set_sat(rgb3_t c, f32 s):rgb3_t {
    var n = min3(c)
    var x = max3(c)
    if x <= n { return rgb3_t{} }
    var k = s / (x - n)
    return rgb3_t{r: (c.r - n) * k, g: (c.g - n) * k, b: (c.b - n) * k}
}
fn blend_channel(int mode, f32 b, f32 s):f32 {
    if mode == COMPOSITE_SCREEN { return screen(b, s) }
    if mode == COMPOSITE_OVERLAY { return hard_light(s, b) }
    if mode == COMPOSITE_DARKEN { return min2(b, s) }
    if mode == COMPOSITE_LIGHTEN { return max2(b, s) }
    if mode == COMPOSITE_COLOR_DODGE {
        if b == 0.0 { return 0.0 }
        if s >= 1.0 { return 1.0 }
        return min2(b / (1.0 - s), 1.0)
    }
    if mode == COMPOSITE_COLOR_BURN {
        if b >= 1.0 { return 1.0 }
        if s <= 0.0 { return 0.0 }
        return 1.0 - min2((1.0 - b) / s, 1.0)
    }
    if mode == COMPOSITE_HARD_LIGHT { return hard_light(b, s) }
    if mode == COMPOSITE_SOFT_LIGHT {
        if s <= 0.5 { return b - (1.0 - 2.0 * s) * b * (1.0 - b) }
        var d = libc.sqrtf(b)
        if b <= 0.25 { d = ((16.0 * b - 12.0) * b + 4.0) * b }
        return b + (2.0 * s - 1.0) * (d - b)
    }
    if mode == COMPOSITE_DIFFERENCE { var v = b - s; if v < 0.0 { v = -v }; return v }
    if mode == COMPOSITE_EXCLUSION { return b + s - 2.0 * b * s }
    if mode == COMPOSITE_MULTIPLY { return b * s }
    return 0.0
}
fn blend_rgb(int mode, rgb3_t b, rgb3_t s):rgb3_t {
    if mode >= COMPOSITE_SCREEN && mode <= COMPOSITE_MULTIPLY {
        return rgb3_t{r: blend_channel(mode, b.r, s.r), g: blend_channel(mode, b.g, s.g), b: blend_channel(mode, b.b, s.b)}
    }
    if mode == COMPOSITE_HSL_HUE { return set_lum(set_sat(s, sat(b)), lum(b)) }
    if mode == COMPOSITE_HSL_SATURATION { return set_lum(set_sat(b, sat(s)), lum(b)) }
    if mode == COMPOSITE_HSL_COLOR { return set_lum(s, lum(b)) }
    return set_lum(b, lum(s))
}

pub fn composite(int mode, rgba4_t source, rgba4_t backdrop):rgba4_t {
    if mode == COMPOSITE_CLEAR { return rgba4_t{} }
    if mode == COMPOSITE_SRC { return source }
    if mode == COMPOSITE_DEST { return backdrop }
    if mode == COMPOSITE_DEST_OVER { return kept_rgba(&source, &backdrop, 1.0 - backdrop.a, 1.0) }
    if mode == COMPOSITE_SRC_IN { return kept_rgba(&source, &backdrop, backdrop.a, 0.0) }
    if mode == COMPOSITE_DEST_IN { return kept_rgba(&source, &backdrop, 0.0, source.a) }
    if mode == COMPOSITE_SRC_OUT { return kept_rgba(&source, &backdrop, 1.0 - backdrop.a, 0.0) }
    if mode == COMPOSITE_DEST_OUT { return kept_rgba(&source, &backdrop, 0.0, 1.0 - source.a) }
    if mode == COMPOSITE_SRC_ATOP { return kept_rgba(&source, &backdrop, backdrop.a, 1.0 - source.a) }
    if mode == COMPOSITE_DEST_ATOP { return kept_rgba(&source, &backdrop, 1.0 - backdrop.a, source.a) }
    if mode == COMPOSITE_XOR { return kept_rgba(&source, &backdrop, 1.0 - backdrop.a, 1.0 - source.a) }
    if mode == COMPOSITE_PLUS { return kept_rgba(&source, &backdrop, 1.0, 1.0) }
    if mode == COMPOSITE_SRC_OVER {
        f32 inv = 1.0 - source.a
        return kept_rgba(&source, &backdrop, 1.0, inv)
    }
    var blended = blend_rgb(mode, straight(backdrop), straight(source))
    var out = rgba4_t{}
    var sa = source.a
    var ba = backdrop.a
    out.r = clamp01((1.0 - ba) * source.r + (1.0 - sa) * backdrop.r + sa * ba * blended.r)
    out.g = clamp01((1.0 - ba) * source.g + (1.0 - sa) * backdrop.g + sa * ba * blended.g)
    out.b = clamp01((1.0 - ba) * source.b + (1.0 - sa) * backdrop.b + sa * ba * blended.b)
    out.a = clamp01(sa + ba - sa * ba)
    return out
}
