import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    check(r.font_normalize_equal('Jet Brains-Mono', 'jetbrains_mono'), 'normalize ignores space/hyphen/underscore/case')
    check(r.font_normalize_equal('Helvetica', 'helvetica'), 'normalize case')
    check(!r.font_normalize_equal('Helvetica', 'Helvetica Neue'), 'normalize distinguishes')
    println('font_path tests:', g_pass, 'passed,', g_fail, 'failed')
}
