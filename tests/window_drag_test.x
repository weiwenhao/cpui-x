import cpui.core as core
import cpui.render as r

// The title bar tests of tests/integration/windows.rs: Container::drag_window and Ui::drag_window.
// nax's context does not keep the title bar insets the host sets (Context::set_title_bar_insets,
// Ui::title_bar_insets), so the bar here keeps Rust's (78, 12, 28) itself.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f64 REFRESH = 1.0 / 60.0

type harness_t = struct {
    core.app_runner_t runner
    core.offscreen_t screen
    core.frame_output_t output
}

// common.rs window: a 400 × 300 window without motion, its first frame drawn.
fn window(core.app_runner_app_t app):harness_t {
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    theme.motion = 0.0
    var h = harness_t{runner: core.app_runner_new_theme(app, 400.0, 300.0, theme), screen: core.offscreen_new(400.0, 300.0, 1.0)}
    h.runner.start()
    h.frame()
    return h
}

fn harness_t.frame(*self):core.frame_output_t {
    self.output = self.screen.frame(&self.runner, g_now)
    return self.output
}

fn harness_t.advance(*self, f64 seconds):core.frame_output_t {
    var end = g_now + seconds
    for true {
        var next = g_now + REFRESH
        if !self.output.repaint {
            if !self.output.has_wake { break }
            if self.output.wake > next { next = self.output.wake }
        }
        if next + REFRESH > end { break }
        g_now = next
        self.frame()
    }
    g_now = end
    return self.frame()
}

fn harness_t.point(*self, f32 x, f32 y) {
    var input = &self.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

fn harness_t.press_at(*self, f32 x, f32 y):core.frame_output_t {
    self.point(x, y)
    self.runner.ui.ctx.input.pressed = true
    self.runner.ui.ctx.input.down = true
    return self.frame()
}

fn harness_t.release(*self):core.frame_output_t {
    self.runner.ui.ctx.input.released = true
    self.runner.ui.ctx.input.down = false
    return self.frame()
}

fn harness_t.release_at(*self, f32 x, f32 y):core.frame_output_t {
    self.point(x, y)
    return self.release()
}

fn harness_t.click_at(*self, f32 x, f32 y):core.frame_output_t {
    self.press_at(x, y)
    return self.release_at(x, y)
}

fn harness_t.move_to(*self, f32 x, f32 y):core.frame_output_t {
    self.point(x, y)
    return self.frame()
}

fn harness_t.secondary_click_at(*self, f32 x, f32 y):core.frame_output_t {
    self.point(x, y)
    self.runner.ui.ctx.input.secondary = true
    return self.frame()
}

fn harness_t.button(*self, string name):r.rect_t {
    var tree = self.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_BUTTON && node.has_label && node.label == name { return node.bounds }
        i += 1
    }
    return r.rect_t{}
}

// ---------------------------------------------------------------------------
// Bar: a bar at the top of the window, with a button in it.
// ---------------------------------------------------------------------------

type bar_t:core.app_t = struct {
    bool off
    int clicks
}

pub fn bar_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var bar = core.title_bar_insets_new(78.0, 12.0, 28.0)
    var style = core.style_row().w_fill()
    style.min_height = bar.height
    var row = ui.row().style(style).pl(bar.left).pr(bar.right)
    row.disabled(self.off).drag_window().children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('Sidebar').clicked() { self.clicks += 1 }
    })
}

// Empty space in the bar, right of its button.
f32 EMPTY_X = 300.0
f32 EMPTY_Y = 14.0

fn bar(ptr<bar_t> app):harness_t {
    var h = window(core.app_runner_app_for(app))
    // Rects are read from the layout of the frame before.
    h.frame()
    h.frame()
    return h
}

// Presses at (x, y), then moves the pointer; returns the output of the move.
fn drag(ptr<harness_t> h, f32 x, f32 y):core.frame_output_t {
    check(!h.press_at(x, y).drag_window, 'not before the pointer moves')
    return h.move_to(x + 4.0, y)
}

// Two clicks at (x, y), a moment apart; returns the output of the second release.
fn double_click(ptr<harness_t> h, f32 x, f32 y):core.frame_output_t {
    h.click_at(x, y)
    h.advance(0.2)
    return h.click_at(x, y)
}

fn center_x(r.rect_t b):f32 { return b.x + b.w / 2.0 }
fn center_y(r.rect_t b):f32 { return b.y + b.h / 2.0 }

fn a_title_bar_keeps_its_controls_clear_of_the_window_buttons() {
    var app = bar_t{}
    var h = bar(&app)
    var button = h.button('Sidebar')
    check(button.x == 78.0, 'the button starts after the window buttons')
    // Its buttons keep the pointer from the edges that resize the window; its empty space not.
    check(h.runner.ui.ctx.title_bar_widget_at(center_x(button), center_y(button)), 'a button in the bar is a title bar widget')
    check(!h.runner.ui.ctx.title_bar_widget_at(EMPTY_X, EMPTY_Y), 'empty space in the bar is not')
}

fn dragging_the_empty_title_bar_moves_the_window() {
    var app = bar_t{}
    var h = bar(&app)
    check(drag(&h, EMPTY_X, EMPTY_Y).drag_window, 'dragging the empty bar moves the window')
    check(!h.frame().drag_window, 'requested once')
    h.release()
    var button = h.button('Sidebar')
    check(!drag(&h, center_x(button), center_y(button)).drag_window, 'the button keeps the drag')
    h.release()
    check(app.clicks == 1, 'the button is clicked')
}

fn a_double_click_on_the_empty_title_bar_is_the_title_bars() {
    var app = bar_t{}
    var h = bar(&app)
    check(double_click(&h, EMPTY_X, EMPTY_Y).title_bar_double_click, 'a double click on the empty bar is the title bars')
    check(!h.frame().title_bar_double_click, 'requested once')
    var button = h.button('Sidebar')
    h.advance(1.0)
    check(!double_click(&h, center_x(button), center_y(button)).title_bar_double_click, 'not on its button')
    check(app.clicks == 2, 'the button keeps its clicks')
}

fn a_right_click_on_the_empty_title_bar_shows_the_window_menu() {
    var app = bar_t{}
    var h = bar(&app)
    var out = h.secondary_click_at(EMPTY_X, EMPTY_Y)
    check(out.has_window_menu && out.window_menu_x == EMPTY_X && out.window_menu_y == EMPTY_Y, 'a right click on the empty bar shows the window menu there')
    var button = h.button('Sidebar')
    check(!h.secondary_click_at(center_x(button), center_y(button)).has_window_menu, 'not over its buttons')
}

// The body of a small floating window: dragged it moves the window, and its clicks are its own.
type body_t:core.app_t = struct {
    int clicks
    int secondary
}

pub fn body_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var body = ui.column().w_px(48.0).h_px(48.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
    })
    if body.pressed { ui.drag_window() }
    if body.clicked { self.clicks += 1 }
    if body.secondary_clicked { self.secondary += 1 }
}

fn what_only_moves_the_window_keeps_its_clicks() {
    var app = body_t{}
    var h = window(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    // Let go no further than a click moves, a press is a click.
    check(!h.press_at(20.0, 20.0).drag_window, 'a press does not move the window')
    check(!h.move_to(22.0, 20.0).drag_window, 'nor a move within a click')
    h.release()
    check(app.clicks == 1, 'a press let go within a click is a click')
    // Moved further, it moves the window, once, and ends in no click.
    check(!h.press_at(20.0, 20.0).drag_window, 'a press does not move the window yet')
    check(h.move_to(28.0, 20.0).drag_window, 'moved further than a click, it moves the window')
    check(!h.frame().drag_window, 'once')
    h.release()
    check(app.clicks == 1, 'and ends in no click')
    // A right click is the body's, with no window menu.
    var out = h.secondary_click_at(20.0, 20.0)
    check(!out.has_window_menu && app.secondary == 1, 'a right click is the bodys, with no window menu')
}

fn a_disabled_title_bar_leaves_the_window_alone() {
    var app = bar_t{off: true}
    var h = bar(&app)
    check(!double_click(&h, EMPTY_X, EMPTY_Y).title_bar_double_click, 'a disabled bar takes no double click')
    check(!drag(&h, EMPTY_X, EMPTY_Y).drag_window, 'a disabled bar does not move the window')
}

fn main() {
    a_title_bar_keeps_its_controls_clear_of_the_window_buttons()
    dragging_the_empty_title_bar_moves_the_window()
    a_double_click_on_the_empty_title_bar_is_the_title_bars()
    a_right_click_on_the_empty_title_bar_shows_the_window_menu()
    what_only_moves_the_window_keeps_its_clicks()
    a_disabled_title_bar_leaves_the_window_alone()
    println('window_drag tests:', g_pass, 'passed,', g_fail, 'failed')
}
