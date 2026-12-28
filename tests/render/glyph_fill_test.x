import allocator as ac
import cpui.src.font.{outline_close, outline_command_t, outline_cubic, outline_glyph_make, outline_line, outline_move, outline_quad}
import cpui.src.render as r

// Random outlines, those of small ones added up in a grid (zeno_small.x) and those of large ones not: each has to be the
// mask that zeno's way of filling gives, byte for byte.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

u32 g_seed = 2463534242
fn below(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 17)
    g_seed = g_seed ^ (g_seed << 5)
    return (g_seed as int) % n
}

// From -size / 4 on, often a whole pixel or one of a few places, so that lines stand upright, lie or meet corners.
fn place(int size):f32 {
    var at = (below(size) - size / 4) as f32
    var how = below(4)
    if how == 0 { return at }
    if how == 1 { return (size / 2) as f32 }
    return at + below(16) as f32 * 0.0625
}

fn main() {
    var differ = 0
    var small = 0
    var round = 0
    for round < 3000 {
        round += 1
        var size = 2 + below(24)
        if round % 10 == 0 { size = 60 + below(90) }
        var commands = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
        var path = r.path_new()
        var parts = 1 + below(3)
        var p = 0
        for p < parts {
            p += 1
            var x = place(size)
            var y = place(size)
            commands.push(outline_move(x, 0.0 - y))
            path.move_to(x, y)
            var n = 1 + below(12)
            var i = 0
            for i < n {
                i += 1
                [f32; 6] at = [place(size), place(size), place(size), place(size), place(size), place(size)]
                var kind = below(3)
                if kind == 0 {
                    commands.push(outline_line(at[0], 0.0 - at[1]))
                    path.line_to(at[0], at[1])
                } else if kind == 1 {
                    commands.push(outline_quad(at[0], 0.0 - at[1], at[2], 0.0 - at[3]))
                    path.quad_to(at[0], at[1], at[2], at[3])
                } else {
                    commands.push(outline_cubic(at[0], 0.0 - at[1], at[2], 0.0 - at[3], at[4], 0.0 - at[5]))
                    path.cubic_to(at[0], at[1], at[2], at[3], at[4], at[5])
                }
            }
            commands.push(outline_close())
            path.close()
        }
        var got = r.outline_rasterize(outline_glyph_make(commands, 1.0), r.outline_raster_params_default(1.0))
        if got.status != r.OUTLINE_RASTER_OK { continue }
        var w = got.sprite.width as int
        var h = got.sprite.height as int
        if w * h < 2000 { small += 1 }
        // The same path moved to the corner of the mask.
        var moved = r.path_new()
        var left = got.sprite.left as f32
        var bottom = (got.sprite.top as int - h) as f32
        var k = 0
        for k < path.points.len() {
            path.points[k].x = path.points[k].x - left
            path.points[k].y = path.points[k].y - bottom
            k += 1
        }
        moved = path
        var want = vec<u8>.alloc(&ac.heap, 0 as u8, w * h)
        r.zeno_fill_path_mask_up(moved, w, h, r.ZENO_FILL_NON_ZERO, &want[0])
        k = 0
        var same = got.sprite.data.len() == w * h
        for k < w * h && same {
            if got.sprite.data[k] != want[k] { same = false }
            k += 1
        }
        if !same { differ += 1 }
        want.deinit()
        got.sprite.data.deinit()
    }
    if differ > 0 { println('of', round, 'outlines differ:', differ) }
    check(differ == 0, 'an outline has the mask of zeno')
    check(small > 1500, 'most outlines are small')
    println('glyph_fill_test:', g_pass, 'passed,', g_fail, 'failed')
}
