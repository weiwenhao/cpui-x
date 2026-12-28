import cpui.core as core
import cpui.render as render

// Ports of cpui's integration tests of popovers, hover cards and reveals (tests/integration/
// popups.rs, focus_return.rs), driven as cpui-test's Harness drives them: each action is one
// frame, at a clock that stands still until advanced.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f64 REFRESH = 1.0 / 60.0

fn boot(ptr<core.app_runner_t> r) {
    r.start()
    r.last_output = r.run_frame(g_now)
}

fn runner_for(anyptr state, core.app_runner_ui_fn_t f, f32 w, f32 h, bool motion):core.app_runner_t {
    var app = core.app_runner_app_new(state, f)
    var theme = core.theme_light(true)
    if !motion { theme.motion = 0.0 }
    return core.app_runner_new_theme(app, w, h, theme)
}

fn frame(ptr<core.app_runner_t> r) { r.last_output = r.run_frame(g_now) }

fn press_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    r.ui.ctx.input.pressed = true
    r.ui.ctx.input.down = true
    frame(r)
}

fn release_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    r.ui.ctx.input.released = true
    r.ui.ctx.input.down = false
    frame(r)
}

fn click_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    press_at(r, x, y)
    release_at(r, x, y)
}

fn move_to(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    frame(r)
}

fn press(ptr<core.app_runner_t> r) {
    r.ui.ctx.input.pressed = true
    r.ui.ctx.input.down = true
    frame(r)
}

fn leave(ptr<core.app_runner_t> r) {
    r.ui.ctx.input.has_pointer = false
    frame(r)
}

fn key(ptr<core.app_runner_t> r, int k) {
    r.ui.ctx.input.push_key(k)
    frame(r)
}

fn advance(ptr<core.app_runner_t> r, f64 time) {
    var end = g_now + time
    for true {
        var refresh = g_now + REFRESH
        var next = refresh
        var out = r.last_output
        if out.repaint {
            next = refresh
        } else if out.has_wake {
            if out.wake > refresh { next = out.wake }
        } else {
            break
        }
        if next + REFRESH > end { break }
        g_now = next
        frame(r)
    }
    g_now = end
    frame(r)
}

fn settle(ptr<core.app_runner_t> r) {
    frame(r)
    var n = 0
    for r.last_output.repaint && n < 1000 {
        g_now += REFRESH
        frame(r)
        n += 1
    }
}

// An element of the access tree, as cpui-test's Element: its id and bounds.
type found_t = struct {
    u64 id
    render.rect_t rect
    bool ok
    bool has_label
    string label
    bool modal
}

fn named(ptr<core.access_tree_node_t> n, int role, string name):bool {
    if n.role != role { return false }
    if n.has_label { return n.label == name }
    return role == core.ACCESS_ROLE_LABEL && n.has_value && n.value == name
}

fn get(ptr<core.app_runner_t> r, int role, string name):found_t {
    var tree = r.ui.accessibility()
    var out = found_t{}
    var i = 0
    for i < tree.nodes.len() {
        var n = &tree.nodes[i]
        if named(n, role, name) {
            out = found_t{id: n.id, rect: n.bounds, ok: true, has_label: n.has_label, label: n.label, modal: n.modal}
        }
        i += 1
    }
    return out
}

fn count(ptr<core.app_runner_t> r, int role):int {
    var tree = r.ui.accessibility()
    var c = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { c += 1 }
        i += 1
    }
    return c
}

// The only element of `role` (the first, when the count is checked apart).
fn only(ptr<core.app_runner_t> r, int role):found_t {
    var tree = r.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = &tree.nodes[i]
        if n.role == role { return found_t{id: n.id, rect: n.bounds, ok: true, has_label: n.has_label, label: n.label, modal: n.modal} }
        i += 1
    }
    return found_t{}
}

// The focused element's id, 0 when nothing is (the window).
fn focused(ptr<core.app_runner_t> r):u64 {
    var tree = r.ui.accessibility()
    if tree.focus == tree.root { return 0 }
    return tree.focus
}

fn is_focused(ptr<core.app_runner_t> r, int role, string name):bool {
    var f = get(r, role, name)
    return f.ok && focused(r) == f.id
}

fn click(ptr<core.app_runner_t> r, int role, string name) {
    var f = get(r, role, name)
    if !f.ok { println('no element named', name) }
    click_at(r, f.rect.x + f.rect.w / 2.0, f.rect.y + f.rect.h / 2.0)
}

fn rect_eq(render.rect_t a, render.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn center_x(render.rect_t r):f32 { return r.x + r.w / 2.0 }
fn center_y(render.rect_t r):f32 { return r.y + r.h / 2.0 }

fn hover(ptr<core.app_runner_t> r, int role, string name) {
    var f = get(r, role, name)
    move_to(r, center_x(f.rect), center_y(f.rect))
}

fn contains_rect(render.rect_t outer, render.rect_t inner):bool {
    return rect_eq(outer.intersect(inner), inner)
}

// ---------------------------------------------------------------------------
// popups.rs: hover cards
// ---------------------------------------------------------------------------

type card_t = struct {
    render.rect_t viewport
    bool has_viewport
    bool open
}

fn card_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<card_t>
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    var name = ui.button('@ada').link().response()
    s.open = ui.hover_card(name).children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has, render.rect_t view) {
        s.has_viewport = has
        s.viewport = view
        ui.button('关注').show()
    })
    ui.container_end()
}

fn test_hover_card_opens_on_a_rest() {
    var s = card_t{}
    var r = runner_for(&s as anyptr, card_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    var name = get(&r, core.ACCESS_ROLE_BUTTON, '@ada').rect
    hover(&r, core.ACCESS_ROLE_BUTTON, '@ada')
    frame(&r)
    check(!s.open && r.last_output.has_wake, 'hover card: waits for the pointer to rest')
    advance(&r, 0.7)
    check(s.open, 'hover card: open after a rest')
    var follow = get(&r, core.ACCESS_ROLE_BUTTON, '关注').rect
    check(s.has_viewport && contains_rect(s.viewport, follow), 'hover card: its viewport shows its content')
    // Across the gap between the name and the card, then on the card.
    move_to(&r, name.x + 2.0, name.y + name.h + 1.0)
    check(s.open, 'hover card: a moment to cross the gap')
    hover(&r, core.ACCESS_ROLE_BUTTON, '关注')
    advance(&r, 0.4)
    check(s.open, 'hover card: open while the pointer is on the card')
    move_to(&r, 590.0, 390.0)
    advance(&r, 0.4)
    check(!s.open, 'hover card: closed once the pointer has left both')
}

fn test_keyboard_opens_a_hover_card() {
    var s = card_t{}
    var r = runner_for(&s as anyptr, card_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    key(&r, core.KEY_TAB)
    check(s.open, 'hover card: focusing the trigger opens it at once')
    key(&r, core.KEY_TAB)
    advance(&r, 1.0)
    check(s.open, 'hover card: open while focus is in it')
    key(&r, core.KEY_ESCAPE)
    check(!s.open, 'hover card: Escape closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, '@ada'), 'hover card: focus back on the trigger')
    advance(&r, 1.0)
    check(!s.open, 'hover card: stays closed while the trigger keeps focus')
}

// ---------------------------------------------------------------------------
// popups.rs: popovers
// ---------------------------------------------------------------------------

type pop_t = struct {
    render.rect_t viewport
    bool has_viewport
    bool open
    u32 inside_clicks
}

fn pop_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<pop_t>
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    var more = ui.button('更多').response()
    s.open = ui.popover(more).children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has, render.rect_t view) {
        s.has_viewport = has
        s.viewport = view
        if ui.button('面板里的按钮').clicked() { s.inside_clicks += 1 }
    })
    ui.container_end()
}

fn test_popovers_close_and_fade_out() {
    var s = pop_t{}
    var r = runner_for(&s as anyptr, pop_ui as core.app_runner_ui_fn_t, 600.0, 400.0, true)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, '更多')
    settle(&r)
    check(s.open, 'popover: a click opens it')
    var button = get(&r, core.ACCESS_ROLE_BUTTON, '面板里的按钮').rect
    check(s.has_viewport && contains_rect(s.viewport, button), 'popover: its viewport shows its content')
    click(&r, core.ACCESS_ROLE_BUTTON, '面板里的按钮')
    check(s.open, 'popover: a click inside keeps it')
    click_at(&r, 590.0, 390.0)
    check(!s.open, 'popover: a press outside closes it')
    check(!s.has_viewport, 'popover: no viewport during fade-out')
    settle(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, '更多')
    settle(&r)
    check(s.open, 'popover: opens again')
    var at = get(&r, core.ACCESS_ROLE_BUTTON, '面板里的按钮').rect
    key(&r, core.KEY_ESCAPE)
    check(!s.open, 'popover: Escape closes it')
    advance(&r, 0.016)
    // A click there while it fades reaches nothing in it.
    var clicks = s.inside_clicks
    click_at(&r, center_x(at), center_y(at))
    check(s.inside_clicks == clicks, 'popover: a fading popover takes no clicks')
    settle(&r)
    check(count(&r, core.ACCESS_ROLE_GROUP) == 0, 'popover: gone once faded')
    // A press on the toggle is not outside; its click closes.
    click(&r, core.ACCESS_ROLE_BUTTON, '更多')
    settle(&r)
    check(s.open, 'popover: the toggle opens it')
    click(&r, core.ACCESS_ROLE_BUTTON, '更多')
    check(!s.open, 'popover: the toggle closes it')
}

type placed_t = struct {
    f32 pad
    int side
    int align
}

fn placed_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<placed_t>
    var c = ui.column().p(s.pad)
    ui.container_begin_at(&c)
    var open = ui.button('Open').response()
    ui.popover(open).side(s.side).align(s.align).w_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Inside').w_fill().show()
    })
    ui.container_end()
}

type placed_rects_t = struct {
    render.rect_t button
    render.rect_t panel
}

fn placed(int side, int align, f32 pad):placed_rects_t {
    var s = placed_t{pad: pad, side: side, align: align}
    var r = runner_for(&s as anyptr, placed_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    return placed_rects_t{button: get(&r, core.ACCESS_ROLE_BUTTON, 'Open').rect, panel: get(&r, core.ACCESS_ROLE_BUTTON, 'Inside').rect}
}

fn test_popover_goes_on_its_side() {
    var p = placed(core.SIDE_BOTTOM, core.ALIGN_START, 160.0)
    check(p.panel.y > p.button.bottom() && p.panel.x >= p.button.x, 'popover side: bottom')
    p = placed(core.SIDE_TOP, core.ALIGN_START, 160.0)
    check(p.panel.bottom() < p.button.y, 'popover side: top')
    p = placed(core.SIDE_RIGHT, core.ALIGN_START, 160.0)
    check(p.panel.x > p.button.right(), 'popover side: right')
    p = placed(core.SIDE_LEFT, core.ALIGN_START, 240.0)
    check(p.panel.right() < p.button.x, 'popover side: left')
    // Without room above, it goes below.
    p = placed(core.SIDE_TOP, core.ALIGN_START, 20.0)
    check(p.panel.y > p.button.bottom(), 'popover side: flips below')
}

fn test_popover_aligned_along_its_side() {
    var start = placed(core.SIDE_BOTTOM, core.ALIGN_START, 240.0)
    var centered = placed(core.SIDE_BOTTOM, core.ALIGN_CENTER, 240.0)
    var end = placed(core.SIDE_BOTTOM, core.ALIGN_END, 240.0)
    var button = start.button
    var d = center_x(centered.panel) - center_x(button)
    if d < 0.0 { d = -d }
    check(d < 1.0, 'popover align: centered')
    check(start.panel.x > centered.panel.x && centered.panel.x > end.panel.x, 'popover align: start, center, end')
    // The panel's padding and border are the same on both sides.
    var inset = start.panel.x - button.x
    var e = button.right() - end.panel.right() - inset
    if e < 0.0 { e = -e }
    check(e < 1.0, 'popover align: the same inset at the end')
}

// ---------------------------------------------------------------------------
// focus_return.rs: popover
// ---------------------------------------------------------------------------

fn more_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var c = ui.column().p(20.0).gap(8.0)
    ui.container_begin_at(&c)
    var more = ui.button('More').response()
    ui.popover(more).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Inside').show()
    })
    ui.container_end()
}

fn test_escape_from_a_popover_returns_to_its_trigger() {
    var s = 0
    var r = runner_for(&s as anyptr, more_ui as core.app_runner_ui_fn_t, 600.0, 500.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Inside')
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Inside'), 'popover focus: a click focuses Inside')
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(!get(&r, core.ACCESS_ROLE_BUTTON, 'Inside').ok, 'popover focus: Escape closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'More'), 'popover focus: back to More')
}

// close_popover from inside, as the Save button of cpui's form popover does.
type closer_t = struct {
    bool open
}

fn closer_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<closer_t>
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    var rename = ui.button('Rename').response()
    s.open = ui.popover(rename).w_px(260.0).children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('Save').primary().clicked() { ui.close_popover() }
    })
    ui.container_end()
}

fn test_close_popover() {
    var s = closer_t{}
    var r = runner_for(&s as anyptr, closer_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Rename')
    check(s.open, 'close_popover: open')
    click(&r, core.ACCESS_ROLE_BUTTON, 'Save')
    check(!s.open, 'close_popover: its button closes it')
}

// ---------------------------------------------------------------------------
// focus_return.rs: reveal
// ---------------------------------------------------------------------------

type tools_t = struct {
    f32 shown
    u32 clicks
    u32 builds
    bool has_shown
    bool open
    bool restore
}

fn tools_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tools_t>
    s.has_shown = false
    var c = ui.column().p(20.0).gap(8.0)
    ui.container_begin_at(&c)
    var trigger = ui.button('Tools').response()
    if trigger.clicked { s.open = !s.open }
    ui.button('Outside').show()
    var reveal = ui.reveal('tools', s.open)
    if s.restore { reveal = reveal.restore_focus(trigger) }
    var scope = reveal.begin()
    if scope.visible {
        s.builds += 1
        s.has_shown = true
        s.shown = scope.shown
        var col = ui.column().style(core.style_column().with_opacity(scope.shown))
        ui.container_begin_at(&col)
        if ui.button('Pin').clicked() { s.clicks += 1 }
        ui.container_end()
    }
    ui.reveal_end(&scope)
    ui.container_end()
}

fn test_reveal_closes_inert_and_resumes() {
    var s = tools_t{open: true}
    var r = runner_for(&s as anyptr, tools_ui as core.app_runner_ui_fn_t, 400.0, 300.0, true)
    boot(&r)
    settle(&r)
    check(s.has_shown && s.shown == 1.0, 'reveal: shown')
    var pin = get(&r, core.ACCESS_ROLE_BUTTON, 'Pin').rect

    s.open = false
    advance(&r, 0.016)
    var fading = s.shown
    check(s.has_shown && fading > 0.0 && fading < 1.0, 'reveal: still drawn while it fades out')
    check(!get(&r, core.ACCESS_ROLE_BUTTON, 'Pin').ok, 'reveal: not described while it fades out')
    // A click there reaches nothing in it.
    var clicks = s.clicks
    click_at(&r, center_x(pin), center_y(pin))
    check(s.clicks == clicks, 'reveal: a fading reveal takes no clicks')
    click(&r, core.ACCESS_ROLE_BUTTON, 'Outside')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Outside'), 'reveal: Outside focused')
    key(&r, core.KEY_TAB)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Tools'), 'reveal: Tab skips the fading Pin')

    // Reopening while it fades resumes from where it is.
    s.open = true
    advance(&r, 0.016)
    var resumed = s.shown
    check(s.has_shown && resumed > fading && resumed < 1.0, 'reveal: resumes from its progress')
    check(get(&r, core.ACCESS_ROLE_BUTTON, 'Pin').ok, 'reveal: described again')
    click(&r, core.ACCESS_ROLE_BUTTON, 'Pin')
    check(s.clicks == clicks + 1, 'reveal: takes clicks again')

    // Once fully hidden it is no longer built.
    s.open = false
    settle(&r)
    check(!s.has_shown, 'reveal: gone once hidden')
    var builds = s.builds
    frame(&r)
    check(s.builds == builds, 'reveal: not built once hidden')
}

fn test_reveal_restores_focus() {
    var s = tools_t{open: true, restore: true}
    var r = runner_for(&s as anyptr, tools_ui as core.app_runner_ui_fn_t, 400.0, 300.0, true)
    boot(&r)
    settle(&r)
    // Focus outside is kept.
    click(&r, core.ACCESS_ROLE_BUTTON, 'Outside')
    s.open = false
    advance(&r, 0.016)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Outside'), 'reveal focus: kept outside')

    // Focus inside goes back to the trigger when the caller asks.
    s.open = true
    settle(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Pin')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Pin'), 'reveal focus: Pin focused')
    s.open = false
    advance(&r, 0.016)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Tools'), 'reveal focus: back to the trigger')

    // Without a trigger, focus inside is cleared.
    s.open = true
    settle(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Pin')
    s.restore = false
    s.open = false
    advance(&r, 0.016)
    check(focused(&r) == 0, 'reveal focus: cleared without a trigger')
}

fn test_reveal_without_motion() {
    var s = tools_t{open: true}
    var r = runner_for(&s as anyptr, tools_ui as core.app_runner_ui_fn_t, 400.0, 300.0, false)
    boot(&r)
    settle(&r)
    check(s.has_shown && s.shown == 1.0, 'reveal no motion: shown')
    s.open = false
    frame(&r)
    check(!s.has_shown, 'reveal no motion: closes at once')
    check(!get(&r, core.ACCESS_ROLE_BUTTON, 'Pin').ok, 'reveal no motion: Pin gone')
}

fn main() {
    test_hover_card_opens_on_a_rest()
    test_keyboard_opens_a_hover_card()
    test_popovers_close_and_fade_out()
    test_popover_goes_on_its_side()
    test_popover_aligned_along_its_side()
    test_escape_from_a_popover_returns_to_its_trigger()
    test_close_popover()
    test_reveal_closes_inert_and_resumes()
    test_reveal_restores_focus()
    test_reveal_without_motion()
    println(g_pass, 'passed,', g_fail, 'failed')
}
