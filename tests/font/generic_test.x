import cpui.src.font.{
    GENERIC_CURSIVE, GENERIC_FANTASY, GENERIC_MONOSPACE, GENERIC_SANS_SERIF, GENERIC_SERIF, GENERIC_SYSTEM_UI,
    generic_from_name,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(generic_from_name('serif') == GENERIC_SERIF, 'serif')
    check(generic_from_name('  Monospace  ') == GENERIC_MONOSPACE, 'trim+case monospace')
    check(generic_from_name('ui-sans-serif') == GENERIC_SANS_SERIF, 'ui-sans-serif')
    check(generic_from_name('system-ui') == GENERIC_SYSTEM_UI, 'system-ui')
    check(generic_from_name('cursive') == GENERIC_CURSIVE, 'cursive')
    check(generic_from_name('fantasy') == GENERIC_FANTASY, 'fantasy')
    check(generic_from_name('Menlo') == -1, 'unknown -> None')
    println('generic tests:', g_pass, 'passed,', g_fail, 'failed')
}
