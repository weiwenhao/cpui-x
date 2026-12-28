import cpui.core as core
import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_column().p(10.0).with_gap(4.0))
    var a = t.leaf(core.style_column().w_px(20.0).h_px(20.0), 0.0, 0.0)
    var b = t.leaf(core.style_column().w_px(30.0).h_px(30.0), 0.0, 0.0)
    t.close()
    t.fit(core.LAYOUT_AXIS_X)
    check(t.nodes[root].rect.w == 50.0, 'fit X max child + pad')
    check(t.nodes[a].rect.w == 20.0 && t.nodes[b].rect.w == 30.0, 'fit X children')
    t.fit(core.LAYOUT_AXIS_Y)
    check(t.nodes[root].rect.h == 74.0, 'fit Y column sum + gaps + pad')
    check(t.nodes[a].rect.h == 20.0 && t.nodes[b].rect.h == 30.0, 'fit Y children')
    // row: width sum + gap, height max
    var t2 = core.layout_tree_new()
    var rr = t2.open(core.style_row().with_gap(5.0))
    var x = t2.leaf(core.style_column().w_px(10.0).h_px(5.0), 0.0, 0.0)
    var y = t2.leaf(core.style_column().w_px(15.0).h_px(9.0), 0.0, 0.0)
    t2.close()
    t2.fit(core.LAYOUT_AXIS_X)
    check(t2.nodes[rr].rect.w == 30.0, 'fit X row sum + gap')
    t2.fit(core.LAYOUT_AXIS_Y)
    check(t2.nodes[rr].rect.h == 9.0, 'fit Y row max')
    // baseline row: the tallest ascent over the deepest descent
    var t4 = core.layout_tree_new()
    var br = t4.open(core.style_row().items_baseline())
    var ba = t4.leaf(core.style_column().w_px(10.0).h_px(20.0), 0.0, 0.0)
    var bb = t4.leaf(core.style_column().w_px(10.0).h_px(30.0), 0.0, 0.0)
    t4.close()
    t4.set_baseline(ba, 12.0)
    t4.set_baseline(bb, 25.0)
    t4.fit(core.LAYOUT_AXIS_X)
    t4.fit(core.LAYOUT_AXIS_Y)
    check(t4.nodes[br].rect.h == 33.0, 'fit Y baseline row')
    // percent width
    var t3 = core.layout_tree_new()
    var q = t3.leaf(core.style_column().w(core.sizing_percent(0.5)).max_w(40.0).h_px(4.0), 0.0, 0.0)
    t3.fit(core.LAYOUT_AXIS_X)
    check(t3.nodes[q].rect.w == 0.0, 'leaf fit has no parent share yet (percent grows later)')
    println('core_layout_fit tests:', g_pass, 'passed,', g_fail, 'failed')
}
