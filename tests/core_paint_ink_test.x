import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var th = core.theme_light(true)
    var ink = core.paint_ink_of(th)
    check(ink.foreground.r == th.foreground.r && ink.muted_foreground.g == th.muted_foreground.g, 'Ink::of colors from theme')
    check(ink.accent.b == th.accent.b && ink.selection.a == th.selection.a && ink.radius_sm == th.radius_sm, 'Ink::of accent/selection/radius')
    var ds = core.context_dialog_state_t{seen: 9, has_opening: true, opening: false, has_restore: true, restore_has_id: false, restore_keyboard: true}
    check(ds.seen == 9 && ds.has_restore && !ds.restore_has_id && ds.restore_keyboard, 'DialogState nested option flags')
    var df = core.context_dialog_focus_t{dialog: 1, target: 2, scrim: 3, panel: 4, keyboard: true}
    check(df.dialog == 1 && df.panel == 4 && df.keyboard, 'DialogFocus values')
    var sc = core.context_theme_scope_t{node_start: 2, node_end: 5, theme: th, ink: ink}
    check(sc.node_start == 2 && sc.node_end == 5 && sc.ink.accent.r == ink.accent.r, 'ThemeScope range/theme/ink')
    println('core_paint_ink tests:', g_pass, 'passed,', g_fail, 'failed')
}
