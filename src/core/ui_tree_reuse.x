mod core

import allocator as ac
import libc
import cpui.src.render

// The tree of the frame painted last, and what a build that came out the same takes over from it. Rust lays out and
// compares every node of every frame; here a frame that only scrolled, or changed nothing, is recognized by comparing
// what its build decided with the build before, and keeps the sizes, the wrapped lines and the painted hashes.

// A pinned node whose pin the new build moved (a scroll bar's thumb), as it was painted.
pub type ui_core_moved_pin_t = struct {
    u32 node
    pin_t pin
    render.rect_t rect
}

// It changes places with the tree being built when the next frame starts, so nothing is copied and no buffer grows
// twice.
pub type ui_core_before_t = struct {
    vec<node_t> nodes
    vec<layout_drawn_t> drawn
    vec<ui_core_content_t> elements
    vec<u8> how
    vec<ui_core_range_t> text_lines
    vec<ui_core_scroll_area_t> scroll_areas
    // Table headers, which scroll across with their rows (ui_core_t.followers).
    vec<ui_core_widget_t> followers
    vec<f32> grid_weights
    // What inputs show, with the ranges of lines and highlights it refers to (ui_text_inputs_t).
    vec<ui_text_input_content_t> inputs
    vec<ui_core_range_t> input_lines
    vec<ui_text_input_highlight_t> input_highlights
    // The bitmaps of image nodes (ui_core_t.images).
    vec<ui_core_image_content_t> images
    // The commands of its drawings (ui_core_t.draw_cmds).
    vec<ui_draw_cmd_t> draw_cmds
    string strings
    f32 scale
    u64 measure_rev
    // The painted frame this tree belongs to, counted by keep_tree; 0 before the first one.
    u64 serial
    // Its nodes were changed after the layout: nothing takes that layout over.
    bool moved
    // ui_core_t.selected of its elements.
    u32 selected
    // With tree_reused: another selection is shown than the tree was painted with, which is `selection` of `selected`.
    bool reselected
    ui_core_range_t selection
    // Parts of it were built under another theme (ui_theme.x).
    bool scoped
    // With tree_reused: the pins the tree was painted with.
    vec<ui_core_moved_pin_t> pins
    // The nodes that only look different (ui_tree_slots.x).
    vec<ui_core_look_t> looks
    // How many of them moved.
    int looks_moved
}

fn ui_core_before_new():ui_core_before_t {
    return ui_core_before_t{
        nodes: vec<node_t>.alloc(&ac.heap, node_t{}, 0),
        drawn: vec<layout_drawn_t>.alloc(&ac.heap, layout_drawn_t{}, 0),
        elements: vec<ui_core_content_t>.alloc(&ac.heap, ui_core_content_t{}, 0),
        how: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        text_lines: vec<ui_core_range_t>.alloc(&ac.heap, ui_core_range_t{}, 0),
        scroll_areas: vec<ui_core_scroll_area_t>.alloc(&ac.heap, ui_core_scroll_area_t{}, 0),
        followers: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        grid_weights: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        inputs: vec<ui_text_input_content_t>.alloc(&ac.heap, ui_text_input_content_t{}, 0),
        input_lines: vec<ui_core_range_t>.alloc(&ac.heap, ui_core_range_t{}, 0),
        input_highlights: vec<ui_text_input_highlight_t>.alloc(&ac.heap, ui_text_input_highlight_t{}, 0),
        images: vec<ui_core_image_content_t>.alloc(&ac.heap, ui_core_image_content_t{}, 0),
        draw_cmds: vec<ui_draw_cmd_t>.alloc(&ac.heap, ui_draw_cmd_t{}, 0),
        strings: ui_core_empty_text(),
        pins: vec<ui_core_moved_pin_t>.alloc(&ac.heap, ui_core_moved_pin_t{}, 0),
        looks: vec<ui_core_look_t>.alloc(&ac.heap, ui_core_look_t{}, 0),
    }
}

fn ui_core_before_t.deinit(*self):void {
    self.nodes.deinit()
    self.drawn.deinit()
    self.elements.deinit()
    self.how.deinit()
    self.text_lines.deinit()
    self.scroll_areas.deinit()
    self.followers.deinit()
    self.grid_weights.deinit()
    self.inputs.deinit()
    self.input_lines.deinit()
    self.input_highlights.deinit()
    self.images.deinit()
    self.draw_cmds.deinit()
    self.strings.deinit()
    self.pins.deinit()
    self.looks.deinit()
}

// How many nodes have scroll offsets: the scroll areas and what follows them.
fn ui_core_before_t.scrolling_len(*self):int { return self.scroll_areas.len() + self.followers.len() }

fn ui_core_before_t.scrolling_node(*self, int i):int {
    var areas = self.scroll_areas.len()
    if i < areas { return self.scroll_areas[i].node as int }
    return self.followers[i - areas].node as int
}

// The nodes, their contents and lines of the tree and of the one before change places.
fn ui_core_t.swap_laid_out(*self):void {
    var before = &self.before
    var nodes = self.tree.nodes
    self.tree.nodes = before.nodes
    before.nodes = nodes
    var elements = self.elements
    self.elements = before.elements
    before.elements = elements
    var how = self.tree.how
    self.tree.how = before.how
    before.how = how
    var lines = self.text_lines
    self.text_lines = before.text_lines
    before.text_lines = lines
    var selected = self.selected
    self.selected = before.selected
    before.selected = selected
}

// The whole tree changes places with the one before.
fn ui_core_t.swap_trees(*self):void {
    self.swap_laid_out()
    var before = &self.before
    var drawn = self.tree.drawn
    self.tree.drawn = before.drawn
    before.drawn = drawn
    self.swap_strings()
    var areas = self.scroll_areas
    self.scroll_areas = before.scroll_areas
    before.scroll_areas = areas
    var followers = self.followers
    self.followers = before.followers
    before.followers = followers
    var weights = self.tree.grid_weights
    self.tree.grid_weights = before.grid_weights
    before.grid_weights = weights
    var st = &self.ctx.text_inputs
    var inputs = st.contents
    st.contents = before.inputs
    before.inputs = inputs
    var lines = st.lines
    st.lines = before.input_lines
    before.input_lines = lines
    var highlights = st.highlights
    st.highlights = before.input_highlights
    before.input_highlights = highlights
    var images = self.images
    self.images = before.images
    before.images = images
    var commands = self.draw_cmds
    self.draw_cmds = before.draw_cmds
    before.draw_cmds = commands
}

// The tree was painted: the next build keeps it. Returns the serial by which to know it again.
fn ui_core_t.keep_tree(*self):u64 {
    self.painted_serial += 1
    self.tree_painted = true
    return self.painted_serial
}

// Another pass of the same frame: it mostly builds what the one before it did, which was laid out but not painted, so
// it is compared with that one. The painted tree stands aside until the layout is published.
fn ui_core_t.compare_with_pass(*self):void {
    var painted = self.before
    self.before = self.aside
    self.aside = painted
    self.painted_aside = true
    self.swap_trees()
    var before = &self.before
    // No painted tree has this one.
    before.serial = 0xffffffffffffffff as u64
    before.scale = self.layout_scale
    before.measure_rev = self.built_rev
    before.moved = false
    before.scoped = self.theme_scopes.len() > 0
    self.clips_of_before = true
    self.clips_as_painted = true
}

// How many nodes a tree may have to always have a third one next to it, and for how many frames a larger one is kept.
const PASSES_SMALL = 256
const PASSES_KEPT = 64

// Whether another pass is worth a third tree: that of a large one is, once passes come again within a few frames. A
// window that takes a single one while it settles does without.
fn ui_core_t.passes_pay(*self):bool {
    if self.pass_serial != self.painted_serial {
        self.passes_again = self.pass_serial != 0 && self.painted_serial - self.pass_serial <= 4
        self.pass_serial = self.painted_serial
    }
    return self.passes_again || self.tree.nodes.len() <= PASSES_SMALL
}

// The tree painted last is the one before again, and this one is no longer taken for one that took its layout over.
fn ui_core_t.painted_back(*self):void {
    if !self.painted_aside { return }
    var pass = self.before
    self.before = self.aside
    self.aside = pass
    self.painted_aside = false
    self.tree_reused = false
    self.strings_stay = false
}

// Called before a build clears the tree: one that was painted becomes the tree before; the layout a build that was
// not painted took over goes back to the tree it came from.
fn ui_core_t.turn_tree(*self):void {
    self.painted_back()
    if self.aside.nodes.len() > PASSES_SMALL && self.painted_serial - self.pass_serial > PASSES_KEPT as u64 {
        self.aside.deinit()
        self.aside = ui_core_before_new()
    }
    var before = &self.before
    if self.strings_stay && !self.tree_painted { self.give_strings_back() }
    self.strings_stay = false
    if self.tree_painted {
        self.swap_trees()
        before.serial = self.painted_serial
        before.scale = self.layout_scale
        before.measure_rev = self.built_rev
        before.moved = self.nodes_moved
        before.scoped = self.theme_scopes.len() > 0
        self.clips_of_before = self.clips_of_tree
        self.clips_as_painted = true
    } else if self.tree_reused {
        // What does not scroll with the pass that is dropped still is that of the tree it came from.
        self.clips_of_before = self.clips_of_tree && self.clips_stay == 1
        self.clips_as_painted = false
        self.restore_places()
        self.swap_laid_out()
        if self.nodes_moved { before.serial = 0 }
    } else if self.clips_of_tree {
        // The first frame does without: a third tree next to all that it sets up would be the most memory ever used.
        if self.nodes_moved || before.serial == 0 || !self.passes_pay() { self.clips_of_before = false } else { self.compare_with_pass() }
    }
    self.clips_of_tree = false
    self.nodes_moved = false
    self.tree_painted = false
    self.tree_reused = false
}

// With tree_reused: whether anything is in another place than the tree was painted with.
fn ui_core_t.scrolled_since(*self):bool {
    var before = &self.before
    if before.pins.len() > 0 || before.looks_moved > 0 { return true }
    var i = 0
    for i < before.scrolling_len() {
        var node = &self.tree.nodes[before.scrolling_node(i)]
        if node.scroll_x != self.painted_offsets[i * 2] || node.scroll_y != self.painted_offsets[i * 2 + 1] { return true }
        i += 1
    }
    return false
}

// With tree_reused: whether a table's header scrolled across, along with its rows.
fn ui_core_t.followers_scrolled(*self):bool {
    var before = &self.before
    var i = before.scroll_areas.len()
    for i < before.scrolling_len() {
        if self.tree.nodes[before.scrolling_node(i)].scroll_x != self.painted_offsets[i * 2] { return true }
        i += 1
    }
    return false
}

// Whether what clips lies outside of all that scrolls, so that the clips of the tree stay as they are.
fn ui_core_t.clips_keep(*self):bool {
    if self.clips_stay == 0 {
        self.clips_stay = 1
        var i = 0
        var areas = self.scroll_areas.len()
        for i < areas + self.followers.len() {
            var at = 0
            if i < areas { at = self.scroll_areas[i].node as int } else { at = self.followers[i - areas].node as int }
            var end = self.tree.nodes[at].end as int
            var k = at + 1
            i += 1
            for k < end {
                var node = &self.tree.nodes[k]
                if node.style.clip || node.has_float || node.pairs == PAIR_LIST_STACKED || node.pairs == PAIR_LIST_UNSTACKED {
                    self.clips_stay = 2
                    return false
                }
                k += 1
            }
        }
    }
    return self.clips_stay == 1
}

// To be called before laid out nodes are changed by hand (moved after the layout, say): from here on the frame is
// compared with the painted one node by node, and the next one does not take its layout over.
pub fn ui_core_t.before_nodes_move(*self):void {
    self.ctx.damage_state().keep_up(self)
    self.nodes_moved = true
    self.spans_ready = false
    self.places_changed()
}

// With tree_reused: the selection is about to change.
fn ui_core_t.keep_selection(*self):void {
    var before = &self.before
    if before.reselected { return }
    before.reselected = true
    before.selected = self.selected
    before.selection = ui_core_range_t{}
    if self.selected != 0 { before.selection = self.elements[self.selected as int - 1].selection }
}

// The selection and the one the tree was painted with change places.
fn ui_core_t.swap_selections(*self):void {
    var before = &self.before
    if !before.reselected { return }
    var selected = self.selected
    var range = ui_core_range_t{}
    if selected != 0 {
        range = self.elements[selected as int - 1].selection
        self.elements[selected as int - 1].selection = ui_core_range_t{}
    }
    self.selected = before.selected
    if self.selected != 0 { self.elements[self.selected as int - 1].selection = before.selection }
    before.selected = selected
    before.selection = range
}

// Puts the nodes back where they were painted, after reuse_layout placed them anew. Their drawn places never left the
// tree before.
fn ui_core_t.restore_places(*self):void {
    var before = &self.before
    self.swap_looks()
    self.swap_selections()
    var i = 0
    for i < before.pins.len() {
        var p = &before.pins[i]
        self.tree.nodes[p.node as int].pin = p.pin
        i += 1
    }
    i = 0
    for i < before.scrolling_len() {
        var node = &self.tree.nodes[before.scrolling_node(i)]
        node.scroll_x = self.painted_offsets[i * 2]
        node.scroll_y = self.painted_offsets[i * 2 + 1]
        i += 1
    }
    self.tree.place(self.layout_scale)
}

// Undoes restore_places: the pins and scroll offsets of the build that took the layout over.
fn ui_core_t.place_again(*self):void {
    var before = &self.before
    self.swap_looks()
    self.swap_selections()
    var i = 0
    for i < before.pins.len() {
        var node = before.pins[i].node as int
        self.tree.nodes[node].pin = before.nodes[node].pin
        i += 1
    }
    self.apply_scroll_offsets(self.layout_scale)
    self.tree.place(self.layout_scale)
}

// Whether this build decided what the one painted last did, but for scroll offsets, where pinned nodes are pinned and
// what a few nodes look like.
// Rich text and custom areas without a revision keep what they draw elsewhere: a tree with one is not the same. A tree
// that is not is whole afterwards.
fn ui_core_t.same_inputs(*self, f32 scale):bool {
    // A box, leaf or text differed.
    if !self.tree.skipping {
        self.part_strings()
        return false
    }
    if self.same_written(scale) {
        self.labels.keep_used()
        self.tree.skipping = false
        return true
    }
    self.write_out()
    self.part_strings()
    return false
}

// Whether inputs show the same: `a` as built now, `b` in the tree painted last.
fn ui_core_t.same_input(*self, ptr<ui_core_content_t> a, ptr<ui_core_content_t> b):bool {
    var before = &self.before
    var st = &self.ctx.text_inputs
    if a.payload as int >= before.inputs.len() { return false }
    var now = &st.contents[a.payload as int]
    var then = &before.inputs[b.payload as int]
    if now.revision != 0 {
        // Its lines are looked up after the layout.
        var before_layout = *then
        before_layout.lines = now.lines
        before_layout.first_row = now.first_row
        return bytes_same(now as anyptr, &before_layout as anyptr, 0, @sizeof(ui_text_input_content_t)) && self.same_marks(now, then)
    }
    if !bytes_same(now as anyptr, then as anyptr, 0, @sizeof(ui_text_input_content_t)) { return false }
    var from = now.lines.start as int
    var to = now.lines.end as int
    if to > before.input_lines.len() { return false }
    if to > from && !bytes_same(&st.lines[0] as anyptr, &before.input_lines[0] as anyptr, from * @sizeof(ui_core_range_t), to * @sizeof(ui_core_range_t)) { return false }
    return self.same_marks(now, then)
}

fn ui_core_t.same_marks(*self, ptr<ui_text_input_content_t> now, ptr<ui_text_input_content_t> then):bool {
    var before = &self.before
    var st = &self.ctx.text_inputs
    var from = now.highlights.start as int
    var to = now.highlights.end as int
    if to > before.input_highlights.len() { return false }
    return to <= from || bytes_same(&st.highlights[0] as anyptr, &before.input_highlights[0] as anyptr, from * @sizeof(ui_text_input_highlight_t), to * @sizeof(ui_text_input_highlight_t))
}

// The nodes that were skipped are the same: whether all the rest is.
fn ui_core_t.same_written(*self, f32 scale):bool {
    var before = &self.before
    var n = self.tree.nodes.len()
    if before.scale != scale || before.measure_rev != self.measure_rev || before.nodes.len() != n { return false }
    var length = self.strings.len()
    if self.strings_stay {
        if self.strings_painted != length { return false }
    } else if before.strings.len() != length {
        return false
    }
    if self.scroll_areas.len() != before.scroll_areas.len() || self.followers.len() != before.followers.len() { return false }
    // Scaled containers and parts in a theme of their own are rare, and are painted with more than the nodes tell.
    if self.tree.child_transforms.len() > 0 || self.theme_scopes.len() > 0 || before.scoped { return false }
    var weights = self.tree.grid_weights.len()
    if weights != before.grid_weights.len() { return false }
    if weights > 0 && !bytes_same(&self.tree.grid_weights[0] as anyptr, &before.grid_weights[0] as anyptr, 0, weights * @sizeof(f32)) { return false }
    var i = 0
    for i < self.followers.len() {
        if self.followers[i].id != before.followers[i].id || self.followers[i].node != before.followers[i].node { return false }
        i += 1
    }
    i = 0
    for i < self.scroll_areas.len() {
        var now = &self.scroll_areas[i]
        var then = &before.scroll_areas[i]
        if now.id != then.id || now.node != then.node || now.horizontal != then.horizontal { return false }
        i += 1
    }
    if !self.strings_stay && length > 0 && libc.memcmp(self.strings.ref(), before.strings.ref(), length as u64) != 0 { return false }
    i = self.tree.checked
    for i < self.tree.written.len() {
        if !self.same_row(self.tree.written[i] as int) { return false }
        i += 1
    }
    return true
}

// place() for a tree whose nodes have their places but for scroll offsets and pins: what scrolled moves by whole
// pixels. False when it is not that simple, with the places untouched.
fn ui_core_t.shift_places(*self, f32 scale):bool {
    var before = &self.before
    var n = self.tree.nodes.len()
    var i = 0
    for i < before.scrolling_len() {
        var node = &self.tree.nodes[before.scrolling_node(i)]
        // place() scrolls the children of columns and of rows in one line.
        var column = node.style.direction == DIRECTION_COLUMN
        if !column && (node.style.direction != DIRECTION_ROW || node.style.wrap) { return false }
        // Offsets are drawn in blocks of 65536 pixels and the rest.
        if node.scroll_x >> 16 != self.painted_offsets[i * 2] >> 16 || node.scroll_y >> 16 != self.painted_offsets[i * 2 + 1] >> 16 { return false }
        i += 1
    }
    libc.memmove(frame_vec_overwrite(&self.tree.drawn, n), &before.drawn[0] as anyptr, (n * @sizeof(layout_drawn_t)) as u64)
    var inv_scale = 1.0 as f32 / scale
    i = 0
    for i < before.scrolling_len() {
        var at = before.scrolling_node(i) as u32
        var node = &self.tree.nodes[at as int]
        var by_x = self.painted_offsets[i * 2] - node.scroll_x
        var by_y = self.painted_offsets[i * 2 + 1] - node.scroll_y
        i += 1
        if by_x == 0 && by_y == 0 { continue }
        // An area that scrolls both ways is there once for each.
        if i > 1 && before.scrolling_node(i - 2) == at as int { continue }
        var end = node.end as int
        var k = at as int + 1
        for k < end {
            var inside = &self.tree.nodes[k]
            var drawn = &self.tree.drawn[k]
            if inside.has_float {
                // It does not scroll with what it was declared in.
                k = inside.end as int
                continue
            }
            k += 1
            if inside.has_pin && inside.parent == at { continue }
            drawn.shift_x += by_x
            drawn.shift_y += by_y
            inside.rect.x = drawn.x + (drawn.shift_x as f32) * inv_scale
            inside.rect.y = drawn.y + (drawn.shift_y as f32) * inv_scale
        }
    }
    i = 0
    for i < before.pins.len() {
        var k = before.pins[i].node as int
        var pinned = &self.tree.nodes[k]
        var parent = &self.tree.nodes[pinned.parent as int]
        var around = &self.tree.drawn[pinned.parent as int]
        var drawn = &self.tree.drawn[k]
        var to = pinned.pin.origin(render.rect_new(around.x, around.y, parent.rect.w, parent.rect.h), pinned.rect)
        drawn.x = to.x
        drawn.y = to.y
        pinned.rect.x = to.x + (drawn.shift_x as f32) * inv_scale
        pinned.rect.y = to.y + (drawn.shift_y as f32) * inv_scale
        i += 1
    }
    self.tree.steady_places(scale)
    return true
}

// Takes the layout of the tree painted last over for a build that came out the same: only where things are is worked
// out again. False when the tree has to be laid out.
fn ui_core_t.reuse_layout(*self, f32 scale):bool {
    if self.tree_reused || self.tree_painted || !self.same_inputs(scale) { return false }
    var before = &self.before
    // The pins of this build, before its nodes make room for the laid out ones.
    var i = 0
    for i < before.pins.len() {
        var node = before.pins[i].node as int
        before.nodes[node].pin = self.tree.nodes[node].pin
        i += 1
    }
    frame_vec_clear(&self.painted_offsets)
    i = 0
    for i < before.scrolling_len() {
        var node = &before.nodes[before.scrolling_node(i)]
        self.painted_offsets.push(node.scroll_x)
        self.painted_offsets.push(node.scroll_y)
        i += 1
    }
    self.swap_laid_out()
    self.swap_looks()
    self.tree_reused = true
    self.layout_scale = scale
    self.apply_scroll_offsets(scale)
    // The painted places stay with the tree before.
    if before.looks_moved > 0 {
        self.tree.place(scale)
        self.spans_ready = false
    } else if !self.shift_places(scale) {
        self.tree.place(scale)
    }
    self.places_changed()
    return true
}
