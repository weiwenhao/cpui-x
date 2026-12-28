import allocator as ac
import libc
import cpui.src.render as r
import cpui.src.testkit as tk

// Images, gradients, rounded corners and scaling draw whole rows at once (render/pixel_rows.x). Each picture has to be
// the one that the code for single pixels gives, bit for bit.

u32 seed = 12345

fn random():u32 {
    seed = seed * 1664525 + 1013904223
    return (seed >> 7) ^ (seed << 11)
}

// Random colors, more often clear or opaque than by chance.
fn random_color():u32 {
    var c = random()
    var kind = (random() >> 9) & 3
    if kind == 0 { return c | 0xff000000 }
    if kind == 1 { return c & 0x00ffffff }
    return c
}

fn all():r.irect_t { return r.irect_t{x0: -100000, y0: -100000, x1: 100000, y1: 100000} }

fn drawn_on(int w, int h, bool alpha):vec<u32> {
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, w * h)
    var i = 0
    for i < w * h {
        px[i] = random_color()
        if !alpha { px[i] = px[i] | 0xff000000 }
        i += 1
    }
    return px
}

fn copy_of(vec<u32> px):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, px.len())
    var i = 0
    for i < px.len() {
        out[i] = px[i]
        i += 1
    }
    return out
}

fn canvas_of(ptr<vec<u32>> px, int w, int h, bool alpha):r.canvas_t {
    var c = r.canvas_new_len(&(*px)[0], (*px).len(), w, h, w)
    c.alpha = alpha
    return c
}

fn blend(u32 dst, u32 src, u32 cov, bool alpha):u32 {
    if alpha { return r.blend_pixel_alpha(dst, src, cov) }
    return r.blend_pixel(dst, src, cov)
}

fn differences(vec<u32> a, vec<u32> b):int {
    var n = 0
    var i = 0
    for i < a.len() {
        if a[i] != b[i] {
            if n == 0 { println('first difference at', i, a[i], b[i]) }
            n += 1
        }
        i += 1
    }
    return n
}

fn argb(u32 rgba):u32 { return (rgba & 0xff00ff00) | ((rgba & 0xff) << 16) | ((rgba >> 16) & 0xff) }

// Stretches of pixels that are all opaque or all clear, as pictures have them.
fn stretch(ptr<vec<u32>> px) {
    var i = 0
    for i < px.len() {
        var end = i + 1 + (random() % 90) as int
        var kind = (random() >> 9) % 3
        for i < end && i < px.len() {
            if kind == 0 { (*px)[i] = (*px)[i] | 0xff000000 }
            if kind == 1 { (*px)[i] = (*px)[i] & 0x00ffffff }
            i += 1
        }
    }
}

fn images(bool alpha) {
    var bad = 0
    var round = 0
    for round < 300 {
        var w = 1 + (random() % 300) as int
        var h = 1 + (random() % 9) as int
        var iw = 1 + (random() % 330) as int
        var ih = 1 + (random() % 9) as int
        // As large as the bitmap in half of the rounds.
        var aw = iw
        var ah = ih
        if (round & 1) == 1 {
            aw = 1 + (random() % 330) as int
            ah = 1 + (random() % 12) as int
        }
        var image = drawn_on(iw, ih, true)
        if (round & 2) == 2 { stretch(&image) }
        var opacity = 255 as u32
        if (round % 3) == 0 { opacity = random() & 255 }
        var at_x = (random() % 40) as int - 20
        var at_y = (random() % 6) as int - 3
        var expected = drawn_on(w, h, alpha)
        var px = copy_of(expected)
        var y = 0
        for y < h {
            var x = 0
            for x < w {
                var dx = x - at_x
                var dy = y - at_y
                if dx >= 0 && dy >= 0 && dx < aw && dy < ah {
                    var step = ((((iw as u64) << 32) + (aw as u64) - 1) / (aw as u64))
                    var column = (((dx as u64) * step) >> 32) as int
                    if column > iw - 1 { column = iw - 1 }
                    var color = argb(image[dy * ih / ah * iw + column])
                    expected[y * w + x] = blend(expected[y * w + x], color, opacity, alpha)
                }
                x += 1
            }
            y += 1
        }
        var c = canvas_of(&px, w, h, alpha)
        c.rgba_scaled(r.irect_new(at_x as i32, at_y as i32, aw as i32, ah as i32), iw, ih, &image[0] as anyptr, opacity, all())
        bad += differences(expected, px)
        round += 1
    }
    tk.check(bad == 0, 'images: the pixels of the code for one pixel')
}

fn random_radius(f32 most):f32 {
    if (random() & 7) == 0 { return 0.0 }
    return ((random() % 1000) as f32) / 1000.0 * most
}

fn radius_at(irect_like_t a, vec<f32> radii, int x, int y):f32 {
    var left = (x as f32) + 0.5 < ((a.x0 + a.x1) as f32) / 2.0
    var top = (y as f32) + 0.5 < ((a.y0 + a.y1) as f32) / 2.0
    var i = 0
    if top && !left { i = 1 }
    if !top && !left { i = 2 }
    if !top && left { i = 3 }
    var limit = ((a.x1 - a.x0) as f32) / 2.0
    var other = ((a.y1 - a.y0) as f32) / 2.0
    if other < limit { limit = other }
    if radii[i] > limit { return limit }
    return radii[i]
}

type irect_like_t = struct {
    int x0
    int y0
    int x1
    int y1
}

fn gradients(bool alpha, bool large) {
    var bad = 0
    var round = 0
    var rounds = 80
    if large { rounds = 4 }
    for round < rounds {
        var w = 1 + (random() % 400) as int
        var h = 1 + (random() % 60) as int
        if large {
            w = 700
            h = 300
        }
        var a = irect_like_t{x0: (random() % 30) as int - 10, y0: (random() % 20) as int - 8}
        a.x1 = a.x0 + 1 + (random() % (w as u32)) as int
        a.y1 = a.y0 + 1 + (random() % (h as u32)) as int
        var area = r.irect_t{x0: a.x0 as i32, y0: a.y0 as i32, x1: a.x1 as i32, y1: a.y1 as i32}
        var stops = vec<r.color_stop_t>.alloc(&ac.heap, r.color_stop_t{}, 0)
        var at = 0.0 as f32
        var k = 0
        for k < 2 + (round & 1) {
            var c = r.color_hex(random() & 0xffffff)
            if (round % 3) == 0 { c = c.alpha(((random() & 255) as f32) / 255.0) }
            stops.push(r.color_stop_new(c, at))
            at += 0.5
            k += 1
        }
        var ramp = r.gradient_ramp_t{}
        r.gradient_fill_ramp(&ramp, &stops[0], stops.len(), 1.0)
        var shape = r.gradient_linear((random() % 360) as f32)
        if (round & 3) == 0 { shape = r.gradient_radial() }
        var exact = r.rect_new(a.x0 as f32, a.y0 as f32, (a.x1 - a.x0) as f32, (a.y1 - a.y0) as f32)
        var shift_x = (random() % 9) as i32 - 4
        var shade = r.shade_new(&ramp, r.gradient_layout_new(shape, exact), shift_x, 3, area.x0, area.y0)
        var radii = vec<f32>.alloc(&ac.heap, 0.0 as f32, 4)
        k = 0
        for k < 4 {
            if (round & 7) != 1 { radii[k] = random_radius(40.0) }
            k += 1
        }
        if large && round == 1 { radii[2] = 130.0 }
        var expected = drawn_on(w, h, alpha)
        var px = copy_of(expected)
        var masked = copy_of(expected)
        var masked_expected = copy_of(expected)
        var aw = a.x1 - a.x0
        var mask = vec<u8>.alloc(&ac.heap, 0 as u8, aw * (a.y1 - a.y0))
        k = 0
        for k < mask.len() {
            var m = random()
            mask[k] = (m >> 3) as u8
            if (m & 7) == 0 { mask[k] = 0 }
            if (m & 7) == 1 { mask[k] = 255 }
            k += 1
        }
        var is_round = false
        k = 0
        for k < 4 {
            var limit = area.max_radius()
            if radii[k] > 0.5 && limit > 0.5 { is_round = true }
            k += 1
        }
        var y = 0
        for y < h {
            var x = 0
            for x < w {
                if x >= a.x0 && y >= a.y0 && x < a.x1 && y < a.y1 {
                    var cov = 255 as u32
                    if is_round { cov = r.rounded_coverage(area, radius_at(a, radii, x, y), x as i32, y as i32) }
                    var color = shade.at(x as i32, y as i32)
                    var p = y * w + x
                    expected[p] = blend(expected[p], color, cov, alpha)
                    masked_expected[p] = blend(masked_expected[p], color, mask[(y - a.y0) * aw + x - a.x0] as u32, alpha)
                }
                x += 1
            }
            y += 1
        }
        var c = canvas_of(&px, w, h, alpha)
        c.threads = 4
        c.shade_rect(area, &radii[0], shade, all())
        bad += differences(expected, px)
        var m = canvas_of(&masked, w, h, alpha)
        m.threads = 4
        m.shade_coverage(area, &mask[0] as anyptr, shade, all())
        bad += differences(masked_expected, masked)
        round += 1
    }
    tk.check(bad == 0, 'gradients: the pixels of the code for one pixel')
}

fn corners(bool alpha) {
    var bad = 0
    var round = 0
    for round < 80 {
        var w = 1 + (random() % 120) as int
        var h = 1 + (random() % 120) as int
        var a = irect_like_t{x0: (random() % 20) as int - 8, y0: (random() % 20) as int - 8}
        a.x1 = a.x0 + 1 + (random() % (w as u32)) as int
        a.y1 = a.y0 + 1 + (random() % (h as u32)) as int
        var area = r.irect_t{x0: a.x0 as i32, y0: a.y0 as i32, x1: a.x1 as i32, y1: a.y1 as i32}
        var radii = vec<f32>.alloc(&ac.heap, 0.0 as f32, 4)
        [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
        [r.irect_t; 4] tiles = [r.irect_t{}, r.irect_t{}, r.irect_t{}, r.irect_t{}]
        var k = 0
        for k < 4 {
            radii[k] = random_radius(30.0)
            k += 1
        }
        round += 1
        if !r.corner_tiles(area, &radii[0], &rs[0] as anyptr as ptr<f32>, &tiles[0] as anyptr as ptr<r.irect_t>) { continue }
        var color = random_color()
        var px = drawn_on(w, h, alpha)
        var before = drawn_on(w, h, alpha)
        var expected = copy_of(px)
        var restored = copy_of(px)
        var restored_expected = copy_of(px)
        var saved = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
        var c = canvas_of(&px, w, h, alpha)
        k = 0
        for k < 4 {
            var tile = c.visible(tiles[k], all())
            if tile.is_empty() { tile = r.irect_t{} }
            tiles[k] = tile
            var y = tile.y0
            for y < tile.y1 {
                var x = tile.x0
                for x < tile.x1 {
                    var p = (y as int) * w + x as int
                    var cov = r.rounded_coverage(area, rs[k], x, y)
                    if cov < 255 { expected[p] = blend(expected[p], color, 255 - cov, alpha) }
                    var backdrop = before[p]
                    saved.push(backdrop)
                    if cov == 0 {
                        restored_expected[p] = backdrop
                    } else if cov < 255 {
                        if alpha {
                            restored_expected[p] = r.mix_premul(backdrop, restored_expected[p], cov)
                        } else {
                            restored_expected[p] = r.mix_pixel(backdrop, restored_expected[p], cov)
                        }
                    }
                    x += 1
                }
                y += 1
            }
            k += 1
        }
        c.round_corners(area, &radii[0], color, all(), r.tint_none())
        bad += differences(expected, px)
        if saved.len() == 0 { continue }
        var again = canvas_of(&restored, w, h, alpha)
        again.restore_rounded_corners(area, &rs[0] as anyptr as ptr<f32>, &tiles[0] as anyptr as ptr<r.irect_t>, &saved[0])
        bad += differences(restored_expected, restored)
    }
    tk.check(bad == 0, 'corners: the pixels of the code for one pixel')
}

// scale.rs spans: what pixel `at` of `target` takes from `source` pixels.
fn weights(int source, int target, int at, ptr<vec<f32>> out):int {
    var step = (source as f64) / (target as f64)
    if source <= 1 {
        out.push(1.0)
        return 0
    }
    if source == target {
        out.push(1.0)
        return at
    }
    if step < 1.0 {
        var pos = ((at as f64) + 0.5) * step - 0.5
        if pos < 0.0 { pos = 0.0 }
        if pos > ((source - 1) as f64) { pos = (source - 1) as f64 }
        var first = libc.floor(pos) as int
        f32 frac = (pos - (first as f64)) as f32
        if frac == 0.0 || first + 1 >= source {
            out.push(1.0)
            return first
        }
        out.push(1.0 - frac)
        out.push(frac)
        return first
    }
    var left = (at as f64) * step
    var right = ((at + 1) as f64) * step
    var first = libc.floor(left) as int
    var last = libc.ceil(right) as int
    if last > source { last = source }
    var pixel = first
    for pixel < last {
        var from = left
        if (pixel as f64) > from { from = pixel as f64 }
        var to = right
        if ((pixel + 1) as f64) < to { to = (pixel + 1) as f64 }
        out.push(((to - from) / step) as f32)
        pixel += 1
    }
    return first
}

// scale.rs scale_rgba, one pixel at a time.
fn scaled(vec<u32> image, int stride, int x, int y, int w, int h, int out_w, int out_h):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var ty = 0
    for ty < out_h {
        var ws = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        var from_y = weights(h, out_h, ty, &ws)
        var tx = 0
        for tx < out_w {
            var cs = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
            var from_x = weights(w, out_w, tx, &cs)
            [f32; 4] sum = [0.0, 0.0, 0.0, 0.0]
            var j = 0
            for j < ws.len() {
                [f32; 4] row = [0.0, 0.0, 0.0, 0.0]
                var k = 0
                for k < cs.len() {
                    var px = image[(y + from_y + j) * stride + x + from_x + k]
                    f32 a = (px >> 24) as f32
                    f32 red = ((px & 255) as f32) * a
                    f32 green = (((px >> 8) & 255) as f32) * a
                    f32 blue = (((px >> 16) & 255) as f32) * a
                    row[0] = row[0] + red * cs[k]
                    row[1] = row[1] + green * cs[k]
                    row[2] = row[2] + blue * cs[k]
                    row[3] = row[3] + a * cs[k]
                    k += 1
                }
                var i = 0
                for i < 4 {
                    sum[i] = sum[i] + row[i] * ws[j]
                    i += 1
                }
                j += 1
            }
            var px = 0 as u32
            if sum[3] > 0.0 {
                px = (libc.roundf(sum[0] / sum[3]) as u32) | ((libc.roundf(sum[1] / sum[3]) as u32) << 8) | ((libc.roundf(sum[2] / sum[3]) as u32) << 16) | ((libc.roundf(sum[3]) as u32) << 24)
            }
            out.push(px)
            cs.deinit()
            tx += 1
        }
        ws.deinit()
        ty += 1
    }
    return out
}

fn as_colors(vec<u8> rgba):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, rgba.len() / 4)
    libc.memmove(&out[0] as anyptr, &rgba[0] as anyptr, rgba.len() as u64)
    return out
}

fn scaling() {
    var bad = 0
    var round = 0
    for round < 60 {
        var stride = 1 + (random() % 90) as int
        var rows = 1 + (random() % 90) as int
        var x = (random() % (stride as u32)) as int
        var y = (random() % (rows as u32)) as int
        var w = 1 + (random() % ((stride - x) as u32)) as int
        var h = 1 + (random() % ((rows - y) as u32)) as int
        var out_w = 1 + (random() % 70) as int
        var out_h = 1 + (random() % 70) as int
        if (round & 7) == 0 { out_w = w }
        if (round & 7) == 1 { out_h = h }
        var image = drawn_on(stride, rows, true)
        var made = r.scale_rgba(&image[0] as anyptr, stride as u32, x, y, w, h, out_w, out_h)
        bad += differences(scaled(image, stride, x, y, w, h, out_w, out_h), as_colors(made))
        round += 1
    }
    tk.check(bad == 0, 'scaling: the pixels of the code for one pixel')

    // Many at once, as a frame makes them, of more sizes than are kept.
    var images = vec<vec<u32>>.alloc(&ac.heap, vec<u32>.alloc(&ac.heap, 0 as u32, 0), 0)
    var made = vec<vec<u8>>.alloc(&ac.heap, vec<u8>.alloc(&ac.heap, 0 as u8, 0), 0)
    var i = 0
    for i < 40 {
        images.push(drawn_on(120 + i / 4, 80, true))
        made.push(r.scale_later(&images[i][0] as anyptr, (120 + i / 4) as u32, 0, 0, 120 + i / 4, 80, 60 + i, 33))
        i += 1
    }
    r.scale_finish()
    bad = 0
    i = 0
    for i < 40 {
        bad += differences(scaled(images[i], 120 + i / 4, 0, 0, 120 + i / 4, 80, 60 + i, 33), as_colors(made[i]))
        i += 1
    }
    tk.check(bad == 0, 'scaling: forty images in one go')
}

fn main() {
    images(false)
    images(true)
    gradients(false, false)
    gradients(true, false)
    gradients(false, true)
    corners(false)
    corners(true)
    scaling()
    tk.report('pixel_rows')
}
