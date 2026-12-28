// Ui::select (crates/cpui/src/ui/select.rs): cpui's tests/integration/select.rs, the select cases
// of popups.rs, controls.rs and access.rs, and the doc examples, driven through a real offscreen
// window as cpui_test's Harness drives them (motion off).
import allocator as ac
import libc
import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0

// ---------------------------------------------------------------------------
// The harness
// ---------------------------------------------------------------------------

fn theme():core.theme_t {
    var t = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    t.motion = 0.0
    return t
}

fn frame(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target) {
    g_now += 0.016
    target.frame(runner, g_now)
}

fn press_at(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner, target)
}

fn release_at(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_up(x, y)
    frame(runner, target)
}

fn move_to(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    frame(runner, target)
}

fn click_at(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 y) {
    press_at(runner, target, x, y)
    release_at(runner, target, x, y)
}

fn key(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, int k) {
    runner.push_key_down(k)
    frame(runner, target)
    runner.push_key_up(k)
    frame(runner, target)
}

fn scroll_at(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 y, f32 dy) {
    runner.push_pointer_move(x, y)
    runner.push_scroll(dy, 0.0, false)
    frame(runner, target)
}

// The last record of `role` this frame, as harness.only(role) finds it.
fn only(ptr<core.app_runner_t> runner, int role):core.access_t {
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        if runner.ui.ctx.access[i].role == role { return runner.ui.ctx.access[i] }
        i -= 1
    }
    return core.access_t{}
}

fn rect_of(ptr<core.app_runner_t> runner, u64 id):r.rect_t {
    var found = runner.ui.ctx.full_rect_of(id)
    return found[1]
}

fn center(r.rect_t rect):(f32, f32) {
    return (rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

fn name_is(ptr<core.app_runner_t> runner, core.access_t a, string name):bool {
    var text = runner.ui.text_slice(a.label)
    var same = text == name
    text.deinit()
    return same
}

// How many options are built, as harness.all(Role::ListBoxOption) counts them.
fn listed(ptr<core.app_runner_t> runner):int {
    var n = 0
    var i = 0
    for i < runner.ui.ctx.access.len() {
        if runner.ui.ctx.access[i].role == core.ACCESS_ROLE_LIST_BOX_OPTION { n += 1 }
        i += 1
    }
    return n
}

// The option named `name`, as harness.get(Role::ListBoxOption, name) finds it.
fn option(ptr<core.app_runner_t> runner, string name):core.access_t {
    var i = 0
    for i < runner.ui.ctx.access.len() {
        var a = runner.ui.ctx.access[i]
        if a.role == core.ACCESS_ROLE_LIST_BOX_OPTION && name_is(runner, a, name) { return a }
        i += 1
    }
    return core.access_t{}
}

fn has_option(ptr<core.app_runner_t> runner, string name):bool {
    return option(runner, name).role == core.ACCESS_ROLE_LIST_BOX_OPTION
}

fn int_text(string prefix, int n):string {
    [u8; 24] digits = []
    var at = 24
    var v = n
    for true {
        at -= 1
        digits[at] = (48 + v % 10) as u8
        v = v / 10
        if v == 0 { break }
    }
    var len = prefix.len() + 24 - at
    var buf = vec<u8>.alloc(&ac.heap, 0, len + 1)
    if prefix.len() > 0 { libc.memmove(&buf[0] as anyptr, prefix.ref(), prefix.len() as u64) }
    libc.memmove(&buf[prefix.len()] as anyptr, &digits[at] as anyptr, (24 - at) as u64)
    return string.alloc(&ac.heap, &buf[0] as anyptr, len)
}

fn options_of(string a, string b, string c):vec<core.select_option_t> {
    var o = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    o.push(core.select_option(0, a))
    o.push(core.select_option(1, b))
    if c.len() > 0 { o.push(core.select_option(2, c)) }
    return o
}

fn ints1(int a):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    v.push(a)
    return v
}

// ---------------------------------------------------------------------------
// tests/integration/select.rs
// ---------------------------------------------------------------------------

// A select of a thousand options.
pub type thousand_t:core.app_t = struct {
    int selected
    vec<core.select_option_t> options
}

fn thousand(int selected):thousand_t {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    var i = 0
    for i < 1000 {
        options.push(core.select_option(i, int_text('Option ', i)))
        i += 1
    }
    return thousand_t{selected: selected, options: options}
}

pub fn thousand_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.select_box(&self.selected, self.options).w(core.sizing_fixed(200.0)).show()
    })
}

fn test_a_long_select_builds_the_options_near_view_and_its_ends() {
    var app = thousand(500)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    var c = center(rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id))
    click_at(&runner, &target, c[0], c[1])
    var n = listed(&runner)
    check(n > 0 && n < 60, 'a long select builds fewer than 60 options')
    check(has_option(&runner, 'Option 0') && has_option(&runner, 'Option 1'), 'the first options are built')
    check(has_option(&runner, 'Option 500') && has_option(&runner, 'Option 999'), 'the chosen and the last options are built')
    // Up from the first option wraps to the last.
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_UP)
    key(&runner, &target, core.KEY_ENTER)
    check(app.selected == 999, 'Up from the first option wraps to the last')
}

fn test_scrolling_a_long_select_builds_the_options_it_reaches() {
    var app = thousand(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    var field = rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id)
    var c = center(field)
    click_at(&runner, &target, c[0], c[1])
    scroll_at(&runner, &target, field.x + 20.0, field.bottom() + 40.0, 20.0 * 28.0 * 10.0)
    var n = listed(&runner)
    check(n > 0 && n < 60, 'a scrolled select builds fewer than 60 options')
    check(has_option(&runner, 'Option 210'), 'scrolling builds the options it reaches')
}

fn test_a_press_opens_the_select_and_letting_go_on_an_option_chooses_it() {
    var app = thousand(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    var c = center(rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id))
    press_at(&runner, &target, c[0], c[1])
    check(listed(&runner) > 0, 'open while the button is held')
    var o = center(rect_of(&runner, option(&runner, 'Option 3').id))
    move_to(&runner, &target, o[0], o[1])
    release_at(&runner, &target, o[0], o[1])
    check(app.selected == 3, 'letting go on an option chooses it')
    check(listed(&runner) == 0, 'the list closes')
}

// A select as wide as its options, whose labels the test changes.
pub type labels_t:core.app_t = struct {
    int selected
    vec<core.select_option_t> labels
}

pub fn labels_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.select_box(&self.selected, self.labels).show()
    })
}

fn test_the_width_follows_the_labels_as_they_change() {
    var app = labels_t{selected: 0, labels: options_of('Tea', 'Milk', '')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    frame(&runner, &target)
    var narrow = rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id).w
    check(narrow > 40.0, 'the select is as wide as its options')
    app.labels[1].label = 'Milk with a long description'
    frame(&runner, &target)
    frame(&runner, &target)
    var wide = rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id).w
    check(wide > narrow + 50.0, 'the width follows the labels as they change')
}

fn scroll_list(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 rows) {
    var field = rect_of(runner, only(runner, core.ACCESS_ROLE_COMBO_BOX).id)
    scroll_at(runner, target, field.x + 20.0, field.bottom() + 40.0, rows * 28.0)
}

fn test_the_focused_option_keeps_its_place_when_scrolled_out_of_view() {
    var app = thousand(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    var c = center(rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id))
    click_at(&runner, &target, c[0], c[1])
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_DOWN)
    scroll_list(&runner, &target, 400.0)
    // The next option, not the first one near view.
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_ENTER)
    check(app.selected == 2, 'Down goes to the option after the focused one out of view')

    c = center(rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id))
    click_at(&runner, &target, c[0], c[1])
    key(&runner, &target, core.KEY_DOWN)
    scroll_list(&runner, &target, 400.0)
    key(&runner, &target, core.KEY_ENTER)
    check(app.selected == 0, 'Enter chooses the focused option out of view')
}

fn test_assistive_technology_hears_how_many_options_there_are() {
    var app = thousand(500)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    var c = center(rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id))
    click_at(&runner, &target, c[0], c[1])
    var list = only(&runner, core.ACCESS_ROLE_LIST_BOX)
    check(list.has_size_of_set && list.size_of_set == 1000, 'the list box has 1000 options')
    var o = option(&runner, 'Option 500')
    check(o.has_position_in_set && o.position_in_set == 500, 'an option has its place among all')
    var field = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(field.has_expanded && field.expanded && name_value_is(&runner, field, 'Option 500'), 'the field is expanded and holds the chosen option')
}

fn name_value_is(ptr<core.app_runner_t> runner, core.access_t a, string value):bool {
    var text = runner.ui.text_slice(a.value)
    var same = text == value
    text.deinit()
    return same
}

// A select with its middle choice disabled.
pub type locked_t:core.app_t = struct {
    int pick
    vec<core.select_option_t> all
}

pub fn locked_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.select_box(&self.pick, self.all).disabled_options(ints1(1)).show()
}

fn test_disabled_choices_are_passed_over() {
    var app = locked_t{pick: 0, all: options_of('甲', '乙', '丙')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    key(&runner, &target, core.KEY_TAB)
    key(&runner, &target, core.KEY_DOWN)
    check(app.pick == 2, 'Down passes over the disabled option')
    key(&runner, &target, core.KEY_UP)
    check(app.pick == 0, 'Up passes over it too')
    // Open, the disabled option is dimmed and is no menu item.
    key(&runner, &target, core.KEY_ENTER)
    var o = option(&runner, '乙')
    check(o.role == core.ACCESS_ROLE_LIST_BOX_OPTION && o.disabled, 'the disabled option is described as disabled')
    check(runner.ui.ctx.focus.menu_items.len() == 2, 'the disabled option is no menu item')
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_ENTER)
    check(app.pick == 2, 'the arrows in the list pass over the disabled option')
}

// ---------------------------------------------------------------------------
// tests/integration/popups.rs select_opens_a_menu_and_picks_an_option
// ---------------------------------------------------------------------------

pub type choose_t:core.app_t = struct {
    int selected
    int changed
    vec<core.select_option_t> options
}

pub fn choose_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        if ui.select_box(&self.selected, self.options).changed() { self.changed += 1 }
    })
}

fn test_select_opens_a_menu_and_picks_an_option() {
    var app = choose_t{selected: 2, options: options_of('苹果', '香蕉', '很长很长的橙子')}
    var target = core.offscreen_new(600.0, 400.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 600.0, 400.0, theme())
    runner.start()
    frame(&runner, &target)
    frame(&runner, &target)
    var field = rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id)
    check(field.w > 100.0, 'the width follows the longest option')
    var c = center(field)
    click_at(&runner, &target, c[0], c[1])
    // The first item touches the menu's top edge.
    var fx = field.x + 20.0
    var fy = field.bottom() + 4.0 + 1.0 + 4.0 + 6.0
    click_at(&runner, &target, fx, fy)
    check(app.selected == 0 && app.changed == 1, 'clicking the first option chooses it')
    var again = rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).id)
    check(again.x == field.x && again.y == field.y && again.w == field.w && again.h == field.h, 'the width stays when the selection changes')
    click_at(&runner, &target, fx, fy)
    check(app.selected == 0, 'a click where the closed list was chooses nothing')
    click_at(&runner, &target, c[0], c[1])
    key(&runner, &target, core.KEY_ESCAPE)
    click_at(&runner, &target, fx, fy)
    check(app.selected == 0 && app.changed == 1, 'Escape closes the list')
}

// ---------------------------------------------------------------------------
// tests/integration/controls.rs: w_fill, and a disabled scope
// ---------------------------------------------------------------------------

pub type filled_t:core.app_t = struct {
    int choice
    f32 width
    vec<core.select_option_t> options
}

pub fn filled_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(300.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var field = ui.select_box(&self.choice, self.options).w_fill().response()
        self.width = field.rect().w
    })
}

fn test_w_fill_makes_the_select_take_the_container_width() {
    var app = filled_t{options: options_of('甲', '乙', '')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    frame(&runner, &target)
    check(app.width == 300.0, 'w_fill takes the container width')
}

pub type scope_t:core.app_t = struct {
    int fruit
    bool off
    vec<core.select_option_t> options
}

pub fn scope_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).disabled(self.off).children(fn(ptr<core.ui_core_t> ui) {
        ui.select_box(&self.fruit, self.options).show()
    })
}

fn test_a_disabled_scope_ignores_pointer_and_keyboard() {
    var app = scope_t{off: true, options: options_of('苹果', '香蕉', '')}
    var target = core.offscreen_new(400.0, 500.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 500.0, theme())
    runner.start()
    frame(&runner, &target)
    var field = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(field.disabled, 'the select in a disabled scope is marked disabled')
    // Its node's bounds: a disabled widget takes no pointer, so it has no rect of its own.
    var c = center(runner.ui.tree.nodes[field.node as int].rect)
    check(c[0] > 20.0 && c[1] > 20.0, 'the disabled select is laid out')
    click_at(&runner, &target, c[0], c[1])
    check(listed(&runner) == 0 && !only(&runner, core.ACCESS_ROLE_COMBO_BOX).expanded, 'a click does not open it')
    key(&runner, &target, core.KEY_TAB)
    check(!runner.ui.ctx.focus.focus_set, 'Tab does not focus it')
    key(&runner, &target, core.KEY_DOWN)
    check(app.fruit == 0, 'the arrows do not change it')

    app.off = false
    frame(&runner, &target)
    check(!only(&runner, core.ACCESS_ROLE_COMBO_BOX).disabled, 'enabled again, it is not disabled')
    click_at(&runner, &target, c[0], c[1])
    check(listed(&runner) == 2, 'enabled again, a click opens it')
}

// ---------------------------------------------------------------------------
// The doc examples and the keyboard in the list (menu.rs menu_row, Context::move_in_menu)
// ---------------------------------------------------------------------------

pub type sizes_t:core.app_t = struct {
    int size
    int kind
    u64 id
    vec<core.select_option_t> options
}

pub fn sizes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var s = ui.select_box(&self.size, self.options).w(core.sizing_fixed(160.0))
    if self.kind == 1 { s = s.small() } else if self.kind == 2 { s = s.large() }
    self.id = s.response().id
}

fn select_height(int kind):f32 {
    var app = sizes_t{size: 2, kind: kind, options: options_of('Small', 'Medium', 'Large')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    frame(&runner, &target)
    var field = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    var rect = rect_of(&runner, app.id)
    check(field.id == app.id && rect.w == 160.0 && name_value_is(&runner, field, 'Large'), 'a fixed width select shows its option')
    return rect.h
}

fn test_sizes() {
    var t = theme()
    check(select_height(0) == t.control_height, 'the medium select is a control high')
    check(select_height(1) == t.control_height_sm, 'small takes the small control height')
    check(select_height(2) == t.control_height_lg, 'large takes the large control height')
}

pub type keys_t:core.app_t = struct {
    int value
    int changes
    u64 field
    u64 after
    vec<core.select_option_t> options
}

pub fn keys_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var response = ui.select_box(&self.value, self.options).response()
    self.field = response.id
    if response.changed { self.changes += 1 }
    self.after = ui.button('After').response().id
}

fn test_the_keyboard_in_the_list() {
    var app = keys_t{value: 1, options: options_of('Alpha', 'Beta', 'Gamma')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    key(&runner, &target, core.KEY_TAB)
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == app.field, 'Tab focuses the select')
    // Space opens it; the options are menu items, not Tab stops.
    key(&runner, &target, core.KEY_SPACE)
    check(listed(&runner) == 3 && app.value == 1, 'Space opens the list and keeps the value')
    check(runner.ui.ctx.focus.menu_items.len() == 3 && runner.ui.ctx.focus.focusables.len() == 2, 'the options are menu items, not Tab stops')
    var a = option(&runner, 'Alpha').id
    var g = option(&runner, 'Gamma').id
    // Open, Down moves focus to the first option; the value stays.
    key(&runner, &target, core.KEY_DOWN)
    check(runner.ui.ctx.focus.focus == a && app.value == 1, 'Down from the field focuses the first option')
    key(&runner, &target, core.KEY_UP)
    check(runner.ui.ctx.focus.focus == g, 'Up from the first option wraps to the last')
    // Escape from an option closes the list and brings focus back to the field.
    key(&runner, &target, core.KEY_ESCAPE)
    check(listed(&runner) == 0 && runner.ui.ctx.focus.focus == app.field && app.value == 1, 'Escape on an option closes and refocuses the field')
    // Enter on the focused option chooses it, closes the list and focuses the field.
    key(&runner, &target, core.KEY_ENTER)
    key(&runner, &target, core.KEY_UP)
    key(&runner, &target, core.KEY_ENTER)
    check(app.value == 2 && app.changes == 1 && listed(&runner) == 0, 'Enter chooses the focused option and closes')
    check(runner.ui.ctx.focus.focus == app.field, 'the choice returns focus to the field')
    // Closed, the arrows step through the options and stop at the ends.
    key(&runner, &target, core.KEY_UP)
    check(app.value == 1 && app.changes == 2, 'closed, Up chooses the previous option')
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_DOWN)
    check(app.value == 2 && app.changes == 3, 'closed, Down stops at the last option')
    // Tab while open passes over the options to the next Tab stop; the list stays open.
    key(&runner, &target, core.KEY_ENTER)
    key(&runner, &target, core.KEY_TAB)
    check(runner.ui.ctx.focus.focus == app.after && listed(&runner) == 3, 'Tab from the open field skips the options')
}

pub type none_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
}

pub fn none_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.select_box(&self.value, self.options).show()
}

fn test_a_value_with_no_option_shows_nothing() {
    var app = none_t{value: 7, options: options_of('cm', 'in', '')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme())
    runner.start()
    frame(&runner, &target)
    var field = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(field.value.end == field.value.start && field.has_expanded && !field.expanded, 'no option is shown, the list closed')
    key(&runner, &target, core.KEY_TAB)
    key(&runner, &target, core.KEY_UP)
    check(app.value == 0, 'Up from no option chooses the first')
}

fn test_widest_key() {
    // The labels' part of widest's key is FxHasher::write of each label, then write_u8(0xff).
    var o = options_of('Tea', 'Milk with a long description', '')
    var h = core.select_labels_hash_asm(5 as u64, core.select_options_data(&o), o.len())
    var want = 5 as u64
    var i = 0
    for i < o.len() {
        want = core.id_with_bytes(want, o[i].label.ref(), o[i].label.len())
        want = core.id_add(want, 255 as u64)
        i += 1
    }
    check(h == want, 'the labels hash as FxHasher writes them')
    check(core.select_position(o, 1) == 1 && core.select_position(o, 9) == -1, 'the position of a value')
}

fn main() {
    test_widest_key()
    test_a_long_select_builds_the_options_near_view_and_its_ends()
    test_scrolling_a_long_select_builds_the_options_it_reaches()
    test_a_press_opens_the_select_and_letting_go_on_an_option_chooses_it()
    test_the_width_follows_the_labels_as_they_change()
    test_the_focused_option_keeps_its_place_when_scrolled_out_of_view()
    test_assistive_technology_hears_how_many_options_there_are()
    test_disabled_choices_are_passed_over()
    test_select_opens_a_menu_and_picks_an_option()
    test_w_fill_makes_the_select_take_the_container_width()
    test_a_disabled_scope_ignores_pointer_and_keyboard()
    test_sizes()
    test_the_keyboard_in_the_list()
    test_a_value_with_no_option_shows_nothing()
    println(g_pass, 'passed,', g_fail, 'failed')
}
