import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    check(core.sizing_fit().kind == core.SIZING_FIT, 'Sizing::Fit')
    check(core.sizing_fill().kind == core.SIZING_GROW && core.sizing_fill().value == 1.0, 'Sizing::FILL')
    check(core.sizing_fixed(12.0).kind == core.SIZING_FIXED && core.sizing_fixed(12.0).value == 12.0, 'Sizing::Fixed')
    check(core.sizing_percent(0.25).kind == core.SIZING_PERCENT, 'Sizing::Percent')
    var e = core.edges_all(16.0)
    check(e.left == 16.0 && e.top == 16.0 && e.bottom == 16.0, 'Edges::all')
    var xy = core.edges_xy(16.0, 8.0)
    check(xy.left == 16.0 && xy.top == 8.0 && xy.right == 16.0 && xy.bottom == 8.0, 'Edges::xy')
    var ins = core.inset_t{}
    check(!ins.has_left && ins.left == 0.0, 'Inset default None')
    var sh = core.box_shadow_new(12.0, r.color_hex(0).alpha(0.15)).with_offset(6.0, 2.0).with_spread(-2.0)
    check(sh.blur == 12.0 && sh.offset_x == 6.0 && sh.offset_y == 2.0 && sh.spread == -2.0 && sh.color.a > 0.1, 'BoxShadow builders')
    check(core.DIRECTION_ROW != core.DIRECTION_COLUMN && core.DIRECTION_STACK == 2, 'Direction tags')
    check(core.ALIGN_START == 0 && core.ALIGN_EVENLY == 7 && core.BORDER_DOTTED == 2, 'Align/BorderStyle tags')
    println('core_style_base tests:', g_pass, 'passed,', g_fail, 'failed')
}
