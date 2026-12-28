import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var f = core.context_focus_state_new()
    var a = core.focusable_t{id: 10, node: 1}; var b = core.focusable_t{id: 20, node: 2}
    f.focusables.push(a); f.focusables.push(b)
    check(!f.has_focus(10) && !f.wants_focus(10), 'focus defaults')
    f.request_focus(10, true)
    check(f.has_focus(10) && f.focus_visible && f.reveal_focus && f.settle, 'request_focus sets visible/settle')
    var t = f.focus_target(20); check(t[0] && t[1] == 20 && t[2] == 2, 'focus_target direct')
    f.parts.push(core.focus_part_t{whole: 99, part: 20})
    f.request_focus(20, true)
    var ft99 = f.focus_target(99)
    check(f.has_focus(99) && ft99[1] == 20, 'part focus maps representative')
    f.clear_focus(); check(!f.has_focus(10), 'clear_focus clears')
    f.request_widget_focus(50, true); check(f.wants_focus(50), 'focus_target missing holds request')
    f.focusables.push(core.focusable_t{id: 50, node: 7})
    f.apply_focus_requests()
    check(f.has_focus(50) && f.focus_requests.len() == 0, 'apply_focus_requests commits target')
    f.request_widget_focus(20, false); check(f.has_focus(20) && !f.focus_visible, 'request_widget_focus existing clears requests')
    println('core_context_focus_state tests:', g_pass, 'passed,', g_fail, 'failed')
}
