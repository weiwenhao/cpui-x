import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }

fn main() {
    var g = r.cg_gradient_new(r.CG_LINEAR)
    g.from = r.cg_point_t{x: 0.0, y: 0.0}
    g.to = r.cg_point_t{x: 10.0, y: 0.0}
    g.inverse = r.cg_matrix_t{xx: 1.0, xy: 0.0, yx: 0.0, yy: 1.0, dx: 0.0, dy: 0.0}
    g.extend = r.CG_EXTEND_PAD
    var red = r.rgba4_t{r: 1.0, a: 1.0}
    var blue = r.rgba4_t{b: 1.0, a: 1.0}
    g.add_stop(0.0, red)
    g.add_stop(1.0, blue)
    var at0 = r.cg_at(g, 0.0, 5.0)
    var at1 = r.cg_at(g, 10.0, 5.0)
    var mid = r.cg_at(g, 5.0, 5.0)
    check(near(at0.r, 1.0) && near(at0.b, 0.0), 'linear start red')
    check(near(at1.b, 1.0) && near(at1.r, 0.0), 'linear end blue')
    check(near(mid.r, 0.5) && near(mid.b, 0.5), 'linear midpoint')
    g.extend = r.CG_EXTEND_REPEAT
    var rep = r.cg_at(g, 12.5, 5.0)
    check(near(rep.r, 0.75) && near(rep.b, 0.25), 'linear repeat')
    g.extend = r.CG_EXTEND_REFLECT
    var refl = r.cg_at(g, 12.5, 5.0)
    check(near(refl.r, 0.25) && near(refl.b, 0.75), 'linear reflect')
    g.extend = r.CG_EXTEND_PAD
    var outside = r.cg_at(g, 20.0, 5.0)
    check(near(outside.b, 1.0), 'linear pad outside')
    g.stops.deinit()
    println('color_gradient tests:', g_pass, 'passed,', g_fail, 'failed')
}
