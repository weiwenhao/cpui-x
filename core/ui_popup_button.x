mod core

// Port of crates/cpui/src/ui/popup_button.rs: the button of a widget that opens a popup under it:
// selects, comboboxes and date pickers.

// popup_button.rs PopupButton: the state of such a button this frame.
pub type popup_button_t = struct {
    u64 id
    ui_core_response_t response
    f32 ring
    bool disabled
    // Keyboard focus is on the button.
    bool focused
    // The popup is shown this frame.
    bool open
    // The popup opened this frame.
    bool opened
}

// popup_button.rs ButtonBox: size of the button's box: width, height, horizontal padding and gap.
pub type popup_button_box_t = struct {
    sizing_t width
    f32 height
    f32 px
    f32 gap
}

// Ui::popup_button: starts the button: a click or an activating key shows or hides its popup, and
// a disabled one closes it. `keys` are the keys the button takes while focused. A `menu` popup
// opens by the press, as a menu does (see menu_toggle).
pub fn ui_core_t.popup_button(*self, u64 keys, bool menu):popup_button_t {
    var id = self.next_id(UI_KIND_SELECT)
    var disabled = self.disabled
    if disabled { self.popup_remove(id) }
    var response = self.respond(id, !disabled)
    var focus = self.take_focus(id, keys)
    var focused = focus[0]
    var activated = self.activated(focused)
    var toggle = response.clicked || activated
    if menu { toggle = self.menu_toggle(response, activated) }
    var shown = self.popup_toggle(id, toggle)
    return popup_button_t{id: id, response: response, disabled: disabled, focused: focused, ring: focus[1], open: shown[0], opened: shown[1]}
}

// Ui::popup_button_box up to `content`: declares the button's box and returns its node. Declare
// the content, then popup_button_box_end.
pub fn ui_core_t.popup_button_box_begin(*self, ptr<popup_button_t> button, popup_button_box_t size):u32 {
    var t = &self.theme
    var hovered = 0.0 as f32
    if button.response.hovered { hovered = 1.0 }
    var hover = self.animate(button.id, 0, hovered)
    // Open, the border takes the accent as with focus, without the ring.
    var open = 0.0 as f32
    if button.open { open = 1.0 }
    var style = style_row().w(size.width).with_gap(size.gap).h_px(size.height).px(size.px).bg(t.surface).field_frame(*t, hover, open, button.ring, self.invalid).rounded(t.radius).dimmed(*t, button.disabled)
    var node = self.open_plain(style)
    self.interactive(button.id, node)
    self.nested_enter(button.id)
    return node
}

// Ui::popup_button_box after `content`.
pub fn ui_core_t.popup_button_box_end(*self):void {
    self.nested_leave()
    self.tree.close()
}

// Ui::popup_dismiss: closes the popup when it is dismissed: Escape or a press outside it and the
// button. `refocus` returns focus to the button on Escape, for popups that take focus; an outside
// press lets focus follow the pointer.
pub fn ui_core_t.popup_dismiss(*self, ptr<popup_button_t> button, bool refocus):void {
    var had = self.ctx.focus.focus_set
    var focus = self.ctx.focus.focus
    if button.open && self.popup_dismissed(button.id, button.response.last_rect) {
        button.open = false
        if !refocus {
            self.ctx.focus.focus_set = had
            self.ctx.focus.focus = focus
        }
    }
}

// Ui::popup_close: closes the popup after a choice and returns focus to the button.
pub fn ui_core_t.popup_close(*self, ptr<popup_button_t> button):void {
    self.popup_remove(button.id)
    self.ctx.focus.focus_set = true
    self.ctx.focus.focus = button.id
}

// Ui::popup_describe: describes the button to assistive technology: the text it `shown`, its
// `placeholder` if it has one, and whether the popup is shown.
pub fn ui_core_t.popup_describe(*self, ptr<popup_button_t> button, u32 node, ui_core_range_t shown, bool has_placeholder, ui_core_range_t placeholder):void {
    var expanded = self.popup_is_open(button.id)
    var access = self.describe(button.id, node, ACCESS_ROLE_COMBO_BOX)
    access.value = shown
    access.set_expanded(expanded)
    if has_placeholder { access.placeholder = placeholder }
    access.disabled = button.disabled
}
