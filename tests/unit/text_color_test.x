import allocator as ac
import cpui.src.font.{font_sfnt_open}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/text/color/tests.rs: color glyphs (render/color_glyph.x,
// render/color_gradient.x). color::glyph(font, glyph, size, dx, slant) is
// color_glyph_rasterize(face, glyph, size, subpixel 0, oblique false). Fonts come from the test
// font builder (testkit/test_font.x).

// The straight RGBA of the pixel in column `x` and row `y`, counted down from the top.
fn pixel(r.glyph_sprite_t image, int x, int y):vec<int> {
    var i = (y * (image.width as int) + x) * 4
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    out.push(image.data[i] as int)
    out.push(image.data[i + 1] as int)
    out.push(image.data[i + 2] as int)
    out.push(image.data[i + 3] as int)
    return out
}

fn rgba(vec<int> p, int r0, int g0, int b0, int a0):bool {
    return p[0] == r0 && p[1] == g0 && p[2] == b0 && p[3] == a0
}

fn glyph(vec<u8> bytes, int id, f32 size):r.color_glyph_option_t {
    return r.color_glyph_rasterize(font_sfnt_open(&bytes[0] as anyptr, bytes.len(), 0 as u32), id as u16, size, 0 as u8, false)
}

// Layers are filled in order with their palette colors, onto a clear image as large as all of
// them.
fn layered_glyphs_paint_each_layer_in_its_color() {
    var font = tk.test_font_color_font()
    // 1000 units per em at 10 pixels: B covers 0–6, C 3–9 pixels.
    var got = glyph(font, 1, 10.0)
    tk.check(got.ok, 'A is a color glyph')
    if !got.ok { return }
    var image = got.value
    tk.check(image.left == 0 && image.top == 9 && image.width == 9 && image.height == 9, 'the image covers both layers')
    // Rows count down from the top, 9 pixels above the baseline.
    tk.check(rgba(pixel(image, 1, 7), 255, 0, 0, 255), 'red alone')
    tk.check(rgba(pixel(image, 7, 1), 0, 0, 255, 128), 'blue alone')
    tk.check(rgba(pixel(image, 4, 4), 127, 0, 128, 255), 'blue over red')
    tk.check(rgba(pixel(image, 1, 1), 0, 0, 0, 0), 'clear outside the layers')
    // Glyphs without layers have no color form.
    tk.check(!glyph(font, 2, 10.0).ok, 'glyphs without layers have no color form')
}

// A gradient fills a glyph with its first stop at one end and its last at the other, colors
// blending in between as premultiplied.
fn a_linear_gradient_runs_from_its_first_stop_to_its_last() {
    var got = glyph(tk.test_font_gradient_font(), 1, 10.0)
    tk.check(got.ok, 'A is a version 1 glyph')
    if !got.ok { return }
    var image = got.value
    tk.check(image.width == 6 && image.height == 6, 'the gradient image is 6 by 6')
    var left = pixel(image, 0, 3)
    var right = pixel(image, 5, 3)
    tk.check(left[0] > 200 && left[2] < 60 && left[3] > 230, 'red at the left')
    tk.check(right[2] > 180 && right[0] < 80, 'blue at the right')
    tk.check(right[3] >= 120 && right[3] < 160, 'half transparent at the right')
}

// A layer is put onto the one below by its mode: SrcIn keeps the source only where the backdrop
// is.
fn a_layer_takes_the_mode_it_is_composited_with() {
    // B covers 0–6 pixels and C 3–9, so the image is 9 across.
    var got = glyph(tk.test_font_composite_font(), 1, 10.0)
    tk.check(got.ok, 'A is a version 1 glyph')
    if !got.ok { return }
    var image = got.value
    tk.check(image.width == 9 && image.height == 9, 'the composite image is 9 by 9')
    tk.check(rgba(pixel(image, 4, 4), 0, 0, 255, 128), 'blue where both are')
    tk.check(pixel(image, 1, 7)[3] == 0, 'nothing of the backdrop alone')
    tk.check(pixel(image, 7, 1)[3] == 0, 'nothing of the source alone')
}

// gradient.at(x, y)[0] of a black-to-white gradient with the identity inverse.
fn at(r.cg_gradient_t shape, int extend, f32 x, f32 y):f32 {
    var g = shape
    g.stops = vec<r.cg_stop_t>.alloc(&ac.heap, r.cg_stop_t{}, 0)
    // Black, then white.
    g.add_stop(0.0, r.rgba4_t{r: 0.0, g: 0.0, b: 0.0, a: 1.0})
    g.add_stop(1.0, r.rgba4_t{r: 1.0, g: 1.0, b: 1.0, a: 1.0})
    g.extend = extend
    g.inverse = r.cg_matrix_t{xx: 1.0, yx: 0.0, xy: 0.0, yy: 1.0, dx: 0.0, dy: 0.0}
    return r.cg_at(g, x, y).r
}

fn far(f32 a, f32 b):f32 {
    var d = a - b
    if d < 0.0 { d = -d }
    return d
}

// The shapes a color line is laid along: concentric circles grow with the distance, and a repeat
// or reflection beyond the line starts over or turns back.
fn gradients_place_the_color_line_by_their_shape() {
    var radial = r.cg_gradient_new(r.CG_RADIAL)
    radial.c0 = r.cg_point_t{x: 0.0, y: 0.0}
    radial.r0 = 0.0
    radial.c1 = r.cg_point_t{x: 0.0, y: 0.0}
    radial.r1 = 10.0
    tk.check(far(at(radial, r.CG_EXTEND_PAD, 5.0, 0.0), 0.5) < 0.00001, 'halfway out of the circle is halfway along the line')
    tk.check(at(radial, r.CG_EXTEND_PAD, 30.0, 0.0) == 1.0, 'padded past the outer circle')
    var line = r.cg_gradient_new(r.CG_LINEAR)
    line.from = r.cg_point_t{x: 0.0, y: 0.0}
    line.to = r.cg_point_t{x: 10.0, y: 0.0}
    tk.check(far(at(line, r.CG_EXTEND_REPEAT, 12.0, 0.0), 0.2) < 0.00001, 'a repeat starts over')
    tk.check(far(at(line, r.CG_EXTEND_REFLECT, 12.0, 0.0), 0.8) < 0.00001, 'a reflection turns back')
}

// A sweep starts at the right and turns counterclockwise, as the font's own axes run: just above
// the line to the right is the first stop, just below it the last.
fn a_sweep_gradient_turns_counterclockwise_from_the_right() {
    var got = glyph(tk.test_font_sweep_font(), 1, 60.0)
    tk.check(got.ok, 'A is a version 1 glyph')
    if !got.ok { return }
    var image = got.value
    tk.check(image.width == 36 && image.height == 36, 'the sweep image is 36 by 36')
    var above = pixel(image, 30, 17)
    var below = pixel(image, 30, 19)
    tk.check(above[0] > 200 && above[3] > 230, 'opaque red above')
    tk.check(below[2] > 150 && below[3] < 160, 'half transparent blue below')
}

fn main() {
    layered_glyphs_paint_each_layer_in_its_color()
    a_linear_gradient_runs_from_its_first_stop_to_its_last()
    a_layer_takes_the_mode_it_is_composited_with()
    gradients_place_the_color_line_by_their_shape()
    a_sweep_gradient_turns_counterclockwise_from_the_right()
    tk.report('u_text_color')
}
