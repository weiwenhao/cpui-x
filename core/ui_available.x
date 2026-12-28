mod core

import allocator as ac

// Port of ui.rs Ui::available_width, Ui::line_break and Ui::vertical_separator, with the check of
// context.rs Context::after_layout that builds again when a container's available width differs
// from the one used.
//
// Context::measured (the containers whose width was asked this pass) and Context::widths (each
// one's inner width and the pass it was seen in) are ui.available; measured holds the entries of
// pass `measured_pass` only, which stands for Context::build clearing it.

pub type ui_available_measured_t = struct {
    u64 id
    u32 node
}

pub type ui_available_width_t = struct {
    u64 id
    f32 width
    u64 seen
}

pub type ui_available_t = struct {
    bool ready
    vec<ui_available_measured_t> measured
    u64 measured_pass
    vec<ui_available_width_t> widths
}

fn ui_core_t.available_ready(*self):void {
    if self.available.ready { return }
    self.available.ready = true
    self.available.measured = vec<ui_available_measured_t>.alloc(&ac.heap, ui_available_measured_t{}, 0)
    self.available.widths = vec<ui_available_width_t>.alloc(&ac.heap, ui_available_width_t{}, 0)
}

// The index of `id` in ui.available.widths, or -1.
fn ui_core_t.available_find(*self, u64 id):int {
    var i = 0
    for i < self.available.widths.len() {
        if self.available.widths[i].id == id { return i }
        i += 1
    }
    return -1
}

// Ui::available_width: the content width of the current container, to choose a layout by the space
// there is. A new width builds again within the frame. Before the first layout, the window width.
pub fn ui_core_t.available_width(*self):f32 {
    var id = self.parent
    var node = self.tree.current()
    var size = self.logical_size()
    var window = size[0] / self.subtree_factor
    if node == layout_none() { return window }
    self.available_ready()
    if self.available.measured_pass != self.frame {
        self.available.measured_pass = self.frame
        frame_vec_clear(&self.available.measured)
    }
    self.available.measured.push(ui_available_measured_t{id: id, node: node})
    var at = self.available_find(id)
    if at < 0 { return window }
    return self.available.widths[at].width
}

// Context::after_layout: rebuild if a container's available width differs from the one used.
pub fn ui_core_t.available_after_layout(*self):void {
    if !self.available.ready { return }
    var frame = self.frame
    var window = 0.0 as f32
    if self.tree.nodes.len() > 0 { window = self.tree.nodes[0].rect.w }
    if self.available.measured_pass == frame {
        var i = 0
        for i < self.available.measured.len() {
            var m = self.available.measured[i]
            var n = &self.tree.nodes[m.node as int]
            var inner = n.rect.w - n.style.padding.left - n.style.padding.right
            if inner < 0.0 { inner = 0.0 }
            inner = inner / self.tree.child_scale_of(m.node as int)
            var known = window
            var at = self.available_find(m.id)
            if at < 0 {
                self.available.widths.push(ui_available_width_t{id: m.id, width: inner, seen: frame})
            } else {
                known = self.available.widths[at].width
                self.available.widths[at] = ui_available_width_t{id: m.id, width: inner, seen: frame}
            }
            var d = known - inner
            if d < 0.0 { d = -d }
            if d > 0.5 { self.ctx.relayout = true }
            i += 1
        }
    }
    // widths.retain(seen == frame)
    var kept = 0
    var j = 0
    var count = self.available.widths.len()
    for j < count {
        if self.available.widths[j].seen == frame {
            if kept != j { self.available.widths[kept] = self.available.widths[j] }
            kept += 1
        }
        j += 1
    }
    frame_vec_truncate(&self.available.widths, kept)
}

// Ui::line_break: starts a new line in a wrapping row, such as a flow: what follows goes to the next
// line, which the row's gap sets apart from the one above. A break where a line begins adds no
// empty line, and in a grid or a container that does not wrap it does nothing.
pub fn ui_core_t.line_break(*self):void {
    self.next_id(UI_KIND_SPACER)
    var style = style_default().set_absolute()
    var node = self.open_own(&style)
    self.tree.nodes[node as int].breaks = true
    self.tree.close()
}

// Ui::vertical_separator: a line down a row, as tall as the row, between groups of buttons in a
// toolbar.
pub fn ui_core_t.vertical_separator(*self):void {
    self.next_id(UI_KIND_SEPARATOR)
    var style = style_default().w_px(1.0).h_fill().bg(self.theme.border)
    self.leaf(style, 0.0, 0.0, ui_core_content_rule())
}
