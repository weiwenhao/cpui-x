import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var win = r.rect_new(0.0, 0.0, 300.0, 200.0)
    var anchor = r.rect_new(10.0, 10.0, 50.0, 20.0)
    var size = r.rect_new(0.0, 0.0, 60.0, 30.0)
    var below = core.layout_float_origin(core.place_below(anchor), size, 0.0, 0.0, win)
    check(below.x == 10.0 && below.y == 34.0, 'below placement')
    var lowanchor = r.rect_new(10.0, 150.0, 50.0, 20.0)
    var above = core.layout_float_origin(core.place_below(lowanchor), size, 0.0, 0.0, win)
    check(above.y == 116.0, 'below flips above when no room')
    var center = core.layout_float_origin(core.place_center(), size, 0.0, 0.0, win)
    check(center.x == 120.0 && center.y == 85.0, 'center placement')
    var fill = core.layout_float_origin(core.place_fill(), size, 1.0, 2.0, win)
    check(fill.x == 1.0 && fill.y == 2.0, 'fill placement')
    var edge = core.layout_float_origin(core.place_edge(core.SIDE_RIGHT), size, 0.0, 0.0, win)
    check(edge.x == 240.0 && edge.y == 0.0, 'edge right')
    var anchored = core.layout_float_origin(core.place_anchored(anchor, core.SIDE_RIGHT, core.ALIGN_END), size, 0.0, 0.0, win)
    check(anchored.x == 64.0 && anchored.y == 4.0, 'anchored right end align')
    println('core_layout tests:', g_pass, 'passed,', g_fail, 'failed')
}
