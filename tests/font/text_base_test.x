import libc
import cpui.src.font.{
    FONT_KIND_MONO, FONT_KIND_UI, TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL, font_mono, font_quantize, font_ui,
    font_weight_light, font_weight_medium, font_weight_normal, font_weight_step, font_weights_default,
    font_weights_uniform, text_bold_ratio, text_direction_is_rtl, text_direction_of, text_metrics_on_pixel_grid,
    text_metrics_t, text_oblique_degrees,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }

fn main() {
    var f = font_ui(14.0)
    check(f.kind == FONT_KIND_UI && f.size == 14.0 && f.weight == 400, 'Font::ui defaults')
    var m = font_mono(13.0).bold()
    check(m.kind == FONT_KIND_MONO && m.weight == 700, 'Font::mono bold')
    var i = font_ui(14.0).italic_text()
    check(i.italic && !f.italic, 'Font italic copy')
    var w = font_ui(14.0).with_weight(font_weight_medium())
    check(w.weight == 500, 'Font weight builder')
    check(font_ui(14.0).weight == font_weight_normal(), 'FontWeight default NORMAL')
    check(font_weight_step(100) == -3 && font_weight_step(400) == 0 && font_weight_step(900) == 5, 'FontWeight step')
    var sp = font_ui(14.0).with_letter_spacing(-0.5)
    check(sp.letter_spacing == -0.5, 'letter spacing')
    var nanv = font_ui(14.0).with_letter_spacing(0.0 / 0.0)
    check(nanv.letter_spacing == 0.0, 'non-finite spacing -> 0')
    var t = font_ui(14.0).with_tabular_nums()
    check(t.tabular_nums, 'tabular nums')
    var mt = text_metrics_t{ascent: 10.0, descent: 3.0, cell: 8.4, x_height: 7.0, cap_height: 9.0}
    var grid = text_metrics_on_pixel_grid(mt, 1.5)
    check(near(grid.cell, libc.roundf(8.4 * 1.5) / 1.5), 'Metrics on pixel grid')
    var pr = font_ui(14.0).bold().italic_text().with_tabular_nums().parts()
    check(pr.kind == FONT_KIND_UI && pr.step == 3 && pr.italic && pr.tabular && pr.size == 14.0, 'Font parts')
    var q = font_quantize(14.3)
    check(q[0] == 57 && near(q[1], 14.25), 'font_quantize quarter pixels')
    var q0 = font_quantize(-1.0)
    check(q0[0] == 0 && q0[1] == 0.0, 'font_quantize clamps non-positive')
    check(near(text_oblique_degrees(), 10.0) && near(text_bold_ratio(), 1.0 / 24.0), 'bold ratio/oblique constants')
    var fw = font_weights_uniform(font_weight_light())
    check(fw.ui == 300 && fw.mono == 300, 'FontWeights::uniform')
    var fd = font_weights_default()
    check(fd.ui == 400 && fd.mono == 400, 'FontWeights::default')
    check(text_direction_of('hello') == TEXT_DIRECTION_LTR, 'direction LTR')
    check(text_direction_of('123 שלום') == TEXT_DIRECTION_RTL, 'direction first strong RTL after digits')
    check(text_direction_of('abc שלום') == TEXT_DIRECTION_LTR, 'direction first strong LTR before RTL')
    check(text_direction_is_rtl(TEXT_DIRECTION_RTL), 'direction is_rtl')
    println('text_base tests:', g_pass, 'passed,', g_fail, 'failed')
}
