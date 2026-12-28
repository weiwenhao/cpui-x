import cpui.core as core
import cpui.render as r

// The scrolling tests of tests/integration/interaction.rs: touch flings, wheel glides, and which
// area a gesture scrolls.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f64 REFRESH = 1.0 / 60.0

// cpui-test's Harness: a runner that draws offscreen through the platform's fonts, and the output
// of its last frame. The clock is shared and moves only with advance and settle.
type harness_t = struct {
    core.app_runner_t runner
    core.offscreen_t screen
    core.frame_output_t output
}

fn harness(core.app_runner_app_t app, f32 w, f32 h, bool motion):harness_t {
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    if !motion { theme.motion = 0.0 }
    var out = harness_t{runner: core.app_runner_new_theme(app, w, h, theme), screen: core.offscreen_new(w, h, 1.0)}
    out.runner.start()
    out.frame()
    return out
}

// interaction.rs gliding: a 600 × 400 window with motion.
fn gliding(core.app_runner_app_t app):harness_t {
    return harness(app, 600.0, 400.0, true)
}

fn harness_t.frame(*self):core.frame_output_t {
    self.output = self.screen.frame(&self.runner, g_now)
    return self.output
}

// Harness::advance: frames as a 60 Hz display shows them while the interface asks, or when it
// wakes, then the frame at the end.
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

// Harness::settle: a frame, then one each refresh while the interface asks for the next.
fn harness_t.settle(*self):core.frame_output_t {
    var end = g_now + 10.0
    var out = self.frame()
    for out.repaint && g_now < end {
        g_now += REFRESH
        out = self.frame()
    }
    return out
}

fn harness_t.input(*self):ptr<core.input_frame_t> {
    return &self.runner.ui.ctx.input
}

fn harness_t.point(*self, f32 x, f32 y) {
    var input = self.input()
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

// interaction.rs frame_at: draws the frame `ms` after the one `since` stood for; the frames
// before it come first, so that the input set before the last advance arrives with it.
fn harness_t.before(*self, ptr<int> since, int ms) {
    var step = ms - *since
    if step > 16 { step = 16 }
    self.advance((ms - *since - step) as f64 / 1000.0)
}

fn harness_t.at(*self, ptr<int> since, int ms) {
    var step = ms - *since
    if step > 16 { step = 16 }
    self.advance(step as f64 / 1000.0)
    *since = ms
}

// ---------------------------------------------------------------------------
// Rows: a long list under the pointer, scrolled by touch and wheel in frames 16 ms apart.
// ---------------------------------------------------------------------------

type rows_t:core.app_t = struct {
    int count
    // How far the list is scrolled.
    f32 offset
}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var list = ui.list(self.count).row_height(20.0).style(core.style_column().fill()).show(fn(ptr<core.ui_core_t> ui, int i) {
        var start = ui.text_mark()
        ui.write_str('第 ')
        ui.write_int(i)
        ui.write_str(' 行')
        ui.text_written(start).show()
    })
    self.offset = ui.scroll_offset(list.id)
}

fn flick(ptr<rows_t> app):harness_t {
    var f = gliding(core.app_runner_app_for(app))
    f.point(100.0, 100.0)
    return f
}

// Draws the frame 16 ms on; returns whether more are needed.
fn harness_t.step(*self):bool {
    return self.advance(0.016).repaint
}

// Drags the list `step` per frame for `steps` frames, then releases.
fn harness_t.flick(*self, f32 step, int steps) {
    self.input().down = true
    var i = 0
    for i < steps {
        self.input().scroll = step
        self.input().touch_scroll = true
        self.step()
        i += 1
    }
    self.input().released = true
    self.input().down = false
}

// The row at the top of the list as drawn, on whole pixels.
fn first_row(ptr<rows_t> app):int {
    var whole = (app.offset + 0.5) as int
    if app.offset < 0.0 { whole = 0 }
    return whole / 20
}

fn notches(ptr<harness_t> f, f32 count):bool {
    f.input().scroll = count * 40.0
    f.input().scroll_notches = true
    return f.step()
}

fn flick_keeps_scrolling_then_stops() {
    var app = rows_t{count: 1000}
    var f = flick(&app)
    f.flick(16.0, 10)
    check(f.step(), 'a flick keeps going')
    var released_at = first_row(&app)
    f.settle()
    // Released at about 1000 px/s after 160 px, it glides about 475 px more (20 px rows).
    check(released_at < 10, 'released before row 10')
    check(first_row(&app) >= 25 && first_row(&app) < 40, 'a flick glides about 475 px more and stops')
}

fn touching_again_catches_the_fling() {
    var app = rows_t{count: 1000}
    var f = flick(&app)
    f.flick(16.0, 10)
    var i = 0
    for i < 5 {
        f.step()
        i += 1
    }
    f.input().pressed = true
    check(!f.step(), 'no fling after a press')
    var caught_at = first_row(&app)
    f.step()
    check(first_row(&app) == caught_at, 'the fling stops where it was caught')
}

fn wheel_notches_glide_and_a_press_stops_them_where_they_are() {
    var app = rows_t{count: 1000}
    var f = flick(&app)
    // Five notches of 40 px over 20 px rows, arriving as the frame starts: none of the way yet,
    // then part of it, then all of it.
    check(notches(&f, 5.0), 'frames follow notches')
    check(first_row(&app) == 0, 'none of the way yet')
    f.step()
    check(first_row(&app) >= 1 && first_row(&app) < 10, 'part of the way')
    f.settle()
    check(first_row(&app) == 10, 'all of the way')
    // Notches the same way while gliding add up; ones that came a while before the frame are
    // part of the way already. After a pause, they start over at full speed.
    f.advance(0.5)
    var frame = g_now + 0.016
    f.input().has_scroll_at = true
    f.input().scroll_at = frame - 0.04
    notches(&f, 5.0)
    check(first_row(&app) > 10, 'notches that came before the frame are part of the way already')
    notches(&f, 5.0)
    f.settle()
    check(first_row(&app) == 30, 'notches while gliding add up')
    // A press stops the glide where it is.
    notches(&f, 5.0)
    f.input().pressed = true
    f.step()
    var pressed_at = first_row(&app)
    f.input().released = true
    f.settle()
    check(pressed_at < 40 && first_row(&app) == pressed_at, 'a press stops the glide where it is')
    // With motion off, a notch scrolls at once.
    f.runner.ui.ctx.settings.theme.motion = 0.0
    var before = first_row(&app)
    notches(&f, 5.0)
    check(first_row(&app) == before + 10, 'with motion off a notch scrolls at once')
}

fn turning_scroll_motion_off_settles_a_glide_and_keeps_scrolling_directly() {
    var app = rows_t{count: 1000}
    var f = flick(&app)
    check(notches(&f, 5.0), 'the notches glide')
    f.step()
    check(first_row(&app) < 10, 'part of the way')
    f.runner.ui.ctx.settings.theme = f.runner.ui.ctx.settings.theme.with_motion_effect(core.MOTION_EFFECT_SCROLL, false)
    f.step()
    check(first_row(&app) == 10, 'the glide lands where it was going')
    f.settle()
    check(!f.step(), 'no frames follow once it settles')
    // A notch applies at once.
    check(!notches(&f, 1.0), 'a notch asks for no frames after it')
    check(first_row(&app) == 12, 'a notch applies at once')
    // A touch drag still follows the pointer.
    f.point(100.0, 100.0)
    f.input().down = true
    f.input().scroll = 20.0
    f.input().touch_scroll = true
    check(!f.step(), 'a touch drag asks for no frames after it')
    check(first_row(&app) == 13, 'a touch drag still follows the pointer')
}

fn fling_stops_at_the_edge() {
    var app = rows_t{count: 1000}
    var f = flick(&app)
    f.flick(-16.0, 10)
    f.step()
    check(!f.step(), 'nothing to fling past the top')
    check(first_row(&app) == 0, 'the list stays at its top')
}

// ---------------------------------------------------------------------------
// Nested: a page with a scroll area in it, as offsets (page, inner) after the last layout.
// ---------------------------------------------------------------------------

type nested_t:core.app_t = struct {
    f32 page
    f32 inner
    // The inner area's id, kept here: a closure gets its own copy of a local.
    u64 inner_id
}

fn numbered(ptr<core.ui_core_t> ui, string prefix, int n) {
    var start = ui.text_mark()
    ui.write_str(prefix)
    ui.write_int(n)
    ui.text_written(start).show()
}

pub fn nested_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var page = ui.scroll().w_fill().h_px(200.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        var area = ui.scroll().w_fill().h_px(100.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < 20 {
                numbered(ui, 'Inner ', i)
                i += 1
            }
        })
        self.inner_id = area.id
        var j = 0
        for j < 30 {
            numbered(ui, 'Page ', j)
            j += 1
        }
    })
    self.page = ui.scroll_offset(page.id)
    self.inner = ui.scroll_offset(self.inner_id)
}

fn nested_at(ptr<harness_t> h, ptr<nested_t> app, ptr<int> since, int ms, f32 scroll, bool touch) {
    h.before(since, ms)
    var input = h.input()
    input.has_pointer = true
    input.pointer_x = 50.0
    input.pointer_y = 30.0
    input.scroll = scroll
    input.touch_scroll = touch
    input.down = touch
    // The finger lifts in the frame after it moved, and later touches the trackpad again.
    input.released = !touch && ms == 64
    input.scroll_began = ms == 864
    h.at(since, ms)
}

fn a_gesture_keeps_to_its_area_and_the_next_one_at_its_edge_moves_the_area_around() {
    var app = nested_t{}
    var h = gliding(core.app_runner_app_for(&app))
    var since = 0
    nested_at(&h, &app, &since, 0, 0.0, false)
    // A drag past the inner area's end stops there, and its fling does not carry on outside.
    [int; 3] drags = [16, 32, 48]
    var k = 0
    for k < 3 {
        nested_at(&h, &app, &since, drags[k], 150.0, true)
        k += 1
    }
    nested_at(&h, &app, &since, 64, 0.0, false)
    nested_at(&h, &app, &since, 400, 0.0, false)
    var inner = app.inner
    check(app.page == 0.0 && inner > 200.0, 'a drag keeps to the inner area, and so does its fling')
    // After a pause, a new gesture moves the page, and keeps to it even back past where it
    // started.
    nested_at(&h, &app, &since, 800, 50.0, false)
    nested_at(&h, &app, &since, 816, 0.0, false)
    check(app.page == 50.0 && app.inner == inner, 'after a pause a new gesture moves the page')
    nested_at(&h, &app, &since, 832, -400.0, false)
    nested_at(&h, &app, &since, 848, 0.0, false)
    check(app.page == 0.0 && app.inner == inner, 'the gesture keeps to the page back past where it started')
    // A finger touching the trackpad starts the next one at once, in the innermost area with
    // room again.
    nested_at(&h, &app, &since, 864, -50.0, false)
    nested_at(&h, &app, &since, 880, 0.0, false)
    check(app.page == 0.0 && app.inner == inner - 50.0, 'a new touch starts in the innermost area with room')
}

// ---------------------------------------------------------------------------
// Sheet: larger than its area both ways, as offsets (across, down) after the last layout.
// ---------------------------------------------------------------------------

type sheet_t:core.app_t = struct {
    f32 x
    f32 y
}

pub fn sheet_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var sheet = ui.scroll().both_axes().w_px(200.0).h_px(100.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        var row = 0
        for row < 30 {
            ui.row().children(fn(ptr<core.ui_core_t> ui) {
                var column = 0
                for column < 10 {
                    var start = ui.text_mark()
                    ui.write_int(row)
                    ui.write_str(':')
                    ui.write_int(column)
                    ui.text_written(start).width(core.sizing_fixed(60.0)).show()
                    column += 1
                }
            })
            row += 1
        }
    })
    self.x = ui.scroll_offset_x(sheet.id)
    self.y = ui.scroll_offset(sheet.id)
}

fn sheet_at(ptr<harness_t> h, ptr<int> since, int ms, f32 dx, f32 dy, bool touch) {
    h.before(since, ms)
    var input = h.input()
    input.has_pointer = true
    input.pointer_x = 100.0
    input.pointer_y = 50.0
    input.scroll_x = dx
    input.scroll = dy
    input.touch_scroll = touch
    input.down = touch
    input.released = !touch && ms == 112
    h.at(since, ms)
}

fn an_area_scrolling_both_ways_moves_and_flings_diagonally() {
    var app = sheet_t{}
    var h = gliding(core.app_runner_app_for(&app))
    var since = 0
    sheet_at(&h, &since, 0, 0.0, 0.0, false)
    sheet_at(&h, &since, 16, 40.0, 30.0, false)
    sheet_at(&h, &since, 32, 0.0, 0.0, false)
    check(app.x == 40.0 && app.y == 30.0, 'the wheel moves it both ways at once')
    // A finger moves it both ways at once, and it glides on both ways after the lift.
    [int; 4] drags = [48, 64, 80, 96]
    var k = 0
    for k < 4 {
        sheet_at(&h, &since, drags[k], 8.0, 6.0, true)
        k += 1
    }
    sheet_at(&h, &since, 112, 0.0, 0.0, false)
    var lifted_x = app.x
    var lifted_y = app.y
    sheet_at(&h, &since, 200, 0.0, 0.0, false)
    check(lifted_x >= 72.0 && app.x > lifted_x && app.y > lifted_y, 'it flings on both ways after the lift')
}

// ---------------------------------------------------------------------------
// Panes: two sibling scroll areas, each with room below, as their offsets (left, right).
// ---------------------------------------------------------------------------

type panes_t:core.app_t = struct {
    f32 left
    f32 right
    bool left_open
    bool cover
}

fn pane(ptr<core.ui_core_t> ui):f32 {
    var area = ui.scroll().w_px(200.0).h_px(200.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        ui.column().h_px(600.0).show()
    })
    return ui.scroll_offset(area.id)
}

pub fn panes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().gap(0.0).w_fill().h_fill().children(fn(ptr<core.ui_core_t> ui) {
        if self.left_open {
            ui.key(1, fn(ptr<core.ui_core_t> ui) {
                self.left = pane(ui)
            })
        }
        ui.key(2, fn(ptr<core.ui_core_t> ui) {
            self.right = pane(ui)
        })
    })
    if self.cover {
        ui.overlay(core.place_fill()).style(core.style_default()).children(fn(ptr<core.ui_core_t> ui) {
        })
    }
}

fn panes_scroll(ptr<harness_t> h, ptr<panes_t> app, f32 x, f32 y, f32 amount, bool notches, bool began):bool {
    h.point(x, y)
    h.input().scroll = amount
    h.input().scroll_notches = notches
    h.input().scroll_began = began
    h.frame()
    return true
}

fn panes_are(ptr<panes_t> app, f32 left, f32 right):bool {
    return app.left == left && app.right == right
}

fn a_trackpad_gesture_keeps_its_pane_across_a_sibling() {
    var app = panes_t{left_open: true}
    var h = harness(core.app_runner_app_for(&app), 400.0, 200.0, false)
    h.frame()
    h.frame()
    panes_scroll(&h, &app, 50.0, 50.0, 40.0, false, true)
    check(panes_are(&app, 40.0, 0.0), 'a gesture scrolls the pane under the pointer')
    // Coasting over the sibling keeps scrolling where the gesture began.
    h.advance(0.016)
    panes_scroll(&h, &app, 250.0, 50.0, 20.0, false, false)
    check(panes_are(&app, 60.0, 0.0), 'coasting over the sibling keeps to the pane it began in')
    // Momentum that begins after the fingers lift goes on with the same gesture.
    h.input().scroll_ended = true
    h.frame()
    h.advance(0.016)
    panes_scroll(&h, &app, 250.0, 50.0, 10.0, false, false)
    check(panes_are(&app, 70.0, 0.0), 'momentum after the lift goes on with the same gesture')
    // A wheel notch after it ends routes to the pane under the pointer again.
    h.input().scroll_ended = true
    h.frame()
    panes_scroll(&h, &app, 250.0, 50.0, 20.0, true, false)
    check(panes_are(&app, 70.0, 20.0), 'a wheel notch after it ends scrolls the pane under the pointer')
    // A new direct gesture starts at the pane under the pointer.
    panes_scroll(&h, &app, 250.0, 50.0, 20.0, false, true)
    check(panes_are(&app, 70.0, 40.0), 'a new gesture starts at the pane under the pointer')
}

fn the_rest_of_a_gesture_is_dropped_when_its_pane_closes_or_is_covered() {
    [bool; 2] closes = [true, false]
    var k = 0
    for k < 2 {
        var close = closes[k]
        var app = panes_t{left_open: true}
        var h = harness(core.app_runner_app_for(&app), 400.0, 200.0, false)
        h.frame()
        h.frame()
        panes_scroll(&h, &app, 50.0, 50.0, 40.0, false, true)
        check(panes_are(&app, 40.0, 0.0), 'the gesture scrolls the left pane')
        if close { app.left_open = false } else { app.cover = true }
        h.frame()
        h.advance(0.016)
        var x = 250.0 as f32
        if close { x = 50.0 }
        panes_scroll(&h, &app, x, 50.0, 20.0, false, false)
        check(panes_are(&app, 40.0, 0.0), 'the rest of the gesture is dropped')
        if close {
            panes_scroll(&h, &app, x, 50.0, 20.0, false, true)
            check(panes_are(&app, 40.0, 20.0), 'a new gesture starts fresh')
        }
        k += 1
    }
}

fn main() {
    flick_keeps_scrolling_then_stops()
    touching_again_catches_the_fling()
    wheel_notches_glide_and_a_press_stops_them_where_they_are()
    turning_scroll_motion_off_settles_a_glide_and_keeps_scrolling_directly()
    fling_stops_at_the_edge()
    a_gesture_keeps_to_its_area_and_the_next_one_at_its_edge_moves_the_area_around()
    an_area_scrolling_both_ways_moves_and_flings_diagonally()
    a_trackpad_gesture_keeps_its_pane_across_a_sibling()
    the_rest_of_a_gesture_is_dropped_when_its_pane_closes_or_is_covered()
    println('scroll_interaction tests:', g_pass, 'passed,', g_fail, 'failed')
}
