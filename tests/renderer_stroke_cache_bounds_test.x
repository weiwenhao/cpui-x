import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn main() {
    var bg = r.color_hex(0x101010)
    var red = r.color_hex(0xff0000)
    var rr = r.renderer_software_new(64.0 as f32, 48.0 as f32, 1.0 as f32, bg)

    // Cache miss -> rasterize; second identical frame hits the same entry.
    var f = rr.begin()
    var line = r.stroke_line(6.0 as f32, 10.0 as f32, 18.0 as f32, 10.0 as f32)
    f.stroke(&line, 1, 3.0 as f32, red, f.bounds_rect())
    rr.end(true)
    check(r.renderer_stroke_cache_new_len(&rr.strokes) == 1, 'first small stroke enters cache')
    check(rr.pixel_at(12, 10) == 0xffff0000, 'cached stroke first frame pixels')

    f = rr.begin()
    f.stroke(&line, 1, 3.0 as f32, red, f.bounds_rect())
    rr.end(true)
    check(r.renderer_stroke_cache_new_len(&rr.strokes) == 1, 'identical stroke hits cache (no new entry)')
    check(rr.pixel_at(12, 10) == 0xffff0000, 'cached stroke second frame pixels')

    // Whole-pixel translation: key is relative to area origin, so it hits and
    // the stored mask is placed at the new origin.
    f = rr.begin()
    var line2 = r.stroke_line(10.0 as f32, 10.0 as f32, 22.0 as f32, 10.0 as f32)
    f.stroke(&line2, 1, 3.0 as f32, red, f.bounds_rect())
    rr.end(true)
    check(r.renderer_stroke_cache_new_len(&rr.strokes) == 1, 'translated whole-pixel stroke reuses cache entry')
    check(rr.pixel_at(16, 10) == 0xffff0000, 'translated cache mask drawn at new origin')

    // Different width -> different key -> new entry.
    f = rr.begin()
    f.stroke(&line, 1, 4.0 as f32, red, f.bounds_rect())
    rr.end(true)
    check(r.renderer_stroke_cache_new_len(&rr.strokes) == 2, 'different width adds a cache entry')

    // Larger than STROKE_CACHE_MAX_PIXELS (4096): direct rasterization, no entry.
    f = rr.begin()
    var huge = r.stroke_circle(30.0 as f32, 30.0 as f32, 40.0 as f32)
    f.stroke(&huge, 1, 4.0 as f32, red, f.bounds_rect())
    rr.end(true)
    check(r.renderer_stroke_cache_new_len(&rr.strokes) == 2, 'oversized stroke bypasses cache')
    var painted = false
    var i = 0
    for i < rr.pixels.len() {
        if rr.pixels[i] != 0xff101010 { painted = true; break }
        i += 1
    }
    check(painted, 'oversized stroke still rasterizes directly visible pixels')

    // CPUI raster_bounds MAX_COORDINATE guard: far-away paths draw nothing.
    var rr2 = r.renderer_software_new(32.0 as f32, 32.0 as f32, 1.0 as f32, bg)
    f = rr2.begin()
    var far = r.path_new()
    far.move_to(8000001.0 as f32, 4.0 as f32)
    far.line_to(8000020.0 as f32, 4.0 as f32)
    far.line_to(8000020.0 as f32, 20.0 as f32)
    far.close()
    f.fill_path(far, r.FILL_RULE_NON_ZERO, red, f.bounds_rect())
    rr2.end(true)
    check(rr2.pixel_at(1, 1) == 0xff101010, 'fill_path far control coordinate is rejected by finite guard')

    f = rr2.begin()
    var farl = r.path_new()
    farl.move_to(-9000000.0 as f32, 4.0 as f32)
    farl.line_to(-9000001.0 as f32, 20.0 as f32)
    farl.line_to(10.0 as f32, 20.0 as f32)
    var st = r.stroke_style_new(2.0 as f32)
    f.stroke_path(farl, st, red, f.bounds_rect())
    rr2.end(true)
    check(rr2.pixel_at(1, 1) == 0xff101010, 'stroke_path far control coordinate is rejected by finite guard')

    // Bare frame_new has no stroke cache and still draws via the direct path.
    [u32; 256] px = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    var bare = r.frame_new(&px[0], 256, 16, 16, 16, 1.0 as f32, r.rect_new(0.0 as f32, 0.0 as f32, 16.0 as f32, 16.0 as f32), 0xff101010 as u32)
    var bl = r.stroke_line(2.0 as f32, 8.0 as f32, 14.0 as f32, 8.0 as f32)
    bare.stroke(&bl, 1, 2.0 as f32, red, bare.bounds_rect())
    check(px[8 * 16 + 8] == 0xffff0000, 'bare frame_new draws stroke through direct zeno path')

    println('renderer_stroke_cache_bounds tests:', g_pass, 'passed,', g_fail, 'failed')
}
