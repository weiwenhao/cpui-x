import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var def = r.rendering_default()
    check(def.antialias && def.hinting && !def.has_subpixel, 'Rendering::DEFAULT')
    var s = r.text_antialias_system()
    var ras = s.raster(def, true)
    check(ras.kind == r.RASTER_GRAYSCALE, 'System default grayscale')
    var off = r.rendering_t{antialias: false, hinting: true}
    check(s.raster(off, true).kind == r.RASTER_MONOCHROME, 'System aa off monochrome')
    var sub = r.text_antialias_subpixel(r.SUBPIXEL_RGB)
    check(sub.raster(def, true).kind == r.RASTER_SUBPIXEL, 'Subpixel opaque')
    check(sub.raster(def, false).kind == r.RASTER_GRAYSCALE, 'Subpixel transparent falls back grayscale')
    // threshold: >=128 becomes 255 else 0
    [u8; 4] data = [0, 127, 128, 255]
    r.antialias_threshold(&data[0] as anyptr, 4)
    check(data[0] == 0 && data[1] == 0 && data[2] == 255 && data[3] == 255, 'threshold')
    // subpixel mask: one row, 3 stripes.
    [u8; 3] mask = [255, 128, 0]
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var pat = r.placement_t{left: 0, top: 0, width: 1, height: 1}
    var out_at = r.placement_t{}
    var ok = r.subpixel_mask(&mask[0] as anyptr, 3, pat, r.SUBPIXEL_RGB, r.LCD_FILTER_NONE, &out, &out_at)
    check(ok && out.len() == 6, 'subpixel mask output size')
    check(out_at.left == -1 && out_at.width == 2, 'subpixel placement')
    println('antialias tests:', g_pass, 'passed,', g_fail, 'failed')
}
