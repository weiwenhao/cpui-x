mod core

// Port of context.rs Transition: a value easing toward target, reversal from
// shown, motion scales by distance and easing.at(progress).
pub type context_transition_t = struct {
    f32 from
    f32 to
    f32 progress
    f32 shown
}
pub fn context_transition_at(f32 value):context_transition_t {
    return context_transition_t{from: value, to: value, progress: 1.0, shown: value}
}
pub fn context_transition_t.step(*self, f32 target, f32 dt, f32 motion):f32 {
    return self.step_with(target, dt, motion, easing_ease_out())
}
pub fn context_transition_t.step_with(*self, f32 target, f32 dt, f32 motion, easing_t easing):f32 {
    if target != self.to {
        self.from = self.shown
        self.to = target
        self.progress = 0.0
    }
    var delta = self.to - self.from
    if delta < (0.0 as f32) { delta = -delta }
    var length = motion * delta
    if length > (0.0 as f32) {
        self.progress = self.progress + dt / length
        if self.progress > (1.0 as f32) { self.progress = 1.0 as f32 }
    } else {
        self.progress = 1.0 as f32
    }
    var eased = easing.at(self.progress)
    if self.progress >= (1.0 as f32) { self.shown = self.to } else { self.shown = self.from + (self.to - self.from) * eased }
    return self.shown
}
