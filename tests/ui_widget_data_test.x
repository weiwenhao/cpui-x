import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }

fn main() {
    var t = core.theme_light(true)

    // ---- shared byte-string helpers ----
    check(core.ui_data_int_text(0) == '0' && core.ui_data_int_text(-12) == '-12' && core.ui_data_int_text(2026) == '2026', 'int text positive/negative/zero')

    // ---- description list ----
    var dl = core.ui_description_list_style(t)
    check(dl.direction == core.DIRECTION_COLUMN && dl.width.kind == core.SIZING_GROW && near(dl.gap, t.spacing * 1.5), 'description list column gap')
    var di = core.ui_description_item_style(t)
    check(di.direction == core.DIRECTION_COLUMN && di.width.kind == core.SIZING_GROW && near(di.gap_x, t.spacing * 2.0) && near(di.gap_y, t.spacing * 0.25), 'description item column gaps')
    check(core.ui_description_value_style().width.kind == core.SIZING_GROW && core.ui_description_label_color(t).a == t.muted_foreground.a, 'description value fill/label color')
    check(core.ui_description_term_min_width(20.0, 14.0) == 14.0 && core.ui_description_term_min_width(10.0, 14.0) == 10.0, 'description term min width min(content,size)')

    // ---- breadcrumb ----
    var brow = core.ui_breadcrumb_row_style(t)
    check(brow.direction == core.DIRECTION_ROW && brow.wrap && brow.cross == core.ALIGN_CENTER && near(brow.gap, t.spacing * 0.5), 'breadcrumb row wraps/centers/gap')
    var bh = core.ui_breadcrumb_part_height(t)
    check(bh == core.ui_size_height(core.UI_SIZE_SMALL, t), 'breadcrumb part height small control')
    var bp = core.ui_breadcrumb_part_style(t, bh)
    check(bp.direction == core.DIRECTION_ROW && bp.height.kind == core.SIZING_FIXED && bp.height.value == bh && near(bp.padding.left, 2.0) && near(bp.gap, t.spacing * 0.75), 'breadcrumb part row/height/pad/gap')
    var bl = core.ui_breadcrumb_link_style(t, bh, 1.0, true)
    check(near(bl.radius.top_left, t.radius_sm) && bl.has_ring && near(bl.opacity, t.disabled_opacity), 'breadcrumb link rounded/ring/disabled')
    check(col_near(core.ui_breadcrumb_link_color(t, 0.0), t.muted_foreground) && col_near(core.ui_breadcrumb_link_color(t, 1.0), t.foreground), 'breadcrumb link color hover mix')

    // ---- steps ----
    check(core.ui_step_state(0, 2) == core.STEP_DONE && core.ui_step_state(2, 2) == core.STEP_CURRENT && core.ui_step_state(3, 2) == core.STEP_UPCOMING, 'step state vs current')
    check(core.ui_step_state(0, 5) == core.STEP_DONE && core.ui_step_state(4, 5) == core.STEP_DONE, 'past last step all done')
    var sc = core.ui_step_colors(t, core.STEP_CURRENT, false)
    check(sc.has_fill && col_near(sc.fill, t.accent) && col_near(sc.on_fill, t.accent_foreground) && col_near(sc.name, t.foreground), 'step current colors')
    var su = core.ui_step_colors(t, core.STEP_UPCOMING, false)
    check(!su.has_fill && col_near(su.on_fill, t.muted_foreground) && col_near(su.name, t.muted_foreground), 'step upcoming muted no fill')
    var sf = core.ui_step_colors(t, core.STEP_DONE, true)
    check(sf.has_fill && col_near(sf.fill, t.danger) && col_near(sf.on_fill, t.danger_foreground) && col_near(sf.name, t.danger), 'step failed danger overrides state')
    var sfd = core.ui_step_colors(t, core.STEP_UPCOMING, true)
    check(sfd.has_fill && col_near(sfd.fill, t.danger), 'step failed upcoming still danger filled')
    check(col_near(core.ui_step_connector_color(t, core.STEP_UPCOMING), t.border) && col_near(core.ui_step_connector_color(t, core.STEP_CURRENT), t.accent) && col_near(core.ui_step_connector_color(t, core.STEP_DONE), t.accent), 'step horizontal connector color')
    check(col_near(core.ui_step_vertical_color(t, core.STEP_DONE), t.accent) && col_near(core.ui_step_vertical_color(t, core.STEP_CURRENT), t.border) && col_near(core.ui_step_vertical_color(t, core.STEP_UPCOMING), t.border), 'step vertical connector color')
    var sslot = core.ui_step_slot_style(t)
    check(sslot.direction == core.DIRECTION_ROW && sslot.width.kind == core.SIZING_GROW && near(sslot.min_width, t.spacing * 2.0) && sslot.height.value == t.control_height_sm && sslot.cross == core.ALIGN_CENTER, 'step connector slot style')
    var sr = core.ui_step_rule_style(t, t.accent)
    check(sr.width.kind == core.SIZING_GROW && sr.height.kind == core.SIZING_FIXED && sr.height.value == 1.0 && col_near(sr.background, t.accent), 'step horizontal rule style')
    var sv = core.ui_step_vertical_rule_style(t, core.STEP_CURRENT)
    check(sv.absolute && near(sv.inset.left, 12.0) && near(sv.inset.top, t.control_height_sm + 4.0) && near(sv.inset.bottom, 4.0) && sv.width.value == 1.0 && col_near(sv.background, t.border), 'step vertical rule absolute/inset/color')
    var sm = core.ui_step_marker_style(t, core.STEP_CURRENT, false)
    check(sm.direction == core.DIRECTION_ROW && sm.width.value == t.control_height_sm && sm.height.value == t.control_height_sm && near(sm.radius.top_left, t.control_height_sm / 2.0) && col_near(sm.background, t.accent), 'step marker filled current')
    var smu = core.ui_step_marker_style(t, core.STEP_UPCOMING, false)
    check(smu.has_border && !smu.has_background && col_near(smu.border_color, t.border), 'step marker upcoming outlined')
    check(near(core.ui_step_glyph_size(t), t.font_size_sm + 2.0), 'step glyph size small+2')
    var srow = core.ui_step_row_style(t, true)
    check(srow.direction == core.DIRECTION_ROW && srow.cross == core.ALIGN_START && near(srow.gap, t.spacing) && srow.width.kind == core.SIZING_GROW, 'step row vertical fills')
    check(core.ui_step_row_style(t, false).width.kind == core.SIZING_FIT, 'step row horizontal fit')
    var stxt = core.ui_step_text_style(t, true)
    check(stxt.direction == core.DIRECTION_COLUMN && stxt.width.kind == core.SIZING_GROW && near(stxt.padding.bottom, t.spacing * 2.0), 'step vertical text padding')
    check(core.ui_step_text_style(t, false).width.kind == core.SIZING_FIT && core.ui_step_name_row_style(t).height.value == t.control_height_sm, 'step name row height')

    // ---- accordion ----
    check(core.ui_accordion_focus_move(0, 3, core.KEY_UP) == 0 && core.ui_accordion_focus_move(2, 3, core.KEY_DOWN) == 2, 'accordion focus stops at ends')
    check(core.ui_accordion_focus_move(1, 3, core.KEY_DOWN) == 2 && core.ui_accordion_focus_move(1, 3, core.KEY_UP) == 0 && core.ui_accordion_focus_move(1, 3, core.KEY_HOME) == 0 && core.ui_accordion_focus_move(0, 3, core.KEY_END) == 2, 'accordion Up/Down/Home/End')
    check(core.ui_accordion_focus_move(1, 0, core.KEY_DOWN) == -1 && core.ui_accordion_focus_move(1, 3, core.KEY_LEFT) == 1, 'accordion empty/unknown key keeps')
    var akeys = vec<int>.alloc(&ac.heap, 0, 0)
    akeys.push(core.KEY_DOWN); akeys.push(core.KEY_DOWN); akeys.push(core.KEY_UP); akeys.push(core.KEY_END)
    check(core.ui_accordion_focus_keys(akeys, 0, 4) == 3, 'accordion key run applied in order')
    akeys.deinit()
    var aho = core.ui_accordion_header_outer_style()
    check(aho.direction == core.DIRECTION_COLUMN && aho.width.kind == core.SIZING_GROW && near(aho.padding.top, 4.0) && near(aho.padding.bottom, 4.0), 'accordion header outer py4 fill')
    var ahs = core.ui_accordion_header_style(t, 0.5, 0.0, false)
    check(ahs.direction == core.DIRECTION_ROW && ahs.width.kind == core.SIZING_GROW && ahs.min_height == t.row_height && near(ahs.background.a, 0.5) && near(ahs.padding.left, 8.0), 'accordion header item style/muted alpha')
    check(core.ui_accordion_header_style(t, 0.0, 0.0, true).opacity == t.disabled_opacity, 'accordion header disabled dims')
    check(near(core.ui_accordion_arrow_angle(0.0), 1.5707964) && near(core.ui_accordion_arrow_angle(1.0), 1.5707964 + 3.1415927), 'accordion arrow closed/down open/up')
    var abody = core.ui_accordion_body_style(t)
    check(abody.direction == core.DIRECTION_COLUMN && abody.width.kind == core.SIZING_GROW && near(abody.padding.left, 8.0) && near(abody.padding.right, 8.0) && near(abody.padding.top, 0.0) && near(abody.padding.bottom, 10.0) && near(abody.gap, t.spacing), 'accordion body padding/gap')

    // ---- collapsible ----
    var chs = core.ui_collapsible_header_style(t, 0.0, 0.0, false)
    check(chs.direction == core.DIRECTION_ROW && near(chs.gap, 6.0) && chs.width.kind == core.SIZING_GROW, 'collapsible header gap 6')
    var cbody = core.ui_collapsible_body_style(t)
    check(cbody.direction == core.DIRECTION_COLUMN && near(cbody.padding.left, 24.0) && near(cbody.gap, t.spacing) && cbody.width.kind == core.SIZING_GROW, 'collapsible body indented past arrow')
    check(near(core.ui_collapsible_arrow_angle(0.0), 0.0) && near(core.ui_collapsible_arrow_angle(1.0), 1.5707964), 'collapsible arrow angle right/down')
    var clip = core.ui_collapsible_clip_style(100.0, 0.25)
    check(clip.width.kind == core.SIZING_GROW && clip.height.kind == core.SIZING_FIXED && near(clip.height.value, 25.0) && clip.clip, 'collapsible clipped height by turn')
    check(core.ui_collapsible_reveal() > 1.6 && core.ui_collapsible_reveal() < 1.67 && core.ui_collapsible_arrow() == 10.0 && core.ui_collapsible_arrow_gap() == 6.0, 'collapsible reveal/arrow/gap constants')

    // ---- sidebar ----
    check(near(core.ui_sidebar_lit(0.2, 0.8), 0.4) && near(core.ui_sidebar_lit(0.5, 0.8), 0.5), 'sidebar lit max(on,hover*0.5)')
    var sis = core.ui_sidebar_item_style(t, 1.0, 0.0, 0.0, false)
    check(sis.direction == core.DIRECTION_ROW && sis.width.kind == core.SIZING_GROW && col_near(sis.background, t.muted.alpha(1.0)) && near(sis.padding.left, 8.0) && sis.min_height == t.row_height, 'sidebar item style/selected fill')
    check(col_near(core.ui_sidebar_icon_color(t, 0.0), t.muted_foreground) && col_near(core.ui_sidebar_icon_color(t, 1.0), t.foreground) && near(core.ui_sidebar_icon_size(t), t.font_size + 2.0), 'sidebar icon color/size')
    var sls = core.ui_sidebar_label_style()
    check(sls.direction == core.DIRECTION_ROW && sls.width.kind == core.SIZING_GROW && near(sls.padding.left, 8.0) && near(sls.padding.top, 8.0) && near(sls.padding.bottom, 4.0), 'sidebar label row padding')

    println('ui_widget_data tests:', g_pass, 'passed,', g_fail, 'failed')
}
