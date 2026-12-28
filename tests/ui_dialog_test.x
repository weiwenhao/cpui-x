import cpui.core as core
import cpui.render as render

// Ports of cpui's integration tests of dialogs, sheets, drawers and alert dialogs
// (tests/integration/sheet.rs, drawer.rs, popups.rs, modal_focus.rs, focus_return.rs), driven
// the way cpui-test's Harness drives them: each action is one frame, at a clock that stands
// still until advanced, with motion off unless a test animates.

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

// ---------------------------------------------------------------------------
// sheet.rs
// ---------------------------------------------------------------------------

type sheet_app_t = struct {
    int side
}

fn sheet_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<sheet_app_t>
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    if ui.button('Open').clicked() { ui.open_dialog('panel') }
    var sheet = ui.sheet('panel').title('Panel').side(s.side).size(200.0).begin()
    if sheet.shown {
        ui.spacer()
        if ui.button('Done').clicked() { ui.close_dialog('panel') }
    }
    ui.sheet_end(&sheet)
    ui.container_end()
}

fn sheet_rect(int side):render.rect_t {
    var s = sheet_app_t{side: side}
    var r = runner_for(&s as anyptr, sheet_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    return only(&r, core.ACCESS_ROLE_DIALOG).rect
}

fn test_sheet_floats_beside_its_edge() {
    // In a 600 x 400 window, a sheet 200 deep keeps 8 off every edge of the window.
    check(rect_eq(sheet_rect(core.SIDE_RIGHT), render.rect_new(392.0, 8.0, 200.0, 384.0)), 'sheet: right')
    check(rect_eq(sheet_rect(core.SIDE_LEFT), render.rect_new(8.0, 8.0, 200.0, 384.0)), 'sheet: left')
    check(rect_eq(sheet_rect(core.SIDE_TOP), render.rect_new(8.0, 8.0, 584.0, 200.0)), 'sheet: top')
    check(rect_eq(sheet_rect(core.SIDE_BOTTOM), render.rect_new(8.0, 192.0, 584.0, 200.0)), 'sheet: bottom')
}

fn test_sheet_escape_scrim_and_button_close_it() {
    var s = sheet_app_t{side: core.SIDE_RIGHT}
    var r = runner_for(&s as anyptr, sheet_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 1, 'sheet: open')
    var d = only(&r, core.ACCESS_ROLE_DIALOG)
    check(d.has_label && d.label == 'Panel' && d.modal, 'sheet: named by its title, modal')
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'sheet: Escape')

    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 1, 'sheet: open again')
    // Outside the sheet, on the scrim; after the double click that opened it.
    advance(&r, 0.6)
    click_at(&r, 100.0, 300.0)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'sheet: a click on the scrim')

    advance(&r, 0.6)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Done')
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'sheet: its own button')
}

fn test_sheet_under_takes_no_clicks() {
    var s = sheet_app_t{side: core.SIDE_RIGHT}
    var r = runner_for(&s as anyptr, sheet_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    var b = get(&r, core.ACCESS_ROLE_BUTTON, 'Open').rect
    var x = b.x + b.w / 2.0
    var y = b.y + b.h / 2.0
    click_at(&r, x, y)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 1, 'sheet: opened by its button')
    // The button is under the scrim: the click closes the sheet and does not open it again.
    advance(&r, 0.6)
    click_at(&r, x, y)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'sheet: what is under it takes no clicks')
}

fn test_sheet_spacer_pushes_buttons_down() {
    var s = sheet_app_t{side: core.SIDE_RIGHT}
    var r = runner_for(&s as anyptr, sheet_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    var sheet = only(&r, core.ACCESS_ROLE_DIALOG).rect
    var done = get(&r, core.ACCESS_ROLE_BUTTON, 'Done').rect
    check(sheet.y + sheet.h - (done.y + done.h) < 30.0, 'sheet: a spacer pushes the buttons to the bottom')
}

fn test_sheet_returns_focus() {
    var s = sheet_app_t{side: core.SIDE_RIGHT}
    var r = runner_for(&s as anyptr, sheet_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Done')
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Open'), 'sheet: its own button returns focus')

    advance(&r, 0.6)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Open'), 'sheet: Escape returns focus')
}

// ---------------------------------------------------------------------------
// drawer.rs
// ---------------------------------------------------------------------------

type drawn_t = struct {
    bool shown
    u32 dismissed
}

fn drawn_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<drawn_t>
    if ui.button('Open').clicked() { ui.open_dialog('drawer') }
    var drawer = ui.drawer('drawer').title('Move goal')
    s.shown = drawer.children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Submit').show()
    })
    if ui.dialog_dismissed('drawer') { s.dismissed += 1 }
}

fn drawer_hold(ptr<core.app_runner_t> r, f32 x, f32 y, f32 by) {
    move_to(r, x, y)
    press(r)
    move_to(r, x, y + by)
}

fn drawer_release(ptr<core.app_runner_t> r, bool cancel) {
    r.ui.ctx.input.released = true
    r.ui.ctx.input.down = false
    r.ui.ctx.input.cancel = cancel
    frame(r)
    frame(r)
}

fn test_drawer_closes_when_dragged_down() {
    var s = drawn_t{}
    var r = runner_for(&s as anyptr, drawn_ui as core.app_runner_ui_fn_t, 400.0, 300.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    check(s.shown, 'drawer: shown')
    var panel = get(&r, core.ACCESS_ROLE_DIALOG, 'Move goal')
    check(panel.ok, 'drawer: named by its title')
    var gx = 200.0 as f32
    var gy = panel.rect.y + 8.0
    // A little way, and it stays, back where it was: at once, as motion is off.
    drawer_hold(&r, gx, gy, 10.0)
    drawer_release(&r, false)
    check(s.shown, 'drawer: a short drag keeps it')
    check(rect_eq(get(&r, core.ACCESS_ROLE_DIALOG, 'Move goal').rect, panel.rect), 'drawer: back where it was')
    // Most of its height, and it goes when let go, even outside the window, but not before.
    drawer_hold(&r, gx, gy, 200.0)
    leave(&r)
    check(s.shown, 'drawer: not before it is let go')
    drawer_release(&r, false)
    check(!s.shown, 'drawer: let go far down, it closes')
    check(s.dismissed == 1, 'drawer: a dismissal')
    // A cancelled drag keeps it open, and Escape closes it.
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    drawer_hold(&r, gx, gy, 200.0)
    drawer_release(&r, true)
    check(s.shown, 'drawer: a cancelled drag keeps it')
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(!s.shown, 'drawer: Escape')
    check(s.dismissed == 2, 'drawer: Escape is a dismissal')
}

// ---------------------------------------------------------------------------
// popups.rs
// ---------------------------------------------------------------------------

type modal_app_t = struct {
    render.rect_t base
    render.rect_t inside
    u32 base_clicks
    u32 inside_clicks
    u32 dismissed
    bool open
    bool close
}

fn modal_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<modal_app_t>
    var c = ui.column().p(20.0).w_fill().h_fill()
    ui.container_begin_at(&c)
    var b = ui.button('底层按钮').response()
    s.base = b.last_rect
    if b.clicked { s.base_clicks += 1 }
    if s.open { ui.open_dialog('modal') }
    var d = ui.dialog('modal').title('确认').begin()
    if d.shown {
        var r = ui.button('确定').response()
        s.inside = r.last_rect
        if r.clicked { s.inside_clicks += 1 }
    }
    ui.dialog_end(&d)
    if s.close {
        s.close = false
        ui.close_dialog('modal')
    }
    if ui.dialog_dismissed('modal') { s.dismissed += 1 }
    s.open = ui.is_dialog_open('modal')
    ui.container_end()
}

fn click_center(ptr<core.app_runner_t> r, render.rect_t rect) {
    click_at(r, rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

fn test_dialogs_block_the_window() {
    var s = modal_app_t{open: true}
    var r = runner_for(&s as anyptr, modal_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    frame(&r)
    click_center(&r, s.base)
    check(s.base_clicks == 0 && !s.open && s.dismissed == 1, 'dialog: a click on the scrim closes it, not the button under it')
    s.open = true
    frame(&r)
    frame(&r)
    click_center(&r, s.inside)
    check(s.inside_clicks == 1 && s.open, 'dialog: its own button takes the click')
    key(&r, core.KEY_ESCAPE)
    check(!s.open && s.dismissed == 2, 'dialog: Escape closes it')
    // The app's own close is not a dismissal.
    s.open = true
    frame(&r)
    s.close = true
    frame(&r)
    frame(&r)
    check(!s.open && s.dismissed == 2, 'dialog: close_dialog is not a dismissal')
    click_center(&r, s.base)
    check(s.base_clicks == 1, 'dialog: once closed, the window takes clicks')
}

type opener_t = struct {
    render.rect_t base
    u32 dismissed
    bool open
}

fn opener_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<opener_t>
    var b = ui.button('打开文件').response()
    s.base = b.last_rect
    if b.clicked { s.open = true }
    if s.open { ui.open_dialog('d') }
    ui.dialog('d').title('打开这个文件？').children(fn(ptr<core.ui_core_t> ui) {
        ui.button('打开').show()
    })
    if ui.dialog_dismissed('d') { s.dismissed += 1 }
    s.open = ui.is_dialog_open('d')
}

fn test_double_click_that_opened_a_dialog() {
    var s = opener_t{}
    var r = runner_for(&s as anyptr, opener_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    frame(&r)
    var at = s.base
    click_center(&r, at)
    check(s.open, 'double click: the first click opens it')
    // The second lands on the scrim, where the button was: it continues the double click.
    click_center(&r, at)
    check(s.open && s.dismissed == 0, 'double click: the second leaves it open')
    // A click of its own, once the double click is over, closes it as ever.
    advance(&r, 0.6)
    click_center(&r, at)
    check(!s.open && s.dismissed == 1, 'double click: a later click closes it')
}

fn test_dialogs_fade_without_taking_input() {
    var s = modal_app_t{}
    var r = runner_for(&s as anyptr, modal_ui as core.app_runner_ui_fn_t, 600.0, 400.0, true)
    boot(&r)
    s.open = true
    advance(&r, 0.016)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 1, 'fade: shown from the first frame')
    settle(&r)
    key(&r, core.KEY_ESCAPE)
    check(!s.open, 'fade: Escape closes it')
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 1, 'fade: still drawn while it fades out')
    // A click where its button is reaches nothing in it.
    click_center(&r, s.inside)
    check(s.inside_clicks == 0, 'fade: a closing dialog takes no input')
    settle(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'fade: gone once faded out')
}

// ---------------------------------------------------------------------------
// modal_focus.rs
// ---------------------------------------------------------------------------

type alert_app_t = struct {
    u32 confirmed
    u32 dismissed
}

fn alert_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<alert_app_t>
    if ui.button('Open alert').clicked() { ui.open_dialog('alert') }
    var alert = ui.alert_dialog('alert', 'Question').cancel('Cancel').confirm('Confirm')
    if alert.confirmed() { s.confirmed += 1 }
    if ui.dialog_dismissed('alert') { s.dismissed += 1 }
}

fn alert_presses_keep_focus(ptr<core.app_runner_t> r, string button) {
    var chosen = get(r, core.ACCESS_ROLE_BUTTON, button).id
    var panel = only(r, core.ACCESS_ROLE_DIALOG).rect
    // On the backdrop, then on the panel's padding.
    click_at(r, 2.0, 2.0)
    check(focused(r) == chosen, 'alert: a press on the backdrop keeps the button focused')
    click_at(r, panel.x + 2.0, panel.y + 2.0)
    check(focused(r) == chosen, 'alert: a press on the panel padding keeps the button focused')
}

fn test_alert_blank_presses_keep_focus() {
    var s = alert_app_t{}
    var r = runner_for(&s as anyptr, alert_ui as core.app_runner_ui_fn_t, 400.0, 300.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open alert')
    frame(&r)
    // The default button, then the other one chosen with Tab.
    alert_presses_keep_focus(&r, 'Confirm')
    key(&r, core.KEY_TAB)
    alert_presses_keep_focus(&r, 'Cancel')
    key(&r, core.KEY_ENTER)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'alert: Enter closes it')
    check(s.confirmed == 0 && s.dismissed == 1, 'alert: Enter chose Cancel')
    // Confirming is the app's answer, not a dismissal.
    advance(&r, 0.6)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open alert')
    frame(&r)
    key(&r, core.KEY_ENTER)
    check(s.confirmed == 1 && s.dismissed == 1, 'alert: confirming is not a dismissal')
}

fn nested_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var c = ui.column().p(20.0).gap(8.0)
    ui.container_begin_at(&c)
    if ui.button('A').clicked() { ui.open_dialog('a') }
    var a = ui.dialog('a').title('DA').begin()
    if a.shown {
        if ui.button('OpenB').clicked() { ui.open_dialog('b') }
        var b = ui.dialog('b').title('DB').begin()
        if b.shown {
            var close = ui.button('CloseB').response()
            ui.focus_on_open(close)
            if close.clicked { ui.close_dialog('b') }
        }
        ui.dialog_end(&b)
    }
    ui.dialog_end(&a)
    ui.container_end()
}

fn test_nested_dialogs_return_focus() {
    var s = 0
    var r = runner_for(&s as anyptr, nested_ui as core.app_runner_ui_fn_t, 600.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'A')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'OpenB')
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'CloseB'), 'nested: focus_on_open')
    click(&r, core.ACCESS_ROLE_BUTTON, 'CloseB')
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'OpenB'), 'nested: closing B returns focus to OpenB')
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'A'), 'nested: Escape from A returns focus to A')
}

type entry_app_t = struct {
    render.rect_t viewport
    bool has_viewport
    bool disabled
    bool outside
    bool has_explicit
    bool explicit
    bool keep_open
    bool reopen
}

fn entry_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<entry_app_t>
    var trigger = ui.button('Open').response()
    if trigger.clicked || s.keep_open { ui.open_dialog('entry') }
    if s.reopen {
        s.reopen = false
        ui.close_dialog('entry')
        ui.open_dialog('entry')
    }
    var d = ui.dialog('entry').title('Entry').begin()
    if d.shown {
        var next = ui.button('Continue').response()
        var c = ui.scroll().h_px(70.0).w_fill()
        ui.container_begin_at(&c)
        var inner = ui.column().h_px(220.0)
        ui.container_begin_at(&inner)
        ui.container_end()
        var back = ui.button('Back').disabled(s.disabled).response()
        if s.outside { ui.focus_on_open(trigger) } else { ui.focus_on_open(back) }
        var area = ui.container_end()
        if trigger.clicked { ui.scroll_to(area.id, 0.0) }
        var v = ui.scroll_viewport(area.id)
        s.has_viewport = v[0]
        s.viewport = v[1]
        if s.has_explicit {
            s.has_explicit = false
            var disabled = ui.button('Disabled').disabled(true).response()
            // Ui::focus
            if s.explicit { ui.ctx.request_widget_focus(next.id) } else { ui.ctx.request_widget_focus(disabled.id) }
        }
    }
    ui.dialog_end(&d)
}

fn test_dialog_nominates_focus_once_per_opening() {
    var s = entry_app_t{has_explicit: true, explicit: false}
    var r = runner_for(&s as anyptr, entry_ui as core.app_runner_ui_fn_t, 480.0, 220.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Back'), 'entry: the nominated button has focus')
    s.keep_open = true
    // cpui reads the viewport in the opening frame: its Ui::scroll_viewport registers the read
    // (read_scroll_viewport), so a viewport that moves asks for another pass. nax's
    // Ui::scroll_viewport (core/ui_core.x) does not yet, so it is read a frame later here.
    frame(&r)
    var back = get(&r, core.ACCESS_ROLE_BUTTON, 'Back').rect
    check(s.has_viewport && rect_eq(back.intersect(s.viewport), back), 'entry: target scrolled into view')
    key(&r, core.KEY_TAB)
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Continue'), 'entry: Tab moves on')
    s.keep_open = false
    s.reopen = true
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Back'), 'entry: once per opening, reopened')
    key(&r, core.KEY_ESCAPE)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Open'), 'entry: Escape returns focus')

    advance(&r, 0.6)
    s.has_explicit = true
    s.explicit = true
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Continue'), 'entry: an explicit focus wins')
    key(&r, core.KEY_ESCAPE)

    var k = 0
    for k < 2 {
        var outside = k == 1
        s.outside = outside
        s.disabled = !outside
        advance(&r, 0.6)
        click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
        check(focused(&r) == 0, 'entry: an unavailable target is ignored')
        if !outside {
            s.disabled = false
            frame(&r)
            check(focused(&r) == 0, 'entry: no retry after enabling')
        }
        key(&r, core.KEY_ESCAPE)
        k += 1
    }
}

// ---------------------------------------------------------------------------
// focus_return.rs
// ---------------------------------------------------------------------------

type page_t = struct {
    bool trigger
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    var c = ui.column().p(20.0).gap(8.0)
    ui.container_begin_at(&c)
    var more = ui.button('More').response()
    ui.popover(more).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Inside').show()
    })
    // Keyed, so that taking it away leaves the ids of the others alone.
    var rename = false
    if s.trigger {
        ui.key_enter_str('rename')
        rename = ui.button('Rename').clicked()
        ui.key_leave()
    }
    if rename { ui.open_dialog('rename') }
    var d = ui.dialog('rename').title('Rename').begin()
    if d.shown {
        ui.button('Keep').show()
        if ui.button('Done').clicked() { ui.close_dialog('rename') }
    }
    ui.dialog_end(&d)
    if ui.button('Delete').clicked() { ui.open_dialog('delete') }
    ui.alert_dialog('delete', 'Delete?').confirm('Yes').confirmed()
    if ui.button('Goal').clicked() { ui.open_dialog('goal') }
    ui.drawer('goal').title('Goal').children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Set').show()
    })
    ui.container_end()
}

fn test_dialog_returns_focus_however_it_closes() {
    var s = page_t{trigger: true}
    var r = runner_for(&s as anyptr, page_ui as core.app_runner_ui_fn_t, 600.0, 500.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Rename')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Keep')
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Keep'), 'focus return: a click focuses Keep')
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'focus return: Escape closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Rename'), 'focus return: after Escape')

    advance(&r, 0.6)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Rename')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Done')
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'focus return: Done closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Rename'), 'focus return: after its button')

    advance(&r, 0.6)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Rename')
    frame(&r)
    advance(&r, 0.6)
    click_at(&r, 590.0, 490.0)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'focus return: the scrim closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Rename'), 'focus return: after the scrim')
}

fn test_dialog_whose_trigger_is_gone() {
    var s = page_t{trigger: true}
    var r = runner_for(&s as anyptr, page_ui as core.app_runner_ui_fn_t, 600.0, 500.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Rename')
    frame(&r)
    s.trigger = false
    frame(&r)
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'trigger gone: closed')
    check(focused(&r) == 0, 'trigger gone: nothing is focused')
}

fn test_alert_and_drawer_return_focus() {
    var s = page_t{trigger: true}
    var r = runner_for(&s as anyptr, page_ui as core.app_runner_ui_fn_t, 600.0, 500.0, false)
    boot(&r)
    // More, Rename, Delete (cpui's page has a select first).
    key(&r, core.KEY_TAB)
    key(&r, core.KEY_TAB)
    key(&r, core.KEY_TAB)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Delete'), 'alert focus: Tab to Delete')
    key(&r, core.KEY_ENTER)
    frame(&r)
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Yes'), 'alert focus: the confirming button has focus')
    key(&r, core.KEY_ENTER)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'alert focus: Enter confirms')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Delete'), 'alert focus: back to Delete')

    click(&r, core.ACCESS_ROLE_BUTTON, 'Goal')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Set')
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(count(&r, core.ACCESS_ROLE_DIALOG) == 0, 'drawer focus: Escape closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'Goal'), 'drawer focus: back to Goal')
}

// ---------------------------------------------------------------------------
// Ids
// ---------------------------------------------------------------------------

fn dialog_id_is(string key) {
    var want = core.ui_core_with_str(core.ui_core_with_str(core.id_root(), 'dialog'), key)
    check(core.context_dialog_id(key) == want, 'dialog id hashes the key on its own')
}

fn test_dialog_ids() {
    // Id::ROOT.with(("dialog", key)), whatever the key's length.
    dialog_id_is('a')
    dialog_id_is('abc')
    dialog_id_is('rename')
    dialog_id_is('seven77')
    dialog_id_is('downloads')
    dialog_id_is('fifteen-chars-x')
}

fn main() {
    test_dialog_ids()
    test_sheet_floats_beside_its_edge()
    test_sheet_escape_scrim_and_button_close_it()
    test_sheet_under_takes_no_clicks()
    test_sheet_spacer_pushes_buttons_down()
    test_sheet_returns_focus()
    test_drawer_closes_when_dragged_down()
    test_dialogs_block_the_window()
    test_double_click_that_opened_a_dialog()
    test_dialogs_fade_without_taking_input()
    test_alert_blank_presses_keep_focus()
    test_nested_dialogs_return_focus()
    test_dialog_nominates_focus_once_per_opening()
    test_dialog_returns_focus_however_it_closes()
    test_dialog_whose_trigger_is_gone()
    test_alert_and_drawer_return_focus()
    println(g_pass, 'passed,', g_fail, 'failed')
}
