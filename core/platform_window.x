mod core

import cpui.render as render

// Pure window, event and presentation state ported from:
//   crates/cpui/src/app/view.rs      (View window visibility/show/hide/resize/edge/attention)
//   crates/cpui/src/app/runner.rs    (first-frame show wait, frame clock use)
//   crates/cpui/src/platform/windows/frame_clock.rs (FrameClock bookkeeping)
//   crates/cpui/src/platform/windows/rescale.rs     (pure placement choice)
//   crates/cpui-render/src/present.rs + renderer.rs (surface size, stale/occluded)
// All OS handles, event loops and rendering calls stay at the FFI boundary
// (see platform_backends.x); nothing here creates a real window.

// Where a window of (w, h) goes to be in the middle of `area`, with its top left
// corner kept in `within` and as much of the rest as fits (view.rs middle).
pub fn platform_window_middle(render.rect_t area, f32 w, f32 h, render.rect_t within):(f32, f32) {
    var x = area.x + (area.w - w) / 2.0
    var limit_x = within.x + within.w - w
    if x > limit_x { x = limit_x }
    if x < within.x { x = within.x }
    var y = area.y + (area.h - h) / 2.0
    var limit_y = within.y + within.h - h
    if y > limit_y { y = limit_y }
    if y < within.y { y = within.y }
    return (x, y)
}

// The attention a window asked the system for, so that asking again every frame
// does not restart the request (view.rs Asked).
pub type platform_attention_state_t = struct {
    bool has_on
    int on
    bool focused
}

pub fn platform_attention_new():platform_attention_state_t {
    return platform_attention_state_t{}
}

// What to ask the system after a frame that asked for `wanted`, if anything:
// (changed, has_value, value). A focused window does not ask.
pub fn platform_attention_state_t.ask(*self, bool has_wanted, int wanted):(bool, bool, int) {
    var same = false
    if has_wanted == self.has_on {
        if !has_wanted || wanted == self.on { same = true }
    }
    if same || (has_wanted && self.focused) {
        return (false, false, 0)
    }
    self.has_on = has_wanted
    self.on = wanted
    return (true, has_wanted, wanted)
}

// Focus ends a request.
pub fn platform_attention_state_t.focus(*self, bool focused):void {
    self.focused = focused
    if focused {
        self.has_on = false
        self.on = 0
    }
}
