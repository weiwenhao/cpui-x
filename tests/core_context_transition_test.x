import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.0001 as f32) }
fn main() {
    var t = core.context_transition_at(1.0)
    check(t.step(1.0, 0.1, 1.0) == 1.0 && t.progress == 1.0, 'Transition at rest stays')
    var e = core.easing_ease_out().at(0.1)
    check(near(t.step(0.0, 0.1, 1.0), 1.0 - e), 'Transition step moves with ease_out')
    var zero = core.context_transition_at(3.0)
    zero.step(5.0, 0.0, 0.0)
    check(zero.shown == 5.0, 'zero motion jumps to target')
    var r = core.context_transition_at(0.0)
    r.step(1.0, 0.25, 1.0)
    var shown = r.shown
    var rev = r.step(0.0, 0.25, 1.0)
    check(r.from == shown && rev < shown, 'reversal starts from shown value')
    var full = core.context_transition_at(0.0)
    check(near(full.step(1.0, 10.0, 1.0), 1.0) && near(full.step(2.0, 0.0, 1.0), 1.0), 'step clamps progress at one')
    println('core_context_transition tests:', g_pass, 'passed,', g_fail, 'failed')
}
