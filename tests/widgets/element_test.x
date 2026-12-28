// ui/widget.rs Element: the methods every widget is declared through, Element::place and Ui::add.
// Ports cpui's tests/integration/layout_model.rs (self alignment, priority, column spans, grid
// weights, offsets), the Element doc examples of ui/widget.rs (Ui::add with a tooltip, disabled,
// response readers) and checks the rest of Element's settings, the Container shorthands of
// ui/container.rs, and that a builder never placed leaves the others alone.
import allocator as ac
import cpui.src.core
import cpui.src.font.{font_system_t}
import cpui.src.render
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0
font_system_t g_fonts = font_system_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    runner.run_frame(g_now)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

fn runner_of(anyptr state, core.app_runner_ui_fn_t ui_fn, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui_fn)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    runner.ui.set_measure_system(&g_fonts)
    frame(&runner)
    frame(&runner)
    return runner
}

fn rect_of(ptr<core.app_runner_t> runner, u64 id):render.rect_t {
    var r = runner.ui.ctx.full_rect_of(id)
    return r[1]
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.01
}

// The node of `role` labeled `text`, or -1.
fn find(core.access_tree_t tree, int role, string text):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && n.has_label && n.label == text { return i }
        i += 1
    }
    return -1
}

// The node whose label or value is `text`, or -1.
fn find_any(core.access_tree_t tree, string text):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if (n.has_label && n.label == text) || (n.has_value && n.value == text) { return i }
        i += 1
    }
    return -1
}

fn tooltip_open(ptr<core.app_runner_t> runner):bool {
    var i = 0
    for i < runner.ui.ctx.access.len() {
        if runner.ui.ctx.access[i].role == core.ACCESS_ROLE_TOOLTIP { return true }
        i += 1
    }
    return false
}

// Rests the pointer on `r` until a tooltip has had time to open.
fn rest_on(ptr<core.app_runner_t> runner, render.rect_t r) {
    runner.push_pointer_move(r.x + r.w / 2.0, r.y + r.h / 2.0)
    frame(runner)
    g_now += 0.2
    frame(runner)
    frame(runner)
}

// ---------------------------------------------------------------------------
// layout_model.rs: Page
// ---------------------------------------------------------------------------

type page_t = struct {
    u64 avatar
    u64 badge
    u64 video
    u64 left
    u64 right
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    ui.column().w(core.sizing_fixed(320.0)).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.stack().children(fn(ptr<core.ui_core_t> ui) {
            s.avatar = ui.row().size(core.sizing_fixed(40.0), core.sizing_fixed(40.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.badge = ui.badge('3').self_start().justify_self_end().response().id
        })
        s.video = ui.row().w_fill().aspect_ratio((16.0 as f32) / (9.0 as f32)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
        s.left = ui.button('Left').response().id
        s.right = ui.button('Right').self_end().response().id
    })
}

fn page_test() {
    var s = page_t{}
    var runner = runner_of(&s as anyptr, page_ui as core.app_runner_ui_fn_t, 400.0, 400.0)
    var avatar = rect_of(&runner, s.avatar)
    var badge = rect_of(&runner, s.badge)
    // a_badge_sits_in_the_corner_of_a_stack
    check(avatar.w == 40.0 && avatar.h == 40.0, 'the avatar is 40 square')
    check(badge.y == avatar.y, 'the badge is aligned to the top')
    check(badge.x + badge.w == avatar.x + avatar.w, 'the badge is aligned to the right')
    check(badge.w < avatar.w, 'the badge is narrower than the avatar')
    // an_aspect_ratio_follows_the_width
    var video = rect_of(&runner, s.video)
    check(video.w == 320.0 && video.h == 180.0, 'an aspect ratio follows the width')
    // a_widget_sets_its_own_alignment_in_a_column
    var column_x = avatar.x
    check(rect_of(&runner, s.left).x == column_x, 'the left button starts the column')
    var right = rect_of(&runner, s.right)
    check(right.x + right.w == column_x + 320.0, 'self_end puts the right button at the end')
}

// ---------------------------------------------------------------------------
// layout_model.rs: More
// ---------------------------------------------------------------------------

type more_t = struct {
    u64 wide
    u64 last
    u64 avatar
    u64 badge
}

fn more_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<more_t>
    ui.column().w(core.sizing_fixed(300.0)).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().w(core.sizing_fixed(200.0)).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.text('report-final-version.pdf').truncate().layout_priority(1.0).selectable().show()
            ui.text('/Users/ada/Documents/work/2026/reports').truncate().selectable().show()
        })
        ui.grid_cols(3).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            s.wide = ui.button('Wide').col_span(2).response().id
            ui.button('One').show()
            s.last = ui.button('Whole row').col_span(3).response().id
        })
        ui.stack().children(fn(ptr<core.ui_core_t> ui) {
            s.avatar = ui.row().size(core.sizing_fixed(40.0), core.sizing_fixed(40.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.badge = ui.badge('3').self_start().justify_self_end().offset(6.0, -6.0).response().id
        })
    })
}

fn more_test() {
    var s = more_t{}
    var runner = runner_of(&s as anyptr, more_ui as core.app_runner_ui_fn_t, 400.0, 400.0)
    // the_higher_priority_text_keeps_its_width
    var tree = runner.ui.accessibility()
    var name_at = find_any(tree, 'report-final-version.pdf')
    var path_at = find_any(tree, '/Users/ada/Documents/work/2026/reports')
    check(name_at >= 0 && path_at >= 0, 'both texts are listed')
    if name_at >= 0 && path_at >= 0 {
        var name = tree.nodes[name_at].bounds
        var path = tree.nodes[path_at].bounds
        check(name.w > path.w, 'the higher priority text keeps its width')
        var fill = name.w + 8.0 + path.w - 200.0
        if fill < 0.0 { fill = -fill }
        check(fill < 1.0, 'the two parts exactly fill the row')
    }
    // widgets_span_columns_of_a_grid
    var column = (280.0 as f32) / (3.0 as f32)
    var wide = rect_of(&runner, s.wide)
    var last = rect_of(&runner, s.last)
    check(near(wide.w, column * 2.0 + 10.0), 'a widget spans two columns')
    check(last.w == 300.0, 'a widget spans the whole row')
    check(last.y > wide.y, 'a span that does not fit starts a new row')
    // an_offset_pushes_a_badge_out_of_the_corner
    var avatar = rect_of(&runner, s.avatar)
    var badge = rect_of(&runner, s.badge)
    check(badge.x + badge.w == avatar.x + avatar.w + 6.0, 'the offset moves the badge right')
    check(badge.y == avatar.y - 6.0, 'the offset moves the badge up')
}

// ---------------------------------------------------------------------------
// layout_model.rs: grid_col_and_row_weights_size_widgets
// ---------------------------------------------------------------------------

type weighted_t = struct {
    [u64; 5] fixed
    [u64; 4] fit
}

fn weights(f32 a, f32 b, f32 c, int n):vec<f32> {
    var v = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    v.push(a)
    v.push(b)
    if n > 2 { v.push(c) }
    return v
}

fn weighted_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<weighted_t>
    var zero = 0.0 as f32
    var nan = zero / zero
    ui.column().children(fn(ptr<core.ui_core_t> ui) {
        // Definite height: 0.0 falls back to 1.0 -> columns [100, 200, 100], rows [100, 200].
        ui.grid_cols(3).w(core.sizing_fixed(420.0)).h(core.sizing_fixed(310.0)).gap(10.0).col_weights(weights(1.0, 2.0, 0.0, 3)).row_weights(weights(1.0, 2.0, 0.0, 2)).children(fn(ptr<core.ui_core_t> ui) {
            s.fixed[0] = ui.column().children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fixed[1] = ui.column().h(core.sizing_fixed(30.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fixed[2] = ui.column().children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fixed[3] = ui.column().children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fixed[4] = ui.column().col_span(2).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
        })
        // Content-sized height ignores row_weights; NaN and omitted weights default to 1.0.
        ui.grid_cols(3).w(core.sizing_fixed(420.0)).gap(10.0).col_weights(weights(nan, 2.0, 0.0, 2)).row_weights(weights(1.0, 5.0, 0.0, 2)).children(fn(ptr<core.ui_core_t> ui) {
            s.fit[0] = ui.column().h(core.sizing_fixed(20.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fit[1] = ui.column().h(core.sizing_fixed(20.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fit[2] = ui.column().h(core.sizing_fixed(20.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
            s.fit[3] = ui.column().h(core.sizing_fixed(25.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).id
        })
    })
}

fn weighted_test() {
    var s = weighted_t{}
    var runner = runner_of(&s as anyptr, weighted_ui as core.app_runner_ui_fn_t, 500.0, 500.0)
    var f0 = rect_of(&runner, s.fixed[0])
    var f1 = rect_of(&runner, s.fixed[1])
    var f2 = rect_of(&runner, s.fixed[2])
    var f3 = rect_of(&runner, s.fixed[3])
    var f4 = rect_of(&runner, s.fixed[4])
    check(f0.w == 100.0 && f1.w == 200.0 && f2.w == 100.0, 'column weights share the width')
    check(f0.h == 100.0 && f1.h == 30.0, 'row weights share the height; a fixed height stays')
    check(f3.y - f0.y == 110.0, 'the second row starts after the first and the gap')
    check(f4.w == 310.0 && f4.h == 200.0, 'a span covers its weighted columns and the gap')
    var g0 = rect_of(&runner, s.fit[0])
    var g1 = rect_of(&runner, s.fit[1])
    var g2 = rect_of(&runner, s.fit[2])
    var g3 = rect_of(&runner, s.fit[3])
    check(g0.w == 100.0 && g1.w == 200.0 && g2.w == 100.0, 'NaN and omitted weights count as 1')
    check(g0.h == 20.0 && g3.h == 25.0, 'a content-sized grid ignores row weights')
}

// ---------------------------------------------------------------------------
// The other settings of Element
// ---------------------------------------------------------------------------

type settings_t = struct {
    u64 start
    u64 skip
    u64 after
    u64 maxi
    u64 first
    u64 margin
    u64 column
    u64 corner
    u64 area
    bool clicked
}

fn settings_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<settings_t>
    s.start = ui.button('Go').aria_label('Start').aria_description('Starts the job').response().id
    ui.text('Level').aria_role(core.ACCESS_ROLE_SLIDER).aria_range(3.0, 0.0, 5.0).aria_value('3 of 5').show()
    s.skip = ui.button('Skip').tab_stop(false).response().id
    s.after = ui.button('Next').response().id
    s.maxi = ui.button('Max').maximize_button().response().id
    ui.button('Off').disabled(true).disabled(false).show()
    ui.button('W').when(true, fn(core.ui_core_button_t b):core.ui_core_button_t { return b.aria_label('When') }).show()
    ui.button('V').when(false, fn(core.ui_core_button_t b):core.ui_core_button_t { return b.aria_label('Never') }).show()
    ui.button('S').when_some(true, 'Some', fn(core.ui_core_button_t b, string v):core.ui_core_button_t { return b.aria_label(v) }).show()
    ui.button('N').when_some(false, 'None', fn(core.ui_core_button_t b, string v):core.ui_core_button_t { return b.aria_label(v) }).show()
    ui.button('Wi').with(fn(ptr<core.ui_core_button_t> b) { *b = (*b).aria_label('With') }).show()
    s.clicked = s.clicked || ui.button('Click').clicked()
    s.column = ui.column().children_with_response(fn(ptr<core.ui_core_t> ui) {
        s.first = ui.button('A').response().id
        s.margin = ui.button('B').ml(10.0).mt(5.0).response().id
    }).id
    s.area = ui.stack().size(core.sizing_fixed(100.0), core.sizing_fixed(100.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {
        s.corner = ui.button('C').absolute().right(0.0).bottom(0.0).response().id
    }).id
}

fn settings_test() {
    var s = settings_t{}
    var runner = runner_of(&s as anyptr, settings_ui as core.app_runner_ui_fn_t, 400.0, 600.0)
    var tree = runner.ui.accessibility()
    var start = find(tree, core.ACCESS_ROLE_BUTTON, 'Start')
    check(start >= 0 && tree.nodes[start].description == 'Starts the job', 'aria_label and aria_description name the button')
    // aria_value replaces the text it reads.
    var level = find_any(tree, '3 of 5')
    check(level >= 0 && tree.nodes[level].role == core.ACCESS_ROLE_SLIDER, 'aria_role changes the role')
    if level >= 0 {
        var n = tree.nodes[level]
        check(n.has_numeric && n.numeric_value == 3.0 && n.numeric_max == 5.0 && n.value == '3 of 5', 'aria_range and aria_value')
    }
    var off = find(tree, core.ACCESS_ROLE_BUTTON, 'Off')
    check(off >= 0 && tree.nodes[off].disabled, 'once disabled, disabled(false) does not enable it again')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'When') >= 0, 'when applies its change')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'V') >= 0 && find(tree, core.ACCESS_ROLE_BUTTON, 'Never') < 0, 'when false leaves it')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'Some') >= 0, 'when_some applies the value')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'N') >= 0, 'when_some without a value leaves it')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'With') >= 0, 'with changes the element')
    // Tab passes over the button that is not a tab stop.
    key(&runner, core.KEY_TAB)
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == s.start, 'Tab focuses the first button')
    key(&runner, core.KEY_TAB)
    check(runner.ui.ctx.focus.focus == s.after, 'Tab passes over a button that is no tab stop')
    // The window's maximize button.
    var maxed = runner.ui.maximize_button()
    var max_rect = rect_of(&runner, s.maxi)
    check(maxed[0] && maxed[1].x == max_rect.x && maxed[1].w == max_rect.w, 'maximize_button marks where the button is')
    // The readers place it and read its response.
    var click = tree.nodes[find(tree, core.ACCESS_ROLE_BUTTON, 'Click')].bounds
    runner.push_pointer_move(click.x + 2.0, click.y + 2.0)
    runner.push_pointer_down(click.x + 2.0, click.y + 2.0)
    frame(&runner)
    runner.push_pointer_up(click.x + 2.0, click.y + 2.0)
    frame(&runner)
    check(s.clicked, 'clicked() places the button and reads its click')
    // Margins and absolute insets.
    var column = rect_of(&runner, s.column)
    var first = rect_of(&runner, s.first)
    var margin = rect_of(&runner, s.margin)
    check(margin.x - column.x == 10.0 && margin.y - (first.y + first.h) == 5.0, 'margins move the button')
    var area = rect_of(&runner, s.area)
    var corner = rect_of(&runner, s.corner)
    check(corner.x + corner.w == area.x + area.w && corner.y + corner.h == area.y + area.h, 'absolute insets put it in the corner')
}

// ---------------------------------------------------------------------------
// Tooltips: on a button, on plain text, on a widget of the app's own (the ui/widget.rs examples)
// ---------------------------------------------------------------------------

pub type tag_t:core.ui_widget_t = struct {
    string text
}

pub fn tag_t.show(self, ptr<core.ui_core_t> ui):core.ui_core_response_t {
    return ui.button(self.text).outline().small().response()
}

type tips_t = struct {
    u64 save
    u64 draft
}

fn tips_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tips_t>
    ui.column().gap(40.0).children(fn(ptr<core.ui_core_t> ui) {
        s.save = ui.button('Save').tooltip('Saves the file').response().id
        ui.text('Plain words').tooltip('About the words').show()
        s.draft = ui.add(tag_t{text: 'Draft'}).tooltip('Not published yet').response().id
        ui.add(tag_t{text: 'Price'}).with(fn(ptr<tag_t> t) { t.text = 'Cost' }).show()
    })
}

fn tooltip_named(ptr<core.app_runner_t> runner, string text):bool {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == core.ACCESS_ROLE_TOOLTIP && ((n.has_label && n.label == text) || (n.has_value && n.value == text) || (n.has_description && n.description == text)) { return true }
        i += 1
    }
    // The tooltip's text may be its own label below it.
    return tooltip_open(runner) && find_any(tree, text) >= 0
}

fn tips_test() {
    var s = tips_t{}
    var runner = runner_of(&s as anyptr, tips_ui as core.app_runner_ui_fn_t, 400.0, 400.0)
    check(!tooltip_open(&runner), 'no tooltip before the pointer rests')
    rest_on(&runner, rect_of(&runner, s.save))
    check(tooltip_named(&runner, 'Saves the file'), 'a button shows its tooltip')
    var tree = runner.ui.accessibility()
    var words = find_any(tree, 'Plain words')
    check(words >= 0, 'the text is listed')
    if words >= 0 {
        rest_on(&runner, tree.nodes[words].bounds)
        check(tooltip_named(&runner, 'About the words'), 'plain text shows its tooltip')
    }
    tree = runner.ui.accessibility()
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'Draft') >= 0, 'Ui::add shows the widget')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'Cost') >= 0 && find(tree, core.ACCESS_ROLE_BUTTON, 'Price') < 0, 'Element::with changes the widget')
    rest_on(&runner, rect_of(&runner, s.draft))
    check(tooltip_named(&runner, 'Not published yet'), 'a widget of the app shows its tooltip')
}

// ---------------------------------------------------------------------------
// A builder never placed (Rust places on drop; nax on show/response)
// ---------------------------------------------------------------------------

type leak_t = struct {
    bool leak
    core.ui_core_button_t lost
    u64 kept
    u64 column
    int sets_after
}

fn leak_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<leak_t>
    s.column = ui.column().children_with_response(fn(ptr<core.ui_core_t> ui) {
        if s.leak { s.lost = ui.button('Lost').tooltip('Never').m(50.0).aria_label('Lost label').self_end() }
        s.kept = ui.button('Kept').mt(4.0).aria_label('Kept label').response().id
        ui.text('After').aria_description('Still described').show()
    }).id
    s.sets_after = ui.element_sets.len()
}

fn leak_test() {
    var s = leak_t{leak: false}
    var runner = runner_of(&s as anyptr, leak_ui as core.app_runner_ui_fn_t, 300.0, 300.0)
    var plain = rect_of(&runner, s.kept)
    check(s.sets_after == 0, 'placing frees the slots')
    s.leak = true
    frame(&runner)
    frame(&runner)
    var tree = runner.ui.accessibility()
    var kept = rect_of(&runner, s.kept)
    check(kept.x == plain.x && kept.y == plain.y && kept.w == plain.w && kept.h == plain.h, 'a builder never placed does not move the next one')
    check(find(tree, core.ACCESS_ROLE_BUTTON, 'Kept label') >= 0, 'the next one keeps its own settings')
    check(find_any(tree, 'Lost label') < 0 && find_any(tree, 'Lost') < 0, 'a builder never placed is not declared')
    var after = find_any(tree, 'After')
    check(after >= 0 && tree.nodes[after].description == 'Still described', 'later elements keep their settings')
    check(s.sets_after == 1, 'the lost slot is held until the build ends')
    rest_on(&runner, rect_of(&runner, s.kept))
    check(!tooltip_open(&runner), 'its tooltip goes nowhere')
    s.leak = false
    frame(&runner)
    check(s.sets_after == 0, 'the next build starts with no slots')
}

// ---------------------------------------------------------------------------
// Container shorthands (ui/container.rs styled! and themed_corners!)
// ---------------------------------------------------------------------------

fn container_test() {
    var s = settings_t{}
    var runner = runner_of(&s as anyptr, settings_ui as core.app_runner_ui_fn_t, 200.0, 200.0)
    var ui = &runner.ui
    var t = ui.theme
    var c = ui.column().rounded_lg().bordered().bg_muted().shadow_md()
    check(c.style_value.radius.top_left == t.radius_lg && c.style_value.radius.bottom_right == t.radius_lg, 'rounded_lg')
    check(c.style_value.has_border && c.style_value.border_width == 1.0 && c.style_value.border_color.r == t.border.r, 'bordered')
    check(c.style_value.has_background && c.style_value.background.r == t.muted.r, 'bg_muted')
    check(c.style_value.has_shadow && c.style_value.shadow.blur == 12.0 && c.style_value.shadow.offset == 2.0, 'shadow_md')
    var corners = ui.column().rounded(3.0).rounded_t_full().rounded_br_sm()
    check(corners.style_value.radius.top_left == 9999.0 && corners.style_value.radius.top_right == 9999.0, 'rounded_t_full')
    check(corners.style_value.radius.bottom_right == t.radius_sm && corners.style_value.radius.bottom_left == 3.0, 'rounded_br_sm leaves the others')
    var text = ui.column().text_sm().font_semibold().italic().not_italic().muted()
    check(text.has_text_size && text.text_size_value == t.font_size_sm, 'text_sm')
    check(text.has_font_weight && text.font_weight_value == 600, 'font_semibold')
    check(text.has_font_italic && !text.font_italic_value, 'not_italic after italic')
    check(text.has_text_color && text.text_color_value.r == t.muted_foreground.r, 'muted')
    var place = ui.column().m(4.0).mx(6.0).absolute().inset(2.0).top(1.0).col_span(0).layout_priority(2.0).opacity(1.5)
    check(place.style_value.margin.left == 6.0 && place.style_value.margin.top == 4.0, 'm and mx')
    check(place.style_value.absolute && place.style_value.inset.top == 1.0 && place.style_value.inset.left == 2.0, 'absolute and insets')
    check(place.style_value.col_span == 1 && place.style_value.layout_priority == 2.0 && place.style_value.opacity == 1.0, 'col_span at least 1, priority, opacity clamped')
    var off = ui.column().disabled(true).disabled(false)
    check(off.is_disabled, 'a disabled container stays disabled')
    var when = ui.column().when(true, fn(core.ui_core_container_t c):core.ui_core_container_t { return c.p(7.0) })
    check(when.style_value.padding.left == 7.0, 'container when')
    var some = ui.column().when_some(false, 3.0 as f32, fn(core.ui_core_container_t c, f32 v):core.ui_core_container_t { return c.p(v) })
    check(some.style_value.padding.left == 0.0, 'container when_some without a value')
    var flat = ui.column().col_weights(weights(1.0, 2.0, 0.0, 2))
    check(flat.col_weights_len == 0, 'weights only on a grid')
}

fn main() {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    g_fonts = tk.font_system_of(&latin[0] as anyptr, 352)
    check(g_fonts.ok, 'the measure face opens')
    page_test()
    more_test()
    weighted_test()
    settings_test()
    tips_test()
    leak_test()
    container_test()
    println('ui_element tests:', g_pass, 'passed,', g_fail, 'failed')
}
