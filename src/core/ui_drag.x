mod core

import libc
import cpui.src.render

// Port of crates/cpui/src/ui/drag.rs: dragging a value from one widget and dropping it on another
// in the same window (Ui::drag_source, drop_target, drag_payload, drag_preview, is_dragging,
// drag_outside_window, take_dropped_outside, drag_out), with the Context side that follows a drag
// at the start and end of a frame (drag_begin, drag_end_frame, drag_scroll of context/pointer.rs).
//
// Box<dyn Any> is a malloc'd copy of the payload tagged with @reflect_hash(T), as Ui::local keeps
// its state. Option<T> taken out of a drag is a pointer to that copy, valid until the frame ends.

// How far the mouse moves while held before a press becomes a drag, in logical pixels.
pub const UI_DRAG_MOUSE_SLOP = 4.0
// input.rs TOUCH_SLOP: how far a finger moves before a press scrolls or drags.
pub const UI_DRAG_TOUCH_SLOP = 8.0
// Where the preview sits from the pointer, in logical pixels.
pub const UI_DRAG_PREVIEW_OFFSET = 12.0
// context/pointer.rs SCROLL_EDGE and SCROLL_SPEED.
pub const UI_DRAG_SCROLL_EDGE = 32.0
pub const UI_DRAG_SCROLL_SPEED = 960.0

// A press on a drag source that becomes a drag once the pointer moves far enough.
pub type ui_drag_pending_t = struct {
    u64 source
    f32 origin_x
    f32 origin_y
}

// A drag in progress, carrying the value of its source.
pub type ui_drag_active_t = struct {
    u64 source
    // The source's rect when the drag started: the scroll area it is in still scrolls once the
    // pointer has left it, as when an item is carried past the end of its list.
    render.rect_t origin
    // Box<dyn Any>: the payload and the hash of its type.
    anyptr payload
    i64 tag
    // Released this frame; targets have this frame to take the payload.
    bool dropped
    // The pointer is outside the window.
    bool outside
    // Near the edge of a scroll area, which it scrolls every frame.
    bool scrolls
}

// The drag fields of Context: pending_drag, drag, drag_out, drag_out_source, drag_out_over.
pub type ui_drag_state_t = struct {
    bool has_pending
    ui_drag_pending_t pending
    bool has_drag
    ui_drag_active_t drag
    // Hand the pointer to the system to drag this out of the window (FrameOutput::drag_out).
    bool has_drag_out
    drag_out_t drag_out
    // The widget a drag out of the window started from, until it reports how it ended.
    bool has_drag_out_source
    u64 drag_out_source
    // A drag out ended before this frame, so the widget it started from has had its say.
    bool drag_out_over
    // Payloads taken this frame (DropTarget::drop, take_dropped_outside): the values the caller
    // reads, freed as the frame ends.
    anyptr taken
    anyptr taken_more
}

// Frees a payload the drag no longer carries; one taken this frame lives until it ends.
fn ui_drag_state_t.keep_taken(*self, anyptr payload):void {
    if self.taken == null {
        self.taken = payload
        return
    }
    if self.taken_more != null { libc.free(self.taken_more) }
    self.taken_more = payload
}

fn ui_drag_state_t.drop_drag(*self):void {
    if self.has_drag && self.drag.payload != null { libc.free(self.drag.payload) }
    self.has_drag = false
    self.drag = ui_drag_active_t{}
}

fn ui_drag_state_t.free_taken(*self):void {
    if self.taken != null { libc.free(self.taken) }
    if self.taken_more != null { libc.free(self.taken_more) }
    self.taken = null
    self.taken_more = null
}

fn ui_drag_state_t.deinit(*self):void {
    self.drop_drag()
    self.free_taken()
    self.drag_out.deinit()
}

// ---------------------------------------------------------------------------
// Context
// ---------------------------------------------------------------------------

// Context::is_dragging.
pub fn context_core_t.is_dragging(*self):bool {
    return self.drags.has_drag
}

// Context::drag_begin: follows the drag at the start of a frame. Escape cancels it, a release drops
// it, and near the edge of a scroll area it scrolls. `w`, `h` is the window's logical size.
pub fn context_core_t.drag_begin(*self, f32 w, f32 h):void {
    var d = &self.drags
    d.drag_out_over = self.input.has_drag_ended
    if !d.has_drag {
        // A touch that turned into scrolling, or a release, ends a press that could drag.
        if self.input.cancel || !self.input.down { d.has_pending = false }
        return
    }
    var released = self.input.released || !self.input.down
    // Escape cancels the drag, and not also a popup or dialog around it.
    var escape = false
    var n = self.input.keys.len()
    var kept = 0
    for var i = 0; i < n; i += 1 {
        var key = self.input.keys[i]
        if key == KEY_ESCAPE {
            escape = true
        } else {
            if kept != i { self.input.keys[kept] = key }
            kept += 1
        }
    }
    if escape { frame_vec_truncate(&self.input.keys, kept) }
    // A touch the system cancels ends the drag without a drop.
    if escape || self.input.cancel {
        d.drop_drag()
        d.has_pending = false
        self.focus.settle = true
        return
    }
    d.drag.outside = ui_drag_is_outside(self.input.has_pointer, self.input.pointer_x, self.input.pointer_y, w, h)
    d.drag.dropped = released
    if released {
        self.focus.settle = true
        return
    }
    var scrolls = self.drag_scroll()
    self.repaint = self.repaint || scrolls
    if self.drags.has_drag { self.drags.drag.scrolls = scrolls }
}

// Context::drag_end_frame, as the frame's output is collected.
pub fn context_core_t.drag_end_frame(*self):void {
    var d = &self.drags
    // Its source reads how a drag out ended in the frame it did; a source that is gone by then
    // does not keep the next drag out from starting.
    if d.drag_out_over {
        d.drag_out_over = false
        d.has_drag_out_source = false
    }
    if d.has_drag && d.drag.dropped { d.drop_drag() }
    if !self.input.down { d.has_pending = false }
    d.free_taken()
}

// Context::pointer_in_widget: the (visible, full) rects of `id` if (x, y) lies inside it without
// being occluded by a higher overlay layer.
fn ui_drag_pointer_in_widget(ptr<context_core_t> ctx, u64 id, f32 x, f32 y):(bool, render.rect_t, render.rect_t) {
    var at = ctx.rect_at(id)
    if at < 0 { return (false, render.rect_t{}, render.rect_t{}) }
    var visible = ctx.rects[at].visible
    var full = ctx.rects[at].full
    if !visible.contains(x, y) { return (false, render.rect_t{}, render.rect_t{}) }
    var own = 0 as u16
    var found = false
    var n = ctx.hits.len()
    for var i = 0; i < n; i += 1 {
        if ctx.hits[i].id == id {
            own = ctx.hits[i].layer
            found = true
            break
        }
    }
    if !found { return (false, render.rect_t{}, render.rect_t{}) }
    if ctx.input.has_pointer {
        var top = context_topmost_at(ctx.hits, ctx.input.pointer_x, ctx.input.pointer_y)
        if top.ok && top.layer > own { return (false, render.rect_t{}, render.rect_t{}) }
    }
    return (true, visible, full)
}

// How near an edge of a scroll area `len` long a drag scrolls it: a sixth of it, within
// SCROLL_EDGE and three times it, and never more than a quarter of a short area.
fn ui_drag_edge(f32 len):f32 {
    var band = len / (6.0 as f32)
    var lo = UI_DRAG_SCROLL_EDGE as f32
    var hi = lo * (3.0 as f32)
    if band < lo { band = lo }
    if band > hi { band = hi }
    var quarter = len / (4.0 as f32)
    if quarter < band { band = quarter }
    return band
}

// The distance from `at` to the span of `area` along one axis, 0 inside it.
fn ui_drag_gap(render.rect_t area, f32 x, f32 y, bool horizontal):f32 {
    var start = area.y
    var len = area.h
    var at = y
    if horizontal {
        start = area.x
        len = area.w
        at = x
    }
    var g = start - at
    var past = at - start - len
    if past > g { g = past }
    if g < (0.0 as f32) { g = 0.0 as f32 }
    return g
}

// The area one axis of a drag scrolls: the one the pointer is in, and when it is in none, the
// nearest one the dragged widget started in, so that carrying an item past the end of its list
// keeps the list moving. Latest declarations first; a nearer area wins, then a higher layer.
fn ui_drag_aim(vec<hit_t> hits, f32 x, f32 y, bool horizontal, bool has_origin, render.rect_t origin):int {
    var best = -1
    var best_gap = 0.0 as f32
    var best_layer = 0 as u16
    var i = hits.len() - 1
    for i >= 0 {
        var area = hits[i].rect
        var g = ui_drag_gap(area, x, y, horizontal)
        var takes = g == (0.0 as f32)
        if !takes && has_origin {
            var shared = area.intersect(origin)
            takes = shared.w > (0.0 as f32) && shared.h > (0.0 as f32)
        }
        if takes {
            var layer = hits[i].layer
            if best < 0 || g < best_gap || (g == best_gap && layer > best_layer) {
                best = i
                best_gap = g
                best_layer = layer
            }
        }
        i -= 1
    }
    return best
}

// Context::drag_scroll: scrolls the area under the pointer toward an edge it is near, faster nearer
// the edge, and the area the dragged widget came from once the pointer has left it. Returns whether
// it can go on scrolling, so that frames keep coming.
pub fn context_core_t.drag_scroll(*self):bool {
    if !self.input.has_pointer { return false }
    var x = self.input.pointer_x
    var y = self.input.pointer_y
    // Areas covered by a higher layer, such as an open menu, do not scroll.
    var top = context_topmost_at(self.hits, x, y)
    var has_origin = self.drags.has_drag
    var origin = self.drags.drag.origin
    var more = false
    var axis = 0
    for axis < 2 {
        var horizontal = axis == 1
        axis += 1
        var k = -1
        var hit = hit_t{}
        if horizontal {
            k = ui_drag_aim(self.scroll_hits_x, x, y, horizontal, has_origin, origin)
            if k >= 0 { hit = self.scroll_hits_x[k] }
        } else {
            k = ui_drag_aim(self.scroll_hits, x, y, horizontal, has_origin, origin)
            if k >= 0 { hit = self.scroll_hits[k] }
        }
        if k < 0 { continue }
        var id = hit.id
        var area = hit.rect
        if top.ok && hit.layer < top.layer { continue }
        var at = y
        var start = area.y
        var len = area.h
        if horizontal {
            at = x
            start = area.x
            len = area.w
        }
        var band = ui_drag_edge(len)
        var toward = 0.0 as f32
        if at < start + band {
            toward = (at - start) / band - (1.0 as f32)
            if toward < (-1.0 as f32) { toward = -1.0 as f32 }
        } else if at > start + len - band {
            toward = (1.0 as f32) - (start + len - at) / band
            if toward > (1.0 as f32) { toward = 1.0 as f32 }
        } else {
            continue
        }
        var si = self.find_scroll_index(id)
        if si < 0 { continue }
        var st = &self.scrolls[si].state
        var end = self.scrolls[si].state.metrics().max_offset()
        var scale = self.scrolls[si].state.local_transform().scale
        var next = st.offset + toward * (UI_DRAG_SCROLL_SPEED as f32) * self.dt / scale
        if next < (0.0 as f32) { next = 0.0 as f32 }
        if next > end { next = end }
        st.offset = next
        if toward < (0.0 as f32) {
            more = more || st.offset > (0.0 as f32)
        } else {
            more = more || st.offset < end
        }
    }
    return more
}

// ---------------------------------------------------------------------------
// Ui
// ---------------------------------------------------------------------------

// The source is not clicked as the drag ends, and a menu opened by a long press closes.
fn ui_core_t.drag_start_clears(*self):void {
    self.ctx.drags.has_pending = false
    self.ctx.has_active = false
    self.ctx.active = 0
    self.ctx.has_touched = false
    self.ctx.touched = 0
    // The Ui reads the press through its snapshot of the context.
    self.interaction.active = ui_core_opt_id_t{}
    self.interaction.touched = ui_core_opt_id_t{}
    frame_vec_clear(&self.popup.menus)
}

// Ui::pressed_far: whether a press on the widget `id` has moved far enough to be a drag: a few
// pixels of a mouse, or any move after the long press of a finger.
fn ui_core_t.drag_pressed_far(*self, u64 id):bool {
    var ctx = &self.ctx
    var input = &ctx.input
    var pressed = (input.pressed && ctx.has_active && ctx.active == id) || (input.touch && ctx.has_secondary && ctx.secondary == id)
    if pressed && input.has_pointer {
        ctx.drags.has_pending = true
        ctx.drags.pending = ui_drag_pending_t{source: id, origin_x: input.pointer_x, origin_y: input.pointer_y}
    }
    var slop = UI_DRAG_MOUSE_SLOP as f32
    if input.touch { slop = UI_DRAG_TOUCH_SLOP as f32 }
    if !ctx.drags.has_pending || ctx.drags.pending.source != id || !input.down || !input.has_pointer { return false }
    var dx = input.pointer_x - ctx.drags.pending.origin_x
    var dy = input.pointer_y - ctx.drags.pending.origin_y
    return libc.sqrtf(dx * dx + dy * dy) >= slop
}

// The part of Ui::drag_source before the payload: whether a drag from `response` starts now,
// with the press it began cleared, or else whether it is being dragged.
fn ui_core_t.drag_source_check(*self, ptr<ui_core_response_t> response):(bool, bool) {
    if self.disabled { return (false, false) }
    var id = response.id
    if self.ctx.drags.has_drag { return (false, self.ctx.drags.drag.source == id && !self.ctx.drags.drag.dropped) }
    if !self.drag_pressed_far(id) { return (false, false) }
    return (true, true)
}

// The part of Ui::drag_source after the payload: the drag starts, carrying `value`.
fn ui_core_t.drag_source_start<T>(*self, ptr<ui_core_response_t> response, T value):void {
    var size = self.logical_size()
    var input = &self.ctx.input
    var outside = ui_drag_is_outside(input.has_pointer, input.pointer_x, input.pointer_y, size[0], size[1])
    self.drag_start_clears()
    var bytes = @sizeof(T)
    var boxed = libc.malloc(bytes as u64)
    libc.memmove(boxed, &value as anyptr, bytes as u64)
    var d = &self.ctx.drags
    d.has_drag = true
    // The next frame checks whether it starts near an edge.
    d.drag = ui_drag_active_t{source: response.id, origin: response.last_rect, payload: boxed, tag: @reflect_hash(T), dropped: false, outside: outside, scrolls: true}
    self.ctx.focus.settle = true
}

// Ui::drag_source: makes the widget of `response` a drag source carrying a T, and returns whether
// it is being dragged. A drag starts when the pointer moves a few pixels while pressed on the
// widget, which then is not clicked; on a touch screen from a long press. `payload` is called once,
// as the drag starts.
pub fn ui_core_t.drag_source<T>(*self, ptr<ui_core_response_t> response, fn():T payload):bool {
    var check = self.drag_source_check(response)
    if !check[0] { return check[1] }
    self.drag_source_start(response, payload())
    return true
}

// Ui::drag_source with the payload at hand, for widgets whose payload costs nothing to make: no
// closure is made every frame.
pub fn ui_core_t.drag_source_value<T>(*self, ptr<ui_core_response_t> response, T value):bool {
    var check = self.drag_source_check(response)
    if !check[0] { return check[1] }
    self.drag_source_start(response, value)
    return true
}

// Ui::drag_out: makes the widget of `response` a source of text or files for other programs, and
// returns how a drag from it ended (DRAG_END_*), on the frame after it did. `payload` is called
// once, as the drag starts, and a drag of nothing does not start. What it returns is the interface's to free.
pub fn ui_core_t.drag_out(*self, ptr<ui_core_response_t> response, fn():drag_out_t payload):(bool, int) {
    if self.disabled { return (false, 0) }
    var id = response.id
    var d = &self.ctx.drags
    var input = &self.ctx.input
    if d.has_drag_out_source && d.drag_out_source == id && input.has_drag_ended {
        var end = input.drag_ended
        input.has_drag_ended = false
        d.has_drag_out_source = false
        return (true, end)
    }
    if d.has_drag || d.has_drag_out_source || !self.drag_pressed_far(id) { return (false, 0) }
    self.drag_start_clears()
    var out = payload()
    if !out.is_empty() {
        d.has_drag_out = true
        d.drag_out = out
        d.has_drag_out_source = true
        d.drag_out_source = id
        self.ctx.focus.settle = true
    } else {
        out.deinit()
    }
    return (false, 0)
}

// Ui::is_dragging: whether a drag is in progress.
pub fn ui_core_t.is_dragging(*self):bool {
    return self.ctx.drags.has_drag && !self.ctx.drags.drag.dropped
}

// Ui::drag_payload: the value being dragged, if it is a T; null otherwise.
pub fn ui_core_t.drag_payload<T>(*self):ptr<T> {
    var d = &self.ctx.drags
    if !d.has_drag || d.drag.dropped || d.drag.tag != @reflect_hash(T) { return null }
    return d.drag.payload as ptr<T>
}

// Ui::drag_outside_window: whether the pointer of a drag in progress is outside the window.
pub fn ui_core_t.drag_outside_window(*self):bool {
    var d = &self.ctx.drags
    return d.has_drag && !d.drag.dropped && d.drag.outside
}

// Ui::take_dropped_outside: takes a T dropped outside the window this frame; null if none. The
// value stays until the frame ends.
pub fn ui_core_t.take_dropped_outside<T>(*self):ptr<T> {
    var d = &self.ctx.drags
    var ready = d.has_drag && d.drag.dropped && d.drag.outside && d.drag.tag == @reflect_hash(T)
    if !ready { return null }
    var p = d.drag.payload
    d.keep_taken(p)
    d.has_drag = false
    d.drag = ui_drag_active_t{}
    self.ctx.focus.settle = true
    return p as ptr<T>
}

// Ui::drag_preview: shows `f` in a panel beside the pointer while a drag is in progress inside the
// window. The panel looks like a popover's and lets the pointer through to the drop targets under it.
pub fn ui_core_t.drag_preview(*self, fn(ptr<ui_core_t>):void f):void {
    var d = &self.ctx.drags
    if !d.has_drag { return }
    if d.drag.dropped || d.drag.outside { return }
    if !self.ctx.input.has_pointer { return }
    var x = self.ctx.input.pointer_x
    var y = self.ctx.input.pointer_y
    // A panel like a popover's, a little see-through to show what is under it.
    var style = self.panel_style(self.theme.spacing).with_opacity(0.9)
    var offset = UI_DRAG_PREVIEW_OFFSET as f32
    self.float_layer(ui_overlay_place(place_at(x + offset, y + offset)), style, false, f)
}

// A widget that takes dragged values of one type, returned by Ui::drop_target.
pub type ui_drop_target_t = struct {
    ptr<ui_core_t> ui
    // DropTarget::hovered (the field; the method of that name reads it).
    bool over
    bool has_relative
    f32 rx
    f32 ry
}

// Ui::drop_target: makes the widget of `response` take dragged values of type T. The part of it
// shown counts, not what a popup covers or a scroll area clips, and a container takes drops on
// its children.
pub fn ui_core_t.drop_target<T>(*self, ptr<ui_core_response_t> response):ui_drop_target_t {
    var target = ui_drop_target_t{ui: self}
    var d = &self.ctx.drags
    if self.disabled || !d.has_drag || d.drag.outside || d.drag.tag != @reflect_hash(T) { return target }
    if !self.ctx.input.has_pointer { return target }
    var x = self.ctx.input.pointer_x
    var y = self.ctx.input.pointer_y
    var hit = ui_drag_pointer_in_widget(&self.ctx, response.id, x, y)
    if !hit[0] || !hit[1].contains(x, y) { return target }
    var full = hit[2]
    target.over = true
    var rx = 0.0 as f32
    var ry = 0.0 as f32
    if full.w > (0.0 as f32) {
        rx = (x - full.x) / full.w
        if rx < (0.0 as f32) { rx = 0.0 as f32 }
        if rx > (1.0 as f32) { rx = 1.0 as f32 }
    }
    if full.h > (0.0 as f32) {
        ry = (y - full.y) / full.h
        if ry < (0.0 as f32) { ry = 0.0 as f32 }
        if ry > (1.0 as f32) { ry = 1.0 as f32 }
    }
    target.has_relative = true
    target.rx = rx
    target.ry = ry
    return target
}

// DropTarget::hovered: whether a drag carrying the target's type is over it.
pub fn ui_drop_target_t.hovered(*self):bool {
    return self.over
}

// DropTarget::payload: the dragged value while a drag carrying a T is over the target; null else.
pub fn ui_drop_target_t.payload<T>(*self):ptr<T> {
    if !self.over { return null }
    var d = &self.ui.ctx.drags
    if !d.has_drag || d.drag.tag != @reflect_hash(T) { return null }
    return d.drag.payload as ptr<T>
}

// DropTarget::pointer_relative: where the pointer is in the target, 0 to 1 across and down.
pub fn ui_drop_target_t.pointer_relative(*self):(bool, f32, f32) {
    return (self.has_relative, self.rx, self.ry)
}

// DropTarget::drop: takes the value dropped on the target this frame; null if none. Once taken,
// targets declared later, such as one around this one, get null. The value stays until the frame
// ends.
pub fn ui_drop_target_t.drop<T>(*self):ptr<T> {
    if !self.over { return null }
    var d = &self.ui.ctx.drags
    var ready = d.has_drag && d.drag.dropped && d.drag.tag == @reflect_hash(T)
    if !ready { return null }
    var p = d.drag.payload
    d.keep_taken(p)
    d.has_drag = false
    d.drag = ui_drag_active_t{}
    self.over = false
    self.has_relative = false
    self.ui.ctx.focus.settle = true
    return p as ptr<T>
}
