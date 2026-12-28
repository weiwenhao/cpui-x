mod core

import cpui.render as render

// Port of the menu row and panel that crates/cpui/src/ui/menu.rs shares among context menus,
// menu bar menus, popovers and select lists: MenuRow, MenuState, MenuScope, MenuOutcome,
// Ui::menu_panel (menu_panel_begin / menu_panel_end), Ui::menu_body, Ui::menu_scope,
// Ui::menu_hover_acts, Ui::menu_row, check_mark, heading_to_panel and content_rect; with the
// collapsible.rs pieces a row uses (Ui::chevron, Ui::part_of_parent). The menu widgets themselves
// (menu_item, menu_label, menu_separator, submenu) build on these.

// UI_MENU_SHORTCUT_GAP, UI_MENU_CHECK_W/H and UI_MENU_SWITCH_DELAY are in ui_widget_input.menu.x.
// Seconds the pointer may travel through the triangle toward an open submenu's panel before
// another row takes over anyway.
pub const UI_MENU_TRAVEL_LIMIT = 0.6
// collapsible.rs ARROW: width of the arrow of a section title or a submenu row.
pub const UI_MENU_ARROW = 10.0

// menu.rs MenuRow. Option fields are has_* flags.
pub type menu_row_t = struct {
    ui_core_range_t text
    // A second, quieter line under the text.
    ui_core_range_t description
    shortcut_t shortcut
    icon_source_t icon
    // Whether a select option is current; unset for menu items.
    bool has_checked
    bool checked
    // Whether an item that is switched on and off is on; unset for the others.
    bool has_toggled
    bool toggled
    bool has_description
    bool has_icon
    bool has_shortcut
    bool danger
    // The action a click triggers (action.x's ActionKey).
    bool has_action
    u64 action
    // Whether this row opens a submenu, and whether it is currently open.
    bool has_submenu
    bool submenu
}

pub fn menu_row(ui_core_range_t text):menu_row_t {
    return menu_row_t{text: text}
}

// menu.rs MenuState: the submenus of a menu panel, kept between passes. Every unset id or point
// is zero, so that two states compare field by field.
pub type menu_state_t = struct {
    // The row whose submenu is open, and its panel.
    u64 open
    u64 panel
    // The row under the pointer that has already opened or closed a submenu.
    u64 acted
    // The row the moving highlight is on.
    u64 active
    // The last pointer point on the open row: the apex of the triangle whose near edge is the
    // open panel's edge facing the row, through which the pointer may travel to that panel.
    f32 anchor_x
    f32 anchor_y
    // The pointer position last pass, to tell its movement from keyboard focus.
    f32 pointer_x
    f32 pointer_y
    bool has_open
    bool has_panel
    bool has_acted
    bool has_anchor
    bool has_active
    bool has_pointer
}

fn menu_state_eq(ptr<menu_state_t> a, ptr<menu_state_t> b):bool {
    return a.has_open == b.has_open && a.open == b.open && a.has_panel == b.has_panel && a.panel == b.panel && a.has_acted == b.has_acted && a.acted == b.acted && a.has_anchor == b.has_anchor && a.anchor_x == b.anchor_x && a.anchor_y == b.anchor_y && a.has_active == b.has_active && a.active == b.active && a.has_pointer == b.has_pointer && a.pointer_x == b.pointer_x && a.pointer_y == b.pointer_y
}

pub fn menu_state_t.close_open(*self):void {
    self.has_open = false
    self.open = 0
    self.has_panel = false
    self.panel = 0
    self.has_anchor = false
    self.anchor_x = 0.0
    self.anchor_y = 0.0
}

// menu.rs MenuScope: the menu panel being declared.
pub type menu_scope_t = struct {
    menu_state_t state
    // The row under the pointer this pass.
    u64 hovered
    // The row with keyboard focus this pass.
    u64 focused
    bool has_hovered
    bool has_focused
    // Whether a submenu in this panel took Left or Right this pass.
    bool left_consumed
    bool right_consumed
}

// menu.rs MenuOutcome
pub type menu_outcome_t = struct {
    bool chosen
    bool left_consumed
    bool right_consumed
}

// The check at the end of a chosen or switched-on row, in the accent color, a part of the row.
pub fn ui_core_t.check_mark(*self):void {
    self.canvas(sizing_fixed(UI_MENU_CHECK_W as f32), sizing_fixed(UI_MENU_CHECK_H as f32)).paint(fn(ptr<painter_t> p) {
        var c = p.theme().accent
        p.line(1.0, 4.0, 4.0, 7.0, 1.5, c)
        p.line(4.0, 7.0, 9.0, 1.0, 1.5, c)
    })
    self.part_of_parent()
}

// collapsible.rs Ui::part_of_parent: the last widget declared is a part of the one around it,
// which takes its pointer.
pub fn ui_core_t.part_of_parent(*self):void {
    var n = self.widgets.len()
    if n == 0 { return }
    var p = self.passive.len()
    if p > 0 && self.passive[p - 1] == n - 1 { frame_vec_truncate(&self.passive, p - 1) }
    frame_vec_truncate(&self.widgets, n - 1)
}

// collapsible.rs Ui::chevron: an arrowhead `size` wide, pointing right at `angle` 0 and turning
// clockwise with it, in radians.
pub fn ui_core_t.chevron(*self, f32 size, f32 angle):ui_core_response_t {
    var sc = render.sin_cos(angle)
    var sin = sc[0]
    var cos = sc[1]
    var c = size / 2.0
    return self.canvas(sizing_fixed(size), sizing_fixed(size)).paint(fn(ptr<painter_t> p) {
        var color = p.theme().muted_foreground
        p.line(c + (-2.0) * cos - (-4.0) * sin, c + (-2.0) * sin + (-4.0) * cos, c + 2.0 * cos, c + 2.0 * sin, 1.5, color)
        p.line(c + 2.0 * cos, c + 2.0 * sin, c + (-2.0) * cos - 4.0 * sin, c + (-2.0) * sin + 4.0 * cos, 1.5, color)
    })
}

// Whether the pointer at `to`, having moved from `from`, is inside the triangle between the point
// `anchor` on the open row and the near edge of `panel`, and moving toward the panel.
pub fn menu_heading_to_panel(f32 ax, f32 ay, render.rect_t panel, f32 fx, f32 fy, f32 tx, f32 ty):bool {
    if panel.w <= 0.0 || panel.h <= 0.0 { return false }
    // The side the panel was laid out on decides which edge faces the row.
    var right = panel.x + panel.w / 2.0 > ax
    var toward = fx - tx
    if right { toward = tx - fx }
    if toward <= 0.0 { return false }
    var near = panel.right()
    if right { near = panel.x }
    var top_y = panel.y
    var bottom_y = panel.bottom()
    var d1 = menu_cross(ax, ay, near, top_y, tx, ty)
    var d2 = menu_cross(near, top_y, near, bottom_y, tx, ty)
    var d3 = menu_cross(near, bottom_y, ax, ay, tx, ty)
    return (d1 >= 0.0 && d2 >= 0.0 && d3 >= 0.0) || (d1 <= 0.0 && d2 <= 0.0 && d3 <= 0.0)
}

fn menu_cross(f32 ax, f32 ay, f32 bx, f32 by, f32 px, f32 py):f32 {
    return (bx - ax) * (py - ay) - (by - ay) * (px - ax)
}

// The rectangle of `item` relative to `container`, as laid out last pass.
pub fn ui_core_t.menu_content_rect(*self, u64 container, u64 item):(bool, render.rect_t) {
    var outer = self.ctx.rect_at(container)
    if outer < 0 { return (false, render.rect_t{}) }
    var inner = self.ctx.rect_at(item)
    if inner < 0 { return (false, render.rect_t{}) }
    var o = self.ctx.rects[outer].full
    var r = self.ctx.rects[inner].full
    return (true, render.rect_new(r.x - o.x, r.y - o.y, r.w, r.h))
}

// ---------------------------------------------------------------------------
// Ui::menu_scope
// ---------------------------------------------------------------------------

// What Ui::menu_scope keeps across its `f`.
pub type ui_menu_scope_saved_t = struct {
    menu_state_t before
    menu_scope_t outer
    // The kept MenuState (Ui::local_mut((panel, "menu"))).
    ptr<menu_state_t> kept
    u64 panel
    bool had_outer
}

// Ui::menu_scope up to `f`: the submenus of the panel `panel`, kept between passes, become the
// Ui's menu scope.
pub fn ui_core_t.menu_scope_begin(*self, u64 panel):ui_menu_scope_saved_t {
    var saved = ui_menu_scope_saved_t{panel: panel, had_outer: self.popup.has_menu, outer: self.popup.menu}
    saved.kept = self.local_mut_pair(panel, 'menu', menu_state_t{})
    saved.before = *saved.kept
    self.popup.has_menu = true
    self.popup.menu = menu_scope_t{state: saved.before}
    return saved
}

// Ui::menu_scope after `f`: what the submenus did this pass.
pub fn ui_core_t.menu_scope_end(*self, ptr<ui_menu_scope_saved_t> saved):menu_scope_t {
    var scope = self.popup.menu
    self.popup.has_menu = saved.had_outer
    self.popup.menu = saved.outer
    var st = &scope.state
    var before = &saved.before
    // A row acts once each time the pointer comes onto it.
    if st.has_acted && !(scope.has_hovered && scope.hovered == st.acted) {
        st.has_acted = false
        st.acted = 0
    }
    // Leaving the panel, the pointer no longer travels from the open row toward its submenu.
    var input = &self.ctx.input
    var inside = false
    if input.has_pointer {
        var at = self.ctx.rect_at(saved.panel)
        if at >= 0 { inside = self.ctx.rects[at].full.contains(input.pointer_x, input.pointer_y) }
    }
    if !inside {
        st.has_anchor = false
        st.anchor_x = 0.0
        st.anchor_y = 0.0
    }
    var moved = input.has_pointer != before.has_pointer || (input.has_pointer && (input.pointer_x != before.pointer_x || input.pointer_y != before.pointer_y))
    // The pointer takes over when it moves onto a row; otherwise keyboard focus does.
    var has_active = false
    var active = 0 as u64
    if moved {
        if scope.has_hovered { has_active = true; active = scope.hovered } else if scope.has_focused { has_active = true; active = scope.focused }
    } else {
        if scope.has_focused { has_active = true; active = scope.focused } else if scope.has_hovered { has_active = true; active = scope.hovered }
    }
    if !has_active && st.has_open {
        has_active = true
        active = st.open
    }
    st.has_active = has_active
    st.active = active
    st.has_pointer = input.has_pointer
    st.pointer_x = 0.0
    st.pointer_y = 0.0
    if input.has_pointer {
        st.pointer_x = input.pointer_x
        st.pointer_y = input.pointer_y
    }
    if st.has_open != before.has_open || st.open != before.open || st.has_active != before.has_active || st.active != before.active {
        self.ctx.focus.settle = true
    }
    if !menu_state_eq(st, before) {
        *saved.kept = *st
    }
    if self.popup.has_menu {
        self.popup.menu.left_consumed = self.popup.menu.left_consumed || scope.left_consumed
        self.popup.menu.right_consumed = self.popup.menu.right_consumed || scope.right_consumed
    }
    return scope
}

// ---------------------------------------------------------------------------
// Ui::menu_body, Ui::menu_panel
// ---------------------------------------------------------------------------

// Ui::menu_body up to `f`: a menu panel's body at `place`: its rows in a column with the moving
// highlight behind them. Declare the rows, then menu_body_end.
pub fn ui_core_t.menu_body_begin(*self, u64 scope, ui_overlay_place_t place, style_t style):ui_float_layer_t {
    var gap = style.gap
    var rows = ui_core_with_str(scope, 'menu rows')
    var layer = self.panel_layer_begin(place, style, layout_float_gap())
    var node = self.open_plain(style_column().w_fill().with_gap(gap))
    self.widget(rows, node, true)
    var has_active = self.popup.has_menu && self.popup.menu.state.has_active
    var active = self.popup.menu.state.active
    var rect = render.rect_t{}
    if has_active {
        var found = self.menu_content_rect(rows, active)
        has_active = found[0]
        rect = found[1]
    }
    self.indicator_show(scope, has_active, active, rect)
    return layer
}

pub fn ui_core_t.menu_body_end(*self):void {
    self.tree.close()
    self.panel_layer_end()
}

// A menu panel being declared: what its end needs.
pub type ui_menu_panel_t = struct {
    ui_menu_scope_saved_t scope
    ui_float_layer_t layer
    u64 panel_id
    // The kept icons flag (Ui::local((panel, "icons"))).
    ptr<bool> icons
    int role
    bool reserve
    bool outer_chosen
    bool outer_icons_reserve
    bool outer_icons_seen
}

// The style a menu panel starts from (what Ui::menu_panel's `style` closure is given): the panel
// look with 4 px padding, no gap and the theme's radius. Adjust it and pass it to
// menu_panel_begin.
pub fn ui_core_t.menu_panel_style(*self):style_t {
    return self.panel_style(4.0).with_gap(0.0).rounded(self.theme.radius)
}

// Ui::menu_panel up to `f`: a menu panel at `place`, styled `style` (from menu_panel_style),
// described with `role`. Declare its rows (menu_row), then menu_panel_end.
pub fn ui_core_t.menu_panel_begin(*self, ui_overlay_place_t place, style_t style, int role):ui_menu_panel_t {
    var p = ui_menu_panel_t{role: role, outer_chosen: self.popup.chosen}
    self.popup.chosen = false
    p.panel_id = self.peek_id(UI_KIND_OVERLAY)
    // Whether an item has an icon is known once the items are declared: the others then keep
    // room for one, so that every text starts at the same place.
    p.icons = self.local_mut_pair(p.panel_id, 'icons', false)
    p.reserve = *p.icons
    p.outer_icons_reserve = self.popup.menu_icons_reserve
    p.outer_icons_seen = self.popup.menu_icons_seen
    self.popup.menu_icons_reserve = p.reserve
    self.popup.menu_icons_seen = false
    p.scope = self.menu_scope_begin(p.panel_id)
    p.layer = self.menu_body_begin(p.panel_id, place, style)
    return p
}

// Ui::menu_panel after `f`: whether an item was chosen or Left/Right was handled by a submenu.
// That choice does not count for an outer popover or menu unless the caller propagates it.
pub fn ui_core_t.menu_panel_end(*self, ptr<ui_menu_panel_t> p):menu_outcome_t {
    self.menu_body_end()
    var scope = self.menu_scope_end(&p.scope)
    var seen = self.popup.menu_icons_seen
    self.popup.menu_icons_reserve = p.outer_icons_reserve
    self.popup.menu_icons_seen = p.outer_icons_seen
    if seen != p.reserve {
        *p.icons = seen
        self.ctx.relayout = true
    }
    self.describe(p.layer.id, p.layer.node, p.role)
    var out = menu_outcome_t{chosen: self.popup.chosen, left_consumed: scope.left_consumed, right_consumed: scope.right_consumed}
    self.popup.chosen = p.outer_chosen
    return out
}

// Ui::menu_panel with its rows declared by `body`.
pub fn ui_core_t.menu_panel(*self, ui_overlay_place_t place, style_t style, int role, fn(ptr<ui_core_t>):void body):menu_outcome_t {
    var p = self.menu_panel_begin(place, style, role)
    body(self)
    return self.menu_panel_end(&p)
}

// ---------------------------------------------------------------------------
// Ui::menu_hover_acts, Ui::menu_row
// ---------------------------------------------------------------------------

// Ui::menu_hover_acts: whether the pointer on the row `id` of a menu acts now, opening its submenu
// or closing the open one: once each time it comes onto the row, and at once while no submenu is
// open. While another is open, a move onto the row switches at once unless it is heading for the
// open panel through the triangle from the open row, where it is deferred up to
// UI_MENU_TRAVEL_LIMIT; a pointer resting on the row takes over after UI_MENU_SWITCH_DELAY.
pub fn ui_core_t.menu_hover_acts(*self, u64 id):bool {
    if !self.popup.has_menu { return false }
    var ctx = &self.ctx
    var scope = &self.popup.menu
    scope.has_hovered = true
    scope.hovered = id
    var st = &scope.state
    var input = &ctx.input
    if st.has_open && st.open == id && input.has_pointer {
        // The last point on the open row, from which the pointer heads for its panel.
        st.has_anchor = true
        st.anchor_x = input.pointer_x
        st.anchor_y = input.pointer_y
    }
    if (st.has_acted && st.acted == id) || input.down { return false }
    if st.has_open && st.open != id {
        var now = 0.0 as f64
        if ctx.has_last_time { now = ctx.last_time }
        var has_since = ctx.has_hot_since
        var since = ctx.hot_since
        // ctx.pointer_step(), when it moved.
        var moved = ctx.has_pointer_before && input.has_pointer && (input.pointer_x != ctx.pointer_before_x || input.pointer_y != ctx.pointer_before_y)
        var step_x = 0.0 as f32
        var step_y = 0.0 as f32
        if moved {
            step_x = input.pointer_x - ctx.pointer_before_x
            step_y = input.pointer_y - ctx.pointer_before_y
        }
        // The last move, when it was since the pointer came onto this row, and how long ago.
        var last = ctx.has_pointer_move && (!has_since || ctx.pointer_move_at >= since)
        var has_step = moved
        if !moved && last {
            has_step = true
            step_x = ctx.pointer_move_dx
            step_y = ctx.pointer_move_dy
        }
        var heading = false
        if has_step && input.has_pointer && st.has_anchor && st.has_panel {
            var at = ctx.rect_at(st.panel)
            if at >= 0 {
                var to_x = input.pointer_x
                var to_y = input.pointer_y
                heading = menu_heading_to_panel(st.anchor_x, st.anchor_y, ctx.rects[at].full, to_x - step_x, to_y - step_y, to_x, to_y)
            }
        }
        var rest = 0.0 as f64
        if last {
            rest = now - ctx.pointer_move_at
            if rest < 0.0 { rest = 0.0 }
        }
        if heading && rest < (UI_MENU_SWITCH_DELAY as f64) && has_since && now < since + (UI_MENU_TRAVEL_LIMIT as f64) {
            // Still on the way: keep it open, and check again if the pointer pauses or the limit
            // passes.
            ctx.wake_at(now + ((UI_MENU_SWITCH_DELAY as f64) - rest))
            ctx.wake_at(since + (UI_MENU_TRAVEL_LIMIT as f64))
            return false
        }
        // Not heading for the panel: a move switches at once, while a pointer resting on the row
        // takes over after the delay.
        if !moved && has_since && now < since + (UI_MENU_SWITCH_DELAY as f64) {
            ctx.wake_at(since + (UI_MENU_SWITCH_DELAY as f64))
            return false
        }
    }
    st.has_acted = true
    st.acted = id
    return true
}

// Ui::menu_row: a row of a menu or a select list. The arrows move focus between rows; Space or
// Enter chooses, and Right opens a submenu. Choosing a row that is not toggled and opens no
// submenu closes the menu (popup.chosen).
pub fn ui_core_t.menu_row(*self, menu_row_t row):ui_core_response_t {
    var id = self.next_id(UI_KIND_BUTTON)
    var disabled = self.disabled
    var response = self.respond(id, !disabled)
    var t = &self.theme
    var focused = self.ctx.focus.focus_set && self.ctx.focus.focus == id && !disabled
    if focused {
        if self.popup.has_menu {
            self.popup.menu.has_focused = true
            self.popup.menu.focused = id
        }
        var keys = keyset_activate()
        if row.has_submenu { keys = keys | input_keyset_of(KEY_RIGHT) }
        self.ctx.claim_keys(keys)
    }
    if self.activated(focused) || self.menu_released_on(response) { response.activate() }
    // Resting on another row closes an open submenu.
    if !row.has_submenu && !disabled && response.hovered && self.menu_hover_acts(id) && self.popup.has_menu {
        self.popup.menu.state.close_open()
    }
    var color = t.foreground
    if row.danger { color = t.danger }
    // Style::item(&t, 0.0).dimmed(&t, disabled), built in place.
    var style = style_row()
    style_item_into(&style, t, 0.0)
    if disabled { style = style.dimmed(*t, disabled) }
    // Two lines need room above and below that one line gets from the row height.
    if row.has_description { style = style.py(6.0) }
    var node = self.open_box(&style, false)
    if !disabled {
        self.widget_add(id, node)
        self.ctx.add_menu_item(id, node)
    }
    self.nested_enter(id)
    var icon_size = t.font_size + 2.0
    if row.has_icon {
        self.popup.menu_icons_seen = true
        self.icon_slot(&row.icon, icon_size, color)
    } else if self.popup.menu_icons_reserve {
        self.leaf_plain(style_default().w_px(icon_size).h_px(icon_size))
    }
    if row.has_description {
        self.open_plain(style_column().with_gap(1.0))
        self.text_leaf_range(row.text, t.font_size, color, false)
        self.text_leaf_range(row.description, t.font_size_sm, t.muted_foreground, false)
        self.tree.close()
    } else {
        self.text_leaf_range(row.text, t.font_size, color, false)
    }
    self.spacer()
    if row.has_shortcut {
        // Apart from the longest text.
        self.leaf_plain(style_default().w_px(UI_MENU_SHORTCUT_GAP as f32))
        var label = access_shortcut_string(row.shortcut, self.is_apple)
        var keys_text = self.push_text(label)
        label.deinit()
        self.text_leaf_range(keys_text, t.font_size_sm, t.muted_foreground, false)
    }
    if row.has_submenu {
        self.leaf_plain(style_default().w_px(UI_MENU_SHORTCUT_GAP as f32))
        self.chevron(UI_MENU_ARROW as f32, 0.0)
        self.part_of_parent()
    }
    // An item switched off keeps the room of its check, so that nothing moves.
    var check = (row.has_checked && row.checked) || (row.has_toggled && row.toggled)
    if check {
        self.check_mark()
    } else if row.has_toggled {
        self.leaf_plain(style_default().w_px(UI_MENU_CHECK_W as f32).h_px(UI_MENU_CHECK_H as f32))
    }
    self.nested_leave()
    self.tree.close()
    var role = ACCESS_ROLE_MENU_ITEM
    if row.has_checked { role = ACCESS_ROLE_LIST_BOX_OPTION } else if row.has_toggled { role = ACCESS_ROLE_MENU_ITEM_CHECK_BOX }
    var access = self.describe(id, node, role)
    access.label = row.text
    if row.has_checked { access.set_selected(row.checked) }
    if row.has_toggled { access.set_toggled(row.toggled) }
    if row.has_submenu { access.set_expanded(row.submenu) }
    if row.has_description { access.description = row.description }
    access.disabled = disabled
    if row.has_shortcut { access.set_shortcut(row.shortcut) }
    if response.clicked {
        // Toggled items and submenu triggers leave the menu open.
        self.popup.chosen = self.popup.chosen || (!row.has_toggled && !row.has_submenu)
        if row.has_action { self.ctx.actions.trigger(row.action) }
    }
    return response
}


// ---------------------------------------------------------------------------
// The menu widgets: Ui::menu_item (MenuItem), Ui::submenu (Submenu), Ui::menu_separator,
// Ui::menu_label
// ---------------------------------------------------------------------------

// A menu item being declared, created by Ui::menu_item: an Element<MenuItem>, placed by
// .response(), .clicked() or .show() (Rust: when dropped). A click on it, or Space or Enter,
// chooses it and closes the menu, unless it is .checked(..).
pub type ui_menu_item_t = struct {
    ptr<ui_core_t> ui
    menu_row_t row
    ui_element_t el
}

// Ui::menu_item: an item of a menu, a context menu or a popover.
pub fn ui_core_t.menu_item(*self, string text):ui_menu_item_t {
    return ui_menu_item_t{ui: self, row: menu_row(self.push_text(text))}
}

// An icon before the text; the other items of the menu keep room for one. MenuItem::icon takes
// `impl Into<IconSource>`: pass icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_menu_item_t.icon(self, icon_source_t icon):ui_menu_item_t {
    var m = self
    m.row.has_icon = true
    m.row.icon = icon
    return m
}

// The keyboard shortcut shown at the end of the item.
pub fn ui_menu_item_t.shortcut(self, shortcut_t shortcut):ui_menu_item_t {
    var m = self
    m.row.has_shortcut = true
    m.row.shortcut = shortcut
    return m
}

// MenuItem::action: choosing the item triggers `action`, so ui.action handles the item and the
// action's keys in one place. The item shows the action's first key and is disabled while the
// action is (ui.set_action_enabled).
pub fn ui_menu_item_t.action(self, u64 action):ui_menu_item_t {
    var m = self
    var ui = m.ui
    var key = ui.ctx.actions.keymap.first_key(action, ui.is_apple)
    var enabled = ui.ctx.actions.enabled(action)
    m.row.has_action = true
    m.row.action = action
    if !m.row.has_shortcut && key.ok {
        m.row.has_shortcut = true
        m.row.shortcut = key.value
    }
    return m.disabled(!enabled)
}

// A second, quieter line under the text.
pub fn ui_menu_item_t.description(self, string text):ui_menu_item_t {
    var m = self
    var ui = m.ui
    m.row.description = ui.push_text(text)
    m.row.has_description = true
    return m
}

// An item that is switched on and off, with a check while on. Choosing it leaves the menu open.
pub fn ui_menu_item_t.checked(self, bool checked):ui_menu_item_t {
    var m = self
    m.row.has_toggled = true
    m.row.toggled = checked
    return m
}

// A destructive action, in the danger color.
pub fn ui_menu_item_t.danger(self):ui_menu_item_t {
    var m = self
    m.row.danger = true
    return m
}

@ui_element(ui_menu_item_t, self, menu_item_show)

// MenuItem::show: its row.
fn ui_core_t.menu_item_show(*self, ptr<ui_menu_item_t> m):ui_core_response_t {
    return self.menu_row(m.row)
}

// Ui::menu_separator: a line between groups of items.
pub fn ui_core_t.menu_separator(*self):void {
    self.open_plain(style_column().w_fill().py(4.0))
    self.separator()
    self.tree.close()
}

// Ui::menu_label: a small heading over a group of items, which cannot be chosen.
pub fn ui_core_t.menu_label(*self, string text):void {
    var style = style_row().w_fill().px(ui_data_item_padding()).pt(6.0).pb(4.0)
    self.open_plain(style)
    self.widget_text(text).text_sm().muted().font_weight(500 as u16).truncate().show()
    self.tree.close()
}

// A submenu being declared, created by Ui::submenu.
pub type ui_submenu_t = struct {
    ptr<ui_core_t> ui
    menu_row_t row
    bool is_disabled
}

// Ui::submenu: a row of a menu or popover that opens a menu beside it, when the pointer rests on
// it, it is clicked, or Right or Enter is pressed on it.
pub fn ui_core_t.submenu(*self, string text):ui_submenu_t {
    var row = menu_row(self.push_text(text))
    row.has_submenu = true
    row.submenu = false
    return ui_submenu_t{ui: self, row: row}
}

// Submenu::icon: an icon before the text (icon_named(icons.ICON_*) or icon_bitmap(bitmap)).
pub fn ui_submenu_t.icon(self, icon_source_t icon):ui_submenu_t {
    var s = self
    s.row.has_icon = true
    s.row.icon = icon
    return s
}

pub fn ui_submenu_t.description(self, string text):ui_submenu_t {
    var s = self
    var ui = s.ui
    s.row.description = ui.push_text(text)
    s.row.has_description = true
    return s
}

// Shown dimmed, it does not open.
pub fn ui_submenu_t.disabled(self, bool disabled):ui_submenu_t {
    var s = self
    s.is_disabled = disabled
    return s
}

// What Submenu::children keeps across `f`.
pub type ui_submenu_scope_t = struct {
    ui_menu_panel_t panel
    ui_inert_t inert
    u64 id
    int items_before
    bool open
    bool key_open
    bool shown
}

// Submenu::children up to `f`: when .shown, declare its items, then ui.submenu_end(&scope).
pub fn ui_submenu_t.begin(self):ui_submenu_scope_t {
    var ui = self.ui
    var id = ui.peek_id(UI_KIND_BUTTON)
    var s = ui_submenu_scope_t{id: id}
    var disabled = ui.disabled || self.is_disabled
    var was_open = !disabled && ui.popup.has_menu && ui.popup.menu.state.has_open && ui.popup.menu.state.open == id
    var row = ui.respond(id, !ui.disabled)
    var focused = !disabled && ui.ctx.focus.focus_set && ui.ctx.focus.focus == id
    var right = focused && ui_menu_has_key(ui.ctx.input.widget_keys(), KEY_RIGHT)
    var key_open = !disabled && (right || ui.activated(focused))
    var hover_opens = !disabled && row.hovered && ui.menu_hover_acts(id)
    // ui.nested(id, |ui| ui.peek_id(Kind::Overlay))
    var panel = ui_core_with_kind_count(id, UI_KIND_OVERLAY, 0 as u32)

    var open = was_open
    var closed_by_key = false
    if was_open {
        var left = ui_menu_has_key(ui.ctx.input.widget_keys(), KEY_LEFT) && ui.ctx.is_top_closer(panel)
        var escape = ui.ctx.escape_closes(panel)
        // The widget pressed decides, not the row's rect, which may be covered.
        var outside = ui.ctx.input.pressed && !ui.ctx.pointer_inside(panel) && !(ui.ctx.has_hot && ui.ctx.hot == id)
        if left || escape || outside {
            open = false
            if left || escape {
                closed_by_key = true
                ui.ctx.focus.focus_set = true
                ui.ctx.focus.focus = id
                ui.ctx.focus.focus_visible = true
            }
            if left && ui.popup.has_menu { ui.popup.menu.left_consumed = true }
        }
    }
    if !disabled && !closed_by_key && (row.clicked || key_open || hover_opens) {
        open = true
        if right && ui.popup.has_menu { ui.popup.menu.right_consumed = true }
    }
    // Escape and Left close this submenu first from the next pass on.
    if open && !was_open { ui.ctx.register_closer(panel) }
    if open { ui.ctx.claim_keys(input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_LEFT)) }
    if ui.popup.has_menu {
        var st = &ui.popup.menu.state
        if open {
            if !(st.has_open && st.open == id) {
                st.has_panel = true
                st.panel = panel
                // Opened under the pointer, travel starts from the point on its row.
                st.has_anchor = ui.ctx.input.has_pointer && row.hovered
                st.anchor_x = 0.0
                st.anchor_y = 0.0
                if st.has_anchor {
                    st.anchor_x = ui.ctx.input.pointer_x
                    st.anchor_y = ui.ctx.input.pointer_y
                }
            }
            st.has_open = true
            st.open = id
        } else if st.has_open && st.open == id {
            st.close_open()
        }
    }

    var r = self.row
    r.submenu = open
    var enabled = ui.disabled
    ui.disabled = disabled
    var response = ui.menu_row(r)
    ui.disabled = enabled
    // Another submenu taking its place replaces it at once; closing the menu fades it out.
    var replaced = ui.popup.has_menu && ui.popup.menu.state.has_open
    var shown = 0.0 as f32
    if open || !replaced { shown = ui.float_shown(id, open) }
    s.open = open
    s.key_open = key_open
    if shown <= 0.0 { return s }
    s.shown = true
    ui.nested_enter(id)
    s.items_before = ui.ctx.focus.menu_items.len()
    var place = place_anchored(response.last_rect, SIDE_RIGHT, ALIGN_START).following(response.id)
    var style = ui.menu_panel_style().min_w(UI_MENU_MIN_WIDTH as f32).with_opacity(shown)
    s.inert = ui.inert_begin(open)
    s.panel = ui.menu_panel_begin(place, style, ACCESS_ROLE_MENU)
    return s
}

// Submenu::children after `f`: whether its items were declared (it is open, or fading out).
pub fn ui_core_t.submenu_end(*self, ptr<ui_submenu_scope_t> s):bool {
    if !s.shown { return false }
    var outcome = self.menu_panel_end(&s.panel)
    self.inert_end(&s.inert)
    if s.open {
        // Opened from the keyboard, the submenu takes focus on its first item.
        if s.key_open && self.ctx.focus.menu_items.len() > s.items_before {
            self.ctx.focus.focus_set = true
            self.ctx.focus.focus = self.ctx.focus.menu_items[s.items_before].id
            self.ctx.focus.focus_visible = true
            self.ctx.focus.reveal_focus = true
            self.ctx.focus.settle = true
        }
        if outcome.chosen {
            if self.popup.has_menu && self.popup.menu.state.has_open && self.popup.menu.state.open == s.id {
                self.popup.menu.state.has_open = false
                self.popup.menu.state.open = 0
            }
            self.popup.chosen = true
        }
    }
    self.nested_leave()
    return true
}

// Submenu::children: returns whether `body` ran (Rust's Option<R>.is_some()).
pub fn ui_submenu_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.submenu_end(&s)
}

fn ui_menu_has_key(vec<int> keys, int key):bool {
    var i = 0
    for i < keys.len() {
        if keys[i] == key { return true }
        i += 1
    }
    return false
}
