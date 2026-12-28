// ui/pagination.rs: a controlled page, ends that disable, and the keyboard. Ports cpui's
// tests/integration/pagination.rs and ui/pagination/tests.rs.
import cpui.core as core
import cpui.render as render
import allocator as ac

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

fn count(core.access_tree_t tree, int role):int {
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn click(ptr<core.app_runner_t> runner, int role, string name) {
    var tree = runner.ui.accessibility()
    var at = find(tree, role, name)
    if at < 0 {
        check(false, name)
        return
    }
    var b = tree.nodes[at].bounds
    click_at(runner, b.x + b.w / 2.0, b.y + b.h / 2.0)
}

// ---------------------------------------------------------------------------
// ui/pagination/tests.rs
// ---------------------------------------------------------------------------

fn items_test() {
    // a_gap_hides_two_pages_or_more
    var ok_ends = true
    var ok_current = true
    var ok_gap = true
    var ok_order = true
    var pages = 1
    for pages < 40 {
        var siblings = 0
        for siblings <= 5 {
            var current = 0
            for current < pages {
                var n = siblings * 2 + 5
                if pages < n { n = pages }
                if core.pagination_item(current, pages, siblings, 0) != 0 { ok_ends = false }
                if core.pagination_item(current, pages, siblings, n - 1) != pages - 1 { ok_ends = false }
                var has_current = false
                var last_number = -1
                var slot = 0
                for slot < n {
                    var item = core.pagination_item(current, pages, siblings, slot)
                    if item == current { has_current = true }
                    if item != core.PAGINATION_GAP {
                        if item <= last_number { ok_order = false }
                        last_number = item
                    } else if slot > 0 && slot + 1 < n {
                        var before = core.pagination_item(current, pages, siblings, slot - 1)
                        var after = core.pagination_item(current, pages, siblings, slot + 1)
                        if before != core.PAGINATION_GAP && after != core.PAGINATION_GAP && after - before < 3 { ok_gap = false }
                    }
                    slot += 1
                }
                if !has_current { ok_current = false }
                current += 1
            }
            siblings += 1
        }
        pages += 1
    }
    check(ok_ends, 'the first and last pages are shown')
    check(ok_current, 'the current page is shown')
    check(ok_gap, 'a gap hides two pages or more')
    check(ok_order, 'the pages ascend')
}

// ---------------------------------------------------------------------------
// tests/integration/pagination.rs
// ---------------------------------------------------------------------------

type pages_t = struct {
    int page
    int pages
    bool simple
    int changes
}

fn pages_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<pages_t>
    var pagination = ui.pagination(&s.page, s.pages)
    if s.simple { pagination = pagination.simple() }
    if pagination.changed() { s.changes += 1 }
}

fn harness(ptr<pages_t> s, int page, int pages, bool simple):core.app_runner_t {
    s.page = page
    s.pages = pages
    s.simple = simple
    var app = core.app_runner_app_new(s as anyptr, pages_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    frame(&runner)
    return runner
}

fn pick_test() {
    // a_pick_changes_the_page_once
    var s = pages_t{}
    var runner = harness(&s, 0, 10, false)
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Page 3')
    check(s.page == 2 && s.changes == 1, 'a pick changes the page once')
    // The frame after, and the current page, report nothing more.
    frame(&runner)
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Page 3, current')
    check(s.changes == 1, 'the current page reports nothing')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Next page')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Previous page')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Previous page')
    check(s.page == 1 && s.changes == 4, 'next and previous step a page')
}

fn ends_test() {
    // the_ends_disable_and_a_page_past_the_end_shows_as_the_last
    var s = pages_t{}
    var first = harness(&s, 0, 10, false)
    var tree = first.ui.accessibility()
    var prev = find(tree, core.ACCESS_ROLE_BUTTON, 'Previous page')
    var next = find(tree, core.ACCESS_ROLE_BUTTON, 'Next page')
    check(prev >= 0 && tree.nodes[prev].disabled, 'previous disables on the first page')
    check(next >= 0 && !tree.nodes[next].disabled, 'next is enabled on the first page')
    var s2 = pages_t{}
    var last = harness(&s2, 20, 10, false)
    tree = last.ui.accessibility()
    prev = find(tree, core.ACCESS_ROLE_BUTTON, 'Previous page')
    next = find(tree, core.ACCESS_ROLE_BUTTON, 'Next page')
    check(next >= 0 && tree.nodes[next].disabled, 'next disables on the last page')
    check(prev >= 0 && !tree.nodes[prev].disabled, 'previous is enabled on the last page')
    var group = find(tree, core.ACCESS_ROLE_GROUP, 'Pagination')
    check(group >= 0 && tree.nodes[group].value == 'Page 10', 'a page past the end shows as the last')
    check(group >= 0 && tree.nodes[group].has_size_of_set && tree.nodes[group].size_of_set == 10, 'the group counts the pages')
}

fn keyboard_test() {
    // the_keyboard_stays_on_a_button_as_the_page_changes
    // The button of the page picked keeps the focus, though pages shift under the others.
    var a = pages_t{}
    var ra = harness(&a, 5, 10, false)
    click(&ra, core.ACCESS_ROLE_BUTTON, 'Page 7')
    key(&ra, core.KEY_SPACE)
    check(a.page == 6 && a.changes == 1, 'the picked page keeps the focus')
    // The next button keeps it, and pages again.
    var b = pages_t{}
    var rb = harness(&b, 0, 10, false)
    click(&rb, core.ACCESS_ROLE_BUTTON, 'Next page')
    key(&rb, core.KEY_SPACE)
    check(b.page == 2, 'the next button keeps the focus')
    // At an end the button disables, and the focus moves to the page reached: Tab goes on from
    // there, rather than from a button that no longer takes it.
    var c = pages_t{}
    var rc = harness(&c, 1, 10, false)
    click(&rc, core.ACCESS_ROLE_BUTTON, 'Previous page')
    key(&rc, core.KEY_TAB)
    key(&rc, core.KEY_SPACE)
    check(c.page == 1, 'at the first page the focus moves to it')
    var d = pages_t{}
    var rd = harness(&d, 8, 10, false)
    click(&rd, core.ACCESS_ROLE_BUTTON, 'Next page')
    rd.push_modifiers(true, false)
    key(&rd, core.KEY_TAB)
    rd.push_modifiers(false, false)
    key(&rd, core.KEY_SPACE)
    check(d.page == 8, 'at the last page the focus moves to it')
    // The same in the simple form, where the other button takes the focus.
    var e = pages_t{}
    var re = harness(&e, 3, 5, true)
    click(&re, core.ACCESS_ROLE_BUTTON, 'Next page')
    key(&re, core.KEY_SPACE)
    check(e.page == 3, 'simple: the previous button takes the focus at the end')
    var f = pages_t{}
    var rf = harness(&f, 1, 2, true)
    click(&rf, core.ACCESS_ROLE_BUTTON, 'Previous page')
    key(&rf, core.KEY_SPACE)
    check(f.page == 1, 'simple: the next button takes the focus at the start')
}

fn simple_test() {
    // the_simple_form_shows_the_page_and_the_count
    var s = pages_t{}
    var runner = harness(&s, 2, 5, true)
    var tree = runner.ui.accessibility()
    check(find(tree, core.ACCESS_ROLE_LABEL, '3 / 5') >= 0, 'the simple form shows the page and the count')
    check(count(tree, core.ACCESS_ROLE_BUTTON) == 2, 'the simple form has two buttons')
    click(&runner, core.ACCESS_ROLE_BUTTON, 'Next page')
    check(s.page == 3 && s.changes == 1, 'the simple form pages')
}

fn main() {
    items_test()
    pick_test()
    ends_test()
    keyboard_test()
    simple_test()
    println(g_pass, 'passed,', g_fail, 'failed')
}
