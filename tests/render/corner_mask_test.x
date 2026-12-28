import allocator as ac
import cpui.src.render as r

// Rounded rectangles drawn from the corner masks against the coverage of every pixel worked out by itself.

int g_pass = 0
int g_fail = 0

// What canvas.rs works out for a pixel by itself, with the radius of the corner it is nearest to.
fn rounded_cov(r.irect_t area, [f32; 4] radii, int x, int y):u32 {
    var left = (x as f32) + 0.5 < ((area.x0 + area.x1) as f32) / 2.0
    var top = (y as f32) + 0.5 < ((area.y0 + area.y1) as f32) / 2.0
    var k = 3
    if left && top { k = 0 }
    if !left && top { k = 1 }
    if !left && !top { k = 2 }
    return r.rounded_coverage(area, radii[k], x as i32, y as i32)
}

// `cover_from` is 0, or what is covered starts so many pixels inside, with corners that fit those around it when `rounded`.
fn case_of(int w, int h, [f32; 4] radii, u32 color, r.irect_t clip, int cover_from, bool rounded):void {
    var width = 140
    var height = 130
    var pixels = vec<u32>.alloc(&ac.heap, 0xffe8edf3 as u32, width * height)
    var canvas = r.canvas_new(&pixels[0], width, height, width)
    var area = r.irect_new(7, 5, (7 + w) as i32, (5 + h) as i32)
    var cover = r.covered_none()
    if cover_from > 0 && w > cover_from * 2 + 2 && h > cover_from * 2 + 2 {
        var hole = r.irect_new((7 + cover_from) as i32, (5 + cover_from) as i32, (7 + w - cover_from * 2) as i32, (5 + h - cover_from * 2) as i32)
        [f32; 4] inner = [0.0, 0.0, 0.0, 0.0]
        var k = 0
        for k < 4 {
            if rounded && radii[k] > cover_from as f32 { inner[k] = radii[k] - (cover_from as f32) }
            k += 1
        }
        cover = r.covered_some(r.covered_new(hole, &inner[0]))
    }
    canvas.rounded_rect(area, &radii[0], color, clip, cover, r.tint_none())
    var limit = area.max_radius()
    var i = 0
    for i < 4 {
        if radii[i] > limit { radii[i] = limit }
        i += 1
    }
    var bad = 0
    var y = 0
    for y < height {
        var x = 0
        for x < width {
            var want = 0xffe8edf3 as u32
            var xi = x as i32
            var yi = y as i32
            var inside = xi >= area.x0 && xi < area.x1 && yi >= area.y0 && yi < area.y1 && xi >= clip.x0 && xi < clip.x1 && yi >= clip.y0 && yi < clip.y1
            if cover.has {
                var hidden = cover.value.span(yi)
                if xi >= hidden.a && xi < hidden.b { inside = false }
            }
            if inside { want = r.blend_pixel(want, color, rounded_cov(area, radii, x, y)) }
            if pixels[y * width + x] != want {
                if bad == 0 { println('at', x, y, 'got', pixels[y * width + x], 'want', want) }
                bad += 1
            }
            x += 1
        }
        y += 1
    }
    if bad == 0 {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL: rectangle', w, h, 'radii', radii[0], radii[1], radii[2], radii[3], 'color', color, ':', bad, 'pixels')
    }
    pixels.deinit()
}

fn main() {
    [int; 9] sizes = [1, 2, 5, 16, 17, 31, 64, 97, 120]
    [u32; 2] colors = [0xff3574f0, 0x803574f0]
    var all = r.irect_new(0, 0, 140, 130)
    var part = r.irect_new(9, 8, 40, 33)
    var a = 0
    for a < 9 {
        var b = 0
        for b < 9 {
            var c = 0
            for c < 2 {
                [f32; 4] same = [12.0, 12.0, 12.0, 12.0]
                case_of(sizes[a], sizes[b], same, colors[c], all, 0, false)
                [f32; 4] pill = [99.0, 99.0, 99.0, 99.0]
                case_of(sizes[a], sizes[b], pill, colors[c], all, 0, false)
                [f32; 4] mixed = [3.5, 0.0, 17.25, 6.0]
                case_of(sizes[a], sizes[b], mixed, colors[c], part, 0, false)
                [f32; 4] small = [6.75, 2.0, 0.75, 5.0]
                case_of(sizes[a], sizes[b], small, colors[c], all, 5, false)
                case_of(sizes[a], sizes[b], same, colors[c], all, 1, true)
                case_of(sizes[a], sizes[b], same, colors[c], part, 3, true)
                case_of(sizes[a], sizes[b], pill, colors[c], all, 2, true)
                c += 1
            }
            b += 1
        }
        a += 1
    }
    // More radii than the table holds.
    var k = 0
    for k < 200 {
        var q = 1.0 + (k as f32) * 0.25
        [f32; 4] many = [q, q + 0.125, q, q + 3.0]
        case_of(120, 97, many, 0xff3574f0, all, 0, false)
        k += 1
    }
    println('corner_mask tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
