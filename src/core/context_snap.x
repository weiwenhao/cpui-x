mod core

import libc

// Port of context/snap.rs::snap_target's virtual-list row branch (and the
// Align part helper). Child-tree/row-height tables need Context/layout lists.

pub fn snap_part(int align):f32 {
    if align == ALIGN_CENTER { return 0.5 as f32 }
    if align == ALIGN_END { return 1.0 as f32 }
    return 0.0 as f32
}

fn snap_abs(f32 x):f32 { if x < 0.0 { return -x }; return x }

pub fn snap_row_near(f32 offset, f32 view, f32 extent, f32 row, int align):f32 {
    if row <= 0.0 { return offset }
    var part = snap_part(align)
    var max = extent - view
    if max < 0.0 { max = 0.0 }
    var last = libc.roundf(extent / row) - 1.0
    if last < 0.0 { last = 0.0 }
    var k = libc.roundf((offset + part * (view - row)) / row)
    if k < 0.0 { k = 0.0 }
    if k > last { k = last }
    var point = k * row + part * (row - view)
    f32 best = 0.0 as f32
    var bestd = snap_abs(best - offset)
    var d1 = snap_abs(max - offset)
    if d1 < bestd { bestd = d1; best = max }
    var dp = snap_abs(point - offset)
    if dp < bestd { best = point }
    if best < 0.0 { best = 0.0 }
    if best > max { best = max }
    return best
}

pub fn layout_tree_t.snap_tree_near(*self, u32 node, bool horizontal, int align, f32 offset, f32 view, f32 extent, f32 scale):f32 {
    var part = snap_part(align)
    var max = extent - view
    if max < 0.0 { max = 0.0 }
    var n = self.nodes[node]
    var pad = n.style.padding
    var start = n.rect.y + pad.top
    var laid = (n.scroll_y as f32) / scale
    if horizontal { start = n.rect.x + pad.left; laid = (n.scroll_x as f32) / scale }
    f32 best = 0.0 as f32
    var bestd = snap_abs(best - offset)
    var d1 = snap_abs(max - offset)
    if d1 < bestd { bestd = d1; best = max }
    var child = n.first
    for child != layout_none() {
        var c = self.nodes[child]
        if !c.detached() {
            var at = c.rect.y
            var len = c.rect.h
            if horizontal { at = c.rect.x; len = c.rect.w }
            var point = laid + at - start + part * (len - view)
            var dd = snap_abs(point - offset)
            if dd < bestd { bestd = dd; best = point }
        }
        child = c.next
    }
    if best < 0.0 { best = 0.0 }
    if best > max { best = max }
    return best
}

// snap.rs QUIET: how long a wheel or trackpad has not scrolled an area before it snaps; momentum
// after a trackpad gesture comes faster than this.
fn snap_quiet():f64 { return 0.15 as f64 }

// Context::snaps entry: a scroll area of this build that comes to rest on a child, and the part
// (ALIGN_START, ALIGN_CENTER or ALIGN_END) it rests by.
pub type context_snap_t = struct {
    u64 id
    int align
}

// Context::snap_target: the offset of the snap point nearest `near`: where the `align` part of a
// child of `node`, or of a row of a virtual list, meets the same part of the area. Its start and
// end count too, so that one already there stays.
fn ui_core_t.snap_target(*self, u32 node, bool horizontal, int align, ptr<scroll_state_t> state, f32 near):f32 {
    var target = near
    if state.row > (0.0 as f32) {
        target = snap_row_near(near, state.viewport, state.extent, state.row, align)
    } else {
        target = self.tree.snap_tree_near(node, horizontal, align, near, state.viewport, state.extent, self.ctx.layout_scale)
    }
    var max = state.extent - state.viewport
    if max < (0.0 as f32) { max = 0.0 as f32 }
    if target < (0.0 as f32) { target = 0.0 as f32 }
    if target > max { target = max }
    return target
}

// Option<Instant> ordering for snap.rs's moved_at <= settled_at: none comes first.
fn snap_at_most(bool has_a, f64 a, bool has_b, f64 b):bool {
    if !has_a { return true }
    if !has_b { return false }
    return a <= b
}

// Context::settle_snaps: moves each snapping area that input left at rest to its nearest snap
// point, gliding there unless motion is off. One still scrolled by input, momentum or its
// scrollbar waits.
fn ui_core_t.settle_snaps(*self):void {
    var ctx = &self.ctx
    var count = ctx.snaps.len()
    if count == 0 { return }
    var now = ctx.last_time
    var i = 0
    for i < count {
        var snap = ctx.snaps[i]
        i += 1
        var id = snap.id
        var found = -1
        var k = 0
        for k < self.scroll_areas.len() {
            if self.scroll_areas[k].id == id {
                found = k
                break
            }
            k += 1
        }
        if found < 0 { continue }
        var node = self.scroll_areas[found].node
        var horizontal = self.scroll_areas[found].horizontal
        var axis = 0
        if horizontal { axis = 1 }
        var at = ctx.find_scroll_index(id)
        // A fling lands on the point nearest where it would have stopped.
        var flung = ctx.inertia[axis].unaimed_fling()
        if flung[0] && flung[1] == id && at >= 0 {
            var flung_state = &ctx.scrolls[at].state
            var aim = self.snap_target(node, horizontal, snap.align, flung_state, flung_state.offset + flung[2])
            var aimed = &ctx.inertia[axis]
            aimed.aim(aim - flung_state.offset)
            continue
        }
        var moving = false
        var a = 0
        for a < 2 {
            var target = ctx.inertia[a].target()
            var gliding = ctx.inertia[a].gliding()
            if (target[0] && target[1] == id) || (gliding[0] && gliding[1] == id) { moving = true }
            a += 1
        }
        if moving || (ctx.has_active && ctx.active == context_scroll_thumb(id)) { continue }
        var has_gesture = ctx.has_gesture_y
        var gesture_id = ctx.gesture_y_id
        var gesture_at = ctx.gesture_y_at
        if axis == 1 {
            has_gesture = ctx.has_gesture_x
            gesture_id = ctx.gesture_x_id
            gesture_at = ctx.gesture_x_at
        }
        if has_gesture && gesture_id == id && now - gesture_at < snap_quiet() {
            ctx.wake_at(gesture_at + snap_quiet())
            continue
        }
        if at < 0 { continue }
        var state = &ctx.scrolls[at].state
        // Only input moves it off its snap point: code and new content leave it where they put it.
        if snap_at_most(state.has_moved_at, state.moved_at, state.has_settled_at, state.settled_at) { continue }
        var target_offset = self.snap_target(node, horizontal, snap.align, state, state.offset)
        var delta = target_offset - state.offset
        state.has_settled_at = true
        state.settled_at = now
        var px = delta * ctx.layout_scale
        if px < (0.0 as f32) { px = -px }
        if px < (0.5 as f32) { continue }
        if ctx.scroll_motion {
            var glide = &ctx.inertia[axis]
            glide.snap(id, delta, now, ctx.dt)
            ctx.repaint = true
        } else {
            state.offset = target_offset
            ctx.relayout = true
        }
    }
}
