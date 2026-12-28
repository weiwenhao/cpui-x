import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var s = core.context_shown_new()
    var c = s.take_change()
    check(!c[0], 'Shown starts unchanged')
    s.set('hello')
    c = s.take_change()
    check(c[0] && c[1] && c[2] == 'hello', 'Shown set reports change')
    check(!s.take_change()[0], 'Shown take_change clears finished change')
    s.set('hello')
    check(!s.take_change()[0], 'Shown set same text does not report')
    s.set('world')
    check(s.take_change()[2] == 'world', 'Shown new text reports')
    s.clear()
    c = s.take_change()
    check(c[0] && !c[1], 'Shown clear reports None')
    check(!s.take_change()[0], 'Shown clear after take stays quiet')
    println('core_context_shown tests:', g_pass, 'passed,', g_fail, 'failed')
}
