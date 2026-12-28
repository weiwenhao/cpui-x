import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_KIND_UI, FONT_PLATFORM_WEB, TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL, font_catalog_count,
    font_catalog_new, font_set_default, font_sfnt_glyph, font_sfnt_open, font_spec_path, font_system_load_catalog,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Phase 5: simplified UBA bidi/RTL layout tests. Embedded tiny real-glyf
// subsets of repo fonts: Inter (Latin+combining mark+GPOS), NotoSansHebrew
// (aleph/bet/lamed) and NotoSansArabic (seen/lam/alef/meem).
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.004 }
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

const LATIN_LEN = 1628
const HEBREW_LEN = 584
const ARABIC_LEN = 852

fn main() {
    [u8; LATIN_LEN] latin = [0,1,0,0,0,8,0,128,0,3,0,0,71,80,79,83,112,210,95,93,0,0,5,168,0,0,0,180,99,109,97,112,0,198,3,247,0,0,1,32,0,0,0,84,103,108,121,102,67,235,229,254,0,0,1,132,0,0,4,36,104,101,97,100,47,71,136,138,0,0,0,140,0,0,0,54,104,104,101,97,13,72,9,160,0,0,0,196,0,0,0,36,104,109,116,120,23,52,2,192,0,0,1,8,0,0,0,24,108,111,99,97,5,120,4,234,0,0,1,116,0,0,0,14,109,97,120,112,1,254,14,233,0,0,0,232,0,0,0,32,0,1,0,0,0,4,0,66,106,242,119,25,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,169,126,0,52,254,96,5,81,7,64,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,52,254,3,5,81,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,0,1,0,0,0,6,0,72,0,10,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,133,0,52,4,170,0,104,0,0,0,168,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,64,0,0,0,12,0,8,0,2,0,4,0,32,0,65,0,86,0,101,3,1,255,255,0,0,0,32,0,65,0,86,0,101,3,1,255,255,255,229,255,192,255,172,255,158,253,3,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,56,1,114,1,160,1,244,2,18,2,18,0,0,0,10,1,72,254,96,3,248,7,64,0,3,0,7,0,19,0,29,0,35,0,47,0,57,0,63,0,67,0,71,1,154,64,11,25,1,11,13,1,76,20,1,11,1,75,75,176,40,80,88,64,144,0,7,5,6,6,7,114,0,1,0,20,19,1,20,103,21,1,19,38,22,2,18,17,19,18,103,0,17,37,1,16,34,17,16,103,0,34,33,1,15,14,34,15,103,0,14,0,25,24,14,25,103,0,29,27,24,29,87,26,1,24,39,1,27,23,24,27,103,0,23,40,1,30,28,23,30,103,0,28,36,9,2,5,7,28,5,103,0,6,0,8,4,6,8,104,0,4,35,1,3,32,4,3,103,0,32,0,31,2,32,31,103,0,2,0,12,13,2,12,103,0,13,0,11,10,13,11,103,0,10,0,0,10,87,0,10,10,0,95,0,0,10,0,79,27,64,145,0,7,5,6,5,7,6,128,0,1,0,20,19,1,20,103,21,1,19,38,22,2,18,17,19,18,103,0,17,37,1,16,34,17,16,103,0,34,33,1,15,14,34,15,103,0,14,0,25,24,14,25,103,0,29,27,24,29,87,26,1,24,39,1,27,23,24,27,103,0,23,40,1,30,28,23,30,103,0,28,36,9,2,5,7,28,5,103,0,6,0,8,4,6,8,104,0,4,35,1,3,32,4,3,103,0,32,0,31,2,32,31,103,0,2,0,12,13,2,12,103,0,13,0,11,10,13,11,103,0,10,0,0,10,87,0,10,10,0,95,0,0,10,0,79,89,64,94,58,58,48,48,36,36,30,30,8,8,4,4,71,70,69,68,67,66,65,64,58,63,58,63,62,61,60,59,48,57,48,57,56,55,54,53,52,51,50,49,36,47,36,47,46,45,44,43,42,41,40,39,38,37,30,35,30,35,34,33,32,31,29,28,27,26,24,23,22,21,8,19,8,19,18,17,16,15,14,13,12,11,10,9,4,7,4,7,18,17,16,41,6,25,43,1,33,17,33,1,17,33,17,1,17,33,17,35,21,51,53,51,21,35,53,3,21,33,53,35,55,53,33,21,51,3,21,33,53,35,53,39,21,33,53,35,53,51,53,33,21,51,21,3,21,51,53,51,53,33,21,51,21,7,21,33,53,35,21,17,35,53,51,3,35,53,51,3,248,253,80,2,176,254,8,1,64,254,192,1,64,192,64,64,192,64,1,64,215,215,254,192,216,216,1,64,128,192,1,64,144,144,254,192,112,112,192,128,254,192,128,128,1,64,64,192,192,128,64,64,254,96,8,224,250,0,255,0,1,0,1,128,255,0,1,0,128,64,128,192,252,128,64,64,127,65,64,5,192,224,64,160,128,64,64,96,64,64,96,253,192,64,160,64,64,96,128,64,224,160,253,64,128,3,224,96,0,0,2,0,52,0,0,5,81,5,210,0,7,0,16,0,44,64,41,13,1,4,0,1,76,0,4,0,2,1,4,2,104,0,0,0,86,77,5,3,2,1,1,87,1,78,0,0,9,8,0,7,0,7,17,17,17,6,11,25,43,51,1,51,1,35,3,33,3,19,33,3,38,38,39,6,6,7,52,2,29,220,2,36,200,149,253,154,144,202,1,241,108,27,68,48,47,70,24,5,210,250,46,1,160,254,96,2,70,1,46,75,217,162,165,220,69,0,1,0,52,0,0,5,81,5,210,0,12,0,33,64,30,6,1,2,0,1,76,1,1,0,0,86,77,3,1,2,2,87,2,78,0,0,0,12,0,12,24,17,4,11,24,43,33,1,51,1,22,22,23,54,54,55,1,51,1,2,88,253,220,200,1,59,25,71,47,47,71,24,1,51,202,253,226,5,210,252,140,69,223,160,164,219,69,3,116,250,46,0,2,0,104,255,232,4,70,4,108,0,24,0,32,0,59,64,56,22,21,2,3,2,1,76,0,4,0,2,3,4,2,103,0,5,5,1,97,0,1,1,95,77,0,3,3,0,97,6,1,0,0,96,0,78,1,0,30,28,26,25,19,17,15,14,9,7,0,24,1,24,7,11,22,43,5,34,38,2,53,52,18,54,51,50,30,2,21,21,33,22,22,51,50,54,55,23,6,6,1,33,38,38,35,34,6,6,2,116,162,235,127,124,227,152,89,173,141,84,252,216,7,187,149,99,143,31,174,39,237,253,255,2,112,13,153,138,96,139,80,24,144,1,2,172,172,1,6,148,59,131,214,155,75,175,187,87,85,48,127,157,2,162,143,179,90,146,0,0,1,0,168,4,240,1,253,6,22,0,3,0,31,177,6,100,68,64,20,0,0,1,0,133,2,1,1,1,118,0,0,0,3,0,3,17,3,11,23,43,177,6,0,68,19,19,51,3,168,140,201,194,4,240,1,38,254,218,0,0,1,0,0,0,10,0,60,0,88,0,4,68,70,76,84,0,26,99,121,114,108,0,38,103,114,101,107,0,38,108,97,116,110,0,38,0,4,0,0,0,0,255,255,0,1,0,1,0,4,0,0,0,0,255,255,0,1,0,0,0,2,107,101,114,110,0,14,107,101,114,110,0,20,0,0,0,1,0,0,0,0,0,2,0,0,0,0,0,1,0,4,0,9,0,8,0,1,0,8,0,1,0,2,0,0,0,8,0,2,0,40,0,4,0,0,0,50,0,60,0,3,0,4,0,0,0,0,255,187,255,152,0,0,0,0,0,30,255,116,0,0,255,152,255,116,0,30,0,1,0,3,0,1,0,2,0,3,0,1,0,1,0,2,0,1,0,2,0,1,0,1,0,3,0,2,0,3,0,1]
    [u8; HEBREW_LEN] hebrew = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,5,250,6,35,0,0,1,8,0,0,0,60,103,108,121,102,214,58,17,115,0,0,1,80,0,0,0,246,104,101,97,100,38,144,31,238,0,0,0,124,0,0,0,54,104,104,101,97,6,119,5,62,0,0,0,180,0,0,0,36,104,109,116,120,8,78,0,187,0,0,0,248,0,0,0,16,108,111,99,97,0,192,0,102,0,0,1,68,0,0,0,10,109,97,120,112,0,8,0,44,0,0,0,216,0,0,0,32,0,1,0,0,0,3,0,66,175,30,56,230,95,15,60,245,0,3,3,232,0,0,0,0,221,232,41,100,0,0,0,0,231,70,178,109,0,42,0,0,2,31,2,248,0,0,0,6,0,2,0,0,0,0,0,0,0,1,0,0,4,44,254,220,0,0,2,76,0,42,0,42,2,31,3,232,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,4,0,1,0,0,0,4,0,43,0,3,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,244,0,50,2,76,0,45,2,37,0,50,1,233,0,42,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,40,0,0,0,6,0,4,0,1,0,2,5,209,5,220,255,255,0,0,5,208,5,220,255,255,250,49,250,39,0,1,0,0,0,0,0,0,0,0,0,0,0,69,0,102,0,123,0,0,0,3,0,45,0,0,2,31,2,72,0,18,0,30,0,42,0,0,33,46,2,39,46,3,39,51,30,2,23,30,2,23,33,55,62,2,55,23,14,2,7,7,37,39,62,2,55,55,51,7,14,2,1,252,43,101,98,40,30,46,35,28,13,36,18,38,54,40,40,99,101,43,254,14,24,9,34,59,46,16,42,53,29,8,24,1,39,16,42,59,34,4,7,32,7,5,38,66,75,147,131,48,38,55,42,33,15,21,45,63,50,49,133,149,74,171,62,95,72,26,22,24,66,85,55,174,248,22,24,64,85,55,86,83,62,94,70,0,0,2,0,50,0,0,1,243,2,72,0,14,0,18,0,0,33,17,52,38,35,35,55,51,50,22,21,17,20,6,7,33,53,33,7,1,139,66,70,179,5,179,80,83,5,5,254,145,1,193,5,1,160,71,70,27,84,81,254,110,6,6,5,27,27,0,0,1,0,42,0,0,1,191,2,248,0,8,0,0,19,33,7,3,35,19,33,53,55,74,1,117,8,180,32,180,254,147,32,2,72,27,253,211,2,45,198,5,0,0]
    [u8; ARABIC_LEN] arabic = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,6,71,12,214,0,0,1,12,0,0,0,68,103,108,121,102,166,56,151,36,0,0,1,92,0,0,1,246,104,101,97,100,39,213,140,162,0,0,0,124,0,0,0,54,104,104,101,97,9,251,2,5,0,0,0,180,0,0,0,36,104,109,116,120,12,154,0,246,0,0,0,248,0,0,0,20,108,111,99,97,0,198,1,130,0,0,1,80,0,0,0,12,109,97,120,112,0,7,0,90,0,0,0,216,0,0,0,32,0,1,0,0,0,2,3,18,252,82,72,244,95,15,60,245,0,3,3,232,0,0,0,0,220,219,149,121,0,0,0,0,231,70,177,243,0,20,254,119,4,135,2,202,0,0,0,6,0,2,0,0,0,0,0,0,0,1,0,0,5,94,253,30,0,0,4,185,0,20,0,40,4,135,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,89,0,1,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,88,0,94,0,238,0,72,4,185,0,30,2,183,0,30,1,228,0,20,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,6,39,6,51,6,69,255,255,0,0,6,39,6,51,6,68,255,255,249,218,249,207,249,191,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,13,0,135,0,185,0,251,0,1,0,72,0,0,0,173,2,202,0,3,0,0,51,3,51,19,92,20,81,20,2,202,253,54,0,1,0,30,255,24,4,135,1,147,0,88,0,0,5,34,46,2,53,52,54,54,55,23,14,2,21,20,22,22,51,50,62,2,53,52,38,38,39,55,30,2,23,30,2,51,50,62,2,55,23,14,2,21,20,22,22,51,50,54,54,53,52,38,38,39,55,30,2,21,20,14,2,35,34,46,2,39,51,14,2,35,34,46,2,39,23,14,3,1,57,57,102,79,45,9,19,14,72,10,15,7,55,93,56,68,92,54,23,13,21,12,81,11,12,7,3,11,29,39,25,20,31,27,21,9,76,3,8,7,13,39,39,31,45,25,16,26,15,81,13,23,16,27,48,65,38,35,51,35,19,4,34,16,40,55,40,31,44,29,16,4,41,5,33,71,122,232,31,60,85,55,24,55,63,35,28,28,50,44,20,51,70,35,31,51,62,32,44,78,75,39,22,38,47,28,11,37,35,11,10,38,84,73,14,18,52,51,17,14,25,14,9,37,40,25,69,78,38,30,32,82,80,30,51,70,44,19,12,25,39,26,36,45,21,17,27,35,18,51,48,96,81,48,0,1,0,30,255,24,2,120,2,202,0,31,0,0,23,52,54,54,55,23,14,2,21,20,22,22,51,50,62,2,39,3,51,19,22,14,3,35,34,46,2,30,9,19,14,72,10,15,7,51,90,60,73,95,53,18,3,19,83,17,2,15,42,74,112,79,53,100,80,47,1,24,55,63,35,28,28,50,44,20,48,70,38,42,86,133,90,2,1,253,234,67,123,103,77,42,28,56,87,0,0,1,0,20,254,119,1,188,1,126,0,43,0,0,19,46,2,53,52,62,2,22,23,54,46,2,35,34,6,6,7,39,62,2,51,50,30,2,21,20,6,6,7,38,38,14,2,21,20,22,22,23,74,17,25,12,44,74,91,97,43,3,13,29,44,28,25,44,39,18,62,26,63,70,34,51,70,41,19,12,17,8,54,94,75,54,28,12,22,15,254,119,66,126,106,34,61,81,45,16,5,10,34,63,49,28,22,45,33,34,54,64,29,43,69,79,36,25,50,40,11,16,14,5,28,52,40,37,102,113,55,0,0,0]

    var bg = r.color_hex(0x101010)
    var white = r.color_hex(0xffffff)

    // ---------- bidi classes and paragraph direction ----------
    check(r.text_pipeline_paragraph_direction('Hello') == TEXT_DIRECTION_LTR && r.text_pipeline_paragraph_direction('123') == TEXT_DIRECTION_LTR, 'paragraph direction defaults LTR')
    check(r.text_pipeline_paragraph_direction('אבל') == TEXT_DIRECTION_RTL && r.text_pipeline_paragraph_direction('سلام') == TEXT_DIRECTION_RTL, 'Hebrew/Arabic first strong -> RTL')
    check(r.text_pipeline_paragraph_direction('Hello אבל') == TEXT_DIRECTION_LTR && r.text_pipeline_paragraph_direction('אבל Hello') == TEXT_DIRECTION_RTL, 'mixed paragraph uses first strong')

    // ---------- simple Hebrew RTL ----------
    var hf = font_sfnt_open(&hebrew[0] as anyptr, HEBREW_LEN, 0 as u32)
    var hf_fonts = tk.font_system_of(&hebrew[0] as anyptr, HEBREW_LEN)
    if hf.ok {
        check(font_sfnt_glyph(hf, 0x05d0) == 1 && font_sfnt_glyph(hf, 0x05d1) == 2 && font_sfnt_glyph(hf, 0x05dc) == 3, 'Hebrew cmap alef/bet/lamed')
    } else {
        check(false, 'Hebrew cmap alef/bet/lamed')
    }
    var hl = r.text_system_layout(hf_fonts, FONT_KIND_UI, 0, 20.0, 'אבל')
    var hwa = (588.0 as f32) * 20.0 / 1000.0
    var hwb = (549.0 as f32) * 20.0 / 1000.0
    var hwl = (489.0 as f32) * 20.0 / 1000.0
    check(hl.status == 1 && hl.line.clusters.len() == 3 && hl.line.glyphs.len() == 3 && hl.glyph_count == 3, 'Hebrew layout status/counts')
    check(hl.line.dir == TEXT_DIRECTION_RTL && hl.line.rtl, 'Hebrew line direction RTL and rtl flag')
    check(near(hl.width, hwa + hwb + hwl) && near(hl.line.width, hl.width), 'Hebrew total advance unchanged by reorder')
    check(hl.line.clusters[0].start == 4 && hl.line.clusters[0].end == 6 && hl.line.clusters[1].start == 2 && hl.line.clusters[1].end == 4 && hl.line.clusters[2].start == 0 && hl.line.clusters[2].end == 2, 'Hebrew clusters logical->visual reversed byte ranges')
    check(hl.line.glyphs[0].id == 3 && hl.line.glyphs[1].id == 2 && hl.line.glyphs[2].id == 1 && hl.line.glyphs[0].base == 0x05dc && hl.line.glyphs[2].base == 0x05d0, 'Hebrew glyph visual order lamed/bet/alef')
    check(near(hl.line.clusters[0].x, 0.0) && near(hl.line.clusters[0].w, hwl) && near(hl.line.clusters[1].x, hwl) && near(hl.line.clusters[1].w, hwb) && near(hl.line.clusters[2].x, hwl + hwb) && near(hl.line.clusters[2].w, hwa), 'Hebrew visual x/width placement')
    check(near(hl.line.glyphs[0].x, 0.0) && near(hl.line.glyphs[1].x, hwl) && near(hl.line.glyphs[2].x, hwl + hwb), 'Hebrew visual glyph x')
    check(hl.line.clusters[0].rtl && hl.line.clusters[1].rtl && hl.line.clusters[2].rtl, 'Hebrew clusters flagged rtl')
    check(hl.line.clusters[0].glyph == 0 && hl.line.clusters[1].glyph == 1 && hl.line.clusters[2].glyph == 2, 'Hebrew cluster glyph indices rebound to visual order')
    var hm = hf_fonts.measure_text(FONT_KIND_UI, 0, 20.0, 'אבל')
    check(hm.status == 1 && near(hm.width, hl.width) && near(hm.ascent, 21.36) && near(hm.descent, 5.84), 'Hebrew measure_box width/ascent/descent')

    // ---------- simple Arabic RTL ----------
    var af = font_sfnt_open(&arabic[0] as anyptr, ARABIC_LEN, 0 as u32)
    var af_fonts = tk.font_system_of(&arabic[0] as anyptr, ARABIC_LEN)
    if af.ok {
        check(font_sfnt_glyph(af, 0x0633) == 2 && font_sfnt_glyph(af, 0x0644) == 3 && font_sfnt_glyph(af, 0x0627) == 1 && font_sfnt_glyph(af, 0x0645) == 4, 'Arabic cmap seen/lam/alef/meem')
    } else {
        check(false, 'Arabic cmap seen/lam/alef/meem')
    }
    var al = r.text_system_layout(af_fonts, FONT_KIND_UI, 0, 20.0, 'سلام')
    var aws = (1209.0 as f32) * 20.0 / 1000.0
    var awl = (695.0 as f32) * 20.0 / 1000.0
    var awa = (238.0 as f32) * 20.0 / 1000.0
    var awm = (484.0 as f32) * 20.0 / 1000.0
    check(al.status == 1 && al.line.dir == TEXT_DIRECTION_RTL && al.line.rtl && al.line.clusters.len() == 4, 'Arabic layout RTL with 4 clusters')
    check(near(al.width, aws + awl + awa + awm), 'Arabic width is sum of advances')
    check(al.line.glyphs[0].id == 4 && al.line.glyphs[1].id == 1 && al.line.glyphs[2].id == 3 && al.line.glyphs[3].id == 2, 'Arabic visual glyph order meem/alef/lam/seen')
    check(al.line.glyphs[0].base == 0x0645 && al.line.glyphs[1].base == 0x0627 && al.line.glyphs[2].base == 0x0644 && al.line.glyphs[3].base == 0x0633, 'Arabic visual base scalars')
    check(near(al.line.clusters[0].x, 0.0) && near(al.line.clusters[0].w, awm) && near(al.line.clusters[1].x, awm) && near(al.line.clusters[2].x, awm + awa) && near(al.line.clusters[3].x, awm + awa + awl), 'Arabic visual cluster x placement')
    check(al.line.clusters[0].start == 6 && al.line.clusters[0].end == 8 && al.line.clusters[3].start == 0 && al.line.clusters[3].end == 2, 'Arabic visual cluster byte ranges reversed')
    check(al.line.clusters[0].rtl && al.line.clusters[1].rtl && al.line.clusters[2].rtl && al.line.clusters[3].rtl, 'Arabic clusters rtl flags')

    // ---------- mixed LTR paragraph / RTL paragraph via FontSystem fallback slots ----------
    var cat = font_catalog_new()
    var a0 = cat.add_face('/fonts/TinyLatin.ttf', &latin[0] as anyptr, LATIN_LEN, 0 as u32)
    var a1 = cat.add_face('/fonts/TinyHebrew.ttf', &hebrew[0] as anyptr, HEBREW_LEN, 0 as u32)
    check(a0 == 0 && a1 == 1 && font_catalog_count(cat) == 2, 'catalog has Latin + Hebrew faces')
    var fset = font_set_default()
    fset.ui.push(font_spec_path('/fonts/TinyLatin.ttf'))
    fset.ui.push(font_spec_path('/fonts/TinyHebrew.ttf'))
    var sys = font_system_load_catalog(fset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    if sys.ok {
        check(sys.slots.len() >= 2 && sys.slots[0].has_loaded, 'FontSystem loads Latin + Hebrew fallback slots')
    } else {
        check(false, 'FontSystem loads Latin + Hebrew fallback slots')
    }
    var ga = sys.glyph_for(FONT_KIND_UI, 0, false, false, 65)
    var gh = sys.glyph_for(FONT_KIND_UI, 0, false, false, 0x05d0)
    var gs = sys.glyph_for(FONT_KIND_UI, 0, false, false, 32)
    check(ga.found && ga.slot == 0 && ga.glyph == 1, 'FontSystem resolves Latin A in slot 0')
    check(gh.found && gh.slot != ga.slot && sys.slots[gh.slot as int].has_loaded && gh.glyph == 1, 'FontSystem resolves Hebrew alef in a loaded Hebrew slot')
    check(gs.found && gs.slot == 0, 'FontSystem resolves space in Latin slot 0')

    var mix_ltr = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'A אבל')
    var adv_a = (1413.0 as f32) * 20.0 / 2048.0
    var adv_sp = (576.0 as f32) * 20.0 / 2048.0
    var mix_width = adv_a + adv_sp + hwa + hwb + hwl
    check(mix_ltr.status == 1 && mix_ltr.line.dir == TEXT_DIRECTION_LTR && mix_ltr.line.rtl, 'mixed LTR paragraph dir LTR, contains rtl run')
    check(mix_ltr.line.glyphs.len() == 5 && near(mix_ltr.width, mix_width), 'mixed LTR width = sum of all advances')
    check(mix_ltr.line.glyphs[0].id == 1 && mix_ltr.line.glyphs[0].slot == 0 && mix_ltr.line.glyphs[0].base == 65, 'mixed LTR first glyph A in latin slot')
    check(mix_ltr.line.glyphs[1].base == 32 && mix_ltr.line.glyphs[1].slot == 0 && near(mix_ltr.line.glyphs[1].x, adv_a), 'mixed LTR space follows A')
    check(mix_ltr.line.glyphs[2].base == 0x05dc && mix_ltr.line.glyphs[2].id == 3 && mix_ltr.line.glyphs[2].slot == gh.slot, 'mixed LTR Hebrew visual first is lamed in Hebrew slot')
    check(mix_ltr.line.glyphs[3].base == 0x05d1 && mix_ltr.line.glyphs[4].base == 0x05d0, 'mixed LTR Hebrew visual order lamed/bet/alef')
    check(near(mix_ltr.line.clusters[1].x, adv_a) && near(mix_ltr.line.clusters[2].x, adv_a + adv_sp) && near(mix_ltr.line.clusters[4].x, adv_a + adv_sp + hwl + hwb), 'mixed LTR visual pen positions')
    check(!mix_ltr.line.clusters[0].rtl && !mix_ltr.line.clusters[1].rtl && mix_ltr.line.clusters[2].rtl && mix_ltr.line.clusters[3].rtl && mix_ltr.line.clusters[4].rtl, 'mixed LTR rtl flags: space neutral LTR, Hebrew RTL')
    check(near(mix_ltr.line.glyphs[2].x, adv_a + adv_sp) && near(mix_ltr.line.glyphs[4].x, adv_a + adv_sp + hwl + hwb), 'mixed LTR Hebrew glyph x in visual order')

    var mix_rtl = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'אבל A')
    check(mix_rtl.status == 1 && mix_rtl.line.dir == TEXT_DIRECTION_RTL && mix_rtl.line.rtl, 'mixed RTL paragraph dir RTL')
    check(near(mix_rtl.width, mix_width) && mix_rtl.line.glyphs.len() == 5, 'mixed RTL width equals mixed LTR width')
    check(mix_rtl.line.glyphs[0].base == 65 && mix_rtl.line.glyphs[0].slot == 0 && !mix_rtl.line.clusters[0].rtl, 'mixed RTL visual begins with LTR A (even level)')
    check(mix_rtl.line.glyphs[1].base == 32 && mix_rtl.line.clusters[1].rtl, 'mixed RTL neutral space takes RTL paragraph direction')
    check(mix_rtl.line.glyphs[2].base == 0x05dc && mix_rtl.line.glyphs[3].base == 0x05d1 && mix_rtl.line.glyphs[4].base == 0x05d0, 'mixed RTL Hebrew visual order lamed/bet/alef')
    check(mix_rtl.line.clusters[2].rtl && mix_rtl.line.clusters[3].rtl && mix_rtl.line.clusters[4].rtl, 'mixed RTL Hebrew clusters flagged rtl')
    check(near(mix_rtl.line.clusters[0].x, 0.0) && near(mix_rtl.line.clusters[1].x, adv_a) && near(mix_rtl.line.clusters[2].x, adv_a + adv_sp), 'mixed RTL visual x after reorder')
    var msys = sys.measure_text(FONT_KIND_UI, 0, 20.0, 'אבל A')
    check(msys.status == 1 && near(msys.width, mix_width), 'system measure uses bidi-reordered but same total width')

    // ---------- drawing RTL with real outlines ----------
    var rr = r.renderer_software_new(80.0, 48.0, 1.0, bg)
    var fr = rr.begin()
    var hend = fr.draw_text_system(&hf_fonts, FONT_KIND_UI, 0, 20.0, 4.0, 36.0, 'אבל', white, fr.bounds_rect(), 4)
    rr.end(true)
    check(near(hend, 4.0 + hl.width), 'RTL pipeline draw returns width pen')
    check(count_non_bg(rr, 0xff101010) > 80, 'RTL Hebrew outlines paint pixels')

    var rr2 = r.renderer_software_new(140.0, 48.0, 1.0, bg)
    var fr2 = rr2.begin()
    var mend = fr2.draw_text_system(&sys, FONT_KIND_UI, 0, 20.0, 4.0, 36.0, 'A אבל', white, fr2.bounds_rect(), 4)
    rr2.end(true)
    check(near(mend, 4.0 + mix_width), 'mixed LTR draw returns full pen')
    check(count_non_bg(rr2, 0xff101010) > 120, 'mixed LTR draw paints Latin+Hebrew glyph pixels')
    var rr3 = r.renderer_software_new(140.0, 48.0, 1.0, bg)
    var fr3 = rr3.begin()
    var mend3 = fr3.draw_text_system(&sys, FONT_KIND_UI, 0, 20.0, 4.0, 36.0, 'אבל A', white, fr3.bounds_rect(), 4)
    rr3.end(true)
    check(near(mend3, 4.0 + mix_width), 'mixed RTL draw returns full pen')
    check(count_non_bg(rr3, 0xff101010) > 120, 'mixed RTL draw paints Latin+Hebrew glyph pixels')

    // ---------- explicit bidi controls: RLO / LRO / RLI / FSI / PDI ----------
    var rlo_text = 'AV‮AV‬'
    // Kerning of A V and V A in font units.
    var k_av = -140
    var k_va = -140

    // FontSystem layout as line.rs shape_line, bidi run by run: a format
    // control attaches to the piece before it and shaping deletes it
    // (REMOVE_DEFAULT_IGNORABLES), its bytes merged into the neighbouring
    // cluster; a run of controls alone places nothing. Kerning stays within a run.
    var rlo_sys = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, rlo_text)
    check(rlo_sys.status == 1 && rlo_sys.line.clusters.len() == 4 && rlo_sys.line.dir == TEXT_DIRECTION_LTR, 'RLO system layout: A V+RLO | V A clusters, trailing PDF run empty')
    check(rlo_sys.line.clusters[0].start == 0 && rlo_sys.line.clusters[0].end == 1 && rlo_sys.line.clusters[1].start == 1 && rlo_sys.line.clusters[1].end == 5 && rlo_sys.line.clusters[2].start == 6 && rlo_sys.line.clusters[2].end == 7 && rlo_sys.line.clusters[3].start == 5 && rlo_sys.line.clusters[3].end == 6, 'RLO system cluster byte ranges in visual order, V takes the deleted RLO bytes')
    check(rlo_sys.line.glyphs[2].base == 86 && rlo_sys.line.glyphs[3].base == 65 && rlo_sys.line.clusters[2].rtl && rlo_sys.line.clusters[3].rtl && !rlo_sys.line.clusters[0].rtl && !rlo_sys.line.clusters[1].rtl, 'RLO system override shapes inner AV as visual VA')
    check(near(rlo_sys.width, adv_a * 4.0 + ((k_av + k_va) as f32) * 20.0 / 2048.0), 'RLO system controls take no width, kerning within runs only')

    var adv_e = (1194.0 as f32) * 20.0 / 2048.0
    var lro_text = 'A‭אבל‬e'
    var lro = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, lro_text)
    check(lro.status == 1 && lro.line.clusters.len() == 5 && lro.line.dir == TEXT_DIRECTION_LTR, 'LRO merged into A, PDF merged into lamed')
    check(lro.line.glyphs[0].base == 65 && lro.line.glyphs[1].base == 0x05d0 && lro.line.glyphs[2].base == 0x05d1 && lro.line.glyphs[3].base == 0x05dc && lro.line.glyphs[4].base == 101, 'LRO keeps Hebrew in logical LTR order')
    check(lro.line.clusters[0].end == 4 && lro.line.clusters[3].start == 8 && lro.line.clusters[3].end == 13 && !lro.line.clusters[1].rtl && !lro.line.clusters[3].rtl, 'LRO Hebrew clusters LTR, lamed takes the deleted PDF bytes')
    check(near(lro.width, adv_a + hwa + hwb + hwl + adv_e), 'LRO width is sum of Latin+Hebrew advances')

    var rli_text = 'A⁧אבל⁩e'
    var rli = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, rli_text)
    check(rli.status == 1 && rli.line.clusters.len() == 5 && near(rli.width, adv_a + hwa + hwb + hwl + adv_e), 'RLI/PDI deleted into neighbours, width sum intact')
    check(rli.line.glyphs[0].base == 65 && rli.line.glyphs[1].base == 0x05dc && rli.line.glyphs[2].base == 0x05d1 && rli.line.glyphs[3].base == 0x05d0 && rli.line.glyphs[4].id == 3 && rli.line.glyphs[4].base == 0x2069, 'RLI isolates Hebrew RTL run inside LTR paragraph, e takes the PDI cluster')
    check(rli.line.clusters[0].end == 4 && rli.line.clusters[4].start == 10 && rli.line.clusters[4].end == 14 && !rli.line.clusters[0].rtl && rli.line.clusters[1].rtl && rli.line.clusters[2].rtl && rli.line.clusters[3].rtl && !rli.line.clusters[4].rtl, 'RLI Hebrew run rtl, isolate controls and Latin LTR')

    var fsi_text = 'A⁨אבל⁩e'
    var fsi = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, fsi_text)
    check(fsi.status == 1 && fsi.line.clusters.len() == 5 && near(fsi.width, rli.width), 'FSI/PDI deleted and width matches RLI case')
    check(fsi.line.glyphs[0].base == 65 && fsi.line.glyphs[1].base == 0x05dc && fsi.line.glyphs[2].base == 0x05d1 && fsi.line.glyphs[3].base == 0x05d0 && fsi.line.glyphs[4].id == 3, 'FSI detects first strong Hebrew and isolates RTL run')

    var fsi2_text = 'אבל ⁨AV⁩'
    var fsi2 = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, fsi2_text)
    check(fsi2.status == 1 && fsi2.line.clusters.len() == 6, 'RTL paragraph with FSI(LTR) has 6 visible clusters')
    check(fsi2.line.glyphs[0].base == 65 && fsi2.line.glyphs[1].base == 86 && fsi2.line.glyphs[2].base == 32 && fsi2.line.glyphs[3].base == 0x05dc && fsi2.line.glyphs[4].base == 0x05d1 && fsi2.line.glyphs[5].base == 0x05d0 && fsi2.line.clusters[2].start == 6 && fsi2.line.clusters[2].end == 10, 'FSI detects Latin LTR content inside RTL paragraph, space takes the FSI bytes')
    check(!fsi2.line.clusters[0].rtl && !fsi2.line.clusters[1].rtl && fsi2.line.clusters[2].rtl && fsi2.line.clusters[3].rtl && fsi2.line.clusters[4].rtl && fsi2.line.clusters[5].rtl, 'FSI Latin run even level, surrounding RTL odd')
    check(near(fsi2.width, adv_a + adv_a + ((k_av as f32) * 20.0 / 2048.0) + adv_sp + hwa + hwb + hwl), 'FSI mixed width sums all advances with AV kern')

    var pdi_unmatched = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'A⁩B')
    check(pdi_unmatched.status == 1 && pdi_unmatched.line.clusters.len() == 2 && pdi_unmatched.line.glyphs[0].base == 65 && pdi_unmatched.line.clusters[0].end == 4 && pdi_unmatched.line.glyphs[1].base == 66 && pdi_unmatched.line.clusters[1].start == 4, 'unmatched PDI is deleted into A')

    // Forced paragraph directions (line.rs shape_line with Some(dir)).
    var fltr = r.text_system_layout_ref_dir(&sys, FONT_KIND_UI, 0, 20.0, fsi2_text, TEXT_DIRECTION_LTR)
    check(fltr.status == 1 && fltr.line.dir == TEXT_DIRECTION_LTR && fltr.line.clusters.len() == 6 && near(fltr.width, fsi2.width), 'forced LTR paragraph: 6 clusters, same width')
    check(fltr.line.clusters[0].start == 4 && fltr.line.clusters[2].start == 0 && fltr.line.clusters[2].rtl && fltr.line.clusters[3].start == 6 && fltr.line.clusters[3].end == 10 && !fltr.line.clusters[3].rtl && fltr.line.clusters[4].start == 10 && fltr.line.clusters[5].start == 11 && !fltr.line.clusters[5].rtl, 'forced LTR paragraph: Hebrew run first, then space+FSI, AV')
    var frtl = r.text_system_layout_ref_dir(&sys, FONT_KIND_UI, 0, 20.0, rlo_text, TEXT_DIRECTION_RTL)
    check(frtl.status == 1 && frtl.line.dir == TEXT_DIRECTION_RTL && frtl.line.clusters.len() == 4 && near(frtl.width, rlo_sys.width), 'forced RTL paragraph: 4 clusters, same width')
    check(frtl.line.clusters[0].start == 0 && !frtl.line.clusters[0].rtl && frtl.line.clusters[1].start == 1 && frtl.line.clusters[1].end == 5 && frtl.line.clusters[2].start == 6 && frtl.line.clusters[2].rtl && frtl.line.clusters[3].start == 5, 'forced RTL paragraph: trailing PDF run empty, LTR AV, RLO run VA')

    println('text_bidi tests:', g_pass, 'passed,', g_fail, 'failed')
}
