import allocator as ac
import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_KIND_UI, FONT_PLATFORM_WEB, OUTLINE_CMD_QUAD, font_catalog_count, font_catalog_new,
    font_set_default, font_sfnt_advance, font_sfnt_glyph, font_sfnt_metrics, font_sfnt_open, font_sfnt_outline,
    font_spec_path, font_system_load_catalog, font_system_t,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Phase 4: real glyf outlines + FontSystem slot wiring + Ui measurement API.
// Embedded tiny real TTF is a table-stripped subset of the repo's Inter-Regular
// (glyphs A, V, e, U+0301 acutecomb, space; head/hhea/maxp/hmtx/cmap/loca/glyf/GPOS
// kept). Outlines and GPOS A/V kerning are real font data.
int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.004 }

const FONT_LEN = 1628

fn count_non_bg(r.renderer_software_t rr, u32 bg):int {
    var n = 0
    var i = 0
    var total = (rr.width * rr.height) as int
    for i < total {
        if rr.pixels[i] != bg { n += 1 }
        i += 1
    }
    return n
}

fn compare_system_draw(ptr<font_system_t> system, string text, f32 width) {
    var background = r.color_hex(0x262a30)
    var reference = r.renderer_software_new(width, 48.0, 1.5, background)
    var actual = r.renderer_software_new(width, 48.0, 1.5, background)
    var trial = 0
    for trial < 4 {
        var original = reference.begin()
        var optimized = actual.begin()
        var clip = original.bounds_rect()
        var color = r.color_hex(0xaebdef).alpha(0.7)
        if trial == 1 { clip = r.rect_new(5.25, 14.5, 21.0, 13.0) }
        if trial == 2 { clip = r.rect_new(0.0, 0.0, width, 1.0) }
        var expected = original.draw_text_system(system, FONT_KIND_UI, 0, 20.12, -0.375, 34.25, text, color, clip, 4)
        var pen = r.frame_text_draw_system_layout(&optimized, system, r.text_system_layout_ref(system, FONT_KIND_UI, 0, 20.12, text), -0.375, 34.25, color, clip, 4)
        reference.end(true)
        actual.end(true)
        var equal = expected == pen && reference.glyphs.glyphs.new_gen.bytes == actual.glyphs.glyphs.new_gen.bytes
        var index = 0
        for index < reference.pixels.len() {
            if reference.pixels[index] != actual.pixels[index] { equal = false; break }
            index += 1
        }
        check(equal, 'FontSystem cached draw matches reference pixels, pen and sprite bytes')
        trial += 1
    }
}

fn main() {
    [u8; 1628] font_bytes = [0,1,0,0,0,8,0,128,0,3,0,0,71,80,79,83,112,210,95,93,0,0,5,168,0,0,0,180,99,109,97,112,0,198,3,247,0,0,1,32,0,0,0,84,103,108,121,102,67,235,229,254,0,0,1,132,0,0,4,36,104,101,97,100,47,71,136,138,0,0,0,140,0,0,0,54,104,104,101,97,13,72,9,160,0,0,0,196,0,0,0,36,104,109,116,120,23,52,2,192,0,0,1,8,0,0,0,24,108,111,99,97,5,120,4,234,0,0,1,116,0,0,0,14,109,97,120,112,1,254,14,233,0,0,0,232,0,0,0,32,0,1,0,0,0,4,0,66,106,242,119,25,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,169,126,0,52,254,96,5,81,7,64,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,52,254,3,5,81,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,0,1,0,0,0,6,0,72,0,10,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,133,0,52,4,170,0,104,0,0,0,168,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,64,0,0,0,12,0,8,0,2,0,4,0,32,0,65,0,86,0,101,3,1,255,255,0,0,0,32,0,65,0,86,0,101,3,1,255,255,255,229,255,192,255,172,255,158,253,3,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,56,1,114,1,160,1,244,2,18,2,18,0,0,0,10,1,72,254,96,3,248,7,64,0,3,0,7,0,19,0,29,0,35,0,47,0,57,0,63,0,67,0,71,1,154,64,11,25,1,11,13,1,76,20,1,11,1,75,75,176,40,80,88,64,144,0,7,5,6,6,7,114,0,1,0,20,19,1,20,103,21,1,19,38,22,2,18,17,19,18,103,0,17,37,1,16,34,17,16,103,0,34,33,1,15,14,34,15,103,0,14,0,25,24,14,25,103,0,29,27,24,29,87,26,1,24,39,1,27,23,24,27,103,0,23,40,1,30,28,23,30,103,0,28,36,9,2,5,7,28,5,103,0,6,0,8,4,6,8,104,0,4,35,1,3,32,4,3,103,0,32,0,31,2,32,31,103,0,2,0,12,13,2,12,103,0,13,0,11,10,13,11,103,0,10,0,0,10,87,0,10,10,0,95,0,0,10,0,79,27,64,145,0,7,5,6,5,7,6,128,0,1,0,20,19,1,20,103,21,1,19,38,22,2,18,17,19,18,103,0,17,37,1,16,34,17,16,103,0,34,33,1,15,14,34,15,103,0,14,0,25,24,14,25,103,0,29,27,24,29,87,26,1,24,39,1,27,23,24,27,103,0,23,40,1,30,28,23,30,103,0,28,36,9,2,5,7,28,5,103,0,6,0,8,4,6,8,104,0,4,35,1,3,32,4,3,103,0,32,0,31,2,32,31,103,0,2,0,12,13,2,12,103,0,13,0,11,10,13,11,103,0,10,0,0,10,87,0,10,10,0,95,0,0,10,0,79,89,64,94,58,58,48,48,36,36,30,30,8,8,4,4,71,70,69,68,67,66,65,64,58,63,58,63,62,61,60,59,48,57,48,57,56,55,54,53,52,51,50,49,36,47,36,47,46,45,44,43,42,41,40,39,38,37,30,35,30,35,34,33,32,31,29,28,27,26,24,23,22,21,8,19,8,19,18,17,16,15,14,13,12,11,10,9,4,7,4,7,18,17,16,41,6,25,43,1,33,17,33,1,17,33,17,1,17,33,17,35,21,51,53,51,21,35,53,3,21,33,53,35,55,53,33,21,51,3,21,33,53,35,53,39,21,33,53,35,53,51,53,33,21,51,21,3,21,51,53,51,53,33,21,51,21,7,21,33,53,35,21,17,35,53,51,3,35,53,51,3,248,253,80,2,176,254,8,1,64,254,192,1,64,192,64,64,192,64,1,64,215,215,254,192,216,216,1,64,128,192,1,64,144,144,254,192,112,112,192,128,254,192,128,128,1,64,64,192,192,128,64,64,254,96,8,224,250,0,255,0,1,0,1,128,255,0,1,0,128,64,128,192,252,128,64,64,127,65,64,5,192,224,64,160,128,64,64,96,64,64,96,253,192,64,160,64,64,96,128,64,224,160,253,64,128,3,224,96,0,0,2,0,52,0,0,5,81,5,210,0,7,0,16,0,44,64,41,13,1,4,0,1,76,0,4,0,2,1,4,2,104,0,0,0,86,77,5,3,2,1,1,87,1,78,0,0,9,8,0,7,0,7,17,17,17,6,11,25,43,51,1,51,1,35,3,33,3,19,33,3,38,38,39,6,6,7,52,2,29,220,2,36,200,149,253,154,144,202,1,241,108,27,68,48,47,70,24,5,210,250,46,1,160,254,96,2,70,1,46,75,217,162,165,220,69,0,1,0,52,0,0,5,81,5,210,0,12,0,33,64,30,6,1,2,0,1,76,1,1,0,0,86,77,3,1,2,2,87,2,78,0,0,0,12,0,12,24,17,4,11,24,43,33,1,51,1,22,22,23,54,54,55,1,51,1,2,88,253,220,200,1,59,25,71,47,47,71,24,1,51,202,253,226,5,210,252,140,69,223,160,164,219,69,3,116,250,46,0,2,0,104,255,232,4,70,4,108,0,24,0,32,0,59,64,56,22,21,2,3,2,1,76,0,4,0,2,3,4,2,103,0,5,5,1,97,0,1,1,95,77,0,3,3,0,97,6,1,0,0,96,0,78,1,0,30,28,26,25,19,17,15,14,9,7,0,24,1,24,7,11,22,43,5,34,38,2,53,52,18,54,51,50,30,2,21,21,33,22,22,51,50,54,55,23,6,6,1,33,38,38,35,34,6,6,2,116,162,235,127,124,227,152,89,173,141,84,252,216,7,187,149,99,143,31,174,39,237,253,255,2,112,13,153,138,96,139,80,24,144,1,2,172,172,1,6,148,59,131,214,155,75,175,187,87,85,48,127,157,2,162,143,179,90,146,0,0,1,0,168,4,240,1,253,6,22,0,3,0,31,177,6,100,68,64,20,0,0,1,0,133,2,1,1,1,118,0,0,0,3,0,3,17,3,11,23,43,177,6,0,68,19,19,51,3,168,140,201,194,4,240,1,38,254,218,0,0,1,0,0,0,10,0,60,0,88,0,4,68,70,76,84,0,26,99,121,114,108,0,38,103,114,101,107,0,38,108,97,116,110,0,38,0,4,0,0,0,0,255,255,0,1,0,1,0,4,0,0,0,0,255,255,0,1,0,0,0,2,107,101,114,110,0,14,107,101,114,110,0,20,0,0,0,1,0,0,0,0,0,2,0,0,0,0,0,1,0,4,0,9,0,8,0,1,0,8,0,1,0,2,0,0,0,8,0,2,0,40,0,4,0,0,0,50,0,60,0,3,0,4,0,0,0,0,255,187,255,152,0,0,0,0,0,30,255,116,0,0,255,152,255,116,0,30,0,1,0,3,0,1,0,2,0,3,0,1,0,1,0,2,0,1,0,2,0,1,0,1,0,3,0,2,0,3,0,1]

    var bg = r.color_hex(0x101010)
    var white = r.color_hex(0xffffff)

    // ---------- real TTF bytes -> cmap/hmtx/glyf/GPOS ----------
    var face = font_sfnt_open(&font_bytes[0] as anyptr, FONT_LEN, 0 as u32)
    var face_fonts = tk.font_system_of(&font_bytes[0] as anyptr, FONT_LEN)
    if face.ok {
        check(true, 'tiny real-glyf TTF opens from bytes')
    } else {
        check(false, 'tiny real-glyf TTF opens from bytes')
    }
    check(face.units_per_em == 2048 && face.num_glyphs == 6, 'tiny face units/glyph count')
    check(font_sfnt_glyph(face, 65) == 1 && font_sfnt_glyph(face, 86) == 2 && font_sfnt_glyph(face, 101) == 3 && font_sfnt_glyph(face, 0x301) == 4 && font_sfnt_glyph(face, 32) == 5, 'cmap maps A/V/e/acute/space')
    check(font_sfnt_advance(face, 1 as u16) == 1413 && font_sfnt_advance(face, 2 as u16) == 1413 && font_sfnt_advance(face, 3 as u16) == 1194 && font_sfnt_advance(face, 4 as u16) == 0 && font_sfnt_advance(face, 5 as u16) == 576, 'hmtx advances including zero-advance combining mark')
    // ---------- real glyf outline extraction + rasterizer ----------
    var oa = font_sfnt_outline(face, 1 as u16, 0.0 as f32)
    if oa.ok {
        check(oa.value.outline.len() >= 5, 'A has real glyf outline commands')
        check(near(oa.value.advance, 1413.0 / 2048.0), 'OutlineGlyph advance = hmtx/upem em')
        var has_quad = false
        var ci = 0
        for ci < oa.value.outline.len() {
            if oa.value.outline[ci].kind == OUTLINE_CMD_QUAD { has_quad = true }
            ci += 1
        }
        check(has_quad, 'A glyf outline contains quadratic curves')
        var orr = r.outline_rasterize(oa.value, r.outline_raster_params_default(48.0))
        check(orr.status == r.OUTLINE_RASTER_OK && orr.sprite.width > 10 && orr.sprite.height > 10, 'real A outline rasterizes to a sizeable coverage sprite')
    } else {
        check(false, 'A has real glyf outline commands')
    }
    var ov = font_sfnt_outline(face, 2 as u16, 0.0 as f32)
    check(ov.ok && ov.value.outline.len() > 0, 'V has real glyf outline')
    var oacute = font_sfnt_outline(face, 4 as u16, 0.0 as f32)
    if oacute.ok {
        check(oacute.value.outline.len() > 0 && near(oacute.value.advance, 0.0), 'combining acute has outline and zero advance')
    } else {
        check(false, 'combining acute has outline and zero advance')
    }
    // ---------- kerning-aware layout ----------
    var lay = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AV')
    var adv_a = (1413.0 as f32) * 20.0 / 2048.0
    var kern_px = (-140.0 as f32) * 20.0 / 2048.0
    check(lay.status == 1 && lay.glyph_count == 2 && lay.line.clusters.len() == 2, 'kerned layout status/count')
    check(lay.line.glyphs[0].id == 1 && lay.line.glyphs[1].id == 2, 'kerned layout cmap ids')
    check(near(lay.line.clusters[0].w, adv_a + kern_px), 'A cluster width includes GPOS kerning')
    check(near(lay.line.clusters[1].x, adv_a + kern_px) && near(lay.line.clusters[1].pen, adv_a + kern_px), 'V pen moves left by kerning')
    check(near(lay.width, adv_a * 2.0 + kern_px), 'total width includes kerning')
    check(lay.width < adv_a * 2.0, 'kerning reduces AV width')
    var lay_ae = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AA')
    check(lay_ae.status == 1 && near(lay_ae.line.clusters[0].w, adv_a + (30.0 as f32) * 20.0 / 2048.0), 'positive GPOS pair adjustment widens A,A')

    // ---------- combining marks attach to the preceding base cluster ----------
    var mark_text = 'é'
    var laym = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, mark_text)
    var adv_e = (1194.0 as f32) * 20.0 / 2048.0
    check(laym.status == 1 && laym.line.clusters.len() == 1 && laym.line.glyphs.len() == 2 && laym.glyph_count == 2, 'combining mark attaches to base cluster')
    check(laym.line.clusters[0].start == 0 && laym.line.clusters[0].end == 3, 'mark cluster covers base + mark UTF-8 bytes')
    check(laym.line.glyphs[0].id == 3 && laym.line.glyphs[0].base == 101 && laym.line.glyphs[1].id == 4 && laym.line.glyphs[1].base == 101, 'mark glyph inherits base char and has its own cmap id')
    check(near(laym.width, adv_e), 'zero mark advance keeps width')
    check(laym.missing == 0, 'mark glyph resolved with no missing')

    // ---------- Ui measure API (font_sfnt_t, size, text -> width/ascent/descent) ----------
    var mb = face_fonts.measure_text(FONT_KIND_UI, 0, 20.0, 'AV')
    check(mb.status == 1 && near(mb.width, lay.width), 'measure_box width matches kerned layout')
    check(near(mb.ascent, 19.375) && near(mb.descent, 4.82421875) && near(mb.line_height, 24.19921875), 'measure_box ascent/descent/line height from hhea')
    check(near(mb.metrics.ascent, 19.375) && near(mb.metrics.cell, 13.125), 'measure_box carries LineBox text_metrics_t')
    var mb_zero = face_fonts.measure_text(FONT_KIND_UI, 0, 0.0, 'AV')
    check(mb_zero.status == 0 && mb_zero.width == 0.0, 'measure_box rejects zero size')

    // ---------- FontSystem catalog + slot glyph/advance/outline wiring ----------
    var cat = font_catalog_new()
    var at = cat.add_face('/fonts/TinyOutline.ttf', &font_bytes[0] as anyptr, FONT_LEN, 0 as u32)
    check(at == 0 && font_catalog_count(cat) == 1, 'catalog accepts real tiny font bytes')
    var fset = font_set_default()
    fset.ui.push(font_spec_path('/fonts/TinyOutline.ttf'))
    var sys = font_system_load_catalog(fset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    if sys.ok {
        check(true, 'FontSystem loads catalog face')
    } else {
        check(false, 'FontSystem loads catalog face')
    }
    var gu = sys.glyph_for(FONT_KIND_UI, 0, false, false, 65)
    check(gu.found && gu.slot == 0 && gu.glyph == 1, 'FontSystem glyph_for resolves A to slot 0 glyph 1')
    var sys_o = sys.outline_for_glyph(0 as u8, 1 as u16, 0.0 as f32)
    if sys_o.ok {
        check(sys_o.value.outline.len() == oa.value.outline.len() && near(sys_o.value.advance, oa.value.advance), 'FontSystem outline_for_glyph returns real outline')
    } else {
        check(false, 'FontSystem outline_for_glyph returns real outline')
    }
    var slay = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AV')
    check(slay.status == 1 && slay.line.glyphs[0].slot == 0 && slay.line.glyphs[1].slot == 0 && slay.line.glyphs[0].id == 1 && slay.line.glyphs[1].id == 2, 'system layout resolves slots/glyphs')
    check(near(slay.width, lay.width) && near(slay.line.clusters[0].w, lay.line.clusters[0].w), 'system layout of another font system is the same')
    check(near(slay.ascent, 19.375) && near(slay.descent, 4.82421875), 'system layout metrics from loaded slot')
    var sm = sys.measure_text(FONT_KIND_UI, 0, 20.0, 'AV')
    check(sm.status == 1 && near(sm.width, lay.width) && near(sm.ascent, 19.375) && near(sm.descent, 4.82421875), 'FontSystem measure_text returns width/ascent/descent')
    var smu = sys.measure_ui_text(20.0, 'AV')
    check(smu.status == 1 && near(smu.width, lay.width), 'FontSystem measure_ui_text convenience')
    var metrics = sys.metrics_loaded_ref(FONT_KIND_UI, 0, 16.125)
    var direct = font_sfnt_metrics(face, 16.125)
    check(metrics.ascent == direct.ascent && metrics.descent == direct.descent && metrics.cell == direct.cell && metrics.x_height == direct.x_height && metrics.cap_height == direct.cap_height, 'slot metrics scale at the original unquantized size')
    compare_system_draw(&sys, 'AV é VA', 96.0)
    compare_system_draw(&sys, 'A。「V', 96.0)
    var long_run = vec<u8>.alloc(&ac.heap, 65 as u8, 150)
    var long_text = string.alloc(&ac.heap, &long_run[0] as anyptr, long_run.len())
    compare_system_draw(&sys, long_text, 2400.0)
    long_text.deinit()
    long_run.deinit()
    var smm = sys.measure_text(FONT_KIND_UI, 0, 20.0, mark_text)
    check(smm.status == 1 && near(smm.width, adv_e), 'FontSystem measure_text handles mark cluster width')
    var slaym = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, mark_text)
    check(slaym.status == 1 && slaym.line.clusters.len() == 1 && slaym.line.glyphs.len() == 2 && slaym.line.glyphs[1].id == 4, 'FontSystem system layout forms mark cluster')

    // ---------- rendering through frame_t with real outlines ----------
    var rr = r.renderer_software_new(80.0, 48.0, 1.0, bg)
    var fr = rr.begin()
    var pend = fr.draw_text_system(&sys, FONT_KIND_UI, 0, 20.0, 4.0, 36.0, 'AV', white, fr.bounds_rect(), 4)
    rr.end(true)
    var painted = count_non_bg(rr, 0xff101010)
    check(near(pend, 4.0 + lay.width), 'a line drawn returns kerned pen')
    check(painted > 100, 'real A/V glyf outlines paint pixels')
    // A and V real glyphs cover distinct interior pixels; V is shifted by kerning.
    check(painted < 48 * 80, 'painted pixels stay inside the frame')

    // mark cluster drawing: e + combining acute has more painted pixels than e alone
    var rr4 = r.renderer_software_new(48.0, 48.0, 1.0, bg)
    var fr4 = rr4.begin()
    var p4 = fr4.draw_text_system(&sys, FONT_KIND_UI, 0, 20.0, 4.0, 36.0, 'e', white, fr4.bounds_rect(), 4)
    rr4.end(true)
    var base_px = count_non_bg(rr4, 0xff101010)
    var rr5 = r.renderer_software_new(48.0, 48.0, 1.0, bg)
    var fr5 = rr5.begin()
    var p5 = fr5.draw_text_system(&sys, FONT_KIND_UI, 0, 20.0, 4.0, 36.0, mark_text, white, fr5.bounds_rect(), 4)
    rr5.end(true)
    var mark_px = count_non_bg(rr5, 0xff101010)
    check(near(p4, p5) && mark_px > base_px, 'mark cluster paints base + combining acute at base pen')

    println('text_pipeline_system tests:', g_pass, 'passed,', g_fail, 'failed')
}
