mod core

import cpui.render as render

// Port of the popovers of crates/cpui/src/ui/popup.rs: Ui::popover (Popover), Ui::close_popover,
// Ui::hover_card (HoverCard with its HoverCardState) and Ui::reveal (Reveal, restore_focus), with
// ui.rs's Ui::focus as the private ui_reveal_focus.
//
// As in ui_dialog.x, each children(f) is a begin / end pair with the state between them in the
// returned scope; children(fn) wraps them and returns whether the popup is open (Rust's
// Option<R>.is_some()).

// ---------------------------------------------------------------------------
// Popover
// ---------------------------------------------------------------------------

// A popover being declared, created by Ui::popover.
pub type ui_popover_t = struct {
    ptr<ui_core_t> ui
    ui_core_response_t trigger
    sizing_t width
    int side_value
    int align_value
    bool has_width
}

// Ui::popover: a panel beside `trigger`, which a click on it opens and closes. Escape, a press
// outside, or choosing a menu item in it closes it.
pub fn ui_core_t.popover(*self, ui_core_response_t trigger):ui_popover_t {
    return ui_popover_t{ui: self, trigger: trigger, side_value: SIDE_BOTTOM, align_value: ALIGN_START}
}

// Ui::close_popover: closes the popover being declared, from inside it.
pub fn ui_core_t.close_popover(*self):void {
    if self.popup.has_popover { self.popup_remove(self.popup.popover) }
}

// The side of the trigger it opens on, below by default; without room there, the opposite one.
pub fn ui_popover_t.side(self, int side):ui_popover_t {
    var p = self
    p.side_value = side
    return p
}

// Where along that side: ALIGN_START (the default), ALIGN_CENTER or ALIGN_END.
pub fn ui_popover_t.align(self, int align):ui_popover_t {
    var p = self
    p.align_value = align
    return p
}

// Its width; by default as wide as its content.
pub fn ui_popover_t.w(self, sizing_t width):ui_popover_t {
    var p = self
    p.width = width
    p.has_width = true
    return p
}

pub fn ui_popover_t.w_px(self, f32 width):ui_popover_t {
    return self.w(sizing_fixed(width))
}

// What Popover::children keeps across `f`.
pub type ui_popover_scope_t = struct {
    ui_inert_t inert
    ui_menu_scope_saved_t scope
    ui_float_layer_t layer
    u64 id
    u64 outer_popover
    bool outer_has_popover
    bool outer_chosen
    bool open
    bool shown
}

// Popover::children up to `f`: when .shown, declare the content, then ui.popover_end(&scope).
pub fn ui_popover_t.begin(self):ui_popover_scope_t {
    var ui = self.ui
    var id = self.trigger.id
    var clicked = self.trigger.clicked
    var s = ui_popover_scope_t{id: id}
    var toggled = ui.popup_toggle(id, clicked)
    s.open = toggled[0] && (clicked || !ui.popup_dismissed(id, self.trigger.last_rect))
    var shown = ui.float_shown(ui_core_with_str(id, 'popover'), s.open)
    if shown <= 0.0 { return s }
    s.shown = true
    // Room for a short form: more inside and between its parts than a menu has.
    var spacing = ui.theme.spacing
    var style = ui.panel_style(spacing * 2.0).with_gap(spacing * 1.5).with_opacity(shown)
    if self.has_width { style = style.w(self.width) }
    s.outer_has_popover = ui.popup.has_popover
    s.outer_popover = ui.popup.popover
    s.outer_chosen = ui.popup.chosen
    ui.popup.has_popover = true
    ui.popup.popover = id
    ui.popup.chosen = false
    var place = place_anchored(self.trigger.last_rect, self.side_value, self.align_value).following(id)
    // Menu items in it can open submenus.
    var panel = ui.peek_id(UI_KIND_OVERLAY)
    s.inert = ui.inert_begin(s.open)
    s.scope = ui.menu_scope_begin(panel)
    s.layer = ui.menu_body_begin(panel, place, style)
    return s
}

// Popover::children after `f`: whether it is open.
pub fn ui_core_t.popover_end(*self, ptr<ui_popover_scope_t> s):bool {
    if !s.shown { return false }
    self.menu_body_end()
    self.menu_scope_end(&s.scope)
    self.inert_end(&s.inert)
    if self.popup.chosen && s.open { self.popup_remove(s.id) }
    self.popup.has_popover = s.outer_has_popover
    self.popup.popover = s.outer_popover
    self.popup.chosen = s.outer_chosen
    if !s.open { return false }
    self.describe(s.layer.id, s.layer.node, ACCESS_ROLE_GROUP)
    return true
}

// Popover::children: declares the content with `body` while shown; returns whether it is open.
pub fn ui_popover_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.popover_end(&s)
}

// Popover::children_with_viewport: as children, with the visible part of its scrolling body.
pub fn ui_popover_t.children_with_viewport(self, fn(ptr<ui_core_t>, bool, render.rect_t):void body):bool {
    var ui = self.ui
    var owner = ui_core_with_str(self.trigger.id, 'popover')
    var s = self.begin()
    if s.shown {
        var viewport = ui.read_scroll_viewport(ui.parent, owner)
        body(ui, viewport[0], viewport[1])
    }
    return ui.popover_end(&s)
}

// ---------------------------------------------------------------------------
// Reveal
// ---------------------------------------------------------------------------

// A subtree that fades in and out, created by Ui::reveal.
pub type ui_reveal_t = struct {
    ptr<ui_core_t> ui
    u64 id
    u64 restore
    bool open
    bool has_restore
}

// Ui::reveal: content shown while `open`, which fades in and out. While it fades out it takes no
// input or focus and is not told to assistive technology.
pub fn ui_core_t.reveal(*self, string key, bool open):ui_reveal_t {
    var id = ui_core_with_str(ui_core_with_str(self.parent, 'reveal'), key)
    return ui_reveal_t{ui: self, id: id, open: open}
}

// Reveal::restore_focus: when it closes with focus inside, focus goes to `trigger`.
pub fn ui_reveal_t.restore_focus(self, ui_core_response_t trigger):ui_reveal_t {
    var r = self
    r.restore = trigger.id
    r.has_restore = true
    return r
}

// What Reveal::children keeps across `f`.
pub type ui_reveal_scope_t = struct {
    ui_inert_t inert
    u64 restore
    f32 shown
    bool has_restore
    bool open
    bool visible
}

// Reveal::children up to `f`: when .visible, declare the content, faded by .shown, then
// ui.reveal_end(&scope).
pub fn ui_reveal_t.begin(self):ui_reveal_scope_t {
    var ui = self.ui
    var s = ui_reveal_scope_t{restore: self.restore, has_restore: self.has_restore, open: self.open}
    s.shown = ui.fade_effect(self.id, 0, self.open, 1.0, MOTION_EFFECT_POPUP)
    if s.shown <= 0.0 { return s }
    s.visible = true
    s.inert = ui.inert_begin(self.open)
    return s
}

// Reveal::children after `f`: whether it is open.
pub fn ui_core_t.reveal_end(*self, ptr<ui_reveal_scope_t> s):bool {
    if !s.visible { return false }
    var focus_cleared = self.inert_end(&s.inert)
    if s.open { return true }
    if focus_cleared && s.has_restore { self.ui_reveal_focus(s.restore) }
    return false
}

// Reveal::children: `body` gets how far it is shown, from 0 to 1.
pub fn ui_reveal_t.children(self, fn(ptr<ui_core_t>, f32):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.visible { body(ui, s.shown) }
    return ui.reveal_end(&s)
}

// Ui::focus (ui.rs): focuses the widget `id` (this or the previous pass), unless inert.
fn ui_core_t.ui_reveal_focus(*self, u64 id):void {
    if !self.inert { self.ctx.request_widget_focus(id) }
}

// ---------------------------------------------------------------------------
// HoverCard
// ---------------------------------------------------------------------------

// A hover card being declared, created by Ui::hover_card.
pub type ui_hover_card_t = struct {
    ptr<ui_core_t> ui
    ui_core_response_t trigger
    sizing_t width
    int side_value
    int align_value
    bool has_width
}

// HoverCardState, kept by Ui::local under the card's id.
pub type ui_hover_card_state_t = struct {
    f64 left
    bool has_left
    bool dismissed
    bool focused
}

// Ui::hover_card: a card beside `trigger` that opens once the pointer rests on it, or when the
// keyboard focuses it, and stays while the pointer moves into it. Escape or a press outside
// closes it until the pointer and focus leave.
pub fn ui_core_t.hover_card(*self, ui_core_response_t trigger):ui_hover_card_t {
    return ui_hover_card_t{ui: self, trigger: trigger, side_value: SIDE_BOTTOM, align_value: ALIGN_START}
}

pub fn ui_hover_card_t.side(self, int side):ui_hover_card_t {
    var h = self
    h.side_value = side
    return h
}

pub fn ui_hover_card_t.align(self, int align):ui_hover_card_t {
    var h = self
    h.align_value = align
    return h
}

pub fn ui_hover_card_t.w(self, sizing_t width):ui_hover_card_t {
    var h = self
    h.width = width
    h.has_width = true
    return h
}

pub fn ui_hover_card_t.w_px(self, f32 width):ui_hover_card_t {
    return self.w(sizing_fixed(width))
}

// What HoverCard::children keeps across `f`.
pub type ui_hover_card_scope_t = struct {
    ui_hover_card_state_t state
    ui_inert_t inert
    ui_float_layer_t layer
    u64 id
    int widgets
    bool open
    bool shown
}

// HoverCard::children up to `f`: when .shown, declare the content, then
// ui.hover_card_end(&scope).
pub fn ui_hover_card_t.begin(self):ui_hover_card_scope_t {
    var ui = self.ui
    var trigger = &self.trigger
    var id = ui_core_with_str(trigger.id, 'hover card')
    var s = ui_hover_card_scope_t{id: id}
    var panel = ui.peek_id(UI_KIND_OVERLAY)
    var state = ui.local(id, ui_hover_card_state_t{})
    var open = ui.popup_is_open(id)
    if open && ui.dismissed(panel, trigger.last_rect) {
        open = false
        state.dismissed = true
        // Escape from the card returns focus to the trigger.
        if state.focused {
            ui.ctx.focus.focus_set = true
            ui.ctx.focus.focus = trigger.id
        }
    }
    var ctx = &ui.ctx
    var now = 0.0 as f64
    if ctx.has_last_time { now = ctx.last_time }
    var on_trigger = trigger.hovered
    var on_card = open && !ctx.input.touch && ctx.pointer_inside(panel)
    var keyboard = ctx.has_focus(trigger.id) && ctx.focus.focus_visible
    if !on_trigger && !on_card && !keyboard { state.dismissed = false }
    if open {
        if on_trigger || on_card || keyboard || state.focused {
            state.has_left = false
            state.left = 0.0
        } else {
            if !state.has_left {
                state.has_left = true
                state.left = now
            }
            var at = state.left + (UI_HOVER_CARD_CLOSE as f64)
            if now < at { ctx.wake_at(at) }
            open = now < at
        }
    } else if state.dismissed {
        open = false
    } else if keyboard {
        open = true
    } else if on_trigger && !ctx.input.down && ctx.has_hot_since {
        var at = ctx.hot_since + (UI_HOVER_CARD_OPEN as f64)
        if now < at { ctx.wake_at(at) }
        open = now >= at
    }
    if open {
        ui.popup_insert(id)
    } else {
        ui.popup_remove(id)
        state = ui_hover_card_state_t{dismissed: state.dismissed}
    }
    s.open = open
    var shown = ui.float_shown(id, open)
    if shown <= 0.0 {
        var kept = ui.local_mut(id, ui_hover_card_state_t{})
        *kept = state
        return s
    }
    s.shown = true
    s.state = state
    var spacing = ui.theme.spacing
    var style = ui.panel_style(spacing * 2.0).with_gap(spacing).with_opacity(shown)
    if self.has_width { style = style.w(self.width) }
    var place = place_anchored(trigger.last_rect, self.side_value, self.align_value).following(trigger.id)
    s.widgets = ui.widgets.len()
    s.inert = ui.inert_begin(open)
    s.layer = ui.panel_layer_begin(place, style, layout_float_gap())
    return s
}

// HoverCard::children after `f`: whether it is open.
pub fn ui_core_t.hover_card_end(*self, ptr<ui_hover_card_scope_t> s):bool {
    if !s.shown { return false }
    self.panel_layer_end()
    self.inert_end(&s.inert)
    if s.open {
        var focus = ui_core_opt_id_t{has: self.ctx.focus.focus_set, id: self.ctx.focus.focus}
        s.state.focused = self.within(s.layer.id, s.widgets, focus) && self.ctx.focus.focus_visible
    }
    var kept = self.local_mut(s.id, ui_hover_card_state_t{})
    *kept = s.state
    if !s.open { return false }
    self.describe(s.layer.id, s.layer.node, ACCESS_ROLE_GROUP)
    return true
}

// HoverCard::children: returns whether the card is open.
pub fn ui_hover_card_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.hover_card_end(&s)
}

// HoverCard::children_with_viewport: as children, with the visible part of its scrolling body.
pub fn ui_hover_card_t.children_with_viewport(self, fn(ptr<ui_core_t>, bool, render.rect_t):void body):bool {
    var ui = self.ui
    var owner = ui_core_with_str(self.trigger.id, 'hover card')
    var s = self.begin()
    if s.shown {
        var viewport = ui.read_scroll_viewport(ui.parent, owner)
        body(ui, viewport[0], viewport[1])
    }
    return ui.hover_card_end(&s)
}
