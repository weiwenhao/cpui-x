import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(core.snap_part(core.ALIGN_CENTER) == 0.5 && core.snap_part(core.ALIGN_END) == 1.0 && core.snap_part(core.ALIGN_START) == 0.0, 'snap part')
    // rows 0,100,200; viewport 150 extent 300 max 150; near 130 start aligns to row start 100/200/ends 0/150 => 150 nearest (20) vs100(30)
    check(core.snap_row_near(130.0, 150.0, 300.0, 100.0, core.ALIGN_START) == 150.0, 'row snap start near end clamps')
    // center align: point = k*100 + .5*(100-150)= k*100-25; near 70 -> k=1 ->75
    check(core.snap_row_near(70.0, 150.0, 300.0, 100.0, core.ALIGN_CENTER) == 75.0, 'row snap center')
    check(core.snap_row_near(10.0, 150.0, 300.0, 100.0, core.ALIGN_START) == 0.0, 'row snap start near zero')
    check(core.snap_row_near(20.0, 50.0, 100.0, 0.0, core.ALIGN_START) == 20.0, 'zero row leaves offset')
    var t = core.layout_tree_new()
    var root = t.open(core.style_column().w_px(100.0).h_px(100.0))
    var a = t.leaf(core.style_column().h_px(30.0), 0.0, 0.0)
    var b = t.leaf(core.style_column().h_px(30.0), 0.0, 0.0)
    var c = t.leaf(core.style_column().h_px(30.0), 0.0, 0.0)
    t.close(); t.layout()
    check(core.snap_row_near(20.0, 40.0, 100.0, 30.0, core.ALIGN_START) == 30.0, 'row snap 30 step')
    var s1 = t.snap_tree_near(root, false, core.ALIGN_START, 20.0, 40.0, 100.0, 1.0)
    check(s1 == 30.0, 'tree child snap nearest row start')
    var s2 = t.snap_tree_near(root, false, core.ALIGN_START, 50.0, 40.0, 100.0, 1.0)
    check(s2 == 60.0, 'tree child snap clamps to max')
    println('core_context_snap tests:', g_pass, 'passed,', g_fail, 'failed')
}
