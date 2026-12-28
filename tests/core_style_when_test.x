import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn add_pad(core.style_t s):core.style_t {
    return s.p(4.0)
}
fn set_width(core.style_t s, f32 w):core.style_t {
    return s.w_px(w)
}
fn main() {
    var s = core.style_column().when_do(true, add_pad as core.style_map_fn_t)
    check(s.padding.left == 4.0, 'Style when true applies function')
    var s2 = core.style_column().when_do(false, add_pad as core.style_map_fn_t)
    check(s2.padding.left == 0.0, 'Style when false returns self')
    var s3 = core.style_column().when_some_f32(true, 200.0, set_width as core.style_f32_fn_t)
    check(s3.width.kind == core.SIZING_FIXED && s3.width.value == 200.0, 'Style when_some_f32 Some applies')
    var s4 = core.style_column().when_some_f32(false, 200.0, set_width as core.style_f32_fn_t)
    check(s4.width.kind == core.SIZING_FIT, 'Style when_some_f32 None returns self')
    println('core_style_when tests:', g_pass, 'passed,', g_fail, 'failed')
}
