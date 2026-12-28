mod core

// Port of crates/cpui/src/ui/sidebar.rs: navigation items, one current among them, and the labels
// that group them. Items carry int values (Rust's V: PartialEq). The styles are the ui_sidebar_*
// helpers of ui_widget_data_core.x.

// SidebarItem: an item being set up; Element::show places it.
pub type ui_sidebar_item_t = struct {
    ptr<ui_core_t> ui
    ptr<int> current
    int value
    ui_core_range_t text
    // IconSource, kept as its number until icons are ported.
    bool has_icon
    icon_source_t icon_value
    ui_core_range_t badge_text
    ui_element_t el
}

// Ui::sidebar_item: an item that makes `value` current when chosen.
pub fn ui_core_t.sidebar_item(*self, ptr<int> current, int value, string text):ui_sidebar_item_t {
    var range = self.push_text(text)
    return ui_sidebar_item_t{ui: self, current: current, value: value, text: range}
}

// Ui::sidebar_label: a label above a group of items.
pub fn ui_core_t.sidebar_label(*self, string text):void {
    self.open_plain(ui_sidebar_label_style())
    self.widget_text(text).text_sm().muted().font_bold().truncate().show()
    self.tree.close()
}

// SidebarItem::icon: an icon before the text, icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_sidebar_item_t.icon(self, icon_source_t icon):ui_sidebar_item_t {
    var s = self
    s.has_icon = true
    s.icon_value = icon
    return s
}

// SidebarItem::badge: text at the end, such as a count.
pub fn ui_sidebar_item_t.badge(self, string text):ui_sidebar_item_t {
    var s = self
    var ui = s.ui
    s.badge_text = ui.push_text(text)
    return s
}

@ui_element(ui_sidebar_item_t, self, sidebar_item_show)

// Widget::show for SidebarItem.
fn ui_core_t.sidebar_item_show(*self, ptr<ui_sidebar_item_t> b):ui_core_response_t {
    var id = self.next_id(UI_KIND_BUTTON)
    var disabled = self.disabled
    var response = self.respond(id, !self.disabled)
    var fr = self.take_focus(id, keyset_activate())
    var selected = *b.current == b.value
    if (response.clicked || self.activated(fr[0])) && !selected {
        *b.current = b.value
        selected = true
        response.changed = true
    }
    var target = 0.0 as f32
    if selected { target = 1.0 as f32 }
    var on = self.animate(id, 0, target)
    var lit = 0.0 as f32
    if response.hovered { lit = 1.0 as f32 }
    var hover = self.animate(id, 1, lit)
    var node = self.open_plain(ui_sidebar_item_style(self.theme, on, hover, fr[1], disabled))
    self.interactive(id, node)
    self.nested_enter(id)
    if b.has_icon {
        self.icon_slot(&b.icon_value, ui_sidebar_icon_size(self.theme), ui_sidebar_icon_color(self.theme, on))
    }
    self.text_from(b.text).text_color(self.theme.foreground).truncate().show()
    self.spacer()
    if b.badge_text.start < b.badge_text.end {
        self.text_leaf_range(b.badge_text, self.theme.font_size_sm, self.theme.muted_foreground, false)
    }
    self.nested_leave()
    self.tree.close()
    // A link that navigates within the app. Links have no selected state in ARIA, so the current
    // one is marked as the current page instead.
    var access = self.describe(id, node, ACCESS_ROLE_LINK)
    access.label = b.text
    if selected { access.set_current(ACCESS_ARIA_CURRENT_PAGE) }
    access.description = b.badge_text
    access.disabled = disabled
    return response
}
