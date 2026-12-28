mod render

import cpui.src.simd

// The shadow's falloff blend (wide.rs mix_falloff / mix_falloff_alpha): every pixel of a run gets the opacity of
// Falloff::at at its column, then mix or mix_alpha with it. CPUI inlines Falloff::at into the loop, which LLVM
// vectorizes; on arm64 this does the same, four pixels a step, each float operation the one of falloff_t.at in its
// order (no fused multiply-add), so the pixels are those of the scalar loop.

// canvas_t.shadow's rows, all in one call: for each row from `from` on, the side radii, the falloff's per-row
// constants, uncovered()'s two runs and wide_mix_falloff on each, until a run of
// at least `limit` columns, which shadow_row partitions around its peak: returns that row for canvas_t.shadow to
// draw, or v.y1 when every row is drawn. Offsets below are those of shadow_rows_t.
pub type shadow_rows_t = struct {
    anyptr px
    int stride
    int top
    i32 vx0
    i32 vy0
    i32 vx1
    i32 vy1
    i32 covered
    i32 cx0
    i32 cy0
    i32 cx1
    i32 cy1
    i32 ctl
    i32 ctr
    i32 cbr
    i32 cbl
    u32 color
    i32 keep_alpha
    i32 limit
    f32 edges
    f32 middle
    f32 half_w
    f32 half_h
    f32 mid_y
    f32 center
    f32 rtl
    f32 rtr
    f32 rbr
    f32 rbl
    f32 blur
    f32 strength
}

#target arm64
pub asm shadow_rows(anyptr s, i32 from):i32 {
    anyptr px = LD [s]
    i64 stride = LD [s + 8]
    i64 top = LD [s + 16]
    i32 vx0 = LD [s + 24]
    i32 vx1 = LD [s + 32]
    i32 vy1 = LD [s + 36]
    i32 has_covered = LD [s + 40]
    u32 color = LD [s + 76]
    i32 keep_alpha = LD [s + 80]
    i32 limit = LD [s + 84]
    u32 b_edges = LD [s + 88]
    u32 b_middle = LD [s + 92]
    f32 half_w = LD [s + 96]
    f32 half_h = LD [s + 100]
    f32 mid_y = LD [s + 104]
    f32 center = LD [s + 108]
    f32 rtl = LD [s + 112]
    f32 rtr = LD [s + 116]
    f32 rbr = LD [s + 120]
    f32 rbl = LD [s + 124]
    u32 b_blur = LD [s + 128]
    u32 b_strength = LD [s + 132]
    f32x4 v_edges = simd.VDUP4S b_edges
    f32x4 v_middle = simd.VDUP4S b_middle
    f32x4 v_blur = simd.VDUP4S b_blur
    f32x4 v_strength = simd.VDUP4S b_strength
    u32 b_zero = 0
    u32 b_half = 0x3f000000
    u32 b_one = 0x3f800000
    u32 b_three = 0x40400000
    f32x4 v_zero = simd.VDUP4S b_zero
    f32x4 v_half = simd.VDUP4S b_half
    f32x4 v_one = simd.VDUP4S b_one
    f32x4 v_three = simd.VDUP4S b_three
    f32 half = 0.5
    u32 opaque = 0xff000000
    u32 force = 0
    BNE keep_alpha, 0, setup
    force = OR force, opaque
setup:
    u32 solid = OR color, opaque
    u32 bytes = 0x01010101
    u32x4 v_src = simd.VDUP4S solid
    u32x4 v_force = simd.VDUP4S force
    u32x4 v_bytes = simd.VDUP4S bytes
    stack [i32;4] lanes
    anyptr lp = LEA lanes
    i32 n0 = 0
    i32 n1 = 1
    i32 n2 = 2
    i32 n3 = 3
    [lp] = ST n0
    [lp + 4] = ST n1
    [lp + 8] = ST n2
    [lp + 12] = ST n3
    i32x4 v_lane = VLD [lp]
    stack [u32;4] rest
    anyptr tail = LEA rest
    i32 y = MOV from
row:
    BGE y, vy1, finish
    // the falloff of row y: its side radii, then its constants
    i64 y64 = SEXT y
    f32 py = SITOF y64
    py = FADD py, half
    f32 r0 = MOV rbl
    f32 r1 = MOV rbr
    FBGE py, center, radii
    r0 = MOV rtl
    r1 = MOV rtr
radii:
    f32 inner0 = FSUB half_w, r0
    f32 inner1 = FSUB half_w, r1
    f32 dy = FSUB py, mid_y
    dy = simd.FABSS dy
    f32 h0 = FSUB half_h, r0
    f32 qy0 = FSUB dy, h0
    f32 h1 = FSUB half_h, r1
    f32 qy1 = FSUB dy, h1
    f32x4 v_r0 = simd.VDUPS r0
    f32x4 v_r1 = simd.VDUPS r1
    f32x4 v_inner0 = simd.VDUPS inner0
    f32x4 v_inner1 = simd.VDUPS inner1
    f32x4 v_qy0 = simd.VDUPS qy0
    f32x4 v_qy1 = simd.VDUPS qy1
    // uncovered(v, covered, y): (a, b) then (a2, b2)
    i32 a = MOV vx0
    i32 b = MOV vx1
    i32 a2 = MOV vx1
    i32 b2 = MOV vx1
    BEQ has_covered, 0, runs
    // the covered area is read for the rows it crosses, so that the blend keeps its registers
    i32 cy0 = LD [s + 48]
    i32 cy1 = LD [s + 56]
    BLT y, cy0, runs
    BGE y, cy1, runs
    i32 cx0 = LD [s + 44]
    i32 cx1 = LD [s + 52]
    i32 ctl = LD [s + 60]
    i32 ctr = LD [s + 64]
    i32 cbr = LD [s + 68]
    i32 cbl = LD [s + 72]
    i32 edge = ADD cy0, ctl
    i32 lt = 0
    BGE y, edge, lt_done
    lt = MOV ctl
lt_done:
    edge = SUB cy1, cbl
    i32 lb = 0
    BLT y, edge, lb_done
    lb = MOV cbl
lb_done:
    BLE lb, lt, left_done
    lt = MOV lb
left_done:
    edge = ADD cy0, ctr
    i32 rt = 0
    BGE y, edge, rt_done
    rt = MOV ctr
rt_done:
    edge = SUB cy1, cbr
    i32 rb = 0
    BLT y, edge, rb_done
    rb = MOV cbr
rb_done:
    BLE rb, rt, right_done
    rt = MOV rb
right_done:
    i32 ca = ADD cx0, lt
    i32 cb = SUB cx1, rt
    BGE ca, cb, runs
    // left_end = ca.clamp(vx0, vx1), right_start = cb.clamp(left_end, vx1)
    BGE ca, vx0, ca_low
    ca = MOV vx0
    JMP ca_done
ca_low:
    BLE ca, vx1, ca_done
    ca = MOV vx1
ca_done:
    BGE cb, ca, cb_low
    cb = MOV ca
    JMP cb_done
cb_low:
    BLE cb, vx1, cb_done
    cb = MOV vx1
cb_done:
    b = MOV ca
    a2 = MOV cb
runs:
    // a run shadow_row would partition: canvas_t.shadow draws this row
    i32 w = SUB b, a
    BGE w, limit, stop
    w = SUB b2, a2
    BGE w, limit, stop
    i64 yoff = SUB y64, top
    yoff = MUL yoff, stride
    i32 start = MOV a
    i32 end = MOV b
    i32 second = 0
run:
    BGE start, end, run_done
    i64 s64 = SEXT start
    i64 at = ADD yoff, s64
    anyptr base = LEA [px + at * 4]
    i32 len32 = SUB end, start
    i64 len = SEXT len32
    i64 i = 0
    i64 end4 = SHR len, 2
    end4 = SHL end4, 2
    i64 last = 0
quad:
    BGE i, end4, partial
    anyptr p = LEA [base + i * 4]
    JMP body
partial:
    BGE i, len, run_done
    last = SUB len, i
    i64 k = 0
copy_in:
    BGE k, last, copied
    i64 src_at = ADD i, k
    u32 pix = LD [base + src_at * 4]
    [tail + k * 4] = ST pix
    k = ADD k, 1
    JMP copy_in
copied:
    p = MOV tail
body:
    // the columns start + i .. start + i + 3
    i64 xi = ADD s64, i
    i32x4 xs = simd.VDUP4S xi
    xs = VADD xs, v_lane
    f32x4 px4 = simd.VCVTIF xs
    px4 = VADD px4, v_half
    // 2 * x as x + x, exactly
    f32x4 twice = VADD px4, px4
    u32x4 left = simd.VFCMGT v_edges, twice
    f32x4 r = simd.VBSL left, v_r0, v_r1
    f32x4 inner = simd.VBSL left, v_inner0, v_inner1
    f32x4 qy = simd.VBSL left, v_qy0, v_qy1
    f32x4 qx = VSUB px4, v_middle
    qx = simd.VFABS qx
    qx = VSUB qx, inner
    f32x4 ox = simd.VFMAXNM qx, v_zero
    f32x4 oy = simd.VFMAXNM qy, v_zero
    f32x4 sq = VMUL ox, ox
    f32x4 sq2 = VMUL oy, oy
    sq = VADD sq, sq2
    f32x4 outside = simd.VFSQRT sq
    f32x4 m = simd.VFMAXNM qx, qy
    m = simd.VFMINNM m, v_zero
    f32x4 dist = VADD outside, m
    dist = VSUB dist, r
    f32x4 u = VDIV dist, v_blur
    u = VADD u, v_one
    u = VMUL u, v_half
    u = simd.VFMAX4S u, v_zero
    u = simd.VFMIN4S u, v_one
    f32x4 slope = VADD u, u
    slope = VSUB v_three, slope
    f32x4 uu = VMUL u, u
    uu = VMUL uu, slope
    f32x4 smooth = VSUB v_one, uu
    f32x4 op = VMUL v_strength, smooth
    u32x4 sa = simd.VCVTFU op
    u32x4 wa = VMUL sa, v_bytes
    u32x4 wd = simd.VMVN wa
    u16x8 c0 = simd.VUMULL v_src, wa
    u16x8 c1 = simd.VUMULL2 v_src, wa
    u32x4 d = VLD [p]
    u16x8 a0 = simd.VUMLAL c0, d, wd
    u16x8 a1 = simd.VUMLAL2 c1, d, wd
    u16x8 k0 = simd.VURSHR8H a0, 8
    u16x8 k1 = simd.VURSHR8H a1, 8
    u32x4 rlo = simd.VRADDHN a0, k0
    u32x4 rhi = simd.VRADDHN a1, k1
    u32x4 res = simd.VZIP1D rlo, rhi
    res = VOR res, v_force
    [p] = VST res
    BNE last, 0, copy_out
    i = ADD i, 4
    JMP quad
copy_out:
    k = 0
copy_back:
    BGE k, last, run_done
    u32 out = LD [tail + k * 4]
    i64 dst_at = ADD i, k
    [base + dst_at * 4] = ST out
    k = ADD k, 1
    JMP copy_back
run_done:
    BNE second, 0, next_row
    second = 1
    start = MOV a2
    end = MOV b2
    JMP run
next_row:
    y = ADD y, 1
    JMP row
stop:
    RET y
finish:
    RET y
}

// Other targets draw every row in canvas_t.shadow.
#target amd64, riscv64
pub fn shadow_rows(anyptr s, i32 from):i32 {
    return from
}
