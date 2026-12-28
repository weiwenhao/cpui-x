import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var stack = r.font_stack_monospaced()
    stack.add(r.font_spec_name('Menlo'))
    stack = stack.with_weight(500)
    check(stack.monospaced && stack.fonts.len() == 1 && stack.has_weight && stack.weight == 500, 'FontStack builders')
    var prop = r.font_stack_proportional()
    prop.add(r.font_spec_name('Georgia'))
    check(!prop.monospaced && prop.fonts.len() == 1, 'FontStack proportional')
    var fs = r.font_set_default()
    fs.ui.push(r.font_spec_name('Inter'))
    var kind = fs.add(stack)
    check(kind == 0 && fs.stacks.len() == 1 && fs.ui.len() == 1, 'FontSet add')
    check(fs.weights.ui == 400 && fs.weights.mono == 400, 'FontSet default weights')
    check(r.FONT_SET_MAX_STACKS == 8, 'MAX_STACKS')
    println('font_set tests:', g_pass, 'passed,', g_fail, 'failed')
}
