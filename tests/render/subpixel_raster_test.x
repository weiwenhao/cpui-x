import allocator as ac
import cpui.src.font.{
    LCD_FILTER_DEFAULT, LCD_FILTER_LIGHT, LCD_FILTER_NONE, RASTER_GRAYSCALE, RASTER_SUBPIXEL, SUBPIXEL_BGR,
    SUBPIXEL_RGB, SUBPIXEL_VERTICAL_RGB, outline_close, outline_command_t, outline_glyph_make, outline_glyph_t,
    outline_line, outline_move,
}
import cpui.src.render as r

// R2: CPUI-equivalent subpixel LCD rasterization tests.
// Expected edge pixels are derived from cpui-render/src/text/antialias.rs
// subpixel_mask: 3x stripe rasterization + LCD filter weights [8,77,86,77,8]
// (Default), [0,85,86,85,0] (Light), [0,0,256,0,0] (None), (sum+128)>>8.
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn em_rect10():outline_glyph_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 5)
    cmds[0] = outline_move(0.0, 0.0)
    cmds[1] = outline_line(1.0, 0.0)
    cmds[2] = outline_line(1.0, -1.0)
    cmds[3] = outline_line(0.0, -1.0)
    cmds[4] = outline_close()
    return outline_glyph_make(cmds, 1.0)
}

fn byte_of(r.glyph_kept_t s, int i):u8 { return *((s.data as int + i) as anyptr as ptr<u8>) }

fn main() {
    var sq = em_rect10()
    var p = r.outline_raster_params_default(10.0)
    var rr = r.outline_rasterize_subpixel(sq, p, SUBPIXEL_RGB, LCD_FILTER_DEFAULT)
    check(rr.status == r.OUTLINE_RASTER_OK && rr.sprite.format == r.GLYPH_FORMAT_SUBPIXEL, 'subpixel sprite format')
    check(rr.sprite.width == 12 && rr.sprite.height == 10 && rr.sprite.left == -1 && rr.sprite.top == 10, '3x stripes widen mask: 12x10 left -1 top 10')
    check(rr.sprite.data.len() == 12 * 10 * 3, 'subpixel data is 3 bytes per pixel')
    var d = rr.sprite.data
    check(d[0] == 0 && d[1] == 8 && d[2] == 85, 'default RGB left-edge stripe filter [0,8,85]')
    check(d[3] == 170 && d[4] == 247 && d[5] == 255, 'default RGB second-column filter [170,247,255]')
    check(d[15] == 255 && d[16] == 255 && d[17] == 255, 'interior RGB pixel is opaque white')
    check(d[30] == 255 && d[31] == 247 && d[32] == 170, 'default RGB mirrored right edge [255,247,170]')
    check(d[33] == 85 && d[34] == 8 && d[35] == 0, 'default RGB last column [85,8,0]')
    var row_sum = 0
    var i = 0
    for i < 360 {
        row_sum += d[i] as int
        i += 1
    }
    check(row_sum == 10 * 255 * 12 * 3 - 2 * (255 - 0 + (255 - 8) + (255 - 85) + (255 - 170) + (255 - 247)) * 10, 'subpixel row filter preserves rectangle coverage')

    // BGR is the same stripes with red/blue channels swapped.
    var rb = r.outline_rasterize_subpixel(sq, p, SUBPIXEL_BGR, LCD_FILTER_DEFAULT)
    var db = rb.sprite.data
    check(rb.status == r.OUTLINE_RASTER_OK && db[0] == 85 && db[1] == 8 && db[2] == 0, 'BGR swaps red/blue on first column')
    check(db[3] == 255 && db[4] == 247 && db[5] == 170 && db[33] == 0 && db[34] == 8 && db[35] == 85, 'BGR swaps red/blue on right edge')
    var swap_ok = true
    i = 0
    for i < 360 {
        if db[i] != d[(i / 3) * 3 + (2 - (i % 3))] { swap_ok = false }
        i += 1
    }
    check(swap_ok, 'BGR is channel-swapped RGB across the whole mask')

    // LCD filter weights.
    var light = r.outline_rasterize_subpixel(sq, p, SUBPIXEL_RGB, LCD_FILTER_LIGHT)
    var dl = light.sprite.data
    check(light.status == r.OUTLINE_RASTER_OK && dl[0] == 0 && dl[1] == 0 && dl[2] == 85, 'Light LCD filter first column [0,0,85]')
    check(dl[3] == 170 && dl[4] == 255 && dl[5] == 255 && dl[30] == 255 && dl[31] == 255 && dl[32] == 170 && dl[33] == 85 && dl[34] == 0 && dl[35] == 0, 'Light LCD filter edge columns')
    var none = r.outline_rasterize_subpixel(sq, p, SUBPIXEL_RGB, LCD_FILTER_NONE)
    var dn = none.sprite.data
    check(none.status == r.OUTLINE_RASTER_OK && dn[0] == 0 && dn[1] == 0 && dn[2] == 0 && dn[3] == 255 && dn[4] == 255 && dn[5] == 255, 'None LCD filter keeps only center stripe sample')
    check(dn[33] == 0 && dn[34] == 0 && dn[35] == 0, 'None LCD filter leaves final filtered column empty')

    // Vertical RGB stripes: scale y by 3, filter vertically.
    var vr = r.outline_rasterize_subpixel(sq, p, SUBPIXEL_VERTICAL_RGB, LCD_FILTER_DEFAULT)
    check(vr.status == r.OUTLINE_RASTER_OK && vr.sprite.width == 10 && vr.sprite.height == 12 && vr.sprite.left == 0 && vr.sprite.top == 11, 'vertical stripes: 10x12 left 0 top 11')
    var dv = vr.sprite.data
    check(dv[0] == 0 && dv[1] == 8 && dv[2] == 85 && dv[30] == 170 && dv[31] == 247 && dv[32] == 255, 'vertical filter top edge [0,8,85], [170,247,255]')
    check(dv[(10 * 5 + 5) * 3] == 255 && dv[(10 * 5 + 5) * 3 + 1] == 255 && dv[(10 * 5 + 5) * 3 + 2] == 255, 'vertical interior pixel opaque')

    // Widen/embolden uses zeno Stroke with Stroke.scale=true: on a 10px
    // rectangle widen=12 (widen_px=10*12*(1/24)/3=1.6667) expands half a
    // stroke each side before the 3x stripe scale: x -3..33, y -1..11 => mask
    // left -3 width36 at.top11; subpixel filter expands to 14x12 left -2 top11.
    var pw = r.outline_raster_params_default(10.0)
    pw.widen = 12
    var wr = r.outline_rasterize_subpixel(sq, pw, SUBPIXEL_RGB, LCD_FILTER_DEFAULT)
    check(wr.status == r.OUTLINE_RASTER_OK && wr.sprite.width == 14 && wr.sprite.height == 12 && wr.sprite.left == -2 && wr.sprite.top == 11, 'subpixel widen uses zeno Stroke scale and expands stripe bounds')
    var wg = r.outline_rasterize(sq, pw)
    check(wg.status == r.OUTLINE_RASTER_OK && wg.sprite.width == 12 && wg.sprite.height == 12 && wg.sprite.left == -1 && wg.sprite.top == 11, 'grayscale widen uses zeno miter stroke bounds')

    // Glyph cache key includes raster kind + subpixel order/filter, and stores
    // gamma-mapped subpixel sprites (CPUI GlyphCache::get maps every byte).
    var gc = r.glyph_cache_new(false)
    var keyrgb = r.glyph_key_t{slot: 1, glyph: 70, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_SUBPIXEL, raster_order: SUBPIXEL_RGB, raster_filter: LCD_FILTER_DEFAULT, hinted: false}
    var keybgr = r.glyph_key_t{slot: 1, glyph: 70, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_SUBPIXEL, raster_order: SUBPIXEL_BGR, raster_filter: LCD_FILTER_DEFAULT, hinted: false}
    var keygray = r.glyph_key_t{slot: 1, glyph: 70, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, raster_order: 0, raster_filter: 0, hinted: false}
    var srgb = gc.store_outline_glyph(keyrgb, 0 as i16, sq, 10.0, 10.0, 4)
    var sbgr = gc.store_outline_glyph(keybgr, 0 as i16, sq, 10.0, 10.0, 4)
    var sgray = gc.store_outline_glyph(keygray, 0 as i16, sq, 10.0, 10.0, 4)
    check(srgb.ok && srgb.value.format == r.GLYPH_FORMAT_SUBPIXEL && srgb.value.width == 12 && srgb.value.height == 10 && srgb.value.size == 360, 'store_outline_glyph caches subpixel sprite')
    check(sbgr.ok && sbgr.value.format == r.GLYPH_FORMAT_SUBPIXEL && byte_of(sbgr.value, 0) == byte_of(srgb.value, 2) && byte_of(sbgr.value, 2) == byte_of(srgb.value, 0), 'cache keeps RBG/BGR order entries distinct')
    check(sgray.ok && sgray.value.format == r.GLYPH_FORMAT_COVERAGE && sgray.value.width == 10 && sgray.value.height == 10, 'grayscale and subpixel keys remain distinct entries')
    var gamma = r.text_gamma_table_dark(false)
    check(byte_of(srgb.value, 0) == gamma[0] && byte_of(srgb.value, 1) == gamma[8] && byte_of(srgb.value, 2) == gamma[85], 'subpixel sprite bytes are gamma mapped at cache insertion')
    var filter_key = r.glyph_key_t{slot: 1, glyph: 70, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_SUBPIXEL, raster_order: SUBPIXEL_RGB, raster_filter: LCD_FILTER_LIGHT, hinted: false}
    var sfilter = gc.store_outline_glyph(filter_key, 0 as i16, sq, 10.0, 10.0, 4)
    check(sfilter.ok && byte_of(sfilter.value, 0) == gamma[0] && byte_of(sfilter.value, 1) == gamma[0] && byte_of(sfilter.value, 2) == gamma[85], 'filter is part of GlyphKey cache key')
    gamma.deinit()

    println('subpixel_raster tests:', g_pass, 'passed,', g_fail, 'failed')
}
