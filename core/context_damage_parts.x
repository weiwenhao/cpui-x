mod core

import libc
import cpui.render as render

// Which part of a box or of a drawing differs. damage.rs draws all of a node again that changed, and what its shadow
// reaches: here a bar that got longer is drawn again where it ends, a panel along the edges that moved, and a card in
// another color without the shadow around it.

// A box as it is drawn, or as it was.
type context_damage_box_t = struct {
    ptr<style_t> style
    // Where it lies unscrolled, and the pixels it is put on.
    render.rect_t rect
    render.irect_t area
    i32 shift_x
    i32 shift_y
}

// `deep` of boxes that are nowhere alike.
const DAMAGE_WHOLE = 32767
// The commands of a drawing that may differ until all of it is drawn again.
const DAMAGE_COMMANDS_MOST = 16

// `rect`, drawn at `drawn`, on whole pixels.
fn context_damage_area(render.rect_t rect, f32 scale, i32 shift_x, i32 shift_y):render.irect_t {
    return rect.to_pixels(scale).translate(shift_x, shift_y)
}

fn context_damage_box_of(ptr<node_t> node, ptr<layout_drawn_t> drawn, f32 scale):context_damage_box_t {
    var rect = render.rect_new(drawn.x, drawn.y, node.rect.w, node.rect.h)
    return context_damage_box_t{
        style: &node.style,
        rect: rect,
        area: context_damage_area(rect, scale, drawn.shift_x, drawn.shift_y),
        shift_x: drawn.shift_x,
        shift_y: drawn.shift_y,
    }
}

fn context_damage_area_same(ptr<render.irect_t> a, ptr<render.irect_t> b):bool {
    return a.x0 == b.x0 && a.y0 == b.y0 && a.x1 == b.x1 && a.y1 == b.y1
}

// Declares the pixels from (x0, y0) to (x1, y1) that lie `within`.
fn context_damage_pixels(ptr<render.renderer_software_t> rr, i32 x0, i32 y0, i32 x1, i32 y1, ptr<render.rect_t> within):f32 {
    var scale = rr.state.scale
    var rect = render.rect_new(x0 as f32 / scale, y0 as f32 / scale, (x1 - x0) as f32 / scale, (y1 - y0) as f32 / scale)
    return context_damage_add(rr, rect.intersect(*within))
}

// What differs between two boxes that look alike along each of their edges, `deep` pixels into them and `out` pixels
// around them, and are even between: a strip along each edge that moved, or with `all` along every one.
fn context_damage_edges(ptr<render.renderer_software_t> rr, ptr<render.irect_t> a, ptr<render.irect_t> b, i32 deep, i32 out, bool all, ptr<render.rect_t> within):f32 {
    var near = a.intersect(*b)
    var far = a.union_rect(*b)
    var x0 = far.x0 - out
    var y0 = far.y0 - out
    var x1 = far.x1 + out
    var y1 = far.y1 + out
    if deep == DAMAGE_WHOLE || near.is_empty() { return context_damage_pixels(rr, x0, y0, x1, y1, within) }
    var left = near.x0 + deep
    var right = near.x1 - deep
    var top = near.y0 + deep
    var bottom = near.y1 - deep
    if left > x1 { left = x1 }
    if right < x0 { right = x0 }
    if top > y1 { top = y1 }
    if bottom < y0 { bottom = y0 }
    var area = 0.0 as f32
    if all || a.y0 != b.y0 { area += context_damage_pixels(rr, x0, y0, x1, top, within) }
    if all || a.y1 != b.y1 { area += context_damage_pixels(rr, x0, bottom, x1, y1, within) }
    if all || a.x0 != b.x0 { area += context_damage_pixels(rr, x0, y0, left, y1, within) }
    if all || a.x1 != b.x1 { area += context_damage_pixels(rr, right, y0, x1, y1, within) }
    return area
}

fn context_damage_corners_same(ptr<render.corners_t> a, ptr<render.corners_t> b):bool {
    return a.top_left == b.top_left && a.top_right == b.top_right && a.bottom_right == b.bottom_right && a.bottom_left == b.bottom_left
}

// The largest of `radius` in pixels, as canvas_t cuts it to what fits into `area`.
fn context_damage_round(ptr<render.corners_t> radius, ptr<render.irect_t> area, f32 scale):f32 {
    var most = area.max_radius()
    var r = radius.max() * scale
    if r > most { return most }
    return r
}

fn context_damage_ceil(f32 v):i32 { return libc.ceilf(v) as i32 }

// Declares what differs between the box `now` and the box `was` within what shows them. False, with nothing declared, when
// that is not known: all that both reach is to be drawn again. `turned`: the ring changed sides.
fn context_damage_box_changed(ptr<render.renderer_software_t> rr, ptr<context_damage_box_t> now, ptr<context_damage_box_t> was, bool turned, ptr<render.rect_t> within):(bool, f32) {
    var no = (false, 0.0 as f32)
    var a = now.style
    var b = was.style
    var scale = rr.state.scale
    if a.clip != b.clip || !context_damage_corners_same(&a.radius, &b.radius) { return no }
    var moved = !context_damage_area_same(&now.area, &was.area)
    // Rings and gradients go by where the box lies between pixels.
    var same_place = !moved && context_damage_rect_eq(now.rect, was.rect)
    var round = context_damage_round(&a.radius, &now.area, scale)
    if moved && round != context_damage_round(&b.radius, &was.area, scale) { return no }

    var shadow = a.visible_shadow()
    var shadow_was = b.visible_shadow()
    if shadow.ok != shadow_was.ok { return no }
    var cast = render.irect_t{}
    var cast_was = render.irect_t{}
    var cast_deep = 0 as i32
    if shadow.ok {
        var s = &shadow.value
        var t = &shadow_was.value
        if s.blur != t.blur || s.offset_x != t.offset_x || s.offset_y != t.offset_y || s.spread != t.spread || !context_damage_color_same(&s.color, &t.color) { return no }
        var rect = paint_boxed(*a, now.rect, scale)
        var rect_was = paint_boxed(*b, was.rect, scale)
        var caster = box_shadow_caster(*s, rect)
        var caster_was = box_shadow_caster(*t, rect_was)
        if !caster[0] || !caster_was[0] { return no }
        cast = context_damage_area(caster[1], scale, now.shift_x, now.shift_y)
        cast_was = context_damage_area(caster_was[1], scale, was.shift_x, was.shift_y)
        if !context_damage_area_same(&cast, &cast_was) {
            var radii = box_shadow_caster_radii(*s, rect, a.radius)
            var radii_was = box_shadow_caster_radii(*t, rect_was, b.radius)
            var r = context_damage_round(&radii, &cast, scale)
            if !context_damage_corners_same(&radii, &radii_was) || r != context_damage_round(&radii_was, &cast_was, scale) { return no }
            cast_deep = context_damage_ceil(context_damage_maxf(r, s.blur * scale)) + 1
        }
    }

    var area = 0.0 as f32
    var line = 0.0 as f32
    if a.has_border { line = a.border_width }
    if b.has_border && b.border_width > line { line = b.border_width }
    // A line is a pixel wide at least.
    var edge = context_damage_maxf(line * scale, 1.0 as f32)
    var deep = context_damage_ceil(context_damage_maxf(round, edge)) + 1

    var clear = a.background.a <= 0.0 || !a.has_background
    var clear_was = b.background.a <= 0.0 || !b.has_background
    var filled = clear == clear_was && (clear || context_damage_color_same(&a.background, &b.background))
    if a.has_gradient || b.has_gradient {
        filled = filled && same_place && a.has_gradient == b.has_gradient && bytes_same(a as anyptr, b as anyptr, @offsetof(style_t, gradient), @sizeof(style_gradient_t))
    }
    var lined = a.has_border == b.has_border && (!a.has_border || (a.border_width == b.border_width && a.border_style == b.border_style && context_damage_color_same(&a.border_color, &b.border_color)))
    if !filled {
        area += context_damage_edges(rr, &now.area, &was.area, DAMAGE_WHOLE, 0, true, within)
    } else if !lined {
        area += context_damage_edges(rr, &now.area, &was.area, deep, 0, true, within)
    } else if moved && (!clear || a.has_border || shadow.ok) {
        // The dashes of a broken border are spread over all of it.
        area += context_damage_edges(rr, &now.area, &was.area, deep, 0, a.has_border && a.border_style != BORDER_SOLID, within)
    }
    if cast_deep > 0 {
        area += context_damage_edges(rr, &cast, &cast_was, cast_deep, context_damage_ceil(shadow.value.blur * scale) + 1, false, within)
    }
    if a.has_ring || b.has_ring {
        var same = !turned && a.has_ring == b.has_ring && a.ring_width == b.ring_width && context_damage_color_same(&a.ring_color, &b.ring_color)
        if !same || !same_place {
            var w = a.ring_width
            if b.ring_width > w { w = b.ring_width }
            var ring = context_damage_ceil(w * scale) + 1
            area += context_damage_edges(rr, &now.area, &was.area, context_damage_ceil(context_damage_maxf(round, w * scale)) + 1, ring, true, within)
        }
    }
    return (true, area)
}

// Whether two commands draw the same: `strings` and `before` hold their texts.
fn context_damage_command_same(ptr<ui_draw_cmd_t> a, ptr<ui_draw_cmd_t> b, string strings, string before):bool {
    if !bytes_same(a as anyptr, b as anyptr, 0, @offsetof(ui_draw_cmd_t, font)) { return false }
    if a.kind == UI_DRAW_ICON { return a.text.start == b.text.start }
    if a.kind != UI_DRAW_TEXT { return true }
    var n = (a.text.end - a.text.start) as int
    if !context_damage_font_same(&a.font, &b.font) || n != (b.text.end - b.text.start) as int { return false }
    return n == 0 || bytes_same((strings.ref() as int + a.text.start as int) as anyptr, (before.ref() as int + b.text.start as int) as anyptr, 0, n)
}

// What `cmd` of a drawing with its content at `inner` covers.
fn context_damage_command_area(ptr<ui_draw_cmd_t> cmd, ptr<render.rect_t> inner, ptr<layout_drawn_t> drawn, f32 scale):render.irect_t {
    var r = cmd.rect
    if cmd.kind == UI_DRAW_CIRCLE {
        var reach = cmd.x1 + cmd.stroke_width + 1.0 as f32
        r = render.rect_new(cmd.x0 - reach, cmd.y0 - reach, reach * 2.0, reach * 2.0)
    }
    return context_damage_area(render.rect_new(inner.x + r.x, inner.y + r.y, r.w, r.h), scale, drawn.shift_x, drawn.shift_y)
}

// Declares what differs between the commands of `el`, which `node` shows at `drawn`, and those of `eb` that it showed there
// before. False, with nothing declared, when all of it is to be drawn again.
fn context_damage_drawing_changed(ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, ptr<node_t> node, ptr<layout_drawn_t> drawn, ptr<ui_core_content_t> el, ptr<ui_core_content_t> eb, ptr<render.rect_t> within):(bool, f32) {
    var no = (false, 0.0 as f32)
    var before = &(*ui).before
    var from = el.draw_start as int
    var from_was = eb.draw_start as int
    var n = el.draw_end as int - from
    var m = eb.draw_end as int - from_was
    if n <= 0 || m <= 0 || el.draw_end as int > (*ui).draw_cmds.len() || eb.draw_end as int > before.draw_cmds.len() { return no }
    // The first ones come out different one after the other where all of it does.
    [int; 16] differ = [0]
    var count = 0
    var k = 0
    for k < n || k < m {
        var known = true
        var stroke = false
        if k < n {
            var kind = (*ui).draw_cmds[from + k].kind
            known = kind == UI_DRAW_RECT || kind == UI_DRAW_ROUNDED || kind == UI_DRAW_CIRCLE
            stroke = kind == UI_DRAW_CIRCLE
            if kind == UI_DRAW_LINE || kind == UI_DRAW_PATH || kind == UI_DRAW_DISSOLVE { return no }
        }
        if k < m {
            var kind = before.draw_cmds[from_was + k].kind
            known = known && (kind == UI_DRAW_RECT || kind == UI_DRAW_ROUNDED || kind == UI_DRAW_CIRCLE)
        }
        // The mask of a line is that of the first one like it (context_damage_strokes): it is drawn again with the rest.
        if stroke || k >= n || k >= m || !context_damage_command_same(&(*ui).draw_cmds[from + k], &before.draw_cmds[from_was + k], (*ui).strings, before.strings) {
            if !known || count == DAMAGE_COMMANDS_MOST { return no }
            differ[count] = k
            count += 1
        }
        k += 1
    }
    var scale = rr.state.scale
    var inner = (*node).content_in(render.rect_new(drawn.x, drawn.y, node.rect.w, node.rect.h))
    var area = 0.0 as f32
    var i = 0
    for i < count {
        k = differ[i]
        i += 1
        var empty = render.irect_t{}
        var now = empty
        var was = empty
        var deep = DAMAGE_WHOLE as i32
        if k < n { now = context_damage_command_area(&(*ui).draw_cmds[from + k], &inner, drawn, scale) }
        if k < m { was = context_damage_command_area(&before.draw_cmds[from_was + k], &inner, drawn, scale) }
        if k < n && k < m {
            var a = &(*ui).draw_cmds[from + k]
            var b = &before.draw_cmds[from_was + k]
            var round = context_damage_round(&a.radius, &now, scale)
            var alike = a.kind == b.kind && a.kind != UI_DRAW_CIRCLE && context_damage_color_same(&a.color, &b.color) && context_damage_corners_same(&a.radius, &b.radius)
            if alike && round == context_damage_round(&b.radius, &was, scale) { deep = context_damage_ceil(round) + 1 }
        }
        if deep == DAMAGE_WHOLE || now.is_empty() || was.is_empty() {
            area += context_damage_pixels(rr, now.x0, now.y0, now.x1, now.y1, within) + context_damage_pixels(rr, was.x0, was.y0, was.x1, was.y1, within)
        } else {
            area += context_damage_edges(rr, &now, &was, deep, 0, false, within)
        }
    }
    return (true, area)
}

// The pixels a clip lets through.
fn context_damage_shown(render.rect_t clip, f32 scale):render.irect_t {
    if !context_damage_visible(clip) { return render.irect_t{} }
    return clip.to_pixels_outer(scale)
}

// Around two rectangles, of which one may be empty.
fn context_damage_around(render.rect_t a, render.rect_t b):render.rect_t {
    if !context_damage_visible(a) { return b }
    if !context_damage_visible(b) { return a }
    return context_damage_union(a, b)
}

// Declares what of node i, painted as node j before, was cut off and is not any more, or is now.
fn context_damage_state_t.reveal(*self, ptr<render.renderer_software_t> rr, int i, int j):f32 {
    if context_damage_rect_eq(self.clip_cache[i], self.clip_before[j]) { return 0.0 as f32 }
    var within = context_damage_around(self.paints[i].ink, self.painted[j].ink)
    var now = context_damage_shown(self.clip_cache[i].intersect(within), rr.state.scale)
    var was = context_damage_shown(self.clip_before[j].intersect(within), rr.state.scale)
    return context_damage_edges(rr, &now, &was, 0, 0, false, &within)
}

// Declares what differs between node i and node j of the painted frame, both boxes, or both drawings of one size. False,
// with nothing declared, when it is not known.
fn context_damage_state_t.parts_changed(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, int i, int j):(bool, f32) {
    var no = (false, 0.0 as f32)
    var before = &(*ui).before
    if ui.tree_reused || self.painted_serial == 0 || self.painted_serial != before.serial || (*ui).nodes_moved || before.moved { return no }
    if self.painted_transformed || (*ui).tree.transforms.len() > 0 || rr.state.scale != (*ui).layout_scale { return no }
    if i >= (*ui).tree.drawn.len() || j >= before.drawn.len() || j >= self.clip_before.len() || j >= self.opacity_before.len() || j >= self.layer_before.len() { return no }
    var el = &(*ui).elements[i]
    var eb = &before.elements[j]
    var drawing = el.kind == UI_CORE_CONTENT_DRAWING
    if el.kind != eb.kind || (el.kind != UI_CORE_CONTENT_BOX && !drawing) { return no }
    if self.opacity_cache[i] != self.opacity_before[j] || self.layer_cache[i] != self.layer_before[j] { return no }
    var a = &self.paints[i]
    var b = &self.painted[j]
    var within = context_damage_around(a.ink, b.ink)
    var node = &(*ui).tree.nodes[i]
    var node_was = &before.nodes[j]
    var drawn = &(*ui).tree.drawn[i]
    var drawn_was = &before.drawn[j]
    if drawing {
        if !context_damage_rect_eq(self.clip_cache[i], self.clip_before[j]) || node.rect.w != node_was.rect.w || node.rect.h != node_was.rect.h || !context_damage_bare(&node.style) || !context_damage_bare(&node_was.style) { return no }
        if drawn.x != drawn_was.x || drawn.y != drawn_was.y || drawn.shift_x != drawn_was.shift_x || drawn.shift_y != drawn_was.shift_y { return no }
        if !bytes_same(&node.style as anyptr, &node_was.style as anyptr, @offsetof(style_t, padding), @offsetof(style_t, margin)) { return no }
        return context_damage_drawing_changed(ui, rr, node, drawn, el, eb, &within)
    }
    if !context_damage_draws(node, el) && !context_damage_draws(node_was, eb) {
        // It is here for the lines in it (inked). As one rectangle it is drawn sooner than its parts in several, but for
        // one that takes up much of the window.
        var window = (*ui).tree.nodes[0].rect
        if within.w * within.h * 4.0 as f32 < window.w * window.h { return no }
    }
    var now = context_damage_box_of(node, drawn, rr.state.scale)
    var was = context_damage_box_of(node_was, drawn_was, rr.state.scale)
    var turned = node.style.has_ring && node_was.style.has_ring && self.ring_turns(ui, i, j, rr.state.scale)
    return context_damage_box_changed(rr, &now, &was, turned, &within)
}

// look_changed of a box that lies elsewhere now, where it reaches `ink`.
fn context_damage_state_t.box_moved(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, ptr<ui_core_look_t> look, render.rect_t ink):f32 {
    var i = look.node as int
    var node = &(*ui).tree.nodes[i]
    var before = &(*ui).before
    var ink_was = self.pinned_ink(ui, i, look.rect)
    if (*ui).tree.transforms.len() == 0 && rr.state.scale == (*ui).layout_scale && i < before.drawn.len() {
        var within = context_damage_around(ink, ink_was)
        var now = context_damage_box_of(node, &(*ui).tree.drawn[i], rr.state.scale)
        var drawn = &before.drawn[i]
        var rect = render.rect_new(drawn.x, drawn.y, look.rect.w, look.rect.h)
        var was = context_damage_box_t{style: &look.style, rect: rect, area: context_damage_area(rect, rr.state.scale, drawn.shift_x, drawn.shift_y), shift_x: drawn.shift_x, shift_y: drawn.shift_y}
        var parts = context_damage_box_changed(rr, &now, &was, false, &within)
        if parts[0] { return parts[1] }
    }
    return context_damage_add(rr, ink) + context_damage_add(rr, ink_was)
}

// Declares what differs of node `look.node` of the painted tree, which looks different now (ui_core_t.only_look): `look`
// has what it looked like.
fn context_damage_state_t.look_changed(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, ptr<ui_core_look_t> look):f32 {
    var i = look.node as int
    var node = &(*ui).tree.nodes[i]
    var el = &(*ui).elements[i]
    var ink = context_damage_reach(ui, self, i, context_damage_text_pad(ui, i))
    if look.moved { return self.box_moved(ui, rr, look, ink) }
    var parts = (false, 0.0 as f32)
    if (*ui).tree.transforms.len() == 0 && rr.state.scale == (*ui).layout_scale && i < (*ui).tree.drawn.len() {
        var drawn = &(*ui).tree.drawn[i]
        if el.kind == UI_CORE_CONTENT_DRAWING {
            if context_damage_bare(&node.style) && context_damage_bare(&look.style) { parts = context_damage_drawing_changed(ui, rr, node, drawn, el, &look.content, &ink) }
        } else if el.kind == UI_CORE_CONTENT_BOX {
            var now = context_damage_box_of(node, drawn, rr.state.scale)
            var was = now
            was.style = &look.style
            parts = context_damage_box_changed(rr, &now, &was, false, &ink)
        }
    }
    if parts[0] { return parts[1] }
    return context_damage_add(rr, ink)
}
