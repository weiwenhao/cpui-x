mod core

import cpui.render as render
import libc

// Port of crates/cpui/src/layout.rs subtree transforms (Container::scale / Container::translate):
// Transform, sanitize_scale / sanitize_translate, Tree::set_child_transform, child_transform_of,
// transform_of, window_rect, child_to_parent, child_space, and Tree::place / place_lines with the
// coordinate frame each container gives its children.
//
// A tree without child transforms keeps layout_tree.x's asm passes; Tree::transforms stays empty
// and every node's transform is the identity, as in Rust. A tree with any goes through the
// general per-node fit / grow (layout_tree_t.fit_node / grow_node) and the place below.

// Bounds of a subtree scale factor; values outside are clamped, and non-positive or non-finite
// values fall back to 1.
pub fn layout_min_scale():f32 { return 0.05 as f32 }
pub fn layout_max_scale():f32 { return 16.0 as f32 }

// Keeps a subtree scale factor finite and within MIN_SCALE..=MAX_SCALE.
pub fn layout_sanitize_scale(f32 factor):f32 {
    if float_finite(factor) && factor > 0.0 {
        return layout_clamp_scale(factor)
    }
    return 1.0
}

pub fn layout_clamp_scale(f32 v):f32 {
    if v < layout_min_scale() { return layout_min_scale() }
    if v > layout_max_scale() { return layout_max_scale() }
    return v
}

// Replaces a non-finite translation offset with 0.
pub fn layout_sanitize_translate(f32 offset):f32 {
    if float_finite(offset) { return offset }
    return 0.0
}

// An axis-aligned 2D scale and translation mapping local logical coordinates to another space:
// x' = x * scale + x_offset, y' = y * scale + y_offset.
pub type layout_transform_t = struct {
    f32 scale
    f32 x
    f32 y
}

pub fn layout_transform_identity():layout_transform_t {
    return layout_transform_t{scale: 1.0, x: 0.0, y: 0.0}
}

pub fn layout_transform_t.is_identity(self):bool {
    return self.scale == 1.0 && self.x == 0.0 && self.y == 0.0
}

pub fn layout_transform_t.point(self, f32 x, f32 y):(f32, f32) {
    return (self.x + x * self.scale, self.y + y * self.scale)
}

pub fn layout_transform_t.inverse_point(self, f32 x, f32 y):(f32, f32) {
    return ((x - self.x) / self.scale, (y - self.y) / self.scale)
}

pub fn layout_transform_t.rect(self, render.rect_t rect):render.rect_t {
    return render.rect_new(self.x + rect.x * self.scale, self.y + rect.y * self.scale, rect.w * self.scale, rect.h * self.scale)
}

pub fn layout_transform_t.inverse_rect(self, render.rect_t rect):render.rect_t {
    return render.rect_new((rect.x - self.x) / self.scale, (rect.y - self.y) / self.scale, rect.w / self.scale, rect.h / self.scale)
}

// Tree::set_child_transform: the 2D transform applied to the children of `index`. node_t keeps
// its slot in Tree::child_transforms plus one, 0 when its children share its space.
pub fn layout_tree_t.set_child_transform(*self, u32 index, layout_transform_t transform) {
    if transform.is_identity() { return }
    if self.child_transforms.len() >= 65535 { return }
    self.child_transforms.push(transform)
    self.nodes[index].child_transform = self.child_transforms.len() as u16
}

// Tree::child_transform_of: the transform applied to the children of node `index`, if any.
pub fn layout_tree_t.child_transform_of(*self, int index):(bool, layout_transform_t) {
    var slot = self.nodes[index].child_transform as int
    if slot == 0 { return (false, layout_transform_identity()) }
    return (true, self.child_transforms[slot - 1])
}

// The scale of node `index`'s child transform, 1 without one.
pub fn layout_tree_t.child_scale_of(*self, int index):f32 {
    var slot = self.nodes[index].child_transform as int
    if slot == 0 { return 1.0 }
    return self.child_transforms[slot - 1].scale
}

// Tree::transform_of: the accumulated local-to-window transform of node `index`.
pub fn layout_tree_t.transform_of(*self, int index):layout_transform_t {
    if index < self.transforms.len() { return self.transforms[index] }
    return layout_transform_identity()
}

// Tree::window_rect: the rectangle of node `index` in window logical coordinates.
pub fn layout_tree_t.window_rect(*self, int index):render.rect_t {
    return self.transform_of(index).rect(self.nodes[index].rect)
}

// Tree::child_to_parent: maps `rect` from `parent`'s child coordinate space into `parent`'s own.
pub fn layout_tree_t.child_to_parent(*self, int parent, render.rect_t rect):render.rect_t {
    var ct = self.child_transform_of(parent)
    if !ct[0] { return rect }
    var t = ct[1]
    var p = &self.nodes[parent]
    return render.rect_new(p.rect.x + p.style.padding.left + t.x + rect.x * t.scale, p.rect.y + p.style.padding.top + t.y + rect.y * t.scale, rect.w * t.scale, rect.h * t.scale)
}

// Tree::child_space: the coordinate frame for the children of node `i`: content rect, reference
// rect for absolute and pinned children, inherited scroll shift, local-to-window transform and
// physical scale.
pub type layout_child_space_t = struct {
    render.rect_t content
    render.rect_t rect
    i32 shift_x
    i32 shift_y
    layout_transform_t t
    f32 scale
}

pub fn layout_tree_t.child_space(*self, int i, f32 scale):layout_child_space_t {
    var parent_t = self.transform_of(i)
    var node = &self.nodes[i]
    var pad = node.style.padding
    var ct = self.child_transform_of(i)
    if ct[0] {
        var local_t = ct[1]
        var inner_w = node.rect.w - pad.left - pad.right
        if inner_w < 0.0 { inner_w = 0.0 }
        inner_w = inner_w / local_t.scale
        var inner_h = node.rect.h - pad.top - pad.bottom
        if inner_h < 0.0 { inner_h = 0.0 }
        inner_h = inner_h / local_t.scale
        var ox = node.rect.x + pad.left + local_t.x
        var oy = node.rect.y + pad.top + local_t.y
        var child_t = layout_transform_t{
            scale: parent_t.scale * local_t.scale,
            x: parent_t.x + parent_t.scale * ox,
            y: parent_t.y + parent_t.scale * oy,
        }
        // The container's own box in the space of its children, which absolute and pinned
        // children are placed against: its size with the padding taken out of the local origin,
        // so that the box edges stay where an untransformed container puts them, and `translate`
        // moves them as it moves every other child.
        var boxed = render.rect_new(-pad.left / local_t.scale, -pad.top / local_t.scale, node.rect.w / local_t.scale, node.rect.h / local_t.scale)
        return layout_child_space_t{
            content: render.rect_new(0.0, 0.0, inner_w, inner_h),
            rect: boxed,
            shift_x: 0,
            shift_y: 0,
            t: child_t,
            scale: scale * child_t.scale,
        }
    }
    var d = &self.drawn[i]
    var rect = render.rect_new(d.x, d.y, node.rect.w, node.rect.h)
    var cw = rect.w - pad.left - pad.right
    if cw < 0.0 { cw = 0.0 }
    var ch = rect.h - pad.top - pad.bottom
    if ch < 0.0 { ch = 0.0 }
    return layout_child_space_t{
        content: render.rect_new(rect.x + pad.left, rect.y + pad.top, cw, ch),
        rect: rect,
        shift_x: d.shift_x,
        shift_y: d.shift_y,
        t: parent_t,
        scale: scale * parent_t.scale,
    }
}

// Tree::put with its transform: moves `child` to (x, y), as if nothing scrolled, and by the shift
// in whole physical pixels at `scale`, and gives it `t`.
fn layout_tree_t.put_in(*self, u32 child, f32 x, f32 y, i32 shift_x, i32 shift_y, f32 scale, layout_transform_t t) {
    var d = &self.drawn[child]
    d.x = x
    d.y = y
    d.shift_x = shift_x
    d.shift_y = shift_y
    var c = &self.nodes[child]
    c.rect.x = x + (shift_x as f32) / scale
    c.rect.y = y + (shift_y as f32) / scale
    if self.transforms.len() > 0 { self.transforms[child] = t }
}

// Tree::place_lines in the children's coordinate frame.
fn layout_tree_t.place_lines_in(*self, int i, f32 scale) {
    var style = self.nodes[i].style
    var space = self.child_space(i, scale)
    var content = space.content
    var rect = space.rect
    var child_scale = space.scale
    var sc = self.scrolled(i, space.shift_x, space.shift_y)
    var bx = (sc[0] as f32) / child_scale
    var by = (sc[1] as f32) / child_scale
    var x0 = content.x - bx
    var inner = content.w
    var window = self.nodes[0].rect
    var gap_x = style.gaps_x()
    var gap_y = style.gaps_y()
    var top = content.y - by
    var y = top
    f32 widest = 0.0
    var unit = self.row_unit(i, content.h)
    u32 row = 0
    var start = self.nodes[i].first
    for start != layout_none() {
        var lf = self.line_from(start)
        var end = lf[0]
        var width = lf[1]
        var height = lf[2]
        var count = lf[3]
        if count > 0 {
            height = self.row_height(i, unit[0], unit[1], row, height)
            row += 1
        }
        var free = inner - width
        if free < 0.0 { free = 0.0 }
        var extra = layout_spread(style.main as int, free, count)
        var x = x0 + layout_offset(style.main as int, free, count)
        var child = start
        for child != end {
            var c = &self.nodes[child]
            var next = c.next
            if c.has_float {
                var p = layout_float_origin(c.floating, c.rect, c.style.offset_x, c.style.offset_y, window)
                self.put_in(child, p.x, p.y, 0, 0, scale, layout_transform_identity())
                child = next
                continue
            }
            var at_x = x
            var at_y = y
            var moved_x = sc[2]
            var moved_y = sc[3]
            if c.has_pin {
                var p2 = c.pin.origin(rect, c.rect)
                at_x = p2.x
                at_y = p2.y
                moved_x = space.shift_x
                moved_y = space.shift_y
            } else if c.style.absolute {
                var p3 = layout_absolute_origin(*c, rect)
                at_x = p3.x - bx
                at_y = p3.y - by
            } else {
                var align = style.cross
                if c.style.has_align_self { align = c.style.align_self }
                var room = height - c.outer_size(LAYOUT_AXIS_Y)
                if room < 0.0 { room = 0.0 }
                var down = layout_offset(align as int, room, 1) + c.style.margin.top
                at_x = x + c.style.margin.left + c.style.offset_x
                at_y = y + down + c.style.offset_y
                x += c.outer_size(LAYOUT_AXIS_X) + gap_x + extra
            }
            self.put_in(child, at_x, at_y, moved_x, moved_y, child_scale, space.t)
            child = next
        }
        if width > widest { widest = width }
        y += height + gap_y
        start = end
    }
    self.nodes[i].extent_w = widest
    var ext_h = y - gap_y - top
    if ext_h < 0.0 { ext_h = 0.0 }
    self.nodes[i].extent_h = ext_h
}

// Tree::place for a tree with child transforms: every node's children are placed in the frame
// child_space gives them, and each child takes that frame's transform.
pub fn layout_tree_t.place_transformed(*self, f32 scale) {
    var n_nodes = self.nodes.len()
    var drawn_ptr = frame_vec_overwrite(&self.drawn, n_nodes)
    var t_ptr = frame_vec_overwrite(&self.transforms, n_nodes)
    if n_nodes == 0 { return }
    libc.memset(drawn_ptr, 0, (n_nodes * @sizeof(layout_drawn_t)) as u64)
    var k = 0
    for k < n_nodes {
        self.transforms[k] = layout_transform_identity()
        k += 1
    }
    self.drawn[0].x = self.nodes[0].rect.x
    self.drawn[0].y = self.nodes[0].rect.y
    var i = 0
    for i < n_nodes {
        self.place_node_in(i, scale)
        i += 1
    }
}

fn layout_tree_t.place_node_in(*self, int i, f32 scale) {
    var none = layout_none()
    var node = &self.nodes[i]
    if node.first == none { return }
    if node.wraps() {
        self.place_lines_in(i, scale)
        return
    }
    var style = node.style
    var space = self.child_space(i, scale)
    var rect = space.rect
    var child_t = space.t
    var child_scale = space.scale
    var inner_x = space.content.x
    var inner_y = space.content.y
    var inner_w = space.content.w
    var inner_h = space.content.h
    var window = self.nodes[0].rect
    var main = layout_main_axis(style.direction as int)
    if main < 0 {
        var child = node.first
        for child != none {
            var c = &self.nodes[child]
            var next = c.next
            if c.has_float {
                var fp = layout_float_origin(c.floating, c.rect, c.style.offset_x, c.style.offset_y, window)
                self.put_in(child, fp.x, fp.y, 0, 0, scale, layout_transform_identity())
                child = next
                continue
            }
            f32 at_x = 0.0
            f32 at_y = 0.0
            if c.has_pin {
                var pp = c.pin.origin(rect, c.rect)
                at_x = pp.x
                at_y = pp.y
            } else if c.style.absolute {
                var ap = layout_absolute_origin(*c, rect)
                at_x = ap.x
                at_y = ap.y
            } else {
                // Margins keep a stacked child from the edges it is aligned to.
                var across = style.main
                if c.style.has_justify_self { across = c.style.justify_self }
                var down = style.cross
                if c.style.has_align_self { down = c.style.align_self }
                var free_x = inner_w - c.outer_size(LAYOUT_AXIS_X)
                if free_x < 0.0 { free_x = 0.0 }
                var free_y = inner_h - c.outer_size(LAYOUT_AXIS_Y)
                if free_y < 0.0 { free_y = 0.0 }
                at_x = inner_x + c.style.margin.left + layout_offset(across as int, free_x, 1) + c.style.offset_x
                at_y = inner_y + c.style.margin.top + layout_offset(down as int, free_y, 1) + c.style.offset_y
            }
            self.put_in(child, at_x, at_y, space.shift_x, space.shift_y, child_scale, child_t)
            child = next
        }
        return
    }
    var is_row = main == LAYOUT_AXIS_X
    var main_start = inner_y
    var main_len = inner_h
    var cross_start = inner_x
    var cross_len = inner_w
    if is_row {
        main_start = inner_x
        main_len = inner_w
        cross_start = inner_y
        cross_len = inner_h
    }
    var main_gap = style.main_gap()
    f32 used = 0.0
    f32 widest = 0.0
    u32 count = 0
    var child = node.first
    for child != none {
        var c = &self.nodes[child]
        if !c.detached() {
            used += c.outer_size(main)
            count += 1
            var across_size = c.outer_size(1 - main)
            if across_size > widest { widest = across_size }
        }
        child = c.next
    }
    if count > 1 { used += main_gap * ((count - 1) as f32) }
    var free = main_len - used
    if free < 0.0 { free = 0.0 }
    var extra = layout_spread(style.main as int, free, count)
    var sc = self.scrolled(i, space.shift_x, space.shift_y)
    var bx = sc[0]
    var by = sc[1]
    var main_blocks = by
    var cross_blocks = bx
    if is_row {
        main_blocks = bx
        cross_blocks = by
    }
    var cursor = main_start + layout_offset(style.main as int, free, count) - (main_blocks as f32) / child_scale
    cross_start = cross_start - (cross_blocks as f32) / child_scale
    // Without children in its flow, it keeps the extent its own content gave it, as a text input
    // does.
    if count > 0 {
        if is_row {
            self.nodes[i].extent_w = used
            self.nodes[i].extent_h = widest
        } else {
            self.nodes[i].extent_w = widest
            self.nodes[i].extent_h = used
        }
    }
    // Baseline row: align to the lowest baseline.
    f32 lowest = 0.0
    if is_row {
        child = self.nodes[i].first
        for child != none {
            var c = &self.nodes[child]
            var al = style.cross
            if c.style.has_align_self { al = c.style.align_self }
            if al == ALIGN_BASELINE && !c.detached() {
                var bl = self.baseline_of(child) + c.style.margin.top
                if bl > lowest { lowest = bl }
            }
            child = c.next
        }
    }
    child = self.nodes[i].first
    for child != none {
        var c = &self.nodes[child]
        var next = c.next
        if c.has_float {
            var fp = layout_float_origin(c.floating, c.rect, c.style.offset_x, c.style.offset_y, window)
            self.put_in(child, fp.x, fp.y, 0, 0, scale, layout_transform_identity())
            child = next
            continue
        }
        if c.has_pin {
            var pp = c.pin.origin(rect, c.rect)
            self.put_in(child, pp.x, pp.y, space.shift_x, space.shift_y, child_scale, child_t)
            child = next
            continue
        }
        if c.style.absolute {
            // Placed in the box as unscrolled, and scrolled with the content.
            var ap = layout_absolute_origin(*c, rect)
            self.put_in(child, ap.x - (bx as f32) / child_scale, ap.y - (by as f32) / child_scale, sc[2], sc[3], child_scale, child_t)
            child = next
            continue
        }
        var margins = layout_margins(c.style.margin, main)
        var above = layout_margins(c.style.margin, 1 - main)[0]
        var size = layout_get(c.rect, main)
        var align = style.cross
        if c.style.has_align_self { align = c.style.align_self }
        f32 at = 0.0
        if align == ALIGN_BASELINE && is_row {
            at = cross_start + lowest - self.baseline_of(child)
        } else {
            var cf = cross_len - c.outer_size(1 - main)
            if cf < 0.0 { cf = 0.0 }
            at = cross_start + above + layout_offset(align as int, cf, 1)
        }
        // Offset moves only the drawing, not the space taken.
        var dx = self.nodes[child].style.offset_x
        var dy = self.nodes[child].style.offset_y
        if is_row {
            self.put_in(child, cursor + margins[0] + dx, at + dy, sc[2], sc[3], child_scale, child_t)
        } else {
            self.put_in(child, at + dx, cursor + margins[0] + dy, sc[2], sc[3], child_scale, child_t)
        }
        cursor += margins[0] + size + margins[1] + main_gap + extra
        child = next
    }
}
