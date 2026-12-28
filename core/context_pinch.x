mod core

import libc

// Context::route_pinch of crates/cpui/src/context/pointer.rs: the widget this frame's pinch
// zooms, which Ui::pinch_on (ui_ui_input.x) reads.

// A wheel notch zooms by about a fifth (context/pointer.rs WHEEL_ZOOM).
f32 CONTEXT_WHEEL_ZOOM = 200.0

// Finds the widget this frame's pinch zooms: the topmost under its center that asked for pinches in
// the last frame, and not covered by a higher layer. Over one, Command with the wheel pinches
// instead of scrolling.
pub fn context_core_t.route_pinch(*self):void {
    self.has_pinched = false
    self.pinched = 0
    var input = &self.input
    var control = input.command || input.wheel_control
    var wheel = control && !input.touch_scroll && (input.scroll != (0.0 as f32) || input.scroll_x != (0.0 as f32))
    var x = 0.0 as f32
    var y = 0.0 as f32
    if input.has_pinch {
        x = input.pinch.center_x
        y = input.pinch.center_y
    } else if input.has_pointer && wheel {
        x = input.pointer_x
        y = input.pointer_y
    } else {
        return
    }
    var found = false
    var best = 0 as u64
    var best_layer = 0 as u16
    var i = 0
    for i < self.hits.len() {
        var hit = self.hits[i]
        if context_pinch_asked(self.pinchers, hit.id) && hit.rect.contains(x, y) && (!found || hit.layer >= best_layer) {
            found = true
            best = hit.id
            best_layer = hit.layer
        }
        i += 1
    }
    if !found { return }
    // `top`: the topmost widget under the pointer.
    if input.has_pointer {
        var top = context_topmost_at(self.hits, input.pointer_x, input.pointer_y)
        if top.ok && best_layer < top.layer { return }
    }
    self.has_pinched = true
    self.pinched = best
    if wheel && !input.has_pinch {
        var factor = libc.expf(-(input.scroll + input.scroll_x) / CONTEXT_WHEEL_ZOOM)
        input.pinch_by(factor, x, y)
        input.scroll = 0.0 as f32
        input.scroll_x = 0.0 as f32
    }
}

fn context_pinch_asked(vec<u64> pinchers, u64 id):bool {
    var i = 0
    for i < pinchers.len() {
        if pinchers[i] == id { return true }
        i += 1
    }
    return false
}
