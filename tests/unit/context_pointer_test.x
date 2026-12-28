import cpui.src.core
import cpui.src.testkit as tk

// Unit tests of crates/cpui/src/context/pointer.rs: a held button keeps the pointer past the
// window's edge.

fn a_press_keeps_the_pointer_past_the_edge() {
    var ctx = core.context_core_new()
    ctx.input.has_pointer = true
    ctx.input.pointer_x = 120.0
    ctx.input.pointer_y = 80.0
    ctx.input.down = true
    ctx.pointer_left()
    tk.check(ctx.input.has_pointer && ctx.input.pointer_x == 120.0 && ctx.input.pointer_y == 80.0, 'a drag goes on past the edge')
    tk.check(ctx.pointer_outside, 'nothing past the edge is hovered')

    // Its button let go elsewhere, the pointer leaves with nothing to hold it.
    ctx.input.down = false
    ctx.pointer_left()
    tk.check(!ctx.input.has_pointer, 'the pointer leaves')
}

fn a_middle_button_drag_keeps_the_pointer_and_asks_for_frames() {
    var ctx = core.context_core_new()
    ctx.input.has_pointer = true
    ctx.input.pointer_x = 120.0
    ctx.input.pointer_y = 80.0
    ctx.begin_frame(1.0)
    // The press starts over a widget that does not track the pointer, so nothing but the held
    // button can ask for the frames a pan needs.
    ctx.input.middle_down = true
    ctx.input.pointer_x = 140.0
    ctx.input.pointer_y = 90.0
    tk.check(ctx.pointer_moved(), 'a held middle button asks for a frame on a move')
    ctx.begin_frame(1.0)
    tk.check(ctx.focus.settle, 'moving with the middle button held settles')

    ctx.pointer_left()
    tk.check(ctx.input.has_pointer && ctx.input.pointer_x == 140.0 && ctx.input.pointer_y == 90.0, 'a middle-button drag goes on past the edge')
    tk.check(ctx.pointer_outside, 'nothing past the edge is hovered (middle)')

    // Its button let go elsewhere, the pointer leaves with nothing to hold it.
    ctx.input.middle_down = false
    ctx.pointer_left()
    tk.check(!ctx.input.has_pointer, 'the pointer leaves (middle)')
}

fn main() {
    a_press_keeps_the_pointer_past_the_edge()
    a_middle_button_drag_keeps_the_pointer_and_asks_for_frames()
    tk.report('u_context_pointer')
}
