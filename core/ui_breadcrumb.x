mod core

import cpui.render as render
import cpui.icons as icons

// Port of crates/cpui/src/ui/breadcrumb.rs: the path to the current page, whose parts lead back
// up it. The styles and colors are ui_breadcrumb_* in ui_widget_data_core.x.
//
//   ui.breadcrumb().children(fn(ptr<core.ui_breadcrumb_ui_t> path) {
//       if path.item('Home').clicked() { go_home() }
//       path.current('Widgets').show()
//   })

// A breadcrumb, declared with Ui::breadcrumb.
pub type ui_breadcrumb_t = struct {
    ptr<ui_core_t> ui
}

// Declares the parts of a breadcrumb (BreadcrumbUi).
pub type ui_breadcrumb_ui_t = struct {
    ptr<ui_core_t> ui
    bool started
    u64 id
    u32 node
    ui_core_range_t label
}

// A part of the path, shown by `show`, `response` or `clicked` (Element's drop).
pub type ui_breadcrumb_item_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t text
    bool has_icon
    icon_source_t icon_source
    bool is_current
    bool divided
    ui_element_t el
}

pub fn ui_core_t.breadcrumb(*self):ui_breadcrumb_t {
    return ui_breadcrumb_t{ui: self}
}

pub fn ui_breadcrumb_t.children(self, fn(ptr<ui_breadcrumb_ui_t>):void f) {
    var path = self.children_begin()
    f(&path)
    path.children_end()
}

// Breadcrumb::children up to `f`.
pub fn ui_breadcrumb_t.children_begin(self):ui_breadcrumb_ui_t {
    var ui = self.ui
    var label = ui.push_text(ui.locale.breadcrumb)
    var id = ui.next_id(UI_KIND_CONTAINER)
    var node = ui.open_plain(ui_breadcrumb_row_style(ui.theme))
    ui.nested_enter(id)
    return ui_breadcrumb_ui_t{ui: ui, id: id, node: node, label: label}
}

// Breadcrumb::children after `f`.
pub fn ui_breadcrumb_ui_t.children_end(self) {
    var ui = self.ui
    ui.nested_leave()
    ui.tree.close()
    var access = ui.describe(self.id, self.node, ACCESS_ROLE_NAVIGATION)
    access.label = self.label
}

// A part leading back to a page up the path: a link.
pub fn ui_breadcrumb_ui_t.item(*self, string text):ui_breadcrumb_item_t {
    return self.part(text, false)
}

// The current page, at the end of the path: not a link.
pub fn ui_breadcrumb_ui_t.current(*self, string text):ui_breadcrumb_item_t {
    return self.part(text, true)
}

fn ui_breadcrumb_ui_t.part(*self, string text, bool current):ui_breadcrumb_item_t {
    var range = self.ui.push_text(text)
    var divided = self.started
    self.started = true
    return ui_breadcrumb_item_t{ui: self.ui, text: range, is_current: current, divided: divided}
}

// An icon before the text: icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_breadcrumb_item_t.icon(self, icon_source_t icon):ui_breadcrumb_item_t {
    var i = self
    i.has_icon = true
    i.icon_source = icon
    return i
}

@ui_element_own(ui_breadcrumb_item_t, self)

// BreadcrumbItem::show.
fn ui_breadcrumb_item_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var t = ui.theme
    // As tall as a small control, so that a link is as easy to hit as a small button.
    var height = ui_breadcrumb_part_height(t)
    if self.divided {
        ui.icon_leaf(icons.ICON_CHEVRON_RIGHT, t.font_size_sm, t.muted_foreground)
    }
    var id = ui.next_id(UI_KIND_BUTTON)
    var disabled = ui.disabled
    var response = ui.respond(id, true)
    if self.is_current {
        var node = ui.open_plain(ui_breadcrumb_part_style(t, height))
        breadcrumb_icon_and_text(ui, self.has_icon, &self.icon_source, self.text, ui_breadcrumb_current_color(t))
        ui.tree.close()
        var access = ui.describe(id, node, ACCESS_ROLE_LABEL)
        access.label = self.text
        access.set_current(ACCESS_ARIA_CURRENT_PAGE)
        return response
    }
    var focus = ui.take_focus(id, keyset_activate())
    if ui.activated(focus[0]) { response.activate() }
    var target = 0.0 as f32
    if response.hovered { target = 1.0 as f32 }
    var hover = ui.animate(id, 0, target)
    var color = ui_breadcrumb_link_color(t, hover)
    var node = ui.open_plain(ui_breadcrumb_link_style(t, height, focus[1], disabled))
    ui.interactive(id, node)
    breadcrumb_icon_and_text(ui, self.has_icon, &self.icon_source, self.text, color)
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_LINK)
    access.label = self.text
    access.disabled = disabled
    return response
}

// Ui::icon_and_text.
fn breadcrumb_icon_and_text(ptr<ui_core_t> ui, bool has_icon, ptr<icon_source_t> icon, ui_core_range_t text, render.color_t color) {
    var size = ui.theme.font_size_sm
    if has_icon { ui.icon_slot(icon, size + (2.0 as f32), color) }
    ui.text_leaf_range(text, size, color, false)
}
