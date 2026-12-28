import allocator as ac
import cpui.src.font.{
    LCD_FILTER_NONE, RASTER_GRAYSCALE, RASTER_MONOCHROME, RASTER_SUBPIXEL, SUBPIXEL_RGB, antialias_threshold,
    placement_t, rendering_default, rendering_t, subpixel_mask, text_antialias_subpixel, text_antialias_system,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var def = rendering_default()
    check(def.antialias && def.hinting && !def.has_subpixel, 'Rendering::DEFAULT')
    var s = text_antialias_system()
    var ras = s.raster(def, true)
    check(ras.kind == RASTER_GRAYSCALE, 'System default grayscale')
    var off = rendering_t{antialias: false, hinting: true}
    check(s.raster(off, true).kind == RASTER_MONOCHROME, 'System aa off monochrome')
    var sub = text_antialias_subpixel(SUBPIXEL_RGB)
    check(sub.raster(def, true).kind == RASTER_SUBPIXEL, 'Subpixel opaque')
    check(sub.raster(def, false).kind == RASTER_GRAYSCALE, 'Subpixel transparent falls back grayscale')
    // threshold: >=128 becomes 255 else 0
    [u8; 4] data = [0, 127, 128, 255]
    antialias_threshold(&data[0] as anyptr, 4)
    check(data[0] == 0 && data[1] == 0 && data[2] == 255 && data[3] == 255, 'threshold')
    // subpixel mask: one row, 3 stripes.
    [u8; 3] mask = [255, 128, 0]
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var pat = placement_t{left: 0, top: 0, width: 1, height: 1}
    var out_at = placement_t{}
    var ok = subpixel_mask(&mask[0] as anyptr, 3, pat, SUBPIXEL_RGB, LCD_FILTER_NONE, &out, &out_at)
    check(ok && out.len() == 6, 'subpixel mask output size')
    check(out_at.left == -1 && out_at.width == 2, 'subpixel placement')
    println('antialias tests:', g_pass, 'passed,', g_fail, 'failed')
}
