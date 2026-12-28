mod core

import cpui.render as render

// Port of crates/cpui/src/ui/container.rs Container::scale / Container::translate, what
// Container::place does with them, and Ui::subtree_scale / Ui::effective_scale (ui.rs).

// Container::scale: scales the container's children and their subtrees by `factor`, pivoting
// around its content top-left corner. Its own box (size, padding, background, border, radius,
// shadow and clip) stays in its parent's space; a content-sized container fits the scaled bounds
// of its children, a fixed or filling one gives them `1 / factor` as much local room. `factor` is
// clamped to 0.05..=16 (and so are composed nested scales); non-positive or non-finite values
// fall back to 1. A scroll area or an overlay ignores it.
pub fn ui_core_container_t.scale(self, f32 factor):ui_core_container_t {
    var c = self
    if !c.has_child_transform {
        c.has_child_transform = true
        c.child_translate_x = 0.0
        c.child_translate_y = 0.0
    }
    c.child_scale = layout_sanitize_scale(factor)
    return c
}

// Container::translate: shifts the children and their subtrees by (x, y) logical pixels, in the
// container's own space after `scale`: a child point (lx, ly) maps to
// (content_x + x + lx * scale, content_y + y + ly * scale). Non-finite values count as 0.
pub fn ui_core_container_t.translate(self, f32 x, f32 y):ui_core_container_t {
    var c = self
    if !c.has_child_transform {
        c.has_child_transform = true
        c.child_scale = 1.0
    }
    c.child_translate_x = layout_sanitize_translate(x)
    c.child_translate_y = layout_sanitize_translate(y)
    return c
}

// Container::place, Mode::Plain, after opening `node`: the composed scale stays within
// MIN_SCALE..=MAX_SCALE, the node gets the local part of it, and the subtree runs at it until
// the container's scope closes (pop_scope restores the outer scale).
fn ui_core_t.container_transform(*self, u32 node, ptr<ui_core_container_t> c):void {
    var outer_scale = self.subtree_factor
    var total_scale = layout_clamp_scale(outer_scale * c.child_scale)
    var local_scale = total_scale / outer_scale
    var transform = layout_transform_t{scale: local_scale, x: c.child_translate_x, y: c.child_translate_y}
    if transform.is_identity() { return }
    var before = self.tree.child_transforms.len()
    self.tree.set_child_transform(node, transform)
    if self.tree.child_transforms.len() == before { return }
    self.subtree_totals.push(total_scale)
    self.subtree_factor = total_scale
}

// Ui::subtree_scale: the combined container scale active for the current subtree: window logical
// pixels per local logical pixel, without the display scale, 1 inside overlays and popups.
// Subtract a Response rect origin from the pointer and divide by it for local coordinates.
pub fn ui_core_t.subtree_scale(*self):f32 {
    return self.subtree_factor
}

// Ui::effective_scale: physical pixels per local logical pixel at this point in the tree.
pub fn ui_core_t.effective_scale(*self):f32 {
    var scale = self.layout_scale
    if scale <= 0.0 { scale = 1.0 }
    return scale * self.subtree_factor
}

// The Ui::subtree_scale node `node` was built at: that of the nearest transformed container
// around it, 1 when a floating layer or the root comes first.
pub fn ui_core_t.subtree_scale_at(*self, u32 node):f32 {
    if self.tree.child_transforms.len() == 0 { return 1.0 }
    var cur = node
    for true {
        var nd = self.built_node(cur)
        if nd.has_float { return 1.0 }
        var parent = nd.parent
        if parent == layout_none() { return 1.0 }
        var slot = self.built_node(parent).child_transform as int
        if slot != 0 { return self.subtree_totals[slot - 1] }
        cur = parent
    }
    return 1.0
}

// Context::after_layout's clip of clipping node `i` under a transform: its window rect clips
// the parent's, in logical and in physical pixels; one that clips only across keeps the
// parent's top and bottom.
fn ui_core_t.transformed_clip(*self, int i, render.rect_t parent, render.irect_t parent_px):(render.rect_t, render.irect_t) {
    var node = &self.tree.nodes[i]
    var win = self.tree.transforms[i].rect(node.rect)
    var bounds = ui_clip_pixels(win, self.layout_scale)
    var px = parent_px
    if bounds.x0 > px.x0 { px.x0 = bounds.x0 }
    if bounds.x1 < px.x1 { px.x1 = bounds.x1 }
    if node.style.clip {
        if bounds.y0 > px.y0 { px.y0 = bounds.y0 }
        if bounds.y1 < px.y1 { px.y1 = bounds.y1 }
        return (parent.intersect(win), px)
    }
    return (parent.intersect(render.rect_new(win.x, parent.y, win.w, parent.h)), px)
}

// Context::after_layout for a widget `id` at `node` in a tree with transforms: its window rect,
// and its local rect and transform when it is inside a transformed subtree.
fn ui_core_t.publish_local(*self, u64 id, u32 node, render.rect_t local):render.rect_t {
    var t = self.tree.transforms[node]
    if t.is_identity() { return local }
    self.ctx.set_local_rect(id, local, t)
    return t.rect(local)
}
