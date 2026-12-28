import allocator as ac
import cpui.src.core
import cpui.src.font.{font_system_t}
import cpui.src.render
import cpui.src.testkit as tk

// Text in one upright font: what Rust's frame.rs and context/text.rs draw with it.
//  - Runs shaped as one group are drawn as Frame::text_line_in draws them: each run's color over
//    its own glyphs only, each range from where the last ended (rich.rs paint).
//  - Italic text slants the upright glyphs (Frame::slanted), in a label and in a run.
//  - Context::wrap_texts clears the lines of the frame first, so a paragraph that is not wrapped,
//    as none is without fonts, has no lines.
// Every character is a box 0.1..0.5 em wide and 0.7 em tall on the baseline.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn blue(u32 px):bool {
    return (px & 0xff) > 200 && ((px >> 16) & 0xff) < 80 && ((px >> 8) & 0xff) < 80
}

fn red(u32 px):bool {
    return ((px >> 16) & 0xff) > 200 && ((px >> 8) & 0xff) < 80 && (px & 0xff) < 80
}

// Counts the pixels of `rr` in x0..x1, y0..y1 that `test` (0 blue, 1 red) passes.
fn count(ptr<render.renderer_software_t> rr, int x0, int x1, int y0, int y1, int kind):int {
    var n = 0
    var y = y0
    for y < y1 {
        var x = x0
        for x < x1 {
            var px = rr.pixel_at(x, y)
            if (kind == 0 && blue(px)) || (kind == 1 && red(px)) { n += 1 }
            x += 1
        }
        y += 1
    }
    return n
}

fn test_runs_shaped_as_one_draw_each_in_its_own_color(ptr<font_system_t> fonts) {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.set_measure_system(fonts)
    ui.begin_frame(1.0)
    ui.begin_build(300.0, 100.0)
    // The seam between the runs has letters outside ASCII on both sides: they are shaped as one.
    ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        t.text('éé').text_color(render.color_hex(0x0000ff))
        t.text('éé').text_color(render.color_hex(0xff0000))
    }).text_size(20.0).show()
    check(ui.end_build() && ui.layout_and_publish(1.0), 'group: build and layout')
    var node = 1
    var el = &ui.elements[node]
    var rich = ui.rich_of(el)
    var n = (rich.pieces.end - rich.pieces.start) as int
    check(n == 2, 'group: a piece for each run')
    if n != 2 {
        ui.end_frame()
        ui.deinit()
        return
    }
    var p0 = ui.pieces[rich.pieces.start as int]
    var p1 = ui.pieces[rich.pieces.start as int + 1]
    check(p0.grouped && p1.grouped && p0.row == p1.row, 'group: the runs are shaped together')
    var rr = render.renderer_software_new(300.0, 100.0, 1.0, render.color_hex(0xffffff))
    core.paint_ui_to_software_system(&rr, &ui, fonts, 4)
    var rect = ui.tree.nodes[node].rect
    var y0 = rect.y as int
    var y1 = (rect.y + rect.h) as int + 1
    var a0 = (rect.x + p0.x) as int
    var a1 = (rect.x + p0.x + p0.w) as int
    var b0 = (rect.x + p1.x) as int
    var b1 = (rect.x + p1.x + p1.w) as int
    check(count(&rr, a0, a1, y0, y1, 0) > 20, 'group: the first run is drawn in its color')
    check(count(&rr, a0, a1, y0, y1, 1) == 0, 'group: the second run draws nothing over the first')
    check(count(&rr, b0, b1, y0, y1, 1) > 20, 'group: the second run is drawn in its color')
    check(count(&rr, b0, b1, y0, y1, 0) == 0, 'group: the first run draws nothing over the second')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

// The ink of a label 'A' in white on black, upright or italic.
fn draw_label(ptr<font_system_t> fonts, bool italic, bool rich):render.renderer_software_t {
    var theme = core.theme_dark(true)
    var ui = core.ui_core_new(theme)
    ui.set_measure_system(fonts)
    ui.begin_frame(1.0)
    ui.begin_build(100.0, 60.0)
    if rich {
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            if italic {
                t.italic('A').text_color(render.color_hex(0xffffff))
            } else {
                t.text('A').text_color(render.color_hex(0xffffff))
            }
        }).text_size(40.0).show()
    } else {
        var label = ui.text('A').text_size(40.0).text_color(render.color_hex(0xffffff))
        if italic { label = label.italic() }
        label.show()
    }
    ui.end_build()
    ui.layout_and_publish(1.0)
    var rr = render.renderer_software_new(100.0, 60.0, 1.0, render.color_hex(0x000000))
    core.paint_ui_to_software_system(&rr, &ui, fonts, 4)
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
    return rr
}

// The leftmost lit column in row y, -1 for none.
fn left_ink(ptr<render.renderer_software_t> rr, int y):int {
    var x = 0
    for x < 100 {
        if (rr.pixel_at(x, y) & 0xff) > 128 { return x }
        x += 1
    }
    return -1
}

// The top and bottom rows with ink.
fn ink_rows(ptr<render.renderer_software_t> rr):(int, int) {
    var top = -1
    var bottom = -1
    var y = 0
    for y < 60 {
        if left_ink(rr, y) >= 0 {
            if top < 0 { top = y }
            bottom = y
        }
        y += 1
    }
    return (top, bottom)
}

fn test_italic_slants_the_upright_glyphs_of_a_face(ptr<font_system_t> fonts) {
    var k = 0
    for k < 2 {
        var rich = k == 1
        var up = draw_label(fonts, false, rich)
        var it = draw_label(fonts, true, rich)
        var rows = ink_rows(&up)
        var top = rows[0] + 1
        var bottom = rows[1] - 1
        check(rows[0] >= 0 && bottom - top > 10, 'italic: the upright box is drawn')
        // Upright, the box stands straight; slanted, its top leans right of its foot by about
        // tan 10 degrees of its height (28 px: about 5 px).
        var lean_up = left_ink(&up, top) - left_ink(&up, bottom)
        var lean_it = left_ink(&it, top) - left_ink(&it, bottom)
        if rich {
            check(lean_up == 0, 'italic run: the upright box stands straight')
            check(lean_it >= 3 && lean_it <= 6, 'italic run: the box leans right')
        } else {
            check(lean_up == 0, 'italic label: the upright box stands straight')
            check(lean_it >= 3 && lean_it <= 6, 'italic label: the box leans right')
        }
        k += 1
    }
}

fn test_a_paragraph_without_fonts_has_no_lines(ptr<font_system_t> fonts) {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.set_measure_system(fonts)
    var pass = 0
    for pass < 2 {
        ui.begin_frame(1.0 + (pass as f64) * 0.016)
        ui.begin_build(60.0, 200.0)
        ui.text('AB AB AB AB').show()
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('AB ')
            t.bold('AB AB')
        }).show()
        ui.end_build()
        ui.layout_and_publish(1.0)
        var text = &ui.elements[1]
        var para = &ui.elements[2]
        var rich = ui.rich_of(para)
        if pass == 0 {
            check(text.text_lines_end - text.text_lines_start > 1, 'with fonts: the text wraps into lines')
            check(para.text_lines_end > para.text_lines_start && rich.pieces.end > rich.pieces.start, 'with fonts: the paragraph has lines and pieces')
        } else {
            check(ui.text_lines.len() == 0 && ui.pieces.len() == 0, 'without fonts: the frame has no lines or pieces')
            check(text.text_lines_end == text.text_lines_start, 'without fonts: the text has no lines')
            check(para.text_lines_end == para.text_lines_start && rich.pieces.end == rich.pieces.start, 'without fonts: the paragraph has no lines')
        }
        ui.end_frame()
        ui.ctx.finish_output()
        // The fonts go away.
        ui.clear_measure()
        pass += 1
    }
    ui.deinit()
}

fn main() {
    var boxes = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    boxes.push(tk.test_font_blank(32, 300))
    boxes.push(tk.test_font_glyph(65, 600, 100, 0, 500, 700))
    boxes.push(tk.test_font_glyph(66, 600, 100, 0, 500, 700))
    boxes.push(tk.test_font_glyph(0xe9, 600, 100, 0, 500, 700))
    var bytes = tk.test_font_font_with_glyphs('Boxes', boxes)
    var fonts = tk.font_system_of(&bytes[0] as anyptr, bytes.len())
    check(fonts.ok, 'the font opens')
    test_runs_shaped_as_one_draw_each_in_its_own_color(&fonts)
    test_italic_slants_the_upright_glyphs_of_a_face(&fonts)
    test_a_paragraph_without_fonts_has_no_lines(&fonts)
    println('text_face_paths tests:', g_pass, 'passed,', g_fail, 'failed')
}
