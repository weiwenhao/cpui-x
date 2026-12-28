import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.002 }

fn main() {
    var ramp = r.gradient_ramp_t{}
    [r.color_stop_t; 2] stops = [r.color_stop_new(r.color_hex(0x000000), 0.0), r.color_stop_new(r.color_hex(0xffffff), 1.0)]
    r.gradient_fill_ramp(&ramp, &stops[0], 2, 1.0)
    check(ramp.fine[0] == 65280 && ramp.fine[4] == 65280 && ramp.fine[1020] == 65280, 'ramp endpoints alpha')
    check(ramp.fine[1] == 0 && ramp.fine[1021] == 65280, 'ramp endpoints red')
    // Interpolated in linear light: halfway from black to white is sRGB ~0.735, not 0.5.
    var mid = ramp.fine[128 * 4 + 1] >> 8
    check(mid >= 186 && mid <= 189, 'ramp midpoint in linear light')
    // gradient.rs ramp_interpolates_in_linear_srgb_space: halfway from red to green is ~188 each.
    [r.color_stop_t; 2] hues = [r.color_stop_new(r.color_hex(0xff0000), 0.0), r.color_stop_new(r.color_hex(0x00ff00), 1.0)]
    var table = r.gradient_ramp_t{}
    r.gradient_fill_ramp(&table, &hues[0], 2, 1.0)
    var red = table.fine[128 * 4 + 1] >> 8
    var green = table.fine[128 * 4 + 2] >> 8
    var blue = table.fine[128 * 4 + 3] >> 8
    check(red >= 185 && red <= 191 && green >= 185 && green <= 191 && blue == 0, 'ramp interpolates in linear sRGB space')
    // empty stops => transparent
    var empty = r.gradient_ramp_t{}
    r.gradient_fill_ramp(&empty, &stops[0], 0, 1.0)
    check(empty.fine[3] == 0 && empty.fine[0] == 0, 'ramp no stops transparent')
    // opacity ink scales alpha
    var faded = r.gradient_ramp_t{}
    r.gradient_fill_ramp(&faded, &stops[0], 2, 0.5)
    check(faded.fine[255 * 4] > 32000 && faded.fine[255 * 4] < 33500, 'ramp ink opacity')
    // linear 90deg runs left to right
    var area = r.rect_new(10.0, 10.0, 200.0, 12.0)
    var layout = r.gradient_layout_new(r.gradient_linear(90.0), area)
    var i0 = r.gradient_layout_index(layout, 10.0, 16.0)
    var i1 = r.gradient_layout_index(layout, 210.0, 16.0)
    check(i0 < 4 && i1 > 251, 'linear 90 index endpoints')
    var layout180 = r.gradient_layout_new(r.gradient_linear(180.0), area)
    var t0 = r.gradient_layout_index(layout180, 100.0, 10.0)
    var t1 = r.gradient_layout_index(layout180, 100.0, 22.0)
    check(t0 < 4 && t1 > 251, 'linear 180 top-to-bottom')
    var radial = r.gradient_layout_new(r.gradient_radial(), area)
    var rc = r.gradient_layout_index(radial, 110.0, 16.0)
    check(rc < 4, 'radial center index 0')
    // dither is in 0..255 per channel and returns ARGB
    var d = r.gradient_dither(ramp, 128, 1, 2)
    check((d >> 24) == 255 && ((d >> 16) & 255) > 127, 'dither packed ARGB')
    println('gradient tests:', g_pass, 'passed,', g_fail, 'failed')
}
