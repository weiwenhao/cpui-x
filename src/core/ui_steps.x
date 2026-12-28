mod core

import cpui.src.font.{font_weight_medium}
import cpui.src.icons

// Port of crates/cpui/src/ui/steps.rs: the stages of a task done one after another, such as the
// pages of a wizard. The styles and colors are ui_step_* in ui_widget_data_core.x.
//
//   ui.steps(1).children(fn(ptr<core.ui_steps_ui_t> steps) {
//       steps.item('Account').show()
//       steps.item('Profile').description('Name and photo').show()
//   })

// Steps, declared with Ui::steps: `current` is the step being done (zero-based).
pub type ui_steps_t = struct {
    ptr<ui_core_t> ui
    int current
    bool is_vertical
}

// Declares the steps (StepsUi).
pub type ui_steps_ui_t = struct {
    ptr<ui_core_t> ui
    int current
    bool vertical
    int count
    bool has_last
    int last
    u64 id
    u32 node
    ui_core_range_t label
}

// A step, shown by `show` or `response` (Element's drop).
pub type ui_step_item_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t title
    bool has_description
    ui_core_range_t text
    bool has_icon
    icon_source_t icon_source
    bool is_failed
    int state
    int index
    bool vertical
    ui_element_t el
}

pub fn ui_core_t.steps(*self, int current):ui_steps_t {
    return ui_steps_t{ui: self, current: current}
}

// One step under another, each with the line down to the next.
pub fn ui_steps_t.vertical(self):ui_steps_t {
    var s = self
    s.is_vertical = true
    return s
}

pub fn ui_steps_t.children(self, fn(ptr<ui_steps_ui_t>):void f) {
    var steps = self.children_begin()
    f(&steps)
    steps.children_end()
}

// Steps::children up to `f`.
pub fn ui_steps_t.children_begin(self):ui_steps_ui_t {
    var ui = self.ui
    var t = ui.theme
    var label = ui.push_text(ui.locale.steps)
    var id = ui.next_id(UI_KIND_CONTAINER)
    var style = style_row().w_fill().items_start().with_gap(t.spacing)
    if self.is_vertical { style = style_column().w_fill() }
    var node = ui.open_plain(style)
    ui.nested_enter(id)
    return ui_steps_ui_t{ui: ui, current: self.current, vertical: self.is_vertical, id: id, node: node, label: label}
}

// Steps::children after `f`.
pub fn ui_steps_ui_t.children_end(self) {
    var ui = self.ui
    ui.nested_leave()
    ui.tree.close()
    // In a column, each step draws the line down to the next: the last has none to draw to.
    if self.vertical && self.has_last {
        var at = self.last
        for at < ui.elements.len() {
            // The step writes it to the end.
            if ui.tree.how[at] == SLOT_LATE && ui.elements[at].kind == UI_CORE_CONTENT_RULE {
                ui.tree.nodes[at].style.has_background = false
                break
            }
            at += 1
        }
    }
    var access = ui.describe(self.id, self.node, ACCESS_ROLE_LIST)
    access.label = self.label
    access.set_size_of_set(self.count)
}

// The next step, named `text`.
pub fn ui_steps_ui_t.item(*self, string text):ui_step_item_t {
    var index = self.count
    self.count += 1
    var state = ui_step_state(index, self.current)
    var ui = self.ui
    var t = ui.theme
    if index > 0 && !self.vertical {
        // The line from the step before, as far down as the middle of the markers.
        ui.open_plain(ui_step_slot_style(t))
        ui.leaf(ui_step_rule_style(t, ui_step_connector_color(t, state)), 0.0, 0.0, ui_core_content_rule())
        ui.tree.close()
    }
    var title = ui.push_text(text)
    self.has_last = true
    self.last = ui.tree.nodes.len()
    return ui_step_item_t{ui: ui, title: title, state: state, index: index, vertical: self.vertical}
}

// What the step is about, under its name.
pub fn ui_step_item_t.description(self, string text):ui_step_item_t {
    var s = self
    s.has_description = true
    s.text = self.ui.push_text(text)
    return s
}

// An icon in the marker in place of the number or the mark: icon_named(icons.ICON_*) or
// icon_bitmap(bitmap).
pub fn ui_step_item_t.icon(self, icon_source_t icon):ui_step_item_t {
    var s = self
    s.has_icon = true
    s.icon_source = icon
    return s
}

// Marks the step as failed: a cross in a danger marker.
pub fn ui_step_item_t.failed(self, bool failed):ui_step_item_t {
    var s = self
    s.is_failed = failed
    return s
}

@ui_element_own(ui_step_item_t, self)

// StepItem::show.
fn ui_step_item_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var t = ui.theme
    var id = ui.next_id(UI_KIND_ROW)
    var response = ui.respond(id, false)
    var size = t.control_height_sm
    var state = self.state
    var failed = self.is_failed
    var vertical = self.vertical
    // What the marker is filled with, what is drawn on it, and the color of the name.
    var colors = ui_step_colors(t, state, failed)
    var node = ui.open_plain(ui_step_row_style(t, vertical))
    ui.widget_add(id, node)
    ui.ctx.register_decoration(id, node)
    if vertical {
        // The line down to the next step, from under the marker to the bottom of the step,
        // whose text keeps the steps apart.
        ui.tree.late = true
        ui.leaf(ui_step_vertical_rule_style(t, state), 0.0, 0.0, ui_core_content_rule())
    }
    ui.nested_enter(id)
    // The circle: filled once reached, holding the icon, or else a check mark once done, a
    // cross once failed, or the number.
    ui.open_plain(ui_step_marker_style(t, state, failed))
    var glyph = ui_step_glyph_size(t)
    if self.has_icon {
        ui.icon_slot(&self.icon_source, glyph, colors.on_fill)
    } else if failed {
        ui.icon_leaf(icons.ICON_CLOSE, glyph, colors.on_fill)
    } else if state == STEP_DONE {
        ui.icon_leaf(icons.ICON_CHECK, glyph, colors.on_fill)
    } else {
        var mark = ui.text_mark()
        ui.write_int(self.index + 1)
        ui.text_leaf_range(ui_core_range_t{start: mark, end: ui.text_mark()}, t.font_size_sm, colors.on_fill, true)
    }
    ui.tree.close()
    ui.open_plain(ui_step_text_style(t, vertical))
    // The name level with the middle of the marker, so that names line up across a row whether
    // or not a step has a description.
    ui.open_plain(ui_step_name_row_style(t))
    var name = ui.text_from(self.title).text_color(colors.name)
    if state == STEP_CURRENT { name = name.font_weight(font_weight_medium()) }
    name.show()
    ui.tree.close()
    if self.has_description {
        var text = ui.text_from(self.text).text_sm().text_color(t.muted_foreground)
        if vertical { text = text.width(sizing_fill()) }
        text.show()
    }
    ui.tree.close()
    ui.nested_leave()
    ui.tree.close()
    var label = self.title
    if failed {
        label = steps_push_name(ui, ui.locale.step_failed, self.title)
    } else if state == STEP_DONE {
        label = steps_push_name(ui, ui.locale.step_done, self.title)
    }
    var access = ui.describe(id, node, ACCESS_ROLE_LIST_ITEM)
    access.label = label
    access.set_position_in_set(self.index)
    access.speaks = true
    if self.has_description { access.description = self.text }
    if state == STEP_CURRENT { access.set_current(ACCESS_ARIA_CURRENT_STEP) }
    return response
}

// Ui::push_step_name: the pattern with {step} replaced by the title, which is in
// Context::strings already and is copied from there without a string of its own.
fn steps_push_name(ptr<ui_core_t> ui, string pattern, ui_core_range_t title):ui_core_range_t {
    var start = ui.text_mark()
    var at = steps_find(pattern, '{step}')
    var before = 0
    var after = 0
    if at >= 0 {
        before = at
        after = at + 6
    }
    ui.write_bytes(pattern.ref(), before)
    // The title is in Context::strings already: write_bytes copies it before it frees an arena
    // it outgrows.
    ui.write_bytes((ui.strings.ref() as int + title.start as int) as anyptr, (title.end - title.start) as int)
    ui.write_bytes((pattern.ref() as int + after) as anyptr, pattern.len() - after)
    return ui_core_range_t{start: start, end: ui.text_mark()}
}

fn steps_find(string text, string needle):int {
    var n = needle.len()
    var at = 0
    for at + n <= text.len() {
        var i = 0
        for i < n && text[at + i] == needle[i] {
            i += 1
        }
        if i == n { return at }
        at += 1
    }
    return -1
}
