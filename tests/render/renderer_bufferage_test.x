import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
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

fn paint_pair(ptr<r.frame_t> f, int frame):void {
    var full = (*f).bounds_rect()
    (*f).rect(full, r.color_hex(0xaa0000))
    if frame >= 1 { (*f).rect(r.rect_new(4.0 as f32, 4.0 as f32, 8.0 as f32, 8.0 as f32), r.color_hex(0x00aa00)) }
    if frame >= 2 { (*f).rect(r.rect_new(16.0 as f32, 8.0 as f32, 8.0 as f32, 8.0 as f32), r.color_hex(0x0000aa)) }
    if frame >= 3 { (*f).rect(r.rect_new(2.0 as f32, 16.0 as f32, 8.0 as f32, 4.0 as f32), r.color_hex(0xaaaa00)) }
}

fn main() {
    // Single-buffer age-1 path is the reference for the same four-frame
    // sequence on a three-buffer image target.
    var a = r.renderer_software_new(32.0 as f32, 24.0 as f32, 1.0 as f32, r.color_hex(0x000000))
    var b = r.renderer_software_with_buffers(32.0 as f32, 24.0 as f32, 1.0 as f32, r.color_hex(0x000000), 3)
    var frame = 0
    for frame < 4 {
        if frame == 1 { a.state.damage_next_frame(r.rect_new(4.0 as f32, 4.0 as f32, 8.0 as f32, 8.0 as f32)); b.state.damage_next_frame(r.rect_new(4.0 as f32, 4.0 as f32, 8.0 as f32, 8.0 as f32)) }
        if frame == 2 { a.state.damage_next_frame(r.rect_new(16.0 as f32, 8.0 as f32, 8.0 as f32, 8.0 as f32)); b.state.damage_next_frame(r.rect_new(16.0 as f32, 8.0 as f32, 8.0 as f32, 8.0 as f32)) }
        if frame == 3 { a.state.damage_next_frame(r.rect_new(2.0 as f32, 16.0 as f32, 8.0 as f32, 4.0 as f32)); b.state.damage_next_frame(r.rect_new(2.0 as f32, 16.0 as f32, 8.0 as f32, 4.0 as f32)) }
        var fa = a.begin()
        paint_pair(&fa, frame)
        a.end(true)
        var fb = b.begin()
        paint_pair(&fb, frame)
        b.end(true)
        if frame < 3 {
            check(same_pixels(a.pixels, b.pixels), 'multi-buffer frame matches single-buffer reference before age history')
        }
        frame += 1
    }
    check(b.last_partial, 'three-buffer frame 3 uses bufferage partial plan')
    check(a.last_partial, 'single-buffer frame 3 uses age-1 partial plan')
    check(same_pixels(a.pixels, b.pixels), 'three-buffer age-3 result equals sequential single-buffer result')
    check(a.serial == 4 as u64 && b.serial == 4 as u64, 'multi-buffer serial advances once per painted frame')
    check(b.buffer_last == 1, 'three-buffer rotation selects next logical buffer')

    // First multi-buffer draw paints the next buffer, not the untouched
    // buffer 0; snapshot therefore changes on the first draw.
    var c = r.renderer_software_with_buffers(8.0 as f32, 8.0 as f32, 1.0 as f32, r.color_hex(0x000000), 3)
    var f = c.begin()
    f.rect(f.bounds_rect(), r.color_hex(0xffffff))
    c.end(true)
    check(c.pixel_at(1, 1) == 0xffffffff, 'first rotated buffer snapshot painted')
    check(c.buffer_last == 1, 'with_buffers starts at buffer 1 like CPUI Images')

    println('renderer_bufferage tests:', g_pass, 'passed,', g_fail, 'failed')
}
