mod core

import allocator as ac
import cpui.render as render
import libc

// Port of crates/cpui/src/layout.rs Node and Tree structure/open/close/leaf APIs.
// The flex fit/grow/place algorithms follow in subsequent chunks.

pub const PAIR_NONE = 0
pub const PAIR_LIST_STACKED = 1
pub const PAIR_LIST_UNSTACKED = 2
pub const PAIR_ROW = 3

pub fn layout_none():u32 { return 4294967295 }

pub type pin_t = struct {
    u8 kind
    f32 a
    f32 b
}
pub fn pin_right(f32 right, f32 top):pin_t { return pin_t{kind: 0, a: right, b: top} }
pub fn pin_bottom(f32 left, f32 bottom):pin_t { return pin_t{kind: 1, a: left, b: bottom} }
pub fn pin_t.origin(self, render.rect_t parent, render.rect_t size):layout_point_t {
    if self.kind == 0 { return layout_point_t{x: parent.right() - self.a - size.w, y: parent.y + self.b} }
    return layout_point_t{x: parent.x + self.a, y: parent.bottom() - self.b - size.h}
}

// Ordered by alignment after the style, as rustc lays Node out; floats and pins, rare, go last.
pub type node_t = struct {
    // What a build decides, compared as one run of bytes by same_inputs (ui_tree_reuse.x).
    style_t style
    f32 content_w
    f32 min_content
    f32 baseline
    u32 parent
    u32 first
    u32 last
    u32 next
    u32 end
    bool both_axes
    bool pans
    bool yields
    bool has_float
    bool has_pin
    bool breaks
    // Node::child_transform: its slot in Tree::child_transforms plus one, 0 when its children share
    // its space.
    u16 child_transform
    u8 pairs
    // What the layout writes as well, or by itself.
    bool shrink
    bool frozen
    f32 content_h
    i32 scroll_x
    i32 scroll_y
    render.rect_t rect
    f32 extent_w
    f32 extent_h
    f32 min_w
    u32 line
    place_t floating
    pin_t pin
    // Ranges (start, len) in Tree::grid_weights for the column and row stretch factors of a
    // grid, or (0, 0).
    u32 col_weights_start
    u32 col_weights_len
    u32 row_weights_start
    u32 row_weights_len
}

pub fn node_t.clips_x(*self):bool {
    if self.style.clip { return true }
    return self.pairs == PAIR_LIST_STACKED || self.pairs == PAIR_LIST_UNSTACKED
}
pub fn node_t.clip_rect(*self, render.rect_t rect):render.rect_t {
    if self.style.clip { return rect.intersect(self.rect) }
    if self.clips_x() {
        return rect.intersect(render.rect_new(self.rect.x, rect.y, self.rect.w, rect.h))
    }
    return rect
}
pub fn node_t.content_in(*self, render.rect_t rect):render.rect_t {
    var pad = self.style.padding
    return render.rect_new(rect.x + pad.left, rect.y + pad.top, rect.w - pad.left - pad.right, rect.h - pad.top - pad.bottom)
}
pub fn node_t.detached(*self):bool {
    return self.has_float || self.has_pin || self.style.absolute
}
pub fn node_t.wraps(*self):bool {
    return self.style.wrap && self.style.direction == DIRECTION_ROW
}

pub type layout_drawn_t = struct {
    f32 x
    f32 y
    i32 shift_x
    i32 shift_y
}

pub type layout_tree_t = struct {
    vec<node_t> nodes
    vec<u32> open_stack
    int open_len
    vec<layout_drawn_t> drawn
    // The float nodes of this build, in preorder: Context::after_layout gives each its own layer.
    vec<u32> floats
    // Grid track stretch weights, sanitized; nodes hold ranges into it.
    vec<f32> grid_weights
    // Tree::child_transforms and Tree::transforms (layout_transform.x); `transforms` stays empty
    // when no container transforms its children.
    vec<layout_transform_t> child_transforms
    vec<layout_transform_t> transforms
    // While a build is only compared with the tree painted last (ui_tree_slots.x) no links are kept, and `written` holds
    // the nodes that are there. `how` tells who wrote each node.
    bool skipping
    // The next node is changed after its children are declared: it is written, and compared at the end.
    bool late
    vec<u8> how
    vec<u32> written
    // So many of `written` were found to be the same.
    int checked
}

pub fn layout_tree_new():layout_tree_t {
    return layout_tree_t{
        nodes: vec<node_t>.alloc(&ac.heap, node_t{}, 0),
        open_stack: vec<u32>.alloc(&ac.heap, 0, 0),
        open_len: 0,
        drawn: vec<layout_drawn_t>.alloc(&ac.heap, layout_drawn_t{}, 0),
        floats: vec<u32>.alloc(&ac.heap, 0, 0),
        grid_weights: vec<f32>.alloc(&ac.heap, 0.0, 0),
        child_transforms: vec<layout_transform_t>.alloc(&ac.heap, layout_transform_t{}, 0),
        transforms: vec<layout_transform_t>.alloc(&ac.heap, layout_transform_t{}, 0),
        how: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        written: vec<u32>.alloc(&ac.heap, 0, 0),
    }
}

pub fn layout_tree_t.clear(*self) {
    frame_vec_clear(&self.nodes)
    frame_vec_clear(&self.open_stack)
    frame_vec_clear(&self.drawn)
    frame_vec_clear(&self.floats)
    frame_vec_clear(&self.grid_weights)
    frame_vec_clear(&self.child_transforms)
    frame_vec_clear(&self.transforms)
    frame_vec_clear(&self.how)
    frame_vec_clear(&self.written)
    self.skipping = false
    self.late = false
    self.open_len = 0
}

// Replaces a non-positive or non-finite grid track stretch weight with 1.
fn layout_sanitize_weight(f32 weight):f32 {
    if float_finite(weight) && weight > 0.0 { return weight }
    return 1.0
}

// Tree::push_grid_weights: stores sanitized grid track weights; returns their (start, len) range.
pub fn layout_tree_t.push_grid_weights(*self, vec<f32> weights):(u32, u32) {
    var n = weights.len()
    if n == 0 { return (0 as u32, 0 as u32) }
    var start = self.grid_weights.len() as u32
    var k = 0
    for k < n {
        self.grid_weights.push(layout_sanitize_weight(weights[k]))
        k += 1
    }
    return (start, n as u32)
}

// Tree::set_grid_weights: attaches column and row stretch weight ranges to `index`.
pub fn layout_tree_t.set_grid_weights(*self, u32 index, u32 col_start, u32 col_len, u32 row_start, u32 row_len) {
    var node = &self.nodes[index]
    node.col_weights_start = col_start
    node.col_weights_len = col_len
    node.row_weights_start = row_start
    node.row_weights_len = row_len
}

fn layout_tree_t.grid_weight(*self, u32 start, u32 len, u32 index):f32 {
    if index < len { return self.grid_weights[(start + index) as int] }
    return 1.0
}

// Tree::weight_sum: the weights of tracks from..to, or their count without weights.
fn layout_tree_t.weight_sum(*self, u32 start, u32 len, u32 from, u32 to):f32 {
    if len == 0 { return (to - from) as f32 }
    f32 sum = 0.0
    var k = from
    for k < to {
        sum += self.grid_weight(start, len, k)
        k += 1
    }
    return sum
}

pub fn layout_tree_t.current(*self):u32 {
    if self.open_len == 0 { return layout_none() }
    return self.open_stack[self.open_len - 1]
}

pub fn layout_tree_t.open(*self, style_t style):u32 {
    return self.open_style(&style)
}

// The style leads node_t: copy it, then zero only the rest of the node.
fn layout_tree_t.open_style(*self, ptr<style_t> style):u32 {
    var index = self.nodes.len() as u32
    var n = frame_vec_append_raw(&self.nodes)
    libc.memmove(n as anyptr, style as anyptr, @sizeof(style_t) as u64)
    libc.memset((n as anyptr as int + @sizeof(style_t)) as anyptr, 0, (@sizeof(node_t) - @sizeof(style_t)) as u64)
    self.link_node(index, n)
    return index
}

fn layout_tree_t.open_node(*self):u32 {
    var index = self.nodes.len() as u32
    var n = frame_vec_append_zero(&self.nodes)
    self.link_node(index, n)
    return index
}

fn layout_tree_t.link_node(*self, u32 index, ptr<node_t> n) {
    var parent = self.current()
    n.parent = parent
    n.first = layout_none()
    n.last = layout_none()
    n.next = layout_none()
    n.end = layout_none()
    n.baseline = -1.0
    if self.late { self.how.push(SLOT_LATE) } else { self.how.push(SLOT_OTHER) }
    self.late = false
    if self.skipping {
        self.written.push(index)
    } else if parent != layout_none() {
        var previous = self.nodes[parent].last
        self.nodes[parent].last = index
        if previous == layout_none() { self.nodes[parent].first = index } else { self.nodes[previous].next = index }
    }
    self.enter(index)
}

// Node `index`, just opened, was written by `how`; one that still changes stays SLOT_LATE.
fn layout_tree_t.written_by(*self, u32 index, u8 how):void {
    if self.how[index as int] != SLOT_LATE { self.how[index as int] = how }
}

fn layout_tree_t.enter(*self, u32 index):void {
    if self.open_len < self.open_stack.len() {
        self.open_stack[self.open_len] = index
    } else {
        self.open_stack.push(index)
    }
    self.open_len += 1
}

pub fn layout_tree_t.close(*self) {
    if self.open_len == 0 { return }
    self.open_len -= 1
    if self.skipping { return }
    var index = self.open_stack[self.open_len]
    self.nodes[index].end = self.nodes.len() as u32
}

// Links nodes that only know their parents, as opening and closing them in turn would have.
fn layout_tree_t.link_all(*self):void {
    var n = self.nodes.len()
    var i = 0
    for i < n {
        var node = &self.nodes[i]
        node.first = layout_none()
        node.last = layout_none()
        node.next = layout_none()
        node.end = (i + 1) as u32
        if node.parent != layout_none() {
            var parent = &self.nodes[node.parent as int]
            if parent.last == layout_none() { parent.first = i as u32 } else { self.nodes[parent.last as int].next = i as u32 }
            parent.last = i as u32
        }
        i += 1
    }
    // A node ends where its last child does.
    i = n - 1
    for i >= 0 {
        var node = &self.nodes[i]
        if node.last != layout_none() { node.end = self.nodes[node.last as int].end }
        i -= 1
    }
    i = 0
    for i < self.open_len {
        self.nodes[self.open_stack[i] as int].end = layout_none()
        i += 1
    }
}

pub fn layout_tree_t.leaf(*self, style_t style, f32 content_w, f32 content_h):u32 {
    var index = self.open_style(&style)
    self.nodes[index].content_w = content_w
    self.nodes[index].content_h = content_h
    self.close()
    return index
}

pub fn layout_tree_t.wrap_leaf(*self, style_t style, f32 content_w, f32 content_h, f32 min_content):u32 {
    var index = self.leaf(style, content_w, content_h)
    self.nodes[index].shrink = true
    self.nodes[index].min_content = min_content
    return index
}

pub fn layout_tree_t.open_float(*self, style_t style, place_t place):u32 {
    var index = self.open(style)
    self.nodes[index].has_float = true
    self.nodes[index].floating = place
    self.floats.push(index)
    return index
}

// A float whose `place` is a point such as the pointer rather than a position.
pub fn layout_tree_t.open_pointer_float(*self, style_t style, place_t place):u32 {
    var at = place
    at.pointer = true
    return self.open_float(style, at)
}

pub fn layout_tree_t.pinned(*self, style_t style, f32 w, f32 h, pin_t pin):u32 {
    var index = self.leaf(style.w_px(w).h_px(h), 0.0, 0.0)
    self.nodes[index].has_pin = true
    self.nodes[index].pin = pin
    return index
}

pub fn layout_tree_t.set_baseline(*self, u32 index, f32 baseline) {
    self.nodes[index].baseline = baseline
}

pub const LAYOUT_AXIS_X = 0
pub const LAYOUT_AXIS_Y = 1

fn layout_limits(ptr<style_t> style, int axis):(f32, f32) {
    if axis == LAYOUT_AXIS_X { return (style.min_width, style.max_width) }
    return (style.min_height, style.max_height)
}
pub fn layout_clamp_size(style_t style, int axis, f32 v):f32 {
    return style.clamp_size(axis, v)
}
fn style_t.clamp_size(*self, int axis, f32 v):f32 {
    var lim = layout_limits(self, axis)
    var x = v
    if !float_finite(x) { x = 0.0 }
    if x > lim[1] { x = lim[1] }
    if x < lim[0] { x = lim[0] }
    return x
}
fn layout_sizing_of(ptr<node_t> node, int axis):sizing_t {
    if axis == LAYOUT_AXIS_X { return node.style.width }
    return node.style.height
}
fn layout_grower_of(ptr<node_t> node, int axis):(bool, f32) {
    var s = layout_sizing_of(node, axis)
    if s.kind == SIZING_GROW && s.value > 0.0 && !node.frozen && !node.detached() { return (true, s.value) }
    return (false, 0.0)
}
pub fn layout_grower(node_t node, int axis):(bool, f32) {
    return layout_grower_of(&node, axis)
}
pub fn layout_main_axis(int direction):int {
    if direction == DIRECTION_ROW { return LAYOUT_AXIS_X }
    if direction == DIRECTION_COLUMN { return LAYOUT_AXIS_Y }
    return -1
}
pub fn layout_offset(int align, f32 free, u32 count):f32 {
    if align == ALIGN_CENTER { return free / 2.0 }
    if align == ALIGN_END { return free }
    if align == ALIGN_AROUND {
        var c = count
        if c < 1 { c = 1 }
        return free / (2.0 * (c as f32))
    }
    if align == ALIGN_EVENLY { return free / ((count as f32) + 1.0) }
    return 0.0
}
pub fn layout_spread(int align, f32 free, u32 count):f32 {
    if align == ALIGN_BETWEEN && count > 1 { return free / ((count - 1) as f32) }
    if align == ALIGN_AROUND && count > 0 { return free / (count as f32) }
    if align == ALIGN_EVENLY { return free / ((count as f32) + 1.0) }
    return 0.0
}
fn layout_get(render.rect_t rect, int axis):f32 {
    if axis == LAYOUT_AXIS_X { return rect.w }
    return rect.h
}
fn layout_set(render.rect_t rect, int axis, f32 value):render.rect_t {
    var r = rect
    if axis == LAYOUT_AXIS_X { r.w = value } else { r.h = value }
    return r
}
fn layout_margins(edges_t margin, int axis):(f32, f32) {
    if axis == LAYOUT_AXIS_X { return (margin.left, margin.right) }
    return (margin.top, margin.bottom)
}
pub fn layout_outer(node_t node, int axis):f32 {
    return node.outer_size(axis)
}
fn node_t.outer_size(*self, int axis):f32 {
    var margins = layout_margins(self.style.margin, axis)
    return layout_get(self.rect, axis) + margins[0] + margins[1]
}
fn layout_insets(style_t style, int axis):(bool, f32, bool, f32) {
    if axis == LAYOUT_AXIS_X { return (style.inset.has_left, style.inset.left, style.inset.has_right, style.inset.right) }
    return (style.inset.has_top, style.inset.top, style.inset.has_bottom, style.inset.bottom)
}
pub fn layout_absolute_size(node_t node, int axis, f32 len):f32 {
    var m = layout_margins(node.style.margin, axis)
    var ins = layout_insets(node.style, axis)
    f32 near = 0.0
    if ins[0] { near = ins[1] }
    f32 far = 0.0
    if ins[2] { far = ins[3] }
    var between = len - m[0] - m[1] - near - far
    var size = layout_get(node.rect, axis)
    var s = layout_sizing_of(&node, axis)
    if s.kind == SIZING_PERCENT { return len * s.value }
    if s.kind == SIZING_GROW { return between }
    if s.kind == SIZING_FIT && ins[0] && ins[2] { return between }
    if s.kind == SIZING_FIT && axis == LAYOUT_AXIS_X && node.shrink {
        var v = size
        if v > between { v = between }
        if v < node.min_w { v = node.min_w }
        return v
    }
    return size
}
fn layout_absolute_start(node_t node, int axis, f32 start, f32 len):f32 {
    var m = layout_margins(node.style.margin, axis)
    var ins = layout_insets(node.style, axis)
    var align = 0
    f32 shift = 0.0
    if axis == LAYOUT_AXIS_X {
        if node.style.has_justify_self { align = node.style.justify_self as int }
        shift = node.style.offset_x
    } else {
        if node.style.has_align_self { align = node.style.align_self as int }
        shift = node.style.offset_y
    }
    var size = layout_get(node.rect, axis)
    var at = start
    if ins[0] { at = start + ins[1] + m[0] } else if ins[2] { at = start + len - ins[3] - m[1] - size } else {
        var free = len - size - m[0] - m[1]
        if free < 0.0 { free = 0.0 }
        at = start + m[0] + layout_offset(align, free, 1)
    }
    return at + shift
}
pub fn layout_absolute_origin(node_t node, render.rect_t parent):layout_point_t {
    return layout_point_t{x: layout_absolute_start(node, LAYOUT_AXIS_X, parent.x, parent.w), y: layout_absolute_start(node, LAYOUT_AXIS_Y, parent.y, parent.h)}
}

fn layout_tree_t.baseline_of(*self, u32 n):f32 {
    var node = &self.nodes[n]
    var top = node.style.padding.top
    if node.first == layout_none() {
        if node.baseline >= 0.0 { return top + node.baseline }
        return node.rect.h
    }
    var child = node.first
    for child != layout_none() && self.nodes[child].detached() {
        child = self.nodes[child].next
    }
    if child == layout_none() || node.wraps() { return node.rect.h }
    var c = &self.nodes[child]
    var inner_h = node.rect.h - top - node.style.padding.bottom
    if inner_h < 0.0 { inner_h = 0.0 }
    // Under a child transform the children sit in its scaled, translated space.
    f32 child_scale = 1.0
    f32 offset_y = 0.0
    if node.child_transform != 0 {
        var child_t = self.child_transforms[(node.child_transform as int) - 1]
        child_scale = child_t.scale
        offset_y = child_t.y
        inner_h = inner_h / child_scale
    }
    f32 down = 0.0
    if node.style.direction == DIRECTION_COLUMN {
        f32 used = 0.0
        var count = 0
        var k = node.first
        for k != layout_none() {
            var kid = &self.nodes[k]
            if !kid.detached() { used += kid.outer_size(LAYOUT_AXIS_Y); count += 1 }
            k = kid.next
        }
        if count > 1 { used += node.style.main_gap() * ((count - 1) as f32) }
        var free = inner_h - used
        if free < 0.0 { free = 0.0 }
        down = layout_offset(node.style.main as int, free, count as u32) + c.style.margin.top
    } else {
        var free2 = inner_h - c.outer_size(LAYOUT_AXIS_Y)
        if free2 < 0.0 { free2 = 0.0 }
        var align = node.style.cross
        if c.style.has_align_self { align = c.style.align_self }
        down = layout_offset(align as int, free2, 1) + c.style.margin.top
    }
    if node.child_transform != 0 { return top + offset_y + (down + self.baseline_of(child)) * child_scale }
    return top + down + self.baseline_of(child)
}

// Port of Tree::fit (bottom-up content sizing). PairLayout special widths are
// not wired yet; counts/axis logic and clamps follow layout.rs.
pub fn layout_tree_t.fit(*self, int axis) {
    var i = self.nodes.len() - 1
    if self.child_transforms.len() > 0 {
        for i >= 0 {
            self.fit_node(i, axis)
            i -= 1
        }
        return
    }
    for i >= 0 {
        // Most nodes in one asm scan; it stops at the ones fit_node sizes.
        i = layout_fit_span_asm(&self.nodes[0] as anyptr, i, axis)
        if i < 0 { break }
        self.fit_node(i, axis)
        i -= 1
    }
}

fn layout_tree_t.fit_node(*self, int i, int axis) {
    var none = 4294967295 as u32
    var is_x = axis == LAYOUT_AXIS_X
    var node = &self.nodes[i]
    var st = &node.style
    f32 pad = 0.0
    var sizing_kind = 0
    f32 sizing_val = 0.0
    f32 content = 0.0
    f32 lim_min = 0.0
    f32 lim_max = 0.0
    if is_x {
        pad = st.padding.left + st.padding.right
        sizing_kind = st.width.kind as int
        sizing_val = st.width.value
        content = node.content_w
        lim_min = st.min_width
        lim_max = st.max_width
    } else {
        pad = st.padding.top + st.padding.bottom
        sizing_kind = st.height.kind as int
        sizing_val = st.height.value
        content = node.content_h
        lim_min = st.min_height
        lim_max = st.max_height
    }
    var dir = st.direction
    var main_ax = -1
    if dir == DIRECTION_ROW { main_ax = LAYOUT_AXIS_X } else if dir == DIRECTION_COLUMN { main_ax = LAYOUT_AXIS_Y }
    var along = main_ax == axis
    var wraps = st.wrap && dir == DIRECTION_ROW
    var by_baseline = !is_x && dir == DIRECTION_ROW && !wraps
    f32 main_gap = st.gap
    if dir == DIRECTION_ROW && st.has_gap_x { main_gap = st.gap_x } else if dir == DIRECTION_COLUMN && st.has_gap_y { main_gap = st.gap_y }
    f32 gaps_y = st.gap
    if st.has_gap_y { gaps_y = st.gap_y }
    f32 above = 0.0
    f32 below = 0.0
    f32 sum = 0.0
    f32 max = 0.0
    u32 count = 0
    f32 min_sum = 0.0
    f32 min_max = 0.0
    var shrink = false
    f32 lines = 0.0
    f32 line_max = 0.0
    u32 line = 0
    var child = node.first
    for child != none {
        var c = &self.nodes[child]
        if !(c.has_float || c.has_pin || c.style.absolute) {
            f32 size = 0.0
            if is_x { size = c.rect.w + c.style.margin.left + c.style.margin.right } else { size = c.rect.h + c.style.margin.top + c.style.margin.bottom }
            if c.line != line {
                lines += line_max + gaps_y
                line = c.line
                line_max = 0.0
            }
            if size > line_max { line_max = size }
            if by_baseline {
                var calign = st.cross
                if c.style.has_align_self { calign = c.style.align_self }
                if calign == ALIGN_BASELINE {
                    var baseline = self.baseline_of(child) + c.style.margin.top
                    if baseline > above { above = baseline }
                    if size - baseline > below { below = size - baseline }
                }
            }
            sum += size
            if size > max { max = size }
            count += 1
            var min_w = c.min_w + c.style.margin.left + c.style.margin.right
            min_sum += min_w
            if min_w > min_max { min_max = min_w }
            if c.shrink { shrink = true }
        }
        child = c.next
    }
    f32 gaps = 0.0
    if count > 1 { gaps = main_gap * ((count - 1) as f32) }
    var inner = content
    var min_inner = content
    if count > 0 {
        if (along || node.both_axes) && st.clip && lim_max >= (3.4e38 as f32) {
            inner = 0.0
            min_inner = 0.0
        } else if wraps && is_x && st.columns > 0 {
            var n = st.columns as f32
            inner = max * n + main_gap * (n - 1.0)
            min_inner = min_max
        } else if wraps && is_x && st.column_min > 0.0 {
            inner = st.column_min * (count as f32) + gaps
            min_inner = min_max
        } else if wraps && is_x {
            inner = sum + gaps
            min_inner = min_max
        } else if wraps {
            inner = lines + line_max
            min_inner = 0.0
        } else if along {
            inner = sum + gaps
            min_inner = min_sum + gaps
        } else {
            inner = above + below
            if max > inner { inner = max }
            min_inner = min_max
        }
    } else if node.shrink {
        min_inner = node.min_content
    }
    if is_x && node.pairs == PAIR_LIST_UNSTACKED {
        var pw = self.pair_widths(i)
        inner = pw.label + pw.gap + pw.value
    }
    if node.yields { min_inner = 0.0; shrink = true }
    if node.child_transform != 0 {
        var child_scale = self.child_scale_of(i)
        inner = inner * child_scale
        min_inner = min_inner * child_scale
    }
    var has_fixed = false
    f32 fixed = 0.0
    if sizing_kind == SIZING_FIXED { has_fixed = true; fixed = sizing_val }
    if st.has_aspect_ratio && st.aspect_ratio > 0.0 && sizing_kind == SIZING_FIT {
        if !is_x { has_fixed = true; fixed = node.rect.w / st.aspect_ratio } else if st.height.kind == SIZING_FIXED { has_fixed = true; fixed = st.height.value * st.aspect_ratio }
    }
    var desired = inner + pad
    if has_fixed { desired = fixed }
    // layout.rs clamp: a size that is not a number, as from a division by zero, counts as none.
    var size = desired
    if !float_finite(size) { size = 0.0 }
    if size > lim_max { size = lim_max }
    if size < lim_min { size = lim_min }
    if is_x { node.rect.w = size } else { node.rect.h = size }
    if is_x {
        var mw = size
        if !has_fixed {
            mw = min_inner + pad
            if !float_finite(mw) { mw = 0.0 }
            if mw > lim_max { mw = lim_max }
            if mw < lim_min { mw = lim_min }
        }
        node.min_w = mw
        // Through a local: nax stores a bool chain assigned to a field into the field before
        // the chain has read it (node.shrink), so the field form gives true for count == 0.
        var now_shrinks = !has_fixed && (shrink || (count == 0 && node.shrink) || (wraps && count > 0))
        node.shrink = now_shrinks
    }
}

fn layout_bounded(ptr<node_t> c, int axis, f32 target):f32 {
    var floor = layout_get(c.rect, axis)
    if axis == LAYOUT_AXIS_X && c.shrink { floor = c.min_w }
    var lim = layout_limits(&c.style, axis)
    var v = target
    if v > lim[1] { v = lim[1] }
    if v < floor { v = floor }
    return v
}

fn layout_tree_t.share(*self, int i, int axis, f32 avail_in, f32 weight_in) {
    var avail = avail_in
    var weight = weight_in
    for weight > 0.0 {
        var share = avail / weight
        f32 excess = 0.0
        var child = self.nodes[i].first
        for child != layout_none() {
            var c = &self.nodes[child]
            var g = layout_grower_of(c, axis)
            if g[0] { excess += layout_bounded(c, axis, share * g[1]) - share * g[1] }
            child = c.next
        }
        if excess == 0.0 || !float_finite(excess) { break }
        child = self.nodes[i].first
        for child != layout_none() {
            var c = &self.nodes[child]
            var g = layout_grower_of(c, axis)
            if g[0] {
                var size = layout_bounded(c, axis, share * g[1])
                var violation = size - share * g[1]
                if (excess > 0.0 && violation > 0.0) || (excess < 0.0 && violation < 0.0) {
                    c.frozen = true
                    c.rect = layout_set(c.rect, axis, size)
                    avail -= size
                    weight -= g[1]
                }
            }
            child = c.next
        }
    }
    if weight <= 0.0 { return }
    var share = avail
    if share < 0.0 { share = 0.0 }
    share = share / weight
    var child = self.nodes[i].first
    for child != layout_none() {
        var c = &self.nodes[child]
        var g = layout_grower_of(c, axis)
        if g[0] {
            c.rect = layout_set(c.rect, axis, c.style.clamp_size(axis, share * g[1]))
        }
        child = c.next
    }
}

// Port of Tree::grow for non-wrapping rows/columns. Wrapping line sharing and
// PairLayout list sizing are marked pending; every other branch matches CPUI.
pub fn layout_tree_t.grow(*self, int axis) {
    var n_nodes = self.nodes.len()
    if n_nodes == 0 { return }
    var pending = layout_share_t{}
    var i = 0
    if self.child_transforms.len() > 0 {
        for i < n_nodes {
            self.grow_node(i, axis)
            i += 1
        }
        return
    }
    for i < n_nodes {
        // Most nodes in one asm scan; it stops at a row or column whose children share
        // what is left, and at the nodes grow_node sizes.
        i = layout_grow_span_asm(&self.nodes[0] as anyptr, i, n_nodes, axis, &pending as anyptr)
        if i >= n_nodes { break }
        if pending.share {
            pending.share = false
            // Tree::share in asm: grow_node's rare nodes call layout_tree_t.share.
            layout_share_asm(&self.nodes[0] as anyptr, i, axis, pending.avail, pending.weight)
            // A row that does not clip narrows what overflows it, by layout priority.
            if axis == LAYOUT_AXIS_X && !self.nodes[i].style.clip { self.shrink_overflow(i, pending.room) }
        } else {
            self.grow_node(i, axis)
        }
        i += 1
    }
}

// What layout_grow_span_asm leaves to layout_tree_t.share: the room left and the weight sharing it.
pub type layout_share_t = struct {
    f32 avail
    f32 weight
    bool share
    // The row's inner length less its gaps, which shrink_overflow fits it into after sharing.
    f32 room
}

fn layout_tree_t.grow_node(*self, int i, int axis) {
    var none = 4294967295 as u32
    var is_x = axis == LAYOUT_AXIS_X
    f32 window = self.nodes[0].rect.h
    if is_x { window = self.nodes[0].rect.w }
    var node = &self.nodes[i]
    if node.first == none { return }
    var st = &node.style
    f32 pad = 0.0
    f32 length = 0.0
    if is_x { pad = st.padding.left + st.padding.right; length = node.rect.w } else { pad = st.padding.top + st.padding.bottom; length = node.rect.h }
    var inner = length - pad
    if inner < 0.0 { inner = 0.0 }
    if node.child_transform != 0 {
        inner = inner / self.child_scale_of(i)
        length = inner
    }
    if is_x {
        if node.pairs == PAIR_LIST_STACKED { self.size_pairs(i, inner, true); return }
        if node.pairs == PAIR_LIST_UNSTACKED { self.size_pairs(i, inner, false); return }
        if node.pairs == PAIR_ROW { return }
    }
    var dir = st.direction
    var main_ax = -1
    if dir == DIRECTION_ROW { main_ax = LAYOUT_AXIS_X } else if dir == DIRECTION_COLUMN { main_ax = LAYOUT_AXIS_Y }
    var along = main_ax == axis
    f32 gap = st.gap
    if dir == DIRECTION_ROW && st.has_gap_x { gap = st.gap_x } else if dir == DIRECTION_COLUMN && st.has_gap_y { gap = st.gap_y }
    var wraps = st.wrap && dir == DIRECTION_ROW
    f32 fixed = 0.0
    f32 weight = 0.0
    u32 count = 0
    var child = node.first
    for child != none {
        var c = &self.nodes[child]
        var proceed = true
        if c.has_pin { proceed = false }
        if proceed && c.style.absolute {
            var size = layout_absolute_size(*c, axis, length)
            var cl = c.style.clamp_size(axis, size)
            if is_x { c.rect.w = cl } else { c.rect.h = cl }
            proceed = false
        }
        if proceed && c.has_float {
            f32 size = c.rect.h
            if is_x { size = c.rect.w }
            if c.floating.kind == PLACE_FILL { size = window } else if is_x && c.shrink {
                var cap = window - 8.0
                if size > cap { size = cap }
                if size < c.min_w { size = c.min_w }
            }
            var cl = c.style.clamp_size(axis, size)
            if is_x { c.rect.w = cl } else { c.rect.h = cl }
            proceed = false
        }
        if proceed {
            var cs = &c.style
            var s_kind = cs.height.kind
            f32 s_val = cs.height.value
            f32 m0 = cs.margin.top
            f32 m1 = cs.margin.bottom
            f32 c_len = c.rect.h
            f32 c_min = cs.min_height
            f32 c_max = cs.max_height
            if is_x {
                s_kind = cs.width.kind
                s_val = cs.width.value
                m0 = cs.margin.left
                m1 = cs.margin.right
                c_len = c.rect.w
                c_min = cs.min_width
                c_max = cs.max_width
            }
            c.frozen = false
            var shrinks = is_x && c.shrink
            var room = inner - m0 - m1
            var set_size = false
            f32 new_size = 0.0
            if s_kind == SIZING_PERCENT {
                set_size = true
                new_size = inner * s_val
            } else if s_kind == SIZING_GROW && !along && !wraps {
                set_size = true
                new_size = room
            } else if s_kind == SIZING_FIT && !along && !wraps {
                var al = st.cross
                if dir == DIRECTION_STACK {
                    if is_x {
                        al = st.main
                        if cs.has_justify_self { al = cs.justify_self }
                    } else if cs.has_align_self { al = cs.align_self }
                } else if cs.has_align_self { al = cs.align_self }
                if al == ALIGN_STRETCH {
                    set_size = true
                    new_size = room
                } else if shrinks {
                    set_size = true
                    new_size = c_len
                    if new_size > room { new_size = room }
                    if new_size < c.min_w { new_size = c.min_w }
                }
            } else if s_kind == SIZING_FIT && !along && shrinks {
                set_size = true
                new_size = c_len
                if new_size > room { new_size = room }
                if new_size < c.min_w { new_size = c.min_w }
            }
            if set_size {
                if !float_finite(new_size) { new_size = 0.0 }
                if new_size > c_max { new_size = c_max }
                if new_size < c_min { new_size = c_min }
                if is_x { c.rect.w = new_size } else { c.rect.h = new_size }
                c_len = new_size
            }
            if s_kind == SIZING_GROW && along && s_val > 0.0 {
                weight += s_val
            } else {
                fixed += c_len
            }
            fixed += m0 + m1
            count += 1
        }
        child = c.next
    }
    if wraps {
        if is_x { self.break_lines(i, inner) } else { self.stretch_lines(i, inner) }
        return
    }
    if !along { return }
    f32 gaps = 0.0
    if count > 1 { gaps = gap * ((count - 1) as f32) }
    if weight > 0.0 { self.share(i, axis, inner - fixed - gaps, weight) }
    // Horizontal scrollers let content overflow.
    if is_x && !self.nodes[i].style.clip { self.shrink_overflow(i, inner - gaps) }
}

fn layout_rem_euclid(i32 x, i32 m):i32 {
    var r = x % m
    if r < 0 { r += m }
    return r
}

pub fn layout_tree_t.put(*self, u32 child, f32 x, f32 y, i32 shift_x, i32 shift_y, f32 scale) {
    for self.drawn.len() <= child as int {
        self.drawn.push(layout_drawn_t{})
    }
    self.drawn[child].x = x
    self.drawn[child].y = y
    self.drawn[child].shift_x = shift_x
    self.drawn[child].shift_y = shift_y
    self.nodes[child].rect.x = x + (shift_x as f32) / scale
    self.nodes[child].rect.y = y + (shift_y as f32) / scale
}

pub fn layout_tree_t.unscrolled(*self, int i):(render.rect_t, i32, i32) {
    var d = &self.drawn[i]
    var n = &self.nodes[i]
    return (render.rect_new(d.x, d.y, n.rect.w, n.rect.h), d.shift_x, d.shift_y)
}

pub fn layout_tree_t.scrolled(*self, int i, i32 shift_x, i32 shift_y):(i32, i32, i32, i32) {
    var sx = self.nodes[i].scroll_x
    var sy = self.nodes[i].scroll_y
    var bx = sx - layout_rem_euclid(sx, 65536)
    var by = sy - layout_rem_euclid(sy, 65536)
    return (bx, by, shift_x - (sx - bx), shift_y - (sy - by))
}

pub fn layout_tree_t.line_from(*self, u32 start):(u32, f32, f32, u32) {
    var parent = self.nodes[start].parent
    var gap = self.nodes[parent].style.gaps_x()
    f32 width = 0.0
    f32 height = 0.0
    u32 line = self.nodes[start].line
    u32 count = 0
    var child = start
    var first = true
    for child != layout_none() {
        var c = &self.nodes[child]
        if !c.detached() {
            if first { line = c.line; first = false } else if c.line != line { break } else { width += gap }
            width += c.outer_size(LAYOUT_AXIS_X)
            var h = c.outer_size(LAYOUT_AXIS_Y)
            if h > height { height = h }
            count += 1
        }
        child = c.next
    }
    return (child, width, height, count)
}

pub fn layout_tree_t.place_lines(*self, int i, f32 scale) {
    var style = self.nodes[i].style
    var un = self.unscrolled(i)
    var rect = un[0]
    var shift_x = un[1]
    var shift_y = un[2]
    var sc = self.scrolled(i, shift_x, shift_y)
    var bx = (sc[0] as f32) / scale
    var by = (sc[1] as f32) / scale
    var scrolledx = sc[2]
    var scrolled_y = sc[3]
    var x0 = rect.x + style.padding.left - bx
    var inner = rect.w - style.padding.left - style.padding.right
    if inner < 0.0 { inner = 0.0 }
    var window = self.nodes[0].rect
    var gap_x = style.gaps_x()
    var gap_y = style.gaps_y()
    var top = rect.y + style.padding.top - by
    var y = top
    f32 widest = 0.0
    var content_h = rect.h - style.padding.top - style.padding.bottom
    var unit = self.row_unit(i, content_h)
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
            var at_x = x
            var at_y = y
            var moved_x = scrolledx
            var moved_y = scrolled_y
            if c.has_float {
                var p = layout_float_origin(c.floating, c.rect, c.style.offset_x, c.style.offset_y, window)
                at_x = p.x; at_y = p.y; moved_x = 0; moved_y = 0
            } else if c.has_pin {
                var p2 = c.pin.origin(rect, c.rect)
                at_x = p2.x; at_y = p2.y; moved_x = shift_x; moved_y = shift_y
            } else if c.style.absolute {
                var p3 = layout_absolute_origin(*c, rect)
                at_x = p3.x - bx; at_y = p3.y - by
            } else {
                var align = style.cross
                if c.style.has_align_self { align = c.style.align_self }
                var down = layout_offset(align as int, (height - c.outer_size(LAYOUT_AXIS_Y)), 1) + c.style.margin.top
                var dx = c.style.offset_x
                var dy = c.style.offset_y
                at_x = x + c.style.margin.left + dx
                at_y = y + down + dy
                x += c.outer_size(LAYOUT_AXIS_X) + gap_x + extra
            }
            self.put(child, at_x, at_y, moved_x, moved_y, scale)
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

pub fn layout_tree_t.place(*self, f32 scale) {
    if self.child_transforms.len() > 0 {
        self.place_transformed(scale)
        return
    }
    var n_nodes = self.nodes.len()
    var drawn_ptr = frame_vec_overwrite(&self.drawn, n_nodes)
    if n_nodes > 0 {
        libc.memset(drawn_ptr, 0, (n_nodes * @sizeof(layout_drawn_t)) as u64)
        self.drawn[0].x = self.nodes[0].rect.x
        self.drawn[0].y = self.nodes[0].rect.y
    }
    var inv_scale = 1.0 as f32 / scale
    var window0 = render.rect_t{}
    if n_nodes > 0 { window0 = self.nodes[0].rect }
    var i = 0
    for i < n_nodes {
        // Most nodes in one asm scan; it stops at the ones place_node places.
        i = layout_place_span_asm(&self.nodes[0] as anyptr, &self.drawn[0] as anyptr, i, n_nodes, inv_scale)
        if i >= n_nodes { break }
        self.place_node(i, scale, inv_scale, window0)
        i += 1
    }
    self.steady_places(scale)
}

fn layout_tree_t.place_node(*self, int i, f32 scale, f32 inv_scale, render.rect_t window0) {
    var none = 4294967295 as u32
    var node = &self.nodes[i]
    if node.first == none { return }
    var style = &node.style
    var dir = style.direction
    if style.wrap && dir == DIRECTION_ROW { self.place_lines(i, scale); return }
    var d0 = &self.drawn[i]
    var rect = render.rect_t{x: d0.x, y: d0.y, w: node.rect.w, h: node.rect.h}
    var shift_x = d0.shift_x
    var shift_y = d0.shift_y
    var inner_x = rect.x + style.padding.left
    var inner_y = rect.y + style.padding.top
    var inner_w = rect.w - style.padding.left - style.padding.right
    if inner_w < 0.0 { inner_w = 0.0 }
    var inner_h = rect.h - style.padding.top - style.padding.bottom
    if inner_h < 0.0 { inner_h = 0.0 }
    var main = -1
    if dir == DIRECTION_ROW { main = LAYOUT_AXIS_X } else if dir == DIRECTION_COLUMN { main = LAYOUT_AXIS_Y }
    if main < 0 {
        var child = node.first
        for child != none {
            var c = &self.nodes[child]
            var next = c.next
            f32 at_x = 0.0
            f32 at_y = 0.0
            var moved_x = shift_x
            var moved_y = shift_y
            if c.has_float {
                var fp = layout_float_origin(c.floating, c.rect, c.style.offset_x, c.style.offset_y, window0)
                at_x = fp.x; at_y = fp.y; moved_x = 0; moved_y = 0
            } else if c.has_pin {
                var pp = c.pin.origin(rect, c.rect)
                at_x = pp.x; at_y = pp.y
            } else if c.style.absolute {
                var ap = layout_absolute_origin(*c, rect)
                at_x = ap.x; at_y = ap.y
            } else {
                var across = style.main
                if c.style.has_justify_self { across = c.style.justify_self }
                var down = style.cross
                if c.style.has_align_self { down = c.style.align_self }
                var free_x = inner_w - (c.rect.w + c.style.margin.left + c.style.margin.right)
                if free_x < 0.0 { free_x = 0.0 }
                var free_y = inner_h - (c.rect.h + c.style.margin.top + c.style.margin.bottom)
                if free_y < 0.0 { free_y = 0.0 }
                f32 off_x = 0.0
                if across == ALIGN_CENTER { off_x = free_x * 0.5 as f32 } else if across == ALIGN_END { off_x = free_x }
                f32 off_y = 0.0
                if down == ALIGN_CENTER { off_y = free_y * 0.5 as f32 } else if down == ALIGN_END { off_y = free_y }
                at_x = inner_x + c.style.margin.left + off_x + c.style.offset_x
                at_y = inner_y + c.style.margin.top + off_y + c.style.offset_y
            }
            var cd = &self.drawn[child]
            cd.x = at_x; cd.y = at_y; cd.shift_x = moved_x; cd.shift_y = moved_y
            c.rect.x = at_x + (moved_x as f32) * inv_scale
            c.rect.y = at_y + (moved_y as f32) * inv_scale
            child = next
        }
        return
    }
    var is_row = main == LAYOUT_AXIS_X
    var main_start = inner_y
    var main_len = inner_h
    var cross_start0 = inner_x
    var cross_len = inner_w
    if is_row { main_start = inner_x; main_len = inner_w; cross_start0 = inner_y; cross_len = inner_h }
    f32 main_gap = style.gap
    if is_row && style.has_gap_x { main_gap = style.gap_x } else if !is_row && style.has_gap_y { main_gap = style.gap_y }
    f32 used = 0.0
    f32 widest = 0.0
    f32 lowest = 0.0
    u32 count = 0
    var child = node.first
    for child != none {
        var c = &self.nodes[child]
        if !(c.has_float || c.has_pin || c.style.absolute) {
            var ox = c.rect.w + c.style.margin.left + c.style.margin.right
            var oy = c.rect.h + c.style.margin.top + c.style.margin.bottom
            if is_row {
                used += ox
                if oy > widest { widest = oy }
                var al = style.cross
                if c.style.has_align_self { al = c.style.align_self }
                if al == ALIGN_BASELINE {
                    var bl = self.baseline_of(child) + c.style.margin.top
                    if bl > lowest { lowest = bl }
                }
            } else {
                used += oy
                if ox > widest { widest = ox }
            }
            count += 1
        }
        child = c.next
    }
    if count > 1 { used += main_gap * ((count - 1) as f32) }
    var free = main_len - used
    if free < 0.0 { free = 0.0 }
    f32 extra = 0.0
    if style.main == ALIGN_BETWEEN && count > 1 { extra = free / (((count as int) - 1) as f32) } else if style.main == ALIGN_AROUND && count > 0 { extra = free / (count as f32) } else if style.main == ALIGN_EVENLY && count > 0 { extra = free / (((count as int) + 1) as f32) }
    f32 main_off = 0.0
    if style.main == ALIGN_CENTER { main_off = free * 0.5 as f32 } else if style.main == ALIGN_END { main_off = free } else if style.main == ALIGN_AROUND && count > 0 { main_off = free / ((2 * (count as int)) as f32) } else if style.main == ALIGN_EVENLY && count > 0 { main_off = free / (((count as int) + 1) as f32) }
    i32 bx = 0
    i32 by = 0
    var scrolled_x = shift_x
    var scrolled_y = shift_y
    if node.scroll_x != 0 || node.scroll_y != 0 {
        var sx = node.scroll_x
        var sy = node.scroll_y
        bx = sx - layout_rem_euclid(sx, 65536)
        by = sy - layout_rem_euclid(sy, 65536)
        scrolled_x = shift_x - (sx - bx)
        scrolled_y = shift_y - (sy - by)
    }
    var main_blocks = by
    var cross_blocks = bx
    if is_row { main_blocks = bx; cross_blocks = by }
    var cursor = main_start + main_off - (main_blocks as f32) * inv_scale
    var cross_start = cross_start0 - (cross_blocks as f32) * inv_scale
    if count > 0 {
        if is_row { node.extent_w = used; node.extent_h = widest } else { node.extent_w = widest; node.extent_h = used }
    }
    f32 sx_f = (scrolled_x as f32) * inv_scale
    f32 sy_f = (scrolled_y as f32) * inv_scale
    var step_extra = main_gap + extra
    var ch = node.first
    for ch != none {
        var c3 = &self.nodes[ch]
        var next3 = c3.next
        if c3.has_float {
            var f3 = layout_float_origin(c3.floating, c3.rect, c3.style.offset_x, c3.style.offset_y, window0)
            var cd1 = &self.drawn[ch]
            cd1.x = f3.x; cd1.y = f3.y; cd1.shift_x = 0; cd1.shift_y = 0
            c3.rect.x = f3.x; c3.rect.y = f3.y
            ch = next3
            continue
        }
        if c3.has_pin {
            var p3 = c3.pin.origin(rect, c3.rect)
            var cd2 = &self.drawn[ch]
            cd2.x = p3.x; cd2.y = p3.y; cd2.shift_x = shift_x; cd2.shift_y = shift_y
            c3.rect.x = p3.x + (shift_x as f32) * inv_scale
            c3.rect.y = p3.y + (shift_y as f32) * inv_scale
            ch = next3
            continue
        }
        if c3.style.absolute {
            var a3 = layout_absolute_origin(*c3, rect)
            var ax = a3.x - (bx as f32) * inv_scale
            var ay = a3.y - (by as f32) * inv_scale
            var cd3 = &self.drawn[ch]
            cd3.x = ax; cd3.y = ay; cd3.shift_x = scrolled_x; cd3.shift_y = scrolled_y
            c3.rect.x = ax + sx_f; c3.rect.y = ay + sy_f
            ch = next3
            continue
        }
        var cs3 = &c3.style
        f32 m0 = cs3.margin.top
        f32 m1 = cs3.margin.bottom
        f32 cm0 = cs3.margin.left
        f32 cm1 = cs3.margin.right
        f32 size = c3.rect.h
        f32 csize = c3.rect.w
        if is_row {
            m0 = cs3.margin.left; m1 = cs3.margin.right
            cm0 = cs3.margin.top; cm1 = cs3.margin.bottom
            size = c3.rect.w; csize = c3.rect.h
        }
        var align3 = style.cross
        if cs3.has_align_self { align3 = cs3.align_self }
        f32 at_cross = 0.0
        if align3 == ALIGN_BASELINE && is_row {
            at_cross = cross_start + lowest - self.baseline_of(ch)
        } else {
            var cf = cross_len - (csize + cm0 + cm1)
            if cf < 0.0 { cf = 0.0 }
            f32 coff = 0.0
            if align3 == ALIGN_CENTER { coff = cf * 0.5 as f32 } else if align3 == ALIGN_END { coff = cf }
            at_cross = cross_start + cm0 + coff
        }
        f32 atx = at_cross + cs3.offset_x
        f32 aty = cursor + m0 + cs3.offset_y
        if is_row { atx = cursor + m0 + cs3.offset_x; aty = at_cross + cs3.offset_y }
        var cd4 = &self.drawn[ch]
        cd4.x = atx; cd4.y = aty; cd4.shift_x = scrolled_x; cd4.shift_y = scrolled_y
        c3.rect.x = atx + sx_f
        c3.rect.y = aty + sy_f
        cursor += m0 + size + m1 + step_extra
        ch = next3
    }
}

// At scales such as 1.5 the logical size of a pixel is rounded, and an edge on half a pixel would fall to the one or the
// other side of it from one scroll offset to the next: scrolled pixels would not be those that are drawn there anew. So
// what is scrolled is placed by its pixels, a trace below the half.
fn layout_tree_t.steady_places(*self, f32 scale):void {
    if scale == 1.0 as f32 || scale == 2.0 as f32 || scale == 4.0 as f32 { return }
    var n = self.nodes.len()
    var fine = scale as f64
    var trace = 1.0 / 512.0
    var i = 0
    for i < n {
        var node = &self.nodes[i]
        var drawn = &self.drawn[i]
        if drawn.shift_x != 0 { node.rect.x = (((drawn.x as f64) * fine + (drawn.shift_x as f64) + trace) / fine) as f32 }
        if drawn.shift_y != 0 { node.rect.y = (((drawn.y as f64) * fine + (drawn.shift_y as f64) + trace) / fine) as f32 }
        i += 1
    }
}

pub fn layout_tree_t.shrink_overflow(*self, int i, f32 avail) {
    f32 used = 0.0
    var child = self.nodes[i].first
    for child != layout_none() {
        var c = &self.nodes[child]
        if !c.detached() { used += c.outer_size(LAYOUT_AXIS_X) }
        child = c.next
    }
    var over = used - avail
    f32 done = -3.4028235e38
    for over > 0.0 {
        f32 level = 3.4028235e38
        f32 slack = 0.0
        var ch = self.nodes[i].first
        for ch != layout_none() {
            var c = &self.nodes[ch]
            var priority = c.style.layout_priority
            var shrinkable = c.shrink && c.style.width.kind == SIZING_FIT && !c.detached()
            if shrinkable && priority > done {
                var room = c.rect.w - c.min_w
                if room < 0.0 { room = 0.0 }
                if priority < level { level = priority; slack = room } else if priority == level { slack += room }
            }
            ch = c.next
        }
        if level >= (3.4e38 as f32) { return }
        done = level
        if slack > 0.0 {
            var k = over / slack
            if k > 1.0 { k = 1.0 }
            var c2 = self.nodes[i].first
            for c2 != layout_none() {
                var c3 = self.nodes[c2]
                var shrinkable2 = c3.shrink && c3.style.width.kind == SIZING_FIT && !c3.detached()
                if shrinkable2 && c3.style.layout_priority == level {
                    var room2 = c3.rect.w - c3.min_w
                    if room2 < 0.0 { room2 = 0.0 }
                    c3.rect.w -= room2 * k
                    self.nodes[c2] = c3
                }
                c2 = c3.next
            }
            over -= slack * k
        }
    }
}

fn layout_tree_t.share_line(*self, u32 start, u32 end, f32 free, f32 weight) {
    if weight <= 0.0 || free <= 0.0 { return }
    var child = start
    for child != end && child != layout_none() {
        var c = &self.nodes[child]
        if c.style.width.kind == SIZING_GROW && !c.detached() {
            c.rect.w = layout_clamp_size(c.style, LAYOUT_AXIS_X, c.rect.w + free * c.style.width.value / weight)
        }
        child = c.next
    }
}

pub fn layout_tree_t.break_lines(*self, int i, f32 inner) {
    var style = self.nodes[i].style
    var gap = style.gaps_x()
    if style.column_min > 0.0 || style.columns > 0 {
        u32 columns = style.columns
        if columns == 0 {
            columns = libc.floorf((inner + gap) / (style.column_min + gap)) as u32
            if columns < 1 { columns = 1 }
        }
        var avail = inner - gap * ((columns - 1) as f32)
        if avail < 0.0 { avail = 0.0 }
        var cw_start = self.nodes[i].col_weights_start
        var cw_len = self.nodes[i].col_weights_len
        var unit = avail / self.weight_sum(cw_start, cw_len, 0, columns)
        // Wrap when the remaining columns are too few.
        var child = self.nodes[i].first
        u32 column = 0
        u32 line = 0
        for child != layout_none() {
            var c = &self.nodes[child]
            if !c.detached() {
                var span = c.style.col_span
                if span < 1 { span = 1 }
                if span > columns { span = columns }
                if column + span > columns { column = 0; line += 1 }
                var spanned = unit * self.weight_sum(cw_start, cw_len, column, column + span) + gap * ((span - 1) as f32)
                var m = layout_margins(c.style.margin, LAYOUT_AXIS_X)
                c.rect.w = layout_clamp_size(c.style, LAYOUT_AXIS_X, spanned - m[0] - m[1])
                c.line = line
                column += span
            }
            child = c.next
        }
        return
    }
    u32 start = layout_none()
    f32 used = 0.0
    f32 weight = 0.0
    u32 line = 0
    var child = self.nodes[i].first
    for child != layout_none() {
        var c = &self.nodes[child]
        var next = c.next
        if c.breaks {
            self.share_line(start, child, inner - used, weight)
            start = layout_none()
            used = 0.0
            weight = 0.0
            line += 1
            child = next
            continue
        }
        if c.detached() { child = next; continue }
        var m = layout_margins(c.style.margin, LAYOUT_AXIS_X)
        if c.shrink {
            var cap = inner - m[0] - m[1]
            if c.rect.w > cap { c.rect.w = cap }
            if c.rect.w < c.min_w { c.rect.w = c.min_w }
        }
        var w = c.rect.w + m[0] + m[1]
        if start != layout_none() && used + gap + w > inner + 0.5 {
            self.share_line(start, child, inner - used, weight)
            start = layout_none()
            used = 0.0
            weight = 0.0
            line += 1
        }
        c.line = line
        if c.style.width.kind == SIZING_GROW { weight += c.style.width.value }
        if start == layout_none() { used = w; start = child } else { used += gap + w }
        child = next
    }
    if start != layout_none() { self.share_line(start, layout_none(), inner - used, weight) }
}

// Tree::row_unit: whether grid `i` shares `inner` height out to its rows by its row weights,
// and the height of one weight, or false when rows stay content-sized.
fn layout_tree_t.row_unit(*self, int i, f32 inner):(bool, f32) {
    var node = &self.nodes[i]
    var w_len = node.row_weights_len
    if w_len == 0 || (node.style.column_min <= 0.0 && node.style.columns == 0) { return (false, 0.0 as f32) }
    var gap_y = node.style.gaps_y()
    u32 line_count = 0
    f32 natural = 0.0
    var start = node.first
    for start != layout_none() {
        var lf = self.line_from(start)
        if lf[3] > 0 {
            if line_count > 0 { natural += gap_y }
            natural += lf[2]
            line_count += 1
        }
        start = lf[0]
    }
    var node2 = &self.nodes[i]
    if line_count == 0 || (node2.style.height.kind == SIZING_FIT && inner <= natural + 0.5) { return (false, 0.0 as f32) }
    var avail = inner - gap_y * ((line_count - 1) as f32)
    if avail < 0.0 { avail = 0.0 }
    return (true, avail / self.weight_sum(node2.row_weights_start, w_len, 0, line_count))
}

// Tree::row_height: a row's height, at least its share by its weight.
fn layout_tree_t.row_height(*self, int i, bool has_unit, f32 per_unit, u32 row, f32 natural):f32 {
    if !has_unit { return natural }
    var node = &self.nodes[i]
    var weighted = per_unit * self.grid_weight(node.row_weights_start, node.row_weights_len, row)
    if weighted > natural { return weighted }
    return natural
}

pub fn layout_tree_t.stretch_lines(*self, int i, f32 inner) {
    var cross = self.nodes[i].style.cross
    var unit = self.row_unit(i, inner)
    var default_cross = cross
    if unit[0] && cross == ALIGN_START { default_cross = ALIGN_STRETCH }
    u32 row = 0
    var start = self.nodes[i].first
    for start != layout_none() {
        var lf = self.line_from(start)
        var end = lf[0]
        var height = lf[2]
        if lf[3] > 0 {
            height = self.row_height(i, unit[0], unit[1], row, height)
            row += 1
        }
        var child = start
        for child != end {
            var c = &self.nodes[child]
            var stretched = false
            if c.style.height.kind == SIZING_GROW { stretched = true } else if c.style.height.kind == SIZING_FIT {
                var al = default_cross
                if c.style.has_align_self { al = c.style.align_self }
                if al == ALIGN_STRETCH { stretched = true }
            }
            if stretched && !c.detached() {
                var m = layout_margins(c.style.margin, LAYOUT_AXIS_Y)
                c.rect.h = layout_clamp_size(c.style, LAYOUT_AXIS_Y, height - m[0] - m[1])
            }
            child = c.next
        }
        start = end
    }
}

pub type pair_widths_t = struct {
    f32 label
    f32 value
    f32 label_min
    f32 value_min
    f32 gap
}

pub fn layout_tree_t.pair_widths(*self, int list):pair_widths_t {
    var w = pair_widths_t{}
    var row = self.nodes[list].first
    for row != layout_none() {
        var r = self.nodes[row]
        if !r.detached() {
            var label = r.first
            if label != layout_none() {
                var l = self.nodes[label]
                var value = self.nodes[l.next]
                if l.rect.w > w.label { w.label = l.rect.w }
                if value.rect.w > w.value { w.value = value.rect.w }
                if l.min_w > w.label_min { w.label_min = l.min_w }
                if value.min_w > w.value_min { w.value_min = value.min_w }
                var g = r.style.gaps_x()
                if g > w.gap { w.gap = g }
            }
        }
        row = self.nodes[row].next
    }
    return w
}

pub fn layout_tree_t.size_pairs(*self, int list, f32 inner, bool stacked) {
    var has_columns = false
    f32 col_label = 0.0
    f32 col_value = 0.0
    if !stacked {
        var widths = self.pair_widths(list)
        var available = inner - widths.gap
        var label = widths.label
        var cap = available * 0.5
        if label > cap { label = cap }
        cap = available - widths.value_min
        if label > cap { label = cap }
        if label >= widths.label_min {
            has_columns = true
            col_label = label
            col_value = available - label
        }
    }
    var direction = DIRECTION_COLUMN
    var align = ALIGN_START
    if has_columns { direction = DIRECTION_ROW; align = ALIGN_BASELINE }
    var row = self.nodes[list].first
    for row != layout_none() {
        var item = self.nodes[row]
        item.rect.w = inner
        item.style.direction = direction as u8
        item.style.cross = align as u8
        self.nodes[row] = item
        var label2 = item.first
        if label2 != layout_none() {
            var l = self.nodes[label2]
            var value = self.nodes[l.next]
            var label_w = inner
            var value_w = inner
            if has_columns { label_w = col_label; value_w = col_value } else if l.rect.w < inner { label_w = l.rect.w }
            l.rect.w = label_w
            value.rect.w = value_w
            self.nodes[label2] = l
            self.nodes[l.next] = value
        }
        row = self.nodes[row].next
    }
}

pub fn layout_tree_t.layout_widths(*self) {
    for self.open_len > 0 {
        self.close()
    }
    self.fit(LAYOUT_AXIS_X)
    self.grow(LAYOUT_AXIS_X)
}
pub fn layout_tree_t.layout_heights(*self, f32 scale) {
    self.fit(LAYOUT_AXIS_Y)
    self.grow(LAYOUT_AXIS_Y)
    self.place(scale)
}
pub fn layout_tree_t.layout(*self) {
    self.layout_widths()
    self.layout_heights(1.0)
}
