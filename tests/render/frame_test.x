import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    [u32; 64] px = [0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0]
    var f = r.frame_new(&px[0], 64, 8, 8, 8, 1.0, r.rect_new(0.0, 0.0, 8.0, 8.0), 0xff000000)
    check(f.bounds_rect().w == 8.0 && f.scale_factor() == 1.0, 'frame bounds/scale')
    f.rect(r.rect_new(1.0, 1.0, 2.0, 2.0), r.color_hex(0xff0000))
    check(px[9] == 0xffff0000, 'frame rect fill')
    f.rounded(r.rect_new(4.0, 4.0, 4.0, 4.0), 2.0, r.color_hex(0x00ff00))
    check(px[6 * 8 + 6] == 0xff00ff00, 'rounded center fill')
    [f32; 4] cr = [2.0, 2.0, 2.0, 2.0]
    var cv = r.covered_new(r.irect_new(4, 4, 4, 4), &cr[0])
    check(!cv.area.is_empty(), 'covered from frame helper')
    [u8; 4] red = [255, 0, 0, 255]
    f.pixels(0.0, 0.0, 1, 1, &red[0] as anyptr, 4, r.rect_new(0.0, 0.0, 8.0, 8.0))
    check(px[0] == 0xffff0000, 'frame pixels 1x1')
    [u8; 16] img = [0,255,0,255, 0,255,0,255, 0,255,0,255, 0,255,0,255]
    f.pixels_scaled(r.rect_new(0.0, 0.0, 2.0, 2.0), 2, 2, &img[0] as anyptr, 16, r.rect_new(0.0, 0.0, 8.0, 8.0))
    check(px[0] == 0xff00ff00, 'frame pixels_scaled')
    [r.color_stop_t; 2] stops = [r.color_stop_new(r.color_hex(0xff0000), 0.0), r.color_stop_new(r.color_hex(0x0000ff), 1.0)]
    f.fill_gradient(r.rect_new(0.0, 0.0, 8.0, 2.0), r.corners_all(0.0), r.gradient_linear(90.0), &stops[0], 2, r.rect_new(0.0, 0.0, 8.0, 8.0))
    var r0 = (px[0] >> 16) & 255
    var b0 = px[0] & 255
    var r7 = (px[7] >> 16) & 255
    var b7 = px[7] & 255
    check(r0 > b0 && b7 > r7, 'frame gradient orientation')
    [f32; 8] tri = [1.0, 1.0, 7.0, 1.0, 7.0, 7.0, 1.0, 7.0]
    f.polygon(&tri[0], 4, r.color_hex(0x112233), r.rect_new(0.0, 0.0, 8.0, 8.0))
    check(px[4 * 8 + 4] == 0xff112233, 'frame polygon fill')
    [r.frame_base_rect_t; 1] base_rects = [r.frame_base_rect_t{rect: r.rect_new(0.0, 0.0, 8.0, 8.0), color: r.color_hex(0xaaaaaa)}]
    f.base(&base_rects[0], 1)
    check(px[0] == 0xffaaaaaa, 'frame base surface')
    println('frame tests:', g_pass, 'passed,', g_fail, 'failed')
}
