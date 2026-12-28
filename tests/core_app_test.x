import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(core.APPEARANCE_SYSTEM != core.APPEARANCE_LIGHT && core.APPEARANCE_DARK == 2, 'Appearance tags')
    var ts = core.text_scale_fixed(1.5)
    check(ts.kind == core.TEXT_SCALE_FIXED && ts.value == 1.5, 'TextScale::Fixed')
    check(core.text_scale_system().kind == core.TEXT_SCALE_SYSTEM, 'TextScale::System')
    println('core_app tests:', g_pass, 'passed,', g_fail, 'failed')
}
