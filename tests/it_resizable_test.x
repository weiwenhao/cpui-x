import cpui.core as core
import cpui.render as r
import cpui.testkit as tk

// tests/integration/resizable.rs: split panes. The other tests of the file are in
// ui_resizable_test.x.

type page_t:core.app_t = struct {
    f32 size
    bool vertical
    int second
    bool sized_second
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var vertical = self.vertical
    var panes = ui.resizable(&self.size).min(100.0).max(400.0)
    if vertical { panes = panes.vertical() }
    if self.sized_second { panes = panes.size_second().min_rest(250.0) }
    var rest = panes.first(fn(ptr<core.ui_core_t> ui) {
        ui.button('左').show()
    })
    // Declared in turn, so both can borrow the app's state.
    rest.second(fn(ptr<core.ui_core_t> ui) {
        ui.button('右').show()
        self.second += 1
    })
}

fn page(ptr<page_t> app, bool vertical):tk.harness_t {
    app.size = 200.0
    app.vertical = vertical
    return tk.sized(core.app_runner_app_for(app), 600.0, 400.0)
}

// Beside the 1 px line at 202, inside the 5 px grab area that starts at 200.
fn beside(ptr<tk.harness_t> h):u32 {
    var image = h.snapshot()
    return image.pixels[(100 * image.width + 200) as int]
}

// The ring shows only when the divider is reached from the keyboard.
fn a_divider_focused_from_the_keyboard_shows_the_focus_ring() {
    var app = page_t{}
    var h = page(&app, false)
    var plain = beside(&h)
    var at = h.only(core.ACCESS_ROLE_SPLITTER).center()
    h.click_at(at[0], at[1])
    h.move_to(500.0, 300.0)
    tk.check(beside(&h) == plain, 'ring: no ring after a click')
    var again = page_t{}
    var k = page(&again, false)
    k.key(core.KEY_TAB)
    k.key(core.KEY_TAB)
    tk.check(beside(&k) != plain, 'ring: a ring once focused from the keyboard')
}

fn main() {
    a_divider_focused_from_the_keyboard_shows_the_focus_ring()
    tk.report('resizable')
}
