import cpui.render as r
import cpui.testkit as tk
import allocator as ac
import libc

// Port of cpui-render/src/draw/frame/effects/tests.rs: fades, captures and checkerboards
// (render/frame_effects.x).

fn renderer(f32 width, f32 height):r.renderer_software_t {
    return r.renderer_software_new(width, height, 1.0, r.color_hex(0x000000))
}

fn copy(ptr<r.renderer_software_t> rr):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, rr.pixels.len())
    var i = 0
    for i < rr.pixels.len() {
        out[i] = rr.pixels[i]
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

fn checker(f32 cell):vec<u32> {
    var first = r.color_hex(0xff0000).alpha(0.5)
    var second = r.color_hex(0x0000ff).alpha(0.5)
    var rr = renderer(8.0, 8.0)
    var f = rr.begin()
    f.checker(r.rect_new(-2.0, -2.0, 12.0, 12.0), cell, first, second, r.rect_new(2.0, 2.0, 4.0, 4.0))
    rr.end(true)
    return copy(&rr)
}

// However large or small its squares, a translucent checkerboard draws them as the opaque one
// does: from a pixel wide to as wide as the area.
fn translucent_checker_squares_are_at_least_a_pixel_and_at_most_the_area() {
    var first = r.color_hex(0xff0000).alpha(0.5)
    var second = r.color_hex(0x0000ff).alpha(0.5)
    var area = r.rect_new(-2.0, -2.0, 12.0, 12.0)
    var clip = r.rect_new(2.0, 2.0, 4.0, 4.0)
    var rr = renderer(8.0, 8.0)
    var f = rr.begin()
    f.rect_clipped(area, r.corners_t{}, second, clip)
    f.rect_clipped(area, r.corners_t{}, first, clip)
    rr.end(true)
    var one_square = copy(&rr)
    f32 zero = 0.0
    if one_square.len() == 0 { zero = 1.0 }
    f32 inf = 1.0 / zero
    tk.check(same(checker(inf), one_square), 'translucent checker: an infinite cell is one square')
    var pixels = checker(1.0)
    f32 nan = zero / zero
    [f32; 4] cells = [0.01, 0.0, -1.0, nan]
    var k = 0
    for k < 4 {
        tk.check(same(checker(cells[k]), pixels), tk.cat('translucent checker: a pixel at least, case ', tk.itoa(k)))
        k += 1
    }
}

fn draw_half(r.rect_t rect):vec<u32> {
    var first = r.color_hex(0xff0000)
    var second = r.color_hex(0x0000ff)
    var rr = renderer(8.0, 8.0)
    var f = rr.begin()
    var clip = r.rect_new(2.0, 2.0, 4.0, 4.0)
    f.with_opacity(0.5, fn(ptr<r.frame_t> frame) {
        frame.checker(rect, 2.0, first, second, clip)
    })
    rr.end(true)
    return copy(&rr)
}

// A translucent checkerboard draws only the squares inside the clip, colored by their place in
// the whole rectangle.
fn translucent_checkers_draw_only_the_visible_cells() {
    // Two squares above and left of the clip: (2, 2) is in row 2, column 2, so `first`.
    var pixels = draw_half(r.rect_new(-2.0, -2.0, 12.0, 12.0))
    // `second` covers the rectangle and `first` goes on top, so only `first` squares are red.
    var red = pixels[2 * 8 + 2] & 0xffffff
    var blue = pixels[2 * 8 + 4] & 0xffffff
    tk.check((red >> 16) > 0, 'visible cells: red')
    tk.check((blue & 0xff) > 0 && (blue >> 16) == 0, 'visible cells: blue')
    tk.check((pixels[4 * 8 + 4] & 0xffffff) == red && (pixels[4 * 8 + 2] & 0xffffff) == blue, 'visible cells: alternate')
    tk.check((pixels[2 * 8 + 1] & 0xffffff) == 0 && (pixels[2 * 8 + 6] & 0xffffff) == 0 && (pixels[6 * 8 + 2] & 0xffffff) == 0, 'visible cells: nothing outside the clip')
    // A rectangle of about a hundred million squares draws the same, at once.
    var huge = r.rect_new(-20002.0, -20002.0, 40012.0, 40012.0)
    tk.check(same(draw_half(huge), pixels), 'visible cells: a huge rectangle draws the same')
}

fn fading_toward_a_backdrop_keeps_overlaps_opaque() {
    var rr = renderer(4.0, 1.0)
    var f = rr.begin()
    f.with_fade(r.color_hex(0xffffff), 0.5, fn(ptr<r.frame_t> frame) {
        frame.rect(r.rect_new(0.0, 0.0, 2.0, 1.0), r.color_hex(0x000000))
        frame.rect(r.rect_new(1.0, 0.0, 2.0, 1.0), r.color_hex(0x000000))
    })
    rr.end(true)
    // Halfway from white to black, overlap included; outside stays black.
    var grey = rr.pixels[0] & 0xff
    var d = grey - 128
    if grey < 128 { d = 128 - grey }
    tk.check(d <= 1, 'fade: halfway')
    tk.check(rr.pixels[1] == rr.pixels[0] && rr.pixels[2] == rr.pixels[0], 'fade: the overlap is the same')
    tk.check((rr.pixels[3] & 0xffffff) == 0, 'fade: outside stays black')
}

fn captures_restore_where_they_were_taken() {
    var rr = renderer(6.0, 2.0)
    var f = rr.begin()
    var card = r.rect_new(1.0, 0.0, 2.0, 2.0)
    f.rect(card, r.color_hex(0x2040ff))
    var saved = r.capture_new()
    f.capture_into(card, &saved)
    tk.check(saved.covers(card, 1.0), 'capture: covers the card')
    f.rect(f.bounds_rect(), r.color_hex(0x000000))
    f.restore(&saved, r.color_hex(0x000000).alpha(0.0))
    rr.end(true)
    var ok = (rr.pixels[0] & 0xffffff) == 0 && (rr.pixels[1] & 0xffffff) == 0x2040ff && (rr.pixels[2] & 0xffffff) == 0x2040ff
    ok = ok && (rr.pixels[3] & 0xffffff) == 0 && (rr.pixels[4] & 0xffffff) == 0 && (rr.pixels[5] & 0xffffff) == 0
    tk.check(ok, 'capture: restored where it was taken')
}

fn main() {
    translucent_checker_squares_are_at_least_a_pixel_and_at_most_the_area()
    translucent_checkers_draw_only_the_visible_cells()
    fading_toward_a_backdrop_keeps_overlaps_opaque()
    captures_restore_where_they_were_taken()
    tk.report('u_frame_effects')
}
