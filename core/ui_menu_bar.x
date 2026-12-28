mod core

// Port of crates/cpui/src/ui/menu_bar.rs: Ui::menu_bar (MenuBar) and Ui::menu (Menu), the
// in-window menu bar. The bar keeps which menu is open and the title under the pointer as a Ui
// local (BarState); the scope its menus share while it is declared (Ui::menu_bar, BarScope) is in
// ui_core_t.popup.
//
// As elsewhere, children(f) is a begin / end pair; Menu::children(fn) returns whether it is open.

// BarState: the open menu, and the title under the pointer last pass; switching happens only when
// it moves to another.
pub type ui_menu_bar_state_t = struct {
    bool has_open
    int open
    bool has_hovered
    int hovered
}

// BarScope: the menus declared so far, the menu open at the end of this pass, the titles under
// the pointer last pass and this one, the disabled ones, and whether an open submenu handled Left
// or Right this pass.
pub type ui_menu_bar_scope_t = struct {
    int index
    bool has_open
    int open
    bool has_hovered_before
    int hovered_before
    bool has_hovered
    int hovered
    u64 disabled
    bool left_consumed
    bool right_consumed
}

// A menu bar made by Ui::menu_bar.
pub type ui_menu_bar_t = struct {
    ptr<ui_core_t> ui
}

// Ui::menu_bar: a full-width menu bar, usually the first row; its menus are declared with
// Ui::menu. Clicking a title opens its menu. While one is open, hovering another title switches
// to it, and Left and Right move between menus, passing over disabled ones. Choosing an item,
// Escape or an outside press closes it. A focused title opens with Space, Enter or Down.
pub fn ui_core_t.menu_bar(*self):ui_menu_bar_t {
    return ui_menu_bar_t{ui: self}
}

// What MenuBar::children keeps across `f`.
pub type ui_menu_bar_frame_t = struct {
    u64 id
    ui_menu_bar_state_t state
    ui_menu_bar_scope_t scope
    bool has_outer
    ui_menu_bar_scope_t outer
}

// MenuBar::children up to `f`: declare its menus with ui.menu(..), then ui.menu_bar_end(&bar).
pub fn ui_menu_bar_t.begin(self):ui_menu_bar_frame_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_CONTAINER)
    var state = ui.local(id, ui_menu_bar_state_t{})
    if state.has_open {
        ui.ctx.claim_keys(input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT))
    }
    var node = ui.open_plain(style_column().w_fill().bg(ui.theme.background))
    ui.describe(id, node, ACCESS_ROLE_MENU_BAR)
    ui.open_plain(style_row().w_fill().with_gap(2.0).px(4.0).py(2.0))
    var scope = ui_menu_bar_scope_t{has_open: state.has_open, open: state.open, has_hovered_before: state.has_hovered, hovered_before: state.hovered}
    var bar = ui_menu_bar_frame_t{id: id, state: state, scope: scope, has_outer: ui.popup.has_menu_bar, outer: ui.popup.menu_bar}
    ui.popup.has_menu_bar = true
    ui.popup.menu_bar = scope
    ui.nested_enter(id)
    return bar
}

// MenuBar::children after `f`.
pub fn ui_core_t.menu_bar_end(*self, ptr<ui_menu_bar_frame_t> bar):void {
    self.nested_leave()
    var scope = bar.scope
    if self.popup.has_menu_bar { scope = self.popup.menu_bar }
    self.popup.has_menu_bar = bar.has_outer
    self.popup.menu_bar = bar.outer
    self.tree.close()
    var line = style_default().w_fill().h_px(1.0).bg(self.theme.border)
    self.leaf(line, 0.0, 0.0, ui_core_content_rule())
    self.tree.close()
    // Left and Right cycle top-level menus unless a submenu handled them.
    if bar.state.has_open && scope.has_open {
        var open = scope.open
        var count = scope.index
        var keys = self.ctx.input.widget_keys()
        var i = 0
        for i < keys.len() {
            var k = keys[i]
            if k == KEY_LEFT && !scope.left_consumed {
                open = ui_menu_bar_next(open, count, true, scope.disabled)
            } else if k == KEY_RIGHT && !scope.right_consumed {
                open = ui_menu_bar_next(open, count, false, scope.disabled)
            }
            i += 1
        }
        scope.open = open
    }
    var next_open = -1
    if scope.has_open { next_open = ui_menu_bar_finish_open(scope.open, scope.index) }
    var was = -1
    if bar.state.has_open { was = bar.state.open }
    if next_open != was { self.ctx.focus.settle = true }
    var kept = self.local_mut(bar.id, ui_menu_bar_state_t{})
    *kept = ui_menu_bar_state_t{has_open: next_open >= 0, open: next_open, has_hovered: scope.has_hovered, hovered: scope.hovered}
}

// MenuBar::children: places the menu bar with the menus declared by `body`.
pub fn ui_menu_bar_t.children(self, fn(ptr<ui_core_t>):void body):void {
    var ui = self.ui
    var bar = self.begin()
    body(ui)
    ui.menu_bar_end(&bar)
}

// A menu in a menu bar, made by Ui::menu.
pub type ui_menu_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t title
}

// Ui::menu: a menu in the current menu bar; its items are declared with Ui::menu_item,
// Ui::menu_separator and Ui::menu_label.
pub fn ui_core_t.menu(*self, string title):ui_menu_t {
    return ui_menu_t{ui: self, title: self.push_text(title)}
}

// What Menu::children keeps across `f`.
pub type ui_menu_children_t = struct {
    ui_menu_panel_t panel
    ui_inert_t inert
    ui_menu_bar_scope_t scope
    bool has_outer
    ui_menu_bar_scope_t outer
    bool in_bar
    bool open
    bool shown
}

// Menu::children up to `f`: places the title; when .shown, declare the items, then
// ui.menu_end(&menu).
pub fn ui_menu_t.begin(self):ui_menu_children_t {
    var ui = self.ui
    var m = ui_menu_children_t{}
    // `Ui::menu` belongs inside `MenuBar::children`.
    if !ui.popup.has_menu_bar { return m }
    m.in_bar = true
    var scope = ui.popup.menu_bar
    var index = scope.index
    scope.index += 1
    var id = ui.next_id(UI_KIND_BUTTON)
    var disabled = ui.disabled
    if disabled && index < 64 { scope.disabled = scope.disabled | ((1 as u64) << (index as u64)) }
    var response = ui.respond(id, !ui.disabled)
    var keys = input_keyset_of(KEY_SPACE) | input_keyset_of(KEY_ENTER) | input_keyset_of(KEY_DOWN)
    var taken = ui.take_focus(id, keys)
    var focused = taken[0]
    var ring = taken[1]
    var down = focused && ui_menu_has_key(ui.ctx.input.widget_keys(), KEY_DOWN)
    var was_open = scope.has_open && scope.open == index
    // Not while the button is held: a click on another title would switch to it, then close it.
    var entered = response.hovered && !ui.ctx.input.down && !(scope.has_hovered_before && scope.hovered_before == index)
    if response.hovered {
        scope.has_hovered = true
        scope.hovered = index
    }
    if response.clicked || ui.activated(focused) {
        scope.has_open = !was_open
        if !was_open { scope.open = index }
    } else if down || (entered && scope.has_open) {
        scope.has_open = true
        scope.open = index
    }
    var open = scope.has_open && scope.open == index
    var lit_target = 0.0 as f32
    if response.hovered { lit_target = 1.0 }
    if open { lit_target = 1.0 }
    var lit = ui.animate(id, 0, lit_target)
    var style = style_row().h_px(ui.theme.control_height_sm).px(ui_data_item_padding()).rounded(ui.theme.radius_sm).bg(ui.theme.muted.alpha(lit))
    style = style.focus_ring(ui.theme, ring)
    style = style.dimmed(ui.theme, disabled)
    var node = ui.open_plain(style)
    ui.interactive(id, node)
    ui.nested_enter(id)
    ui.text_leaf_range(self.title, ui.theme.font_size, ui.theme.foreground, false)
    ui.nested_leave()
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_MENU_ITEM)
    access.label = self.title
    access.has_expanded = true
    access.expanded = open
    access.disabled = disabled
    // Distinct ids per menu keep focus and hover from carrying to another menu.
    ui.nested_enter(id)
    if open {
        var panel = ui.peek_id(UI_KIND_OVERLAY)
        // A click handles the own title; another title closes this menu and opens on release.
        if !response.clicked && ui.dismissed(panel, response.last_rect) {
            scope.has_open = false
            open = false
            // No press means Escape: focus returns to the title.
            if !ui.ctx.input.pressed {
                ui.ctx.focus.focus_set = true
                ui.ctx.focus.focus = id
                ui.ctx.focus.focus_visible = true
            }
        }
    }
    m.open = open
    // Another menu taking its place replaces it at once; closing the bar fades it out.
    var shown = 0.0 as f32
    if open || !scope.has_open { shown = ui.float_shown(id, open) }
    m.scope = scope
    if shown <= 0.0 { return m }
    m.shown = true
    if open { ui.ctx.claim_keys(input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN)) }
    var place = place_below(response.last_rect).following(response.id)
    var panel_style = ui.menu_panel_style().min_w(UI_MENU_MIN_WIDTH as f32).with_opacity(shown)
    // ui.menu_bar.take(): the items are no menus of the bar.
    m.has_outer = ui.popup.has_menu_bar
    m.outer = ui.popup.menu_bar
    ui.popup.has_menu_bar = false
    m.inert = ui.inert_begin(open)
    m.panel = ui.menu_panel_begin(place, panel_style, ACCESS_ROLE_MENU)
    return m
}

// Menu::children after `f`: whether the menu is open.
pub fn ui_core_t.menu_end(*self, ptr<ui_menu_children_t> m):bool {
    if !m.in_bar { return false }
    var result = false
    if m.shown {
        var outcome = self.menu_panel_end(&m.panel)
        self.inert_end(&m.inert)
        self.popup.has_menu_bar = m.has_outer
        self.popup.menu_bar = m.outer
        if m.open {
            m.scope.left_consumed = m.scope.left_consumed || outcome.left_consumed
            m.scope.right_consumed = m.scope.right_consumed || outcome.right_consumed
            if outcome.chosen {
                m.scope.has_open = false
                self.ctx.focus.focus_set = false
                self.ctx.focus.focus = 0
            }
            result = true
        }
    }
    self.nested_leave()
    self.popup.has_menu_bar = true
    self.popup.menu_bar = m.scope
    return result
}

// Menu::children: places the title; `body` declares the items while open, and while it fades
// out. Returns whether it is open.
pub fn ui_menu_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var m = self.begin()
    if m.shown { body(ui) }
    return ui.menu_end(&m)
}
