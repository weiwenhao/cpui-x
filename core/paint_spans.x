mod core

import cpui.render as render

// Which nodes a redrawn rectangle can reach. paint_range asks every node of the tree, whose box, ring, shadow and text
// it works out for it. A frame that was compared with the one before has all that in its paints already; one that took
// its layout over (ui_tree_reuse.x) has not, but its subtrees reach as far as they did, so whole ones are passed over.

// How far a node and all it holds reach in logical pixels, where they are before scrolling, and the node after them.
pub type paint_span_t = struct {
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    u32 end
}

// The part of the window a frame draws, in logical pixels, with `room` around it.
type paint_window_t = struct {
    f32 x0
    f32 y0
    f32 x1
    f32 y1
}

fn paint_window_of(ptr<render.frame_t> f, f32 room):paint_window_t {
    var limit = (*f).limit
    return paint_window_around(render.irect_t{x0: limit.x0 - (*f).shift_x, y0: limit.y0 - (*f).shift_y, x1: limit.x1 - (*f).shift_x, y1: limit.y1 - (*f).shift_y}, (*f).scale, room)
}

fn paint_window_around(render.irect_t area, f32 scale, f32 room):paint_window_t {
    return paint_window_t{
        x0: (area.x0 as f32) / scale - room,
        y0: (area.y0 as f32) / scale - room,
        x1: (area.x1 as f32) / scale + room,
        y1: (area.y1 as f32) / scale + room,
    }
}

// Works the spans of the tree out, once while it stays the same. False for a tree whose scrolled nodes are not kept
// inside a clip.
fn ui_core_t.ready_spans(*self):bool {
    var n = self.tree.nodes.len()
    var i = 0
    for i < self.scroll_areas.len() {
        if !self.tree.nodes[self.scroll_areas[i].node as int].style.clip { return false }
        i += 1
    }
    var inv_scale = 1.0 as f32 / self.layout_scale
    if self.spans_ready && self.spans.len() == n {
        // Pinned nodes that moved, inside the clip of what they are pinned to.
        i = 0
        for i < self.before.pins.len() {
            self.own_span(self.before.pins[i].node as int, inv_scale)
            i += 1
        }
        return true
    }
    frame_vec_overwrite(&self.spans, n)
    i = 0
    for i < n {
        self.own_span(i, inv_scale)
        i += 1
    }
    i = n - 1
    for i > 0 {
        var s = &self.spans[i]
        var parent = self.tree.nodes[i].parent as int
        if s.x1 > s.x0 && s.y1 > s.y0 && !self.tree.nodes[parent].style.clip {
            var p = &self.spans[parent]
            if p.x1 <= p.x0 || p.y1 <= p.y0 {
                p.x0 = s.x0
                p.y0 = s.y0
                p.x1 = s.x1
                p.y1 = s.y1
            } else {
                if s.x0 < p.x0 { p.x0 = s.x0 }
                if s.y0 < p.y0 { p.y0 = s.y0 }
                if s.x1 > p.x1 { p.x1 = s.x1 }
                if s.y1 > p.y1 { p.y1 = s.y1 }
            }
        }
        i -= 1
    }
    self.spans_ready = true
    return true
}

fn ui_core_t.own_span(*self, int i, f32 inv_scale):void {
    var all = render.rect_new(-1.0e9 as f32, -1.0e9 as f32, 2.0e9 as f32, 2.0e9 as f32)
    var reach = context_damage_reach_in(self, i, 2.0 as f32, all)
    var drawn = &self.tree.drawn[i]
    var by_x = (drawn.shift_x as f32) * inv_scale
    var by_y = (drawn.shift_y as f32) * inv_scale
    self.spans[i] = paint_span_t{
        x0: reach.x - by_x,
        y0: reach.y - by_y,
        x1: reach.x + reach.w - by_x,
        y1: reach.y + reach.h - by_y,
        end: self.tree.nodes[i].end,
    }
}

// The first node from `i` on whose subtree reaches into `w`, or the number of nodes. A node that reaches there by its
// children alone counts.
fn ui_core_t.next_span(*self, int i, ptr<paint_window_t> w, f32 inv_scale):int {
    var n = self.spans.len()
    for i < n {
        var s = &self.spans[i]
        var drawn = &self.tree.drawn[i]
        var by_x = (drawn.shift_x as f32) * inv_scale
        var by_y = (drawn.shift_y as f32) * inv_scale
        if s.y0 + by_y < w.y1 && s.y1 + by_y > w.y0 && s.x0 + by_x < w.x1 && s.x1 + by_x > w.x0 { return i }
        i = s.end as int
    }
    return n
}

// The first node from `i` on whose ink reaches into `w`, or `n`: the inks of `paints`, which are clipped.
asm paint_next_ink(anyptr paints, int i, int n, ptr<paint_window_t> w):int {
    f32 z = 0.0
    f32 x0 = LD [w + @offsetof(paint_window_t, x0)]
    f32 y0 = LD [w + @offsetof(paint_window_t, y0)]
    f32 x1 = LD [w + @offsetof(paint_window_t, x1)]
    f32 y1 = LD [w + @offsetof(paint_window_t, y1)]
    i64 off = MUL i, @sizeof(context_damage_paint_t)
    anyptr p = ADD paints, off
    p = ADD p, @offsetof(context_damage_paint_t, ink)
    p = SUB p, @sizeof(context_damage_paint_t)
    i = SUB i, 1
next:
    i = ADD i, 1
    p = ADD p, @sizeof(context_damage_paint_t)
    BGE i, n, done
    f32 y = LD [p + 4]
    FBGE y, y1, next
    f32 h = LD [p + 12]
    y = FADD y, h
    FBGE y0, y, next
    f32 x = LD [p]
    FBGE x, x1, next
    f32 wide = LD [p + 8]
    x = FADD x, wide
    FBGE x0, x, next
    FBGE z, wide, next
    FBGE z, h, next
    RET i
done:
    RET n
}
