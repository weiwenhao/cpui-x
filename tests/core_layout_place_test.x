import cpui.core as core
import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_row().w_px(100.0).h_px(50.0).with_gap(10.0).items_center())
    var a = t.leaf(core.style_column().w_px(20.0).h_px(10.0), 0.0, 0.0)
    var b = t.leaf(core.style_column().w_px(30.0).h_px(20.0), 0.0, 0.0)
    t.close()
    t.fit(core.LAYOUT_AXIS_X); t.grow(core.LAYOUT_AXIS_X)
    t.fit(core.LAYOUT_AXIS_Y); t.grow(core.LAYOUT_AXIS_Y)
    t.place(1.0)
    check(t.nodes[a].rect.x == 0.0 && t.nodes[a].rect.y == 20.0, 'row start child y centered')
    check(t.nodes[b].rect.x == 30.0 && t.nodes[b].rect.y == 15.0, 'second child x gap and centered')
    // justify center
    var t2 = core.layout_tree_new()
    var r2 = t2.open(core.style_row().w_px(100.0).h_px(30.0).justify_center())
    var c2 = t2.leaf(core.style_column().w_px(20.0).h_px(10.0), 0.0, 0.0)
    t2.close(); t2.fit(core.LAYOUT_AXIS_X); t2.grow(core.LAYOUT_AXIS_X); t2.fit(core.LAYOUT_AXIS_Y); t2.grow(core.LAYOUT_AXIS_Y); t2.place(1.0)
    check(t2.nodes[c2].rect.x == 40.0, 'justify center x')
    // column
    var t3 = core.layout_tree_new()
    var r3 = t3.open(core.style_column().w_px(50.0).h_px(100.0).with_gap(5.0))
    var d = t3.leaf(core.style_column().w_px(10.0).h_px(20.0), 0.0, 0.0)
    var e = t3.leaf(core.style_column().w_px(10.0).h_px(30.0), 0.0, 0.0)
    t3.close(); t3.fit(core.LAYOUT_AXIS_X); t3.grow(core.LAYOUT_AXIS_X); t3.fit(core.LAYOUT_AXIS_Y); t3.grow(core.LAYOUT_AXIS_Y); t3.place(1.0)
    check(t3.nodes[d].rect.y == 0.0 && t3.nodes[e].rect.y == 25.0, 'column y stack with gap')
    // scroll shift: place with scale 2 and scroll 3 px => rect offset -1.5 logical
    var t4 = core.layout_tree_new()
    var r4 = t4.open(core.style_row().w_px(50.0).h_px(20.0))
    var f = t4.leaf(core.style_column().w_px(10.0).h_px(10.0), 0.0, 0.0)
    t4.close(); t4.fit(core.LAYOUT_AXIS_X); t4.grow(core.LAYOUT_AXIS_X); t4.fit(core.LAYOUT_AXIS_Y); t4.grow(core.LAYOUT_AXIS_Y)
    t4.nodes[r4].scroll_x = 3
    t4.place(2.0)
    check(t4.nodes[f].rect.x == -1.5, 'scroll remainder shifts by physical pixels over scale')
    println('core_layout_place tests:', g_pass, 'passed,', g_fail, 'failed')
}
