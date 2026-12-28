import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(core.damage_visible(r.rect_new(0.0, 0.0, 1.0, 1.0)) && !core.damage_visible(r.rect_new(0.0, 0.0, 0.0, 4.0)), 'damage visible')
    var outer = r.rect_new(0.0, 0.0, 100.0, 50.0)
    check(core.damage_contains(outer, r.rect_new(10.0, 10.0, 20.0, 20.0)) && !core.damage_contains(outer, r.rect_new(90.0, 10.0, 20.0, 20.0)), 'damage contains')
    var u = core.context_rect_union(r.rect_new(0.0, 0.0, 10.0, 20.0), r.rect_new(5.0, 4.0, 20.0, 10.0))
    check(u.x == 0.0 && u.y == 0.0 && u.w == 25.0 && u.h == 20.0, 'context rect union')
    var ds = core.image_drawn_size(r.rect_new(0.0, 0.0, 10.25, 4.5), 1.0)
    check(ds[0] == 10 && ds[1] == 5, 'image drawn_size round half up')
    var ds2 = core.image_drawn_size(r.rect_new(0.0, 0.0, 0.0, 4.0), 2.0)
    check(ds2[0] == 0 && ds2[1] == 8, 'image drawn_size zero width')
    println('core_context_damage tests:', g_pass, 'passed,', g_fail, 'failed')
}
