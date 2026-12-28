import cpui.core as core
import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    // list (one 'Row' pair layout) with two child rows each containing label+value
    var t = core.layout_tree_new()
    var list = t.open(core.style_column().w_px(200.0))
    t.nodes[list].pairs = core.PAIR_LIST_UNSTACKED
    var row1 = t.open(core.style_row().with_gap(4.0)); t.nodes[row1].pairs = core.PAIR_ROW
    var l1 = t.leaf(core.style_column().w_px(30.0), 0.0, 0.0)
    var v1 = t.leaf(core.style_column().w_px(50.0), 0.0, 0.0)
    t.close()
    var row2 = t.open(core.style_row().with_gap(4.0)); t.nodes[row2].pairs = core.PAIR_ROW
    var l2 = t.leaf(core.style_column().w_px(50.0), 0.0, 0.0)
    var v2 = t.leaf(core.style_column().w_px(20.0), 0.0, 0.0)
    t.close()
    t.close()
    t.fit(core.LAYOUT_AXIS_X)
    var pw = t.pair_widths(list as int)
    check(pw.label == 50.0 && pw.value == 50.0 && pw.gap == 4.0, 'pair_widths maxes')
    t.grow(core.LAYOUT_AXIS_X)
    check(t.nodes[l1].rect.w == t.nodes[l2].rect.w && t.nodes[v1].rect.w == t.nodes[v2].rect.w, 'size_pairs equal columns')
    check(t.nodes[l1].rect.w + t.nodes[v1].rect.w + 4.0 == 200.0, 'pair columns fill inner')
    // stacked
    var t2 = core.layout_tree_new()
    var list2 = t2.open(core.style_column().w_px(100.0))
    t2.nodes[list2].pairs = core.PAIR_LIST_STACKED
    var row = t2.open(core.style_row()); t2.nodes[row].pairs = core.PAIR_ROW
    var ll = t2.leaf(core.style_column().w_px(30.0), 0.0, 0.0)
    var vv = t2.leaf(core.style_column().w_px(40.0), 0.0, 0.0)
    t2.close(); t2.close()
    t2.fit(core.LAYOUT_AXIS_X); t2.grow(core.LAYOUT_AXIS_X)
    check(t2.nodes[ll].rect.w == 30.0 && t2.nodes[vv].rect.w == 100.0 && t2.nodes[row].style.direction == core.DIRECTION_COLUMN, 'stacked pairs')
    println('core_layout_pairs tests:', g_pass, 'passed,', g_fail, 'failed')
}
