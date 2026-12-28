import allocator as ac
import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(core.context_exact_scale(1.0) && core.context_exact_scale(2.0) && core.context_exact_scale(0.5), 'exact_scale powers of two')
    check(!core.context_exact_scale(1.5) && !core.context_exact_scale(0.0), 'exact_scale non powers/zero')
    check(core.context_scroll_px(1.24, 2.0) == 2 && core.context_scroll_px(-1.24, 2.0) == -2, 'scroll_px rounds half up physical')
    [u8; 7] b = [97, 99, 114, 111, 115, 115, 255]
    check(core.context_across(core.id_root()) == core.id_with_bytes(core.id_root(), &b[0] as anyptr, 7) && core.context_across(7) != 7, 'across id with rust str hash bytes')
    var hits = vec<core.hit_t>.alloc(&ac.heap, core.hit_t{}, 0)
    hits.push(core.hit_t{id: 1, rect: r.rect_new(0.0,0.0,100.0,100.0), layer: 0})
    hits.push(core.hit_t{id: 2, rect: r.rect_new(20.0,20.0,50.0,50.0), layer: 1})
    hits.push(core.hit_t{id: 3, rect: r.rect_new(0.0,0.0,100.0,100.0), layer: 1})
    var h1 = core.context_topmost_at(hits, 25.0, 25.0)
    check(h1.ok && h1.id == 3 && h1.layer == 1, 'topmost higher layer and later declaration tie')
    var h2 = core.context_topmost_at(hits, 90.0, 90.0)
    check(h2.ok && h2.id == 3, 'topmost layer 1 over layer 0 outside inner')
    var h3 = core.context_topmost_at(hits, 300.0, 300.0)
    check(!h3.ok, 'topmost none outside all')
    hits.deinit()
    println('core_context_helpers tests:', g_pass, 'passed,', g_fail, 'failed')
}
