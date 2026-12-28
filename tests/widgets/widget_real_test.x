import cpui.src.core
import cpui.src.font.{font_weight_bold}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }
fn opt(u64 id):core.ui_core_opt_id_t { return core.ui_core_opt_id_t{has: true, id: id} }

fn test_buttons() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_build(320.0 as f32, 200.0 as f32)

    var bid = ui.peek_id(core.UI_KIND_BUTTON)
    ui.interaction.clicked = opt(bid)
    var br = ui.button('Save').primary().w(core.sizing_fixed(120.0 as f32)).response()
    check(br.id == bid && br.clicked && !br.hovered && !br.changed, 'button click response id/clicked')
    check(ui.tree.nodes.len() == 3 && ui.elements.len() == 3, 'button opens row and text leaf')
    check(ui.tree.nodes[1].style.direction == core.DIRECTION_ROW && ui.tree.nodes[1].style.width.kind == core.SIZING_FIXED && ui.tree.nodes[1].style.width.value == 120.0, 'button node row/fixed width')
    check(near(ui.tree.nodes[1].style.height.value, theme.control_height) && col_near(ui.tree.nodes[1].style.background, theme.accent), 'button medium height/accent bg')
    check(ui.widgets.len() == 1 && ui.widgets[0].id == bid && ui.widgets[0].node == 1, 'button registers interactive node')
    check(ui.focusables.len() == 1 && ui.focusables[0].id == bid, 'button focus order')
    check(ui.elements[2].kind == core.UI_CORE_CONTENT_TEXT && near(ui.elements[2].font.size, theme.font_size) && col_near(ui.elements[2].color, theme.accent_foreground), 'button label text style')
    var label = ui.text_slice(ui.elements[2].text)
    check(label == 'Save', 'button text arena slice')
    label.deinit()

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    var bid2 = ui.peek_id(core.UI_KIND_BUTTON)
    ui.interaction.hovered = opt(bid2)
    var hover_node = ui.tree.nodes.len()
    var br2 = ui.button('Hover').response()
    check(br2.hovered && br2.id == bid2, 'button hover response')
    check(col_near(ui.tree.nodes[hover_node].style.background, theme.secondary.mix(theme.secondary_foreground, 0.05)), 'button hovered secondary blend')
    check(ui.widgets.len() == 2 && ui.focusables.len() == 2, 'button second enabled widget')

    ui.interaction.hovered = core.ui_core_opt_id_t{}
    var w_before = ui.widgets.len()
    var bid3 = ui.peek_id(core.UI_KIND_BUTTON)
    ui.interaction.clicked = opt(bid3)
    var dis_node = ui.tree.nodes.len()
    var br3 = ui.button('No').disabled(true).response()
    check(!br3.clicked && !br3.changed && br3.id == bid3, 'button disabled ignores click')
    check(ui.widgets.len() == w_before, 'button disabled not interactive')
    check(near(ui.tree.nodes[dis_node].style.opacity, theme.disabled_opacity), 'button disabled opacity')

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    var load_node = ui.tree.nodes.len()
    var load_id = ui.peek_id(core.UI_KIND_BUTTON)
    ui.button('Wait').loading(true).show()
    check(ui.tree.nodes[load_node].style.opacity == 1.0, 'button loading not dimmed')
    // Only its spinner, a canvas, is registered (Canvas::show's Ui::widget); the button is not.
    var load_widget = false
    var wi = w_before
    for wi < ui.widgets.len() {
        if ui.widgets[wi].id == load_id { load_widget = true }
        wi += 1
    }
    check(!load_widget && ui.widgets.len() == w_before + 1, 'button loading disabled')
    check(ui.elements.len() == ui.tree.nodes.len(), 'button elements match')

    var bid5 = ui.peek_id(core.UI_KIND_BUTTON)
    ui.ctx.focus.focus_set = true; ui.ctx.focus.focus = bid5
    var br5 = ui.button('Focus').disabled(true).focusable_when_disabled(true).response()
    check(br5.focused && !br5.clicked, 'button focusable_when_disabled keeps focus')
    ui.ctx.focus.focus_set = false
    check(ui.end_build(), 'button build ends cleanly')
    ui.deinit()
}

fn test_checkbox_switch_toggle() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_build(360.0 as f32, 240.0 as f32)

    var cid = ui.peek_id(core.UI_KIND_CHECK)
    ui.interaction.clicked = opt(cid)
    var co = ui.checkbox_place(ui.checkbox(false, 'Remember'))
    check(co.response.id == cid && co.response.clicked && co.response.changed && co.checked, 'checkbox click checks and changes')
    check(ui.tree.nodes[1].style.direction == core.DIRECTION_ROW && ui.tree.nodes[1].style.gap == 8.0, 'checkbox row/gap')
    check(ui.tree.nodes[2].style.width.value == theme.font_size + 2.0 && ui.tree.nodes[2].style.height.value == theme.font_size + 2.0, 'checkbox box size font+2')
    check(ui.elements[2].kind == core.UI_CORE_CONTENT_CHECK && ui.elements[2].check_checked > 0.0, 'checkbox uses Content::Check')
    check(ui.widgets.len() == 1 && ui.focusables.len() == 1, 'checkbox interactive/focusable')
    var clabel = ui.text_slice(ui.elements[3].text)
    check(clabel == 'Remember', 'checkbox label slice')
    clabel.deinit()

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    var mixed_node = ui.tree.nodes.len()
    var co2 = ui.checkbox_place(ui.checkbox(false, 'All').indeterminate(true))
    check(!co2.checked && !co2.response.changed, 'checkbox indeterminate stays mixed')
    check(ui.elements[mixed_node + 1].kind == core.UI_CORE_CONTENT_CHECK && ui.elements[mixed_node + 1].check_mixed > 0.0, 'checkbox indeterminate uses Content::Check mixed')

    var w_before = ui.widgets.len()
    var cid3 = ui.peek_id(core.UI_KIND_CHECK)
    ui.interaction.clicked = opt(cid3)
    var off_node = ui.tree.nodes.len()
    var co3 = ui.checkbox_place(ui.checkbox(false, 'Off').disabled(true))
    check(!co3.response.clicked && !co3.response.changed && !co3.checked, 'checkbox disabled ignores click')
    check(ui.widgets.len() == w_before, 'checkbox disabled not interactive')
    check(ui.elements[off_node + 1].kind == core.UI_CORE_CONTENT_CHECK && ui.elements[off_node + 1].check_checked == 0.0, 'checkbox unchecked uses Content::Check unchecked')

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    var sid = ui.peek_id(core.UI_KIND_SWITCH)
    ui.interaction.clicked = opt(sid)
    var sw_node = ui.tree.nodes.len()
    var so = ui.switch_place(ui.switch(false, 'Sync').min_w(72.0 as f32).min_h(40.0 as f32))
    check(so.response.id == sid && so.response.clicked && so.response.changed && so.on, 'switch toggles on click')
    check(ui.tree.nodes[sw_node].style.direction == core.DIRECTION_ROW && near(ui.tree.nodes[sw_node].style.min_width, 72.0) && near(ui.tree.nodes[sw_node].style.min_height, 40.0) && ui.tree.nodes[sw_node].style.gap == 8.0, 'switch row/min sizes/gap')
    check(ui.tree.nodes[sw_node + 1].style.width.value == 36.0 && ui.tree.nodes[sw_node + 1].style.height.value == 20.0 && ui.elements[sw_node + 1].kind == core.UI_CORE_CONTENT_SWITCH && ui.elements[sw_node + 1].switch_on > 0.0, 'switch track on')
    check(near(ui.tree.nodes[sw_node + 1].style.radius.top_left, 10.0), 'switch track rounded 10')

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    var sw2_node = ui.tree.nodes.len()
    var so2 = ui.switch_place(ui.switch(false, '').min_w(50.0 as f32))
    check(ui.tree.nodes[sw2_node].style.gap == 0.0 && ui.tree.nodes[sw2_node].style.main == core.ALIGN_CENTER && near(ui.tree.nodes[sw2_node].style.min_width, 50.0), 'switch empty wider target centers track')
    check(!so2.response.changed && !so2.on, 'switch no click unchanged')

    var tid = ui.peek_id(core.UI_KIND_BUTTON)
    ui.interaction.clicked = opt(tid)
    var tg_node = ui.tree.nodes.len()
    var to = ui.toggle_place(ui.toggle(true, 'Bold').outline().small())
    check(to.response.id == tid && to.response.clicked && to.response.changed && !to.pressed, 'toggle pressed toggles off')
    check(near(ui.tree.nodes[tg_node].style.height.value, theme.control_height_sm) && ui.tree.nodes[tg_node].style.has_border && near(ui.tree.nodes[tg_node].style.border_width, 1.0), 'toggle small outline style')
    check(ui.tree.nodes[tg_node].style.background.a == 0.0 && col_near(ui.elements[tg_node + 1].color, theme.muted_foreground), 'toggle unpressed rest colors')

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    var tid2 = ui.peek_id(core.UI_KIND_BUTTON)
    ui.interaction.clicked = opt(tid2)
    var tg2_node = ui.tree.nodes.len()
    var to2 = ui.toggle_place(ui.toggle(false, 'Bold'))
    check(to2.pressed && to2.response.changed, 'toggle unpressed toggles on')
    check(col_near(ui.tree.nodes[tg2_node].style.background, theme.secondary), 'toggle pressed secondary background')

    ui.interaction.clicked = core.ui_core_opt_id_t{}
    check(ui.end_build(), 'checkbox/switch/toggle build ends cleanly')
    ui.deinit()
}

fn test_feedback_and_text() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_build(400.0 as f32, 200.0 as f32)

    // feedback.rs badge, alert, kbd and spinner: tests/ui_feedback_test.x.
    // slider.rs Progress: a decoration canvas 6 high, a progress indicator for assistive technology.
    var pr = ui.progress(0.5).w(core.sizing_fixed(100.0 as f32)).response()
    var pnode = ui.tree.nodes.len() - 1
    var pacc = ui.ctx.access[ui.ctx.access.len() - 1]
    check(pr.id != 0 && ui.elements[pnode].kind == core.UI_CORE_CONTENT_DRAWING && ui.tree.nodes[pnode].style.height.value == 6.0 && ui.tree.nodes[pnode].style.width.value == 100.0, 'progress bar canvas size')
    check(pacc.role == core.ACCESS_ROLE_PROGRESS_INDICATOR && pacc.has_numeric && pacc.numeric_value == 0.5 && pacc.numeric_max == 1.0, 'progress describes its fraction')
    var p0 = ui.progress_unknown().w(core.sizing_fixed(80.0 as f32)).response()
    var p0acc = ui.ctx.access[ui.ctx.access.len() - 1]
    check(p0.id != 0 && p0acc.role == core.ACCESS_ROLE_PROGRESS_INDICATOR && !p0acc.has_numeric && ui.ctx.repaint, 'progress of unknown length sweeps and redraws')
    // text.rs: the look of a text without settings, cut short, of a heading and of a title.
    var tr = ui.text_place(ui.text('Hello').truncate())
    var tnode = ui.tree.nodes.len() - 1
    check(tr.id != 0 && ui.elements[tnode].kind == core.UI_CORE_CONTENT_TEXT && !ui.elements[tnode].wrap && near(ui.elements[tnode].font.size, theme.font_size) && col_near(ui.elements[tnode].color, theme.foreground), 'text truncate default style')
    check(ui.text_slice(ui.elements[tnode].text) == 'Hello', 'text arena slice')
    ui.heading('Head').show()
    var hnode = ui.tree.nodes.len() - 1
    check(near(ui.elements[hnode].font.size, theme.font_size_heading) && ui.elements[hnode].font.weight == font_weight_bold(), 'heading is bold and of the heading size')
    ui.title('Title').show()
    var tinode = ui.tree.nodes.len() - 1
    check(near(ui.elements[tinode].font.size, theme.font_size_title), 'title has the title size')
    ui.text('Clamp').line_clamp(0 as u32).show()
    var cn = ui.tree.nodes.len() - 1
    check(ui.elements[cn].has_line_clamp && ui.elements[cn].line_clamp == 1 as u32 && ui.elements[cn].wrap, 'line_clamp 0 is one line, and wraps')
    var red = r.color_hex(0xff0000)
    ui.text('Styled').text_color(red).w_fill().align(core.ALIGN_CENTER).line_height(20.0).letter_spacing(4.0).show()
    var sn = ui.tree.nodes.len() - 1
    check(col_near(ui.elements[sn].color, red) && ui.elements[sn].width.kind == core.SIZING_GROW && ui.elements[sn].align == core.ALIGN_CENTER, 'text color, width and align')
    check(ui.elements[sn].has_line_height && near(ui.elements[sn].line_height, 20.0) && near(ui.elements[sn].font.letter_spacing, 4.0), 'text line height and letter spacing')

    check(ui.end_build(), 'real feedback/text build ends cleanly')
    ui.deinit()
}

fn main() {
    test_buttons()
    test_checkbox_switch_toggle()
    test_feedback_and_text()
    println('ui_widget_real tests:', g_pass, 'passed,', g_fail, 'failed')
}
