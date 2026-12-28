import cpui.core as core
import cpui.render as r
import allocator as ac

// Ui::container, card, skeleton and overlay_for (crates/cpui/src/ui/container.rs), with the
// tests of crates/cpui/tests/integration/skeleton.rs.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }

fn access_of(ptr<core.app_runner_t> runner, u64 id):core.access_t {
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        if runner.ui.ctx.access[i].id == id { return runner.ui.ctx.access[i] }
        i -= 1
    }
    return core.access_t{}
}

// ---- skeleton.rs ----

type page_t = struct {
    int unused
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    ui.container(core.style_column().p(20.0).with_gap(8.0).w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.skeleton().show()
        ui.skeleton().w_px(40.0).h_px(40.0).rounded(3.4028235e38).show()
    })
}

fn frames(f32 motion):bool {
    var s = page_t{}
    var app = core.app_runner_app_new(&s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 300.0, 200.0)
    runner.ui.ctx.settings.theme.motion = motion
    runner.start()
    runner.run_frame(0.0)
    var out = runner.run_frame(0.0)
    return out.repaint
}

fn test_it_pulses_only_with_motion() {
    check(frames(0.12), 'asks for the next frame while it pulses')
    check(!frames(0.0), 'still without motion')
}

type lines_t = struct {
    u64 text
}

fn lines_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<lines_t>
    ui.container(core.style_column().w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.skeleton().show()
        s.text = ui.peek_id(core.UI_KIND_TEXT)
        ui.text('Loaded').show()
    })
}

// Until sized, a skeleton is as high as a line of body text.
fn test_it_is_one_line_of_text_high() {
    var s = lines_t{}
    var app = core.app_runner_app_new(&s as anyptr, lines_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 300.0, 200.0)
    runner.ui.ctx.settings.theme.motion = 0.0
    runner.start()
    runner.run_frame(0.0)
    var a = access_of(&runner, s.text)
    var rect = runner.ui.tree.nodes[a.node as int].rect
    check(a.role == core.ACCESS_ROLE_LABEL && rect.h > 0.0 && near(rect.y, rect.h), 'the text starts one of its own lines down')
}

// ---- card, container and overlay_for on a bare Ui ----

fn test_card_container_and_overlay() {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var ui = core.ui_core_new(theme)
    ui.begin_frame(1.0)
    ui.begin_build(360.0 as f32, 200.0 as f32)
    var card = ui.peek_id(core.UI_KIND_CONTAINER)
    ui.card().children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Card title').show()
        ui.text('Body text').show()
    })
    check(ui.tree.nodes.len() == 4, 'a card and its two texts')
    var cstyle = ui.tree.nodes[1].style
    check(cstyle.direction == core.DIRECTION_COLUMN && cstyle.width.kind == core.SIZING_GROW && near(cstyle.padding.left, theme.spacing * 2.0) && near(cstyle.gap, theme.spacing * 1.5), 'card column/fill/padding/gap')
    check(cstyle.has_background && col_near(cstyle.background, theme.surface) && cstyle.has_border && near(cstyle.border_width, 1.0) && near(cstyle.radius.top_left, theme.radius_lg), 'card surface/border/radius')
    check(cstyle.has_shadow && near(cstyle.shadow.blur, 12.0) && near(cstyle.shadow.offset, 2.0), 'card shadow 12/2')
    check(card == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32), 'a card is a container')

    ui.container(core.style_row().with_gap(3.0)).show()
    check(ui.tree.nodes.len() == 5 && ui.tree.nodes[4].style.direction == core.DIRECTION_ROW && near(ui.tree.nodes[4].style.gap, 3.0), 'a container of its style, placed empty')

    var help = ui.button_place(ui.button('Help'))
    var floats = ui.tree.floats.len()
    var overlay = ui.peek_id(core.UI_KIND_OVERLAY)
    var shown = ui.overlay_for(&help, core.place_below(help.last_rect)).p(8.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        ui.text('Use F1 for more help').show()
    })
    check(ui.tree.floats.len() == floats + 1, 'overlay_for opens a floating layer')
    check(shown.id == overlay, 'its response is the layer')
    var layer = ui.tree.floats[floats] as int
    check(near(ui.tree.nodes[layer].style.padding.left, 8.0), 'the layer takes the container style')

    // Ui::overlay: a column at `place`, as overlay_for without the anchor.
    var at = ui.peek_id(core.UI_KIND_OVERLAY)
    var hint = ui.overlay(core.place_at(16.0, 16.0)).p(8.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        ui.text('Fades in and out').show()
    })
    check(ui.tree.floats.len() == floats + 2 && hint.id == at, 'overlay opens a floating layer, its response the layer')
    var layer2 = ui.tree.floats[floats + 1] as int
    var lstyle = ui.tree.nodes[layer2].style
    check(lstyle.direction == core.DIRECTION_COLUMN && near(lstyle.padding.left, 8.0), 'a column with the container style')
    check(ui.tree.nodes[layer2].floating.kind == core.PLACE_AT && near(ui.tree.nodes[layer2].floating.x, 16.0), 'at its place')
    check(ui.end_build(), 'container build')
    ui.deinit()
}

fn main() {
    test_it_pulses_only_with_motion()
    test_it_is_one_line_of_text_high()
    test_card_container_and_overlay()
    println('ui_container tests:', g_pass, 'passed,', g_fail, 'failed')
}
