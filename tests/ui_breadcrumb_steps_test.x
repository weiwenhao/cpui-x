// ui/breadcrumb.rs and ui/steps.rs: links back up a path, the current page, the stages of a
// task, and what screen readers are told. Ports cpui's tests/integration/breadcrumb.rs and
// steps.rs.
import cpui.core as core
import cpui.render as render
import allocator as ac
import cpui.icons as icons

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    runner.run_frame(g_now)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

fn find(core.access_tree_t tree, int role, string name):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && ((n.has_label && n.label == name) || (n.has_value && n.value == name)) { return i }
        i += 1
    }
    return -1
}

fn all(core.access_tree_t tree, int role):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { out.push(i) }
        i += 1
    }
    return out
}

fn runner_of(anyptr state, core.app_runner_ui_fn_t ui_fn):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui_fn)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

// ---------------------------------------------------------------------------
// breadcrumb.rs
// ---------------------------------------------------------------------------

type path_t = struct {
    [string; 4] visited
    int count
}

fn path_build(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<path_t>
    var path = ui.breadcrumb().children_begin()
    var clicked = ''
    var has = false
    [string; 2] names = ['Home', 'Docs']
    var i = 0
    for i < 2 {
        if path.item(names[i]).clicked() {
            clicked = names[i]
            has = true
        }
        i += 1
    }
    path.current('Widgets').show()
    path.children_end()
    if has && s.count < 4 {
        s.visited[s.count] = clicked
        s.count += 1
    }
}

fn breadcrumb_test() {
    // a_breadcrumb_is_a_named_landmark_of_links_and_the_current_page
    var s = path_t{}
    var runner = runner_of(&s as anyptr, path_build as core.app_runner_ui_fn_t)
    var tree = runner.ui.accessibility()
    var links = all(tree, core.ACCESS_ROLE_LINK)
    check(links.len() == 2, 'the parts before the current page are links')
    check(find(tree, core.ACCESS_ROLE_NAVIGATION, 'Breadcrumb') >= 0, 'the breadcrumb is a named landmark')
    var current = find(tree, core.ACCESS_ROLE_LABEL, 'Widgets')
    check(current >= 0 && tree.nodes[current].has_current && tree.nodes[current].current == core.ACCESS_ARIA_CURRENT_PAGE, 'the current page is marked')

    // Enter on the focused link, or a click, reports the part once; the current page is no link.
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_ENTER)
    check(s.count == 1 && s.visited[0] == 'Home', 'Enter on the focused link reports it once')
    tree = runner.ui.accessibility()
    var docs = tree.nodes[find(tree, core.ACCESS_ROLE_LINK, 'Docs')].bounds
    click_at(&runner, docs.x + docs.w / 2.0, docs.y + docs.h / 2.0)
    check(s.count == 2 && s.visited[1] == 'Docs', 'a click reports the part once')
}

fn icons_build(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var path = ui.breadcrumb().children_begin()
    path.item('Home').show()
    path.item('Home').icon(core.icon_named(icons.ICON_HOME)).show()
    path.children_end()
}

fn icon_test() {
    // an_icon_goes_before_the_text_of_a_part
    int none = 0
    var runner = runner_of(&none as anyptr, icons_build as core.app_runner_ui_fn_t)
    var tree = runner.ui.accessibility()
    var links = all(tree, core.ACCESS_ROLE_LINK)
    check(links.len() == 2 && tree.nodes[links[1]].bounds.w > tree.nodes[links[0]].bounds.w + 12.0, 'an icon goes before the text of a part')
}

// ---------------------------------------------------------------------------
// steps.rs
// ---------------------------------------------------------------------------

type wizard_t = struct {
    int current
    bool vertical
    // Whether the step "Review" has failed.
    bool failed
}

fn wizard_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<wizard_t>
    var steps = ui.steps(s.current)
    if s.vertical { steps = steps.vertical() }
    steps.children(fn(ptr<core.ui_steps_ui_t> steps) {
        steps.item('Account').show()
        steps.item('Profile').description('Name and photo').show()
        steps.item('Review').failed(s.failed).show()
    })
}

fn steps_access_test() {
    // steps_are_a_named_list_that_marks_the_current_step_and_those_done_or_failed
    var s = wizard_t{current: 1, failed: true}
    var runner = runner_of(&s as anyptr, wizard_ui as core.app_runner_ui_fn_t)
    var tree = runner.ui.accessibility()
    var list = find(tree, core.ACCESS_ROLE_LIST, 'Steps')
    check(list >= 0 && tree.nodes[list].has_size_of_set && tree.nodes[list].size_of_set == 3, 'steps are a named list of three')
    var account = find(tree, core.ACCESS_ROLE_LIST_ITEM, 'Account, done')
    check(account >= 0 && tree.nodes[account].has_position_in_set && tree.nodes[account].position_in_set == 0, 'a done step is named so, at its place')
    check(account >= 0 && !tree.nodes[account].has_current, 'a done step is not current')
    var profile = find(tree, core.ACCESS_ROLE_LIST_ITEM, 'Profile')
    check(profile >= 0 && tree.nodes[profile].has_current && tree.nodes[profile].current == core.ACCESS_ARIA_CURRENT_STEP, 'the current step is marked')
    check(profile >= 0 && tree.nodes[profile].description == 'Name and photo', 'a step is described by its description')
    check(find(tree, core.ACCESS_ROLE_LIST_ITEM, 'Review, failed') >= 0, 'a failed step is named so')
    // A step speaks for its text, which is not read again.
    check(all(tree, core.ACCESS_ROLE_LABEL).len() == 0, 'a step speaks for its text')
}

fn place(ptr<core.app_runner_t> runner, string name):render.rect_t {
    var tree = runner.ui.accessibility()
    var at = find(tree, core.ACCESS_ROLE_LIST_ITEM, name)
    if at < 0 { return render.rect_t{} }
    return tree.nodes[at].bounds
}

fn absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn steps_layout_test() {
    // steps_go_across_a_row_or_down_a_column
    var a = wizard_t{}
    var across = runner_of(&a as anyptr, wizard_ui as core.app_runner_ui_fn_t)
    var d = wizard_t{vertical: true}
    var down = runner_of(&d as anyptr, wizard_ui as core.app_runner_ui_fn_t)
    var first = place(&across, 'Account')
    var last = place(&across, 'Review')
    check(last.x > first.x + first.w && absf(last.y - first.y) < 1.0, 'steps go across a row')
    first = place(&down, 'Account')
    last = place(&down, 'Review')
    check(last.y > first.y + first.h && absf(last.x - first.x) < 1.0, 'steps go down a column')
    // In a column, the last step has no line down to a next one.
    var rules = 0
    var lit = 0
    var i = 0
    for i < down.ui.elements.len() {
        if down.ui.elements[i].kind == core.UI_CORE_CONTENT_RULE {
            rules += 1
            if down.ui.tree.nodes[i].style.has_background { lit += 1 }
        }
        i += 1
    }
    check(rules == 3 && lit == 2, 'the last step draws no line')
}

fn main() {
    breadcrumb_test()
    icon_test()
    steps_access_test()
    steps_layout_test()
    println(g_pass, 'passed,', g_fail, 'failed')
}
