import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of crates/cpui/tests/integration/accordion.rs, with the node structure and styles of
// the sections checked on a bare Ui.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }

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

type page_t = struct {
    bool multiple
    bool bound_set
    int bound
    // Bit i: section i ran its content this frame.
    int built
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    s.built = 0
    ui.column().p(20.0).w_px(360.0).children(fn(ptr<core.ui_core_t> ui) {
        var accordion = ui.accordion().default_open(1)
        if s.multiple { accordion = accordion.multiple() }
        if s.bound_set { accordion = accordion.value(&s.bound) }
        accordion.children(fn(ptr<core.ui_accordion_ui_t> a) {
            a.item('Shipping').children(fn(ptr<core.ui_core_t> ui) {
                s.built = s.built | 1
                ui.text('Details').show()
            })
            a.item('Returns').children(fn(ptr<core.ui_core_t> ui) {
                s.built = s.built | 2
                ui.text('Details').show()
            })
            a.item('Warranty').children(fn(ptr<core.ui_core_t> ui) {
                s.built = s.built | 4
                ui.text('Details').show()
            })
        })
    })
}

fn group_id():u64 {
    var column = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32)
    return core.ui_core_with_kind_count(column, core.UI_KIND_ACCORDION, 0 as u32)
}

fn header_id(int i):u64 {
    return core.ui_core_with_kind_count(group_id(), core.UI_KIND_COLLAPSE, i as u32)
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

// Bit i: section i's title says it is expanded.
fn expanded(ptr<core.app_runner_t> runner):int {
    var bits = 0
    var i = 0
    for i < 3 {
        var a = access_of(runner, header_id(i))
        if a.role == core.ACCESS_ROLE_BUTTON && a.has_expanded && a.expanded { bits = bits | (1 << i) }
        i += 1
    }
    return bits
}

fn click_title(ptr<core.app_runner_t> runner, int i) {
    var r = rect(runner, header_id(i))
    click_at(runner, r.x + r.w / 2.0, r.y + r.h / 2.0)
}

fn page(ptr<page_t> s, bool motion):core.app_runner_t {
    g_now = 0.0
    var app = core.app_runner_app_new(s as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0, 400.0)
    if !motion { runner.ui.ctx.settings.theme.motion = 0.0 }
    runner.start()
    runner.run_frame(g_now)
    return runner
}

fn test_opening_a_section_closes_the_open_one() {
    var s = page_t{}
    var runner = page(&s, false)
    runner.run_frame(g_now)
    // The default one is open, and only its content runs.
    check(expanded(&runner) == 2, 'the default section is open')
    check(s.built == 2, 'only the open section runs its content')
    click_title(&runner, 2)
    check(expanded(&runner) == 4, 'opening Warranty closes Returns')
    check(s.built == 4, 'only Warranty runs its content')
    // Clicking the open one closes it, leaving none.
    click_title(&runner, 2)
    check(expanded(&runner) == 0, 'clicking the open section closes it')
    check(s.built == 0, 'no content runs')
    check(access_of(&runner, group_id()).role == core.ACCESS_ROLE_GROUP, 'the accordion is a group')
}

fn test_with_multiple_each_section_opens_on_its_own() {
    var s = page_t{multiple: true}
    var runner = page(&s, false)
    runner.run_frame(g_now)
    check(expanded(&runner) == 2, 'multiple: the default section is open')
    click_title(&runner, 0)
    check(expanded(&runner) == 3, 'multiple: Shipping opens beside Returns')
    click_title(&runner, 1)
    check(expanded(&runner) == 1, 'multiple: Returns closes on its own')
}

fn test_the_application_can_keep_and_set_the_open_section() {
    var s = page_t{bound_set: true, bound: 0}
    var runner = page(&s, false)
    runner.run_frame(g_now)
    // The bound value wins over the default.
    check(expanded(&runner) == 1, 'the bound value wins over the default')
    click_title(&runner, 1)
    check(s.bound == 1, 'a click sets the bound value')
    s.bound = -1
    runner.run_frame(g_now)
    check(expanded(&runner) == 0, 'the app closes every section')
    s.bound = 2
    runner.run_frame(g_now)
    check(expanded(&runner) == 4, 'the app opens Warranty')
}

fn test_arrows_move_between_titles_and_space_opens() {
    var s = page_t{}
    var runner = page(&s, false)
    runner.run_frame(g_now)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_DOWN)
    key(&runner, core.KEY_DOWN)
    // The focus is on the third title: Space opens it.
    key(&runner, core.KEY_SPACE)
    check(expanded(&runner) == 4, 'Space opens the third title')
    // Down stops at the last; Home goes to the first, End back.
    key(&runner, core.KEY_DOWN)
    key(&runner, core.KEY_HOME)
    key(&runner, core.KEY_ENTER)
    check(expanded(&runner) == 1, 'Home then Enter opens the first')
    key(&runner, core.KEY_END)
    key(&runner, core.KEY_UP)
    key(&runner, core.KEY_ENTER)
    check(expanded(&runner) == 2, 'End, Up then Enter opens the second')
}

fn test_switching_sections_keeps_what_is_below_still() {
    // Sections of the same height: one closing as the other opens leaves the last title in place.
    // The first section is open, and the second, declared after it, opens.
    var s = page_t{bound_set: true, bound: 0}
    var runner = page(&s, true)
    var returns = rect(&runner, header_id(1)).y
    var last = rect(&runner, header_id(2)).y
    var title = rect(&runner, header_id(1))
    click_at(&runner, title.x + 10.0, title.y + title.h / 2.0)
    var moved = false
    var still = true
    var i = 0
    for i < 20 {
        g_now += 0.016
        runner.run_frame(g_now)
        if rect(&runner, header_id(1)).y != returns { moved = true }
        var y = rect(&runner, header_id(2)).y
        var d = y - last
        if d < 0.0 { d = -d }
        if d >= 0.01 {
            if still { println('the last title moved to', y, 'from', last) }
            still = false
        }
        i += 1
    }
    check(still, 'the last title stays in place')
    check(moved, 'the sections were animated')
}

fn test_a_click_on_the_arrow_opens_the_section() {
    var s = page_t{}
    var runner = page(&s, false)
    var title = rect(&runner, header_id(2))
    // The arrow is at the end of the title.
    click_at(&runner, title.right() - 13.0, title.y + title.h / 2.0)
    check(expanded(&runner) == 4, 'a click on the arrow opens the section')
}

// The node structure and styles of the sections, on a bare Ui.
fn test_sections_nodes() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_frame(1.0)
    ui.begin_build(360.0 as f32, 180.0 as f32)
    var group = ui.peek_id(core.UI_KIND_ACCORDION)
    var st = page_t{}
    var sp = &st
    ui.accordion().default_open(0).children(fn(ptr<core.ui_accordion_ui_t> a) {
        var one = a.item('One').children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Body1').show()
        })
        if one { sp.built += 1 }
        var two = a.item('Two').children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Body2').show()
        })
        if two { sp.built += 1 }
    })
    check(st.built == 1, 'only the open section runs its content')
    // root, column, [title box, title, text, chevron], body, text, separator, [title box, title,
    // text, chevron]
    check(ui.tree.nodes.len() == 13, 'nodes of two titles, one body and the line between')
    var col = ui.tree.nodes[1].style
    check(col.direction == core.DIRECTION_COLUMN && col.width.kind == core.SIZING_GROW, 'the accordion is a full-width column')
    var outer = ui.tree.nodes[2].style
    check(outer.direction == core.DIRECTION_COLUMN && outer.padding.top == 4.0 && outer.padding.bottom == 4.0, 'the title floats between the lines')
    var title = ui.tree.nodes[3].style
    check(title.direction == core.DIRECTION_ROW && near(title.min_height, theme.row_height) && title.padding.left == 8.0, 'the title is an item row')
    var body = ui.tree.nodes[6].style
    check(body.direction == core.DIRECTION_COLUMN && body.padding.left == 8.0 && body.padding.right == 8.0 && body.padding.bottom == 10.0 && near(body.gap, theme.spacing), 'the body is in line with the title')
    // The two titles and the body are widgets; the chevrons are parts of their titles.
    check(ui.widgets.len() == 3 && ui.focusables.len() == 2, 'two titles and a body')
    check(ui.focusables[0].id == core.ui_core_with_kind_count(group, core.UI_KIND_COLLAPSE, 0 as u32), 'the first title is a tab stop')
    var h0 = core.ui_core_with_kind_count(group, core.UI_KIND_COLLAPSE, 0 as u32)
    var a0 = core.access_t{}
    var k = 0
    for k < ui.ctx.access.len() {
        if ui.ctx.access[k].id == h0 { a0 = ui.ctx.access[k] }
        k += 1
    }
    check(a0.role == core.ACCESS_ROLE_BUTTON && a0.has_expanded && a0.expanded, 'the open title is expanded')
    var t0 = ui.text_slice(a0.label)
    check(t0 == 'One', 'the title names its button')
    t0.deinit()
    check(ui.end_build(), 'sections build')
    ui.deinit()
}

fn main() {
    test_opening_a_section_closes_the_open_one()
    test_with_multiple_each_section_opens_on_its_own()
    test_the_application_can_keep_and_set_the_open_section()
    test_arrows_move_between_titles_and_space_opens()
    test_switching_sections_keeps_what_is_below_still()
    test_a_click_on_the_arrow_opens_the_section()
    test_sections_nodes()
    println('ui_accordion tests:', g_pass, 'passed,', g_fail, 'failed')
}
