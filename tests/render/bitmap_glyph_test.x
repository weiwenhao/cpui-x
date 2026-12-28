import cpui.src.font.{FONT_KIND_UI, font_sfnt_glyph, font_sfnt_open}
import cpui.src.render as r
import cpui.src.testkit as tk

// R5: sbix PNG bitmap glyphs (skrifa bitmap_strikes/CBdt placement path used
// by CPUI color::bitmap). Embedded font: upem1000, glyphs A(1),B(2),C(3);
// sbix strikes at ppem10 and ppem20. Strike10: B 4x4 quadrant PNG (TL red,
// TR green, BL blue, BR white alpha128) with originOffset(0,0); C same PNG
// with originOffset(2,3). Strike20: B solid blue 200 4x4 PNG.
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn px(r.glyph_sprite_t s, int x, int y, int c):int { return s.data[(y * (s.width as int) + x) * 4 + c] as int }
const SB_FONT_LEN = 1432

fn main() {
    [u8; SB_FONT_LEN] font = [0,1,0,0,0,11,0,128,0,3,0,48,79,83,47,50,69,33,69,199,0,0,1,56,0,0,0,96,99,109,97,112,0,12,0,150,0,0,1,164,0,0,0,52,103,108,121,102,75,134,102,216,0,0,1,228,0,0,0,48,104,101,97,100,47,252,74,126,0,0,0,188,0,0,0,54,104,104,101,97,5,122,4,178,0,0,0,244,0,0,0,36,104,109,116,120,3,232,0,0,0,0,1,152,0,0,0,10,108,111,99,97,0,24,0,12,0,0,1,216,0,0,0,10,109,97,120,112,0,6,0,6,0,0,1,24,0,0,0,32,110,97,109,101,48,158,193,163,0,0,2,20,0,0,1,104,112,111,115,116,0,80,0,37,0,0,3,124,0,0,0,42,115,98,105,120,67,247,183,101,0,0,3,168,0,0,1,240,0,1,0,0,0,1,0,0,180,8,63,87,95,15,60,245,0,3,3,232,0,0,0,0,231,71,3,163,0,0,0,0,231,71,3,163,0,0,0,0,2,88,2,88,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,3,32,255,56,0,0,3,232,0,0,1,144,2,88,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,4,0,4,0,1,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,3,3,232,1,144,0,5,0,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,63,63,63,63,0,0,0,65,0,67,3,32,255,56,0,0,3,32,0,200,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,32,0,0,3,232,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,32,0,0,0,4,0,4,0,1,0,0,0,67,255,255,0,0,0,65,255,255,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,12,0,24,0,0,0,1,0,0,0,0,2,88,2,88,0,3,0,0,49,17,33,17,2,88,2,88,253,168,0,1,0,0,0,0,2,88,2,88,0,3,0,0,49,17,33,17,2,88,2,88,253,168,0,0,0,12,0,150,0,1,0,0,0,0,0,1,0,12,0,0,0,1,0,0,0,0,0,2,0,7,0,12,0,1,0,0,0,0,0,3,0,20,0,19,0,1,0,0,0,0,0,4,0,20,0,39,0,1,0,0,0,0,0,5,0,11,0,59,0,1,0,0,0,0,0,6,0,20,0,19,0,3,0,1,4,9,0,1,0,24,0,70,0,3,0,1,4,9,0,2,0,14,0,94,0,3,0,1,4,9,0,3,0,40,0,108,0,3,0,1,4,9,0,4,0,40,0,148,0,3,0,1,4,9,0,5,0,22,0,188,0,3,0,1,4,9,0,6,0,40,0,108,67,112,117,105,83,98,105,120,84,101,115,116,82,101,103,117,108,97,114,67,112,117,105,83,98,105,120,84,101,115,116,45,82,101,103,117,108,97,114,67,112,117,105,83,98,105,120,84,101,115,116,32,82,101,103,117,108,97,114,86,101,114,115,105,111,110,32,49,46,48,0,67,0,112,0,117,0,105,0,83,0,98,0,105,0,120,0,84,0,101,0,115,0,116,0,82,0,101,0,103,0,117,0,108,0,97,0,114,0,67,0,112,0,117,0,105,0,83,0,98,0,105,0,120,0,84,0,101,0,115,0,116,0,45,0,82,0,101,0,103,0,117,0,108,0,97,0,114,0,67,0,112,0,117,0,105,0,83,0,98,0,105,0,120,0,84,0,101,0,115,0,116,0,32,0,82,0,101,0,103,0,117,0,108,0,97,0,114,0,86,0,101,0,114,0,115,0,105,0,111,0,110,0,32,0,49,0,46,0,48,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,4,0,0,0,36,0,37,0,38,0,0,0,1,0,0,0,0,0,2,0,0,0,16,0,0,1,72,0,10,0,72,0,0,0,24,0,0,0,24,0,0,0,24,0,0,0,168,0,0,1,56,0,0,0,0,112,110,103,32,137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,4,0,0,0,4,8,6,0,0,0,169,241,158,126,0,0,0,79,73,68,65,84,120,1,1,68,0,187,255,0,255,0,0,255,255,0,0,255,0,255,0,255,0,255,0,255,0,255,0,0,255,255,0,0,255,0,255,0,255,0,255,0,255,0,0,0,255,255,0,0,255,255,255,255,255,128,255,255,255,128,0,0,0,255,255,0,0,255,255,255,255,255,128,255,255,255,128,129,18,37,221,188,97,68,168,0,0,0,0,73,69,78,68,174,66,96,130,0,2,0,3,112,110,103,32,137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,4,0,0,0,4,8,6,0,0,0,169,241,158,126,0,0,0,79,73,68,65,84,120,1,1,68,0,187,255,0,255,0,0,255,255,0,0,255,0,255,0,255,0,255,0,255,0,255,0,0,255,255,0,0,255,0,255,0,255,0,255,0,255,0,0,0,255,255,0,0,255,255,255,255,255,128,255,255,255,128,0,0,0,255,255,0,0,255,255,255,255,255,128,255,255,255,128,129,18,37,221,188,97,68,168,0,0,0,0,73,69,78,68,174,66,96,130,0,20,0,72,0,0,0,24,0,0,0,24,0,0,0,24,0,0,0,168,0,0,0,168,0,0,0,0,112,110,103,32,137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,4,0,0,0,4,8,6,0,0,0,169,241,158,126,0,0,0,79,73,68,65,84,120,1,1,68,0,187,255,0,0,0,200,255,0,0,200,255,0,0,200,255,0,0,200,255,0,0,0,200,255,0,0,200,255,0,0,200,255,0,0,200,255,0,0,0,200,255,0,0,200,255,0,0,200,255,0,0,200,255,0,0,0,200,255,0,0,200,255,0,0,200,255,0,0,200,255,169,41,28,113,210,133,130,182,0,0,0,0,73,69,78,68,174,66,96,130]
    var face = font_sfnt_open(&font[0] as anyptr, SB_FONT_LEN, 0 as u32)
    var face_fonts = tk.font_system_of(&font[0] as anyptr, SB_FONT_LEN)
    check(face.ok && font_sfnt_glyph(face, 66) == 2 && font_sfnt_glyph(face, 67) == 3, 'sbix font opens, B/C -> glyph 2/3')

    var b10 = r.color_glyph_rasterize(face, 2 as u16, 10.0, 0 as u8, false)
    check(b10.ok && b10.value.format == r.GLYPH_FORMAT_COLOR && b10.value.width == 4 && b10.value.height == 4 && b10.value.left == 0 && b10.value.top == 4, 'sbix B at ppem10: 4x4 left0 top4 (CPUI extents placement)')
    check(px(b10.value, 0, 0, 0) == 255 && px(b10.value, 0, 0, 1) == 0 && px(b10.value, 0, 0, 3) == 255, 'sbix PNG decoded TL red')
    check(px(b10.value, 3, 0, 0) == 0 && px(b10.value, 3, 0, 1) == 255 && px(b10.value, 3, 0, 3) == 255, 'sbix PNG decoded TR green')
    check(px(b10.value, 0, 3, 0) == 0 && px(b10.value, 0, 3, 1) == 0 && px(b10.value, 0, 3, 2) == 255, 'sbix PNG decoded BL blue')
    check(px(b10.value, 3, 3, 0) == 255 && px(b10.value, 3, 3, 1) == 255 && px(b10.value, 3, 3, 2) == 255 && px(b10.value, 3, 3, 3) == 128, 'sbix PNG decoded BR white alpha128 (COLOR not gamma mapped)')
    check(!r.color_glyph_rasterize(face, 1 as u16, 10.0, 0 as u8, false).ok, 'glyph without a strike entry has no bitmap form')

    var c10 = r.color_glyph_rasterize(face, 3 as u16, 10.0, 0 as u8, false)
    check(c10.ok && c10.value.width == 4 && c10.value.height == 4 && c10.value.left == 2 && c10.value.top == 7, 'sbix originOffset(2,3) moves image to left2 top7')

    // skrifa strike choice: exact, nearest larger, else nearest smaller.
    var b10e = r.color_glyph_rasterize(face, 2 as u16, 10.0, 0 as u8, false)
    check(b10e.ok && px(b10e.value, 0, 0, 0) == 255, 'exact ppem10 strike chosen at size10')
    var b15 = r.color_glyph_rasterize(face, 2 as u16, 15.0, 0 as u8, false)
    check(b15.ok && b15.value.width == 3 && b15.value.height == 3 && b15.value.top == 3, 'size15 picks larger ppem20 strike, 3x3 top3')
    check(px(b15.value, 1, 1, 0) == 0 && px(b15.value, 1, 1, 2) == 200 && px(b15.value, 1, 1, 3) == 255, 'size15 scaled to ppem20 solid blue')
    var b8 = r.color_glyph_rasterize(face, 2 as u16, 8.0, 0 as u8, false)
    check(b8.ok && b8.value.width == 3 && b8.value.height == 3 && b8.value.top == 3, 'size8 picks ppem10 (round 3.2px -> 3)')
    var b25 = r.color_glyph_rasterize(face, 2 as u16, 25.0, 0 as u8, false)
    check(b25.ok && b25.value.width == 5 && b25.value.height == 5 && b25.value.top == 5 && px(b25.value, 2, 2, 2) == 200, 'size25 falls back to nearest smaller ppem20, 5x5 top5 blue')

    // An sbix glyph is drawn as COLOR.
    var rr = r.renderer_software_new(40.0, 40.0, 1.0, r.color_hex(0xffffff))
    var fr = rr.begin()
    fr.draw_text_system(&face_fonts, FONT_KIND_UI, 0, 10.0, 4.0, 20.0, 'B', r.color_hex(0x000000), fr.bounds_rect(), 4)
    rr.end(true)
    // sprite top 4 -> top row at baseline 20-4 = 16; x=4 TL red.
    check(rr.pixels[16 * 40 + 4] == 0xffff0000, 'a line paints sbix COLOR glyph (red TL pixel)')
    // Bottom-right alpha 128 white over white background stays white.
    check(rr.pixels[19 * 40 + 7] == 0xffffffff, 'sbix translucent white over white background stays white')

    println('bitmap_glyph tests:', g_pass, 'passed,', g_fail, 'failed')
}
