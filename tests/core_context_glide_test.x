import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(core.glide_same_place(0.2, 0.4, 2.0), 'same_place within half logical pixel at scale 2')
    check(!core.glide_same_place(0.0, 1.0, 2.0), 'same_place far apart')
    check(core.glide_same_place(10000000.0, 10000001.0, 1.0), 'same_place float grain for large offsets')
    check(core.glide_same_place(-0.2, -0.4, 2.0), 'same_place negative offsets')
    println('core_context_glide tests:', g_pass, 'passed,', g_fail, 'failed')
}
