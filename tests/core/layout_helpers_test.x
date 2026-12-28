import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var s = core.style_column().min_w(20.0).max_w(80.0)
    check(core.layout_clamp_size(s, core.LAYOUT_AXIS_X, 10.0) == 20.0 && core.layout_clamp_size(s, core.LAYOUT_AXIS_X, 100.0) == 80.0, 'limits clamp')
    check(core.layout_clamp_size(s, core.LAYOUT_AXIS_X, 0.0 / 0.0) == 20.0, 'NaN size clamps to lo')
    check(core.layout_main_axis(core.DIRECTION_ROW) == core.LAYOUT_AXIS_X && core.layout_main_axis(core.DIRECTION_STACK) == -1, 'main_axis')
    check(core.layout_offset(core.ALIGN_CENTER, 10.0, 3) == 5.0 && core.layout_offset(core.ALIGN_END, 10.0, 3) == 10.0, 'offset')
    check(core.layout_offset(core.ALIGN_EVENLY, 12.0, 3) == 3.0 && core.layout_spread(core.ALIGN_BETWEEN, 10.0, 3) == 5.0, 'spread/evenly')
    var n = core.node_t{}
    n.style = core.style_column().w(core.sizing_grow(2.0))
    n.rect = r.rect_new(0.0, 0.0, 30.0, 10.0)
    var g = core.layout_grower(n, core.LAYOUT_AXIS_X)
    check(g[0] && g[1] == 2.0, 'grower')
    n.frozen = true
    check(!core.layout_grower(n, core.LAYOUT_AXIS_X)[0], 'frozen not grower')
    n.style = core.style_column().m(4.0)
    check(core.layout_outer(n, core.LAYOUT_AXIS_X) == 38.0, 'outer margins')
    var abs = core.node_t{}
    abs.style = core.style_column().w(core.sizing_percent(0.5)).set_absolute().inset_x(5.0)
    abs.rect = r.rect_new(0.0, 0.0, 30.0, 10.0)
    check(core.layout_absolute_size(abs, core.LAYOUT_AXIS_X, 100.0) == 50.0, 'absolute percent')
    var origin = core.layout_absolute_origin(abs, r.rect_new(0.0, 0.0, 100.0, 100.0))
    check(origin.x == 5.0, 'absolute start left inset')
    println('core_layout_helpers tests:', g_pass, 'passed,', g_fail, 'failed')
}
