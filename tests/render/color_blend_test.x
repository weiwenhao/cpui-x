import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }
fn main() {
    var s = r.rgba4_t{r: 1.0, g: 0.0, b: 0.0, a: 1.0}
    var d = r.rgba4_t{r: 0.0, g: 0.0, b: 1.0, a: 1.0}
    var c = r.composite(r.COMPOSITE_CLEAR, s, d)
    check(c.a == 0.0 && c.r == 0.0, 'Clear')
    var src = r.composite(r.COMPOSITE_SRC, s, d)
    check(src.r == 1.0 && src.b == 0.0, 'Src')
    var dest = r.composite(r.COMPOSITE_DEST, s, d)
    check(dest.r == 0.0 && dest.b == 1.0, 'Dest')
    var mul = r.composite(r.COMPOSITE_MULTIPLY, s, d)
    check(near(mul.a, 1.0) && near(mul.r, 0.0) && near(mul.b, 0.0), 'Multiply')
    var scr = r.composite(r.COMPOSITE_SCREEN, s, d)
    check(near(scr.r, 1.0) && near(scr.b, 1.0), 'Screen')
    var over = r.composite(r.COMPOSITE_SRC_OVER, s, d)
    check(near(over.r, 1.0) && near(over.a, 1.0), 'SrcOver')
    println('color_blend tests:', g_pass, 'passed,', g_fail, 'failed')
}
