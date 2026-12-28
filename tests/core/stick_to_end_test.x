import cpui.src.core
import cpui.src.render as r

// tests/integration/stick_to_end.rs: scroll areas and lists that keep to their end while there,
// scrolling to the end, and reading and setting how far they are scrolled.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0

// The window: frames draw offscreen through the platform's fonts, as cpui-test's Harness does,
// so that the text is measured.
core.offscreen_t g_screen = core.offscreen_t{}
bool g_has_screen = false

// common.rs window: a 400 × 300 window without motion, its first frame drawn.
fn window(core.app_runner_app_t app):core.app_runner_t {
    if !g_has_screen {
        g_screen = core.offscreen_new(400.0, 300.0, 1.0)
        g_has_screen = true
    } else {
        g_screen.invalidate()
    }
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(app, 400.0, 300.0, theme)
    runner.start()
    frame(&runner)
    return runner
}

// Harness::frame: the clock stays where it is.
fn frame(ptr<core.app_runner_t> runner):core.frame_output_t {
    return g_screen.frame(runner, g_now)
}

fn line_text(ptr<core.ui_core_t> ui, int n) {
    var start = ui.text_mark()
    ui.write_str('Line ')
    ui.write_int(n)
    ui.text_written(start).show()
}

// Whether `value` reads "Line {n}".
fn is_line(string value, int n):bool {
    var digits = core.ui_data_int_text(n)
    var prefix = 'Line '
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

// A log of `lines` lines in a 200 × 100 scroll area at the top left, sticky or not, or a list of
// as many rows.
type log_t:core.app_t = struct {
    int lines
    bool sticky
    bool list
    bool horizontal
    bool jump
    bool keep_jumping
    bool at_end
    // An offset to set every pass, and the one read.
    bool has_set
    f32 set
    f32 offset
}

pub fn log_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var area = 0 as u64
    if self.list {
        var list = ui.list(self.lines).row_height(20.0).w_px(200.0).h_px(100.0)
        if self.sticky { list = list.stick_to_end() }
        area = list.show(fn(ptr<core.ui_core_t> ui, int row) {
            line_text(ui, row)
        }).id
    } else {
        var c = ui.scroll().w_px(200.0).h_px(100.0)
        if self.horizontal { c = c.flex_row().gap(8.0) }
        if self.sticky { c = c.stick_to_end() }
        var lines = self.lines
        area = c.children_with_response(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < lines {
                line_text(ui, i)
                i += 1
            }
        }).id
    }
    var jump = self.jump
    self.jump = false
    if jump || self.keep_jumping { ui.scroll_to_end(area) }
    if self.has_set { ui.set_scroll_offset(area, self.set) }
    self.at_end = ui.is_scrolled_to_end(area)
    self.offset = ui.scroll_offset(area)
}

fn log(ptr<log_t> app):core.app_runner_t {
    var runner = window(core.app_runner_app_for(app))
    frame(&runner)
    return runner
}

// Where line `n` is, if it is built.
fn line(ptr<core.app_runner_t> runner, int n):(bool, r.rect_t) {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_LABEL && node.has_value && is_line(node.value, n) { return (true, node.bounds) }
        i += 1
    }
    return (false, r.rect_t{})
}

// Whether line `n` is wholly inside the area.
fn in_view(ptr<core.app_runner_t> runner, int n):bool {
    var at = line(runner, n)
    var b = at[1]
    return at[0] && b.x >= 0.0 && b.x + b.w <= 200.5 && b.y >= 0.0 && b.y + b.h <= 100.5
}

// Scrolls with the wheel over the area: Harness::scroll_at then a frame.
fn wheel(ptr<core.app_runner_t> runner, f32 dy) {
    runner.push_pointer_move(10.0, 10.0)
    runner.push_scroll(dy, 0.0, false)
    frame(runner)
    frame(runner)
}

fn a_sticky_area_starts_at_its_end_and_follows_new_lines_in_the_same_frame() {
    var app = log_t{lines: 20, sticky: true}
    var runner = log(&app)
    check(in_view(&runner, 19) && !in_view(&runner, 0), 'a sticky area starts at its end')
    check(app.at_end, 'a sticky area is at its end')
    [int; 3] counts = [21, 30, 31]
    var k = 0
    for k < 3 {
        app.lines = counts[k]
        frame(&runner)
        check(in_view(&runner, counts[k] - 1), 'a sticky area follows new lines in the same frame')
        k += 1
    }
}

fn scrolling_away_stops_following_and_scrolling_back_follows_again() {
    var app = log_t{lines: 20, sticky: true}
    var runner = log(&app)
    wheel(&runner, -60.0)
    check(!app.at_end, 'scrolled away, it is not at its end')
    var before = line(&runner, 10)
    app.lines = 25
    frame(&runner)
    var after = line(&runner, 10)
    check(before[0] && after[0] && after[1].y == before[1].y, 'what the user reads stays in place')
    check(!in_view(&runner, 24), 'new lines are not followed')
    wheel(&runner, 1000.0)
    check(app.at_end && in_view(&runner, 24), 'scrolled back to the end')
    app.lines = 26
    frame(&runner)
    check(in_view(&runner, 25), 'follows again')
}

fn an_area_that_does_not_stick_keeps_its_place() {
    var app = log_t{lines: 20, sticky: false}
    var runner = log(&app)
    check(in_view(&runner, 0) && !app.at_end, 'an area that does not stick starts at its top')
    app.lines = 25
    frame(&runner)
    check(in_view(&runner, 0), 'an area that does not stick keeps its place')
}

fn scroll_to_end_reaches_lines_added_in_the_same_frame() {
    var app = log_t{lines: 20, sticky: false}
    var runner = log(&app)
    app.lines = 40
    app.jump = true
    frame(&runner)
    check(in_view(&runner, 39), 'scroll_to_end reaches lines added in the same frame')
    // Asked every pass at the end already, the window idles.
    app.keep_jumping = true
    frame(&runner)
    check(!frame(&runner).repaint, 'asked every pass at the end already, the window idles')
    // A sticky area brought back to its end follows again.
    var sticky = log_t{lines: 20, sticky: true}
    var again = log(&sticky)
    wheel(&again, -60.0)
    sticky.jump = true
    frame(&again)
    sticky.lines = 21
    frame(&again)
    check(in_view(&again, 20), 'a sticky area brought back to its end follows again')
}

fn content_that_fits_is_at_its_end() {
    var app = log_t{lines: 3, sticky: false}
    var runner = log(&app)
    check(app.at_end && in_view(&runner, 0) && in_view(&runner, 2), 'content that fits is at its end')
}

fn a_sticky_list_builds_and_shows_its_last_rows() {
    var app = log_t{lines: 10000, sticky: true, list: true}
    var runner = window(core.app_runner_app_for(&app))
    frame(&runner)
    check(in_view(&runner, 9999) && app.at_end, 'a sticky list starts at its last row')
    app.lines = 10050
    frame(&runner)
    check(in_view(&runner, 10049), 'rows added at the end are built and shown')
    wheel(&runner, -100.0)
    check(!app.at_end, 'a list scrolled away is not at its end')
    app.lines = 10060
    frame(&runner)
    check(!in_view(&runner, 10059), 'a list scrolled away does not follow')
    app.jump = true
    frame(&runner)
    check(in_view(&runner, 10059) && app.at_end, 'scroll_to_end brings a list to its last row')
}

fn a_horizontal_area_sticks_to_its_right_end() {
    var app = log_t{lines: 12, sticky: true, horizontal: true}
    var runner = window(core.app_runner_app_for(&app))
    frame(&runner)
    check(in_view(&runner, 11) && !in_view(&runner, 0), 'a horizontal area starts at its right end')
    app.lines = 13
    frame(&runner)
    check(in_view(&runner, 12), 'a horizontal area follows new lines')
}

fn scrolling_away_by_less_than_a_pixel_a_frame_stops_following() {
    [bool; 3] lists = [false, true, false]
    [bool; 3] across = [false, false, true]
    var k = 0
    for k < 3 {
        var app = log_t{lines: 200, sticky: true, list: lists[k], horizontal: across[k]}
        var runner = window(core.app_runner_app_for(&app))
        frame(&runner)
        // Half a pixel a frame, as a slow trackpad scrolls, while lines are added.
        var step = 0
        for step < 80 {
            if step % 10 == 0 { app.lines += 1 }
            wheel(&runner, -0.5)
            step += 1
        }
        check(!app.at_end && !in_view(&runner, app.lines - 1), 'half a pixel a frame scrolls away')
        app.lines += 1
        frame(&runner)
        check(!in_view(&runner, app.lines - 1), 'no longer follows')
        wheel(&runner, 1000.0)
        app.lines += 1
        frame(&runner)
        check(app.at_end && in_view(&runner, app.lines - 1), 'follows again')
        k += 1
    }
    // Content that fits is at its end, whichever way it is scrolled.
    var fits = log_t{lines: 3, sticky: true}
    var runner = log(&fits)
    wheel(&runner, -0.5)
    fits.lines = 20
    frame(&runner)
    check(fits.at_end && in_view(&runner, 19), 'content that fits is at its end, whichever way it is scrolled')
}

fn the_offset_reads_how_far_an_area_is_scrolled_and_sets_it_in_the_same_frame() {
    [bool; 2] lists = [false, true]
    var k = 0
    for k < 2 {
        var list = lists[k]
        var app = log_t{lines: 200, list: list}
        var runner = window(core.app_runner_app_for(&app))
        frame(&runner)
        var start = line(&runner, 0)[1].y
        check(app.offset == 0.0, 'the offset starts at 0')
        wheel(&runner, 30.0)
        check(app.offset == 30.0, 'the offset reads how far the wheel scrolled')
        // The first line moves up by 2000; a list, which builds only rows near the view, puts
        // row 100 of its 20 high rows where the first was.
        app.has_set = true
        app.set = 2000.0
        frame(&runner)
        check(app.offset == 2000.0, 'set_scroll_offset applies in the same frame')
        check(!frame(&runner).repaint, 'asked again, it idles')
        var row = 0
        var moved = 2000.0 as f32
        if list {
            row = 100
            moved = 0.0
        }
        var at = line(&runner, row)
        check(at[0] && at[1].y + moved == start, 'the content moves by the offset set')
        // Past the end, as far as the content allows.
        app.set = 1000000000.0
        frame(&runner)
        check(app.at_end && in_view(&runner, 199), 'an offset past the end goes as far as the content allows')
        k += 1
    }
}

fn main() {
    a_sticky_area_starts_at_its_end_and_follows_new_lines_in_the_same_frame()
    scrolling_away_stops_following_and_scrolling_back_follows_again()
    an_area_that_does_not_stick_keeps_its_place()
    scroll_to_end_reaches_lines_added_in_the_same_frame()
    content_that_fits_is_at_its_end()
    a_sticky_list_builds_and_shows_its_last_rows()
    a_horizontal_area_sticks_to_its_right_end()
    scrolling_away_by_less_than_a_pixel_a_frame_stops_following()
    the_offset_reads_how_far_an_area_is_scrolled_and_sets_it_in_the_same_frame()
    println('stick_to_end tests:', g_pass, 'passed,', g_fail, 'failed')
}
