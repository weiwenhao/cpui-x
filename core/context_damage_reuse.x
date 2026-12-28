mod core

import libc
import cpui.render as render

// The damage of a frame whose tree is the one painted last, scroll offsets and moved scroll bars aside
// (ui_tree_reuse.x): nothing but those can look different, so no node is hashed. The paints of the frame are worked
// out only when a later one needs them to compare with.

// Whether the tree about to be drawn is the painted one of this state.
fn context_damage_state_t.same_tree(*self, ptr<ui_core_t> ui):bool {
    return ui.tree_reused && self.painted_serial != 0 && self.painted_serial == ui.before.serial
}

fn context_damage_state_t.swap_caches(*self):void {
    var clips = self.clip_cache
    self.clip_cache = self.clip_before
    self.clip_before = clips
    var opacities = self.opacity_cache
    self.opacity_cache = self.opacity_before
    self.opacity_before = opacities
    var layers = self.layer_cache
    self.layer_cache = self.layer_before
    self.layer_before = layers
}

// Brings the paints of the painted frame up to date after frames that left them behind. False when its tree is gone.
fn context_damage_state_t.catch_up(*self, ptr<ui_core_t> ui):bool {
    if !self.behind { return true }
    self.behind = false
    if self.painted_serial == 0 || self.painted_serial != ui.before.serial { return false }
    var reused = ui.tree_reused
    if reused { ui.restore_places() } else { ui.swap_trees() }
    var fits = self.clip_before.len() == ui.tree.nodes.len() && self.opacity_before.len() == ui.tree.nodes.len() && self.layer_before.len() == ui.tree.nodes.len()
    if fits {
        self.swap_caches()
        var paints = self.paints
        self.paints = self.painted
        self.painted = paints
        self.build_paints(ui)
        paints = self.paints
        self.paints = self.painted
        self.painted = paints
        self.swap_caches()
    }
    if reused { ui.place_again() } else { ui.swap_trees() }
    return fits
}

// catch_up, with the painted frame forgotten when it cannot.
fn context_damage_state_t.keep_up(*self, ptr<ui_core_t> ui):void {
    if !self.catch_up(ui) { self.has_painted = false }
}

// The scroll areas of a tree that has not changed: scrolled_now with the looks they had.
fn context_damage_state_t.scrolled_again(*self, ptr<ui_core_t> ui):bool {
    self.scrolled_now(ui)
    if self.scrolled.len() != self.scrolled_before.len() { return false }
    var i = 0
    for i < self.scrolled.len() {
        if self.scrolled[i].id != self.scrolled_before[i].id { return false }
        self.scrolled[i].look = self.scrolled_before[i].look
        i += 1
    }
    return true
}

// What pinned node i covers, with its box at `rect`.
fn context_damage_state_t.pinned_ink(*self, ptr<ui_core_t> ui, int i, render.rect_t rect):render.rect_t {
    var node = &(*ui).tree.nodes[i]
    var here = node.rect
    node.rect = rect
    var ink = context_damage_reach(ui, self, i, 2.0)
    node.rect = here
    return ink
}

// Declares what a frame with the painted tree changes. False when it has to be compared node by node, with nothing
// declared.
fn context_damage_state_t.declare_again(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):(bool, f32) {
    var no = (false, 0.0 as f32)
    if (*ui).nodes_moved || !self.same_tree(ui) || !self.has_painted || !self.same_theme(ui) { return no }
    // the focus inspector draws where no node is: all is drawn again (damage_prepared)
    if ui.ctx.inspection.inspect || ui.ctx.inspection.inspected { return no }
    var lw = rr.state.logical_size()
    if self.painted_w != lw[0] || self.painted_h != lw[1] || self.painted_scale != (*ui).layout_scale { return no }
    if ui.followers_scrolled() { return no }
    self.prepare(ui)
    if !self.scrolled_again(ui) { return no }
    var scrolls = false
    var i = 0
    for i < self.scrolled.len() {
        var now = &self.scrolled[i]
        var then = &self.scrolled_before[i]
        if now.offset_x != then.offset_x || now.offset_y != then.offset_y { scrolls = true }
        i += 1
    }
    var pins = &(*ui).before.pins
    i = 0
    for i < pins.len() {
        if (*ui).tree.nodes[(*pins)[i].node as int].style.has_shadow { return no }
        i += 1
    }
    // What a box that moves was painted on scrolls away from where it was.
    if scrolls && (*ui).before.looks_moved > 0 { return no }
    // Which nodes are plain ground depends on their looks.
    var looks = &(*ui).before.looks
    var regrounded = (*ui).before.looks_moved > 0
    i = 0
    for i < looks.len() {
        var look = &(*looks)[i]
        var was = context_damage_ground(&look.style)
        if was != context_damage_ground(&(*ui).tree.nodes[look.node as int].style) || was == GROUND_FLAT { regrounded = true }
        i += 1
    }
    var m = context_damage_moved_t{}
    if scrolls {
        var moved = self.moved_area(ui, rr)
        if !moved[0] { return no }
        m = moved[1]
    }
    if scrolls && self.base.len() == 0 && !regrounded && !rr.state.is_invalidated() {
        // None was found last time: what little a scroll brings into view fills its own ground.
        self.drop_hints(ui, rr)
    } else if regrounded || !self.hints_fixed || self.opaque.len() > 0 || self.hints_scale != rr.state.scale {
        self.scan_hints(ui, rr)
    } else if self.base.len() > 0 {
        // The base rectangles are where they were: none lies in or after a scroll area.
        rr.state.base_next_frame(&self.base[0], self.base.len())
    } else {
        rr.state.base_next_frame(0 as anyptr as ptr<render.frame_base_rect_t>, 0)
    }
    self.behind = true
    if rr.state.is_invalidated() {
        if scrolls && m.by_px_x == 0 { rr.turn_next_frame(m.clip, m.by_px_y) }
        return (true, lw[0] * lw[1])
    }
    var area = 0.0 as f32
    if scrolls {
        rr.state.scroll_next_frame(m.clip, m.by_x, m.by_y)
        area = context_damage_absf(m.by_x) * m.clip.h + context_damage_absf(m.by_y) * m.clip.w + m.declare_corners(rr)
        i = m.now_start as int + 1
        for i < m.now_end as int {
            var node = &(*ui).tree.nodes[i]
            if node.style.has_ring && self.ring_turned(ui, i, node.parent, m.by_x, m.by_y) { area += context_damage_add(rr, context_damage_reach(ui, self, i, 2.0)) }
            i += 1
        }
        // Pinned children stay where they are while the pixels under them move.
        var child = (*ui).tree.nodes[m.now_start as int].first
        for child != layout_none() {
            var node = &(*ui).tree.nodes[child as int]
            if node.has_pin {
                var rect = node.rect
                var k = 0
                for k < pins.len() {
                    if (*pins)[k].node == child { rect = (*pins)[k].rect }
                    k += 1
                }
                area += context_damage_add(rr, self.pinned_ink(ui, child as int, node.rect))
                var ink = self.pinned_ink(ui, child as int, rect)
                area += context_damage_add(rr, render.rect_new(ink.x + m.by_x, ink.y + m.by_y, ink.w, ink.h).intersect(m.clip))
            }
            child = node.next
        }
    }
    i = 0
    for i < pins.len() {
        var p = &(*pins)[i]
        var node = &(*ui).tree.nodes[p.node as int]
        if !(scrolls && node.parent == m.now_start) {
            area += context_damage_add(rr, self.pinned_ink(ui, p.node as int, node.rect))
            area += context_damage_add(rr, self.pinned_ink(ui, p.node as int, p.rect))
        }
        i += 1
    }
    // A node reaches as far as it did when it only looks different, and scrolled pixels are already where it is now.
    i = 0
    for i < looks.len() {
        area += self.look_changed(ui, rr, &(*looks)[i])
        i += 1
    }
    var before = &(*ui).before
    if before.reselected {
        var selected = (*ui).selected
        if before.selected != 0 { area += self.selection_changed(ui, rr, before.selected as int - 1, before.selection) }
        if selected != 0 && selected != before.selected { area += self.selection_changed(ui, rr, selected as int - 1, ui_core_range_t{}) }
    }
    if area == 0.0 as f32 { rr.state.damage_next_frame(render.rect_new(0.0 as f32, 0.0 as f32, 0.0 as f32, 0.0 as f32)) }
    return (true, area)
}

// No box is filled along with the background; the next frame that stays where it is looks for them again.
fn context_damage_state_t.drop_hints(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):void {
    context_damage_clear_base(&self.base)
    context_damage_clear_bool(&self.based)
    var n = (*ui).tree.nodes.len()
    if n > 0 { libc.memset(frame_vec_overwrite(&self.based, n), 0, (n * @sizeof(bool)) as u64) }
    self.hints_fixed = false
    rr.state.base_next_frame(0 as anyptr as ptr<render.frame_base_rect_t>, 0)
}

const GROUND_NONE = 0
const GROUND_FLAT = 1
const GROUND_OTHER = 2

// What scan_hints takes a box of this style for, its border, ring and shadow aside: nothing, a flat rectangle, or what
// others can not lie under.
fn context_damage_ground(ptr<style_t> style):int {
    if style.has_gradient { return GROUND_OTHER }
    if !style.has_background || style.background.a <= 0.0 { return GROUND_NONE }
    if style.background.a < 1.0 { return GROUND_OTHER }
    var r = &style.radius
    if r.top_left == 0.0 as f32 && r.top_right == 0.0 as f32 && r.bottom_right == 0.0 as f32 && r.bottom_left == 0.0 as f32 { return GROUND_FLAT }
    return GROUND_OTHER
}

fn context_damage_add(ptr<render.renderer_software_t> rr, render.rect_t ink):f32 {
    if !context_damage_visible(ink) { return 0.0 as f32 }
    rr.state.damage_next_frame(ink)
    return ink.w * ink.h
}
