import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }

fn main() {
    var t = core.theme_light(true)

    // The combobox cases are in widgets/combobox_test.x, against Ui::combobox.

    // ---- tabs ----
    check(core.ui_tabs_pad(false) == 3.0 && core.ui_tabs_pad(true) == 0.0 && core.ui_tabs_inset(t, true) == t.spacing * 1.5 && core.ui_tabs_inset(t, false) == 0.0, 'tabs pad/inset')
    var strip_line = core.ui_tabs_strip_style(t, true, 0.0, false)
    var strip = core.ui_tabs_strip_style(t, false, 0.0, false)
    check(strip_line.direction == core.DIRECTION_STACK && strip_line.height.value == t.control_height && !strip_line.has_background && near(strip_line.radius.top_left, t.radius_sm), 'tabs line strip rounded no bg')
    check(strip.has_background && col_near(strip.background, t.muted) && near(strip.radius.top_left, t.radius), 'tabs card strip muted track')
    var view0 = core.ui_tabs_view_style(t, false, false)
    var view1 = core.ui_tabs_view_style(t, false, true)
    check(view0.padding.left == 3.0 && view0.width.kind == core.SIZING_GROW && view0.height.kind == core.SIZING_GROW && !view0.clip && view1.clip, 'tabs view pad/fill/clip when overflowing')
    var tstyle = core.ui_tabs_tab_style(t, 0.5, 0.0, false, false, false, false)
    check(tstyle.direction == core.DIRECTION_ROW && near(tstyle.padding.left, t.spacing * 1.5) && near(tstyle.gap, 3.0) && tstyle.has_background && near(tstyle.background.a, 0.5) && near(tstyle.radius.top_left, t.radius_sm) && tstyle.has_shadow, 'tabs card tab style active fill/shadow')
    var tstyle2 = core.ui_tabs_tab_style(t, 1.0, 0.0, false, true, true, true)
    check(!tstyle2.has_background && near(tstyle2.padding.right, 5.0) && near(tstyle2.opacity, t.disabled_opacity), 'tabs sliding/closable/dimmed tab')
    var tline = core.ui_tabs_tab_style(t, 1.0, 0.0, true, true, false, false)
    check(tline.direction == core.DIRECTION_COLUMN && near(tline.padding.top, 2.0) && near(tline.padding.left, t.spacing * 1.5) && tline.cross == core.ALIGN_CENTER, 'tabs line tab column with top line padding')
    var tcol0 = core.ui_tabs_tab_color(t, 0.0, 0.0)
    var tcol1 = core.ui_tabs_tab_color(t, 0.0, 1.0)
    var tcol2 = core.ui_tabs_tab_color(t, 1.0, 0.0)
    check(col_near(tcol0, t.muted_foreground), 'tabs tab color idle muted')
    check(col_near(tcol1, t.foreground), 'tabs tab color hover to foreground')
    check(col_near(tcol2, t.foreground), 'tabs tab color on to foreground')
    var card = core.ui_tabs_card_style(t)
    check(col_near(card.background, t.surface) && card.has_shadow && near(card.radius.top_left, t.radius_sm), 'tabs card mark style')
    check(core.ui_tabs_line_mark_style(t, 0.5).height.value == 2.0 && near(core.ui_tabs_line_mark_style(t, 0.5).background.a, t.foreground.a * 0.5), 'tabs line mark height/alpha')
    var cardmark = core.ui_tabs_card_mark_style(t, 80.0, 30.0)
    check(cardmark.width.value == 80.0 && cardmark.height.value == 30.0 && cardmark.has_shadow, 'tabs card mark geometry')
    var tcs = core.ui_tabs_close_style(t, 1.0)
    check(tcs.width.value == 18.0 && tcs.height.value == 18.0 && near(tcs.background.a, 0.08) && near(tcs.radius.top_left, t.radius_sm), 'tabs close button style hover fill')
    check(col_near(core.ui_tabs_close_color(t, 0.0), t.muted_foreground) && col_near(core.ui_tabs_close_color(t, 1.0), t.foreground) && core.ui_tabs_close_icon_size(t) == t.font_size - 2.0, 'tabs close color/icon size')
    check(near(core.ui_tabs_scroll_by(0.0, 200.0, 150.0, 60.0, 3.0), 13.0), 'tabs scroll by shows right edge')
    check(core.ui_tabs_scroll_by(0.0, 200.0, 10.0, 50.0, 3.0) == 0.0 && near(core.ui_tabs_scroll_by(0.0, 130.0, 50.0, 80.0, 3.0), 3.0), 'tabs scroll by clamps at 0 and most')
    check(core.ui_tabs_scroll_offset(2.0, -10.0) == 0.0 && core.ui_tabs_scroll_offset(2.0, 5.0) == 7.0, 'tabs scroll offset clamps 0')

    println('ui_widget_data_forms tests:', g_pass, 'passed,', g_fail, 'failed')
}
