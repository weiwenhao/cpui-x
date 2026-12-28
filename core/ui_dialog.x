mod core

import cpui.render as render

// Port of the dialogs of crates/cpui/src/ui/popup.rs: Ui::open_dialog, close_dialog,
// dialog_dismissed, is_dialog_open, dialog (Dialog), sheet (Sheet), drawer (Drawer) and
// alert_dialog (AlertDialog), with the Ui methods behind them (dialog_open, dismiss_dialog,
// end_dialog, modal_header, dialog_panel, modal_shadow, sheet_panel, modal) and ui.rs's
// Ui::focus_on_open with the entry target it fills.
//
// Rust's children(f) closures are *_begin / *_end pairs here, the state between them in the
// returned scope; children(fn) wraps them and returns whether the dialog is open, as Rust's
// Option<R>.is_some(). The open state is the Context's (context_core.x: dialogs, entry_focus,
// dismissed, the modal scrim).

// ---------------------------------------------------------------------------
// Ui::open_dialog / close_dialog / dialog_dismissed / is_dialog_open
// ---------------------------------------------------------------------------

// Ui::open_dialog: opens the dialog `key`, kept while declared each pass. When it closes, focus
// goes back to the widget that had it when it showed, if that widget is still there.
pub fn ui_core_t.open_dialog(*self, string key):void {
    self.ctx.open_dialog(context_dialog_id(key), self.ctx.keyboard_origin())
}

// Ui::close_dialog: closes the dialog `key`.
pub fn ui_core_t.close_dialog(*self, string key):void {
    self.end_dialog(context_dialog_id(key))
}

// Ui::dialog_dismissed: whether the user closed the dialog `key` in this frame, with Escape, a
// click on the scrim, by dragging a drawer down, or with the cancel button of an alert dialog;
// not for close_dialog, nor for confirming an alert dialog. Ask after the dialog is declared.
pub fn ui_core_t.dialog_dismissed(*self, string key):bool {
    return self.ctx.dialog_dismissed(context_dialog_id(key))
}

// Ui::is_dialog_open: whether the dialog `key` is open.
pub fn ui_core_t.is_dialog_open(*self, string key):bool {
    return self.ctx.dialog_is_open(context_dialog_id(key))
}

// Ui::focus_on_open: nominates the initial keyboard focus of the regular dialog being built.
// The last nomination counts, once per opening; outside the first build of an opening it does
// nothing.
pub fn ui_core_t.focus_on_open(*self, ui_core_response_t response):void {
    if !self.inert && self.popup.has_entry_target {
        self.popup.entry_target_set = true
        self.popup.entry_target = response.id
    }
}

// ---------------------------------------------------------------------------
// The Ui methods behind them
// ---------------------------------------------------------------------------

// Ui::dialog_open: keeps the dialog `id` for this pass and returns whether it is open. Escape,
// and with `scrim_closes` a click on the scrim, closes it first. The click that continues the
// double click which opened it is not one outside it (Context::dialog_open).
fn ui_core_t.dialog_open(*self, u64 id, bool scrim_closes):bool {
    return self.ctx.dialog_open(id, self.peek_id(UI_KIND_OVERLAY), scrim_closes)
}

// Ui::dismiss_dialog: closes the dialog `id` as the user's doing.
fn ui_core_t.dismiss_dialog(*self, u64 id):void {
    self.ctx.dismiss_dialog(id)
}

// Ui::end_dialog: closes the dialog `id` and gives focus back to the widget that had it before
// the dialog showed, if that is still there.
fn ui_core_t.end_dialog(*self, u64 id):void {
    self.ctx.end_dialog(id)
}

// Ui::modal_header: the title and, close under it, the description at the top of a modal panel.
fn ui_core_t.modal_header(*self, bool has_title, ui_core_range_t title, bool has_description, ui_core_range_t description):void {
    if !has_title && !has_description { return }
    var spacing = self.theme.spacing
    var column = self.column().w_fill().gap(spacing * 0.75)
    self.container_begin_at(&column)
    if has_title {
        // Between body text and a heading: the panel is small.
        var size = (self.theme.font_size + self.theme.font_size_heading) / 2.0
        self.heading_from(title).text_px(size).font_weight(600 as u16).show()
    }
    if has_description { self.text_from(description).muted().show() }
    self.container_end()
}

// The (Place, Style, Option<f32>) a modal panel is laid out by: with a margin it scrolls what
// does not fit, without it is a plain column.
pub type ui_modal_panel_t = struct {
    style_t style
    place_t place
    f32 margin
    bool has_margin
}

// Ui::dialog_panel: the panel of a dialog `width` wide, in the middle of the window, fading and
// rising in with `shown`.
fn ui_core_t.dialog_panel(*self, f32 width, f32 shown):ui_modal_panel_t {
    var spacing = self.theme.spacing
    var window = self.logical_size()
    var w = ui_dialog_panel_width(width, window[0])
    var style = self.panel_style(spacing * 2.5).w_px(w).with_gap(spacing * 2.0)
    style = style.with_shadow(40.0, 16.0, self.modal_shadow())
    style = style.with_opacity(shown).offset(0.0, ui_dialog_rise_offset(shown))
    return ui_modal_panel_t{style: style, place: place_center(), margin: UI_DIALOG_MARGIN as f32, has_margin: true}
}

// Ui::modal_shadow: over the scrim a panel needs a deeper shadow than a popover to stand off it.
fn ui_core_t.modal_shadow(*self):render.color_t {
    var shadow = self.theme.shadow
    return shadow.alpha(ui_modal_shadow_alpha(shadow.a))
}

// Ui::sheet_panel: the panel of a sheet `size` deep along `side` of the window, sliding in from
// that edge with `shown`.
fn ui_core_t.sheet_panel(*self, int side, f32 size, f32 shown):ui_modal_panel_t {
    var spacing = self.theme.spacing
    var window = self.logical_size()
    var opacity = shown
    if opacity > 1.0 { opacity = 1.0 }
    var style = self.panel_style(spacing * 2.5).with_gap(spacing * 2.0)
    style = style.with_shadow(40.0, 8.0, self.modal_shadow()).with_opacity(opacity)
    // A card floating a little off the edges, which slides in from beyond its own.
    var g = ui_sheet_geometry(side, size, window[0], window[1], shown)
    style = style.w_px(g.w).h_px(g.h).offset(g.offset_x, g.offset_y)
    // A column of its own height, not a scrolling one: a spacer in it reaches the bottom.
    return ui_modal_panel_t{style: style.overflow_hidden(), place: place_edge(side)}
}

// What Ui::modal keeps across its `f`: the panel's layer, and what to restore.
pub type ui_modal_t = struct {
    ui_inert_t inert
    ui_float_layer_t layer
    ui_core_range_t title
    bool has_title
    bool has_margin
    bool outer_in_modal
}

// Ui::modal up to `f`: places a scrim and a modal panel at `panel.place`, then the title with the
// description close under it. The scrim fades with `shown`; once closed the panel takes no input
// or focus while it goes. Declare the content, then modal_end.
fn ui_core_t.modal_begin(*self, ptr<ui_modal_panel_t> panel, bool has_title, ui_core_range_t title, bool has_description, ui_core_range_t description, bool open, f32 shown):ui_modal_t {
    var scrim = style_default().bg(self.theme.scrim).with_opacity(shown)
    self.float_layer_begin(ui_overlay_place(place_fill()), scrim, open)
    self.float_layer_end()
    if open {
        var n = self.widgets.len()
        if n > 0 {
            self.ctx.set_modal(self.widgets[n - 1].node)
        } else {
            self.ctx.clear_modal()
        }
    }
    var m = ui_modal_t{title: title, has_title: has_title, has_margin: panel.has_margin, outer_in_modal: self.popup.in_modal}
    self.popup.in_modal = true
    m.inert = self.inert_begin(open)
    if panel.has_margin {
        m.layer = self.panel_layer_begin(ui_overlay_place(panel.place), panel.style, panel.margin)
    } else {
        m.layer = self.float_layer_begin(ui_overlay_place(panel.place), panel.style, true)
    }
    self.modal_header(has_title, title, has_description, description)
    return m
}

// Ui::modal after `f`: the panel closes and is described as a modal dialog named by its title.
fn ui_core_t.modal_end(*self, ptr<ui_modal_t> m):void {
    if m.has_margin {
        self.panel_layer_end()
    } else {
        self.float_layer_end()
    }
    self.inert_end(&m.inert)
    self.popup.in_modal = m.outer_in_modal
    var access = self.describe(m.layer.id, m.layer.node, ACCESS_ROLE_DIALOG)
    access.modal = true
    if m.has_title { access.label = m.title }
}

fn ui_core_t.ui_dialog_find(*self, u64 id):int {
    var i = 0
    var n = self.ctx.dialogs.len()
    for i < n {
        if self.ctx.dialogs[i].id == id { return i }
        i += 1
    }
    return -1
}

// ---------------------------------------------------------------------------
// Dialog
// ---------------------------------------------------------------------------

// A dialog being declared, created by Ui::dialog.
pub type ui_dialog_t = struct {
    ptr<ui_core_t> ui
    u64 id
    ui_core_range_t title_text
    bool has_title
}

// Ui::dialog: a modal dialog over the window, shown while the dialog `key` is open. Open it with
// open_dialog. Escape or a click on the scrim closes it, which dialog_dismissed tells.
pub fn ui_core_t.dialog(*self, string key):ui_dialog_t {
    return ui_dialog_t{ui: self, id: context_dialog_id(key)}
}

// Dialog::title: the title at the top, which also names the dialog to assistive technology.
pub fn ui_dialog_t.title(self, string title):ui_dialog_t {
    var d = self
    var ui = d.ui
    d.title_text = ui.push_text(title)
    d.has_title = true
    return d
}

// What Dialog::children keeps across `f`.
pub type ui_dialog_scope_t = struct {
    ui_modal_t modal
    u64 id
    u64 saved_entry_target
    u32 scrim
    bool open
    bool shown
    bool has_opening
    bool opening
    bool has_scrim
    bool saved_has_entry_target
    bool saved_entry_target_set
}

// Dialog::children up to `f`: when the returned scope is .shown, declare the content, then call
// ui.dialog_end(&scope) (also when not shown), which returns whether it is open.
pub fn ui_dialog_t.begin(self):ui_dialog_scope_t {
    var ui = self.ui
    var s = ui_dialog_scope_t{id: self.id}
    s.open = ui.dialog_open(self.id, true)
    var shown = ui.dialog_shown(self.id, s.open)
    if shown <= 0.0 { return s }
    s.shown = true
    var panel = ui.dialog_panel(ui.theme.wider(UI_DIALOG_WIDTH as f32), shown)
    if s.open && !ui.inert {
        var at = ui.ui_dialog_find(self.id)
        if at >= 0 && ui.ctx.dialogs[at].state.has_opening {
            s.has_opening = true
            s.opening = ui.ctx.dialogs[at].state.opening
            ui.ctx.dialogs[at].state.has_opening = false
        }
    }
    s.modal = ui.modal_begin(&panel, self.has_title, self.title_text, false, ui_core_range_t{}, s.open, shown)
    // Inside f: the entry target of this opening, and the scrim it is for.
    s.saved_has_entry_target = ui.popup.has_entry_target
    s.saved_entry_target_set = ui.popup.entry_target_set
    s.saved_entry_target = ui.popup.entry_target
    ui.popup.has_entry_target = s.has_opening
    ui.popup.entry_target_set = false
    ui.popup.entry_target = 0
    s.has_scrim = ui.ctx.has_modal
    s.scrim = ui.ctx.modal
    return s
}

// Dialog::children after `f`.
pub fn ui_core_t.dialog_end(*self, ptr<ui_dialog_scope_t> s):bool {
    if !s.shown { return false }
    var target_set = self.popup.has_entry_target && self.popup.entry_target_set
    var target = self.popup.entry_target
    self.popup.has_entry_target = s.saved_has_entry_target
    self.popup.entry_target_set = s.saved_entry_target_set
    self.popup.entry_target = s.saved_entry_target
    self.modal_end(&s.modal)
    if s.has_opening && s.has_scrim && target_set && self.ctx.has_modal && self.ctx.modal == s.scrim {
        var at = self.ui_dialog_find(s.id)
        if at >= 0 && !self.ctx.dialogs[at].state.has_opening {
            self.ctx.has_entry_focus = true
            self.ctx.entry_focus = context_dialog_focus_t{
                dialog: s.id,
                target: target,
                scrim: s.scrim,
                panel: s.modal.layer.node,
                keyboard: s.opening,
            }
        }
    }
    return s.open
}

// Dialog::children: declares the content with `body` while shown; returns whether it is open.
pub fn ui_dialog_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.dialog_end(&s)
}

// Dialog::children_with_viewport: as children, with the visible part of the dialog's scrolling
// body, in its own coordinates, once laid out.
pub fn ui_dialog_t.children_with_viewport(self, fn(ptr<ui_core_t>, bool, render.rect_t):void body):bool {
    var ui = self.ui
    var owner = self.id
    var s = self.begin()
    if s.shown {
        var viewport = ui.read_scroll_viewport(ui.parent, owner)
        body(ui, viewport[0], viewport[1])
    }
    return ui.dialog_end(&s)
}

// ---------------------------------------------------------------------------
// Sheet
// ---------------------------------------------------------------------------

// A sheet being declared, created by Ui::sheet.
pub type ui_sheet_t = struct {
    ptr<ui_core_t> ui
    u64 id
    ui_core_range_t title_text
    ui_core_range_t description_text
    f32 size_value
    int side_value
    bool has_title
    bool has_description
    bool has_size
}

// Ui::sheet: a modal panel beside an edge of the window, the right one by default, shown while
// the dialog `key` is open. Its content is a column as tall as the sheet.
pub fn ui_core_t.sheet(*self, string key):ui_sheet_t {
    return ui_sheet_t{ui: self, id: context_dialog_id(key), side_value: SIDE_RIGHT}
}

pub fn ui_sheet_t.title(self, string title):ui_sheet_t {
    var s = self
    var ui = s.ui
    s.title_text = ui.push_text(title)
    s.has_title = true
    return s
}

pub fn ui_sheet_t.description(self, string text):ui_sheet_t {
    var s = self
    var ui = s.ui
    s.description_text = ui.push_text(text)
    s.has_description = true
    return s
}

// The edge of the window it slides in from: SIDE_RIGHT by default.
pub fn ui_sheet_t.side(self, int side):ui_sheet_t {
    var s = self
    s.side_value = side
    return s
}

// How deep it is along that edge, in logical pixels; by default 384 beside, 320 above or below,
// at a text scale of 1.
pub fn ui_sheet_t.size(self, f32 size):ui_sheet_t {
    var s = self
    s.size_value = size
    s.has_size = true
    return s
}

// What Sheet::children keeps across `f`.
pub type ui_sheet_scope_t = struct {
    ui_modal_t modal
    bool open
    bool shown
}

// Sheet::children up to `f`: when .shown, declare the content, then ui.sheet_end(&scope).
pub fn ui_sheet_t.begin(self):ui_sheet_scope_t {
    var ui = self.ui
    var s = ui_sheet_scope_t{}
    s.open = ui.dialog_open(self.id, true)
    var shown = ui.dialog_shown(self.id, s.open)
    if shown <= 0.0 { return s }
    s.shown = true
    var size = self.size_value
    if !self.has_size {
        var deep = UI_SHEET_H as f32
        if self.side_value == SIDE_LEFT || self.side_value == SIDE_RIGHT { deep = UI_SHEET_W as f32 }
        size = ui.theme.wider(deep)
    }
    var panel = ui.sheet_panel(self.side_value, size, shown)
    s.modal = ui.modal_begin(&panel, self.has_title, self.title_text, self.has_description, self.description_text, s.open, shown)
    return s
}

pub fn ui_core_t.sheet_end(*self, ptr<ui_sheet_scope_t> s):bool {
    if !s.shown { return false }
    self.modal_end(&s.modal)
    return s.open
}

// Sheet::children: returns whether the sheet is open.
pub fn ui_sheet_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.sheet_end(&s)
}

// ---------------------------------------------------------------------------
// Drawer
// ---------------------------------------------------------------------------

// A drawer being declared, created by Ui::drawer.
pub type ui_drawer_t = struct {
    ptr<ui_core_t> ui
    u64 id
    ui_core_range_t title_text
    ui_core_range_t description_text
    f32 width
    bool has_title
    bool has_description
}

// Ui::drawer: a panel that slides up from the bottom of the window, as tall as its content, over
// a dimmed window. Escape, a click on the scrim, and dragging it down by its handle close it.
pub fn ui_core_t.drawer(*self, string key):ui_drawer_t {
    return ui_drawer_t{ui: self, id: context_dialog_id(key), width: self.theme.wider(UI_DRAWER_WIDTH as f32)}
}

pub fn ui_drawer_t.title(self, string title):ui_drawer_t {
    var d = self
    var ui = d.ui
    d.title_text = ui.push_text(title)
    d.has_title = true
    return d
}

pub fn ui_drawer_t.description(self, string text):ui_drawer_t {
    var d = self
    var ui = d.ui
    d.description_text = ui.push_text(text)
    d.has_description = true
    return d
}

// The width of its content, 480 logical pixels by default at a text scale of 1.
pub fn ui_drawer_t.w(self, f32 width):ui_drawer_t {
    var d = self
    d.width = width
    return d
}

// What Drawer::children keeps across `f`.
pub type ui_drawer_scope_t = struct {
    ui_modal_t modal
    ui_core_range_t title
    bool has_title
    bool open
    bool shown
}

// Drawer::children up to `f`: when .shown, declare the content, then ui.drawer_end(&scope).
pub fn ui_drawer_t.begin(self):ui_drawer_scope_t {
    var ui = self.ui
    var s = ui_drawer_scope_t{title: self.title_text, has_title: self.has_title}
    var id = self.id
    var open = ui.dialog_open(id, true)
    var body = ui_core_with_str(id, 'body')
    var grip = ui_core_with_str(id, 'grip')
    var spacing = ui.theme.spacing
    var pad = spacing * 2.5
    // The panel reaches a corner's depth below the window, so that only its top is round.
    var under = ui.theme.radius_lg * 2.0

    // Dragged by the grip: it follows the pointer down, and when let go it closes if it is far
    // enough down, or else goes back up.
    var held = ui.respond(grip, !ui.disabled)
    var slot = ui.local_mut_pair(id, 'drag', ui_drawer_drag_t{})
    var measured = 0.0 as f32
    var content = ui.ctx.full_rect_of(body)
    if content[0] && content[1].h > 0.0 { measured = content[1].h + (UI_DRAWER_GRIP as f32) + pad }
    var input = &ui.ctx.input
    var step = ui_drawer_drag_step(*slot, open, held.pressed, input.has_pointer, input.pointer_y, input.released, input.cancel, measured)
    var drag = step.drag
    var height = drag.height
    if held.pressed && open {
        ui.hold_length(id, 1, drag.down)
    } else if step.dismissed {
        ui.dismiss_dialog(id)
        open = false
    } else if step.settling {
        drag.down = ui.animate_length_effect(id, 1, 0.0, ui_collapsible_reveal(), MOTION_EFFECT_POPUP)
    }
    s.open = open
    var shown = ui.dialog_shown(id, open)
    if shown > 0.0 {
        *slot = drag
    } else {
        *slot = ui_drawer_drag_t{}
        return s
    }
    s.shown = true

    // It slides in from below the window, and out the same way from where it was let go.
    var window = ui.logical_size()
    // Before it has been measured it waits wholly below the window.
    var away = ui_drawer_away(shown, height, drag.down, window[1])
    var t = &ui.theme
    var style = style_column().w_px(window[0]).items_center().pb(pad + under).bg(t.surface).border(1.0, t.border).rounded(t.radius_lg * 1.5).with_shadow(24.0, -4.0, t.shadow).offset(0.0, under + away)
    var width = ui_drawer_panel_width(self.width, window[0], pad)
    // The scrim clears as the drawer is dragged away.
    var dim = ui_drawer_dim(shown, drag.down, height)
    var panel = ui_modal_panel_t{style: style, place: place_edge(SIDE_BOTTOM)}
    s.modal = ui.modal_begin(&panel, false, ui_core_range_t{}, false, ui_core_range_t{}, open, dim)
    var strip = style_row().w(sizing_fill()).h_px(UI_DRAWER_GRIP as f32).center()
    var node = ui.open_plain(strip)
    ui.widget_add(grip, node)
    ui.ctx.grabbers.push(grip)
    if held.hovered || held.pressed { ui.ctx.cursor = CURSOR_RESIZE_VERTICAL }
    var handle = style_default().w_px(UI_DRAWER_HANDLE_W as f32).h_px(UI_DRAWER_HANDLE_H as f32).rounded((UI_DRAWER_HANDLE_H as f32) / 2.0).bg(ui.theme.border_strong)
    ui.leaf_plain(handle)
    ui.tree.close()
    var column = style_column().w_px(width).with_gap(spacing * 2.0)
    node = ui.open_plain(column)
    ui.widget_add(body, node)
    ui.modal_header(self.has_title, self.title_text, self.has_description, self.description_text)
    return s
}

pub fn ui_core_t.drawer_end(*self, ptr<ui_drawer_scope_t> s):bool {
    if !s.shown { return false }
    self.tree.close()
    self.modal_end(&s.modal)
    // The dialog is the last thing described: name it by the title.
    var n = self.ctx.access.len()
    if s.has_title && n > 0 { self.ctx.access[n - 1].label = s.title }
    return s.open
}

// Drawer::children: returns whether the drawer is open.
pub fn ui_drawer_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var s = self.begin()
    if s.shown { body(ui) }
    return ui.drawer_end(&s)
}

// ---------------------------------------------------------------------------
// AlertDialog
// ---------------------------------------------------------------------------

// An alert dialog being declared, created by Ui::alert_dialog and shown by .confirmed() or
// .show() (Rust: when dropped).
pub type ui_alert_dialog_t = struct {
    ptr<ui_core_t> ui
    u64 id
    ui_core_range_t title
    ui_core_range_t description_text
    ui_core_range_t cancel_text
    ui_core_range_t confirm_text
    bool has_description
    bool is_danger
}

// Ui::alert_dialog: a modal question with a title, a description and two buttons, shown while
// `key` is open. The confirming button, or after .danger() the cancelling one, has the focus.
// Escape cancels; outside clicks do nothing.
pub fn ui_core_t.alert_dialog(*self, string key, string title):ui_alert_dialog_t {
    var t = self.push_text(title)
    var cancel = self.push_text(self.locale.cancel)
    var confirm = self.push_text(self.locale.ok)
    return ui_alert_dialog_t{ui: self, id: context_dialog_id(key), title: t, cancel_text: cancel, confirm_text: confirm}
}

pub fn ui_alert_dialog_t.description(self, string text):ui_alert_dialog_t {
    var a = self
    var ui = a.ui
    a.description_text = ui.push_text(text)
    a.has_description = true
    return a
}

// The cancelling button's text, the locale's Cancel by default.
pub fn ui_alert_dialog_t.cancel(self, string text):ui_alert_dialog_t {
    var a = self
    var ui = a.ui
    a.cancel_text = ui.push_text(text)
    return a
}

// The confirming button's text, the locale's OK by default.
pub fn ui_alert_dialog_t.confirm(self, string text):ui_alert_dialog_t {
    var a = self
    var ui = a.ui
    a.confirm_text = ui.push_text(text)
    return a
}

// A destructive confirmation: the confirming button is red, and the cancelling one has the
// focus.
pub fn ui_alert_dialog_t.danger(self):ui_alert_dialog_t {
    var a = self
    a.is_danger = true
    return a
}

// AlertDialog::confirmed: shows it; whether the confirming button was chosen this frame, which
// closes it.
pub fn ui_alert_dialog_t.confirmed(self):bool {
    var ui = self.ui
    var a = self
    return ui.alert_dialog_show(&a)
}

// Drop for AlertDialog: shows it when the answer is not asked for.
pub fn ui_alert_dialog_t.show(self):void {
    var ui = self.ui
    var a = self
    ui.alert_dialog_show(&a)
}

// AlertDialog::show
fn ui_core_t.alert_dialog_show(*self, ptr<ui_alert_dialog_t> a):bool {
    var id = a.id
    var open = self.dialog_open(id, false)
    var shown = self.dialog_shown(id, open)
    if shown <= 0.0 { return false }
    var danger = a.is_danger
    var frame = self.dialog_panel(self.theme.wider(UI_ALERT_WIDTH as f32), shown)
    var gap = self.theme.spacing
    var m = self.modal_begin(&frame, true, a.title, a.has_description, a.description_text, open, shown)
    var row = self.row().style(style_row().w(sizing_fill()).with_gap(gap).justify_end())
    self.container_begin_at(&row)
    var outline = ui_core_button_t{ui: self, state: button_state_new(), text: a.cancel_text}
    var cancel = outline.outline().response()
    var button = ui_core_button_t{ui: self, state: button_state_new(), text: a.confirm_text}
    if danger { button = button.danger() } else { button = button.primary() }
    var confirm = button.response()
    self.container_end()
    self.modal_end(&m)
    if !open { return false }
    if !self.ctx.has_rect(m.layer.id) {
        var default = confirm.id
        if danger { default = cancel.id }
        // The ring shows only if the dialog was opened from the keyboard.
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = default
    }
    var fs = &self.ctx.focus
    if fs.focus_set && (fs.focus == cancel.id || fs.focus == confirm.id) {
        // Presses on the backdrop or panel padding keep the chosen button focused.
        self.ctx.focus_claimed = true
    }
    if cancel.clicked {
        self.dismiss_dialog(id)
    } else if confirm.clicked {
        self.end_dialog(id)
    }
    return confirm.clicked
}
