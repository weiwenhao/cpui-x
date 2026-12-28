import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.parallel_band_count(100, 4, 4 * 1048576) == 4, 'band count threads limit')
    check(r.parallel_band_count(2, 4, 4 * 1048576) == 2, 'band count rows limit')
    check(r.parallel_band_count(100, 4, 3 * 1048576) == 3, 'band count work limit')
    check(r.parallel_band_count(100, 4, 1048575) == 0, 'band count below one band work')
    var p = r.parallel_band_plan(10, 4, 4 * 1048576)
    check(p.count == 4 && p.per == 3, 'band plan div_ceil per')
    var p1 = r.parallel_band_plan(10, 4, 0)
    check(p1.count == 0 && p1.per == 10, 'band plan single caller')
    println('parallel_bands tests:', g_pass, 'passed,', g_fail, 'failed')
}
