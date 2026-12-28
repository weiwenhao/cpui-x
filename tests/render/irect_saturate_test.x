import cpui.src.render as r

// Regression: IRect::new uses saturating_add; a negative y with a normal
// glyph height must not wrap to INT_MAX (the Windows tree-scene glyph crash).
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var a = r.irect_new(40, -6, 28, 28)
    check(a.x0 == 40 && a.y0 == -6 && a.x1 == 68 && a.y1 == 22, 'negative y adds height without overflow')
    check(a.width() == 28 && a.height() == 28, 'negative-y rect has full width/height')
    var b = r.irect_new(0, 2147483640, 0, 20)
    check(b.y1 == 2147483647, 'positive overflow saturates to i32 max')
    var c = r.irect_new(0, -2147483640, 0, -20)
    check(c.y1 == -2147483648, 'negative overflow saturates to i32 min')
    var d = r.irect_new(2147483647, 0, -5, 0)
    check(d.x1 == 2147483642, 'negative width adds exactly without false min clamp')
    var e = r.irect_new(-2147483640, 0, -20, 0)
    check(e.x1 == -2147483648, 'negative x overflow saturates to i32 min')
    println('irect_saturate tests:', g_pass, 'passed,', g_fail, 'failed')
}
