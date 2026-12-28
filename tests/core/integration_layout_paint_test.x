import allocator as ac
import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_column().w_px(100.0).h_px(60.0).p(8.0).with_gap(4.0).bg(r.color_hex(0xffffff)))
    var row = t.open(core.style_row().w(core.sizing_fill()).h_px(20.0).with_gap(4.0).bg(r.color_hex(0xeeeeee)))
    var badge = t.leaf(core.style_column().w_px(20.0).h_px(20.0).bg(r.color_hex(0xff0000)), 0.0, 0.0)
    var rest = t.leaf(core.style_column().w(core.sizing_grow(1.0)).h_px(20.0).bg(r.color_hex(0x0000ff)), 0.0, 0.0)
    t.close()
    t.close()
    t.layout()
    check(t.nodes[root].rect.w == 100.0 && t.nodes[root].rect.h == 60.0, 'layout root size')
    check(t.nodes[row].rect.x == 8.0 && t.nodes[row].rect.y == 8.0 && t.nodes[row].rect.w == 84.0, 'layout row inset/fill')
    check(t.nodes[badge].rect.w == 20.0 && t.nodes[rest].rect.w == 60.0, 'layout badge + grow remainder')
    // fill frame buffer and paint node backgrounds in preorder
    var px = vec<u32>.alloc(&ac.heap, 0, 6000)
    var f = r.frame_new(&px[0], 6000, 100, 60, 100, 1.0, r.rect_new(0.0, 0.0, 100.0, 60.0), 0xff000000)
    var i = 0
    for i < t.nodes.len() {
        var n = t.nodes[i]
        if n.style.has_background {
            if n.style.radius.max() > 0.0 {
                f.rounded_corners(n.rect, n.style.radius, n.style.background)
            } else {
                f.rect(n.rect, n.style.background)
            }
        }
        i += 1
    }
    check(px[0] == 0xffffffff, 'paint root background')
    check(px[10 * 100 + 10] == 0xffff0000, 'paint badge background')
    check(px[10 * 100 + 50] == 0xff0000ff, 'paint rest grow background')
    var gap_pixel = px[10 * 100 + 29]
    check(gap_pixel == 0xffeeeeee, 'paint row background around children')
    println('integration layout+paint tests:', g_pass, 'passed,', g_fail, 'failed')
}
