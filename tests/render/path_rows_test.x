import allocator as ac
import cpui.src.render as r

// Random paths, many of them as busy as a chart: what is drawn, and a mask made a few rows at a time, have to be a mask
// large enough for all of the path, byte for byte.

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

const AROUND = 48

// From -AROUND to size + AROUND, often a whole pixel.
fn place(int size):f32 {
    var at = (below(size + 2 * AROUND) - AROUND) as f32
    if below(3) == 0 { return at }
    return at + below(8) as f32 * 0.125
}

fn random_path(int w, int h):r.path_t {
    var path = r.path_new()
    var parts = 1 + below(3)
    var p = 0
    for p < parts {
        p += 1
        path.move_to(place(w), place(h))
        var chart = below(2) == 0
        var n = 2 + below(80)
        var i = 0
        var x = 0.0 as f32
        for i < n {
            i += 1
            if chart {
                // One step to the right after another.
                x += below(5) as f32 + 0.5
                path.line_to(x, place(h))
            } else if below(6) == 0 {
                path.quad_to(place(w), place(h), place(w), place(h))
            } else {
                path.line_to(place(w), place(h))
            }
        }
        if below(2) == 0 { path.close() }
    }
    return path
}

fn main() {
    var raster = r.zeno_raster_scratch_new()
    var rows_differ = 0
    var drawn_differ = 0
    var round = 0
    for round < 600 {
        round += 1
        var w = 1 + below(210)
        var h = 1 + below(90)
        var path = random_path(w, h)
        var fill = r.ZENO_FILL_NON_ZERO
        var rule = r.FILL_RULE_NON_ZERO
        if round % 5 == 0 {
            fill = r.ZENO_FILL_EVEN_ODD
            rule = r.FILL_RULE_EVEN_ODD
        }
        var wide = w + 2 * AROUND + 400
        var tall = h + 2 * AROUND + 2
        var all = vec<u8>.alloc(&ac.heap, 0 as u8, wide * tall)
        r.zeno_fill_path_mask(path, 1.0 as f32, AROUND as f32, AROUND as f32, wide, tall, fill, &all[0])

        var part = vec<u8>.alloc(&ac.heap, 0 as u8, w * h)
        var from = 0
        for from < h {
            var count = 1 + below(20)
            if count > h - from { count = h - from }
            r.zeno_fill_path_mask_rows(&raster, path, 1.0 as f32, 0.0 as f32, -(from as f32), w, count, w, fill, &part[from * w], false)
            from += count
        }

        var px = vec<u32>.alloc(&ac.heap, 0xff000000 as u32, w * h)
        var f = r.frame_new(&px[0], w * h, w, h, w, 1.0 as f32, r.rect_new(0.0 as f32, 0.0 as f32, w as f32, h as f32), 0xff000000)
        f.fill_path(path, rule, r.color_hex(0xffffff), f.bounds)

        var i = 0
        var rows_ok = true
        var drawn_ok = true
        for i < w * h {
            var want = all[(i / w + AROUND) * wide + i % w + AROUND] as u32
            if part[i] as u32 != want { rows_ok = false }
            if px[i] != 0xff000000 + want * 0x010101 { drawn_ok = false }
            i += 1
        }
        if !rows_ok { rows_differ += 1 }
        if !drawn_ok { drawn_differ += 1 }
        all.deinit()
        part.deinit()
        px.deinit()
    }
    if rows_differ + drawn_differ > 0 { println('of', round, 'paths differ: a few rows at a time', rows_differ, 'drawn', drawn_differ) }
    check(rows_differ == 0, 'a mask a few rows at a time is the whole one')
    check(drawn_differ == 0, 'a path drawn is its mask')
    println('path_rows_test:', g_pass, 'passed,', g_fail, 'failed')
}
