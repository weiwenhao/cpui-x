// Ui::combobox and Ui::multi_combobox (crates/cpui/src/ui/combobox.rs): cpui's
// tests/integration/combobox.rs, the multiple combobox of select.rs's disabled choices, and
// ui/combobox/tests.rs, driven through a real offscreen window as cpui_test's Harness drives them:
// a frame keeps the time, which only advance and settle move.
import cpui.core as core
import cpui.render as r
import allocator as ac
import libc
import reflect.{vec_t}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 1.0

// ---------------------------------------------------------------------------
// The harness
// ---------------------------------------------------------------------------

fn theme(bool motion):core.theme_t {
    var t = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    if !motion { t.motion = 0.0 }
    return t
}

fn frame(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target):core.frame_output_t {
    return target.frame(runner, g_now)
}

// Harness::advance: frames a display refresh apart while something moves, up to `seconds` on.
fn advance(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f64 seconds) {
    var end = g_now + seconds
    for g_now + 1.0 / 60.0 <= end {
        g_now += 1.0 / 60.0
        frame(runner, target)
    }
    g_now = end
    frame(runner, target)
}

// Harness::settle: frames until nothing asks for another.
fn settle(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target) {
    var out = frame(runner, target)
    var n = 0
    for out.repaint && n < 600 {
        g_now += 1.0 / 60.0
        out = frame(runner, target)
        n += 1
    }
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

// Harness::key: the key and one frame; its release goes with the next.
fn key(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, int k) {
    runner.push_key_down(k)
    frame(runner, target)
    runner.push_key_up(k)
}

// Harness::type_text: ends a composition and types `text` in one frame.
fn type_text(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, string text) {
    runner.ui.ctx.input.preedit = ''
    runner.push_text_input(text)
    frame(runner, target)
}

// Harness::compose: an input method's composition, in one frame.
fn compose(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, string preedit) {
    runner.ui.ctx.input.preedit = preedit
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

fn same(ptr<core.app_runner_t> runner, core.ui_core_range_t range, string text):bool {
    var s = runner.ui.text_slice(range)
    var equal = s == text
    s.deinit()
    return equal
}

fn none(core.ui_core_range_t range):bool {
    return range.end <= range.start
}

// The record of `role` named `name`, as harness.get(role, name) finds it.
fn get(ptr<core.app_runner_t> runner, int role, string name):core.access_t {
    var i = 0
    for i < runner.ui.ctx.access.len() {
        var a = runner.ui.ctx.access[i]
        if a.role == role && same(runner, a.label, name) { return a }
        i += 1
    }
    return core.access_t{}
}

fn rect_of(ptr<core.app_runner_t> runner, core.access_t a):r.rect_t {
    var found = runner.ui.ctx.full_rect_of(a.id)
    if found[0] { return found[1] }
    return runner.ui.tree.nodes[a.node].rect
}

fn center(r.rect_t rect):(f32, f32) {
    return (rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

fn click_on(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, core.access_t a) {
    var c = center(rect_of(runner, a))
    click_at(runner, target, c[0], c[1])
}

// Harness::click(role, name)
fn click(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, int role, string name) {
    click_on(runner, target, get(runner, role, name))
}

fn open(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target) {
    click_on(runner, target, only(runner, core.ACCESS_ROLE_COMBO_BOX))
    frame(runner, target)
}

fn expanded(ptr<core.app_runner_t> runner):bool {
    var a = only(runner, core.ACCESS_ROLE_COMBO_BOX)
    return a.has_expanded && a.expanded
}

fn collapsed(ptr<core.app_runner_t> runner):bool {
    var a = only(runner, core.ACCESS_ROLE_COMBO_BOX)
    return a.has_expanded && !a.expanded
}

// The names of the options built, joined by '|', as options(harness) lists them.
fn options(ptr<core.app_runner_t> runner):string {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = 0
    var n = 0
    for i < runner.ui.ctx.access.len() {
        var a = runner.ui.ctx.access[i]
        if a.role == core.ACCESS_ROLE_LIST_BOX_OPTION {
            if n > 0 { out.push(124 as u8) }
            var j = a.label.start
            for j < a.label.end {
                out.push(runner.ui.strings[j as int])
                j += 1
            }
            n += 1
        }
        i += 1
    }
    [u8; 1] zero = [0]
    if out.len() == 0 { return string.alloc(&ac.heap, &zero[0] as anyptr, 0) }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn options_are(ptr<core.app_runner_t> runner, string expected):bool {
    var got = options(runner)
    var equal = got == expected
    if !equal { println('  options:', got, 'expected:', expected) }
    return equal
}

fn listed(ptr<core.app_runner_t> runner):int {
    var n = 0
    var i = 0
    for i < runner.ui.ctx.access.len() {
        if runner.ui.ctx.access[i].role == core.ACCESS_ROLE_LIST_BOX_OPTION { n += 1 }
        i += 1
    }
    return n
}

fn focused_on(ptr<core.app_runner_t> runner, core.access_t a):bool {
    return runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == a.id
}

// common::highlight: the rows at x from top to bottom in the theme's muted color, as a span.
fn highlight(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 top, f32 bottom):(bool, f32, f32) {
    var m = runner.ui.theme.muted
    var want = ((libc.roundf(m.r * 255.0) as u32) << 16) | ((libc.roundf(m.g * 255.0) as u32) << 8) | (libc.roundf(m.b * 255.0) as u32)
    var width = target.target.width as int
    var first = -1
    var last = -1
    var y = libc.ceilf(top) as int
    var end = libc.floorf(bottom) as int
    for y < end {
        if (target.target.pixels[y * width + (x as int)] & 0x00ffffff) == want {
            if first < 0 { first = y }
            last = y
        }
        y += 1
    }
    if first < 0 { return (false, 0.0, 0.0) }
    return (true, first as f32, (last + 1) as f32)
}

fn spans(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, f32 x, f32 top, f32 bottom, r.rect_t row):bool {
    var h = highlight(runner, target, x, top, bottom)
    var ok = h[0] && h[1] == row.y && h[2] == row.y + row.h
    if !ok { println('  highlight:', h[0], h[1], h[2], 'row:', row.y, row.y + row.h) }
    return ok
}

fn fruit_options():vec<core.select_option_t> {
    var o = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    o.push(core.select_option(1, 'Apple'))
    o.push(core.select_option(2, 'Apricot'))
    o.push(core.select_option(3, 'Banana'))
    o.push(core.select_option(4, 'Cherry'))
    o.push(core.select_option(5, 'Grape'))
    return o
}

fn four(string a, string b, string c, string d):vec<core.select_option_t> {
    var o = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    o.push(core.select_option(1, a))
    o.push(core.select_option(2, b))
    if c.len() > 0 { o.push(core.select_option(3, c)) }
    if d.len() > 0 { o.push(core.select_option(4, d)) }
    return o
}

fn ints(int a, int b):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    if a >= 0 { v.push(a) }
    if b >= 0 { v.push(b) }
    return v
}

fn ints_are(vec<int> v, int a, int b, int c):bool {
    var n = 0
    if a >= 0 { n += 1 }
    if b >= 0 { n += 1 }
    if c >= 0 { n += 1 }
    if v.len() != n { return false }
    if n > 0 && v[0] != a { return false }
    if n > 1 && v[1] != b { return false }
    if n > 2 && v[2] != c { return false }
    return true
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

// ---------------------------------------------------------------------------
// tests/integration/combobox.rs
// ---------------------------------------------------------------------------

pub type page_t:core.app_t = struct {
    int fruit
    int changes
    vec<core.select_option_t> options
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // The button above keeps the list below the combobox.
    ui.button('Other').show()
    var combobox = ui.combobox(&self.fruit, self.options).placeholder('Pick')
    if combobox.w(core.sizing_fixed(200.0)).changed() { self.changes += 1 }
}

fn page(int fruit):page_t {
    return page_t{fruit: fruit, options: fruit_options()}
}

fn test_it_shows_the_placeholder_until_a_value_matches() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    var node = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(none(node.value) && same(&runner, node.placeholder, 'Pick'), 'the placeholder shows until a value matches')
    check(collapsed(&runner), 'the combobox is collapsed')
    app.fruit = 3
    frame(&runner, &target)
    check(same(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).value, 'Banana'), 'a value that matches shows its option')
}

pub type picker_t:core.app_t = struct {
    int one
    vec<int> selected
    bool multiple
    bool has_width
    core.sizing_t width
    vec<core.select_option_t> options
}

pub fn picker_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w(core.sizing_fixed(260.0)).children(fn(ptr<core.ui_core_t> ui) {
        var field = ui.combobox(&self.one, self.options)
        if self.multiple { field = ui.multi_combobox(&self.selected, self.options) }
        if self.has_width { field = field.w(self.width) }
        field.show()
    })
}

fn test_a_closed_unfocused_combobox_chooses_by_click() {
    var cases = 0
    for cases < 5 {
        var app = picker_t{one: 1, selected: ints(1, -1), options: four('Apple', 'Pear', '', '')}
        if cases == 0 { app.has_width = true; app.width = core.sizing_fixed(200.0) }
        if cases == 1 { app.has_width = true; app.width = core.sizing_fill() }
        if cases == 2 { app.has_width = true; app.width = core.sizing_percent(0.75) }
        if cases == 3 { app.multiple = true }
        var target = core.offscreen_new(400.0, 300.0, 1.0)
        var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
        runner.start()
        frame(&runner, &target)
        frame(&runner, &target)
        var field = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
        check(collapsed(&runner), 'a closed combobox is collapsed')
        app.options[1].label = 'Green pear'
        click_on(&runner, &target, field)
        frame(&runner, &target)
        click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Green pear')
        if app.multiple {
            check(ints_are(app.selected, 1, 2, -1), 'clicking an option of several adds it')
        } else {
            check(app.one == 2, 'clicking an option chooses it')
        }
        cases += 1
    }
}

fn test_typing_filters_the_options_ignoring_case() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    check(expanded(&runner), 'clicking opens the list')
    check(listed(&runner) == 5, 'every option is listed')
    type_text(&runner, &target, 'AP')
    frame(&runner, &target)
    check(options_are(&runner, 'Apple|Apricot|Grape'), 'typing filters ignoring case')
    type_text(&runner, &target, 'r')
    frame(&runner, &target)
    check(options_are(&runner, 'Apricot'), 'more typing filters more')
    type_text(&runner, &target, 'zz')
    frame(&runner, &target)
    check(listed(&runner) == 0, 'no option matches')
    // A label's text is its value, which names it.
    var said = false
    var i = 0
    for i < runner.ui.ctx.access.len() {
        var a = runner.ui.ctx.access[i]
        if a.role == core.ACCESS_ROLE_LABEL && same(&runner, a.value, 'No results') { said = true }
        i += 1
    }
    check(said, 'no results is said')
    check(app.fruit == 0 && app.changes == 0, 'filtering does not change the value')
}

pub type mixed_t:core.app_t = struct {
    int selected
    vec<core.select_option_t> options
}

pub fn mixed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Other').show()
    ui.combobox(&self.selected, self.options).show()
}

fn test_composing_does_not_filter_until_mixed_text_is_committed() {
    var app = mixed_t{options: four('工具Tool', 'Tool软件Kit', 'TOOL软件下载', 'tool')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    type_text(&runner, &target, 'tOOL')
    frame(&runner, &target)
    check(options_are(&runner, '工具Tool|Tool软件Kit|TOOL软件下载|tool'), 'ASCII matches ignore case in mixed labels')
    compose(&runner, &target, 'ruanjian')
    check(same(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).value, 'tOOL'), 'a composition is not the value')
    check(options_are(&runner, '工具Tool|Tool软件Kit|TOOL软件下载|tool'), 'a composition does not filter')
    type_text(&runner, &target, '软件')
    frame(&runner, &target)
    check(options_are(&runner, 'Tool软件Kit|TOOL软件下载'), 'committed Han text filters')
    type_text(&runner, &target, 'kIT')
    frame(&runner, &target)
    check(options_are(&runner, 'Tool软件Kit'), 'mixed text filters')
    key(&runner, &target, core.KEY_ENTER)
    check(app.selected == 2, 'Enter chooses the match')
}

fn test_keys_the_list_takes_leave_the_typing_order_intact() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    // In one frame: the list takes Down, and Backspace still removes the `x` typed before it.
    runner.push_text_input('ap')
    runner.push_key_down(core.KEY_DOWN)
    runner.push_text_input('x')
    runner.push_key_down(core.KEY_BACKSPACE)
    runner.push_key_up(core.KEY_DOWN)
    runner.push_key_up(core.KEY_BACKSPACE)
    type_text(&runner, &target, '')
    type_text(&runner, &target, 'r')
    check(same(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).value, 'apr'), 'keys taken by the list keep the typing in order')
}

fn test_han_queries_match_contiguous_text_in_mixed_labels() {
    var app = mixed_t{options: four('工具Kit', '工具CATALOG', '工Tool具', 'Device工具Kit')}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    compose(&runner, &target, 'gongju')
    var list = only(&runner, core.ACCESS_ROLE_LIST_BOX)
    check(list.has_size_of_set && list.size_of_set == 4, 'composing keeps every option')
    compose(&runner, &target, '')
    type_text(&runner, &target, '工具')
    check(options_are(&runner, '工具Kit|工具CATALOG|Device工具Kit'), 'a Han query matches its run as it is')
    type_text(&runner, &target, 'kIT')
    check(options_are(&runner, '工具Kit|Device工具Kit'), 'and the rest ignoring case')
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_ENTER)
    check(app.selected == 4, 'Down and Enter choose the second match')
}

fn test_arrows_move_through_the_matches_and_enter_chooses() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    type_text(&runner, &target, 'a')
    frame(&runner, &target)
    check(options_are(&runner, 'Apple|Apricot|Banana|Grape'), 'a filters')
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_UP)
    key(&runner, &target, core.KEY_ENTER)
    check(app.fruit == 2 && app.changes == 1, 'arrows move and Enter chooses')
    var node = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(same(&runner, node.value, 'Apricot') && collapsed(&runner), 'the field shows the choice, closed')
    check(listed(&runner) == 0, 'the list closes after a selection')
    // Focus stays: an arrow shows every option again, with the current one highlighted.
    key(&runner, &target, core.KEY_DOWN)
    frame(&runner, &target)
    check(listed(&runner) == 5, 'an arrow shows every option again')
    check(app.fruit == 2, 'the arrow that opens it does not move')
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_ENTER)
    check(app.fruit == 3, 'Down from the current one and Enter choose the next')
}

fn test_clicking_an_option_chooses_it() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Cherry')
    frame(&runner, &target)
    check(app.fruit == 4 && app.changes == 1, 'clicking an option chooses it')
    open(&runner, &target)
    var selected = 0
    var cherry = false
    var i = 0
    for i < runner.ui.ctx.access.len() {
        var a = runner.ui.ctx.access[i]
        if a.role == core.ACCESS_ROLE_LIST_BOX_OPTION && a.has_selected && a.selected {
            selected += 1
            cherry = same(&runner, a.label, 'Cherry')
        }
        i += 1
    }
    check(selected == 1 && cherry, 'the chosen option is selected')
    // Choosing the same option is not a change.
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Cherry')
    frame(&runner, &target)
    check(app.changes == 1, 'choosing the same option is not a change')
}

fn test_escape_and_a_press_outside_close_it_without_choosing() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    type_text(&runner, &target, 'ban')
    key(&runner, &target, core.KEY_ESCAPE)
    frame(&runner, &target)
    check(listed(&runner) == 0 && app.fruit == 0, 'Escape closes without choosing')
    open(&runner, &target)
    check(listed(&runner) == 5, 'it opens again with every option')
    click(&runner, &target, core.ACCESS_ROLE_BUTTON, 'Other')
    frame(&runner, &target)
    check(listed(&runner) == 0, 'a press outside closes it')
    check(app.fruit == 0 && app.changes == 0, 'neither chooses')
}

fn test_typing_in_the_closed_field_opens_the_list() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    key(&runner, &target, core.KEY_TAB)
    key(&runner, &target, core.KEY_TAB)
    check(collapsed(&runner), 'Tab into the field leaves it closed')
    type_text(&runner, &target, 'ch')
    frame(&runner, &target)
    check(options_are(&runner, 'Cherry'), 'typing opens the list, filtered')
    key(&runner, &target, core.KEY_ENTER)
    check(app.fruit == 4, 'Enter chooses the match')
    check(same(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).value, 'Cherry'), 'and the field shows it')
}

fn test_closing_without_choosing_puts_the_chosen_option_back() {
    var app = page(3)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    // The chosen text is selected, so typing replaces it; every option shows until then.
    check(listed(&runner) == 5, 'every option shows until typing')
    type_text(&runner, &target, 'gr')
    frame(&runner, &target)
    check(same(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).value, 'gr'), 'typing replaces the chosen text')
    key(&runner, &target, core.KEY_ESCAPE)
    frame(&runner, &target)
    check(same(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX).value, 'Banana'), 'closing puts the chosen option back')
    check(app.fruit == 3 && app.changes == 0, 'and chooses nothing')
    // Closing the list leaves the keyboard in the field.
    check(focused_on(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX)), 'the keyboard stays in the field')
}

pub type many_t:core.app_t = struct {
    vec<int> fruits
    int changes
    vec<core.select_option_t> options
}

pub fn many_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Other').show()
    var combobox = ui.multi_combobox(&self.fruits, self.options).placeholder('Pick')
    if combobox.changed() { self.changes += 1 }
}

fn many(vec<int> fruits):many_t {
    return many_t{fruits: fruits, options: fruit_options()}
}

fn test_several_options_are_chosen_and_removed() {
    var app = many(ints(-1, -1))
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    var field = only(&runner, core.ACCESS_ROLE_COMBO_BOX)
    check(same(&runner, field.placeholder, 'Pick'), 'the placeholder shows with nothing chosen')
    click_on(&runner, &target, field)
    frame(&runner, &target)
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Banana')
    frame(&runner, &target)
    // The list stays open for the next one.
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apple')
    frame(&runner, &target)
    check(ints_are(app.fruits, 3, 1, -1) && app.changes == 2, 'options are chosen in order')
    check(expanded(&runner), 'the list stays open')
    // Typing filters, Enter chooses, and the text is cleared for the next search.
    type_text(&runner, &target, 'gr')
    frame(&runner, &target)
    key(&runner, &target, core.KEY_ENTER)
    frame(&runner, &target)
    check(ints_are(app.fruits, 3, 1, 5), 'Enter chooses the match')
    check(none(only(&runner, core.ACCESS_ROLE_COMBO_BOX).value), 'the text is cleared')
    // Choosing a chosen option removes it.
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apple')
    frame(&runner, &target)
    check(ints_are(app.fruits, 3, 5, -1), 'choosing a chosen option removes it')
    // Backspace in the empty field removes the last one.
    key(&runner, &target, core.KEY_BACKSPACE)
    check(ints_are(app.fruits, 3, -1, -1), 'Backspace removes the last one')
    // Each chosen option has a button that removes it.
    var remove = core.access_t{}
    var i = 0
    for i < runner.ui.ctx.access.len() {
        var a = runner.ui.ctx.access[i]
        if a.role == core.ACCESS_ROLE_BUTTON && same(&runner, a.description, 'Banana') { remove = a }
        i += 1
    }
    check(remove.role == core.ACCESS_ROLE_BUTTON && same(&runner, remove.label, 'Clear'), 'a button removes Banana')
    click_on(&runner, &target, remove)
    frame(&runner, &target)
    check(app.fruits.len() == 0, 'the button removes it')
    check(expanded(&runner), 'the list stays open')
    check(app.changes == 6, 'each change is told')
}

fn test_typed_text_and_a_list_key_in_one_frame_act_in_order() {
    var app = many(ints(1, -1))
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    click_on(&runner, &target, only(&runner, core.ACCESS_ROLE_COMBO_BOX))
    frame(&runner, &target)
    runner.push_text_input('Grape')
    runner.push_key_down(core.KEY_ENTER)
    runner.push_key_up(core.KEY_ENTER)
    frame(&runner, &target)
    check(ints_are(app.fruits, 1, 5, -1), 'Enter with the text chooses from what it leaves')

    // The closed field opens on the text and Enter chooses from the filtered list.
    var app2 = many(ints(1, -1))
    var target2 = core.offscreen_new(400.0, 300.0, 1.0)
    var runner2 = core.app_runner_new_theme(core.app_runner_app_for(&app2), 400.0, 300.0, theme(false))
    runner2.start()
    frame(&runner2, &target2)
    click_on(&runner2, &target2, only(&runner2, core.ACCESS_ROLE_COMBO_BOX))
    frame(&runner2, &target2)
    key(&runner2, &target2, core.KEY_ESCAPE)
    frame(&runner2, &target2)
    check(collapsed(&runner2), 'Escape closes it')
    runner2.push_text_input('Grape')
    runner2.push_key_down(core.KEY_ENTER)
    runner2.push_key_up(core.KEY_ENTER)
    frame(&runner2, &target2)
    check(ints_are(app2.fruits, 1, 5, -1), 'the closed field opens on the text and Enter chooses')
}

fn test_an_input_method_composition_leaves_the_chosen_options_alone() {
    var round = 0
    for round < 2 {
        var k = core.KEY_BACKSPACE
        if round == 1 { k = core.KEY_ENTER }
        var app = many(ints(1, -1))
        var target = core.offscreen_new(400.0, 300.0, 1.0)
        var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
        runner.start()
        frame(&runner, &target)
        click_on(&runner, &target, only(&runner, core.ACCESS_ROLE_COMBO_BOX))
        frame(&runner, &target)
        check(expanded(&runner), 'the list is open')
        compose(&runner, &target, 'ni')
        key(&runner, &target, k)
        check(runner.ui.ctx.input.preedit == 'ni', 'the composition goes on')
        check(ints_are(app.fruits, 1, -1, -1), 'a key while composing leaves the chosen options')
        runner.ui.ctx.input.preedit = ''
        round += 1
    }
}

// Tags the user may create: the app adds each one to its options and chooses it.
pub type tags_t:core.app_t = struct {
    vec<core.select_option_t> known
    vec<int> chosen
    string created
    int made
    vec<string> names
}

pub fn tags_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Other').show()
    ui.multi_combobox(&self.chosen, self.known).creatable(&self.created).show()
    if self.created.len() > 0 {
        var name = self.created
        self.created = ''
        var value = self.known.len() + 1
        self.known.push(core.select_option(value, name))
        self.chosen.push(value)
        self.made += 1
        self.names.push(name)
    }
}

fn test_a_typed_text_that_matches_no_option_is_offered_as_a_new_one() {
    var known = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    known.push(core.select_option(1, 'Apple'))
    known.push(core.select_option(2, 'Apricot'))
    var app = tags_t{known: known, chosen: ints(-1, -1), created: '', names: vec<string>.alloc(&ac.heap, '', 0)}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    // Text that names an option, whatever its case, offers nothing: Enter chooses the option.
    type_text(&runner, &target, 'APPLE')
    frame(&runner, &target)
    check(options_are(&runner, 'Apple'), 'text naming an option offers nothing')
    key(&runner, &target, core.KEY_ENTER)
    check(app.chosen.len() == 1 && app.made == 0, 'Enter chooses the option')
    // Text some options contain adds a row after them, reached with the arrow keys.
    type_text(&runner, &target, 'ap')
    frame(&runner, &target)
    check(options_are(&runner, 'Apple|Apricot|Create “ap”'), 'a row creates the text')
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_ENTER)
    frame(&runner, &target)
    check(app.names.len() == 1 && app.names[0] == 'ap', 'Enter on the row creates it')
    // The field is cleared and the list stays open with the new option in it.
    check(none(only(&runner, core.ACCESS_ROLE_COMBO_BOX).value), 'the field is cleared')
    check(options_are(&runner, 'Apple|Apricot|ap'), 'the list has the new option')
    // With no match the row is the only one, the spaces around the text are left out, and a
    // click is as good as Enter.
    type_text(&runner, &target, ' Fig ')
    frame(&runner, &target)
    check(options_are(&runner, 'Create “Fig”'), 'with no match the row is alone')
    key(&runner, &target, core.KEY_ENTER)
    type_text(&runner, &target, 'Kiwi')
    frame(&runner, &target)
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Create “Kiwi”')
    frame(&runner, &target)
    check(app.names.len() == 3 && app.names[1] == 'Fig' && app.names[2] == 'Kiwi', 'a click creates it too')
}

fn test_a_click_on_the_arrow_or_a_check_is_on_the_field_or_its_option() {
    var app = many(ints(-1, -1))
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    // The arrow is past the end of the text, and a check at the end of its option.
    var text = rect_of(&runner, only(&runner, core.ACCESS_ROLE_COMBO_BOX))
    click_at(&runner, &target, text.x + text.w + 13.0, text.y + text.h / 2.0)
    check(expanded(&runner), 'a click on the arrow opens the list')
    click(&runner, &target, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Banana')
    frame(&runner, &target)
    var option = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Banana'))
    click_at(&runner, &target, option.x + option.w - 13.0, option.y + option.h / 2.0)
    check(app.fruits.len() == 0, 'a click on the check chooses its option again')
}

// A combobox of a thousand options.
pub type thousand_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
}

pub fn thousand_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Other').show()
    ui.combobox(&self.value, self.options).w(core.sizing_fixed(200.0)).show()
}

fn test_a_long_list_builds_the_options_near_view_and_follows_the_keyboard() {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    var i = 0
    for i < 1000 {
        options.push(core.select_option(i, int_text('Option ', i)))
        i += 1
    }
    var app = thousand_t{value: 0, options: options}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    click_on(&runner, &target, only(&runner, core.ACCESS_ROLE_COMBO_BOX))
    frame(&runner, &target)
    var list = only(&runner, core.ACCESS_ROLE_LIST_BOX)
    check(list.has_size_of_set && list.size_of_set == 1000, 'the list tells of every option')
    frame(&runner, &target)
    check(listed(&runner) < 60, 'it builds the options near view')
    i = 0
    for i < 100 {
        key(&runner, &target, core.KEY_DOWN)
        i += 1
    }
    check(listed(&runner) < 60, 'it builds the options near view as the keyboard moves')
    var hundred = get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 100')
    check(hundred.has_position_in_set && hundred.position_in_set == 100, 'the active option is built in its place')
    key(&runner, &target, core.KEY_ENTER)
    check(app.value == 100, 'Enter chooses it')

    // Opening with a selection further down and then clearing a query both restore all rows.
    key(&runner, &target, core.KEY_DOWN)
    var chosen = get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 100')
    check(chosen.has_selected && chosen.selected, 'opening shows the chosen option')
    type_text(&runner, &target, '999')
    frame(&runner, &target)
    list = only(&runner, core.ACCESS_ROLE_LIST_BOX)
    check(list.size_of_set == 1, 'a query leaves one')
    key(&runner, &target, core.KEY_BACKSPACE)
    key(&runner, &target, core.KEY_BACKSPACE)
    key(&runner, &target, core.KEY_BACKSPACE)
    check(only(&runner, core.ACCESS_ROLE_LIST_BOX).size_of_set == 1000, 'clearing the query restores every row')
    (&app.options as anyptr as ptr<vec_t>).length = 0
    frame(&runner, &target)
    check(only(&runner, core.ACCESS_ROLE_LIST_BOX).size_of_set == 0, 'no options, no rows')
    key(&runner, &target, core.KEY_ENTER)
    check(app.value == 100, 'Enter on no row chooses nothing')
}

fn test_the_highlight_follows_the_active_option() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    var apple = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apple'))
    var apricot = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apricot'))
    var x = apple.x + 5.0
    var top = apple.y - 2.0
    var bottom = apricot.y + apricot.h + 2.0
    check(spans(&runner, &target, x, top, bottom, apple), 'the highlight is on the first option')
    key(&runner, &target, core.KEY_DOWN)
    check(spans(&runner, &target, x, top, bottom, apricot), 'the highlight follows Down')
}

fn test_enter_chooses_the_active_option_before_the_highlight_arrives() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(true))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    settle(&runner, &target)
    var apple = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apple'))
    var x = apple.x + 5.0
    check(spans(&runner, &target, x, apple.y - 2.0, apple.y + apple.h + 60.0, apple), 'the highlight rests on Apple')
    key(&runner, &target, core.KEY_DOWN)
    check(spans(&runner, &target, x, apple.y - 2.0, apple.y + apple.h + 60.0, apple), 'no time passed yet')
    key(&runner, &target, core.KEY_ENTER)
    check(app.fruit == 2, 'Enter chose the active option')
}

fn test_reversing_retargets_the_highlight_from_where_it_is() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(true))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    settle(&runner, &target)
    var apple = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apple'))
    var apricot = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apricot'))
    var x = apple.x + 5.0
    var top = apple.y - 40.0
    var bottom = apricot.y + apricot.h + 40.0
    key(&runner, &target, core.KEY_DOWN)
    advance(&runner, &target, 0.05)
    var moving = highlight(&runner, &target, x, top, bottom)
    check(moving[0] && moving[1] > apple.y && moving[1] < apricot.y, 'the highlight is between rows')
    key(&runner, &target, core.KEY_UP)
    var now = highlight(&runner, &target, x, top, bottom)
    check(now[0] && now[1] == moving[1] && now[2] == moving[2], 'it carries on from where it is')
    advance(&runner, &target, 0.4)
    check(spans(&runner, &target, x, top, bottom, apple), 'it ends on Apple')
}

fn test_filtering_out_the_active_option_drops_the_highlight() {
    var app = page(0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    open(&runner, &target)
    var apple = rect_of(&runner, get(&runner, core.ACCESS_ROLE_LIST_BOX_OPTION, 'Apple'))
    var x = apple.x + 5.0
    var panel = rect_of(&runner, only(&runner, core.ACCESS_ROLE_LIST_BOX))
    var lit = highlight(&runner, &target, x, panel.y, panel.y + panel.h)
    check(lit[0], 'the active option is highlighted')
    type_text(&runner, &target, 'zz')
    frame(&runner, &target)
    check(listed(&runner) == 0, 'no option matches')
    var after = highlight(&runner, &target, x, panel.y, panel.y + panel.h)
    check(!after[0], 'and nothing is highlighted')
}

// ---------------------------------------------------------------------------
// tests/integration/select.rs: the multiple combobox of disabled_choices_are_passed_over_and_kept
// ---------------------------------------------------------------------------

pub type locked_t:core.app_t = struct {
    vec<int> roles
    vec<core.select_option_t> all
}

pub fn locked_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.multi_combobox(&self.roles, self.all).disabled_options(ints(1, -1)).show()
}

fn test_disabled_choices_are_passed_over_and_kept() {
    var all = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    all.push(core.select_option(0, '甲'))
    all.push(core.select_option(1, '乙'))
    all.push(core.select_option(2, '丙'))
    var app = locked_t{roles: ints(1, 0), all: all}
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0, 300.0, theme(false))
    runner.start()
    frame(&runner, &target)
    // Backspace takes the choice that can be removed, then nothing.
    key(&runner, &target, core.KEY_TAB)
    key(&runner, &target, core.KEY_BACKSPACE)
    key(&runner, &target, core.KEY_BACKSPACE)
    check(ints_are(app.roles, 1, -1, -1), 'Backspace keeps the disabled choice')
    // The list opens past the disabled option, which Enter would otherwise choose again.
    key(&runner, &target, core.KEY_DOWN)
    key(&runner, &target, core.KEY_ENTER)
    check(ints_are(app.roles, 1, 2, -1), 'the list opens past the disabled option')
}

// ---------------------------------------------------------------------------
// ui/combobox/tests.rs
// ---------------------------------------------------------------------------

// The code point at byte `at` of `bytes`, and the byte after it.
fn decode(vec<u8> bytes, int at):(int, int) {
    var b0 = bytes[at] as int
    if b0 < 128 { return (b0, at + 1) }
    var len = 4
    var cp = b0 & 7
    if b0 < 224 {
        len = 2
        cp = b0 & 31
    } else if b0 < 240 {
        len = 3
        cp = b0 & 15
    }
    var k = 1
    for k < len {
        cp = (cp << 6) | ((bytes[at + k] as int) & 63)
        k += 1
    }
    return (cp, at + len)
}

// Every ASCII character at every place of texts of up to 40 bytes, alone among capitals; a byte that is not ASCII ends it.
fn test_ascii_is_lowercased_the_same_in_words_and_bytes() {
    [u8; 48] from = [0]
    [u8; 48] to = [0]
    var ok = true
    var n = 0
    for n <= 40 {
        var at = 0
        for at < n {
            var c = 0
            for c < 256 {
                var i = 0
                for i < 48 {
                    from[i] = (65 + i % 26) as u8
                    to[i] = 1 as u8
                    i += 1
                }
                from[at] = c as u8
                var len = n
                if c > 127 { len = at }
                if core.ui_combobox_ascii_lower_asm(&from[0] as anyptr, n, &to[0] as anyptr) != len { ok = false }
                i = 0
                for i < len {
                    var low = from[i] as int
                    if low >= 65 && low <= 90 { low += 32 }
                    if to[i] as int != low { ok = false }
                    i += 1
                }
                if to[n] as int != 1 { ok = false }
                c += 1
            }
            at += 1
        }
        n += 1
    }
    check(ok, 'ASCII is lowercased the same in words and in bytes')
}

fn test_lowercasing_preserves_each_run_of_han_ideographs() {
    var ok = true
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var cp = 0
    for cp <= 0x10ffff {
        if cp >= 0xd800 && cp <= 0xdfff {
            cp += 1
            continue
        }
        (&out as anyptr as ptr<vec_t>).length = 0
        if !core.text_edit_emit_lower_cp(cp, &out) { core.text_edit_push_cp(&out, cp) }
        var at = 0
        var first = true
        for at < out.len() {
            var d = decode(out, at)
            if core.ui_combobox_is_han(cp) {
                if !first || d[0] != cp || d[1] != out.len() { ok = false }
            } else if core.ui_combobox_is_han(d[0]) {
                ok = false
            }
            first = false
            at = d[1]
        }
        if !ok {
            println('  lowercase of', cp)
            break
        }
        cp += 1
    }
    check(ok, 'lowercasing preserves each run of Han ideographs')
}

fn main() {
    test_it_shows_the_placeholder_until_a_value_matches()
    test_a_closed_unfocused_combobox_chooses_by_click()
    test_typing_filters_the_options_ignoring_case()
    test_composing_does_not_filter_until_mixed_text_is_committed()
    test_keys_the_list_takes_leave_the_typing_order_intact()
    test_han_queries_match_contiguous_text_in_mixed_labels()
    test_arrows_move_through_the_matches_and_enter_chooses()
    test_clicking_an_option_chooses_it()
    test_escape_and_a_press_outside_close_it_without_choosing()
    test_typing_in_the_closed_field_opens_the_list()
    test_closing_without_choosing_puts_the_chosen_option_back()
    test_several_options_are_chosen_and_removed()
    test_typed_text_and_a_list_key_in_one_frame_act_in_order()
    test_an_input_method_composition_leaves_the_chosen_options_alone()
    test_a_typed_text_that_matches_no_option_is_offered_as_a_new_one()
    test_a_click_on_the_arrow_or_a_check_is_on_the_field_or_its_option()
    test_a_long_list_builds_the_options_near_view_and_follows_the_keyboard()
    test_the_highlight_follows_the_active_option()
    test_enter_chooses_the_active_option_before_the_highlight_arrives()
    test_reversing_retargets_the_highlight_from_where_it_is()
    test_filtering_out_the_active_option_drops_the_highlight()
    test_disabled_choices_are_passed_over_and_kept()
    test_ascii_is_lowercased_the_same_in_words_and_bytes()
    test_lowercasing_preserves_each_run_of_han_ideographs()
    println('ui_combobox tests:', g_pass, 'passed,', g_fail, 'failed')
}
