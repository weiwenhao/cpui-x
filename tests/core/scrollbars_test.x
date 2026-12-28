import cpui.src.core
import cpui.src.render as r

// tests/integration/scrollbars.rs: when scrollbars show, the room they keep, and areas that come
// to rest on a child.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f64 REFRESH = 1.0 / 60.0

// cpui-test's Harness: a runner that draws offscreen through the platform's fonts, and the output
// of its last frame. The clock is shared and moves only with advance.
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

fn harness_t.move_to(*self, f32 x, f32 y):core.frame_output_t {
    self.runner.push_pointer_move(x, y)
    return self.frame()
}

fn harness_t.scroll_at(*self, f32 x, f32 y, f32 dx, f32 dy):core.frame_output_t {
    self.runner.push_pointer_move(x, y)
    self.runner.push_scroll(dy, dx, false)
    return self.frame()
}

// Harness::resize: the state stays in the context; the target is new.
fn harness_t.resize(*self, f32 w, f32 h):core.frame_output_t {
    self.screen.target.pixels.deinit()
    self.screen = core.offscreen_new(w, h, 1.0)
    return self.frame()
}

fn harness_t.button_x1(*self, string name):f32 {
    var tree = self.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_BUTTON && node.has_label && node.label == name { return node.bounds.x + node.bounds.w }
        i += 1
    }
    return -1.0
}

fn harness_t.label(*self, string name):(bool, r.rect_t) {
    var tree = self.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_LABEL && node.has_value && node.value == name { return (true, node.bounds) }
        i += 1
    }
    return (false, r.rect_t{})
}

// ---------------------------------------------------------------------------
// Rows: rows with a button at their far edge in a 200 × 100 area at the top left, or a list of them.
// ---------------------------------------------------------------------------

type rows_t:core.app_t = struct {
    int show
    bool gutter
    bool snap
    bool list
    // An offset to set from code once, and the one read.
    bool has_set
    f32 set
    f32 offset
    r.rect_t frame
    bool has_viewport
    r.rect_t viewport
}

fn rows_row(ptr<core.ui_core_t> ui, int n) {
    ui.row().w_fill().h_px(40.0).justify_between().children(fn(ptr<core.ui_core_t> ui) {
        var start = ui.text_mark()
        ui.write_str('Row ')
        ui.write_int(n)
        ui.text_written(start).show()
        var mark = ui.text_mark()
        ui.write_str('Remove ')
        ui.write_int(n)
        var name = ui.text_slice(core.ui_core_range_t{start: mark, end: ui.text_mark()})
        ui.button(name).w(core.sizing_fixed(24.0)).show()
    })
}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var area = core.ui_core_response_t{}
    if self.list {
        var list = ui.list(30).row_height(40.0).w_px(200.0).h_px(100.0).scrollbar(self.show)
        if self.gutter { list = list.scrollbar_gutter() }
        if self.snap { list = list.snap_start() }
        area = list.show(rows_row).response
    } else {
        var c = ui.scroll().w_px(200.0).h_px(100.0).scrollbar(self.show)
        if self.gutter { c = c.scrollbar_gutter() }
        if self.snap { c = c.snap_start() }
        area = c.children_with_response(fn(ptr<core.ui_core_t> ui) {
            var n = 0
            for n < 30 {
                rows_row(ui, n)
                n += 1
            }
        })
    }
    if self.has_set {
        self.has_set = false
        ui.set_scroll_offset(area.id, self.set)
    }
    self.offset = ui.scroll_offset(area.id)
    self.frame = area.rect()
    var vp = ui.scroll_viewport(area.id)
    self.has_viewport = vp[0]
    self.viewport = vp[1]
}

fn rows(ptr<rows_t> app):harness_t {
    var h = window(core.app_runner_app_for(app))
    h.frame()
    return h
}

// The pixel at the top of the right edge, where the thumb is drawn, once the pointer has gone
// to (x, y).
fn edge_pixel(ptr<harness_t> h, f32 x, f32 y):u32 {
    h.move_to(x, y)
    var target = &h.screen.target
    var at = 10 * (target.width as int) + 196
    var px = target.pixels[at]
    return px
}

// Whether the thumb is drawn once the pointer has gone to (x, y): the edge differs from the same
// rows, scrolled as far, without a scrollbar. The pointer stays off the buttons, which it would
// light.
fn thumb_shown(ptr<harness_t> h, ptr<rows_t> app, f32 x, f32 y):bool {
    var shown = edge_pixel(h, x, y)
    var bare_app = rows_t{show: core.SCROLLBAR_NEVER, gutter: app.gutter}
    var bare = rows(&bare_app)
    bare.scroll_at(50.0, 40.0, 0.0, app.offset)
    var plain = edge_pixel(&bare, 300.0, 40.0)
    bare.screen.target.pixels.deinit()
    return shown != plain
}

fn same_rect(r.rect_t a, r.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn scrollbars_show_as_asked_and_a_gutter_keeps_the_far_edge_clear() {
    // Over the area, and a moment after the pointer leaves.
    var hover_app = rows_t{show: core.SCROLLBAR_HOVER}
    var hover = rows(&hover_app)
    check(thumb_shown(&hover, &hover_app, 50.0, 40.0), 'hover: shown over the area')
    hover.advance(0.3)
    check(thumb_shown(&hover, &hover_app, 300.0, 40.0), 'hover: still shown a moment after the pointer leaves')
    hover.advance(0.7)
    check(!thumb_shown(&hover, &hover_app, 300.0, 40.0), 'hover: hidden once the pointer has gone')

    // At the edge where it can be grabbed, or while scrolling, a trackpad's too.
    var scroll_app = rows_t{show: core.SCROLLBAR_SCROLL}
    var scroll = rows(&scroll_app)
    check(!thumb_shown(&scroll, &scroll_app, 50.0, 40.0), 'scroll: hidden over the area')
    scroll.advance(0.1)
    scroll.runner.ui.ctx.input.scroll = 30.0
    check(thumb_shown(&scroll, &scroll_app, 50.0, 40.0), 'scroll: shown while scrolling')
    scroll.advance(0.9)
    check(!thumb_shown(&scroll, &scroll_app, 50.0, 40.0), 'scroll: hidden once scrolling stops')
    // Coming to the edge, short of the bar itself, is a change a window redraws for.
    scroll.runner.ui.ctx.input.has_pointer = true
    scroll.runner.ui.ctx.input.pointer_x = 188.0
    scroll.runner.ui.ctx.input.pointer_y = 40.0
    check(scroll.runner.ui.ctx.hover_changed(), 'coming to the edge is a hover change')
    check(thumb_shown(&scroll, &scroll_app, 195.0, 40.0), 'scroll: shown at the edge')
    scroll.move_to(195.0, 20.0)
    check(scroll.runner.ui.ctx.pointer_grabbed(), 'the bar takes its own drag')

    var auto_app = rows_t{show: core.SCROLLBAR_AUTO}
    var auto = rows(&auto_app)
    check(thumb_shown(&auto, &auto_app, 300.0, 40.0), 'auto: shown while the content overflows')

    // Never shown, the edge belongs to the rows, and the wheel still scrolls.
    var never_app = rows_t{show: core.SCROLLBAR_NEVER}
    var never = rows(&never_app)
    never.move_to(196.0, 40.0)
    check(!never.runner.ui.ctx.pointer_grabbed(), 'never: the edge is not grabbed')
    never.scroll_at(196.0, 40.0, 0.0, 30.0)
    never.frame()
    check(never_app.offset == 30.0, 'never: the wheel still scrolls')
    var bounds = r.rect_new(0.0, 0.0, 200.0, 100.0)
    check(same_rect(never_app.frame, bounds), 'never: the frame is the area')
    check(never_app.has_viewport && same_rect(never_app.viewport, bounds), 'never: the viewport is the area')
    never.resize(180.0, 80.0)
    check(same_rect(never_app.frame, bounds), 'resized: the frame stays')
    check(never_app.has_viewport && same_rect(never_app.viewport, r.rect_new(0.0, 0.0, 180.0, 80.0)), 'resized: the viewport is clipped to the window')

    // The buttons end before the bar, whether it shows or not.
    var kept_app = rows_t{show: core.SCROLLBAR_HOVER, gutter: true}
    var kept = rows(&kept_app)
    var outside = kept.button_x1('Remove 0')
    check(thumb_shown(&kept, &kept_app, 196.0, 40.0), 'gutter: shown at the edge')
    check(kept.button_x1('Remove 0') == outside, 'gutter: the rows keep their width when the bar shows')
    check(outside > 0.0 && outside <= 186.0, 'gutter: the buttons end before the bar')
    var bare_app = rows_t{show: core.SCROLLBAR_HOVER}
    var bare = rows(&bare_app)
    check(bare.button_x1('Remove 0') > 190.0, 'no gutter: the buttons reach the edge')
}

fn snapping_areas_and_lists_rest_on_a_row_after_scrolling_and_a_fling_lands_on_one() {
    [bool; 2] lists = [false, true]
    var k = 0
    for k < 2 {
        var app = rows_t{snap: true, list: lists[k]}
        var h = window(core.app_runner_app_for(&app))
        h.scroll_at(50.0, 50.0, 0.0, 70.0)
        // A trackpad's events, momentum too, come closer together than this: it waits.
        h.advance(0.05)
        check(app.offset == 70.0, 'snap waits while scrolling may go on')
        h.advance(0.35)
        h.frame()
        check(app.offset == 80.0, 'snap comes to rest on the nearest row')
        // Code puts it where it says, between rows, and there it stays.
        app.has_set = true
        app.set = 130.0
        h.advance(0.1)
        h.advance(0.5)
        check(app.offset == 130.0, 'code puts it between rows, and there it stays')

        // A finger flicks up 16 px a frame, about 1000 px/s: it goes on to a row, never back.
        h.advance(0.984)
        h.runner.ui.ctx.input.down = true
        var i = 0
        for i < 8 {
            h.runner.ui.ctx.input.scroll = 16.0
            h.runner.ui.ctx.input.touch_scroll = true
            h.advance(0.016)
            i += 1
        }
        h.runner.ui.ctx.input.released = true
        h.runner.ui.ctx.input.down = false
        var last = app.offset
        var forward = true
        i = 8
        for i < 200 {
            h.advance(0.016)
            if app.offset < last { forward = false }
            last = app.offset
            i += 1
        }
        check(forward, 'a fling never goes back')
        var row = ((last / 40.0) as f64 + 0.5) as int * 40
        var off = last - (row as f32)
        if off < 0.0 { off = -off }
        check(last > 500.0 && off < 0.01, 'a fling lands on a row')
        k += 1
    }
}

// ---------------------------------------------------------------------------
// Tiles: twelve tiles, two to a line, in an area 100 high that wraps them.
// ---------------------------------------------------------------------------

type tiles_t:core.app_t = struct {
    bool has_set
    f32 set
    f32 offset
    f32 first
    f32 shift
    bool hidden
    bool has_area
    core.ui_core_response_t area
    bool has_viewport
}

pub fn tiles_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.hidden {
        self.has_viewport = false
        if self.has_area { self.has_viewport = ui.scroll_viewport(self.area.id)[0] }
        return
    }
    ui.row().h_px(self.shift).show()
    var area = ui.scroll().flex_row().flex_wrap().w_px(320.0).h_px(100.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        var n = 0
        for n < 12 {
            var tile = ui.row().w_px(150.0).h_px(40.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
            })
            if n == 0 { self.first = tile.rect().y }
            n += 1
        }
    })
    if self.has_set {
        self.has_set = false
        ui.set_scroll_offset(area.id, self.set)
    }
    self.offset = ui.scroll_offset(area.id)
    self.area = area
    self.has_area = true
    ui.overlay_for(&area, core.place_below(area.rect())).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Tiles hint').show()
    })
}

fn an_area_that_wraps_its_rows_scrolls_down() {
    var app = tiles_t{}
    var h = window(core.app_runner_app_for(&app))
    var top = app.first
    app.has_set = true
    app.set = 30.0
    h.frame()
    h.frame()
    check(app.offset == 30.0, 'an area that wraps scrolls down')
    check(app.first == top - 30.0, 'its rows move up by the offset')

    var hint = h.label('Tiles hint')
    app.shift = 30.0
    h.frame()
    var moved = h.label('Tiles hint')
    check(hint[0] && moved[0] && moved[1].y == hint[1].y + 30.0, 'an overlay for the area follows it')

    // A response can outlive its area; a read must settle to None when the area disappears.
    app.hidden = true
    h.frame()
    check(!app.has_viewport, 'the viewport of an area gone is none')
}

fn main() {
    scrollbars_show_as_asked_and_a_gutter_keeps_the_far_edge_clear()
    snapping_areas_and_lists_rest_on_a_row_after_scrolling_and_a_fling_lands_on_one()
    an_area_that_wraps_its_rows_scrolls_down()
    println('scrollbars tests:', g_pass, 'passed,', g_fail, 'failed')
}
