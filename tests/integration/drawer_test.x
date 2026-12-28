import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/drawer.rs: drawers: panels from the bottom of the window, closed by dragging
// them down.

type drawn_t:core.app_t = struct {
    bool shown
    int dismissed
}

pub fn drawn_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.button('Open').clicked() {
        ui.open_dialog('drawer')
    }
    var drawer = ui.drawer('drawer').title('Move goal')
    self.shown = drawer.children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Submit').show()
    })
    if ui.dialog_dismissed('drawer') { self.dismissed += 1 }
}

// Presses the grip and moves the pointer `by` down.
fn hold(ptr<tk.harness_t> h, f32 grip_x, f32 grip_y, f32 by) {
    h.move_to(grip_x, grip_y)
    h.press()
    h.move_to(grip_x, grip_y + by)
}

// Lets go, cancelled or not, then draws an idle frame.
fn release(ptr<tk.harness_t> h, bool cancel) {
    var input = h.input()
    input.released = true
    input.down = false
    input.cancel = cancel
    h.frame()
    h.frame()
}

fn same_rect(r.rect_t a, r.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn a_drawer_closes_when_dragged_far_enough_down() {
    var app = drawn_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    h.frame()
    tk.check(app.shown, 'drawer: open')
    var panel = h.get(core.ACCESS_ROLE_DIALOG, 'Move goal').rect()
    var grip_x = 200.0 as f32
    var grip_y = panel.y + 8.0
    // A little way, and it stays, back where it was: at once, as motion is off.
    hold(&h, grip_x, grip_y, 10.0)
    release(&h, false)
    tk.check(app.shown, 'drawer: a short drag keeps it')
    tk.check(same_rect(h.get(core.ACCESS_ROLE_DIALOG, 'Move goal').rect(), panel), 'drawer: back where it was')
    // Most of its height, and it goes when let go, even outside the window, but not before.
    hold(&h, grip_x, grip_y, 200.0)
    h.leave()
    tk.check(app.shown, 'drawer: still open while held')
    release(&h, false)
    tk.check(!app.shown, 'drawer: closed once let go')
    tk.check(app.dismissed == 1, 'drawer: dismissed once')
    // A cancelled drag keeps it open, and Escape closes it.
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    h.frame()
    hold(&h, grip_x, grip_y, 200.0)
    release(&h, true)
    tk.check(app.shown, 'drawer: a cancelled drag keeps it')
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(!app.shown, 'drawer: Escape closes it')
    tk.check(app.dismissed == 2, 'drawer: dismissed twice')
}

fn main() {
    a_drawer_closes_when_dragged_far_enough_down()
    tk.report('it_drawer')
}
