import libc
import allocator as ac
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// The radius of the corner that a pixel left or right of the middle, above or below it, belongs to.
fn corner_radius(r.corners_t radii, bool left, bool top):f32 {
    if left && top { return radii.top_left }
    if !left && top { return radii.top_right }
    if !left && !top { return radii.bottom_right }
    return radii.bottom_left
}

// canvas.rs rounded_distance and rounded_coverage with every product rounded on its own, whatever the compiler fuses:
// the f64 product of two f32 is exact, so rounding it to f32 is the f32 product.
fn mul32(f32 a, f32 b):f32 {
    f64 p = (a as f64) * (b as f64)
    return p as f32
}

fn ref_distance(r.irect_t area, f32 radius, f32 px, f32 py):f32 {
    f32 half_w = ((area.x1 - area.x0) as f32) / 2.0
    f32 half_h = ((area.y1 - area.y0) as f32) / 2.0
    f32 qx = px - ((area.x0 as f32) + half_w)
    if qx < 0.0 { qx = -qx }
    qx = qx - (half_w - radius)
    f32 qy = py - ((area.y0 as f32) + half_h)
    if qy < 0.0 { qy = -qy }
    qy = qy - (half_h - radius)
    f32 ox = qx
    if ox < 0.0 { ox = 0.0 }
    f32 oy = qy
    if oy < 0.0 { oy = 0.0 }
    f32 squares = mul32(ox, ox) + mul32(oy, oy)
    f32 outside = libc.sqrtf(squares)
    f32 m = qx
    if qy > m { m = qy }
    if m > 0.0 { m = 0.0 }
    return outside + m - radius
}

fn ref_coverage(r.irect_t area, f32 radius, i32 x, i32 y):u32 {
    f32 fx = x as f32
    f32 fy = y as f32
    var d = ref_distance(area, radius, fx + 0.5, fy + 0.5)
    if d <= -0.75 { return 255 }
    if d >= 0.75 { return 0 }
    f32 sum = 0.0
    var k = 0
    for k < 4 {
        f32 ox = 0.25
        if k % 2 == 1 { ox = 0.75 }
        f32 oy = 0.25
        if k >= 2 { oy = 0.75 }
        var sd = ref_distance(area, radius, fx + ox, fy + oy)
        f32 c = 0.5 - (sd + sd)
        if c < 0.0 { c = 0.0 }
        if c > 1.0 { c = 1.0 }
        sum = sum + c
        k += 1
    }
    f32 v = mul32(sum, 63.75) + 0.5
    return v as u32
}

fn rounded_matches(vec<u32> pixels, r.irect_t area, r.irect_t visible, int trial):bool {
    var corners = r.corners_from(0.0, 6.25, area.max_radius(), 4.75)
    u32 source = 0x814682fd
    if trial >= 4 { source = 0xff4682fd }
    if trial >= 8 { source = 0xff225588 }
    var index = 0
    for index < pixels.len() {
        var column = (index % 31) as i32
        var row = (index / 31) as i32
        u32 expected = 0x60304812
        var hidden = trial % 2 == 1 && row >= 2 && row < 18 && column >= 3 && column < 22
        if !hidden && column >= visible.x0 && column < visible.x1 && row >= visible.y0 && row < visible.y1 {
            f32 sample_x = (column as f32) + 0.5
            f32 sample_y = (row as f32) + 0.5
            f32 center_x = ((area.x0 + area.x1) as f32) / 2.0
            f32 center_y = ((area.y0 + area.y1) as f32) / 2.0
            var radius = corner_radius(corners, sample_x < center_x, sample_y < center_y)
            var coverage = ref_coverage(area, radius, column, row)
            if trial % 4 >= 2 {
                expected = r.blend_pixel_alpha(expected, source, coverage)
            } else {
                expected = r.blend_pixel(expected, source, coverage)
            }
        }
        if pixels[index] != expected { return false }
        index += 1
    }
    return true
}

fn test_rounded_edges(int trial) {
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, 31 * 23)
    var canvas = r.canvas_new(&pixels[0], 29, 23, 31)
    [f32; 4] radii = [0.0, 6.25, 30.0, 4.75]
    var area = r.irect_new(2, 1, 21, 21)
    var clip = r.irect_new(0, 0, 29, 23)
    var cover = r.covered_none()
    if trial % 2 == 1 {
        area = r.irect_new(-2, -3, 30, 24)
        clip = r.irect_new(1, 1, 24, 19)
        cover.has = true
        cover.value.area = r.irect_new(3, 2, 19, 16)
    }
    canvas.alpha = trial % 4 >= 2
    u32 color = 0x814682fd
    var tint = r.tint_none()
    if trial >= 4 { color = 0xff4682fd }
    if trial >= 8 { tint.used = true; tint.plain = 0xff225588 }
    var index = 0
    for index < pixels.len() {
        pixels[index] = 0x60304812
        index += 1
    }
    canvas.rounded_rect(area, &radii[0], color, clip, cover, tint)
    var visible = area.intersect(clip)
    check(rounded_matches(pixels, area, visible, trial), 'rounded edges match rounded_coverage and blending')
    pixels.deinit()
}

// canvas.rs shadow_as written out with Falloff::at per pixel and shadow_partition, as the reference for
// canvas_t.shadow, whose rows go through the asm shadow_rows.
fn ref_partition(r.falloff_t f, i32 start, i32 end, u32 peak, bool equal):i32 {
    var s = start
    var e = end
    for s < e {
        var middle = s + (e - s) / 2
        var o = f.at(middle)
        var hit = o < peak
        if equal { hit = o == peak }
        if hit {
            s = middle + 1
        } else {
            e = middle
        }
    }
    return s
}

fn ref_mix(ptr<u32> px, int stride, i32 y, i32 from, i32 to, r.falloff_t f, u32 color, bool alpha, bool flat, u32 peak) {
    var x = from
    for x < to {
        var p = ((px as anyptr as int) + ((y as int) * stride + (x as int)) * 4) as anyptr as ptr<u32>
        var o = peak
        if !flat { o = f.at(x) }
        if alpha {
            *p = r.mix_pixel_alpha(*p, color, o)
        } else {
            *p = r.mix_pixel(*p, color, o)
        }
        x += 1
    }
}

fn ref_shadow(ptr<u32> px, int stride, int width, int height, bool alpha, r.irect_t area, ptr<f32> radii, f32 blur, u32 color, r.irect_t clip, r.covered_opt_t covered) {
    var spread = libc.ceilf(blur) as i32
    var outer = r.irect_t{x0: area.x0 - spread, y0: area.y0 - spread, x1: area.x1 + spread, y1: area.y1 + spread}
    var v = outer.intersect(clip).intersect(r.irect_t{x0: 0, y0: 0, x1: width as i32, y1: height as i32})
    if v.is_empty() { return }
    var limit = area.max_radius()
    [f32; 4] rs = [0.0, 0.0, 0.0, 0.0]
    var i = 0
    for i < 4 {
        var q = ((radii as anyptr as int) + i * 4) as anyptr as ptr<f32>
        var c = *q
        if c > limit { c = limit }
        if c < 0.0 { c = 0.0 }
        rs[i] = c
        i += 1
    }
    var strength = ((color >> 24) & 0xff) as f32
    var middle = libc.floorf((area.x0 as f32) + ((area.x1 - area.x0) as f32) / 2.0) as i32
    var center = ((area.y0 + area.y1) as f32) / 2.0
    var y = v.y0
    for y < v.y1 {
        f32 py = (y as f32) + 0.5
        var top = py < center
        var f = r.falloff_t{area: area, r0: rs[3], r1: rs[2], blur: blur, strength: strength, y: py}
        if top {
            f.r0 = rs[0]
            f.r1 = rs[1]
        }
        var u = r.uncovered(v, covered, y)
        [i32; 4] runs = [u.first.a, u.first.b, u.second.a, u.second.b]
        var k = 0
        for k < 2 {
            var start = runs[k * 2]
            var end = runs[k * 2 + 1]
            if start < end {
                var first = end
                var last = end
                if end - start >= (r.SHADOW_SPAN as i32) && blur > 0.0 {
                    var c = middle
                    if c < start { c = start }
                    if c > end - 1 { c = end - 1 }
                    var peak = f.at(c)
                    first = ref_partition(f, start, c, peak, false)
                    last = ref_partition(f, c + 1, end, peak, true)
                    ref_mix(px, stride, y, first, last, f, color, alpha, true, peak)
                }
                ref_mix(px, stride, y, start, first, f, color, alpha, false, 0)
                ref_mix(px, stride, y, last, end, f, color, alpha, false, 0)
            }
            k += 1
        }
        y += 1
    }
}

fn test_shadow_rows() {
    var width = 300
    var height = 120
    var stride = 304
    var a = vec<u32>.alloc(&ac.heap, 0 as u32, stride * height)
    var b = vec<u32>.alloc(&ac.heap, 0 as u32, stride * height)
    [r.irect_t; 3] areas = [r.irect_t{x0: 20, y0: 15, x1: 262, y1: 95}, r.irect_t{x0: -10, y0: -5, x1: 330, y1: 60},
        r.irect_t{x0: 40, y0: 30, x1: 71, y1: 47}]
    [f32; 12] radii = [12.0, 12.0, 12.0, 12.0, 0.0, 6.25, 30.0, 4.75, 3.0, 0.0, 0.0, 9.0]
    [f32; 4] blurs = [24.0, 1.5, 0.0, 0.5]
    [u32; 3] colors = [0x26000000, 0x80ff8040, 0xff3366cc]
    [r.irect_t; 4] clips = [r.irect_t{x0: 0, y0: 0, x1: 300, y1: 120}, r.irect_t{x0: 270, y0: 0, x1: 290, y1: 120},
        r.irect_t{x0: 0, y0: 100, x1: 300, y1: 114}, r.irect_t{x0: 5, y0: 7, x1: 61, y1: 118}]
    var bad = 0
    var cases = 0
    var ai = 0
    for ai < 3 {
        var ri = 0
        for ri < 3 {
            var rp = &radii[ri * 4] as anyptr as ptr<f32>
            var bi = 0
            for bi < 4 {
                var ci = 0
                for ci < 3 {
                    var li = 0
                    for li < 4 {
                        var mode = 0
                        for mode < 4 {
                            var alpha = mode % 2 == 1
                            var covered = r.covered_none()
                            if mode >= 2 {
                                var inner = r.irect_t{x0: areas[ai].x0, y0: areas[ai].y0 - 2, x1: areas[ai].x1, y1: areas[ai].y1 - 2}
                                covered = r.covered_some(r.covered_new(inner, rp))
                            }
                            var k = 0
                            for k < stride * height {
                                var seed = (k as u32) * (2654435761 as u32) + (cases as u32)
                                if !alpha { seed = seed | 0xff000000 }
                                a[k] = seed
                                b[k] = seed
                                k += 1
                            }
                            ref_shadow(&a[0], stride, width, height, alpha, areas[ai], rp, blurs[bi], colors[ci], clips[li], covered)
                            var canvas = r.canvas_new(&b[0], width, height, stride)
                            canvas.alpha = alpha
                            canvas.shadow(areas[ai], rp, blurs[bi], colors[ci], clips[li], covered)
                            k = 0
                            for k < stride * height {
                                if a[k] != b[k] { bad += 1 }
                                k += 1
                            }
                            cases += 1
                            mode += 1
                        }
                        li += 1
                    }
                    ci += 1
                }
                bi += 1
            }
            ri += 1
        }
        ai += 1
    }
    check(bad == 0 && cases == 1728, 'shadow rows match the per-pixel Falloff::at reference')
    a.deinit()
    b.deinit()
}

// canvas.rs rect without a tint, per pixel: each row's uncovered runs filled, or mixed at the color's alpha.
fn test_rect_rows() {
    var width = 300
    var height = 90
    var stride = 307
    var a = vec<u32>.alloc(&ac.heap, 0 as u32, stride * height)
    var b = vec<u32>.alloc(&ac.heap, 0 as u32, stride * height)
    [r.irect_t; 3] areas = [r.irect_t{x0: 3, y0: 2, x1: 297, y1: 88}, r.irect_t{x0: -10, y0: -5, x1: 330, y1: 60},
        r.irect_t{x0: 40, y0: 30, x1: 43, y1: 47}]
    [f32; 8] radii = [12.0, 12.0, 12.0, 12.0, 0.0, 6.25, 30.0, 4.75]
    [u32; 4] colors = [0xff3366cc, 0x80ff8040, 0x01020304, 0x00ffffff]
    [r.irect_t; 3] clips = [r.irect_t{x0: 0, y0: 0, x1: 300, y1: 90}, r.irect_t{x0: 270, y0: 0, x1: 290, y1: 90},
        r.irect_t{x0: 5, y0: 7, x1: 61, y1: 88}]
    var bad = 0
    var cases = 0
    var ai = 0
    for ai < 3 {
        var ci = 0
        for ci < 4 {
            var li = 0
            for li < 3 {
                var mode = 0
                for mode < 6 {
                    var alpha = mode % 2 == 1
                    var covered = r.covered_none()
                    if mode >= 2 {
                        var rp = &radii[((mode - 2) / 2) * 4] as anyptr as ptr<f32>
                        covered = r.covered_some(r.covered_new(r.irect_t{x0: 20, y0: 10, x1: 280, y1: 70}, rp))
                    }
                    var k = 0
                    for k < stride * height {
                        var seed = (k as u32) * (2654435761 as u32) + (cases as u32)
                        if !alpha { seed = seed | 0xff000000 }
                        a[k] = seed
                        b[k] = seed
                        k += 1
                    }
                    var color = colors[ci]
                    var v = areas[ai].intersect(clips[li]).intersect(r.irect_t{x0: 0, y0: 0, x1: width as i32, y1: height as i32})
                    var y = v.y0
                    for y < v.y1 {
                        var u = r.uncovered(v, covered, y)
                        [i32; 4] runs = [u.first.a, u.first.b, u.second.a, u.second.b]
                        var j = 0
                        for j < 2 {
                            var x = runs[j * 2]
                            for x < runs[j * 2 + 1] {
                                var at = (y as int) * stride + (x as int)
                                if (color >> 24) == 0xff {
                                    a[at] = color
                                } else if alpha {
                                    a[at] = r.mix_pixel_alpha(a[at], color, color >> 24)
                                } else {
                                    a[at] = r.mix_pixel(a[at], color, color >> 24)
                                }
                                x += 1
                            }
                            j += 1
                        }
                        y += 1
                    }
                    var canvas = r.canvas_new(&b[0], width, height, stride)
                    canvas.alpha = alpha
                    canvas.rect(areas[ai], color, clips[li], covered, r.tint_none())
                    k = 0
                    for k < stride * height {
                        if a[k] != b[k] { bad += 1 }
                        k += 1
                    }
                    cases += 1
                    mode += 1
                }
                li += 1
            }
            ci += 1
        }
        ai += 1
    }
    check(bad == 0 && cases == 216, 'rect rows match the per-pixel reference')
    a.deinit()
    b.deinit()
}

fn main() {
    test_rect_rows()
    test_shadow_rows()
    var trial = 0
    for trial < 12 {
        test_rounded_edges(trial)
        trial += 1
    }
    check(r.div255(65025) == 255 && r.div255(255) == 1 && r.div255(128) == 1, 'div255')
    u32 dst = 0xff000000
    check(r.blend_pixel(dst, 0xffffffff, 0) == dst, 'blend cov 0 keeps dst')
    check(r.blend_pixel(dst, 0xffffffff, 255) == 0xffffffff, 'blend opaque src')
    check(r.mix_pixel(dst, 0xffffffff, 128) == 0xff808080, 'mix half black-white')
    check(r.blend_pixel_alpha(0, 0xffff0000, 128) == 0x80800000, 'blend_alpha transparent dst')
    check(r.lerp_pixel(0xff000000, 0xffffffff, 128) == 0xff7f7f7f, 'lerp midpoint')
    var area = r.irect_new(0, 0, 100, 100)
    check(r.rounded_distance(area, 10.0, 50.5, 50.5) < 0.0, 'rounded_distance inside')
    check(r.rounded_distance(area, 10.0, -1.0, 50.5) > 0.0, 'rounded_distance outside')
    println('canvas tests:', g_pass, 'passed,', g_fail, 'failed')
}
