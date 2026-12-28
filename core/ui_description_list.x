mod core

// Port of crates/cpui/src/ui/description_list.rs: read-only values beside their labels, such as
// the details of an order.
//
//   ui.description_list().children(fn(ptr<core.ui_description_list_ui_t> list) {
//       list.item('Status').text('Shipped')
//       list.item('Customer').children(fn(ptr<core.ui_core_t> ui) { ui.button('Ada').link().show() })
//   })
//
// Nax has no generic closure results: a value whose result the caller needs (a click) is
// declared between `children_begin()` and `children_end()` instead of in a closure.

// A description list, declared with Ui::description_list.
pub type ui_description_list_t = struct {
    ptr<ui_core_t> ui
    bool is_vertical
}

// Declares the items of a description list (DescriptionListUi).
pub type ui_description_list_ui_t = struct {
    ptr<ui_core_t> ui
    u64 id
    u32 node
}

// A label waiting for its value; created by ui_description_list_ui_t.item.
pub type ui_description_item_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t label
}

// The value of an item whose widgets are declared between children_begin and children_end.
pub type ui_description_value_t = struct {
    ptr<ui_core_t> ui
    u64 id
    u32 value
}

// Read-only values beside their labels. The muted labels share a column sized to the widest
// label where space allows; the list stacks all labels above their values if the two columns
// cannot fit. Screen readers read it as a description list, each label as the term its value
// describes.
pub fn ui_core_t.description_list(*self):ui_description_list_t {
    return ui_description_list_t{ui: self, is_vertical: false}
}

// Always puts each label above its value, letting text wrap to the panel's width.
pub fn ui_description_list_t.vertical(self):ui_description_list_t {
    var l = self
    l.is_vertical = true
    return l
}

// Declares the items with `f`.
pub fn ui_description_list_t.children(self, fn(ptr<ui_description_list_ui_t>):void f) {
    var list = self.children_begin()
    f(&list)
    list.children_end()
}

// DescriptionList::children up to `f`: the list's column, its pairs, and its scope.
pub fn ui_description_list_t.children_begin(self):ui_description_list_ui_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_CONTAINER)
    var style = ui_description_list_style(ui.theme)
    var node = ui.open_own(&style)
    var list = &ui.tree.nodes[node]
    if self.is_vertical { list.pairs = PAIR_LIST_STACKED as u8 } else { list.pairs = PAIR_LIST_UNSTACKED as u8 }
    list.yields = true
    ui.nested_enter(id)
    return ui_description_list_ui_t{ui: ui, id: id, node: node}
}

// DescriptionList::children after `f`.
pub fn ui_description_list_ui_t.children_end(self) {
    var ui = self.ui
    ui.nested_leave()
    ui.tree.close()
    ui.describe(self.id, self.node, ACCESS_ROLE_DESCRIPTION_LIST)
}

// An item named `label`, whose value is given to `text` or declared by `children`.
pub fn ui_description_list_ui_t.item(*self, string label):ui_description_item_t {
    return ui_description_item_t{ui: self.ui, label: self.ui.push_text(label)}
}

// An item named by what write_* put in Context::strings since `mark` (format_args).
pub fn ui_description_list_ui_t.item_written(*self, u32 mark):ui_description_item_t {
    return ui_description_item_t{ui: self.ui, label: ui_core_range_t{start: mark, end: self.ui.text_mark()}}
}

// Identifies the items in `f` by `key`, so that focus and other widget state stay with an item
// that moves, appears or disappears (Ui::key).
pub fn ui_description_list_ui_t.key(*self, u64 key, fn(ptr<ui_description_list_ui_t>):void f) {
    self.ui.key_enter(key)
    f(self)
    self.ui.key_leave()
}

pub fn ui_description_list_ui_t.key_begin(*self, u64 key) {
    self.ui.key_enter(key)
}

pub fn ui_description_list_ui_t.key_end(*self) {
    self.ui.key_leave()
}

// Places the item with `text` as its value.
pub fn ui_description_item_t.text(self, string text) {
    var value = self.place(true)
    // As wide as its place, so that a long word such as a path breaks in it.
    value.ui.text(text).width(sizing_fill()).show()
    value.children_end()
}

// Places the item with what write_* put in Context::strings since `mark` as its value.
pub fn ui_description_item_t.text_written(self, u32 mark) {
    var text = ui_core_range_t{start: mark, end: self.ui.text_mark()}
    var value = self.place(true)
    value.ui.text_range(text).width(sizing_fill()).show()
    value.children_end()
}

// Places the item with the value declared by `f`, such as a badge, a link or a button.
pub fn ui_description_item_t.children(self, fn(ptr<ui_core_t>):void f) {
    var value = self.place(false)
    f(value.ui)
    value.children_end()
}

// Places the item and opens its value, whose widgets follow until children_end.
pub fn ui_description_item_t.children_begin(self):ui_description_value_t {
    return self.place(false)
}

// DescriptionItem::place up to `f`: the item's row, its term, and the opened value.
fn ui_description_item_t.place(self, bool text_value):ui_description_value_t {
    var ui = self.ui
    var t = ui.theme
    var id = ui.next_id(UI_KIND_FIELD)
    var row_style = ui_description_item_style(t)
    var row = ui.open_own(&row_style)
    ui.tree.nodes[row].pairs = PAIR_ROW as u8
    var size = t.font_size
    if ui.has_text_size { size = ui.text_size }
    var term = ui.label_text(self.label, size, ui_description_label_color(t), true)
    // Labels can break long words, but leave an em for readable horizontal layout.
    var node = &ui.tree.nodes[term]
    node.yields = true
    node.style = node.style.min_w(ui_description_term_min_width(node.content_w, size))
    var term_access = ui.describe(ui_core_with_str(id, 'label'), term, ACCESS_ROLE_TERM)
    term_access.label = self.label
    var value_style = ui_description_value_style()
    var value = ui.open_own(&value_style)
    // Text values can break long words; custom widgets keep their layout minimum.
    ui.tree.nodes[value].yields = text_value
    ui.nested_enter(id)
    return ui_description_value_t{ui: ui, id: id, value: value}
}

// DescriptionItem::place after `f`.
pub fn ui_description_value_t.children_end(self) {
    var ui = self.ui
    ui.nested_leave()
    ui.tree.close()
    ui.tree.close()
    ui.describe(self.id, self.value, ACCESS_ROLE_DEFINITION)
}
