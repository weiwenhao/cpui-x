import cpui.core as core
import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn number_text(bool is_integer, f64 value, int decimals):string {
    var t = core.ui_number_text_t{}
    core.ui_number_write(&t, is_integer, value, decimals)
    return t.to_string()
}

fn near64(f64 a, f64 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.000001 }

fn main() {
    // ---- text_input ----
    var fl = core.ui_text_input_flatten('a\r\nb', false)
    var fm = core.ui_text_input_flatten('a\nb', true)
    check(fl[0] == 'a  b' && fl[1] && fm[0].len() == 3 && !fm[1], 'text flatten single-line breaks, multiline untouched')
    fl[0].deinit()

    // ---- number ----
    check(core.ui_number_trim(' 42\t') == '42', 'number trim')
    check(core.ui_number_decimals(true, true, 3, 0.25) == 0 && core.ui_number_decimals(false, true, 3, 0.25) == 3 && core.ui_number_decimals(false, false, 0, 1.0) == 0 && core.ui_number_decimals(false, false, 0, 0.25) == 2, 'number decimals selection')
    check(core.ui_number_same(0.0 / 0.0, 0.0 / 0.0) && core.ui_number_same(1.5, 1.5) && !core.ui_number_same(1.5, 1.6), 'number same NaN-equal')
    check(number_text(true, 0.0, 0) == '0' && number_text(true, -123.0, 0) == '-123' && number_text(true, 2.5, 0) == '3', 'number integer format')
    check(number_text(false, 1.25, 2) == '1.25' && number_text(false, 1.26, 1) == '1.3' && number_text(false, 2.0, 0) == '2', 'number fixed decimal format')
    check(number_text(false, 0.35, 1) == '0.3' && number_text(false, 0.125, 2) == '0.12' && number_text(false, 0.375, 2) == '0.38', 'number rounds the exact value, ties to even')
    check(number_text(false, -0.001, 2) == '-0.00' && number_text(false, 9.995, 2) == '9.99' && number_text(false, 9.996, 2) == '10.00', 'number sign and carry')
    var rt0 = core.ui_number_stepper_step(false, true, false, true, false, 0.0, 1.0)
    check(rt0.steps && rt0.has_next && near64(rt0.next, 1.4) && rt0.wake, 'number stepper press starts and schedules repeat')
    var rt1 = core.ui_number_stepper_step(false, true, false, true, true, 1.4, 1.2)
    check(!rt1.steps && rt1.has_next && near64(rt1.next, 1.4), 'number stepper waits before repeat')
    var rt2 = core.ui_number_stepper_step(false, true, false, true, true, 1.4, 1.4)
    check(rt2.steps && near64(rt2.next, 1.48), 'number stepper repeats on beat')
    var rt3 = core.ui_number_stepper_step(false, true, false, true, true, 1.4, 1.5)
    check(rt3.steps && near64(rt3.next, 1.58), 'number stepper catches up from now')
    var rt4 = core.ui_number_stepper_step(false, false, true, true, true, 1.4, 1.5)
    check(!rt4.steps && !rt4.has_next, 'number stepper click ending held press does not restep')
    var rt5 = core.ui_number_stepper_step(true, false, true, true, false, 0.0, 1.0)
    check(rt5.steps, 'number touch stepper steps on click')

    // The combobox cases are in ui_combobox_test.x, against Ui::combobox.

    // ---- menu ----
    check(core.ui_menu_bar_next(0, 3, false, 2) == 2 && core.ui_menu_bar_next(0, 3, true, 2) == 2, 'menu bar cycle skips disabled titles')
    check(core.ui_menu_bar_next(0, 3, false, 6) == 0 && core.ui_menu_bar_next(2, 3, true, 2) == 0, 'menu bar cycle falls back to open')
    check(core.ui_menu_bar_finish_open(3, 3) == -1 && core.ui_menu_bar_finish_open(2, 3) == 2, 'menu bar finish open filters')

    // ---- popup / tooltip / toast ----
    check(near(core.ui_dialog_panel_width(600.0, 1000.0), 600.0) && near(core.ui_dialog_panel_width(600.0, 400.0), 368.0) && near(core.ui_dialog_panel_width(300.0, 1000.0), 300.0) && near(core.ui_dialog_panel_width(600.0, 20.0), 0.0), 'dialog panel width clamp')
    check(near(core.ui_dialog_rise_offset(0.0), 8.0) && near(core.ui_dialog_rise_offset(1.0), 0.0), 'dialog rise offset')
    check(near(core.ui_modal_shadow_alpha(0.6), 1.0) && near(core.ui_modal_shadow_alpha(0.2), 0.5), 'modal shadow alpha clamp')
    var sg = core.ui_sheet_geometry(core.SIDE_RIGHT, 384.0, 1000.0, 700.0, 1.0)
    check(near(sg.w, 384.0) && near(sg.h, 684.0) && near(sg.offset_x, -8.0) && near(sg.offset_y, 8.0), 'sheet right shown geometry')
    var sg2 = core.ui_sheet_geometry(core.SIDE_LEFT, 384.0, 1000.0, 700.0, 0.0)
    check(near(sg2.offset_x, -384.0) && near(sg2.offset_y, 8.0), 'sheet left hidden starts beyond edge')
    var sg3 = core.ui_sheet_geometry(core.SIDE_TOP, 200.0, 1000.0, 700.0, 1.0)
    check(near(sg3.w, 984.0) && near(sg3.h, 200.0) && near(sg3.offset_x, 8.0) && near(sg3.offset_y, 8.0), 'sheet top geometry')
    var sg4 = core.ui_sheet_geometry(core.SIDE_BOTTOM, 200.0, 100.0, 700.0, 1.0)
    check(near(sg4.w, 84.0) && near(sg4.offset_y, -8.0), 'sheet bottom/narrow geometry')
    check(near(core.ui_drawer_dismiss_threshold(300.0), 100.0) && near(core.ui_drawer_dismiss_threshold(90.0), 30.0), 'drawer dismiss threshold min')
    var dd = core.ui_drawer_drag_step(core.ui_drawer_drag_t{}, true, true, true, 100.0, false, false, 300.0)
    check(dd.drag.has_from && near(dd.drag.from, 100.0) && near(dd.drag.down, 0.0), 'drawer drag starts from pointer')
    var dd2 = core.ui_drawer_drag_step(dd.drag, true, true, true, 140.0, false, false, 300.0)
    check(near(dd2.drag.down, 40.0), 'drawer drag follows pointer')
    var dd3 = core.ui_drawer_drag_step(dd2.drag, true, false, true, 140.0, true, false, 300.0)
    check(!dd3.dismissed && dd3.settling && !dd3.drag.has_from, 'drawer short drag settles back')
    var dd4drag = core.ui_drawer_drag_t{has_from: true, from: 0.0, down: 150.0, height: 300.0}
    var dd4 = core.ui_drawer_drag_step(dd4drag, true, false, true, 150.0, true, false, 300.0)
    check(dd4.dismissed, 'drawer long drag dismisses')
    var dd5 = core.ui_drawer_drag_step(dd4drag, true, false, true, 150.0, true, true, 300.0)
    check(!dd5.dismissed, 'drawer cancelled release does not dismiss')
    check(near(core.ui_drawer_away(1.0, 300.0, 0.0, 700.0), 0.0) && near(core.ui_drawer_away(0.5, 300.0, 0.0, 700.0), 150.0) && near(core.ui_drawer_away(1.0, 300.0, 50.0, 700.0), 50.0) && near(core.ui_drawer_away(1.0, 0.0, 0.0, 700.0), 700.0), 'drawer away/rest offset')
    check(near(core.ui_drawer_dim(1.0, 100.0, 300.0), 2.0 / 3.0) && near(core.ui_drawer_dim(1.0, 400.0, 300.0), 0.0), 'drawer scrim dim reduces with drag')
    check(near(core.ui_drawer_panel_width(480.0, 500.0, 20.0), 460.0) && near(core.ui_drawer_panel_width(480.0, 800.0, 20.0), 480.0), 'drawer panel width')

    println('ui_widget_input tests:', g_pass, 'passed,', g_fail, 'failed')
}
