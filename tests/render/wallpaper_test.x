import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    [u8; 8] img = [255,0,0,255, 0,0,255,255]
    var w = r.wallpaper_new(2, 1, &img[0] as anyptr, 8, 0.5, r.WALLPAPER_FIT_FILL)
    check(w.ok && w.value.width == 2 && w.value.height == 1, 'Wallpaper::new')
    check(w.value.keep() == 0.5, 'Wallpaper keep')
    var sz = w.value.size()
    check(sz[0] == 2 && sz[1] == 1, 'Wallpaper size')
    var m = w.value.map(2, 1, 1.0)
    check(m.xs.len() == 2 && m.ys.len() == 1 && m.x0 == 0 && m.x1 == 2 && m.y0 == 0 && m.y1 == 1, 'Wallpaper map fill')
    check(m.xs[0] == 0 && m.xs[1] == 1 && m.ys[0] == 0, 'Wallpaper map indices')
    // premultiplied opacity: red 255*128>>8 = 127 in top byte
    check((w.value.px[0] >> 16) == 127, 'Wallpaper new premultiplies by opacity')
    var bad = r.wallpaper_new(2, 1, &img[0] as anyptr, 4, 0.5, r.WALLPAPER_FIT_FILL)
    check(!bad.ok, 'Wallpaper new rejects short rgba')
    var zero = r.wallpaper_new(0, 1, &img[0] as anyptr, 8, 0.5, r.WALLPAPER_FIT_FILL)
    check(!zero.ok, 'Wallpaper new rejects empty size')
    println('wallpaper tests:', g_pass, 'passed,', g_fail, 'failed')
}
