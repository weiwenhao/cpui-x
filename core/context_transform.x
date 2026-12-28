mod core

import cpui.render as render

// Port of the Context side of subtree transforms (crates/cpui/src/context.rs): the previous
// layout's local rects and transforms of widgets inside transformed subtrees (local_rects), the
// local coordinates widgets read through them (local_rect_of, local_rects_of, widget_transform,
// local_pointer_for), and the laid-out transforms focus reveal maps rects with.

// Context::local_rects: an entry of IdMap<Id, (Rect, Transform)>.
pub type context_local_rect_t = struct {
    u64 id
    render.rect_t rect
    layout_transform_t t
}

// local_rects.insert(id, (rect, t)).
pub fn context_core_t.set_local_rect(*self, u64 id, render.rect_t rect, layout_transform_t t):void {
    var at = self.local_index.find(id)
    if at >= 0 {
        self.local_rects[at].rect = rect
        self.local_rects[at].t = t
        return
    }
    self.local_index.insert(id, self.local_rects.len())
    self.local_rects.push(context_local_rect_t{id: id, rect: rect, t: t})
}

// local_rects.entry(id).or_insert((rect, t)).
pub fn context_core_t.keep_local_rect(*self, u64 id, render.rect_t rect, layout_transform_t t):void {
    if self.local_index.find(id) >= 0 { return }
    self.local_index.insert(id, self.local_rects.len())
    self.local_rects.push(context_local_rect_t{id: id, rect: rect, t: t})
}

// Context::local_rect_of: the previous pass's full rect of `id` in its own local coordinates.
pub fn context_core_t.local_rect_of(*self, u64 id):(bool, render.rect_t) {
    if self.local_rects.len() > 0 {
        var at = self.local_index.find(id)
        if at >= 0 { return (true, self.local_rects[at].rect) }
    }
    return self.full_rect_of(id)
}

// Context::local_rects_of: the previous pass's visible and full rects of `id` in its own local
// coordinates.
pub fn context_core_t.local_rects_of(*self, u64 id):(bool, render.rect_t, render.rect_t) {
    var r = self.rect_at(id)
    if r < 0 { return (false, render.rect_t{}, render.rect_t{}) }
    if self.local_rects.len() > 0 {
        var at = self.local_index.find(id)
        if at >= 0 {
            var l = self.local_rects[at]
            return (true, l.t.inverse_rect(self.rects[r].visible), l.rect)
        }
    }
    return (true, self.rects[r].visible, self.rects[r].full)
}

// Context::widget_transform: the previous pass's local-to-window transform of `id`, or identity.
pub fn context_core_t.widget_transform(*self, u64 id):layout_transform_t {
    if self.local_rects.len() > 0 {
        var at = self.local_index.find(id)
        if at >= 0 { return self.local_rects[at].t }
    }
    return layout_transform_identity()
}

// Context::local_pointer_for: the pointer mapped into `id`'s local coordinates from the previous
// pass.
pub fn context_core_t.local_pointer_for(*self, u64 id):(bool, f32, f32) {
    if !self.input.has_pointer { return (false, 0.0, 0.0) }
    var p = self.widget_transform(id).inverse_point(self.input.pointer_x, self.input.pointer_y)
    return (true, p[0], p[1])
}

// Tree::transform_of over the nodes the context last laid out.
pub fn context_core_t.node_transform(*self, u32 node):layout_transform_t {
    if (node as int) < self.layout_transforms.len() { return self.layout_transforms[node as int] }
    return layout_transform_identity()
}

// Tree::window_rect over the nodes the context last laid out.
pub fn context_core_t.node_window_rect(*self, u32 node):render.rect_t {
    return self.node_transform(node).rect(self.layout_nodes[node as int].rect)
}

// Tree::child_to_parent over the nodes the context last laid out.
pub fn context_core_t.node_child_to_parent(*self, u32 parent, render.rect_t rect):render.rect_t {
    if (parent as int) >= self.layout_child_transforms.len() { return rect }
    var t = self.layout_child_transforms[parent as int]
    if t.scale == 0.0 { return rect }
    var p = self.layout_nodes[parent as int]
    return render.rect_new(p.rect.x + p.padding.left + t.x + rect.x * t.scale, p.rect.y + p.padding.top + t.y + rect.y * t.scale, rect.w * t.scale, rect.h * t.scale)
}

// Copies the tree's transforms for focus reveal, as app_runner copies its nodes (layout_nodes).
pub fn context_core_t.sync_layout_transforms(*self, ptr<layout_tree_t> tree):void {
    frame_vec_clear(&self.layout_transforms)
    frame_vec_clear(&self.layout_child_transforms)
    var n = tree.transforms.len()
    if n == 0 { return }
    var i = 0
    for i < n {
        self.layout_transforms.push(tree.transforms[i])
        var ct = tree.child_transform_of(i)
        if ct[0] {
            self.layout_child_transforms.push(ct[1])
        } else {
            self.layout_child_transforms.push(layout_transform_t{})
        }
        i += 1
    }
}

// ScrollState::transform: the area's local-to-window transform; a state from a literal has none.
pub fn scroll_state_t.local_transform(self):layout_transform_t {
    if self.transform.scale == 0.0 { return layout_transform_identity() }
    return self.transform
}

// Context::focus_rects' full rect: `full` (the window rect of `id`) in the local coordinates of
// its node.
pub fn context_core_t.focus_local_full(*self, u64 id, u32 node, render.rect_t full):render.rect_t {
    if self.layout_transforms.len() == 0 { return full }
    var t = self.node_transform(node)
    if t.is_identity() { return full }
    var at = self.local_index.find(id)
    if at >= 0 { return self.local_rects[at].rect }
    return t.inverse_rect(full)
}

// local_rect_of(id).unwrap_or(fallback), for a `fallback` that is the response's last_rect (the
// previous pass's full rect of `id`, or none).
pub fn context_core_t.local_rect_or(*self, u64 id, render.rect_t fallback):render.rect_t {
    if self.local_rects.len() == 0 { return fallback }
    var at = self.local_index.find(id)
    if at >= 0 { return self.local_rects[at].rect }
    return fallback
}
