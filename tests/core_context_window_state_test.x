import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var w = core.context_window_state_new()
    check(!w.has_window_position && !w.window_maximized && w.window.id == core.window_main().id && w.windows.len() == 1, 'Context window defaults')
    w.set_window_position(true, 120.0, 80.0)
    var wp = w.window_position()
    check(wp[0] && wp[1] == 120.0 && wp[2] == 80.0, 'set_window_position Option')
    w.set_window_maximized(true)
    check(w.window_maximized, 'window maximized flag')
    var edges = core.edges_t{top: 44.0, right: 1.0, bottom: 34.0, left: 2.0}
    w.set_insets(edges)
    check(w.insets.top == 44.0 && w.insets.bottom == 34.0, 'set_insets copy')
    w.set_title_bar_insets(core.title_bar_insets_new(78.0, 0.0, 28.0))
    check(w.title_bar_insets.left == 78.0 && w.title_bar_insets.height == 28.0, 'set_title_bar_insets')
    println('core_context_window_state tests:', g_pass, 'passed,', g_fail, 'failed')
}
