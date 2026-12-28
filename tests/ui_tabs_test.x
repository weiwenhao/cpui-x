import cpui.core as core
import cpui.render as r
import allocator as ac

// Port of the tabs tests of crates/cpui/tests/integration/widgets.rs and select.rs, with the
// node structure, the parts the bar takes the pointer from and its passive tabs checked on a
// bare Ui.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }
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

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    runner.run_frame(g_now)
    runner.push_key_up(k)
}

fn settle(ptr<core.app_runner_t> runner) {
    var out = runner.run_frame(g_now)
    var n = 0
    for out.repaint && n < 600 {
        g_now += 1.0 / 60.0
        out = runner.run_frame(g_now)
        n += 1
    }
}

fn rect(ptr<core.app_runner_t> runner, u64 id):r.rect_t {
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

fn start(anyptr state, core.app_runner_ui_fn_t f, f32 w, f32 h):core.app_runner_t {
    g_now = 0.0
    var app = core.app_runner_app_new(state, f)
    var runner = core.app_runner_new(app, w, h)
    // The harness turns transitions off.
    runner.ui.ctx.settings.theme.motion = 0.0
    runner.start()
    runner.run_frame(g_now)
    return runner
}

// The tab at `index` of the bar `bar`.
fn tab_id(u64 bar, int index):u64 {
    return core.ui_core_with_kind_count(core.ui_core_key_id_u64(bar, index as u64), core.UI_KIND_BUTTON, 0 as u32)
}

// ---- widgets.rs Controls: a stop before the tabs, and the tabs ----

type controls_t = struct {
    int tab
    r.rect_t tabs
    int tab_changes
}

fn controls_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<controls_t>
    ui.column().p(20.0).gap(16.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.button_place(ui.button('Before'))
        var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
        tabs.push(core.ui_tab(0, '概览'))
        tabs.push(core.ui_tab(1, '设置'))
        tabs.push(core.ui_tab(2, '关于'))
        var resp = ui.tabs(&s.tab, tabs).response()
        s.tabs = resp.last_rect
        if resp.changed { s.tab_changes += 1 }
        tabs.deinit()
    })
}

fn test_tabs_select_the_clicked_label() {
    var s = controls_t{}
    var runner = start(&s as anyptr, controls_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    runner.run_frame(g_now)
    var t = s.tabs
    // Click inside the third of three similar tabs.
    click_at(&runner, t.x + t.w * 0.85, t.y + t.h / 2.0)
    check(s.tab == 2 && s.tab_changes == 1, 'tabs select the clicked label')
    var column = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32)
    var bar = core.ui_core_with_kind_count(column, core.UI_KIND_TABS, 0 as u32)
    var list = access_of(&runner, bar)
    check(list.role == core.ACCESS_ROLE_TAB_LIST, 'the bar is a tab list')
    var a = access_of(&runner, tab_id(bar, 2))
    check(a.role == core.ACCESS_ROLE_TAB && a.has_selected && a.selected && !a.has_shortcut, 'the third tab is selected')
    var name = runner.ui.text_slice(a.label)
    check(name == '关于', 'the tab is named by its label')
    name.deinit()
}

fn nav_case(int k1, int k2, bool split, int expected, string name) {
    var s = controls_t{tab: 1}
    var runner = start(&s as anyptr, controls_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    // Tab once to the button, then to the tabs.
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    runner.push_key_down(k1)
    if split {
        runner.run_frame(g_now)
        runner.push_key_up(k1)
    }
    runner.push_key_down(k2)
    runner.run_frame(g_now)
    if !split { runner.push_key_up(k1) }
    runner.push_key_up(k2)
    runner.run_frame(g_now)
    check(s.tab == expected, name)
}

fn test_tabs_apply_navigation_keys_in_order_within_one_frame() {
    nav_case(core.KEY_HOME, core.KEY_RIGHT, true, 1, 'Home, Right in two frames')
    nav_case(core.KEY_HOME, core.KEY_RIGHT, false, 1, 'Home, Right in one frame')
    nav_case(core.KEY_RIGHT, core.KEY_HOME, true, 0, 'Right, Home in two frames')
    nav_case(core.KEY_RIGHT, core.KEY_HOME, false, 0, 'Right, Home in one frame')
    nav_case(core.KEY_END, core.KEY_LEFT, true, 1, 'End, Left in two frames')
    nav_case(core.KEY_END, core.KEY_LEFT, false, 1, 'End, Left in one frame')
    nav_case(core.KEY_LEFT, core.KEY_END, true, 2, 'Left, End in two frames')
    nav_case(core.KEY_LEFT, core.KEY_END, false, 2, 'Left, End in one frame')
}

// ---- widgets.rs Files: open files in a window too narrow for their tabs ----

type files_t = struct {
    vec<int> open
    int file
    // The tab asked to close, which the app removes when it likes.
    core.ui_tabs_closed_t asked
}

fn file_name(int n):string {
    if n == 1 { return '文件 1' }
    if n == 2 { return '文件 2' }
    if n == 3 { return '文件 3' }
    if n == 4 { return '文件 4' }
    if n == 5 { return '文件 5' }
    if n == 6 { return '文件 6' }
    if n == 7 { return '文件 7' }
    return '文件 8'
}

fn files_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<files_t>
    var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    var i = 0
    for i < s.open.len() {
        tabs.push(core.ui_tab(s.open[i], file_name(s.open[i])))
        i += 1
    }
    var closed = core.ui_tabs_closed_t{}
    ui.tabs(&s.file, tabs).closable(&closed).show()
    if closed.has { s.asked = closed }
    tabs.deinit()
}

fn files_bar():u64 {
    return core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_TABS, 0 as u32)
}

fn test_closable_tabs_scroll_to_the_selection_and_close() {
    var s = files_t{file: 1}
    s.open = vec<int>.alloc(&ac.heap, 0, 0)
    var n = 1
    for n <= 8 {
        s.open.push(n)
        n += 1
    }
    var runner = start(&s as anyptr, files_ui as core.app_runner_ui_fn_t, 240.0, 100.0)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_END)
    runner.run_frame(g_now)
    check(s.file == 8, 'End selects the last tab')
    check(rect(&runner, tab_id(files_bar(), 7)).right() <= 240.0, 'the selection is shown')
    var a = access_of(&runner, tab_id(files_bar(), 7))
    check(a.has_shortcut && a.shortcut.key.named == core.KEY_DELETE, 'a closable tab tells its shortcut')
    // Delete asks to close the selected tab, which stays selected until the app removes it; then
    // the one before takes its place.
    key(&runner, core.KEY_DELETE)
    runner.run_frame(g_now)
    check(s.asked.has && s.asked.value == 8 && s.file == 8, 'Delete asks to close the selected tab')
    // open.pop()
    var left = vec<int>.alloc(&ac.heap, 0, 0)
    var j = 0
    for j + 1 < s.open.len() {
        left.push(s.open[j])
        j += 1
    }
    s.open = left
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    check(s.file == 7, 'the one before takes the closed tab place')
    // A click on another tab's button asks for that one, and selects nothing.
    var before = rect(&runner, tab_id(files_bar(), 5))
    click_at(&runner, before.right() - 14.0, before.y + 12.0)
    check(s.asked.has && s.asked.value == 6 && s.file == 7, 'a close button asks for its tab and selects nothing')
}

// ---- widgets.rs: a selected tab stays in view when the tabs change ----

type kept_t = struct {
    vec<core.ui_tab_t> tabs
    int selected
}

fn kept_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<kept_t>
    var closed = core.ui_tabs_closed_t{}
    ui.tabs(&s.selected, s.tabs).closable(&closed).show()
}

fn kept_files(string next):kept_t {
    var k = kept_t{selected: 4}
    k.tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    k.tabs.push(core.ui_tab(1, 'A'))
    k.tabs.push(core.ui_tab(2, 'B'))
    k.tabs.push(core.ui_tab(3, 'C'))
    k.tabs.push(core.ui_tab(4, 'D'))
    k.tabs.push(core.ui_tab(5, next))
    k.tabs.push(core.ui_tab(6, 'F'))
    return k
}

fn visible(ptr<core.app_runner_t> runner, int index):bool {
    return rect(runner, tab_id(files_bar(), index)).right() <= 240.0
}

fn test_tabs_keep_the_selection_in_view_when_tabs_change() {
    var k = kept_files('E')
    var runner = start(&k as anyptr, kept_ui as core.app_runner_ui_fn_t, 240.0, 100.0)
    settle(&runner)
    check(visible(&runner, 3), 'D is shown')
    k.tabs[0].label = 'a considerably longer file name'
    settle(&runner)
    check(visible(&runner, 3), 'D stays shown after a rename before it')

    var k2 = kept_files('A longer file name')
    var runner2 = start(&k2 as anyptr, kept_ui as core.app_runner_ui_fn_t, 240.0, 100.0)
    settle(&runner2)
    check(visible(&runner2, 3), 'D is shown before the long name')
    // tabs.remove(3)
    var rest = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    var i = 0
    for i < k2.tabs.len() {
        if i != 3 { rest.push(k2.tabs[i]) }
        i += 1
    }
    k2.tabs = rest
    k2.selected = 5
    settle(&runner2)
    check(visible(&runner2, 3), 'the long name in its place is shown')
}

// ---- select.rs Locked: the middle tab disabled ----

type locked_t = struct {
    int tab
}

fn locked_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<locked_t>
    var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    tabs.push(core.ui_tab(0, '一'))
    tabs.push(core.ui_tab(1, '二'))
    tabs.push(core.ui_tab(2, '三'))
    var off = vec<int>.alloc(&ac.heap, 0, 0)
    off.push(1)
    ui.tabs(&s.tab, tabs).disabled_tabs(off).show()
    off.deinit()
    tabs.deinit()
}

fn test_disabled_tabs_are_passed_over_and_kept() {
    var s = locked_t{}
    var runner = start(&s as anyptr, locked_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_RIGHT)
    check(s.tab == 2, 'Right passes over the disabled tab')
    var off = tab_id(files_bar(), 1)
    check(access_of(&runner, off).disabled, 'the disabled tab says so')
    var rr = rect(&runner, off)
    click_at(&runner, rr.x + rr.w / 2.0, rr.y + rr.h / 2.0)
    check(s.tab == 2, 'a click on the disabled tab changes nothing')
}

// ---- the bar on a bare Ui ----

type bare_t = struct {
    int value
    bool line
    bool disabled
    bool off_middle
    int count
    core.ui_core_response_t response
}

fn bare_show(ptr<core.ui_core_t> ui, ptr<bare_t> b) {
    var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    tabs.push(core.ui_tab(0, 'One'))
    tabs.push(core.ui_tab(1, 'Two'))
    if b.count > 2 { tabs.push(core.ui_tab(2, 'Three')) }
    var t = ui.tabs(&b.value, tabs).disabled(b.disabled)
    if b.line { t = t.line() }
    if b.off_middle {
        var off = vec<int>.alloc(&ac.heap, 0, 0)
        off.push(1)
        t = t.disabled_tabs(off)
        off.deinit()
    }
    b.response = t.response()
    tabs.deinit()
}

fn test_bar_nodes() {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var ui = core.ui_core_new(theme)
    var b = bare_t{count: 3}
    ui.begin_frame(1.0)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    var id = ui.peek_id(core.UI_KIND_TABS)
    bare_show(&ui, &b)
    check(b.response.id == id && !b.response.changed && b.value == 0, 'idle bar')
    // root, bar, view, row of the mark, row of tabs, then a tab and its label each; no mark
    // before the bar is laid out.
    check(ui.tree.nodes.len() == 11, 'bar, view, rows and three tabs with labels')
    var strip = ui.tree.nodes[1].style
    check(strip.direction == core.DIRECTION_STACK && strip.height.kind == core.SIZING_FIXED && near(strip.height.value, theme.control_height), 'the bar is a stack of the control height')
    check(strip.has_background && col_near(strip.background, theme.muted) && near(strip.radius.top_left, theme.radius), 'a muted bar')
    var view = ui.tree.nodes[2].style
    check(view.direction == core.DIRECTION_COLUMN && near(view.padding.left, 3.0) && !view.clip, 'the view pads the tabs and clips only when they overflow')
    check(ui.tree.nodes[2].pans && ui.tree.nodes[2].yields, 'the view scrolls the tabs across')
    var tab0 = ui.tree.nodes[5].style
    var tab1 = ui.tree.nodes[7].style
    check(tab0.has_background && tab0.background.a == 1.0 && tab1.has_background && tab1.background.a == 0.0, 'before the mark slides, the selected tab draws its card')
    check(col_near(ui.elements[6].color, core.ui_tabs_tab_color(theme, 1.0, 0.0)) && col_near(ui.elements[8].color, core.ui_tabs_tab_color(theme, 0.0, 0.0)), 'tab label colors')
    // The bar, the strip (passive), the three tabs; one tab stop.
    check(ui.widgets.len() == 5 && ui.focusables.len() == 1 && ui.passive.len() == 1 && ui.passive[0] == 1, 'the bar, the strip and the tabs are widgets')
    var second_tab = ui.widgets[3].id
    check(second_tab == tab_id(id, 1), 'a tab is keyed by its index')
    check(ui.end_build(), 'bar build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Ui::take_from_parts: the pointer on a tab inside the bar hovers the bar...
    ui.set_rect(id, r.rect_new(0.0, 0.0, 300.0, 36.0))
    ui.set_rect(second_tab, r.rect_new(100.0, 2.0, 100.0, 32.0))
    ui.begin_frame(1.008)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    ui.interaction.hovered = opt(second_tab)
    bare_show(&ui, &b)
    check(b.response.hovered, 'hovered through a tab in the bar')
    check(ui.end_build(), 'hover build')
    ui.end_frame()
    ui.ctx.finish_output()
    // ... but not through one whose center lies outside it, as a popup's would.
    ui.set_rect(id, r.rect_new(0.0, 0.0, 300.0, 36.0))
    ui.set_rect(second_tab, r.rect_new(100.0, 50.0, 100.0, 32.0))
    ui.begin_frame(1.012)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    ui.interaction.hovered = opt(second_tab)
    bare_show(&ui, &b)
    check(!b.response.hovered, 'not hovered through a part outside the bar')
    check(ui.end_build(), 'hover outside build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Right on the focused bar selects the next tab.
    ui.ctx.request_focus(id, true)
    ui.ctx.input.keys.push(core.KEY_RIGHT)
    ui.begin_frame(1.016)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    bare_show(&ui, &b)
    check(b.response.focused && b.response.changed && b.value == 1, 'Right selects the next tab')
    check(ui.end_build(), 'Right build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Right passes over a disabled tab.
    b.value = 0
    b.off_middle = true
    ui.ctx.request_focus(id, true)
    ui.ctx.input.keys.push(core.KEY_RIGHT)
    ui.begin_frame(1.032)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    bare_show(&ui, &b)
    check(b.response.changed && b.value == 2, 'Right passes over the disabled tab')
    check(ui.end_build(), 'disabled tab build')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()

    // A click on the second tab of a line bar selects it; on the selected one, nothing changes.
    var ui2 = core.ui_core_new(theme)
    var l = bare_t{count: 2, line: true}
    ui2.begin_build(360.0 as f32, 120.0 as f32)
    var bar2 = ui2.peek_id(core.UI_KIND_TABS)
    ui2.interaction.clicked = opt(tab_id(bar2, 1))
    bare_show(&ui2, &l)
    check(l.value == 1 && l.response.changed, 'a click selects the tab')
    var lstrip = ui2.tree.nodes[1].style
    check(!lstrip.has_background && near(lstrip.radius.top_left, theme.radius_sm), 'a line bar has no muted fill')
    check(ui2.end_build(), 'line build')
    ui2.begin_build(360.0 as f32, 120.0 as f32)
    ui2.interaction.clicked = opt(tab_id(bar2, 1))
    bare_show(&ui2, &l)
    check(l.value == 1 && !l.response.changed, 'a click on the selected tab changes nothing')
    check(ui2.end_build(), 'no-change build')
    ui2.deinit()
}

// tabs.rs tab: `ui.widget(id, node, disabled)`: a disabled tab keeps its place and takes no pointer.
fn test_disabled_tabs_are_passive() {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var ui = core.ui_core_new(theme)
    var b = bare_t{count: 3, off_middle: true}
    ui.begin_frame(1.0)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    var id = ui.peek_id(core.UI_KIND_TABS)
    bare_show(&ui, &b)
    check(ui.widgets.len() == 5 && ui.passive.len() == 2 && ui.passive[1] == 3, 'the disabled tab is a passive widget')
    var on_tab = ui.widgets[2].id
    var off_tab = ui.widgets[3].id
    check(ui.end_build() && ui.layout_and_publish(1.0 as f32), 'passive layout')
    var hit_on = false
    var hit_off = false
    var i = 0
    for i < ui.ctx.hits.len() {
        if ui.ctx.hits[i].id == on_tab { hit_on = true }
        if ui.ctx.hits[i].id == off_tab { hit_off = true }
        i += 1
    }
    check(hit_on && !hit_off, 'the disabled tab is not hit')
    var rr = ui.rect_of(off_tab)
    check(rr[0] && rr[1].w > 0.0, 'the disabled tab keeps its place')
    var top = core.context_topmost_at(ui.ctx.hits, rr[1].x + rr[1].w / 2.0, rr[1].y + rr[1].h / 2.0)
    check(top.ok && top.id != off_tab, 'the pointer on a disabled tab passes through it')
    ui.end_frame()
    ui.ctx.finish_output()

    // A disabled bar: every tab passive, the bar takes no pointer and no Tab stop.
    var d = bare_t{count: 2, disabled: true}
    ui.begin_frame(1.016)
    ui.begin_build(360.0 as f32, 160.0 as f32)
    bare_show(&ui, &d)
    check(ui.widgets.len() == 3 && ui.passive.len() == 3 && ui.focusables.len() == 0, 'a disabled bar keeps passive tabs')
    check(ui.end_build() && ui.layout_and_publish(1.0 as f32), 'disabled bar layout')
    check(ui.ctx.hits.len() == 0, 'a disabled bar takes no pointer')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

fn main() {
    test_tabs_select_the_clicked_label()
    test_tabs_apply_navigation_keys_in_order_within_one_frame()
    test_closable_tabs_scroll_to_the_selection_and_close()
    test_tabs_keep_the_selection_in_view_when_tabs_change()
    test_disabled_tabs_are_passed_over_and_kept()
    test_bar_nodes()
    test_disabled_tabs_are_passive()
    println('ui_tabs tests:', g_pass, 'passed,', g_fail, 'failed')
}
