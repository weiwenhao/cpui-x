import cpui.core as core
import cpui.render as r
import allocator as ac
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// The tests of layout/tests.rs that were here are in u_layout_test.x under their Rust names.

fn weights(int n, f32 a, f32 b, f32 c):vec<f32> {
    var v = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    if n > 0 { v.push(a) }
    if n > 1 { v.push(b) }
    if n > 2 { v.push(c) }
    return v
}

// tests/integration/layout_model.rs grid_col_and_row_weights_size_widgets, on the tree.
fn test_grid_weights() {
    var t = core.layout_tree_new()
    t.open(core.style_column())
    var g = t.open(core.style_grid_cols(3).w_px(420.0).h_px(310.0).with_gap(10.0))
    var cols = t.push_grid_weights(weights(3, 1.0, 2.0, 0.0))
    var rows = t.push_grid_weights(weights(2, 1.0, 2.0, 0.0))
    t.set_grid_weights(g, cols[0], cols[1], rows[0], rows[1])
    var f0 = t.leaf(core.style_column(), 0.0, 0.0)
    var f1 = t.leaf(core.style_column().h_px(30.0), 0.0, 0.0)
    var f2 = t.leaf(core.style_column(), 0.0, 0.0)
    var f3 = t.leaf(core.style_column(), 0.0, 0.0)
    var f4 = t.leaf(core.style_column().with_col_span(2), 0.0, 0.0)
    t.close()
    var g2 = t.open(core.style_grid_cols(3).w_px(420.0).with_gap(10.0))
    var nan = (0.0 as f32) / (0.0 as f32)
    var cols2 = t.push_grid_weights(weights(2, nan, 2.0, 0.0))
    var rows2 = t.push_grid_weights(weights(2, 1.0, 5.0, 0.0))
    t.set_grid_weights(g2, cols2[0], cols2[1], rows2[0], rows2[1])
    var h0 = t.leaf(core.style_column().h_px(20.0), 0.0, 0.0)
    var h1 = t.leaf(core.style_column().h_px(20.0), 0.0, 0.0)
    var h2 = t.leaf(core.style_column().h_px(20.0), 0.0, 0.0)
    var h3 = t.leaf(core.style_column().h_px(25.0), 0.0, 0.0)
    t.close()
    t.close()
    t.layout()
    var n = t.nodes
    check(n[f0].rect.w == 100.0 && n[f1].rect.w == 200.0 && n[f2].rect.w == 100.0, 'weights: columns 1:2:1')
    check(n[f0].rect.h == 100.0 && n[f1].rect.h == 30.0 && n[f3].rect.y == 110.0 && n[f4].rect.w == 310.0 && n[f4].rect.h == 200.0, 'weights: rows 1:2 in a definite height')
    check(n[h0].rect.w == 100.0 && n[h1].rect.w == 200.0 && n[h2].rect.w == 100.0, 'weights: NaN and omitted weights are 1')
    check(n[h0].rect.h == 20.0 && n[h3].rect.h == 25.0, 'weights: a content-sized height ignores row weights')
}

fn main() {
    // wrap a row: 3 fixed children, 100 wide, gap 5; two per line then one
    var t = core.layout_tree_new()
    var root = t.open(core.style_row().w_px(100.0).with_wrap())
    var a = t.leaf(core.style_column().w_px(40.0).h_px(10.0), 0.0, 0.0)
    var b = t.leaf(core.style_column().w_px(40.0).h_px(20.0), 0.0, 0.0)
    var c = t.leaf(core.style_column().w_px(70.0).h_px(30.0), 0.0, 0.0)
    t.close(); t.fit(core.LAYOUT_AXIS_X); t.grow(core.LAYOUT_AXIS_X); t.fit(core.LAYOUT_AXIS_Y); t.grow(core.LAYOUT_AXIS_Y)
    t.break_lines(root as int, 100.0)
    check(t.nodes[a].line == 0 && t.nodes[b].line == 0 && t.nodes[c].line == 1, 'break lines assigns line numbers')
    t.stretch_lines(root as int, t.nodes[root].rect.h)
    check(t.nodes[a].rect.h == 10.0, 'no stretch leaves fit height')
    // growing child shares line free width
    var t2 = core.layout_tree_new()
    var rr = t2.open(core.style_row().w_px(100.0).with_wrap())
    var x = t2.leaf(core.style_column().w(core.sizing_grow(1.0)).h_px(10.0), 0.0, 0.0)
    var y = t2.leaf(core.style_column().w(core.sizing_grow(1.0)).h_px(10.0), 0.0, 0.0)
    t2.close(); t2.fit(core.LAYOUT_AXIS_X); t2.grow(core.LAYOUT_AXIS_X); t2.fit(core.LAYOUT_AXIS_Y); t2.grow(core.LAYOUT_AXIS_Y)
    t2.break_lines(rr as int, 100.0)
    check(t2.nodes[x].rect.w == 50.0 && t2.nodes[y].rect.w == 50.0, 'share line width')
    // columns grid: 3 columns width 100
    var t3 = core.layout_tree_new()
    var r3 = t3.open(core.style_grid_cols(3).w_px(100.0).with_gap(5.0))
    var c1 = t3.leaf(core.style_column().h_px(10.0), 0.0, 0.0)
    var c2 = t3.leaf(core.style_column().h_px(10.0), 0.0, 0.0)
    var c3 = t3.leaf(core.style_column().h_px(10.0), 0.0, 0.0)
    t3.close(); t3.break_lines(r3 as int, 100.0)
    check(t3.nodes[c1].rect.w == 30.0 && t3.nodes[c3].line == 0, 'fixed columns width')
    test_grid_weights()
    println('core_layout_lines tests:', g_pass, 'passed,', g_fail, 'failed')
}
