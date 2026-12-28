import cpui.core as core
import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.05 }

fn main() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_row().w_px(300.0))
    var fixedc = t.leaf(core.style_column().w_px(50.0).h_px(20.0), 0.0, 0.0)
    var g1 = t.leaf(core.style_column().w(core.sizing_grow(1.0)).h_px(20.0), 0.0, 0.0)
    var g2 = t.leaf(core.style_column().w(core.sizing_grow(2.0)).h_px(20.0), 0.0, 0.0)
    t.close()
    t.fit(core.LAYOUT_AXIS_X)
    t.grow(core.LAYOUT_AXIS_X)
    check(near(t.nodes[root].rect.w, 300.0), 'root width 300')
    check(near(t.nodes[fixedc].rect.w, 50.0), 'fixed width')
    check(near(t.nodes[g1].rect.w, 83.333) && near(t.nodes[g2].rect.w, 166.667), 'grow weights 1:2 share rest')
    // percent
    var t2 = core.layout_tree_new()
    var rr = t2.open(core.style_row().w_px(200.0))
    var pc = t2.leaf(core.style_column().w(core.sizing_percent(0.5)).h_px(10.0), 0.0, 0.0)
    t2.close(); t2.fit(core.LAYOUT_AXIS_X); t2.grow(core.LAYOUT_AXIS_X)
    check(near(t2.nodes[pc].rect.w, 100.0), 'percent of inner')
    // max clamp stops growth and reflows rest
    var t3 = core.layout_tree_new()
    var r3 = t3.open(core.style_row().w_px(200.0))
    var a = t3.leaf(core.style_column().w(core.sizing_grow(1.0)).max_w(30.0).h_px(10.0), 0.0, 0.0)
    var b = t3.leaf(core.style_column().w(core.sizing_grow(1.0)).h_px(10.0), 0.0, 0.0)
    t3.close(); t3.fit(core.LAYOUT_AXIS_X); t3.grow(core.LAYOUT_AXIS_X)
    check(near(t3.nodes[a].rect.w, 30.0) && near(t3.nodes[b].rect.w, 170.0), 'grow clamps at max and reflows')
    // column grow height
    var t4 = core.layout_tree_new()
    var r4 = t4.open(core.style_column().h_px(100.0))
    var c4 = t4.leaf(core.style_column().h(core.sizing_grow(1.0)).w_px(20.0), 0.0, 0.0)
    t4.close(); t4.fit(core.LAYOUT_AXIS_Y); t4.grow(core.LAYOUT_AXIS_Y)
    check(near(t4.nodes[c4].rect.h, 100.0), 'column grow height')
    println('core_layout_grow tests:', g_pass, 'passed,', g_fail, 'failed')
}
