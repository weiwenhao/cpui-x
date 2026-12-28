import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui-render/src/gradient.rs tests.

fn ramp_interpolates_in_linear_srgb_space() {
    [r.color_stop_t; 2] stops = [r.color_stop_new(r.color_hex(0xff0000), 0.0), r.color_stop_new(r.color_hex(0x00ff00), 1.0)]
    var table = r.gradient_ramp_t{}
    r.gradient_fill_ramp(&table, &stops[0], 2, 1.0)
    // Midpoint between pure red and pure green in linear light is ~188 (not 128 in sRGB).
    var mid = (r.GRADIENT_RAMP / 2) * 4
    var red = (table.fine[mid + 1] >> 8) as int
    var green = (table.fine[mid + 2] >> 8) as int
    var blue = (table.fine[mid + 3] >> 8) as int
    tk.check(red >= 185 && red <= 191, tk.cat('ramp_interpolates_in_linear_srgb_space: r ', tk.itoa(red)))
    tk.check(green >= 185 && green <= 191, tk.cat('ramp_interpolates_in_linear_srgb_space: g ', tk.itoa(green)))
    tk.check(blue == 0, 'ramp_interpolates_in_linear_srgb_space: b')
}

fn main() {
    ramp_interpolates_in_linear_srgb_space()
    tk.report('u_gradient')
}
