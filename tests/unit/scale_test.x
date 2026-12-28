import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui-render/src/scale.rs tests.

fn upscaling_interpolates_bilinearly_without_darkening_transparent_edges() {
    // Two pixels side by side: opaque white and transparent black.
    [u8; 8] src = [255, 255, 255, 255, 0, 0, 0, 0]
    var out = r.scale_rgba(&src[0] as anyptr, 2, 0, 0, 2, 1, 4, 1)
    [u8; 16] want = [255, 255, 255, 255, 255, 255, 255, 191, 255, 255, 255, 64, 0, 0, 0, 0]
    // x=0: center of the white pixel; x=1: 75% alpha, still pure white (no dark halo); x=2: 25%
    // alpha, still pure white; x=3: center of the transparent pixel.
    var same = out.len() == 16
    var i = 0
    for same && i < 16 {
        if out[i] != want[i] { same = false }
        i += 1
    }
    tk.check(same, 'upscaling_interpolates_bilinearly_without_darkening_transparent_edges')
}

fn main() {
    upscaling_interpolates_bilinearly_without_darkening_transparent_edges()
    tk.report('u_scale')
}
