import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.0001 as f32) }
fn main() {
    var red = r.color_hex(0xff0000)
    var blue = r.color_hex(0x0000ff)
    var c = core.style_blend_color(true, red, true, blue, 0.5)
    check(c.has && near(c.value.r, 0.5) && near(c.value.b, 0.5), 'blend_color both mix')
    var from_none = core.style_blend_color(false, red, true, blue, 0.5)
    check(from_none.has && near(from_none.value.a, 0.5), 'blend_color none->some scales alpha')
    var to_none = core.style_blend_color(true, red, false, blue, 0.25)
    check(to_none.has && near(to_none.value.a, 0.75), 'blend_color some->none fades')
    check(!core.style_blend_color(false, red, false, blue, 0.5).has, 'blend_color none->none')
    var l = core.style_blend_line(true, 1.0, red, true, 3.0, blue, 0.5)
    check(l.has && near(l.width, 2.0), 'blend_line width lerp')
    var l2 = core.style_blend_line(false, 0.0, red, true, 2.0, blue, 0.5)
    check(l2.has && l2.width == 2.0, 'blend_line missing from width takes to')
    var sh = core.style_blend_shadow(true, core.box_shadow_new(4.0, red), true, core.box_shadow_new(8.0, blue), 0.5)
    check(sh.has && sh.value.blur == 6.0, 'blend_shadow both lerp')
    var sh2 = core.style_blend_shadow(false, core.box_shadow_new(4.0, red), true, core.box_shadow_new(8.0, red), 0.5)
    check(sh2.has && sh2.value.blur == 8.0 && near(sh2.value.color.a, 0.5), 'blend_shadow none->some alpha t')
    println('core_style_blend tests:', g_pass, 'passed,', g_fail, 'failed')
}
