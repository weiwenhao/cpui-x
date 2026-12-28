mod font

import allocator as ac

// Port of cpui-render/src/text/antialias.rs (zeno::Placement mapped to a struct).

pub const SUBPIXEL_RGB = 0
pub const SUBPIXEL_BGR = 1
pub const SUBPIXEL_VERTICAL_RGB = 2
pub const SUBPIXEL_VERTICAL_BGR = 3

pub fn subpixel_order_vertical(int order):bool {
    return order == SUBPIXEL_VERTICAL_RGB || order == SUBPIXEL_VERTICAL_BGR
}

pub fn subpixel_order_channel(int order, int stripe):int {
    if order == SUBPIXEL_RGB || order == SUBPIXEL_VERTICAL_RGB { return stripe }
    return 2 - stripe
}

pub const TEXT_ANTIALIAS_SYSTEM = 0
pub const TEXT_ANTIALIAS_GRAYSCALE = 1
pub const TEXT_ANTIALIAS_SUBPIXEL = 2

pub type text_antialias_t = struct {
    int kind
    int order
}
pub fn text_antialias_system():text_antialias_t { return text_antialias_t{kind: TEXT_ANTIALIAS_SYSTEM} }
pub fn text_antialias_grayscale():text_antialias_t { return text_antialias_t{kind: TEXT_ANTIALIAS_GRAYSCALE} }
pub fn text_antialias_subpixel(int order):text_antialias_t { return text_antialias_t{kind: TEXT_ANTIALIAS_SUBPIXEL, order: order} }

// Option-free encoding of DesktopAntialias: kind -1 = None, 0 = None(aa), 1 = Grayscale, 2 = Subpixel.
// DesktopTextSettings { antialias: Option<DesktopAntialias>, hinting: Option<bool> }
pub type desktop_text_settings_t = struct {
    int antialias_kind
    int antialias_order
    bool has_hinting
    bool hinting
}
pub fn desktop_text_settings_default():desktop_text_settings_t {
    return desktop_text_settings_t{antialias_kind: -1, has_hinting: false}
}

pub const LCD_FILTER_DEFAULT = 0
pub const LCD_FILTER_LIGHT = 1
pub const LCD_FILTER_NONE = 2

pub fn lcd_filter_weight(int filter, int k):u32 {
    if filter == LCD_FILTER_DEFAULT {
        if k == 0 || k == 4 { return 8 }
        if k == 1 || k == 3 { return 77 }
        return 86
    }
    if filter == LCD_FILTER_LIGHT {
        if k == 1 || k == 3 { return 85 }
        if k == 2 { return 86 }
        return 0
    }
    if k == 2 { return 256 }
    return 0
}

pub const RASTER_GRAYSCALE = 0
pub const RASTER_MONOCHROME = 1
pub const RASTER_SUBPIXEL = 2
pub type raster_t = struct {
    int kind
    int order
    int filter
}

pub type rendering_t = struct {
    bool antialias
    bool hinting
    bool has_subpixel
    int subpixel
    int filter
}
pub fn rendering_default():rendering_t {
    return rendering_t{antialias: true, hinting: true, has_subpixel: false, filter: LCD_FILTER_DEFAULT}
}

pub fn rendering_desktop(desktop_text_settings_t settings):rendering_t {
    var antialias = true
    if settings.antialias_kind == 0 { antialias = false }
    var hinting = true
    if settings.has_hinting { hinting = settings.hinting }
    var has_subpixel = false
    var subpixel = 0
    if settings.antialias_kind == 2 {
        has_subpixel = true
        subpixel = settings.antialias_order
    }
    return rendering_t{antialias: antialias, hinting: hinting, has_subpixel: has_subpixel, subpixel: subpixel, filter: LCD_FILTER_DEFAULT}
}

pub fn text_antialias_t.raster(self, rendering_t system, bool opaque):raster_t {
    var raster = raster_t{kind: RASTER_GRAYSCALE}
    if self.kind == TEXT_ANTIALIAS_SYSTEM {
        if !system.antialias {
            raster.kind = RASTER_MONOCHROME
        } else if system.has_subpixel {
            raster.kind = RASTER_SUBPIXEL
            raster.order = system.subpixel
            raster.filter = system.filter
        }
    } else if self.kind == TEXT_ANTIALIAS_GRAYSCALE {
        raster.kind = RASTER_GRAYSCALE
    } else {
        raster.kind = RASTER_SUBPIXEL
        raster.order = self.order
        raster.filter = LCD_FILTER_DEFAULT
    }
    if raster.kind == RASTER_SUBPIXEL && !opaque {
        raster.kind = RASTER_GRAYSCALE
    }
    return raster
}

pub type placement_t = struct {
    int left
    int top
    int width
    int height
}

fn div_euclid3(int v):int {
    if v >= 0 { return v / 3 }
    return -(((-v) + 2) / 3)
}

// Port of subpixel_mask: data rasterized at 3x across the stripes, into R/G/B
// coverage per pixel. Returns false without pixels.
pub fn subpixel_mask(anyptr data, int data_len, placement_t at, int order, int filter, ptr<vec<u8>> out, ptr<placement_t> out_at):bool {
    var width = at.width as int
    var height = at.height as int
    if width == 0 || height == 0 { return false }
    var vertical = subpixel_order_vertical(order)
    int first_stripe = at.left
    int stripes = width
    if vertical {
        first_stripe = -at.top
        stripes = height
    }
    var first = div_euclid3(first_stripe - 2)
    var end = div_euclid3(first_stripe + stripes + 4)
    var pixels = end - first
    var out_width = pixels
    var out_height = height
    if vertical {
        out_width = width
        out_height = pixels
    }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    var total = out_width * out_height * 3
    for int i = 0; i < total; i += 1 {
        buf.push(0)
    }

    if !vertical {
        for int y = 0; y < height; y += 1 {
            for int p = 0; p < pixels; p += 1 {
                for int stripe = 0; stripe < 3; stripe += 1 {
                    var center = (first + p) * 3 + stripe
                    u32 sum = 0
                    for int k = 0; k < 5; k += 1 {
                        var sample_stripe = center + k - 2
                        var i = sample_stripe - first_stripe
                        u32 s = 0
                        if i >= 0 && i < stripes {
                            var ptrv = (data as int + y * width + i) as anyptr as ptr<u8>
                            s = *ptrv as u32
                        }
                        sum += lcd_filter_weight(filter, k) * s
                    }
                    var v = (sum + 128) >> 8
                    if v > 255 { v = 255 }
                    var c = subpixel_order_channel(order, stripe)
                    buf[y * out_width * 3 + p * 3 + c] = v as u8
                }
            }
        }
    } else {
        for int x = 0; x < width; x += 1 {
            for int p = 0; p < pixels; p += 1 {
                for int stripe = 0; stripe < 3; stripe += 1 {
                    var center = (first + p) * 3 + stripe
                    u32 sum = 0
                    for int k = 0; k < 5; k += 1 {
                        var sample_stripe = center + k - 2
                        var i = sample_stripe - first_stripe
                        u32 s = 0
                        if i >= 0 && i < stripes {
                            var ptrv = (data as int + i * width + x) as anyptr as ptr<u8>
                            s = *ptrv as u32
                        }
                        sum += lcd_filter_weight(filter, k) * s
                    }
                    var v = (sum + 128) >> 8
                    if v > 255 { v = 255 }
                    var c = subpixel_order_channel(order, stripe)
                    buf[(p * out_width + x) * 3 + c] = v as u8
                }
            }
        }
    }
    *out = buf
    if !vertical {
        *out_at = placement_t{left: first, top: at.top, width: out_width, height: out_height}
    } else {
        *out_at = placement_t{left: at.left, top: -first, width: out_width, height: out_height}
    }
    return true
}

// Makes coverage full or nothing, as without antialiasing.
pub fn antialias_threshold(anyptr data, int len) {
    for int i = 0; i < len; i += 1 {
        var p = (data as int + i) as anyptr as ptr<u8>
        if *p >= 128 { *p = 255 } else { *p = 0 }
    }
}

pub fn glyph_desktop_settings_eq(desktop_text_settings_t a, desktop_text_settings_t b):bool {
    return a.antialias_kind == b.antialias_kind && a.antialias_order == b.antialias_order && a.has_hinting == b.has_hinting && a.hinting == b.hinting
}
