mod core

// Portable Nax x-mode ASM passes for layout publication and metadata sync (ARM64 + Windows x64).
// Uses @offsetof / @sizeof and 128-bit v128 copies for rect_t / edges_t / irect_t.

// Computes per-node effective opacity in pre-order (parent before child).
asm compute_opacities_asm(anyptr nodes, anyptr opacities, int count) {
    i64 i = 0
    u32 none = 4294967295 as u32
    i64 off_style = MOV @offsetof(node_t, style)
    i64 off_op = MOV @offsetof(style_t, opacity)
    i64 off_node_op = ADD off_style, off_op
    i64 off_par = MOV @offsetof(node_t, parent)
    anyptr node_p = nodes
    anyptr out_p = opacities
next_node:
    BGE i, count, done
    f32 op = LD [node_p + off_node_op]
    u32 par = LD [node_p + off_par]
    BEQ par, none, store
    i64 pidx = UEXT par
    f32 pop = LD [opacities + pidx * 4]
    op = FMUL op, pop
store:
    [out_p] = ST op
    node_p = ADD node_p, @sizeof(node_t)
    out_p = ADD out_p, 4
    i = ADD i, 1
    JMP next_node
done:
    RET
}

// Fast pre-order clip propagation for nodes without float/clip_x.
// Starts at `start` and runs until `count`, stopping and returning the index of the
// first node that has has_float || style.clip || pairs == 1 || pairs == 2.
asm compute_clips_span_asm(anyptr nodes, anyptr clips, anyptr clips_px, int start, int count):int {
    i64 i = start
    u32 none = 4294967295 as u32
    u32 z32 = 0 as u32
    u32 max_f32_bits = 0x7f7fffff as u32
    i32 max_i32 = 2147483647 as i32

    i64 off_par = MOV @offsetof(node_t, parent)
    i64 off_float = MOV @offsetof(node_t, has_float)
    i64 off_pairs = MOV @offsetof(node_t, pairs)
    i64 off_style = MOV @offsetof(node_t, style)
    i64 off_sclip = MOV @offsetof(style_t, clip)
    i64 off_nclip = ADD off_style, off_sclip

    i64 stride = MOV @sizeof(node_t)
    i64 offset = MUL i, stride
    anyptr node_p = ADD nodes, offset
    i64 roff = SHL i, 4
    anyptr clip_out = ADD clips, roff
    anyptr px_out = ADD clips_px, roff

next_node:
    BGE i, count, done
    u8 hf = LD [node_p + off_float]
    BNE hf, 0, done
    u8 sc = LD [node_p + off_nclip]
    BNE sc, 0, done
    u8 pr = LD [node_p + off_pairs]
    BEQ pr, 1, done
    BEQ pr, 2, done

    u32 par = LD [node_p + off_par]
    BEQ par, none, root_clip
    i64 pidx = UEXT par
    i64 poff = SHL pidx, 4
    anyptr pclip = ADD clips, poff
    anyptr ppx = ADD clips_px, poff
    v128 vc = VLD [pclip]
    [clip_out] = VST vc
    v128 vp = VLD [ppx]
    [px_out] = VST vp
    JMP advance

root_clip:
    [clip_out] = ST z32
    [clip_out + 4] = ST z32
    [clip_out + 8] = ST max_f32_bits
    [clip_out + 12] = ST max_f32_bits
    [px_out] = ST z32
    [px_out + 4] = ST z32
    [px_out + 8] = ST max_i32
    [px_out + 12] = ST max_i32

advance:
    node_p = ADD node_p, stride
    clip_out = ADD clip_out, 16
    px_out = ADD px_out, 16
    i = ADD i, 1
    JMP next_node

done:
    RET i
}

// Copies layout node metadata from ui.tree.nodes[0..count] + clips[0..count] directly
// into ctx.layout_nodes[0..count] without per-node 11-arg calls or struct copies.
asm sync_layout_meta_asm(anyptr nodes, anyptr clips, anyptr out_nodes, int count) {
    i64 i = 0
    i64 n_stride = MOV @sizeof(node_t)
    i64 o_stride = MOV @sizeof(context_layout_node_t)

    i64 off_n_style = MOV @offsetof(node_t, style)
    i64 off_s_clip = MOV @offsetof(style_t, clip)
    i64 off_s_pad = MOV @offsetof(style_t, padding)
    i64 off_n_clip = ADD off_n_style, off_s_clip
    i64 off_n_pad = ADD off_n_style, off_s_pad
    i64 off_n_par = MOV @offsetof(node_t, parent)
    i64 off_n_float = MOV @offsetof(node_t, has_float)
    i64 off_n_pin = MOV @offsetof(node_t, has_pin)
    i64 off_n_pairs = MOV @offsetof(node_t, pairs)
    i64 off_n_rect = MOV @offsetof(node_t, rect)
    i64 off_n_pans = MOV @offsetof(node_t, pans)
    i64 off_n_sx = MOV @offsetof(node_t, scroll_x)
    i64 off_n_sy = MOV @offsetof(node_t, scroll_y)

    i64 off_o_par = MOV @offsetof(context_layout_node_t, parent)
    i64 off_o_float = MOV @offsetof(context_layout_node_t, has_float)
    i64 off_o_pin = MOV @offsetof(context_layout_node_t, has_pin)
    i64 off_o_cstyle = MOV @offsetof(context_layout_node_t, clip_style)
    i64 off_o_cx = MOV @offsetof(context_layout_node_t, clips_x)
    i64 off_o_pad = MOV @offsetof(context_layout_node_t, padding)
    i64 off_o_rect = MOV @offsetof(context_layout_node_t, rect)
    i64 off_o_clip = MOV @offsetof(context_layout_node_t, clip)
    i64 off_o_pans = MOV @offsetof(context_layout_node_t, pans)
    i64 off_o_sx = MOV @offsetof(context_layout_node_t, scroll_x)
    i64 off_o_sy = MOV @offsetof(context_layout_node_t, scroll_y)

    anyptr np = nodes
    anyptr cp = clips
    anyptr op = out_nodes

next_node:
    BGE i, count, done
    u32 par = LD [np + off_n_par]
    [op + off_o_par] = ST par
    u8 hf = LD [np + off_n_float]
    [op + off_o_float] = ST hf
    u8 hp = LD [np + off_n_pin]
    [op + off_o_pin] = ST hp
    u8 cs = LD [np + off_n_clip]
    [op + off_o_cstyle] = ST cs
    u8 cx = MOV cs
    BNE cx, 0, cx_ok
    u8 pr = LD [np + off_n_pairs]
    BEQ pr, 1, cx_yes
    BNE pr, 2, cx_ok
cx_yes:
    cx = MOV 1 as u8
cx_ok:
    [op + off_o_cx] = ST cx

    anyptr pad_src = ADD np, off_n_pad
    anyptr pad_dst = ADD op, off_o_pad
    v128 vpad = VLD [pad_src]
    [pad_dst] = VST vpad

    anyptr rect_src = ADD np, off_n_rect
    anyptr rect_dst = ADD op, off_o_rect
    v128 vrect = VLD [rect_src]
    [rect_dst] = VST vrect

    anyptr clip_dst = ADD op, off_o_clip
    v128 vclip = VLD [cp]
    [clip_dst] = VST vclip

    u8 pans = LD [np + off_n_pans]
    [op + off_o_pans] = ST pans
    i32 sx = LD [np + off_n_sx]
    [op + off_o_sx] = ST sx
    i32 sy = LD [np + off_n_sy]
    [op + off_o_sy] = ST sy

    np = ADD np, n_stride
    cp = ADD cp, 16
    op = ADD op, o_stride
    i = ADD i, 1
    JMP next_node
done:
    RET
}

// Tree::fit's step for the nodes from `from` down to 0 (children follow parents, so reverse
// order is bottom-up). Returns the index of the first node it leaves to layout_tree_t.fit_node,
// or -1 when it has done them all: a wrapping row, an unstacked pair list's width, an aspect
// ratio, or a baseline row with a child aligned to the baseline.
asm layout_fit_span_asm(anyptr nodes, int from, int axis):int {
    i64 i = from
    u32 none = 4294967295 as u32
    u32 exp_mask = 2139095040 as u32
    f32 z0 = 0.0
    f32 big = 3.4e38
    i64 stride = MOV @sizeof(node_t)
    i64 o_style = MOV @offsetof(node_t, style)
    // The axis's fields: X reads widths and left and right edges, Y heights and top and bottom.
    i64 o_edge = MOV @offsetof(edges_t, left)
    i64 o_size = MOV @offsetof(style_t, width)
    i64 o_lmin = MOV @offsetof(style_t, min_width)
    i64 o_lmax = MOV @offsetof(style_t, max_width)
    i64 o_content = MOV @offsetof(node_t, content_w)
    i64 o_len = MOV @offsetof(node_t, rect)
    o_len = ADD o_len, 8
    BEQ axis, 0, axis_set
    o_edge = MOV @offsetof(edges_t, top)
    o_size = MOV @offsetof(style_t, height)
    o_lmin = MOV @offsetof(style_t, min_height)
    o_lmax = MOV @offsetof(style_t, max_height)
    o_content = MOV @offsetof(node_t, content_h)
    o_len = ADD o_len, 4
axis_set:
    i64 o_pad = MOV @offsetof(style_t, padding)
    o_pad = ADD o_pad, o_edge
    i64 o_margin = MOV @offsetof(style_t, margin)
    o_margin = ADD o_margin, o_edge
    i64 off = MUL i, stride
    anyptr np = ADD nodes, off

next_node:
    BLT i, 0, done
    anyptr sp = ADD np, o_style
    u8 dir = LD [sp + @offsetof(style_t, direction)]
    u8 wrap = LD [sp + @offsetof(style_t, wrap)]
    BEQ wrap, 0, not_wrapping
    BEQ dir, 0, done
not_wrapping:
    u8 has_ratio = LD [sp + @offsetof(style_t, has_aspect_ratio)]
    BNE has_ratio, 0, done
    BNE axis, 0, pairs_ok
    u8 pairs = LD [np + @offsetof(node_t, pairs)]
    BEQ pairs, 2, done
pairs_ok:
    // Style::main_gap: gap_x along a row, gap_y down a column, when set.
    f32 gap = LD [sp + @offsetof(style_t, gap)]
    BNE dir, 0, gap_column
    u8 has_gx = LD [sp + @offsetof(style_t, has_gap_x)]
    BEQ has_gx, 0, gap_done
    gap = LD [sp + @offsetof(style_t, gap_x)]
    JMP gap_done
gap_column:
    BNE dir, 1, gap_done
    u8 has_gy = LD [sp + @offsetof(style_t, has_gap_y)]
    BEQ has_gy, 0, gap_done
    gap = LD [sp + @offsetof(style_t, gap_y)]
gap_done:
    // Heights in a row that does not wrap: a baseline row.
    i64 baseline_row = 0
    BEQ axis, 0, baseline_set
    BNE dir, 0, baseline_set
    baseline_row = MOV 1
baseline_set:
    u8 cross = LD [sp + @offsetof(style_t, cross)]
    f32 sum = 0.0
    f32 vmax = 0.0
    f32 min_sum = 0.0
    f32 min_max = 0.0
    i64 count = 0
    u8 shrink = 0 as u8
    u32 child = LD [np + @offsetof(node_t, first)]
next_child:
    BEQ child, none, children_done
    i64 cidx = UEXT child
    i64 coff = MUL cidx, stride
    anyptr cp = ADD nodes, coff
    child = LD [cp + @offsetof(node_t, next)]
    u8 c_float = LD [cp + @offsetof(node_t, has_float)]
    BNE c_float, 0, next_child
    u8 c_pin = LD [cp + @offsetof(node_t, has_pin)]
    BNE c_pin, 0, next_child
    anyptr csp = ADD cp, o_style
    u8 c_abs = LD [csp + @offsetof(style_t, absolute)]
    BNE c_abs, 0, next_child
    BEQ baseline_row, 0, not_baseline
    u8 c_align = MOV cross
    u8 c_has_self = LD [csp + @offsetof(style_t, has_align_self)]
    BEQ c_has_self, 0, align_set
    c_align = LD [csp + @offsetof(style_t, align_self)]
align_set:
    BEQ c_align, 5, done
not_baseline:
    anyptr cm = ADD csp, o_margin
    f32 m0 = LD [cm]
    f32 m1 = LD [cm + 4]
    f32 c_size = LD [cp + o_len]
    c_size = FADD c_size, m0
    c_size = FADD c_size, m1
    sum = FADD sum, c_size
    FBLE c_size, vmax, max_ok
    vmax = MOV c_size
max_ok:
    count = ADD count, 1
    BNE axis, 0, next_child
    f32 c_min = LD [cp + @offsetof(node_t, min_w)]
    c_min = FADD c_min, m0
    c_min = FADD c_min, m1
    min_sum = FADD min_sum, c_min
    FBLE c_min, min_max, min_ok
    min_max = MOV c_min
min_ok:
    u8 c_shrink = LD [cp + @offsetof(node_t, shrink)]
    shrink = OR shrink, c_shrink
    JMP next_child

children_done:
    f32 gaps = 0.0
    BLE count, 1, gaps_done
    i64 between = SUB count, 1
    f32 f_between = SITOF between
    gaps = FMUL gap, f_between
gaps_done:
    f32 inner = LD [np + o_content]
    f32 min_inner = MOV inner
    BNE count, 0, has_children
    u8 n_shrink = LD [np + @offsetof(node_t, shrink)]
    BEQ n_shrink, 0, inner_done
    min_inner = LD [np + @offsetof(node_t, min_content)]
    JMP inner_done
has_children:
    // A clipping container scrolls and ignores content size, except up to a max size.
    i64 dir64 = UEXT dir
    u8 clip = LD [sp + @offsetof(style_t, clip)]
    BEQ clip, 0, not_scrolling
    BEQ dir64, axis, clip_axis
    u8 both = LD [np + @offsetof(node_t, both_axes)]
    BEQ both, 0, not_scrolling
clip_axis:
    f32 clip_max = LD [sp + o_lmax]
    FBGE clip_max, big, scrolling
    JMP not_scrolling
scrolling:
    inner = MOV z0
    min_inner = MOV z0
    JMP inner_done
not_scrolling:
    BNE dir64, axis, across
    inner = FADD sum, gaps
    min_inner = FADD min_sum, gaps
    JMP inner_done
across:
    inner = MOV z0
    FBLE vmax, inner, across_done
    inner = MOV vmax
across_done:
    min_inner = MOV min_max
inner_done:
    u8 yields = LD [np + @offsetof(node_t, yields)]
    BEQ yields, 0, yields_done
    min_inner = MOV z0
    shrink = MOV 1 as u8
yields_done:
    anyptr pp = ADD sp, o_pad
    f32 pad = LD [pp]
    f32 pad1 = LD [pp + 4]
    pad = FADD pad, pad1
    f32 lim_min = LD [sp + o_lmin]
    f32 lim_max = LD [sp + o_lmax]
    anyptr szp = ADD sp, o_size
    u8 kind = LD [szp]
    u8 has_fixed = 0 as u8
    f32 n_size = FADD inner, pad
    BNE kind, 2, size_set
    has_fixed = MOV 1 as u8
    n_size = LD [szp + @offsetof(sizing_t, value)]
size_set:
    // layout.rs clamp: a size that is not a number counts as none. By the exponent bits, as a
    // float compare takes NaN for less on one target and not on another.
    [np + o_len] = ST n_size
    u32 n_bits = LD [np + o_len]
    n_bits = AND n_bits, 0x7f800000
    BNE n_bits, exp_mask, size_finite
    n_size = MOV z0
size_finite:
    FBLE n_size, lim_max, below_max
    n_size = MOV lim_max
below_max:
    FBLE lim_min, n_size, above_min
    n_size = MOV lim_min
above_min:
    [np + o_len] = ST n_size
    BNE axis, 0, node_done
    f32 n_min = MOV n_size
    BNE has_fixed, 0, min_set
    n_min = FADD min_inner, pad
    [np + @offsetof(node_t, min_w)] = ST n_min
    u32 m_bits = LD [np + @offsetof(node_t, min_w)]
    m_bits = AND m_bits, 0x7f800000
    BNE m_bits, exp_mask, min_finite
    n_min = MOV z0
min_finite:
    FBLE n_min, lim_max, min_below_max
    n_min = MOV lim_max
min_below_max:
    FBLE lim_min, n_min, min_set
    n_min = MOV lim_min
min_set:
    [np + @offsetof(node_t, min_w)] = ST n_min
    u8 n_shrinks = 0 as u8
    BNE has_fixed, 0, shrink_set
    BNE shrink, 0, shrinks
    BNE count, 0, shrink_set
    u8 was = LD [np + @offsetof(node_t, shrink)]
    BEQ was, 0, shrink_set
shrinks:
    n_shrinks = MOV 1 as u8
shrink_set:
    [np + @offsetof(node_t, shrink)] = ST n_shrinks
node_done:
    i = SUB i, 1
    np = SUB np, stride
    JMP next_node
done:
    RET i
}

// Tree::grow's step for the nodes from `from` up to `count`. Returns `count` when it has done
// them all, or the index of the node it stopped at: a row or column whose growing children
// share what is left (pending holds avail and weight for layout_tree_t.share), or a node it
// leaves to layout_tree_t.grow_node: a pair list's width, or a child that is absolute or floats.
// grow_node does that node again from its first child; what this scan wrote to the children
// before it is what grow_node writes again (a shrinking child's size is clamped to itself).
asm layout_grow_span_asm(anyptr nodes, int from, int count, int axis, anyptr pending):int {
    i64 i = from
    u32 none = 4294967295 as u32
    u32 exp_mask = 2139095040 as u32
    f32 z0 = 0.0
    u8 z8 = 0 as u8
    u8 one8 = 1 as u8
    i64 stride = MOV @sizeof(node_t)
    i64 o_style = MOV @offsetof(node_t, style)
    // The axis's fields: X reads widths and left and right edges, Y heights and top and bottom.
    i64 o_edge = MOV @offsetof(edges_t, left)
    i64 o_size = MOV @offsetof(style_t, width)
    i64 o_lmin = MOV @offsetof(style_t, min_width)
    i64 o_lmax = MOV @offsetof(style_t, max_width)
    i64 o_len = MOV @offsetof(node_t, rect)
    o_len = ADD o_len, 8
    BEQ axis, 0, axis_set
    o_edge = MOV @offsetof(edges_t, top)
    o_size = MOV @offsetof(style_t, height)
    o_lmin = MOV @offsetof(style_t, min_height)
    o_lmax = MOV @offsetof(style_t, max_height)
    o_len = ADD o_len, 4
axis_set:
    i64 o_pad = MOV @offsetof(style_t, padding)
    o_pad = ADD o_pad, o_edge
    i64 o_margin = MOV @offsetof(style_t, margin)
    o_margin = ADD o_margin, o_edge
    i64 off = MUL i, stride
    anyptr np = ADD nodes, off

next_node:
    BGE i, count, done
    u32 first = LD [np + @offsetof(node_t, first)]
    BEQ first, none, node_done
    anyptr sp = ADD np, o_style
    anyptr pp = ADD sp, o_pad
    f32 pad = LD [pp]
    f32 pad1 = LD [pp + 4]
    pad = FADD pad, pad1
    f32 length = LD [np + o_len]
    f32 inner = FSUB length, pad
    FBLE z0, inner, inner_ok
    inner = MOV z0
inner_ok:
    BNE axis, 0, pairs_ok
    u8 pairs = LD [np + @offsetof(node_t, pairs)]
    BEQ pairs, 0, pairs_ok
    BEQ pairs, 3, node_done
    JMP done
pairs_ok:
    u8 dir = LD [sp + @offsetof(style_t, direction)]
    i64 dir64 = UEXT dir
    i64 along = 0
    BNE dir64, axis, along_set
    along = MOV 1
along_set:
    // Style::main_gap: gap_x along a row, gap_y down a column, when set.
    f32 gap = LD [sp + @offsetof(style_t, gap)]
    BNE dir, 0, gap_column
    u8 has_gx = LD [sp + @offsetof(style_t, has_gap_x)]
    BEQ has_gx, 0, gap_done
    gap = LD [sp + @offsetof(style_t, gap_x)]
    JMP gap_done
gap_column:
    BNE dir, 1, gap_done
    u8 has_gy = LD [sp + @offsetof(style_t, has_gap_y)]
    BEQ has_gy, 0, gap_done
    gap = LD [sp + @offsetof(style_t, gap_y)]
gap_done:
    i64 wraps = 0
    u8 wrap = LD [sp + @offsetof(style_t, wrap)]
    BEQ wrap, 0, wraps_set
    BNE dir, 0, wraps_set
    // A wrapping row breaks its lines in layout_tree_t.grow_node (Tree::break_lines and
    // stretch_lines), before this scan writes to it.
    JMP done
wraps_set:
    // A fitting child across a stack lines up by justify on X, else by align.
    i64 by_justify = 0
    u8 align = LD [sp + @offsetof(style_t, cross)]
    BNE dir, 2, align_set
    BNE axis, 0, align_set
    by_justify = MOV 1
    align = LD [sp + @offsetof(style_t, main)]
align_set:
    f32 fixed = 0.0
    f32 weight = 0.0
    i64 n_kids = 0
    u32 child = MOV first
next_child:
    BEQ child, none, children_done
    i64 cidx = UEXT child
    i64 coff = MUL cidx, stride
    anyptr cp = ADD nodes, coff
    child = LD [cp + @offsetof(node_t, next)]
    u8 c_pin = LD [cp + @offsetof(node_t, has_pin)]
    BNE c_pin, 0, next_child
    anyptr csp = ADD cp, o_style
    u8 c_abs = LD [csp + @offsetof(style_t, absolute)]
    BNE c_abs, 0, done
    u8 c_float = LD [cp + @offsetof(node_t, has_float)]
    BNE c_float, 0, done
    anyptr szp = ADD csp, o_size
    u8 s_kind = LD [szp]
    f32 s_val = LD [szp + @offsetof(sizing_t, value)]
    anyptr cm = ADD csp, o_margin
    f32 m0 = LD [cm]
    f32 m1 = LD [cm + 4]
    f32 c_len = LD [cp + o_len]
    [cp + @offsetof(node_t, frozen)] = ST z8
    u8 shrinks = 0 as u8
    BNE axis, 0, shrinks_set
    shrinks = LD [cp + @offsetof(node_t, shrink)]
shrinks_set:
    f32 room = FSUB inner, m0
    room = FSUB room, m1
    f32 new_size = MOV room
    BEQ s_kind, 3, percent
    BEQ s_kind, 1, growing
    BNE s_kind, 0, size_done
    BNE along, 0, size_done
    BNE wraps, 0, fit_wraps
    u8 c_align = MOV align
    BEQ by_justify, 0, by_align
    u8 has_js = LD [csp + @offsetof(style_t, has_justify_self)]
    BEQ has_js, 0, aligned
    c_align = LD [csp + @offsetof(style_t, justify_self)]
    JMP aligned
by_align:
    u8 has_as = LD [csp + @offsetof(style_t, has_align_self)]
    BEQ has_as, 0, aligned
    c_align = LD [csp + @offsetof(style_t, align_self)]
aligned:
    BEQ c_align, 4, set_size
fit_wraps:
    BEQ shrinks, 0, size_done
    new_size = MOV c_len
    FBLE new_size, room, below_room
    new_size = MOV room
below_room:
    f32 c_min_w = LD [cp + @offsetof(node_t, min_w)]
    FBLE c_min_w, new_size, set_size
    new_size = MOV c_min_w
    JMP set_size
percent:
    new_size = FMUL inner, s_val
    JMP set_size
growing:
    BNE along, 0, size_done
    BNE wraps, 0, size_done
set_size:
    // layout.rs clamp: a size that is not a number counts as none (by its exponent bits).
    [cp + o_len] = ST new_size
    u32 g_bits = LD [cp + o_len]
    g_bits = AND g_bits, 0x7f800000
    BNE g_bits, exp_mask, size_finite
    new_size = MOV z0
size_finite:
    f32 c_max = LD [csp + o_lmax]
    FBLE new_size, c_max, below_max
    new_size = MOV c_max
below_max:
    f32 c_lim = LD [csp + o_lmin]
    FBLE c_lim, new_size, above_min
    new_size = MOV c_lim
above_min:
    [cp + o_len] = ST new_size
    c_len = MOV new_size
size_done:
    BNE s_kind, 1, add_fixed
    BEQ along, 0, add_fixed
    FBLE s_val, z0, add_fixed
    weight = FADD weight, s_val
    JMP add_margins
add_fixed:
    fixed = FADD fixed, c_len
add_margins:
    f32 margins = FADD m0, m1
    fixed = FADD fixed, margins
    n_kids = ADD n_kids, 1
    JMP next_child

children_done:
    BNE wraps, 0, node_done
    BEQ along, 0, node_done
    f32 gaps = 0.0
    BLE n_kids, 1, gaps_done
    i64 between = SUB n_kids, 1
    f32 f_between = SITOF between
    gaps = FMUL gap, f_between
gaps_done:
    f32 row_room = FSUB inner, gaps
    FBLE weight, z0, no_share
    f32 avail = FSUB inner, fixed
    avail = FSUB avail, gaps
    [pending + @offsetof(layout_share_t, avail)] = ST avail
    [pending + @offsetof(layout_share_t, weight)] = ST weight
    [pending + @offsetof(layout_share_t, room)] = ST row_room
    [pending + @offsetof(layout_share_t, share)] = ST one8
    RET i
no_share:
    // Tree::shrink_overflow for a row that does not clip: without growing children, `fixed` is
    // the width its children take. One that may overflow, within a margin for the order of the
    // sums, goes to layout_tree_t.grow_node, which narrows it as layout.rs does.
    BNE axis, 0, node_done
    u8 clips = LD [sp + @offsetof(style_t, clip)]
    BNE clips, 0, node_done
    f32 fit_slack = 0.0625
    f32 fit_room = FSUB row_room, fit_slack
    FBLE fixed, fit_room, node_done
    JMP done
node_done:
    i = ADD i, 1
    np = ADD np, stride
    JMP next_node
done:
    RET i
}

// Tree::place's step for the nodes from `from` up to `count`: each row's or column's children
// go one after another along it, aligned across it. Returns `count` when it has done them all,
// or the index of the first node it leaves to layout_tree_t.place_node, before writing to it:
// a stack, a wrapping row, a child that floats, is pinned or absolute, or a row with a child
// aligned to the baseline.
asm layout_place_span_asm(anyptr nodes, anyptr drawn, int from, int count, f32 inv_scale):int {
    i64 i = from
    u32 none = 4294967295 as u32
    f32 z0 = 0.0
    f32 half = 0.5
    i64 stride = MOV @sizeof(node_t)
    i64 o_style = MOV @offsetof(node_t, style)
    i64 o_rect = MOV @offsetof(node_t, rect)
    i64 off = MUL i, stride
    anyptr np = ADD nodes, off

next_node:
    BGE i, count, done
    u32 first = LD [np + @offsetof(node_t, first)]
    BEQ first, none, node_done
    anyptr sp = ADD np, o_style
    u8 dir = LD [sp + @offsetof(style_t, direction)]
    BEQ dir, 2, done
    u8 wrap = LD [sp + @offsetof(style_t, wrap)]
    BEQ wrap, 0, not_wrapping
    BEQ dir, 0, done
not_wrapping:
    i64 d_off = SHL i, 4
    anyptr dp = ADD drawn, d_off
    f32 rx = LD [dp]
    f32 ry = LD [dp + 4]
    i32 shift_x = LD [dp + 8]
    i32 shift_y = LD [dp + 12]
    anyptr rp = ADD np, o_rect
    f32 rw = LD [rp + 8]
    f32 rh = LD [rp + 12]
    anyptr pp = ADD sp, @offsetof(style_t, padding)
    f32 pl = LD [pp + @offsetof(edges_t, left)]
    f32 pr = LD [pp + @offsetof(edges_t, right)]
    f32 pt = LD [pp + @offsetof(edges_t, top)]
    f32 pb = LD [pp + @offsetof(edges_t, bottom)]
    f32 inner_x = FADD rx, pl
    f32 inner_y = FADD ry, pt
    f32 inner_w = FSUB rw, pl
    inner_w = FSUB inner_w, pr
    FBLE z0, inner_w, inner_w_ok
    inner_w = MOV z0
inner_w_ok:
    f32 inner_h = FSUB rh, pt
    inner_h = FSUB inner_h, pb
    FBLE z0, inner_h, inner_h_ok
    inner_h = MOV z0
inner_h_ok:
    // A column runs down; a row runs across.
    f32 main_start = MOV inner_y
    f32 main_len = MOV inner_h
    f32 cross_start0 = MOV inner_x
    f32 cross_len = MOV inner_w
    BNE dir, 0, axes_set
    main_start = MOV inner_x
    main_len = MOV inner_w
    cross_start0 = MOV inner_y
    cross_len = MOV inner_h
axes_set:
    f32 gap = LD [sp + @offsetof(style_t, gap)]
    BNE dir, 0, gap_column
    u8 has_gx = LD [sp + @offsetof(style_t, has_gap_x)]
    BEQ has_gx, 0, gap_done
    gap = LD [sp + @offsetof(style_t, gap_x)]
    JMP gap_done
gap_column:
    u8 has_gy = LD [sp + @offsetof(style_t, has_gap_y)]
    BEQ has_gy, 0, gap_done
    gap = LD [sp + @offsetof(style_t, gap_y)]
gap_done:
    u8 cross = LD [sp + @offsetof(style_t, cross)]

    // How much of the main axis the children use, and the widest across.
    f32 used = 0.0
    f32 widest = 0.0
    i64 n_kids = 0
    u32 child = MOV first
measure_child:
    BEQ child, none, measured
    i64 cidx = UEXT child
    i64 coff = MUL cidx, stride
    anyptr cp = ADD nodes, coff
    child = LD [cp + @offsetof(node_t, next)]
    u8 c_float = LD [cp + @offsetof(node_t, has_float)]
    BNE c_float, 0, done
    u8 c_pin = LD [cp + @offsetof(node_t, has_pin)]
    BNE c_pin, 0, done
    anyptr csp = ADD cp, o_style
    u8 c_abs = LD [csp + @offsetof(style_t, absolute)]
    BNE c_abs, 0, done
    anyptr cmp = ADD csp, @offsetof(style_t, margin)
    anyptr crp = ADD cp, o_rect
    f32 ox = LD [crp + 8]
    f32 ml = LD [cmp + @offsetof(edges_t, left)]
    ox = FADD ox, ml
    f32 mr = LD [cmp + @offsetof(edges_t, right)]
    ox = FADD ox, mr
    f32 oy = LD [crp + 12]
    f32 mt = LD [cmp + @offsetof(edges_t, top)]
    oy = FADD oy, mt
    f32 mb = LD [cmp + @offsetof(edges_t, bottom)]
    oy = FADD oy, mb
    BNE dir, 0, measure_column
    used = FADD used, ox
    FBLE oy, widest, row_widest
    widest = MOV oy
row_widest:
    u8 c_align = MOV cross
    u8 c_has_self = LD [csp + @offsetof(style_t, has_align_self)]
    BEQ c_has_self, 0, row_aligned
    c_align = LD [csp + @offsetof(style_t, align_self)]
row_aligned:
    BEQ c_align, 5, done
    JMP counted
measure_column:
    used = FADD used, oy
    FBLE ox, widest, counted
    widest = MOV ox
counted:
    n_kids = ADD n_kids, 1
    JMP measure_child

measured:
    BLE n_kids, 1, gaps_done
    i64 between = SUB n_kids, 1
    f32 f_between = SITOF between
    f32 gaps = FMUL gap, f_between
    used = FADD used, gaps
gaps_done:
    f32 room_left = FSUB main_len, used
    FBLE z0, room_left, free_ok
    room_left = MOV z0
free_ok:
    u8 main_al = LD [sp + @offsetof(style_t, main)]
    f32 f_kids = SITOF n_kids
    i64 kids_more = ADD n_kids, 1
    f32 f_kids_more = SITOF kids_more
    // Room added after each child: between, around or evenly.
    f32 extra = 0.0
    BNE main_al, 3, not_between
    BLE n_kids, 1, extra_done
    i64 kids_less = SUB n_kids, 1
    f32 f_kids_less = SITOF kids_less
    extra = FDIV room_left, f_kids_less
    JMP extra_done
not_between:
    BLE n_kids, 0, extra_done
    BNE main_al, 6, not_around
    extra = FDIV room_left, f_kids
    JMP extra_done
not_around:
    BNE main_al, 7, extra_done
    extra = FDIV room_left, f_kids_more
extra_done:
    // Room before the first child.
    f32 main_off = 0.0
    BNE main_al, 1, not_center
    main_off = FMUL room_left, half
    JMP off_done
not_center:
    BNE main_al, 2, not_end
    main_off = MOV room_left
    JMP off_done
not_end:
    BLE n_kids, 0, off_done
    BNE main_al, 6, not_around_off
    i64 kids_twice = ADD n_kids, n_kids
    f32 f_kids_twice = SITOF kids_twice
    main_off = FDIV room_left, f_kids_twice
    JMP off_done
not_around_off:
    BNE main_al, 7, off_done
    main_off = FDIV room_left, f_kids_more
off_done:
    // A scrolled node moves its children by whole blocks here and by the rest when drawn.
    i32 bx = 0 as i32
    i32 by = 0 as i32
    i32 scrolled_x = MOV shift_x
    i32 scrolled_y = MOV shift_y
    i32 sx = LD [np + @offsetof(node_t, scroll_x)]
    i32 sy = LD [np + @offsetof(node_t, scroll_y)]
    BNE sx, 0, scrolled
    BEQ sy, 0, blocks_set
scrolled:
    i32 block = 65536 as i32
    i32 rem_x = SREM sx, block
    BGE rem_x, 0, rem_x_ok
    rem_x = ADD rem_x, block
rem_x_ok:
    bx = SUB sx, rem_x
    i32 rem_y = SREM sy, block
    BGE rem_y, 0, rem_y_ok
    rem_y = ADD rem_y, block
rem_y_ok:
    by = SUB sy, rem_y
    i32 rest_x = SUB sx, bx
    scrolled_x = SUB shift_x, rest_x
    i32 rest_y = SUB sy, by
    scrolled_y = SUB shift_y, rest_y
blocks_set:
    i32 main_blocks = MOV by
    i32 cross_blocks = MOV bx
    BNE dir, 0, blocks_axes
    main_blocks = MOV bx
    cross_blocks = MOV by
blocks_axes:
    i64 mb64 = SEXT main_blocks
    f32 f_main_blocks = SITOF mb64
    f_main_blocks = FMUL f_main_blocks, inv_scale
    f32 cursor = FADD main_start, main_off
    cursor = FSUB cursor, f_main_blocks
    i64 cb64 = SEXT cross_blocks
    f32 f_cross_blocks = SITOF cb64
    f_cross_blocks = FMUL f_cross_blocks, inv_scale
    f32 cross_start = FSUB cross_start0, f_cross_blocks
    BEQ n_kids, 0, extents_done
    f32 ext_w = MOV widest
    f32 ext_h = MOV used
    BNE dir, 0, extents_set
    ext_w = MOV used
    ext_h = MOV widest
extents_set:
    [np + @offsetof(node_t, extent_w)] = ST ext_w
    [np + @offsetof(node_t, extent_h)] = ST ext_h
extents_done:
    i64 scx64 = SEXT scrolled_x
    f32 sx_f = SITOF scx64
    sx_f = FMUL sx_f, inv_scale
    i64 scy64 = SEXT scrolled_y
    f32 sy_f = SITOF scy64
    sy_f = FMUL sy_f, inv_scale
    f32 step_extra = FADD gap, extra

    // Each child after the one before, aligned across.
    child = MOV first
place_child:
    BEQ child, none, node_done
    i64 pidx = UEXT child
    i64 poff = MUL pidx, stride
    anyptr pcp = ADD nodes, poff
    i64 pd_off = SHL pidx, 4
    anyptr cd = ADD drawn, pd_off
    child = LD [pcp + @offsetof(node_t, next)]
    anyptr pcsp = ADD pcp, o_style
    anyptr pcmp = ADD pcsp, @offsetof(style_t, margin)
    anyptr pcrp = ADD pcp, o_rect
    f32 m0 = LD [pcmp + @offsetof(edges_t, top)]
    f32 m1 = LD [pcmp + @offsetof(edges_t, bottom)]
    f32 cm0 = LD [pcmp + @offsetof(edges_t, left)]
    f32 cm1 = LD [pcmp + @offsetof(edges_t, right)]
    f32 len_main = LD [pcrp + 12]
    f32 csize = LD [pcrp + 8]
    BNE dir, 0, child_axes
    m0 = LD [pcmp + @offsetof(edges_t, left)]
    m1 = LD [pcmp + @offsetof(edges_t, right)]
    cm0 = LD [pcmp + @offsetof(edges_t, top)]
    cm1 = LD [pcmp + @offsetof(edges_t, bottom)]
    len_main = LD [pcrp + 8]
    csize = LD [pcrp + 12]
child_axes:
    u8 align = MOV cross
    u8 p_has_self = LD [pcsp + @offsetof(style_t, has_align_self)]
    BEQ p_has_self, 0, child_aligned
    align = LD [pcsp + @offsetof(style_t, align_self)]
child_aligned:
    f32 taken = FADD csize, cm0
    taken = FADD taken, cm1
    f32 cf = FSUB cross_len, taken
    FBLE z0, cf, cf_ok
    cf = MOV z0
cf_ok:
    f32 c_off = 0.0
    BNE align, 1, not_cross_center
    c_off = FMUL cf, half
    JMP cross_off_done
not_cross_center:
    BNE align, 2, cross_off_done
    c_off = MOV cf
cross_off_done:
    f32 at_cross = FADD cross_start, cm0
    at_cross = FADD at_cross, c_off
    f32 at_main = FADD cursor, m0
    f32 off_x = LD [pcsp + @offsetof(style_t, offset_x)]
    f32 off_y = LD [pcsp + @offsetof(style_t, offset_y)]
    f32 atx = FADD at_cross, off_x
    f32 aty = FADD at_main, off_y
    BNE dir, 0, at_set
    atx = FADD at_main, off_x
    aty = FADD at_cross, off_y
at_set:
    [cd] = ST atx
    [cd + 4] = ST aty
    [cd + 8] = ST scrolled_x
    [cd + 12] = ST scrolled_y
    f32 px = FADD atx, sx_f
    f32 py = FADD aty, sy_f
    [pcrp] = ST px
    [pcrp + 4] = ST py
    f32 step = FADD m0, len_main
    step = FADD step, m1
    step = FADD step, step_extra
    cursor = FADD cursor, step
    JMP place_child

node_done:
    i = ADD i, 1
    np = ADD np, stride
    JMP next_node
done:
    RET i
}

// Tree::share for node `node`: its growing children share `avail_in` by weight. A child its
// limits hold back keeps its limit and leaves the share to the rest, round by round.
asm layout_share_asm(anyptr nodes, int node, int axis, f32 avail_in, f32 weight_in) {
    f32 avail = MOV avail_in
    f32 weight = MOV weight_in
    u32 none = 4294967295 as u32
    f32 z0 = 0.0
    f32 big = 3.4028235e38
    f32 nbig = FNEG big
    i64 stride = MOV @sizeof(node_t)
    i64 o_style = MOV @offsetof(node_t, style)
    i64 o_size = MOV @offsetof(style_t, width)
    i64 o_lmin = MOV @offsetof(style_t, min_width)
    i64 o_lmax = MOV @offsetof(style_t, max_width)
    i64 o_len = MOV @offsetof(node_t, rect)
    o_len = ADD o_len, 8
    BEQ axis, 0, axis_set
    o_size = MOV @offsetof(style_t, height)
    o_lmin = MOV @offsetof(style_t, min_height)
    o_lmax = MOV @offsetof(style_t, max_height)
    o_len = ADD o_len, 4
axis_set:
    i64 off = MUL node, stride
    anyptr np = ADD nodes, off
    u32 first = LD [np + @offsetof(node_t, first)]

next_round:
    FBLE weight, z0, rounds_done
    f32 share = FDIV avail, weight
    // How far the limits move the children from their shares.
    f32 excess = 0.0
    u32 child = MOV first
excess_child:
    BEQ child, none, excess_done
    i64 cidx = UEXT child
    i64 coff = MUL cidx, stride
    anyptr cp = ADD nodes, coff
    child = LD [cp + @offsetof(node_t, next)]
    anyptr csp = ADD cp, o_style
    anyptr szp = ADD csp, o_size
    u8 kind = LD [szp]
    BNE kind, 1, excess_child
    f32 g = LD [szp + @offsetof(sizing_t, value)]
    FBLE g, z0, excess_child
    u8 frozen = LD [cp + @offsetof(node_t, frozen)]
    BNE frozen, 0, excess_child
    u8 c_float = LD [cp + @offsetof(node_t, has_float)]
    BNE c_float, 0, excess_child
    u8 c_pin = LD [cp + @offsetof(node_t, has_pin)]
    BNE c_pin, 0, excess_child
    u8 c_abs = LD [csp + @offsetof(style_t, absolute)]
    BNE c_abs, 0, excess_child
    f32 target = FMUL share, g
    f32 c_floor = LD [cp + o_len]
    BNE axis, 0, floor_set
    u8 c_shrink = LD [cp + @offsetof(node_t, shrink)]
    BEQ c_shrink, 0, floor_set
    c_floor = LD [cp + @offsetof(node_t, min_w)]
floor_set:
    f32 bounded = MOV target
    f32 c_max = LD [csp + o_lmax]
    FBLE bounded, c_max, below_max
    bounded = MOV c_max
below_max:
    FBLE c_floor, bounded, above_floor
    bounded = MOV c_floor
above_floor:
    f32 moved = FSUB bounded, target
    excess = FADD excess, moved
    JMP excess_child
excess_done:
    FBEQ excess, z0, rounds_done
    FBNE excess, excess, rounds_done
    FBGT excess, big, rounds_done
    FBGT nbig, excess, rounds_done
    // The children moved the way the excess goes keep their bound sizes, out of the share.
    child = MOV first
freeze_child:
    BEQ child, none, next_round
    i64 fidx = UEXT child
    i64 foff = MUL fidx, stride
    anyptr fp = ADD nodes, foff
    child = LD [fp + @offsetof(node_t, next)]
    anyptr fsp = ADD fp, o_style
    anyptr fszp = ADD fsp, o_size
    u8 f_kind = LD [fszp]
    BNE f_kind, 1, freeze_child
    f32 fg = LD [fszp + @offsetof(sizing_t, value)]
    FBLE fg, z0, freeze_child
    u8 f_frozen = LD [fp + @offsetof(node_t, frozen)]
    BNE f_frozen, 0, freeze_child
    u8 f_float = LD [fp + @offsetof(node_t, has_float)]
    BNE f_float, 0, freeze_child
    u8 f_pin = LD [fp + @offsetof(node_t, has_pin)]
    BNE f_pin, 0, freeze_child
    u8 f_abs = LD [fsp + @offsetof(style_t, absolute)]
    BNE f_abs, 0, freeze_child
    f32 f_target = FMUL share, fg
    f32 f_floor = LD [fp + o_len]
    BNE axis, 0, f_floor_set
    u8 f_shrink = LD [fp + @offsetof(node_t, shrink)]
    BEQ f_shrink, 0, f_floor_set
    f_floor = LD [fp + @offsetof(node_t, min_w)]
f_floor_set:
    f32 f_size = MOV f_target
    f32 f_max = LD [fsp + o_lmax]
    FBLE f_size, f_max, f_below_max
    f_size = MOV f_max
f_below_max:
    FBLE f_floor, f_size, f_above_floor
    f_size = MOV f_floor
f_above_floor:
    f32 violation = FSUB f_size, f_target
    FBGT excess, z0, grew
    FBGT z0, excess, shrank
    JMP freeze_child
grew:
    FBGT violation, z0, freeze
    JMP freeze_child
shrank:
    FBGT z0, violation, freeze
    JMP freeze_child
freeze:
    u8 one8 = 1 as u8
    [fp + @offsetof(node_t, frozen)] = ST one8
    [fp + o_len] = ST f_size
    avail = FSUB avail, f_size
    weight = FSUB weight, fg
    JMP freeze_child

rounds_done:
    FBGE z0, weight, done
    f32 even = MOV avail
    FBLE z0, even, even_ok
    even = MOV z0
even_ok:
    even = FDIV even, weight
    child = MOV first
size_child:
    BEQ child, none, done
    i64 sidx = UEXT child
    i64 soff = MUL sidx, stride
    anyptr sp = ADD nodes, soff
    child = LD [sp + @offsetof(node_t, next)]
    anyptr ssp = ADD sp, o_style
    anyptr sszp = ADD ssp, o_size
    u8 s_kind = LD [sszp]
    BNE s_kind, 1, size_child
    f32 sg = LD [sszp + @offsetof(sizing_t, value)]
    FBLE sg, z0, size_child
    u8 s_frozen = LD [sp + @offsetof(node_t, frozen)]
    BNE s_frozen, 0, size_child
    u8 s_float = LD [sp + @offsetof(node_t, has_float)]
    BNE s_float, 0, size_child
    u8 s_pin = LD [sp + @offsetof(node_t, has_pin)]
    BNE s_pin, 0, size_child
    u8 s_abs = LD [ssp + @offsetof(style_t, absolute)]
    BNE s_abs, 0, size_child
    // Style::clamp_size: a size that is not finite is 0, then the limits hold it.
    f32 x = FMUL even, sg
    FBNE x, x, not_finite
    FBGT x, big, not_finite
    FBGT nbig, x, not_finite
    JMP finite
not_finite:
    x = MOV z0
finite:
    f32 s_max = LD [ssp + o_lmax]
    FBLE x, s_max, s_below_max
    x = MOV s_max
s_below_max:
    f32 s_min = LD [ssp + o_lmin]
    FBLE s_min, x, s_above_min
    x = MOV s_min
s_above_min:
    [sp + o_len] = ST x
    JMP size_child
done:
    RET
}

// Compares `count` rows of `a` and `b`, `stride` bytes apart, by their first `bytes` (at least 16). Returns the first
// row that differs, or `count`. `scratch` is 16 bytes of the caller's.
asm rows_alike_asm(anyptr a, anyptr b, int stride, int bytes, int count, anyptr scratch):int {
    i64 row = 0
    i64 blocks = SHR bytes, 6
    blocks = SHL blocks, 6
    i64 last = SUB bytes, 16
next_row:
    BGE row, count, done
    u32x4 all = VLD [a + last]
    u32x4 other = VLD [b + last]
    all = VXOR all, other
    i64 at = 0
block:
    BGE at, blocks, tail
    anyptr p = ADD a, at
    anyptr q = ADD b, at
    u32x4 a0 = VLD [p]
    u32x4 b0 = VLD [q]
    u32x4 a1 = VLD [p + 16]
    u32x4 b1 = VLD [q + 16]
    u32x4 a2 = VLD [p + 32]
    u32x4 b2 = VLD [q + 32]
    u32x4 a3 = VLD [p + 48]
    u32x4 b3 = VLD [q + 48]
    a0 = VXOR a0, b0
    a1 = VXOR a1, b1
    a2 = VXOR a2, b2
    a3 = VXOR a3, b3
    a0 = VOR a0, a1
    a2 = VOR a2, a3
    all = VOR all, a0
    all = VOR all, a2
    at = ADD at, 64
    JMP block
tail:
    BGE at, last, decide
    a0 = VLD [a + at]
    b0 = VLD [b + at]
    a0 = VXOR a0, b0
    all = VOR all, a0
    at = ADD at, 16
    JMP tail
decide:
    [scratch] = VST all
    i64 low = LD [scratch]
    i64 high = LD [scratch + 8]
    low = OR low, high
    BNE low, 0, done
    a = ADD a, stride
    b = ADD b, stride
    row = ADD row, 1
    JMP next_row
done:
    RET row
}
