import cpui.benchmark.bench
import cpui.src.core
import cpui.src.icons
import cpui.src.render as r

// Port of crates/cpui/tests/integration/tree.rs, through app_runner as cpui_test's Harness drives
// an app: a 400 × 300 window at scale 1, the theme's motion off, a press in one frame and the
// release in the next. Items found by role and name are the TreeItem records of the access tree.
// Values that are strings in Rust are numbers here, in the strings' order. The Kept test's
// collapsible section waits for the collapsible port. A last test runs cpui-bench's Files app, as
// benchmark/bench/tree_scene.x has it.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 0.0

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.001
    runner.run_frame(g_now)
}

fn window(core.app_runner_app_t app):core.app_runner_t {
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(app, 400.0, 300.0, theme)
    runner.start()
    frame(&runner)
    return runner
}

// The TreeItem named `label` that the last frame built, or one with id 0.
fn item_of(ptr<core.app_runner_t> runner, string label):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_TREE_ITEM && node.has_label && node.label == label { return node }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn shows(ptr<core.app_runner_t> runner, string label):bool {
    return item_of(runner, label).id != 0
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

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
    runner.push_pointer_up(x, y)
    frame(runner)
}

// Harness::click: the middle of the item.
fn click(ptr<core.app_runner_t> runner, string label) {
    var b = item_of(runner, label).bounds
    click_at(runner, b.x + b.w / 2.0, b.y + b.h / 2.0)
}

fn click_item(ptr<core.app_runner_t> runner, string label) {
    var b = item_of(runner, label).bounds
    click_at(runner, b.x + 60.0, b.y + b.h / 2.0)
}

fn click_arrow(ptr<core.app_runner_t> runner, string label) {
    var b = item_of(runner, label).bounds
    click_at(runner, b.x + 12.0, b.y + b.h / 2.0)
}

fn secondary_click(ptr<core.app_runner_t> runner, string label) {
    var b = item_of(runner, label).bounds
    runner.push_pointer_move(b.x + b.w / 2.0, b.y + b.h / 2.0)
    runner.ui.ctx.input.secondary = true
    frame(runner)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.ui.ctx.input.push_key(k)
    frame(runner)
}

fn hold_shift(ptr<core.app_runner_t> runner, bool held) {
    runner.ui.ctx.input.shift = held
}

fn hold_command(ptr<core.app_runner_t> runner, bool held) {
    runner.ui.ctx.input.command = held
}

// ---------------------------------------------------------------------------
// Files
// ---------------------------------------------------------------------------

const SRC = 1
const MAIN = 2
const LIB = 3
const README = 4
const NEW = 5

type files_t:core.app_t = struct {
    core.tree_option_t selected
    // Inserts an item before `src`: open state follows values, not positions.
    bool extra
    int changes
    u64 opened
    // Items declared this pass.
    [u64; 8] built
    int built_len
}

fn files_t.leaf(*self, ptr<core.tree_ui_t> tree, int value, string label) {
    self.built[self.built_len] = value as u64
    self.built_len += 1
    var r = tree.item(value as u64, label).show()
    if r.changed { self.changes += 1 }
    if r.submitted { self.opened = value as u64 }
}

pub fn files_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.built_len = 0
    ui.column().p(10.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.tree_view(&self.selected).children(fn(ptr<core.tree_ui_t> tree) {
            if self.extra { self.leaf(tree, NEW, 'new.txt') }
            var r = tree.item(SRC as u64, 'src').children(fn(ptr<core.tree_ui_t> tree) {
                self.leaf(tree, MAIN, 'main.rs')
                self.leaf(tree, LIB, 'lib.rs')
            })
            if r.changed { self.changes += 1 }
            self.leaf(tree, README, 'README.md')
        })
    })
}

// Whether the leaves declared last are `a`, `b`, `c` and `d`, the first `n` of them.
fn built_is(ptr<files_t> f, int n, int a, int b, int c, int d):bool {
    if f.built_len != n { return false }
    [int; 4] want = [a, b, c, d]
    var i = 0
    for i < n {
        if f.built[i] != want[i] as u64 { return false }
        i += 1
    }
    return true
}

fn selected_is(core.tree_option_t s, int value):bool {
    return s.has && s.value == value as u64
}

fn clicking_selects_and_the_arrow_expands() {
    var app = files_t{}
    var runner = window(core.app_runner_app_for(&app))
    check(built_is(&app, 1, README, 0, 0, 0), 'children are not declared while collapsed')
    click_item(&runner, 'src')
    check(selected_is(app.selected, SRC) && app.changes == 1, 'a click selects')
    check(built_is(&app, 1, README, 0, 0, 0), 'clicking the label selects without expanding')
    click_arrow(&runner, 'src')
    check(built_is(&app, 3, MAIN, LIB, README, 0), 'the arrow expands')
    check(selected_is(app.selected, SRC), 'clicking the arrow keeps the selection')
    click_item(&runner, 'lib.rs')
    check(selected_is(app.selected, LIB) && app.changes == 2, 'a click selects a child')
    click_item(&runner, 'lib.rs')
    check(app.changes == 2, 'clicking the selected item changes nothing')
}

fn double_click_toggles_a_branch_and_activates_an_item() {
    var app = files_t{}
    var runner = window(core.app_runner_app_for(&app))
    click_item(&runner, 'src')
    click_item(&runner, 'src')
    check(built_is(&app, 3, MAIN, LIB, README, 0), 'a double click toggles a branch')
    click_item(&runner, 'README.md')
    click_item(&runner, 'README.md')
    check(app.opened == README as u64, 'a double click activates an item')
}

fn expansion_follows_the_value_not_the_position() {
    var app = files_t{}
    var runner = window(core.app_runner_app_for(&app))
    click_arrow(&runner, 'src')
    check(built_is(&app, 3, MAIN, LIB, README, 0), 'the arrow opens src')
    app.extra = true
    frame(&runner)
    check(built_is(&app, 4, NEW, MAIN, LIB, README), 'expansion follows the value, not the position')
}

fn arrow_keys_follow_the_tree_pattern() {
    var app = files_t{}
    var runner = window(core.app_runner_app_for(&app))
    click_item(&runner, 'src')
    key(&runner, core.KEY_RIGHT)
    check(built_is(&app, 3, MAIN, LIB, README, 0) && selected_is(app.selected, SRC), 'Right expands a closed branch')
    key(&runner, core.KEY_RIGHT)
    check(selected_is(app.selected, MAIN), 'Right enters the first child')
    key(&runner, core.KEY_DOWN)
    check(selected_is(app.selected, LIB), 'Down selects the next row')
    key(&runner, core.KEY_END)
    check(selected_is(app.selected, README), 'End selects the last row')
    key(&runner, core.KEY_UP)
    check(selected_is(app.selected, LIB), 'Up selects the row before')
    key(&runner, core.KEY_LEFT)
    check(selected_is(app.selected, SRC), 'Left goes to the parent')
    key(&runner, core.KEY_LEFT)
    check(built_is(&app, 1, README, 0, 0, 0), 'Left collapses an open branch')
    key(&runner, core.KEY_HOME)
    check(selected_is(app.selected, SRC), 'Home selects the first row')
    key(&runner, core.KEY_DOWN)
    key(&runner, core.KEY_ENTER)
    check(app.opened == README as u64, 'Enter activates')
}

fn assistive_technology_sees_levels_selection_and_expansion() {
    var app = files_t{}
    var runner = window(core.app_runner_app_for(&app))
    click_arrow(&runner, 'src')
    click_item(&runner, 'main.rs')
    var src = item_of(&runner, 'src')
    check(src.has_expanded && src.expanded, 'an open branch reports it is expanded')
    check(src.has_level && src.level == 0 && src.has_selected && !src.selected, 'a top item is at level 0, unselected')
    var main = item_of(&runner, 'main.rs')
    check(main.has_level && main.level == 1 && main.has_selected && main.selected, 'a child is at level 1, selected')
    check(!main.has_expanded, 'an item without children reports no expanded state')
    check(count_role(&runner, core.ACCESS_ROLE_TREE) == 1, 'one Tree')
}

// ---------------------------------------------------------------------------
// Long: a hundred folders of a hundred files in a scroll area; the first folder starts open.
// ---------------------------------------------------------------------------

// The value (f, None), or (f, Some(i)) for i at least 0, in their order.
fn long_key(int f, int i):u64 {
    return ((f as u64) << 32) | ((i + 1) as u64)
}

fn long_folder(ptr<core.tree_ui_t> tree, int f):core.tree_item_t {
    var start = tree.ui.text_mark()
    tree.ui.write_str('Folder ')
    tree.ui.write_int(f)
    return tree.item_written(long_key(f, -1), start)
}

type long_t:core.app_t = struct {
    core.tree_option_t selected
}

pub fn long_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(10.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.scroll().h_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.tree_view(&self.selected).children(fn(ptr<core.tree_ui_t> tree) {
                var f = 0
                for f < 100 {
                    var folder = long_folder(tree, f)
                    folder.default_open(f == 0).children(fn(ptr<core.tree_ui_t> tree) {
                        var i = 0
                        for i < 100 {
                            var start = tree.ui.text_mark()
                            tree.ui.write_str('File ')
                            tree.ui.write_int(f)
                            tree.ui.write_str('.')
                            tree.ui.write_int(i)
                            tree.item_written(long_key(f, i), start).show()
                            i += 1
                        }
                    })
                    f += 1
                }
            })
        })
    })
}

// Whether `label` is built and inside the scroll area.
fn in_view(ptr<core.app_runner_t> runner, string label):bool {
    var item = item_of(runner, label)
    return item.id != 0 && item.bounds.y >= 10.0 && item.bounds.y + item.bounds.h <= 210.0
}

fn a_long_tree_builds_only_the_rows_near_view() {
    var app = long_t{}
    var runner = window(core.app_runner_app_for(&app))
    var built = count_role(&runner, core.ACCESS_ROLE_TREE_ITEM)
    check(in_view(&runner, 'Folder 0') && in_view(&runner, 'File 0.0'), 'the first rows are in view')
    check(built < 60, 'a long tree builds only the rows near view')
    check(runner.ui.ctx.tree_lines.len() == 200, 'every row of the open folder and every folder is declared')

    // One frame scrolls to the end, and the rows there are built in it.
    runner.push_pointer_move(40.0, 100.0)
    runner.ui.ctx.input.scroll = 1000000000.0
    frame(&runner)
    check(in_view(&runner, 'Folder 99'), 'one frame scrolls to the end and builds the rows there')
    check(count_role(&runner, core.ACCESS_ROLE_TREE_ITEM) < 60, 'the end builds only the rows near view')
}

fn the_keyboard_reaches_rows_that_were_not_built() {
    var app = long_t{}
    var runner = window(core.app_runner_app_for(&app))
    click(&runner, 'File 0.1')
    key(&runner, core.KEY_END)
    check(app.selected.has && app.selected.value == long_key(99, -1), 'End selects the last row, not built')
    check(in_view(&runner, 'Folder 99'), 'the focused row is built and scrolled to')
    key(&runner, core.KEY_HOME)
    check(app.selected.has && app.selected.value == long_key(0, -1), 'Home selects the first row')
    check(in_view(&runner, 'Folder 0'), 'the first row is scrolled to')
}

// ---------------------------------------------------------------------------
// MultiFiles
// ---------------------------------------------------------------------------

const CARGO = 1
const M_README = 2
const HIDDEN = 3
const M_LIB = 4
const M_MAIN = 5
const M_SRC = 6

type multi_t:core.app_t = struct {
    core.tree_option_t last
    core.tree_set_t picked
    int changes
}

fn multi_t.count(*self, core.ui_core_response_t r) {
    if r.changed { self.changes += 1 }
}

pub fn multi_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(10.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.tree_view(&self.last).selection(&self.picked).children(fn(ptr<core.tree_ui_t> tree) {
            var r = tree.item(M_SRC as u64, 'src').default_open(true).children(fn(ptr<core.tree_ui_t> tree) {
                self.count(tree.item(M_MAIN as u64, 'main.rs').show())
                self.count(tree.item(M_LIB as u64, 'lib.rs').show())
            })
            self.count(r)
            self.count(tree.item(CARGO as u64, 'Cargo.toml').show())
            self.count(tree.item(M_README as u64, 'README.md').show())
        })
    })
}

fn multi_click(ptr<core.app_runner_t> runner, string label, bool command, bool shift) {
    hold_command(runner, command)
    hold_shift(runner, shift)
    click(runner, label)
    hold_command(runner, false)
    hold_shift(runner, false)
}

// Whether `set` holds the first `n` of a, b, c, d and e, given in order.
fn set_is(ptr<core.tree_set_t> set, int n, int a, int b, int c, int d, int e):bool {
    if set.len() != n { return false }
    [int; 5] want = [a, b, c, d, e]
    var i = 0
    for i < n {
        if set.items[i] != want[i] as u64 { return false }
        i += 1
    }
    return true
}

fn multi_select_clicks_toggle_with_command_and_extend_with_shift() {
    // An item no row shows, as in a closed branch, leaves the selection on a click.
    var app = multi_t{picked: core.tree_set_new()}
    app.picked.insert(HIDDEN as u64)
    var runner = window(core.app_runner_app_for(&app))
    // Display order: src, main.rs, lib.rs, Cargo.toml, README.md.
    multi_click(&runner, 'main.rs', false, false)
    check(set_is(&app.picked, 1, M_MAIN, 0, 0, 0, 0) && selected_is(app.last, M_MAIN), 'a click selects only the item')

    // Command-click toggles another item on, then off.
    multi_click(&runner, 'Cargo.toml', true, false)
    check(set_is(&app.picked, 2, CARGO, M_MAIN, 0, 0, 0), 'Command-click toggles an item on')
    multi_click(&runner, 'Cargo.toml', true, false)
    check(set_is(&app.picked, 1, M_MAIN, 0, 0, 0, 0), 'Command-click toggles it off')

    // Shift-click extends from the last non-Shift anchor (Cargo.toml) down to README.md, and
    // replaces the rest.
    app.picked.insert(HIDDEN as u64)
    multi_click(&runner, 'README.md', false, true)
    check(set_is(&app.picked, 2, CARGO, M_README, 0, 0, 0), 'Shift-click extends from the anchor and replaces the rest')
    // Shift-click above the anchor selects upward from Cargo.toml to src.
    multi_click(&runner, 'src', false, true)
    check(set_is(&app.picked, 4, CARGO, M_LIB, M_MAIN, M_SRC, 0), 'Shift-click above the anchor selects upward')
    var lib = item_of(&runner, 'lib.rs')
    check(lib.has_selected && lib.selected, 'a row in the range is described as selected')
    var readme = item_of(&runner, 'README.md')
    check(readme.has_selected && !readme.selected, 'a row out of the range is described as unselected')

    // Plain click collapses back to one item.
    multi_click(&runner, 'README.md', false, false)
    check(set_is(&app.picked, 1, M_README, 0, 0, 0, 0) && selected_is(app.last, M_README), 'a plain click collapses back to one item')
}

fn multi_select_keyboard_extends_selects_all_and_keeps_one_tab_stop() {
    var app = multi_t{picked: core.tree_set_new()}
    var runner = window(core.app_runner_app_for(&app))
    multi_click(&runner, 'main.rs', false, false)
    hold_shift(&runner, true)
    key(&runner, core.KEY_DOWN)
    key(&runner, core.KEY_DOWN)
    check(set_is(&app.picked, 3, CARGO, M_LIB, M_MAIN, 0, 0) && selected_is(app.last, CARGO), 'Shift + Down extends the selection')
    key(&runner, core.KEY_UP)
    check(set_is(&app.picked, 2, M_LIB, M_MAIN, 0, 0, 0) && selected_is(app.last, M_LIB), 'Shift + Up takes it back')
    hold_shift(&runner, false)

    // Plain arrow collapses back to one item.
    key(&runner, core.KEY_DOWN)
    check(set_is(&app.picked, 1, CARGO, 0, 0, 0, 0), 'a plain arrow collapses back to one item')

    // Command + A selects all visible items; repeating it reports no change.
    key(&runner, core.KEY_SELECT_ALL)
    check(set_is(&app.picked, 5, CARGO, M_README, M_LIB, M_MAIN, M_SRC), 'Command + A selects all visible items')
    var changes = app.changes
    key(&runner, core.KEY_SELECT_ALL)
    frame(&runner)
    check(app.changes == changes, 'repeating Command + A reports no change')

    // Only one item in the tree stays a Tab stop even with 5 items selected.
    click_at(&runner, 290.0, 290.0)
    key(&runner, core.KEY_TAB)
    var first_focus = runner.ui.ctx.focus.focus
    key(&runner, core.KEY_TAB)
    var second_focus = runner.ui.ctx.focus.focus
    check(runner.ui.ctx.focus.focus_set && first_focus == second_focus, 'Tab wraps over the single stop instead of stepping through every selected item')
}

fn multi_select_secondary_click_preserves_existing_selection() {
    var app = multi_t{picked: core.tree_set_new()}
    var runner = window(core.app_runner_app_for(&app))
    multi_click(&runner, 'src', false, false)
    multi_click(&runner, 'lib.rs', false, true)
    check(set_is(&app.picked, 3, M_LIB, M_MAIN, M_SRC, 0, 0), 'Shift-click selects a range')

    // Right-clicking an item already inside the selection keeps all three selected.
    secondary_click(&runner, 'main.rs')
    check(set_is(&app.picked, 3, M_LIB, M_MAIN, M_SRC, 0, 0), 'a secondary click inside the selection keeps it')

    // Right-clicking outside the selection selects only that item.
    secondary_click(&runner, 'README.md')
    check(set_is(&app.picked, 1, M_README, 0, 0, 0, 0) && selected_is(app.last, M_README), 'a secondary click outside the selection selects only that item')
}

type long_multi_t:core.app_t = struct {
    core.tree_option_t last
    core.tree_set_t picked
}

pub fn long_multi_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(10.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.scroll().h_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.tree_view(&self.last).selection(&self.picked).children(fn(ptr<core.tree_ui_t> tree) {
                var f = 0
                for f < 40 {
                    long_folder(tree, f).show()
                    f += 1
                }
            })
        })
    })
}

fn multi_select_reaches_culled_rows_in_a_long_tree() {
    var app = long_multi_t{picked: core.tree_set_new()}
    var runner = window(core.app_runner_app_for(&app))
    click(&runner, 'Folder 1')
    hold_shift(&runner, true)
    key(&runner, core.KEY_END)
    hold_shift(&runner, false)
    check(app.picked.len() == 39 && app.picked.contains(long_key(1, -1)) && app.picked.contains(long_key(39, -1)) && !app.picked.contains(long_key(0, -1)), 'Shift + End selects rows not built')
    key(&runner, core.KEY_SELECT_ALL)
    check(app.picked.len() == 40, 'Command + A selects rows not built')
}

// ---------------------------------------------------------------------------
// Kept: the app keeps what is expanded.
// ---------------------------------------------------------------------------

type kept_t:core.app_t = struct {
    core.tree_option_t selected
    core.tree_set_t folders
}

pub fn kept_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var tree = ui.tree_view(&self.selected).expanded(&self.folders)
    tree.children(fn(ptr<core.tree_ui_t> tree) {
        tree.item(1, 'src').children(fn(ptr<core.tree_ui_t> tree) {
            tree.item(2, 'main.rs').show()
        })
    })
}

fn the_app_keeps_and_changes_what_is_expanded() {
    var app = kept_t{folders: core.tree_set_new()}
    var runner = window(core.app_runner_app_for(&app))
    // Right opens the folder.
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_RIGHT)
    check(app.folders.contains(1), 'Right opens the folder in the set of the app')
    check(shows(&runner, 'main.rs'), 'the open folder shows its child')
    app.folders.clear()
    frame(&runner)
    frame(&runner)
    check(!shows(&runner, 'main.rs'), 'the app closes the folder')
}

// ---------------------------------------------------------------------------
// Deep: a folder in a folder in a folder.
// ---------------------------------------------------------------------------

type deep_t:core.app_t = struct {
    core.tree_option_t selected
}

pub fn deep_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.tree_view(&self.selected).children(fn(ptr<core.tree_ui_t> tree) {
        tree.item(1, 'a').children(fn(ptr<core.tree_ui_t> tree) {
            tree.item(2, 'b').children(fn(ptr<core.tree_ui_t> tree) {
                tree.item(3, 'c').show()
            })
        })
    })
}

fn turn(ptr<core.app_runner_t> runner, string label, int k) {
    click(runner, label)
    key(runner, k)
    frame(runner)
}

fn a_branch_inside_a_closed_one_is_as_open_as_it_was() {
    var app = deep_t{}
    var runner = window(core.app_runner_app_for(&app))
    turn(&runner, 'a', core.KEY_RIGHT)
    turn(&runner, 'b', core.KEY_RIGHT)
    check(shows(&runner, 'c'), 'opened branches show their children')
    turn(&runner, 'a', core.KEY_LEFT)
    check(!shows(&runner, 'b'), 'a closed branch hides its children')
    turn(&runner, 'a', core.KEY_RIGHT)
    check(shows(&runner, 'c'), 'b is open as it was left')
}

// ---------------------------------------------------------------------------
// TreeItem::icon
// ---------------------------------------------------------------------------

type icons_t:core.app_t = struct {
    core.tree_option_t selected
}

pub fn icons_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.tree_view(&self.selected).children(fn(ptr<core.tree_ui_t> tree) {
        tree.item(1, 'src').icon(core.icon_named(icons.ICON_FOLDER)).default_open(true).children(fn(ptr<core.tree_ui_t> tree) {
            tree.item(2, 'main.rs').icon(core.icon_named(icons.ICON_FILE)).show()
            tree.item(3, 'notes').show()
        })
    })
}

fn icon_named_in_draws(ptr<core.app_runner_t> runner, int name):int {
    var n = 0
    var i = 0
    for i < runner.ui.draw_cmds.len() {
        if runner.ui.draw_cmds[i].kind == core.UI_DRAW_ICON && runner.ui.draw_cmds[i].text.start == name as u32 { n += 1 }
        i += 1
    }
    return n
}

fn an_item_shows_its_icon_before_the_label() {
    var app = icons_t{}
    var runner = window(core.app_runner_app_for(&app))
    check(icon_named_in_draws(&runner, icons.ICON_FOLDER) == 1 && icon_named_in_draws(&runner, icons.ICON_FILE) == 1, 'each item with an icon draws it once')
    var src = item_of(&runner, 'src')
    var notes = item_of(&runner, 'notes')
    check(src.id != 0 && notes.id != 0 && notes.bounds.y > src.bounds.y, 'items with and without icons are rows')
}

// ---------------------------------------------------------------------------
// cpui-bench's Files app (benchmark/bench/tree_scene.x, Files::ui): 10,100 items declared in every frame
// inside a scroll area that fills the window, drawn at 2x.
// ---------------------------------------------------------------------------

fn buffers_equal(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn count_built(ptr<core.ui_core_t> ui):int {
    var n = 0
    var i = 0
    for i < ui.ctx.access.len() {
        if ui.ctx.access[i].role == core.ACCESS_ROLE_TREE_ITEM { n += 1 }
        i += 1
    }
    return n
}

fn the_bench_files_tree_culls_scrolls_and_repaints_exactly() {
    var app = bench.bench_tree_state_new(600.0)
    var target = core.offscreen_new(800.0, 600.0, 2.0)
    // Motion off, as the Harness has it: the frame drawn again shows the same hover and bar.
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 800.0, 600.0, theme)
    runner.start()
    target.frame(&runner, 0.0)
    target.frame(&runner, 0.008)
    check(runner.last_build_ok && runner.ui.ctx.tree_lines.len() == 10100, 'Files declares 100 folders and 10,000 files')
    var built = count_built(&runner.ui)
    check(built > 20 && built < 60, 'Files builds only the rows near view')
    check(shows(&runner, '文件夹 0') && shows(&runner, 'file-0-0.rs') && shows(&runner, 'file-0-12.rs'), 'Files labels its folders and files as format_args! does')
    var report = bench.bench_tree_report(&runner.ui)
    check(report.declared == 10100 && report.built == built && report.first_row == 0 && report.end_row == built, 'the bench report reads the rows built')
    target.frame(&runner, 0.016)
    target.frame(&runner, 0.032)
    check(target.target.last_skipped, 'an idle frame of Files skips painting')

    runner.push_pointer_move(300.0, 300.0)
    runner.ui.ctx.input.scroll = 3000.0
    target.frame(&runner, 0.048)
    var offset = 0.0 as f32
    if runner.ui.scroll_areas.len() > 0 { offset = runner.ui.scroll_offset(runner.ui.scroll_areas[0].id) }
    var moved = count_built(&runner.ui)
    // A window above and below the view: 1,800 pixels of rows, and the first row, the Tab stop.
    if target.target.last_skipped || !(offset > 0.0) || moved >= 70 { println('scrolled: skipped', target.target.last_skipped, 'offset', offset, 'built', moved) }
    check(!target.target.last_skipped && offset > 0.0 && moved < 70, 'a wheel scroll moves Files and builds the rows now near view')
    var inc_copy = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.064)
    check(buffers_equal(inc_copy.pixels, target.target.pixels), 'the scrolled frame matches a full redraw byte for byte')
}

fn main() {
    clicking_selects_and_the_arrow_expands()
    double_click_toggles_a_branch_and_activates_an_item()
    expansion_follows_the_value_not_the_position()
    arrow_keys_follow_the_tree_pattern()
    assistive_technology_sees_levels_selection_and_expansion()
    a_long_tree_builds_only_the_rows_near_view()
    the_keyboard_reaches_rows_that_were_not_built()
    multi_select_clicks_toggle_with_command_and_extend_with_shift()
    multi_select_keyboard_extends_selects_all_and_keeps_one_tab_stop()
    multi_select_secondary_click_preserves_existing_selection()
    multi_select_reaches_culled_rows_in_a_long_tree()
    the_app_keeps_and_changes_what_is_expanded()
    a_branch_inside_a_closed_one_is_as_open_as_it_was()
    an_item_shows_its_icon_before_the_label()
    the_bench_files_tree_culls_scrolls_and_repaints_exactly()
    println('ui_tree tests:', g_pass, 'passed,', g_fail, 'failed')
}
