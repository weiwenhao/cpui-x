import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var sg = r.shaped_glyphs_new()
    sg.glyphs.push(r.shaped_glyph_pos_t{id: 1, dx: 1.0, dy: 0.0, advance: 5.0})
    sg.glyphs.push(r.shaped_glyph_pos_t{id: 2, dx: 0.0, dy: 0.0, advance: 3.0})
    check(sg.advance() == 8.0, 'Shaped.advance sums normal glyphs')
    var sg2 = r.shaped_glyphs_new()
    sg2.glyphs.push(r.shaped_glyph_pos_t{id: 1, dx: 4.0, dy: 0.0, advance: 5.0})
    sg2.glyphs.push(r.shaped_glyph_pos_t{id: 2, dx: 0.0, dy: 0.0, advance: 1.0})
    check(sg2.advance() == 9.0, 'Shaped.advance max right edge overshoots pen')
    var rg = r.resolved_glyph_t{slot: 1, glyph: 2, advance: 5.0, font_advance: 4.5, widen: 1}
    check(rg.advance == 5.0 && rg.widen == 1, 'Resolved glyph fields')
    sg.glyphs.deinit(); sg2.glyphs.deinit()
    check(r.GLYPH_FORMAT_COVERAGE == 0 && r.GLYPH_FORMAT_SUBPIXEL == 1 && r.GLYPH_FORMAT_COLOR == 2, 'GlyphFormat constants')
    println('glyphs_data tests:', g_pass, 'passed,', g_fail, 'failed')
}
