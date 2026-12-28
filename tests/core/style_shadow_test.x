import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.01 as f32) }
fn main() {
    var sh = core.box_shadow_new(4.0, r.color_hex(0x000000)).with_offset(2.0, 3.0).with_spread(1.0)
    var c = core.box_shadow_caster(sh, r.rect_new(0.0, 0.0, 10.0, 20.0))
    check(c[0] && near(c[1].x, 1.0) && near(c[1].y, 2.0) && near(c[1].w, 12.0) && near(c[1].h, 22.0), 'shadow caster expands spread and offsets')
    var zero = core.box_shadow_new(4.0, r.color_hex(0x0))
    check(core.box_shadow_caster(zero, r.rect_new(0.0, 0.0, 0.0, 20.0))[0] == false, 'shadow caster empty rect invalid')
    var radii = r.corners_all(10.0)
    var rr = core.box_shadow_caster_radii(sh, r.rect_new(0.0, 0.0, 10.0, 20.0), radii)
    check(near(rr.top_left, 6.0), 'shadow caster radii clamps to min/2 then adds spread')
    var flat = core.box_shadow_new(4.0, r.color_hex(0x0)).with_spread(0.0)
    check(core.box_shadow_caster_radii(flat, r.rect_new(0.0, 0.0, 10.0, 20.0), radii).top_left == 10.0, 'zero spread leaves radii')
    println('core_style_shadow tests:', g_pass, 'passed,', g_fail, 'failed')
}
