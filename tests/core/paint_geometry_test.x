import cpui.src.core
import cpui.src.font.{text_metrics_t}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(core.paint_round_half_up(0.5) == 1.0 && core.paint_round_half_up(0.49) == 0.0 && core.paint_round_half_up(-0.5) == 0.0, 'round_half_up')
    check(core.paint_line_width(1.0, 2.0) == 1.0 && core.paint_line_width(0.1, 1.0) == 1.0, 'line_width physical pixel')
    var px = core.paint_pixels(r.rect_new(0.25, 0.25, 10.25, 5.25), 1.0)
    check(px[0] == 0 && px[1] == 0 && px[2] == 11 && px[3] == 6, 'pixels rounded edges')
    var cp = core.paint_clip_pixels(r.rect_new(0.25, 0.25, 10.25, 5.25), 1.0)
    check(cp[0] == 0 && cp[1] == 0 && cp[2] == 11 && cp[3] == 6, 'clip_pixels covers')
    check(core.paint_clip_pixels(r.rect_new(0.0, 0.0, 0.0, 4.0), 1.0)[2] == 0, 'clip_pixels empty')
    var m = text_metrics_t{ascent: 10.0, descent: 3.0, cap_height: 8.0, x_height: 6.0, cell: 8.0}
    check(core.paint_baseline_in(m, 20.0) == 14.0, 'baseline_in cap-height centering')
    var m2 = text_metrics_t{ascent: 10.0, descent: 3.0, cap_height: 0.0}
    check(core.paint_baseline_in(m2, 20.0) == 13.5, 'baseline_in fallback')
    var st = core.style_column()
    var stb = core.style_column().border(1.0, r.color_hex(0))
    var rect = r.rect_new(0.25, 0.25, 10.0, 5.0)
    check(core.paint_boxed(st, rect, 1.0).x == 0.25 && core.paint_boxed(stb, rect, 1.0).x == 0.0, 'boxed snaps only bordered')
    println('core_paint_geometry tests:', g_pass, 'passed,', g_fail, 'failed')
}
