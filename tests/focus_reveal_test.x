import cpui.core as core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type reveal_state_t = struct {
    int ui_calls
    u64 scroll_id
    u64 id0
    u64 id1
    u64 id2
    u64 id3
    u64 id4
}

fn reveal_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<reveal_state_t>
    (*s).ui_calls += 1
    var c = (*ui).scroll().w(core.sizing_fixed(180.0 as f32)).h(core.sizing_fixed(80.0 as f32))
    (*s).scroll_id = (*ui).container_begin(c)
    var i = 0
    for i < 5 {
        var row = core.ui_core_column().w_fill().h_px(40.0 as f32)
        (*ui).container_begin(row)
        var b = (*ui).button_place((*ui).button('Row').w_fill())
        if i == 0 { (*s).id0 = b.id }
        if i == 1 { (*s).id1 = b.id }
        if i == 2 { (*s).id2 = b.id }
        if i == 3 { (*s).id3 = b.id }
        if i == 4 { (*s).id4 = b.id }
        (*ui).container_end()
        i += 1
    }
    (*ui).container_end()
}

fn tap_tab(ptr<core.app_runner_t> runner, f64 at, bool shift) {
    if shift { (*runner).push_modifiers(true, false) } else { (*runner).push_modifiers(false, false) }
    (*runner).push_key_down(core.KEY_TAB)
    (*runner).run_frame(at)
    (*runner).push_key_up(core.KEY_TAB)
    (*runner).push_modifiers(false, false)
    (*runner).run_frame(at + 0.01)
}

fn main() {
    var s = reveal_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, reveal_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 220.0 as f32, 120.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    check(s.scroll_id != 0 && s.id0 != 0 && s.id4 != 0, 'scroll container and rows declared')
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'scroll starts at top')
    tap_tab(&runner, 0.02, false)
    check(runner.ui.ctx.focus.focus == s.id0, 'Tab focuses first visible row')
    tap_tab(&runner, 0.04, false)
    check(runner.ui.ctx.focus.focus == s.id1, 'Tab moves to second visible row')
    check(runner.ui.ctx.scroll_offset(s.scroll_id) == 0.0, 'visible rows do not scroll')
    tap_tab(&runner, 0.06, false)
    check(runner.ui.ctx.focus.focus == s.id2, 'Tab reaches offscreen focusable in scroll area')
    var offset2 = runner.ui.ctx.scroll_offset(s.scroll_id)
    check(offset2 > 0.0, 'focus reveal scrolls offscreen row into view')
    check(offset2 < 80.0, 'reveal scrolls minimally rather than to the end')
    var vis2 = runner.ui.ctx.visible_rect_of(s.id2)
    check(vis2[0] && vis2[1].h > 0.0, 'revealed focus has visible rect after relayout')
    tap_tab(&runner, 0.08, false)
    check(runner.ui.ctx.focus.focus == s.id3, 'Tab reaches next offscreen row')
    check(runner.ui.ctx.scroll_offset(s.scroll_id) > offset2, 'next reveal scrolls further')
    tap_tab(&runner, 0.10, true)
    check(runner.ui.ctx.focus.focus == s.id2, 'Shift+Tab returns to previous row')
    tap_tab(&runner, 0.12, true)
    check(runner.ui.ctx.focus.focus == s.id1, 'Shift+Tab returns toward top')
    println('focus_reveal tests:', g_pass, 'passed,', g_fail, 'failed')
}
