mod core

import libc
import cpui.render as render

// Content that moved up or down without a scroll area: a message added below others that make room for it, a section that
// opens above the rest of a page. damage.rs compares the nodes of two frames one by one by their place in the tree and
// draws all again that a node added or taken away puts out of step. Here the nodes that came out the same are found as
// curses finds the lines of a screen that moved (hashmap.c): what most of them moved by is made by moving pixels, and
// damage is what that leaves wrong. One move a frame, by whole pixels, as the renderer takes it.

// Nodes to look for in the frame before, spread over those that changed.
const DAMAGE_SHIFT_PROBES = 8
// The fewest nodes that make it worth to look.
const DAMAGE_SHIFT_FEWEST = 6
// Parts of a pixel that layout is off by as rows come and go above.
const DAMAGE_SHIFT_SLACK = 0.005

type damage_shift_t = struct {
    // Node i was node i + by before, for the nodes from..to.
    int by
    int from
    int to
    // Down by so many pixels.
    i32 dy
    f32 area
}

// Whether node i is what node j was, `dy` pixels further down. All is drawn from whole pixels, as damage.rs has it
// (placed): what moved by a part of one, as in an animation, moved by those it was put on.
fn context_damage_state_t.shifted_by(*self, ptr<ui_core_t> ui, int i, int j, i32 dy, f32 scale):bool {
    var a = &self.paints[i]
    var b = &self.painted[j]
    if a.look != b.look || a.w != b.w || a.h != b.h || a.drawn_x != b.drawn_x || a.drawn_dx != b.drawn_dx { return false }
    // An application draws its areas as it likes, and a path takes other curves elsewhere.
    var kind = (*ui).elements[i].kind
    if kind == UI_CORE_CONTENT_CUSTOM || (kind == UI_CORE_CONTENT_DRAWING && context_damage_has_path(ui, i)) { return false }
    // The colors of a gradient go by where it lies between pixels.
    if (*ui).tree.nodes[i].style.has_gradient { return false }
    var rest = dy - (a.drawn_dy - b.drawn_dy)
    // Where it lies between pixels tells where the lines of a text come to lie, and how round corners, rings, shadows and
    // drawings look.
    if context_damage_absf((a.drawn_y - b.drawn_y) * scale - rest as f32) > DAMAGE_SHIFT_SLACK { return false }
    var ra = render.rect_new(a.drawn_x, a.drawn_y, a.w, a.h).to_pixels(scale)
    var rb = render.rect_new(b.drawn_x, b.drawn_y, b.w, b.h).to_pixels(scale)
    if ra.y0 - rb.y0 != rest || ra.y1 - rb.y1 != rest { return false }
    return !self.ring_turns(ui, i, j, scale) && context_damage_rounds_alike(ui, i, a.drawn_y, b.drawn_y, scale)
}

// Whether all that node i draws is put on pixels at `y` as it is at `before`, which lies as far between two pixels. What
// comes to half a pixel there, as line heights do at a scale of 1.5, goes up or down by the last bit of where the node lies.
fn context_damage_rounds_alike(ptr<ui_core_t> ui, int i, f32 y, f32 before, f32 scale):bool {
    if scale == 1.0 as f32 || scale == 2.0 as f32 || scale == 4.0 as f32 {
        // Floats add up without a loss from there.
        if y * scale == libc.floorf(y * scale) && before * scale == libc.floorf(before * scale) { return true }
    }
    var node = &(*ui).tree.nodes[i]
    var el = &(*ui).elements[i]
    if node.style.has_shadow || node.style.has_ring { return false }
    if el.kind == UI_CORE_CONTENT_BOX || el.kind == UI_CORE_CONTENT_IMAGE { return true }
    if el.kind != UI_CORE_CONTENT_TEXT || node.baseline < 0.0 as f32 || el.selection.start != el.selection.end { return false }
    var into = node.content_in(node.rect).y - node.rect.y + node.baseline
    if context_damage_half((y + into) * scale) || context_damage_half((before + into) * scale) { return false }
    // The lines after the first go from where that was put on a pixel (paint_software.x).
    var k = 1
    for k < (el.text_lines_end - el.text_lines_start) as int {
        if context_damage_half(k as f32 * el.text_line_box.advance * scale) { return false }
        k += 1
    }
    return true
}

// Whether drawing i has a path of its own. zeno_stroke.x cuts curves where they bend, which it finds from where they lie in
// the window: a line around one comes out some levels different at other whole pixels.
fn context_damage_has_path(ptr<ui_core_t> ui, int i):bool {
    var k = (*ui).elements[i].draw_start as int
    var end = (*ui).elements[i].draw_end as int
    for k < end && k < (*ui).draw_cmds.len() {
        if (*ui).draw_cmds[k].kind == UI_DRAW_PATH { return true }
        k += 1
    }
    return false
}

// Whether `v` is so near to the middle of a pixel that it may be put on either.
fn context_damage_half(f32 v):bool { return context_damage_absf(v - libc.floorf(v) - 0.5 as f32) < DAMAGE_SHIFT_SLACK * 2.0 }

// Whether node i, which lay `by_x`, `by_y` further left and up under node `parent`, drew its ring on the other side of its
// edge: it goes inside where the edge of what shows the box would cut it (paint_ring_inside). damage.rs moves the pixels
// of the ring as they were.
fn context_damage_state_t.ring_turned(*self, ptr<ui_core_t> ui, int i, u32 parent, f32 by_x, f32 by_y):bool {
    var node = &(*ui).tree.nodes[i]
    if !node.style.has_ring { return false }
    if (*ui).tree.transforms.len() > 0 { return true }
    var window = (*ui).tree.nodes[0].rect
    var now = window
    var before = window
    if node.parent != layout_none() { now = self.clip_cache[node.parent as int] }
    if parent != layout_none() {
        if parent as int >= self.clip_before.len() { return true }
        before = self.clip_before[parent as int]
    }
    var was = render.rect_new(node.rect.x - by_x, node.rect.y - by_y, node.rect.w, node.rect.h)
    return paint_ring_inside(node.style, node.rect, window, true, now, node.has_float) != paint_ring_inside(node.style, was, window, true, before, node.has_float)
}

// ring_turned of node i, painted as node j before.
fn context_damage_state_t.ring_turns(*self, ptr<ui_core_t> ui, int i, int j, f32 scale):bool {
    if !(*ui).tree.nodes[i].style.has_ring { return false }
    var a = &self.paints[i]
    var b = &self.painted[j]
    return self.ring_turned(ui, i, b.parent, a.drawn_x - b.drawn_x + ((a.drawn_dx - b.drawn_dx) as f32) / scale, a.drawn_y - b.drawn_y + ((a.drawn_dy - b.drawn_dy) as f32) / scale)
}

// What node i draws besides its children: nothing at all, or something that looks alike all over `r`.
fn context_damage_even(ptr<node_t> node, ptr<ui_core_content_t> el, render.rect_t r):bool {
    var style = &node.style
    if el.kind != UI_CORE_CONTENT_BOX || style.has_gradient || style.has_border || style.has_outset() { return false }
    if !style.has_background || style.background.a <= 0.0 { return true }
    if style.radius.max() > 0.0 as f32 { return false }
    var n = &node.rect
    return n.x <= r.x && n.y <= r.y && n.x + n.w >= r.x + r.w && n.y + n.h >= r.y + r.h
}

// How many of the nodes from..to of this frame lie `shift.dy` from where they were as node i + shift.by, and their area.
fn context_damage_state_t.weigh(*self, ptr<ui_core_t> ui, ptr<damage_shift_t> shift, int before_from, int before_to, f32 scale):int {
    var n = 0
    var i = shift.from
    shift.area = 0.0 as f32
    for i < shift.to {
        var j = i + shift.by
        if j >= before_from && j < before_to && self.shifted_by(ui, i, j, shift.dy, scale) {
            n += 1
            shift.area += self.paints[i].ink.w * self.paints[i].ink.h
        }
        i += 1
    }
    return n
}

// The move that explains most of what changed between the nodes from..to and before_from..before_to; `area` 0 for none.
fn context_damage_state_t.find_shift(*self, ptr<ui_core_t> ui, int from, int to, int before_from, int before_to, f32 scale):damage_shift_t {
    var best = damage_shift_t{}
    var q = 0
    for q < DAMAGE_SHIFT_PROBES {
        var i = from + (to - from) * (2 * q + 1) / (2 * DAMAGE_SHIFT_PROBES)
        q += 1
        // Something with contents: boxes look like each other.
        for i < to && ((*ui).elements[i].kind == UI_CORE_CONTENT_BOX || !context_damage_visible(self.paints[i].ink)) {
            i += 1
        }
        if i >= to { break }
        // Found by the last probe already.
        if best.area > 0.0 as f32 && i + best.by >= before_from && i + best.by < before_to && self.shifted_by(ui, i, i + best.by, best.dy, scale) { continue }
        var a = &self.paints[i]
        // What changed in its place did not move.
        if i < before_to {
            var was = &self.painted[i]
            if was.drawn_x == a.drawn_x && was.drawn_y == a.drawn_y && was.drawn_dy == a.drawn_dy && was.parent == a.parent { continue }
        }
        var j = before_from
        for j < before_to {
            var b = &self.painted[j]
            if b.look == a.look {
                var dy = render.pixel_round(a.drawn_y * scale) - render.pixel_round(b.drawn_y * scale) + a.drawn_dy - b.drawn_dy
                if dy != 0 && self.shifted_by(ui, i, j, dy, scale) {
                    var shift = damage_shift_t{by: j - i, from: from, to: to, dy: dy}
                    if self.weigh(ui, &shift, before_from, before_to, scale) >= 2 && shift.area > best.area { best = shift }
                    break
                }
            }
            j += 1
        }
    }
    return best
}

// The damage of a frame in which a part of the content moved down or up. The first is false, with nothing declared, when
// there is no such part or it saves too little.
fn context_damage_state_t.declare_shifted(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):(bool, f32) {
    var no = (false, 0.0 as f32)
    var before = &(*ui).before
    var n = self.paints.len()
    var m = self.painted.len()
    var scale = (*ui).layout_scale
    if n == 0 || m == 0 || scale <= 0.0 as f32 || rr.state.wallpaper != null || rr.state.scale != scale { return no }
    if (*ui).nodes_moved || ui.tree_reused || self.painted_serial == 0 || self.painted_serial != before.serial { return no }
    if before.nodes.len() != m || before.elements.len() != m || (*ui).tree.transforms.len() > 0 || before.moved { return no }
    var common = n
    if m < common { common = m }
    var from = damage_first_diff(&self.paints[0] as anyptr, &self.painted[0] as anyptr, common)
    var tail = 0
    for tail < common - from && self.paints[n - 1 - tail].hash == self.painted[m - 1 - tail].hash {
        tail += 1
    }
    var to = n - tail
    var before_to = m - tail
    if to - from < DAMAGE_SHIFT_FEWEST || before_to - from < DAMAGE_SHIFT_FEWEST { return no }
    var shift = self.find_shift(ui, from, to, from, before_to, scale)
    if shift.area <= 0.0 as f32 { return no }

    // Which nodes of this frame moved, and around all of them, where they are and where they were.
    frame_vec_clear(&self.shifted)
    var r = render.rect_t{}
    var checked = layout_none()
    var i = 0
    for i < n {
        var j = i + shift.by
        var moved = i >= from && i < to && j >= from && j < before_to && self.shifted_by(ui, i, j, shift.dy, scale)
        self.shifted.push(moved)
        if moved {
            r = shift_around(shift_around(r, self.paints[i].ink), self.painted[j].ink)
            // Pixels do not move along with the round corners of what stays.
            var parent = self.paints[i].parent
            if parent != checked && parent != layout_none() && !self.shifted[parent as int] {
                if self.under_rounded_clip(ui, parent as int) { return no }
                checked = parent
            }
        }
        i += 1
    }
    var size = rr.state.logical_size()
    var window = render.rect_new(0.0, 0.0, size[0], size[1])
    var outer = r.intersect(window).to_pixels_outer(scale)
    r = render.rect_new((outer.x0 as f32) / scale, (outer.y0 as f32) / scale, (outer.width() as f32) / scale, (outer.height() as f32) / scale).intersect(window)
    var by = (shift.dy as f32) / scale
    if !context_damage_visible(r) || context_damage_absf(by) >= r.h { return no }
    // Where the pixels that move come to lie.
    var landed = r.intersect(render.rect_new(r.x, r.y + by, r.w, r.h))

    // Collected first: the move has to be worth it.
    frame_vec_clear(&self.shift_damage)
    var area = context_damage_absf(by) * r.w
    i = 0
    for i < n {
        var ink = self.paints[i].ink
        var node = &(*ui).tree.nodes[i]
        if self.shifted[i] {
            var here = ink.intersect(landed)
            var there = shift_down(self.painted[i + shift.by].ink, by).intersect(landed)
            // A part of it that was cut off before.
            if !context_damage_rect_same(here, there) && (context_damage_visible(here) || context_damage_visible(there)) {
                area += self.add_shift_damage(here) + self.add_shift_damage(there)
            }
        } else {
            var even = context_damage_even(node, &(*ui).elements[i], r)
            if i < from || i >= to {
                // It stays, but something moved over it or away from under it.
                if !even { area += self.add_shift_damage(ink.intersect(r)) + self.add_shift_damage(shift_down(ink, by).intersect(r)) }
            } else if !even || node.style.has_background {
                area += self.add_shift_damage(ink)
            }
        }
        i += 1
    }
    var j = from
    for j < before_to {
        i = j - shift.by
        var node = &before.nodes[j]
        if !(i >= from && i < to && self.shifted[i]) && (node.style.has_background || !context_damage_even(node, &before.elements[j], r)) {
            // Where it was lies what moved there, but for what sticks out.
            var was = self.painted[j].ink
            if !context_damage_contains(r, was) { area += self.add_shift_damage(was) }
            area += self.add_shift_damage(shift_down(was, by).intersect(r))
        }
        j += 1
    }
    if area * 2.0 as f32 > shift.area + r.w * r.h { return no }
    rr.state.scroll_next_frame(r, 0.0, by)
    i = 0
    for i < self.shift_damage.len() {
        rr.state.damage_next_frame(self.shift_damage[i])
        i += 1
    }
    return (true, area)
}

fn shift_down(render.rect_t rect, f32 by):render.rect_t { return render.rect_new(rect.x, rect.y + by, rect.w, rect.h) }

fn shift_around(render.rect_t all, render.rect_t rect):render.rect_t {
    if !context_damage_visible(rect) { return all }
    if !context_damage_visible(all) { return rect }
    return context_damage_union(all, rect)
}

fn context_damage_state_t.add_shift_damage(*self, render.rect_t rect):f32 {
    if !context_damage_visible(rect) { return 0.0 as f32 }
    self.shift_damage.push(rect)
    return rect.w * rect.h
}
