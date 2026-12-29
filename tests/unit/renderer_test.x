import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{
    FONT_KIND_CUSTOM, FONT_KIND_MONO, FONT_KIND_UI, SUBPIXEL_BGR, SUBPIXEL_RGB, TEXT_DIRECTION_LTR,
    desktop_text_settings_default, desktop_text_settings_t, font_custom, font_face_open, font_mono, font_new,
    font_path_is_file, font_set_default, font_set_t, font_sfnt_glyph, font_spec_bytes, font_spec_name, font_spec_path,
    font_spec_t, font_stack_monospaced, font_ui, font_weight_black, font_weight_light, font_weight_medium,
    font_weight_normal, font_weight_semibold, font_weights_t, font_weights_uniform, system_outline_fill,
    text_antialias_grayscale, text_antialias_subpixel, text_antialias_system, text_antialias_t, text_bold_ratio,
    text_direction_of,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/renderer/tests.rs. Renderer::offscreen and offscreen_with are core's
// offscreen (with a font set) cleared to the given background; Renderer::draw is offscreen_t
// begin and end. gradients_follow_their_shape_blend_premultiplied_and_dither,
// paths_too_long_to_dash_stroke_solid and paths_of_no_length_draw_their_caps are in
// frame_path_draw_test.x. Left out: hangul_shows_on_windows_in_text_and_outlines (Windows only).
// CPUI-X ships no Inter: built_in_fonts_reach_other_weights and tabular_figures_give_digits_one_width
// use generated fonts with the same properties (a regular and a semibold face of one family; a
// `tnum` substitution giving 1 the width of 8).

int g_runtime = 0

fn white():r.color_t {
    return r.color_hex(0xffffff)
}

fn black():r.color_t {
    return r.color_hex(0x000000)
}

// `c` as UTF-8.
fn enc(int c):string {
    var cps = vec<int>.alloc(&ac.heap, 0, 0)
    cps.push(c)
    return tk.test_font_text(cps)
}

fn specs():vec<font_spec_t> {
    return vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0)
}

fn one(font_spec_t spec):vec<font_spec_t> {
    var out = specs()
    out.push(spec)
    return out
}

// The default fonts with `ui` and `mono` set.
fn fonts(vec<font_spec_t> ui, vec<font_spec_t> mono):font_set_t {
    var fset = font_set_default()
    var i = 0
    for i < ui.len() {
        fset.ui.push(ui[i])
        i += 1
    }
    i = 0
    for i < mono.len() {
        fset.mono.push(mono[i])
        i += 1
    }
    return fset
}

fn offscreen(f32 width, f32 height, f32 scale, u32 background):core.offscreen_t {
    return core.offscreen_new(width, height, scale).background(r.color_hex(background))
}

fn offscreen_with(f32 width, f32 height, f32 scale, u32 background, font_set_t fset):core.offscreen_t {
    return core.offscreen_with_fonts(width, height, scale, fset).background(r.color_hex(background))
}

// A copy of the last image's pixels, which the next frame draws over.
fn pixels(ptr<core.offscreen_t> o):vec<u32> {
    var snap = o.snapshot()
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, snap.pixels.len())
    var i = 0
    for i < snap.pixels.len() {
        out[i] = snap.pixels[i]
        i += 1
    }
    return out
}

fn same(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

// The total of the blue channel, the coverage of white on black.
fn ink_sum(vec<u32> px):u32 {
    u32 sum = 0
    var i = 0
    for i < px.len() {
        sum += px[i] & 0xff
        i += 1
    }
    return sum
}

fn absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn nan():f32 {
    f32 zero = 0.0
    if g_runtime < 0 { zero = 1.0 }
    return zero / zero
}

fn weight_of_step(int step):u16 {
    return (400 + step * 100) as u16
}

// The mean ink x of rows 6..18 and 18..30 of `px`, `width` wide.
fn mean_x(vec<u32> px, int width, int from, int to):f32 {
    f32 sum = 0.0
    f32 n = 0.0
    var y = from
    for y < to {
        var x = 0
        for x < width {
            var ink = (px[y * width + x] & 0xff) as f32
            sum += ink * (x as f32)
            n += ink
            x += 1
        }
        y += 1
    }
    return sum / n
}

// Draws `c` in `font` and returns the mean ink x of its upper and lower halves.
fn lean(string font, bool italic, int c):(f32, f32) {
    var o = offscreen_with(40.0, 40.0, 1.0, 0x000000, fonts(specs(), one(font_spec_path(font))))
    var f = o.begin()
    var face = font_mono(30.0).with_weight(weight_of_step(0))
    face.italic = italic
    f.text(face, 5.0, 32.0, enc(c), white(), f.bounds)
    o.end()
    var px = pixels(&o)
    var w = o.target.width as int
    return (mean_x(px, w, 6, 18), mean_x(px, w, 18, 30))
}

fn zooming_and_back_restores_the_scale_exactly() {
    var o = offscreen(20.0, 10.0, 1.5, 0x000000)
    o.target.state.set_zoom(0.9)
    o.target.state.set_zoom(1.0)
    tk.check(o.target.state.scale_factor() == 1.5, 'zooming and back restores the scale exactly')
}

fn opacity_fades_everything_drawn_inside_it() {
    var o = offscreen(20.0, 10.0, 1.0, 0x000000)
    var f = o.begin()
    f.with_opacity(0.5, fn(ptr<r.frame_t> frame) {
        frame.rect(r.rect_new(0.0, 0.0, 10.0, 10.0), r.color_hex(0xffffff))
        // Nested opacities multiply.
        frame.with_opacity(0.5, fn(ptr<r.frame_t> inner) {
            inner.rect(r.rect_new(10.0, 0.0, 10.0, 10.0), r.color_hex(0xffffff))
        })
    })
    o.end()
    var px = pixels(&o)
    var red5 = (px[5 * 20 + 5] & 0xff) as int
    var red15 = (px[5 * 20 + 15] & 0xff) as int
    tk.check(red5 >= 126 && red5 <= 129, tk.cat('opacity: half, got ', tk.itoa(red5)))
    tk.check(red15 >= 62 && red15 <= 66, tk.cat('opacity: nested quarter, got ', tk.itoa(red15)))
}

fn paint_capture(ptr<core.offscreen_t> o) {
    var f = o.begin()
    var card = r.rect_new(8.0, 8.0, 60.0, 30.0)
    f.rounded(card, 8.0, r.color_hex(0x2563eb))
    var saved = r.capture_new()
    f.capture_into(card, &saved)
    f.blend(&saved, 8.0, 0.5, 0.9)
    o.end()
}

fn a_blended_capture_matches_on_a_canvas_that_keeps_alpha() {
    u32 background = 0xf4f4f5
    var opaque = offscreen(80.0, 50.0, 1.0, background)
    paint_capture(&opaque)
    var clear = offscreen(80.0, 50.0, 1.0, background).transparent(true)
    paint_capture(&clear)
    var kept = pixels(&clear)
    var drawn = pixels(&opaque)
    var ok = kept.len() == drawn.len() && kept.len() > 0
    var i = 0
    for ok && i < kept.len() {
        var pm = kept[i] as int
        [int; 3] shifts = [0, 8, 16]
        var k = 0
        for k < 3 {
            var shift = shifts[k]
            // What the premultiplied pixel shows over the background.
            var alpha = (pm >> 24) & 0xff
            var color = (pm >> shift) & 0xff
            var back = ((background as int) >> shift) & 0xff
            var composited = color + ((255 - alpha) * back + 127) / 255
            var want = ((drawn[i] as int) >> shift) & 0xff
            var diff = composited - want
            if diff < 0 { diff = -diff }
            // Off by up to 3 at the edges: each interpolation rounds, and the premultiplied result
            // rounds again when composited.
            if diff > 3 {
                ok = false
                tk.check(false, tk.cat('blended capture: pixel ', tk.itoa(i)))
            }
            k += 1
        }
        i += 1
    }
    tk.check(ok, 'a blended capture matches on a canvas that keeps alpha')
}

// The ink and advance of `c` in the UI font at 30 pixels, regular or bold.
fn bold_ink(int c, bool bold):(u32, f32) {
    var o = offscreen(60.0, 40.0, 1.0, 0x000000)
    var step = 0
    if bold { step = 3 }
    var font = font_ui(30.0).with_weight(weight_of_step(step))
    var f = o.begin()
    var advance = f.advance(font, c)
    f.text(font, 5.0, 32.0, enc(c), white(), f.bounds)
    o.end()
    return (ink_sum(pixels(&o)), advance)
}

fn bold_is_heavier_and_not_narrower() {
    // Both the Latin UI font and the CJK fallback get heavier; Latin also gets wider.
    [int; 2] chars = [72, 0x4e2d]
    var k = 0
    for k < 2 {
        var c = chars[k]
        var regular = bold_ink(c, false)
        var bold = bold_ink(c, true)
        tk.check((bold[0] as f32) > (regular[0] as f32) * 1.15, tk.cat('bold is heavier: ', enc(c)))
        tk.check(bold[1] >= regular[1], tk.cat('bold is not narrower: ', enc(c)))
        if c < 128 {
            tk.check(bold[1] > regular[1], tk.cat('bold Latin is wider: ', enc(c)))
        }
        k += 1
    }
}

// The ink of `c` in the UI font at 30 pixels on `o`, regular or bold.
fn faux_ink(ptr<core.offscreen_t> o, int c, bool bold):u32 {
    var step = 0
    if bold { step = 3 }
    o.invalidate()
    var f = o.begin()
    f.text(font_ui(30.0).with_weight(weight_of_step(step)), 5.0, 35.0, enc(c), white(), f.bounds)
    o.end()
    return ink_sum(pixels(o))
}

fn faux_bold_check(vec<font_spec_t> ui, string name) {
    // One renderer draws every letter: each draw clears it, so it draws as a new one does.
    var o = offscreen_with(60.0, 50.0, 2.0, 0x000000, fonts(ui, specs()))
    var chars = vec<int>.alloc(&ac.heap, 0, 0)
    var c = 97
    for c <= 122 {
        chars.push(c)
        c += 1
    }
    c = 65
    for c <= 90 {
        chars.push(c)
        c += 1
    }
    c = 48
    for c <= 57 {
        chars.push(c)
        c += 1
    }
    var i = 0
    for i < chars.len() {
        var regular = faux_ink(&o, chars[i], false)
        var bold = faux_ink(&o, chars[i], true)
        tk.check((bold as f32) > (regular as f32) * 1.1, tk.cat(tk.cat(name, ' faux bold thickens '), enc(chars[i])))
        i += 1
    }
}

// Includes composite glyphs such as `i` and `j`. `JetBrains Mono` is checked only if installed.
fn faux_bold_thickens_every_letter() {
    faux_bold_check(specs(), 'default')
    var jetbrains = font_spec_name('JetBrains Mono')
    if jetbrains.resolve().path.len() > 0 {
        faux_bold_check(one(jetbrains), 'JetBrains Mono')
    }
}

fn fonts_without_italics_are_slanted_to_the_right() {
    if !tk.is_apple() { return }
    var monaco = '/System/Library/Fonts/Monaco.ttf'
    var upright = lean(monaco, false, 124)
    tk.check(absf(upright[0] - upright[1]) < 0.5, 'slanted: upright is vertical')
    var italic = lean(monaco, true, 124)
    tk.check(italic[0] > italic[1] + 1.0, 'slanted: italic slants right')
    // CJK from the fallback font slants too.
    var cjk_upright = lean(monaco, false, 0x4e2d)
    var cjk = lean(monaco, true, 0x4e2d)
    tk.check(cjk[0] - cjk[1] > cjk_upright[0] - cjk_upright[1] + 1.0, 'slanted: Chinese slants right too')
}

fn icon(f32 x):vec<r.stroke_t> {
    var out = vec<r.stroke_t>.alloc(&ac.heap, r.stroke_t{}, 0)
    out.push(r.stroke_circle(x + 6.0, 7.3, 4.5))
    out.push(r.stroke_arc(x + 6.0, 7.3, 2.0, 0.0, 1.75 * 3.14159265))
    out.push(r.stroke_line(x + 1.0, 13.3, x + 11.0, 13.3))
    return out
}

fn cached_strokes_look_the_same_as_direct_ones() {
    // Icons whole pixels apart share a mask and match direct stroking.
    var color = r.color_hex(0xffcc00).alpha(0.8)
    var background = r.color_hex(0x202020)
    var o = offscreen(40.0, 20.0, 2.0, 0x202020)
    var a = icon(2.25)
    var b = icon(22.25)
    var n = 0
    for n < 2 {
        var f = o.begin()
        f.stroke(&a[0], a.len(), 1.25, color, f.bounds)
        f.stroke(&b[0], b.len(), 1.25, color, f.bounds)
        o.end()
        n += 1
    }
    var image = pixels(&o)
    var w = o.target.width as int
    var h = o.target.height as int
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, w * h)
    var canvas = r.canvas_new_len(&px[0], w * h, w, h, w)
    canvas.fill(background.argb())
    var all = r.irect_new(0, 0, w as i32, h as i32)
    var scratch = r.vector_scratch_new()
    canvas.stroke(&a[0], a.len(), 1.25, 2.0, 0, 0, color.argb(), all, &scratch)
    canvas.stroke(&b[0], b.len(), 1.25, 2.0, 0, 0, color.argb(), all, &scratch)
    tk.check(same(image, px), 'cached strokes look the same as direct ones')
}

fn nothing_is_drawn_outside_within() {
    var o = offscreen(40.0, 40.0, 1.0, 0x000000)
    var clip = r.rect_new(10.0, 10.0, 20.0, 20.0)
    var f = o.begin()
    f.within(clip, fn(ptr<r.frame_t> frame) {
        // Every call passes a clip larger than the `within` area.
        var all = frame.bounds
        frame.rect_clipped(all, r.corners_all(0.0), r.color_hex(0xffffff), all)
        frame.rect_clipped(all, r.corners_all(4.0), r.color_hex(0xffffff), all)
        [r.stroke_t; 1] line = [r.stroke_line(0.0, 20.0, 40.0, 20.0)]
        frame.stroke(&line[0], 1, 2.0, r.color_hex(0xffffff), all)
        frame.text(font_ui(30.0), 0.0, 35.0, 'WWW', r.color_hex(0xffffff), all)
        // A nested `within` cannot grow.
        frame.within(all, fn(ptr<r.frame_t> inner) {
            inner.rect(inner.bounds, r.color_hex(0xffffff))
        })
    })
    f.rect(r.rect_new(0.0, 0.0, 2.0, 2.0), r.color_hex(0xff0000))
    o.end()
    var px = pixels(&o)
    var w = o.target.width as int
    tk.check((px[0] & 0xffffff) == 0xff0000, 'within: drawing after it is not limited')
    [int; 12] outside = [5, 20, 35, 20, 20, 5, 20, 35, 9, 9, 30, 30]
    var k = 0
    for k < 6 {
        var x = outside[k * 2]
        var y = outside[k * 2 + 1]
        tk.check((px[y * w + x] & 0xffffff) == 0, tk.cat(tk.cat(tk.cat('within: outside the clip at ', tk.itoa(x)), ','), tk.itoa(y)))
        k += 1
    }
    tk.check((px[20 * w + 20] & 0xffffff) == 0xffffff, 'within: inside is drawn')
}

fn system_outline_glyphs_sit_on_the_baseline() {
    if !tk.is_apple() { return }
    // `中` spans about 0.82 em above to 0.11 em below the baseline, `一` 0.33 to 0.40 em above.
    var file = font_spec_name('苹方-简').resolve()
    tk.check(file.path.len() > 0, 'system outline: PingFang resolves')
    if file.path.len() == 0 { return }
    var face = font_face_open(file)
    if !face.has_loaded || face.system == null { return } // Older macOS PingFang is read here.
    var zhong = system_outline_fill(face.system, font_sfnt_glyph(face.sfnt, 0x4e2d), 100.0, 0.0, 0.0, 1.0, 0.0)
    tk.check(zhong.ok && zhong.top >= 80 && zhong.top <= 84, tk.cat('system outline: 中 top ', tk.itoa(zhong.top)))
    tk.check(zhong.height >= 92 && zhong.height <= 96, tk.cat('system outline: 中 height ', tk.itoa(zhong.height)))
    var yi = system_outline_fill(face.system, font_sfnt_glyph(face.sfnt, 0x4e00), 100.0, 0.0, 0.0, 1.0, 0.0)
    tk.check(yi.ok && yi.top >= 40 && yi.top <= 41, tk.cat('system outline: 一 top ', tk.itoa(yi.top)))
    var space = system_outline_fill(face.system, font_sfnt_glyph(face.sfnt, 32), 100.0, 0.0, 0.0, 1.0, 0.0)
    tk.check(!space.ok, 'system outline: a space has no coverage')
    // Stroke interiors are solid.
    var solid = false
    var i = 0
    for i < zhong.data.len() {
        if zhong.data[i] > 250 { solid = true }
        i += 1
    }
    tk.check(solid, 'system outline: stroke interiors are solid')
}

fn pingfang_draws_as_the_ui_font() {
    if !tk.is_apple() { return }
    // PingFang draws even though its glyphs are only in `hvgl`.
    var ui = font_spec_name('苹方-简')
    tk.check(ui.check()[0], 'pingfang: the font checks')
    var o = offscreen_with(80.0, 40.0, 1.0, 0, fonts(one(ui), specs()))
    var f = o.begin()
    f.text(font_ui(24.0), 4.0, 30.0, '中文', white(), f.bounds)
    o.end()
    var px = pixels(&o)
    var lit = 0
    var i = 0
    for i < px.len() {
        if (px[i] & 0xffffff) != 0 { lit += 1 }
        i += 1
    }
    tk.check(lit > 100, tk.cat('pingfang draws as the UI font: lit ', tk.itoa(lit)))
}

fn cached_after(ptr<core.offscreen_t> o, string text):int {
    var f = o.begin()
    var k = 0
    for k < 4 {
        var x = 2.0 + (k as f32) * 10.0 + (k as f32) * 0.125
        f.text(font_ui(16.0), x, 20.0, text, white(), f.bounds)
        k += 1
    }
    o.end()
    return o.target.glyphs.cached()
}

// CJK is rasterized once across subpixel positions, Latin once per position.
fn cjk_glyphs_are_rasterized_once_across_subpixel_positions() {
    var o = offscreen(80.0, 30.0, 2.0, 0)
    var before = cached_after(&o, '')
    var cjk = cached_after(&o, '中') - before
    tk.check(cjk == 1, tk.cat('cjk rasterized once: ', tk.itoa(cjk)))
    var latin = cached_after(&o, 'W') - before
    tk.check(latin > 2, tk.cat('latin rasterized per position: ', tk.itoa(latin)))
}

fn base_rect(f32 x, f32 y, f32 w, f32 h, r.color_t color):r.frame_base_rect_t {
    return r.frame_base_rect_t{rect: r.rect_new(x, y, w, h), color: color}
}

fn base_rects():vec<r.frame_base_rect_t> {
    return vec<r.frame_base_rect_t>.alloc(&ac.heap, r.frame_base_rect_t{}, 0)
}

// Draws `base` plus a rectangle on top, declaring `declared` if `has_declared`.
fn base_draw(bool has_declared, vec<r.frame_base_rect_t> declared, vec<r.frame_base_rect_t> base):vec<u32> {
    var o = offscreen(20.0, 10.0, 2.0, 0x101010)
    if has_declared { o.target.state.base_next_frame(&declared[0], declared.len()) }
    var f = o.begin()
    f.base(&base[0], base.len())
    f.rect(r.rect_new(4.0, 4.0, 8.0, 2.0), white())
    o.end()
    return pixels(&o)
}

fn base_rects_look_the_same_declared_or_not() {
    var base = base_rects()
    base.push(base_rect(0.0, 0.0, 6.5, 10.0, r.color_hex(0x112233)))
    base.push(base_rect(5.0, 2.0, 15.0, 6.0, r.color_hex(0x445566)))
    var plain = base_draw(false, base_rects(), base)
    tk.check((plain[0] & 0xffffff) == 0x112233, 'base rects: first')
    tk.check((plain[2 * 40 + 39] & 0xffffff) == 0x101010, 'base rects: background')
    tk.check((plain[5 * 40 + 39] & 0xffffff) == 0x445566, 'base rects: second')
    tk.check(same(base_draw(true, base, base), plain), 'base rects: declared look the same')
    // A mismatch leaves no trace of the declared rectangles.
    var other = base_rects()
    other.push(base_rect(0.0, 0.0, 20.0, 10.0, r.color_hex(0xff0000)))
    tk.check(same(base_draw(true, other, base), plain), 'base rects: a mismatch leaves no trace')
    // Translucent colors are not declared.
    var sheer = base_rects()
    sheer.push(base[0])
    sheer.push(r.frame_base_rect_t{rect: base[1].rect, color: base[1].color.alpha(0.5)})
    tk.check(same(base_draw(true, sheer, sheer), base_draw(false, base_rects(), sheer)), 'base rects: translucent ones are not declared')
}

fn corner_colors(ptr<core.offscreen_t> o):(u32, u32) {
    var px = pixels(o)
    return (px[0] & 0xffffff, px[px.len() - 1] & 0xffffff)
}

fn declared_base_rects_are_painted_for_one_frame_only() {
    var o = offscreen(20.0, 10.0, 2.0, 0x101010)
    // Declared rectangles are drawn even if `paint` draws nothing.
    var declared = base_rects()
    declared.push(base_rect(0.0, 0.0, 6.0, 10.0, r.color_hex(0x112233)))
    o.target.state.base_next_frame(&declared[0], declared.len())
    o.begin()
    o.end()
    var first = corner_colors(&o)
    tk.check(first[0] == 0x112233 && first[1] == 0x101010, 'declared base: drawn without paint')
    // A declaration lasts one frame.
    o.begin()
    o.end()
    var second = corner_colors(&o)
    tk.check(second[0] == 0x101010 && second[1] == 0x101010, 'declared base: lasts one frame')
}

fn scaled_pixels_take_the_nearest_source_pixel() {
    // Red, green, blue and white, scaled to 8 × 8.
    [u8; 16] rgba = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 255]
    var o = offscreen(12.0, 12.0, 1.0, 0x000000)
    var f = o.begin()
    f.pixels_scaled(r.rect_new(2.0, 2.0, 8.0, 8.0), 2, 2, &rgba[0] as anyptr, 16, r.rect_new(0.0, 0.0, 12.0, 9.0))
    o.end()
    var px = pixels(&o)
    var w = o.target.width as int
    tk.check((px[2 * w + 2] & 0xffffff) == 0xff0000 && (px[5 * w + 5] & 0xffffff) == 0xff0000, 'scaled pixels: red')
    tk.check((px[2 * w + 6] & 0xffffff) == 0x00ff00 && (px[5 * w + 9] & 0xffffff) == 0x00ff00, 'scaled pixels: green')
    tk.check((px[6 * w + 2] & 0xffffff) == 0x0000ff && (px[8 * w + 5] & 0xffffff) == 0x0000ff, 'scaled pixels: blue')
    tk.check((px[8 * w + 9] & 0xffffff) == 0xffffff, 'scaled pixels: white')
    tk.check((px[2 * w + 1] & 0xffffff) == 0 && (px[2 * w + 10] & 0xffffff) == 0 && (px[9 * w + 5] & 0xffffff) == 0, 'scaled pixels: nothing outside')
}

// Boundaries stay exact when scaling tens of thousands of pixels wide.
fn scaled_pixels_stay_aligned_far_from_the_left_edge() {
    // The green to blue boundary falls at pixel 60000.
    [u8; 12] rgba = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255]
    var o = offscreen(8.0, 1.0, 1.0, 0x000000)
    var f = o.begin()
    f.pixels_scaled(r.rect_new(-59996.0, 0.0, 90000.0, 1.0), 3, 1, &rgba[0] as anyptr, 12, r.rect_new(0.0, 0.0, 8.0, 1.0))
    o.end()
    var px = pixels(&o)
    var ok = true
    var x = 0
    for x < 8 {
        u32 want = 0x0000ff
        if x < 4 { want = 0x00ff00 }
        if (px[x] & 0xffffff) != want { ok = false }
        x += 1
    }
    tk.check(ok, 'scaled pixels stay aligned far from the left edge')
}

type hinted_draw_t = struct {
    f32 end
    u32 ink
    vec<u32> px
}

// Draws with `font` hinted or not: the end x, the ink's total distance from empty or full (lower
// is sharper) and the pixels.
fn hinted_draw(font_spec_t font, bool hinting, f32 size):hinted_draw_t {
    var o = offscreen_with(160.0, 32.0, 1.0, 0x000000, fonts(specs(), one(font))).with_hinting(hinting)
    var f = o.begin()
    var end = f.text(font_mono(size), 4.0, 22.0, 'EFHLTZ=_-+', white(), f.bounds)
    o.end()
    var px = pixels(&o)
    u32 ink = 0
    var i = 0
    for i < px.len() {
        var v = px[i] & 0xff
        var rest = 255 - v
        if rest < v { v = rest }
        ink += v
        i += 1
    }
    return hinted_draw_t{end: end, ink: ink, px: px}
}

// Hinting leaves fewer partial pixels at whole and fractional sizes while keeping advances.
fn hinting_sharpens_horizontal_stems_and_keeps_advances() {
    // A hinted monospaced font of this platform, if present.
    var path = '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf'
    if tk.is_apple() { path = '/System/Library/Fonts/Supplemental/Andale Mono.ttf' }
    if !font_path_is_file(path) { return }
    var font = font_spec_path(path)
    // Whole pixel sizes run font instructions to sharpen stems while keeping advances; fractional
    // physical sizes stay unhinted so autohinter rounding does not soften stems or distort CJK.
    var plain = hinted_draw(font, false, 13.0)
    var hinted = hinted_draw(font, true, 13.0)
    tk.check(hinted.end == plain.end, 'hinting keeps advances')
    tk.check((hinted.ink as f32) < (plain.ink as f32) * 0.9, tk.cat(tk.cat(tk.cat('hinting sharpens stems: unhinted ', tk.itoa(plain.ink as int)), ', hinted '), tk.itoa(hinted.ink as int)))
    var frac_plain = hinted_draw(font, false, 17.5)
    var frac_hinted = hinted_draw(font, true, 17.5)
    tk.check(frac_hinted.end == frac_plain.end, 'hinting: fractional sizes keep advances')
    tk.check(same(frac_hinted.px, frac_plain.px), 'hinting: fractional sizes stay unhinted')
}

fn contrast_ink(ptr<core.offscreen_t> o, bool has, u16 contrast):u64 {
    o.fonts().set_text_contrast(has, contrast)
    var f = o.begin()
    f.text(font_ui(14.0), 4.0, 20.0, 'Handgloves', white(), f.bounds)
    o.end()
    var px = pixels(o)
    u64 sum = 0
    var i = 0
    for i < px.len() {
        sum += (px[i] & 0xff) as u64
        i += 1
    }
    return sum
}

type weight_t = struct {
    f32 ink
    u32 solid
}

fn channel(u32 p, int shift):f32 {
    return ((p >> (shift as u32)) & 0xff) as f32
}

fn weight_of(u32 bg, u32 fg, text_antialias_t antialias):weight_t {
    var o = offscreen(220.0, 24.0, 1.0, bg)
    o.set_text_antialias(antialias)
    var f = o.begin()
    f.text(font_mono(13.0), 4.0, 17.0, '"copyFormatting": none,', r.color_hex(fg), f.bounds)
    o.end()
    var px = pixels(&o)
    f32 ink = 0.0
    u32 solid = 0
    var i = 0
    for i < px.len() {
        var p = px[i]
        f32 cov = 0.0
        [int; 3] shifts = [16, 8, 0]
        var k = 0
        for k < 3 {
            var s = shifts[k]
            var span = absf(channel(fg, s) - channel(bg, s))
            if span > 16.0 { cov += absf(channel(p, s) - channel(bg, s)) / span }
            k += 1
        }
        cov = cov / 3.0
        ink += cov
        if cov > 0.8 { solid += 1 }
        i += 1
    }
    return weight_t{ink: ink, solid: solid}
}

fn text_contrast_adjusts_ink_weight_and_updates_cached_glyphs() {
    var o = offscreen(120.0, 28.0, 1.0, 0x000000)
    var light = contrast_ink(&o, true, 1000)
    var normal = contrast_ink(&o, false, 0)
    var stock_windows = contrast_ink(&o, true, 1400)
    var bold = contrast_ink(&o, true, 2000)
    tk.check(stock_windows == normal, 'contrast: stock Windows ClearType contrast (1400) matches the default weight')
    tk.check(light < normal && normal < bold, tk.cat(tk.cat(tk.cat(tk.cat(tk.cat('contrast: light < default < bold: ', tk.itoa(light as int)), ' '), tk.itoa(normal as int)), ' '), tk.itoa(bold as int)))
    // Light ink gets the stronger coverage curve even inside a light-background window (such as
    // white text on a dark tooltip or primary button).
    var on_light = offscreen(120.0, 28.0, 1.0, 0xffffff)
    var on_dark = offscreen(120.0, 28.0, 1.0, 0x000000)
    var f = on_light.begin()
    f.rect(f.bounds, black())
    f.text(font_ui(14.0), 4.0, 20.0, 'Handgloves', white(), f.bounds)
    on_light.end()
    var g = on_dark.begin()
    g.rect(g.bounds, black())
    g.text(font_ui(14.0), 4.0, 20.0, 'Handgloves', white(), g.bounds)
    on_dark.end()
    tk.check(same(pixels(&on_light), pixels(&on_dark)), 'contrast: light ink draws alike on light and dark windows')

    // At 1× scale, dark ink on a light background and light ink on a dark background stay closely
    // balanced in total ink and solid (>80% covered) pixels in both grayscale and subpixel (#578).
    [text_antialias_t; 2] modes = [text_antialias_grayscale(), text_antialias_subpixel(SUBPIXEL_RGB)]
    var m = 0
    for m < 2 {
        var dark = weight_of(0xfbfbfb, 0x7a1f6b, modes[m])
        var lit = weight_of(0x1e1f24, 0xd0d0d0, modes[m])
        var ratio = lit.ink / dark.ink
        tk.check(ratio >= 0.90 && ratio <= 1.15, tk.cat('contrast: dark and light ink balance, mode ', tk.itoa(m)))
        tk.check(dark.solid * 10 >= lit.solid * 7, tk.cat(tk.cat(tk.cat('contrast: dark ink is not too thin, mode ', tk.itoa(m)), ' '), tk.itoa(dark.solid as int)))
        m += 1
    }
}

fn emoji_draw(ptr<core.offscreen_t> o, string text):int {
    var before = o.target.glyphs.cached()
    var f = o.begin()
    var step = 0
    for step < 4 {
        var x = 10.0 + 40.0 * (step as f32) + 0.25 * (step as f32)
        f.text(font_ui(20.0), x, 30.0, text, black(), f.bounds)
        step += 1
    }
    o.end()
    return o.target.glyphs.cached() - before
}

fn emoji_are_rasterized_once_whatever_the_pen_position() {
    var o = offscreen(200.0, 60.0, 1.0, 0xffffff)
    // Skip without a color emoji font; fontconfig may substitute one lacking emoji.
    var fs = o.fonts()
    var face = fs.emoji_face('😀')
    if !face[0] { return }
    var slot = face[1] as int
    if slot >= fs.slots.len() || font_sfnt_glyph(fs.slots[slot].sfnt, 0x1f600) == 0 { return }
    // Letters cache per quarter pixel; emoji snap to whole pixels.
    var letters = emoji_draw(&o, 'a')
    tk.check(letters == 4, tk.cat('emoji: letters per quarter pixel, ', tk.itoa(letters)))
    var smiley = emoji_draw(&o, '😀')
    tk.check(smiley == 1, tk.cat('emoji: rasterized once, ', tk.itoa(smiley)))
    var thumb = emoji_draw(&o, '👍🏽')
    tk.check(thumb == 1, tk.cat('emoji: a sequence rasterized once, ', tk.itoa(thumb)))
}

fn nearby_draw(ptr<core.offscreen_t> o, string text):vec<u32> {
    var f = o.begin()
    f.text(font_ui(14.2), 2.0, 20.0, text, white(), f.bounds)
    o.end()
    return pixels(o)
}

// Results for a size do not depend on which nearby size came first.
fn nearby_sizes_measure_the_same_whatever_came_first() {
    var text = 'Measure this sentence'
    var fresh = offscreen(200.0, 40.0, 1.0, 0)
    var alone = fresh.fonts().measure(font_ui(14.2), text)
    var warmed = offscreen(200.0, 40.0, 1.0, 0)
    warmed.fonts().measure(font_ui(14.0), text)
    tk.check(warmed.fonts().measure(font_ui(14.2), text) == alone, 'nearby sizes measure the same')

    var first = offscreen(200.0, 40.0, 1.0, 0)
    var second = offscreen(200.0, 40.0, 1.0, 0)
    var f = second.begin()
    f.text(font_ui(14.0), 2.0, 20.0, text, white(), f.bounds)
    second.end()
    tk.check(same(nearby_draw(&first, text), nearby_draw(&second, text)), 'nearby sizes draw the same')
}

fn extreme_input_draws_nothing_wrong_and_never_panics() {
    var o = offscreen(40.0, 20.0, 1.5, 0)
    var f = o.begin()
    var all = f.bounds
    var w = white()
    f.rounded(r.rect_new(-2000000000.0, 0.0, 4000000000.0, 10.0), 4.0, w)
    f.shadow(r.rect_new(-3000000000.0, -3000000000.0, 6000000000.0, 6000000000.0), r.corners_all(4.0), 8.0, 0.0, w, r.covered_none())
    f.rect(r.rect_new(nan(), 0.0, 10.0, 10.0), w)
    [r.stroke_t; 1] line = [r.stroke_line(0.0, 10.0, 40.0, 10.0)]
    f.stroke(&line[0], 1, -4.0, w, all)
    f.stroke(&line[0], 1, nan(), w, all)
    var face = font_ui(14.0)
    var spans = f.selection_spans(face, 'abc', TEXT_DIRECTION_LTR, 5, 7)
    tk.check(spans.len() == 0, 'extreme input: selection entirely past the text has no spans')
    var cjk = f.selection_spans(face, '中文', TEXT_DIRECTION_LTR, 1, 9)
    tk.check(cjk.len() == 1, 'extreme input: selection snaps back to a char boundary')
    o.end()
    var px = pixels(&o)
    var width = o.target.width as int
    tk.check((px[width * 2 + 30] & 0xffffff) == 0xffffff, 'extreme input: the huge rounded rectangle is drawn')
}

type ink_t = struct {
    u32 ink
    f32 advance
}

// Draws `c` with `fset` at 30 logical pixels and returns its total ink and advance.
fn ink_of(font_set_t fset, int kind, int custom, int step, bool italic, int c):ink_t {
    var o = offscreen_with(60.0, 40.0, 1.0, 0x000000, fset)
    var font = font_new(kind, 30.0)
    if kind == FONT_KIND_CUSTOM { font = font_custom(custom, 30.0) }
    font = font.with_weight(weight_of_step(step))
    font.italic = italic
    var f = o.begin()
    var advance = f.text(font, 5.0, 32.0, enc(c), white(), f.bounds) - 5.0
    o.end()
    return ink_t{ink: ink_sum(pixels(&o)), advance: advance}
}

// A font that cannot get heavier is widened: more ink, and the advance grows by the widening.
fn faux_bold_is_heavier_and_wider() {
    if !tk.is_apple() { return }
    var monaco = fonts(one(font_spec_path('/System/Library/Fonts/Monaco.ttf')), specs())
    var regular = ink_of(monaco, FONT_KIND_UI, 0, 0, false, 72)
    var heavy = ink_of(monaco, FONT_KIND_UI, 0, 3, false, 72)
    tk.check((heavy.ink as f32) > (regular.ink as f32) * 1.15, 'faux bold is heavier')
    var widened = heavy.advance - regular.advance
    tk.check(absf(widened - 30.0 * text_bold_ratio()) < 0.001, 'faux bold is wider by the widening')
}

// Every weight step is its own weight: ink grows from thin to black on a font with a weight
// axis, and on one without, where widened strokes stand in.
fn ink_grows_with_each_weight() {
    if !tk.is_apple() { return }
    [string; 2] paths = ['/System/Library/Fonts/SFNS.ttf', '/System/Library/Fonts/Monaco.ttf']
    var k = 0
    for k < 2 {
        var fset = fonts(one(font_spec_path(paths[k])), specs())
        var regular = ink_of(fset, FONT_KIND_UI, 0, 0, false, 72).ink
        var medium = ink_of(fset, FONT_KIND_UI, 0, 1, false, 72).ink
        var bold = ink_of(fset, FONT_KIND_UI, 0, 3, false, 72).ink
        var heaviest = ink_of(fset, FONT_KIND_UI, 0, 5, false, 72).ink
        tk.check(regular < medium && medium < bold && bold < heaviest, tk.cat('ink grows with each weight: ', paths[k]))
        // Strokes are never thinned: a font without lighter weights stays as it is.
        tk.check(ink_of(fset, FONT_KIND_UI, 0, -3, false, 72).ink <= regular, tk.cat('ink: never thinned below regular: ', paths[k]))
        k += 1
    }
}

// The generated stand-ins for Inter, kept for as long as the test runs.
vec<vec<u8>> g_fonts = []
bool g_fonts_ready = false

fn generated(vec<u8> bytes):font_spec_t {
    if !g_fonts_ready {
        g_fonts = vec<vec<u8>>.alloc(&ac.heap, vec<u8>.alloc(&ac.heap, 0 as u8, 0), 0)
        g_fonts_ready = true
    }
    g_fonts.push(bytes)
    return font_spec_bytes(&bytes[0] as anyptr, bytes.len())
}

fn h_glyphs(int advance):vec<tk.test_font_glyph_t> {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    glyphs.push(tk.test_font_glyph(72, advance, 60, 0, advance - 60, 700))
    return glyphs
}

fn built_in_width(ptr<core.offscreen_t> o, u16 weight):f32 {
    return o.fonts().measure(font_ui(30.0).with_weight(weight), 'H')
}

// Fonts given as bytes take another weight from the others given so, and widen for the rest.
fn built_in_fonts_reach_other_weights() {
    var regular_face = generated(tk.test_font_font_styled_glyphs('CpuiInter', 'Regular', 400, false, h_glyphs(740)))
    var semibold_face = generated(tk.test_font_font_styled_glyphs('CpuiInter', 'SemiBold', 600, false, h_glyphs(780)))
    var ui = specs()
    ui.push(regular_face)
    ui.push(semibold_face)
    var o = offscreen_with(40.0, 40.0, 1.0, 0, fonts(ui, specs()))
    var regular = built_in_width(&o, font_weight_normal())
    // Semibold is the other font: its own advance, nothing added.
    var semibold = built_in_width(&o, font_weight_semibold())
    tk.check(semibold > regular, 'built-in fonts: semibold is the other font')
    // No font lies at medium: the regular one, a hundred units wider.
    var medium = built_in_width(&o, font_weight_medium()) - regular
    tk.check(absf(medium - 30.0 * text_bold_ratio() / 3.0) < 0.001, 'built-in fonts: medium widens the regular one')
    // Nothing is lighter than regular.
    tk.check(built_in_width(&o, font_weight_light()) == regular, 'built-in fonts: nothing is lighter than regular')
    // Weights are rounded to a hundred.
    tk.check(built_in_width(&o, 640 as u16) == semibold, 'built-in fonts: weights are rounded to a hundred')
}

fn cell_lean(font_set_t monaco, bool italic, int c):(f32, f32) {
    var o = offscreen_with(40.0, 40.0, 1.0, 0x000000, monaco)
    var f = o.begin()
    var font = font_mono(30.0).with_weight(weight_of_step(0))
    font.italic = italic
    f.cell_char(font, 5.0, 32.0, 30.0, 1, c, white(), f.bounds)
    o.end()
    var px = pixels(&o)
    var w = o.target.width as int
    return (mean_x(px, w, 6, 18), mean_x(px, w, 18, 30))
}

// Monospaced italics without an italic face slant the upright glyphs, fallback CJK included.
fn monospaced_italics_slant_without_an_italic_face() {
    if !tk.is_apple() { return }
    var monaco = fonts(specs(), one(font_spec_path('/System/Library/Fonts/Monaco.ttf')))
    var upright = cell_lean(monaco, false, 124)
    tk.check(absf(upright[0] - upright[1]) < 0.5, 'monospaced italics: upright is vertical')
    var italic = cell_lean(monaco, true, 124)
    tk.check(italic[0] > italic[1] + 1.0, 'monospaced italics: italic slants right')
    var cjk_upright = cell_lean(monaco, false, 0x4e2d)
    var cjk = cell_lean(monaco, true, 0x4e2d)
    tk.check(cjk[0] - cjk[1] > cjk_upright[0] - cjk_upright[1] + 1.0, 'monospaced italics: Chinese slants right too')
}

fn weight_ink(font_spec_t spec, u16 weight, int c):ink_t {
    var fset = fonts(specs(), one(spec))
    fset.weights = font_weights_uniform(weight)
    var o = offscreen(60.0, 40.0, 1.0, 0)
    o.set_fonts(fset)
    var f = o.begin()
    var advance = f.text(font_mono(30.0), 5.0, 32.0, enc(c), white(), f.bounds)
    o.end()
    return ink_t{ink: ink_sum(pixels(&o)), advance: advance}
}

// The weight applies to fonts with an axis, without one and with system outlines, keeping
// advances; an axis or named instances also make text lighter.
fn font_weight_changes_the_ink_of_every_kind_of_font() {
    if !tk.is_apple() { return }
    var sf = font_spec_path('/System/Library/Fonts/SFNSMono.ttf')
    var monaco = font_spec_path('/System/Library/Fonts/Monaco.ttf')
    // Chinese falls on PingFang, outlined by the system, which takes named instances.
    [font_spec_t; 3] cases = [sf, monaco, sf]
    [int; 3] chars = [72, 72, 0x4e2d]
    [bool; 3] thinner = [true, false, true]
    var k = 0
    for k < 3 {
        var c = chars[k]
        var regular = weight_ink(cases[k], 400 as u16, c)
        var bold = weight_ink(cases[k], 700 as u16, c)
        var light = weight_ink(cases[k], 300 as u16, c)
        var name = tk.cat(tk.cat(tk.itoa(k), ' '), enc(c))
        tk.check((bold.ink as f32) > (regular.ink as f32) * 1.15, tk.cat('font weight: bold is heavier, ', name))
        tk.check(bold.advance == regular.advance && light.advance == regular.advance, tk.cat('font weight: advances are kept, ', name))
        if thinner[k] {
            tk.check((light.ink as f32) < (regular.ink as f32) * 0.95, tk.cat('font weight: light is thinner, ', name))
        } else {
            tk.check(light.ink == regular.ink, tk.cat('font weight: no lighter face, ', name))
        }
        k += 1
    }
}

fn kind_ink(u16 ui, u16 mono, u16 terminal, int kind, int c):u32 {
    var fset = fonts(specs(), one(font_spec_path('/System/Library/Fonts/SFNSMono.ttf')))
    fset.weights = font_weights_t{ui: ui, mono: mono}
    var index = fset.add(font_stack_monospaced().with_weight(terminal))
    tk.check(index == 0, 'each kind: the stack is the first custom kind')
    return ink_of(fset, kind, 0, 0, false, c).ink
}

fn bolder(u32 bold, u32 regular):bool {
    return (bold as f32) > (regular as f32) * 1.15
}

// The weights of interface text, monospaced text and a stack are independent, fallback CJK
// included; at equal weights the stack draws as monospaced text.
fn each_kind_of_text_keeps_its_own_weight() {
    if !tk.is_apple() { return }
    var terminal_kind = FONT_KIND_CUSTOM
    [int; 2] chars = [72, 0x4e2d]
    u16 n = 400
    u16 b = 700
    var k = 0
    for k < 2 {
        var c = chars[k]
        var name = enc(c)
        var mono = kind_ink(n, n, n, FONT_KIND_MONO, c)
        var ui = kind_ink(n, n, n, FONT_KIND_UI, c)
        var terminal = kind_ink(n, n, n, terminal_kind, c)
        tk.check(terminal == mono, tk.cat('each kind: the stack draws as monospaced text, ', name))
        // Only the terminal is heavier.
        tk.check(bolder(kind_ink(n, n, b, terminal_kind, c), terminal), tk.cat('each kind: the terminal is heavier, ', name))
        tk.check(kind_ink(n, n, b, FONT_KIND_MONO, c) == mono, tk.cat('each kind: mono keeps its weight (terminal), ', name))
        // Only monospaced text is heavier.
        tk.check(bolder(kind_ink(n, b, n, FONT_KIND_MONO, c), mono), tk.cat('each kind: mono is heavier, ', name))
        tk.check(kind_ink(n, b, n, FONT_KIND_UI, c) == ui, tk.cat('each kind: ui keeps its weight (mono), ', name))
        tk.check(kind_ink(n, b, n, terminal_kind, c) == terminal, tk.cat('each kind: the terminal keeps its weight (mono), ', name))
        // Only interface text is heavier.
        tk.check(bolder(kind_ink(b, n, n, FONT_KIND_UI, c), ui), tk.cat('each kind: ui is heavier, ', name))
        tk.check(kind_ink(b, n, n, FONT_KIND_MONO, c) == mono, tk.cat('each kind: mono keeps its weight (ui), ', name))
        tk.check(kind_ink(b, n, n, terminal_kind, c) == terminal, tk.cat('each kind: the terminal keeps its weight (ui), ', name))
        k += 1
    }
}

fn hello_ink(ptr<core.offscreen_t> o):u32 {
    var f = o.begin()
    f.text(font_ui(20.0), 4.0, 28.0, 'Hello', white(), f.bounds)
    o.end()
    return ink_sum(pixels(o))
}

// Replacing fonts takes effect at once and for every renderer sharing them.
fn set_fonts_changes_shared_renderers_too() {
    var first = offscreen(80.0, 40.0, 1.0, 0)
    var second = offscreen(80.0, 40.0, 1.0, 0)
    second.set_font_system(first.fonts())
    var regular = second.fonts().measure(font_ui(20.0), 'Hello')
    var heavy_set = font_set_default()
    heavy_set.weights = font_weights_uniform(font_weight_black())
    first.set_fonts(heavy_set)
    var heavy = second.fonts().measure(font_ui(20.0), 'Hello')
    // Heavier glyphs are never narrower; widened ones are wider.
    tk.check(heavy >= regular, 'shared fonts: heavier text is not narrower')
    var heavier = hello_ink(&second)
    first.set_fonts(font_set_default())
    tk.check(heavier > hello_ink(&second), 'shared fonts: the default weight has less ink')
}

fn is_char_boundary(string text, int at):bool {
    if at == 0 || at >= text.len() { return true }
    return ((text[at] as int) & 0xc0) != 0x80
}

// Clusters follow the script: a letter with its marks, a conjunct and a kinzi with its consonant
// are one each, cover the text without gaps, and lie left to right.
fn clusters_keep_what_a_script_joins() {
    if !tk.is_apple() { return }
    var o = offscreen(10.0, 10.0, 1.0, 0xffffff)
    var font = font_mono(20.0)
    [string; 4] wholes = ['ที่', 'क्ष', 'င်္က', 'ខ្ម']
    var k = 0
    for k < 4 {
        var whole = wholes[k]
        var found = o.fonts().clusters(font, whole, text_direction_of(whole))
        tk.check(found.len() == 1, tk.cat(tk.cat(whole, ': one cluster, got '), tk.itoa(found.len())))
        if found.len() > 0 {
            tk.check(found[0].start == 0 && found[0].end == whole.len(), tk.cat(whole, ': the cluster is the whole text'))
            tk.check(found[0].width > 0.0, tk.cat(whole, ': the cluster has a width'))
        }
        k += 1
    }
    var line = 'ab ที่นี่ हिन्दी'
    var found = o.fonts().clusters(font, line, text_direction_of(line))
    var i = 1
    for i < found.len() {
        tk.check(found[i].x >= found[i - 1].x, tk.cat('clusters lie left to right at ', tk.itoa(i)))
        i += 1
    }
    var end = 0
    i = 0
    for i < found.len() {
        tk.check(found[i].start == end, tk.cat('clusters leave no gaps at ', tk.itoa(i)))
        tk.check(is_char_boundary(line, found[i].end), tk.cat('clusters end on a char boundary at ', tk.itoa(i)))
        end = found[i].end
        i += 1
    }
    tk.check(end == line.len(), 'clusters cover the line')
    // The same from the fonts alone, before any renderer exists.
    var alone = *o.fonts()
    var count = alone.clusters(font, line, TEXT_DIRECTION_LTR).len()
    tk.check(count == found.len(), 'clusters: the same from the fonts alone')
}

// A shaped cluster is drawn inside its cells, centered when narrower.
fn cell_text_stays_in_its_cells() {
    var o = offscreen(120.0, 40.0, 1.0, 0xffffff)
    var font = font_mono(20.0)
    var cell = o.fonts().metrics(font).cell
    var f = o.begin()
    f.cell_text(font, 40.0, 28.0, cell, 3, 'i', black(), f.bounds)
    o.end()
    var px = pixels(&o)
    var w = o.target.width as int
    var h = o.target.height as int
    var left = -1
    var right = -1
    var x = 0
    for x < w {
        var y = 0
        for y < h {
            if (px[y * w + x] & 0xff) < 0x80 {
                if left < 0 { left = x }
                right = x
                break
            }
            y += 1
        }
        x += 1
    }
    tk.check(left >= 0, 'cell text: ink')
    var middle = 40.0 + 1.5 * cell
    tk.check((left as f32) >= 40.0 + cell && (right as f32) < 40.0 + 2.0 * cell, tk.cat(tk.cat(tk.cat('cell text stays in its cell: ', tk.itoa(left)), ' '), tk.itoa(right)))
    tk.check(absf(((left + right) as f32) / 2.0 - middle) < 2.0, 'cell text is centered in its cells')
}

fn rect_eq(r.irect_t a, r.irect_t b):bool {
    return a.x0 == b.x0 && a.y0 == b.y0 && a.x1 == b.x1 && a.y1 == b.y1
}

fn strip(i32 y, i32 h):r.region_t {
    var reg = r.region_empty()
    reg.add(r.irect_new(0, y, 200, h))
    return reg
}

fn change_of(r.region_t damage, r.irect_t rect, i32 dx, i32 dy):r.renderer_change_t {
    return r.renderer_change_t{valid: true, damage: damage, has_moved: true, moved: r.renderer_move_t{rect: rect, dx: dx, dy: dy}}
}

fn move_of(r.irect_t rect, i32 dx, i32 dy):r.renderer_move_t {
    return r.renderer_move_t{rect: rect, dx: dx, dy: dy}
}

fn moves_missed_by_a_buffer_add_up_to_one() {
    var all = r.irect_new(0, 0, 200, 400)
    var list = r.irect_new(0, 40, 200, 360)
    [r.renderer_change_t; 4] history = [r.renderer_change_t{}, r.renderer_change_t{}, r.renderer_change_t{}, r.renderer_change_t{}]
    history[0] = change_of(strip(385, 15), list, 0, -15)
    history[1] = change_of(strip(380, 20), list, 0, -20)

    // Three frames old: one move by 45 rows, and the 45 rows they brought into view.
    var plan = r.renderer_plan(strip(390, 10), true, move_of(list, 0, -10), true, 3, false, all, &history[0], 4)
    tk.check(plan.valid && plan.has_move && rect_eq(plan.moved.rect, list) && plan.moved.dx == 0 && plan.moved.dy == -45, 'moves: three frames add up to one')
    var bottom = r.irect_new(0, 355, 200, 45)
    var inside = true
    var q = 0
    for q < plan.region.count {
        var area = plan.region.rect_at(q)
        if !rect_eq(area.intersect(bottom), area) { inside = false }
        q += 1
    }
    tk.check(inside && plan.region.area() == 200 * 45, 'moves: the rows brought into view are redrawn')

    // A frame that moves nothing still moves an older buffer.
    var thumb = r.region_empty()
    thumb.add(r.irect_new(190, 80, 8, 40))
    var still = r.renderer_plan(thumb, false, r.renderer_move_t{}, true, 2, false, all, &history[0], 4)
    tk.check(still.valid && still.has_move && rect_eq(still.moved.rect, list) && still.moved.dx == 0 && still.moved.dy == -15, 'moves: an older buffer still moves')
    tk.check(still.region.area() == 200 * 15 + 8 * 40, 'moves: the older buffer redraws what came into view')

    // Moving back cancels out: nothing moves, and only the strip in view is redrawn.
    var back = r.renderer_plan(strip(40, 15), true, move_of(list, 0, 15), true, 2, false, all, &history[0], 4)
    tk.check(back.valid && !back.has_move, 'moves: moving back cancels out')
    tk.check(back.region.count == 1 && rect_eq(back.region.rect_at(0), r.irect_new(0, 40, 200, 15)), 'moves: only the strip in view is redrawn')

    // Another rectangle moving redraws both instead.
    var inner = r.irect_new(10, 100, 180, 120)
    var other = r.renderer_plan(strip(390, 10), true, move_of(inner, 0, -10), true, 2, false, all, &history[0], 4)
    tk.check(other.valid && !other.has_move, 'moves: another rectangle does not move')
    tk.check(other.region.area() >= 200 * 360, 'moves: another rectangle redraws both')
}

fn neutral(u32 p):bool {
    return ((p >> 16) & 0xff) == (p & 0xff) && ((p >> 8) & 0xff) == (p & 0xff)
}

fn all_neutral(vec<u32> px):bool {
    var i = 0
    for i < px.len() {
        if !neutral(px[i]) { return false }
        i += 1
    }
    return true
}

fn hello_with(text_antialias_t antialias, desktop_text_settings_t desktop):vec<u32> {
    var o = offscreen(60.0, 30.0, 1.0, 0xffffff)
    o.set_text_antialias(antialias)
    o.fonts().set_desktop_settings(desktop)
    var f = o.begin()
    f.text(font_ui(16.0), 4.0, 22.0, 'Hello', black(), f.bounds)
    o.end()
    return pixels(&o)
}

fn hello(text_antialias_t antialias):vec<u32> {
    return hello_with(antialias, desktop_text_settings_default())
}

fn subpixel_text_colors_edges_in_the_stripe_order_except_on_transparent_images() {
    tk.check(all_neutral(hello(text_antialias_grayscale())), 'subpixel: grayscale text is neutral')
    // Following the system, text takes the desktop's subpixel antialiasing.
    var desktop = desktop_text_settings_t{antialias_kind: 2, antialias_order: SUBPIXEL_RGB, has_hinting: false}
    tk.check(!all_neutral(hello_with(text_antialias_system(), desktop)), 'subpixel: the system antialiasing follows the desktop')
    var rgb = hello(text_antialias_subpixel(SUBPIXEL_RGB))
    tk.check(!all_neutral(rgb), 'subpixel: RGB colors the edges')
    // The same coverage, with red and blue stripes swapped.
    var swapped = vec<u32>.alloc(&ac.heap, 0 as u32, rgb.len())
    var i = 0
    for i < rgb.len() {
        var p = rgb[i]
        swapped[i] = (p & 0xff00ff00) | ((p >> 16) & 0xff) | ((p & 0xff) << 16)
        i += 1
    }
    tk.check(same(hello(text_antialias_subpixel(SUBPIXEL_BGR)), swapped), 'subpixel: BGR swaps the stripes')

    // Without a backdrop, coverage per channel would tint the edges.
    var o = offscreen(60.0, 30.0, 1.0, 0xffffff)
    o.set_text_antialias(text_antialias_subpixel(SUBPIXEL_RGB))
    var image = o.draw_transparent(60.0, 30.0, fn(ptr<r.frame_t> frame) {
        frame.text(font_ui(16.0), 4.0, 22.0, 'Hello', r.color_hex(0xffffff), frame.bounds)
    })
    var inked = false
    i = 0
    for i < image.pixels.len() {
        if (image.pixels[i] >> 24) > 0 { inked = true }
        i += 1
    }
    tk.check(inked, 'subpixel: the transparent image has ink')
    tk.check(all_neutral(image.pixels), 'subpixel: transparent images stay neutral')
}

// The scene of within_rounded_nests_clips_text_images_paths_and_matches_partial_redraws.
fn rounded_scene(ptr<r.frame_t> f) {
    var all = r.irect_t{x0: 0, y0: 0, x1: 2147483647, y1: 2147483647}
    var outer = r.rect_new(4.0, 4.0, 72.0, 52.0)
    var inner = r.rect_new(4.0, 4.0, 40.0, 32.0)
    var red = vec<u8>.alloc(&ac.heap, 0 as u8, 16)
    var i = 0
    for i < 4 {
        red[i * 4] = 255
        red[i * 4 + 3] = 255
        i += 1
    }
    var path = r.path_new()
    path.move_to(0.0, 0.0)
    path.line_to(80.0, 0.0)
    path.line_to(80.0, 60.0)
    path.line_to(0.0, 60.0)
    path.close()
    var bounds = f.bounds
    // Text behind the container tests settling pending glyphs before saving corners.
    f.text(font_ui(16.0), 2.0, 18.0, 'BG', r.color_hex(0x111111), bounds)
    f.within_rounded(outer, r.corners_all(14.0), 0, 0, all, fn(ptr<r.frame_t> frame) {
        frame.rect(outer, r.color_hex(0x2563eb))
        frame.within_rounded(inner, r.corners_all(8.0), 0, 0, all, fn(ptr<r.frame_t> nested) {
            nested.pixels_scaled(inner, 2, 2, &red[0] as anyptr, 16, bounds)
            nested.fill_path(path, r.FILL_RULE_NON_ZERO, r.color_hex(0x16a34a).alpha(0.5), bounds)
            nested.text(font_ui(20.0), 4.0, 20.0, 'WWWW', r.color_hex(0xffffff), bounds)
        })
    })
}

fn rounded_renderer(bool transparent):core.offscreen_t {
    var o = offscreen(80.0, 60.0, 2.0, 0xffffff).with_threads(4).transparent(transparent)
    if !transparent { o.set_text_antialias(text_antialias_subpixel(SUBPIXEL_RGB)) }
    return o
}

fn rounded_draw(ptr<core.offscreen_t> o) {
    var f = o.begin()
    rounded_scene(&f)
    o.end()
}

fn within_rounded_nests_clips_text_images_paths_and_matches_partial_redraws() {
    [bool; 2] modes = [false, true]
    var k = 0
    for k < 2 {
        var transparent = modes[k]
        var name = 'opaque'
        if transparent { name = 'transparent' }
        var full = rounded_renderer(transparent)
        rounded_draw(&full)
        var expected = pixels(&full)
        // Corner pixels outside the rounded arc keep the backdrop (no red/blue/white child leak).
        var corner_bg = expected[0]
        tk.check(expected[8 * 160 + 8] == corner_bg, tk.cat('within rounded: outer top-left corner clipped, ', name))
        tk.check(expected[111 * 160 + 151] == corner_bg, tk.cat('within rounded: outer bottom-right corner clipped, ', name))
        // Partial redraw cutting straight through a rounded corner matches the full frame.
        var partial = rounded_renderer(transparent)
        rounded_draw(&partial)
        partial.target.state.damage_next_frame(r.rect_new(8.0, 4.0, 30.0, 26.0))
        rounded_draw(&partial)
        tk.check(same(pixels(&partial), expected), tk.cat('within rounded: partial corner damage matches the full frame, ', name))
        k += 1
    }
}

fn tabular_glyphs():vec<tk.test_font_glyph_t> {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    // Proportional figures: 1 is narrower than 8; the tabular 1 is as wide as 8.
    glyphs.push(tk.test_font_glyph(49, 360, 120, 0, 260, 700))
    glyphs.push(tk.test_font_glyph(56, 600, 60, 0, 540, 700))
    glyphs.push(tk.test_font_glyph(0xe001, 600, 240, 0, 380, 700))
    return glyphs
}

fn tabular_figures_give_digits_one_width() {
    var inter = generated(tk.test_font_font_with_substitution('CpuiTabular', tabular_glyphs(), 'tnum', 49, 0xe001))
    var o = offscreen_with(40.0, 40.0, 1.0, 0, fonts(one(inter), specs()))
    var fs = o.fonts()
    var font = font_ui(20.0)
    tk.check(fs.measure(font, '1111') < fs.measure(font, '8888'), 'tabular: proportional figures differ')
    var tabular = font.with_tabular_nums()
    tk.check(fs.measure(tabular, '1111') == fs.measure(tabular, '8888'), 'tabular figures give digits one width')
    var caret = fs.caret_x(tabular, '18', TEXT_DIRECTION_LTR, 1)
    tk.check(caret * 2.0 == fs.measure(tabular, '18'), 'tabular: carets follow')
}

fn preload_worker(anyptr arg) {
    var out = arg as ptr<core.font_preload_t>
    *out = core.font_preload_new(font_set_default())
}

fn cell_paint(ptr<core.offscreen_t> o) {
    var font = font_mono(14.0)
    var f = o.begin()
    var cell = f.metrics(font).cell
    f.cell_ascii_run(font, 4.0, 22.0, cell, 'hello 123', white(), f.bounds)
    o.end()
}

fn preloaded_fonts_load_on_a_worker_thread() {
    var preload = core.font_preload_t{}
    var thread = r.parallel_thread_spawn(libc.to_cfn(preload_worker as anyptr), &preload as anyptr)
    tk.check(r.parallel_thread_join(thread), 'preload: the worker thread ends')
    tk.check(preload.ok, 'preload: system fonts')
    if !preload.ok { return }
    var o = core.offscreen_with_preload(80.0, 30.0, 1.0, r.color_hex(0), preload)
    var direct = offscreen(80.0, 30.0, 1.0, 0)
    var font = font_mono(14.0)
    tk.check(o.fonts().metrics(font).cell == direct.fonts().metrics(font).cell, 'preload: the same cell')
    tk.check(o.fonts().measure(font, 'hello') == direct.fonts().measure(font, 'hello'), 'preload: the same width')
    cell_paint(&o)
    cell_paint(&direct)
    tk.check(same(pixels(&o), pixels(&direct)), 'preloaded fonts draw as loaded ones')
}

fn main() {
    zooming_and_back_restores_the_scale_exactly()
    opacity_fades_everything_drawn_inside_it()
    a_blended_capture_matches_on_a_canvas_that_keeps_alpha()
    bold_is_heavier_and_not_narrower()
    faux_bold_thickens_every_letter()
    fonts_without_italics_are_slanted_to_the_right()
    cached_strokes_look_the_same_as_direct_ones()
    nothing_is_drawn_outside_within()
    system_outline_glyphs_sit_on_the_baseline()
    pingfang_draws_as_the_ui_font()
    cjk_glyphs_are_rasterized_once_across_subpixel_positions()
    base_rects_look_the_same_declared_or_not()
    declared_base_rects_are_painted_for_one_frame_only()
    scaled_pixels_take_the_nearest_source_pixel()
    scaled_pixels_stay_aligned_far_from_the_left_edge()
    hinting_sharpens_horizontal_stems_and_keeps_advances()
    text_contrast_adjusts_ink_weight_and_updates_cached_glyphs()
    emoji_are_rasterized_once_whatever_the_pen_position()
    nearby_sizes_measure_the_same_whatever_came_first()
    extreme_input_draws_nothing_wrong_and_never_panics()
    faux_bold_is_heavier_and_wider()
    ink_grows_with_each_weight()
    built_in_fonts_reach_other_weights()
    monospaced_italics_slant_without_an_italic_face()
    font_weight_changes_the_ink_of_every_kind_of_font()
    each_kind_of_text_keeps_its_own_weight()
    set_fonts_changes_shared_renderers_too()
    clusters_keep_what_a_script_joins()
    cell_text_stays_in_its_cells()
    moves_missed_by_a_buffer_add_up_to_one()
    subpixel_text_colors_edges_in_the_stripe_order_except_on_transparent_images()
    within_rounded_nests_clips_text_images_paths_and_matches_partial_redraws()
    tabular_figures_give_digits_one_width()
    preloaded_fonts_load_on_a_worker_thread()
    tk.report('u_renderer')
}
