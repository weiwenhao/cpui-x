mod core

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.render as render

// Port of crates/cpui/src/ui/reorderable.rs: lists the user reorders by dragging an item along it,
// or by moving the focused one with Alt and an arrow key.
//
// Rust's builder holds the items and their key closure (`ui.reorderable(&mut items, key)`); nax has
// no generic structs, so `show` takes them: `ui.reorderable().gap(4).show(&items, key, f)`. The key
// is a u64, hashed into the item's id as Rust hashes its key. Widget transforms (scaled
// containers) do not exist in nax, so the list's transform is the identity.

// The payload of a drag that moves an item within the list `list`.
pub type ui_reorder_lifted_t = struct {
    u64 list
}

// An item carried by the pointer.
type ui_reorder_lift_t = struct {
    u64 item
    // Its index when picked up, and the one it would take if let go now.
    int from
    int to
    // Where the pointer holds it, from its start along the list.
    f32 grab
    // Where it is drawn, from the start of the list.
    f32 at
}

// An item as laid out: its size along the list, and its start and size across it.
type ui_reorder_laid_t = struct {
    u64 item
    f32 size
    f32 cross
    f32 width
}

// What a list keeps from pass to pass (Order), under id.with("order").
// Drop for Order: its buffers.
fn ui_reorder_order_drop(anyptr p):void {
    var order = p as ptr<ui_reorder_order_t>
    if !order.ready { return }
    order.items.deinit()
    order.laid.deinit()
    order.shown.deinit()
    order.others.deinit()
    order.starts.deinit()
}

type ui_reorder_order_t = struct {
    // The items in the order shown last pass, as laid out.
    vec<ui_reorder_laid_t> items
    // This pass's items in their own order, and the order they are shown in: buffers kept so that
    // steady frames allocate nothing.
    vec<ui_reorder_laid_t> laid
    vec<int> shown
    // The sizes of the items other than the carried one, and where each starts: buffers too.
    vec<f32> others
    vec<f32> starts
    bool has_lift
    ui_reorder_lift_t lift
    // The item let go or put back, sliding into its place over the others.
    bool has_landing
    u64 landing
    // The item the pointer was over or pressed last pass, its controls included.
    bool has_hovered
    u64 hovered
    bool has_pressed
    u64 pressed
    // Items are sliding to new places, after the order changed.
    bool settling
    bool ready
}

// A reorderable list being declared, created by Ui::reorderable.
pub type ui_reorderable_t = struct {
    ptr<ui_core_t> ui
    bool in_row
    f32 spacing
    bool fill
}

// Ui::reorderable: a list the user reorders. An item dragged along the list lifts, its neighbors
// slide out of its way, and letting go moves it there in the items.
pub fn ui_core_t.reorderable(*self):ui_reorderable_t {
    return ui_reorderable_t{ui: self}
}

// Lays the items out in a row, as tabs are, instead of a column.
pub fn ui_reorderable_t.row(self):ui_reorderable_t {
    var r = self
    r.in_row = true
    return r
}

// The space between items.
pub fn ui_reorderable_t.gap(self, f32 gap):ui_reorderable_t {
    var r = self
    r.spacing = gap
    return r
}

// Takes the available width.
pub fn ui_reorderable_t.w_fill(self):ui_reorderable_t {
    var r = self
    r.fill = true
    return r
}

// The element `i` of a vec reached through a pointer, in place.
fn ui_reorder_elem<T>(ptr<vec<T>> v, int i):ptr<T> {
    var h = v as anyptr as ptr<vec_t>
    return (h.data as int + i * @sizeof(T)) as anyptr as ptr<T>
}

fn ui_reorder_len<T>(ptr<vec<T>> v):int {
    var h = v as anyptr as ptr<vec_t>
    return h.length as int
}

// move_item: moves the element at `from` to `to`, shifting those between.
fn ui_reorder_move_item<T>(ptr<vec<T>> v, int from, int to):void {
    if from == to { return }
    var size = @sizeof(T)
    var h = v as anyptr as ptr<vec_t>
    var base = h.data as int
    var a = base + from * size
    var b = base + to * size
    var moved = *(a as anyptr as ptr<T>)
    if from < to {
        libc.memmove(a as anyptr, (a + size) as anyptr, ((to - from) * size) as u64)
    } else {
        libc.memmove((b + size) as anyptr, b as anyptr, ((from - to) * size) as u64)
    }
    *(b as anyptr as ptr<T>) = moved
}

fn ui_reorder_absf(f32 v):f32 {
    if v < (0.0 as f32) { return -v }
    return v
}

// keyboard_step: -1 or 1 for Alt with an arrow back or forward along the list, claiming it; else 0.
fn ui_core_t.reorder_keyboard_step(*self, bool row):int {
    var back = KEY_UP
    var forward = KEY_DOWN
    if row {
        back = KEY_LEFT
        forward = KEY_RIGHT
    }
    var sum = 0
    var i = 0
    var n = self.ctx.input.shortcuts.len()
    for i < n {
        var s = self.ctx.input.shortcuts[i]
        i += 1
        if !s.mods.alt || s.key.kind != 1 { continue }
        if s.key.named == back {
            sum -= 1
        } else if s.key.named == forward {
            sum += 1
        }
    }
    var step = 0
    if sum > 0 { step = 1 }
    if sum < 0 { step = -1 }
    if step != 0 { self.ctx.claim_keys(input_keyset_of(back) | input_keyset_of(forward)) }
    return step
}

// Reorderable::show: declares each item with `f`, in order, and returns the move made this frame,
// if any: the item that was at the first index is now at the second. `f` also gets the item's
// response, which answers as one control for the whole item, its own controls included.
pub fn ui_reorderable_t.show<T>(self, ptr<vec<T>> items, fn(ptr<T>):u64 key, fn(ptr<ui_core_t>, ptr<T>, ptr<ui_core_response_t>):void f):(bool, int, int) {
    var ui = self.ui
    var row = self.in_row
    var gap = self.spacing
    var id = ui.next_id(UI_KIND_LIST)
    var order = ui.local_box_drop(ui_core_with_str(id, 'order'), ui_reorder_order_t{}, ui_reorder_order_drop)
    if !order.ready {
        order.items = vec<ui_reorder_laid_t>.alloc(&ac.heap, ui_reorder_laid_t{}, 0)
        order.laid = vec<ui_reorder_laid_t>.alloc(&ac.heap, ui_reorder_laid_t{}, 0)
        order.shown = vec<int>.alloc(&ac.heap, 0, 0)
        order.others = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        order.starts = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        order.ready = true
    }
    var has_moved = false
    var moved_from = 0
    var moved_to = 0
    // The carried item ends when its drag is dropped, or ended otherwise, as by Escape. A drop is
    // committed below, once the list and the pointer of this pass are known.
    var has_ended = false
    var ended_dropped = false
    if order.has_lift {
        var d = &ui.ctx.drags
        var ours = d.has_drag && d.drag.tag == @reflect_hash(ui_reorder_lifted_t) && (d.drag.payload as ptr<ui_reorder_lifted_t>).list == id
        if !(ours && !d.drag.dropped) {
            var dropped = ours && d.drag.dropped
            if dropped {
                d.drop_drag()
                ui.ctx.focus.settle = true
            }
            has_ended = true
            ended_dropped = dropped
        }
    }
    var transform = ui.ctx.widget_transform(id)
    var origin = ui.ctx.local_rect_of(id)
    var has_origin = origin[0]
    var ox = origin[1].x
    var oy = origin[1].y
    var o_along = oy
    if row { o_along = ox }
    // Each item as last laid out, under the id its key gives and keeps wherever it is; kept while
    // the pointer carries it.
    frame_vec_clear(&order.laid)
    var count = ui_reorder_len(items)
    var item_base = ui_core_with_str(id, 'item')
    var i = 0
    for i < count {
        var entry = ui_reorder_elem(items, i)
        var item = id_add(item_base, key(entry))
        i += 1
        ui.check_key(item)
        var carried = order.has_lift && order.lift.item == item
        var at = ui.ctx.rect_at(item)
        var slot = frame_vec_append_raw(&order.laid)
        if at >= 0 && has_origin && !carried {
            var r = ui.ctx.local_rect_or(item, ui.ctx.rects[at].full)
            if row {
                *slot = ui_reorder_laid_t{item: item, size: r.w, cross: r.y - oy, width: r.h}
            } else {
                *slot = ui_reorder_laid_t{item: item, size: r.h, cross: r.x - ox, width: r.w}
            }
            continue
        }
        *slot = ui_reorder_laid_t{item: item}
        var k = 0
        var kept_n = order.items.len()
        for k < kept_n {
            if order.items[k].item == item {
                *slot = order.items[k]
                break
            }
            k += 1
        }
    }
    // The carried item is found by its id, as the application may add or remove items while it is
    // carried; carrying ends if it is removed.
    if order.has_lift {
        var found = -1
        var j = 0
        for j < count {
            if order.laid[j].item == order.lift.item {
                found = j
                break
            }
            j += 1
        }
        if found >= 0 {
            order.lift.from = found
        } else {
            order.has_lift = false
        }
    }
    // Where the carried item goes: past the middle of the next item, or before the middle of the
    // previous, so that it does not swap back and forth between two.
    var pointer = ui.ctx.local_pointer_for(id)
    if order.has_lift && pointer[0] && has_origin {
        frame_vec_clear(&order.others)
        frame_vec_clear(&order.starts)
        var size = 0.0 as f32
        var sum = 0.0 as f32
        var start = 0.0 as f32
        var j = 0
        for j < count {
            var l = order.laid[j]
            j += 1
            if l.item == order.lift.item {
                size = l.size
                continue
            }
            order.others.push(l.size)
            order.starts.push(start)
            sum = sum + l.size
            start = start + (l.size + gap)
        }
        var n_others = order.others.len()
        order.starts.push(start)
        var total = sum + size + gap * (n_others as f32)
        var pointer_along = pointer[2]
        if row { pointer_along = pointer[1] }
        var hi = total - size
        if hi < (0.0 as f32) { hi = 0.0 as f32 }
        var lat = pointer_along - o_along - order.lift.grab
        if lat < (0.0 as f32) { lat = 0.0 as f32 }
        if lat > hi { lat = hi }
        order.lift.at = lat
        var to = order.lift.to
        if to > n_others { to = n_others }
        for to < n_others && lat + size > order.starts[to] + size + gap + order.others[to] / (2.0 as f32) {
            to += 1
        }
        for to > 0 && lat < order.starts[to - 1] + order.others[to - 1] / (2.0 as f32) {
            to -= 1
        }
        order.lift.to = to
    }
    if has_ended {
        // A drop moves the carried item to the slot found above, in the list as it is now. A drop
        // whose item is gone, or a drag ended otherwise, moves nothing.
        if order.has_lift {
            var lift = order.lift
            order.has_lift = false
            if ended_dropped && lift.from != lift.to {
                ui_reorder_move_item(items, lift.from, lift.to)
                ui_reorder_move_item(&order.laid, lift.from, lift.to)
                has_moved = true
                moved_from = lift.from
                moved_to = lift.to
            }
            order.has_landing = true
            order.landing = lift.item
        }
        order.settling = true
    }
    // The order shown: the carried item at the place it would take. Items slide when it changes,
    // and while they do; otherwise they follow their size at once.
    frame_vec_clear(&order.shown)
    i = 0
    for i < count {
        order.shown.push(i)
        i += 1
    }
    if order.has_lift { ui_reorder_move_item(&order.shown, order.lift.from, order.lift.to) }
    var kept_count = order.items.len()
    if kept_count > 0 {
        var same = kept_count == count
        if same {
            i = 0
            for i < count {
                if order.laid[order.shown[i]].item != order.items[i].item {
                    same = false
                    break
                }
                i += 1
            }
        }
        if !same { order.settling = true }
    }

    var t = &ui.theme
    var disabled = ui.disabled
    var reveal = ui_collapsible_reveal()
    var style = style_column()
    if row { style = style_row() }
    style = style.with_gap(gap).items_stretch()
    if self.fill { style = style.w_fill() }
    var node = ui.open_plain(style)
    // Laid out as a widget, for where the items are; it takes no input itself.
    ui.widget_add(id, node)
    var slot = 0.0 as f32
    var sliding = false
    var has_step = false
    var step_from = 0
    var step_to = 0
    var has_floating = false
    var float_index = 0
    var float_place = 0
    var float_at = 0.0 as f32
    var float_raised = 0.0 as f32
    var hovered = ui_core_opt_id_t{has: order.has_hovered, id: order.hovered}
    var pressed = ui_core_opt_id_t{has: order.has_pressed, id: order.pressed}
    order.has_hovered = false
    order.has_pressed = false
    var place = 0
    for place < count {
        var index = order.shown[place]
        var l = order.laid[index]
        var item = l.item
        var size = l.size
        var carried = order.has_lift && order.lift.item == item
        if carried || (order.has_landing && order.landing == item) {
            // Its place stays empty while it floats over the others: carried by the pointer, or
            // sliding into the place once let go.
            var at = 0.0 as f32
            if carried {
                at = order.lift.at
                ui.hold_length(item, 0, at)
            } else {
                at = ui.animate_length_effect(item, 0, slot, reveal, MOTION_EFFECT_REORDER)
            }
            var landed = !carried && ui_reorder_absf(at - slot) <= (0.5 as f32)
            sliding = sliding || (!carried && !landed)
            if landed { order.has_landing = false }
            // Raised while carried, settling as it lands.
            var target = 0.0 as f32
            if carried { target = 1.0 as f32 }
            var raised = ui.animate_slower_effect(item, 1, target, reveal, MOTION_EFFECT_REORDER)
            var empty = style_default().h_px(size)
            if row { empty = style_default().w_px(size) }
            ui.leaf_plain(empty)
            has_floating = true
            float_index = index
            float_place = place
            float_at = at
            float_raised = raised
            slot = slot + size + gap
            place += 1
            continue
        }
        var at = slot
        if order.settling {
            at = ui.animate_length_effect(item, 0, slot, reveal, MOTION_EFFECT_REORDER)
        } else {
            ui.hold_length(item, 0, slot)
        }
        sliding = sliding || ui_reorder_absf(at - slot) > (0.5 as f32)
        var response = ui.respond(item, !ui.disabled)
        var tf = ui.take_focus(item, keyset_activate())
        var focused = tf[0]
        var ring = tf[1]
        // The item answers as one control, its own controls included; Space and Enter click it
        // while focused.
        response.hovered = response.hovered || (!disabled && hovered.has && hovered.id == item)
        response.pressed = response.pressed || (!disabled && pressed.has && pressed.id == item)
        response.clicked = response.clicked || ui.activated(focused)
        // The hand shows the item can be picked up, over the item but not its controls.
        var over = ui.ctx.hovered()
        if !disabled && over[0] && over[1] == item && !order.has_lift { ui.ctx.cursor = CURSOR_GRAB }
        var dx = 0.0 as f32
        var dy = at - slot
        if row {
            dx = at - slot
            dy = 0.0 as f32
        }
        var wrapper = style_column().offset(dx, dy).focus_ring(*t, ring)
        var item_node = ui.open_plain(wrapper)
        if !disabled {
            ui.widget_add(item, item_node)
            ui.focus_order(item, item_node)
        }
        var widgets = ui.widgets.len()
        ui.nested_enter(item)
        f(ui, ui_reorder_elem(items, index), &response)
        ui.nested_leave()
        if !disabled {
            var hv = ui.ctx.hovered()
            if ui.within(item, widgets, ui_core_opt_id_t{has: hv[0], id: hv[1]}) {
                order.has_hovered = true
                order.hovered = item
            }
            var press = ui_core_opt_id_t{has: ui.ctx.has_active, id: ui.ctx.active}
            if !press.has { press = ui_core_opt_id_t{has: ui.ctx.has_touched, id: ui.ctx.touched} }
            if ui.within(item, widgets, press) {
                order.has_pressed = true
                order.pressed = item
            }
        }
        ui.tree.close()
        ui.describe(item, item_node, ACCESS_ROLE_LIST_ITEM).set_position_in_set(place)
        // The pointer picks it up, holding it where it pressed.
        var pending = ui.ctx.drags.pending
        var has_press_at = ui.ctx.drags.has_pending && pending.source == item
        if !order.has_lift && ui.drag_source_value(&response, ui_reorder_lifted_t{list: id}) {
            var grab = 0.0 as f32
            if has_press_at && has_origin {
                var press_at = transform.inverse_point(pending.origin_x, pending.origin_y)
                var p_along = press_at[1]
                if row { p_along = press_at[0] }
                grab = p_along - o_along - slot
            }
            order.has_lift = true
            order.lift = ui_reorder_lift_t{item: item, from: index, to: index, grab: grab, at: slot}
        }
        // Alt with an arrow along the list moves the focused item by one.
        if focused {
            var to = index + ui.reorder_keyboard_step(row)
            has_step = to != index && to >= 0 && to < count
            if has_step {
                step_from = index
                step_to = to
            }
        }
        slot = slot + size + gap
        place += 1
    }
    ui.tree.close()
    ui.describe(id, node, ACCESS_ROLE_LIST).set_size_of_set(count)
    // The floating item over the others, raised while carried and settling as it lands.
    if has_floating && has_origin {
        var l = order.laid[float_index]
        var lx = ox + l.cross
        var ly = oy + float_at
        var w = l.width
        var h = l.size
        if row {
            lx = ox + float_at
            ly = oy + l.cross
            w = l.size
            h = l.width
        }
        var at_window = transform.point(lx, ly)
        var px = at_window[0]
        var py = at_window[1]
        var sw = w * transform.scale
        var sh = h * transform.scale
        var response = ui.respond(l.item, !ui.disabled)
        var layer = ui.float_layer_begin(ui_overlay_place(place_at(px, py)), style_column().w_px(sw).h_px(sh), false)
        // Drawn at the list's scale, in the window, as the list lays it out.
        var scaled = !transform.is_identity()
        if scaled {
            var wrap = ui_core_container_new(style_column().w_px(sw).h_px(sh)).scale(transform.scale)
            wrap.ui = ui
            ui.container_begin_at(&wrap)
        }
        ui.nested_enter(l.item)
        f(ui, ui_reorder_elem(items, float_index), &response)
        ui.nested_leave()
        if scaled { ui.container_end() }
        ui.float_layer_end()
        var fnode = layer.node
        ui.describe(l.item, fnode, ACCESS_ROLE_LIST_ITEM).set_position_in_set(float_place)
        // A shadow raises the item as drawn, shaped by its surface: the first part of it with a fill
        // or a border, else its outermost. Without an opaque fill, it lies on the surface color, so
        // that the shadow does not show through it.
        var first = fnode as int + 1
        var end = ui.tree.nodes[fnode as int].end as int
        var surface = -1
        var k = first
        for k < end {
            var ks = &ui.tree.nodes[k].style
            if ks.has_background || ks.has_border {
                surface = k
                break
            }
            k += 1
        }
        if surface < 0 && first < end { surface = first }
        var radius = render.corners_t{}
        var opaque = false
        if surface >= 0 {
            var ss = &ui.tree.nodes[surface].style
            radius = ss.radius
            opaque = ss.has_background && ss.background.a >= (1.0 as f32)
        }
        var shadow = t.shadow.alpha(t.shadow.a * float_raised)
        var raised_style = ui.tree.nodes[fnode as int].style.with_shadow(12.0, 2.0, shadow)
        raised_style.radius = radius
        if !opaque { raised_style = raised_style.bg(t.surface.alpha(float_raised)) }
        ui.tree.nodes[fnode as int].style = raised_style
    }
    if !has_floating { order.has_landing = false }
    order.settling = sliding
    frame_vec_clear(&order.items)
    i = 0
    for i < count {
        order.items.push(order.laid[order.shown[i]])
        i += 1
    }
    if has_step && !has_moved {
        ui_reorder_move_item(items, step_from, step_to)
        has_moved = true
        moved_from = step_from
        moved_to = step_to
    }
    return (has_moved, moved_from, moved_to)
}
