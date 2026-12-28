import cpui.core as core
import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_row().with_gap(5.0))
    var a = t.leaf(core.style_column().w_px(10.0).h_px(6.0), 0.0, 0.0)
    var b = t.leaf(core.style_column().w_px(20.0).h_px(8.0), 0.0, 0.0)
    t.close()
    t.fit(core.LAYOUT_AXIS_X); t.grow(core.LAYOUT_AXIS_X)
    t.fit(core.LAYOUT_AXIS_Y); t.grow(core.LAYOUT_AXIS_Y)
    t.nodes[a].line = 0; t.nodes[b].line = 0
    var lf = t.line_from(a)
    check(lf[0] == core.layout_none() && lf[1] == 35.0 && lf[2] == 8.0 && lf[3] == 2, 'line_from width/gap/height/count')
    t.put(a, 10.0, 20.0, 2, 4, 2.0)
    var un = t.unscrolled(a as int)
    check(un[0].x == 10.0 && un[0].y == 20.0 && un[1] == 2 && un[2] == 4, 'unscrolled returns drawn at/shift')
    check(t.nodes[a].rect.x == 11.0 && t.nodes[a].rect.y == 22.0, 'put applies shift/scale to rect')
    t.nodes[a].scroll_x = 65536 * 2 + 5
    t.nodes[a].scroll_y = 65536 * 3 - 1
    var sc = t.scrolled(a as int, 7, 9)
    check(sc[0] == 65536 * 2 && sc[1] == 65536 * 3 - 65536, 'scrolled blocks')
    check(sc[2] == 7 - 5 && sc[3] == 9 - (65536 - 1), 'scrolled remainder shift')
    println('core_layout_place_helpers tests:', g_pass, 'passed,', g_fail, 'failed')
}
