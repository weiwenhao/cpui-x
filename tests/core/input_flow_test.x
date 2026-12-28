import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

pub type input_flow_state_t = struct {
    int ui_calls
    int button_clicks
    int checkbox_changes
    int saves
    int edits
    bool checked
    bool hover_seen
    bool pressed_seen
    u64 button_id
    u64 checkbox_id
    u64 field_id
    string text
    core.action_keymap_t keymap
}

fn input_flow_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<input_flow_state_t>
    (*s).ui_calls = (*s).ui_calls + 1

    var b = (*ui).button('Click').w(core.sizing_fixed(120.0 as f32))
    var br = (*ui).button_place(b)
    (*s).button_id = br.id
    var clicked = false
    if br.clicked { clicked = true }
    if clicked { (*s).button_clicks = (*s).button_clicks + 1 }
    var hovered = false
    if br.hovered { hovered = true }
    if hovered { (*s).hover_seen = true }
    var pressed = false
    if br.pressed { pressed = true }
    if pressed { (*s).pressed_seen = true }

    var cb = (*ui).checkbox((*s).checked, 'Check')
    var cr = (*ui).checkbox_place(cb)
    (*s).checkbox_id = cr.response.id
    var changed = false
    if cr.response.changed { changed = true }
    if changed {
        (*s).checkbox_changes = (*s).checkbox_changes + 1
        var next_checked = false
        if cr.checked { next_checked = true }
        (*s).checked = next_checked
    }

    var field = (*ui).text_input(&(*s).text).w(core.sizing_fixed(140.0 as f32)).response()
    (*s).field_id = field.id
    if field.changed { (*s).edits = (*s).edits + 1 }

    if core.app_runner_action_pressed(ui, (*s).keymap, 'save', true) {
        (*s).saves = (*s).saves + 1
    }
}

fn input_flow_runner_setup(ptr<input_flow_state_t> s):core.app_runner_t {
    (*s).text = ''
    var km = core.action_keymap_new()
    km.bind('cmd-s', 'save', true)
    (*s).keymap = km
    var app = core.app_runner_app_new(s as anyptr, input_flow_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 240.0 as f32, 140.0 as f32)
    runner.start()
    return runner
}

fn test_pointer_keyboard_text() {
    var s = input_flow_state_t{}
    var runner = input_flow_runner_setup(&s)
    var out0 = runner.run_frame(0.0)
    // Context::pass: the first frame lays out a second time (no built size before it).
    check(s.ui_calls == 2 && s.button_id != 0 && s.checkbox_id != 0 && s.field_id != 0, 'first frame declares button, checkbox and field')
    check(runner.ui.ctx.focus.focusables.len() == 3, 'three focus stops reach context')
    var br = runner.ui.rect_of(s.button_id)
    var cr = runner.ui.rect_of(s.checkbox_id)
    var found_b = false
    if br[0] { found_b = true }
    var found_c = false
    if cr[0] { found_c = true }
    check(found_b && found_c && br[1].w == 120.0 && br[1].h > 0.0, 'button/checkbox laid out with rects')
    var bx = br[1].x + 12.0
    var by = br[1].y + 12.0
    var cx = cr[1].x + 12.0
    var cy = cr[1].y + 12.0

    // Pointer move -> hover through Context into Ui response.
    runner.push_pointer_move(bx, by)
    runner.run_frame(0.02)
    check(runner.ui.ctx.has_hot && runner.ui.ctx.hot == s.button_id && s.hover_seen, 'pointer move hovers Ui button')

    // Press focuses and arms the button.
    runner.push_pointer_down(bx, by)
    runner.run_frame(0.04)
    check(runner.ui.ctx.has_active && runner.ui.ctx.active == s.button_id && s.pressed_seen, 'pointer press arms Ui button')
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == s.button_id, 'pointer press focuses button')

    // Release completes one click.
    runner.push_pointer_up(bx, by)
    runner.run_frame(0.06)
    check(s.button_clicks == 1 && !runner.ui.ctx.has_active, 'pointer release clicks button once')

    // Checkbox pointer toggle.
    runner.push_pointer_move(cx, cy)
    runner.run_frame(0.08)
    runner.push_pointer_down(cx, cy)
    runner.run_frame(0.10)
    runner.push_pointer_up(cx, cy)
    runner.run_frame(0.12)
    check(s.checked && s.checkbox_changes == 1 && runner.ui.ctx.focus.focus == s.checkbox_id, 'pointer click toggles and focuses checkbox')

    // Space on the focused checkbox toggles it back.
    runner.push_key_down(core.KEY_SPACE)
    runner.run_frame(0.14)
    runner.push_key_up(core.KEY_SPACE)
    runner.run_frame(0.16)
    check(!s.checked && s.checkbox_changes == 2 && s.button_clicks == 1, 'Space toggles focused checkbox only')

    // Tab moves focus to the text field.
    runner.push_key_down(core.KEY_TAB)
    runner.run_frame(0.18)
    runner.push_key_up(core.KEY_TAB)
    runner.run_frame(0.20)
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == s.field_id, 'Tab focuses text field')

    // Text input, backspace and undo/copy flow through the text input.
    runner.push_text_input('ab')
    runner.run_frame(0.22)
    check(s.text == 'ab' && s.edits >= 1, 'text input inserts into focused field')
    runner.push_key_down(core.KEY_BACKSPACE)
    runner.run_frame(0.24)
    runner.push_key_up(core.KEY_BACKSPACE)
    runner.run_frame(0.26)
    check(s.text == 'a', 'backspace edits focused field')
    runner.push_text_input('cd')
    runner.run_frame(0.28)
    check(s.text == 'acd', 'text input continues after cursor')

    // Cmd+A / Cmd+C use shortcut keys and copy the selection to output.
    runner.push_shortcut(core.shortcut_command(core.keycode_char(97), true), true)
    runner.run_frame(0.30)
    runner.push_shortcut(core.shortcut_command(core.keycode_char(99), true), true)
    var out_copy = runner.run_frame(0.32)
    var has_clip = false
    if out_copy.has_clipboard { has_clip = true }
    check(has_clip && out_copy.clipboard == 'acd', 'select-all/copy writes clipboard to frame output')

    // Action shortcut Cmd+S triggers the keymap action once.
    runner.push_shortcut(core.shortcut_command(core.keycode_char(115), true), true)
    runner.run_frame(0.34)
    check(s.saves == 1, 'action shortcut cmd+s fires once')

    // Shift+Tab moves focus backwards from the field to the checkbox.
    runner.push_modifiers(true, false)
    runner.push_key_down(core.KEY_TAB)
    runner.run_frame(0.36)
    runner.push_key_up(core.KEY_TAB)
    runner.push_modifiers(false, false)
    runner.run_frame(0.38)
    check(runner.ui.ctx.focus.focus == s.checkbox_id, 'Shift+Tab moves focus backwards')
    // Two forward Tabs wrap through the field to the button; Space activates it.
    runner.push_key_down(core.KEY_TAB)
    runner.run_frame(0.40)
    runner.push_key_up(core.KEY_TAB)
    runner.run_frame(0.42)
    runner.push_key_down(core.KEY_TAB)
    runner.run_frame(0.44)
    runner.push_key_up(core.KEY_TAB)
    runner.run_frame(0.46)
    check(runner.ui.ctx.focus.focus == s.button_id, 'Tab wraps focus to button')
    runner.push_key_down(core.KEY_SPACE)
    runner.run_frame(0.48)
    runner.push_key_up(core.KEY_SPACE)
    runner.run_frame(0.50)
    check(s.button_clicks == 2, 'Space activates focused button')
}

fn test_scroll() {
    var s = input_flow_state_t{}
    var runner = input_flow_runner_setup(&s)
    var area = r.rect_new(0.0, 0.0, 240.0, 140.0)
    runner.add_scroll_area(777, area, 50.0 as f32, 200.0 as f32, false)
    runner.run_frame(0.0)
    runner.push_pointer_move(4.0, 4.0)
    runner.push_scroll(20.0 as f32, 0.0 as f32, false)
    runner.run_frame(0.02)
    check(runner.ui.ctx.has_scroll(777) && runner.ui.ctx.scroll_offset(777) == 20.0, 'pointer scroll updates context scroll area')
    var st = runner.ui.ctx.scroll_state_of(777)
    check(st.offset == 20.0 && st.has_moved_at, 'scroll state records moved_at')
}

// Another pass after layout, as context.rs after_layout asks for one: only when the offset no
// longer draws at the pixel the build drew, the area resized while it scrolls, or it detached
// from its end. Input pushing past the end, clamped back to the pixel drawn, does not.
pub type scroll_pass_state_t = struct {
    u64 area
    bool has_jump
    f32 jump
}

fn scroll_pass_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<scroll_pass_state_t>
    var sc = (*ui).scroll().style(core.style_column().w(core.sizing_fixed(100.0 as f32)).h(core.sizing_fixed(60.0 as f32))).scrollbar(core.SCROLLBAR_AUTO)
    var id = (*ui).container_begin(sc)
    (*s).area = id
    if (*s).has_jump {
        (*s).has_jump = false
        (*ui).scroll_to(id, (*s).jump)
    }
    var i = 0
    for i < 6 {
        (*ui).leaf(core.style_default().w_px(100.0 as f32).h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
        i += 1
    }
    (*ui).container_end()
}

// The top of the scrollbar thumb the last pass built, and where the area's state puts it.
fn scroll_pass_thumb(ptr<core.app_runner_t> runner, u64 area):(bool, f32, f32) {
    var i = 0
    for i < (*runner).ui.tree.nodes.len() {
        if (*runner).ui.tree.nodes[i].has_pin {
            var th = core.scroll_thumb_of((*runner).ui.ctx.scroll_state_of(area), false)
            return (true, (*runner).ui.tree.nodes[i].pin.b, core.scroll_bar_inset() + th[1])
        }
        i += 1
    }
    return (false, 0.0 as f32, 0.0 as f32)
}

fn test_scroll_relayout() {
    var s = scroll_pass_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, scroll_pass_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 200.0 as f32, 120.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    var st = runner.ui.ctx.scroll_state_of(s.area)
    check(st.viewport == 60.0 && st.extent == 120.0 && st.offset == 0.0, 'scroll relayout: area has 60 to scroll')
    var th0 = scroll_pass_thumb(&runner, s.area)
    check(runner.passes_last_frame == 2 && th0[0], 'scroll relayout: an overflowing area laid out first builds again, with its bar')
    runner.push_pointer_move(10.0, 10.0)
    runner.run_frame(0.02)
    // The wheel took it past the end before the build, which drew it at the end.
    runner.push_scroll(100.0 as f32, 0.0 as f32, false)
    runner.run_frame(0.04)
    check(runner.ui.ctx.scroll_offset(s.area) == 60.0 && runner.passes_last_frame == 1, 'scroll relayout: wheel past the end draws the end in one pass')
    // At the end, more wheel input: clamped back to the pixel drawn, one build and one layout.
    var settled = true
    var k = 0
    for k < 3 {
        runner.push_scroll(20.0 as f32, 0.0 as f32, false)
        runner.run_frame(0.06 + (k as f64) * 0.02)
        if runner.ui.ctx.scroll_offset(s.area) != 60.0 { settled = false }
        if runner.passes_last_frame != 1 || runner.ui.ctx.relayout { settled = false }
        k += 1
    }
    check(settled, 'scroll relayout: wheel pushing at the end does not lay out again')
    // Backing off the end by less than a pixel draws the same pixel but detaches it.
    runner.push_scroll((-0.3) as f32, 0.0 as f32, false)
    runner.run_frame(0.2)
    var st2 = runner.ui.ctx.scroll_state_of(s.area)
    check(st2.detached && core.context_scroll_px(st2.offset, 1.0 as f32) == 60, 'scroll relayout: a step back under a pixel detaches from the end')
    check(runner.passes_last_frame == 2, 'scroll relayout: detaching from the end builds again')
    // An offset the app asks for moves the drawn pixel after layout: the next pass builds the
    // thumb where the offset is.
    var th_end = scroll_pass_thumb(&runner, s.area)
    s.has_jump = true
    s.jump = 15.0 as f32
    runner.run_frame(0.22)
    check(runner.ui.ctx.scroll_offset(s.area) == 15.0 && runner.passes_last_frame == 2, 'scroll relayout: an asked offset that moves the pixel builds again')
    var th1 = scroll_pass_thumb(&runner, s.area)
    check(th_end[0] && th1[0] && th1[1] == th1[2] && th1[1] != th_end[1], 'scroll relayout: the thumb is built at the new offset')
}

// The held focus input: Rust requests.rs focus_moves_to_the_widget_within_the_same_frame and
// keys.rs (a shortcut that asks for focus is not replayed to the app, its paste is).
pub type held_focus_state_t = struct {
    string other
    string query
    bool search_disabled
    bool other_first
    bool paste
    u64 other_id
    u64 search_id
    int finds
    int pastes
}

fn held_focus_other(ptr<held_focus_state_t> s, ptr<core.ui_core_t> ui) {
    var r = ui.text_input(&(*s).other).response()
    (*s).other_id = r.id
}

fn held_focus_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<held_focus_state_t>
    if (*s).paste { ui.ctx.copy_text('abc') }
    if (*s).other_first { held_focus_other(s, ui) }
    if core.app_runner_shortcut_pressed(ui, core.shortcut_command(core.keycode_char(102), true), true) {
        (*s).finds = (*s).finds + 1
        if (*s).search_id != 0 { ui.ctx.request_widget_focus((*s).search_id) }
    }
    if core.app_runner_shortcut_pressed(ui, core.shortcut_command(core.keycode_char(118), true), true) {
        (*s).pastes = (*s).pastes + 1
        if (*s).search_id != 0 { ui.ctx.request_widget_focus((*s).search_id) }
    }
    if !(*s).other_first { held_focus_other(s, ui) }
    var q = ui.text_input(&(*s).query).disabled((*s).search_disabled).response()
    (*s).search_id = q.id
}

fn test_held_focus() {
    var s = held_focus_state_t{other: '', query: ''}
    var app = core.app_runner_app_new(&s as anyptr, held_focus_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 300.0 as f32, 200.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    check(s.other_id != 0 && s.search_id != 0 && s.other_id != s.search_id, 'held focus: two inputs declared')
    runner.ui.ctx.focus.focus_set = true
    runner.ui.ctx.focus.focus = s.other_id
    var find = core.shortcut_command(core.keycode_char(102), true)

    // A request the target cannot take: the held text goes back to the old focus.
    s.search_disabled = true
    runner.push_shortcut(find, true)
    runner.push_text_input('kept')
    runner.run_frame(0.02)
    check(s.query == '' && s.other == 'kept', 'held focus: an unfocusable target leaves the text to the old focus')
    check(s.finds == 1 && runner.ui.ctx.input.focus_phase == core.FOCUS_INPUT_READY, 'held focus: shortcut seen once, hold reset')

    // A valid request ahead of declaration moves focus before delivering the same frame's text.
    s.search_disabled = false
    runner.push_shortcut(find, true)
    runner.push_text_input('db')
    runner.run_frame(0.04)
    check(s.query == 'db' && s.other == 'kept', 'held focus: text typed with the request reaches the later input')
    check(runner.ui.ctx.focus.focus_set && runner.ui.ctx.focus.focus == s.search_id, 'held focus: the later input has the focus')
    check(s.finds == 2 && runner.passes_last_frame >= 2, 'held focus: the asking shortcut is not replayed to the app')

    // The old focus declared before the request takes the text: nothing is held.
    s.other_first = true
    runner.ui.ctx.focus.focus = s.other_id
    runner.push_shortcut(find, true)
    runner.push_text_input('x')
    runner.run_frame(0.06)
    check(s.other == 'keptx' && s.query == 'db', 'held focus: input claimed earlier in the build is not held')
    check(s.finds == 3 && runner.ui.ctx.focus.focus == s.search_id, 'held focus: the request still moves focus')

    // A paste that asks for focus: the paste reaches the input, the shortcut not the app again.
    s.other_first = false
    runner.ui.ctx.focus.focus_set = false
    runner.run_frame(0.08)
    s.paste = true
    runner.push_shortcut(core.shortcut_command(core.keycode_char(118), true), true)
    // The window delivers the clipboard's text with the paste shortcut (app/view.rs), as cpui's
    // TextInput reads a paste from the frame's text.
    runner.push_text_input('abc')
    runner.run_frame(0.10)
    check(s.pastes == 1 && s.query == 'dbabc', 'held focus: a held paste is replayed to the new focus')
    check(s.other == 'keptx', 'held focus: the paste does not reach the other input')
}

fn main() {
    test_pointer_keyboard_text()
    test_scroll()
    test_scroll_relayout()
    test_held_focus()
    println('input_flow tests:', g_pass, 'passed,', g_fail, 'failed')
}
