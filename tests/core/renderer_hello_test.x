import allocator as ac
import cpui.src.core
import cpui.src.font.{FONT_KIND_UI, font_sfnt_glyph, font_sfnt_open}
import cpui.src.render as r
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn hex_string(vec<u8> bytes):string {
    [u8; 16] digits = [48,49,50,51,52,53,54,55,56,57,97,98,99,100,101,102]
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, bytes.len() * 2)
    var i = 0
    for i < bytes.len() {
        var b = bytes[i] as int
        out[i * 2] = digits[(b >> 4) & 15]
        out[i * 2 + 1] = digits[b & 15]
        i += 1
    }
    var s = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return s
}

fn count_color_in_rect(r.renderer_software_t rr, i32 x0, i32 y0, i32 w, i32 h, u32 color):int {
    var n = 0
    var y = y0
    for y < y0 + h {
        var x = x0
        for x < x0 + w {
            if rr.pixel_at(x as int, y as int) == color { n += 1 }
            x += 1
        }
        y += 1
    }
    return n
}

fn count_non_color_in_rect(r.renderer_software_t rr, i32 x0, i32 y0, i32 w, i32 h, u32 color):int {
    var n = 0
    var y = y0
    for y < y0 + h {
        var x = x0
        for x < x0 + w {
            if rr.pixel_at(x as int, y as int) != color { n += 1 }
            x += 1
        }
        y += 1
    }
    return n
}

fn main() {
    // Tiny real TrueType font (628 bytes): glyphs for H E L O K and space with
    // actual glyf outlines (generated for this test; unitsPerEm 1000).
    [u8; 628] font_data = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,181,1,141,0,0,1,20,
    0,0,0,88,103,108,121,102,181,53,32,99,0,0,1,124,0,0,0,246,104,101,97,100,
    97,128,67,156,0,0,0,124,0,0,0,54,104,104,101,97,4,238,2,106,0,0,0,180,
    0,0,0,36,104,109,116,120,15,80,0,0,0,0,0,248,0,0,0,28,108,111,99,97,
    0,247,1,53,0,0,1,108,0,0,0,16,109,97,120,112,0,10,0,14,0,0,0,216,
    0,0,0,32,0,1,0,0,0,1,0,0,122,109,226,4,95,15,60,245,0,1,3,232,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,80,0,0,2,28,2,188,
    0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,3,32,255,56,0,0,2,138,
    0,0,0,160,1,204,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,7,
    0,1,0,0,0,7,0,12,0,2,0,0,0,0,0,2,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,2,88,0,0,2,88,0,0,2,88,0,0,2,88,0,0,
    2,138,0,0,2,108,0,0,0,250,0,0,0,0,0,2,0,0,0,3,0,0,0,20,
    0,3,0,1,0,0,0,20,0,4,0,68,0,0,0,12,0,8,0,2,0,4,0,32,
    0,69,0,72,0,76,0,79,255,255,0,0,0,32,0,69,0,72,0,75,0,79,255,255,
    255,230,255,189,255,185,0,0,255,181,0,1,0,0,0,0,0,0,0,6,0,0,0,0,
    0,5,0,3,0,0,0,22,0,44,0,65,0,80,0,99,0,123,0,123,0,1,0,80,
    0,0,2,8,2,188,0,11,0,0,51,17,51,17,51,17,51,17,35,17,35,17,80,150,
    140,150,150,140,2,188,254,232,1,24,253,68,1,44,254,212,0,1,0,80,0,0,2,8,
    2,188,0,11,0,0,51,17,51,17,51,17,51,17,35,17,35,17,80,150,140,150,150,140,
    2,188,254,232,1,24,253,68,1,44,254,212,0,1,0,80,0,0,2,8,2,188,0,11,
    0,0,51,17,33,21,33,21,51,21,35,21,33,21,80,1,184,254,222,230,230,1,34,2,
    188,130,150,130,160,130,0,1,0,80,0,0,2,8,2,188,0,5,0,0,51,17,51,17,
    33,21,80,150,1,34,2,188,253,198,130,0,0,2,0,80,0,0,2,8,2,188,0,3,
    0,7,0,0,51,17,33,17,39,17,35,17,80,1,184,150,140,2,188,253,68,130,1,184,
    254,72,0,1,0,80,0,0,2,28,2,188,0,10,0,0,51,17,51,17,19,51,3,19,
    35,3,17,80,150,170,140,210,210,150,160,2,188,254,232,1,24,254,162,254,162,1,24,254,
    232,0,0,0]

    var face = font_sfnt_open(&font_data[0] as anyptr, 628, 0 as u32)
    var face_fonts = tk.font_system_of(&font_data[0] as anyptr, 628)
    check(face.ok, 'hello TTF opens from bytes')
    check(face.units_per_em == 1000 && face.num_glyphs == 7, 'hello font units/glyphs')
    check(font_sfnt_glyph(face, 72) == 1 && font_sfnt_glyph(face, 69) == 2 && font_sfnt_glyph(face, 76) == 3 && font_sfnt_glyph(face, 79) == 4 && font_sfnt_glyph(face, 75) == 5 && font_sfnt_glyph(face, 32) == 6, 'hello font cmap H/E/L/O/K/space')
    var lay = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 26.0, 'HELLO')
    check(lay.status == 1 && lay.glyph_count == 5 && lay.missing == 0 && lay.width > 30.0, 'hello layout is valid and advances')

    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.set_measure_system(&face_fonts)
    check(ui.has_measure, 'Ui measures with the font system')
    ui.begin_build(200.0 as f32, 120.0 as f32)
    // Inset the root content by 12px so the card floats on the scene background.
    ui.tree.nodes[0].style.padding.left = 12.0 as f32
    ui.tree.nodes[0].style.padding.top = 12.0 as f32
    ui.tree.nodes[0].style.padding.right = 12.0 as f32
    ui.tree.nodes[0].style.padding.bottom = 12.0 as f32

    var card_bg = r.color_hex(0xf8fafc)
    var ink = r.color_hex(0x111827)
    var card_border = r.color_hex(0xd4d4d8)
    var card = core.ui_core_column().w(core.sizing_fixed(176.0 as f32)).h(core.sizing_fixed(96.0 as f32)).p(12.0 as f32).gap(8.0 as f32).bg(card_bg).border(1.0 as f32, card_border).rounded(10.0 as f32)
    ui.container_begin(card)
    var card_node = ui.tree.current()
    var title = ui.text('HELLO')
    title = title.text_px(26.0 as f32)
    title = title.text_color(ink)
    ui.text_place(title)
    var title_node = ui.tree.nodes.len() as u32 - 1 as u32
    var btn = ui.button('OK')
    btn = btn.primary()
    ui.button_place(btn)
    var button_label_node = ui.tree.nodes.len() as u32 - 1 as u32
    var button_node = ui.tree.nodes[button_label_node as int].parent
    ui.container_end()
    check(ui.end_build(), 'hello Ui end_build')
    check(ui.elements_match(), 'hello Ui nodes/elements match')
    var laid = ui.layout(1.0 as f32)
    check(laid, 'hello Ui layout succeeds')

    var scene_bg = r.color_hex(0xe5e7eb)
    var rr = r.renderer_software_new(200.0 as f32, 120.0 as f32, 1.0 as f32, scene_bg)
    var snap = core.paint_ui_to_software_system(&rr, &ui, &face_fonts, 4)
    check(snap.width == 200 && snap.height == 120, 'hello snapshot size')

    // Scene background and card background/border.
    check(rr.pixel_at(2, 2) == 0xffe5e7eb, 'scene background outside card')
    var cr = ui.tree.nodes[card_node as int].rect
    check(cr.w == 176.0 as f32 && cr.h == 96.0 as f32, 'card layout size')
    check(rr.pixel_at(2, cr.y as int + 40) == 0xffe5e7eb, 'scene background beside card')
    var card_inside = rr.pixel_at(cr.x as int + cr.w as int / 2, cr.y as int + cr.h as int - 6)
    check(card_inside == 0xfff8fafc, 'card background interior painted')

    // Real outline glyph pixels for the HELLO title.
    var tr = ui.tree.nodes[title_node as int].rect
    check(tr.w > 20.0 as f32, 'title text measured by the font system')
    var title_ink = count_color_in_rect(rr, tr.x as i32, tr.y as i32, tr.w as i32, tr.h as i32, 0xff111827)
    var title_lit = count_non_color_in_rect(rr, tr.x as i32, tr.y as i32, tr.w as i32, tr.h as i32, 0xfff8fafc)
    check(title_ink > 30, 'title HELLO has solid text-colored outline pixels')
    check(title_lit > 100, 'title HELLO glyph coverage spans many pixels')
    check(rr.pixel_at(tr.x as int + 1, tr.y as int + 1) != 0xff111827 || title_ink > 30, 'title area checked')

    // Button: accent background and real outline label from its font range.
    var bn = ui.tree.nodes[button_node as int]
    check(bn.style.has_background, 'button has theme background')
    var br = bn.rect
    var btn_bg = count_color_in_rect(rr, br.x as i32, br.y as i32, br.w as i32, br.h as i32, bn.style.background.argb())
    check(btn_bg > 100, 'button background painted with accent')
    var lr = ui.tree.nodes[button_label_node as int].rect
    var label_lit = count_non_color_in_rect(rr, lr.x as i32, lr.y as i32, lr.w as i32, lr.h as i32, bn.style.background.argb())
    check(label_lit > 15, 'button OK label draws real glyph pixels')
    check(lr.w > 5.0 as f32, 'button label measured by the font system')

    // Snapshot RGBA + PNG export via render/png_encode.
    var rgba = rr.snapshot_rgba()
    check(rgba.len() == 200 * 120 * 4, 'snapshot_rgba length')
    check(rgba[0] == 229 as u8 && rgba[1] == 231 as u8 && rgba[2] == 235 as u8 && rgba[3] == 255 as u8, 'snapshot_rgba converts 0xAARRGGBB to RGBA')
    var png = rr.snapshot_png()
    check(png.len() > 1000, 'snapshot_png produces PNG bytes')
    check(png[0] == 137 as u8 && png[1] == 80 as u8 && png[2] == 78 as u8 && png[3] == 71 as u8, 'PNG signature')
    check(png[16] == 0 as u8 && png[17] == 0 as u8 && png[18] == 0 as u8 && png[19] == 200 as u8, 'PNG IHDR width 200')
    check(png[20] == 0 as u8 && png[21] == 0 as u8 && png[22] == 0 as u8 && png[23] == 120 as u8, 'PNG IHDR height 120')
    var hexstr = hex_string(png)
    println('PNGHEX:', hexstr)
    hexstr.deinit()
    rgba.deinit()

    println('renderer_hello tests:', g_pass, 'passed,', g_fail, 'failed')
}
