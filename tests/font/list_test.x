import cpui.src.font.{font_family_t}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var fam = font_family_t{name: 'Menlo', monospaced: true}
    check(fam.monospaced && fam.name == 'Menlo', 'FontFamily value')
    println('font_list tests:', g_pass, 'passed,', g_fail, 'failed')
}
