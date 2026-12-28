import cpui.core as core
import cpui.testkit as tk
import allocator as ac

// Unit tests of crates/cpui/src/context (tests.rs): transitions: both directions start fast and
// settle slowly, and a reversal carries on from where the value is shown.

// Values shown at each step of 0.02 seconds towards `target`, `motion` 0.2 seconds.
fn run(ptr<core.context_transition_t> t, f32 target, int steps):vec<f32> {
    var out = vec<f32>.alloc(&ac.heap, 0.0, 0)
    var i = 0
    for i < steps {
        out.push(t.step(target, 0.02, 0.2))
        i += 1
    }
    return out
}

// How far each step moved.
fn moves(vec<f32> values, f32 start):vec<f32> {
    var out = vec<f32>.alloc(&ac.heap, 0.0, 0)
    var last = start
    var i = 0
    for i < values.len() {
        var d = last - values[i]
        if d < 0.0 { d = -d }
        out.push(d)
        last = values[i]
        i += 1
    }
    return out
}

fn both_directions_start_fast_and_settle() {
    [f32; 2] froms = [0.0, 1.0]
    [f32; 2] tos = [1.0, 0.0]
    var k = 0
    for k < 2 {
        var t = core.context_transition_at(froms[k])
        var shown = run(&t, tos[k], 10)
        var steps = moves(shown, froms[k])
        var slowing = true
        var i = 0
        for i + 1 < steps.len() {
            if steps[i] < steps[i + 1] { slowing = false }
            i += 1
        }
        tk.check(slowing, tk.cat('transition: each step moves no more than the last, case ', tk.itoa(k)))
        tk.check(shown[shown.len() - 1] == tos[k], tk.cat('transition: ends at the target, case ', tk.itoa(k)))
        k += 1
    }
}

fn a_reversal_carries_on_from_where_the_value_is() {
    var t = core.context_transition_at(0.0)
    var first = run(&t, 1.0, 3)
    var halfway = first[2]
    var back = run(&t, 0.0, 1)[0]
    // No jump: the first step back starts from what was shown.
    tk.check(back < halfway && halfway - back < 0.2, 'reversal: no jump back')
    // A shorter way back takes less time.
    var rest = run(&t, 0.0, 10)
    var at = -1
    var i = 0
    for i < rest.len() {
        if at < 0 && rest[i] == 0.0 { at = i }
        i += 1
    }
    tk.check(at >= 0 && at < 9, 'reversal: a shorter way back takes less time')
}

fn without_motion_the_target_is_shown_at_once() {
    var t = core.context_transition_at(0.0)
    tk.check(t.step(1.0, 0.016, 0.0) == 1.0, 'no motion: at once forward')
    tk.check(t.step(0.0, 0.016, 0.0) == 0.0, 'no motion: at once back')
}

fn main() {
    both_directions_start_fast_and_settle()
    a_reversal_carries_on_from_where_the_value_is()
    without_motion_the_target_is_shown_at_once()
    tk.report('u_context')
}
