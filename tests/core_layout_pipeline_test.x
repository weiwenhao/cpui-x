import cpui.core as core
import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_column().w_px(120.0).h(core.sizing_fit()).p(8.0).with_gap(4.0))
    var a = t.leaf(core.style_column().w(core.sizing_fill()).h_px(10.0), 0.0, 0.0)
    var b = t.leaf(core.style_column().w(core.sizing_fill()).h_px(20.0), 0.0, 0.0)
    // note: style function names are w_fill (not w(sizing_fill) okay either)
    // don't close root: layout_widths should close it
    t.layout()
    check(t.nodes[root].rect.w == 120.0 && t.nodes[root].rect.h == 50.0, 'layout auto-close + fit root')
    check(t.nodes[a].rect.x == 8.0 && t.nodes[a].rect.y == 8.0, 'layout place first child at padding')
    check(t.nodes[b].rect.y == 22.0 && t.nodes[b].rect.w == 104.0, 'layout place second + fill width')
    println('core_layout_pipeline tests:', g_pass, 'passed,', g_fail, 'failed')
}
