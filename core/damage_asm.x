mod core

import cpui.render as render

// Portable Nax x-mode ASM kernels for damage detection (ARM64 + Windows x64).
// Uses #naked subroutines invoked via bare CALL (no ABI moves / stack spills)
// and @offsetof / @sizeof so struct layouts stay compiler-checked.

const DAMAGE_FALLBACK_SENTINEL = 4294967294
// a node with a shadow, whose ink and hash context_damage_state_t.seal_shadow adds
const DAMAGE_SHADOW_SENTINEL = 4294967293

type damage_build_ctx_t = struct {
    anyptr nodes
    anyptr elements
    anyptr drawn
    anyptr clips
    anyptr opacities
    anyptr layers
    anyptr paints
    anyptr strings
    // ui_core_t.text_lines: the ranges of the lines of every text
    anyptr text_lines
    int count
    int drawn_len
    int strings_len
    int text_lines_len
    u32 top_layer
    int fallback_count
}

// scan: returns first index i in [0, count) where paints[i].hash != painted[i].hash,
// or count if all hashes match. Avoids copying 64-byte context_damage_paint_t structs.
pub asm damage_first_diff(anyptr paints, anyptr painted, int count):int {
    i64 i = 0
    paints = ADD paints, @offsetof(context_damage_paint_t, hash)
    painted = ADD painted, @offsetof(context_damage_paint_t, hash)
next_item:
    BGE i, count, done
    u64 ha = LD [paints]
    u64 hb = LD [painted]
    BNE ha, hb, done
    paints = ADD paints, @sizeof(context_damage_paint_t)
    painted = ADD painted, @sizeof(context_damage_paint_t)
    i = ADD i, 1
    JMP next_item
done:
    RET i
}

// FxHash step: h = (rotl(h, 5) ^ w) * k, k = 0x517cc1b727220a95; t is scratch
macro FX(reg h, reg w, reg t, reg k) -> quote {
    $h = render.ROTL64 $h, 5
    $h = XOR $h, $w
    $h = MUL $h, $k
}

// The paint's hash: the look in ha, then the 32 bytes from q, its ink and drawn_x .. drawn_dy, in two lanes (ha
// and hb) joined at the end; w, t and u are scratch
macro SEAL(reg q, reg ha, reg hb, reg w, reg t, reg u, reg k) -> quote {
    $w = LD [$q]
    $ha = render.ROTL64 $ha, 5
    $ha = XOR $ha, $w
    $ha = MUL $ha, $k
    $hb = LD [$q + 8]
    $hb = MUL $hb, $k
    $w = LD [$q + 16]
    $ha = render.ROTL64 $ha, 5
    $ha = XOR $ha, $w
    $ha = MUL $ha, $k
    $w = LD [$q + 24]
    $hb = render.ROTL64 $hb, 5
    $hb = XOR $hb, $w
    $hb = MUL $hb, $k
    $ha = render.ROTL64 $ha, 5
    $ha = XOR $ha, $hb
    $ha = MUL $ha, $k
}

asm damage_build_paints_asm(anyptr ctx):int {
    u64 R0 = 0 as u64
    u64 R1 = 0 as u64
    u64 fx_seed = 0x517cc1b727220a95
    u64 fx_t = 0 as u64
    u64 R2 = 0 as u64
    u64 fx_u = 0 as u64

    anyptr node_p = LD [ctx + @offsetof(damage_build_ctx_t, nodes)]
    anyptr elem_p = LD [ctx + @offsetof(damage_build_ctx_t, elements)]
    anyptr paint_p = LD [ctx + @offsetof(damage_build_ctx_t, paints)]

    i64 i = 0
    u32 ztop = 0 as u32
    [ctx + @offsetof(damage_build_ctx_t, top_layer)] = ST ztop
    i64 zfb = 0
    [ctx + @offsetof(damage_build_ctx_t, fallback_count)] = ST zfb

next_node:
    i64 cnt = LD [ctx + @offsetof(damage_build_ctx_t, count)]
    BGE i, cnt, finished

    // Update top_layer
    anyptr lp = LD [ctx + @offsetof(damage_build_ctx_t, layers)]
    u32 lyr = LD [lp + i * 4]
    u32 cur_top = LD [ctx + @offsetof(damage_build_ctx_t, top_layer)]
    BULE lyr, cur_top, layer_ok
    [ctx + @offsetof(damage_build_ctx_t, top_layer)] = ST lyr
layer_ok:

    anyptr style_p = ADD node_p, @offsetof(node_t, style)

    // Rare fallback conditions: has_gradient || IMAGE (5) || RICH (7) || INPUT (8) || DRAWING (9) || CUSTOM (10).
    // An input hashes its Content::Input, kept in ctx.text_inputs, in context_damage_hash_item.
    u8 hg = LD [style_p + @offsetof(style_t, has_gradient)]
    BNE hg, 0, need_fallback
    i64 kind = LD [elem_p + @offsetof(ui_core_content_t, kind)]
    BEQ kind, 5, need_fallback
    BEQ kind, 7, need_fallback
    BEQ kind, 8, need_fallback
    BGE kind, 9, need_fallback

    // --- 1. ink = Context::reach(i, 2.0). A shadow's is left to context_damage_seal_shadows.
    u8 hsd = LD [style_p + @offsetof(style_t, has_shadow)]
    BNE hsd, 0, ink_done
    f32 out_pad = 2.0
    f32 z0 = 0.0
    u8 hring = LD [style_p + @offsetof(style_t, has_ring)]
    BEQ hring, 0, ring_done
    f32 rw = LD [style_p + @offsetof(style_t, ring_width)]
    FBLE rw, z0, ring_done
    out_pad = FADD out_pad, rw
ring_done:
    BNE kind, 4, not_switch_pad
    f32 two_f = 2.0
    out_pad = FADD out_pad, two_f
not_switch_pad:
    anyptr rect_p = ADD node_p, @offsetof(node_t, rect)
    f32 rx = LD [rect_p]
    f32 ry = LD [rect_p + 4]
    f32 rwd = LD [rect_p + 8]
    f32 rht = LD [rect_p + 12]
    BNE kind, 2, not_text_reach
    f32 tov = LD [elem_p + @offsetof(ui_core_content_t, text_overflow)]
    out_pad = FADD out_pad, tov
    f32 cw = LD [node_p + @offsetof(node_t, content_w)]
    FBLE cw, rwd, cw_ok
    rwd = MOV cw
cw_ok:
    f32 ch = LD [node_p + @offsetof(node_t, content_h)]
    FBLE ch, rht, not_text_reach
    rht = MOV ch
not_text_reach:
    f32 double_pad = FADD out_pad, out_pad
    rx = FSUB rx, out_pad
    ry = FSUB ry, out_pad
    rwd = FADD rwd, double_pad
    rht = FADD rht, double_pad
    FBGE rwd, z0, rw_ok
    rwd = MOV z0
rw_ok:
    FBGE rht, z0, rh_ok
    rht = MOV z0
rh_ok:
    // Intersect reach (rx, ry, rwd, rht) with clips[i]
    anyptr clip_base = LD [ctx + @offsetof(damage_build_ctx_t, clips)]
    i64 coff = SHL i, 4
    anyptr clip_p = ADD clip_base, coff

    f32 ax1 = FADD rx, rwd
    f32 bx0 = LD [clip_p]
    f32 bx1 = LD [clip_p + 8]
    bx1 = FADD bx0, bx1
    FBLE bx0, rx, ix_ok
    rx = MOV bx0
ix_ok:
    FBGE bx1, ax1, ir_ok
    ax1 = MOV bx1
ir_ok:
    rwd = FSUB ax1, rx
    FBLE rwd, z0, ink_empty

    f32 ay1 = FADD ry, rht
    f32 by0 = LD [clip_p + 4]
    f32 by1 = LD [clip_p + 12]
    by1 = FADD by0, by1
    FBLE by0, ry, iy_ok
    ry = MOV by0
iy_ok:
    FBGE by1, ay1, ib_ok
    ay1 = MOV by1
ib_ok:
    rht = FSUB ay1, ry
    FBLE rht, z0, ink_empty
    JMP ink_store
ink_empty:
    rx = MOV z0
    ry = MOV z0
    rwd = MOV z0
    rht = MOV z0
ink_store:
    anyptr ink_p = ADD paint_p, @offsetof(context_damage_paint_t, ink)
    [ink_p] = ST rx
    [ink_p + 4] = ST ry
    [ink_p + 8] = ST rwd
    [ink_p + 12] = ST rht
ink_done:

    // --- 2. look: what the node shows, as Context::paint hashes it. Two FxHash lanes, R0 and R2, take the words
    // in turn so the multiplies of one overlap those of the other, and a word holds two 32-bit fields or several
    // flags, which are packed off the chain.
    R0 = MOV 0 as u64
    R2 = MOV 0 as u64

    // node.rect.w and h
    anyptr q4 = ADD node_p, @offsetof(node_t, rect)
    R1 = LD [q4 + 8]
    @FX(R0, R1, fx_t, fx_seed)

    // style.radius, style.padding and style.background, 4 f32s each
    q4 = ADD style_p, @offsetof(style_t, radius)
    u64 w = LD [q4]
    @FX(R2, w, fx_u, fx_seed)
    w = LD [q4 + 8]
    @FX(R0, w, fx_t, fx_seed)
    q4 = ADD style_p, @offsetof(style_t, padding)
    w = LD [q4]
    @FX(R2, w, fx_u, fx_seed)
    w = LD [q4 + 8]
    @FX(R0, w, fx_t, fx_seed)
    q4 = ADD style_p, @offsetof(style_t, background)
    w = LD [q4]
    @FX(R2, w, fx_u, fx_seed)
    w = LD [q4 + 8]
    @FX(R0, w, fx_t, fx_seed)

    // has_background, clip, has_border and has_ring a byte each, border_style above them
    u8 f8 = LD [style_p + @offsetof(style_t, has_background)]
    u64 flags = UEXT f8
    f8 = LD [style_p + @offsetof(style_t, clip)]
    u64 fw = UEXT f8
    fw = SHL fw, 8
    flags = OR flags, fw
    u8 hbd = LD [style_p + @offsetof(style_t, has_border)]
    fw = UEXT hbd
    fw = SHL fw, 16
    flags = OR flags, fw
    u8 hrg = LD [style_p + @offsetof(style_t, has_ring)]
    fw = UEXT hrg
    fw = SHL fw, 24
    flags = OR flags, fw
    // damage.rs hashes no shadow flag: an invisible shadow paints as none (the shadow's own
    // values follow when Style::visible_shadow has one).
    u8 bst = LD [style_p + @offsetof(style_t, border_style)]
    fw = UEXT bst
    fw = SHL fw, 40
    flags = OR flags, fw
    @FX(R2, flags, fx_u, fx_seed)

    // opacity[i] and the content kind
    anyptr op_base = LD [ctx + @offsetof(damage_build_ctx_t, opacities)]
    u32 opb = LD [op_base + i * 4]
    u64 okb = UEXT opb
    u8 kb = TRUNC kind
    fw = UEXT kb
    fw = SHL fw, 32
    okb = OR okb, fw
    @FX(R0, okb, fx_t, fx_seed)

    // the border's width and color
    BEQ hbd, 0, border_done
    u32 lw = LD [style_p + @offsetof(style_t, border_width)]
    w = UEXT lw
    @FX(R2, w, fx_u, fx_seed)
    q4 = ADD style_p, @offsetof(style_t, border_color)
    w = LD [q4]
    @FX(R0, w, fx_t, fx_seed)
    w = LD [q4 + 8]
    @FX(R2, w, fx_u, fx_seed)
border_done:

    // the ring's width and color
    BEQ hrg, 0, ring_hash_done
    lw = LD [style_p + @offsetof(style_t, ring_width)]
    w = UEXT lw
    @FX(R0, w, fx_t, fx_seed)
    q4 = ADD style_p, @offsetof(style_t, ring_color)
    w = LD [q4]
    @FX(R2, w, fx_u, fx_seed)
    w = LD [q4 + 8]
    @FX(R0, w, fx_t, fx_seed)
ring_hash_done:

    // Style::visible_shadow: its blur, offsets, spread and color
    BEQ hsd, 0, shadow_hash_done
    f32 sz0 = 0.0
    anyptr sh_p = ADD style_p, @offsetof(style_t, shadow)
    f32 blur = LD [sh_p]
    f32 oy = LD [sh_p + 4]
    f32 ca = LD [sh_p + 20]
    f32 ox = LD [style_p + @offsetof(style_t, shadow_offset_x)]
    f32 spread = LD [style_p + @offsetof(style_t, shadow_spread)]
    // blur >= 0, and blur, the offsets and spread finite (v - v is 0, or NaN for an infinity or NaN)
    f32 fin = FSUB blur, blur
    f32 ft = FSUB ox, ox
    fin = FADD fin, ft
    ft = FSUB oy, oy
    fin = FADD fin, ft
    ft = FSUB spread, spread
    fin = FADD fin, ft
    FBGE fin, sz0, shadow_finite
    JMP shadow_hash_done
shadow_finite:
    FBGE blur, sz0, shadow_blur_ok
    JMP shadow_hash_done
shadow_blur_ok:
    // some alpha, and a blur, an offset or a spread
    FBGT ca, sz0, shadow_alpha_ok
    JMP shadow_hash_done
shadow_alpha_ok:
    FBGT blur, sz0, shadow_seen
    FBGT spread, sz0, shadow_seen
    FBNE ox, sz0, shadow_seen
    FBNE oy, sz0, shadow_seen
    JMP shadow_hash_done
shadow_seen:
    w = LD [sh_p]
    @FX(R2, w, fx_u, fx_seed)
    lw = LD [style_p + @offsetof(style_t, shadow_offset_x)]
    w = UEXT lw
    lw = LD [style_p + @offsetof(style_t, shadow_spread)]
    fw = UEXT lw
    fw = SHL fw, 32
    w = OR w, fw
    @FX(R0, w, fx_t, fx_seed)
    w = LD [sh_p + 8]
    @FX(R2, w, fx_u, fx_seed)
    w = LD [sh_p + 16]
    @FX(R0, w, fx_t, fx_seed)
shadow_hash_done:

    BEQ kind, 2, text_or_input_fields
    BEQ kind, 3, kind_check
    BEQ kind, 4, kind_switch
    BEQ kind, 6, kind_radio
    JMP content_done

text_or_input_fields:
    // the text's length, not where it lies in ui.strings: earlier text moves it
    anyptr txt_p = ADD elem_p, @offsetof(ui_core_content_t, text)
    u32 tst = LD [txt_p]
    u32 ten = LD [txt_p + 4]
    ten = SUB ten, tst
    w = UEXT ten
    // damage.rs hashes the selection too: its bytes, folded into this word (empty on most text)
    fw = LD [elem_p + @offsetof(ui_core_content_t, selection)]
    w = XOR w, fw
    @FX(R0, w, fx_t, fx_seed)

    // the font: size, weight, italic and tabular_nums; kind; custom_index
    anyptr font_p = ADD elem_p, @offsetof(ui_core_content_t, font)
    lw = LD [font_p + @offsetof(render.font_t, size)]
    w = UEXT lw
    u16 fwt = LD [font_p + @offsetof(render.font_t, weight)]
    fw = UEXT fwt
    fw = SHL fw, 32
    w = OR w, fw
    f8 = LD [font_p + @offsetof(render.font_t, italic)]
    fw = UEXT f8
    fw = SHL fw, 48
    w = OR w, fw
    f8 = LD [font_p + @offsetof(render.font_t, tabular_nums)]
    fw = UEXT f8
    fw = SHL fw, 56
    w = OR w, fw
    @FX(R2, w, fx_u, fx_seed)
    w = LD [font_p + @offsetof(render.font_t, kind)]
    @FX(R0, w, fx_t, fx_seed)
    w = LD [font_p + @offsetof(render.font_t, custom_index)]
    @FX(R2, w, fx_u, fx_seed)

    // letter_spacing, counted only when not zero as damage.rs hash_font does, and align
    lw = LD [font_p + @offsetof(render.font_t, letter_spacing)]
    w = UEXT lw
    fw = AND w, 0x7fffffff
    BNE fw, 0, spacing_kept
    w = MOV 0 as u64
spacing_kept:
    fw = LD [elem_p + @offsetof(ui_core_content_t, align)]
    fw = SHL fw, 32
    w = OR w, fw
    @FX(R2, w, fx_u, fx_seed)

    // the line box (line, advance, glyphs) and text_ellipsis
    anyptr lb_p = ADD elem_p, @offsetof(ui_core_content_t, text_line_box)
    w = LD [lb_p]
    @FX(R0, w, fx_t, fx_seed)
    lw = LD [lb_p + 8]
    w = UEXT lw
    f8 = LD [elem_p + @offsetof(ui_core_content_t, text_ellipsis)]
    fw = UEXT f8
    fw = SHL fw, 32
    w = OR w, fw
    @FX(R2, w, fx_u, fx_seed)

    // the color, as damage.rs hash_color: the bits of r and g, then of b and a
    anyptr col_p = ADD elem_p, @offsetof(ui_core_content_t, color)
    w = LD [col_p]
    @FX(R0, w, fx_t, fx_seed)
    w = LD [col_p + 8]
    @FX(R2, w, fx_u, fx_seed)

    // each line: where it starts and ends in the text, as one u64
    u32 lns = LD [elem_p + @offsetof(ui_core_content_t, text_lines_start)]
    u32 lne = LD [elem_p + @offsetof(ui_core_content_t, text_lines_end)]
    i64 li = UEXT lns
    i64 le = UEXT lne
    i64 llen = LD [ctx + @offsetof(damage_build_ctx_t, text_lines_len)]
    BLE le, llen, lines_bounded
    le = MOV llen
lines_bounded:
    BLE le, li, lines_done
    anyptr lnp = LD [ctx + @offsetof(damage_build_ctx_t, text_lines)]
    i64 loff = SHL li, 3
    lnp = ADD lnp, loff
    u64 tbase = UEXT tst
    fw = SHL tbase, 32
    tbase = OR tbase, fw
line_loop:
    w = LD [lnp]
    w = SUB w, tbase
    @FX(R0, w, fx_t, fx_seed)
    lnp = ADD lnp, 8
    li = ADD li, 1
    BLT li, le, line_loop
lines_done:

    // Hash text bytes ui.strings[a..b]: 16 a step, 8 to each lane, then 8, then the bytes left in one word
    anyptr tp2 = ADD elem_p, @offsetof(ui_core_content_t, text)
    u32 ts2 = LD [tp2]
    u32 te2 = LD [tp2 + 4]
    i64 sa = UEXT ts2
    i64 sb = UEXT te2
    i64 slen = LD [ctx + @offsetof(damage_build_ctx_t, strings_len)]
    BLE sb, slen, sb_ok
    sb = MOV slen
sb_ok:
    BLE sb, sa, content_done
    anyptr sbase = LD [ctx + @offsetof(damage_build_ctx_t, strings)]
    anyptr sp = ADD sbase, sa
    i64 scnt = SUB sb, sa
str_pair_loop:
    BLT scnt, 16, str_word
    w = LD [sp]
    @FX(R0, w, fx_t, fx_seed)
    fw = LD [sp + 8]
    @FX(R2, fw, fx_u, fx_seed)
    sp = ADD sp, 16
    scnt = SUB scnt, 16
    JMP str_pair_loop
str_word:
    BLT scnt, 8, str_tail
    w = LD [sp]
    @FX(R0, w, fx_t, fx_seed)
    sp = ADD sp, 8
    scnt = SUB scnt, 8
str_tail:
    BLE scnt, 0, content_done
    w = MOV 0 as u64
str_tail_loop:
    f8 = LD [sp]
    fw = UEXT f8
    w = SHL w, 8
    w = OR w, fw
    sp = ADD sp, 1
    scnt = SUB scnt, 1
    BGT scnt, 0, str_tail_loop
    @FX(R2, w, fx_u, fx_seed)
    JMP content_done

kind_check:
    lw = LD [elem_p + @offsetof(ui_core_content_t, check_checked)]
    w = UEXT lw
    lw = LD [elem_p + @offsetof(ui_core_content_t, check_mixed)]
    fw = UEXT lw
    fw = SHL fw, 32
    w = OR w, fw
    @FX(R2, w, fx_u, fx_seed)
    lw = LD [elem_p + @offsetof(ui_core_content_t, check_hover)]
    w = UEXT lw
    @FX(R0, w, fx_t, fx_seed)
    JMP content_done

kind_switch:
    lw = LD [elem_p + @offsetof(ui_core_content_t, switch_on)]
    w = UEXT lw
    lw = LD [elem_p + @offsetof(ui_core_content_t, switch_hover)]
    fw = UEXT lw
    fw = SHL fw, 32
    w = OR w, fw
    @FX(R2, w, fx_u, fx_seed)
    lw = LD [elem_p + @offsetof(ui_core_content_t, switch_press)]
    w = UEXT lw
    @FX(R0, w, fx_t, fx_seed)
    // the thumb color, as hash_color
    anyptr th_p = ADD elem_p, @offsetof(ui_core_content_t, thumb)
    w = LD [th_p]
    @FX(R2, w, fx_u, fx_seed)
    w = LD [th_p + 8]
    @FX(R0, w, fx_t, fx_seed)
    JMP content_done

kind_radio:
    lw = LD [elem_p + @offsetof(ui_core_content_t, radio_on)]
    w = UEXT lw
    lw = LD [elem_p + @offsetof(ui_core_content_t, radio_hover)]
    fw = UEXT lw
    fw = SHL fw, 32
    w = OR w, fw
    @FX(R2, w, fx_u, fx_seed)

content_done:
    // the lanes joined
    @FX(R0, R2, fx_t, fx_seed)
    [paint_p + @offsetof(context_damage_paint_t, look)] = ST R0

    // Load drawn[i] (or zero if i >= drawn_len) and store into paint_p
    f32 dx = 0.0
    f32 dy = 0.0
    i32 dsx = 0
    i32 dsy = 0
    i64 dlen = LD [ctx + @offsetof(damage_build_ctx_t, drawn_len)]
    BGE i, dlen, drawn_store
    anyptr dbase = LD [ctx + @offsetof(damage_build_ctx_t, drawn)]
    i64 doff = SHL i, 4
    anyptr dp = ADD dbase, doff
    dx = LD [dp]
    dy = LD [dp + 4]
    dsx = LD [dp + 8]
    dsy = LD [dp + 12]
drawn_store:
    [paint_p + @offsetof(context_damage_paint_t, drawn_x)] = ST dx
    [paint_p + @offsetof(context_damage_paint_t, drawn_y)] = ST dy
    [paint_p + @offsetof(context_damage_paint_t, drawn_dx)] = ST dsx
    [paint_p + @offsetof(context_damage_paint_t, drawn_dy)] = ST dsy

    // Store remaining fields of paint_p
    anyptr rp2 = ADD node_p, @offsetof(node_t, rect)
    f32 nw = LD [rp2 + 8]
    f32 nh = LD [rp2 + 12]
    [paint_p + @offsetof(context_damage_paint_t, w)] = ST nw
    [paint_p + @offsetof(context_damage_paint_t, h)] = ST nh
    u8 pin = LD [node_p + @offsetof(node_t, has_pin)]
    [paint_p + @offsetof(context_damage_paint_t, pinned)] = ST pin
    BNE hsd, 0, shadow_later
    u32 par = LD [node_p + @offsetof(node_t, parent)]
    [paint_p + @offsetof(context_damage_paint_t, parent)] = ST par

    // --- 3. hash: the look, then where it paints and where layout drew it
    anyptr sq = ADD paint_p, @offsetof(context_damage_paint_t, ink)
    @SEAL(sq, R0, R2, w, fx_t, fx_u, fx_seed)
    [paint_p + @offsetof(context_damage_paint_t, hash)] = ST R0
    JMP advance_node

shadow_later:
    u32 shadow_mark = 4294967293 as u32
    [paint_p + @offsetof(context_damage_paint_t, parent)] = ST shadow_mark
    i64 fbs = LD [ctx + @offsetof(damage_build_ctx_t, fallback_count)]
    fbs = ADD fbs, 1
    [ctx + @offsetof(damage_build_ctx_t, fallback_count)] = ST fbs
    JMP advance_node

need_fallback:
    u32 sent = 4294967294 as u32
    [paint_p + @offsetof(context_damage_paint_t, parent)] = ST sent
    i64 fb = LD [ctx + @offsetof(damage_build_ctx_t, fallback_count)]
    fb = ADD fb, 1
    [ctx + @offsetof(damage_build_ctx_t, fallback_count)] = ST fb

advance_node:
    node_p = ADD node_p, @sizeof(node_t)
    elem_p = ADD elem_p, @sizeof(ui_core_content_t)
    paint_p = ADD paint_p, @sizeof(context_damage_paint_t)
    i = ADD i, 1
    JMP next_node

finished:
    i64 out_fb = LD [ctx + @offsetof(damage_build_ctx_t, fallback_count)]
    RET out_fb
}

// A paint's hash once its look, ink and drawn position are in place, as damage_build_paints_asm makes it: for a node
// with a shadow, whose ink context_damage_reach works out.
pub asm damage_paint_seal_asm(anyptr p):int {
    u64 k = 0x517cc1b727220a95
    u64 ha = LD [p + @offsetof(context_damage_paint_t, look)]
    u64 hb = 0 as u64
    u64 w = 0 as u64
    u64 t = 0 as u64
    u64 u = 0 as u64
    anyptr q = ADD p, @offsetof(context_damage_paint_t, ink)
    @SEAL(q, ha, hb, w, t, u, k)
    [p + @offsetof(context_damage_paint_t, hash)] = ST ha
    i64 done = 0
    RET done
}

// Context::reach(i, pad) of a node: where it paints within `clip`, its ring, its text and its shadow included, written
// to `out` (a rect_t). 1 when the node casts a shadow from a border box, which snaps to pixels and is left to
// context_damage_reach_slow, else 0. `drawn` points at the node's layout_drawn_t, or is 0 when it has none.
//
// Only FBGE and FBGT decide on values that may be NaN: both are false on NaN on every target.
asm damage_reach_asm(anyptr node_p, anyptr elem_p, anyptr drawn_p, f32 scale, f32 pad, anyptr clip_p, anyptr out_p):int {
    f32 z0 = 0.0
    anyptr style_p = ADD node_p, @offsetof(node_t, style)
    anyptr rect_p = ADD node_p, @offsetof(node_t, rect)

    // out = ring + pad + overflow, the ring when it is wider than 0
    f32 out_pad = MOV z0
    u8 hring = LD [style_p + @offsetof(style_t, has_ring)]
    BEQ hring, 0, ring_done
    f32 ring = LD [style_p + @offsetof(style_t, ring_width)]
    FBGT ring, z0, ring_wide
    JMP ring_done
ring_wide:
    out_pad = MOV ring
ring_done:
    out_pad = FADD out_pad, pad

    i64 kind = LD [elem_p + @offsetof(ui_core_content_t, kind)]
    BNE kind, 4, not_switch
    f32 two_sw = 2.0
    out_pad = FADD out_pad, two_sw
not_switch:
    f32 rx = LD [rect_p]
    f32 ry = LD [rect_p + 4]
    f32 rw = LD [rect_p + 8]
    f32 rh = LD [rect_p + 12]
    BEQ kind, 2, text_reach
    BNE kind, 7, reach_ready
text_reach:
    // squeezed text still draws all its lines: sized by its content
    f32 tov = LD [elem_p + @offsetof(ui_core_content_t, text_overflow)]
    out_pad = FADD out_pad, tov
    BNE kind, 7, content_size
    // the focus ring of a link inside rich text reaches past it
    f32 five = 5.0
    out_pad = FADD out_pad, five
content_size:
    f32 cw = LD [node_p + @offsetof(node_t, content_w)]
    FBGT cw, rw, wider
    JMP width_done
wider:
    rw = MOV cw
width_done:
    f32 ch = LD [node_p + @offsetof(node_t, content_h)]
    FBGT ch, rh, taller
    JMP reach_ready
taller:
    rh = MOV ch
reach_ready:
    // r.inset(-out, -out)
    f32 twice = FADD out_pad, out_pad
    rx = FSUB rx, out_pad
    ry = FSUB ry, out_pad
    rw = FADD rw, twice
    rh = FADD rh, twice
    FBGE rw, z0, rw_ok
    rw = MOV z0
rw_ok:
    FBGE rh, z0, rh_ok
    rh = MOV z0
rh_ok:

    // the shadow: Style::visible_shadow, BoxShadow::caster and Context::shadow_ink
    u8 hs = LD [style_p + @offsetof(style_t, has_shadow)]
    BEQ hs, 0, clip_it
    anyptr sh_p = ADD style_p, @offsetof(style_t, shadow)
    f32 blur = LD [sh_p]
    f32 oy = LD [sh_p + 4]
    f32 ca = LD [sh_p + 20]
    f32 ox = LD [style_p + @offsetof(style_t, shadow_offset_x)]
    f32 spread = LD [style_p + @offsetof(style_t, shadow_spread)]
    // outer_shadow: blur >= 0, and blur, the offsets and spread finite (v - v is 0, or NaN for an infinity or NaN)
    f32 fin = FSUB blur, blur
    f32 ft = FSUB ox, ox
    fin = FADD fin, ft
    ft = FSUB oy, oy
    fin = FADD fin, ft
    ft = FSUB spread, spread
    fin = FADD fin, ft
    FBGE fin, z0, shadow_finite
    JMP clip_it
shadow_finite:
    FBGE blur, z0, blur_ok
    JMP clip_it
blur_ok:
    // visible_shadow: some alpha, and a blur, an offset or a spread
    FBGT ca, z0, alpha_ok
    JMP clip_it
alpha_ok:
    FBGT blur, z0, visible
    FBGT spread, z0, visible
    FBNE ox, z0, visible
    FBNE oy, z0, visible
    JMP clip_it
visible:
    u8 hborder = LD [style_p + @offsetof(style_t, has_border)]
    BEQ hborder, 0, unboxed
    i64 slow = 1
    RET slow
unboxed:
    // the box where its layout put it, before scrolling
    f32 ux = LD [rect_p]
    f32 uy = LD [rect_p + 4]
    BEQ drawn_p, 0, unscrolled
    ux = LD [drawn_p]
    uy = LD [drawn_p + 4]
unscrolled:
    f32 uw = LD [rect_p + 8]
    f32 uh = LD [rect_p + 12]
    // caster: the box grown by spread, moved by the offset, of some size and with finite edges blurred
    f32 cx = FSUB ux, spread
    f32 cy = FSUB uy, spread
    f32 spread2 = FADD spread, spread
    f32 cw2 = FADD uw, spread2
    f32 ch2 = FADD uh, spread2
    cx = FADD cx, ox
    cy = FADD cy, oy
    FBGT cw2, z0, caster_wide
    JMP clip_it
caster_wide:
    FBGT ch2, z0, caster_tall
    JMP clip_it
caster_tall:
    f32 edge = FSUB cx, blur
    fin = FSUB edge, edge
    edge = FSUB cy, blur
    ft = FSUB edge, edge
    fin = FADD fin, ft
    edge = FADD cx, cw2
    edge = FADD edge, blur
    ft = FSUB edge, edge
    fin = FADD fin, ft
    edge = FADD cy, ch2
    edge = FADD edge, blur
    ft = FSUB edge, edge
    fin = FADD fin, ft
    FBGE fin, z0, caster_ok
    JMP clip_it
caster_ok:
    // ink: the caster blurred, with 2 more physical pixels for rounding, at its scrolled position
    f32 two_px = 2.0
    f32 reach_blur = FDIV two_px, scale
    reach_blur = FADD blur, reach_blur
    f32 ix = FSUB cx, reach_blur
    f32 iy = FSUB cy, reach_blur
    f32 reach_blur2 = FADD reach_blur, reach_blur
    f32 iw = FADD cw2, reach_blur2
    f32 ih = FADD ch2, reach_blur2
    BEQ drawn_p, 0, ink_placed
    i32 shift = LD [drawn_p + 8]
    i64 shift64 = SEXT shift
    f32 fshift = SITOF shift64
    fshift = FDIV fshift, scale
    ix = FADD ix, fshift
    shift = LD [drawn_p + 12]
    shift64 = SEXT shift
    fshift = SITOF shift64
    fshift = FDIV fshift, scale
    iy = FADD iy, fshift
ink_placed:
    // union(reach, ink)
    f32 ar = FADD rx, rw
    f32 br = FADD ix, iw
    FBGE ix, rx, union_x
    rx = MOV ix
union_x:
    FBGT br, ar, union_r
    JMP union_r_done
union_r:
    ar = MOV br
union_r_done:
    rw = FSUB ar, rx
    f32 ab = FADD ry, rh
    f32 bb = FADD iy, ih
    FBGE iy, ry, union_y
    ry = MOV iy
union_y:
    FBGT bb, ab, union_b
    JMP union_b_done
union_b:
    ab = MOV bb
union_b_done:
    rh = FSUB ab, ry

clip_it:
    // reach.intersect(clip), nothing when it is empty
    f32 ax1 = FADD rx, rw
    f32 bx0 = LD [clip_p]
    f32 bx1 = LD [clip_p + 8]
    bx1 = FADD bx0, bx1
    FBGT bx0, rx, clip_x
    JMP clip_x_done
clip_x:
    rx = MOV bx0
clip_x_done:
    FBGT ax1, bx1, clip_r
    JMP clip_r_done
clip_r:
    ax1 = MOV bx1
clip_r_done:
    rw = FSUB ax1, rx
    FBGT rw, z0, wide_ok
    JMP empty
wide_ok:
    f32 ay1 = FADD ry, rh
    f32 by0 = LD [clip_p + 4]
    f32 by1 = LD [clip_p + 12]
    by1 = FADD by0, by1
    FBGT by0, ry, clip_y
    JMP clip_y_done
clip_y:
    ry = MOV by0
clip_y_done:
    FBGT ay1, by1, clip_b
    JMP clip_b_done
clip_b:
    ay1 = MOV by1
clip_b_done:
    rh = FSUB ay1, ry
    FBGT rh, z0, store
empty:
    rx = MOV z0
    ry = MOV z0
    rw = MOV z0
    rh = MOV z0
store:
    [out_p] = ST rx
    [out_p + 4] = ST ry
    [out_p + 8] = ST rw
    [out_p + 12] = ST rh
    i64 done = 0
    RET done
}

// Context::shadow_ink(i): the ink of a node's visible shadow before clipping, at the scrolled position of its box,
// written to `out` (a rect_t). 0 when it has no visible shadow, 1 when it has, 2 when the shadow is cast from a border
// box, which snaps to pixels and is left to context_damage_shadow_ink_slow. `drawn` as damage_reach_asm takes it.
asm damage_shadow_ink_asm(anyptr node_p, anyptr drawn_p, f32 scale, anyptr out_p):int {
    f32 z0 = 0.0
    i64 none = 0
    anyptr style_p = ADD node_p, @offsetof(node_t, style)
    anyptr rect_p = ADD node_p, @offsetof(node_t, rect)
    u8 hs = LD [style_p + @offsetof(style_t, has_shadow)]
    BEQ hs, 0, no_ink
    anyptr sh_p = ADD style_p, @offsetof(style_t, shadow)
    f32 blur = LD [sh_p]
    f32 oy = LD [sh_p + 4]
    f32 ca = LD [sh_p + 20]
    f32 ox = LD [style_p + @offsetof(style_t, shadow_offset_x)]
    f32 spread = LD [style_p + @offsetof(style_t, shadow_spread)]
    // outer_shadow: blur >= 0, and blur, the offsets and spread finite (v - v is 0, or NaN for an infinity or NaN)
    f32 fin = FSUB blur, blur
    f32 ft = FSUB ox, ox
    fin = FADD fin, ft
    ft = FSUB oy, oy
    fin = FADD fin, ft
    ft = FSUB spread, spread
    fin = FADD fin, ft
    FBGE fin, z0, shadow_finite
    JMP no_ink
shadow_finite:
    FBGE blur, z0, blur_ok
    JMP no_ink
blur_ok:
    // visible_shadow: some alpha, and a blur, an offset or a spread
    FBGT ca, z0, alpha_ok
    JMP no_ink
alpha_ok:
    FBGT blur, z0, visible
    FBGT spread, z0, visible
    FBNE ox, z0, visible
    FBNE oy, z0, visible
    JMP no_ink
visible:
    u8 hborder = LD [style_p + @offsetof(style_t, has_border)]
    BEQ hborder, 0, unboxed
    i64 slow = 2
    RET slow
unboxed:
    f32 ux = LD [rect_p]
    f32 uy = LD [rect_p + 4]
    BEQ drawn_p, 0, unscrolled
    ux = LD [drawn_p]
    uy = LD [drawn_p + 4]
unscrolled:
    f32 uw = LD [rect_p + 8]
    f32 uh = LD [rect_p + 12]
    // caster: the box grown by spread, moved by the offset, of some size and with finite edges blurred
    f32 cx = FSUB ux, spread
    f32 cy = FSUB uy, spread
    f32 spread2 = FADD spread, spread
    f32 cw2 = FADD uw, spread2
    f32 ch2 = FADD uh, spread2
    cx = FADD cx, ox
    cy = FADD cy, oy
    FBGT cw2, z0, caster_wide
    JMP no_ink
caster_wide:
    FBGT ch2, z0, caster_tall
    JMP no_ink
caster_tall:
    f32 edge = FSUB cx, blur
    fin = FSUB edge, edge
    edge = FSUB cy, blur
    ft = FSUB edge, edge
    fin = FADD fin, ft
    edge = FADD cx, cw2
    edge = FADD edge, blur
    ft = FSUB edge, edge
    fin = FADD fin, ft
    edge = FADD cy, ch2
    edge = FADD edge, blur
    ft = FSUB edge, edge
    fin = FADD fin, ft
    FBGE fin, z0, caster_ok
    JMP no_ink
caster_ok:
    // the caster blurred, with 2 more physical pixels for rounding, at its scrolled position
    f32 two_px = 2.0
    f32 reach_blur = FDIV two_px, scale
    reach_blur = FADD blur, reach_blur
    f32 ix = FSUB cx, reach_blur
    f32 iy = FSUB cy, reach_blur
    f32 reach_blur2 = FADD reach_blur, reach_blur
    f32 iw = FADD cw2, reach_blur2
    f32 ih = FADD ch2, reach_blur2
    BEQ drawn_p, 0, ink_placed
    i32 shift = LD [drawn_p + 8]
    i64 shift64 = SEXT shift
    f32 fshift = SITOF shift64
    fshift = FDIV fshift, scale
    ix = FADD ix, fshift
    shift = LD [drawn_p + 12]
    shift64 = SEXT shift
    fshift = SITOF shift64
    fshift = FDIV fshift, scale
    iy = FADD iy, fshift
ink_placed:
    [out_p] = ST ix
    [out_p + 4] = ST iy
    [out_p + 8] = ST iw
    [out_p + 12] = ST ih
    i64 inked = 1
    RET inked
no_ink:
    RET none
}
