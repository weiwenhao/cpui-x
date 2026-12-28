import cpui.core as core
import cpui.render as r
import allocator as ac
import cpui.icons as icons

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn near64(f64 a, f64 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.000001 }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }

fn main() {
    var t = core.theme_light(true)

    // ---- Button state / colors / style ----
    var b = core.button_state_new()
    check(b.variant == core.BUTTON_SECONDARY && b.size == core.UI_SIZE_MEDIUM && b.width.kind == core.SIZING_FIT && !b.disabled, 'Button defaults secondary/medium/fit')
    var bf = b
    bf.disabled = true
    bf.focusable_when_disabled = true
    check(core.ui_button_focus_only(bf), 'disabled focusable button with no parent disable is focus-only')
    var bfp = bf
    bfp.disabled_by_parent = true
    check(!core.ui_button_focus_only(bfp), 'disabled enclosing container removes focus-only')

    // ---- Checkbox ----
    var cb = core.checkbox_state_t{checked: false, indeterminate: false}
    var cf0 = core.ui_checkbox_interact(cb, false)
    check(!cf0.checked && !cf0.changed && !cf0.mixed && !cf0.filled, 'Checkbox idle unchecked')
    var cf1 = core.ui_checkbox_interact(cb, true)
    check(cf1.checked && cf1.changed && !cf1.mixed && cf1.filled, 'Checkbox click checks')
    var cb1 = core.checkbox_state_t{checked: true, indeterminate: false}
    var cf2 = core.ui_checkbox_interact(cb1, true)
    check(!cf2.checked && cf2.changed && !cf2.filled, 'Checkbox click unchecks')
    var cbi = core.checkbox_state_t{checked: false, indeterminate: true}
    var cfi0 = core.ui_checkbox_interact(cbi, false)
    check(!cfi0.checked && !cfi0.changed && cfi0.mixed && cfi0.filled, 'Checkbox indeterminate stays mixed until change')
    var cfi1 = core.ui_checkbox_interact(cbi, true)
    check(cfi1.checked && cfi1.changed && !cfi1.mixed && cfi1.filled, 'Checkbox click indeterminate checks')

    // ---- Switch ----
    check(core.ui_switch_target_min(-3.0) == 0.0 && core.ui_switch_target_min(40.0) == 40.0 && core.ui_switch_target_min(1.0 / 0.0) == 0.0 && core.ui_switch_target_min(0.0 / 0.0) == 0.0, 'Switch target_min clamps finite/positive')
    check(col_near(core.ui_switch_thumb_color(t, 0.0), t.switch_thumb_off) && col_near(core.ui_switch_thumb_color(t, 1.0), t.accent_foreground) && col_near(core.ui_switch_thumb_color(t, 0.5), t.switch_thumb_off.mix(t.accent_foreground, 0.5)), 'Switch thumb color blend')
    var sws = core.ui_switch_style(t, 0.0, 0.0, true, false)
    check(sws.direction == core.DIRECTION_ROW && sws.gap == 8.0 && sws.min_width == 0.0 && sws.min_height == 0.0, 'Switch style defaults')
    var sws2 = core.ui_switch_style(t, 72.0, 40.0, false, false)
    check(sws2.gap == 0.0 && sws2.main == core.ALIGN_CENTER && sws2.min_width == 72.0 && sws2.min_height == 40.0, 'Switch empty label wider target centers with no gap')
    var sws3 = core.ui_switch_style(t, 72.0, 40.0, true, false)
    check(sws3.gap == 8.0 && sws3.main == core.ALIGN_START, 'Switch labeled wider target keeps gap')
    var sws4 = core.ui_switch_style(t, 44.0, 0.0, false, false)
    check(sws4.gap == 8.0, 'Switch target exactly track+gap does not center')
    check(!core.ui_switch_focus_on_track(0.0, 0.0) && core.ui_switch_focus_on_track(72.0, 0.0) && core.ui_switch_focus_on_track(0.0, 40.0), 'Switch focus ring target track only with min size')
    check(core.ui_switch_style(t, 0.0, 0.0, true, true).opacity == t.disabled_opacity, 'Switch disabled dims')

    // ---- Toggle ----
    var tg = core.toggle_state_new()
    check(tg.size == core.UI_SIZE_MEDIUM && !tg.outline && !tg.inside, 'Toggle defaults medium/not outline')
    var tgi = tg
    tgi.icon_only = true
    check(!core.ui_toggle_icon_only(tgi), 'Toggle icon-only requires an icon')
    tgi.has_icon = true
    check(core.ui_toggle_icon_only(tgi), 'Toggle icon-only with icon')
    check(core.ui_toggle_background(t, false, 0.0).a == 0.0 && near(core.ui_toggle_background(t, false, 0.5).a, 0.5), 'Toggle rest fill uses hover alpha')
    var tgs = core.ui_toggle_style(tg, t, false, 0.0, 0.0, false)
    check(tgs.direction == core.DIRECTION_ROW && tgs.height.kind == core.SIZING_FIXED && tgs.height.value == t.control_height && tgs.cross == core.ALIGN_CENTER, 'Toggle style row/medium height/center')
    check(near(tgs.padding.left, core.ui_size_padding(core.UI_SIZE_MEDIUM, t) * 10.0 / 14.0) && near(tgs.gap, t.spacing * 0.75) && near(tgs.radius.top_left, t.radius), 'Toggle padding/gap/radius')
    var tgo = tg
    tgo.outline = true
    check(core.ui_toggle_style(tgo, t, false, 0.0, 0.0, false).has_border, 'Toggle outline adds border')
    var tgin = tg
    tgin.inside = true
    tgin.outline = true
    var tgsin = core.ui_toggle_style(tgin, t, false, 0.0, 0.0, false)
    check(tgsin.height.kind == core.SIZING_GROW && near(tgsin.radius.top_left, t.radius_sm) && !tgsin.has_border, 'Toggle inside group fills height, small radius, no border')
    var tgico = tg
    tgico.has_icon = true
    tgico.icon_only = true
    var tgsico = core.ui_toggle_style(tgico, t, false, 0.0, 0.0, false)
    check(tgsico.width.kind == core.SIZING_FIXED && tgsico.width.value == t.control_height && tgsico.padding.left == 0.0, 'Toggle icon-only square/zero padding')
    var tgicoin = tgico
    tgicoin.inside = true
    var tgsicoin = core.ui_toggle_style(tgicoin, t, false, 0.0, 0.0, false)
    check(near(tgsicoin.width.value, t.control_height - 6.0), 'Toggle icon-only inside uses inner height')
    check(core.ui_toggle_style(tgo, t, false, 0.0, 0.0, true).opacity == t.disabled_opacity, 'Toggle disabled dims')

    // ---- Separator / container styles ----
    var card = core.ui_card_style(t)
    check(card.direction == core.DIRECTION_COLUMN && card.width.kind == core.SIZING_GROW && near(card.padding.left, t.spacing * 2.0) && near(card.gap, t.spacing * 1.5), 'Card style column/fill/padding/gap')
    check(card.has_border && near(card.border_width, 1.0) && col_near(card.background, t.surface) && near(card.radius.top_left, t.radius_lg), 'Card surface/border/radius')
    check(card.has_shadow && card.shadow.blur == 12.0 && card.shadow.offset == 2.0, 'Card shadow 12/2')
    check(near(core.ui_skeleton_strength(t, 0.0), 1.0) && near(core.ui_skeleton_strength(t, 1.0), 0.5), 'Skeleton strength cosine pulse')
    var tstill = t
    tstill.motion = 0.0
    check(core.ui_skeleton_strength(tstill, 1.0) == 1.0, 'Skeleton strength static without motion')
    var sk = core.ui_skeleton_style(t, 0.5, 14.0)
    check(sk.width.kind == core.SIZING_GROW && sk.height.value == 14.0 && near(sk.radius.top_left, t.radius) && near(sk.background.a, t.secondary.a * 0.5), 'Skeleton style width/height/radius/color')

    // ---- Slider numeric logic ----
    var bd1 = core.ui_slider_bounds(true, 10.0, 0.0)
    check(bd1[0] == 0.0 && bd1[1] == 10.0, 'Slider integer bounds swap reversed range')
    var bdn = core.ui_slider_bounds(false, 0.0 / 0.0, 5.0)
    check(bdn[0] == 5.0 && bdn[1] == 5.0, 'Slider float bounds NaN end takes other')
    var bdb = core.ui_slider_bounds(false, 0.0 / 0.0, 0.0 / 0.0)
    check(bdb[0] == 0.0 && bdb[1] == 0.0, 'Slider float bounds both NaN zero')
    check(core.ui_slider_clamp(-2.0, 0.0, 10.0, false) == 0.0 && core.ui_slider_clamp(20.0, 0.0, 10.0, false) == 10.0 && core.ui_slider_clamp(0.0 / 0.0, 2.0, 8.0, false) == 2.0, 'Slider clamp/NaN')
    check(core.ui_slider_clamp(3.6, 0.0, 10.0, true) == 4.0, 'Slider integer clamp rounds')
    var stf = core.ui_slider_step_for(true, false, 0.0)
    check(stf[0] && stf[1] == 1.0, 'Slider default integer step 1')
    var stg = core.ui_slider_step_for(false, false, 0.0)
    check(!stg[0], 'Slider float without step uses 1% range')
    var sth = core.ui_slider_step_for(false, true, 2.5)
    check(sth[0] && sth[1] == 2.5, 'Slider explicit positive step')
    var stz = core.ui_slider_step_for(false, true, 0.0)
    check(!stz[0], 'Slider non-positive step treated none')
    check(core.ui_slider_interpolate(0.0, 10.0, 0.5, true, true, 1.0) == 5.0 && core.ui_slider_interpolate(0.0, 10.0, 0.75, true, true, 1.0) == 8.0, 'Slider integer interpolation rounds offset')
    check(core.ui_slider_interpolate(0.0, 10.0, 0.999, true, true, 1.0) == 10.0, 'Slider interpolation reaches hi endpoint')
    check(core.ui_slider_interpolate(0.0, 10.0, 0.9, true, true, 4.0) == 10.0 && core.ui_slider_interpolate(0.0, 10.0, 0.8, true, true, 4.0) == 8.0, 'Slider final shorter step interval midpoint')
    check(near64(core.ui_slider_interpolate(0.0, 1.0, 0.3, false, true, 0.25), 0.25), 'Slider float interpolation snaps to step')
    check(near64(core.ui_slider_interpolate(0.0, 1.0, 0.96, false, true, 0.3), 1.0), 'Slider float final shorter step interval')
    check(near64(core.ui_slider_interpolate(0.0, 10.0, 0.33, false, false, 0.0), 3.3), 'Slider float no-step interpolation')

    check(core.ui_slider_nudge(core.KEY_LEFT, 5.0, 0.0, 10.0, true, true, 1.0) == 4.0 && core.ui_slider_nudge(core.KEY_UP, 5.0, 0.0, 10.0, true, true, 1.0) == 6.0, 'Slider nudge arrows')
    check(core.ui_slider_nudge(core.KEY_HOME, 5.0, 0.0, 10.0, true, true, 1.0) == 0.0 && core.ui_slider_nudge(core.KEY_END, 5.0, 0.0, 10.0, true, true, 1.0) == 10.0, 'Slider Home/End bounds')
    check(core.ui_slider_nudge(9999, 5.0, 0.0, 10.0, true, true, 1.0) == 5.0, 'Slider unrelated key unchanged')
    check(near64(core.ui_slider_nudge(core.KEY_RIGHT, 5.0, 0.0, 10.0, false, false, 0.0), 5.1), 'Slider float nudge 1 percent')
    check(core.ui_slider_nudge(core.KEY_RIGHT, 10.0, 0.0, 10.0, true, true, 1.0) == 10.0, 'Slider nudge clamps at hi')
    var keys = vec<int>.alloc(&ac.heap, 0, 0)
    keys.push(core.KEY_RIGHT); keys.push(core.KEY_RIGHT); keys.push(core.KEY_HOME); keys.push(core.KEY_END)
    check(core.ui_slider_nudge_keys(keys, 1.0, 0.0, 10.0, true, true, 2.0) == 10.0, 'Slider nudge key sequence')
    keys.deinit()

    var srect = r.rect_new(0.0, 0.0, 100.0, 16.0)
    check(core.ui_slider_value_at(8.0, srect, 0.0, 10.0, true, true, 1.0) == 0.0 && core.ui_slider_value_at(92.0, srect, 0.0, 10.0, true, true, 1.0) == 10.0, 'Slider pointer value at track ends')
    check(core.ui_slider_value_at(50.0, srect, 0.0, 10.0, true, true, 1.0) == 5.0 && core.ui_slider_value_at(80.0, srect, 0.0, 10.0, true, true, 1.0) == 9.0, 'Slider pointer value midpoint/snap')
    var ro = core.ui_range_slider_order(80.0, 20.0)
    check(ro[0] == 20.0 && ro[1] == 80.0, 'RangeSlider orders reversed values')
    check(core.ui_range_slider_grab_high(0.5, 0.2, 0.8) == false, 'RangeSlider center grabs low')
    check(core.ui_range_slider_grab_high(0.9, 0.2, 0.8) == true, 'RangeSlider nearer high')
    check(core.ui_range_slider_grab_high(0.6, 0.5, 0.5) == true && core.ui_range_slider_grab_high(0.4, 0.5, 0.5) == false, 'RangeSlider coincident thumbs choose pointer side')
    var drh = core.ui_range_slider_drag(true, 0.1, 0.2, 0.8, 0.0, 1.0, false)
    check(drh.high == 0.2 && drh.low == 0.2, 'RangeSlider high thumb stops at low')
    var drl = core.ui_range_slider_drag(false, 0.9, 0.2, 0.8, 0.0, 1.0, false)
    check(drl.low == 0.8 && drl.high == 0.8, 'RangeSlider low thumb stops at high')

    var tr = core.ui_slider_track_rect(100.0, 40.0)
    check(tr.x == 0.0 && tr.y == 17.0 && tr.w == 100.0 && tr.h == 6.0, 'Slider track rect centered 6px')
    check(col_near(core.ui_slider_accent_color(t, false), t.accent) && col_near(core.ui_slider_accent_color(t, true), t.border_strong), 'Slider disabled accent uses border_strong')
    var thb = core.ui_slider_thumb_rect(50.0, 40.0)
    check(thb.x == 42.0 && thb.y == 12.0 && thb.w == 16.0 && thb.h == 16.0, 'Slider thumb rect 16px centered')
    var halo = core.ui_slider_halo_rect(50.0, 40.0)
    check(halo.x == 39.0 && halo.y == 9.0 && halo.w == 22.0 && halo.h == 22.0, 'Slider halo rect 3px larger')
    var core0 = core.ui_slider_core_rect(50.0, 40.0, 0.0)
    var core1 = core.ui_slider_core_rect(50.0, 40.0, 1.0)
    check(core0.x == 45.0 && core0.y == 15.0 && core0.w == 10.0 && core0.h == 10.0, 'Slider thumb core at hover 0')
    check(core1.x == 44.0 && core1.y == 14.0 && core1.w == 12.0 && core1.h == 12.0, 'Slider thumb core at hover 1')

    check(core.ui_progress_clamp_fraction(0.4) == 0.4 && core.ui_progress_clamp_fraction(-2.0) == 0.0 && core.ui_progress_clamp_fraction(2.0) == 1.0 && core.ui_progress_clamp_fraction(0.0 / 0.0) == 0.0, 'Progress clamp fraction/NaN')
    var sweep0 = core.ui_progress_sweep(0.75)
    check(near(sweep0[0], 0.3) && near(sweep0[1], 0.7), 'Progress unknown sweep midpoint')
    var sweep1 = core.ui_progress_sweep(0.1)
    check(near(sweep1[0], 0.0) && near(sweep1[1], 0.093333), 'Progress sweep start clamps zero')
    var pf = core.ui_progress_fill(100.0, 6.0, 0.0, 0.5)
    check(pf.has_fill && pf.rect.x == 0.0 && pf.rect.w == 50.0 && pf.rect.h == 6.0, 'Progress fill half bar')
    var pfn = core.ui_progress_fill(4.0, 6.0, 0.0, 0.5)
    check(pfn.has_fill && pfn.rect.x == 0.0 && pfn.rect.w == 6.0, 'Progress fill never narrower than round ends/within bar')
    check(!core.ui_progress_fill(100.0, 6.0, 0.8, 0.8).has_fill, 'Progress no fill when end not above start')

    // ---- Feedback tones/badges/alerts/spinner/kbd ----
    var tn = core.ui_tone_colors(core.TONE_NEUTRAL, t)
    check(col_near(tn[0], t.muted) && col_near(tn[1], t.foreground), 'Tone neutral muted/foreground')
    var ta = core.ui_tone_colors(core.TONE_ACCENT, t)
    var accent_tint = t.background.mix(t.accent.alpha(1.0), 0.14).alpha(1.0)
    check(col_near(ta[0], t.accent.alpha(0.14)) && col_near(ta[1], core.theme_readable(t.accent, accent_tint, t.foreground)), 'Tone accent tint and readable text')
    check(core.theme_contrast(ta[1], accent_tint) >= 4.5, 'Tone accent readable contrast')
    var tw = core.ui_tone_colors(core.TONE_WARNING, t)
    check(col_near(tw[0], t.warning.alpha(0.16)), 'Tone warning strength 0.16')
    var tdg = core.ui_tone_colors(core.TONE_DANGER, t)
    check(col_near(tdg[0], t.danger.alpha(0.14)), 'Tone danger strength 0.14')
    check(core.ui_tone_icon(core.TONE_NEUTRAL) == icons.ICON_INFO && core.ui_tone_icon(core.TONE_ACCENT) == icons.ICON_INFO && core.ui_tone_icon(core.TONE_SUCCESS) == icons.ICON_SUCCESS && core.ui_tone_icon(core.TONE_WARNING) == icons.ICON_WARNING && core.ui_tone_icon(core.TONE_DANGER) == icons.ICON_ERROR, 'Tone icons')
    check(core.ui_badge_close_tint(true, 0.0) == 0.2 && near(core.ui_badge_close_tint(false, 0.5), 0.06), 'Badge close pressed/hover tint')
    var bcs = core.ui_badge_close_style(t, 12.0, t.foreground, 0.2, false, 0.0)
    check(bcs.width.value == 12.0 && bcs.height.value == 12.0 && bcs.radius.top_left == 6.0 && near(bcs.background.a, 0.2) && bcs.main == core.ALIGN_CENTER, 'Badge close circle style')
    var acs = core.ui_alert_close_style(t, 16.0)
    check(near(acs.margin.top, -(t.control_height_sm - 16.0) / 2.0) && near(acs.margin.right, -(t.spacing / 2.0)), 'Alert close slot overhang margins')

    check(core.ui_spinner_head(0.0) == 0 && core.ui_spinner_head(0.13) == 1 && core.ui_spinner_head(1.0) == 0 && core.ui_spinner_head(-0.13) == 7, 'Spinner head wraps spokes')
    check(core.ui_spinner_alpha(0, 0) == 1.0 && near(core.ui_spinner_alpha(0, 7), 1.0 - 0.85 / 8.0) && near(core.ui_spinner_alpha(0, 1), 1.0 - 7.0 * 0.85 / 8.0), 'Spinner spoke alpha fades with age')
    var sg = core.ui_spinner_segment(100.0, 0)
    check(near(sg.x0, 72.0) && near(sg.y0, 50.0) && near(sg.x1, 95.0) && near(sg.y1, 50.0) && near(sg.width, 10.0), 'Spinner segment angle 0')
    var sg2 = core.ui_spinner_segment(100.0, 2)
    check(near(sg2.x0, 50.0) && near(sg2.y0, 72.0) && near(sg2.x1, 50.0) && near(sg2.y1, 95.0), 'Spinner segment quarter turn')
    check(core.ui_kbd_cap_size(t) == t.font_size_sm + 8.0, 'Kbd cap size small+8')
    var kbd = core.ui_kbd_style(t)
    check(kbd.direction == core.DIRECTION_ROW && kbd.height.value == t.font_size_sm + 8.0 && kbd.min_width == t.font_size_sm + 8.0 && kbd.padding.left == 5.0 && kbd.main == core.ALIGN_CENTER && col_near(kbd.background, t.muted) && near(kbd.radius.top_left, t.radius_sm), 'Kbd cap style height/min/px/center/muted/radius_sm')

    // ---- Text options ----

    println('ui_widget tests:', g_pass, 'passed,', g_fail, 'failed')
}
