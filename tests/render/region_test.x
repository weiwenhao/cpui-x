import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var reg = r.region_empty()
    check(reg.count == 0 && reg.area() == 0, 'empty region')
    reg.add(r.irect_new(0, 0, 10, 10))
    check(reg.count == 1 && reg.area() == 100, 'add rect')
    // Overlap merges so pixels are not double-counted
    reg.add(r.irect_new(5, 5, 10, 10))
    check(reg.count == 1 && reg.area() == 225, 'overlap merges to bounding union')
    // Disjoint remain separate
    reg.add(r.irect_new(100, 100, 10, 10))
    check(reg.count == 2 && reg.area() == 325, 'disjoint stays separate')
    // Fourth disjoint rect forces merge with least area growth
    reg.add(r.irect_new(50, 50, 1, 1))
    reg.add(r.irect_new(200, 200, 5, 5))
    check(reg.count <= 3, 'max count 3')
    check(reg.area() >= 300, 'area covers all union')
    var other = r.region_empty()
    other.add(r.irect_new(0, 0, 4, 4))
    reg.merge(other)
    check(reg.area() >= 316, 'merge adds region')
    // Empty ignores
    reg.add(r.irect_new(0, 0, 0, 5))
    check(reg.count <= 3, 'empty ignored')
    // Rects sharing a whole edge merge into one (Region::add joins)
    var strip = r.region_empty()
    strip.add(r.irect_new(0, 0, 10, 4))
    strip.add(r.irect_new(0, 4, 10, 4))
    strip.add(r.irect_new(0, 8, 10, 4))
    var whole = strip.rect_at(0)
    check(strip.count == 1 && whole.x0 == 0 && whole.y0 == 0 && whole.x1 == 10 && whole.y1 == 12, 'whole-edge rects merge')
    var side = r.region_empty()
    side.add(r.irect_new(0, 0, 10, 10))
    side.add(r.irect_new(10, 0, 5, 10))
    check(side.count == 1 && side.area() == 150, 'side-by-side rects merge')
    // Sharing only part of an edge stays apart
    var part = r.region_empty()
    part.add(r.irect_new(0, 0, 10, 10))
    part.add(r.irect_new(0, 10, 4, 10))
    check(part.count == 2, 'partial edge stays apart')
    println('region tests:', g_pass, 'passed,', g_fail, 'failed')
}
