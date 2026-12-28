import allocator as ac
import libc
import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui-render/src/draw/canvas/tests.rs: Canvas, the pixel blends and its span loops.
// Rust's `blend`, `mix`, `lerp`, `blend_alpha` and `mix_alpha` are r.blend_pixel, mix_pixel,
// lerp_pixel, blend_pixel_alpha and mix_pixel_alpha; `wide::*` are r.wide_*.

// The radius of the corner that a pixel left or right of the middle, above or below it, belongs to.
fn corner_radius(r.corners_t radii, bool left, bool top):f32 {
    if left && top { return radii.top_left }
    if !left && top { return radii.top_right }
    if !left && !top { return radii.bottom_right }
    return radii.bottom_left
}

fn all():r.irect_t {
    return r.irect_t{x0: -2147483647 - 1, y0: -2147483647 - 1, x1: 2147483647, y1: 2147483647}
}

fn absdiff(u32 a, u32 b):u32 {
    if a > b { return a - b }
    return b - a
}

fn pixels(int n, u32 value):vec<u32> {
    return vec<u32>.alloc(&ac.heap, value, n)
}

fn canvas(ptr<vec<u32>> px, int w, int h):r.canvas_t {
    return r.canvas_new_len(&(*px)[0], (*px).len(), w, h, w)
}

fn none():r.covered_opt_t {
    return r.covered_none()
}

fn no_tint():r.tinted_t {
    return r.tint_none()
}

fn same_pixels(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn blend_endpoints() {
    tk.check(r.blend_pixel(0xff000000, 0xffffffff, 255) == 0xffffffff, 'blend_endpoints: opaque')
    tk.check(r.blend_pixel(0xff123456, 0xffffffff, 0) == 0xff123456, 'blend_endpoints: no coverage')
    tk.check(r.blend_pixel(0xff123456, 0x00ffffff, 255) == 0xff123456, 'blend_endpoints: transparent')
    // Half-opaque white on black gives mid grey, within 1 of 128.
    var mid = r.blend_pixel(0xff000000, 0x80ffffff, 255)
    tk.check(absdiff((mid >> 16) & 0xff, 128) <= 1, 'blend_endpoints: mid grey')
}

fn mix_matches_per_channel() {
    // Distinct channels together cover all `(src, dst, sa)`.
    var ok = true
    u32 sa = 0
    for sa <= 255 && ok {
        u32 s = 0
        for s <= 255 && ok {
            u32 d = 0
            for d <= 255 {
                u32 src = (s << 16) | ((255 - s) << 8) | s
                u32 dst = 0xff000000 | (d << 16) | (d << 8) | (255 - d)
                u32 want = 0xff000000
                u32 shift = 0
                for shift <= 16 {
                    want = want | (r.div255(((src >> shift) & 0xff) * sa + ((dst >> shift) & 0xff) * (255 - sa)) << shift)
                    shift += 8
                }
                if r.mix_pixel(dst, src, sa) != want {
                    ok = false
                    break
                }
                d += 1
            }
            s += 1
        }
        sa += 1
    }
    tk.check(ok, 'mix_matches_per_channel')
    tk.check(r.mix_pixel(0xff123456, 0x00abcdef, 0) == 0xff123456, 'mix_matches_per_channel: none')
    tk.check(r.mix_pixel(0xff123456, 0x00abcdef, 255) == 0xffabcdef, 'mix_matches_per_channel: all')
}

fn span_loops_match_the_single_pixel_functions() {
    var n = 1031
    var row = pixels(n, 0)
    var other = pixels(n, 0)
    var weights = pixels(n, 0)
    var i = 0
    for i < n {
        u32 v = i as u32
        row[i] = 0xff000000 | (((v * 89) & 0xff) << 16) | (((v * 3) & 0xff) << 8) | ((v * 17) & 0xff)
        weights[i] = v % 257
        i += 1
    }
    i = 0
    for i < n {
        other[i] = row[n - 1 - i]
        i += 1
    }
    [u32; 3] colors = [0x00c84010, 0x80c84010, 0xfe01ff7f]
    [u32; 3] alphas = [0, 128, 256]
    var out = pixels(n, 0)
    var c = 0
    for c < 3 {
        var color = colors[c]
        var a = alphas[c]
        var sa = a
        if sa > 255 { sa = 255 }
        var name = tk.cat('span_loops_match_the_single_pixel_functions: color ', tk.itoa(c))

        // A translucent fill matches per-pixel `blend`.
        libc.memcpy(&out[0] as anyptr, &row[0] as anyptr, (n * 4) as u64)
        r.wide_mix_span(&out[0], n, color, color >> 24)
        var ok = true
        i = 0
        for i < n {
            if out[i] != r.blend_pixel(row[i], color, 255) { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat(name, ' mix_span as blend'))

        libc.memcpy(&out[0] as anyptr, &row[0] as anyptr, (n * 4) as u64)
        r.wide_mix_span(&out[0], n, color, sa)
        ok = true
        i = 0
        for i < n {
            if out[i] != r.mix_pixel(row[i], color, sa) { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat(name, ' mix_span'))

        libc.memcpy(&out[0] as anyptr, &row[0] as anyptr, (n * 4) as u64)
        r.wide_lerp_to_color(&out[0], n, &other[0], color, a)
        ok = true
        i = 0
        for i < n {
            if out[i] != r.lerp_pixel(other[i], color, a) { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat(name, ' lerp_to_color'))

        libc.memcpy(&out[0] as anyptr, &row[0] as anyptr, (n * 4) as u64)
        r.wide_lerp_rows(&out[0], n, &other[0], &row[0], a)
        ok = true
        i = 0
        for i < n {
            if out[i] != r.lerp_pixel(other[i], row[i], a) { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat(name, ' lerp_rows'))

        libc.memcpy(&out[0] as anyptr, &row[0] as anyptr, (n * 4) as u64)
        r.wide_lerp_onto(&out[0], n, &other[0], a)
        ok = true
        i = 0
        for i < n {
            if out[i] != r.lerp_pixel(row[i], other[i], a) { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat(name, ' lerp_onto'))

        libc.memcpy(&out[0] as anyptr, &row[0] as anyptr, (n * 4) as u64)
        r.wide_lerp_pairs_onto(&out[0], n, &row[0], &other[0], &weights[0], a)
        ok = true
        i = 0
        for i < n {
            if out[i] != r.lerp_pixel(row[i], r.lerp_pixel(row[i], other[i], weights[i]), a) { ok = false }
            i += 1
        }
        tk.check(ok, tk.cat(name, ' lerp_pairs_onto'))
        c += 1
    }
}

fn lerp_per_channel(u32 d, u32 s, u32 a):u32 {
    u32 out = 0xff000000
    u32 shift = 0
    for shift <= 16 {
        var dc = (d >> shift) & 0xff
        var sc = (s >> shift) & 0xff
        out = out | ((((dc * (256 - a) + sc * a) >> 8)) << shift)
        shift += 8
    }
    return out
}

fn lerp_matches_per_channel() {
    [u32; 6] values = [0x00, 0x01, 0x7f, 0x80, 0xfe, 0xff]
    var ok = true
    var i = 0
    for i < 6 {
        var j = 0
        for j < 6 {
            var dv = values[i]
            var sv = values[j]
            u32 d = (dv << 16) | ((255 - dv) << 8) | dv
            u32 s = (sv << 16) | (sv << 8) | (255 - sv)
            u32 a = 0
            for a <= 256 {
                if r.lerp_pixel(d, s, a) != lerp_per_channel(d, s, a) { ok = false }
                a += 1
            }
            j += 1
        }
        i += 1
    }
    tk.check(ok, 'lerp_matches_per_channel')
}

fn alpha_blending_keeps_premultiplied_pixels() {
    // Over a clear canvas, a pixel becomes its color times its opacity.
    [u32; 5] sources = [0xff7d8ba3, 0x737d8ba3, 0x80ffffff, 0x20000000, 0x00ff0000]
    var ok = true
    var i = 0
    for i < 5 {
        var src = sources[i]
        var a = src >> 24
        var pixel = r.blend_pixel_alpha(0, src, 255)
        if pixel >> 24 != a { ok = false }
        u32 shift = 0
        for shift <= 16 {
            var want = r.div255(((src >> shift) & 0xff) * a)
            if absdiff((pixel >> shift) & 0xff, want) > 1 { ok = false }
            shift += 8
        }
        i += 1
    }
    tk.check(ok, 'alpha_blending_keeps_premultiplied_pixels')
    // Opaque content stays opaque.
    tk.check(r.blend_pixel_alpha(0, 0xff3366cc, 255) == 0xff3366cc, 'alpha_blending_keeps_premultiplied_pixels: opaque')
}

fn sum_alpha(u32 dst_alpha):u32 {
    return r.mix_pixel_alpha(dst_alpha << 24, 0x40000000, 128) >> 24
}

fn blending_adds_up_the_opacity_of_what_is_there() {
    // Three quarter-opaque layers over a clear canvas, as `blend_alpha` composes them.
    u32 pixel = 0
    var i = 0
    for i < 3 {
        pixel = r.blend_pixel_alpha(pixel, 0x40123456, 255)
        i += 1
    }
    tk.check(pixel >> 24 == 148, tk.cat('blending_adds_up_the_opacity_of_what_is_there: ', tk.itoa((pixel >> 24) as int)))
    // The destination's own alpha raises the result, whatever its color.
    tk.check(sum_alpha(0) == 128 && sum_alpha(128) == 192 && sum_alpha(255) == 255, 'blending_adds_up_the_opacity_of_what_is_there: sum')
    // Colors composite as premultiplied: each is weighed by the coverage, then added.
    var mixed = r.mix_pixel_alpha(0x40203010, 0x40004080, 128)
    var ok = true
    u32 shift = 0
    for shift <= 16 {
        u32 dst = (0x40203010 >> shift) & 0xff
        u32 src = (0x40004080 >> shift) & 0xff
        var want = r.div255(dst * 127 + src * 128)
        if absdiff((mixed >> shift) & 0xff, want) > 1 { ok = false }
        shift += 8
    }
    tk.check(ok, 'blending_adds_up_the_opacity_of_what_is_there: premultiplied')
}

fn div255_exact() {
    var ok = true
    u32 x = 0
    for x <= 255 * 255 {
        var want = libc.roundf((x as f32) / 255.0) as u32
        if r.div255(x) != want { ok = false }
        x += 1
    }
    tk.check(ok, 'div255_exact')
}

fn rect_is_clipped_to_canvas_and_clip() {
    var px = pixels(8 * 4, 0)
    var c = canvas(&px, 8, 4)
    c.rect(r.irect_new(-2, -2, 6, 4), 0xffff0000, all(), none(), no_tint())
    c.rect(r.irect_new(4, 0, 10, 10), 0xff00ff00, r.irect_new(5, 1, 2, 2), none(), no_tint())
    tk.check(px[0] == 0xffff0000 && px[3] == 0xffff0000 && px[4] == 0, 'rect_is_clipped_to_canvas_and_clip: first')
    tk.check(px[8 + 3] == 0xffff0000 && px[2 * 8] == 0, 'rect_is_clipped_to_canvas_and_clip: second')
    tk.check(px[8 + 5] == 0xff00ff00 && px[2 * 8 + 6] == 0xff00ff00, 'rect_is_clipped_to_canvas_and_clip: clipped in')
    tk.check(px[8 + 7] == 0 && px[3 * 8 + 5] == 0, 'rect_is_clipped_to_canvas_and_clip: clipped out')
}

fn stride_padding_is_untouched() {
    var px = pixels(6 * 2, 7)
    var c = r.canvas_new_len(&px[0], px.len(), 4, 2, 6)
    c.rect(r.irect_new(0, 0, 100, 100), 0xff0000ff, all(), none(), no_tint())
    tk.check(px[4] == 7 && px[5] == 7, 'stride_padding_is_untouched: padding')
    tk.check(px[6] == 0xff0000ff, 'stride_padding_is_untouched: next row')
}

fn rounded_corners_are_soft() {
    var px = pixels(20 * 20, 0xff000000)
    var c = canvas(&px, 20, 20)
    [f32; 4] radii = [8.0, 8.0, 8.0, 8.0]
    c.rounded_rect(r.irect_new(0, 0, 20, 20), &radii[0], 0xffffffff, all(), none(), no_tint())
    tk.check(px[0] == 0xff000000, 'rounded_corners_are_soft: corner')
    tk.check(px[10 * 20 + 10] == 0xffffffff, 'rounded_corners_are_soft: center')
    tk.check(px[2 * 20 + 2] != 0xffffffff, 'rounded_corners_are_soft: soft')
}

fn per_corner_radii_and_shadow() {
    var px = pixels(20 * 20, 0xff000000)
    var c = canvas(&px, 20, 20)
    [f32; 4] top_left = [8.0, 0.0, 0.0, 0.0]
    c.rounded_rect(r.irect_new(0, 0, 20, 20), &top_left[0], 0xffffffff, all(), none(), no_tint())
    // Only the top left corner is rounded.
    tk.check(px[0] == 0xff000000 && px[19] == 0xffffffff && px[19 * 20] == 0xffffffff, 'per_corner_radii_and_shadow: one corner')
    // Trimming rounds only the top right corner.
    var c2 = canvas(&px, 20, 20)
    [f32; 4] top_right = [0.0, 8.0, 0.0, 0.0]
    c2.round_corners(r.irect_new(0, 0, 20, 20), &top_right[0], 0xff000000, all(), no_tint())
    tk.check(px[19] == 0xff000000 && px[19 * 20 + 19] == 0xffffffff, 'per_corner_radii_and_shadow: trimmed')

    var white = pixels(20 * 20, 0xffffffff)
    var c3 = canvas(&white, 20, 20)
    [f32; 4] mixed = [2.0, 2.0, 5.0, 0.0]
    c3.shadow(r.irect_new(5, 5, 10, 10), &mixed[0], 4.0, 0x80000000, all(), none())
    // Darkest at the center, fading outward, nothing beyond `blur`.
    var at10 = white[10 * 20 + 10] & 0xff
    var at15 = white[10 * 20 + 15] & 0xff
    var at16 = white[10 * 20 + 16] & 0xff
    tk.check(at10 < at15 && at15 < at16 && at16 < 0xff, 'per_corner_radii_and_shadow: falloff')
    tk.check((white[10 * 20 + 19] & 0xff) == 0xff, 'per_corner_radii_and_shadow: beyond blur')
    // A square corner casts more shadow than a round one.
    tk.check((white[15 * 20 + 4] & 0xff) < (white[15 * 20 + 15] & 0xff), 'per_corner_radii_and_shadow: square corner')
}

fn draw_card(bool covered):vec<u32> {
    var px = pixels(40 * 40, 0xff204060)
    var c = canvas(&px, 40, 40)
    var card = r.irect_new(8, 6, 24, 26)
    [f32; 4] card_radii = [5.0, 0.0, 8.0, 2.0]
    var skip = none()
    if covered { skip = r.covered_some(r.covered_new(card, &card_radii[0])) }
    c.rect(r.irect_new(0, 0, 40, 40), 0x59000000, all(), skip, no_tint())
    [f32; 4] five = [5.0, 5.0, 5.0, 5.0]
    c.shadow(r.irect_new(8, 9, 24, 26), &five[0], 6.0, 0x80000000, all(), skip)
    [f32; 4] six = [6.0, 6.0, 6.0, 6.0]
    c.rounded_rect(r.irect_new(7, 5, 26, 28), &six[0], 0x14ffffff, all(), skip, no_tint())
    c.rounded_rect(card, &card_radii[0], 0xffeeeeee, all(), none(), no_tint())
    return px
}

fn skipping_what_an_opaque_card_covers_changes_nothing_you_can_see() {
    // Skipping covered pixels does not change the result.
    tk.check(same_pixels(draw_card(true), draw_card(false)), 'skipping_what_an_opaque_card_covers_changes_nothing_you_can_see')
}

fn stroke_on(ptr<vec<u32>> px, int w, int h, ptr<r.stroke_t> shapes, int count, f32 width, u32 color, r.irect_t clip) {
    var c = r.canvas_new_len(&(*px)[0], (*px).len(), w, h, w)
    var scratch = r.vector_scratch_new()
    c.stroke(shapes, count, width, 1.0, 0, 0, color, clip, &scratch)
}

fn strokes_blend_once_where_they_cross() {
    var px = pixels(20 * 20, 0xff000000)
    [r.stroke_t; 2] cross = [r.stroke_line(2.0, 10.0, 18.0, 10.0), r.stroke_line(10.0, 2.0, 10.0, 18.0)]
    stroke_on(&px, 20, 20, &cross[0], 2, 2.0, 0x80ffffff, all())
    // A crossing blends only once; distant pixels are untouched.
    tk.check(px[10 * 20 + 10] == px[10 * 20 + 4], 'strokes_blend_once_where_they_cross: once')
    tk.check(px[10 * 20 + 4] != 0xff000000, 'strokes_blend_once_where_they_cross: drawn')
    tk.check(px[4 * 20 + 4] == 0xff000000, 'strokes_blend_once_where_they_cross: untouched')

    var circle_px = pixels(20 * 20, 0xff000000)
    [r.stroke_t; 1] circle = [r.stroke_circle(10.0, 10.0, 6.0)]
    stroke_on(&circle_px, 20, 20, &circle[0], 1, 2.0, 0xffffffff, all())
    tk.check(circle_px[10 * 20 + 15] == 0xffffffff && circle_px[10 * 20 + 10] == 0xff000000, 'strokes_blend_once_where_they_cross: circle')

    var arc_px = pixels(20 * 20, 0xff000000)
    [r.stroke_t; 1] upper = [r.stroke_arc(10.0, 10.0, 6.0, -3.14159265, 0.0)]
    stroke_on(&arc_px, 20, 20, &upper[0], 1, 2.0, 0xffffffff, all())
    // Only the upper half is drawn.
    tk.check(arc_px[4 * 20 + 10] == 0xffffffff && arc_px[16 * 20 + 10] == 0xff000000, 'strokes_blend_once_where_they_cross: arc')
}

fn render_arc(f32 from, f32 to):vec<u32> {
    var px = pixels(32 * 32, 0xff000000)
    [r.stroke_t; 1] shape = [r.stroke_arc(16.0, 16.0, 10.0, from, to)]
    stroke_on(&px, 32, 32, &shape[0], 1, 2.5, 0xffffffff, r.irect_new(0, 0, 32, 32))
    return px
}

fn arcs_draw_the_same_any_number_of_turns_around() {
    f32 pi = 3.14159265
    // The lower half, as a spinner draws it turns on: its body, not only its ends.
    var base = render_arc(0.0, pi)
    [f32; 2] froms = [4.0 * pi, -4.0 * pi]
    [f32; 2] tos = [5.0 * pi, -3.0 * pi]
    var k = 0
    for k < 2 {
        var shifted = render_arc(froms[k], tos[k])
        // `f32` at 5π moves the ends by about 1e-6 px: a coverage step at most.
        var near = true
        var i = 0
        for i < base.len() {
            if absdiff(shifted[i] & 0xff, base[i] & 0xff) > 1 { near = false }
            i += 1
        }
        tk.check(near, tk.cat('arcs_draw_the_same_any_number_of_turns_around: near ', tk.itoa(k)))
        tk.check(shifted[26 * 32 + 16] == 0xffffffff, tk.cat('arcs_draw_the_same_any_number_of_turns_around: body ', tk.itoa(k)))
        k += 1
    }
}

// vector.rs rasterize_stroke_mask: the coverage of `shapes` over `area`, through the nax stroke
// coverage that Canvas::stroke and the stroke cache use (render/frame_path.x).
fn stroke_mask(ptr<r.stroke_t> shapes, int count, f32 width, f32 scale, r.irect_t area, ptr<r.vector_scratch_t> scratch):vec<u8> {
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, area.width() * area.height())
    r.frame_stroke_shapes_mask(scratch, shapes, count, width, scale, area, &data[0])
    return data
}

fn strokes_of_no_length_draw_their_round_ends() {
    // A dot of the "more" icon at 16 px, a circle of no radius and a line of no length, each
    // alone, so that nothing else covers where it should be.
    [r.stroke_t; 3] dots = [r.stroke_circle(8.3, 8.6, 0.0067), r.stroke_circle(8.3, 8.6, 0.0), r.stroke_line(8.3, 8.6, 8.3, 8.6)]
    [f32; 4] scales = [1.0, 1.25, 1.5, 2.0]
    var scratch = r.vector_scratch_new()
    var s = 0
    for s < 4 {
        var scale = scales[s]
        var d = 0
        for d < 3 {
            [r.irect_t; 1] area = [r.irect_t{}]
            var has = r.stroke_area(&area[0], &dots[d], 1, 2.0, scale)
            f32 ink = 0.0
            if has {
                var mask = stroke_mask(&dots[d], 1, 2.0, scale, area[0], &scratch)
                var i = 0
                for i < mask.len() {
                    ink += (mask[i] as f32) / 255.0
                    i += 1
                }
                mask.deinit()
            }
            var disc = 3.14159265 * scale * scale
            var off = ink / disc - 1.0
            if off < 0.0 { off = -off }
            tk.check(has && off < 0.2, tk.cat3('strokes_of_no_length_draw_their_round_ends: dot ', tk.itoa(d), tk.cat(' scale ', tk.itoa(s))))
            d += 1
        }
        s += 1
    }
}

fn strokes_that_meet_are_no_heavier_than_one() {
    // A line, and the same one in two pieces with a dot where they meet: their round ends
    // overlap, which must not darken the edges there.
    [r.stroke_t; 1] one = [r.stroke_line(2.0, 6.3, 20.0, 6.3)]
    [r.stroke_t; 3] pieces = [r.stroke_line(2.0, 6.3, 11.4, 6.3), r.stroke_line(11.4, 6.3, 11.4, 6.3), r.stroke_line(11.4, 6.3, 20.0, 6.3)]
    [f32; 3] scales = [1.0, 1.25, 2.0]
    var scratch = r.vector_scratch_new()
    var s = 0
    for s < 3 {
        var scale = scales[s]
        [r.irect_t; 1] area = [r.irect_t{}]
        r.stroke_area(&area[0], &one[0], 1, 1.33, scale)
        var whole = stroke_mask(&one[0], 1, 1.33, scale, area[0], &scratch)
        var joined = stroke_mask(&pieces[0], 3, 1.33, scale, area[0], &scratch)
        // Round ends may leave the joint a shade lighter, never darker.
        var darker = 0
        var lighter = 0
        var i = 0
        for i < whole.len() {
            var a = whole[i] as int
            var b = joined[i] as int
            if b - a > darker { darker = b - a }
            if a - b > lighter { lighter = a - b }
            i += 1
        }
        tk.check(whole.len() > 0 && darker <= 2 && lighter <= 16, tk.cat3('strokes_that_meet_are_no_heavier_than_one: scale ', tk.itoa(s), tk.cat3(' ', tk.itoa(darker), tk.cat(' ', tk.itoa(lighter)))))
        whole.deinit()
        joined.deinit()
        s += 1
    }
}

// The per-pixel reference of rounded_rect_spans_match_pixel_by_pixel.
fn rounded_reference(r.irect_t area, ptr<f32> radii_in, u32 color, r.covered_opt_t covered):vec<u32> {
    var px = pixels(30 * 30, 0xff204060)
    var lim = ((area.x1 - area.x0) as f32)
    if ((area.y1 - area.y0) as f32) < lim { lim = (area.y1 - area.y0) as f32 }
    var limit = lim / 2.0
    if limit < 0.0 { limit = 0.0 }
    [f32; 4] radii = [0.0, 0.0, 0.0, 0.0]
    f32 r_max_f = 0.0
    var i = 0
    for i < 4 {
        var v = *((radii_in as anyptr as int + i * 4) as anyptr as ptr<f32>)
        if v < 0.0 { v = 0.0 }
        if v > limit { v = limit }
        radii[i] = v
        if v > r_max_f { r_max_f = v }
        i += 1
    }
    var r_max = libc.ceilf(r_max_f) as i32
    var corners = r.corners_from(radii[0], radii[1], radii[2], radii[3])
    f32 cx = ((area.x0 + area.x1) as f32) / 2.0
    f32 cy = ((area.y0 + area.y1) as f32) / 2.0
    var v = area.intersect(r.irect_new(0, 0, 30, 30))
    var y = v.y0
    for y < v.y1 {
        f32 py = (y as f32) + 0.5
        var solid_all = y >= area.y0 + r_max && y < area.y1 - r_max
        var runs = r.uncovered(v, covered, y)
        [i32; 2] ra = [runs.first.a, runs.second.a]
        [i32; 2] rb = [runs.first.b, runs.second.b]
        var k = 0
        for k < 2 {
            var x = ra[k]
            for x < rb[k] {
                var p = &px[(y as int) * 30 + (x as int)]
                if solid_all || (x >= area.x0 + r_max && x < area.x1 - r_max) {
                    *p = r.blend_pixel(*p, color, 255)
                } else {
                    f32 fx = (x as f32) + 0.5
                    var rad = corner_radius(corners, fx < cx, py < cy)
                    var cov = r.rounded_coverage(area, rad, x, y)
                    if cov > 0 { *p = r.blend_pixel(*p, color, cov) }
                }
                x += 1
            }
            k += 1
        }
        y += 1
    }
    return px
}

fn rounded_rect_spans_match_pixel_by_pixel() {
    // Matches a per-pixel test, including oversized radii, translucency and partial cover.
    [r.irect_t; 3] areas = [r.irect_new(2, 3, 21, 17), r.irect_new(4, 4, 5, 12), r.irect_new(-3, 1, 30, 25)]
    [f32; 12] radii = [6.0, 2.0, 0.0, 4.5, 4.0, 4.0, 4.0, 4.0, 7.0, 7.0, 7.0, 7.0]
    [u32; 2] colors = [0xffeeeeee, 0x80ffffff]
    [f32; 4] three = [3.0, 3.0, 3.0, 3.0]
    var hole = r.covered_some(r.covered_new(r.irect_new(6, 6, 12, 14), &three[0]))
    var a = 0
    for a < 3 {
        var ci = 0
        for ci < 2 {
            var hi = 0
            for hi < 2 {
                var covered = r.covered_none()
                if hi == 1 { covered = hole }
                var px = pixels(30 * 30, 0xff204060)
                var c = canvas(&px, 30, 30)
                c.rounded_rect(areas[a], &radii[a * 4], colors[ci], all(), covered, no_tint())
                var want = rounded_reference(areas[a], &radii[a * 4], colors[ci], covered)
                tk.check(same_pixels(px, want), tk.cat3('rounded_rect_spans_match_pixel_by_pixel: area ', tk.itoa(a), tk.cat3(' color ', tk.itoa(ci), tk.cat(' covered ', tk.itoa(hi)))))
                hi += 1
            }
            ci += 1
        }
        a += 1
    }
}

fn coverage_is_clipped_against_its_own_origin() {
    var px = pixels(4 * 4, 0xff000000)
    [u8; 4] data = [255, 0, 0, 255]
    var c = canvas(&px, 4, 4)
    c.coverage(r.irect_new(-1, -1, 2, 2), &data[0] as anyptr, 0xffffffff, all())
    tk.check(px[0] == 0xffffffff && px[1] == 0xff000000, 'coverage_is_clipped_against_its_own_origin')
}

fn layered_fill_matches_filling_then_drawing_each_rect() {
    [r.rect_color_t; 5] rects = [r.rect_color_t{}, r.rect_color_t{}, r.rect_color_t{}, r.rect_color_t{}, r.rect_color_t{}]
    rects[0] = r.rect_color_t{area: r.irect_t{x0: 1, y0: 1, x1: 4, y1: 6}, color: 0xff111111}
    rects[1] = r.rect_color_t{area: r.irect_t{x0: 3, y0: 0, x1: 9, y1: 3}, color: 0x00222222}
    rects[2] = r.rect_color_t{area: r.irect_t{x0: -5, y0: 5, x1: 30, y1: 40}, color: 0xff333333}
    rects[3] = r.rect_color_t{area: r.irect_t{x0: 4, y0: 4, x1: 4, y1: 6}, color: 0xff444444}
    rects[4] = r.rect_color_t{area: r.irect_t{x0: -8, y0: 0, x1: 0, y1: 7}, color: 0xff555555}
    // The second overlaps the first, with alpha not 0xff; the third is off canvas; the last two
    // are empty and entirely outside. Stride exceeds width; `short` drops the last row's padding.
    var w = 9
    var h = 7
    var stride = 12
    [int; 4] counts = [5, 5, 1, 0]
    [bool; 4] shorts = [false, true, false, false]
    var k = 0
    for k < 4 {
        var count = counts[k]
        var len = stride * h
        if shorts[k] { len -= stride - w }
        var want = pixels(len, 7)
        var c = r.canvas_new_len(&want[0], len, w, h, stride)
        c.fill(0x123456)
        var i = 0
        for i < count {
            c.rect(rects[i].area, rects[i].color | 0xff000000, all(), none(), no_tint())
            i += 1
        }
        var got = pixels(len, 7)
        var c2 = r.canvas_new_len(&got[0], len, w, h, stride)
        c2.fill_layered(0x123456, &rects[0], count)
        tk.check(same_pixels(got, want), tk.cat3('layered_fill_matches_filling_then_drawing_each_rect: ', tk.itoa(count), ' rects'))
        k += 1
    }
    // An empty canvas draws nothing.
    var empty = r.canvas_new_len(null as anyptr as ptr<u32>, 0, 0, 4, 0)
    empty.fill_layered(0x123456, &rects[0], 5)
}

fn shadow_into(ptr<vec<u32>> px, bool alpha, r.irect_t area, f32 radius, f32 blur, r.covered_opt_t covered, r.irect_t clip) {
    var c = r.canvas_new_len(&(*px)[0], (*px).len(), 320, 48, 320)
    c.alpha = alpha
    [f32; 4] radii = [radius, radius, radius, radius]
    c.shadow(area, &radii[0], blur, 0x80123456, clip, covered)
}

fn shadows_blend_their_flat_parts_as_each_pixel_would() {
    // Wide enough for spans worth batching on every target.
    var w = 320
    var h = 48
    [r.irect_t; 3] areas = [r.irect_new(2, 3, 300, 30), r.irect_new(-5, -4, 290, 25), r.irect_new(0, 0, 320, 48)]
    [f32; 4] four = [4.0, 4.0, 4.0, 4.0]
    var hole = r.covered_some(r.covered_new(r.irect_new(6, 8, 22, 26), &four[0]))
    [f32; 2] radii = [0.0, 8.0]
    [f32; 2] blurs = [1.0, 6.0]
    var ok = true
    var a = 0
    for a < 3 {
        var ri = 0
        for ri < 2 {
            var bi = 0
            for bi < 2 {
                var hi = 0
                for hi < 2 {
                    var ai = 0
                    for ai < 2 {
                        var covered = r.covered_none()
                        if hi == 1 { covered = hole }
                        var alpha = ai == 1
                        // In columns narrower than a span worth batching, each pixel blends on its own.
                        var want = pixels(w * h, 0xff204060)
                        var x = 0
                        for x < w {
                            shadow_into(&want, alpha, areas[a], radii[ri], blurs[bi], covered, r.irect_new(x as i32, 0, 8, h as i32))
                            x += 8
                        }
                        var got = pixels(w * h, 0xff204060)
                        shadow_into(&got, alpha, areas[a], radii[ri], blurs[bi], covered, all())
                        if !same_pixels(got, want) {
                            ok = false
                            println('  shadow case: area', a, 'radius', ri, 'blur', bi, 'covered', hi, 'alpha', ai)
                        }
                        want.deinit()
                        got.deinit()
                        ai += 1
                    }
                    hi += 1
                }
                bi += 1
            }
            ri += 1
        }
        a += 1
    }
    tk.check(ok, 'shadows_blend_their_flat_parts_as_each_pixel_would')
}

fn main() {
    blend_endpoints()
    mix_matches_per_channel()
    span_loops_match_the_single_pixel_functions()
    lerp_matches_per_channel()
    alpha_blending_keeps_premultiplied_pixels()
    blending_adds_up_the_opacity_of_what_is_there()
    div255_exact()
    rect_is_clipped_to_canvas_and_clip()
    stride_padding_is_untouched()
    rounded_corners_are_soft()
    per_corner_radii_and_shadow()
    skipping_what_an_opaque_card_covers_changes_nothing_you_can_see()
    strokes_blend_once_where_they_cross()
    arcs_draw_the_same_any_number_of_turns_around()
    strokes_of_no_length_draw_their_round_ends()
    strokes_that_meet_are_no_heavier_than_one()
    rounded_rect_spans_match_pixel_by_pixel()
    coverage_is_clipped_against_its_own_origin()
    layered_fill_matches_filling_then_drawing_each_rect()
    shadows_blend_their_flat_parts_as_each_pixel_would()
    tk.report('u_canvas')
}
