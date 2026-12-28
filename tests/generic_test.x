import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.generic_from_name('serif') == r.GENERIC_SERIF, 'serif')
    check(r.generic_from_name('  Monospace  ') == r.GENERIC_MONOSPACE, 'trim+case monospace')
    check(r.generic_from_name('ui-sans-serif') == r.GENERIC_SANS_SERIF, 'ui-sans-serif')
    check(r.generic_from_name('system-ui') == r.GENERIC_SYSTEM_UI, 'system-ui')
    check(r.generic_from_name('cursive') == r.GENERIC_CURSIVE, 'cursive')
    check(r.generic_from_name('fantasy') == r.GENERIC_FANTASY, 'fantasy')
    check(r.generic_from_name('Menlo') == -1, 'unknown -> None')
    println('generic tests:', g_pass, 'passed,', g_fail, 'failed')
}
