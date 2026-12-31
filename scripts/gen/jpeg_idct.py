# Writes the IDCT asm functions of src/image/jpeg_asm.x (the repeated passes are generated).
import sys

out = []
def w(s=''):
    out.append(s)

def full_pass(p, rows, bias, shift):
    """zune-jpeg's dct_pass! on one 4-lane half: rows r0..r7 replaced by the outputs"""
    r = rows
    w(f'    i32x4 {p}p1 = VADD {r[2]}, {r[6]}')
    w(f'    {p}p1 = simd.VMUL4SE {p}p1, k0, 0')
    w(f'    i32x4 {p}t2 = simd.VMUL4SE {r[6]}, k0, 1')
    w(f'    {p}t2 = VADD {p}p1, {p}t2')
    w(f'    i32x4 {p}t3 = simd.VMUL4SE {r[2]}, k0, 2')
    w(f'    {p}t3 = VADD {p}p1, {p}t3')
    w(f'    i32x4 {p}t0 = VADD {r[0]}, {r[4]}')
    w(f'    {p}t0 = simd.VSHL4S {p}t0, 12')
    w(f'    {p}t0 = VADD {p}t0, {bias}')
    w(f'    i32x4 {p}t1 = VSUB {r[0]}, {r[4]}')
    w(f'    {p}t1 = simd.VSHL4S {p}t1, 12')
    w(f'    {p}t1 = VADD {p}t1, {bias}')
    w(f'    i32x4 {p}x0 = VADD {p}t0, {p}t3')
    w(f'    i32x4 {p}x3 = VSUB {p}t0, {p}t3')
    w(f'    i32x4 {p}x1 = VADD {p}t1, {p}t2')
    w(f'    i32x4 {p}x2 = VSUB {p}t1, {p}t2')
    w(f'    i32x4 {p}q3 = VADD {r[7]}, {r[3]}')
    w(f'    i32x4 {p}q4 = VADD {r[5]}, {r[1]}')
    w(f'    i32x4 {p}q1 = VADD {r[7]}, {r[1]}')
    w(f'    i32x4 {p}q2 = VADD {r[5]}, {r[3]}')
    w(f'    i32x4 {p}p5 = VADD {p}q3, {p}q4')
    w(f'    {p}p5 = simd.VMUL4SE {p}p5, k0, 3')
    w(f'    i32x4 {p}u0 = simd.VMUL4SE {r[7]}, k1, 0')
    w(f'    i32x4 {p}u1 = simd.VMUL4SE {r[5]}, k1, 1')
    w(f'    i32x4 {p}u2 = simd.VMUL4SE {r[3]}, k1, 2')
    w(f'    i32x4 {p}u3 = simd.VMUL4SE {r[1]}, k1, 3')
    w(f'    {p}q1 = simd.VMUL4SE {p}q1, k2, 0')
    w(f'    {p}q1 = VADD {p}p5, {p}q1')
    w(f'    {p}q2 = simd.VMUL4SE {p}q2, k2, 1')
    w(f'    {p}q2 = VADD {p}p5, {p}q2')
    w(f'    {p}q3 = simd.VMUL4SE {p}q3, k2, 2')
    w(f'    {p}q4 = simd.VMUL4SE {p}q4, k2, 3')
    w(f'    i32x4 {p}s = VADD {p}q1, {p}q4')
    w(f'    {p}u3 = VADD {p}u3, {p}s')
    w(f'    {p}s = VADD {p}q2, {p}q3')
    w(f'    {p}u2 = VADD {p}u2, {p}s')
    w(f'    {p}s = VADD {p}q2, {p}q4')
    w(f'    {p}u1 = VADD {p}u1, {p}s')
    w(f'    {p}s = VADD {p}q1, {p}q3')
    w(f'    {p}u0 = VADD {p}u0, {p}s')
    pairs = [(0, 7, 'x0', 'u3'), (1, 6, 'x1', 'u2'), (2, 5, 'x2', 'u1'), (3, 4, 'x3', 'u0')]
    for a, b, x, u in pairs:
        w(f'    {r[a]} = VADD {p}{x}, {p}{u}')
        w(f'    {r[b]} = VSUB {p}{x}, {p}{u}')
    if shift:
        for k in range(8):
            w(f'    {r[k]} = simd.VSSHR4S {r[k]}, {shift}')

def t4(a, o, p):
    """4 x 4 transpose of i32 lanes: o[k] lane j = a[j] lane k"""
    w(f'    i32x4 {p}0 = simd.VTRN1S {a[0]}, {a[1]}')
    w(f'    i32x4 {p}1 = simd.VTRN2S {a[0]}, {a[1]}')
    w(f'    i32x4 {p}2 = simd.VTRN1S {a[2]}, {a[3]}')
    w(f'    i32x4 {p}3 = simd.VTRN2S {a[2]}, {a[3]}')
    w(f'    i32x4 {o[0]} = simd.VTRN1D {p}0, {p}2')
    w(f'    i32x4 {o[1]} = simd.VTRN1D {p}1, {p}3')
    w(f'    i32x4 {o[2]} = simd.VTRN2D {p}0, {p}2')
    w(f'    i32x4 {o[3]} = simd.VTRN2D {p}1, {p}3')

def narrow_transpose_store(cols_a, cols_b):
    """column k (lanes = rows 0..3 in cols_a[k], 4..7 in cols_b[k]) >> 17, clamped to 0..255, transposed
    to rows and stored, a row only when it fits in out_len"""
    w('    i32 k255 = 255')
    w('    i16x8 v255 = simd.VDUP8H k255')
    for k in range(8):
        w(f'    {cols_a[k]} = simd.VSSHR4S {cols_a[k]}, 17')
        w(f'    {cols_b[k]} = simd.VSSHR4S {cols_b[k]}, 17')
        w(f'    i16x8 n{k} = simd.VSQXTUNS {cols_a[k]}')
        w(f'    n{k} = simd.VSQXTUNS2 n{k}, {cols_b[k]}')
        w(f'    n{k} = simd.VUMIN8H n{k}, v255')
    for i in range(0, 8, 2):
        w(f'    i16x8 h{i} = simd.VTRN1H n{i}, n{i + 1}')
        w(f'    i16x8 h{i + 1} = simd.VTRN2H n{i}, n{i + 1}')
    for base in (0, 4):
        w(f'    i16x8 g{base} = simd.VTRN1S h{base}, h{base + 2}')
        w(f'    i16x8 g{base + 2} = simd.VTRN2S h{base}, h{base + 2}')
        w(f'    i16x8 g{base + 1} = simd.VTRN1S h{base + 1}, h{base + 3}')
        w(f'    i16x8 g{base + 3} = simd.VTRN2S h{base + 1}, h{base + 3}')
    for k in range(4):
        w(f'    i16x8 o{k} = simd.VTRN1D g{k}, g{k + 4}')
        w(f'    i16x8 o{k + 4} = simd.VTRN2D g{k}, g{k + 4}')
    store_rows([f'o{k}' for k in range(8)], 'st')

def store_rows(vals, lab):
    w(f'    i64 {lab}_lim = SUB out_len, 8')
    w(f'    i64 {lab}_at = 0')
    for k in range(8):
        w(f'    BGT {lab}_at, {lab}_lim, {lab}{k}')
        w(f'    [out + {lab}_at * 2] = VST {vals[k]}')
        w(f'{lab}{k}:')
        if k < 7:
            w(f'    {lab}_at = ADD {lab}_at, stride')

def dc_block(lab):
    w('    i32 dc = LD [inp]')
    w('    dc = ADD dc, 1028')
    w('    dc = SSHR dc, 3')
    w('    i64 dcx = SEXT dc')
    w(f'    BGE dcx, 0, {lab}_pos')
    w('    dcx = 0')
    w(f'{lab}_pos:')
    w(f'    BLE dcx, 255, {lab}_ok')
    w('    dcx = 255')
    w(f'{lab}_ok:')
    w('    i16x8 dv = simd.VDUP8H dcx')
    store_rows(['dv'] * 8, f'{lab}_st')

# idct_int_1x1
w('// idct_int_1x1: (in[0] + 4 + 1024) >> 3 clamped to 0..255, in all 64 places; a row past the end of `out`')
w('// is not written')
w('#target arm64')
w('asm jp_idct_1x1_asm(anyptr inp, anyptr out, int out_len, int stride):int {')
dc_block('one')
w('    RET 0')
w('}')
w()

# idct_neon
w('// idct_neon: a block whose AC are all zero takes the 1x1 path; else the columns pass (bias 512, >> 10), a')
w('// transpose, the rows pass (bias SCALE_BITS) and >> 17, clamped to 0..255 and stored row by row. `k` is')
w('// jp_idct_k. `inp` is not written.')
w('#target arm64')
w('asm jp_idct_full_asm(anyptr inp, anyptr out, int out_len, int stride, anyptr k):int {')
ra = [f'r{i}a' for i in range(8)]
rb = [f'r{i}b' for i in range(8)]
for i in range(8):
    w(f'    i32x4 r{i}a = VLD [inp + {i * 32}]')
    w(f'    i32x4 r{i}b = VLD [inp + {i * 32 + 16}]')
w('    i32x4 e0 = VLD [inp + 4]')
w('    i32x4 e1 = VLD [inp + 20]')
w('    i32x4 nz = VOR e0, e1')
for i in range(1, 8):
    w(f'    nz = VOR nz, r{i}a')
    w(f'    nz = VOR nz, r{i}b')
w('    i64 lo = simd.VGETD0 nz')
w('    i64 hi = simd.VGETD1 nz')
w('    lo = OR lo, hi')
w('    BEQ lo, 0, dc_only')
w('    i32x4 k0 = VLD [k]')
w('    i32x4 k1 = VLD [k + 16]')
w('    i32x4 k2 = VLD [k + 32]')
w('    i32 b1 = 512')
w('    i32x4 vb1 = simd.VDUP4S b1')
full_pass('pa_', ra, 'vb1', 10)
full_pass('pb_', rb, 'vb1', 10)
sa = [f's{i}a' for i in range(8)]
sb = [f's{i}b' for i in range(8)]
t4(ra[0:4], sa[0:4], 'ta')
t4(ra[4:8], sb[0:4], 'tb')
t4(rb[0:4], sa[4:8], 'tc')
t4(rb[4:8], sb[4:8], 'td')
w('    i32 b2 = 16843264')
w('    i32x4 vb2 = simd.VDUP4S b2')
full_pass('qa_', sa, 'vb2', None)
full_pass('qb_', sb, 'vb2', None)
narrow_transpose_store(sa, sb)
w('    RET 0')
w('dc_only:')
dc_block('dco')
w('    RET 0')
w('}')
w()

# idct4x4
def four_col_pass():
    w('    i32x4 c_i0 = simd.VSHL4S r0, 12')
    w('    c_i0 = VADD c_i0, vb1')
    w('    i32x4 c_p1 = simd.VMUL4SE r2, k3, 0')
    w('    i32x4 c_p3 = simd.VMUL4SE r2, k3, 1')
    w('    i32x4 c_x0 = VADD c_i0, c_p3')
    w('    i32x4 c_x1 = VADD c_i0, c_p1')
    w('    i32x4 c_x2 = VSUB c_i0, c_p1')
    w('    i32x4 c_x3 = VSUB c_i0, c_p3')
    w('    i32x4 c_p5 = VADD r3, r1')
    w('    c_p5 = simd.VMUL4SE c_p5, k3, 2')
    w('    i32x4 c_m = simd.VMUL4SE r1, k3, 3')
    w('    i32x4 c_q1 = VADD c_p5, c_m')
    w('    c_m = simd.VMUL4SE r3, k4, 0')
    w('    i32x4 c_q2 = VADD c_p5, c_m')
    w('    c_m = simd.VMUL4SE r1, k4, 1')
    w('    i32x4 c_t3 = VADD c_p5, c_m')
    w('    c_m = simd.VMUL4SE r3, k4, 2')
    w('    i32x4 c_t2 = VADD c_p5, c_m')
    w('    c_m = simd.VMUL4SE r1, k4, 3')
    w('    i32x4 c_t1 = VADD c_q2, c_m')
    w('    c_m = simd.VMUL4SE r3, k5, 0')
    w('    i32x4 c_t0 = VADD c_q1, c_m')
    for a, b, x, t in [(0, 7, 'x0', 't3'), (1, 6, 'x1', 't2'), (2, 5, 'x2', 't1'), (3, 4, 'x3', 't0')]:
        w(f'    i32x4 c{a} = VADD c_{x}, c_{t}')
        w(f'    c{a} = simd.VSSHR4S c{a}, 10')
        w(f'    i32x4 c{b} = VSUB c_{x}, c_{t}')
        w(f'    c{b} = simd.VSSHR4S c{b}, 10')

def four_row_pass(h, d):
    p = f'{h}_'
    w(f'    i32x4 {p}t0 = simd.VSHL4S {d[0]}, 12')
    w(f'    {p}t0 = VADD {p}t0, vb2')
    w(f'    i32x4 {p}t2 = simd.VMUL4SE {d[2]}, k3, 0')
    w(f'    i32x4 {p}t3 = simd.VMUL4SE {d[2]}, k3, 1')
    w(f'    i32x4 {p}x0 = VADD {p}t0, {p}t3')
    w(f'    i32x4 {p}x3 = VSUB {p}t0, {p}t3')
    w(f'    i32x4 {p}x1 = VADD {p}t0, {p}t2')
    w(f'    i32x4 {p}x2 = VSUB {p}t0, {p}t2')
    w(f'    i32x4 {p}p5 = VADD {d[3]}, {d[1]}')
    w(f'    {p}p5 = simd.VMUL4SE {p}p5, k3, 2')
    w(f'    i32x4 {p}m = simd.VMUL4SE {d[1]}, k3, 3')
    w(f'    i32x4 {p}q1 = VADD {p}p5, {p}m')
    w(f'    {p}m = simd.VMUL4SE {d[3]}, k4, 0')
    w(f'    i32x4 {p}q2 = VADD {p}p5, {p}m')
    w(f'    {p}m = simd.VMUL4SE {d[1]}, k4, 1')
    w(f'    {p}t3 = VADD {p}p5, {p}m')
    w(f'    {p}m = simd.VMUL4SE {d[3]}, k4, 2')
    w(f'    {p}t2 = VADD {p}p5, {p}m')
    w(f'    {p}m = simd.VMUL4SE {d[1]}, k4, 3')
    w(f'    i32x4 {p}t1 = VADD {p}q2, {p}m')
    w(f'    {p}m = simd.VMUL4SE {d[3]}, k5, 0')
    w(f'    {p}t0 = VADD {p}q1, {p}m')
    for a, b, x, t in [(0, 7, 'x0', 't3'), (1, 6, 'x1', 't2'), (2, 5, 'x2', 't1'), (3, 4, 'x3', 't0')]:
        w(f'    i32x4 y{a}{h} = VADD {p}{x}, {p}{t}')
        w(f'    i32x4 y{b}{h} = VSUB {p}{x}, {p}{t}')

w('// idct4x4: a block whose coefficients are all in the top left 4 x 4, by the formulas of zune-jpeg\'s scalar')
w('// idct4x4, the columns pass on the four columns at once, then the rows pass on four rows at once. `inp` is')
w('// not written: rows 4 to 7 of its columns 0 to 3, which the scalar code zeroes after using them, stay zero.')
w('#target arm64')
w('asm jp_idct_4x4_asm(anyptr inp, anyptr out, int out_len, int stride, anyptr k):int {')
for i in range(4):
    w(f'    i32x4 r{i} = VLD [inp + {i * 32}]')
w('    i32x4 k3 = VLD [k + 48]')
w('    i32x4 k4 = VLD [k + 64]')
w('    i32x4 k5 = VLD [k + 80]')
w('    i32 b1 = 512')
w('    i32x4 vb1 = simd.VDUP4S b1')
four_col_pass()
t4(['c0', 'c1', 'c2', 'c3'], ['d0a', 'd1a', 'd2a', 'd3a'], 'ta')
t4(['c4', 'c5', 'c6', 'c7'], ['d0b', 'd1b', 'd2b', 'd3b'], 'tb')
w('    i32 b2 = 16843264')
w('    i32x4 vb2 = simd.VDUP4S b2')
four_row_pass('a', ['d0a', 'd1a', 'd2a', 'd3a'])
four_row_pass('b', ['d0b', 'd1b', 'd2b', 'd3b'])
narrow_transpose_store([f'y{k}a' for k in range(8)], [f'y{k}b' for k in range(8)])
w('    RET 0')
w('}')

sys.stdout.write('\n'.join(out) + '\n')
