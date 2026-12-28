import cpui.src.render as r

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.0001
}

fn main() {
    var a = r.rect_new(10.0, 10.0, 100.0, 40.0)
    check(a.right() == 110.0 && a.bottom() == 50.0, 'Rect right/bottom')
    check(a.contains(50.0, 20.0) && !a.contains(90.0, 60.0), 'Rect contains')
    check(!a.contains(110.0, 20.0), 'Rect right edge excluded')
    var b = r.rect_new(50.0, 50.0, 100.0, 100.0)
    var c = a.intersect(b)
    check(c.x == 50.0 && c.y == 50.0 && c.w == 60.0 && c.h == 0.0, 'Rect intersect')
    var d = r.rect_new(0.0, 0.0, 200.0, 100.0).inset(16.0, 8.0)
    check(d.x == 16.0 && d.y == 8.0 && d.w == 168.0 && d.h == 84.0, 'Rect inset')
    check(r.pixel_round(0.49) == 0 && r.pixel_round(0.5) == 1, 'pixel_round half up')
    check(r.pixel_round(-0.5) == 0 && r.pixel_round(-1.5) == -1, 'pixel_round negative')
    var ir = r.irect_new(0, 0, 5, 4)
    check(ir.width() == 5 && ir.height() == 4 && ir.pixels() == 20, 'IRect width/height/pixels')
    check(ir.is_empty() == false, 'IRect non-empty')
    check(ir.intersect(r.irect_new(2, 2, 10, 10)).x1 == 5, 'IRect intersect')
    var cr = r.corners_from(6.0, 6.0, 0.0, 0.0)
    var ct = cr.to_tuple()
    check(cr.max() == 6.0 && ct[0] == 6.0 && ct[2] == 0.0, 'Corners')
    var blue = r.color_hex(0x2563eb)
    check(blue.a == 1.0 && near(blue.r, 37.0 / 255.0), 'Color hex')
    var faint = blue.alpha(0.2)
    check(near(faint.b, blue.b) && near(faint.a, 0.2), 'Color alpha')
    var grey = r.color_hex(0x000000).mix(r.color_hex(0xffffff), 0.5)
    check(near(grey.r, 0.5) && near(grey.a, 1.0), 'Color mix')
    check(grey.argb() == 0xff808080, 'Color argb packing')
    // CPUI geometry doc-test: to_pixels rounds each edge so adjacent rects do not gap
    var p = r.rect_new(1.25, 2.5, 10.0, 5.0).to_pixels(2.0)
    check(p.x0 == 3 && p.x1 == 23 && p.y0 == 5 && p.y1 == 15, 'Rect to_pixels')
    println('render tests:', g_pass, 'passed,', g_fail, 'failed')
}
