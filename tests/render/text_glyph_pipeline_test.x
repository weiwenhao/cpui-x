import allocator as ac
import cpui.src.font.{
    OUTLINE_CMD_CLOSE, OUTLINE_CMD_CUBIC, OUTLINE_CMD_LINE, OUTLINE_CMD_MOVE, OUTLINE_CMD_QUAD, RASTER_GRAYSCALE,
    TEXT_DIRECTION_LTR, desktop_text_settings_default, desktop_text_settings_t, outline_close, outline_command_t,
    outline_cubic, outline_font_bold, outline_font_italic, outline_font_new, outline_font_round_weight,
    outline_glyph_from_units, outline_line, outline_map_point, outline_metrics_default, outline_metrics_from_units,
    outline_move, outline_quad, rendering_desktop, shaper_settings_eq, shaper_settings_t, text_antialias_system,
}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }

fn main() {
    // ---------- shaper settings ----------
    var s = shaper_settings_t{slot: 1, optical: 0, script: 0, rtl: false, ligatures: true, tabular: false, kerning: true}
    var s2 = shaper_settings_t{slot: 1, optical: 0, script: 0, rtl: false, ligatures: false, tabular: true, kerning: false}
    check(shaper_settings_eq(s, s) && !shaper_settings_eq(s, s2), 'settings equality')

    // ---------- glyph cache: quarter sizes, widening, whitespace ----------
    var gc = r.glyph_cache_new(false)
    check(gc.revision == 1 && !gc.hinting, 'glyph cache defaults')

    // ---------- glyph sprite generations + lookup visibility ----------
    var key = r.glyph_key_t{slot: 1, glyph: 65, size: 48, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: 0, hinted: false}
    var sdata = vec<u8>.alloc(&ac.heap, 0, 4)
    sdata[0] = 10
    sdata[1] = 20
    sdata[2] = 30
    sdata[3] = 40
    var spr = r.glyph_sprite_t{width: 2, height: 2, left: 1, top: 2, format: r.GLYPH_FORMAT_COVERAGE, data: sdata}
    gc.store_glyph(key, 0, spr)
    var got = gc.lookup_glyph(key, 0)
    check(got.ok && got.value.width == 2 && got.value.height == 2 && got.value.size == 4 && *((got.value.data as int + 2) as anyptr as ptr<u8>) == 30, 'store_glyph / visible lookup returns sprite')
    check(gc.glyph_cached(key, 0) && !gc.lookup_glyph(key, 5).ok, 'missing optical entry not visible')
    var edata = vec<u8>.alloc(&ac.heap, 0, 0)
    var empty = r.glyph_sprite_t{width: 0, height: 0, left: 0, top: 0, format: r.GLYPH_FORMAT_COVERAGE, data: edata}
    gc.store_glyph(key, 5, empty)
    var evis = gc.lookup_glyph(key, 5)
    check(gc.glyph_cached(key, 5) && !evis.ok, 'cached empty glyph is present but not visible')
    gc.glyphs.new_gen.bytes = 2097153
    gc.new_frame()
    check(gc.glyphs.old_gen.entries.len() == 2 && gc.glyphs.new_gen.entries.len() == 0, 'new_frame rotates glyph generation over 2 MiB soft cap')
    var old_read = gc.lookup_glyph(key, 0)
    check(old_read.ok && near(old_read.value.width as f32, 2.0), 'old glyph generation is still readable')
    check(gc.glyphs.new_gen.entries.len() == 1 && gc.glyphs.old_gen.entries[0].gone && !gc.glyphs.old_gen.entries[1].gone && gc.glyphs.new_gen.bytes > 0, 'reading an old glyph moves it to the new generation')
    gc.store_glyph(key, 0, spr)
    check(gc.glyphs.new_gen.entries.len() == 1, 're-storing a glyph of the new generation keeps one entry')
    var key2 = r.glyph_key_t{slot: 2, glyph: 66, size: 48, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: 0, hinted: false}
    gc.glyphs.new_gen.bytes = gc.glyphs.hard + 1
    // The cache takes the bytes of a sprite.
    spr.data = vec<u8>.alloc(&ac.heap, 7, 4)
    gc.store_glyph(key2, 0, spr)
    check(gc.glyphs.new_gen.entries.len() == 1 && gc.glyphs.new_gen.entries[0].key.glyph == 66 && gc.glyphs.old_gen.entries.len() == 1 && gc.glyphs.old_gen.entries[0].key.glyph == 65, 'hard-limit rotation keeps previous new as old then inserts')
    gc.set_fonts()
    check(gc.revision == 2 && gc.glyphs.new_gen.entries.len() == 0 && gc.glyphs.old_gen.entries.len() == 0, 'set_fonts bumps revision and clears caches')
    var gc_second = r.glyph_cache_new(false)
    check(gc_second.revision == 1, 'each glyph cache starts at its own revision')

    // ---------- punctuation blank cache + squeeze trim ----------
    check(!r.glyph_mark_for(0, 10, 20.0, 65).ok, 'non-candidate char creates no mark')

    // ---------- line measurement APIs ----------
    var ml = r.shaped_line_new(TEXT_DIRECTION_LTR)
    ml.width = 15.0
    ml.clusters.push(r.line_cluster_t{start: 0, end: 2, x: 0.0, w: 10.0, rtl: false, pen: 0.0, glyph: 0})
    ml.clusters.push(r.line_cluster_t{start: 2, end: 3, x: 10.0, w: 5.0, rtl: false, pen: 10.0, glyph: 1})
    ml.glyphs.push(r.line_glyph_t{slot: 0, id: 1, x: 0.0, y: 0.0, base: 102})
    ml.glyphs.push(r.line_glyph_t{slot: 0, id: 2, x: 10.0, y: 0.0, base: 120})
    check(ml.measure_range(0, 3) == 15.0 && ml.measure_range(1, 3) == 5.0 && ml.measure_range(3, 3) == 0.0, 'measure_range uses cut pens')
    var adv = ml.char_advances('fix')
    check(adv.len() == 3 && adv[0] == 10.0 && adv[1] == 0.0 && adv[2] == 5.0, 'char_advances: ligature makes first char own advance, second is 0')

    // ---------- small caches ----------
    var gm = r.glyph_cache_new(true)
    [u8; 16] gasp = [0,0, 0,2, 0,12, 0,1, 0,20, 0,4, 0,30, 0,1]
    check(gm.grid_fits_for(0, 12 as u32, &gasp[0] as anyptr, 16), 'gasp grid fit true at 12ppem')
    check(!gm.grid_fits_for(0, 20 as u32, &gasp[0] as anyptr, 16), 'gasp grid fit false at 20ppem')
    check(gm.grid_fits_for(0, 12 as u32, &gasp[0] as anyptr, 16) && gm.grid_fits.len() == 2, 'gasp cache hit for earlier ppem')
    var aa = text_antialias_system()
    var sys = rendering_desktop(desktop_text_settings_default())
    var dec = gm.raster_decide(0, 48, aa, true, sys, &gasp[0] as anyptr, 16)
    check(dec.hinted && dec.raster.kind == RASTER_GRAYSCALE, 'raster_decide: hinted at whole ppem when gasp fits')
    var dec2 = gm.raster_decide(0, 49, aa, true, sys, &gasp[0] as anyptr, 16)
    check(!dec2.hinted, 'raster_decide: non-whole quarter size is not hinted')
    var gnf = r.glyph_cache_new(false)
    var dec3 = gnf.raster_decide(0, 48, aa, true, sys, &gasp[0] as anyptr, 16)
    check(!dec3.hinted, 'raster_decide: hinting disabled -> not hinted')
    var nd = desktop_text_settings_t{antialias_kind: 1, antialias_order: 0, has_hinting: true, hinting: false}
    check(gm.set_desktop(nd) && !gm.set_desktop(nd), 'set_desktop returns whether it changed')
    check(!rendering_desktop(nd).hinting, 'rendering_desktop respects disabled hinting')

    // ---------- outline types ----------
    check(OUTLINE_CMD_MOVE == 0 && OUTLINE_CMD_LINE == 1 && OUTLINE_CMD_QUAD == 2 && OUTLINE_CMD_CUBIC == 3 && OUTLINE_CMD_CLOSE == 4, 'outline command kinds')
    var path = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 5)
    path[0] = outline_move(100.0, 200.0)
    path[1] = outline_line(300.0, -100.0)
    path[2] = outline_quad(100.0, 200.0, 300.0, 200.0)
    path[3] = outline_cubic(0.0, 0.0, 100.0, 100.0, 250.0, 0.0)
    path[4] = outline_close()
    var og = outline_glyph_from_units(path, 600.0, 1000.0, 0.25)
    check(og.ok && near(og.value.advance, 0.6) && og.value.outline.len() == 5, 'outline glyph from font units: advance/upem and 5 commands')
    check(near(og.value.outline[0].x0, 0.15) && near(og.value.outline[0].y0, -0.2), 'MoveTo map: (x+y*skew)/upem, -y/upem')
    check(near(og.value.outline[1].x0, 0.275) && near(og.value.outline[1].y0, 0.1), 'LineTo shear map')
    check(near(og.value.outline[2].x1, 0.35) && near(og.value.outline[2].y1, -0.2) && og.value.outline[4].kind == OUTLINE_CMD_CLOSE, 'QuadTo maps endpoint; Close preserved')
    check(near(og.value.outline[3].x2, 0.25) && near(og.value.outline[3].y2, 0.0), 'CubicTo maps final point')
    var plain = outline_map_point(100.0, 200.0, 1000.0, 0.0)
    check(near(plain[0], 0.1) && near(plain[1], -0.2), 'outline_map_point without skew')
    check(!outline_glyph_from_units(path, 600.0, 0.0, 0.0).ok, 'zero upem -> outline unreadable')
    var md = outline_metrics_from_units(800.0, -200.0, 500.0, 1000.0, true)
    check(near(md.ascent, 0.8) && near(md.descent, 0.2) && near(md.x_height, 0.5), 'outline metrics from units')
    var mnx = outline_metrics_from_units(800.0, -200.0, 0.0, 1000.0, false)
    check(near(mnx.x_height, 0.5), 'missing x-height falls back to 0.5')
    var mdef = outline_metrics_default()
    check(near(mdef.ascent, 0.8) && near(mdef.descent, 0.2) && near(mdef.x_height, 0.5), 'default outline metrics 0.8/0.2/0.5')
    check(outline_font_round_weight(650) == 700 && outline_font_round_weight(90) == 100 && outline_font_round_weight(950) == 900 && outline_font_round_weight(400) == 400, 'outline weight clamp/round to hundreds')
    var of = outline_font_new()
    check(of.weight == 400 && !of.italic, 'outline font default regular upright')
    var ofb = outline_font_bold(of)
    var ofbi = outline_font_italic(ofb)
    check(ofb.weight == 700 && ofbi.weight == 700 && ofbi.italic && of.weight == 400, 'outline font bold/italic builders copy')

    println('text_glyph_pipeline tests:', g_pass, 'passed,', g_fail, 'failed')
}
