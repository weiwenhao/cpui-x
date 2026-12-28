import cpui.src.core
import cpui.src.font.{font_weight_bold}
import cpui.src.render as r

// Sidebar items and labels (crates/cpui/src/ui/sidebar.rs), with the row height of design.rs and
// the label of api.rs.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }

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

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    runner.run_frame(g_now)
    runner.push_key_up(k)
}

fn access_of(ptr<core.app_runner_t> runner, u64 id):core.access_t {
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        if runner.ui.ctx.access[i].id == id { return runner.ui.ctx.access[i] }
        i -= 1
    }
    return core.access_t{}
}

type nav_t = struct {
    int page
    int changes
    u64 inbox
    u64 sent
}

fn nav_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<nav_t>
    ui.column().p(20.0).gap(12.0).w_px(360.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.sidebar_label('Mail')
        var a = ui.sidebar_item(&s.page, 0, 'Inbox').badge('12').response()
        var b = ui.sidebar_item(&s.page, 1, 'Sent').response()
        s.inbox = a.id
        s.sent = b.id
        if a.changed { s.changes += 1 }
        if b.changed { s.changes += 1 }
    })
}

fn start(ptr<nav_t> s):core.app_runner_t {
    g_now = 0.0
    var app = core.app_runner_app_new(s as anyptr, nav_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0, 300.0)
    runner.ui.ctx.settings.theme.motion = 0.0
    runner.start()
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    return runner
}

fn test_a_click_makes_an_item_current() {
    var s = nav_t{}
    var runner = start(&s)
    var sent = runner.ui.ctx.full_rect_of(s.sent)[1]
    check(near(sent.h, runner.ui.theme.row_height), 'an item is a row of the theme row height')
    click_at(&runner, sent.x + sent.w / 2.0, sent.y + sent.h / 2.0)
    check(s.page == 1 && s.changes == 1, 'a click makes the item current')
    click_at(&runner, sent.x + sent.w / 2.0, sent.y + sent.h / 2.0)
    check(s.page == 1 && s.changes == 1, 'a click on the current item changes nothing')
    var a = access_of(&runner, s.sent)
    check(a.role == core.ACCESS_ROLE_LINK && a.has_current && a.current == core.ACCESS_ARIA_CURRENT_PAGE, 'the current item is the current page')
    var other = access_of(&runner, s.inbox)
    check(other.role == core.ACCESS_ROLE_LINK && !other.has_current, 'another item is not')
    var badge = runner.ui.text_slice(other.description)
    check(badge == '12', 'the badge describes the item')
    badge.deinit()
    var name = runner.ui.text_slice(other.label)
    check(name == 'Inbox', 'the text names the item')
    name.deinit()
}

fn test_keys_make_an_item_current() {
    var s = nav_t{page: 1}
    var runner = start(&s)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_ENTER)
    check(s.page == 0 && s.changes == 1, 'Enter makes the focused item current')
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_SPACE)
    check(s.page == 1 && s.changes == 2, 'Space makes the focused item current')
}

fn test_item_and_label_nodes() {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var ui = core.ui_core_new(theme)
    var page = 0
    ui.begin_frame(1.0)
    ui.begin_build(320.0 as f32, 200.0 as f32)
    ui.sidebar_label('Group')
    ui.sidebar_item(&page, 0, 'Inbox').badge('3').show()
    // root, label row, label text, item, text, spacer, badge
    check(ui.tree.nodes.len() == 7, 'a label and an item with a badge')
    var label = ui.tree.nodes[1].style
    check(label.direction == core.DIRECTION_ROW && label.width.kind == core.SIZING_GROW && near(label.padding.left, 8.0) && near(label.padding.top, 8.0) && near(label.padding.bottom, 4.0), 'the label row')
    check(near(ui.elements[2].font.size, theme.font_size_sm) && col_near(ui.elements[2].color, theme.muted_foreground) && ui.elements[2].font.weight == font_weight_bold(), 'the label is small, muted and bold')
    var item = ui.tree.nodes[3].style
    check(item.direction == core.DIRECTION_ROW && near(item.min_height, theme.row_height) && col_near(item.background, theme.muted.alpha(1.0)), 'the current item is lit')
    check(near(ui.elements[6].font.size, theme.font_size_sm) && col_near(ui.elements[6].color, theme.muted_foreground), 'the badge is small and muted')
    check(ui.widgets.len() == 1 && ui.focusables.len() == 1, 'the item is the one widget')
    check(ui.end_build(), 'sidebar build')
    ui.deinit()
}

fn main() {
    test_a_click_makes_an_item_current()
    test_keys_make_an_item_current()
    test_item_and_label_nodes()
    println('ui_sidebar tests:', g_pass, 'passed,', g_fail, 'failed')
}
