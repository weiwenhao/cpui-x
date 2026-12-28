// Port of cpui's color picker tests: the unit tests of ui/color_picker.rs and
// tests/integration/color_picker.rs.
import allocator as ac
import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

// ---------------------------------------------------------------------------
// The harness, as in widgets/calendar_test.x
// ---------------------------------------------------------------------------

f64 g_now = 1.0

fn frame(ptr<core.app_runner_t> runner) {
    runner.run_frame(g_now)
}

fn harness(core.app_runner_app_t app, f32 w, f32 h):core.app_runner_t {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(app, w, h, theme)
    runner.start()
    frame(&runner)
    return runner
}

fn find(ptr<core.app_runner_t> runner, int role, string label):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && tree.nodes[i].has_label && tree.nodes[i].label == label { return tree.nodes[i] }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn only(ptr<core.app_runner_t> runner, int role):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { return tree.nodes[i] }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn count_role(ptr<core.app_runner_t> runner, int role):int {
    var tree = runner.ui.accessibility()
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn focused_is(ptr<core.app_runner_t> runner, core.access_tree_node_t node):bool {
    return node.id != 0 && runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == node.id
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn click_center(ptr<core.app_runner_t> runner, core.access_tree_node_t n) {
    click_at(runner, n.bounds.x + n.bounds.w / 2.0, n.bounds.y + n.bounds.h / 2.0)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
}

fn type_text(ptr<core.app_runner_t> runner, string text) {
    runner.push_text_input(text)
    frame(runner)
}

fn rgb(r.color_t c):u32 {
    var red = libc_round(c.r * 255.0)
    var green = libc_round(c.g * 255.0)
    var blue = libc_round(c.b * 255.0)
    return (red << 16) | (green << 8) | blue
}

fn libc_round(f32 v):u32 {
    return (v + 0.5) as u32
}

// ---------------------------------------------------------------------------
// Unit tests (ui/color_picker.rs)
// ---------------------------------------------------------------------------

fn colors_survive_the_trip_through_hue_saturation_and_brightness() {
    [u32; 7] colors = [0x000000, 0xffffff, 0x2563eb, 0xdc2626, 0x16a34a, 0x808080, 0xf59e0b]
    var i = 0
    for i < 7 {
        var hsv = core.ui_color_picker_hsv_of(r.color_hex(colors[i]))
        check(core.ui_color_picker_key(hsv.color()) == colors[i], 'round trip')
        i += 1
    }
}

fn hex_codes_are_read_in_three_six_and_eight_digits() {
    var a = core.ui_color_picker_parse('#fff')
    check(a.ok && core.ui_color_picker_key(a.color) == 0xffffff && !a.has_opacity, '#fff')
    var b = core.ui_color_picker_parse('2563EB')
    check(b.ok && core.ui_color_picker_key(b.color) == 0x2563eb && !b.has_opacity, '2563EB')
    var c = core.ui_color_picker_parse('#00000080')
    var off = c.opacity - 0.5
    if off < 0.0 { off = -off }
    check(c.ok && core.ui_color_picker_key(c.color) == 0 && c.has_opacity && off < 0.01, '#00000080')
    check(!core.ui_color_picker_parse('#12').ok, '#12')
    check(!core.ui_color_picker_parse('#zzzzzz').ok, '#zzzzzz')
}

// ---------------------------------------------------------------------------
// Ui::color_picker (tests/integration/color_picker.rs)
// ---------------------------------------------------------------------------

pub type page_t = struct {
    r.color_t color
    int changes
    vec<r.color_t> presets
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    ui.open(core.style_column().p(20.0), core.ui_core_content_box())
    if ui.color_picker(&s.color).presets(s.presets).changed() { s.changes += 1 }
    ui.tree.close()
}

fn new_page():page_t {
    var presets = vec<r.color_t>.alloc(&ac.heap, r.color_t{}, 0)
    presets.push(r.color_hex(0xdc2626))
    presets.push(r.color_hex(0x16a34a))
    return page_t{color: r.color_hex(0x2563eb), presets: presets}
}

fn open(ptr<page_t> s):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = harness(app, 400.0, 400.0)
    var combo = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(combo.has_value && combo.value == '#2563EB', 'the button shows the hex code')
    click_center(&runner, combo)
    frame(&runner)
    return runner
}

fn opening_changes_nothing() {
    var s = new_page()
    var runner = open(&s)
    frame(&runner)
    var want = r.color_hex(0x2563eb)
    check(s.color.r == want.r && s.color.g == want.g && s.color.b == want.b && s.color.a == want.a, 'exactly the color it was given')
    check(s.changes == 0, 'no change')
}

fn a_hex_code_typed_into_the_field_sets_the_color() {
    var s = new_page()
    var runner = open(&s)
    click_center(&runner, only(&runner, core.ACCESS_ROLE_TEXT_INPUT))
    key(&runner, core.KEY_SELECT_ALL)
    type_text(&runner, '#ff8800')
    frame(&runner)
    check(rgb(s.color) == 0xff8800, 'typed color')
    var combo = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(combo.has_value && combo.value == '#FF8800', 'the button shows it')
    check(s.changes > 0, 'a change')
}

fn a_press_in_the_area_sets_saturation_and_brightness() {
    var s = new_page()
    var runner = open(&s)
    var button = only(&runner, core.ACCESS_ROLE_COMBO_BOX).bounds
    // The panel is 4 under the button; its border and padding are 13. The area's top left corner
    // is white, but for the knob there.
    click_at(&runner, button.x + 13.0 + 2.0, button.y + button.h + 4.0 + 13.0 + 2.0)
    frame(&runner)
    var c = s.color
    check(c.r > 0.95 && c.g > 0.95 && c.b > 0.95, 'the corner is white')
}

fn escape_closes_the_panel() {
    var s = new_page()
    var runner = open(&s)
    check(count_role(&runner, core.ACCESS_ROLE_TEXT_INPUT) > 0, 'the field shows')
    key(&runner, core.KEY_ESCAPE)
    frame(&runner)
    check(count_role(&runner, core.ACCESS_ROLE_TEXT_INPUT) == 0, 'Escape closes it')
    check(s.changes == 0, 'no change')
}

fn hue(ptr<core.app_runner_t> runner):f64 {
    return find(runner, core.ACCESS_ROLE_SLIDER, 'Hue').numeric_value
}

fn the_area_and_the_hue_bar_are_sliders_moved_by_arrows() {
    var s = new_page()
    var runner = open(&s)
    key(&runner, core.KEY_TAB)
    var area = 'Saturation and brightness'
    check(focused_is(&runner, find(&runner, core.ACCESS_ROLE_SLIDER, area)), 'Tab reaches the area')
    // #2563EB: saturation 84%, brightness 92%.
    check(find(&runner, core.ACCESS_ROLE_SLIDER, area).value == '84%, 92%', '84%, 92%')
    key(&runner, core.KEY_RIGHT)
    key(&runner, core.KEY_UP)
    check(find(&runner, core.ACCESS_ROLE_SLIDER, area).value == '85%, 93%', '85%, 93%')
    check(s.changes > 0, 'a change')
    runner.push_modifiers(true, false)
    key(&runner, core.KEY_LEFT)
    runner.push_modifiers(false, false)
    check(find(&runner, core.ACCESS_ROLE_SLIDER, area).value == '75%, 93%', 'Shift steps by ten')

    key(&runner, core.KEY_TAB)
    check(focused_is(&runner, find(&runner, core.ACCESS_ROLE_SLIDER, 'Hue')), 'Tab reaches the hue')
    var start = hue(&runner)
    key(&runner, core.KEY_RIGHT)
    var off = hue(&runner) - start - 1.0
    if off < 0.0 { off = -off }
    check(off < 0.01, 'one degree')
    key(&runner, core.KEY_HOME)
    check(hue(&runner) == 0.0, 'Home')
    // Hue 0 is red.
    var c = s.color
    check(c.r > c.g && c.g == c.b, 'hue 0 is red')
    key(&runner, core.KEY_END)
    check(hue(&runner) == 360.0, 'End')
    check(find(&runner, core.ACCESS_ROLE_SLIDER, 'Hue').numeric_max == 360.0, 'max 360')
}

fn a_preset_is_a_button_chosen_with_the_keyboard() {
    var s = new_page()
    var runner = open(&s)
    // The area, the hue bar, the hex field, then the presets.
    var i = 0
    for i < 4 {
        key(&runner, core.KEY_TAB)
        i += 1
    }
    check(focused_is(&runner, find(&runner, core.ACCESS_ROLE_BUTTON, '#DC2626')), 'the first preset')
    key(&runner, core.KEY_TAB)
    check(focused_is(&runner, find(&runner, core.ACCESS_ROLE_BUTTON, '#16A34A')), 'the second preset')
    key(&runner, core.KEY_SPACE)
    frame(&runner)
    check(rgb(s.color) == 0x16a34a, 'the preset is chosen')
    var combo = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(combo.has_value && combo.value == '#16A34A', 'the button shows it')
}

pub type translucent_t = struct {
    r.color_t color
}

fn translucent_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<translucent_t>
    ui.open(core.style_column().p(20.0), core.ui_core_content_box())
    ui.color_picker(&s.color).alpha().show()
    ui.tree.close()
}

fn opacity(ptr<core.app_runner_t> runner):f64 {
    return find(runner, core.ACCESS_ROLE_SLIDER, 'Opacity').numeric_value
}

fn the_opacity_bar_steps_by_a_percent() {
    var s = translucent_t{color: r.color_hex(0x2563eb).alpha(0.5)}
    var app = core.app_runner_app_new(&s as anyptr, translucent_ui as core.app_runner_ui_fn_t)
    var runner = harness(app, 400.0, 400.0)
    click_center(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX))
    frame(&runner)
    var i = 0
    for i < 3 {
        key(&runner, core.KEY_TAB)
        i += 1
    }
    check(find(&runner, core.ACCESS_ROLE_SLIDER, 'Opacity').has_numeric && opacity(&runner) == 50.0, 'opacity 50')
    key(&runner, core.KEY_LEFT)
    var off = s.color.a - 0.49
    if off < 0.0 { off = -off }
    check(off < 0.0001, 'a percent less')
    key(&runner, core.KEY_HOME)
    check(s.color.a == 0.0 && opacity(&runner) == 0.0, 'Home clears it')
}

// The asm strip draws and hashes what Painter::rect does for each step of the gradient.
fn the_asm_strip_matches_painter_rect() {
    var s = new_page()
    var runner = open(&s)
    var ui = &runner.ui
    var strip = core.ui_color_picker_strip_t{x: 3.0, y: 0.5, step_x: 1.0, step_y: 0.0, w: 1.5, h: 10.0, last: 223.0, from: r.color_hex(0x3366cc).alpha(0.0)}
    var to = r.color_hex(0x3366cc)
    strip.delta = r.color_t{r: to.r - strip.from.r, g: to.g - strip.from.g, b: to.b - strip.from.b, a: to.a - strip.from.a}
    var a = core.painter_t{ui: ui, hasher: r.fx_hasher_new()}
    var start = ui.draw_cmds.len()
    core.ui_color_picker_paint_strip(&a, 224, strip)
    var b = core.painter_t{ui: ui, hasher: r.fx_hasher_new()}
    var mid = ui.draw_cmds.len()
    var i = 0
    for i < 224 {
        var t = (i as f32) / strip.last
        b.rect(r.rect_new(strip.x + (i as f32) * strip.step_x, strip.y + (i as f32) * strip.step_y, strip.w, strip.h), strip.from.mix(to, t))
        i += 1
    }
    check(mid - start == 224 && ui.draw_cmds.len() - mid == 224, 'strip draws one command a step')
    var same = true
    i = 0
    for i < 224 {
        var x = ui.draw_cmds[start + i]
        var y = ui.draw_cmds[mid + i]
        if x.kind != y.kind || x.rect.x != y.rect.x || x.rect.y != y.rect.y || x.rect.w != y.rect.w || x.rect.h != y.rect.h || x.color.r != y.color.r || x.color.g != y.color.g || x.color.b != y.color.b || x.color.a != y.color.a { same = false }
        i += 1
    }
    check(same, 'strip commands match Painter::rect')
    check(a.hasher.hash == b.hasher.hash, 'strip hash matches Painter::rect')
}

fn main() {
    colors_survive_the_trip_through_hue_saturation_and_brightness()
    hex_codes_are_read_in_three_six_and_eight_digits()
    opening_changes_nothing()
    a_hex_code_typed_into_the_field_sets_the_color()
    a_press_in_the_area_sets_saturation_and_brightness()
    escape_closes_the_panel()
    the_area_and_the_hue_bar_are_sliders_moved_by_arrows()
    a_preset_is_a_button_chosen_with_the_keyboard()
    the_opacity_bar_steps_by_a_percent()
    the_asm_strip_matches_painter_rect()
    println(g_pass, 'passed,', g_fail, 'failed')
}
