import cpui.src.core
import cpui.src.render as r

// tests/integration/scroll_smooth.rs: a list set to `scroll_smooth` glides to the row that code
// scrolls it to. Rust also runs these with rows of one to four lines estimated at one
// (estimated_row_height), which nax's List does not have; those runs are left out.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f64 REFRESH = 1.0 / 60.0

core.offscreen_t g_screen = core.offscreen_t{}
bool g_has_screen = false

// Harness::with(Setup::new().size(400, 300).motion(motion), app): its first frame drawn.
fn window(core.app_runner_app_t app, bool motion):core.app_runner_t {
    if !g_has_screen {
        g_screen = core.offscreen_new(400.0, 300.0, 1.0)
        g_has_screen = true
    } else {
        g_screen.invalidate()
    }
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    if !motion { theme.motion = 0.0 }
    var runner = core.app_runner_new_theme(app, 400.0, 300.0, theme)
    runner.start()
    frame(&runner)
    return runner
}

// Harness::frame: the clock stays where it is.
fn frame(ptr<core.app_runner_t> runner):core.frame_output_t {
    return g_screen.frame(runner, g_now)
}

// Harness::settle: a frame, then one each refresh while the interface asks for the next.
fn settle(ptr<core.app_runner_t> runner):core.frame_output_t {
    var end = g_now + 10.0
    var out = frame(runner)
    for out.repaint && g_now < end {
        g_now += REFRESH
        out = frame(runner)
    }
    check(!out.repaint, 'it comes to rest within 10 s')
    return out
}

// Whether `value` reads `prefix` then `n`.
fn is_named(string value, string prefix, int n):bool {
    var digits = core.ui_data_int_text(n)
    if value.len() != prefix.len() + digits.len() { return false }
    var i = 0
    for i < prefix.len() {
        if value[i] != prefix[i] { return false }
        i += 1
    }
    i = 0
    for i < digits.len() {
        if value[prefix.len() + i] != digits[i] { return false }
        i += 1
    }
    return true
}

fn label_of(ptr<core.app_runner_t> runner, string prefix, int n):(bool, r.rect_t) {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_LABEL && node.has_value && is_named(node.value, prefix, n) { return (true, node.bounds) }
        i += 1
    }
    return (false, r.rect_t{})
}

fn row_text(ptr<core.ui_core_t> ui, string prefix, int n) {
    var start = ui.text_mark()
    ui.write_str(prefix)
    ui.write_int(n)
    ui.text_written(start).show()
}

// A 300 high list of rows of one line each. It scrolls to `jump` once when set.
type feed_t:core.app_t = struct {
    bool has_jump
    int jump
}

pub fn feed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var list = ui.list(10000).row_height(30.0).h_px(300.0).scroll_smooth().show(fn(ptr<core.ui_core_t> ui, int row) {
        row_text(ui, 'Row ', row)
    })
    if self.has_jump {
        self.has_jump = false
        ui.scroll_to_row(list.id, self.jump)
    }
}

fn feed(ptr<feed_t> app, bool motion):core.app_runner_t {
    var runner = window(core.app_runner_app_for(app), motion)
    frame(&runner)
    frame(&runner)
    return runner
}

// The bottom of the row `row`, if it is built.
fn bottom(ptr<core.app_runner_t> runner, int row):(bool, f32) {
    var at = label_of(runner, 'Row ', row)
    return (at[0], at[1].y + at[1].h)
}

fn a_smooth_list_glides_to_the_row_and_ends_with_it_in_view() {
    var app = feed_t{}
    var runner = feed(&app, true)
    app.has_jump = true
    app.jump = 5000
    frame(&runner)
    check(!bottom(&runner, 5000)[0], 'a smooth list does not jump')
    // It is moving.
    check(frame(&runner).repaint, 'a smooth list glides')
    settle(&runner)
    var end = bottom(&runner, 5000)
    // Below the view, so it ends at the bottom, whole.
    check(end[0] && end[1] >= 270.0 && end[1] <= 300.5, 'the glide ends with the row at the bottom, whole')
    check(!frame(&runner).repaint, 'it does not go on')
}

fn a_list_in_a_window_without_motion_jumps() {
    var app = feed_t{}
    var runner = feed(&app, false)
    app.has_jump = true
    app.jump = 5000
    frame(&runner)
    var end = bottom(&runner, 5000)
    check(end[0] && end[1] >= 270.0 && end[1] <= 300.5, 'without motion the list jumps to the row')
}

fn a_press_stops_a_glide_and_it_does_not_come_back() {
    var app = feed_t{}
    var runner = feed(&app, true)
    app.has_jump = true
    app.jump = 5000
    frame(&runner)
    frame(&runner)
    // A press stops it where it is, and the list does not go on to the row after it.
    runner.push_pointer_move(100.0, 100.0)
    runner.push_pointer_down(100.0, 100.0)
    frame(&runner)
    runner.push_pointer_up(100.0, 100.0)
    frame(&runner)
    settle(&runner)
    check(!bottom(&runner, 5000)[0], 'a press stops the glide and it does not go on to the row')
}

// Two lists of a million rows side by side, both scrolled to a row at once.
type pair_t:core.app_t = struct {
    bool has_jump
    int jump
}

pub fn pair_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().children(fn(ptr<core.ui_core_t> ui) {
        var a = ui.list(1000000).row_height(24.0).w_px(150.0).h_px(240.0).scroll_smooth().show(fn(ptr<core.ui_core_t> ui, int row) {
            row_text(ui, 'A', row)
        })
        var b = ui.list(1000000).row_height(24.0).w_px(150.0).h_px(240.0).scroll_smooth().show(fn(ptr<core.ui_core_t> ui, int row) {
            row_text(ui, 'B', row)
        })
        if self.has_jump {
            self.has_jump = false
            ui.scroll_to_row(a.id, self.jump)
            ui.scroll_to_row(b.id, self.jump)
        }
    })
}

fn two_lists_scrolled_at_once_both_arrive_and_stop() {
    var app = pair_t{}
    var runner = window(core.app_runner_app_for(&app), true)
    frame(&runner)
    frame(&runner)
    app.has_jump = true
    app.jump = 500000
    settle(&runner)
    check(label_of(&runner, 'A', 500000)[0], 'list A reaches its row')
    check(label_of(&runner, 'B', 500000)[0], 'list B reaches its row')
    check(!frame(&runner).repaint, 'both stop')
}

fn main() {
    a_smooth_list_glides_to_the_row_and_ends_with_it_in_view()
    a_list_in_a_window_without_motion_jumps()
    a_press_stops_a_glide_and_it_does_not_come_back()
    two_lists_scrolled_at_once_both_arrive_and_stop()
    println('scroll_smooth tests:', g_pass, 'passed,', g_fail, 'failed')
}
