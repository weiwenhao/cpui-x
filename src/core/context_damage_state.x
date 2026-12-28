mod core

import allocator as ac
import libc
import cpui.src.font.{font_t}
import cpui.src.render

// Port of cpui/src/context/damage.rs over the Ui/core paint snapshot.
// Paint hashes include every style/content input available to this port;
// declare_hints builds base rectangles, declare_damage compares paints and
// scroll areas, and moved areas use the CPUI subtree move-copy plan.

pub const CONTEXT_DAMAGE_BASE_LIMIT = 256
// Of context_damage_state_t.non_base.
const CONTEXT_DAMAGE_INKS = 512
fn context_damage_shadow_cost():f32 { return 8.0 as f32 }

pub type context_damage_paint_t = struct {
    render.rect_t ink
    f32 drawn_x
    f32 drawn_y
    i32 drawn_dx
    i32 drawn_dy
    f32 w
    f32 h
    u64 look
    u64 hash
    u32 parent
    bool pinned
}
pub type context_damage_scrolled_t = struct {
    u64 id
    u32 node_start
    u32 node_end
    render.rect_t rect
    render.rect_t clip
    i32 offset_x
    i32 offset_y
    u64 look
}
pub type context_damage_moved_t = struct {
    u32 now_start
    u32 now_end
    u32 before_start
    u32 before_end
    render.rect_t clip
    f32 by_x
    f32 by_y
    i32 by_px_x
    i32 by_px_y
    // The corners, within `clip`, of what the area is clipped to: they do not move, and are drawn again.
    [render.rect_t; 8] corners
    int corner_count
}
pub type context_damage_state_t = struct {
    vec<context_damage_paint_t> paints
    vec<context_damage_paint_t> painted
    vec<context_damage_scrolled_t> scrolled
    vec<context_damage_scrolled_t> scrolled_before
    vec<render.frame_base_rect_t> base
    vec<bool> based
    vec<render.rect_t> non_base
    vec<u32> opaque
    vec<f32> opacity_cache
    vec<render.rect_t> clip_cache
    vec<u32> layer_cache
    bool has_painted
    f32 painted_w
    f32 painted_h
    f32 painted_scale
    theme_t previous_theme
    u32 top_layer
    bool force_move
    // context_damage_text.x: the clips and opacities of the frame painted last, the serial of its tree, and the fonts
    // its texts are drawn from (render.font_system_t); without them a changed text is drawn again whole.
    vec<render.rect_t> clip_before
    vec<f32> opacity_before
    vec<u32> layer_before
    u64 painted_serial
    // Parts of it were drawn scaled or moved.
    bool painted_transformed
    // context_damage_reuse.x: `painted` is older than the frame painted last; the base rectangles cannot change by
    // scrolling, at the renderer's scale they were declared for.
    bool behind
    bool hints_fixed
    f32 hints_scale
    anyptr text_system
    // paint_text_source_t.supersample of what they are drawn with.
    int text_detail
    // Of declare_shifted.
    vec<bool> shifted
    vec<render.rect_t> shift_damage
    // For checks: frames whose content was moved without a scroll area, texts of which only rows were declared, and
    // places where the nodes of two frames came into step again.
    int shifts
    int rows_alone
    int resteps
}

type context_damage_vec_header_t = struct {
    anyptr data
    i64 length
    i64 capacity
    i64 element_size
    i64 hash
    anyptr allocator
}
fn context_damage_clear_scrolled(ptr<vec<context_damage_scrolled_t>> v):void {
    var h = v as anyptr as ptr<context_damage_vec_header_t>
    h.length = 0
}
fn context_damage_clear_base(ptr<vec<render.frame_base_rect_t>> v):void {
    var h = v as anyptr as ptr<context_damage_vec_header_t>
    h.length = 0
}
fn context_damage_clear_bool(ptr<vec<bool>> v):void {
    var h = v as anyptr as ptr<context_damage_vec_header_t>
    h.length = 0
}
fn context_damage_clear_rect(ptr<vec<render.rect_t>> v):void {
    var h = v as anyptr as ptr<context_damage_vec_header_t>
    h.length = 0
}
fn context_damage_clear_u32(ptr<vec<u32>> v):void {
    var h = v as anyptr as ptr<context_damage_vec_header_t>
    h.length = 0
}
fn context_damage_state_t.prepare(*self, ptr<ui_core_t> ui):void {
    var count = ui.tree.nodes.len()
    if ui.layout_published && ui.layout_clips.len() == count && ui.ctx.layers.len() == count && ui.ctx.opacities.len() == count {
        frame_vec_copy(&self.clip_cache, ui.layout_clips)
        frame_vec_copy(&self.layer_cache, ui.ctx.layers)
        frame_vec_copy(&self.opacity_cache, ui.ctx.opacities)
    } else {
        ui.compute_clips(&self.clip_cache)
        ui.compute_layers(&self.layer_cache)
        ui.compute_opacities(&self.opacity_cache)
    }
}

pub fn context_damage_state_new():context_damage_state_t {
    return context_damage_state_t{
        paints: vec<context_damage_paint_t>.alloc(&ac.heap, context_damage_paint_t{}, 0),
        painted: vec<context_damage_paint_t>.alloc(&ac.heap, context_damage_paint_t{}, 0),
        scrolled: vec<context_damage_scrolled_t>.alloc(&ac.heap, context_damage_scrolled_t{}, 0),
        scrolled_before: vec<context_damage_scrolled_t>.alloc(&ac.heap, context_damage_scrolled_t{}, 0),
        base: vec<render.frame_base_rect_t>.alloc(&ac.heap, render.frame_base_rect_t{}, 0),
        based: vec<bool>.alloc(&ac.heap, false, 0),
        non_base: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        opaque: vec<u32>.alloc(&ac.heap, 0, 0),
        shifted: vec<bool>.alloc(&ac.heap, false, 0),
        shift_damage: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        opacity_cache: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        clip_cache: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        layer_cache: vec<u32>.alloc(&ac.heap, 0, 0),
        clip_before: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        opacity_before: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        layer_before: vec<u32>.alloc(&ac.heap, 0, 0),
    }
}

fn context_damage_bool_word(bool v):u64 { if v { return 1 as u64 }; return 0 as u64 }
fn context_damage_f32_bits(f32 v):u32 {
    var p = &v as anyptr as ptr<u32>
    return *p
}
fn context_damage_visible(render.rect_t r):bool { return r.w > 0.0 as f32 && r.h > 0.0 as f32 }
fn context_damage_contains(render.rect_t outer, render.rect_t inner):bool {
    return inner.x >= outer.x && inner.y >= outer.y && inner.right() <= outer.right() && inner.bottom() <= outer.bottom()
}
fn context_damage_rect_eq(render.rect_t a, render.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}
fn context_damage_union(render.rect_t a, render.rect_t b):render.rect_t {
    var x = a.x
    if b.x < x { x = b.x }
    var y = a.y
    if b.y < y { y = b.y }
    var r = a.right()
    if b.right() > r { r = b.right() }
    var bt = a.bottom()
    if b.bottom() > bt { bt = b.bottom() }
    return render.rect_new(x, y, r - x, bt - y)
}
fn context_damage_maxf(f32 a, f32 b):f32 { if a > b { return a }; return b }

// hash_font: the font's kind, family, size, weight, italic and tabular digits; letter spacing
// counts only when not zero.
fn context_damage_hash_font(ptr<render.fx_hasher_t> h, font_t font):void {
    h.write_u64((font.kind as u64) | ((font.custom_index as u64) << 32))
    h.write_u32(context_damage_f32_bits(font.size))
    h.write_u64((font.weight as u64) | (context_damage_bool_word(font.italic) << 16) | (context_damage_bool_word(font.tabular_nums) << 17))
    if font.letter_spacing != 0.0 as f32 { h.write_u32(context_damage_f32_bits(font.letter_spacing)) }
}

fn context_damage_hash_color(ptr<render.fx_hasher_t> h, render.color_t c):void {
    h.hash = render.fx_hash_u32s(h.hash, &c.r as anyptr, 4)
}

fn context_damage_drawn_rect(ptr<ui_core_t> ui, int index, render.rect_t clip, f32 scale):render.rect_t {
    var rect = ui.tree.nodes[index].rect
    var position = layout_drawn_t{}
    if index < ui.tree.drawn.len() { position = ui.tree.drawn[index] }
    var moved = position.shift_x != 0 || position.shift_y != 0
    if moved { rect.x = position.x; rect.y = position.y }
    if ui.elements[index].kind == UI_CORE_CONTENT_RULE { rect = paint_rule(rect, scale) }
    if !moved { return rect.intersect(clip) }
    var edges = paint_pixels(rect, scale)
    var box = render.irect_t{x0: edges[0], y0: edges[1], x1: edges[2], y1: edges[3]}
    var area = box.translate(position.shift_x, position.shift_y).intersect(ui.layout_clips_px[index])
    return render.rect_new((area.x0 as f32) / scale, (area.y0 as f32) / scale, (area.width() as f32) / scale, (area.height() as f32) / scale)
}

// Context::shadow_ink(i): the ink of node i's shadow before clipping, in the scrolled position of its box.
fn context_damage_shadow_ink(ptr<ui_core_t> ui, int i):(bool, render.rect_t) {
    var nd = &(*ui).tree.nodes[i]
    if !nd.style.has_shadow { return (false, render.rect_t{}) }
    if (*ui).tree.transforms.len() > 0 { return context_damage_shadow_ink_slow(ui, i) }
    var drawn = 0 as anyptr
    if i < ui.tree.drawn.len() { drawn = &(*ui).tree.drawn[i] as anyptr }
    var scale = (*ui).layout_scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    var out = render.rect_t{}
    var found = damage_shadow_ink_asm(nd as anyptr, drawn, scale, &out as anyptr)
    if found == 1 { return (true, out) }
    if found == 0 { return (false, render.rect_t{}) }
    return context_damage_shadow_ink_slow(ui, i)
}

// context_damage_shadow_ink of a shadow cast from a border box, which snaps to pixels.
fn context_damage_shadow_ink_slow(ptr<ui_core_t> ui, int i):(bool, render.rect_t) {
    var nd = &(*ui).tree.nodes[i]
    var sh = nd.style.visible_shadow()
    if !sh.ok { return (false, render.rect_t{}) }
    var scale = (*ui).layout_scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    var t = (*ui).tree.transform_of(i)
    if !t.is_identity() {
        // In window coordinates: cast in its local space at the scale it draws at.
        var eff = scale * t.scale
        var cast = box_shadow_caster(sh.value, paint_boxed(nd.style, nd.rect, eff))
        if !cast[0] { return (false, render.rect_t{}) }
        var spread = sh.value.blur + 2.0 as f32 / eff
        return (true, t.rect(cast[1].inset(-spread, -spread)))
    }
    var unscrolled = nd.rect
    var position = layout_drawn_t{}
    if i < ui.tree.drawn.len() {
        position = ui.tree.drawn[i]
        unscrolled.x = position.x
        unscrolled.y = position.y
    }
    var caster = box_shadow_caster(sh.value, paint_boxed(nd.style, unscrolled, scale))
    if !caster[0] { return (false, render.rect_t{}) }
    var blur = sh.value.blur + 2.0 as f32 / scale
    var ink = caster[1].inset(-blur, -blur)
    ink.x += (position.shift_x as f32) / scale
    ink.y += (position.shift_y as f32) / scale
    return (true, ink)
}

fn context_damage_reach(ptr<ui_core_t> ui, ptr<context_damage_state_t> st, int i, f32 pad):render.rect_t {
    return context_damage_reach_in(ui, i, pad, st.clip_cache[i])
}

// Context::reach(i, pad) where node i is clipped to `clip`: what it paints, its ring and shadow included.
fn context_damage_reach_in(ptr<ui_core_t> ui, int i, f32 pad, render.rect_t clip):render.rect_t {
    if (*ui).tree.transforms.len() > 0 { return context_damage_reach_slow(ui, i, pad, clip) }
    var drawn = 0 as anyptr
    if i < ui.tree.drawn.len() { drawn = &(*ui).tree.drawn[i] as anyptr }
    var scale = (*ui).layout_scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    var out = render.rect_t{}
    if damage_reach_asm(&(*ui).tree.nodes[i] as anyptr, &(*ui).elements[i] as anyptr, drawn, scale, pad, &clip as anyptr, &out as anyptr) == 0 {
        return out
    }
    return context_damage_reach_slow(ui, i, pad, clip)
}

// context_damage_reach_in of a node whose shadow is cast from its border box, which snaps to pixels.
fn context_damage_reach_slow(ptr<ui_core_t> ui, int i, f32 pad, render.rect_t clip):render.rect_t {
    var nd = &(*ui).tree.nodes[i]
    var style = &nd.style
    var ring = 0.0 as f32
    if style.has_ring { ring = style.ring_width; if ring < 0.0 { ring = 0.0 } }
    // `pad` is in window pixels: under a transform that shrinks, more of them in its space.
    var t = (*ui).tree.transform_of(i)
    var local_pad = pad
    if t.scale < 1.0 { local_pad = pad / t.scale }
    var out = ring + local_pad
    var r = nd.rect
    var kind = ui.elements[i].kind
    if kind == UI_CORE_CONTENT_SWITCH { out += 2.0 }
    if kind == UI_CORE_CONTENT_TEXT || kind == UI_CORE_CONTENT_RICH {
        out += ui.elements[i].text_overflow
        if kind == UI_CORE_CONTENT_RICH { out += 5.0 }
        if nd.content_w > r.w { r.w = nd.content_w }
        if nd.content_h > r.h { r.h = nd.content_h }
    }
    var reach = t.rect(r.inset(-out, -out))
    if style.has_shadow {
        var sh = context_damage_shadow_ink_slow(ui, i)
        if sh[0] { reach = context_damage_union(reach, sh[1]) }
    }
    var clipped = reach.intersect(clip)
    if context_damage_visible(clipped) { return clipped }
    return render.rect_new(0.0, 0.0, 0.0, 0.0)
}

// damage.rs Content::Input: mono and the caret, the text's bytes, the composition, the selection, the
// lines (where each starts and ends in the text), the highlights, the caret and scroll floats,
// whether the placeholder shows and whether the input has focus.
fn context_damage_hash_input(ptr<render.fx_hasher_t> h, ptr<ui_core_t> ui, ptr<ui_core_content_t> it):void {
    var c = ui.input_of(it)
    var st = &ui.ctx.text_inputs
    var t = c.text
    [u64; 6] head = [
        (2 as u64) | (context_damage_bool_word(c.mono) << 8) | (context_damage_bool_word(c.caret) << 16),
        (t.end - t.start) as u64,
        (c.preedit.start as u64) | ((c.preedit.end as u64) << 32),
        (c.converting.start as u64) | ((c.converting.end as u64) << 32),
        (c.selection.start as u64) | ((c.selection.end as u64) << 32),
        c.rows as u64,
    ]
    h.hash = render.fx_hash_u64s(h.hash, &head[0] as anyptr, 6)
    var s = (*ui).strings
    var told = c.revision != 0
    if told { h.write_u64(c.revision) }
    if !told && t.end > t.start { h.hash = render.fx_hash_str(h.hash, &s[t.start as int] as anyptr, (t.end - t.start) as int) }
    if !told && c.lines.end > c.lines.start {
        h.hash = ui_text_input_hash_lines(h.hash, &st.lines[c.lines.start as int] as anyptr, (c.lines.end - c.lines.start) as int, t.start as int)
    }
    var hi = c.highlights.start as int
    for hi < c.highlights.end as int {
        var mark = st.highlights[hi]
        h.write_u64((mark.start as u64) | ((mark.end as u64) << 32))
        context_damage_hash_color(h, mark.color)
        hi += 1
    }
    h.hash = render.fx_hash_u32s(h.hash, &c.caret_x as anyptr, 6)
    h.write_u64(context_damage_bool_word(c.placeholder) | (context_damage_bool_word(c.focused) << 8))
}

fn context_damage_hash_item(ptr<render.fx_hasher_t> h, ptr<ui_core_t> ui, int index, f32 opacity):void {
    var it = &ui.elements[index]
    var node = &ui.tree.nodes[index]
    var style = &node.style
    h.hash = render.fx_hash_u32s(h.hash, &node.rect.w as anyptr, 2)
    h.hash = render.fx_hash_u32s(h.hash, &style.radius.top_left as anyptr, 4)
    h.write_u64(context_damage_bool_word(style.clip))
    h.hash = render.fx_hash_u32s(h.hash, &style.padding.left as anyptr, 4)
    h.write_u64(context_damage_bool_word(style.has_background))
    context_damage_hash_color(h, style.background)
    h.write_u64(context_damage_bool_word(style.has_gradient))
    if style.has_gradient {
        h.write_u64(style.gradient.shape.kind as u64)
        h.write_u32(context_damage_f32_bits(style.gradient.shape.angle))
        var gi = 0
        for gi < 3 {
            h.write_u32(style.gradient.colors[gi])
            h.write_u32(style.gradient.at[gi] as u32)
            gi += 1
        }
        h.write_u64(context_damage_bool_word(style.gradient.has_via))
    }
    h.write_u64(context_damage_bool_word(style.has_border))
    h.write_u64(style.border_style as u64)
    if style.has_border {
        h.write_u32(context_damage_f32_bits(style.border_width))
        context_damage_hash_color(h, style.border_color)
    }
    h.write_u64(context_damage_bool_word(style.has_ring))
    if style.has_ring {
        h.write_u32(context_damage_f32_bits(style.ring_width))
        context_damage_hash_color(h, style.ring_color)
    }
    // the visible shadow's blur, offset, spread and color, read where outer_shadow takes them
    if style.shadow_visible() {
        h.write_u32(context_damage_f32_bits(style.shadow.blur))
        h.write_u32(context_damage_f32_bits(style.shadow_offset_x))
        h.write_u32(context_damage_f32_bits(style.shadow.offset))
        h.write_u32(context_damage_f32_bits(style.shadow_spread))
        context_damage_hash_color(h, style.shadow.color)
    }
    h.write_u32(context_damage_f32_bits(opacity))
    h.write_u8(it.kind as u8)
    if it.kind == UI_CORE_CONTENT_INPUT {
        context_damage_hash_input(h, ui, it)
    } else if it.kind == UI_CORE_CONTENT_TEXT {
        // damage.rs Content::Text: its bytes, font, line box, ellipsis, align, color and lines (where each starts
        // and ends in the text); where the text lies in Context::strings is left out, as earlier text moves it.
        var s = (*ui).strings
        var a = it.text.start as int
        var b = it.text.end as int
        if a < 0 { a = 0 }
        if b > s.len() { b = s.len() }
        if b < a { b = a }
        // hash_font: letter spacing counts only when not zero
        var spacing = 0 as u64
        if it.font.letter_spacing != 0.0 as f32 { spacing = context_damage_f32_bits(it.font.letter_spacing) as u64 }
        // The selection is folded into the length's word, as the asm hash does.
        var selection = (it.selection.start as u64) | ((it.selection.end as u64) << 32)
        [u64; 14] fields = [
            ((b - a) as u64) ^ selection, context_damage_f32_bits(it.font.size) as u64,
            it.font.weight as u64, it.font.kind as u64, it.font.custom_index as u64,
            context_damage_bool_word(it.font.italic), context_damage_bool_word(it.font.tabular_nums), spacing,
            context_damage_f32_bits(it.text_line_box.line) as u64, context_damage_f32_bits(it.text_line_box.advance) as u64,
            context_damage_f32_bits(it.text_line_box.glyphs) as u64,
            context_damage_bool_word(it.text_ellipsis) | ((it.align as u64) << 32),
            // hash_color: the bits of r, g, b and a
            (context_damage_f32_bits(it.color.r) as u64) | ((context_damage_f32_bits(it.color.g) as u64) << 32),
            (context_damage_f32_bits(it.color.b) as u64) | ((context_damage_f32_bits(it.color.a) as u64) << 32),
        ]
        h.hash = render.fx_hash_u64s(h.hash, &fields[0] as anyptr, 14)
        var li = it.text_lines_start as int
        var le = it.text_lines_end as int
        if le > (*ui).text_lines.len() { le = (*ui).text_lines.len() }
        for li < le {
            var line = (*ui).text_lines[li]
            h.write_u64(((line.start - it.text.start) as u64) | (((line.end - it.text.start) as u64) << 32))
            li += 1
        }
        if b > a { h.write(&s[a] as anyptr, b - a) }
    } else if it.kind == UI_CORE_CONTENT_CHECK {
        h.write_u32(context_damage_f32_bits(it.check_checked))
        h.write_u32(context_damage_f32_bits(it.check_mixed))
        h.write_u32(context_damage_f32_bits(it.check_hover))
    } else if it.kind == UI_CORE_CONTENT_SWITCH {
        h.write_u32(context_damage_f32_bits(it.switch_on))
        h.write_u32(context_damage_f32_bits(it.switch_hover))
        h.write_u32(context_damage_f32_bits(it.switch_press))
        context_damage_hash_color(h, it.thumb)
    } else if it.kind == UI_CORE_CONTENT_RADIO {
        h.write_u32(context_damage_f32_bits(it.radio_on))
        h.write_u32(context_damage_f32_bits(it.radio_hover))
    } else if it.kind == UI_CORE_CONTENT_IMAGE {
        // damage.rs: (7u8, bitmap.key(), bitmap.size()); the alt text draws nothing.
        var image = ui.image_of(it)
        h.write_u32(image.bitmap.width)
        h.write_u32(image.bitmap.height)
        h.write_u64(image.bitmap.key)
    } else if it.kind == UI_CORE_CONTENT_RICH {
        // Content::Rich: its text, selection and align, font, metrics, color and ellipsis, then
        // each run's look and each piece's place.
        var rich = ui.rich_of(it)
        var s = (*ui).strings
        var ta = it.text.start as int
        var tb = it.text.end as int
        h.write_u64((tb - ta) as u64)
        if tb > ta { h.write(&s[ta] as anyptr, tb - ta) }
        h.write_u64((it.selection.start as u64) | ((it.selection.end as u64) << 32))
        h.write_u64(it.align as u64)
        context_damage_hash_font(h, it.font)
        h.write_u32(context_damage_f32_bits(it.text_line_box.line))
        h.write_u32(context_damage_f32_bits(it.text_line_box.advance))
        h.write_u32(context_damage_f32_bits(it.text_line_box.glyphs))
        context_damage_hash_color(h, it.color)
        h.write_u64(context_damage_bool_word(rich.has_ellipsis))
        if rich.has_ellipsis { h.write_u32(context_damage_f32_bits(rich.ellipsis)) }
        var run_index = rich.runs.start as int
        for run_index < rich.runs.end as int {
            var run = &(*ui).runs[run_index]
            var look = &run.look
            h.write_u64(((run.text_start - it.text.start) as u64) | (((run.text_end - it.text.start) as u64) << 32))
            context_damage_hash_font(h, look.font)
            context_damage_hash_color(h, look.color)
            h.write_u64(context_damage_bool_word(look.has_background))
            if look.has_background { context_damage_hash_color(h, look.background) }
            h.write_u32(context_damage_f32_bits(look.pad))
            h.write_u32(context_damage_f32_bits(look.radius))
            h.write_u32(context_damage_f32_bits(look.underline))
            h.write_u32(context_damage_f32_bits(run.ring))
            h.write_u64(context_damage_bool_word(look.line_through))
            run_index += 1
        }
        var piece_index = rich.pieces.start as int
        for piece_index < rich.pieces.end as int {
            var piece = &(*ui).pieces[piece_index]
            h.write_u64(((piece.text_start - it.text.start) as u64) | (((piece.text_end - it.text.start) as u64) << 32))
            h.write_u64((piece.row as u64) | (context_damage_bool_word(piece.rtl) << 32))
            h.write_u32(context_damage_f32_bits(piece.x))
            h.write_u32(context_damage_f32_bits(piece.w))
            h.write_u32(context_damage_f32_bits(piece.pad_left))
            h.write_u32(context_damage_f32_bits(piece.pad_right))
            piece_index += 1
        }
    } else if it.kind == UI_CORE_CONTENT_DRAWING {
        h.write_u64(it.draw_hash)
        h.write_u64((it.draw_end - it.draw_start) as u64)
    } else if it.kind == UI_CORE_CONTENT_CUSTOM {
        h.write_u32(it.custom_tag)
        h.write_u64(context_damage_bool_word(it.custom_has_rev))
        if it.custom_has_rev {
            h.write_u64(it.custom_rev)
        } else {
            h.write_u64((*ui).frame)
        }
    }
}

fn context_damage_state_t.build_paint_slow(*self, ptr<ui_core_t> ui, int ni):void {
    var nd = &(*ui).tree.nodes[ni]
    var ink = context_damage_reach(ui, self, ni, 2.0)
    var h = render.fx_hasher_new()
    context_damage_hash_item(&h, ui, ni, self.opacity_cache[ni])
    var t = (*ui).tree.transform_of(ni)
    var transformed = !t.is_identity()
    if transformed { h.write_u32(context_damage_f32_bits(t.scale)) }
    var look = h.finish()
    var drawn = layout_drawn_t{}
    if ni < (*ui).tree.drawn.len() {
        drawn = (*ui).tree.drawn[ni]
    }
    h.hash = render.fx_hash_u32s(h.hash, &ink.x as anyptr, 4)
    h.hash = render.fx_hash_u32s(h.hash, &drawn.x as anyptr, 4)
    if transformed { h.hash = render.fx_hash_u32s(h.hash, &t.x as anyptr, 2) }
    self.paints[ni] = context_damage_paint_t{
        ink: ink,
        drawn_x: drawn.x,
        drawn_y: drawn.y,
        drawn_dx: drawn.shift_x,
        drawn_dy: drawn.shift_y,
        w: nd.rect.w,
        h: nd.rect.h,
        look: look,
        hash: h.finish(),
        parent: nd.parent,
        pinned: nd.has_pin,
    }
}

fn context_damage_state_t.build_paints(*self, ptr<ui_core_t> ui):void {
    var n = ui.tree.nodes.len()
    frame_vec_truncate(&self.paints, n)
    for self.paints.len() < n {
        self.paints.push(context_damage_paint_t{})
    }
    self.top_layer = 0
    if n == 0 { return }
    var ctx = damage_build_ctx_t{
        nodes: &(*ui).tree.nodes[0] as anyptr,
        elements: &(*ui).elements[0] as anyptr,
        clips: &self.clip_cache[0] as anyptr,
        opacities: &self.opacity_cache[0] as anyptr,
        layers: &self.layer_cache[0] as anyptr,
        paints: &self.paints[0] as anyptr,
        count: n,
        drawn_len: (*ui).tree.drawn.len(),
        strings_len: (*ui).strings.len(),
        text_lines_len: (*ui).text_lines.len(),
    }
    if ctx.text_lines_len > 0 { ctx.text_lines = &(*ui).text_lines[0] as anyptr }
    if ctx.drawn_len > 0 { ctx.drawn = &(*ui).tree.drawn[0] as anyptr }
    if ctx.strings_len > 0 { ctx.strings = (*ui).strings.ref() }
    if (*ui).tree.transforms.len() > 0 {
        // Under transforms every paint maps its ink to the window and hashes its transform.
        var k = 0
        for k < n {
            self.build_paint_slow(ui, k)
            if self.layer_cache[k] > self.top_layer { self.top_layer = self.layer_cache[k] }
            k += 1
        }
        self.hash_scoped_inks(ui)
        return
    }
    var fallbacks = damage_build_paints_asm(&ctx as anyptr)
    self.top_layer = ctx.top_layer
    if fallbacks > 0 {
        var i = 0
        for i < n {
            var parent = self.paints[i].parent
            if parent == (DAMAGE_FALLBACK_SENTINEL as u32) {
                self.build_paint_slow(ui, i)
            } else if parent == (DAMAGE_SHADOW_SENTINEL as u32) {
                self.seal_shadow(ui, i)
            }
            i += 1
        }
    }
    self.hash_scoped_inks(ui)
}

// Paint::hash: a change of the app's theme redraws everything; a scoped one counts per node.
fn context_damage_state_t.hash_scoped_inks(*self, ptr<ui_core_t> ui):void {
    var n = (*ui).tree.nodes.len()
    if (*ui).node_scopes.len() != n { return }
    var words = @sizeof(paint_ink_t) / 4
    var i = 0
    for i < n {
        var k = (*ui).node_scopes[i]
        if k > 0 {
            var ink = (*ui).theme_scopes[(k - 1) as int].ink
            var p = &self.paints[i]
            p.look = render.fx_hash_u32s(p.look, &ink as anyptr, words)
            p.hash = render.fx_hash_u32s(p.hash, &ink as anyptr, words)
        }
        i += 1
    }
}

// The ink and hash of node `ni`, which casts a shadow: damage_build_paints_asm left the rest of its paint.
fn context_damage_state_t.seal_shadow(*self, ptr<ui_core_t> ui, int ni):void {
    var p = &self.paints[ni]
    p.ink = context_damage_reach(ui, self, ni, 2.0)
    p.parent = (*ui).tree.nodes[ni].parent
    damage_paint_seal_asm(p as anyptr)
}

fn context_damage_state_t.scrolled_now(*self, ptr<ui_core_t> ui):void {
    context_damage_clear_scrolled(&self.scrolled)
    var i = 0
    for i < (*ui).scroll_areas.len() {
        var a = (*ui).scroll_areas[i]
        var nd = &(*ui).tree.nodes[a.node as int]
        var duplicate = false
        if self.scrolled.len() > 0 {
            var last = self.scrolled[self.scrolled.len() - 1]
            if last.node_start == a.node { duplicate = true }
        }
        if !duplicate {
            var look = 0 as u64
            if (a.node as int) < self.paints.len() { look = self.paints[a.node as int].look }
            self.scrolled.push(context_damage_scrolled_t{
                id: a.id,
                node_start: a.node,
                node_end: nd.end,
                rect: nd.rect,
                clip: self.clip_cache[a.node as int],
                offset_x: nd.scroll_x,
                offset_y: nd.scroll_y,
                look: look,
            })
        }
        i += 1
    }
}

fn context_damage_state_t.under_rounded_clip(*self, ptr<ui_core_t> ui, int i):bool {
    if i < 0 || i >= (*ui).tree.nodes.len() { return false }
    var cur = i
    var running = true
    for running {
        var nd = &(*ui).tree.nodes[cur]
        if nd.style.clip && nd.style.radius.max() > 0.0 as f32 { return true }
        if nd.parent == layout_none() || nd.has_float { return false }
        cur = nd.parent as int
    }
    return false
}

fn context_damage_rect_same(render.rect_t a, render.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn context_damage_moved_ink(context_damage_paint_t p, f32 by_x, f32 by_y, render.rect_t clip):render.rect_t {
    return render.rect_new(p.ink.x + by_x, p.ink.y + by_y, p.ink.w, p.ink.h).intersect(clip)
}

// damage.rs placed(p, size): both paints are placed with the size node i has now, a's.
fn context_damage_placed_equal(ptr<context_damage_paint_t> a, ptr<context_damage_paint_t> b, f32 scale):bool {
    var w = a.w
    var h = a.h
    var ra = render.rect_new(a.drawn_x, a.drawn_y, w, h).to_pixels(scale)
    var rb = render.rect_new(b.drawn_x, b.drawn_y, w, h).to_pixels(scale)
    if ra.x0 != rb.x0 || ra.y0 != rb.y0 || ra.x1 != rb.x1 || ra.y1 != rb.y1 { return false }
    var ma = paint_round_half_up((a.drawn_y + h / (2.0 as f32)) * scale)
    var mb = paint_round_half_up((b.drawn_y + h / (2.0 as f32)) * scale)
    return ma == mb
}

fn context_damage_pinned(ptr<context_damage_paint_t> p, u32 area_node):bool {
    return p.pinned && p.parent == area_node
}

fn context_damage_state_t.moved_area(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):(bool, context_damage_moved_t) {
    var none = context_damage_moved_t{}
    // Overlays draw on higher layers, over whatever moves; a wallpaper stays in place behind it.
    if self.top_layer > 0 || rr.state.wallpaper != null { return (false, none) }
    var found = false
    var now_idx = -1
    var before_idx = -1
    var i = 0
    for i < self.scrolled.len() {
        var now = self.scrolled[i]
        var bj = -1
        var j = 0
        for j < self.scrolled_before.len() {
            var b = self.scrolled_before[j]
            if b.id == now.id {
                if b.offset_x != now.offset_x || b.offset_y != now.offset_y { bj = j }
                break
            }
            j += 1
        }
        if bj >= 0 {
            if found { return (false, none) }
            found = true
            now_idx = i
            before_idx = bj
        }
        i += 1
    }
    if !found { return (false, none) }
    var now = self.scrolled[now_idx]
    var before = self.scrolled_before[before_idx]
    // Its own node must be drawn as before: same rect, clip and look.
    if !context_damage_rect_same(now.rect, before.rect) || !context_damage_rect_same(now.clip, before.clip) || now.look != before.look {
        return (false, none)
    }
    var start = now.node_start as int
    var end = now.node_end as int
    var style = (*ui).tree.nodes[start].style
    var plain = ui.elements[start].kind == UI_CORE_CONTENT_BOX && !style.has_gradient && style.radius.top_left == 0.0 as f32
    plain = plain && style.radius.top_right == 0.0 as f32 && style.radius.bottom_right == 0.0 as f32 && style.radius.bottom_left == 0.0 as f32
    plain = plain && !style.has_border && !style.has_outset() && self.opacity_cache[start] >= 1.0 as f32
    var lw = rr.state.logical_size()
    var clip = now.clip.intersect(render.rect_new(0.0 as f32, 0.0 as f32, lw[0], lw[1]))
    var by_px_x = before.offset_x - now.offset_x
    var by_px_y = before.offset_y - now.offset_y
    if !plain || !context_damage_visible(clip) || (by_px_x == 0 && by_px_y == 0) || !self.corners_over(ui, start, clip, &none) {
        return (false, context_damage_moved_t{})
    }
    if (*ui).tree.transforms.len() > 0 {
        var ti = start
        for ti < end {
            if !(*ui).tree.transforms[ti].is_identity() || (*ui).tree.nodes[ti].child_transform != 0 { return (false, none) }
            ti += 1
        }
    }
    // A custom area is not moved by whole pixels unless scale is exact.
    var sc_check = (*ui).layout_scale
    if sc_check <= 0.0 as f32 { sc_check = 1.0 as f32 }
    var exact_sc = sc_check == (1.0 as f32) || sc_check == (2.0 as f32) || sc_check == (3.0 as f32) || sc_check == (4.0 as f32)
    if !exact_sc {
        var ci = start + 1
        for ci < end {
            if ui.elements[ci].kind == UI_CORE_CONTENT_CUSTOM { return (false, none) }
            ci += 1
        }
    }
    // Nothing drawn after the area may cover its clip.
    i = end
    for i < (*ui).tree.nodes.len() {
        var r = context_damage_reach(ui, self, i, context_damage_text_pad(ui, i)).intersect(clip)
        if context_damage_visible(r) { return (false, none) }
        i += 1
    }
    // Behind the area (if it is not opaque itself) only boxes may cover it, of one color but for round corners.
    var opaque_bg = style.has_background && style.background.a >= 1.0 as f32
    if !opaque_bg {
        i = 0
        for i < start {
            var kreach = context_damage_reach(ui, self, i, context_damage_text_pad(ui, i)).intersect(clip)
            if context_damage_visible(kreach) {
                if !none.lies_under(&(*ui).tree.nodes[i], ui.elements[i].kind, clip, rr.state.scale) { return (false, none) }
            }
            i += 1
        }
    }
    // A move the surface makes without copying the area costs less than drawing anything again; where it copies,
    // only shadows are dear enough to pay for it.
    if !self.force_move && !rr.moves_free(clip, by_px_x) {
        var shadowed = 0.0 as f32
        i = start + 1
        for i < end {
            var sh = context_damage_shadow_ink(ui, i)
            if sh[0] {
                var sclip = self.clip_cache[i]
                var sr = sh[1].intersect(sclip).intersect(clip)
                if context_damage_visible(sr) { shadowed += sr.w * sr.h }
            }
            i += 1
        }
        var area = clip.w * clip.h
        if shadowed * context_damage_shadow_cost() < area { return (false, none) }
    }
    var scale = (*ui).layout_scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    return (true, context_damage_moved_t{
        now_start: now.node_start,
        now_end: now.node_end,
        before_start: before.node_start,
        before_end: before.node_end,
        clip: clip,
        by_x: (by_px_x as f32) / scale,
        by_y: (by_px_y as f32) / scale,
        by_px_x: by_px_x,
        by_px_y: by_px_y,
        corners: none.corners,
        corner_count: none.corner_count,
    })
}

// Collects in `out` the round corners, within `clip`, of what node `i` lies in and is clipped to. False when there are
// too many. damage.rs moves nothing under a rounded clip.
fn context_damage_state_t.corners_over(*self, ptr<ui_core_t> ui, int i, render.rect_t clip, ptr<context_damage_moved_t> out):bool {
    var at = i
    for at >= 0 && at < (*ui).tree.nodes.len() {
        var node = &(*ui).tree.nodes[at]
        var most = node.style.radius.max()
        if node.style.clip && most > 0.0 as f32 {
            if !out.add_corners(node.rect, most, clip) { return false }
        }
        if node.parent == layout_none() || node.has_float { return true }
        at = node.parent as int
    }
    return true
}

// Adds what of the four corners of `rect`, each `radius` wide, lies in `clip`. False when there are too many.
fn context_damage_moved_t.add_corners(*self, render.rect_t rect, f32 radius, render.rect_t clip):bool {
    // A pixel more for the edge of the arcs.
    var r = radius + 1.0 as f32
    var k = 0
    for k < 4 {
        var x = rect.x - 1.0 as f32
        var y = rect.y - 1.0 as f32
        if k % 2 == 1 { x = rect.x + rect.w - r }
        if k >= 2 { y = rect.y + rect.h - r }
        var corner = render.rect_new(x, y, r + 1.0 as f32, r + 1.0 as f32).intersect(clip)
        k += 1
        if !context_damage_visible(corner) { continue }
        if self.corner_count == 8 { return false }
        self.corners[self.corner_count] = corner
        self.corner_count += 1
    }
    return true
}

// Whether `node` draws one color all over `clip`, but for its round corners, which are added to those of the move.
// damage.rs takes boxes without corners and borders alone.
fn context_damage_moved_t.lies_under(*self, ptr<node_t> node, int kind, render.rect_t clip, f32 scale):bool {
    var style = &node.style
    if kind != UI_CORE_CONTENT_BOX || style.has_gradient || style.has_outset() { return false }
    var edge = 0.0 as f32
    if style.has_border { edge = paint_line_width(style.border_width, scale) }
    var r = node.rect
    if r.x + edge > clip.x || r.y + edge > clip.y || r.right() - edge < clip.right() || r.bottom() - edge < clip.bottom() { return false }
    var radius = style.radius.max()
    return radius <= 0.0 as f32 || self.add_corners(r, radius, clip)
}

// The damage at the corners of what a moved area is clipped to: there, and where their pixels were moved to.
fn context_damage_moved_t.declare_corners(*self, ptr<render.renderer_software_t> rr):f32 {
    var area = 0.0 as f32
    var i = 0
    for i < self.corner_count {
        var c = self.corners[i]
        i += 1
        area += context_damage_add(rr, c)
        area += context_damage_add(rr, render.rect_new(c.x + self.by_x, c.y + self.by_y, c.w, c.h).intersect(self.clip))
    }
    return area
}

fn context_damage_text_pad(ptr<ui_core_t> ui, int i):f32 {
    var kind = ui.elements[i].kind
    if kind == UI_CORE_CONTENT_TEXT || kind == UI_CORE_CONTENT_RICH || kind == UI_CORE_CONTENT_INPUT { return 2.0 as f32 }
    return 0.0 as f32
}

// Node j of the painted frame, outside of the area that moves, is gone or looks different: where it lay over the area, its
// pixels move along. damage.rs leaves them there.
fn context_damage_state_t.declare_carried(*self, ptr<render.renderer_software_t> rr, int j, ptr<context_damage_moved_t> m):f32 {
    var over = self.painted[j].ink.intersect(m.clip)
    return context_damage_add(rr, render.rect_new(over.x + m.by_x, over.y + m.by_y, over.w, over.h).intersect(m.clip))
}

fn context_damage_state_t.declare_moved(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, context_damage_moved_t m):f32 {
    rr.state.scroll_next_frame(m.clip, m.by_x, m.by_y)
    var area = (context_damage_absf(m.by_x) * m.clip.h) + (context_damage_absf(m.by_y) * m.clip.w) + m.declare_corners(rr)
    var now_start = m.now_start as int
    var now_end = m.now_end as int
    var before_start = m.before_start as int
    var before_end = m.before_end as int
    var i = 0
    // Outside: pair from the start.
    var lim = now_start
    if before_start > lim { lim = before_start }
    for i < lim {
        var a_ok = i < now_start
        var b_ok = i < before_start
        if a_ok && b_ok {
            if self.paints[i].hash != self.painted[i].hash { area += self.declare_changed(ui, rr, i, i) + self.declare_carried(rr, i, &m) }
        } else if a_ok {
            if context_damage_visible(self.paints[i].ink) { rr.state.damage_next_frame(self.paints[i].ink); area += self.paints[i].ink.w * self.paints[i].ink.h }
        } else if b_ok {
            area += context_damage_add(rr, self.painted[i].ink) + self.declare_carried(rr, i, &m)
        }
        i += 1
    }
    // Outside: pair from the end.
    var tail_now = self.paints.len() - now_end
    var tail_before = self.painted.len() - before_end
    var tail_max = tail_now
    if tail_before > tail_max { tail_max = tail_before }
    var k = 0
    for k < tail_max {
        var a_ok2 = k < tail_now
        var b_ok2 = k < tail_before
        if a_ok2 && b_ok2 {
            if self.paints[now_end + k].hash != self.painted[before_end + k].hash {
                area += self.declare_changed(ui, rr, now_end + k, before_end + k) + self.declare_carried(rr, before_end + k, &m)
            }
        } else if a_ok2 {
            var a2 = self.paints[now_end + k]
            if context_damage_visible(a2.ink) { rr.state.damage_next_frame(a2.ink); area += a2.ink.w * a2.ink.h }
        } else if b_ok2 {
            area += context_damage_add(rr, self.painted[before_end + k].ink) + self.declare_carried(rr, before_end + k, &m)
        }
        k += 1
    }
    var scale = (*ui).layout_scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    var inner_now_start = now_start + 1
    var inner_before_start = before_start + 1
    var inner_now_len = now_end - inner_now_start
    var inner_before_len = before_end - inner_before_start
    // Choose a row shift from probes, as damage.rs does: `same` when any probe pairs up with it,
    // else the first probe that pairs up with some row.
    var same = before_start - now_start
    var shift = same
    [int; 3] probes = [0, 0, 0]
    var probe_count = 0
    var quarter = 1
    for quarter <= 3 {
        var from = inner_now_start + inner_now_len * quarter / 4
        var pi = from
        for pi < now_end {
            var p = &self.paints[pi]
            if context_damage_visible(p.ink) && !context_damage_pinned(p, m.now_start) {
                probes[probe_count] = pi
                probe_count += 1
                break
            }
            pi += 1
        }
        quarter += 1
    }
    var shift_found = false
    var q = 0
    for q < probe_count {
        var jp = probes[q] + same
        if jp >= inner_before_start && jp < before_end && self.moved_along(ui, probes[q], jp, &m, scale) {
            shift_found = true
            break
        }
        q += 1
    }
    q = 0
    for !shift_found && q < probe_count {
        var jj = inner_before_start
        for jj < before_end {
            if self.moved_along(ui, probes[q], jj, &m, scale) {
                shift = jj - probes[q]
                shift_found = true
                break
            }
            jj += 1
        }
        q += 1
    }
    var ii = inner_now_start
    for ii < now_end {
        var j2 = ii + shift
        var paired = j2 >= inner_before_start && j2 < before_end
        if paired && self.moved_along(ui, ii, j2, &m, scale) {
            // Moved unchanged: pixels come from scroll_next_frame.
        } else {
            if context_damage_visible(self.paints[ii].ink) { rr.state.damage_next_frame(self.paints[ii].ink); area += self.paints[ii].ink.w * self.paints[ii].ink.h }
            if paired {
                var mi = context_damage_moved_ink(self.painted[j2], m.by_x, m.by_y, m.clip)
                if context_damage_visible(mi) { rr.state.damage_next_frame(mi); area += mi.w * mi.h }
            }
        }
        ii += 1
    }
    var bj = inner_before_start
    for bj < before_end {
        var i3 = bj - shift
        var inside = i3 >= inner_now_start && i3 < now_end
        if !inside {
            var mi2 = context_damage_moved_ink(self.painted[bj], m.by_x, m.by_y, m.clip)
            if context_damage_visible(mi2) { rr.state.damage_next_frame(mi2); area += mi2.w * mi2.h }
        }
        bj += 1
    }
    return area
}

fn context_damage_absf(f32 v):f32 { if v < 0.0 { return -v }; return v }

fn context_damage_state_t.moved_along(*self, ptr<ui_core_t> ui, int i, int j, ptr<context_damage_moved_t> m, f32 scale):bool {
    if i < 0 || i >= self.paints.len() || j < 0 || j >= self.painted.len() { return false }
    var a = &self.paints[i]
    var b = &self.painted[j]
    if context_damage_pinned(a, m.now_start) || context_damage_pinned(b, m.before_start) { return false }
    if a.look != b.look { return false }
    if b.drawn_dx + m.by_px_x != a.drawn_dx || b.drawn_dy + m.by_px_y != a.drawn_dy { return false }
    return context_damage_placed_equal(a, b, scale) && !self.ring_turns(ui, i, j, scale)
}

pub fn context_damage_state_t.declare_hints(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):void {
    self.keep_up(ui)
    self.scan_hints(ui, rr)
}

// What is drawn before a box that is filled along with the background: the nodes before `until`, with a rectangle around
// all of them, and one around those there was no room for in non_base.
type context_damage_inks_t = struct {
    int until
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    bool has_more
    render.rect_t more
}

fn context_damage_outset(ptr<style_t> style):bool {
    return (style.has_ring && style.ring_width > 0.0 as f32) || style.shadow_visible()
}

// Whether a box of this style draws nothing.
fn context_damage_empty(ptr<style_t> style):bool {
    return (!style.has_background || style.background.a <= 0.0) && !style.has_gradient && !style.has_border && !context_damage_outset(style)
}

// Whether a box of this style is a rectangle of one color that covers what is under it.
fn context_damage_plain(ptr<style_t> style):bool {
    return context_damage_ground(style) == GROUND_FLAT && !style.has_border && !context_damage_outset(style)
}

// Adds what the nodes before `until` draw.
fn context_damage_state_t.gather_inks(*self, ptr<ui_core_t> ui, ptr<context_damage_inks_t> inks, int until, render.rect_t window):void {
    var i = inks.until
    inks.until = until
    for i < until {
        var at = i
        i += 1
        if self.layer_cache[at] != 0 as u32 || self.opacity_cache[at] <= 0.0 as f32 { continue }
        var kind = (*ui).elements[at].kind
        if kind == UI_CORE_CONTENT_BOX || kind == UI_CORE_CONTENT_RULE {
            if self.based[at] || (self.opacity_cache[at] >= 1.0 as f32 && context_damage_empty(&(*ui).tree.nodes[at].style)) { continue }
        }
        var pad = 0.0 as f32
        if kind == UI_CORE_CONTENT_TEXT || kind == UI_CORE_CONTENT_RICH || kind == UI_CORE_CONTENT_INPUT { pad = 2.0 as f32 }
        var ink = context_damage_reach(ui, self, at, pad).intersect(window)
        if !context_damage_visible(ink) { continue }
        var count = self.non_base.len()
        if count > 0 {
            var last = &self.non_base[count - 1]
            if ink.x >= last.x && ink.y >= last.y && ink.x + ink.w <= last.x + last.w && ink.y + ink.h <= last.y + last.h { continue }
        }
        if count == CONTEXT_DAMAGE_INKS {
            if inks.has_more { inks.more = context_damage_union(inks.more, ink) } else { inks.more = ink }
            inks.has_more = true
            continue
        }
        self.non_base.push(ink)
        if ink.x < inks.x0 { inks.x0 = ink.x }
        if ink.y < inks.y0 { inks.y0 = ink.y }
        if ink.x + ink.w > inks.x1 { inks.x1 = ink.x + ink.w }
        if ink.y + ink.h > inks.y1 { inks.y1 = ink.y + ink.h }
    }
}

// Whether `rect` lies over something gathered.
fn context_damage_state_t.over_inks(*self, ptr<context_damage_inks_t> inks, render.rect_t rect):bool {
    if inks.has_more && context_damage_visible(inks.more.intersect(rect)) { return true }
    var x1 = rect.x + rect.w
    var y1 = rect.y + rect.h
    // Rows of a list come one below the other: most lie clear of all that was drawn before them.
    if rect.x >= inks.x1 || x1 <= inks.x0 || rect.y >= inks.y1 || y1 <= inks.y0 { return false }
    var i = 0
    var count = self.non_base.len()
    for i < count {
        var ink = &self.non_base[i]
        if rect.x < ink.x + ink.w && x1 > ink.x && rect.y < ink.y + ink.h && y1 > ink.y { return true }
        i += 1
    }
    return false
}

// Finds the boxes that can be filled along with the background: flat ones that lie in nothing but such boxes and empty
// ones, and over nothing drawn before them. Only what lies in those is gone through, and what is drawn before a box only
// up to the last of them.
fn context_damage_state_t.scan_hints(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):void {
    context_damage_clear_base(&self.base)
    context_damage_clear_bool(&self.based)
    context_damage_clear_rect(&self.non_base)
    self.prepare(ui)
    var n = (*ui).tree.nodes.len()
    var last_candidate = -1
    self.hints_fixed = false
    self.hints_scale = rr.state.scale
    if n == 0 {
        rr.state.base_next_frame(0 as anyptr as ptr<render.frame_base_rect_t>, 0)
        return
    }
    libc.memset(frame_vec_overwrite(&self.based, n), 0, (n * @sizeof(bool)) as u64)
    var lw = rr.state.logical_size()
    var window = render.rect_new(0.0 as f32, 0.0 as f32, lw[0], lw[1])
    var scale = (*ui).layout_scale
    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
    var base_area = 0.0 as f32
    var inks = context_damage_inks_t{x0: 1.0e30 as f32, y0: 1.0e30 as f32, x1: -1.0e30 as f32, y1: -1.0e30 as f32}
    var i = 0
    for i < n {
        var nd = &(*ui).tree.nodes[i]
        if self.layer_cache[i] != 0 as u32 || self.opacity_cache[i] <= 0.0 as f32 {
            i = nd.end as int
            continue
        }
        var style = &nd.style
        var kind = (*ui).elements[i].kind
        var full = self.opacity_cache[i] >= 1.0 as f32
        var take = i != 0 && full && context_damage_plain(style)
        if take {
            last_candidate = i
            // damage.rs also leaves out a node under a transform; such a node has an ancestor with a child transform,
            // which nothing in is looked at.
            var rect = context_damage_drawn_rect(ui, i, self.clip_cache[i], scale).intersect(window)
            if context_damage_visible(rect) {
                self.gather_inks(ui, &inks, i, window)
                take = !self.over_inks(&inks, rect)
                if take {
                    self.base.push(render.frame_base_rect_t{rect: rect, color: style.background})
                    base_area += rect.w * rect.h
                }
            }
            self.based[i] = take
        }
        var has_content = kind != UI_CORE_CONTENT_BOX && kind != UI_CORE_CONTENT_RULE
        var rounded_clip = style.clip && style.radius.max() > 0.0 as f32
        if !has_content && !rounded_clip && nd.child_transform == 0 && (take || (full && context_damage_empty(style))) { i += 1 } else { i = nd.end as int }
    }
    var first_area = n
    i = 0
    for i < (*ui).scroll_areas.len() {
        var at = (*ui).scroll_areas[i].node as int
        if at < first_area { first_area = at }
        i += 1
    }
    self.hints_fixed = last_candidate < first_area
    if self.base.len() > CONTEXT_DAMAGE_BASE_LIMIT {
        context_damage_clear_base(&self.base)
        var bi2 = 0
        for bi2 < self.based.len() {
            self.based[bi2] = false
            bi2 += 1
        }
        base_area = 0.0 as f32
    }
    var cover_ok = false
    var cover_rect = render.rect_t{}
    var cover_area = 0.0 as f32
    i = 0
    for i < self.opaque.len() {
        var oi = self.opaque[i] as int
        if oi >= 0 && oi < n {
            if self.opacity_cache[oi] >= 1.0 as f32 && ((*ui).tree.transforms.len() == 0 || (*ui).tree.transforms[oi].is_identity()) && !self.under_rounded_clip(ui, oi) {
                var cr = (*ui).tree.nodes[oi].rect.intersect(self.clip_cache[oi]).intersect(window)
                if context_damage_visible(cr) && cr.w * cr.h > cover_area {
                    cover_ok = true
                    cover_rect = cr
                    cover_area = cr.w * cr.h
                }
            }
        }
        i += 1
    }
    if cover_ok && cover_area > base_area {
        context_damage_clear_base(&self.base)
        var ci = 0
        for ci < self.based.len() {
            self.based[ci] = false
            ci += 1
        }
        base_area = 0.0 as f32
        rr.state.cover_next_frame(cover_rect)
    } else if self.base.len() > 0 {
        rr.state.base_next_frame(&self.base[0], self.base.len())
    } else {
        rr.state.base_next_frame(0 as anyptr as ptr<render.frame_base_rect_t>, 0)
    }
}

pub fn context_damage_state_t.declare_damage(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):f32 {
    self.prepare(ui)
    return self.damage_prepared(ui, rr)
}

fn context_damage_state_t.same_theme(*self, ptr<ui_core_t> ui):bool {
    return self.has_painted && libc.memcmp(&self.previous_theme as anyptr, &ui.theme as anyptr, @sizeof(theme_t)) == 0
}

fn context_damage_state_t.declare_frame(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):f32 {
    var again = self.declare_again(ui, rr)
    if again[0] { return again[1] }
    self.declare_hints(ui, rr)
    return self.damage_prepared(ui, rr)
}

fn context_damage_state_t.damage_prepared(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):f32 {
    self.keep_up(ui)
    self.build_paints(ui)
    self.scrolled_now(ui)
    var lw = rr.state.logical_size()
    // The focus inspector draws over the frame wherever it likes: redraw all of it while it is
    // on, and once more when it is turned off, so that the outline leaves nothing behind.
    var inspected = ui.ctx.inspection.inspect || ui.ctx.inspection.inspected
    if !self.has_painted || !self.same_theme(ui) || self.painted_w != lw[0] || self.painted_h != lw[1] || self.painted_scale != (*ui).layout_scale || inspected {
        if inspected { rr.state.damage_next_frame(render.rect_t{x: 0.0, y: 0.0, w: lw[0], h: lw[1]}) }
        return lw[0] * lw[1]
    }
    var moved = self.moved_area(ui, rr)
    if rr.state.is_invalidated() {
        if moved[0] && moved[1].by_px_x == 0 { rr.turn_next_frame(moved[1].clip, moved[1].by_px_y) }
        return lw[0] * lw[1]
    }
    if moved[0] {
        return self.declare_moved(ui, rr, moved[1])
    }
    var shifted = self.declare_shifted(ui, rr)
    if shifted[0] {
        self.shifts += 1
        return shifted[1]
    }
    var area = self.declare_differences(ui, rr)
    if area == 0.0 as f32 {
        rr.state.damage_next_frame(render.rect_new(0.0 as f32, 0.0 as f32, 0.0 as f32, 0.0 as f32))
    }
    return area
}

pub fn context_damage_state_t.keep_paints(*self, ptr<ui_core_t> ui, f32 width, f32 height, f32 scale):void {
    if !self.behind {
        var tmp = self.paints
        self.paints = self.painted
        self.painted = tmp
    }
    var tmp2 = self.scrolled
    self.scrolled = self.scrolled_before
    self.scrolled_before = tmp2
    self.swap_caches()
    self.painted_serial = ui.keep_tree()
    self.painted_transformed = (*ui).tree.transforms.len() > 0
    self.painted_w = width
    self.painted_h = height
    self.painted_scale = scale
    self.previous_theme = ui.theme
    self.has_painted = true
}

// Damage state accessors on Context, mirroring cpui Context::declare_hints /
// declare_damage / keep_paints.
pub fn context_core_t.declare_hints(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):void {
    self.damage.declare_hints(ui, rr)
}
pub fn context_core_t.declare_damage(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):f32 {
    return self.damage.declare_damage(ui, rr)
}
pub fn context_core_t.keep_paints(*self, ptr<ui_core_t> ui, f32 width, f32 height, f32 scale):void {
    self.damage.keep_paints(ui, width, height, scale)
}
pub fn context_core_t.damage_state(*self):ptr<context_damage_state_t> {
    return &self.damage
}

pub fn context_core_t.damage_mark_opaque(*self, u32 node):void {
    var i = 0
    for i < self.damage.opaque.len() {
        if self.damage.opaque[i] == node { return }
        i += 1
    }
    self.damage.opaque.push(node)
}
pub fn context_core_t.damage_clear_opaque(*self):void {
    context_damage_clear_u32(&self.damage.opaque)
}
pub fn context_core_t.damage_is_based(*self, u32 node):bool {
    if (node as int) < self.damage.based.len() { return self.damage.based[node as int] }
    return false
}
