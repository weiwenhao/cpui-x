import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn main() {
    var base = core.style_column()
    check(core.style_look_diff(base, base).is_empty(), 'look diff identical is empty')
    var changed = core.style_column().bg(r.color_hex(0xff0000)).rounded(8.0).with_opacity(0.5)
    var look = core.style_look_diff(base, changed)
    check(look.has_background && look.background_has && look.has_radius && look.has_opacity && !look.is_empty(), 'look diff changed fields')
    var mid = look.blend(base, 0.5)
    check(mid.has_background && near(mid.background.r, 1.0) && near(mid.background.a, 0.5) && near(mid.radius.top_left, 4.0) && near(mid.opacity, 0.75), 'look blend background/radius/opacity')
    var end = look.blend(base, 1.0)
    check(near(end.background.r, 1.0) && near(end.radius.top_left, 8.0), 'look blend endpoint')
    check(near(look.blend(base, 0.0).opacity, 1.0), 'look blend t0 returns base')
    var back = core.style_look_diff(changed, base)
    check(back.has_background && !back.background_has, 'look diff removing background')
    var faded = back.blend(changed, 0.5)
    check(faded.has_background && near(faded.background.a, 0.5), 'look blend none background fades alpha')
    // gradient blend
    var g0 = core.style_column().bg_gradient(core.style_gradient_linear(0.0, r.color_hex(0xff0000), r.color_hex(0x0000ff)))
    var g1 = core.style_column().bg_gradient(core.style_gradient_linear(180.0, r.color_hex(0x00ff00), r.color_hex(0xffffff)))
    var gl = core.style_look_diff(g0, g1)
    var gm = gl.blend(g0, 0.5)
    check(gm.has_gradient && near(gm.gradient.shape.angle, 90.0), 'look blend linear gradient angle')
    check(gm.gradient.has_via, 'gradient blend adds middle stop')
    // shadow
    var s0 = core.style_column().with_shadow(4.0, 1.0, r.color_hex(0x00000080))
    var s1 = core.style_column().with_shadow(8.0, 3.0, r.color_hex(0x00000080))
    var sl = core.style_look_diff(s0, s1)
    var sm = sl.blend(s0, 0.5)
    check(sm.has_shadow && near(sm.shadow.blur, 6.0) && near(sm.shadow.offset, 2.0), 'look blend shadow blur/offset')
    var g = core.style_gradient_linear(0.0, r.color_hex(0xff0000), r.color_hex(0x0000ff)).with_middle()
    check(g.has_via && g.colors[1] == 0xff800080, 'Gradient with_middle sets via and midpoint color')
    var g2 = core.style_gradient_linear(0.0, r.color_hex(0xff0000), r.color_hex(0x0000ff)).via(r.color_hex(0x00ff00)).with_middle()
    check(g2.colors[1] == 0xff00ff00, 'Gradient with_middle leaves existing via')
    println('core_style_look tests:', g_pass, 'passed,', g_fail, 'failed')
}
