import cpui.src.font.{text_bold_ratio}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.glyph_squeeze_for(8, 10) == 4 && r.glyph_squeeze_for(0, 10) == 5 && r.glyph_squeeze_for(9, 10) == 2, 'glyph squeeze_for ceil/clamp')
    check(r.glyph_widening(0) == 0.0 && r.glyph_widening(100) == 100.0 * text_bold_ratio() / 3.0, 'glyph widening uses BOLD_RATIO=1/24')
    var k = r.glyph_key_t{slot: 1, glyph: 2, size: 56, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: 0, hinted: true}
    check(k.size == 56 && k.hinted, 'GlyphKey fields')
    [u8; 16] gasp = [0,0, 0,2, 0,12, 0,1, 0,20, 0,4, 0,30, 0,1]
    check(r.glyph_grid_fits_at(&gasp[0] as anyptr, 16, 12) == true, 'gasp v0 gridfit true')
    check(r.glyph_grid_fits_at(&gasp[0] as anyptr, 16, 20) == false, 'gasp v0 symmetric behavior false')
    check(r.glyph_grid_fits_at(&gasp[0] as anyptr, 3, 12) == true, 'gasp missing -> true')
    println('glyphs_helpers tests:', g_pass, 'passed,', g_fail, 'failed')
}
