import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var c = core.cursor_span(2, 5)
    var moved = core.touch_move_end(c, 0, 3)
    check(moved.caret == 3 && moved.anchor == 5, 'move front end anchors at range end and moves caret')
    var same = core.touch_move_end(c, 0, 6)
    check(same.caret == c.caret && same.anchor == c.anchor, 'front end cannot cross')
    var moved2 = core.touch_move_end(c, 1, 3)
    check(moved2.caret == 3 && moved2.anchor == 2, 'move back end anchors at range start')
    var same2 = core.touch_move_end(c, 1, 1)
    check(same2.caret == c.caret && same2.anchor == c.anchor, 'back end cannot cross')
    println('core_touch tests:', g_pass, 'passed,', g_fail, 'failed')
}
