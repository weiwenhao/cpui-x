import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn test_tooltip_label_hover() {
    var c = core.context_core_new()
    c.begin_frame(0.0)
    c.begin_build()
    var rect = r.rect_new(10.0 as f32, 10.0 as f32, 40.0 as f32, 20.0 as f32)
    c.set_layer(0 as u32, 0 as u32)
    c.set_layer(1 as u32, 1 as u32)
    c.set_widget_rect(100 as u64, rect, rect)
    c.add_tooltip_label(100 as u64, 0 as u32)
    c.add_widget_node(50 as u64, 0 as u32)
    c.add_hit(50 as u64, rect, 0)
    c.input.has_pointer = true
    c.input.pointer_x = 20.0 as f32
    c.input.pointer_y = 20.0 as f32
    var changed = c.hover_changed()
    check(changed, 'tooltip label hover changes hover state')
    c.begin_frame(0.01)
    check(c.has_hot_tooltip && c.hot_tooltip == 100 as u64, 'tooltip label enters hot_tooltip')
    // A higher-layer widget over the label suppresses its tooltip.
    c.begin_build()
    c.set_layer(2 as u32, 2 as u32)
    c.add_hit(60 as u64, rect, 2)
    c.set_widget_rect(100 as u64, rect, rect)
    c.add_tooltip_label(100 as u64, 0 as u32)
    c.begin_frame(0.02)
    check(!c.has_hot_tooltip, 'tooltip label below a higher layer is not hot')
}

// The tooltip timers of Ui::tooltip_layer: the default 100 ms rest, the warm repeat on the next
// widget, a custom delay that always waits, a click that hides it until the pointer leaves.
pub type timer_app_t = struct {
    [u64; 3] ids
}
fn timer_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<timer_app_t>
    var b0 = ui.button_place(ui.button('One').w(core.sizing_fixed(80.0 as f32)))
    ui.tooltip(b0, 'First')
    var b1 = ui.button_place(ui.button('Two').w(core.sizing_fixed(80.0 as f32)))
    ui.tooltip(b1, 'Second')
    var b2 = ui.button_place(ui.button('Three').w(core.sizing_fixed(80.0 as f32)))
    ui.tooltip_with(b2, 'Third').delay(0.3 as f64).show()
    s.ids[0] = b0.id
    s.ids[1] = b1.id
    s.ids[2] = b2.id
}

fn tooltip_open(ptr<core.app_runner_t> runner):bool {
    var i = 0
    var n = runner.ui.ctx.access.len()
    for i < n {
        if runner.ui.ctx.access[i].role == core.ACCESS_ROLE_TOOLTIP { return true }
        i += 1
    }
    return false
}

fn hover(ptr<core.app_runner_t> runner, u64 id, f64 now) {
    var r = runner.ui.ctx.full_rect_of(id)
    runner.push_pointer_move(r[1].x + 5.0, r[1].y + 5.0)
    runner.run_frame(now)
}

fn test_tooltip_timers() {
    var s = timer_app_t{}
    var app = core.app_runner_app_new(&s as anyptr, timer_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 200.0 as f32, 200.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    hover(&runner, s.ids[0], 1.0)
    check(!tooltip_open(&runner), 'default tooltip waits 100ms before showing')
    check(runner.ui.ctx.has_wake && runner.ui.ctx.wake_time <= 1.1 as f64, 'tooltip wait schedules a wake by hot_since + 100ms')
    runner.run_frame(1.05)
    check(!tooltip_open(&runner), 'tooltip still closed at 50ms')
    runner.run_frame(1.15)
    check(tooltip_open(&runner), 'tooltip opens at rest deadline')
    check(runner.ui.ctx.has_tooltip_at && runner.ui.ctx.tooltip_at == 1.15 as f64, 'open tooltip records tooltip_at')
    var closer0 = core.ui_core_with_str(s.ids[0], 'tooltip')
    check(runner.ui.ctx.has_escape_target && runner.ui.ctx.escape_target == closer0, 'open tooltip registers escape closer')

    // Moving to another widget within 500ms shows immediately (warm default).
    hover(&runner, s.ids[1], 1.2)
    check(tooltip_open(&runner), 'warm default tooltip shows immediately on next widget')
    check(runner.ui.ctx.escape_target == core.ui_core_with_str(s.ids[1], 'tooltip'), 'warm tooltip is the escape closer')
    // A custom delay always waits, even while warm.
    hover(&runner, s.ids[2], 1.3)
    check(!tooltip_open(&runner), 'custom tooltip delay always waits')
    check(runner.ui.ctx.has_wake && runner.ui.ctx.wake_time <= 1.6 as f64, 'custom delay schedules its own deadline')
    runner.run_frame(1.65)
    check(tooltip_open(&runner), 'custom tooltip opens at its deadline')
    // Clicking the target hides it until hover leaves.
    var closer2 = core.ui_core_with_str(s.ids[2], 'tooltip')
    var r2 = runner.ui.ctx.full_rect_of(s.ids[2])
    runner.push_pointer_down(r2[1].x + 5.0, r2[1].y + 5.0)
    runner.run_frame(1.7)
    runner.push_pointer_up(r2[1].x + 5.0, r2[1].y + 5.0)
    runner.run_frame(1.71)
    runner.run_frame(2.5)
    check(!tooltip_open(&runner) && runner.ui.ctx.has_tooltip_hidden && runner.ui.ctx.tooltip_hidden == closer2, 'click hides tooltip and stores hidden closer')
    runner.push_pointer_move(190.0, 190.0)
    runner.run_frame(2.6)
    check(!tooltip_open(&runner) && !runner.ui.ctx.has_tooltip_hidden, 'leaving clears hidden tooltip state')
}

fn test_scrollbar_edge_hover() {
    var c = core.context_core_new()
    c.begin_frame(0.0)
    c.begin_build()
    var frame = r.rect_new(0.0 as f32, 0.0 as f32, 100.0 as f32, 80.0 as f32)
    c.layout_scroll(7 as u64, 80.0 as f32, 200.0 as f32, frame, frame, false)
    c.add_scroll_hit(7 as u64, frame, 0, false)
    c.input.has_pointer = true
    c.input.pointer_y = 20.0 as f32
    c.input.pointer_x = 100.0 as f32 - core.scroll_gutter()
    c.begin_frame(0.01)
    check(c.has_hot_scroll_y && c.hot_scroll_y == 7 as u64, 'pointer hovers vertical scroll area')
    check(c.has_hot_edge_y && c.hot_edge_y == 7 as u64, 'scrollbar edge at gutter boundary is hot')
    c.input.pointer_x = 100.0 as f32 - core.scroll_gutter() - 1.0 as f32
    c.begin_frame(0.02)
    check(!c.has_hot_edge_y, 'pointer just outside gutter is not edge hot')
    var hframe = r.rect_new(0.0 as f32, 100.0 as f32, 100.0 as f32, 40.0 as f32)
    c.layout_scroll(8 as u64, 80.0 as f32, 200.0 as f32, hframe, hframe, true)
    c.add_scroll_hit(8 as u64, hframe, 0, true)
    c.input.pointer_x = 20.0 as f32
    c.input.pointer_y = 140.0 as f32 - core.scroll_gutter()
    c.begin_frame(0.03)
    check(c.has_hot_scroll_x && c.hot_scroll_x == 8 as u64, 'pointer hovers horizontal scroll area')
    check(c.has_hot_edge_x && c.hot_edge_x == 8 as u64, 'horizontal scrollbar edge is hot')
}

pub type edge_ui_state_t = struct {
    u64 owner_id
    u32 dec_node
}
fn edge_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<edge_ui_state_t>
    var owner = core.ui_core_row().w(core.sizing_fixed(80.0 as f32)).h(core.sizing_fixed(30.0 as f32)).respond()
    (*s).owner_id = (*ui).container_begin(owner)
    var node = (*ui).leaf(core.style_default().w_px(20.0 as f32).h_px(20.0 as f32).bg(r.color_hex(0x3366cc)), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    (*s).dec_node = node
    (*ui).ctx.register_decoration(999 as u64, node)
    (*ui).container_end()
}

fn test_decoration_passthrough() {
    var s = edge_ui_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, edge_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 120.0 as f32, 80.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    check(runner.ui.ctx.pressed_through.len() == 1, 'decoration pass-through computed after layout')
    check(runner.ui.ctx.pressed_through[0].id == 999 as u64 && runner.ui.ctx.pressed_through[0].owner == s.owner_id, 'decoration press owner is nearest enclosing widget')
    var nrect = runner.ui.tree.nodes[s.dec_node].rect
    runner.ui.ctx.add_hit(999 as u64, nrect, 0)
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = nrect.x + 5.0
    runner.ui.ctx.input.pointer_y = nrect.y + 5.0
    runner.ui.ctx.begin_frame(0.02)
    check(runner.ui.ctx.has_hot_decoration && runner.ui.ctx.hot_decoration == 999 as u64, 'pointer hit reports decoration')
    check(runner.ui.ctx.has_hot && runner.ui.ctx.hot == s.owner_id, 'pointer hit routes to decoration owner widget')
}


pub type ui_bridge_state_t = struct {
    u64 owner_id
    u64 dec_id
}
fn ui_bridge_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<ui_bridge_state_t>
    var owner = core.ui_core_row().w(core.sizing_fixed(80.0 as f32)).h(core.sizing_fixed(30.0 as f32)).respond()
    (*s).owner_id = (*ui).container_begin(owner)
    var dec = core.ui_core_row().w(core.sizing_fixed(20.0 as f32)).h(core.sizing_fixed(20.0 as f32)).respond()
    var did = (*ui).container_begin(dec)
    (*s).dec_id = did
    var ok = (*ui).declare_decoration(did)
    (*ui).declare_tooltip_label(did)
    (*ui).container_end()
    (*ui).container_end()
    // The decoration's tooltip shows while its label is hot.
    var dec_response = ui.respond(did, false)
    ui.tooltip(dec_response, 'Hint')
}

fn test_ui_declarations() {
    var s = ui_bridge_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, ui_bridge_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 120.0 as f32, 80.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    check(runner.ui.ctx.decorations.len() == 1 && runner.ui.ctx.decorations[0].id == s.dec_id, 'Ui declare_decoration registers Context decoration')
    check(runner.ui.ctx.tooltip_labels.len() == 1 && runner.ui.ctx.tooltip_labels[0].id == s.dec_id, 'Ui declare_tooltip_label registers Context tooltip label')
    check(runner.ui.ctx.pressed_through.len() == 1 && runner.ui.ctx.pressed_through[0].owner == s.owner_id, 'Ui decoration passes press to enclosing widget')
    var dr = runner.ui.ctx.full_rect_of(s.dec_id)
    check(dr[0], 'tooltip label has laid out rect')
    runner.push_pointer_move(dr[1].x + 5.0, dr[1].y + 5.0)
    runner.run_frame(0.02)
    check(runner.ui.ctx.has_hot_decoration && runner.ui.ctx.hot_decoration == s.dec_id, 'Ui decoration reports hot_decoration')
    check(runner.ui.ctx.has_hot && runner.ui.ctx.hot == s.owner_id, 'Ui decoration hover resolves owner widget')
    check(runner.ui.ctx.has_hot_tooltip && runner.ui.ctx.hot_tooltip == s.dec_id, 'Ui tooltip label becomes hot_tooltip')
    check(!tooltip_open(&runner), 'Ui tooltip on a hot label waits before showing')
    runner.run_frame(0.13)
    check(tooltip_open(&runner), 'Ui tooltip on a hot label opens after delay')
}

fn main() {
    test_tooltip_label_hover()
    test_tooltip_timers()
    test_scrollbar_edge_hover()
    test_decoration_passthrough()
    test_ui_declarations()
    println('tooltip_edge tests:', g_pass, 'passed,', g_fail, 'failed')
}
