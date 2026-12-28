import cpui.core as core
import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn lifecycle_test() {
    var c = core.context_core_new()
    check(c.frames == 0 && !c.focus.focus_set && !c.has_clipboard && !c.has_last_time && c.settings.theme.motion > 0.0, 'core defaults')
    var wire = r.rect_new(0.0, 0.0, 20.0, 20.0)
    c.add_hit(100, wire, 1)
    c.set_widget_rect(100, wire, wire)
    c.input.has_pointer = true
    c.input.pointer_x = 10.0
    c.input.pointer_y = 10.0
    c.input.pressed = true
    c.input.down = true
    c.begin_frame(10.0)
    check(c.has_last_time && c.epoch == 10.0 && c.dt == 0.0 && c.frame_dt == 0.0, 'first frame epoch/dt')
    check(c.has_hot && c.hot == 100 && c.has_active && c.active == 100 && c.has_press_started && c.press_started == 100, 'press hovers/activates/press-start')
    check(c.clicks == 1 && c.focus.settle, 'press counts click and settles')
    check(c.has_last_pointer && c.last_pointer_x == 10.0 && c.last_pointer_y == 10.0, 'last pointer recorded')
    c.input.pressed = false
    c.input.down = false
    c.begin_pass()
    check(c.frames == 1, 'pass increments frame')
    c.begin_build()
    c.end_build()
    c.end_pass()
    c.end_frame()
    check(c.repaint, 'unsettled frame requests repaint')
    c.begin_frame(10.02)
    check(c.dt > 0.019 && c.dt < 0.021, 'unsettled frame advances by elapsed dt')
    var cd = core.context_core_new()
    cd.begin_frame(0.0)
    cd.begin_frame(0.2)
    check(cd.dt > 0.016 && cd.dt < 0.017, 'idle frame dt clamps to 60Hz')
    cd.repaint = true
    cd.begin_frame(0.4)
    check(cd.dt > 0.066 && cd.dt < 0.067, 'repainting frame dt clamps to 15Hz')
    c.begin_pass()
    c.begin_build()
    c.end_build()
    c.end_pass()
    c.end_frame()
    var out0 = c.finish_output()
    check(!out0.has_clipboard && !out0.has_clipboard_image, 'empty output')
    check(!c.input.pressed && !c.input.released && c.input.text.len() == 0, 'finish_output clears per-frame input')
    // release on the pressed widget clicks it
    var cl = core.context_core_new()
    cl.add_hit(100, wire, 1)
    cl.set_widget_rect(100, wire, wire)
    cl.input.has_pointer = true
    cl.input.pointer_x = 10.0
    cl.input.pointer_y = 10.0
    cl.input.pressed = true
    cl.input.down = true
    cl.begin_frame(1.0)
    cl.input.pressed = false
    cl.input.released = true
    cl.input.down = false
    cl.begin_frame(1.02)
    check(cl.has_clicked && cl.clicked == 100 && cl.has_released && cl.released == 100 && !cl.has_active, 'release clicks pressed widget')
    cl.finish_output()
    // double click within time and distance
    cl.input.pressed = true
    cl.input.down = true
    cl.input.pointer_x = 11.0
    cl.input.pointer_y = 10.0
    cl.begin_frame(1.18)
    check(cl.clicks == 2, 'second press within double click time/range increments clicks')
    cl.finish_output()
    // far apart presses reset click count
    cl.input.pressed = true
    cl.input.down = true
    cl.input.pointer_x = 19.0
    cl.input.pointer_y = 19.0
    cl.begin_frame(1.2)
    check(cl.clicks == 1, 'far press resets click count')
}

fn hover_press_test() {
    var c = core.context_core_new()
    var r1 = r.rect_new(0.0, 0.0, 100.0, 100.0)
    var r2 = r.rect_new(0.0, 0.0, 50.0, 50.0)
    c.add_hit(10, r1, 0)
    c.add_hit(20, r2, 1)
    c.add_hit(30, r2, 1)
    c.add_scroll_hit(40, r1, 0, false)
    c.input.has_pointer = true
    c.input.pointer_x = 10.0
    c.input.pointer_y = 10.0
    check(c.hover_changed(), 'hover changed before begin')
    c.begin_frame(1.0)
    check(c.has_hot && c.hot == 30, 'higher layer, later declaration wins')
    check(c.has_hot_scroll_y && c.hot_scroll_y == 40 && !c.has_hot_scroll_x, 'scroll hover found')
    check(!c.hover_changed(), 'hover stable after begin')
    var ph = c.pointer_hit(10.0, 10.0)
    check(ph.has_widget && ph.widget == 30 && !ph.has_decoration, 'pointer_hit plain')
    c.add_press_through(30, 20)
    var ph2 = c.pointer_hit(10.0, 10.0)
    check(ph2.has_widget && ph2.widget == 20 && ph2.has_decoration && ph2.decoration == 30, 'decoration passes press through')
    var hov = c.hovered()
    check(hov[0] && hov[1] == 30, 'hovered reports hot')
    c.input.touch = true
    var hov2 = c.hovered()
    check(!hov2[0], 'touch does not hover')
    c.input.touch = false
    // touch scrolling drops hover when the frame begins
    var ct = core.context_core_new()
    ct.add_hit(1, r2, 0)
    ct.input.has_pointer = true
    ct.input.pointer_x = 10.0
    ct.input.pointer_y = 10.0
    ct.begin_frame(1.0)
    check(ct.has_hot, 'hover before touch scroll')
    ct.input.touch_scroll = true
    ct.begin_frame(1.02)
    check(!ct.has_hot && !ct.hovered()[0], 'touch scrolling drops hover')
    ct.input.touch_scroll = false
    ct.begin_frame(1.04)
    check(ct.has_hot && ct.hot == 1, 'hover restored after touch scroll')
    // cancel ends active press as released and clears active/middle
    c.input.pressed = true
    c.input.down = true
    c.input.cancel = false
    c.begin_frame(1.02)
    check(c.has_active && c.active == 20, 'press starts active on decoration owner')
    c.input.pressed = false
    c.input.down = true
    c.input.cancel = true
    c.begin_frame(1.04)
    check(!c.has_active && c.has_released && c.released == 20 && !c.has_clicked, 'cancel releases active without click')
    // moved_from_press and window drag
    var c2 = core.context_core_new()
    c2.add_hit(7, r2, 0)
    c2.input.has_pointer = true
    c2.input.pointer_x = 10.0
    c2.input.pointer_y = 10.0
    c2.input.pressed = true
    c2.input.down = true
    c2.begin_frame(2.0)
    check(!c2.moved_from_press() && !c2.dragged(), 'not moved at press')
    c2.input.pointer_x = 20.0
    check(c2.moved_from_press() && c2.dragged(), 'moved > 4px from press')
    c2.move_window_with_press()
    check(c2.drag_window && !c2.moves_window && !c2.has_active, 'drag moves window and drops active')
    // secondary and middle clicks
    var c3 = core.context_core_new()
    c3.add_hit(9, r2, 0)
    c3.input.has_pointer = true
    c3.input.pointer_x = 10.0
    c3.input.pointer_y = 10.0
    c3.input.secondary = true
    c3.begin_frame(3.0)
    check(c3.has_secondary && c3.secondary == 9, 'secondary tracks hovered widget')
    c3.input.secondary = false
    c3.input.middle_pressed = true
    c3.input.middle_down = true
    c3.begin_frame(3.02)
    check(c3.has_middle_active && c3.middle_active == 9, 'middle press arms middle_active')
    c3.input.middle_pressed = false
    c3.input.middle_down = false
    c3.input.middle_released = true
    c3.begin_frame(3.04)
    check(c3.has_middle_clicked && c3.middle_clicked == 9 && !c3.has_middle_active, 'middle release clicks')
}

fn focus_flow_test() {
    var c = core.context_core_new()
    c.begin_pass()
    c.begin_build()
    var ra = r.rect_new(0.0, 0.0, 10.0, 10.0)
    c.set_layer(0, 0)
    c.set_layer(1, 0)
    c.set_layer(2, 2)
    c.set_layer(3, 2)
    c.set_opacity(0, 1.0)
    c.set_opacity(1, 1.0)
    c.set_opacity(2, 1.0)
    c.set_opacity(3, 1.0)
    c.set_widget_rect(10, ra, ra)
    c.set_widget_rect(20, ra, ra)
    c.set_widget_rect(30, ra, ra)
    c.set_widget_rect(40, ra, ra)
    c.add_focusable(10, 0, true)
    c.add_focusable(20, 1, true)
    c.add_focusable(30, 2, true)
    c.add_focusable(40, 3, false)
    c.end_build()
    c.request_focus(10, true)
    check(c.focus.focus_set && c.focus.focus == 10 && c.focus.focus_visible && c.focus.reveal_focus && c.focus.settle, 'request_focus sets ring/reveal/settle')
    var m1 = c.move_focus(false)
    check(m1[0] && m1[1] == 20 && c.has_tabbed && c.tabbed == 20, 'Tab moves to next stop')
    var m2 = c.move_focus(false)
    check(m2[0] && m2[1] == 30, 'Tab skips tab-skipped item')
    // parts map to their whole widget
    c.add_part(100, 30)
    check(c.has_focus(100), 'whole composite has_focus through part')
    c.request_focus(100, true)
    c.focus_parts()
    check(c.focus.focus == 30, 'focus_parts maps whole to representative part')
    // ids of 64 bits, as Id::with makes them, are kept whole
    u64 big_whole = 0x7a3c000000000064
    u64 big_part = 0x5b1d00000000001e
    c.add_focusable(big_part, 5, true)
    c.add_part(big_whole, big_part)
    c.focus.focus = big_part
    check(c.has_focus(big_whole), 'whole with a 64-bit id has_focus through its part')
    c.focus.focus = big_whole
    c.focus_parts()
    check(c.focus.focus == big_part, 'focus_parts maps a 64-bit whole to its part')
    // a whole focused through a part of the last build is not focused again (Context::has_focus reads parts_before)
    c.parts_before.push(core.focus_part_t{whole: 500, part: 501})
    c.focus.focus = 501
    c.focus.settle = false
    c.request_focus(500, true)
    check(c.focus.focus == 501 && !c.focus.settle, 'request_focus skips a whole focused through a part of the last build')
    // modal keeps focus inside its layer
    c.set_modal(2)
    c.request_focus(10, true)
    c.contain_modal_focus()
    check(!c.focus.focus_set && c.focus.settle, 'modal removes focus below floor')
    c.request_widget_focus(10)
    check(c.wants_focus(10) && c.focus.focus_requests.len() == 1, 'modal defers focus request')
    c.apply_focus_requests()
    check(!c.focus.focus_set && c.focus.focus_requests.len() == 1, 'deferred target below modal stays pending')
    c.request_widget_focus(30)
    c.apply_focus_requests()
    check(c.focus.focus_set && c.focus.focus == 30, 'target at modal layer commits')
    var m3 = c.move_focus(false)
    check(m3[0] && m3[1] == 30, 'Tab stays within modal floor')
    // entry focus validation
    c.has_entry_focus = true
    c.entry_focus = core.context_dialog_focus_t{dialog: 99, target: 10, scrim: 2, panel: 2, keyboard: true}
    var ef0 = c.apply_entry_focus()
    check(!ef0[0] && !c.has_entry_focus, 'entry focus rejects target outside panel layer')
    c.has_entry_focus = true
    c.entry_focus = core.context_dialog_focus_t{dialog: 99, target: 30, scrim: 2, panel: 2, keyboard: true}
    c.request_focus(10, false)
    var ef1 = c.apply_entry_focus()
    check(ef1[0] && ef1[1] == 30 && c.focus.focus == 30 && c.focus.focus_visible && c.focus.reveal_focus, 'entry focus commits valid target')
    // clear modal and commit pending request to lower layer
    c.clear_modal()
    c.request_widget_focus(10)
    c.apply_focus_requests()
    check(c.focus.focus == 10, 'pending request commits after modal closes')
    // clear_focus preserves a menu item
    c.add_menu_item(50, 1)
    c.set_widget_rect(50, ra, ra)
    c.request_focus(50, true)
    c.clear_focus()
    check(c.focus.focus_set && c.focus.focus == 50, 'clear_focus keeps menu item focus')
    c.request_focus(10, true)
    c.clear_focus()
    check(!c.focus.focus_set && c.focus.settle, 'clear_focus clears non-menu focus')
    // menu arrows cycle topmost menu layer
    c.add_menu_item(60, 1)
    c.set_widget_rect(60, ra, ra)
    c.move_in_menu(1)
    check(c.focus.focus_set && c.focus.focus == 50, 'menu down starts at first')
    c.move_in_menu(1)
    check(c.focus.focus == 60, 'menu down moves to next')
    c.move_in_menu(1)
    check(c.focus.focus == 50, 'menu down wraps')
    c.move_in_menu(-1)
    check(c.focus.focus == 60, 'menu up wraps backwards')
    // keyboard claims and Escape
    c.register_closer(123)
    check(c.key_claimed(core.KEY_ESCAPE), 'escape registered as claimed')
    c.begin_pass()
    check(c.key_claimed(core.KEY_ESCAPE), 'handling rolls into handled next pass')
    var shortcut = core.shortcut_command(core.keycode_char(122), true)
    check(!c.shortcut_claimed(shortcut, true), 'unrelated shortcut not claimed')
    c.claim_keys(core.keyset_editing())
    check(c.key_claimed(core.KEY_BACKSPACE) && c.shortcut_claimed(shortcut, true), 'claimed key set covers shortcut')
    // autofocus with modal defers
    c.set_modal(2)
    c.request_autofocus(10)
    check(!c.focus.focus_set || c.focus.focus != 10, 'autofocus under modal defers')
}

fn deferred_focus_test() {
    var c = core.context_core_new()
    c.begin_pass()
    c.begin_build()
    var ra = r.rect_new(0.0, 0.0, 10.0, 10.0)
    c.set_layer(0, 0)
    c.set_widget_rect(80, ra, ra)
    c.add_focusable(70, 0, true)
    c.set_widget_rect(70, ra, ra)
    c.end_build()
    c.request_widget_focus(70)
    check(c.focus.focus_set && c.focus.focus == 70, 'request_widget_focus commits existing target')
    c.request_focus(70, true)
    c.focus.focus_set = false
    c.request_widget_focus(90)
    check(c.focus.focus_requests.len() == 1 && c.wants_focus(90), 'missing target held as pending request')
    c.apply_focus_requests()
    check(c.focus.has_sought_focus && c.focus.sought_focus == 90 && c.focus.focus_requests.len() == 1, 'missing row gets one sought pass')
    c.add_focusable(90, 0, true)
    c.set_widget_rect(90, ra, ra)
    c.apply_focus_requests()
    check(c.focus.focus_set && c.focus.focus == 90 && !c.focus.has_sought_focus && c.focus.focus_requests.len() == 0, 'focus request resolves once target appears')
    // non-focusable with a rect ignores the request
    var c2 = core.context_core_new()
    c2.begin_pass()
    c2.begin_build()
    var rb = r.rect_new(0.0, 0.0, 10.0, 10.0)
    c2.set_widget_rect(91, rb, rb)
    c2.end_build()
    c2.request_widget_focus(91)
    c2.apply_focus_requests()
    check(!c2.focus.focus_set && c2.focus.focus_requests.len() == 0, 'declared non-focusable drops request')
}

fn dialog_test() {
    var c = core.context_core_new()
    var ra = r.rect_new(0.0, 0.0, 10.0, 10.0)
    c.set_widget_rect(10, ra, ra)
    c.set_widget_rect(20, ra, ra)
    c.request_focus(10, true)
    c.open_dialog(99, false)
    check(c.dialog_is_open(99), 'open_dialog creates entry')
    check(c.dialog_open(99, 1, true), 'dialog_open keeps open and captures restore')
    c.begin_pass()
    c.request_focus(20, false)
    var st = c.dialogs[0].state
    check(st.has_restore && st.restore_has_id && st.restore_id == 10 && st.restore_keyboard, 'restore captured previous focus')
    // viewport reader cleared on dialog close
    c.layout_scroll(50, 100.0, 200.0, ra, ra, false)
    c.scrolls[0].state.has_viewport_reader = true
    c.scrolls[0].state.viewport_reader = 99
    c.input.keys.push(core.KEY_TAB)
    c.dismiss_dialog(99)
    check(c.dialog_dismissed(99) && !c.dialog_is_open(99), 'dismiss marks dismissed and ends dialog')
    check(c.focus.focus == 10 && c.focus.focus_visible && c.modal_focus_restored && c.focus_claimed, 'dialog dismiss restores focus and ring')
    check(!c.scrolls[0].state.has_viewport_reader, 'dialog close clears scroll viewport reader')
    // Escape dismiss path
    var c2 = core.context_core_new()
    c2.open_dialog(77, true)
    c2.input.keys.push(core.KEY_ESCAPE)
    check(!c2.dialog_open(77, 5, true), 'Escape closes dialog')
    check(c2.dialog_dismissed(77) && !c2.dialog_is_open(77), 'Escape dismissal recorded')
    check(c2.key_claimed(core.KEY_ESCAPE), 'scrim closer claims Escape')
    // retention: open on frame N, kept one extra frame
    var c3 = core.context_core_new()
    c3.begin_pass()
    c3.open_dialog(88, false)
    c3.begin_pass()
    c3.retain_after_layout()
    check(c3.dialog_is_open(88), 'dialog kept one frame after last declaration')
    c3.begin_pass()
    c3.retain_after_layout()
    check(!c3.dialog_is_open(88), 'dialog dropped after grace frame')
    // dialog id hashing deterministic/distinct
    check(core.context_dialog_id('a') != core.context_dialog_id('b') && core.context_dialog_id('a') == core.context_dialog_id('a'), 'dialog_id stable/distinct')
    // Escape top closer selection
    var c4 = core.context_core_new()
    var rh = r.rect_new(0.0, 0.0, 10.0, 10.0)
    c4.add_hit(5, rh, 1)
    c4.add_hit(6, rh, 2)
    c4.register_closer(5)
    c4.register_closer(6)
    c4.retain_after_layout()
    check(c4.has_closer() && c4.escape_target == 6 && c4.is_top_closer(6) && !c4.is_top_closer(5), 'topmost closer wins by layer')
    c4.input.keys.push(core.KEY_ESCAPE)
    check(!c4.escape_closes(5) && c4.escape_closes(6), 'only top closer closes on Escape')
}

fn scroll_test() {
    var c = core.context_core_new()
    var area = r.rect_new(0.0, 0.0, 100.0, 100.0)
    c.begin_frame(0.0)
    c.begin_pass()
    c.begin_build()
    c.end_build()
    c.layout_scroll(50, 100.0, 300.0, area, area, false)
    check(c.has_scroll(50) && c.scroll_offset(50) == 0.0 && c.scroll_state_of(50).viewport == 100.0, 'layout_scroll creates state')
    c.add_scroll_hit(50, area, 0, false)
    c.input.has_pointer = true
    c.input.pointer_x = 10.0
    c.input.pointer_y = 10.0
    c.input.scroll = 25.0
    c.begin_frame(1.0)
    check(c.scroll_offset(50) == 25.0 && c.scroll_state_of(50).has_moved_at && c.scroll_state_of(50).moved_at == 1.0, 'wheel scroll adds offset and records motion')
    check(c.has_gesture_y && c.gesture_y_id == 50, 'wheel records gesture owner')
    // covered scroll areas do not scroll
    c.add_hit(200, area, 5)
    c.input.scroll = 10.0
    c.begin_frame(1.02)
    check(c.scroll_offset(50) == 25.0, 'higher layer widget blocks wheel scroll')
    // request offset clamps to max
    c.request_scroll_offset(50, 999.0)
    c.begin_pass()
    c.layout_scroll(50, 100.0, 300.0, area, area, false)
    check(c.scroll_offset(50) == 200.0, 'offset request clamps to max')
    c.end_frame()
    // end request scrolls to end
    c.request_scroll_offset(50, 0.0)
    c.begin_pass()
    c.layout_scroll(50, 100.0, 300.0, area, area, false)
    c.end_frame()
    c.request_scroll_end(50)
    c.begin_pass()
    c.layout_scroll(50, 100.0, 300.0, area, area, false)
    check(c.scroll_offset(50) == 200.0, 'end request jumps to max')
    c.end_frame()
    // sticky stays at end when extent grows
    c.mark_sticky(50)
    c.begin_pass()
    c.layout_scroll(50, 100.0, 400.0, area, area, false)
    check(c.scroll_offset(50) == 300.0, 'sticky area keeps to end on growth')
    c.end_frame()
    // focus offset wins over offset request
    c.request_scroll_offset(50, 90.0)
    c.request_scroll_into_view(50, 40.0)
    c.begin_pass()
    c.layout_scroll(50, 100.0, 400.0, area, area, false)
    check(c.scroll_offset(50) == 40.0, 'focus reveal offset overrides user offset request')
    c.end_frame()
    // viewport_query moves to reader on layout
    c.scrolls[0].state.has_viewport_query = true
    c.scrolls[0].state.viewport_query = 7
    c.relayout = false
    c.begin_pass()
    c.layout_scroll(50, 100.0, 400.0, area, area, false)
    check(c.scroll_state_of(50).has_viewport_reader && c.scroll_state_of(50).viewport_reader == 7 && !c.scroll_state_of(50).has_viewport_query, 'viewport reader handoff')
    check(c.relayout, 'a new reader of the viewport asks for another pass')
    // The same reader reading the same clip: settled; a clip that moved under it: not.
    c.relayout = false
    c.scrolls[0].state.has_viewport_query = true
    c.scrolls[0].state.viewport_query = 7
    c.begin_pass()
    c.layout_scroll(50, 100.0, 400.0, area, area, false)
    check(!c.relayout, 'the same reader of an unchanged viewport needs no pass')
    c.scrolls[0].state.has_viewport_query = true
    c.scrolls[0].state.viewport_query = 7
    c.begin_pass()
    var moved_clip = r.rect_new(0.0, 10.0, 100.0, 90.0)
    c.layout_scroll(50, 100.0, 400.0, area, moved_clip, false)
    check(c.relayout, 'a reader whose viewport clip changed asks for another pass')
    // after_layout drops areas not declared this frame
    c.begin_pass()
    c.retain_after_layout()
    check(!c.has_scroll(50), 'after_layout drops unseen scroll area')
    // touch drag scrolls both axes of a two-axis area
    var t = core.context_core_new()
    t.begin_frame(0.0)
    t.begin_pass()
    t.begin_build()
    t.end_build()
    var down_id = 70 as u64
    var across_id = core.context_across(down_id)
    t.layout_scroll(down_id, 100.0, 300.0, area, area, false)
    t.layout_scroll(across_id, 100.0, 300.0, area, area, true)
    t.add_scroll_hit(down_id, area, 0, false)
    t.add_scroll_hit(across_id, area, 0, true)
    t.input.has_pointer = true
    t.input.pointer_x = 10.0
    t.input.pointer_y = 10.0
    t.input.touch_scroll = true
    t.input.scroll = 20.0
    t.input.scroll_x = 5.0
    t.begin_frame(1.0)
    check(t.scroll_offset(down_id) == 20.0 && t.scroll_offset(across_id) == 5.0, 'touch drag scrolls both axes of linked area')
    // drag scroll near edge advances over dt
    var g = core.context_core_new()
    g.begin_frame(0.0)
    g.begin_pass()
    g.begin_build()
    g.end_build()
    var tall = r.rect_new(0.0, 0.0, 100.0, 200.0)
    g.layout_scroll(80, 100.0, 600.0, tall, tall, false)
    g.add_scroll_hit(80, tall, 0, false)
    g.input.has_pointer = true
    g.input.pointer_x = 10.0
    g.input.pointer_y = 195.0
    g.input.down = true
    g.begin_frame(1.0)
    g.begin_frame(1.1)
    var more = g.drag_scroll()
    check(more && g.scroll_offset(80) > 0.0, 'drag at scroll edge scrolls and can continue')
}

fn clipboard_test() {
    var c = core.context_core_new()
    c.copy_text('hello')
    check(c.has_clipboard && c.clipboard == 'hello' && !c.has_clipboard_image && !c.writes_image, 'copy_text sets text')
    var out = c.finish_output()
    check(out.has_clipboard && out.clipboard == 'hello' && !out.has_clipboard_image && !out.writes_image, 'output carries clipboard text')
    check(!c.has_clipboard && c.clipboard == '', 'output takes clipboard text')
    var img = core.clipboard_image_empty()
    img.width = 3
    img.height = 2
    img.png_data.push(9 as u8)
    c.copy_image(img)
    check(c.has_clipboard_image && c.writes_image && !c.has_clipboard && c.clipboard == '', 'copy_image sets image and drops text')
    var out2 = c.finish_output()
    check(out2.has_clipboard_image && out2.clipboard_image.width == 3 && out2.clipboard_image.height == 2 && out2.clipboard_image.png_data.len() == 1 && out2.writes_image, 'output carries image')
    check(!c.has_clipboard_image && !c.writes_image, 'output takes clipboard image')
    var img2 = core.clipboard_image_empty()
    img2.width = 1
    img2.height = 1
    c.copy_image(img2)
    c.copy_text('later')
    check(c.has_clipboard && c.clipboard == 'later' && !c.has_clipboard_image && !c.writes_image, 'copy_text drops copied image')
}

// Input::hold_for_focus and the FocusInputPhase steps (input.rs 944-1053).
fn held_focus_input_test() {
    var f = core.input_frame_new()
    check(!f.hold_for_focus(0) && f.focus_phase == core.FOCUS_INPUT_READY, 'nothing to hold is not held')
    f.push_key(core.KEY_LEFT)
    check(!f.hold_for_focus((1 as u64) << (core.KEY_LEFT as u64)) && f.keys.len() == 1, 'a key an earlier widget claimed is not held')
    f.end_frame()
    f.push_text('x')
    check(!f.hold_for_focus(core.keyset_editing()) && f.text == 'x', 'text an earlier widget claimed is not held')
    f.clear_text()
    // Held: keys, text and the paste shortcut; the shortcut that asked for focus stays.
    f.push_text('ab')
    f.push_key(core.KEY_BACKSPACE)
    f.push_shortcut(core.shortcut_command(core.keycode_char(118), true), true)
    f.push_shortcut(core.shortcut_command(core.keycode_char(102), true), true)
    check(f.hold_for_focus(core.keyset_activate()), 'unclaimed keys, text and paste are held')
    check(f.has_held() && f.has_held_focus() && f.focus_phase == core.FOCUS_INPUT_HELD, 'hold enters Held')
    check(f.keys.len() == 0 && f.text.len() == 0, 'held keys and text leave the frame')
    check(f.shortcuts.len() == 1 && !f.shortcuts[0].pastes(true) && f.held_focus_paste.len() == 1, 'paste is held, the asking shortcut is not')
    check(f.widget_keys().len() == 0 && f.widget_text().len() == 0 && !f.widget_pasted(), 'nothing reaches widgets while held')
    check(f.keyboard_origin(), 'held keys keep the keyboard origin')
    // Not held twice: later input stays live and the first hold is kept.
    f.push_key(core.KEY_DELETE)
    check(!f.hold_for_focus(0) && f.keys.len() == 1 && f.held_focus_keys.len() == 1 && f.held_focus_keys[0] == core.KEY_BACKSPACE, 'held input is not held twice')
    f.end_frame()
    f.clear_text()
    check(f.has_held_focus() && f.held_focus_text == 'ab', 'a pass end keeps the hold')
    // Replaying: widgets read the held input, the app stream does not.
    check(f.release_held() && !f.has_held() && f.focus_phase == core.FOCUS_INPUT_REPLAYING, 'release_held replays')
    var wk = f.widget_keys()
    check(wk.len() == 1 && wk[0] == core.KEY_BACKSPACE && f.widget_text() == 'ab' && f.widget_pasted(), 'widgets read the held input')
    check(f.keys.len() == 0 && f.text.len() == 0 && f.shortcuts.len() == 0, 'replay is not in the app stream')
    var wi = f.widget_input()
    check(wi.keys.len() == 1 && wi.text == 'ab' && wi.shortcuts.len() == 1 && wi.shortcuts[0].pastes(true), 'widget_input carries the held frame')
    f.push_key(core.KEY_RIGHT)
    check(!f.hold_for_focus(0), 'no hold while replaying')
    f.end_frame()
    check(f.focus_phase == core.FOCUS_INPUT_SPENT && f.held_focus_keys.len() == 0 && f.held_focus_text.len() == 0 && f.held_focus_paste.len() == 0, 'the pass after the replay spends it')
    check(!f.release_held(), 'a spent hold is not released again')
    f.push_key(core.KEY_RIGHT)
    check(!f.hold_for_focus(0) && f.widget_keys().len() == 1, 'no hold once spent in the frame')
    f.finish_frame()
    check(f.focus_phase == core.FOCUS_INPUT_READY && f.keys.len() == 0, 'finish_frame makes the hold ready')
    f.push_key(core.KEY_RIGHT)
    check(f.hold_for_focus(0), 'the next frame can hold again')
    f.finish_frame()
    check(f.has_held_focus() && f.held_focus_keys.len() == 1, 'a hold still validating survives the frame')
}

// Context::request_widget_focus holds ahead of declaration (context/focus.rs 87-108) and
// run_passes releases the hold (context.rs 1108-1121).
fn held_focus_request_test() {
    var ra = r.rect_new(0.0, 0.0, 10.0, 10.0)
    var c = core.context_core_new()
    c.begin_pass()
    c.begin_build()
    c.input.push_text('db')
    c.request_widget_focus(40)
    check(c.input.has_held_focus() && c.input.text.len() == 0 && c.input.held_focus_text == 'db' && c.focus.settle, 'request ahead of declaration holds the input and settles')
    check(c.focus.focus_requests.len() == 1 && c.wants_focus(40), 'the request waits for its target')
    check(c.needs_pass(), 'held input needs another pass')
    c.end_frame()
    check(c.repaint, 'held input repaints')
    // Waiting while the target is sought.
    c.focus.has_sought_focus = true
    c.focus.sought_focus = 40
    c.resume()
    c.release_held()
    check(c.input.has_held_focus() && !c.focus.settle, 'a hold waits while its target is sought')
    c.focus.has_sought_focus = false
    c.release_held()
    check(c.input.focus_phase == core.FOCUS_INPUT_REPLAYING && c.focus.settle && c.input.widget_text() == 'db', 'then it is replayed')
    c.finish_output()
    check(c.input.focus_phase == core.FOCUS_INPUT_READY && c.input.held_focus_text.len() == 0, 'the frame end spends and resets the hold')
    // An earlier widget claimed the keys: nothing is held.
    var c2 = core.context_core_new()
    c2.begin_pass()
    c2.begin_build()
    c2.input.push_text('x')
    c2.claim_keys(core.keyset_editing())
    c2.request_widget_focus(40)
    check(!c2.input.has_held_focus() && c2.input.text == 'x' && c2.focus.focus_requests.len() == 1, 'input claimed earlier in the build is not held')
    // A declared target takes focus at once; nothing is held.
    var c3 = core.context_core_new()
    c3.begin_pass()
    c3.begin_build()
    c3.add_focusable(40, 0, true)
    c3.set_widget_rect(40, ra, ra)
    c3.input.push_key(core.KEY_LEFT)
    c3.request_widget_focus(40)
    check(c3.focus.focus == 40 && !c3.input.has_held_focus() && c3.input.keys.len() == 1, 'a declared target is focused without a hold')
    // Already focused, or a modal: nothing is held.
    var c4 = core.context_core_new()
    c4.begin_pass()
    c4.begin_build()
    c4.focus.focus_set = true
    c4.focus.focus = 40
    c4.input.push_key(core.KEY_LEFT)
    c4.request_widget_focus(40)
    check(!c4.input.has_held_focus() && c4.input.keys.len() == 1, 'the focused widget does not hold')
    c4.focus.focus_set = false
    c4.set_modal(1)
    c4.request_widget_focus(40)
    check(!c4.input.has_held_focus() && c4.input.keys.len() == 1, 'no hold under a modal')
    // keyboard_origin counts held keys (Input::keyboard_origin).
    var c5 = core.context_core_new()
    c5.input.push_key(core.KEY_LEFT)
    c5.request_widget_focus(41)
    check(c5.input.has_held_focus() && c5.keyboard_origin(), 'held keys are a keyboard origin')
    c5.request_widget_focus(42)
    check(c5.focus.focus_requests.len() == 2 && c5.focus.focus_requests[1].keyboard, 'a later request is still keyboard')
}

fn main() {
    lifecycle_test()
    hover_press_test()
    focus_flow_test()
    deferred_focus_test()
    dialog_test()
    scroll_test()
    clipboard_test()
    held_focus_input_test()
    held_focus_request_test()
    println('context_core tests:', g_pass, 'passed,', g_fail, 'failed')
}
