import allocator as ac
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn mask_eq(vec<u8> got, vec<u8> want):bool {
    if got.len() != want.len() { return false }
    var i = 0
    for i < got.len() {
        if got[i] != want[i] { println('first diff', i, got[i], want[i]); return false }
        i += 1
    }
    return true
}

fn main() {
    // Expected masks were generated with zeno 0.3.3 (cargo registry source)
    // using Mask::new(path).size(w,h).origin(Origin::TopLeft).
    // 1. Non-zero triangle M 1,1 L 7,1 L 1,7 Z in 8x8.
    var p1 = r.path_new()
    p1.move_to(1.0 as f32, 1.0 as f32)
    p1.line_to(7.0 as f32, 1.0 as f32)
    p1.line_to(1.0 as f32, 7.0 as f32)
    p1.close()
    var m1 = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    r.zeno_fill_path_mask(p1, 1.0 as f32, 0.0 as f32, 0.0 as f32, 8, 8, r.ZENO_FILL_NON_ZERO, &m1[0])
    var e1 = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    e1[9] = 255 as u8
    e1[10] = 255 as u8
    e1[11] = 255 as u8
    e1[12] = 255 as u8
    e1[13] = 255 as u8
    e1[14] = 127 as u8
    e1[17] = 255 as u8
    e1[18] = 255 as u8
    e1[19] = 255 as u8
    e1[20] = 255 as u8
    e1[21] = 127 as u8
    e1[25] = 255 as u8
    e1[26] = 255 as u8
    e1[27] = 255 as u8
    e1[28] = 127 as u8
    e1[33] = 255 as u8
    e1[34] = 255 as u8
    e1[35] = 127 as u8
    e1[41] = 255 as u8
    e1[42] = 127 as u8
    e1[49] = 127 as u8
    check(mask_eq(m1, e1), 'zeno triangle nonzero mask exact (64 bytes)')

    // 2. Even-odd two overlapping squares in 10x10.
    var p2 = r.path_new()
    p2.move_to(1.0 as f32, 1.0 as f32); p2.line_to(7.0 as f32, 1.0 as f32); p2.line_to(7.0 as f32, 7.0 as f32); p2.line_to(1.0 as f32, 7.0 as f32); p2.close()
    p2.move_to(3.0 as f32, 3.0 as f32); p2.line_to(9.0 as f32, 3.0 as f32); p2.line_to(9.0 as f32, 9.0 as f32); p2.line_to(3.0 as f32, 9.0 as f32); p2.close()
    var m2 = vec<u8>.alloc(&ac.heap, 0 as u8, 100)
    r.zeno_fill_path_mask(p2, 1.0 as f32, 0.0 as f32, 0.0 as f32, 10, 10, r.ZENO_FILL_EVEN_ODD, &m2[0])
    var e2 = vec<u8>.alloc(&ac.heap, 0 as u8, 100)
    e2[11] = 255 as u8
    e2[12] = 255 as u8
    e2[13] = 255 as u8
    e2[14] = 255 as u8
    e2[15] = 255 as u8
    e2[16] = 255 as u8
    e2[21] = 255 as u8
    e2[22] = 255 as u8
    e2[23] = 255 as u8
    e2[24] = 255 as u8
    e2[25] = 255 as u8
    e2[26] = 255 as u8
    e2[31] = 255 as u8
    e2[32] = 255 as u8
    e2[37] = 255 as u8
    e2[38] = 255 as u8
    e2[41] = 255 as u8
    e2[42] = 255 as u8
    e2[47] = 255 as u8
    e2[48] = 255 as u8
    e2[51] = 255 as u8
    e2[52] = 255 as u8
    e2[57] = 255 as u8
    e2[58] = 255 as u8
    e2[61] = 255 as u8
    e2[62] = 255 as u8
    e2[67] = 255 as u8
    e2[68] = 255 as u8
    e2[73] = 255 as u8
    e2[74] = 255 as u8
    e2[75] = 255 as u8
    e2[76] = 255 as u8
    e2[77] = 255 as u8
    e2[78] = 255 as u8
    e2[83] = 255 as u8
    e2[84] = 255 as u8
    e2[85] = 255 as u8
    e2[86] = 255 as u8
    e2[87] = 255 as u8
    e2[88] = 255 as u8
    check(mask_eq(m2, e2), 'zeno even-odd overlap mask exact (100 bytes)')

    // 3. Quadratic M 1,1 Q 10,1 10,10 L 1,10 Z in 12x12.
    var p3 = r.path_new()
    p3.move_to(1.0 as f32, 1.0 as f32)
    p3.quad_to(10.0 as f32, 1.0 as f32, 10.0 as f32, 10.0 as f32)
    p3.line_to(1.0 as f32, 10.0 as f32)
    p3.close()
    var m3 = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    r.zeno_fill_path_mask(p3, 1.0 as f32, 0.0 as f32, 0.0 as f32, 12, 12, r.ZENO_FILL_NON_ZERO, &m3[0])
    var e3 = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    e3[13] = 247 as u8
    e3[14] = 230 as u8
    e3[15] = 196 as u8
    e3[16] = 138 as u8
    e3[17] = 47 as u8
    e3[25] = 255 as u8
    e3[26] = 255 as u8
    e3[27] = 255 as u8
    e3[28] = 255 as u8
    e3[29] = 255 as u8
    e3[30] = 175 as u8
    e3[31] = 18 as u8
    e3[37] = 255 as u8
    e3[38] = 255 as u8
    e3[39] = 255 as u8
    e3[40] = 255 as u8
    e3[41] = 255 as u8
    e3[42] = 255 as u8
    e3[43] = 219 as u8
    e3[44] = 18 as u8
    e3[49] = 255 as u8
    e3[50] = 255 as u8
    e3[51] = 255 as u8
    e3[52] = 255 as u8
    e3[53] = 255 as u8
    e3[54] = 255 as u8
    e3[55] = 255 as u8
    e3[56] = 175 as u8
    e3[61] = 255 as u8
    e3[62] = 255 as u8
    e3[63] = 255 as u8
    e3[64] = 255 as u8
    e3[65] = 255 as u8
    e3[66] = 255 as u8
    e3[67] = 255 as u8
    e3[68] = 255 as u8
    e3[69] = 46 as u8
    e3[73] = 255 as u8
    e3[74] = 255 as u8
    e3[75] = 255 as u8
    e3[76] = 255 as u8
    e3[77] = 255 as u8
    e3[78] = 255 as u8
    e3[79] = 255 as u8
    e3[80] = 255 as u8
    e3[81] = 137 as u8
    e3[85] = 255 as u8
    e3[86] = 255 as u8
    e3[87] = 255 as u8
    e3[88] = 255 as u8
    e3[89] = 255 as u8
    e3[90] = 255 as u8
    e3[91] = 255 as u8
    e3[92] = 255 as u8
    e3[93] = 196 as u8
    e3[97] = 255 as u8
    e3[98] = 255 as u8
    e3[99] = 255 as u8
    e3[100] = 255 as u8
    e3[101] = 255 as u8
    e3[102] = 255 as u8
    e3[103] = 255 as u8
    e3[104] = 255 as u8
    e3[105] = 229 as u8
    e3[109] = 255 as u8
    e3[110] = 255 as u8
    e3[111] = 255 as u8
    e3[112] = 255 as u8
    e3[113] = 255 as u8
    e3[114] = 255 as u8
    e3[115] = 255 as u8
    e3[116] = 255 as u8
    e3[117] = 247 as u8
    check(mask_eq(m3, e3), 'zeno quadratic curve mask exact (144 bytes)')

    // 4. Cubic M 1,1 C 12,1 1,12 12,12 L 1,12 Z in 14x14.
    var p4 = r.path_new()
    p4.move_to(1.0 as f32, 1.0 as f32)
    p4.cubic_to(12.0 as f32, 1.0 as f32, 1.0 as f32, 12.0 as f32, 12.0 as f32, 12.0 as f32)
    p4.line_to(1.0 as f32, 12.0 as f32)
    p4.close()
    var m4 = vec<u8>.alloc(&ac.heap, 0 as u8, 196)
    r.zeno_fill_path_mask(p4, 1.0 as f32, 0.0 as f32, 0.0 as f32, 14, 14, r.ZENO_FILL_NON_ZERO, &m4[0])
    var e4 = vec<u8>.alloc(&ac.heap, 0 as u8, 196)
    e4[15] = 247 as u8
    e4[16] = 229 as u8
    e4[17] = 179 as u8
    e4[18] = 88 as u8
    e4[19] = 1 as u8
    e4[29] = 255 as u8
    e4[30] = 255 as u8
    e4[31] = 255 as u8
    e4[32] = 255 as u8
    e4[33] = 149 as u8
    e4[43] = 255 as u8
    e4[44] = 255 as u8
    e4[45] = 255 as u8
    e4[46] = 255 as u8
    e4[47] = 252 as u8
    e4[48] = 23 as u8
    e4[57] = 255 as u8
    e4[58] = 255 as u8
    e4[59] = 255 as u8
    e4[60] = 255 as u8
    e4[61] = 255 as u8
    e4[62] = 96 as u8
    e4[71] = 255 as u8
    e4[72] = 255 as u8
    e4[73] = 255 as u8
    e4[74] = 255 as u8
    e4[75] = 255 as u8
    e4[76] = 116 as u8
    e4[85] = 255 as u8
    e4[86] = 255 as u8
    e4[87] = 255 as u8
    e4[88] = 255 as u8
    e4[89] = 255 as u8
    e4[90] = 127 as u8
    e4[99] = 255 as u8
    e4[100] = 255 as u8
    e4[101] = 255 as u8
    e4[102] = 255 as u8
    e4[103] = 255 as u8
    e4[104] = 138 as u8
    e4[113] = 255 as u8
    e4[114] = 255 as u8
    e4[115] = 255 as u8
    e4[116] = 255 as u8
    e4[117] = 255 as u8
    e4[118] = 158 as u8
    e4[127] = 255 as u8
    e4[128] = 255 as u8
    e4[129] = 255 as u8
    e4[130] = 255 as u8
    e4[131] = 255 as u8
    e4[132] = 232 as u8
    e4[133] = 3 as u8
    e4[141] = 255 as u8
    e4[142] = 255 as u8
    e4[143] = 255 as u8
    e4[144] = 255 as u8
    e4[145] = 255 as u8
    e4[146] = 255 as u8
    e4[147] = 105 as u8
    e4[155] = 255 as u8
    e4[156] = 255 as u8
    e4[157] = 255 as u8
    e4[158] = 255 as u8
    e4[159] = 255 as u8
    e4[160] = 255 as u8
    e4[161] = 254 as u8
    e4[162] = 167 as u8
    e4[163] = 76 as u8
    e4[164] = 27 as u8
    e4[165] = 9 as u8
    check(mask_eq(m4, e4), 'zeno cubic curve mask exact (196 bytes)')

    // 5. Half-pixel triangle M 0.5,0.5 L 3.5,0.5 L 0.5,3.5 Z in 8x8.
    var p5 = r.path_new()
    p5.move_to(0.5 as f32, 0.5 as f32)
    p5.line_to(3.5 as f32, 0.5 as f32)
    p5.line_to(0.5 as f32, 3.5 as f32)
    p5.close()
    var m5 = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    r.zeno_fill_path_mask(p5, 1.0 as f32, 0.0 as f32, 0.0 as f32, 8, 8, r.ZENO_FILL_NON_ZERO, &m5[0])
    var e5 = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    e5[0] = 63 as u8
    e5[1] = 127 as u8
    e5[2] = 127 as u8
    e5[3] = 31 as u8
    e5[8] = 127 as u8
    e5[9] = 255 as u8
    e5[10] = 127 as u8
    e5[16] = 127 as u8
    e5[17] = 127 as u8
    e5[24] = 31 as u8
    check(mask_eq(m5, e5), 'zeno half-pixel/subpixel coverage exact (64 bytes)')

    // 6. Same triangle with mask offset tx=-2, ty=-1 in 8x8.
    var m6 = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    r.zeno_fill_path_mask(p1, 1.0 as f32, -2.0 as f32, -1.0 as f32, 8, 8, r.ZENO_FILL_NON_ZERO, &m6[0])
    var e6 = vec<u8>.alloc(&ac.heap, 0 as u8, 64)
    e6[0] = 255 as u8
    e6[1] = 255 as u8
    e6[2] = 255 as u8
    e6[3] = 255 as u8
    e6[4] = 127 as u8
    e6[8] = 255 as u8
    e6[9] = 255 as u8
    e6[10] = 255 as u8
    e6[11] = 127 as u8
    e6[16] = 255 as u8
    e6[17] = 255 as u8
    e6[18] = 127 as u8
    e6[24] = 255 as u8
    e6[25] = 127 as u8
    e6[32] = 127 as u8
    check(mask_eq(m6, e6), 'zeno translation/offset mask exact (64 bytes)')

    println('renderer_zeno_fill tests:', g_pass, 'passed,', g_fail, 'failed')
}
