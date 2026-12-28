mod core

import cpui.render as render

// paint_ui_software_direct's walk over the nodes of one layer, as paint.rs paint_range walks them: a node of another
// layer, a transparent node and a node that paints nothing within its clip are passed over in one asm loop, each
// reach worked out by damage_reach_asm as context_damage_reach_in does.
pub type paint_scan_t = struct {
    anyptr nodes
    anyptr elements
    // the nodes' layout_drawn_t, or 0 when there are none
    anyptr drawn
    anyptr clips
    anyptr layers
    anyptr opacities
    int count
    int drawn_len
    f32 scale
    u32 layer
    // 1 when there is one layer: a clipped node that paints nothing hides its subtree, and so does a transparent one
    int skip_subtree
    // what the returned node paints within its clip, Context::reach(i, 0), unless slow is 1
    render.rect_t seen
    // 1 when the returned node's reach is context_damage_reach_slow's to work out
    int slow
}

// The first node from `from` on the scan's layer that is not transparent and paints something within its clip, or
// whose reach is left to context_damage_reach_slow; `count` when there is none.
pub asm paint_scan_next(anyptr s, int from):int {
    f32 z0 = 0.0
    f32 pad = 0.0
    anyptr nodes = LD [s + @offsetof(paint_scan_t, nodes)]
    anyptr elems = LD [s + @offsetof(paint_scan_t, elements)]
    anyptr drawn = LD [s + @offsetof(paint_scan_t, drawn)]
    anyptr clips = LD [s + @offsetof(paint_scan_t, clips)]
    anyptr layers = LD [s + @offsetof(paint_scan_t, layers)]
    anyptr opac = LD [s + @offsetof(paint_scan_t, opacities)]
    i64 n = LD [s + @offsetof(paint_scan_t, count)]
    i64 dlen = LD [s + @offsetof(paint_scan_t, drawn_len)]
    f32 scale = LD [s + @offsetof(paint_scan_t, scale)]
    u32 layer = LD [s + @offsetof(paint_scan_t, layer)]
    i64 skip = LD [s + @offsetof(paint_scan_t, skip_subtree)]
    anyptr out = ADD s, @offsetof(paint_scan_t, seen)
    i64 i = MOV from
next:
    BGE i, n, done
    i64 off4 = SHL i, 2
    anyptr lp = ADD layers, off4
    u32 l = LD [lp]
    BNE l, layer, step
    i64 noff = MUL i, @sizeof(node_t)
    anyptr np = ADD nodes, noff
    anyptr op = ADD opac, off4
    f32 o = LD [op]
    // opacity <= 0: nothing shows
    FBGE z0, o, transparent
    i64 eoff = MUL i, @sizeof(ui_core_content_t)
    anyptr ep = ADD elems, eoff
    i64 off16 = SHL i, 4
    anyptr cp = ADD clips, off16
    anyptr dp = 0 as anyptr
    BGE i, dlen, reach
    dp = ADD drawn, off16
reach:
    i64 slow = damage_reach_asm(np, ep, dp, scale, pad, cp, out)
    [s + @offsetof(paint_scan_t, slow)] = ST slow
    BNE slow, 0, found
    // seen.w <= 0 || seen.h <= 0: nothing within the clip
    f32 sw = LD [out + 8]
    FBGE z0, sw, unseen
    f32 sh = LD [out + 12]
    FBGE z0, sh, unseen
found:
    RET i
unseen:
    BEQ skip, 0, step
    anyptr stp = ADD np, @offsetof(node_t, style)
    u8 clipped = LD [stp + @offsetof(style_t, clip)]
    BEQ clipped, 0, step
    u32 e = LD [np + @offsetof(node_t, end)]
    i = UEXT e
    JMP next
transparent:
    BEQ skip, 0, step
    u32 e2 = LD [np + @offsetof(node_t, end)]
    i = UEXT e2
    JMP next
step:
    i = ADD i, 1
    JMP next
done:
    RET n
}

// The highest of the n layers (u32 each) at `layers`.
pub asm paint_top_layer(anyptr layers, int n):int {
    u32 top = 0 as u32
    i64 i = 0
next:
    BGE i, n, done
    u32 l = LD [layers]
    layers = ADD layers, 4
    i = ADD i, 1
    BULE l, top, next
    top = MOV l
    JMP next
done:
    i64 out = UEXT top
    RET out
}
