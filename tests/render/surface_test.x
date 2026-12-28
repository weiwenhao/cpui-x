import allocator as ac
import libc
import cpui.src.render as r

// Random fills, drawings and scrolls on a surface_t against a plain buffer that takes every pixel.

int g_pass = 0
int g_fail = 0
u64 g_seed = 88172645463325252

fn random(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 7)
    g_seed = g_seed ^ (g_seed << 17)
    return ((g_seed >> 11) % (n as u64)) as int
}

fn color(int k):u32 {
    if k == 0 { return 0xffffffff }
    if k == 1 { return 0xfff6f8fa }
    return 0xff3574f0
}

fn at(ptr<u32> p, int i):ptr<u32> { return (p as anyptr as int + i * 4) as anyptr as ptr<u32> }

fn fill(ptr<u32> p, int width, r.irect_t a, u32 c):void {
    var y = a.y0 as int
    for y < a.y1 as int {
        var x = a.x0 as int
        for x < a.x1 as int {
            *at(p, y * width + x) = c
            x += 1
        }
        y += 1
    }
}

fn some_rect(int width, int height, int kind):r.irect_t {
    if kind == 0 { return r.irect_new(0, 0, width as i32, height as i32) }
    if kind == 1 {
        var y = random(height)
        return r.irect_new(0, y as i32, width as i32, (1 + random(height - y)) as i32)
    }
    var x = random(width)
    var y = random(height)
    return r.irect_new(x as i32, y as i32, (1 + random(width - x)) as i32, (1 + random(height - y)) as i32)
}

// The part of `area` inside `clip` in one color, but for its corners, where it lies over some of the pixels only.
fn round(ptr<r.surface_t> surface, ptr<u32> pixels, ptr<u32> want, int width, r.irect_t area, r.irect_t clip, u32 c):void {
    var v = area.intersect(clip)
    if v.x0 >= v.x1 || v.y0 >= v.y1 { return }
    var most = area.width() / 2
    if area.height() / 2 < most { most = area.height() / 2 }
    if most > 40 { most = 40 }
    [i32;4] radii = [0 as i32, 0 as i32, 0 as i32, 0 as i32]
    var k = 0
    for k < 4 {
        radii[k] = random(most + 1) as i32
        k += 1
    }
    surface.cover_round(v, area, &radii[0], c)
    var y = v.y0 as int
    for y < v.y1 as int {
        var x = v.x0 as int
        for x < v.x1 as int {
            var from_left = x - (area.x0 as int)
            var from_right = (area.x1 as int) - 1 - x
            var from_top = y - (area.y0 as int)
            var from_bottom = (area.y1 as int) - 1 - y
            var corner = from_left < radii[0] as int && from_top < radii[0] as int
            corner = corner || (from_right < radii[1] as int && from_top < radii[1] as int)
            corner = corner || (from_right < radii[2] as int && from_bottom < radii[2] as int)
            corner = corner || (from_left < radii[3] as int && from_bottom < radii[3] as int)
            if !corner || random(3) == 0 {
                var p = c
                if corner { p = (0xff000000 as u32) | (random(16777216) as u32) }
                *at(pixels, y * width + x) = p
                *at(want, y * width + x) = p
            }
            x += 1
        }
        y += 1
    }
}

fn run(int width, int height, int steps, bool turns):void {
    var surface = r.surface_new(width, height)
    var pixels = vec<u32>.alloc(surface, 0 as u32, width * height)
    var plain = vec<u32>.alloc(&ac.heap, 0 as u32, width * height)
    var want = &plain[0]
    var turned = 0
    var bad = 0
    var i = 0
    for i < steps {
        var what = random(10)
        if what < 3 {
            var a = some_rect(width, height, random(3))
            var c = color(random(3))
            surface.paint(&pixels[0], a, c)
            fill(want, width, a, c)
        } else if what == 3 {
            // layers over a background
            var n = random(14)
            var layers = vec<r.rect_color_t>.alloc(&ac.heap, r.rect_color_t{}, n + 1)
            var k = 0
            var area = some_rect(width, height, random(3))
            fill(want, width, area, color(0))
            for k < n {
                layers[k] = r.rect_color_t{area: some_rect(width, height, 1 + random(2)), color: color(random(3))}
                fill(want, width, layers[k].area.intersect(area), layers[k].color)
                k += 1
            }
            surface.paint_layers(&pixels[0], area, color(0), &layers[0], n, 0xff000000)
            layers.deinit()
        } else if what < 6 {
            // something drawn over the rows
            var a = some_rect(width, height, 2)
            surface.touch(a)
            var y = a.y0 as int
            for y < a.y1 as int {
                var x = a.x0 as int
                for x < a.x1 as int {
                    var v = (0xff000000 as u32) | (random(16777216) as u32)
                    pixels[y * width + x] = v
                    *at(want, y * width + x) = v
                    x += 1 + random(40)
                }
                y += 1
            }
        } else if what < 8 {
            // a rectangle over the rows, written whole
            var a = some_rect(width, height, 2)
            var c = color(random(3))
            var how = random(3)
            if how == 0 {
                surface.cover_flat(a, c)
            } else if how == 1 {
                surface.cover(a)
            } else {
                round(surface, &pixels[0], want, width, a, some_rect(width, height, 2), c)
            }
            if how < 2 {
                fill(&pixels[0], width, a, c)
                fill(want, width, a, c)
            }
            // where nothing is drawn the background is told
            var b = some_rect(width, height, 2)
            var under = 0 as u32
            if surface.flat(b, &under) {
                var y = b.y0 as int
                for y < b.y1 as int {
                    var x = b.x0 as int
                    for x < b.x1 as int {
                        if *at(want, y * width + x) != under { bad += 1 }
                        x += 1
                    }
                    y += 1
                }
                if bad > 0 { println('not flat at step', i) }
            }
        } else {
            // a scroll, and what it leaves behind drawn again
            var area = r.irect_new(0, 0, width as i32, height as i32)
            if random(3) > 0 {
                area.y0 = random(height / 4) as i32
                area.y1 = (height - random(height / 4)) as i32
                area.x0 = random(width / 6) as i32
                area.x1 = (width - random(width / 6)) as i32
            }
            var by = 1 + random(90)
            if random(6) == 0 { by = 1 + random(area.height() - 1) }
            if by >= area.height() { by = area.height() - 1 }
            var left = area
            if random(2) == 0 { left.y1 = area.y0 + (by as i32) } else { left.y0 = area.y1 - (by as i32); by = 0 - by }
            if surface.scroll(&pixels, area, by as i32) { turned += 1 } else { surface.shift_rows(&pixels[0], area, by as i32) }
            var rows = area.height()
            if by > 0 { rows -= by } else { rows += by }
            var n = 0
            for n < rows {
                var y = (area.y0 as int) + n
                if by > 0 { y = (area.y1 as int) - 1 - n }
                libc.memmove(at(want, y * width + (area.x0 as int)) as anyptr, at(want, (y - by) * width + (area.x0 as int)) as anyptr, (area.width() * 4) as u64)
                n += 1
            }
            surface.paint(&pixels[0], left, color(1))
            fill(want, width, left, color(1))
        }
        i += 1
        // What is owed may stay so for a while.
        if random(3) > 0 { continue }
        surface.settle()
        if libc.memcmp(&pixels[0] as anyptr, want as anyptr, (width * height * 4) as u64) != 0 {
            bad += 1
            if bad == 1 { println('differs at step', i, 'kind', what, 'size', width, height) }
            break
        }
    }
    if bad == 0 { g_pass += 1 } else { g_fail += 1 }
    if (turned > 0) == turns { g_pass += 1 } else { g_fail += 1; println('turned', turned, width, height) }
    pixels.deinit()
    plain.deinit()
}

// A renderer that rested goes on as if it had not.
fn rests() {
    var a = r.renderer_software_new(800.0, 600.0, 2.0, r.color_hex(0x204060))
    var b = r.renderer_software_new(800.0, 600.0, 2.0, r.color_hex(0x204060))
    var step = 0
    for step < 4 {
        b.rest()
        if step > 0 {
            a.state.damage_next_frame(r.rect_new(10.0, step as f32 * 40.0, 100.0, 30.0))
            b.state.damage_next_frame(r.rect_new(10.0, step as f32 * 40.0, 100.0, 30.0))
        }
        var fa = a.begin()
        fa.fill(r.rect_new(10.0, step as f32 * 40.0, 100.0, 30.0), r.corners_all(0.0), r.color_hex((0xff0000 + step) as u32), false, r.rect_t{}, false)
        a.end(true)
        var fb = b.begin()
        fb.fill(r.rect_new(10.0, step as f32 * 40.0, 100.0, 30.0), r.corners_all(0.0), r.color_hex((0xff0000 + step) as u32), false, r.rect_t{}, false)
        b.end(true)
        var ok = b.last_partial == (step > 0)
        var i = 0
        for i < a.pixels.len() {
            if a.pixels[i] != b.pixels[i] { ok = false }
            i += 1
        }
        if ok { g_pass += 1 } else { g_fail += 1; println('rested, step', step) }
        step += 1
    }
}

// Frames drawn in turn into memory that is lent, whose rows are longer, as a window's surfaces are, against those in one buffer.
type marks_t = struct {
    // A row of the picture `far` rows down has the color of its number; what moves is all but the first rows.
    int far
    int marks
}

const LENT_TOP = 40

fn marks_t.paint(*self, ptr<r.frame_t> f) {
    f.fill(r.rect_new(0.0, 0.0, 400.0, LENT_TOP as f32), r.corners_all(0.0), r.color_hex((0x101010 * self.marks) as u32), false, r.rect_t{}, false)
    var y = LENT_TOP - self.far % 10
    var row = self.far / 10
    var list = r.rect_new(0.0, LENT_TOP as f32, 400.0, 260.0)
    for y < 300 {
        f.fill(r.rect_new((row * 7 % 90) as f32, y as f32 + 2.0, 200.0, 6.0), r.corners_all(3.0), r.color_hex((row * 0x3377 + 0x400000) as u32), true, list, false)
        y += 10
        row += 1
    }
}

fn lends() {
    var a = r.renderer_software_new(400.0, 300.0, 2.0, r.color_hex(0x204060))
    var b = r.renderer_software_new(400.0, 300.0, 2.0, r.color_hex(0x204060))
    var stride = 800 + 4
    [anyptr; 3] blocks = [null, null, null]
    var i = 0
    for i < 3 {
        blocks[i] = libc.malloc((stride * 600 * 4) as u64)
        libc.memset(blocks[i], 0x55, (stride * 600 * 4) as u64)
        i += 1
    }
    var m = marks_t{}
    var step = 0
    var partial = 0
    for step < 200 {
        var moves = 0
        if random(3) == 0 { moves = random(5) * 2 }
        if step > 0 && random(20) > 0 {
            var list = r.rect_new(0.0, LENT_TOP as f32, 400.0, 260.0)
            var top = r.rect_new(0.0, 0.0, 400.0, LENT_TOP as f32)
            if moves > 0 {
                a.state.scroll_next_frame(list, 0.0, 0.0 - moves as f32)
                b.state.scroll_next_frame(list, 0.0, 0.0 - moves as f32)
            }
            a.state.damage_next_frame(top)
            b.state.damage_next_frame(top)
        } else {
            a.state.invalidate()
            b.state.invalidate()
        }
        m.far += moves
        m.marks = random(16)
        // Now and then one that lost what it held.
        var k = random(3)
        var kept = random(12) > 0
        if !kept { libc.memset(blocks[k], random(256) as i32, (stride * 600 * 4) as u64) }
        b.draw_into(k, blocks[k], stride, kept)
        var fa = a.begin()
        m.paint(&fa)
        a.end(true)
        var fb = b.begin()
        m.paint(&fb)
        b.end(true)
        if b.last_partial { partial += 1 }
        var shot = b.snapshot()
        i = 0
        var differ = a.pixels.len() - shot.pixels.len()
        for i < shot.pixels.len() {
            if a.pixels[i] != shot.pixels[i] { differ += 1 }
            i += 1
        }
        shot.pixels.deinit()
        if differ == 0 { g_pass += 1 } else { g_fail += 1; println('lent, step', step, 'differs in', differ) }
        step += 1
    }
    if partial > 50 { g_pass += 1 } else { g_fail += 1; println('lent, only', partial, 'in part') }
    // A frame for which there was no surface, then one that goes to nobody: both leave all to the next.
    b.miss_frame()
    if b.state.is_invalidated() { g_pass += 1 } else { g_fail += 1; println('missed frame') }
    var fc = b.begin()
    m.paint(&fc)
    b.end(true)
    if !b.last_partial && !b.lends && b.pixel_at(3, 3) == a.pixel_at(3, 3) { g_pass += 1 } else { g_fail += 1; println('own pixels again') }
    i = 0
    for i < 3 {
        libc.free(blocks[i])
        i += 1
    }
}

fn main() {
    var mirrored = r.mirror_page() > 0
    rests()
    lends()
    run(1600, 1200, 400, mirrored)
    run(1024, 768, 600, mirrored)
    run(1003, 611, 600, mirrored)
    run(2764, 700, 300, mirrored)
    run(5528, 640, 150, mirrored)
    run(1000, 1300, 300, mirrored)
    run(37, 50, 2000, false)
    println('surface tests:', g_pass, 'passed,', g_fail, 'failed')
}
