import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of the reorderable tests of crates/cpui/tests/integration/pointer_dnd.rs.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 0.0

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    runner.run_frame(g_now)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.run_frame(g_now)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    runner.run_frame(g_now)
}

fn frame(ptr<core.app_runner_t> runner) {
    runner.run_frame(g_now)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

type task_t = struct {
    string name
    u64 key
}

type move_t = struct {
    int from
    int to
}

type tasks_app_t = struct {
    vec<task_t> tasks
    vec<move_t> moves
    f32 pointer_y
}

fn tasks_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tasks_app_t>
    var moved = ui.reorderable().w_fill().show(&s.tasks, fn(ptr<task_t> t):u64 {
        return t.key
    }, fn(ptr<core.ui_core_t> ui, ptr<task_t> t, ptr<core.ui_core_response_t> r) {
        ui.container_begin(ui.row().h_px(30.0))
        ui.text(t.name).show()
        ui.container_end()
    })
    if moved[0] { s.moves.push(move_t{from: moved[1], to: moved[2]}) }
}

fn tasks_app():tasks_app_t {
    var tasks = vec<task_t>.alloc(&ac.heap, task_t{name: ''}, 0)
    tasks.push(task_t{name: 'A', key: 1})
    tasks.push(task_t{name: 'B', key: 2})
    tasks.push(task_t{name: 'C', key: 3})
    tasks.push(task_t{name: 'D', key: 4})
    return tasks_app_t{tasks: tasks, moves: vec<move_t>.alloc(&ac.heap, move_t{}, 0)}
}

fn list_id():u64 {
    return core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_LIST, 0 as u32)
}

// The middle of the item showing `task`, by its key.
fn task(ptr<core.app_runner_t> runner, ptr<tasks_app_t> s, string name):(f32, f32) {
    var k = 0 as u64
    var i = 0
    for i < s.tasks.len() {
        if s.tasks[i].name == name { k = s.tasks[i].key }
        i += 1
    }
    var item = core.id_add(core.ui_core_with_str(list_id(), 'item'), k)
    var r = runner.ui.ctx.full_rect_of(item)
    return (r[1].x + r[1].w / 2.0, r[1].y + r[1].h / 2.0)
}

fn order_is(ptr<tasks_app_t> s, string expect):bool {
    if s.tasks.len() != expect.len() { return false }
    var i = 0
    for i < s.tasks.len() {
        var name = s.tasks[i].name
        if name.len() != 1 || name[0] != expect[i] { return false }
        i += 1
    }
    return true
}

fn moves_are(ptr<tasks_app_t> s, int from, int to):bool {
    return s.moves.len() == 1 && s.moves[0].from == from && s.moves[0].to == to
}

fn new_runner(ptr<tasks_app_t> s):core.app_runner_t {
    g_now = 0.0
    var app = core.app_runner_app_new(s as anyptr, tasks_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    return runner
}

fn retain_not(ptr<tasks_app_t> s, string name) {
    var out = vec<task_t>.alloc(&ac.heap, task_t{name: ''}, 0)
    var i = 0
    for i < s.tasks.len() {
        if s.tasks[i].name != name { out.push(s.tasks[i]) }
        i += 1
    }
    s.tasks = out
}

fn truncate(ptr<tasks_app_t> s, int n) {
    var out = vec<task_t>.alloc(&ac.heap, task_t{name: ''}, 0)
    var i = 0
    for i < n {
        out.push(s.tasks[i])
        i += 1
    }
    s.tasks = out
}

// An item dragged past the middle of the items after it takes their place when let go, not
// before; Escape puts it back, and carrying ends if the item is removed.
fn test_a_dragged_item_moves_past_the_middle_of_its_neighbors() {
    var s = tasks_app()
    var runner = new_runner(&s)
    var a = task(&runner, &s, 'A')
    press_at(&runner, a[0], a[1])
    // Its bottom passes the middles of B and C, not of D.
    move_to(&runner, a[0], a[1] + 50.0)
    frame(&runner)
    check(order_is(&s, 'ABCD'), 'moved only when let go')
    check(runner.ui.ctx.drags.has_drag, 'the item is carried')
    release_at(&runner, a[0], a[1] + 50.0)
    check(order_is(&s, 'BCAD') && moves_are(&s, 0, 2), 'let go past the middle of C: after C')

    a = task(&runner, &s, 'A')
    press_at(&runner, a[0], a[1])
    move_to(&runner, a[0], a[1] - 60.0)
    runner.push_key_down(core.KEY_ESCAPE)
    frame(&runner)
    runner.push_key_up(core.KEY_ESCAPE)
    release_at(&runner, a[0], a[1] - 60.0)
    check(order_is(&s, 'BCAD'), 'Escape puts the item back')

    // The application may remove the item it carries.
    var c = task(&runner, &s, 'C')
    press_at(&runner, c[0], c[1])
    move_to(&runner, c[0], c[1] + 40.0)
    retain_not(&s, 'C')
    frame(&runner)
    release_at(&runner, c[0], c[1] + 40.0)
    check(order_is(&s, 'BAD'), 'a removed item ends its carrying')
}

fn drop_at_end(ptr<core.app_runner_t> runner, ptr<tasks_app_t> s) {
    var a = task(runner, s, 'A')
    press_at(runner, a[0], a[1])
    move_to(runner, a[0], 200.0)
}

// A drop moves the item by its key to the slot at the release point, even when the list or its
// order changed before the release.
fn test_a_drop_follows_the_list_and_pointer_of_its_release_frame() {
    var s = tasks_app()
    var runner = new_runner(&s)
    drop_at_end(&runner, &s)
    truncate(&s, 2)
    release_at(&runner, 200.0, 200.0)
    check(order_is(&s, 'BA'), 'the list shrank before the release')

    var s2 = tasks_app()
    var runner2 = new_runner(&s2)
    drop_at_end(&runner2, &s2)
    var first = s2.tasks[0]
    s2.tasks[0] = s2.tasks[1]
    s2.tasks[1] = first
    release_at(&runner2, 200.0, 200.0)
    check(order_is(&s2, 'BCDA'), 'the order changed before the release')

    var s3 = tasks_app()
    var runner3 = new_runner(&s3)
    var a = task(&runner3, &s3, 'A')
    press_at(&runner3, a[0], a[1])
    move_to(&runner3, a[0], a[1] + 8.0)
    release_at(&runner3, a[0], 200.0)
    check(order_is(&s3, 'BCDA') && moves_are(&s3, 0, 3), 'the slot is where it is let go')
}

// Each item takes focus, Alt with an arrow moves it, and screen readers know its place.
fn test_alt_and_an_arrow_move_the_focused_item() {
    var s = tasks_app()
    var runner = new_runner(&s)
    var c = task(&runner, &s, 'C')
    click_at(&runner, c[0], c[1])
    runner.push_shortcut(core.shortcut_new_key(core.KEY_UP).alt(), false)
    runner.push_shortcut(core.shortcut_new_key(core.KEY_UP), false)
    runner.push_key_down(core.KEY_UP)
    frame(&runner)
    runner.push_key_up(core.KEY_UP)
    check(order_is(&s, 'ACBD') && moves_are(&s, 2, 1), 'Alt+Up moves the focused item up')
    var lid = list_id()
    var found = false
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        var a = runner.ui.ctx.access[i]
        if a.id == lid {
            found = a.role == core.ACCESS_ROLE_LIST && a.has_size_of_set && a.size_of_set == 4
            break
        }
        i -= 1
    }
    check(found, 'the list tells its size')
    var item = core.id_add(core.ui_core_with_str(lid, 'item'), 3 as u64)
    var placed = false
    i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        var a = runner.ui.ctx.access[i]
        if a.id == item {
            placed = a.role == core.ACCESS_ROLE_LIST_ITEM && a.has_position_in_set && a.position_in_set == 1
            break
        }
        i -= 1
    }
    check(placed, 'each item tells its place')
}

// move_item rotates the elements between.
fn test_move_item() {
    var s = tasks_app()
    var runner = new_runner(&s)
    // A drag of D to the top.
    var d = task(&runner, &s, 'D')
    press_at(&runner, d[0], d[1])
    move_to(&runner, d[0], 0.0)
    release_at(&runner, d[0], 0.0)
    check(order_is(&s, 'DABC') && moves_are(&s, 3, 0), 'moving back rotates right')
}

fn main() {
    test_a_dragged_item_moves_past_the_middle_of_its_neighbors()
    test_a_drop_follows_the_list_and_pointer_of_its_release_frame()
    test_alt_and_an_arrow_move_the_focused_item()
    test_move_item()
    println('ui_reorderable tests:', g_pass, 'passed,', g_fail, 'failed')
}
