import cpui.src.font.{
    FONT_KIND_UI, TEXT_DIRECTION_LTR, font_sfnt_advance, font_sfnt_glyph, font_sfnt_open, font_system_new,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// A line laid out with a table-stripped subset of Inter-Regular.ttf (A B 1 space): head/hhea/maxp/hmtx/cmap and
// empty glyf/loca, so cmap, advances and metrics are read from real font bytes.
int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.002 }

const LATIN_LEN = 352

fn main() {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    [u8; 336] punct = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,48,41,48,85,0,0,1,4,0,0,0,60,103,108,121,102,0,0,0,0,0,0,1,76,0,0,0,1,104,101,97,100,35,14,9,171,0,0,0,124,0,0,0,54,104,104,101,97,4,138,2,202,0,0,0,180,0,0,0,36,104,109,116,120,4,68,2,248,0,0,0,248,0,0,0,10,108,111,99,97,0,0,0,0,0,0,1,64,0,0,0,10,109,97,120,112,0,5,0,1,0,0,0,216,0,0,0,32,0,1,0,0,0,2,1,6,27,172,54,133,95,15,60,245,0,3,3,232,0,0,0,0,220,176,36,167,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,6,0,2,0,0,0,0,0,0,0,1,0,0,4,136,254,224,0,0,3,232,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,4,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,3,232,0,100,0,52,2,148,0,40,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,40,0,0,0,6,0,4,0,1,0,2,48,2,48,13,255,255,0,0,48,2,48,12,255,255,207,255,207,246,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]

    // ---------- bytes -> sfnt face, cmap, advances, metrics ----------
    var face = font_sfnt_open(&latin[0] as anyptr, LATIN_LEN, 0 as u32)
    var face_fonts = tk.font_system_of(&latin[0] as anyptr, LATIN_LEN)
    if face.ok {
        check(true, 'tiny latin TTF opens from bytes')
    } else {
        check(false, 'tiny latin TTF opens from bytes')
    }
    check(face.units_per_em == 2048 && face.num_glyphs == 5, 'tiny face head/maxp fields')
    check(font_sfnt_glyph(face, 65) == 1 && font_sfnt_glyph(face, 66) == 2 && font_sfnt_glyph(face, 32) == 4 && font_sfnt_glyph(face, 63) == 0, 'font_sfnt cmap maps A/B/space and misses ?')
    check(font_sfnt_advance(face, 1 as u16) == 1413 && font_sfnt_advance(face, 2 as u16) == 1340 && font_sfnt_advance(face, 4 as u16) == 576, 'font_sfnt hmtx advances')
    var m = face_fonts.metrics_loaded_ref(FONT_KIND_UI, 0, 20.0)
    check(near(m.ascent, 19.375) && near(m.descent, 4.82421875) && near(m.cell, 13.125), 'font_sfnt metrics scaled to size')

    // ---------- LTR layout from cmap + advances ----------
    var lay = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AB A')
    check(lay.status == 1 && lay.glyph_count == 4 && lay.missing == 0, 'layout status/glyph/missing counts')
    check(lay.line.clusters.len() == 4 && lay.line.glyphs.len() == 4, 'layout has one cluster and glyph per scalar')
    check(lay.line.glyphs[0].id == 1 && lay.line.glyphs[1].id == 2 && lay.line.glyphs[2].id == 4 && lay.line.glyphs[3].id == 1, 'layout glyph ids through cmap')
    check(lay.line.glyphs[0].base == 65 && lay.line.glyphs[1].base == 66 && lay.line.glyphs[2].base == 32 && lay.line.glyphs[3].base == 65, 'layout base scalars')
    var a_adv = (1413.0 as f32) * 20.0 / 2048.0
    var b_adv = (1340.0 as f32) * 20.0 / 2048.0
    var sp_adv = (576.0 as f32) * 20.0 / 2048.0
    check(near(lay.line.clusters[0].w, a_adv) && near(lay.line.clusters[1].w, b_adv) && near(lay.line.clusters[2].w, sp_adv) && near(lay.width, a_adv + b_adv + sp_adv + a_adv), 'layout advances from hmtx/upem and width sum')
    check(near(lay.line.clusters[0].x, 0.0) && near(lay.line.clusters[1].x, a_adv) && near(lay.line.clusters[2].x, a_adv + b_adv) && near(lay.line.clusters[3].x, a_adv + b_adv + sp_adv), 'layout cluster pen positions')
    check(lay.line.clusters[0].start == 0 && lay.line.clusters[0].end == 1 && lay.line.clusters[2].start == 2 && lay.line.clusters[2].end == 3 && lay.line.clusters[3].end == 4, 'layout byte ranges')
    check(lay.line.dir == TEXT_DIRECTION_LTR && !lay.line.rtl && near(lay.line.width, lay.width), 'layout LTR line matches width')
    check(near(lay.ascent, 19.375) && near(lay.descent, 4.82421875) && near(lay.size, 20.0), 'layout ascent/descent/quantized size')
    check(near(face_fonts.measure_text(FONT_KIND_UI, 0, 20.0, 'AB A').width, lay.width), 'measure_text matches layout width')
    check(near(lay.line.glyphs[0].x, 0.0) && near(lay.line.glyphs[1].x, a_adv) && near(lay.line.glyphs[2].x, a_adv + b_adv), 'layout glyph x follows pen')

    // size quantization and missing/newline handling
    var lay_q = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.1, 'A')
    check(near(lay_q.size, 20.0) && near(lay_q.width, a_adv), 'layout quantizes size to quarter pixels')
    var lay_q2 = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.2, 'A')
    check(near(lay_q2.size, 20.25) && lay_q2.width > a_adv, 'layout size 20.2 rounds up to 20.25')
    var lay_missing = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'A?')
    check(lay_missing.status == 1 && lay_missing.glyph_count == 2 && lay_missing.missing == 1 && lay_missing.line.glyphs[1].id == 0, 'missing glyph counted and mapped to gid 0')
    check(near(lay_missing.width, a_adv + (1344.0 as f32) * 20.0 / 2048.0), 'missing glyph uses hmtx gid 0 advance')
    var lay_nl = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'A\nB')
    check(lay_nl.glyph_count == 2 && lay_nl.missing == 0 && near(lay_nl.width, a_adv + b_adv) && lay_nl.line.clusters[1].start == 2, 'newline skipped in single-line layout')
    var none = font_system_new()
    var badlay = r.text_system_layout(none, FONT_KIND_UI, 0, 12.0, 'A')
    check(!font_sfnt_open(&latin[0] as anyptr, 8, 0 as u32).ok, 'truncated font bytes fail to open')
    check(badlay.status == 0 && badlay.width == 0.0 && badlay.line.clusters.len() == 0, 'a layout without fonts is status 0')
    var zero = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 0.0, 'A')
    check(zero.status == 0, 'zero size layout status 0')

    println('text_pipeline tests:', g_pass, 'passed,', g_fail, 'failed')
}
