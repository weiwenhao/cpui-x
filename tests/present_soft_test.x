import cpui.render as render
import cpui.testkit as tk

// Port of cpui-render/src/present/soft/tests.rs.

// The presented rectangles as (x, y, width, height) words; empty for the whole buffer.
fn presented(bool has, [render.irect_t; 3] rects, int n):(int, [render.irect_t; 3]) {
    var region = render.region_empty()
    var i = 0
    for i < n {
        region.add(rects[i])
        i += 1
    }
    [render.irect_t; 3] out = []
    var count = render.present_damage(has, region, 800, 600, &out)
    return (count, out)
}

fn same(render.irect_t r, int x, int y, int w, int h):bool {
    return r.x0 as int == x && r.y0 as int == y && r.width() == w && r.height() == h
}

fn only_the_painted_area_is_presented() {
    [render.irect_t; 3] rects = []
    rects[0] = render.irect_new(10, 20, 2, 16)
    var (n, out) = presented(true, rects, 1)
    tk.check(n == 1 && same(out[0], 10, 20, 2, 16), 'only the painted area is presented')
}

fn distant_changes_are_presented_apart() {
    [render.irect_t; 3] rects = []
    rects[0] = render.irect_new(10, 20, 2, 16)
    rects[1] = render.irect_new(700, 500, 24, 24)
    var (n, out) = presented(true, rects, 2)
    tk.check(n == 2, 'distant changes: two rects')
    var caret = same(out[0], 10, 20, 2, 16) || same(out[1], 10, 20, 2, 16)
    var spinner = same(out[0], 700, 500, 24, 24) || same(out[1], 700, 500, 24, 24)
    tk.check(caret && spinner, 'distant changes are presented apart')
}

fn the_presented_area_stays_inside_the_buffer() {
    [render.irect_t; 3] rects = []
    rects[0] = render.irect_new(790, -5, 30, 15)
    var (n, out) = presented(true, rects, 1)
    tk.check(n == 1 && same(out[0], 790, 0, 10, 10), 'the presented area stays inside the buffer')
}

fn a_whole_or_empty_paint_presents_everything() {
    // A whole repaint, a frame the system asked for, and an area outside the buffer.
    [render.irect_t; 3] rects = []
    var (a, a_out) = presented(false, rects, 0)
    tk.check(a == 0, 'a whole repaint presents everything')
    var (b, b_out) = presented(true, rects, 0)
    tk.check(b == 0, 'an empty paint presents everything')
    rects[0] = render.irect_new(900, 0, 10, 10)
    var (c, c_out) = presented(true, rects, 1)
    tk.check(c == 0, 'a paint outside the buffer presents everything')
}

fn main() {
    only_the_painted_area_is_presented()
    distant_changes_are_presented_apart()
    the_presented_area_stays_inside_the_buffer()
    a_whole_or_empty_paint_presents_everything()
    tk.report('present_soft')
}
