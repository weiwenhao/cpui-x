mod core

import cpui.render as render

// The public scroll queries and requests of crates/cpui/src/ui/scroll.rs that
// ui_core.x does not have: is_scrolled_to_end, scroll_offset_x, scroll_metrics_x,
// set_scroll_offset and set_scroll_offset_x; and the helpers scroll areas built by widgets share:
// pan, has_corner, scroll_state and scrollbar. `area` is the scroll area's id
// (Response::id); the across axis of an area is the id context_across(area).

// Ui::is_scrolled_to_end: whether the area shows its end, or was not laid out
// (an area not yet laid out counts as at its end, so content added to it follows).
pub fn ui_core_t.is_scrolled_to_end(*self, u64 area):bool {
    var at = self.ctx.find_scroll_index(area)
    if at < 0 { return true }
    return self.ctx.scrolls[at].state.at_end()
}

// Ui::scroll_viewport: the visible part of the scroll area `area` (Response::id), in window
// coordinates, from the latest layout; none before the area is laid out. Reading it asks the next
// layout for it again: when it changes, another pass follows, so what was built from it matches.
pub fn ui_core_t.scroll_viewport(*self, u64 area):(bool, render.rect_t) {
    return self.read_scroll_viewport(area, area)
}

// Ui::read_scroll_viewport: the viewport of the scroll area `id` for `owner`, asked for again at
// the next layout; none for an area not declared yet. scroll_viewport reads an area's own, and
// the children_with_viewport of Dialog, Popover, HoverCard and FloatingPanel their body's
// (with_body_viewport).
fn ui_core_t.read_scroll_viewport(*self, u64 id, u64 owner):(bool, render.rect_t) {
    if self.inert { return (false, render.rect_t{}) }
    if self.ctx.find_scroll_index(id) < 0 && !self.declares_scroll(id) { return (false, render.rect_t{}) }
    var st = self.ctx.scroll_entry(id)
    st.has_viewport_query = true
    st.viewport_query = owner
    return st.viewport_for(id, owner)
}

// ctx.scrollers.iter().any(|&(area, _, _)| area == id): whether this build declared the area.
fn ui_core_t.declares_scroll(*self, u64 id):bool {
    var i = 0
    var n = self.scroll_areas.len()
    for i < n {
        if self.scroll_areas[i].id == id { return true }
        i += 1
    }
    return false
}

// Ui::offset_of: the offset clamped to the content, 0 for an area not known.
fn ui_core_t.scroll_offset_of(*self, u64 id):f32 {
    var at = self.ctx.find_scroll_index(id)
    if at < 0 { return 0.0 as f32 }
    return self.ctx.scrolls[at].state.metrics().offset
}

// Ui::metrics_of: the metrics of a laid-out area, or (false, ..).
fn ui_core_t.scroll_metrics_of(*self, u64 id):(bool, scroll_metrics_t) {
    var at = self.ctx.find_scroll_index(id)
    if at < 0 || !self.ctx.scrolls[at].state.laid_out() { return (false, scroll_metrics_t{}) }
    return (true, self.ctx.scrolls[at].state.metrics())
}

// Ui::scroll_offset_x: how far an area that scrolls across is scrolled, in logical pixels.
pub fn ui_core_t.scroll_offset_x(*self, u64 area):f32 {
    return self.scroll_offset_of(context_across(area))
}

// Ui::scroll_metrics_x: the across metrics of an area laid out at least once.
pub fn ui_core_t.scroll_metrics_x(*self, u64 area):(bool, scroll_metrics_t) {
    return self.scroll_metrics_of(context_across(area))
}

// Ui::request_offset: the last request for an area counts, and replaces a request for its end.
fn ui_core_t.request_offset(*self, u64 id, f32 offset):void {
    var requests = &self.ctx.offset_requests
    var kept = 0
    var i = 0
    var n = requests.len()
    for i < n {
        if (*requests)[i].id != id {
            if kept != i { (*requests)[kept] = (*requests)[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(requests, kept)
    var o = offset
    if !(o > (0.0 as f32)) { o = 0.0 as f32 }
    requests.push(context_scroll_request_t{id: id, offset: o})
    var ends = &self.ctx.end_requests
    kept = 0
    i = 0
    n = ends.len()
    for i < n {
        if (*ends)[i] != id {
            if kept != i { (*ends)[kept] = (*ends)[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(ends, kept)
}

// Ui::set_scroll_offset: scrolls the area to `offset` logical pixels from its top this frame.
pub fn ui_core_t.set_scroll_offset(*self, u64 area, f32 offset):void {
    self.request_offset(area, offset)
}

// Ui::set_scroll_offset_x: scrolls an area that scrolls across to `offset` from its left.
pub fn ui_core_t.set_scroll_offset_x(*self, u64 area, f32 offset):void {
    self.request_offset(context_across(area), offset)
}

// A style width bounded as Rust's is_finite is: nax keeps f32::MAX for an unbounded one.
fn ui_scroll_bounded(f32 v):bool {
    return v == v && v < 3.4028235e38 && v > -3.4028235e38
}

// Ui::pan: makes the open `node` one that scrolls content across. It narrows
// below that content unless an area around it already scrolls across and nothing between sets a
// width: that area then does the scrolling.
pub fn ui_core_t.pan(*self, u32 node):void {
    var at = node
    var held = false
    for !held && !self.built_node(at).has_float && self.built_node(at).parent != layout_none() {
        at = self.built_node(at).parent
        var j = 0
        for j < self.scroll_areas.len() {
            if self.scroll_areas[j].horizontal && self.scroll_areas[j].node == at {
                held = true
                break
            }
            j += 1
        }
        var st = &self.built_node(at).style
        if st.width.kind == SIZING_FIXED || ui_scroll_bounded(st.max_width) { break }
    }
    var n = &self.tree.nodes[node as int]
    n.pans = true
    n.yields = !held
}

// Ui::has_corner: whether the area `id` overflowed both ways, so that its bars meet in a corner.
pub fn ui_core_t.has_corner(*self, u64 id):bool {
    return self.ctx.scroll_state_of(id).overflows() && self.ctx.scroll_state_of(context_across(id)).overflows()
}

// Ui::scroll_state: last frame's state of scroll area `id`, first applying a scrollbar drag.
pub fn ui_core_t.scroll_state(*self, u64 id, bool corner):scroll_state_t {
    var at = self.ctx.find_scroll_index(id)
    if at < 0 { return scroll_state_new() }
    var state = &self.ctx.scrolls[at].state
    var thumb = scroll_thumb_of(*state, corner)
    if !thumb[0] || !self.ctx.input.has_pointer { return *state }
    var thumb_id = context_scroll_thumb(id)
    var pointer = state.local_transform().inverse_point(self.ctx.input.pointer_x, self.ctx.input.pointer_y)
    var where = pointer[1] - state.frame.y - scroll_bar_inset()
    if state.horizontal { where = pointer[0] - state.frame.x - scroll_bar_inset() }
    if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == thumb_id {
        state.grab = where - thumb[1]
    } else if self.ctx.has_active && self.ctx.active == thumb_id && thumb[3] > thumb[2] {
        var t = (where - state.grab) / (thumb[3] - thumb[2])
        if t < 0.0 { t = 0.0 }
        if t > 1.0 { t = 1.0 }
        state.offset = t * (state.extent - state.viewport)
        state.has_moved_at = true
        state.moved_at = self.ctx.last_time
        var dragged = *state
        self.ctx.stop_scrolling(id)
        return dragged
    }
    return *state
}

// Ui::scrollbar: places the scrollbar of the open area `id` on overflow, shown as `show`
// (SCROLLBAR_*) says and while dragged or scrolled, and for HIDE_DELAY after; wider under the
// pointer.
pub fn ui_core_t.scrollbar(*self, u64 id, scroll_state_t state, bool corner, int show):void {
    var thumb = scroll_thumb_of(state, corner)
    if !thumb[0] { return }
    var thumb_id = context_scroll_thumb(id)
    var over_area = (self.ctx.has_hot_scroll_y && self.ctx.hot_scroll_y == id) || (self.ctx.has_hot_scroll_x && self.ctx.hot_scroll_x == id)
    var on_edge = (self.ctx.has_hot_edge_y && self.ctx.hot_edge_y == id) || (self.ctx.has_hot_edge_x && self.ctx.hot_edge_x == id)
    var pressed = self.ctx.has_active && self.ctx.active == thumb_id
    // Pressing a scrollbar leaves the focus where it is.
    if pressed && self.ctx.input.pressed { self.ctx.focus_claimed = true }
    var wanted = false
    if show != SCROLLBAR_NEVER {
        if pressed || self.ctx.scrolling(id) {
            wanted = true
        } else if show == SCROLLBAR_HOVER {
            wanted = over_area
        } else if show == SCROLLBAR_SCROLL {
            wanted = on_edge
        } else {
            wanted = true
        }
    }
    var now = self.ctx.last_time
    var has_wanted_at = state.has_wanted_at
    var wanted_at = state.wanted_at
    if wanted {
        has_wanted_at = true
        wanted_at = now
    }
    var at = self.ctx.find_scroll_index(id)
    if at >= 0 {
        var entry = &self.ctx.scrolls[at].state
        entry.has_wanted_at = has_wanted_at
        entry.wanted_at = wanted_at
    }
    // Scrolled by input or its momentum, or wanted, a moment ago.
    var has_last = has_wanted_at
    var last = wanted_at
    if show != SCROLLBAR_NEVER && state.has_moved_at && (!has_last || state.moved_at > last) {
        has_last = true
        last = state.moved_at
    }
    var delay = (SCROLL_HIDE_DELAY_MS as f64) / 1000.0
    var lingers = has_last && now - last < delay
    var shown = wanted || lingers
    if lingers && !wanted { self.ctx.wake_at(last + delay) }
    var target = 0.0 as f32
    if shown { target = 1.0 }
    var alpha = self.animate(thumb_id, 0, target)
    if alpha <= 0.0 { return }
    var wide_target = 0.0 as f32
    if on_edge || pressed { wide_target = 1.0 }
    var wide = self.animate(thumb_id, 1, wide_target)
    var width = scroll_bar() + (scroll_bar_wide() - scroll_bar()) * wide
    var color = self.theme.foreground.alpha(((0.3 as f32) + (0.2 as f32) * wide) * alpha)
    var style = style_default().bg(color).rounded(width / (2.0 as f32))
    var node = 0 as u32
    if state.horizontal {
        node = self.tree.pinned(style, thumb[2], width, pin_bottom(scroll_bar_inset() + thumb[1], scroll_bar_inset()))
    } else {
        node = self.tree.pinned(style, width, thumb[2], pin_right(scroll_bar_inset(), scroll_bar_inset() + thumb[1]))
    }
    self.elements.push(ui_core_content_box())
    self.widget_add(thumb_id, node)
    self.ctx.grabbers.push(thumb_id)
}

// Container::place for Mode::Scroll and Ui::scroll_area up to the children: a scroll area along
// the style's direction, or down and across with both_axes, set up as the container says. Its
// response is taken before the area, as Container::place does; a scroll area is no widget.
fn ui_core_t.container_scroll_begin(*self, ptr<ui_core_container_t> c):u64 {
    var id = self.next_id(UI_KIND_SCROLL)
    if c.stick_to_end_value { self.ctx.sticky.push(id) }
    var widgets_start = self.widgets.len()
    self.push_scope(id, UI_CORE_SCOPE_CONTAINER)
    self.container_inherit(c)
    var response = self.respond(id, !self.disabled)
    var both_axes = c.both_axes_value
    // A row that wraps runs out of room downward.
    var horizontal = !both_axes && c.style_value.direction == DIRECTION_ROW && !c.style_value.wrap
    var x_id = context_across(id)
    var corner = both_axes && self.has_corner(id)
    var setup = scroll_setup_t{show: c.scrollbar_show, gutter: c.gutter_value, has_snap: c.has_snap_value, snap: c.snap_value}
    var scope = self.scope_len - 1
    var sc = &self.scopes[scope]
    sc.scroll_state = self.scroll_state(id, corner)
    if both_axes {
        sc.scroll_x_state = self.scroll_state(x_id, corner)
    } else {
        sc.scroll_x_state = scroll_state_new()
    }
    var style = setup.make_room(c.style_value, both_axes || !horizontal, both_axes || horizontal)
    style.clip = true
    var node = self.open_own(&style)
    // Within what the content allows: input and momentum can push the offset past an edge, and
    // the layout clamps it back; drawing it as clamped keeps the content from moving past the edge
    // for the pass that runs before that clamp.
    var scale = self.layout_scale
    if !(scale > (0.0 as f32)) { scale = 1.0 as f32 }
    var px = context_scroll_px(sc.scroll_state.metrics().offset, scale)
    var n = &self.tree.nodes[node]
    if both_axes {
        n.scroll_x = context_scroll_px(sc.scroll_x_state.metrics().offset, scale)
        n.scroll_y = px
    } else if horizontal {
        n.scroll_x = px
        n.scroll_y = 0
    } else {
        n.scroll_x = 0
        n.scroll_y = px
    }
    n.both_axes = both_axes
    self.scroll_areas.push(ui_core_scroll_area_t{id: id, node: node, horizontal: horizontal, show_bar: setup.show})
    if both_axes {
        self.scroll_areas.push(ui_core_scroll_area_t{id: x_id, node: node, horizontal: true, show_bar: setup.show})
    }
    if setup.has_snap && !both_axes { self.ctx.snaps.push(context_snap_t{id: id, align: setup.snap}) }
    sc.node = node
    sc.widgets_start = widgets_start
    sc.wants_response = c.wants_response
    sc.container_disabled = self.disabled
    sc.scroll_mode = true
    sc.scrollbar_show = setup.show
    sc.wants_states = false
    sc.drag_window = false
    sc.focusables_start = self.focusables.len()
    sc.scroll_both_axes = both_axes
    sc.scroll_corner = corner
    sc.scroll_response = response
    return id
}

// Ui::scroll_area after the children: the area's scrollbars over them, then the area closes.
fn ui_core_t.container_scroll_end(*self, ptr<ui_core_scope_t> s):ui_core_response_t {
    var id = s.id
    self.scrollbar(id, s.scroll_state, s.scroll_corner, s.scrollbar_show)
    if s.scroll_both_axes {
        self.scrollbar(context_across(id), s.scroll_x_state, s.scroll_corner, s.scrollbar_show)
    }
    self.tree.close()
    var response = s.scroll_response
    self.pop_scope()
    return response
}

// Context::title_bar_widget_at: whether a widget in a title bar (Container::drag_window), such as
// its close button, is at (x, y) by the last layout.
pub fn context_core_t.title_bar_widget_at(*self, f32 x, f32 y):bool {
    var hit = self.pointer_hit(x, y)
    if !hit.has_widget { return false }
    return context_core_vec_has_u64(self.title_bar_widgets, hit.widget)
}
