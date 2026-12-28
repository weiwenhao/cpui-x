import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var t = core.theme_light(true)
    check(core.ui_size_height(core.UI_SIZE_SMALL, t) == t.control_height_sm && core.ui_size_height(core.UI_SIZE_LARGE, t) == t.control_height_lg, 'Size heights')
    check(core.ui_size_font(core.UI_SIZE_MEDIUM, t) == t.font_size && core.ui_size_font(core.UI_SIZE_LARGE, t) == t.font_size + 1.0, 'Size fonts')
    check(core.ui_size_padding(core.UI_SIZE_SMALL, t) == t.spacing * 1.25 && core.ui_size_padding(core.UI_SIZE_MEDIUM, t) == t.spacing * 1.75, 'Size paddings')
    check(core.UI_KIND_CONTAINER == 0 && core.UI_KIND_BUTTON == 2 && core.UI_KIND_PAGINATION == 26 && core.ui_kinds() == 27, 'ui Kind tag order/count')
    println('core_ui_size tests:', g_pass, 'passed,', g_fail, 'failed')
}
