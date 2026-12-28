import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/interaction.rs: clicks, focus, editing, scroll limits and list virtualization.
// The scrolling tests of the same file (flicks, wheel glides, gesture routing) are in
// core/scroll_interaction_test.x; the keyed-list tests in widgets/list_test.x.

// Runs `app` in the 600 × 400 window these tests are written for.
fn large(core.app_runner_app_t app):tk.harness_t {
    return tk.sized(app, 600.0, 400.0)
}

// The same with transitions on, for scrolling that glides.
fn gliding(core.app_runner_app_t app):tk.harness_t {
    return tk.harness_with(tk.setup_new().size(600.0, 400.0).motion(true), app)
}

fn same_rect(r.rect_t a, r.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

// The rows a list built this pass: `count` of `rows`, kept across passes so that pushing does not
// allocate each frame.
type built_t = struct {
    vec<int> rows
    int count
}

fn built_new():built_t {
    return built_t{rows: vec<int>.alloc(&ac.heap, 0, 0)}
}

fn built_t.clear(*self) {
    self.count = 0
}

fn built_t.push(*self, int row) {
    if self.count < self.rows.len() {
        self.rows[self.count] = row
    } else {
        self.rows.push(row)
    }
    self.count += 1
}

fn built_t.first(*self):int {
    if self.count == 0 { return -1 }
    return self.rows[0]
}

fn built_t.last(*self):int {
    if self.count == 0 { return -1 }
    return self.rows[self.count - 1]
}

fn built_t.contains(*self, int row):bool {
    var i = 0
    for i < self.count {
        if self.rows[i] == row { return true }
        i += 1
    }
    return false
}

// ---------------------------------------------------------------------------
// Form
// ---------------------------------------------------------------------------

type form_t:core.app_t = struct {
    int clicks
    string name
    int submitted
}

fn form_new():form_t {
    return form_t{name: ''}
}

pub fn form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_fill()).children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('按钮').clicked() { self.clicks += 1 }
        var input = ui.text_input(&self.name).placeholder('名字')
        if input.submitted() { self.submitted += 1 }
    })
}

fn click_counts_once_and_needs_release_on_target() {
    var app = form_new()
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.get(core.ACCESS_ROLE_BUTTON, '按钮').center()
    h.click_at(at[0], at[1])
    h.frame()
    tk.check(app.clicks == 1, 'click: counts once')

    h.press_at(at[0], at[1])
    h.release_at(590.0, 390.0)
    tk.check(app.clicks == 1, 'click: needs the release on the target')
}

fn input_takes_focus_and_edits_by_grapheme() {
    var app = form_new()
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])

    var out = h.type_text('ab👍🏽c')
    tk.check(out.ime, 'grapheme: ime is enabled while focused')
    tk.check(out.has_ime_area, 'grapheme: the ime area is set')
    tk.check(app.name == 'ab👍🏽c', 'grapheme: the text typed')

    // Backspace deletes a whole grapheme cluster.
    h.input().keys.push(core.KEY_LEFT)
    h.input().keys.push(core.KEY_BACKSPACE)
    h.frame()
    tk.check(app.name == 'abc', 'grapheme: backspace deletes a whole cluster')
    h.type_text('中')
    tk.check(app.name == 'ab中c', 'grapheme: typed at the caret')

    h.key(core.KEY_ENTER)
    tk.check(app.submitted == 1, 'grapheme: enter submits')

    h.key(core.KEY_ESCAPE)
    tk.check(!h.frame().ime, 'grapheme: escape releases focus')
}

fn clicking_elsewhere_drops_focus() {
    var app = form_new()
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])
    tk.check(h.frame().ime, 'elsewhere: focused')
    h.click_at(590.0, 390.0)
    tk.check(!h.frame().ime, 'elsewhere: a click elsewhere drops focus')
    h.type_text('x')
    tk.check(app.name == '', 'elsewhere: typing is ignored without focus')
}

// A touch tap presses and releases in one frame, then the finger leaves.
fn tap(ptr<tk.harness_t> h, f32 x, f32 y):bool {
    var input = h.input()
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    input.pressed = true
    input.released = true
    h.frame()
    return h.leave().ime
}

fn tapping_elsewhere_drops_focus() {
    var app = form_new()
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    tk.check(tap(&h, at[0], at[1]), 'tap: a tap focuses the input')
    tk.check(!tap(&h, 590.0, 390.0), 'tap: a tap elsewhere drops focus')
}

// ---------------------------------------------------------------------------
// Rows
// ---------------------------------------------------------------------------

type rows_t:core.app_t = struct {
    int count
    built_t built
    // How far the list is scrolled.
    f32 offset
}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.built.clear()
    var list = ui.list(self.count).row_height(20.0).style(core.style_column().fill()).show(fn(ptr<core.ui_core_t> ui, int i) {
        self.built.push(i)
        var start = ui.text_mark()
        ui.write_str('第 ')
        ui.write_int(i)
        ui.write_str(' 行')
        ui.text_written(start).show()
    })
    self.offset = ui.scroll_offset(list.id)
}

fn virtual_list_builds_only_visible_rows_and_clamps_scroll() {
    var app = rows_t{count: 100000, built: built_new()}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    // 20 rows fit; one more is partly visible.
    tk.check(app.built.first() == 0, 'virtual: starts at row 0')
    tk.check(app.built.count <= 22, tk.cat3('virtual: built ', tk.itoa(app.built.count), ' rows'))

    h.scroll_at(100.0, 100.0, 0.0, 20.0 * 50000.0)
    h.frame()
    tk.check(app.built.first() == 50000, tk.cat('virtual: scrolled to row 50000, first ', tk.itoa(app.built.first())))

    h.scroll_at(100.0, 100.0, 0.0, 1000000000.0)
    h.frame()
    tk.check(app.built.last() == 99999, 'virtual: clamped at the last row')
    tk.check(app.built.count <= 22, 'virtual: few rows at the end')

    h.scroll_at(100.0, 100.0, 0.0, -1000000000.0)
    h.frame()
    tk.check(app.built.first() == 0, 'virtual: clamped at the first row')
}

// A list of buttons that scrolls to `jump` when set, every pass while `keep` is.
type jump_t:core.app_t = struct {
    built_t built
    bool has_jump
    int jump
    bool keep
}

pub fn jump_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.built.clear()
    var list = ui.list(100000).row_height(32.0).style(core.style_column().fill()).show(fn(ptr<core.ui_core_t> ui, int i) {
        self.built.push(i)
        var start = ui.text_mark()
        ui.write_str('Row ')
        ui.write_int(i)
        ui.button_written(start).show()
    })
    if self.has_jump {
        ui.scroll_to_row(list.id, self.jump)
        self.has_jump = self.keep
    }
}

// The top and bottom of the button labelled `label`.
fn extent(ptr<tk.harness_t> h, string label):(f32, f32) {
    var rect = h.get(core.ACCESS_ROLE_BUTTON, label).rect()
    return (rect.y, rect.bottom())
}

// usize::MAX
const FAR = 0x7fffffffffffffff

fn scroll_to_row_shows_a_far_row_and_builds_only_rows_near_it() {
    var app = jump_t{built: built_new()}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()

    // Below the view: the row ends at the bottom, in the same frame.
    app.has_jump = true
    app.jump = 90000
    h.frame()
    tk.check(app.built.contains(90000), 'jump: the far row is built')
    tk.check(app.built.count <= 15, tk.cat3('jump: built ', tk.itoa(app.built.count), ' rows'))
    var e = extent(&h, 'Row 90000')
    var off = e[1] - 400.0
    if off < 0.0 { off = -off }
    tk.check(e[0] >= 0.0 && off < 0.5, 'jump: the row ends at the bottom')

    // Already in view: nothing moves. Kept in view every pass, the window idles.
    var first = app.built.rows[0]
    app.has_jump = true
    app.jump = 89995
    app.keep = true
    h.frame()
    tk.check(!h.frame().repaint, 'jump: kept in view, the window idles')
    tk.check(app.built.rows[0] == first, 'jump: a row in view does not move it')
    app.has_jump = false
    app.keep = false

    // Above the view: the row starts at the top.
    app.has_jump = true
    app.jump = 10
    h.frame()
    tk.check(app.built.first() == 10, 'jump: the row above is first')
    var above = extent(&h, 'Row 10')
    tk.check(above[0] == 0.0, 'jump: the row above starts at the top')

    // Past the end: the last row.
    app.has_jump = true
    app.jump = FAR
    h.frame()
    tk.check(app.built.last() == 99999, 'jump: past the end shows the last row')
    var end = extent(&h, 'Row 99999')
    var d = end[1] - 400.0
    if d < 0.0 { d = -d }
    tk.check(d < 0.5, 'jump: the last row ends at the bottom')
}

// ---------------------------------------------------------------------------
// scroll_into_view
// ---------------------------------------------------------------------------

type items_t:core.app_t = struct {
    bool has_reveal
    int reveal
}

pub fn items_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().w_fill().h_px(100.0).children(fn(ptr<core.ui_core_t> ui) {
        var n = 0
        for n < 20 {
            var start = ui.text_mark()
            ui.write_str('Item ')
            ui.write_int(n)
            var item = ui.button_written(start).response()
            if self.has_reveal && self.reveal == n {
                ui.scroll_into_view(item)
            }
            n += 1
        }
    })
    self.has_reveal = false
}

fn scroll_into_view_shows_a_widget_without_focusing_it() {
    var app = items_t{}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    var start = extent(&h, 'Item 15')
    tk.check(start[0] > 100.0, 'reveal: starts below the area')

    app.has_reveal = true
    app.reveal = 15
    h.frame()
    var e = extent(&h, 'Item 15')
    tk.check(e[0] >= 0.0 && e[1] <= 100.0, tk.cat3(tk.itoa(e[0] as int), '..', tk.itoa(e[1] as int)))
    var focused = h.focused()
    tk.check(!focused[0], 'reveal: the item is not focused')
}

// ---------------------------------------------------------------------------
// Layers
// ---------------------------------------------------------------------------

type layers_t:core.app_t = struct {
    bool menu_open
    bool scrim
    int menu_clicks
    int base_clicks
}

pub fn layers_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).w_fill()).children(fn(ptr<core.ui_core_t> ui) {
        var anchor = r.rect_new(20.0, 20.0, 100.0, 30.0)
        if self.menu_open {
            ui.overlay(core.place_below(anchor)).style(core.style_column()).children(fn(ptr<core.ui_core_t> ui) {
                if ui.button('浮层按钮').clicked() { self.menu_clicks += 1 }
            })
        }
        // The overlay is above, though the button below is declared later.
        ui.container(core.style_column().with_padding_edges(core.edges_xy(0.0, 34.0))).children(fn(ptr<core.ui_core_t> ui) {
            if ui.button('底层按钮').clicked() { self.base_clicks += 1 }
        })
        if self.scrim {
            ui.overlay(core.place_fill()).style(core.style_default()).children(fn(ptr<core.ui_core_t> ui) {
            })
        }
    })
}

fn overlays_receive_the_pointer_before_the_base_layer() {
    var app = layers_t{menu_open: true}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.get(core.ACCESS_ROLE_BUTTON, '浮层按钮').center()
    h.click_at(at[0], at[1])
    tk.check(app.menu_clicks == 1 && app.base_clicks == 0, 'layers: the overlay takes the click')

    // An empty full-window overlay blocks everything below, like a dialog scrim.
    app.scrim = true
    h.frame()
    h.click_at(at[0], at[1])
    tk.check(app.menu_clicks == 1 && app.base_clicks == 0, 'layers: a scrim blocks what is below')
}

fn a_release_and_the_next_press_in_one_frame_count_as_two_clicks() {
    var app = form_new()
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    var at = h.get(core.ACCESS_ROLE_BUTTON, '按钮').center()
    h.press_at(at[0], at[1])
    var input = h.input()
    input.released = true
    input.pressed = true
    input.down = true
    h.frame()
    tk.check(app.clicks == 1, 'release and press: the first click')
    h.release()
    tk.check(app.clicks == 2, 'release and press: the second click')
}

fn a_press_and_release_in_one_frame_is_one_click() {
    var app = form_new()
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    var at = h.get(core.ACCESS_ROLE_BUTTON, '按钮').center()
    var input = h.input()
    input.has_pointer = true
    input.pointer_x = at[0]
    input.pointer_y = at[1]
    input.pressed = true
    input.released = true
    h.frame()
    tk.check(app.clicks == 1, 'press and release in one frame: one click')
}

type palette_t:core.app_t = struct {
    string query
    int passes
}

pub fn palette_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.passes += 1
    var search = ui.text_input(&self.query).response()
    ui.focus(search)
}

fn focusing_the_focused_widget_every_frame_lets_the_window_idle() {
    var app = palette_t{query: ''}
    // Focus ring motion would request redraws itself.
    var theme = tk.theme_light()
    theme.motion = 0.0
    var h = tk.harness_with(tk.setup_new().size(600.0, 400.0).theme(theme), core.app_runner_app_for(&app))
    h.frame()
    var before = app.passes
    var output = h.frame()
    tk.check(app.passes == before + 1, 'focus each frame: an idle frame builds once')
    tk.check(!output.repaint, 'focus each frame: the window idles')
}

// A later area with the same id starts at the top.
type pages_t:core.app_t = struct {
    bool shown
    r.rect_t first
}

pub fn pages_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.shown {
        ui.scroll().h_px(100.0).children(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < 40 {
                var start = ui.text_mark()
                ui.write_str('第 ')
                ui.write_int(i)
                ui.write_str(' 项')
                var rsp = ui.button_written(start).response()
                if i == 0 {
                    self.first = rsp.rect()
                }
                i += 1
            }
        })
    }
}

fn a_scroll_area_that_disappears_forgets_its_offset() {
    var app = pages_t{shown: true}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    var top = app.first.y
    h.scroll_at(20.0, 50.0, 0.0, 300.0)
    h.frame()
    tk.check(app.first.y < top, 'forgets: has scrolled')
    app.shown = false
    h.frame()
    app.shown = true
    h.frame()
    h.frame()
    tk.check(app.first.y == top, 'forgets: starts from the top when it reappears')
}

type page_t:core.app_t = struct {
    int passes
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.passes += 1
    var fixed = ui.button('Outside the scroll area').w(core.sizing_fixed(100.0)).absolute().top(0).left(0).response()
    ui.overlay_for(&fixed, core.place_below(fixed.rect())).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Fixed hint').show()
    })
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.scroll().w_fill().h_px(120.0).children(fn(ptr<core.ui_core_t> ui) {
                ui.button('Inner').w(core.sizing_fixed(100.0)).show()
                var i = 0
                for i < 20 {
                    var start = ui.text_mark()
                    ui.write_str('Inner ')
                    ui.write_int(i)
                    ui.text_written(start).show()
                    i += 1
                }
            })
            var i = 0
            for i < 30 {
                var start = ui.text_mark()
                ui.write_str('Row ')
                ui.write_int(i)
                ui.text_written(start).show()
                i += 1
            }
        })
    })
}

fn scrolling_with_an_unrelated_anchor_builds_once_per_frame() {
    var app = page_t{}
    var h = large(core.app_runner_app_for(&app))
    // The fixed anchor and the moving button begin with the same rectangle.
    tk.check(same_rect(h.get(core.ACCESS_ROLE_BUTTON, 'Outside the scroll area').rect(), h.get(core.ACCESS_ROLE_BUTTON, 'Inner').rect()), 'unrelated anchor: the same rectangle at first')
    var before = h.get(core.ACCESS_ROLE_LABEL, 'Row 0').rect()
    var passes = app.passes
    h.scroll_at(20.0, 300.0, 0.0, 25.0)
    tk.check(app.passes == passes + 1, tk.cat('unrelated anchor: builds once per frame, passes ', tk.itoa(app.passes - passes)))
    tk.check(h.get(core.ACCESS_ROLE_LABEL, 'Row 0').rect().y == before.y - 25.0, 'unrelated anchor: the page scrolled')
}

// ---------------------------------------------------------------------------
// Anchors
// ---------------------------------------------------------------------------

type anchors_t:core.app_t = struct {
    bool has_offset
    f32 offset
    int builds
    bool derived
    bool edge_hints
}

pub fn anchors_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.builds += 1
    var area = ui.scroll().w_fill().h_px(240.0).scrollbar(core.SCROLLBAR_NEVER).children_with_response(fn(ptr<core.ui_core_t> ui) {
        if self.edge_hints {
            anchored_hint(ui, 'Top', false)
            ui.row().h_px(560.0).show()
            anchored_hint(ui, 'Bottom', false)
        } else {
            ui.row().h_px(144.0).show()
            anchored_hint(ui, 'Middle', self.derived)
            ui.row().h_px(420.0).show()
        }
    })
    if self.has_offset {
        ui.set_scroll_offset(area.id, self.offset)
    }
}

fn anchored_hint(ptr<core.ui_core_t> ui, string name, bool derived) {
    var anchor = ui.button(name).response()
    var rect = anchor.rect()
    var at = rect
    if derived { at = rect.inset(2.0, 3.0) }
    var place = core.place_anchored(at, core.SIDE_RIGHT, core.ALIGN_START)
    var overlay = ui.overlay(place)
    if derived { overlay = ui.overlay_for(&anchor, place) }
    overlay.p(8.0).bg_surface().children(fn(ptr<core.ui_core_t> ui) {
        ui.text(tk.cat(name, ' hint')).show()
    })
}

// The button `widget` and the text `hint`, where they are shown.
fn anchor_rects(ptr<tk.harness_t> h, string widget, string hint):(r.rect_t, r.rect_t) {
    return (h.get(core.ACCESS_ROLE_BUTTON, widget).rect(), h.get(core.ACCESS_ROLE_LABEL, hint).rect())
}

fn an_anchored_overlay_follows_scroll_requests_and_wheel_glides_in_the_same_frame() {
    var k = 0
    for k < 2 {
        var derived = k == 1
        var app = anchors_t{derived: derived}
        var h = gliding(core.app_runner_app_for(&app))
        var rects = anchor_rects(&h, 'Middle', 'Middle hint')
        var button = rects[0]
        var gap = rects[1].y - button.y
        f32 want = 8.0
        if derived { want = 11.0 }
        tk.check(gap == want, 'anchored: the hint\'s gap below the button\'s top')
        app.has_offset = true
        app.offset = 32.0
        h.frame()
        app.has_offset = false
        var after = anchor_rects(&h, 'Middle', 'Middle hint')
        var scrolled = after[0]
        tk.check(scrolled.y == button.y - 32.0, 'anchored: the button scrolled')
        tk.check(after[1].y - scrolled.y == gap, 'anchored: programmatic scroll keeps the hint with it')

        var input = h.input()
        input.has_pointer = true
        input.pointer_x = 20.0
        input.pointer_y = 50.0
        input.scroll = 80.0
        input.scroll_notches = true
        var i = 0
        for i < 16 {
            var frame = h.advance(0.016)
            var now = anchor_rects(&h, 'Middle', 'Middle hint')
            tk.check(now[1].y - now[0].y == gap, 'anchored: the hint follows a wheel glide in the same frame')
            if !frame.repaint { break }
            i += 1
        }
        var last = anchor_rects(&h, 'Middle', 'Middle hint')
        tk.check(last[0].y < scrolled.y, 'anchored: the wheel scrolled')
        k += 1
    }
}

fn an_anchored_overlay_stays_put_when_the_wheel_goes_past_an_edge() {
    var app = anchors_t{edge_hints: true}
    var h = gliding(core.app_runner_app_for(&app))
    var k = 0
    for k < 2 {
        var name = 'Top'
        var hint = 'Top hint'
        f32 step = -40.0
        if k == 1 {
            name = 'Bottom'
            hint = 'Bottom hint'
            step = 40.0
        }
        app.has_offset = true
        if k == 0 {
            // Return to the top from within the area before testing a gesture at the edge.
            app.offset = 24.0
            h.frame()
            app.offset = 0.0
        } else {
            app.offset = 1000.0
        }
        h.frame()
        app.has_offset = false
        var at = h.get(core.ACCESS_ROLE_BUTTON, name).center()
        var input = h.input()
        input.has_pointer = true
        input.pointer_x = at[0]
        input.pointer_y = at[1]
        h.frame()
        var edge = anchor_rects(&h, name, hint)
        input = h.input()
        input.scroll = step
        input.scroll_notches = true
        var i = 0
        for i < 8 {
            var builds = app.builds
            h.advance(0.016)
            var now = anchor_rects(&h, name, hint)
            tk.check(same_rect(now[0], edge[0]) && same_rect(now[1], edge[1]), tk.cat('edge: stays put past ', name))
            tk.check(app.builds == builds + 1, tk.cat('edge: one build a frame in the overshoot at ', name))
            i += 1
        }
        k += 1
    }
}

fn main() {
    click_counts_once_and_needs_release_on_target()
    input_takes_focus_and_edits_by_grapheme()
    clicking_elsewhere_drops_focus()
    tapping_elsewhere_drops_focus()
    virtual_list_builds_only_visible_rows_and_clamps_scroll()
    scroll_to_row_shows_a_far_row_and_builds_only_rows_near_it()
    scroll_into_view_shows_a_widget_without_focusing_it()
    overlays_receive_the_pointer_before_the_base_layer()
    a_release_and_the_next_press_in_one_frame_count_as_two_clicks()
    a_press_and_release_in_one_frame_is_one_click()
    focusing_the_focused_widget_every_frame_lets_the_window_idle()
    a_scroll_area_that_disappears_forgets_its_offset()
    scrolling_with_an_unrelated_anchor_builds_once_per_frame()
    an_anchored_overlay_follows_scroll_requests_and_wheel_glides_in_the_same_frame()
    an_anchored_overlay_stays_put_when_the_wheel_goes_past_an_edge()
    tk.report('interaction')
}
