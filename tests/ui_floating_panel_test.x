import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of crates/cpui/tests/integration/floating_panel.rs.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    runner.run_frame(0.0)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.run_frame(0.0)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    runner.run_frame(0.0)
}

// Harness::drag_at: a press, the move and the release, a frame each.
fn drag_at(ptr<core.app_runner_t> runner, f32 x0, f32 y0, f32 x1, f32 y1) {
    press_at(runner, x0, y0)
    move_to(runner, x1, y1)
    release_at(runner, x1, y1)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

type page_t = struct {
    core.layout_point_t at
    core.layout_point_t size
    bool open
    bool has_viewport
    render.rect_t viewport
    u64 hide
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    if !s.open { return }
    var panel = ui.floating_panel(&s.at).title('Layers').closable()
    var response = panel.resizable(&s.size).children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has, render.rect_t view) {
        s.has_viewport = has
        s.viewport = view
        s.hide = ui.button_place(ui.button('Hide')).id
    })
    s.open = !response.closed
}

fn panel_id():u64 {
    return core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_OVERLAY, 0 as u32)
}

fn title_id():u64 {
    return core.ui_core_with_str(panel_id(), 'title')
}

fn close_id():u64 {
    return core.ui_core_with_kind_count(core.ui_core_with_str(title_id(), 'close'), core.UI_KIND_BUTTON, 0 as u32)
}

fn rect(ptr<core.app_runner_t> runner, u64 id):render.rect_t {
    return runner.ui.ctx.full_rect_of(id)[1]
}

fn center(ptr<core.app_runner_t> runner, u64 id):(f32, f32) {
    var r = rect(runner, id)
    return (r.x + r.w / 2.0, r.y + r.h / 2.0)
}

fn page(ptr<page_t> s, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    runner.run_frame(0.0)
    runner.run_frame(0.0)
    return runner
}

fn new_page(f32 x, f32 y):page_t {
    return page_t{at: core.layout_point_t{x: x, y: y}, size: core.layout_point_t{x: 200.0, y: 120.0}, open: true}
}

fn test_the_title_bar_moves_the_panel_inside_the_window() {
    var s = new_page(40.0, 30.0)
    var runner = page(&s, 600.0, 400.0)
    var bar = center(&runner, title_id())
    // The bar is taken where it is, so the panel moves by the pointer's distance.
    drag_at(&runner, bar[0], bar[1], bar[0] + 100.0, bar[1] + 50.0)
    check(s.at.x == 140.0 && s.at.y == 80.0, 'the panel moves by the pointer distance')
    var at = rect(&runner, panel_id())
    check(at.x == 140.0 && at.y == 80.0, 'the panel is laid out where it moved')
    var header = rect(&runner, title_id())
    var button = rect(&runner, s.hide)
    check(s.has_viewport && s.viewport.y >= header.bottom(), 'the viewport is below the title bar')
    var shared = s.viewport.intersect(button)
    check(shared.x == button.x && shared.y == button.y && shared.w == button.w && shared.h == button.h, 'the viewport holds the content')

    bar = center(&runner, title_id())
    drag_at(&runner, bar[0], bar[1], -500.0, 900.0)
    check(s.at.x == 4.0 && s.at.y == 400.0 - 4.0 - 120.0, 'it stays inside the window')

    var close = center(&runner, close_id())
    click_at(&runner, close[0], close[1])
    check(!s.open, 'the close button tells the app')
}

fn test_the_edges_resize_the_panel_down_to_its_minimum() {
    var s = new_page(40.0, 30.0)
    var runner = page(&s, 600.0, 400.0)
    // The bottom right corner: the size follows the pointer.
    drag_at(&runner, 238.0, 148.0, 338.0, 198.0)
    check(s.at.x == 40.0 && s.at.y == 30.0 && s.size.x == 300.0 && s.size.y == 170.0, 'the bottom right corner resizes')
    // The top left corner, taken far in: the opposite corner stays, at the minimum size.
    drag_at(&runner, 41.0, 31.0, 900.0, 900.0)
    check(s.size.x == 160.0 && s.size.y == 96.0, 'down to the minimum')
    check(s.at.x == 40.0 + 300.0 - 160.0 && s.at.y == 30.0 + 170.0 - 96.0, 'the opposite corner stays')
    // Shift with an arrow on the title bar resizes from the keyboard.
    var bar = center(&runner, title_id())
    click_at(&runner, bar[0], bar[1])
    runner.push_modifiers(true, false)
    runner.push_key_down(core.KEY_RIGHT)
    runner.run_frame(0.0)
    runner.push_key_up(core.KEY_RIGHT)
    check(s.size.x == 176.0, 'Shift with an arrow resizes')
    var a = runner.ui.ctx.access
    var dialog = false
    var title = false
    var i = 0
    for i < a.len() {
        if a[i].id == panel_id() && a[i].role == core.ACCESS_ROLE_DIALOG { dialog = true }
        if a[i].id == title_id() && a[i].role == core.ACCESS_ROLE_TITLE_BAR { title = true }
        i += 1
    }
    check(dialog && title, 'described as a dialog with a title bar')
}

// A panel against the right margin stays against it when the window narrows by a pixel.
fn test_a_panel_at_the_edge_stays_against_it_when_the_window_shrinks() {
    var s = new_page(396.0, 80.0)
    var runner = page(&s, 600.0, 400.0)
    check(rect(&runner, panel_id()).x == 396.0, 'against the right margin')
    runner.width = 599.0
    runner.run_frame(0.0)
    runner.run_frame(0.0)
    check(rect(&runner, panel_id()).x == 395.0, 'still against it in a narrower window')
    check(s.at.x == 396.0, 'the app value is unchanged')
}

fn main() {
    test_the_title_bar_moves_the_panel_inside_the_window()
    test_the_edges_resize_the_panel_down_to_its_minimum()
    test_a_panel_at_the_edge_stays_against_it_when_the_window_shrinks()
    println('ui_floating_panel tests:', g_pass, 'passed,', g_fail, 'failed')
}
