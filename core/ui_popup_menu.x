mod core

import cpui.render as render

// Port of the menus of crates/cpui/src/ui/popup.rs: Ui::dropdown_menu (DropdownMenu) and
// Ui::context_menu (ContextMenu), on the menu panel of core/ui_menu.x. Context::menus (where a
// context menu opened and the pass it was last declared in) and Context::context_menu_targets
// are in ui_core_t.popup.
//
// As elsewhere, children(f) is a begin / end pair; children(fn) returns whether it is open.

// Context::menus: a context menu open for `id`, opened at (x, y).
pub type ui_context_menu_entry_t = struct {
    u64 id
    u64 seen
    f32 x
    f32 y
}

// The point a context menu keeps while it fades out (Ui::local under its key).
pub type ui_context_menu_at_t = struct {
    f32 x
    f32 y
}

fn ui_core_t.ui_context_menu_find(*self, u64 id):int {
    var i = 0
    var n = self.popup.menus.len()
    for i < n {
        if self.popup.menus[i].id == id { return i }
        i += 1
    }
    return -1
}

// ctx.menus.remove(&id)
fn ui_core_t.ui_context_menu_remove(*self, u64 id):void {
    var at = self.ui_context_menu_find(id)
    if at < 0 { return }
    var last = self.popup.menus.len() - 1
    if at != last { self.popup.menus[at] = self.popup.menus[last] }
    frame_vec_truncate(&self.popup.menus, last)
}

// ---------------------------------------------------------------------------
// DropdownMenu
// ---------------------------------------------------------------------------

// A dropdown menu being declared, created by Ui::dropdown_menu.
pub type ui_dropdown_menu_t = struct {
    ptr<ui_core_t> ui
    ui_core_response_t trigger
    int side_value
    int align_value
}

// Ui::dropdown_menu: a menu below `trigger`, which a click on it opens and closes. Choosing an
// item or Escape closes it and returns focus to the trigger; the arrows move between items.
pub fn ui_core_t.dropdown_menu(*self, ui_core_response_t trigger):ui_dropdown_menu_t {
    return ui_dropdown_menu_t{ui: self, trigger: trigger, side_value: SIDE_BOTTOM, align_value: ALIGN_START}
}

pub fn ui_dropdown_menu_t.side(self, int side):ui_dropdown_menu_t {
    var d = self
    d.side_value = side
    return d
}

pub fn ui_dropdown_menu_t.align(self, int align):ui_dropdown_menu_t {
    var d = self
    d.align_value = align
    return d
}

// What DropdownMenu::children and ContextMenu::children keep across `f`.
pub type ui_menu_popup_scope_t = struct {
    ui_menu_panel_t panel
    ui_inert_t inert
    u64 id
    bool open
    bool shown
}

// DropdownMenu::children up to `f`: when .shown, declare its items, then
// ui.dropdown_menu_end(&scope).
pub fn ui_dropdown_menu_t.begin(self):ui_menu_popup_scope_t {
    var ui = self.ui
    var id = self.trigger.id
    var anchor = self.trigger.last_rect
    var s = ui_menu_popup_scope_t{id: id}
    var toggle = ui.menu_toggle(self.trigger, false)
    var open = ui.popup_toggle(id, toggle)[0]
    if open {
        ui.ctx.claim_keys(input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN))
        open = toggle || !ui.popup_dismissed(id, anchor)
    }
    s.open = open
    var shown = ui.float_shown(ui_core_with_str(id, 'dropdown menu'), open)
    if shown <= 0.0 { return s }
    s.shown = true
    var place = place_anchored(anchor, self.side_value, self.align_value).following(id)
    var style = ui.menu_panel_style().min_w(UI_MENU_MIN_WIDTH as f32).with_opacity(shown)
    s.inert = ui.inert_begin(open)
    s.panel = ui.menu_panel_begin(place, style, ACCESS_ROLE_MENU)
    return s
}

// DropdownMenu::children after `f`: whether it is open.
pub fn ui_core_t.dropdown_menu_end(*self, ptr<ui_menu_popup_scope_t> s):bool {
    if !s.shown { return false }
    var outcome = self.menu_panel_end(&s.panel)
    self.inert_end(&s.inert)
    if !s.open { return false }
    if outcome.chosen {
        self.popup_remove(s.id)
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = s.id
    }
    return true
}

// DropdownMenu::children: returns whether the menu is open.
pub fn ui_dropdown_menu_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.dropdown_menu_end(&s)
}

// ---------------------------------------------------------------------------
// ContextMenu
// ---------------------------------------------------------------------------

// A context menu being declared, created by Ui::context_menu.
pub type ui_context_menu_t = struct {
    ptr<ui_core_t> ui
    ui_core_response_t target
}

// Ui::context_menu: a menu at the pointer when `target` is right-clicked (or long-pressed).
// Choosing an item, Escape or a press outside closes it.
pub fn ui_core_t.context_menu(*self, ui_core_response_t target):ui_context_menu_t {
    return ui_context_menu_t{ui: self, target: target}
}

// ContextMenu::children up to `f`: when .shown, declare its items, then
// ui.context_menu_end(&scope).
pub fn ui_context_menu_t.begin(self):ui_menu_popup_scope_t {
    var ui = self.ui
    var target = &self.target
    var s = ui_menu_popup_scope_t{id: target.id}
    ui.popup.context_menu_targets.push(target.id)
    var frame = ui.frame
    // Text inside that the click was on opens its own edit menu instead.
    var ctx = &ui.ctx
    var text = ui.popup.has_text_menu && ctx.has_secondary && ctx.secondary == ui.popup.text_menu.target
    var on_target = ctx.has_secondary && ctx.secondary == target.id
    var opening = target.secondary_clicked && !(text && !on_target)
    if opening && ctx.input.has_pointer {
        var x = ctx.input.pointer_x
        var y = ctx.input.pointer_y
        var found = ui.ui_context_menu_find(target.id)
        if found >= 0 {
            ui.popup.menus[found] = ui_context_menu_entry_t{id: target.id, seen: frame, x: x, y: y}
        } else {
            ui.popup.menus.push(ui_context_menu_entry_t{id: target.id, seen: frame, x: x, y: y})
        }
    }
    var key = ui_core_with_str(target.id, 'context menu')
    // Kept while it fades out, where it was.
    var open = false
    var at = ui.ui_context_menu_find(target.id)
    if at >= 0 {
        ui.popup.menus[at].seen = frame
        open = true
        var kept = ui.local_mut(key, ui_context_menu_at_t{x: ui.popup.menus[at].x, y: ui.popup.menus[at].y})
        kept.x = ui.popup.menus[at].x
        kept.y = ui.popup.menus[at].y
    }
    var panel = ui.peek_id(UI_KIND_OVERLAY)
    var outside = render.rect_new(0.0, 0.0, 0.0, 0.0)
    if open && !opening && (ui.ctx.input.secondary || ui.dismissed(panel, outside)) {
        ui.ui_context_menu_remove(target.id)
        open = false
    }
    s.open = open
    var shown = ui.float_shown(key, open)
    if shown <= 0.0 { return s }
    s.shown = true
    if open { ui.ctx.claim_keys(input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN)) }
    var point = ui.local(key, ui_context_menu_at_t{})
    var place = place_at(point.x, point.y).at_pointer()
    var style = ui.menu_panel_style().min_w(UI_MENU_MIN_WIDTH as f32).with_opacity(shown)
    s.inert = ui.inert_begin(open)
    s.panel = ui.menu_panel_begin(place, style, ACCESS_ROLE_MENU)
    return s
}

// ContextMenu::children after `f`: whether it is open.
pub fn ui_core_t.context_menu_end(*self, ptr<ui_menu_popup_scope_t> s):bool {
    if !s.shown { return false }
    var outcome = self.menu_panel_end(&s.panel)
    self.inert_end(&s.inert)
    if !s.open { return false }
    if outcome.chosen {
        self.ui_context_menu_remove(s.id)
        self.ctx.focus.focus_set = false
        self.ctx.focus.focus = 0
    }
    return true
}

// ContextMenu::children: returns whether the menu is open.
pub fn ui_context_menu_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.context_menu_end(&s)
}
