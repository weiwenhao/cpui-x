// Port of cpui's toast tests (ui/toast/tests.rs): adding, updating, expiry, pausing, actions, the
// visible limit and closing.
import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

// ---------------------------------------------------------------------------
// The driver: a Context of 800 × 600 with the light theme, its clock moved by hand
// ---------------------------------------------------------------------------

// Page: UI code to run next frame, and how often Undo ran.
pub type page_t = struct {
    bool has_pending
    fn(ptr<core.ui_core_t>):void pending
    int undone
}

fn nothing(ptr<core.ui_core_t> ui) {
}

fn new_page():page_t {
    return page_t{pending: nothing}
}

fn undo():u64 { return core.action_key('undo') }

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    if s.has_pending {
        s.has_pending = false
        s.pending(ui)
    }
    if ui.action(undo()) {
        s.undone += 1
        ui.toast('Restored').show()
    }
}

pub type driver_t = struct {
    core.app_runner_t runner
    f64 time
}

fn driver(ptr<page_t> page):driver_t {
    var app = core.app_runner_app_new(page as anyptr, page_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new_theme(app, 800.0, 600.0, core.theme_light(true))
    runner.start()
    var d = driver_t{runner: runner, time: 100.0}
    return d
}

// The frame's wake: when it asks to draw again, 0 for none.
fn frame(ptr<driver_t> d):f64 {
    var out = d.runner.run_frame(d.time)
    if out.has_wake { return out.wake }
    return 0.0
}

fn run(ptr<driver_t> d, ptr<page_t> page, fn(ptr<core.ui_core_t>):void f):f64 {
    page.has_pending = true
    page.pending = f
    return frame(d)
}

// Advances `secs` seconds, then draws 1 second at 60 Hz to finish fades.
fn after(ptr<driver_t> d, f64 secs) {
    d.time += secs
    var i = 0
    for i < 60 {
        d.time += 0.016
        frame(d)
        i += 1
    }
}

fn count(ptr<driver_t> d):int { return d.runner.ui.ctx.toasts.len() }

fn title(ptr<driver_t> d, int i):string {
    var t = d.runner.ui.ctx.toasts[i].title
    if t.len() == 0 { return '' }
    return string.alloc(&ac.heap, &t[0] as anyptr, t.len())
}

fn titles_are(ptr<driver_t> d, string a, string b, string c):bool {
    var n = 0
    if a.len() > 0 { n += 1 }
    if b.len() > 0 { n += 1 }
    if c.len() > 0 { n += 1 }
    if count(d) != n { return false }
    if n > 0 && title(d, 0) != a { return false }
    if n > 1 && title(d, 1) != b { return false }
    if n > 2 && title(d, 2) != c { return false }
    return true
}

fn rect_of(ptr<driver_t> d, u64 id):(bool, r.rect_t) {
    return d.runner.ui.ctx.full_rect_of(id)
}

fn point_at(ptr<driver_t> d, u64 id) {
    var rect = rect_of(d, id)[1]
    d.runner.push_pointer_move(rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

fn click(ptr<driver_t> d, u64 id) {
    var rect = rect_of(d, id)[1]
    var x = rect.x + rect.w / 2.0
    var y = rect.y + rect.h / 2.0
    d.runner.push_pointer_move(x, y)
    d.runner.push_pointer_down(x, y)
    frame(d)
    d.runner.push_pointer_up(x, y)
    frame(d)
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

fn a_toast_shows_for_four_seconds() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    var start = d.time
    var wake = run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Saved').success().show()
    })
    check(titles_are(&d, 'Saved', '', ''), 'Saved is queued')
    check(wake == start + 4.0, 'it wakes in four seconds')
    after(&d, 3.0)
    check(titles_are(&d, 'Saved', '', ''), 'still there after 3.96 s')
    after(&d, 1.5)
    check(count(&d) == 0, 'gone after four seconds')
}

fn the_same_text_or_key_updates_the_toast_showing() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Copied').show()
        ui.toast('Copied').show()
        ui.toast('Other').show()
    })
    check(titles_are(&d, 'Copied', 'Other', ''), 'the same text updates')
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Uploading 10%').key('upload').show()
    })
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Uploading 40%').key('upload').show()
    })
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Uploading 70%').key('upload').show()
    })
    check(titles_are(&d, 'Copied', 'Other', 'Uploading 70%'), 'the same key updates')
}

fn time_stops_while_the_pointer_rests_on_a_toast() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Saved').show()
    })
    after(&d, 0.5)
    point_at(&d, d.runner.ui.ctx.toasts[0].id)
    frame(&d)
    after(&d, 10.0)
    check(titles_are(&d, 'Saved', '', ''), 'paused under the pointer')
    d.runner.push_pointer_move(10.0, 10.0)
    after(&d, 1.0)
    check(titles_are(&d, 'Saved', '', ''), 'the time left goes on')
    after(&d, 2.5)
    check(count(&d) == 0, 'then it closes')
}

fn the_action_button_triggers_the_action_and_closes_the_toast() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Note deleted').action('Undo', undo()).show()
    })
    after(&d, 0.0)
    var t = d.runner.ui.ctx.toasts[0]
    check(t.has_action_button, 'has an action button')
    click(&d, t.action_button)
    check(page.undone == 1, 'Undo ran')
    after(&d, 0.0)
    check(titles_are(&d, 'Restored', '', ''), 'the action closed it, and its own toast shows')
}

fn the_close_button_closes_the_toast_without_its_action() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Note deleted').action('Undo', undo()).show()
    })
    after(&d, 0.0)
    // Pointing at the toast shows its close button.
    point_at(&d, d.runner.ui.ctx.toasts[0].id)
    after(&d, 0.0)
    var tree = d.runner.ui.accessibility()
    var has_close = false
    var has_undo = false
    var buttons = 0
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == core.ACCESS_ROLE_BUTTON {
            buttons += 1
            if n.has_label && n.label == d.runner.ui.locale.close { has_close = true }
            if n.has_label && n.label == 'Undo' { has_undo = true }
        }
        i += 1
    }
    check(buttons == 2 && has_close && has_undo, 'Close and Undo')
    var t = d.runner.ui.ctx.toasts[0]
    check(t.has_close_button, 'has a close button')
    click(&d, t.close_button)
    after(&d, 0.0)
    check(page.undone == 0, 'Undo did not run')
    check(count(&d) == 0, 'closed')
}

fn a_toast_with_an_action_shows_for_eight_seconds() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    var start = d.time
    var wake = run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('Note deleted').action('Undo', undo()).show()
    })
    check(wake == start + 8.0, 'it wakes in eight seconds')
}

fn five_persistent(ptr<core.ui_core_t> ui) {
    ui.toast('0').persistent().show()
    ui.toast('1').persistent().show()
    ui.toast('2').persistent().show()
    ui.toast('3').persistent().show()
    ui.toast('4').persistent().show()
}

fn the_newest_three_show_and_the_rest_wait() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, five_persistent)
    after(&d, 0.0)
    var shown = true
    var i = 0
    for i < 5 {
        var want = i >= 2
        if rect_of(&d, d.runner.ui.ctx.toasts[i].id)[0] != want { shown = false }
        i += 1
    }
    check(shown, 'the newest three show')
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.close_toast('4')
    })
    after(&d, 0.0)
    check(count(&d) == 4 && title(&d, 3) == '3', 'the closed one goes')
    check(rect_of(&d, d.runner.ui.ctx.toasts[1].id)[0], 'one waiting shows')
}

fn the_close_button_and_escape_close_a_toast() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('First').persistent().show()
        ui.toast('Second').persistent().show()
    })
    after(&d, 0.0)
    click(&d, d.runner.ui.ctx.toasts[1].close_button)
    after(&d, 0.0)
    check(titles_are(&d, 'First', '', ''), 'the close button closes it')
    // Focus in the toast, then Escape.
    var close = d.runner.ui.ctx.toasts[0].close_button
    d.runner.ui.ctx.focus.focus_set = true
    d.runner.ui.ctx.focus.focus = close
    d.runner.push_key_down(core.KEY_ESCAPE)
    frame(&d)
    d.runner.push_key_up(core.KEY_ESCAPE)
    after(&d, 0.0)
    check(count(&d) == 0, 'Escape closes it')
}

int g_position = 0

fn positioned(ptr<core.ui_core_t> ui) {
    ui.set_toast_position(g_position)
    ui.toast('old').persistent().show()
    ui.toast('new').persistent().show()
}

fn rects(int position):(r.rect_t, r.rect_t) {
    g_position = position
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, positioned)
    after(&d, 0.0)
    return (rect_of(&d, d.runner.ui.ctx.toasts[0].id)[1], rect_of(&d, d.runner.ui.ctx.toasts[1].id)[1])
}

fn toasts_show_where_the_position_says_newest_nearest_the_edge() {
    // The older one shows a little behind the newer, and is narrower.
    var br = rects(core.TOAST_BOTTOM_RIGHT)
    var old = br[0]
    var newer = br[1]
    check(newer.y + newer.h > 560.0 && newer.x + newer.w > 760.0, 'bottom right')
    check(old.y < newer.y && old.y + old.h < newer.y + newer.h && old.w < newer.w, 'the older behind')
    var tl = rects(core.TOAST_TOP_LEFT)
    old = tl[0]
    newer = tl[1]
    check(newer.y < 40.0 && newer.x < 40.0 && old.y + old.h > newer.y + newer.h, 'top left')
    var tc = rects(core.TOAST_TOP_CENTER)
    var off = tc[1].x + tc[1].w / 2.0 - 400.0
    if off < 0.0 { off = -off }
    check(off < 1.0, 'top center')
}

f32 g_own = 0.0

fn top_one(ptr<core.ui_core_t> ui) {
    ui.set_toast_position(core.TOAST_TOP_CENTER)
    ui.set_toast_insets(core.edges_t{top: g_own})
    ui.toast('Saved').persistent().show()
}

fn top(f32 bar, f32 own):f32 {
    g_own = own
    var page = new_page()
    var d = driver(&page)
    d.runner.ui.ctx.set_title_bar_insets(core.title_bar_insets_new(78.0, 0.0, bar))
    frame(&d)
    run(&d, &page, top_one)
    after(&d, 0.0)
    return rect_of(&d, d.runner.ui.ctx.toasts[0].id)[1].y
}

fn top_toasts_keep_below_the_title_bar_and_the_apps_own_bars() {
    var plain = top(0.0, 0.0)
    check(top(28.0, 0.0) - plain == 28.0, 'below an integrated title bar')
    check(top(28.0, 40.0) - plain == 40.0, 'below the deeper of the two')
}

fn two_persistent(ptr<core.ui_core_t> ui) {
    ui.toast('old').persistent().show()
    ui.toast('new').persistent().show()
}

fn the_pointer_on_the_stack_opens_it() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, two_persistent)
    after(&d, 0.0)
    var old = rect_of(&d, d.runner.ui.ctx.toasts[0].id)[1]
    var newer = rect_of(&d, d.runner.ui.ctx.toasts[1].id)[1]
    check(old.y + old.h > newer.y, 'closed, the older one is behind the newer')
    d.runner.push_pointer_move(newer.x + 20.0, newer.y + 10.0)
    after(&d, 0.0)
    old = rect_of(&d, d.runner.ui.ctx.toasts[0].id)[1]
    newer = rect_of(&d, d.runner.ui.ctx.toasts[1].id)[1]
    check(old.y + old.h < newer.y && old.w == newer.w, 'open, each shows in full')
    // The pointer between the two keeps it open; away from them it closes again.
    d.runner.push_pointer_move(newer.x + 20.0, (old.y + old.h + newer.y) / 2.0)
    after(&d, 0.0)
    old = rect_of(&d, d.runner.ui.ctx.toasts[0].id)[1]
    newer = rect_of(&d, d.runner.ui.ctx.toasts[1].id)[1]
    check(old.y + old.h < newer.y, 'between them it stays open')
    d.runner.push_pointer_move(10.0, 10.0)
    after(&d, 0.0)
    old = rect_of(&d, d.runner.ui.ctx.toasts[0].id)[1]
    newer = rect_of(&d, d.runner.ui.ctx.toasts[1].id)[1]
    check(old.y + old.h > newer.y, 'away it closes')
}

fn a_new_toast_moves_the_others_smoothly() {
    var page = new_page()
    var d = driver(&page)
    frame(&d)
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('first').persistent().show()
    })
    after(&d, 0.0)
    var id = d.runner.ui.ctx.toasts[0].id
    var last = rect_of(&d, id)[1].y
    run(&d, &page, fn(ptr<core.ui_core_t> ui) {
        ui.toast('second').persistent().show()
    })
    var steps = 0
    var smooth = true
    var i = 0
    for i < 30 {
        d.time += 0.016
        frame(&d)
        var y = rect_of(&d, id)[1].y
        // Up, a little each frame: never back, never the whole way at once.
        if !(y <= last && last - y < 30.0) { smooth = false }
        if y < last { steps += 1 }
        last = y
        i += 1
    }
    check(smooth, 'up a little each frame')
    check(steps > 5, 'moved in steps')
}

// Buttons: two buttons, and a toast queued once.
pub type buttons_t = struct {
    bool queued
}

fn buttons_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<buttons_t>
    ui.button('Before').show()
    ui.button('After').show()
    if !s.queued {
        s.queued = true
        ui.toast('Offline').persistent().show()
    }
}

fn settle(ptr<core.app_runner_t> runner) {
    var i = 0
    for i < 3 {
        runner.run_frame(1.0)
        i += 1
    }
}

fn press(ptr<core.app_runner_t> runner, int key, bool shift) {
    runner.push_modifiers(shift, false)
    runner.push_key_down(key)
    runner.run_frame(1.0)
    runner.push_key_up(key)
    runner.push_modifiers(false, false)
    settle(runner)
}

fn close_opacity(ptr<core.app_runner_t> runner, u64 close):f32 {
    var target = runner.ui.ctx.focus_target_full(close)
    if !target[0] { return -1.0 }
    return runner.ui.ctx.opacity_of_node(target[2])
}

fn tab_and_shift_tab_reach_the_close_button_of_an_actionless_toast() {
    var s = buttons_t{}
    var theme = core.theme_light(true)
    theme.motion = 0.0
    var app = core.app_runner_app_new(&s as anyptr, buttons_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new_theme(app, 800.0, 600.0, theme)
    runner.start()
    settle(&runner)
    var close = runner.ui.ctx.toasts[0].close_button
    check(close_opacity(&runner, close) == 0.0, 'the close button is hidden')
    // Tab: Before -> After -> Close, revealing the button; Escape dismisses the toast.
    press(&runner, core.KEY_TAB, false)
    press(&runner, core.KEY_TAB, false)
    press(&runner, core.KEY_TAB, false)
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == close, 'Tab reaches Close')
    check(close_opacity(&runner, close) == 1.0, 'and reveals it')
    press(&runner, core.KEY_ESCAPE, false)
    check(runner.ui.ctx.toasts.len() == 0, 'Escape dismisses it')
    // Shift+Tab reaches a fresh persistent toast directly and Enter dismisses it.
    s.queued = false
    runner.ui.ctx.focus.focus_set = false
    settle(&runner)
    close = runner.ui.ctx.toasts[0].close_button
    press(&runner, core.KEY_TAB, true)
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == close, 'Shift+Tab reaches Close')
    press(&runner, core.KEY_ENTER, false)
    check(runner.ui.ctx.toasts.len() == 0, 'Enter dismisses it')
}

fn main() {
    a_toast_shows_for_four_seconds()
    the_same_text_or_key_updates_the_toast_showing()
    time_stops_while_the_pointer_rests_on_a_toast()
    the_action_button_triggers_the_action_and_closes_the_toast()
    the_close_button_closes_the_toast_without_its_action()
    a_toast_with_an_action_shows_for_eight_seconds()
    the_newest_three_show_and_the_rest_wait()
    the_close_button_and_escape_close_a_toast()
    toasts_show_where_the_position_says_newest_nearest_the_edge()
    top_toasts_keep_below_the_title_bar_and_the_apps_own_bars()
    the_pointer_on_the_stack_opens_it()
    a_new_toast_moves_the_others_smoothly()
    tab_and_shift_tab_reach_the_close_button_of_an_actionless_toast()
    println(g_pass, 'passed,', g_fail, 'failed')
}
