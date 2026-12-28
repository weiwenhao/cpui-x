mod core

// Port of crates/cpui/src/app.rs value types Appearance and TextScale (the
// run loop, App trait and Options come after their dependencies).

pub const APPEARANCE_SYSTEM = 0
pub const APPEARANCE_LIGHT = 1
pub const APPEARANCE_DARK = 2

pub const TEXT_SCALE_SYSTEM = 0
pub const TEXT_SCALE_FIXED = 1
pub type text_scale_t = struct {
    int kind
    f32 value
}
pub fn text_scale_system():text_scale_t { return text_scale_t{kind: TEXT_SCALE_SYSTEM} }
pub fn text_scale_fixed(f32 value):text_scale_t { return text_scale_t{kind: TEXT_SCALE_FIXED, value: value} }
