import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }

fn main() {
    var page = core.motion_new(0.18).cubic_bezier(0.2, 0.0, 0.0, 1.0)
    check(near(page.seconds, 0.18) && page.easing.kind == core.EASING_CUBIC_BEZIER, 'Motion::cubic_bezier')
    check(core.motion_new(0.12).easing.kind == core.EASING_EASE_OUT, 'Motion default EaseOut')
    check(core.motion_new(1.0).linear().easing.kind == core.EASING_LINEAR, 'Motion linear')
    check(near(core.easing_linear().at(0.25), 0.25), 'Linear at .25')
    check(near(core.easing_ease_out().at(0.5), 0.75), 'EaseOut at .5')
    check(near(core.easing_ease_in().at(0.5), 0.25), 'EaseIn at .5')
    var standard = core.easing_cubic_bezier(0.4, 0.0, 0.2, 1.0)
    check(standard.at(0.0) == 0.0 && near(standard.at(1.0), 1.0), 'CubicBezier endpoints')
    check(standard.at(0.5) > 0.5, 'CubicBezier mid > 0.5')
    // MotionEffects / Theme::motion_enabled (motion.rs and theme.rs doctests).
    var effects = core.motion_effects_all()
    effects.scroll = false
    var light = core.theme_light(true)
    var themed = light.with_motion_effects(effects)
    check(!themed.motion_effects.scroll && themed.motion_effects.feedback, 'with_motion_effects keeps the rest')
    var off = light.with_motion_effect(core.MOTION_EFFECT_SCROLL, false)
    check(!off.motion_enabled(core.MOTION_EFFECT_SCROLL), 'scroll turned off')
    check(off.motion_enabled(core.MOTION_EFFECT_FEEDBACK), 'feedback still on')
    var still = off
    still.motion = 0.0
    check(!still.motion_enabled(core.MOTION_EFFECT_FEEDBACK), 'no motion turns every effect off')
    check(light.motion_enabled(core.MOTION_EFFECT_POPUP) && light.motion_enabled(core.MOTION_EFFECT_REORDER), 'every effect plays by default')
    println('core_motion tests:', g_pass, 'passed,', g_fail, 'failed')
}
