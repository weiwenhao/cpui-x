import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_KIND_UI, FONT_PLATFORM_WEB, font_catalog_new, font_set_default, font_sfnt_glyph,
    font_sfnt_open, font_spec_path, font_system_load_catalog,
}
import cpui.src.render as r

// R4: CPUI color.rs COLR v0 + CPAL test. The embedded font is the equivalent
// of cpui test_font::color_font: glyph A (1) is colored by two rectangle
// layers, B (2) opaque red [600x600 units at 0,0], C (3) half-transparent
// blue [300..900] over it. CPUI expected (antialias/color tests):
// A at 10px => left0 top9 9x9; pixel(1,7)=red, pixel(7,1)=blue128,
// pixel(4,4)=[127,0,128,255], pixel(1,1)=clear.
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn px(r.glyph_sprite_t s, int x, int y, int c):int {
    return s.data[(y * (s.width as int) + x) * 4 + c] as int
}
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
const COLOR_FONT_LEN = 1020

fn main() {
    [u8; COLOR_FONT_LEN] font = [0,1,0,0,0,12,0,128,0,3,0,64,67,79,76,82,0,7,0,39,0,0,3,200,0,0,0,28,67,80,65,76,0,128,255,18,0,0,3,228,0,0,0,22,79,83,47,50,69,33,69,199,0,0,1,72,0,0,0,96,99,109,97,112,0,12,0,150,0,0,1,180,0,0,0,52,103,108,121,102,80,54,57,48,0,0,1,244,0,0,0,52,104,101,97,100,49,38,57,222,0,0,0,204,0,0,0,54,104,104,101,97,5,122,4,178,0,0,1,4,0,0,0,36,104,109,116,120,3,232,0,0,0,0,1,168,0,0,0,10,108,111,99,97,0,26,0,12,0,0,1,232,0,0,0,10,109,97,120,112,0,6,0,6,0,0,1,40,0,0,0,32,110,97,109,101,226,160,64,18,0,0,2,40,0,0,1,113,112,111,115,116,0,80,0,37,0,0,3,156,0,0,0,42,0,1,0,0,0,1,0,0,183,239,8,36,95,15,60,245,0,1,3,232,0,0,0,0,231,70,250,189,0,0,0,0,231,70,250,189,0,0,0,0,3,132,3,132,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,3,32,255,56,0,0,3,232,0,0,1,144,2,88,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,4,0,4,0,1,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,3,3,232,1,144,0,5,0,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,63,63,63,63,0,0,0,65,0,67,3,32,255,56,0,0,3,32,0,200,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,32,0,0,3,232,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,32,0,0,0,4,0,4,0,1,0,0,0,67,255,255,0,0,0,65,255,255,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,12,0,26,0,0,0,1,0,0,0,0,2,88,2,88,0,3,0,0,49,17,33,17,2,88,2,88,253,168,0,1,1,44,1,44,3,132,3,132,0,3,0,0,1,17,33,17,1,44,2,88,1,44,2,88,253,168,0,0,0,12,0,150,0,1,0,0,0,0,0,1,0,13,0,0,0,1,0,0,0,0,0,2,0,7,0,13,0,1,0,0,0,0,0,3,0,21,0,20,0,1,0,0,0,0,0,4,0,21,0,41,0,1,0,0,0,0,0,5,0,11,0,62,0,1,0,0,0,0,0,6,0,21,0,20,0,3,0,1,4,9,0,1,0,26,0,73,0,3,0,1,4,9,0,2,0,14,0,99,0,3,0,1,4,9,0,3,0,42,0,113,0,3,0,1,4,9,0,4,0,42,0,155,0,3,0,1,4,9,0,5,0,22,0,197,0,3,0,1,4,9,0,6,0,42,0,113,67,112,117,105,67,111,108,111,114,84,101,115,116,82,101,103,117,108,97,114,67,112,117,105,67,111,108,111,114,84,101,115,116,45,82,101,103,117,108,97,114,67,112,117,105,67,111,108,111,114,84,101,115,116,32,82,101,103,117,108,97,114,86,101,114,115,105,111,110,32,49,46,48,0,67,0,112,0,117,0,105,0,67,0,111,0,108,0,111,0,114,0,84,0,101,0,115,0,116,0,82,0,101,0,103,0,117,0,108,0,97,0,114,0,67,0,112,0,117,0,105,0,67,0,111,0,108,0,111,0,114,0,84,0,101,0,115,0,116,0,45,0,82,0,101,0,103,0,117,0,108,0,97,0,114,0,67,0,112,0,117,0,105,0,67,0,111,0,108,0,111,0,114,0,84,0,101,0,115,0,116,0,32,0,82,0,101,0,103,0,117,0,108,0,97,0,114,0,86,0,101,0,114,0,115,0,105,0,111,0,110,0,32,0,49,0,46,0,48,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,4,0,0,0,36,0,37,0,38,0,0,0,0,0,1,0,0,0,14,0,0,0,20,0,2,0,1,0,0,0,2,0,2,0,0,0,3,0,1,0,0,0,2,0,1,0,2,0,0,0,14,0,0,0,0,255,255,255,0,0,128,0,0]
    var face = font_sfnt_open(&font[0] as anyptr, COLOR_FONT_LEN, 0 as u32)
    check(face.ok && font_sfnt_glyph(face, 65) == 1 && font_sfnt_glyph(face, 66) == 2 && font_sfnt_glyph(face, 67) == 3, 'COLR test font opens with cmap A/B/C -> 1/2/3')

    var cg = r.color_glyph_rasterize(face, 1 as u16, 10.0, 0 as u8, false)
    check(cg.ok && cg.value.format == r.GLYPH_FORMAT_COLOR && cg.value.width == 9 && cg.value.height == 9 && cg.value.left == 0 && cg.value.top == 9 && cg.value.data.len() == 9 * 9 * 4, 'COLR v0 glyph A gives 9x9 RGBA left0 top9')
    check(px(cg.value, 1, 7, 0) == 255 && px(cg.value, 1, 7, 1) == 0 && px(cg.value, 1, 7, 2) == 0 && px(cg.value, 1, 7, 3) == 255, 'CPUI color reference: red layer alone at (1,7)')
    check(px(cg.value, 7, 1, 0) == 0 && px(cg.value, 7, 1, 1) == 0 && px(cg.value, 7, 1, 2) == 255 && px(cg.value, 7, 1, 3) == 128, 'CPUI color reference: half-transparent blue layer at (7,1)')
    check(px(cg.value, 4, 4, 0) == 127 && px(cg.value, 4, 4, 1) == 0 && px(cg.value, 4, 4, 2) == 128 && px(cg.value, 4, 4, 3) == 255, 'CPUI color reference: blue over red at (4,4) = [127,0,128,255]')
    check(px(cg.value, 1, 1, 0) == 0 && px(cg.value, 1, 1, 1) == 0 && px(cg.value, 1, 1, 2) == 0 && px(cg.value, 1, 1, 3) == 0, 'CPUI color reference: clear outside layers at (1,1)')
    check(!r.color_glyph_rasterize(face, 2 as u16, 10.0, 0 as u8, false).ok, 'glyph without COLR layers has no color form')
    check(!r.color_glyph_rasterize(face, 3 as u16, 10.0, 0 as u8, false).ok, 'second non-base glyph has no color form')

    // FontSystem integration: A is painted as color through text_system_draw.
    var cat = font_catalog_new()
    var at = cat.add_face('/fonts/TinyColor.ttf', &font[0] as anyptr, COLOR_FONT_LEN, 0 as u32)
    var fset = font_set_default()
    fset.ui.push(font_spec_path('/fonts/TinyColor.ttf'))
    var sys = font_system_load_catalog(fset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var lay = r.text_system_layout(sys, FONT_KIND_UI, 0, 10.0, 'A')
    check(at == 0 && sys.ok && lay.status == 1 && lay.line.glyphs.len() == 1 && lay.line.glyphs[0].id == 1, 'FontSystem layout keeps color base glyph A')
    var rr = r.renderer_software_new(40.0, 40.0, 1.0, r.color_hex(0xffffff))
    var fr = rr.begin()
    var pend = fr.draw_text_system(&sys, FONT_KIND_UI, 0, 10.0, 4.0, 20.0, 'A', r.color_hex(0x000000), fr.bounds_rect(), 4)
    rr.end(true)
    check(pend == 14.0, 'text_system_draw advances color glyph by hmtx advance')
    check(count_non_bg(rr, 0xffffffff) > 30, 'text_system_draw paints COLR layers into software frame')
    // baseline 20, sprite top 9: top row at y=11; (x=5,row7=>y=18) is red alone.
    check(rr.pixels[18 * 40 + 5] == 0xffff0000, 'system draw paints CPUI red pixel (AARRGGBB 0xffff0000)')

    println('color_glyph tests:', g_pass, 'passed,', g_fail, 'failed')
}
