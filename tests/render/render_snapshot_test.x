import allocator as ac
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var px = vec<u32>.alloc(&ac.heap, 0, 4)
    px[0] = 1; px[1] = 2; px[2] = 3; px[3] = 4
    var s = r.snapshot_t{pixels: px, width: 2, height: 2}
    check(s.pixel(0, 0) == 1 && s.pixel(1, 0) == 2 && s.pixel(0, 1) == 3 && s.pixel(1, 1) == 4, 'snapshot row-major pixel access')
    s.pixels.deinit()
    println('render_snapshot tests:', g_pass, 'passed,', g_fail, 'failed')
}
