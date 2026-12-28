import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// crates/cpui/src/motion/tests.rs: easing curves (core/motion.x) and springs (core/ui_theme.x,
// where Rust's SpringValue is ui_spring_value_t).

fn all_easings():vec<core.easing_t> {
    var all = vec<core.easing_t>.alloc(&ac.heap, core.easing_t{}, 0)
    all.push(core.easing_linear())
    all.push(core.easing_ease_in())
    all.push(core.easing_ease_out())
    all.push(core.easing_ease_in_out())
    all.push(core.easing_cubic_bezier(0.4, 0.0, 0.2, 1.0))
    return all
}

fn close(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 {
        d = -d
    }
    return d < (0.0001 as f32)
}

fn every_curve_runs_from_start_to_end() {
    var all = all_easings()
    var i = 0
    for i < all.len() {
        var easing = all[i]
        var name = tk.itoa(i)
        tk.check(easing.at(0.0) == 0.0, tk.cat('every_curve_runs_from_start_to_end: start ', name))
        tk.check(close(easing.at(1.0), 1.0), tk.cat('every_curve_runs_from_start_to_end: end ', name))
        tk.check(easing.at(-1.0) == 0.0, tk.cat('every_curve_runs_from_start_to_end: clamps time before ', name))
        tk.check(close(easing.at(2.0), 1.0), tk.cat('every_curve_runs_from_start_to_end: clamps time after ', name))
        i += 1
    }
}

fn every_curve_moves_forward() {
    var all = all_easings()
    var i = 0
    for i < all.len() {
        var easing = all[i]
        var forward = true
        var previous = easing.at(0.0)
        var step = 1
        for step <= 100 {
            var value = easing.at((step as f32) / (100.0 as f32))
            if value < previous {
                forward = false
            }
            previous = value
            step += 1
        }
        tk.check(forward, tk.cat('every_curve_moves_forward: ', tk.itoa(i)))
        i += 1
    }
}

fn ease_in_out_is_symmetric() {
    var curve = core.easing_ease_in_out()
    var i = 0
    for i <= 10 {
        var t = (i as f32) / (10.0 as f32)
        var a = curve.at(t)
        var b = curve.at(1.0 - t)
        tk.check(close(a + b, 1.0), tk.cat('ease_in_out_is_symmetric: ', tk.itoa(i)))
        i += 1
    }
}

fn bezier_curves_match_known_values() {
    // The quadratic presets written as cubic Bézier curves.
    var third = (1.0 as f32) / (3.0 as f32)
    var two_thirds = (2.0 as f32) / (3.0 as f32)
    var ease_out = core.easing_cubic_bezier(third, two_thirds, two_thirds, 1.0)
    var ease_in = core.easing_cubic_bezier(third, 0.0, two_thirds, third)
    var linear = core.easing_cubic_bezier(0.25, 0.25, 0.75, 0.75)
    var out_ok = true
    var in_ok = true
    var linear_ok = true
    var i = 0
    for i <= 20 {
        var t = (i as f32) / (20.0 as f32)
        if !close(ease_out.at(t), core.easing_ease_out().at(t)) {
            out_ok = false
        }
        if !close(ease_in.at(t), core.easing_ease_in().at(t)) {
            in_ok = false
        }
        if !close(linear.at(t), t) {
            linear_ok = false
        }
        i += 1
    }
    tk.check(out_ok, 'bezier_curves_match_known_values: ease out')
    tk.check(in_ok, 'bezier_curves_match_known_values: ease in')
    tk.check(linear_ok, 'bezier_curves_match_known_values: linear')
    // The common `ease` curve, (0.25, 0.1, 0.25, 1), halfway through its time.
    tk.check(close(core.easing_cubic_bezier(0.25, 0.1, 0.25, 1.0).at(0.5), 0.8024), 'bezier_curves_match_known_values: ease')
}

fn steep_and_flat_bezier_curves_are_solved() {
    // Flat at both ends, where Newton's method stalls, and a step in the middle.
    var step = core.easing_cubic_bezier(1.0, 0.0, 0.0, 1.0)
    tk.check(step.at(0.1) < 0.01 && step.at(0.9) > 0.99, 'steep_and_flat_bezier_curves_are_solved: flat ends')
    tk.check(close(step.at(0.5), 0.5), 'steep_and_flat_bezier_curves_are_solved: middle')
    // A y outside 0 to 1 overshoots; an x outside is kept within it.
    var back = core.easing_cubic_bezier(0.34, 1.56, 0.64, 1.0)
    var over = false
    var i = 0
    for i <= 100 {
        if back.at((i as f32) / (100.0 as f32)) > 1.0 {
            over = true
        }
        i += 1
    }
    tk.check(over, 'steep_and_flat_bezier_curves_are_solved: overshoots')
    var wide = core.easing_cubic_bezier(-1.0, 0.0, 2.0, 1.0)
    tk.check(wide.at(0.3) == core.easing_cubic_bezier(0.0, 0.0, 1.0, 1.0).at(0.3), 'steep_and_flat_bezier_curves_are_solved: x kept within 0 to 1')
}

fn a_critically_damped_spring_settles_from_rest_without_overshoot() {
    var spring = core.spring_critically_damped()
    var value = core.ui_spring_value_t{value: 0.0, velocity: 0.0}
    var steps = 0
    var dt = (1.0 as f32) / (120.0 as f32)
    var within = true
    for steps < 600 && !value.step(1.0, dt, spring) {
        if value.value < 0.0 || value.value > 1.0 || value.velocity < 0.0 {
            if within {
                println('  step', steps, ':', value.value, 'at', value.velocity)
            }
            within = false
        }
        steps += 1
    }
    tk.check(within, 'a_critically_damped_spring_settles_from_rest_without_overshoot: no overshoot')
    tk.check(steps < 120, tk.cat('a_critically_damped_spring_settles_from_rest_without_overshoot: took steps ', tk.itoa(steps)))
    tk.check(value.value == 1.0, 'a_critically_damped_spring_settles_from_rest_without_overshoot: at the target')
}

fn a_long_pause_settles_a_spring_cleanly() {
    var spring = core.spring_critically_damped()
    var value = core.ui_spring_value_t{value: 0.0, velocity: 0.0}
    value.step(1.0, 0.016, spring)
    tk.check(value.step(1.0, 30.0, spring), 'a_long_pause_settles_a_spring_cleanly: settled')
    tk.check(value.value == 1.0, 'a_long_pause_settles_a_spring_cleanly: at the target')
}

fn main() {
    every_curve_runs_from_start_to_end()
    every_curve_moves_forward()
    ease_in_out_is_symmetric()
    bezier_curves_match_known_values()
    steep_and_flat_bezier_curves_are_solved()
    a_critically_damped_spring_settles_from_rest_without_overshoot()
    a_long_pause_settles_a_spring_cleanly()
    tk.report('u_motion')
}
