import allocator as ac
import cpui.src.core
import cpui.src.font.{
    FONT_KIND_UI, font_mono, font_set_default, font_set_t, font_spec_bytes, font_spec_name, font_spec_t, font_t,
    text_metrics_on_pixel_grid, text_utf8_at,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/draw/frame/cells/tests.rs: drawing in cells (render/frame_cells.x),
// glyphs stay on their cells and ligatures need one font; and of glyphs/tests.rs
// a_ligature_asked_for_again_is_the_one_shaped. Renderer::offscreen_with is core's offscreen with
// a font set and a black background; one per scale is kept and cleared before each draw.
// CPUI-X ships no Inter: the arrow ligature comes from a generated font that draws `->` as one
// glyph, as Inter does.

// The generated fonts, kept for as long as the test runs.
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

fn g(int c, int advance, int x0, int y0, int x1, int y1):tk.test_font_glyph_t {
    return tk.test_font_glyph(c, advance, x0, y0, x1, y1)
}

bool g_wide_ready = false
font_spec_t g_wide = font_spec_t{}

// Monospaced test font where ASCII takes one cell (500 units) and ambiguous symbols take two.
fn wide_mono_font():font_spec_t {
    if !g_wide_ready {
        var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
        glyphs.push(g(48, 500, 100, 0, 400, 700))
        glyphs.push(g(91, 500, 150, 0, 350, 700))
        glyphs.push(g(95, 500, 0, -100, 500, 0))
        glyphs.push(g(97, 500, 50, 0, 450, 500))
        // A letter a little wider than a cell, as proportional fonts have.
        glyphs.push(g(109, 600, 20, 0, 580, 500))
        // The same shape enclosed, which is scaled down: a narrowed circle is an oval.
        glyphs.push(g(0x2460, 600, 20, 0, 580, 500))
        glyphs.push(g(0x2500, 500, 0, 300, 500, 400))
        // A dash as long as two cells, which a one-cell dash is scaled down from.
        glyphs.push(g(0x2014, 1000, 0, 300, 1000, 400))
        glyphs.push(g(0x4e2d, 1000, 100, 0, 900, 750))
        // Two-cell advance with narrow ink that spills past cell 0 unless shifted.
        glyphs.push(g(0xb1, 1000, 300, 100, 700, 600))
        glyphs.push(g(0x201c, 1000, 600, 400, 900, 700))
        // Two-cell advance with ink wider than one cell, resting on the baseline (y = 0).
        glyphs.push(g(87, 1000, 0, 0, 1000, 700))
        glyphs.push(g(0x2605, 1000, 100, 0, 900, 700))
        // Two-cell joining glyphs whose ink reaches the right edge of the advance.
        glyphs.push(g(0x250c, 1000, 450, 0, 1000, 400))
        glyphs.push(g(0x2501, 1000, 0, 300, 1000, 400))
        glyphs.push(g(0x2588, 1000, 0, 0, 1000, 700))
        glyphs.push(g(0xe0b0, 1000, 0, 0, 1000, 700))
        // Wide symbol with negative left bearing (ink width 800 <= 2 cells, spills left).
        glyphs.push(g(0x25c6, 800, -100, 0, 700, 700))
        // Overwide symbol exceeding two cells (1400 > 1000).
        glyphs.push(g(0x2756, 1400, 0, 0, 1400, 700))
        g_wide = generated(tk.test_font_font_with_glyphs('TestWideMono', glyphs))
        g_wide_ready = true
    }
    return g_wide
}

fn wide_fonts():font_set_t {
    var fset = font_set_default()
    fset.mono.push(wide_mono_font())
    return fset
}

// One 120 × 40 black canvas with the wide font per scale.
type canvas_t = struct {
    f32 scale
    core.offscreen_t o
}

vec<canvas_t> g_canvases = []
bool g_canvases_ready = false

fn canvas(f32 scale):ptr<core.offscreen_t> {
    if !g_canvases_ready {
        g_canvases = vec<canvas_t>.alloc(&ac.heap, canvas_t{}, 0)
        g_canvases_ready = true
    }
    var i = 0
    for i < g_canvases.len() {
        if g_canvases[i].scale == scale { return &g_canvases[i].o }
        i += 1
    }
    var o = core.offscreen_with_fonts(120.0, 40.0, scale, wide_fonts())
    o.target.state.set_background(r.color_hex(0))
    g_canvases.push(canvas_t{scale: scale, o: o})
    return &g_canvases[g_canvases.len() - 1].o
}

// Begins a frame on `o`, cleared to black, drawing with its fonts.
fn begin(ptr<core.offscreen_t> o):r.frame_t {
    o.target.state.invalidate()
    var frame = o.target.begin()
    frame.fonts = &o.font_system
    return frame
}

type image_t = struct {
    vec<u32> pixels
    int width
    int height
}

// Ends the frame on `o` and returns a copy of its pixels.
fn finish(ptr<core.offscreen_t> o):image_t {
    o.target.end(true)
    var w = o.target.width as int
    var h = o.target.height as int
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, w * h)
    var i = 0
    for i < w * h {
        pixels[i] = o.target.pixels[i]
        i += 1
    }
    return image_t{pixels: pixels, width: w, height: h}
}

fn white():r.color_t {
    return r.color_hex(0xffffff)
}

// `c` as UTF-8.
fn enc(int c):string {
    var cps = vec<int>.alloc(&ac.heap, 0, 0)
    cps.push(c)
    return tk.test_font_text(cps)
}

fn same_pixels(image_t a, image_t b):bool {
    if a.pixels.len() != b.pixels.len() { return false }
    var i = 0
    for i < a.pixels.len() {
        if a.pixels[i] != b.pixels[i] { return false }
        i += 1
    }
    return true
}

fn same_ints(vec<int> a, vec<int> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

// The physical x columns with ink in `image`.
fn columns_of(image_t image):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var x = 0
    for x < image.width {
        var y = 0
        for y < image.height {
            if (image.pixels[y * image.width + x] & (0xff as u32)) > (0 as u32) {
                out.push(x)
                break
            }
            y += 1
        }
        x += 1
    }
    return out
}

// The physical y rows with ink in `image`.
fn rows_of(image_t image):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var y = 0
    for y < image.height {
        var x = 0
        for x < image.width {
            if (image.pixels[y * image.width + x] & (0xff as u32)) > (0 as u32) {
                out.push(y)
                break
            }
            x += 1
        }
        y += 1
    }
    return out
}

fn last(vec<int> v):int {
    if v.len() == 0 { return -1 }
    return v[v.len() - 1]
}

fn first(vec<int> v):int {
    if v.len() == 0 { return -1 }
    return v[0]
}

fn absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn scale_name(f32 scale):string {
    return tk.cat('scale=', tk.itoa((scale * 100.0) as int))
}

fn style_name(int style):string {
    if style == 1 { return ' italic' }
    if style == 2 { return ' bold' }
    return ' regular'
}

fn style(int i):font_t {
    var font = font_mono(20.0)
    if i == 1 { return font.italic_text() }
    if i == 2 { return font.bold() }
    return font
}

// Renders `c` in the wide font with cell_char at (x, 30).
fn render_wide_cell(f32 scale, font_t font, f32 x, int cells, int c):image_t {
    var o = canvas(scale)
    var frame = begin(o)
    var cell = frame.metrics(font).cell
    frame.cell_char(font, x, 30.0, cell, cells, c, white(), frame.bounds_rect())
    return finish(o)
}

// Renders `text` in the wide font with Frame::text at (x, 30).
fn render_text(f32 scale, font_t font, f32 x, string text):image_t {
    var o = canvas(scale)
    var frame = begin(o)
    frame.text(font, x, 30.0, text, white(), frame.bounds_rect())
    return finish(o)
}

// Checks that `image` has ink strictly inside x0..x1 and centered there.
fn check_centered(image_t image, int x0, int x1, string label) {
    var cols = columns_of(image)
    if cols.len() == 0 {
        tk.check(false, tk.cat(label, ': no ink'))
        return
    }
    var left = first(cols)
    var right = last(cols)
    tk.check(left >= x0 && right < x1, tk.cat3(label, ': outside ', tk.cat3(tk.itoa(left), '..=', tk.itoa(right))))
    var middle = ((left + right) as f32) / 2.0
    var center = ((x0 + x1 - 1) as f32) / 2.0
    tk.check(absf(middle - center) <= 1.0, tk.cat3(label, ': off center ', tk.itoa(left + right)))
}

fn ligatures_need_one_font_for_the_whole_run() {
    var o = core.offscreen_new(60.0, 30.0, 1.0)
    o.target.state.set_background(r.color_hex(0))
    var frame = begin(&o)
    var all = frame.bounds_rect()
    // A fallback character, and letters without a ligature, draw per character.
    tk.check(!frame.cell_ligatures(font_mono(14.0), 2.0, 20.0, 8.0, '=中', white(), all), 'ligatures: a fallback character draws per character')
    tk.check(!frame.cell_ligatures(font_mono(14.0), 2.0, 20.0, 8.0, 'ab', white(), all), 'ligatures: letters without a ligature draw per character')
    o.target.end(true)
}

// A font with programming ligatures draws `=>` as one; only checked when one is installed.
fn ligature_runs_stay_on_their_cells() {
    var spec = font_spec_name('JetBrains Mono')
    if !spec.check()[0] { return }
    var fset = font_set_default()
    fset.mono.push(spec)
    var o = core.offscreen_with_fonts(120.0, 40.0, 1.0, fset)
    o.target.state.set_background(r.color_hex(0))
    var frame = begin(&o)
    var all = frame.bounds_rect()
    var font = font_mono(16.0)
    var cell = frame.metrics(font).cell
    // The second is found as the first was shaped.
    var drawn = frame.cell_ligatures(font, 10.0, 30.0, cell, '=>', white(), all) && frame.cell_ligatures(font, 10.0, 30.0, cell, '=>', white(), all)
    tk.check(cell * 2.0 + 10.0 < 120.0, 'ligature runs: two cells fit')
    var image = finish(&o)
    tk.check(drawn, 'ligature runs: drawn')
    var right = last(columns_of(image))
    if right < 0 { right = 0 }
    tk.check(right < 40, tk.cat('ligature runs: right edge ', tk.itoa(right)))
}

fn wide_glyph_whose_ink_fits_is_shifted_into_its_cell() {
    [int; 2] chars = [0x201c, 0xb1]
    [f32; 2] heights = [6.0, 10.0]
    var si = 1
    for si <= 2 {
        var scale = si as f32
        var x0 = (20.0 * scale) as int
        var x1 = (30.0 * scale) as int
        var st = 0
        for st < 3 {
            var font = style(st)
            var k = 0
            for k < 2 {
                var image = render_wide_cell(scale, font, 20.0, 1, chars[k])
                var label = tk.cat3('ink fits: ', scale_name(scale), tk.cat(style_name(st), enc(chars[k])))
                check_centered(image, x0, x1, label)
                var rows = rows_of(image)
                var height = last(rows) - first(rows) + 1
                tk.check((height as f32) >= heights[k] * scale - 1.0, tk.cat3(label, ': shrunk ', tk.itoa(height)))
                k += 1
            }
            st += 1
        }
        si += 1
    }
}

fn wide_letter_wider_than_cell_is_scaled_on_the_baseline() {
    var si = 1
    for si <= 2 {
        var scale = si as f32
        var x0 = (20.0 * scale) as int
        var x1 = (30.0 * scale) as int
        var st = 0
        for st < 3 {
            var font = style(st)
            var label = tk.cat3('wide letter: ', scale_name(scale), style_name(st))
            var reference = render_wide_cell(scale, font, 20.0, 1, 97)
            var scaled = render_wide_cell(scale, font, 20.0, 1, 87)
            check_centered(scaled, x0, x1, label)
            // Both glyphs sit on y = 0 in font units, so their lowest inked rows match on baseline.
            var ref_bottom = last(rows_of(reference))
            var scaled_bottom = last(rows_of(scaled))
            var d = ref_bottom - scaled_bottom
            tk.check(ref_bottom >= 0 && scaled_bottom >= 0 && d >= -1 && d <= 1, tk.cat3(label, ': baseline bottom ', tk.cat3(tk.itoa(scaled_bottom), ' vs ', tk.itoa(ref_bottom))))
            st += 1
        }
        si += 1
    }
}

fn a_letter_a_little_wider_than_its_cell_is_narrowed_but_an_enclosed_one_is_scaled() {
    var si = 1
    for si <= 2 {
        var scale = si as f32
        var x0 = (20.0 * scale) as int
        var x1 = (30.0 * scale) as int
        var st = 0
        for st < 3 {
            var font = style(st)
            var label = tk.cat3('narrowed: ', scale_name(scale), style_name(st))
            var reference = render_wide_cell(scale, font, 20.0, 1, 97)
            var narrowed = render_wide_cell(scale, font, 20.0, 1, 109)
            check_centered(narrowed, x0, x1, label)
            // Both letters are 500 units tall on the baseline: shrinking `m` would shorten it.
            tk.check(same_ints(rows_of(narrowed), rows_of(reference)), tk.cat(label, ': rows kept'))
            var enclosed = render_wide_cell(scale, font, 20.0, 1, 0x2460)
            tk.check(rows_of(enclosed).len() < rows_of(reference).len(), tk.cat(label, ': scaled, not narrowed'))
            st += 1
        }
        si += 1
    }
}

fn vertical_middle(image_t image):f32 {
    var rows = rows_of(image)
    return ((first(rows) + last(rows)) as f32) / 2.0
}

fn wide_symbol_wider_than_cell_is_scaled_around_its_center() {
    var si = 1
    for si <= 2 {
        var scale = si as f32
        var x0 = (20.0 * scale) as int
        var x1 = (30.0 * scale) as int
        var st = 0
        for st < 3 {
            var font = style(st)
            var label = tk.cat3('wide symbol: ', scale_name(scale), style_name(st))
            var unscaled = render_text(scale, font, 20.0, '★')
            var scaled = render_wide_cell(scale, font, 20.0, 1, 0x2605)
            check_centered(scaled, x0, x1, label)
            var unscaled_mid = vertical_middle(unscaled)
            var scaled_mid = vertical_middle(scaled)
            tk.check(absf(scaled_mid - unscaled_mid) <= 1.0, tk.cat3(label, ': vertical middle ', tk.cat3(tk.itoa((scaled_mid * 2.0) as int), '/2 vs ', tk.itoa((unscaled_mid * 2.0) as int))))
            st += 1
        }
        si += 1
    }
}

// The ink of column `x` of `image`, top to bottom.
fn column(image_t image, int x):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var y = 0
    for y < image.height {
        out.push(image.pixels[y * image.width + x] & (0xff as u32))
        y += 1
    }
    return out
}

// A repeated character looks the same in every cell, and with a cell of whole pixels a run of a
// line is as even as a drawn one: no column differs from the next and none is missing.
fn a_repeated_character_is_drawn_alike_in_every_cell() {
    var font = font_mono(20.0)
    // A dash wider than its cell, in cells of a fractional width, and a line as wide as its cell,
    // in cells of whole pixels.
    [int; 2] chars = [0x2014, 0x2500]
    [f32; 4] scales = [1.15, 1.35, 1.65, 3.5]
    var k = 0
    for k < 2 {
        var c = chars[k]
        var on_grid = k == 1
        var si = 0
        for si < 4 {
            var scale = scales[si]
            var o = canvas(scale)
            var frame = begin(o)
            var all = frame.bounds_rect()
            var metrics = frame.metrics(font)
            var cell = metrics.cell
            if on_grid { cell = text_metrics_on_pixel_grid(metrics, scale).cell }
            var col = 0
            for col < 6 {
                frame.cell_char(font, 4.0 + (col as f32) * cell, 30.0, cell, 1, c, white(), all)
                col += 1
            }
            var image = finish(o)
            var label = tk.cat3('repeated: ', scale_name(scale), enc(c))
            var cols = columns_of(image)
            if cols.len() < 5 {
                tk.check(false, tk.cat(label, ': too little ink'))
                si += 1
                continue
            }
            var from = 2
            var to = cols.len() - 2
            tk.check(cols[to - 1] - cols[from] + 1 == to - from, tk.cat(label, ': gap'))
            var firsts = column(image, cols[from])
            var i = from
            for i < to {
                var here = column(image, cols[i])
                // Cells a fraction apart put the ink at different phases, so only where it is
                // compares; on whole pixels every column is the same.
                var alike = here.len() == firsts.len()
                var y = 0
                for alike && y < here.len() {
                    if on_grid {
                        if here[y] != firsts[y] { alike = false }
                    } else {
                        if (here[y] > (0 as u32)) != (firsts[y] > (0 as u32)) { alike = false }
                    }
                    y += 1
                }
                tk.check(alike, tk.cat3(label, ': column ', tk.itoa(cols[i])))
                i += 1
            }
            si += 1
        }
        k += 1
    }
}

type fit_case_t = struct {
    int style
    int c
    int cells
    f32 offset
}

fn glyphs_that_fit_draw_same_pixels_as_plain_text() {
    var cases = vec<fit_case_t>.alloc(&ac.heap, fit_case_t{}, 0)
    cases.push(fit_case_t{style: 0, c: 48, cells: 1, offset: 0.0})
    cases.push(fit_case_t{style: 0, c: 91, cells: 1, offset: 0.0})
    cases.push(fit_case_t{style: 1, c: 91, cells: 1, offset: 0.0})
    cases.push(fit_case_t{style: 2, c: 91, cells: 1, offset: 0.0})
    cases.push(fit_case_t{style: 2, c: 95, cells: 1, offset: 0.0})
    cases.push(fit_case_t{style: 0, c: 0x4e2d, cells: 2, offset: 0.0})
    cases.push(fit_case_t{style: 1, c: 0x4e2d, cells: 2, offset: 0.0})
    cases.push(fit_case_t{style: 2, c: 0x4e2d, cells: 2, offset: 0.0})
    cases.push(fit_case_t{style: 0, c: 48, cells: 2, offset: 5.0})
    [f32; 2] xs = [20.0, 20.25]
    var si = 1
    for si <= 2 {
        var scale = si as f32
        var xi = 0
        for xi < 2 {
            var x = xs[xi]
            var i = 0
            for i < cases.len() {
                var cs = cases[i]
                var font = style(cs.style)
                var from_cell = render_wide_cell(scale, font, x, cs.cells, cs.c)
                var from_text = render_text(scale, font, x + cs.offset, enc(cs.c))
                var label = tk.cat3('fit: ', scale_name(scale), tk.cat3(' x=', tk.itoa((x * 100.0) as int), tk.cat3(style_name(cs.style), enc(cs.c), tk.cat(' cells=', tk.itoa(cs.cells)))))
                tk.check(same_pixels(from_cell, from_text), label)
                i += 1
            }
            xi += 1
        }
        si += 1
    }
}

fn wide_joining_glyphs_keep_full_size_and_reach_next_cell() {
    var font = font_mono(20.0)
    [int; 4] chars = [0x250c, 0x2501, 0x2588, 0xe0b0]
    var si = 1
    for si <= 2 {
        var scale = si as f32
        var next_cell = (30.0 * scale) as int
        var k = 0
        for k < 4 {
            var c = chars[k]
            var label = tk.cat3('joining: ', scale_name(scale), tk.cat(' ', tk.itoa(c)))
            var from_cell = render_wide_cell(scale, font, 20.0, 1, c)
            var from_text = render_text(scale, font, 20.0, enc(c))
            tk.check(same_pixels(from_cell, from_text), tk.cat(label, ': changed'))
            var right = last(columns_of(from_cell))
            tk.check(right >= next_cell, tk.cat3(label, ': right edge ', tk.itoa(right)))
            k += 1
        }
        si += 1
    }
}

fn joins_neighbors_covers_exact_ranges() {
    [int; 8] joins = [0x2500, 0x257f, 0x2580, 0x259f, 0xe0a0, 0xe0d7, 0x1fb00, 0x1fbff]
    var i = 0
    for i < 8 {
        tk.check(r.cell_joins_neighbors(joins[i]), tk.cat('joins: ', tk.itoa(joins[i])))
        i += 1
    }
    [int; 10] others = [0x24ff, 0x25a0, 0xe09f, 0xe0d8, 0x1faff, 0x1fc00, 0x2605, 0xb1, 0x201c, 97]
    i = 0
    for i < 10 {
        tk.check(!r.cell_joins_neighbors(others[i]), tk.cat('does not join: ', tk.itoa(others[i])))
        i += 1
    }
}

// Draws the run with cell_ascii_run, or character by character with cell_char.
fn paint_run(f32 scale, int st, f32 x, bool clipped, f32 opacity, bool run_fast):image_t {
    var run = 'z0a [W]中m'
    var font = style(st)
    var o = canvas(scale)
    var frame = begin(o)
    var clip = frame.bounds_rect()
    if clipped { clip = r.rect_new(15.0, 8.0, 55.0, 24.0) }
    var cell = frame.metrics(font).cell
    var outer = frame.opacity
    frame.opacity = outer * opacity
    if run_fast {
        frame.cell_ascii_run(font, x, 30.0, cell, run, white(), clip)
    } else {
        var column = 0
        var i = 0
        for i < run.len() {
            var cp = text_utf8_at(run, i)
            frame.cell_char(font, x + (column as f32) * cell, 30.0, cell, 1, cp[0], white(), clip)
            column += 1
            i = cp[1]
        }
    }
    frame.opacity = outer
    return finish(o)
}

fn ascii_runs_draw_the_same_pixels_as_cell_char() {
    [f32; 3] scales = [1.0, 1.5, 2.0]
    [f32; 2] xs = [10.0, 10.25]
    var si = 0
    for si < 3 {
        var st = 0
        for st < 3 {
            var xi = 0
            for xi < 2 {
                var ci = 0
                for ci < 2 {
                    var clipped = ci == 1
                    var opacity = 1.0 as f32
                    if clipped { opacity = 0.5 }
                    var from_run = paint_run(scales[si], st, xs[xi], clipped, opacity, true)
                    var from_chars = paint_run(scales[si], st, xs[xi], clipped, opacity, false)
                    var label = tk.cat3('ascii runs: ', scale_name(scales[si]), tk.cat3(style_name(st), ' x=', tk.cat3(tk.itoa((xs[xi] * 100.0) as int), ' clipped=', tk.itoa(ci))))
                    tk.check(same_pixels(from_run, from_chars), label)
                    ci += 1
                }
                xi += 1
            }
            st += 1
        }
        si += 1
    }
}

// Draws `c` in `span` at (10, 30), at scale 1.
fn draw_span(r.cell_span_t span, int c):image_t {
    var font = font_mono(20.0)
    var o = canvas(1.0)
    var frame = begin(o)
    var cell = frame.metrics(font).cell
    frame.cell_char_in(font, 10.0, 30.0, cell, span, c, white(), frame.bounds_rect())
    return finish(o)
}

fn spare_cells_expand_wide_glyphs_without_shifting_narrow_ones() {
    var one = r.cell_span_new(1)
    var borrow = r.cell_span_new(1).with_spare(1)
    tk.check(borrow.cells == 1 && borrow.spare == 1, 'spare: the span')

    // 1. Narrow glyphs ignore spare cells completely (zero horizontal shift).
    tk.check(same_pixels(draw_span(borrow, 97), draw_span(one, 97)), 'spare: a narrow glyph does not move')

    // 2. Wide glyphs fitting in cells + spare stay full size and anchored to the first cell.
    var star_one = columns_of(draw_span(one, 0x2605))
    var star_borrow = columns_of(draw_span(borrow, 0x2605))
    tk.check(star_borrow.len() > star_one.len(), 'spare: a wide glyph keeps its size')
    tk.check(first(star_borrow) >= 10 && last(star_borrow) < 30, tk.cat3('spare: the star within two cells ', tk.itoa(first(star_borrow)), tk.cat('..', tk.itoa(last(star_borrow)))))

    // A 1.2-cell glyph stays near the first cell rather than centering across two cells.
    var circle_borrow = columns_of(draw_span(borrow, 0x2460))
    tk.check(first(circle_borrow) >= 0 && first(circle_borrow) <= 12 && last(circle_borrow) < 24, tk.cat3('spare: the circle near its cell ', tk.itoa(first(circle_borrow)), tk.cat('..', tk.itoa(last(circle_borrow)))))

    // Negative left bearing clamps to cell 0's left edge without centering across two cells.
    var diamond = columns_of(draw_span(borrow, 0x25c6))
    tk.check(first(diamond) == 10, tk.cat('spare: the diamond starts at its cell ', tk.itoa(first(diamond))))
    tk.check(last(diamond) < 30, 'spare: the diamond within two cells')

    // 3. Overwide glyphs (> cells + spare) still scale down inside cells + spare without leaking.
    var overwide = columns_of(draw_span(borrow, 0x2756))
    tk.check(first(overwide) >= 10 && last(overwide) < 30, 'spare: an overwide glyph within two cells')
    tk.check(overwide.len() > columns_of(draw_span(one, 0x2756)).len(), 'spare: an overwide glyph uses the spare cell')
}

// glyphs/tests.rs: a ligature asked for again is the one shaped, and nothing to substitute is
// remembered too.
fn a_ligature_asked_for_again_is_the_one_shaped() {
    var chars = vec<int>.alloc(&ac.heap, 0, 0)
    chars.push(45)
    chars.push(62)
    chars.push(97)
    chars.push(98)
    var arrow_font = generated(tk.test_font_joined_font('CpuiArrow', chars, 45, 62))
    var fset = font_set_default()
    fset.ui.push(arrow_font)
    var o = core.offscreen_with_fonts(60.0, 30.0, 1.0, fset)
    var fonts = &o.font_system
    var arrow = fonts.ligatures(FONT_KIND_UI, 0, false, 14.0, '->')
    tk.check(arrow[0], 'ligature again: the font draws an arrow')
    var again = fonts.ligatures(FONT_KIND_UI, 0, false, 14.0, '->')
    tk.check(again[0] && arrow[1].glyphs.len() > 0 && again[1].glyphs.len() == arrow[1].glyphs.len(), 'ligature again: found again')
    var a = arrow[1]
    var b = again[1]
    if arrow[0] && again[0] && a.glyphs.len() > 0 && b.glyphs.len() > 0 {
        tk.check((&a.glyphs[0] as anyptr) == (&b.glyphs[0] as anyptr), 'ligature again: the one shaped')
    }
    // Nothing to substitute is remembered too, and other runs are not taken for it.
    tk.check(!fonts.ligatures(FONT_KIND_UI, 0, false, 14.0, 'ab')[0], 'ligature again: none for ab')
    tk.check(!fonts.ligatures(FONT_KIND_UI, 0, false, 14.0, 'ab')[0], 'ligature again: none for ab again')
    tk.check(fonts.ligatures(FONT_KIND_UI, 0, false, 14.0, '->')[0], 'ligature again: the arrow still')
}

fn main() {
    ligatures_need_one_font_for_the_whole_run()
    ligature_runs_stay_on_their_cells()
    wide_glyph_whose_ink_fits_is_shifted_into_its_cell()
    wide_letter_wider_than_cell_is_scaled_on_the_baseline()
    a_letter_a_little_wider_than_its_cell_is_narrowed_but_an_enclosed_one_is_scaled()
    wide_symbol_wider_than_cell_is_scaled_around_its_center()
    a_repeated_character_is_drawn_alike_in_every_cell()
    glyphs_that_fit_draw_same_pixels_as_plain_text()
    wide_joining_glyphs_keep_full_size_and_reach_next_cell()
    joins_neighbors_covers_exact_ranges()
    ascii_runs_draw_the_same_pixels_as_cell_char()
    spare_cells_expand_wide_glyphs_without_shifting_narrow_ones()
    a_ligature_asked_for_again_is_the_one_shaped()
    tk.report('u_frame_cells')
}
