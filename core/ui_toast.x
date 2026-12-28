mod core

import allocator as ac
import cpui.render as render
import cpui.icons as icons

// Port of cpui/src/ui/toast.rs: toasts, queued by the framework and shown at an edge of the window
// for a while.

// ToastPosition: the corner or edge of the window where toasts show.
pub const TOAST_TOP_LEFT = 0
pub const TOAST_TOP_CENTER = 1
pub const TOAST_TOP_RIGHT = 2
pub const TOAST_BOTTOM_LEFT = 3
pub const TOAST_BOTTOM_CENTER = 4
pub const TOAST_BOTTOM_RIGHT = 5

const UI_TOAST_DURATION = 4.0
const UI_TOAST_DURATION_WITH_ACTION = 8.0
const UI_TOAST_VISIBLE = 3
const UI_TOAST_WIDTH = 360.0
const UI_TOAST_NARROW = 480.0
const UI_TOAST_MARGIN = 16.0
const UI_TOAST_PEEK = 10.0
const UI_TOAST_INSET = 12.0
const UI_TOAST_ENTER = 24.0
const UI_TOAST_CLOSE = 18.0
const UI_TOAST_CLOSE_OUT = 6.0
// collapsible.rs REVEAL: 5 / 3.
const UI_TOAST_REVEAL = 1.6666666


// Entry: a toast queued in the Context.
pub type ui_toast_entry_t = struct {
    u64 id
    vec<u8> title
    vec<u8> description
    int tone
    bool has_icon
    icon_source_t icon
    bool has_action
    vec<u8> action_label
    u64 action
    bool has_duration
    f64 duration
    bool has_deadline
    f64 deadline
    f64 left
    bool closing
    f32 opacity
    // buttons: the action button and the close button.
    bool has_action_button
    u64 action_button
    bool has_close_button
    u64 close_button
    f32 natural
    // place: offset from the edge, height and inset.
    f32 offset
    f32 height
    f32 inset
    bool shows
    bool leads
}

// Context::reveal_on_focus: a widget that Tab reaches while `node`, an ancestor that shows it,
// is visible, though the widget itself is faded out until it has focus.
pub type ui_reveal_gate_t = struct {
    u64 id
    u32 node
}

// Toast: a toast being set up; `show` queues it, as Rust's Drop does.
pub type ui_toast_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t title
    bool has_description
    ui_core_range_t description_text
    int tone_kind
    bool has_icon
    icon_source_t icon_source
    bool has_action
    ui_core_range_t action_label
    u64 action_key
    bool has_key
    u64 key_id
    // duration: 0 the default, 1 `duration`, 2 persistent.
    int duration_kind
    f64 seconds
}

fn ui_toast_id_of(anyptr bytes, int n):u64 {
    return id_add(id_with_bytes(ui_core_with_str(id_root(), 'toast'), bytes, n), 255 as u64)
}

// toast_id: the id of the toast of `key`.
pub fn ui_toast_id(string key):u64 {
    return ui_toast_id_of(key.ref(), key.len())
}

// Ui::toast: queues a toast with `text` as its title, shown at an edge of the window for four
// seconds, or eight with an action. The same title, or the same key, updates the toast showing.
pub fn ui_core_t.toast(*self, string text):ui_toast_t {
    return ui_toast_t{ui: self, title: self.push_text(text)}
}

// Where toasts show from now on; the bottom right by default.
pub fn ui_core_t.set_toast_position(*self, int position):void {
    self.ctx.toast_position = position
}

// The app's own bars at the edges, which toasts keep clear of.
pub fn ui_core_t.set_toast_insets(*self, edges_t insets):void {
    self.ctx.toast_insets = insets
}

// Closes the toast of `key`, its title or the key it was given.
pub fn ui_core_t.close_toast(*self, string key):void {
    var id = ui_toast_id(key)
    var i = 0
    for i < self.ctx.toasts.len() {
        if self.ctx.toasts[i].id == id {
            self.ctx.toasts[i].closing = true
            return
        }
        i += 1
    }
}

pub fn ui_toast_t.description(self, string text):ui_toast_t {
    var b = self
    b.has_description = true
    b.description_text = b.ui.push_text(text)
    return b
}

pub fn ui_toast_t.tone(self, int tone):ui_toast_t {
    var b = self
    b.tone_kind = tone
    return b
}

pub fn ui_toast_t.primary(self):ui_toast_t { return self.tone(TONE_ACCENT) }
pub fn ui_toast_t.success(self):ui_toast_t { return self.tone(TONE_SUCCESS) }
pub fn ui_toast_t.warning(self):ui_toast_t { return self.tone(TONE_WARNING) }
pub fn ui_toast_t.danger(self):ui_toast_t { return self.tone(TONE_DANGER) }

// An icon before the text, in place of the tone's: icon_named(icons.ICON_*) or
// icon_bitmap(bitmap).
pub fn ui_toast_t.icon(self, icon_source_t icon):ui_toast_t {
    var b = self
    b.has_icon = true
    b.icon_source = icon
    return b
}

// A button that triggers `action` and closes the toast.
pub fn ui_toast_t.action(self, string label, u64 action):ui_toast_t {
    var b = self
    b.has_action = true
    b.action_label = b.ui.push_text(label)
    b.action_key = action
    return b
}

// Names the toast, for one whose text changes to update the one showing.
pub fn ui_toast_t.key(self, string key):ui_toast_t {
    var b = self
    b.has_key = true
    b.key_id = ui_toast_id(key)
    return b
}

// How long it shows, in seconds.
pub fn ui_toast_t.duration(self, f64 seconds):ui_toast_t {
    var b = self
    b.duration_kind = 1
    b.seconds = seconds
    return b
}

// Shows until closed.
pub fn ui_toast_t.persistent(self):ui_toast_t {
    var b = self
    b.duration_kind = 2
    return b
}

// Copies `n` bytes at `from` into `to`, keeping its room.
fn ui_toast_copy(ptr<vec<u8>> to, anyptr from, int n) {
    frame_vec_clear(to)
    var b = from as int
    var i = 0
    for i < n {
        to.push(*((b + i) as anyptr as ptr<u8>))
        i += 1
    }
}

// Toast's Drop: queues the toast, or updates the one of its id.
pub fn ui_toast_t.show(self):void {
    var ui = self.ui
    var now = ui.ctx.last_time
    var base = ui.strings.ref() as int
    var id = self.key_id
    if !self.has_key {
        id = ui_toast_id_of((base + self.title.start as int) as anyptr, (self.title.end - self.title.start) as int)
    }
    var has_duration = self.duration_kind != 2
    var duration = self.seconds
    if self.duration_kind == 0 {
        duration = UI_TOAST_DURATION as f64
        if self.has_action { duration = UI_TOAST_DURATION_WITH_ACTION as f64 }
    }
    var index = -1
    var i = 0
    for i < ui.ctx.toasts.len() {
        if ui.ctx.toasts[i].id == id {
            index = i
            break
        }
        i += 1
    }
    if index < 0 {
        ui.ctx.toasts.push(ui_toast_entry_t{
            id: id,
            title: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
            description: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
            action_label: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
            shows: true,
            leads: true,
        })
        ui.animate_slower_effect(id, 0, 0.0, 1.0, MOTION_EFFECT_POPUP)
        index = ui.ctx.toasts.len() - 1
    }
    var t = &ui.ctx.toasts[index]
    ui_toast_copy(&t.title, (base + self.title.start as int) as anyptr, (self.title.end - self.title.start) as int)
    frame_vec_clear(&t.description)
    if self.has_description {
        ui_toast_copy(&t.description, (base + self.description_text.start as int) as anyptr, (self.description_text.end - self.description_text.start) as int)
    }
    t.has_action = self.has_action
    if self.has_action {
        ui_toast_copy(&t.action_label, (base + self.action_label.start as int) as anyptr, (self.action_label.end - self.action_label.start) as int)
        t.action = self.action_key
    }
    t.tone = self.tone_kind
    t.has_icon = self.has_icon
    t.icon = self.icon_source
    t.has_duration = has_duration
    t.duration = duration
    t.closing = false
    t.left = 0.0
    t.has_deadline = has_duration
    if has_duration {
        t.left = duration
        t.deadline = now + duration
    }
}

fn ui_toast_entry_free(ptr<ui_toast_entry_t> t) {
    t.title.deinit()
    t.description.deinit()
    t.action_label.deinit()
}

// Whether focus is on one of the toast's buttons.
fn ui_toast_entry_t.focused(*self, bool focus_set, u64 focus):bool {
    if !focus_set { return false }
    return (self.has_action_button && self.action_button == focus) || (self.has_close_button && self.close_button == focus)
}

// Context::toasts.retain(keep): frees the entries that go.
fn ui_core_t.ui_toast_retain_closed(*self, int hidden, bool faded):void {
    var toasts = &self.ctx.toasts
    var n = toasts.len()
    var kept = 0
    var i = 0
    for i < n {
        var t = &(*toasts)[i]
        var gone = false
        if faded {
            gone = t.closing && t.opacity <= 0.0
        } else {
            gone = t.closing && i < hidden
        }
        if gone {
            ui_toast_entry_free(t)
        } else {
            if kept != i { (*toasts)[kept] = *t }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(toasts, kept)
}

// ---------------------------------------------------------------------------
// Ui::toasts: after the app's build, the toasts queued
// ---------------------------------------------------------------------------

// Ui::toasts: runs the toasts' timers and shows them, after the app's own build.
pub fn ui_core_t.toasts(*self):void {
    var n = self.ctx.toasts.len()
    if n == 0 { return }
    var now = self.ctx.last_time
    var input = &self.ctx.input
    var focus_set = self.ctx.focus.focus_set
    var focus = self.ctx.focus.focus
    // The pointer on the stack, or focus in it, opens it and stops the timers. The stack is the
    // toasts and the gaps between them.
    var has_around = false
    var around = render.rect_t{}
    var any_focused = false
    var i = 0
    for i < n {
        var t = &self.ctx.toasts[i]
        if t.focused(focus_set, focus) { any_focused = true }
        var full = self.ctx.full_rect_of(t.id)
        i += 1
        if !full[0] { continue }
        if !has_around {
            around = full[1]
            has_around = true
            continue
        }
        var r = full[1]
        var x = around.x
        if r.x < x { x = r.x }
        var y = around.y
        if r.y < y { y = r.y }
        var right = around.x + around.w
        if r.x + r.w > right { right = r.x + r.w }
        var bottom = around.y + around.h
        if r.y + r.h > bottom { bottom = r.y + r.h }
        around = render.rect_new(x, y, right - x, bottom - y)
    }
    var on_stack = input.has_pointer && has_around && around.contains(input.pointer_x, input.pointer_y)
    var paused = on_stack || any_focused
    // Escape closes the toast holding focus.
    var escape = false
    var k = 0
    for k < input.keys.len() {
        if input.keys[k] == KEY_ESCAPE { escape = true }
        k += 1
    }
    if escape {
        i = 0
        for i < n {
            var t = &self.ctx.toasts[i]
            if t.focused(focus_set, focus) {
                t.closing = true
                var kept = 0
                k = 0
                for k < input.keys.len() {
                    if input.keys[k] != KEY_ESCAPE {
                        input.keys[kept] = input.keys[k]
                        kept += 1
                    }
                    k += 1
                }
                frame_vec_truncate(&input.keys, kept)
                break
            }
            i += 1
        }
    }
    // Older toasts past the limit, at the front of the queue.
    var hidden = n - UI_TOAST_VISIBLE
    if hidden < 0 { hidden = 0 }
    var has_wake = false
    var wake = 0.0 as f64
    i = 0
    for i < n {
        var t = &self.ctx.toasts[i]
        i += 1
        if t.closing || !t.has_duration { continue }
        if paused {
            if t.has_deadline {
                t.left = t.deadline - now
                if t.left < 0.0 { t.left = 0.0 }
                t.has_deadline = false
            }
            continue
        }
        if !t.has_deadline {
            t.deadline = now + t.left
            t.has_deadline = true
        }
        if t.deadline <= now {
            t.closing = true
        } else if !has_wake || t.deadline < wake {
            wake = t.deadline
            has_wake = true
        }
    }
    if has_wake { self.ctx.wake_at(wake) }
    // Hidden toasts close without fading.
    self.ui_toast_retain_closed(hidden, false)
    self.ui_toast_build(paused)
}

fn ui_core_t.ui_toast_build(*self, bool open):void {
    var t = &self.theme
    var safe = self.ctx.window_state.insets
    var own = self.ctx.toast_insets
    var bar = self.ctx.window_state.title_bar_insets.height
    var size = self.logical_size()
    var window = size[0]
    var height = size[1]
    var narrow = window < (UI_TOAST_NARROW as f32)
    var position = self.ctx.toast_position
    var margin = UI_TOAST_MARGIN as f32
    // The safe area, a title bar and the app's own bars overlap at an edge: the deepest counts.
    var padding = edges_t{left: safe.left, top: safe.top, right: safe.right, bottom: safe.bottom}
    if bar > padding.top { padding.top = bar }
    if own.left > padding.left { padding.left = own.left }
    if own.top > padding.top { padding.top = own.top }
    if own.right > padding.right { padding.right = own.right }
    if own.bottom > padding.bottom { padding.bottom = own.bottom }
    padding.left += margin
    padding.top += margin
    padding.right += margin
    padding.bottom += margin
    var inner_w = window - padding.left - padding.right
    if inner_w < 0.0 { inner_w = 0.0 }
    var inner_h = height - padding.top - padding.bottom
    if inner_h < 0.0 { inner_h = 0.0 }
    var width = inner_w
    if !narrow {
        width = t.wider(UI_TOAST_WIDTH as f32)
        if width > inner_w { width = inner_w }
    }
    var left = inner_w - width
    if position == TOAST_TOP_LEFT || position == TOAST_BOTTOM_LEFT {
        left = 0.0
    } else if position == TOAST_TOP_CENTER || position == TOAST_BOTTOM_CENTER {
        left = (inner_w - width) / 2.0
    }
    var top = position == TOAST_TOP_LEFT || position == TOAST_TOP_CENTER || position == TOAST_TOP_RIGHT
    var n = self.ctx.toasts.len()
    // From the newest: how many are in front of each, and how tall those are together. Closed, all
    // are as tall as the newest one that has been measured.
    var front = 0.0 as f32
    var i = n - 1
    for i >= 0 {
        var e = &self.ctx.toasts[i]
        if !e.closing && e.natural > 0.0 {
            front = e.natural
            break
        }
        i -= 1
    }
    var depth = 0
    var before = 0.0 as f32
    i = n - 1
    for i >= 0 {
        var e = &self.ctx.toasts[i]
        i -= 1
        if e.closing { continue }
        var behind = depth
        if behind > UI_TOAST_VISIBLE - 1 { behind = UI_TOAST_VISIBLE - 1 }
        if open {
            e.offset = before
            e.height = e.natural
            e.inset = 0.0
        } else {
            e.offset = (behind as f32) * (UI_TOAST_PEEK as f32)
            e.height = front
            e.inset = (behind as f32) * (UI_TOAST_INSET as f32)
        }
        e.shows = depth < UI_TOAST_VISIBLE
        e.leads = open || depth == 0
        depth += 1
        before += e.natural + t.spacing
    }
    var viewport = style_stack().with_padding_edges(padding)
    var reveal = UI_TOAST_REVEAL as f32
    self.float_layer_begin(ui_overlay_place(place_fill()), viewport, false)
    // Oldest first, so that newer ones lie over them.
    i = 0
    for i < n {
        var e = &self.ctx.toasts[i]
        var at = i
        i += 1
        var show = !e.closing && e.shows
        var target = 0.0 as f32
        if show { target = 1.0 }
        var shown = self.animate_slower_effect(e.id, 0, target, reveal, MOTION_EFFECT_POPUP)
        e.opacity = shown
        if shown <= 0.0 && !show { continue }
        var measured = e.natural > 0.0
        // Before it is measured it is not seen, and waits outside the edge to come in.
        var offset = e.offset
        var tall = e.height
        if !measured {
            offset = -(UI_TOAST_ENTER as f32)
            tall = 0.0
        }
        offset = self.animate_length_effect(e.id, 1, offset, reveal, MOTION_EFFECT_POPUP)
        var inset = self.animate_length_effect(e.id, 3, e.inset, reveal, MOTION_EFFECT_POPUP)
        if measured { tall = self.animate_length_effect(e.id, 2, tall, reveal, MOTION_EFFECT_POPUP) }
        var leads = 0.0 as f32
        if e.leads { leads = 1.0 }
        var content = self.animate_slower_effect(e.id, 4, leads, reveal, MOTION_EFFECT_POPUP)
        var y = inner_h - offset - tall
        if top { y = offset }
        var opacity = 0.0 as f32
        if measured { opacity = shown }
        self.ui_toast_card(at, render.rect_new(left + inset, y, width - 2.0 * inset, tall), opacity, content)
    }
    self.float_layer_end()
    self.ui_toast_retain_closed(0, true)
}

fn ui_core_t.ui_toast_card(*self, int at, render.rect_t card, f32 opacity, f32 content):void {
    var t = &self.theme
    var x = card.x
    var y = card.y
    var w = card.w
    var h = card.h
    var e = &self.ctx.toasts[at]
    var id = e.id
    // A box of the height the stack gives it; the content keeps its own, and shows only while the
    // toast leads or the stack is open.
    var style = style_stack().w_px(w).h_px(h).bg(t.surface).border(1.0, t.border).rounded(t.radius_lg).with_shadow(16.0, 4.0, t.shadow).with_opacity(opacity)
    style.offset_x = x
    style.offset_y = y
    var node = self.open_box(&style, false)
    self.widget_add(id, node)
    var inside = ui_core_with_str(id, 'content')
    var measured = self.ctx.full_rect_of(inside)
    if measured[0] { e.natural = measured[1].h }
    var input = &self.ctx.input
    var full = self.ctx.full_rect_of(id)
    var over = full[0] && input.has_pointer && full[1].contains(input.pointer_x, input.pointer_y)
    var focused = e.focused(self.ctx.focus.focus_set, self.ctx.focus.focus)
    var inner = style_row().w_px(w).items_center().p(t.spacing * 1.5).with_gap(t.spacing * 1.5).with_opacity(content)
    var content_node = self.open_box(&inner, false)
    self.widget_add(inside, content_node)
    var within_widgets = self.widgets.len()
    var within_stops = self.focusables.len()
    var has_icon = e.has_icon
    var icon = e.icon
    if !has_icon && e.tone != TONE_NEUTRAL {
        has_icon = true
        icon = icon_named(ui_tone_icon(e.tone))
    }
    var title_start = self.text_mark()
    if e.title.len() > 0 { self.write_bytes(&e.title[0] as anyptr, e.title.len()) }
    var title = ui_core_range_t{start: title_start, end: self.text_mark()}
    var has_description = e.description.len() > 0
    var description = ui_core_range_t{}
    if has_description {
        var d = self.text_mark()
        self.write_bytes(&e.description[0] as anyptr, e.description.len())
        description = ui_core_range_t{start: d, end: self.text_mark()}
    }
    var has_action = e.has_action
    var action = e.action
    var label = ui_core_range_t{}
    if has_action {
        var a = self.text_mark()
        if e.action_label.len() > 0 { self.write_bytes(&e.action_label[0] as anyptr, e.action_label.len()) }
        label = ui_core_range_t{start: a, end: self.text_mark()}
    }
    var fg = self.tone_colors(e.tone)[1]
    e.has_action_button = false
    e.has_close_button = false
    var closing = false
    self.nested_enter(id)
    if has_icon { self.icon_slot(&icon, t.font_size + 2.0, fg) }
    var column = style_column().w_fill().with_gap(2.0)
    self.open_box(&column, false)
    self.text_from(title).show()
    if has_description { self.text_from(description).text_sm().muted().show() }
    self.tree.close()
    var action_button = 0 as u64
    if has_action {
        var enabled = self.ctx.actions.enabled(action)
        var button = ui_core_button_t{ui: self, state: button_state_new(), text: label}
        button.state.size = UI_SIZE_SMALL
        var response = button.disabled(!enabled).response()
        action_button = response.id
        if response.clicked {
            self.ctx.actions.trigger(action)
            closing = true
        }
    }
    self.nested_leave()
    self.tree.close()
    // The close button sits on the corner, and shows while the pointer or focus is on the toast.
    var leads = content >= 0.5
    var shown = 0.0 as f32
    if leads && (over || focused) { shown = 1.0 }
    var reveal = self.animate(id, 5, shown)
    var close_side = UI_TOAST_CLOSE as f32
    var corner = style_default().with_opacity(reveal)
    corner.offset_x = w - close_side + (UI_TOAST_CLOSE_OUT as f32)
    corner.offset_y = -(UI_TOAST_CLOSE_OUT as f32)
    self.open_box(&corner, false)
    // A small round button of its own: a regular one would be too heavy on a corner. An id of its
    // own keeps it apart from the action button, with or without an action.
    var close = ui_core_with_str(id, 'close')
    var response = self.respond(close, !self.disabled)
    var focus = self.take_focus(close, keyset_activate())
    var hovered = 0.0 as f32
    if response.hovered { hovered = 1.0 }
    var hover = self.animate(close, 0, hovered)
    var round = style_row().w_px(close_side).h_px(close_side).center().rounded(close_side / 2.0).bg(t.surface).border(1.0, t.border.mix(t.border_strong, hover)).focus_ring(*t, focus[1])
    var button = self.open_box(&round, false)
    self.interactive(close, button)
    e = &self.ctx.toasts[at]
    if leads && !e.closing && !closing { self.ctx.reveal_on_focus.push(ui_reveal_gate_t{id: close, node: node}) }
    self.icon_leaf(icons.ICON_CLOSE, 10.0, t.muted_foreground.mix(t.foreground, hover))
    self.tree.close()
    var name = self.push_text(self.locale.close)
    var close_access = self.describe(close, button, ACCESS_ROLE_BUTTON)
    close_access.label = name
    if response.clicked || self.activated(focus[0]) { closing = true }
    self.tree.close()
    self.tree.close()
    if !leads {
        // Behind another toast: nothing in it can be pointed at or focused.
        frame_vec_truncate(&self.widgets, within_widgets)
        frame_vec_truncate(&self.focusables, within_stops)
    }
    e = &self.ctx.toasts[at]
    if has_action {
        e.has_action_button = true
        e.action_button = action_button
    }
    e.has_close_button = true
    e.close_button = close
    if closing { e.closing = true }
    var access = self.describe(id, node, ACCESS_ROLE_STATUS)
    access.label = title
    if has_description { access.description = description }
    access.has_live = true
    access.live = ACCESS_LIVE_POLITE
    if e.tone == TONE_DANGER { access.live = ACCESS_LIVE_ASSERTIVE }
}
