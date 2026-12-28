import cpui.src.core
import cpui.src.font.{text_metrics_t}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn main() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_build(120.0 as f32, 160.0 as f32)

    // Pure decoration card: green background, 2px red solid border, no radius.
    var green = r.color_hex(0x00c000)
    var red = r.color_hex(0xff0000)
    var card = core.ui_core_column().w(core.sizing_fixed(40.0 as f32)).h(core.sizing_fixed(20.0 as f32)).bg(green).border(2.0 as f32, red)
    ui.container_begin(card)
    ui.container_end()

    // Content container with padding and a dark background.
    var body_bg = r.color_hex(0x202020)
    var body = core.ui_core_column().w(core.sizing_fixed(100.0 as f32)).h(core.sizing_fixed(130.0 as f32)).p(2.0 as f32).bg(body_bg)
    ui.container_begin(body)
    var blue = r.color_hex(0x0000ff)
    var rule_node = ui.leaf(core.style_default().w_px(10.0 as f32).h_px(2.0 as f32).bg(blue), 0.0 as f32, 0.0 as f32, core.ui_core_content_rule())
    var magenta = r.color_hex(0xff00ff)
    var tx = ui.text('A')
    tx = tx.text_color(magenta)
    var metrics = text_metrics_t{ascent: 8.0 as f32, descent: 2.0 as f32, cell: 10.0 as f32, x_height: 5.0 as f32, cap_height: 7.0 as f32}
    ui.text_place_with_metrics(tx, metrics, 5.0 as f32, false, 0.0 as f32)
    var chk = ui.checkbox(true, '')
    ui.checkbox_place(chk)
    var sw = ui.switch(true, '')
    ui.switch_place(sw)
    ui.container_end()

    check(ui.end_build(), 'end_build succeeds')
    check(ui.elements_match(), 'nodes and elements match')
    ui.tree.layout()

    // Find the text node (first non-empty Text) and the rule/check/switch nodes.
    var text_i = -1
    var check_i = -1
    var switch_i = -1
    var i = 0
    for i < ui.elements.len() {
        var c = ui.elements[i]
        if c.kind == core.UI_CORE_CONTENT_TEXT && c.text.end > c.text.start && text_i < 0 { text_i = i }
        if c.kind == core.UI_CORE_CONTENT_CHECK && check_i < 0 { check_i = i }
        if c.kind == core.UI_CORE_CONTENT_SWITCH && switch_i < 0 { switch_i = i }
        i += 1
    }
    check(text_i >= 0 && check_i >= 0 && switch_i >= 0, 'content records found')
    check(rule_node >= 0 as u32, 'rule leaf node exists')

    var rr = r.renderer_software_new(120.0 as f32, 160.0 as f32, 1.0 as f32, r.color_hex(0x101010))

    var snap = core.paint_ui_to_software(&rr, &ui)
    check(snap.width == 120 && snap.height == 160, 'snapshot dimensions')

    // Card background + border.
    check(rr.pixel_at(0, 0) == 0xffff0000, 'card border outer pixel red')
    check(rr.pixel_at(1, 1) == 0xffff0000, 'card border second pixel red')
    check(rr.pixel_at(2, 2) == 0xff00c000, 'card background inner pixel green')
    check(rr.pixel_at(20, 10) == 0xff00c000, 'card background center green')
    // Body container background and the outside renderer background.
    check(rr.pixel_at(90, 140) == 0xff202020, 'body background painted')
    check(rr.pixel_at(115, 150) == 0xff101010, 'renderer background outside nodes')

    // Rule node painted blue at its rect center (1px physical line).
    var rule_rect = ui.tree.nodes[rule_node as int].rect
    var rule_px = rr.pixel_at((rule_rect.x + rule_rect.w / (2.0 as f32)) as int, (rule_rect.y + rule_rect.h / (2.0 as f32)) as int)
    check(rule_px == 0xff0000ff, 'Rule content painted with its background color')

    // Check/switch content drew something distinct from the body background.
    var chk_rect = ui.tree.nodes[check_i].rect
    var chk_px = rr.pixel_at((chk_rect.x + 1.0 as f32) as int, (chk_rect.y + 1.0 as f32) as int)
    check(chk_px != 0xff202020, 'Check content painted')
    var sw_rect = ui.tree.nodes[switch_i].rect
    var sw_px = rr.pixel_at((sw_rect.x + sw_rect.w / (2.0 as f32)) as int, (sw_rect.y + sw_rect.h / (2.0 as f32)) as int)
    check(sw_px != 0xff202020, 'Switch content painted')

    // Snapshot aliases the live pixels; present_copy owns a copy that a later
    // frame cannot overwrite.
    var snap2 = rr.snapshot()
    check(snap2.pixels[0] == 0xffff0000 && snap2.pixels[10 * 120 + 20] == 0xff00c000, 'snapshot carries painted pixels')
    var presented = rr.present_copy()
    var f2 = rr.begin()
    f2.rect(r.rect_new(0.0 as f32, 0.0 as f32, 120.0 as f32, 160.0 as f32), r.color_hex(0xffffff))
    rr.end(true)
    check(presented.pixel(0, 0) == 0xffff0000 && presented.pixel(20, 10) == 0xff00c000, 'present_copy keeps the previous frame')
    check(rr.pixel_at(0, 0) == 0xffffffff && rr.pixel_at(20, 10) == 0xffffffff, 'next frame overwrites the live buffer')

    println('renderer_ui_paint tests:', g_pass, 'passed,', g_fail, 'failed')
}
