import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var c = core.cursor_at(2)
    check(!c.has_selection() && c.caret == 2 && c.anchor == 2, 'Cursor::at')
    var s = core.cursor_span(1, 4)
    check(s.has_selection() && s.selection_start() == 1 && s.selection_end() == 4, 'Cursor selection')
    s.move_to(7, true)
    check(s.anchor == 1 && s.caret == 7, 'move_to extend keeps anchor')
    s.move_to(9, false)
    check(s.anchor == 9 && s.caret == 9 && !s.has_selection(), 'move_to non-extend')
    var all = core.cursor_all('你好')
    check(all.caret == 6 && all.has_selection(), 'Cursor::all byte length')
    // 你 = E4 BD A0; positions inside are not char boundaries => clamp back to 0
    var c2 = core.cursor_span(2, 4).clamp('你')
    check(c2.caret == 3 && c2.anchor == 0, 'Cursor::clamp UTF-8 boundaries')
    var c3 = core.cursor_at(1).clamp('你')
    check(c3.caret == 0 && c3.anchor == 0, 'clamp single inside lead byte')
    println('core_edit tests:', g_pass, 'passed,', g_fail, 'failed')
}
