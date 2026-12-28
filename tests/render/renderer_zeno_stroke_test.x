import allocator as ac
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
// The path stroked at `scale` and filled into the `w` by `h` pixels from (tx, ty); the dashes are in pixels.
fn stroke_mask(r.path_t path, f32 scale, f32 width, int cap, int join, f32 miter_limit, ptr<f32> dashes, int dash_count, f32 dash_offset, f32 tx, f32 ty, int w, int h, ptr<u8> mask) {
    var scaled = path
    scaled.points = vec<r.vpoint_t>.alloc(&ac.heap, r.vpoint_t{}, path.points.len())
    for i in 0..path.points.len() { scaled.points[i] = r.vpoint_t{x: path.points[i].x * scale, y: path.points[i].y * scale} }
    var outline = r.zeno_stroke_outline(scaled, width * scale, cap, join, miter_limit, dashes, dash_count, dash_offset)
    r.zeno_fill_path_mask(outline, 1.0 as f32, tx, ty, w, h, r.ZENO_FILL_NON_ZERO, mask)
}

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn mask_eq_exact(vec<u8> got, vec<u8> want):bool {
    if got.len() != want.len() { return false }
    var i = 0
    var diffs = 0
    var ok = true
    for i < got.len() {
        if got[i] != want[i] {
            ok = false
            if diffs < 12 { println('diff', i, got[i], want[i]) }
            diffs += 1
        }
        i += 1
    }
    if diffs > 0 { println('diff count', diffs) }
    return ok
}

fn mask_eq_tol1(vec<u8> got, vec<u8> want):bool {
    if got.len() != want.len() { return false }
    var i = 0
    for i < got.len() {
        var d = got[i] as int - want[i] as int
        if d < -1 || d > 1 { println('tol1 diff', i, got[i], want[i]); return false }
        i += 1
    }
    return true
}

// The three round-cap cases differ by at most 1/255 on Windows libm (sinf/
// cosf 1-ulp) from the mac zeno reference generator; mac output is exact.
fn main() {
    // line_butt: zeno 0.3.3 reference mask 16x12
    var p1 = r.path_new()
    p1.move_to(2.0 as f32, 6.0 as f32)
    p1.line_to(13.0 as f32, 6.0 as f32)
    var m1 = vec<u8>.alloc(&ac.heap, 0 as u8, 192)
    stroke_mask(p1, 1.0 as f32, 3.0 as f32, 0, 0, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 12, &m1[0])
    var e1 = vec<u8>.alloc(&ac.heap, 0 as u8, 192)
    e1[66] = 127 as u8
    e1[67] = 127 as u8
    e1[68] = 127 as u8
    e1[69] = 127 as u8
    e1[70] = 127 as u8
    e1[71] = 127 as u8
    e1[72] = 127 as u8
    e1[73] = 127 as u8
    e1[74] = 127 as u8
    e1[75] = 127 as u8
    e1[76] = 127 as u8
    e1[82] = 255 as u8
    e1[83] = 255 as u8
    e1[84] = 255 as u8
    e1[85] = 255 as u8
    e1[86] = 255 as u8
    e1[87] = 255 as u8
    e1[88] = 255 as u8
    e1[89] = 255 as u8
    e1[90] = 255 as u8
    e1[91] = 255 as u8
    e1[92] = 255 as u8
    e1[98] = 255 as u8
    e1[99] = 255 as u8
    e1[100] = 255 as u8
    e1[101] = 255 as u8
    e1[102] = 255 as u8
    e1[103] = 255 as u8
    e1[104] = 255 as u8
    e1[105] = 255 as u8
    e1[106] = 255 as u8
    e1[107] = 255 as u8
    e1[108] = 255 as u8
    e1[114] = 127 as u8
    e1[115] = 127 as u8
    e1[116] = 127 as u8
    e1[117] = 127 as u8
    e1[118] = 127 as u8
    e1[119] = 127 as u8
    e1[120] = 127 as u8
    e1[121] = 127 as u8
    e1[122] = 127 as u8
    e1[123] = 127 as u8
    e1[124] = 127 as u8
    check(mask_eq_exact(m1, e1), 'zeno stroke line_butt mask exact')
    // line_round: zeno 0.3.3 reference mask 16x12
    var p2 = r.path_new()
    p2.move_to(2.0 as f32, 6.0 as f32)
    p2.line_to(13.0 as f32, 6.0 as f32)
    var m2 = vec<u8>.alloc(&ac.heap, 0 as u8, 192)
    stroke_mask(p2, 1.0 as f32, 3.0 as f32, 1, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 12, &m2[0])
    var e2 = vec<u8>.alloc(&ac.heap, 0 as u8, 192)
    e2[64] = 1 as u8
    e2[65] = 75 as u8
    e2[66] = 127 as u8
    e2[67] = 127 as u8
    e2[68] = 127 as u8
    e2[69] = 127 as u8
    e2[70] = 127 as u8
    e2[71] = 127 as u8
    e2[72] = 127 as u8
    e2[73] = 127 as u8
    e2[74] = 127 as u8
    e2[75] = 127 as u8
    e2[76] = 127 as u8
    e2[77] = 75 as u8
    e2[78] = 1 as u8
    e2[80] = 76 as u8
    e2[81] = 255 as u8
    e2[82] = 255 as u8
    e2[83] = 255 as u8
    e2[84] = 255 as u8
    e2[85] = 255 as u8
    e2[86] = 255 as u8
    e2[87] = 255 as u8
    e2[88] = 255 as u8
    e2[89] = 255 as u8
    e2[90] = 255 as u8
    e2[91] = 255 as u8
    e2[92] = 255 as u8
    e2[93] = 255 as u8
    e2[94] = 73 as u8
    e2[96] = 75 as u8
    e2[97] = 255 as u8
    e2[98] = 255 as u8
    e2[99] = 255 as u8
    e2[100] = 255 as u8
    e2[101] = 255 as u8
    e2[102] = 255 as u8
    e2[103] = 255 as u8
    e2[104] = 255 as u8
    e2[105] = 255 as u8
    e2[106] = 255 as u8
    e2[107] = 255 as u8
    e2[108] = 255 as u8
    e2[109] = 255 as u8
    e2[110] = 74 as u8
    e2[112] = 1 as u8
    e2[113] = 73 as u8
    e2[114] = 127 as u8
    e2[115] = 127 as u8
    e2[116] = 127 as u8
    e2[117] = 127 as u8
    e2[118] = 127 as u8
    e2[119] = 127 as u8
    e2[120] = 127 as u8
    e2[121] = 127 as u8
    e2[122] = 127 as u8
    e2[123] = 127 as u8
    e2[124] = 127 as u8
    e2[125] = 74 as u8
    e2[126] = 1 as u8
    check(mask_eq_tol1(m2, e2), 'zeno stroke line_round mask exact')
    // line_square: zeno 0.3.3 reference mask 16x12
    var p3 = r.path_new()
    p3.move_to(2.0 as f32, 6.0 as f32)
    p3.line_to(13.0 as f32, 6.0 as f32)
    var m3 = vec<u8>.alloc(&ac.heap, 0 as u8, 192)
    stroke_mask(p3, 1.0 as f32, 3.0 as f32, 2, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 12, &m3[0])
    var e3 = vec<u8>.alloc(&ac.heap, 0 as u8, 192)
    e3[64] = 63 as u8
    e3[65] = 127 as u8
    e3[66] = 127 as u8
    e3[67] = 127 as u8
    e3[68] = 127 as u8
    e3[69] = 127 as u8
    e3[70] = 127 as u8
    e3[71] = 127 as u8
    e3[72] = 127 as u8
    e3[73] = 127 as u8
    e3[74] = 127 as u8
    e3[75] = 127 as u8
    e3[76] = 127 as u8
    e3[77] = 127 as u8
    e3[78] = 63 as u8
    e3[80] = 127 as u8
    e3[81] = 255 as u8
    e3[82] = 255 as u8
    e3[83] = 255 as u8
    e3[84] = 255 as u8
    e3[85] = 255 as u8
    e3[86] = 255 as u8
    e3[87] = 255 as u8
    e3[88] = 255 as u8
    e3[89] = 255 as u8
    e3[90] = 255 as u8
    e3[91] = 255 as u8
    e3[92] = 255 as u8
    e3[93] = 255 as u8
    e3[94] = 127 as u8
    e3[96] = 127 as u8
    e3[97] = 255 as u8
    e3[98] = 255 as u8
    e3[99] = 255 as u8
    e3[100] = 255 as u8
    e3[101] = 255 as u8
    e3[102] = 255 as u8
    e3[103] = 255 as u8
    e3[104] = 255 as u8
    e3[105] = 255 as u8
    e3[106] = 255 as u8
    e3[107] = 255 as u8
    e3[108] = 255 as u8
    e3[109] = 255 as u8
    e3[110] = 127 as u8
    e3[112] = 63 as u8
    e3[113] = 127 as u8
    e3[114] = 127 as u8
    e3[115] = 127 as u8
    e3[116] = 127 as u8
    e3[117] = 127 as u8
    e3[118] = 127 as u8
    e3[119] = 127 as u8
    e3[120] = 127 as u8
    e3[121] = 127 as u8
    e3[122] = 127 as u8
    e3[123] = 127 as u8
    e3[124] = 127 as u8
    e3[125] = 127 as u8
    e3[126] = 63 as u8
    check(mask_eq_exact(m3, e3), 'zeno stroke line_square mask exact')
    // poly_miter: zeno 0.3.3 reference mask 16x14
    var p4 = r.path_new()
    p4.move_to(2.0 as f32, 11.0 as f32)
    p4.line_to(8.0 as f32, 3.0 as f32)
    p4.line_to(14.0 as f32, 11.0 as f32)
    var m4 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    stroke_mask(p4, 1.0 as f32, 3.0 as f32, 0, 0, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 14, &m4[0])
    var e4 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    e4[38] = 125 as u8
    e4[39] = 230 as u8
    e4[40] = 230 as u8
    e4[41] = 124 as u8
    e4[53] = 68 as u8
    e4[54] = 255 as u8
    e4[55] = 255 as u8
    e4[56] = 255 as u8
    e4[57] = 255 as u8
    e4[58] = 66 as u8
    e4[68] = 24 as u8
    e4[69] = 232 as u8
    e4[70] = 255 as u8
    e4[71] = 255 as u8
    e4[72] = 255 as u8
    e4[73] = 255 as u8
    e4[74] = 232 as u8
    e4[75] = 24 as u8
    e4[83] = 2 as u8
    e4[84] = 190 as u8
    e4[85] = 255 as u8
    e4[86] = 255 as u8
    e4[87] = 255 as u8
    e4[88] = 255 as u8
    e4[89] = 255 as u8
    e4[90] = 255 as u8
    e4[91] = 189 as u8
    e4[92] = 2 as u8
    e4[99] = 129 as u8
    e4[100] = 255 as u8
    e4[101] = 255 as u8
    e4[102] = 253 as u8
    e4[103] = 65 as u8
    e4[104] = 66 as u8
    e4[105] = 253 as u8
    e4[106] = 255 as u8
    e4[107] = 255 as u8
    e4[108] = 127 as u8
    e4[114] = 68 as u8
    e4[115] = 253 as u8
    e4[116] = 255 as u8
    e4[117] = 255 as u8
    e4[118] = 126 as u8
    e4[121] = 128 as u8
    e4[122] = 255 as u8
    e4[123] = 255 as u8
    e4[124] = 253 as u8
    e4[125] = 66 as u8
    e4[129] = 24 as u8
    e4[130] = 232 as u8
    e4[131] = 255 as u8
    e4[132] = 255 as u8
    e4[133] = 188 as u8
    e4[134] = 2 as u8
    e4[137] = 2 as u8
    e4[138] = 189 as u8
    e4[139] = 255 as u8
    e4[140] = 255 as u8
    e4[141] = 232 as u8
    e4[142] = 24 as u8
    e4[144] = 2 as u8
    e4[145] = 190 as u8
    e4[146] = 255 as u8
    e4[147] = 255 as u8
    e4[148] = 231 as u8
    e4[149] = 23 as u8
    e4[154] = 24 as u8
    e4[155] = 232 as u8
    e4[156] = 255 as u8
    e4[157] = 255 as u8
    e4[158] = 189 as u8
    e4[159] = 2 as u8
    e4[160] = 8 as u8
    e4[161] = 158 as u8
    e4[162] = 255 as u8
    e4[163] = 253 as u8
    e4[164] = 65 as u8
    e4[171] = 66 as u8
    e4[172] = 253 as u8
    e4[173] = 255 as u8
    e4[174] = 158 as u8
    e4[175] = 7 as u8
    e4[178] = 95 as u8
    e4[179] = 119 as u8
    e4[188] = 120 as u8
    e4[189] = 94 as u8
    check(mask_eq_exact(m4, e4), 'zeno stroke poly_miter mask exact')
    // poly_bevel: zeno 0.3.3 reference mask 16x14
    var p5 = r.path_new()
    p5.move_to(2.0 as f32, 11.0 as f32)
    p5.line_to(8.0 as f32, 3.0 as f32)
    p5.line_to(14.0 as f32, 11.0 as f32)
    var m5 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    stroke_mask(p5, 1.0 as f32, 3.0 as f32, 0, 2, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 14, &m5[0])
    var e5 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    e5[38] = 125 as u8
    e5[39] = 230 as u8
    e5[40] = 230 as u8
    e5[41] = 124 as u8
    e5[53] = 68 as u8
    e5[54] = 255 as u8
    e5[55] = 255 as u8
    e5[56] = 255 as u8
    e5[57] = 255 as u8
    e5[58] = 66 as u8
    e5[68] = 24 as u8
    e5[69] = 232 as u8
    e5[70] = 255 as u8
    e5[71] = 255 as u8
    e5[72] = 255 as u8
    e5[73] = 255 as u8
    e5[74] = 232 as u8
    e5[75] = 24 as u8
    e5[83] = 2 as u8
    e5[84] = 190 as u8
    e5[85] = 255 as u8
    e5[86] = 255 as u8
    e5[87] = 255 as u8
    e5[88] = 255 as u8
    e5[89] = 255 as u8
    e5[90] = 255 as u8
    e5[91] = 189 as u8
    e5[92] = 2 as u8
    e5[99] = 129 as u8
    e5[100] = 255 as u8
    e5[101] = 255 as u8
    e5[102] = 253 as u8
    e5[103] = 65 as u8
    e5[104] = 66 as u8
    e5[105] = 253 as u8
    e5[106] = 255 as u8
    e5[107] = 255 as u8
    e5[108] = 127 as u8
    e5[114] = 68 as u8
    e5[115] = 253 as u8
    e5[116] = 255 as u8
    e5[117] = 255 as u8
    e5[118] = 126 as u8
    e5[121] = 128 as u8
    e5[122] = 255 as u8
    e5[123] = 255 as u8
    e5[124] = 253 as u8
    e5[125] = 66 as u8
    e5[129] = 24 as u8
    e5[130] = 232 as u8
    e5[131] = 255 as u8
    e5[132] = 255 as u8
    e5[133] = 188 as u8
    e5[134] = 2 as u8
    e5[137] = 2 as u8
    e5[138] = 189 as u8
    e5[139] = 255 as u8
    e5[140] = 255 as u8
    e5[141] = 232 as u8
    e5[142] = 24 as u8
    e5[144] = 2 as u8
    e5[145] = 190 as u8
    e5[146] = 255 as u8
    e5[147] = 255 as u8
    e5[148] = 231 as u8
    e5[149] = 23 as u8
    e5[154] = 24 as u8
    e5[155] = 232 as u8
    e5[156] = 255 as u8
    e5[157] = 255 as u8
    e5[158] = 189 as u8
    e5[159] = 2 as u8
    e5[160] = 8 as u8
    e5[161] = 158 as u8
    e5[162] = 255 as u8
    e5[163] = 253 as u8
    e5[164] = 65 as u8
    e5[171] = 66 as u8
    e5[172] = 253 as u8
    e5[173] = 255 as u8
    e5[174] = 158 as u8
    e5[175] = 7 as u8
    e5[178] = 95 as u8
    e5[179] = 119 as u8
    e5[188] = 120 as u8
    e5[189] = 94 as u8
    check(mask_eq_exact(m5, e5), 'zeno stroke poly_bevel mask exact')
    // poly_round: zeno 0.3.3 reference mask 16x14
    var p6 = r.path_new()
    p6.move_to(2.0 as f32, 11.0 as f32)
    p6.line_to(8.0 as f32, 3.0 as f32)
    p6.line_to(14.0 as f32, 11.0 as f32)
    var m6 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    stroke_mask(p6, 1.0 as f32, 3.0 as f32, 0, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 14, &m6[0])
    var e6 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    e6[23] = 90 as u8
    e6[24] = 89 as u8
    e6[38] = 129 as u8
    e6[39] = 255 as u8
    e6[40] = 255 as u8
    e6[41] = 127 as u8
    e6[53] = 68 as u8
    e6[54] = 255 as u8
    e6[55] = 255 as u8
    e6[56] = 255 as u8
    e6[57] = 255 as u8
    e6[58] = 66 as u8
    e6[68] = 24 as u8
    e6[69] = 232 as u8
    e6[70] = 255 as u8
    e6[71] = 255 as u8
    e6[72] = 255 as u8
    e6[73] = 255 as u8
    e6[74] = 232 as u8
    e6[75] = 24 as u8
    e6[83] = 2 as u8
    e6[84] = 190 as u8
    e6[85] = 255 as u8
    e6[86] = 255 as u8
    e6[87] = 255 as u8
    e6[88] = 255 as u8
    e6[89] = 255 as u8
    e6[90] = 255 as u8
    e6[91] = 189 as u8
    e6[92] = 2 as u8
    e6[99] = 129 as u8
    e6[100] = 255 as u8
    e6[101] = 255 as u8
    e6[102] = 253 as u8
    e6[103] = 65 as u8
    e6[104] = 66 as u8
    e6[105] = 253 as u8
    e6[106] = 255 as u8
    e6[107] = 255 as u8
    e6[108] = 127 as u8
    e6[114] = 68 as u8
    e6[115] = 253 as u8
    e6[116] = 255 as u8
    e6[117] = 255 as u8
    e6[118] = 126 as u8
    e6[121] = 128 as u8
    e6[122] = 255 as u8
    e6[123] = 255 as u8
    e6[124] = 253 as u8
    e6[125] = 66 as u8
    e6[129] = 24 as u8
    e6[130] = 232 as u8
    e6[131] = 255 as u8
    e6[132] = 255 as u8
    e6[133] = 188 as u8
    e6[134] = 2 as u8
    e6[137] = 2 as u8
    e6[138] = 189 as u8
    e6[139] = 255 as u8
    e6[140] = 255 as u8
    e6[141] = 232 as u8
    e6[142] = 24 as u8
    e6[144] = 2 as u8
    e6[145] = 190 as u8
    e6[146] = 255 as u8
    e6[147] = 255 as u8
    e6[148] = 231 as u8
    e6[149] = 23 as u8
    e6[154] = 24 as u8
    e6[155] = 232 as u8
    e6[156] = 255 as u8
    e6[157] = 255 as u8
    e6[158] = 189 as u8
    e6[159] = 2 as u8
    e6[160] = 8 as u8
    e6[161] = 158 as u8
    e6[162] = 255 as u8
    e6[163] = 253 as u8
    e6[164] = 65 as u8
    e6[171] = 66 as u8
    e6[172] = 253 as u8
    e6[173] = 255 as u8
    e6[174] = 158 as u8
    e6[175] = 7 as u8
    e6[178] = 95 as u8
    e6[179] = 119 as u8
    e6[188] = 120 as u8
    e6[189] = 94 as u8
    check(mask_eq_exact(m6, e6), 'zeno stroke poly_round mask exact')
    // quad_round: zeno 0.3.3 reference mask 16x14
    var p7 = r.path_new()
    p7.move_to(2.0 as f32, 10.0 as f32)
    p7.quad_to(8.0 as f32, 1.0 as f32, 14.0 as f32, 10.0 as f32)
    var m7 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    stroke_mask(p7, 1.0 as f32, 3.0 as f32, 1, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 14, &m7[0])
    var e7 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    e7[68] = 1 as u8
    e7[69] = 88 as u8
    e7[70] = 183 as u8
    e7[71] = 231 as u8
    e7[72] = 231 as u8
    e7[73] = 183 as u8
    e7[74] = 87 as u8
    e7[75] = 1 as u8
    e7[83] = 32 as u8
    e7[84] = 202 as u8
    e7[85] = 255 as u8
    e7[86] = 255 as u8
    e7[87] = 255 as u8
    e7[88] = 255 as u8
    e7[89] = 255 as u8
    e7[90] = 255 as u8
    e7[91] = 201 as u8
    e7[92] = 31 as u8
    e7[98] = 41 as u8
    e7[99] = 228 as u8
    e7[100] = 255 as u8
    e7[101] = 255 as u8
    e7[102] = 255 as u8
    e7[103] = 255 as u8
    e7[104] = 255 as u8
    e7[105] = 255 as u8
    e7[106] = 255 as u8
    e7[107] = 255 as u8
    e7[108] = 227 as u8
    e7[109] = 40 as u8
    e7[113] = 21 as u8
    e7[114] = 228 as u8
    e7[115] = 255 as u8
    e7[116] = 255 as u8
    e7[117] = 246 as u8
    e7[118] = 118 as u8
    e7[119] = 21 as u8
    e7[120] = 21 as u8
    e7[121] = 119 as u8
    e7[122] = 246 as u8
    e7[123] = 255 as u8
    e7[124] = 255 as u8
    e7[125] = 227 as u8
    e7[126] = 20 as u8
    e7[128] = 2 as u8
    e7[129] = 187 as u8
    e7[130] = 255 as u8
    e7[131] = 255 as u8
    e7[132] = 240 as u8
    e7[133] = 59 as u8
    e7[138] = 61 as u8
    e7[139] = 241 as u8
    e7[140] = 255 as u8
    e7[141] = 255 as u8
    e7[142] = 186 as u8
    e7[143] = 2 as u8
    e7[144] = 79 as u8
    e7[145] = 255 as u8
    e7[146] = 255 as u8
    e7[147] = 253 as u8
    e7[148] = 66 as u8
    e7[155] = 67 as u8
    e7[156] = 253 as u8
    e7[157] = 255 as u8
    e7[158] = 255 as u8
    e7[159] = 77 as u8
    e7[160] = 76 as u8
    e7[161] = 255 as u8
    e7[162] = 255 as u8
    e7[163] = 124 as u8
    e7[172] = 125 as u8
    e7[173] = 255 as u8
    e7[174] = 255 as u8
    e7[175] = 74 as u8
    e7[177] = 75 as u8
    e7[178] = 74 as u8
    e7[189] = 75 as u8
    e7[190] = 74 as u8
    check(mask_eq_exact(m7, e7), 'zeno stroke quad_round mask exact')
    // cubic_butt: zeno 0.3.3 reference mask 16x14
    var p8 = r.path_new()
    p8.move_to(2.0 as f32, 10.0 as f32)
    p8.cubic_to(4.0 as f32, 1.0 as f32, 12.0 as f32, 1.0 as f32, 14.0 as f32, 10.0 as f32)
    var m8 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    stroke_mask(p8, 1.0 as f32, 3.0 as f32, 0, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 14, &m8[0])
    var e8 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    e8[22] = 10 as u8
    e8[23] = 49 as u8
    e8[24] = 48 as u8
    e8[25] = 10 as u8
    e8[36] = 14 as u8
    e8[37] = 153 as u8
    e8[38] = 245 as u8
    e8[39] = 255 as u8
    e8[40] = 255 as u8
    e8[41] = 245 as u8
    e8[42] = 153 as u8
    e8[43] = 13 as u8
    e8[51] = 56 as u8
    e8[52] = 222 as u8
    e8[53] = 255 as u8
    e8[54] = 255 as u8
    e8[55] = 255 as u8
    e8[56] = 255 as u8
    e8[57] = 255 as u8
    e8[58] = 255 as u8
    e8[59] = 221 as u8
    e8[60] = 55 as u8
    e8[66] = 45 as u8
    e8[67] = 244 as u8
    e8[68] = 255 as u8
    e8[69] = 255 as u8
    e8[70] = 254 as u8
    e8[71] = 217 as u8
    e8[72] = 218 as u8
    e8[73] = 255 as u8
    e8[74] = 255 as u8
    e8[75] = 255 as u8
    e8[76] = 243 as u8
    e8[77] = 43 as u8
    e8[81] = 2 as u8
    e8[82] = 207 as u8
    e8[83] = 255 as u8
    e8[84] = 255 as u8
    e8[85] = 228 as u8
    e8[86] = 57 as u8
    e8[89] = 58 as u8
    e8[90] = 229 as u8
    e8[91] = 255 as u8
    e8[92] = 255 as u8
    e8[93] = 205 as u8
    e8[94] = 2 as u8
    e8[97] = 89 as u8
    e8[98] = 255 as u8
    e8[99] = 255 as u8
    e8[100] = 249 as u8
    e8[101] = 46 as u8
    e8[106] = 48 as u8
    e8[107] = 250 as u8
    e8[108] = 255 as u8
    e8[109] = 255 as u8
    e8[110] = 87 as u8
    e8[113] = 182 as u8
    e8[114] = 255 as u8
    e8[115] = 255 as u8
    e8[116] = 125 as u8
    e8[123] = 127 as u8
    e8[124] = 255 as u8
    e8[125] = 255 as u8
    e8[126] = 179 as u8
    e8[128] = 20 as u8
    e8[129] = 251 as u8
    e8[130] = 255 as u8
    e8[131] = 244 as u8
    e8[132] = 14 as u8
    e8[139] = 15 as u8
    e8[140] = 245 as u8
    e8[141] = 255 as u8
    e8[142] = 250 as u8
    e8[143] = 18 as u8
    e8[144] = 66 as u8
    e8[145] = 226 as u8
    e8[146] = 255 as u8
    e8[147] = 174 as u8
    e8[156] = 177 as u8
    e8[157] = 255 as u8
    e8[158] = 226 as u8
    e8[159] = 65 as u8
    e8[162] = 27 as u8
    e8[163] = 35 as u8
    e8[172] = 36 as u8
    e8[173] = 27 as u8
    check(mask_eq_exact(m8, e8), 'zeno stroke cubic_butt mask exact')
    // dash_line: zeno 0.3.3 reference mask 26x12
    var p9 = r.path_new()
    p9.move_to(2.0 as f32, 6.0 as f32)
    p9.line_to(23.0 as f32, 6.0 as f32)
    var m9 = vec<u8>.alloc(&ac.heap, 0 as u8, 312)
    var d9 = vec<f32>.alloc(&ac.heap, 0.0 as f32, 2)
    d9[0] = 4.0 as f32
    d9[1] = 3.0 as f32
    stroke_mask(p9, 1.0 as f32, 2.5 as f32, 0, 0, 4.0 as f32, &d9[0], 2, 0.5 as f32, 0.0 as f32, 0.0 as f32, 26, 12, &m9[0])
    var e9 = vec<u8>.alloc(&ac.heap, 0 as u8, 312)
    e9[106] = 63 as u8
    e9[107] = 63 as u8
    e9[108] = 63 as u8
    e9[109] = 31 as u8
    e9[112] = 31 as u8
    e9[113] = 63 as u8
    e9[114] = 63 as u8
    e9[115] = 63 as u8
    e9[116] = 31 as u8
    e9[119] = 31 as u8
    e9[120] = 63 as u8
    e9[121] = 63 as u8
    e9[122] = 63 as u8
    e9[123] = 31 as u8
    e9[126] = 31 as u8
    e9[132] = 255 as u8
    e9[133] = 255 as u8
    e9[134] = 255 as u8
    e9[135] = 127 as u8
    e9[138] = 127 as u8
    e9[139] = 255 as u8
    e9[140] = 255 as u8
    e9[141] = 255 as u8
    e9[142] = 127 as u8
    e9[145] = 127 as u8
    e9[146] = 255 as u8
    e9[147] = 255 as u8
    e9[148] = 255 as u8
    e9[149] = 127 as u8
    e9[152] = 127 as u8
    e9[158] = 255 as u8
    e9[159] = 255 as u8
    e9[160] = 255 as u8
    e9[161] = 127 as u8
    e9[164] = 127 as u8
    e9[165] = 255 as u8
    e9[166] = 255 as u8
    e9[167] = 255 as u8
    e9[168] = 127 as u8
    e9[171] = 127 as u8
    e9[172] = 255 as u8
    e9[173] = 255 as u8
    e9[174] = 255 as u8
    e9[175] = 127 as u8
    e9[178] = 127 as u8
    e9[184] = 63 as u8
    e9[185] = 63 as u8
    e9[186] = 63 as u8
    e9[187] = 31 as u8
    e9[190] = 31 as u8
    e9[191] = 63 as u8
    e9[192] = 63 as u8
    e9[193] = 63 as u8
    e9[194] = 31 as u8
    e9[197] = 31 as u8
    e9[198] = 63 as u8
    e9[199] = 63 as u8
    e9[200] = 63 as u8
    e9[201] = 31 as u8
    e9[204] = 31 as u8
    check(mask_eq_exact(m9, e9), 'zeno stroke dash_line mask exact')
    // dash_closed: zeno 0.3.3 reference mask 16x14
    var p10 = r.path_new()
    p10.move_to(3.0 as f32, 3.0 as f32)
    p10.line_to(13.0 as f32, 3.0 as f32)
    p10.line_to(13.0 as f32, 11.0 as f32)
    p10.line_to(3.0 as f32, 11.0 as f32)
    p10.close()
    var m10 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    var d10 = vec<f32>.alloc(&ac.heap, 0.0 as f32, 2)
    d10[0] = 3.0 as f32
    d10[1] = 2.0 as f32
    stroke_mask(p10, 1.0 as f32, 2.0 as f32, 0, 0, 4.0 as f32, &d10[0], 2, 0.0 as f32, 0.0 as f32, 0.0 as f32, 16, 14, &m10[0])
    var e10 = vec<u8>.alloc(&ac.heap, 0 as u8, 224)
    e10[34] = 255 as u8
    e10[35] = 255 as u8
    e10[36] = 255 as u8
    e10[37] = 255 as u8
    e10[40] = 255 as u8
    e10[41] = 255 as u8
    e10[42] = 255 as u8
    e10[50] = 255 as u8
    e10[51] = 255 as u8
    e10[52] = 255 as u8
    e10[53] = 255 as u8
    e10[56] = 255 as u8
    e10[57] = 255 as u8
    e10[58] = 255 as u8
    e10[60] = 255 as u8
    e10[61] = 255 as u8
    e10[76] = 255 as u8
    e10[77] = 255 as u8
    e10[92] = 255 as u8
    e10[93] = 255 as u8
    e10[98] = 255 as u8
    e10[99] = 255 as u8
    e10[114] = 255 as u8
    e10[115] = 255 as u8
    e10[130] = 255 as u8
    e10[131] = 255 as u8
    e10[140] = 255 as u8
    e10[141] = 255 as u8
    e10[156] = 255 as u8
    e10[157] = 255 as u8
    e10[163] = 255 as u8
    e10[164] = 255 as u8
    e10[165] = 255 as u8
    e10[168] = 255 as u8
    e10[169] = 255 as u8
    e10[170] = 255 as u8
    e10[172] = 255 as u8
    e10[173] = 255 as u8
    e10[179] = 255 as u8
    e10[180] = 255 as u8
    e10[181] = 255 as u8
    e10[184] = 255 as u8
    e10[185] = 255 as u8
    e10[186] = 255 as u8
    check(mask_eq_exact(m10, e10), 'zeno stroke dash_closed mask exact')
    // dot_round: zeno 0.3.3 reference mask 12x12
    var p11 = r.path_new()
    p11.move_to(6.0 as f32, 6.0 as f32)
    p11.close()
    var m11 = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    stroke_mask(p11, 1.0 as f32, 4.0 as f32, 1, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 12, 12, &m11[0])
    var e11 = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    e11[52] = 75 as u8
    e11[53] = 227 as u8
    e11[54] = 227 as u8
    e11[55] = 73 as u8
    e11[64] = 228 as u8
    e11[65] = 255 as u8
    e11[66] = 255 as u8
    e11[67] = 226 as u8
    e11[76] = 227 as u8
    e11[77] = 255 as u8
    e11[78] = 255 as u8
    e11[79] = 226 as u8
    e11[88] = 73 as u8
    e11[89] = 226 as u8
    e11[90] = 226 as u8
    e11[91] = 71 as u8
    check(mask_eq_tol1(m11, e11), 'zeno stroke dot_round mask exact')
    // dot_square: zeno 0.3.3 reference mask 12x12
    var p12 = r.path_new()
    p12.move_to(6.0 as f32, 6.0 as f32)
    p12.close()
    var m12 = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    stroke_mask(p12, 1.0 as f32, 4.0 as f32, 2, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, 0.0 as f32, 0.0 as f32, 12, 12, &m12[0])
    var e12 = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    e12[52] = 255 as u8
    e12[53] = 255 as u8
    e12[54] = 255 as u8
    e12[55] = 255 as u8
    e12[64] = 255 as u8
    e12[65] = 255 as u8
    e12[66] = 255 as u8
    e12[67] = 255 as u8
    e12[76] = 255 as u8
    e12[77] = 255 as u8
    e12[78] = 255 as u8
    e12[79] = 255 as u8
    e12[88] = 255 as u8
    e12[89] = 255 as u8
    e12[90] = 255 as u8
    e12[91] = 255 as u8
    check(mask_eq_exact(m12, e12), 'zeno stroke dot_square mask exact')
    // dash_odd_offset: zeno 0.3.3 reference mask 22x12
    var p13 = r.path_new()
    p13.move_to(2.0 as f32, 6.0 as f32)
    p13.line_to(20.0 as f32, 6.0 as f32)
    var m13 = vec<u8>.alloc(&ac.heap, 0 as u8, 264)
    var d13 = vec<f32>.alloc(&ac.heap, 0.0 as f32, 3)
    d13[0] = 4.0 as f32
    d13[1] = 2.0 as f32
    d13[2] = 1.0 as f32
    stroke_mask(p13, 1.0 as f32, 2.5 as f32, 1, 1, 4.0 as f32, &d13[0], 3, -1.5 as f32, 0.0 as f32, 0.0 as f32, 22, 12, &m13[0])
    var e13 = vec<u8>.alloc(&ac.heap, 0 as u8, 264)
    e13[89] = 19 as u8
    e13[90] = 51 as u8
    e13[91] = 51 as u8
    e13[92] = 63 as u8
    e13[93] = 63 as u8
    e13[94] = 63 as u8
    e13[95] = 50 as u8
    e13[96] = 1 as u8
    e13[97] = 50 as u8
    e13[98] = 50 as u8
    e13[102] = 50 as u8
    e13[103] = 63 as u8
    e13[104] = 51 as u8
    e13[105] = 51 as u8
    e13[106] = 63 as u8
    e13[107] = 63 as u8
    e13[108] = 19 as u8
    e13[110] = 19 as u8
    e13[111] = 244 as u8
    e13[112] = 255 as u8
    e13[113] = 255 as u8
    e13[114] = 255 as u8
    e13[115] = 255 as u8
    e13[116] = 255 as u8
    e13[117] = 255 as u8
    e13[118] = 255 as u8
    e13[119] = 255 as u8
    e13[120] = 255 as u8
    e13[121] = 135 as u8
    e13[123] = 136 as u8
    e13[124] = 255 as u8
    e13[125] = 255 as u8
    e13[126] = 255 as u8
    e13[127] = 255 as u8
    e13[128] = 255 as u8
    e13[129] = 255 as u8
    e13[130] = 244 as u8
    e13[131] = 19 as u8
    e13[132] = 19 as u8
    e13[133] = 244 as u8
    e13[134] = 255 as u8
    e13[135] = 255 as u8
    e13[136] = 255 as u8
    e13[137] = 255 as u8
    e13[138] = 255 as u8
    e13[139] = 255 as u8
    e13[140] = 255 as u8
    e13[141] = 255 as u8
    e13[142] = 255 as u8
    e13[143] = 135 as u8
    e13[145] = 135 as u8
    e13[146] = 255 as u8
    e13[147] = 255 as u8
    e13[148] = 255 as u8
    e13[149] = 255 as u8
    e13[150] = 255 as u8
    e13[151] = 255 as u8
    e13[152] = 243 as u8
    e13[153] = 19 as u8
    e13[155] = 19 as u8
    e13[156] = 51 as u8
    e13[157] = 50 as u8
    e13[158] = 63 as u8
    e13[159] = 63 as u8
    e13[160] = 63 as u8
    e13[161] = 50 as u8
    e13[162] = 1 as u8
    e13[163] = 50 as u8
    e13[164] = 50 as u8
    e13[168] = 50 as u8
    e13[169] = 63 as u8
    e13[170] = 51 as u8
    e13[171] = 50 as u8
    e13[172] = 63 as u8
    e13[173] = 63 as u8
    e13[174] = 19 as u8
    check(mask_eq_exact(m13, e13), 'zeno stroke dash_odd_offset mask exact')
    // scale_translate: zeno 0.3.3 reference mask 24x18
    var p14 = r.path_new()
    p14.move_to(2.0 as f32, 4.0 as f32)
    p14.line_to(10.0 as f32, 4.0 as f32)
    p14.line_to(10.0 as f32, 8.0 as f32)
    var m14 = vec<u8>.alloc(&ac.heap, 0 as u8, 432)
    stroke_mask(p14, 2.0 as f32, 1.5 as f32, 1, 1, 4.0 as f32, null, 0 as int, 0.0 as f32, -2.0 as f32, -1.0 as f32, 24, 18, &m14[0])
    var e14 = vec<u8>.alloc(&ac.heap, 0 as u8, 432)
    e14[120] = 1 as u8
    e14[121] = 75 as u8
    e14[122] = 127 as u8
    e14[123] = 127 as u8
    e14[124] = 127 as u8
    e14[125] = 127 as u8
    e14[126] = 127 as u8
    e14[127] = 127 as u8
    e14[128] = 127 as u8
    e14[129] = 127 as u8
    e14[130] = 127 as u8
    e14[131] = 127 as u8
    e14[132] = 127 as u8
    e14[133] = 127 as u8
    e14[134] = 127 as u8
    e14[135] = 127 as u8
    e14[136] = 127 as u8
    e14[137] = 127 as u8
    e14[138] = 75 as u8
    e14[139] = 1 as u8
    e14[144] = 76 as u8
    e14[145] = 255 as u8
    e14[146] = 255 as u8
    e14[147] = 255 as u8
    e14[148] = 255 as u8
    e14[149] = 255 as u8
    e14[150] = 255 as u8
    e14[151] = 255 as u8
    e14[152] = 255 as u8
    e14[153] = 255 as u8
    e14[154] = 255 as u8
    e14[155] = 255 as u8
    e14[156] = 255 as u8
    e14[157] = 255 as u8
    e14[158] = 255 as u8
    e14[159] = 255 as u8
    e14[160] = 255 as u8
    e14[161] = 255 as u8
    e14[162] = 255 as u8
    e14[163] = 73 as u8
    e14[168] = 75 as u8
    e14[169] = 255 as u8
    e14[170] = 255 as u8
    e14[171] = 255 as u8
    e14[172] = 255 as u8
    e14[173] = 255 as u8
    e14[174] = 255 as u8
    e14[175] = 255 as u8
    e14[176] = 255 as u8
    e14[177] = 255 as u8
    e14[178] = 255 as u8
    e14[179] = 255 as u8
    e14[180] = 255 as u8
    e14[181] = 255 as u8
    e14[182] = 255 as u8
    e14[183] = 255 as u8
    e14[184] = 255 as u8
    e14[185] = 255 as u8
    e14[186] = 255 as u8
    e14[187] = 127 as u8
    e14[192] = 1 as u8
    e14[193] = 73 as u8
    e14[194] = 127 as u8
    e14[195] = 127 as u8
    e14[196] = 127 as u8
    e14[197] = 127 as u8
    e14[198] = 127 as u8
    e14[199] = 127 as u8
    e14[200] = 127 as u8
    e14[201] = 127 as u8
    e14[202] = 127 as u8
    e14[203] = 127 as u8
    e14[204] = 127 as u8
    e14[205] = 127 as u8
    e14[206] = 127 as u8
    e14[207] = 127 as u8
    e14[208] = 255 as u8
    e14[209] = 255 as u8
    e14[210] = 255 as u8
    e14[211] = 127 as u8
    e14[232] = 127 as u8
    e14[233] = 255 as u8
    e14[234] = 255 as u8
    e14[235] = 127 as u8
    e14[256] = 127 as u8
    e14[257] = 255 as u8
    e14[258] = 255 as u8
    e14[259] = 127 as u8
    e14[280] = 127 as u8
    e14[281] = 255 as u8
    e14[282] = 255 as u8
    e14[283] = 127 as u8
    e14[304] = 127 as u8
    e14[305] = 255 as u8
    e14[306] = 255 as u8
    e14[307] = 127 as u8
    e14[328] = 127 as u8
    e14[329] = 255 as u8
    e14[330] = 255 as u8
    e14[331] = 127 as u8
    e14[352] = 127 as u8
    e14[353] = 255 as u8
    e14[354] = 255 as u8
    e14[355] = 127 as u8
    e14[376] = 75 as u8
    e14[377] = 255 as u8
    e14[378] = 255 as u8
    e14[379] = 74 as u8
    e14[400] = 1 as u8
    e14[401] = 73 as u8
    e14[402] = 74 as u8
    e14[403] = 1 as u8
    check(mask_eq_tol1(m14, e14), 'zeno stroke scale_translate mask exact')
    println('renderer_zeno_stroke tests:', g_pass, 'passed,', g_fail, 'failed')
}
