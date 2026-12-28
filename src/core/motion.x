mod core

// Port of crates/cpui/src/motion.rs: Motion durations and Easing curves.
pub const EASING_LINEAR = 0
pub const EASING_EASE_IN = 1
pub const EASING_EASE_OUT = 2
pub const EASING_EASE_IN_OUT = 3
pub const EASING_CUBIC_BEZIER = 4

pub type easing_t = struct {
    int kind
    f32 x1
    f32 y1
    f32 x2
    f32 y2
}

pub fn easing_linear():easing_t { return easing_t{kind: EASING_LINEAR} }
pub fn easing_ease_in():easing_t { return easing_t{kind: EASING_EASE_IN} }
pub fn easing_ease_out():easing_t { return easing_t{kind: EASING_EASE_OUT} }
pub fn easing_ease_in_out():easing_t { return easing_t{kind: EASING_EASE_IN_OUT} }
pub fn easing_cubic_bezier(f32 x1, f32 y1, f32 x2, f32 y2):easing_t {
    return easing_t{kind: EASING_CUBIC_BEZIER, x1: x1, y1: y1, x2: x2, y2: y2}
}

// MotionEffect: a kind of built-in motion that a theme can turn off on its own.
// Wheel smoothing, smooth list scrolling and scroll snapping.
pub const MOTION_EFFECT_SCROLL = 0
// Items sliding into place in a reorderable list.
pub const MOTION_EFFECT_REORDER = 1
// Popups, menus, dialogs and toasts fading or sliding in and out.
pub const MOTION_EFFECT_POPUP = 2
// Hover, focus, press, selection and other control state changes.
pub const MOTION_EFFECT_FEEDBACK = 3

// MotionEffects: which built-in motion effects a theme plays. Every effect plays by default; a
// theme's motion duration still turns all of them off when it is 0.
pub type motion_effects_t = struct {
    bool scroll
    bool reorder
    bool popup
    bool feedback
}

pub fn motion_effects_all():motion_effects_t {
    return motion_effects_t{scroll: true, reorder: true, popup: true, feedback: true}
}

pub fn motion_effects_t.enabled(self, int effect):bool {
    if effect == MOTION_EFFECT_SCROLL { return self.scroll }
    if effect == MOTION_EFFECT_REORDER { return self.reorder }
    if effect == MOTION_EFFECT_POPUP { return self.popup }
    return self.feedback
}

pub type motion_t = struct {
    f32 seconds
    easing_t easing
}

pub fn motion_new(f32 seconds):motion_t {
    return motion_t{seconds: seconds, easing: easing_ease_out()}
}
pub fn motion_t.linear(self):motion_t { var m = self; m.easing = easing_linear(); return m }
pub fn motion_t.ease_in(self):motion_t { var m = self; m.easing = easing_ease_in(); return m }
pub fn motion_t.ease_out(self):motion_t { var m = self; m.easing = easing_ease_out(); return m }
pub fn motion_t.ease_in_out(self):motion_t { var m = self; m.easing = easing_ease_in_out(); return m }
pub fn motion_t.cubic_bezier(self, f32 x1, f32 y1, f32 x2, f32 y2):motion_t {
    var m = self
    m.easing = easing_cubic_bezier(x1, y1, x2, y2)
    return m
}
pub fn motion_t.with_easing(self, easing_t easing):motion_t {
    var m = self
    m.easing = easing
    return m
}

fn motion_abs(f32 v):f32 { if v < 0.0 { return -v }; return v }
fn motion_clamp01(f32 v):f32 { if v < 0.0 { return 0.0 }; if v > 1.0 { return 1.0 }; return v }

fn bezier(f32 c1, f32 c2, f32 s):f32 {
    f32 r = 1.0 - s
    return 3.0 * r * r * s * c1 + 3.0 * r * s * s * c2 + s * s * s
}

fn bezier_param(f32 x1, f32 x2, f32 x):f32 {
    var s = x
    var i = 0
    for i < 8 {
        f32 error = bezier(x1, x2, s) - x
        if motion_abs(error) < 0.000001 { return s }
        f32 r = 1.0 - s
        f32 slope = 3.0 * r * r * x1 + 6.0 * r * s * (x2 - x1) + 3.0 * s * s * (1.0 - x2)
        if motion_abs(slope) < 0.000001 { break }
        s = s - error / slope
        if s < 0.0 || s > 1.0 { break }
        i += 1
    }
    f32 low = 0.0
    f32 high = 1.0
    s = x
    i = 0
    for i < 32 {
        f32 found = bezier(x1, x2, s)
        if motion_abs(found - x) < 0.000001 { break }
        if found < x { low = s } else { high = s }
        s = (low + high) / 2.0
        i += 1
    }
    return s
}

pub fn easing_t.at(self, f32 t):f32 {
    var x = motion_clamp01(t)
    if self.kind == EASING_LINEAR { return x }
    if self.kind == EASING_EASE_IN { return x * x }
    if self.kind == EASING_EASE_OUT { return 1.0 - (1.0 - x) * (1.0 - x) }
    if self.kind == EASING_EASE_IN_OUT {
        if x < 0.5 { return 2.0 * x * x }
        return 1.0 - 2.0 * (1.0 - x) * (1.0 - x)
    }
    var x1 = motion_clamp01(self.x1)
    var x2 = motion_clamp01(self.x2)
    return bezier(self.y1, self.y2, bezier_param(x1, x2, x))
}
