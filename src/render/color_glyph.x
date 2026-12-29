mod render

import libc
import cpui.src.font.{
    font_sfnt_glyph_has_ink, font_sfnt_postscript_name, font_sfnt_t, font_sfnt_table_bounds, text_oblique_degrees,
}
import cpui.src.image.{png_decode}

// CPUI text/color.rs: color glyphs. COLR glyphs (layers of version 0 and paint graphs of
// version 1) are painted by color_paint.x; embedded sbix PNG strikes here (skrifa BitmapStrikes
// source priority sbix > CBDT > EBDT; exact/nearest-larger/nearest-smaller strike selection, CPUI
// extents placement incl. the AppleColorEmoji inner-y special case) and CBDT/CBLC PNG ones, as Noto
// Color Emoji has them, through image/png_decode.x and render/scale_rgba.
// Not ported: CBDT bitmaps that are no PNG, EBDT/EBLC bitmap data, non-PNG sbix graphic types (jpg/tiff/dupe).
pub type color_glyph_option_t = struct {
    bool ok
    glyph_sprite_t value
}

fn cg_u8(anyptr data, int len, int off):int {
    if off < 0 || off >= len { return -1 }
    return *((data as int + off) as anyptr as ptr<u8>) as int
}

fn cg_u16(anyptr data, int len, int off):int {
    if off < 0 || off + 2 > len { return -1 }
    return (cg_u8(data, len, off) << 8) | cg_u8(data, len, off + 1)
}

fn cg_u32(anyptr data, int len, int off):int {
    if off < 0 || off + 4 > len { return -1 }
    var a = cg_u8(data, len, off)
    var b = cg_u8(data, len, off + 1)
    var c = cg_u8(data, len, off + 2)
    var d = cg_u8(data, len, off + 3)
    return (a << 24) | (b << 16) | (c << 8) | d
}

fn cg_i16(anyptr data, int len, int off):int {
    var v = cg_u16(data, len, off)
    if v >= 32768 { return v - 65536 }
    return v
}

fn color_glyph_hmtx_lsb(font_sfnt_t sfnt, u16 glyph):int {
    if !sfnt.ok || sfnt.num_hmetrics <= 0 { return 0 }
    var gid = glyph as int
    if gid < 0 || gid >= sfnt.num_glyphs { return 0 }
    if gid >= sfnt.num_hmetrics { return 0 }
    return cg_i16(sfnt.data, sfnt.len, sfnt.hmtx_off + 4 * gid + 2)
}

fn color_glyph_glyf_ymin(font_sfnt_t sfnt, u16 glyph):int {
    if !sfnt.ok || !font_sfnt_glyph_has_ink(sfnt, glyph) { return 0 }
    var gid = glyph as int
    var a = -1
    if sfnt.index_to_loc_format == 0 {
        var lv = cg_u16(sfnt.data, sfnt.len, sfnt.loca_off + 2 * gid)
        if lv < 0 { return 0 }
        a = lv * 2
    } else {
        a = cg_u32(sfnt.data, sfnt.len, sfnt.loca_off + 4 * gid)
    }
    if a < 0 { return 0 }
    return cg_i16(sfnt.data, sfnt.len, sfnt.glyf_off + a + 4)
}

fn cg_sbix_glyph_offsets(font_sfnt_t sfnt, int strike_off, int strike_len, int gid):(int, int, int) {
    // returns (data_start, data_end, ppem) relative to sfnt bytes, or (-1,0,0)
    if strike_len < 4 + 4 * (sfnt.num_glyphs + 1) { return (-1, 0, 0) }
    var ppem = cg_u16(sfnt.data, sfnt.len, strike_off)
    if ppem <= 0 { return (-1, 0, 0) }
    var oi = cg_u32(sfnt.data, sfnt.len, strike_off + 4 + 4 * gid)
    var oj = cg_u32(sfnt.data, sfnt.len, strike_off + 4 + 4 * (gid + 1))
    if oi < 0 || oj < 0 || oj <= oi || oj > strike_len { return (-1, 0, 0) }
    var ds = strike_off + oi
    var de = strike_off + oj
    if ds < 0 || de > sfnt.len || de - ds < 8 { return (-1, 0, 0) }
    return (ds, de, ppem)
}

// CPUI color::glyph -> bitmap(): skrifa bitmap_strikes prefers sbix, then
// CBDT/CBLC then EBDT/EBLC. It selects
// the exact/nearest-larger/nearest-smaller strike by glyph availability,
// decodes PNG with image/png_decode.x, scales RGBA with render/scale.x
// scale_rgba, and uses CPUI's placement formula:
//   left = round((hmtx lsb + extents.x_bearing) * size/upem)
//   top  = round((glyf yMin + extents.y_bearing) * size/upem)
// with pixel extents converted to font units by round(pixels * upem / ppem)
// and bottom-left inner bearing = originOffsetY + height (skrifa sbix).
fn color_bitmap_rasterize_sbix(font_sfnt_t sfnt, u16 glyph, f32 size_px):color_glyph_option_t {
    var none = color_glyph_option_t{}
    if !sfnt.ok || size_px <= (0.0 as f32) { return none }
    var tb = font_sfnt_table_bounds(sfnt, 'sbix')
    var sbix_off = tb[0]
    var sbix_len = tb[1]
    if sbix_off < 0 || sbix_len < 12 { return none }
    if cg_u16(sfnt.data, sfnt.len, sbix_off) != 1 { return none }
    var nstrikes = cg_u32(sfnt.data, sfnt.len, sbix_off + 4)
    if nstrikes <= 0 || nstrikes > 4096 { return none }
    var gid = glyph as int
    if gid < 0 || gid >= sfnt.num_glyphs { return none }
    var best_si = -1
    var best_ppem = 0
    for var si = 0; si < nstrikes; si += 1 {
        var srel = cg_u32(sfnt.data, sfnt.len, sbix_off + 8 + 4 * si)
        if srel < 0 || srel + 4 > sbix_len { return none }
        var soff = sbix_off + srel
        var slen = sbix_len - srel
        var offs = cg_sbix_glyph_offsets(sfnt, soff, slen, gid)
        if offs[0] >= 0 {
            var ds = offs[0]
            var de = offs[1]
            var ppem = offs[2]
            if de - ds >= 12 {
                var gtype = cg_u32(sfnt.data, sfnt.len, ds + 4)
                if gtype == 1886283552 {
                    if best_si < 0 {
                        best_si = si; best_ppem = ppem
                    } else {
                        if ((ppem as f32) >= size_px && ppem < best_ppem) || (((best_ppem as f32) < size_px) && ppem > best_ppem) {
                            best_si = si; best_ppem = ppem
                        }
                    }
                }
            }
        }
    }
    if best_si < 0 { return none }
    var srel2 = cg_u32(sfnt.data, sfnt.len, sbix_off + 8 + 4 * best_si)
    var soff2 = sbix_off + srel2
    var slen2 = sbix_len - srel2
    var offs2 = cg_sbix_glyph_offsets(sfnt, soff2, slen2, gid)
    if offs2[0] < 0 { return none }
    var ds2 = offs2[0]
    var de2 = offs2[1]
    var ppem2 = offs2[2]
    var ox = cg_i16(sfnt.data, sfnt.len, ds2)
    var oy = cg_i16(sfnt.data, sfnt.len, ds2 + 2)
    // PNG data follows the 4-byte graphicType tag at ds2+4.
    var png_at = ds2 + 8
    if de2 - png_at < 33 { return none }
    // Placement: skrifa BitmapGlyph × CPUI color::bitmap.
    var height = cg_u32(sfnt.data, sfnt.len, png_at + 20)
    var upem_f = sfnt.units_per_em as f32
    var ppem_f = ppem2 as f32
    var ext_x = libc.roundf((ox as f32) * upem_f / ppem_f)
    var ext_y = libc.roundf(((oy + (height as int)) as f32) * upem_f / ppem_f)
    var left = (color_glyph_hmtx_lsb(sfnt, glyph) as f32) + ext_x
    var top = (color_glyph_glyf_ymin(sfnt, glyph) as f32) + ext_y
    if oy == 0 {
        var pn = font_sfnt_postscript_name(sfnt)
        if pn.has && pn.value == 'AppleColorEmoji' { top = top - (100.0 as f32) }
        pn.value.deinit()
    }
    return color_bitmap_png(sfnt, png_at, de2 - png_at, size_px, ppem2, left, top)
}

// The PNG at `png_at`, of a strike of `ppem` pixels to an em, with its left top corner at (left, top) in font units.
fn color_bitmap_png(font_sfnt_t sfnt, int png_at, int png_len, f32 size_px, int ppem, f32 left, f32 top):color_glyph_option_t {
    var none = color_glyph_option_t{}
    var width = cg_u32(sfnt.data, sfnt.len, png_at + 16)
    var height = cg_u32(sfnt.data, sfnt.len, png_at + 20)
    if width <= 0 || height <= 0 { return none }
    var pr = png_decode((sfnt.data as int + png_at) as anyptr, png_len, 1048576)
    defer pr.rgba.deinit()
    if !pr.ok || pr.width == 0 || pr.height == 0 { return none }
    if (pr.width as int) != width || (pr.height as int) != height { return none }
    // CPUI target size: round(pixels * size / ppem).clamp(1, most), most=size*4.
    var most = size_px * (4.0 as f32)
    if most < (1.0 as f32) { most = 1.0 as f32 }
    var scale = size_px / (ppem as f32)
    var twf = libc.roundf((width as f32) * scale)
    if twf < (1.0 as f32) { twf = 1.0 as f32 }
    if twf > most { twf = most }
    var thf = libc.roundf((height as f32) * scale)
    if thf < (1.0 as f32) { thf = 1.0 as f32 }
    if thf > most { thf = most }
    var tw = twf as int
    var th = thf as int
    if tw <= 0 || th <= 0 { return none }
    if pr.rgba.len() < (pr.width as int) * (pr.height as int) * 4 { return none }
    var data = scale_rgba(&pr.rgba[0] as anyptr, pr.width, 0, 0, width as int, height as int, tw, th)
    if data.len() < tw * th * 4 { return none }
    var units = size_px / (sfnt.units_per_em as f32)
    return color_glyph_option_t{ok: true, value: glyph_sprite_t{width: tw as u16, height: th as u16, left: libc.roundf(left * units) as i16, top: libc.roundf(top * units) as i16, format: GLYPH_FORMAT_COLOR, data: data}}
}

// Where the glyph's image is in a strike of CBLC (`strike` is its BitmapSize): from its subtable (IndexSubtable) on, with the offset of
// the image in CBDT; -1 when the strike does not have it.
fn cg_cblc_find(font_sfnt_t sfnt, int cblc, int strike, int gid):(int, int) {
    var data = sfnt.data
    var len = sfnt.len
    var list = cblc + cg_u32(data, len, strike)
    var count = cg_u32(data, len, strike + 8)
    for var i = 0; i < count; i += 1 {
        var record = list + 8 * i
        var first = cg_u16(data, len, record)
        if first < 0 { return (-1, 0) }
        if gid < first || gid > cg_u16(data, len, record + 2) { continue }
        var table = list + cg_u32(data, len, record + 4)
        var kind = cg_u16(data, len, table)
        var from = cg_u32(data, len, table + 4)
        var n = gid - first
        if kind == 1 {
            var at = cg_u32(data, len, table + 8 + 4 * n)
            if at < 0 || cg_u32(data, len, table + 12 + 4 * n) <= at { return (-1, 0) }
            return (table, from + at)
        }
        if kind == 2 { return (table, from + cg_u32(data, len, table + 8) * n) }
        if kind == 3 {
            var at = cg_u16(data, len, table + 8 + 2 * n)
            if at < 0 || cg_u16(data, len, table + 10 + 2 * n) <= at { return (-1, 0) }
            return (table, from + at * 2)
        }
        // The other two list their glyphs.
        if kind == 4 {
            var glyphs = cg_u32(data, len, table + 8)
            for var k = 0; k < glyphs; k += 1 {
                if cg_u16(data, len, table + 12 + 4 * k) == gid { return (table, from + cg_u16(data, len, table + 14 + 4 * k)) }
            }
        } else if kind == 5 {
            var glyphs = cg_u32(data, len, table + 20)
            for var k = 0; k < glyphs; k += 1 {
                if cg_u16(data, len, table + 24 + 2 * k) == gid { return (table, from + cg_u32(data, len, table + 8) * k) }
            }
        }
        return (-1, 0)
    }
    return (-1, 0)
}

// The PNG images of CBDT (formats 17 to 19). The strike is chosen as with sbix; its bearings are those of the image's left top corner.
fn color_bitmap_rasterize_cbdt(font_sfnt_t sfnt, u16 glyph, f32 size_px):color_glyph_option_t {
    var none = color_glyph_option_t{}
    if !sfnt.ok || size_px <= (0.0 as f32) { return none }
    var data = sfnt.data
    var len = sfnt.len
    var cblc = font_sfnt_table_bounds(sfnt, 'CBLC')[0]
    var cbdt = font_sfnt_table_bounds(sfnt, 'CBDT')[0]
    if cblc < 0 || cbdt < 0 { return none }
    var strikes = cg_u32(data, len, cblc + 4)
    var best = -1
    var best_ppem = 0
    for var i = 0; i < strikes; i += 1 {
        var strike = cblc + 8 + 48 * i
        var ppem = cg_u8(data, len, strike + 45)
        if ppem < 0 { return none }
        if ppem == 0 || cg_u8(data, len, strike + 46) != 32 { continue }
        if best >= 0 && !(((ppem as f32) >= size_px && ppem < best_ppem) || ((best_ppem as f32) < size_px && ppem > best_ppem)) { continue }
        if cg_cblc_find(sfnt, cblc, strike, glyph as int)[0] >= 0 {
            best = strike
            best_ppem = ppem
        }
    }
    if best < 0 { return none }
    var (table, offset) = cg_cblc_find(sfnt, cblc, best, glyph as int)
    var image = cbdt + offset
    var format = cg_u16(data, len, table + 2)
    // The metrics: height, width, and the bearings of the left top corner; for 19 they are in the subtable.
    var metrics = image
    var png_at = image
    if format == 17 { png_at = image + 5 } else if format == 18 { png_at = image + 8 } else if format == 19 { metrics = table + 12 } else { return none }
    var png_len = cg_u32(data, len, png_at)
    png_at += 4
    if png_len < 33 || png_at + png_len > len { return none }
    var bearing_x = cg_u8(data, len, metrics + 2)
    var bearing_y = cg_u8(data, len, metrics + 3)
    if bearing_x > 127 { bearing_x -= 256 }
    if bearing_y > 127 { bearing_y -= 256 }
    var upem = sfnt.units_per_em as f32
    var left = libc.roundf(bearing_x as f32 * upem / (cg_u8(data, len, best + 44) as f32))
    var top = libc.roundf(bearing_y as f32 * upem / (best_ppem as f32))
    return color_bitmap_png(sfnt, png_at, png_len, size_px, best_ppem, left, top)
}

// CPUI color::glyph: COLR layered first, then embedded bitmap glyphs.
// glyphs.rs rasterize_mask passes dx = subpixel / 4 and slant = tan(OBLIQUE_DEGREES) if oblique.
pub fn color_glyph_rasterize(font_sfnt_t sfnt, u16 glyph, f32 size_px, u8 subpixel, bool oblique):color_glyph_option_t {
    f32 slant = 0.0
    if oblique { slant = libc.tanf(text_oblique_degrees() * (CP_RADS_PER_DEG as f32)) }
    var layered = color_paint_layered(sfnt, glyph, size_px, (subpixel as f32) / 4.0, slant)
    if layered.ok { return layered }
    var bitmap = color_bitmap_rasterize_sbix(sfnt, glyph, size_px)
    if bitmap.ok { return bitmap }
    return color_bitmap_rasterize_cbdt(sfnt, glyph, size_px)
}
