import allocator as ac
import libc
import cpui.src.render as r
import cpui.src.testkit as tk

// Lines cut into blocks (render/line_blocks.x) are blended as their mask is: every width, any part of them, over one color
// and over many, at any opacity and with an alpha of their own.

int g_seed = 9

fn random(int below):int {
    g_seed = (g_seed * 1103515245 + 12345) % 2147483648
    return (g_seed / 65536) % below
}

const STRIDE = 640
const HEIGHT = 70

// A mask with blank columns now and then, as between letters; `full` leaves none.
fn make_mask(int mask, int cols, int width, int height, bool full) {
    libc.memset(mask as anyptr, 0, (cols * height) as u64)
    var x = 0
    for x < width {
        var letter = 1 + random(20)
        var gap = random(5)
        if full { gap = 0 }
        var y = 0
        for y < height {
            var k = 0
            for k < letter && x + k < width {
                var cover = random(400)
                if cover > 255 { cover = 255 }
                if !full && random(3) == 0 { cover = 0 }
                *((mask + y * cols + x + k) as anyptr as ptr<u8>) = cover as u8
                k += 1
            }
            y += 1
        }
        x += letter + gap
    }
}

fn main() {
    var mask = vec<u8>.alloc(&ac.heap, 0 as u8, (STRIDE + 16) * HEIGHT)
    var kept = vec<u8>.alloc(&ac.heap, 0 as u8, r.line_blocks_most(STRIDE, HEIGHT))
    var one = vec<u32>.alloc(&ac.heap, 0 as u32, STRIDE * HEIGHT)
    var other = vec<u32>.alloc(&ac.heap, 0 as u32, STRIDE * HEIGHT)
    var round = 0
    for round < 1500 {
        var width = 8 + random(600)
        var height = 1 + random(HEIGHT)
        var cols = ((width + 7) & -8) + 8
        var at = &mask[0] as anyptr as int
        make_mask(at, cols, width, height, random(8) == 0)
        r.line_blocks_cut(at, cols, width, height, &kept[0] as anyptr)
        // The part of it that is drawn.
        var x0 = 0
        var x1 = width
        var y0 = 0
        var y1 = height
        if round % 2 == 1 {
            x0 = random(width)
            x1 = x0 + 1 + random(width - x0)
            y0 = random(height)
            y1 = y0 + 1 + random(height - y0)
        }
        var flat = round % 3 == 0
        var keep = 0
        if round % 5 == 0 { keep = 1 }
        var color = (random(65536) as u32) | ((random(65536) as u32) << 16)
        if flat || random(2) == 0 { color = color | 0xff000000 }
        var under = (random(65536) as u32) | ((random(256) as u32) << 16) | 0xff000000
        var i = 0
        for i < STRIDE * HEIGHT {
            one[i] = under
            if !flat {
                one[i] = (random(65536) as u32) | ((random(65536) as u32) << 16)
                if keep == 0 { one[i] = one[i] | 0xff000000 }
            }
            other[i] = one[i]
            i += 1
        }
        var ink = r.line_ink_t{base: &one[0] as anyptr, stride: STRIDE, color: color, keep_alpha: keep, flat: flat, under: under}
        ink.draw(&kept[0] as anyptr, width, height, x0, y0, x1, y1)
        var y = y0
        for y < y1 {
            var x = x0
            for x < x1 {
                var cover = mask[y * cols + x] as u32
                var p = &other[y * STRIDE + x]
                if keep == 1 { *p = r.blend_pixel_alpha(*p, color, cover) } else { *p = r.blend_pixel(*p, color, cover) }
                x += 1
            }
            y += 1
        }
        i = 0
        var same = true
        for i < STRIDE * HEIGHT {
            if one[i] != other[i] { same = false }
            i += 1
        }
        tk.check(same, tk.cat('blocks blend as the mask does: round ', tk.itoa(round)))
        if !same { break }
        round += 1
    }
    tk.report('line_blocks')
}
