import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of the collapsible tests of crates/cpui/tests/integration/controls.rs and tree.rs, with
// the node structure, styles and keys checked on a bare Ui.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn opt(u64 id):core.ui_core_opt_id_t { return core.ui_core_opt_id_t{has: true, id: id} }

f64 g_now = 0.0

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    runner.run_frame(g_now)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    runner.run_frame(g_now)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

type page_t = struct {
    // Collapsible::open: the app keeps it.
    bool bound_set
    bool section
    bool open
    int body_built
    u64 below
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    ui.column().p(20.0).gap(10.0).w_px(360.0).children(fn(ptr<core.ui_core_t> ui) {
        var c = ui.collapsible('高级设置')
        if s.bound_set { c = c.open(&s.section) }
        s.open = c.children(fn(ptr<core.ui_core_t> ui) {
            s.body_built += 1
            ui.text('折叠的内容').show()
        })
        s.below = ui.button_place(ui.button('Below')).id
    })
}

fn header_id():u64 {
    var column = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32)
    return core.ui_core_with_kind_count(column, core.UI_KIND_COLLAPSE, 0 as u32)
}

fn rect(ptr<core.app_runner_t> runner, u64 id):render.rect_t {
    return runner.ui.ctx.full_rect_of(id)[1]
}

fn access_of(ptr<core.app_runner_t> runner, u64 id):core.access_t {
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        if runner.ui.ctx.access[i].id == id { return runner.ui.ctx.access[i] }
        i -= 1
    }
    return core.access_t{}
}

fn page(ptr<page_t> s, bool motion):core.app_runner_t {
    g_now = 0.0
    var app = core.app_runner_app_new(s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0, 300.0)
    if !motion { runner.ui.ctx.settings.theme.motion = 0.0 }
    runner.start()
    runner.run_frame(g_now)
    return runner
}

fn click_header(ptr<core.app_runner_t> runner) {
    var r = rect(runner, header_id())
    click_at(runner, r.x + r.w / 2.0, r.y + r.h / 2.0)
}

fn test_collapsing_builds_its_body_only_when_open() {
    var s = page_t{}
    var runner = page(&s, false)
    check(s.body_built == 0, 'the closed body is not built')
    var a = access_of(&runner, header_id())
    check(a.role == core.ACCESS_ROLE_BUTTON && a.has_expanded && !a.expanded, 'the title is a collapsed button')
    var name = runner.ui.text_slice(a.label)
    check(name == '高级设置', 'the title names the button')
    name.deinit()
    click_header(&runner)
    check(s.open && s.body_built > 0, 'a click opens and builds the body')
    a = access_of(&runner, header_id())
    check(a.has_expanded && a.expanded, 'the title is expanded')
}

// harness.advance(20 ms): a frame 20 ms on; the y of the button below.
fn step(ptr<core.app_runner_t> runner, ptr<page_t> s):f32 {
    g_now += 0.02
    runner.run_frame(g_now)
    return rect(runner, s.below).y
}

// Content is built until collapsing finishes.
fn test_collapsing_animates_its_height() {
    var s = page_t{}
    var runner = page(&s, true)
    var closed = step(&runner, &s)
    var hr = rect(&runner, header_id())
    var hx = hr.x + hr.w / 2.0
    var hy = hr.y + hr.h / 2.0
    // The press in one frame, the release in the next.
    runner.push_pointer_move(hx, hy)
    runner.push_pointer_down(hx, hy)
    step(&runner, &s)
    runner.push_pointer_up(hx, hy)
    var o0 = step(&runner, &s)
    var o1 = step(&runner, &s)
    var o2 = step(&runner, &s)
    check(closed < o0 && o0 < o1 && o1 < o2, 'widgets below move down frame by frame while opening')
    var open = o2
    var i = 0
    for i < 20 {
        open = step(&runner, &s)
        i += 1
    }
    check(o2 < open, 'it keeps opening')
    check(step(&runner, &s) == open, 'nothing moves after the transition ends')

    runner.push_pointer_move(hx, hy)
    runner.push_pointer_down(hx, hy)
    step(&runner, &s)
    runner.push_pointer_up(hx, hy)
    var closing = step(&runner, &s)
    check(closed < closing && closing < open, 'halfway closed')
    check(s.open, 'content stays while closing')
    var built = s.body_built
    var prev = closing
    var last_moved = 0.0 as f32
    var end = closing
    i = 0
    for i < 20 {
        end = step(&runner, &s)
        if prev - end > 0.0 { last_moved = prev - end }
        prev = end
        i += 1
    }
    // No jump at the last step: the gap collapses with the height.
    check(last_moved > 0.0 && last_moved < (open - closed) / 3.0, 'no jump at the last step')
    check(end == closed, 'back in place once closed')
    check(!s.open, 'closed at the end')
    step(&runner, &s)
    check(s.body_built > built, 'built while closing')
    var settled = s.body_built
    step(&runner, &s)
    check(s.body_built == settled, 'content is not built once closed')
}

fn test_the_app_keeps_and_changes_what_is_expanded() {
    var s = page_t{bound_set: true}
    var runner = page(&s, false)
    click_header(&runner)
    check(s.section, 'a click opens the section the app keeps')
    check(s.open, 'its content shows')
    s.section = false
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    check(!s.open, 'the app closes it')
}

// The node structure, styles and keys, on a bare Ui.
type bare_t = struct {
    bool shown
}

fn bare_frame(ptr<core.ui_core_t> ui, ptr<bare_t> b, f64 now) {
    ui.begin_frame(now)
    ui.begin_build(320.0 as f32, 160.0 as f32)
    b.shown = ui.collapsible('Advanced').children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Body text').show()
    })
}

fn bare_end(ptr<core.ui_core_t> ui) {
    check(ui.end_build(), 'collapsible build')
    ui.end_frame()
    ui.ctx.finish_output()
}

fn test_title_and_body_nodes() {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var ui = core.ui_core_new(theme)
    var b = bare_t{}
    var id = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_COLLAPSE, 0 as u32)
    bare_frame(&ui, &b, 1.0)
    check(!b.shown, 'collapsible starts closed')
    // root, title, arrow, text.
    check(ui.tree.nodes.len() == 4, 'a closed section is its title')
    var hstyle = ui.tree.nodes[1].style
    check(hstyle.direction == core.DIRECTION_ROW && near(hstyle.min_height, theme.row_height) && near(hstyle.gap, 6.0) && hstyle.padding.left == 8.0, 'the title is an item row with the arrow gap')
    check(ui.widgets.len() == 1 && ui.focusables.len() == 1 && ui.focusables[0].id == id, 'the title is the one widget and tab stop')
    bare_end(&ui)

    // Space on the focused title opens it.
    ui.ctx.request_focus(id, true)
    ui.ctx.input.keys.push(core.KEY_SPACE)
    bare_frame(&ui, &b, 1.016)
    check(b.shown, 'Space opens it')
    check(ui.tree.nodes.len() == 6, 'an open section adds its body and content')
    var bstyle = ui.tree.nodes[4].style
    check(bstyle.direction == core.DIRECTION_COLUMN && bstyle.width.kind == core.SIZING_GROW && near(bstyle.gap, theme.spacing) && bstyle.padding.left == 24.0, 'the body is under the title, past the arrow')
    check(ui.widgets.len() == 2 && ui.widgets[1].id == core.ui_core_with_str(id, 'body'), 'the body is a widget')
    bare_end(&ui)

    // The context keeps it open; Enter closes it.
    bare_frame(&ui, &b, 1.032)
    check(b.shown, 'the context keeps it open')
    bare_end(&ui)
    ui.ctx.request_focus(id, true)
    ui.ctx.input.keys.push(core.KEY_ENTER)
    bare_frame(&ui, &b, 1.048)
    check(!b.shown && ui.tree.nodes.len() == 4, 'Enter closes it')
    bare_end(&ui)

    // A disabled one takes no click and is dimmed.
    ui.begin_frame(1.064)
    ui.begin_build(320.0 as f32, 160.0 as f32)
    ui.interaction.clicked = opt(id)
    ui.disabled = true
    b.shown = ui.collapsible('Advanced').children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Body text').show()
    })
    ui.disabled = false
    check(!b.shown && ui.widgets.len() == 0, 'a disabled section takes no click')
    check(near(ui.tree.nodes[1].style.opacity, theme.disabled_opacity), 'a disabled title is dimmed')
    bare_end(&ui)
    ui.deinit()
}

fn main() {
    test_collapsing_builds_its_body_only_when_open()
    test_collapsing_animates_its_height()
    test_the_app_keeps_and_changes_what_is_expanded()
    test_title_and_body_nodes()
    println('ui_collapsible tests:', g_pass, 'passed,', g_fail, 'failed')
}
