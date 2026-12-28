mod core


import cpui.src.font.{font_weight_medium}

// Port of crates/cpui/src/ui/accordion.rs: sections under one another, one open at a time unless
// told otherwise. An open index of -1 stands for Rust's None.

// Accordion: an accordion being set up, declared by `children`.
pub type ui_accordion_t = struct {
    ptr<ui_core_t> ui
    bool is_multiple
    // The open section the app keeps (Accordion::value), or null for the one Ui::local keeps.
    ptr<int> bound
    int default_index
}

// Ui::accordion: sections with one open at a time, none at first.
pub fn ui_core_t.accordion(*self):ui_accordion_t {
    return ui_accordion_t{ui: self, bound: null, default_index: -1}
}

// Accordion::multiple: each section opens and closes on its own.
pub fn ui_accordion_t.multiple(self):ui_accordion_t {
    var a = self
    a.is_multiple = true
    return a
}

// Accordion::value: the app keeps which section is open (-1 for none).
pub fn ui_accordion_t.value(self, ptr<int> value):ui_accordion_t {
    var a = self
    a.bound = value
    return a
}

// Accordion::default_open: the section open at first.
pub fn ui_accordion_t.default_open(self, int index):ui_accordion_t {
    var a = self
    a.default_index = index
    return a
}

// AccordionUi: declares the sections of an accordion with `item`.
pub type ui_accordion_ui_t = struct {
    ptr<ui_core_t> ui
    bool is_multiple
    int default_index
    int open
    int count
    int focused
}

// AccordionItem: a section being set up, declared by `children`.
pub type ui_accordion_item_t = struct {
    ptr<ui_core_t> ui
    ptr<ui_accordion_ui_t> sections
    ui_core_range_t title
}

// Accordion::children: the sections, which `f` declares with AccordionUi::item.
pub fn ui_accordion_t.children(self, fn(ptr<ui_accordion_ui_t>):void f):void {
    var ui = self.ui
    var group = ui.next_id(UI_KIND_ACCORDION)
    var kept = ui.local_mut_pair(group, 'open', self.default_index)
    var before = *kept
    if self.bound != null { before = *self.bound }
    var node = ui.open_plain(style_column().w_fill())
    ui.nested_enter(group)
    var sections = ui_accordion_ui_t{ui: ui, is_multiple: self.is_multiple, default_index: self.default_index, open: before, count: 0, focused: -1}
    f(&sections)
    ui.nested_leave()
    ui.tree.close()
    ui.describe(group, node, ACCESS_ROLE_GROUP)
    if sections.open != before {
        if self.bound != null {
            *self.bound = sections.open
        } else {
            // Boxed: the sections' own locals leave it where it was.
            *kept = sections.open
        }
    }
    // Arrows move between the titles, stopping at the ends.
    if sections.focused >= 0 {
        var at = sections.focused
        var to = ui_accordion_focus_keys(ui.ctx.input.widget_keys(), at, sections.count)
        if to != at {
            ui.ctx.focus.focus_set = true
            ui.ctx.focus.focus = ui_core_with_kind_count(group, UI_KIND_COLLAPSE, to as u32)
            ui.ctx.focus.focus_visible = true
            ui.ctx.focus.reveal_focus = true
        }
    }
}

// AccordionUi::item: a section titled `title`.
pub fn ui_accordion_ui_t.item(*self, string title):ui_accordion_item_t {
    var ui = self.ui
    var text = ui.push_text(title)
    return ui_accordion_item_t{ui: ui, sections: self, title: text}
}

// AccordionItem::children: declares the title, and the content with `f` while open or closing.
// Returns whether `f` ran (Rust's Option<R>).
pub fn ui_accordion_item_t.children(self, fn(ptr<ui_core_t>):void f):bool {
    var ui = self.ui
    var s = self.sections
    var index = s.count
    s.count += 1
    var id = ui.next_id(UI_KIND_COLLAPSE)
    var frame = ui.frame
    var open = false
    if s.is_multiple {
        var entry = ui.ctx.toggle_entry(id, s.default_index == index, frame)
        entry.seen = frame
        open = entry.open
    } else {
        open = s.open == index
    }
    var response = ui.respond(id, !ui.disabled)
    var keys = keyset_activate() | input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END)
    var fr = ui.take_focus(id, keys)
    var focused = fr[0]
    if focused { s.focused = index }
    if response.clicked || ui.activated(focused) {
        open = !open
        if s.is_multiple {
            ui.ctx.set_toggle(id, open, frame)
        } else if open {
            s.open = index
        } else {
            s.open = -1
        }
    }
    var target = 0.0 as f32
    if open { target = 1.0 as f32 }
    var turn = ui.animate_slower(id, 0, target, ui_collapsible_reveal())
    var lit = 0.0 as f32
    if response.hovered { lit = 1.0 as f32 }
    var hover = ui.animate(id, 1, lit)
    // A line between sections, none above the first.
    if index > 0 { ui.separator() }
    var disabled = ui.disabled
    // The title floats between the lines, so that its hover fill is rounded on all sides.
    ui.open_plain(ui_accordion_header_outer_style())
    var node = ui.open_plain(ui_accordion_header_style(ui.theme, hover, fr[1], disabled))
    ui.interactive(id, node)
    ui.nested_enter(id)
    ui.text_from(self.title).font_weight(font_weight_medium()).truncate().width(sizing_fill()).show()
    // Points down while closed and up while open.
    ui.chevron(ui_collapsible_arrow(), ui_accordion_arrow_angle(turn))
    ui.part_of_parent()
    ui.nested_leave()
    ui.tree.close()
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_BUTTON)
    access.label = self.title
    access.set_expanded(open)
    // In line with the title.
    var body = ui_accordion_body_style(ui.theme)
    return ui.revealed(ui_core_with_str(id, 'body'), open, turn, body, f)
}
