mod font

import allocator as ac

// Port of cpui-render/src/text/font.rs value types FontStack and FontSet.
// Vecs use allocator-backed vec<T>; callers build stacks with push.

pub type font_stack_t = struct {
    vec<font_spec_t> fonts
    bool has_weight
    u16 weight
    bool monospaced
    // FontStack::features: the OpenType features its text is shaped with.
    vec<font_feature_t> features
}
pub fn font_stack_proportional():font_stack_t {
    return font_stack_t{fonts: vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0)}
}
pub fn font_stack_monospaced():font_stack_t {
    return font_stack_t{fonts: vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0), monospaced: true}
}
pub fn font_stack_t.add(*self, font_spec_t spec):void { self.fonts.push(spec) }
pub fn font_stack_t.with_weight(self, u16 weight):font_stack_t { var s = self; s.has_weight = true; s.weight = weight; return s }

pub const FONT_SET_MAX_STACKS = 8

// FontFeatures: the OpenType features interface and monospaced text are shaped with, such as a
// stylistic set or slashed zero.
pub type font_features_t = struct {
    vec<font_feature_t> ui
    vec<font_feature_t> mono
}

pub type font_set_t = struct {
    vec<font_spec_t> ui
    vec<font_spec_t> mono
    font_weights_t weights
    vec<font_stack_t> stacks
    string cjk_language
    font_features_t features
    // Apple platforms: text is set as the system sets its own instead of as CPUI does. Characters get the tracking that
    // their font has for the size (the `trak` table), Han is drawn with PingFang's cut for interfaces, and quotes and
    // ellipses come from the first font that has them, whatever stands beside them. Numbers are kerned like words, there is
    // some room between Han and letters, and glyphs are as heavy as with the font smoothing of the system.
    bool native
}

pub fn font_set_default():font_set_t {
    return font_set_t{
        ui: vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0),
        mono: vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0),
        weights: font_weights_default(),
        stacks: vec<font_stack_t>.alloc(&ac.heap, font_stack_t{}, 0),
    }
}
pub fn font_set_t.add(*self, font_stack_t stack):int {
    self.stacks.push(stack)
    return self.stacks.len() - 1
}
