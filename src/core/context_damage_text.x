mod core

import libc
import reflect.{vec_t}
import cpui.src.font.{font_system_t, font_t, font_weight_step, text_direction_is_rtl, text_view}
import cpui.src.render

// What an edit changes of a text that stays where it is. damage.rs draws a changed node again whole;
// here the tree of the frame painted last is still around (ui_core_before_t), so the two texts are laid
// out side by side and only what lies after their first different glyph is damaged. Any doubt (another
// style, place, font, clip, a wrapped, faded, selected or right-to-left text) is answered with "no", and
// the node is drawn again whole.

// The one line `el` draws, as paint_sw_text_direct picks it: false where the text is wrapped.
fn context_damage_one_line(ptr<ui_core_content_t> el, ptr<vec<ui_core_range_t>> lines, ptr<ui_core_range_t> out):bool {
    *out = el.text
    var start = el.text_lines_start as int
    var count = el.text_lines_end as int - start
    if count > 1 { return false }
    if count == 1 && start < lines.len() { *out = (*lines)[start] }
    return true
}

fn context_damage_font_same(ptr<font_t> a, ptr<font_t> b):bool {
    return a.kind == b.kind && a.custom_index == b.custom_index && a.size == b.size && a.weight == b.weight && a.italic == b.italic && a.tabular_nums == b.tabular_nums && a.letter_spacing == b.letter_spacing
}

fn context_damage_color_same(ptr<render.color_t> a, ptr<render.color_t> b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}

fn context_damage_view(ptr<vec_t> header, string strings, ui_core_range_t range):string {
    var n = range.end as int - range.start as int
    if n < 0 { n = 0 }
    return text_view(header, (strings.ref() as int + range.start as int) as anyptr, n)
}

// Whether an input shows one line of its value and nothing else but its caret.
fn context_damage_plain_input(ptr<ui_text_input_content_t> c):bool {
    if c.placeholder || c.scroll_y != 0.0 as f32 || c.rows != 1 as u32 || c.lines.end != c.lines.start + 1 as u32 { return false }
    return c.preedit.start == c.preedit.end && c.converting.start == c.converting.end && c.selection.start == c.selection.end && c.highlights.start == c.highlights.end
}

fn context_damage_glyph_same(ptr<render.line_glyph_t> g, ptr<render.line_glyph_t> h):bool {
    return g.x == h.x && g.id == h.id && g.slot == h.slot && g.widen == h.widen && g.y == h.y && g.base == h.base
}

// Where the glyphs of two lines start to differ and where they are the same again, from the start of the lines; twice
// `none` when they do not, and as the second one when they differ up to the end. Drawing moves what follows full width
// punctuation closer to it, by less than an em for each: `em` is taken off for every one of them that may come before.
fn context_damage_glyphs_differ(ptr<render.shaped_line_t> a, ptr<render.shaped_line_t> b, f32 em, f32 none):(f32, f32) {
    var na = a.glyphs.len()
    var nb = b.glyphs.len()
    var n = na
    if nb < n { n = nb }
    var i = 0
    for i < n && context_damage_glyph_same(&a.glyphs[i], &b.glyphs[i]) {
        i += 1
    }
    if i == na && i == nb { return (none, none) }
    var marks = 0
    var before = i
    // Bidi text has no order from left to right.
    if a.rtl || b.rtl { before = na }
    var k = 0
    for k < before {
        if a.glyphs[k].base >= 0x2018 && render.squeeze_candidate(a.glyphs[k].base) { marks += 1 }
        k += 1
    }
    k = 0
    for before == na && k < nb && (a.rtl || b.rtl) {
        if b.glyphs[k].base >= 0x2018 && render.squeeze_candidate(b.glyphs[k].base) { marks += 1 }
        k += 1
    }
    // The glyph after it decides how much of its blank a punctuation mark gives up.
    if i > 0 && render.squeeze_candidate(a.glyphs[i - 1].base) { i -= 1 }
    var from = none
    var j = i
    for j < na {
        if a.glyphs[j].x < from { from = a.glyphs[j].x }
        j += 1
    }
    j = i
    for j < nb {
        if b.glyphs[j].x < from { from = b.glyphs[j].x }
        j += 1
    }
    var to = none
    // A figure in the middle changes nothing after it where all are equally wide.
    var tail = 0
    for marks == 0 && !a.rtl && !b.rtl && tail < n - i && context_damage_glyph_same(&a.glyphs[na - 1 - tail], &b.glyphs[nb - 1 - tail]) {
        tail += 1
        to = a.glyphs[na - tail].x
    }
    return (from - (marks as f32) * em, to)
}

// How many bytes two texts start and end with alike.
fn context_damage_common(string a, string b):int {
    var n = a.len()
    if b.len() < n { n = b.len() }
    var i = 0
    for i < n && a[i] == b[i] {
        i += 1
    }
    var tail = 0
    for tail < n - i && a[a.len() - 1 - tail] == b[b.len() - 1 - tail] {
        tail += 1
    }
    return i + tail
}

// Whether node i shows a text, or an input, in the place and the style that node j showed one in when it was painted. What
// both are clipped to may differ (reveal).
fn context_damage_state_t.stays(*self, ptr<ui_core_t> ui, int i, int j):bool {
    var before = &(*ui).before
    if self.text_system == null || ui.tree_reused || self.painted_serial == 0 || self.painted_serial != before.serial { return false }
    if j >= before.nodes.len() || j >= before.elements.len() || j >= self.clip_before.len() || j >= self.opacity_before.len() { return false }
    var el = &(*ui).elements[i]
    var eb = &before.elements[j]
    if el.kind != eb.kind || (el.kind != UI_CORE_CONTENT_INPUT && el.kind != UI_CORE_CONTENT_TEXT) { return false }
    var a = &self.paints[i]
    var b = &self.painted[j]
    if a.drawn_x != b.drawn_x || a.drawn_y != b.drawn_y || a.drawn_dx != b.drawn_dx || a.drawn_dy != b.drawn_dy { return false }
    if self.opacity_cache[i] != self.opacity_before[j] || self.painted_transformed || (*ui).tree.transforms.len() > 0 { return false }
    var nd = &(*ui).tree.nodes[i]
    var nb = &before.nodes[j]
    if nd.baseline != nb.baseline || nb.rect.h != b.h || nb.rect.w != b.w { return false }
    if libc.memcmp(&nd.style as anyptr, &nb.style as anyptr, @sizeof(style_t)) != 0 { return false }
    if el.align != eb.align || !context_damage_font_same(&el.font, &eb.font) || !context_damage_color_same(&el.color, &eb.color) { return false }
    return el.text_line_box.line == eb.text_line_box.line && el.text_line_box.advance == eb.text_line_box.advance && el.text_line_box.glyphs == eb.text_line_box.glyphs
}

// Whether node i and what it was painted as draw nothing beside their text.
fn context_damage_bare(ptr<style_t> style):bool {
    return !style.has_background && !style.has_border && !style.has_gradient && !style.has_ring && !style.has_shadow
}

// Whether label i, in a box of another width, shows what node j did: the lines are the same, and those that run from left to
// right start at the same place. That is every paragraph of a window that is made wider, but for one that wraps anew.
fn context_damage_state_t.only_wider(*self, ptr<ui_core_t> ui, int i, int j):bool {
    if self.paints[i].w == self.painted[j].w || !self.stays(ui, i, j) { return false }
    var before = &(*ui).before
    var el = &(*ui).elements[i]
    var eb = &before.elements[j]
    if el.kind != UI_CORE_CONTENT_TEXT || el.align != ALIGN_START || !context_damage_bare(&(*ui).tree.nodes[i].style) { return false }
    if el.text_ellipsis != eb.text_ellipsis || el.selection.start != eb.selection.start || el.selection.end != eb.selection.end { return false }
    var n = (el.text.end - el.text.start) as int
    var count = (el.text_lines_end - el.text_lines_start) as int
    if n != (eb.text.end - eb.text.start) as int || count != (eb.text_lines_end - eb.text_lines_start) as int { return false }
    // A single line is centered in its node.
    if count <= 1 && self.paints[i].h != self.painted[j].h { return false }
    if n == 0 { return true }
    if !bytes_same(((*ui).strings.ref() as int + el.text.start as int) as anyptr, (before.strings.ref() as int + eb.text.start as int) as anyptr, 0, n) { return false }
    var header = vec_t{}
    var paragraphs = text_wrap_paragraphs_new(context_damage_view(&header, (*ui).strings, el.text))
    if text_direction_is_rtl(paragraphs.dir(0)) { return false }
    var k = 0
    for k < count {
        var a = (*ui).text_lines[el.text_lines_start as int + k]
        var b = before.text_lines[eb.text_lines_start as int + k]
        k += 1
        if a.start - el.text.start != b.start - eb.text.start || a.end - el.text.start != b.end - eb.text.start { return false }
        if text_direction_is_rtl(paragraphs.dir((a.start - el.text.start) as int)) { return false }
    }
    return true
}

// The part of node i, painted as node j before, that an edit of its text changed; false when the whole node has to
// be drawn again. `out` is empty where the two look the same.
fn context_damage_state_t.edited(*self, ptr<ui_core_t> ui, int i, int j, ptr<render.rect_t> out):bool {
    if !self.stays(ui, i, j) { return false }
    var before = &(*ui).before
    var el = &(*ui).elements[i]
    var eb = &before.elements[j]
    var input = el.kind == UI_CORE_CONTENT_INPUT
    var a = &self.paints[i]
    var b = &self.painted[j]
    if a.h != b.h { return false }
    var nd = &(*ui).tree.nodes[i]
    var style = &nd.style
    if a.w != b.w {
        // What it draws besides its text, and a text not aligned to the start, follow its width.
        if input || el.align != ALIGN_START || !context_damage_bare(style) { return false }
    }
    if el.text_ellipsis || eb.text_ellipsis { return false }
    if !input && el.align != ALIGN_START { return false }
    if el.selection.start != el.selection.end || eb.selection.start != eb.selection.end { return false }
    var ra = ui_core_range_t{}
    var rb = ui_core_range_t{}
    var ia = 0 as anyptr as ptr<ui_text_input_content_t>
    var ib = 0 as anyptr as ptr<ui_text_input_content_t>
    if input {
        if eb.payload as int >= before.inputs.len() { return false }
        ia = (*ui).input_of(el)
        ib = &before.inputs[eb.payload as int]
        if !context_damage_plain_input(ia) || !context_damage_plain_input(ib) { return false }
        if ia.focused != ib.focused || ia.mono != ib.mono || ia.size != ib.size || ia.advance != ib.advance || ia.caret_y != ib.caret_y { return false }
        ra = (*ui).ctx.text_inputs.lines[ia.lines.start as int]
        rb = before.input_lines[ib.lines.start as int]
    } else if !context_damage_one_line(el, &(*ui).text_lines, &ra) || !context_damage_one_line(eb, &before.text_lines, &rb) { return false }
    var ha = vec_t{}
    var hb = vec_t{}
    var ta = context_damage_view(&ha, (*ui).strings, ra)
    var tb = context_damage_view(&hb, before.strings, rb)
    if ta.len() == 0 || tb.len() == 0 { return false }
    // Another text, not an edited one: laying out what is gone costs more than drawing the little that stays.
    if !input && context_damage_common(ta, tb) * 4 < ta.len() { return false }

    // As the painter lays them out: both are found in the layout cache, or the painter finds them there next.
    var system = self.text_system as ptr<font_system_t>
    var primary = system.primary_slot(el.font.kind, el.font.custom_index)
    if !system.ok || primary < 0 || primary >= system.slots.len() { return false }
    if !system.slots[primary].has_loaded || !system.slots[primary].sfnt.ok { return false }
    var pa = text_wrap_paragraphs_new(ta)
    var pb = text_wrap_paragraphs_new(tb)
    var dir = pa.dir(0)
    if dir != pb.dir(0) || text_direction_is_rtl(dir) { return false }
    var step = font_weight_step(el.font.weight)
    var la = render.text_system_layout_ref_step(system, el.font.kind, el.font.custom_index, step, el.font.size, ta, dir)
    var lb = render.text_system_layout_ref_step(system, el.font.kind, el.font.custom_index, step, el.font.size, tb, dir)
    if la.status != 1 || lb.status != 1 { return false }
    if la.line.rtl || lb.line.rtl { return false }

    var width = la.width
    if lb.width > width { width = lb.width }
    // An em to the left for what leans over the glyph before it, and to the right for what leans out of the line.
    var em = el.font.size
    var none = width + em
    var (from, to) = context_damage_glyphs_differ(&la.line, &lb.line, em, none)
    var differs = from < none
    if to < width { to += em } else { to = width + em }
    from -= em
    var inner = nd.content_in(nd.rect)
    var origin = inner.x
    var ink = context_damage_union(a.ink, b.ink)
    if input {
        // Only its content changes, and that is clipped to the box inside its padding.
        ink = ink.intersect(inner)
        if ia.scroll_x != ib.scroll_x {
            // All of the content moved, and nothing around it.
            *out = ink
            return true
        }
        origin -= ia.scroll_x
        if ia.caret != ib.caret || (ia.caret && ia.caret_x != ib.caret_x) {
            // The bars, 1.5 wide and snapped to pixels.
            var left = ia.caret_x + ia.scroll_x
            var right = ib.caret_x + ib.scroll_x
            if !ia.caret { left = right }
            if !ib.caret { right = left }
            if right < left {
                var swapped = left
                left = right
                right = swapped
            }
            if !differs { to = 0.0 as f32 }
            if !differs || left - 1.0 as f32 < from { from = left - 1.0 as f32 }
            if right + 4.0 as f32 > to { to = right + 4.0 as f32 }
            differs = true
        }
    }
    if !differs {
        // The same glyphs in other bytes, or a hash that covers more than what is drawn: nothing to tell.
        return false
    }
    *out = render.rect_new(origin + from, ink.y, to - from, ink.h).intersect(ink)
    return true
}

// The damage of node i, painted as node j before and not drawn as it was: its rectangles are declared, their area
// is returned.
fn context_damage_state_t.declare_changed(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, int i, int j):f32 {
    if self.only_wider(ui, i, j) { return self.reveal(rr, i, j) }
    var part = render.rect_t{}
    if self.edited(ui, i, j, &part) { return context_damage_add(rr, part) + self.reveal(rr, i, j) }
    var rows = self.rows_changed(ui, rr, i, j)
    if rows[0] {
        self.rows_alone += 1
        return rows[1] + self.reveal(rr, i, j)
    }
    var parts = self.parts_changed(ui, rr, i, j)
    if parts[0] { return parts[1] + self.reveal(rr, i, j) }
    var area = 0.0 as f32
    var a = &self.paints[i]
    var b = &self.painted[j]
    if context_damage_visible(a.ink) {
        rr.state.damage_next_frame(a.ink)
        area += a.ink.w * a.ink.h
    }
    if !context_damage_rect_eq(a.ink, b.ink) && context_damage_visible(b.ink) {
        rr.state.damage_next_frame(b.ink)
        area += b.ink.w * b.ink.h
    }
    return area
}
