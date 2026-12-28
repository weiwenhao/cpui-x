// Ui::slider, Ui::range_slider and Ui::progress (cpui ui/slider.rs): the slider parts of
// tests/integration/values.rs, access.rs and focus.rs, and the build of each widget.
import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }

// ---------------------------------------------------------------------------
// Harness: an app in a window of the given size, driven by pointer and key events
// ---------------------------------------------------------------------------

f64 g_now = 1.0
core.frame_output_t g_out = core.frame_output_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    g_out = runner.run_frame(g_now)
}

fn sized(anyptr state, core.app_runner_ui_fn_t ui, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    frame(&runner)
    frame(&runner)
    return runner
}

fn find(ptr<core.app_runner_t> runner, int role, string label):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && (label.len() == 0 || (tree.nodes[i].has_label && tree.nodes[i].label == label)) {
            return tree.nodes[i]
        }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn count(ptr<core.app_runner_t> runner, int role):int {
    var tree = runner.ui.accessibility()
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn center(core.access_tree_node_t node):(f32, f32) {
    return (node.bounds.x + node.bounds.w / 2.0, node.bounds.y + node.bounds.h / 2.0)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    frame(runner)
}

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

// ---------------------------------------------------------------------------
// tests/integration/values.rs: a slider in a 300 wide column, in a 320 × 100 window
// ---------------------------------------------------------------------------

type numbers_t = struct {
    f64 value
    f64 start
    f64 end
    bool is_integer
    f64 step
    int changes
}

fn numbers_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var n = state as ptr<numbers_t>
    ui.container_begin(ui.column().p(10.0 as f32).w_px(300.0 as f32))
    var s = ui.slider_mut(&n.value, n.start, n.end, n.is_integer)
    if n.step > 0.0 { s = s.step(n.step) }
    if s.changed() { n.changes += 1 }
    ui.container_end()
}

fn numbers(ptr<numbers_t> n):core.app_runner_t {
    return sized(n as anyptr, numbers_ui as core.app_runner_ui_fn_t, 320.0 as f32, 100.0 as f32)
}

fn a_reversed_range_is_used_in_order_instead_of_panicking() {
    var n = numbers_t{value: 0.5, start: 1.0, end: 0.0}
    var h = numbers(&n)
    var c = center(find(&h, core.ACCESS_ROLE_SLIDER, ''))
    click_at(&h, c[0], c[1])
    key(&h, core.KEY_END)
    check(n.value == 1.0, 'reversed range: End goes to the top')
}

fn nan_bounds_do_not_panic() {
    var n = numbers_t{value: 0.5, start: 0.0 / 0.0, end: 1.0}
    var h = numbers(&n)
    var c = center(find(&h, core.ACCESS_ROLE_SLIDER, ''))
    click_at(&h, c[0], c[1])
    key(&h, core.KEY_UP)
    check(n.value == n.value && n.value == 1.0, 'nan bound takes the other end')
}

fn the_pointer_reaches_both_slider_endpoints() {
    var n = numbers_t{value: 0.0, start: 0.0, end: 10.0, is_integer: true, step: 3.0}
    var h = numbers(&n)
    var b = find(&h, core.ACCESS_ROLE_SLIDER, '').bounds
    var y = b.y + b.h / 2.0
    click_at(&h, b.x + b.w - 1.0, y)
    check(n.value == 10.0, 'the right edge reaches the end between steps')
    click_at(&h, b.x + 1.0, y)
    check(n.value == 0.0, 'the left edge reaches the start')
}

fn snaps(f64 lo, f64 hi, f64 step, f64 last_step, bool is_integer, string name) {
    var n = numbers_t{value: lo, start: lo, end: hi, is_integer: is_integer, step: step}
    var h = numbers(&n)
    var b = find(&h, core.ACCESS_ROLE_SLIDER, '').bounds
    var y = b.y + b.h / 2.0
    click_at(&h, b.x + 8.0 + (0.94 as f32) * (b.w - 16.0), y)
    check(n.value == last_step, name)
    click_at(&h, b.x + 8.0 + (0.97 as f32) * (b.w - 16.0), y)
    check(n.value == hi, name)
}

fn a_stepped_slider_snaps_to_the_nearer_endpoint_before_the_edge() {
    snaps(0.0, 10.0, 3.0, 9.0, true, 'integer steps snap to the nearer endpoint')
    snaps(0.0, 1.0, 0.3, 0.3 * 3.0, false, 'float steps snap to the nearer endpoint')
}

fn holding_a_float_slider_still_reports_no_change() {
    var n = numbers_t{value: 0.0, start: 0.0, end: 1.0}
    var h = numbers(&n)
    var b = find(&h, core.ACCESS_ROLE_SLIDER, '').bounds
    press_at(&h, b.x + b.w * 0.3, b.y + b.h / 2.0)
    check(n.changes == 1, 'a press is a change')
    var i = 0
    for i < 5 {
        frame(&h)
        i += 1
    }
    check(n.changes == 1, 'holding still is not a change')
}

// A slider in a 48 high row, in a 260 × 80 window.
type tall_t = struct {
    f64 value
    f32 height
    bool has_height
    bool disabled
    int row_clicks
}

fn tall_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var t = state as ptr<tall_t>
    ui.container_begin(ui.row().w_fill().h_px(48.0 as f32).respond())
    var s = ui.slider_mut(&t.value, 0.0, 100.0, true).w(core.sizing_fixed(216.0 as f32))
    if t.has_height { s = s.min_h(t.height) }
    s.disabled(t.disabled).show()
    var row = ui.container_end()
    if row.clicked { t.row_clicks += 1 }
}

fn a_taller_slider_extends_its_hit_area_without_changing_its_ink() {
    var t = tall_t{value: 20.0}
    var h = sized(&t as anyptr, tall_ui as core.app_runner_ui_fn_t, 260.0 as f32, 80.0 as f32)
    var default = find(&h, core.ACCESS_ROLE_SLIDER, '').bounds
    check(default.h == 16.0, 'a slider is as high as its thumb')
    click_at(&h, 108.0, 6.0)
    check(t.value == 20.0 && t.row_clicks == 1, 'a press above it goes to the row')
    move_to(&h, 240.0, 60.0)
    t.has_height = true
    t.height = 8.0
    frame(&h)
    check(find(&h, core.ACCESS_ROLE_SLIDER, '').bounds.h == 16.0, 'no lower than the thumb')
    t.height = 1.0 / 0.0
    frame(&h)
    check(find(&h, core.ACCESS_ROLE_SLIDER, '').bounds.h == 16.0, 'an infinite height is the default')
    t.height = 40.0
    frame(&h)
    var taller = find(&h, core.ACCESS_ROLE_SLIDER, '').bounds
    check(taller.h == 40.0, 'min_h grows it')
    check(near(taller.y + taller.h / 2.0, default.y + default.h / 2.0) && near(taller.x, default.x), 'it stays centered')
    // Still inside the row, but outside the expanded slider.
    click_at(&h, 108.0, 2.0)
    check(t.value == 20.0 && t.row_clicks == 2, 'outside the taller slider the row takes the press')
    t.disabled = true
    frame(&h)
    check(find(&h, core.ACCESS_ROLE_SLIDER, '').disabled, 'disabled is said')
    click_at(&h, 108.0, 6.0)
    check(t.value == 20.0 && t.row_clicks == 3, 'a disabled slider lets the press through to the row')
    t.disabled = false
    frame(&h)
    // The extra band starts the same drag, which stays captured outside the slider.
    press_at(&h, 108.0, 6.0)
    check(t.value == 50.0, 'the extra band sets the value')
    move_to(&h, 168.0, 60.0)
    release_at(&h, 168.0, 60.0)
    check(t.value == 80.0 && t.row_clicks == 3, 'the drag stays with the slider')
}

// ---------------------------------------------------------------------------
// tests/integration/access.rs and focus.rs: what a slider tells, and its keys
// ---------------------------------------------------------------------------

fn a_slider_tells_its_value_and_range() {
    var n = numbers_t{value: 4.0, start: 0.0, end: 10.0, step: 1.0}
    var h = numbers(&n)
    var s = find(&h, core.ACCESS_ROLE_SLIDER, '')
    check(s.numeric_value == 4.0 && s.numeric_min == 0.0 && s.numeric_max == 10.0, 'slider numeric value and range')
    // Tab in, then arrows by the step and End to the top.
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_RIGHT)
    key(&h, core.KEY_RIGHT)
    key(&h, core.KEY_RIGHT)
    check(n.value == 7.0 && n.changes == 3, 'arrows move by the step')
    key(&h, core.KEY_END)
    check(n.value == 10.0, 'End goes to the top')
    key(&h, core.KEY_HOME)
    check(n.value == 0.0, 'Home goes to the start')
    // Without a step a float moves by 1% of the range.
    var f = numbers_t{value: 0.5, start: 0.0, end: 2.0}
    var hf = numbers(&f)
    key(&hf, core.KEY_TAB)
    key(&hf, core.KEY_UP)
    check(f.value == 0.52, 'a float without a step moves by 1%')
}

// ---------------------------------------------------------------------------
// RangeSlider
// ---------------------------------------------------------------------------

type ranged_t = struct {
    f64 low
    f64 high
    f64 step
    bool disabled
    int changes
    int lost
    int released
    int after
}

fn ranged_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<ranged_t>
    ui.container_begin(ui.column().p(20.0 as f32).gap(10.0 as f32))
    var rs = ui.range_slider(&s.low, &s.high, 0.0, 10.0, false).w(core.sizing_fixed(216.0 as f32)).aria_label('音量').disabled(s.disabled)
    if s.step > 0.0 { rs = rs.step(s.step) }
    var resp = rs.response()
    if resp.changed { s.changes += 1 }
    if resp.lost_focus { s.lost += 1 }
    if resp.released { s.released += 1 }
    if ui.button('After').response().clicked { s.after += 1 }
    ui.container_end()
}

fn ranged(ptr<ranged_t> s):core.app_runner_t {
    return sized(s as anyptr, ranged_ui as core.app_runner_ui_fn_t, 400.0 as f32, 300.0 as f32)
}

// The x of a thumb at `value` of 0..=10 on the slider `b`.
fn thumb_at(r.rect_t b, f64 value):f32 {
    return b.x + 8.0 + ((value / 10.0) as f32) * (b.w - 16.0)
}

fn a_range_slider_tells_both_ends_as_one() {
    var s = ranged_t{low: 2.0, high: 8.0, step: 1.0}
    var h = ranged(&s)
    check(count(&h, core.ACCESS_ROLE_SLIDER) == 2, 'two sliders')
    var low = find(&h, core.ACCESS_ROLE_SLIDER, 'Minimum')
    var high = find(&h, core.ACCESS_ROLE_SLIDER, 'Maximum')
    check(low.numeric_value == 2.0 && low.numeric_min == 0.0 && low.numeric_max == 8.0, 'the low thumb runs up to the high one')
    check(high.numeric_value == 8.0 && high.numeric_min == 2.0 && high.numeric_max == 10.0, 'the high thumb runs down to the low one')
    var group = find(&h, core.ACCESS_ROLE_GROUP, '音量')
    check(group.id != 0 && group.bounds.w == 216.0 && group.bounds.h == 16.0, 'the name goes to the group around them')
    check(s.changes == 0, 'nothing changes by itself')
}

fn each_thumb_takes_the_keys_and_stops_at_the_other() {
    var s = ranged_t{low: 2.0, high: 8.0, step: 1.0}
    var h = ranged(&s)
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_RIGHT)
    check(s.low == 3.0 && s.high == 8.0, 'the low thumb steps')
    // From one thumb to the other is not leaving.
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_LEFT)
    check(s.low == 3.0 && s.high == 7.0 && s.lost == 0, 'the high thumb steps; moving between thumbs keeps focus')
    key(&h, core.KEY_HOME)
    check(s.high == 3.0, 'Home stops the high thumb at the low one')
    key(&h, core.KEY_TAB)
    check(s.lost == 1, 'leaving the second thumb leaves the slider')
    key(&h, core.KEY_SPACE)
    check(s.after == 1, 'the button after it has the keyboard')
}

fn a_press_grabs_the_nearer_thumb() {
    var s = ranged_t{low: 2.0, high: 8.0, step: 1.0}
    var h = ranged(&s)
    var b = find(&h, core.ACCESS_ROLE_GROUP, '音量').bounds
    var y = b.y + b.h / 2.0
    // Near the high thumb: it follows the pointer, and stops at the low one while held.
    press_at(&h, thumb_at(b, 9.0), y)
    check(s.low == 2.0 && s.high == 9.0, 'the high thumb is grabbed')
    move_to(&h, b.x, y)
    check(s.low == 2.0 && s.high == 2.0, 'held past the low thumb it stops there')
    check(s.released == 0, 'still held')
    // Dragged and let go far from the slider.
    move_to(&h, 390.0, 290.0)
    release_at(&h, 390.0, 290.0)
    check(s.high == 10.0 && s.released == 1, 'let go far away is a release')
    // Near the low thumb.
    s.high = 8.0
    frame(&h)
    click_at(&h, thumb_at(b, 1.0), y)
    check(s.low == 1.0 && s.high == 8.0, 'the low thumb is grabbed')
    // Coinciding thumbs: the pointer's side chooses.
    s.low = 5.0
    s.high = 5.0
    frame(&h)
    click_at(&h, thumb_at(b, 6.0), y)
    check(s.low == 5.0 && s.high == 6.0, 'right of coinciding thumbs grabs the high one')
    s.high = 5.0
    frame(&h)
    click_at(&h, thumb_at(b, 4.0), y)
    check(s.low == 4.0 && s.high == 5.0, 'left of coinciding thumbs grabs the low one')
}

fn reversed_values_are_kept_until_changed() {
    var s = ranged_t{low: 8.0, high: 2.0}
    var h = ranged(&s)
    check(s.low == 8.0 && s.high == 2.0 && s.changes == 0, 'reversed values are read in order, not written')
    check(find(&h, core.ACCESS_ROLE_SLIDER, 'Minimum').numeric_value == 2.0, 'shown in order')
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_RIGHT)
    // Without a step, 1% of the thumb's own range: 0 up to the high thumb.
    check(s.low == 2.0 + 8.0 / 100.0 && s.high == 8.0, 'a change writes them in order')
}

fn a_disabled_range_slider_takes_nothing() {
    var s = ranged_t{low: 2.0, high: 8.0, disabled: true}
    var h = ranged(&s)
    var b = find(&h, core.ACCESS_ROLE_GROUP, '音量').bounds
    check(find(&h, core.ACCESS_ROLE_SLIDER, 'Minimum').disabled && find(&h, core.ACCESS_ROLE_SLIDER, 'Maximum').disabled && find(&h, core.ACCESS_ROLE_GROUP, '音量').disabled, 'disabled is said of each part')
    click_at(&h, thumb_at(b, 9.0), b.y + b.h / 2.0)
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_RIGHT)
    check(s.low == 2.0 && s.high == 8.0 && s.changes == 0, 'no press or key changes it')
}

// ---------------------------------------------------------------------------
// Progress
// ---------------------------------------------------------------------------

type progress_t = struct {
    bool known
    f64 fraction
}

fn progress_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var p = state as ptr<progress_t>
    ui.container_begin(ui.column().p(20.0 as f32))
    if p.known {
        ui.progress(p.fraction).w(core.sizing_fixed(120.0 as f32)).aria_label('进度').show()
    } else {
        ui.progress_unknown().w(core.sizing_fixed(120.0 as f32)).aria_label('进度').show()
    }
    ui.container_end()
}

fn a_progress_bar_tells_its_fraction_and_sweeps_while_unknown() {
    var p = progress_t{known: true, fraction: 0.25}
    var h = sized(&p as anyptr, progress_ui as core.app_runner_ui_fn_t, 400.0 as f32, 300.0 as f32)
    var bar = find(&h, core.ACCESS_ROLE_PROGRESS_INDICATOR, '进度')
    check(bar.numeric_value == 0.25 && bar.numeric_min == 0.0 && bar.numeric_max == 1.0, 'progress fraction')
    check(bar.bounds.w == 120.0 && bar.bounds.h == 6.0, 'progress bar size')
    frame(&h)
    check(!g_out.repaint, 'a known fraction settles')
    p.fraction = 2.0
    frame(&h)
    check(find(&h, core.ACCESS_ROLE_PROGRESS_INDICATOR, '进度').numeric_value == 1.0, 'clamped to 1')
    p.known = false
    frame(&h)
    var unknown = find(&h, core.ACCESS_ROLE_PROGRESS_INDICATOR, '进度')
    check(unknown.id == bar.id && !unknown.has_numeric, 'unknown has no value')
    frame(&h)
    check(g_out.repaint, 'unknown redraws continuously')
}

// ---------------------------------------------------------------------------
// The build: one canvas per slider, painted as slider.rs paints it
// ---------------------------------------------------------------------------

fn the_build_paints_track_fill_and_thumb() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var id = ui.peek_id(core.UI_KIND_CANVAS)
    ui.set_rect(id, r.rect_new(0.0, 0.0, 116.0, 16.0))
    ui.begin_frame(1.0)
    ui.begin_build(320.0 as f32, 120.0 as f32)
    var value = 5.0
    var res = ui.slider_mut(&value, 0.0, 10.0, true).w(core.sizing_fixed(116.0 as f32)).response()
    check(res.id == id && !res.changed, 'the response is the canvas')
    check(ui.tree.nodes.len() == 2 && ui.elements[1].kind == core.UI_CORE_CONTENT_DRAWING, 'one canvas node')
    check(ui.widgets.len() == 1 && ui.focusables.len() == 1, 'one widget, one tab stop')
    var cmds = ui.draw_cmds
    // Track, fill to the thumb, thumb, its core.
    check(cmds.len() == 4, 'four shapes')
    check(near(cmds[0].rect.w, 116.0) && near(cmds[0].rect.y, 5.0) && near(cmds[0].rect.h, 6.0), 'the track across the middle')
    check(near(cmds[1].rect.w, 58.0) && cmds[1].color.r == theme.accent.r && cmds[1].color.g == theme.accent.g, 'the fill up to the thumb center')
    check(near(cmds[2].rect.x, 50.0) && near(cmds[2].rect.w, 16.0), 'the thumb')
    check(near(cmds[3].rect.x, 53.0) && near(cmds[3].rect.w, 10.0) && cmds[3].color.r == theme.surface.r, 'its core inset by 3')
    var a = ui.ctx.access[ui.ctx.access.len() - 1]
    check(a.role == core.ACCESS_ROLE_SLIDER && a.id == id && a.has_numeric_step && a.numeric_step == 1.0, 'an integer slider steps by 1')
    check(ui.end_build(), 'slider build')
    ui.end_frame()
    ui.deinit()

    // Disabled: painted in border_strong, and passive.
    var ui2 = core.ui_core_new(theme)
    ui2.begin_frame(1.0)
    ui2.begin_build(320.0 as f32, 120.0 as f32)
    ui2.slider(5.0, 0.0, 10.0, true).disabled(true).show()
    check(ui2.widgets.len() == 1 && ui2.passive.len() == 1 && ui2.focusables.len() == 0, 'a disabled slider is passive and no tab stop')
    check(ui2.draw_cmds[1].color.r == theme.border_strong.r && ui2.draw_cmds[1].color.g == theme.border_strong.g, 'disabled fill')
    check(ui2.ctx.access[ui2.ctx.access.len() - 1].disabled, 'disabled is said')
    check(ui2.end_build(), 'disabled slider build')
    ui2.end_frame()
    ui2.deinit()

    // RangeSlider: a column around one canvas with two tab stops; thumbs, then the group.
    var ui3 = core.ui_core_new(theme)
    ui3.begin_frame(1.0)
    ui3.begin_build(320.0 as f32, 120.0 as f32)
    var rid = ui3.peek_id(core.UI_KIND_CANVAS)
    var lo = 2.0
    var hi = 8.0
    var rr = ui3.range_slider(&lo, &hi, 0.0, 10.0, true).response()
    check(rr.id == rid && ui3.tree.nodes.len() == 3 && ui3.widgets.len() == 1 && ui3.focusables.len() == 2, 'range slider: around, canvas, two tab stops')
    check(ui3.focusables[1].id == core.ui_core_with_str(rid, 'high'), 'the high thumb has its own id')
    var n = ui3.ctx.access.len()
    check(ui3.ctx.access[n - 1].role == core.ACCESS_ROLE_GROUP && ui3.ctx.access[n - 1].id == core.ui_core_with_str(rid, 'whole') && ui3.ctx.access[n - 1].owner == rid, 'the group last, owned by the widget')
    check(ui3.ctx.access[n - 3].owner == core.ui_core_with_str(rid, 'whole') && ui3.ctx.access[n - 2].owner == core.ui_core_with_str(rid, 'whole'), 'each thumb is of the whole')
    // Track, range, high thumb and core, low thumb and core (the low one is grabbed).
    check(ui3.draw_cmds.len() == 6, 'range slider shapes')
    check(ui3.end_build(), 'range slider build')
    ui3.end_frame()
    ui3.deinit()

    // Progress: a decoration.
    var ui4 = core.ui_core_new(theme)
    ui4.begin_frame(1.0)
    ui4.begin_build(320.0 as f32, 120.0 as f32)
    ui4.progress(0.5).show()
    check(ui4.widgets.len() == 1 && ui4.ctx.decorations.len() == 1, 'progress is a decoration')
    check(ui4.end_build(), 'progress build')
    ui4.end_frame()
    ui4.deinit()
}

fn main() {
    a_reversed_range_is_used_in_order_instead_of_panicking()
    nan_bounds_do_not_panic()
    the_pointer_reaches_both_slider_endpoints()
    a_stepped_slider_snaps_to_the_nearer_endpoint_before_the_edge()
    holding_a_float_slider_still_reports_no_change()
    a_taller_slider_extends_its_hit_area_without_changing_its_ink()
    a_slider_tells_its_value_and_range()
    a_range_slider_tells_both_ends_as_one()
    each_thumb_takes_the_keys_and_stops_at_the_other()
    a_press_grabs_the_nearer_thumb()
    reversed_values_are_kept_until_changed()
    a_disabled_range_slider_takes_nothing()
    a_progress_bar_tells_its_fraction_and_sweeps_while_unknown()
    the_build_paints_track_fill_and_thumb()
    println(g_pass, 'passed,', g_fail, 'failed')
}
