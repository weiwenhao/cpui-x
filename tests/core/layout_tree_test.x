import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var t = core.layout_tree_new()
    check(t.current() == core.layout_none() && t.nodes.len() == 0, 'empty tree')
    var root = t.open(core.style_column())
    check(t.current() == root && t.nodes.len() == 1 && t.nodes[root].parent == core.layout_none(), 'open root')
    var a = t.leaf(core.style_column(), 10.0, 20.0)
    var b = t.leaf(core.style_column(), 30.0, 40.0)
    check(t.nodes[root].first == a && t.nodes[root].last == b && t.nodes[a].next == b, 'child links')
    check(t.nodes[a].content_w == 10.0 && t.nodes[b].content_h == 40.0, 'leaf content')
    t.close()
    check(t.nodes[root].end == 3 && t.current() == core.layout_none(), 'close root')
    var w = t.wrap_leaf(core.style_column(), 100.0, 20.0, 30.0)
    check(t.nodes[w].shrink && t.nodes[w].min_content == 30.0, 'wrap_leaf')
    t.set_baseline(a, 12.0)
    check(t.nodes[a].baseline == 12.0, 'set_baseline')
    var f = t.open_float(core.style_column(), core.place_center())
    check(t.nodes[f].has_float && t.nodes[f].floating.kind == core.PLACE_CENTER, 'open_float')
    t.close()
    var pin = core.pin_right(8.0, 4.0)
    var p = t.pinned(core.style_column(), 20.0, 10.0, pin)
    var pv = t.nodes[p].pin.origin(r.rect_new(0.0, 0.0, 100.0, 100.0), r.rect_new(0.0, 0.0, 20.0, 10.0))
    check(t.nodes[p].has_pin && pv.x == 72.0 && pv.y == 4.0, 'pinned origin')
    check(t.nodes[a].clips_x() == false, 'clips_x default')
    var clipstyle = core.style_column().overflow_hidden()
    var ci = t.leaf(clipstyle, 5.0, 5.0)
    t.nodes[ci].rect = r.rect_new(0.0, 0.0, 10.0, 10.0)
    check(t.nodes[ci].clips_x() && t.nodes[ci].clip_rect(r.rect_new(0.0,0.0,20.0,20.0)).w == 10.0, 'clip_rect')
    println('core_layout_tree tests:', g_pass, 'passed,', g_fail, 'failed')
}
