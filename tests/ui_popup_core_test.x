import cpui.core as core
import cpui.render as render

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// ---------------------------------------------------------------------------
// Placement (layout.rs float_origin, beside, float_room)
// ---------------------------------------------------------------------------

fn test_placement() {
    var window = render.rect_new(0.0, 0.0, 300.0, 200.0)
    var size = render.rect_new(0.0, 0.0, 100.0, 60.0)
    // Room below: a Below float opens under its anchor, FLOAT_GAP away.
    var top_anchor = render.rect_new(20.0, 20.0, 80.0, 30.0)
    var p0 = core.layout_float_origin(core.place_below(top_anchor), size, 0.0, 0.0, window)
    check(p0.x == 20.0 && p0.y == 54.0, 'below opens under the anchor')
    // No room below but room above: it flips above.
    var low_anchor = render.rect_new(20.0, 150.0, 80.0, 30.0)
    var p1 = core.layout_float_origin(core.place_below(low_anchor), size, 0.0, 0.0, window)
    check(p1.y == 150.0 - 4.0 - 60.0, 'below flips above when only above has room')
    // Top asked with room on both sides stays on top.
    var mid_anchor = render.rect_new(20.0, 85.0, 80.0, 30.0)
    var p2 = core.layout_float_origin(core.place_anchored(mid_anchor, core.SIDE_TOP, core.ALIGN_START), render.rect_new(0.0, 0.0, 100.0, 20.0), 0.0, 0.0, window)
    check(p2.y == 85.0 - 4.0 - 20.0, 'top stays on top when both sides have room')
    // Neither side holds it: the roomier side, then clamped inside.
    var tall = render.rect_new(0.0, 0.0, 100.0, 150.0)
    var near_top = render.rect_new(20.0, 60.0, 80.0, 20.0)
    var p3 = core.layout_float_origin(core.place_below(near_top), tall, 0.0, 0.0, window)
    check(p3.y == 200.0 - 4.0 - 150.0, 'neither fits: roomier side below, clamped')
    var near_bottom = render.rect_new(20.0, 120.0, 80.0, 20.0)
    var p4 = core.layout_float_origin(core.place_anchored(near_bottom, core.SIDE_BOTTOM, core.ALIGN_START), tall, 0.0, 0.0, window)
    check(p4.y == 4.0, 'neither fits: roomier side above, clamped')
    // Right side with no room flips left.
    var right_anchor = render.rect_new(250.0, 20.0, 40.0, 20.0)
    var p5 = core.layout_float_origin(core.place_anchored(right_anchor, core.SIDE_RIGHT, core.ALIGN_START), size, 0.0, 0.0, window)
    check(p5.x == 250.0 - 4.0 - 100.0 && p5.y == 20.0, 'right flips left when only left has room')
    // A point opens away from itself near the far edges, and stays put otherwise.
    var at = core.place_at(280.0, 190.0)
    var p6 = core.layout_float_origin(at, size, 0.0, 0.0, window)
    check(p6.x == 300.0 - 4.0 - 100.0 && p6.y == 200.0 - 4.0 - 60.0, 'plain At only clamps')
    at.pointer = true
    var p7 = core.layout_float_origin(at, size, 0.0, 0.0, window)
    check(p7.x == 180.0 && p7.y == 130.0, 'pointer At flips up and left')
    var at2 = core.place_at(30.0, 40.0)
    at2.pointer = true
    var p8 = core.layout_float_origin(at2, size, 0.0, 0.0, window)
    check(p8.x == 30.0 && p8.y == 40.0, 'pointer At with room stays at the point')
    // float_room: the taller side of the anchor, or the window where no side is named.
    check(core.layout_float_room(core.place_below(low_anchor), window) == 150.0, 'float room above')
    check(core.layout_float_room(core.place_below(top_anchor), window) == 150.0, 'float room below')
    check(core.layout_float_room(core.place_center(), window) == 200.0, 'float room of a centered float')
    check(core.layout_float_room(core.place_anchored(top_anchor, core.SIDE_RIGHT, core.ALIGN_START), window) == 200.0, 'float room beside')
}

// Ported from layout/tests.rs: the float tests that the placement code above serves.
fn fixed(f32 w, f32 h):core.style_t {
    return core.style_default().w_px(w).h_px(h)
}

fn pointer_float(f32 x, f32 y, f32 w, f32 h):render.rect_t {
    var t = core.layout_tree_new()
    t.open(fixed(400.0, 300.0))
    var menu = t.open_pointer_float(core.style_default(), core.place_at(x, y))
    t.leaf(fixed(w, h), 0.0, 0.0)
    t.close()
    t.layout()
    return t.nodes[menu].rect
}

fn rect_is(render.rect_t r, f32 x, f32 y, f32 w, f32 h):bool {
    return r.x == x && r.y == y && r.w == w && r.h == h
}

fn tall_float(int side):f32 {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 300.0))
    var anchor = render.rect_new(10.0, 200.0, 60.0, 20.0)
    var panel = t.open_float(core.style_default(), core.place_anchored(anchor, side, core.ALIGN_START))
    t.leaf(fixed(60.0, 197.0), 0.0, 0.0)
    t.close()
    t.layout()
    return t.nodes[panel].rect.y
}

fn below_float(render.rect_t anchor):render.rect_t {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 100.0))
    var menu = t.open_float(core.style_default(), core.place_below(anchor))
    t.leaf(fixed(80.0, 30.0), 0.0, 0.0)
    t.close()
    t.layout()
    return t.nodes[menu].rect
}

fn test_layout_floats() {
    // floats_flip_above_and_stay_inside_the_window
    check(rect_is(below_float(render.rect_new(10.0, 70.0, 50.0, 20.0)), 10.0, 36.0, 80.0, 30.0), 'no room below, so above')
    check(below_float(render.rect_new(180.0, 0.0, 20.0, 20.0)).x == 116.0, 'overflows right: moved inside, 4 from the edge')
    // a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit
    check(rect_is(pointer_float(20.0, 20.0, 100.0, 80.0), 20.0, 20.0, 100.0, 80.0), 'room on both sides: down and right of the point')
    check(rect_is(pointer_float(380.0, 280.0, 100.0, 80.0), 280.0, 200.0, 100.0, 80.0), 'near the bottom right: up and left of it')
    check(rect_is(pointer_float(380.0, 20.0, 100.0, 80.0), 280.0, 20.0, 100.0, 80.0), 'cramped on x only: x flips')
    check(rect_is(pointer_float(20.0, 280.0, 100.0, 80.0), 20.0, 200.0, 100.0, 80.0), 'cramped on y only: y flips')
    check(rect_is(pointer_float(10.0, 10.0, 500.0, 400.0), 4.0, 4.0, 500.0, 400.0), 'too large for either side: kept inside')
    // a_float_too_tall_for_either_side_opens_on_the_roomier_one
    check(tall_float(core.SIDE_BOTTOM) == 4.0, 'too tall: bottom asked, roomier above')
    check(tall_float(core.SIDE_TOP) == 4.0, 'too tall: top asked, roomier above')
    // a_panel_takes_the_room_on_the_roomier_side
    var window = render.rect_new(0.0, 0.0, 300.0, 200.0)
    var anchor = render.rect_new(10.0, 120.0, 80.0, 20.0)
    check(core.layout_float_room(core.place_below(anchor), window) == 120.0, 'room above a low anchor')
    check(core.layout_float_room(core.place_anchored(anchor, core.SIDE_TOP, core.ALIGN_START), window) == 120.0, 'room of a top panel')
    check(core.layout_float_room(core.place_below(render.rect_new(10.0, 20.0, 80.0, 20.0)), window) == 160.0, 'room below a high anchor')
    check(core.layout_float_room(core.place_center(), window) == 200.0, 'a dialog takes the window')
    // Every float is recorded in preorder for its layer.
    var t = core.layout_tree_new()
    t.open(fixed(100.0, 100.0))
    var f1 = t.open_float(core.style_default(), core.place_center())
    var f2 = t.open_float(core.style_default(), core.place_center())
    t.close()
    t.close()
    var f3 = t.open_pointer_float(core.style_default(), core.place_at(1.0, 1.0))
    t.close()
    check(t.floats.len() == 3 && t.floats[0] == f1 && t.floats[1] == f2 && t.floats[2] == f3, 'floats recorded in preorder')
    check(t.nodes[f3].floating.pointer && !t.nodes[f1].floating.pointer, 'pointer float marked')
}

// ---------------------------------------------------------------------------
// heading_to_panel
// ---------------------------------------------------------------------------

fn test_heading_to_panel() {
    var panel = render.rect_new(100.0, 0.0, 60.0, 100.0)
    check(core.menu_heading_to_panel(50.0, 40.0, panel, 55.0, 40.0, 60.0, 38.0), 'moving right inside the triangle heads to the panel')
    check(!core.menu_heading_to_panel(50.0, 40.0, panel, 60.0, 40.0, 55.0, 40.0), 'moving left does not')
    check(!core.menu_heading_to_panel(50.0, 40.0, panel, 55.0, 40.0, 60.0, 80.0), 'moving out of the triangle does not')
    var left_panel = render.rect_new(0.0, 0.0, 40.0, 100.0)
    check(core.menu_heading_to_panel(80.0, 50.0, left_panel, 75.0, 50.0, 70.0, 50.0), 'a panel on the left: moving left heads to it')
    check(!core.menu_heading_to_panel(50.0, 40.0, render.rect_t{}, 55.0, 40.0, 60.0, 40.0), 'an empty panel is never headed to')
}

// ---------------------------------------------------------------------------
// A select-like widget: popup_button + float_shown + inert_unless + menu_panel + menu_row
// ---------------------------------------------------------------------------

pub type pop_app_t = struct {
    core.popup_button_t button
    core.menu_outcome_t outcome
    [u64; 3] rows
    u64 panel_id
    u32 panel_node
    u32 button_node
    int value
    int chosen
    int closes
    f32 shown
    bool panel_built
    bool menu_mode
    bool refocus
    bool toggled_row
    bool toggled_on
}

fn pop_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<pop_app_t>
    var b = ui.popup_button(core.keyset_activate(), s.menu_mode)
    var node = ui.popup_button_box_begin(&b, core.popup_button_box_t{width: core.sizing_fixed(120.0), height: 32.0, px: 10.0, gap: 8.0})
    var text = ui.push_text('Pick')
    ui.text_leaf_range(text, ui.theme.font_size, ui.theme.foreground, false)
    ui.spacer()
    ui.popup_button_box_end()
    s.button_node = node
    ui.popup_dismiss(&b, s.refocus)
    var list = core.ui_core_with_str(b.response.id, 'options')
    var open = b.open
    var shown = ui.float_shown(list, open)
    s.shown = shown
    s.panel_built = false
    var chosen = -1
    if shown > 0.0 {
        var anchor = b.response.last_rect
        var place = core.place_below(anchor).following(b.response.id)
        var style = ui.menu_panel_style().w_px(anchor.w).with_opacity(shown)
        var inert = ui.inert_begin(open)
        var panel = ui.menu_panel_begin(place, style, core.ACCESS_ROLE_LIST_BOX)
        s.panel_id = panel.layer.id
        s.panel_node = panel.layer.node
        var i = 0
        for i < 3 {
            var label = ui.push_text('Option')
            var row = core.menu_row(label)
            if s.toggled_row && i == 2 {
                row.has_toggled = true
                row.toggled = s.toggled_on
            } else {
                row.has_checked = true
                row.checked = i == s.value
            }
            var r = ui.menu_row(row)
            s.rows[i] = r.id
            if r.clicked {
                chosen = i
                if row.has_toggled { s.toggled_on = !s.toggled_on }
            }
            i += 1
        }
        s.outcome = ui.menu_panel_end(&panel)
        ui.inert_end(&inert)
        s.panel_built = true
    }
    if chosen >= 0 && open && s.outcome.chosen {
        s.value = chosen
        s.closes += 1
        ui.popup_close(&b)
    }
    if chosen >= 0 { s.chosen = chosen }
    ui.popup_describe(&b, node, text, false, text)
    s.button = b
}

fn center_of(ptr<core.app_runner_t> runner, u64 id):(f32, f32) {
    var r = runner.ui.ctx.full_rect_of(id)
    return (r[1].x + r[1].w / 2.0, r[1].y + r[1].h / 2.0)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y, f64 now) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    runner.run_frame(now)
    runner.push_pointer_up(x, y)
    runner.run_frame(now + 0.01)
}

fn key_at(ptr<core.app_runner_t> runner, int key, f64 now) {
    runner.push_key_down(key)
    runner.run_frame(now)
    runner.push_key_up(key)
    runner.run_frame(now + 0.01)
}

// The last record of `id` in Context::access, as the last pass declared them.
fn access_of(ptr<core.app_runner_t> runner, u64 id):core.access_t {
    var i = runner.ui.ctx.access.len() - 1
    for i >= 0 {
        if runner.ui.ctx.access[i].id == id { return runner.ui.ctx.access[i] }
        i -= 1
    }
    return core.access_t{}
}

fn test_popup_button_select() {
    var s = pop_app_t{refocus: true}
    var app = core.app_runner_app_new(&s as anyptr, pop_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 320.0 as f32, 240.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    var bid = s.button.id
    check(bid == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_SELECT, 0 as u32), 'popup button id is the first Select')
    check(!s.button.open && !s.panel_built, 'closed at first')
    var acc = access_of(&runner, bid)
    check(acc.id == bid && acc.role == core.ACCESS_ROLE_COMBO_BOX && acc.has_expanded && !acc.expanded, 'button described as a collapsed combo box')

    // A click opens it; the panel fades in under the button.
    var c = center_of(&runner, bid)
    click_at(&runner, c[0], c[1], 0.1)
    check(s.button.open && runner.ui.popup_is_open(bid), 'click opens the popup')
    runner.run_frame(0.5)
    runner.run_frame(1.0)
    check(s.panel_built && s.shown == 1.0, 'panel fully shown after the fade')
    var br = runner.ui.ctx.full_rect_of(bid)
    var pr = runner.ui.ctx.full_rect_of(s.panel_id)
    // The button sits at the window's edge: the panel keeps FLOAT_GAP from it.
    check(pr[0] && pr[1].y == br[1].bottom() + 4.0 && pr[1].x == br[1].x + 4.0, 'panel opens below the button, clamped inside the window')
    check(pr[1].w == br[1].w, 'panel as wide as the button')
    check(runner.ui.ctx.layer_of_node(s.panel_node) == 1 as u16 && runner.ui.ctx.layer_of_node(s.button_node) == 0 as u16, 'panel on its own layer above the base')
    check(runner.ui.ctx.layer_parents.len() == 2 && runner.ui.ctx.layer_parents[1] == 0 as u16, 'layer parents: the panel layer opens from the base layer')
    acc = access_of(&runner, bid)
    check(acc.expanded, 'button described as expanded')
    var pacc = access_of(&runner, s.panel_id)
    check(pacc.id == s.panel_id && pacc.role == core.ACCESS_ROLE_LIST_BOX, 'panel described as a list box')
    var racc = access_of(&runner, s.rows[0])
    check(racc.role == core.ACCESS_ROLE_LIST_BOX_OPTION && racc.has_selected && racc.selected, 'current row described as a selected option')
    var r1 = runner.ui.ctx.full_rect_of(s.rows[1])
    check(r1[0] && pr[1].contains(r1[1].x + 1.0, r1[1].y + 1.0), 'rows laid out inside the panel')

    // Pointer over a row: inside the panel; over the base: outside.
    var rc = center_of(&runner, s.rows[1])
    runner.push_pointer_move(rc[0], rc[1])
    runner.run_frame(1.1)
    check(runner.ui.ctx.pointer_inside(s.panel_id), 'pointer over a row is inside the panel')
    // The hovered row is the active one, which the indicator follows.
    // Ui::local((panel, "menu")) at the root, where the select is declared.
    var st = *runner.ui.local_mut_pair(s.panel_id, 'menu', core.menu_state_t{})
    check(st.has_active && st.active == s.rows[1], 'hovered row becomes the active row')
    check(st.has_pointer && st.pointer_x == rc[0], 'menu state keeps the pointer')

    // Clicking a row chooses it, closes the popup and returns focus to the button.
    click_at(&runner, rc[0], rc[1], 1.2)
    check(s.value == 1 && s.closes == 1, 'clicked row chosen')
    check(!runner.ui.popup_is_open(bid), 'choice closes the popup')
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == bid, 'choice returns focus to the button')
    runner.run_frame(1.3)
    check(!s.button.open && s.panel_built && s.shown < 1.0, 'closed panel fades out')
    runner.run_frame(2.0)
    runner.run_frame(2.5)
    check(!s.panel_built && s.shown == 0.0, 'faded panel is no longer declared')

    // Enter on the focused button opens it; Escape closes it and keeps focus on the button.
    key_at(&runner, core.KEY_ENTER, 3.0)
    check(s.button.open, 'Enter opens the popup')
    runner.run_frame(3.5)
    check(runner.ui.ctx.has_escape_target, 'open popup is an Escape target')
    key_at(&runner, core.KEY_ESCAPE, 4.0)
    check(!s.button.open && !runner.ui.popup_is_open(bid), 'Escape closes the popup')
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == bid, 'Escape returns focus to the button')
    runner.run_frame(5.0)

    // A press outside closes it.
    c = center_of(&runner, bid)
    click_at(&runner, c[0], c[1], 6.0)
    check(s.button.open, 'opened again')
    runner.run_frame(6.5)
    click_at(&runner, 300.0, 230.0, 7.0)
    check(!s.button.open && !runner.ui.popup_is_open(bid), 'press outside closes the popup')
    runner.run_frame(8.0)

    // A press on the button while open toggles it closed (the anchor is not outside).
    click_at(&runner, c[0], c[1], 9.0)
    check(s.button.open, 'open for toggle')
    runner.run_frame(9.5)
    click_at(&runner, c[0], c[1], 10.0)
    check(!s.button.open, 'click on the button closes it again')
    runner.run_frame(11.0)

    // A toggled row leaves the popup open.
    s.toggled_row = true
    click_at(&runner, c[0], c[1], 12.0)
    runner.run_frame(12.5)
    runner.run_frame(13.0)
    var tacc = access_of(&runner, s.rows[2])
    check(tacc.role == core.ACCESS_ROLE_MENU_ITEM_CHECK_BOX && tacc.has_toggled && !tacc.toggled, 'toggled row described as a check box item')
    var tc = center_of(&runner, s.rows[2])
    click_at(&runner, tc[0], tc[1], 13.5)
    check(s.chosen == 2 && s.toggled_on && !s.outcome.chosen, 'toggled row does not choose')
    check(s.button.open, 'toggled row leaves the popup open')
}

// A menu-mode trigger opens on the press, and its rows take a release after a drag.
fn test_popup_button_menu() {
    var s = pop_app_t{menu_mode: true, refocus: false}
    var app = core.app_runner_app_new(&s as anyptr, pop_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 320.0 as f32, 240.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    var bid = s.button.id
    var c = center_of(&runner, bid)
    runner.push_pointer_move(c[0], c[1])
    runner.push_pointer_down(c[0], c[1])
    runner.run_frame(0.1)
    // `opened` is only set in the pass that toggled; a later pass of the frame sees it open.
    check(s.button.open && runner.ui.popup_is_open(bid), 'menu trigger opens on the press')
    runner.run_frame(0.5)
    runner.run_frame(1.0)
    check(s.panel_built, 'menu panel declared while held')
    // Drag onto a row and let go there: the row is chosen.
    var rc = center_of(&runner, s.rows[1])
    runner.push_pointer_move(rc[0], rc[1])
    runner.run_frame(1.1)
    runner.push_pointer_up(rc[0], rc[1])
    runner.run_frame(1.2)
    check(s.value == 1 && s.closes == 1, 'release on a row after a drag chooses it')
    check(!runner.ui.popup_is_open(bid), 'release choice closes the menu')
    runner.run_frame(2.0)
    // The click that follows a press on the trigger is not a second toggle.
    click_at(&runner, c[0], c[1], 3.0)
    check(s.button.open, 'press then release on the trigger leaves it open')
}

// ---------------------------------------------------------------------------
// Tooltip through the Ui
// ---------------------------------------------------------------------------

pub type tip_app_t = struct {
    u64 target
    bool focus_trigger
}

fn tip_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tip_app_t>
    var b = ui.button_place(ui.button('Save').w(core.sizing_fixed(80.0)))
    s.target = b.id
    ui.tooltip(b, 'Save the file')
}

fn tooltip_shown(ptr<core.app_runner_t> runner, u64 target):bool {
    var i = 0
    var n = runner.ui.ctx.access.len()
    for i < n {
        if runner.ui.ctx.access[i].role == core.ACCESS_ROLE_TOOLTIP { return true }
        i += 1
    }
    return false
}

fn test_tooltip() {
    var s = tip_app_t{}
    var app = core.app_runner_app_new(&s as anyptr, tip_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 320.0 as f32, 240.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    check(!tooltip_shown(&runner, s.target), 'no tooltip before hover')
    var c = center_of(&runner, s.target)
    runner.push_pointer_move(c[0], c[1])
    runner.run_frame(1.0)
    check(!tooltip_shown(&runner, s.target), 'tooltip waits before showing')
    check(runner.ui.ctx.has_wake, 'tooltip wait schedules a wake')
    runner.run_frame(1.05)
    check(!tooltip_shown(&runner, s.target), 'still waiting at 50 ms')
    runner.run_frame(1.2)
    check(tooltip_shown(&runner, s.target), 'tooltip shows after the delay')
    var acc = access_of(&runner, s.target)
    check(acc.tooltip.end > acc.tooltip.start, 'target described with its tooltip text')
    check(runner.ui.ctx.has_escape_target, 'shown tooltip is an Escape target')
    // Escape hides it until the pointer leaves.
    key_at(&runner, core.KEY_ESCAPE, 1.5)
    runner.run_frame(1.6)
    check(!tooltip_shown(&runner, s.target), 'Escape hides the tooltip')
    runner.run_frame(2.5)
    check(!tooltip_shown(&runner, s.target), 'hidden tooltip stays hidden while hovered')
    // Leave, then come back within the warm window: it shows at once.
    runner.push_pointer_move(300.0, 230.0)
    runner.run_frame(3.0)
    runner.push_pointer_move(c[0], c[1])
    runner.run_frame(3.1)
    runner.run_frame(3.3)
    check(tooltip_shown(&runner, s.target), 'tooltip shows again after leaving and resting')
    runner.push_pointer_move(300.0, 230.0)
    runner.run_frame(3.4)
    runner.push_pointer_move(c[0], c[1])
    runner.run_frame(3.45)
    check(tooltip_shown(&runner, s.target), 'warm tooltip shows at once')
    // A press on the target hides it.
    runner.push_pointer_down(c[0], c[1])
    runner.run_frame(3.5)
    runner.push_pointer_up(c[0], c[1])
    runner.run_frame(3.55)
    runner.run_frame(4.0)
    check(!tooltip_shown(&runner, s.target), 'a press on the target hides its tooltip')
}

fn main() {
    test_placement()
    test_layout_floats()
    test_heading_to_panel()
    test_popup_button_select()
    test_popup_button_menu()
    test_tooltip()
    println(g_pass, 'passed,', g_fail, 'failed')
}
