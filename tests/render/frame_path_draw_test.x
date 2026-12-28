import allocator as ac
import cpui.src.render as r

// Ports of cpui-render's renderer/tests.rs gradients_follow_their_shape_blend_premultiplied_and_dither,
// paths_too_long_to_dash_stroke_solid and paths_of_no_length_draw_their_caps, and checks that
// PathList::draw at an offset draws what the frame draws of the same path moved by it.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn copy_pixels(ptr<r.renderer_software_t> rr):vec<u32> {
    var n = rr.pixels.len()
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var i = 0
    for i < n {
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

fn stop(u32 hex, f32 alpha, f32 at):r.color_stop_t {
    return r.color_stop_new(r.color_hex(hex).alpha(alpha), at)
}

fn gradients(bool path):vec<u32> {
    var rr = r.renderer_software_new(100.0, 60.0, 1.0, r.color_hex(0x000000))
    var f = rr.begin()
    var all = f.bounds_rect()
    var across = r.gradient_linear(90.0)
    // Toward a transparent blue: the middle is half red, with no blue.
    [r.color_stop_t; 2] fade = [stop(0xff0000, 1.0, 0.0), stop(0x0000ff, 0.0, 1.0)]
    var top = r.rect_new(0.0, 0.0, 100.0, 20.0)
    if path {
        var square = r.path_new()
        square.move_to(0.0, 0.0)
        square.line_to(100.0, 0.0)
        square.line_to(100.0, 20.0)
        square.line_to(0.0, 20.0)
        square.close()
        f.fill_path_gradient(square, r.FILL_RULE_NON_ZERO, across, &fade[0], 2, top, all)
    } else {
        f.fill_gradient(top, r.corners_all(0.0), across, &fade[0], 2, all)
    }
    [r.color_stop_t; 2] glow = [stop(0xffffff, 1.0, 0.0), stop(0x000000, 1.0, 1.0)]
    var middle = r.rect_new(0.0, 20.0, 100.0, 20.0)
    f.fill_gradient(middle, r.corners_all(0.0), r.gradient_radial(), &glow[0], 2, all)
    // Up two levels and back down: in between, neighbors differ by a level.
    [r.color_stop_t; 3] faint = [stop(0, 1.0, 0.0), stop(0x020202, 1.0, 0.5), stop(0, 1.0, 1.0)]
    var bottom = r.rect_new(0.0, 40.0, 100.0, 20.0)
    f.fill_gradient(bottom, r.corners_all(0.0), across, &faint[0], 3, all)
    rr.end(true)
    var px = copy_pixels(&rr)
    rr.pixels.deinit()
    return px
}

fn red(u32 p):u32 { return (p >> 16) & 0xff }
fn blue(u32 p):u32 { return p & 0xff }

fn test_gradients_follow_their_shape_blend_premultiplied_and_dither() {
    var px = gradients(false)
    check(red(px[10 * 100]) > 250 && red(px[10 * 100 + 99]) < 5, 'gradient: red to clear across')
    var mid = px[10 * 100 + 50]
    check(red(mid) >= 120 && red(mid) <= 135 && blue(mid) == 0, 'gradient: half red, no blue, in the middle')
    check(blue(px[30 * 100 + 50]) > 240 && blue(px[20 * 100]) < 60, 'gradient: radial brightest at the center')
    check(blue(px[50 * 100 + 50]) == 2, 'gradient: the faint peak')
    var has0 = false
    var has1 = false
    var y = 44
    for y < 48 {
        var x = 10
        for x < 14 {
            var b = blue(px[y * 100 + x])
            if b == 0 { has0 = true }
            if b == 1 { has1 = true }
            x += 1
        }
        y += 1
    }
    check(has0 && has1, 'gradient: dithered between levels')
    // A path filled with a gradient matches the rectangle.
    var by_path = gradients(true)
    check(same(by_path, px), 'gradient: a path filled with a gradient matches the rectangle')
    px.deinit()
    by_path.deinit()
}

fn test_paths_too_long_to_dash_stroke_solid() {
    var rr = r.renderer_software_new(20.0, 20.0, 1.0, r.color_hex(0x000000))
    var f = rr.begin()
    var clip = f.bounds_rect()
    [f32; 2] dashes = [4.0, 4.0]
    [f32; 2] ys = [5.0, 15.0]
    [f32; 2] ends = [20.0, 1000000.0]
    var i = 0
    for i < 2 {
        var path = r.path_new()
        path.move_to(0.0, ys[i])
        path.line_to(ends[i], ys[i])
        var style = r.stroke_style_new(2.0).dash(&dashes[0], 2, 0.0)
        f.stroke_path(path, style, r.color_hex(0xffffff), clip)
        i += 1
    }
    rr.end(true)
    // The first gap, x 4–8.
    check(rr.pixel_at(6, 5) == 0xff000000, 'dash: the first gap')
    check(rr.pixel_at(6, 15) == 0xffffffff, 'dash: too long to dash, solid')
    rr.pixels.deinit()
}

fn test_paths_of_no_length_draw_their_caps() {
    var rr = r.renderer_software_new(30.0, 20.0, 1.0, r.color_hex(0x000000))
    var f = rr.begin()
    var clip = f.bounds_rect()
    [f32; 2] dashes = [4.0, 4.0]
    var round = r.stroke_style_new(4.0).cap(r.LINE_CAP_ROUND)
    [r.stroke_style_t; 3] styles = [round, r.stroke_style_new(4.0), round.dash(&dashes[0], 2, 0.0)]
    [f32; 3] xs = [5.0, 15.0, 25.0]
    var i = 0
    for i < 3 {
        var x = xs[i]
        var path = r.path_new()
        path.move_to(x, 5.0)
        path.line_to(x, 5.0)
        // A subpath beside the point, which stays as it is.
        path.move_to(x - 2.0, 15.0)
        path.line_to(x + 2.0, 15.0)
        f.stroke_path(path, styles[i], r.color_hex(0xffffff), clip)
        i += 1
    }
    rr.end(true)
    // Round caps make a dot, solid or dashed; butt caps nothing.
    check(rr.pixel_at(5, 5) == 0xffffffff && rr.pixel_at(15, 5) == 0xff000000 && rr.pixel_at(25, 5) == 0xffffffff, 'caps: round caps make a dot, butt caps nothing')
    check(rr.pixel_at(5, 15) == 0xffffffff, 'caps: the subpath beside it')
    rr.pixels.deinit()
}

// PathList::draw at (ox, oy) draws what the frame draws of the path moved by (ox, oy).
fn star(f32 ox, f32 oy):r.path_t {
    var p = r.path_new()
    p.move_to(ox + 20.0, oy + 2.0)
    p.line_to(ox + 31.0, oy + 36.0)
    p.line_to(ox + 2.0, oy + 14.0)
    p.line_to(ox + 38.0, oy + 14.0)
    p.line_to(ox + 9.0, oy + 36.0)
    p.close()
    p.move_to(ox + 4.0, oy + 4.0)
    p.cubic_to(ox + 30.0, oy - 6.0, ox + 44.0, oy + 30.0, ox + 12.0, oy + 38.0)
    return p
}

fn list_frame(bool by_list, f32 scale):vec<u32> {
    var rr = r.renderer_software_new(120.0, 60.0, scale, r.color_hex(0xf0f0f0))
    var f = rr.begin()
    var clip = r.rect_new(3.0, 2.0, 110.0, 54.0)
    [r.color_stop_t; 3] stops = [stop(0x2563eb, 1.0, 0.0), stop(0xdc2626, 0.5, 0.6), stop(0x16a34a, 1.0, 1.0)]
    [f32; 3] dashes = [5.0, 3.0, 1.0]
    var style = r.stroke_style_new(2.5).dash(&dashes[0], 3, 1.5).cap(r.LINE_CAP_ROUND)
    f32 ox = 10.5
    f32 oy = 7.25
    if by_list {
        var list = r.path_list_new()
        var at = star(0.0, 0.0)
        var filled = list.fill(at, r.FILL_RULE_EVEN_ODD, r.color_hex(0x7c3aed).alpha(0.8))
        var stroked = list.stroke(at, style, r.color_hex(0x111111))
        var shaded = list.fill_gradient(at, r.FILL_RULE_NON_ZERO, r.gradient_linear(30.0), &stops[0], 3, r.rect_new(0.0, 0.0, 40.0, 40.0))
        list.draw(filled[0], &f, ox, oy, clip)
        list.draw(stroked[0], &f, ox, oy, clip)
        list.draw(shaded[0], &f, ox + 50.0, oy, clip)
    } else {
        var moved = star(ox, oy)
        f.fill_path(moved, r.FILL_RULE_EVEN_ODD, r.color_hex(0x7c3aed).alpha(0.8), clip)
        f.stroke_path(moved, style, r.color_hex(0x111111), clip)
        var right = star(ox + 50.0, oy)
        f.fill_path_gradient(right, r.FILL_RULE_NON_ZERO, r.gradient_linear(30.0), &stops[0], 3, r.rect_new(ox + 50.0, oy, 40.0, 40.0), clip)
    }
    rr.end(true)
    var px = copy_pixels(&rr)
    rr.pixels.deinit()
    return px
}

fn test_path_lists_draw_at_an_offset() {
    [f32; 2] scales = [1.0, 1.5]
    var i = 0
    for i < 2 {
        var a = list_frame(true, scales[i])
        var b = list_frame(false, scales[i])
        var drawn = 0
        var k = 0
        for k < b.len() {
            if b[k] != 0xfff0f0f0 { drawn += 1 }
            k += 1
        }
        check(drawn > 500, 'path list: the paths draw')
        check(same(a, b), 'path list: drawn at an offset as the frame draws the moved paths')
        a.deinit()
        b.deinit()
        i += 1
    }
}

fn main() {
    test_gradients_follow_their_shape_blend_premultiplied_and_dither()
    test_paths_too_long_to_dash_stroke_solid()
    test_paths_of_no_length_draw_their_caps()
    test_path_lists_draw_at_an_offset()
    println('frame_path_draw tests:', g_pass, 'passed,', g_fail, 'failed')
}
