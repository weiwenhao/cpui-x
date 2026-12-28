import allocator as ac
import libc
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/draw/canvas/layer/tests.rs: captures, restores, card layers and
// checkerboards (render/layer.x).

fn canvas(ptr<vec<u32>> px, int w, int h):r.canvas_t {
    return r.canvas_new_len(&(*px)[0], (*px).len(), w, h, w)
}

fn absdiff(u32 a, u32 b):u32 {
    if a > b { return a - b }
    return b - a
}

fn all_equal(vec<u32> px, u32 value):bool {
    var i = 0
    for i < px.len() {
        if px[i] != value { return false }
        i += 1
    }
    return true
}

fn a_card_layer_fades_and_scales_as_a_whole() {
    // White at half opacity over black: every pixel is the same grey, none shows more black.
    var px = vec<u32>.alloc(&ac.heap, 0xff000000, 64)
    var area = r.irect_new(0, 0, 8, 8)
    var layer = vec<u32>.alloc(&ac.heap, 0xffffffff, 64)
    var buffers = r.layer_buffers_t{}
    canvas(&px, 8, 8).blend_layer(area, &layer[0], layer.len(), 0.5, 1.0, 0.0, &buffers)
    tk.check(all_equal(px, px[0]), 'card layer: one grey')
    tk.check(absdiff((px[0] >> 16) & 0xff, 128) <= 1, 'card layer: half white')

    // Halved about the center: white in the middle, the edges keep the black.
    px = vec<u32>.alloc(&ac.heap, 0xff000000, 64)
    buffers = r.layer_buffers_t{}
    canvas(&px, 8, 8).blend_layer(area, &layer[0], layer.len(), 1.0, 0.5, 0.0, &buffers)
    tk.check(px[0] == 0xff000000, 'card layer: the corner keeps black')
    tk.check(px[3 * 8 + 3] == 0xffffffff, 'card layer: white in the middle')
    tk.check(px[7 * 8 + 7] == 0xff000000, 'card layer: the far corner keeps black')

    // A copy reaching outside is cut to the canvas.
    px = vec<u32>.alloc(&ac.heap, 0xff000000, 4)
    var under = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var copied = canvas(&px, 2, 2).copy_into(r.irect_new(-5, -5, 20, 20), &under)
    tk.check(copied.x0 == 0 && copied.y0 == 0 && copied.x1 == 2 && copied.y1 == 2 && under.len() == 4, 'card layer: a copy is cut to the canvas')
}

fn clampf(f32 v, f32 lo, f32 hi):f32 {
    if v < lo { return lo }
    if v > hi { return hi }
    return v
}

fn channel(u32 p, u32 shift):u32 {
    return (p >> shift) & 0xff
}

// Blends pixel by pixel with bilinear samples, independently of canvas_t.blend_layer.
fn reference_layer(int w, int h, u32 under, vec<u32> layer, f32 opacity, f32 scale, f32 radius):vec<u32> {
    var cx = (w as f32) / 2.0
    var cy = (h as f32) / 2.0
    var hw = cx * scale
    var hh = cy * scale
    var rr = radius * scale
    var out = vec<u32>.alloc(&ac.heap, under, w * h)
    var y = 0
    for y < h {
        var py = (y as f32) + 0.5 - cy
        if py < 0.0 { py = -py }
        var sy = clampf(cy + ((y as f32) + 0.5 - cy) / scale - 0.5, 0.0, (h - 1) as f32)
        var y0 = libc.floorf(sy) as int
        var fy = ((sy - libc.floorf(sy)) * 256.0) as u32
        var y1 = y0 + 1
        if y1 > h - 1 { y1 = h - 1 }
        var x = 0
        for x < w {
            var px = (x as f32) + 0.5 - cx
            if px < 0.0 { px = -px }
            if px > hw + 1.0 || py > hh + 1.0 {
                x += 1
                continue
            }
            var qx = px - (hw - rr)
            var qy = py - (hh - rr)
            var ox = qx
            if ox < 0.0 { ox = 0.0 }
            var oy = qy
            if oy < 0.0 { oy = 0.0 }
            var m = qx
            if qy > m { m = qy }
            if m > 0.0 { m = 0.0 }
            var d = libc.hypotf(ox, oy) + m - rr
            var a = libc.roundf(opacity * clampf(0.5 - d, 0.0, 1.0) * 256.0) as u32
            var sx = clampf(cx + ((x as f32) + 0.5 - cx) / scale - 0.5, 0.0, (w - 1) as f32)
            var x0 = libc.floorf(sx) as int
            var fx = ((sx - libc.floorf(sx)) * 256.0) as u32
            var x1 = x0 + 1
            if x1 > w - 1 { x1 = w - 1 }
            u32 pixel = 0xff000000
            [u32; 3] shifts = [16, 8, 0]
            var k = 0
            for k < 3 {
                var shift = shifts[k]
                var top = channel(layer[y0 * w + x0], shift) * (256 - fx) + channel(layer[y0 * w + x1], shift) * fx
                var bottom = channel(layer[y1 * w + x0], shift) * (256 - fx) + channel(layer[y1 * w + x1], shift) * fx
                var s = (top * (256 - fy) + bottom * fy) >> 16
                var dd = channel(under, shift)
                pixel = pixel | (((dd * (256 - a) + s * a) >> 8) << shift)
                k += 1
            }
            out[y * w + x] = pixel
            x += 1
        }
        y += 1
    }
    return out
}

fn card_layers_match_the_pixel_by_pixel_result() {
    var w = 41
    var h = 29
    u32 under = 0xff203040
    var layer = vec<u32>.alloc(&ac.heap, 0 as u32, w * h)
    var i = 0
    for i < w * h {
        var v = i as u32
        layer[i] = 0xff000000 | (((v * 7) & 0xff) << 16) | (((v * 13) & 0xff) << 8) | 0x55
        i += 1
    }
    var area = r.irect_new(0, 0, w as i32, h as i32)
    [f32; 4] opacities = [0.0, 0.25, 0.6, 1.0]
    [f32; 4] scales = [0.5, 0.9, 0.97, 1.0]
    [f32; 4] radii = [0.0, 3.0, 8.0, 14.0]
    var buffers = r.layer_buffers_t{}
    var bad = 0
    var a = 0
    for a < 4 {
        var b = 0
        for b < 4 {
            var c = 0
            for c < 4 {
                var px = vec<u32>.alloc(&ac.heap, under, w * h)
                buffers = r.layer_buffers_t{}
                canvas(&px, w, h).blend_layer(area, &layer[0], layer.len(), opacities[a], scales[b], radii[c], &buffers)
                var expected = reference_layer(w, h, under, layer, opacities[a], scales[b], radii[c])
                // Scaling rounds twice, vertically then horizontally.
                u32 tolerance = 2
                if scales[b] == 1.0 { tolerance = 0 }
                var j = 0
                for j < px.len() {
                    if absdiff(channel(px[j], 16), channel(expected[j], 16)) > tolerance || absdiff(channel(px[j], 8), channel(expected[j], 8)) > tolerance || absdiff(channel(px[j], 0), channel(expected[j], 0)) > tolerance {
                        bad += 1
                    }
                    j += 1
                }
                c += 1
            }
            b += 1
        }
        a += 1
    }
    tk.check(bad == 0, tk.cat('card layers: pixels off the reference ', tk.itoa(bad)))
}

fn card_layers_write_only_the_damaged_region() {
    var w = 12
    var h = 10
    var area = r.irect_new(0, 0, w as i32, h as i32)
    var layer = vec<u32>.alloc(&ac.heap, 0xffffffff, w * h)
    var whole = vec<u32>.alloc(&ac.heap, 0xff000000, w * h)
    var buffers = r.layer_buffers_t{}
    canvas(&whole, w, h).blend_layer(area, &layer[0], layer.len(), 0.8, 0.9, 3.0, &buffers)

    var region = r.irect_new(3, 2, 5, 4)
    var part = vec<u32>.alloc(&ac.heap, 0xff000000, w * h)
    buffers = r.layer_buffers_t{}
    canvas(&part, w, h).limited(region).blend_layer(area, &layer[0], layer.len(), 0.8, 0.9, 3.0, &buffers)
    var ok = true
    var y = 0
    for y < h {
        var x = 0
        for x < w {
            var i = y * w + x
            var inside = x >= (region.x0 as int) && x < (region.x1 as int) && y >= (region.y0 as int) && y < (region.y1 as int)
            u32 want = 0xff000000
            if inside { want = whole[i] }
            if part[i] != want { ok = false }
            x += 1
        }
        y += 1
    }
    tk.check(ok, 'card layers: only the damaged region is written')
}

fn pasting_clips_to_the_canvas() {
    // Rows of a 3 × 2 copy at (-1, 1): only the first row's last two pixels land on 2 × 2.
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, 4)
    [u32; 6] copy = [1, 2, 3, 4, 5, 6]
    canvas(&px, 2, 2).paste(r.irect_new(-1, 1, 3, 2), &copy[0], 6)
    tk.check(px[0] == 0 && px[1] == 0 && px[2] == 2 && px[3] == 3, 'paste: clipped to the canvas')
    // Tinted pastes clip too, and an area wholly outside writes nothing.
    px = vec<u32>.alloc(&ac.heap, 0 as u32, 4)
    var c = canvas(&px, 2, 2)
    [u32; 4] black = [0xff000000, 0xff000000, 0xff000000, 0xff000000]
    c.paste_tinted(r.irect_new(1, -1, 2, 2), &black[0], 4, 0x80ffffff)
    [u32; 1] nine = [9]
    c.paste(r.irect_new(5, 5, 1, 1), &nine[0], 1)
    tk.check(px[0] == 0, 'paste tinted: outside the area')
    tk.check(px[1] != 0, 'paste tinted: inside')
    tk.check(px[2] == 0 && px[3] == 0, 'paste tinted: clipped rows')
}

fn alpha_is(vec<u32> px, u32 a, u32 b):bool {
    return (px[0] >> 24) == a && (px[1] >> 24) == b
}

fn tinting_a_capture_keeps_the_alpha() {
    // Half-transparent pixels tinted by an opaque color move toward opaque, as over a backdrop.
    var px = vec<u32>.alloc(&ac.heap, 0x40204060, 2)
    [u32; 2] half = [0x40204060, 0x40204060]
    var c = canvas(&px, 2, 1)
    c.alpha = true
    c.paste_tinted(r.irect_new(0, 0, 2, 1), &half[0], 2, 0x80ffffff)
    tk.check(alpha_is(px, 0x9f, 0x9f), 'tinted capture: toward opaque')
    // Opaque pixels stay opaque whatever the tint.
    [u32; 2] opaque = [0xff204060, 0xff204060]
    c = canvas(&px, 2, 1)
    c.alpha = true
    c.paste_tinted(r.irect_new(0, 0, 2, 1), &opaque[0], 2, 0x80ffffff)
    tk.check(alpha_is(px, 0xff, 0xff), 'tinted capture: opaque stays opaque')
}

fn row_is(vec<u32> px, int y, u32 p0, u32 p1, u32 p2, u32 p3, u32 p4, u32 p5):bool {
    var s = y * 6
    return px[s] == p0 && px[s + 1] == p1 && px[s + 2] == p2 && px[s + 3] == p3 && px[s + 4] == p4 && px[s + 5] == p5
}

fn checkers_alternate_cell_by_cell() {
    u32 a = 0xff111111
    u32 b = 0xff222222
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, 6 * 4)
    var c = canvas(&px, 6, 4)
    c.checker(r.irect_new(-1, 0, 7, 4), 2 as u64, a, b, r.irect_new(0, 0, 5, 4))
    // Cells start at x = -1, so column 0 is the second half of a first-color cell.
    tk.check(row_is(px, 0, a, b, b, a, a, 0), 'checkers: row 0')
    tk.check(row_is(px, 1, a, b, b, a, a, 0), 'checkers: row 1')
    tk.check(row_is(px, 2, b, a, a, b, b, 0), 'checkers: row 2')
    tk.check(row_is(px, 3, b, a, a, b, b, 0), 'checkers: row 3')
}

fn a_checker_cell_wider_than_any_canvas_fills_what_shows_of_it() {
    u32 first = 0xff111111
    var clip = r.irect_new(2, 1, 5, 4)
    [u64; 2] cells = [2147483648, 18446744073709551615]
    var k = 0
    for k < 2 {
        var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, 8 * 6)
        var area = r.irect_new(-9, -9, 24, 24)
        canvas(&pixels, 8, 6).checker(area, cells[k], first, 0xff222222, clip)
        var ok = true
        var i = 0
        for i < pixels.len() {
            var x = (i % 8) as i32
            var y = (i / 8) as i32
            var shown = x >= clip.x0 && x < clip.x1 && y >= clip.y0 && y < clip.y1
            u32 want = 0
            if shown { want = first }
            if pixels[i] != want { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat('wide checker cell: case ', tk.itoa(k)))
        k += 1
    }
}

fn main() {
    a_card_layer_fades_and_scales_as_a_whole()
    card_layers_match_the_pixel_by_pixel_result()
    card_layers_write_only_the_damaged_region()
    pasting_clips_to_the_canvas()
    tinting_a_capture_keeps_the_alpha()
    checkers_alternate_cell_by_cell()
    a_checker_cell_wider_than_any_canvas_fills_what_shows_of_it()
    tk.report('u_canvas_layer')
}
