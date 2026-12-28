mod core

// Port of crates/cpui/src/ui/radio.rs: Radio (Ui::radio), RadioGroup (Ui::radio_group) and its
// items, and Ui::roving_focus, which toggle groups and segmented controls share.
//
// Rust's V: PartialEq is an int here (an enum's value, an index). A group of radios is told apart
// by where its value is stored, as in Rust.

// The most items a group tracks for its arrows; further ones still take clicks and Tab.
pub const RADIO_GROUP_ITEMS = 64

fn radio_arrows():u64 {
    var one = 1 as u64
    return (one << (KEY_UP as u64)) | (one << (KEY_DOWN as u64)) | (one << (KEY_LEFT as u64)) | (one << (KEY_RIGHT as u64))
}

fn radio_ends():u64 {
    var one = 1 as u64
    return radio_arrows() | (one << (KEY_HOME as u64)) | (one << (KEY_END as u64))
}

// The ids of a group's items this pass and the last, kept in its local.
pub type radio_ids_t = struct {
    [u64;64] ids
    int len
}

fn radio_ids_t.push(*self, u64 id):void {
    if self.len < RADIO_GROUP_ITEMS {
        self.ids[self.len] = id
        self.len += 1
    }
}

fn radio_ids_t.contains(*self, u64 id):bool {
    var i = 0
    for i < self.len {
        if self.ids[i] == id { return true }
        i += 1
    }
    return false
}

// Ui::roving_focus: arrow keys move focus among `items` when one of them has it, wrapping; with
// `ends`, Home and End go to the first and last. Returns the item focus moved to.
pub fn ui_core_t.roving_focus(*self, ptr<radio_ids_t> items, bool ends):(bool, u64) {
    var ctx = &self.ctx
    if !ctx.focus.focus_set { return (false, 0) }
    var n = items.len
    var at = -1
    var i = 0
    for i < n {
        if items.ids[i] == ctx.focus.focus {
            at = i
            break
        }
        i += 1
    }
    if at < 0 { return (false, 0) }
    if ends { ctx.claim_keys(radio_ends()) } else { ctx.claim_keys(radio_arrows()) }
    var start = at
    var keys = ctx.input.widget_keys()
    var k = 0
    for k < keys.len() {
        var key = keys[k]
        if key == KEY_UP || key == KEY_LEFT {
            at = (at + n - 1) % n
        } else if key == KEY_DOWN || key == KEY_RIGHT {
            at = (at + 1) % n
        } else if ends && key == KEY_HOME {
            at = 0
        } else if ends && key == KEY_END {
            at = n - 1
        }
        k += 1
    }
    if at == start { return (false, 0) }
    ctx.focus.focus = items.ids[at]
    ctx.focus.focus_visible = true
    ctx.focus.reveal_focus = true
    return (true, items.ids[at])
}

// Ui::focus_item: as focus_order, for an item of a group that Tab enters once: where not its
// `stop`, Tab passes over it, though the app, a click and the arrows focus it.
pub fn ui_core_t.radio_focus_item(*self, u64 id, u32 node, bool stop):void {
    self.focus_order(id, node)
    if !stop && !self.disabled { self.ctx.tab_skipped.push(id) }
}

// radio.rs Group: the radios of one value, across a pass.
type radio_group_state_t = struct {
    u64 pass
    radio_ids_t items
    radio_ids_t last
    bool selected
    bool was_selected
    bool has_target
    u64 target
}

// ---------------------------------------------------------------------------
// Radio
// ---------------------------------------------------------------------------

pub type ui_radio_t = struct {
    ptr<ui_core_t> ui
    ptr<int> current
    int value
    ui_core_range_t text
    ui_element_t el
    // A RadioItem: the group's changed flag.
    ptr<bool> group_changed
}

// Ui::radio: one option of `current`, selected when it equals `value`. Choosing it (a click,
// Space or Enter) sets `current`. Radios of the same `current` are a group: arrows move along it,
// choosing as they go, and Tab stops once, on the selected one.
pub fn ui_core_t.radio(*self, ptr<int> current, int value, string text):ui_radio_t {
    return ui_radio_t{ui: self, current: current, value: value, text: self.push_text(text)}
}

@ui_element(ui_radio_t, self, radio_item_show)

// RadioItem::show: the radio, and the group changes with it.
fn ui_core_t.radio_item_show(*self, ptr<ui_radio_t> r):ui_core_response_t {
    var response = self.radio_show(r)
    if r.group_changed != null && response.changed { *r.group_changed = true }
    return response
}

// Radio::show.
fn ui_core_t.radio_show(*self, ptr<ui_radio_t> r):ui_core_response_t {
    var id = self.next_id(UI_KIND_RADIO)
    var disabled = self.disabled
    var response = self.respond(id, !disabled)
    // The type too, as a struct and its first field share an address.
    var key = ui_core_with_str(id_add(ui_core_with_str(id_root(), 'radio-group'), r.current as anyptr as u64), 'int')
    var pass = self.ctx.frames
    var group = self.local_box(key, radio_group_state_t{})
    // The group's first radio this pass handles the keys, before any target is declared.
    if group.pass != pass {
        group.pass = pass
        group.last = group.items
        group.items.len = 0
        group.was_selected = group.selected
        group.selected = false
        var moved = self.roving_focus(&group.last, false)
        group.has_target = moved[0]
        group.target = moved[1]
    }
    var fr = self.take_focus(id, keyset_activate())
    var focused = fr[0]
    var ring = fr[1]
    var selected = *r.current == r.value
    var target = group.has_target && group.target == id && !disabled
    if (response.clicked || self.activated(focused) || target) && !selected {
        *r.current = r.value
        selected = true
        response.changed = true
    }
    var theme = &self.theme
    var on_target = 0.0 as f32
    if selected { on_target = 1.0 }
    var on = self.animate(id, 0, on_target)
    var hover = self.fade(id, 1, response.hovered && !disabled, 1.0)
    var size = theme.font_size + 2.0
    var node = self.open_plain(style_row().with_gap(8.0).dimmed(*theme, disabled))
    if !disabled {
        self.widget_add(id, node)
        var first = !group.was_selected && !group.has_target && group.items.len == 0
        self.radio_focus_item(id, node, focused || selected || first)
        group.items.push(id)
        if selected { group.selected = true }
    } else {
        self.focus_order(id, node)
    }
    // The ring goes around the circle, not the label.
    var circle = ui_core_content_t{}
    circle.kind = UI_CORE_CONTENT_RADIO
    circle.radio_on = on
    circle.radio_hover = hover
    self.leaf(style_default().w_px(size).h_px(size).rounded(size / 2.0).focus_ring(*theme, ring), 0.0, 0.0, circle)
    self.text_leaf_range(r.text, theme.font_size, theme.foreground, false)
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_RADIO_BUTTON)
    access.label = r.text
    access.set_toggled(selected)
    access.disabled = disabled
    return response
}

// ---------------------------------------------------------------------------
// RadioGroup
// ---------------------------------------------------------------------------

pub type ui_radio_group_t = struct {
    ptr<ui_core_t> ui
    ptr<int> value
    bool is_horizontal
    bool has_label
    ui_core_range_t label
    bool has_description
    ui_core_range_t description
}

// RadioGroupUi: where the items of a radio group are declared.
pub type ui_radio_group_ui_t = struct {
    ptr<ui_core_t> ui
    ptr<int> value
    bool changed
    // Set by begin, for end.
    u32 node
    u64 id
    int items
}

// Ui::radio_group: radios for one `value`, laid out together and told as one group, which a
// field names. `children` returns whether the user chose another.
pub fn ui_core_t.radio_group(*self, ptr<int> value):ui_radio_group_t {
    return ui_radio_group_t{ui: self, value: value}
}

// Side by side, wrapping, instead of one under another.
pub fn ui_radio_group_t.horizontal(self):ui_radio_group_t {
    var g = self
    g.is_horizontal = true
    return g
}

pub fn ui_radio_group_t.aria_label(self, string text):ui_radio_group_t {
    var g = self
    g.has_label = true
    g.label = (*g.ui).push_text(text)
    return g
}

pub fn ui_radio_group_t.aria_description(self, string text):ui_radio_group_t {
    var g = self
    g.has_description = true
    g.description = (*g.ui).push_text(text)
    return g
}

pub fn ui_radio_group_t.children(self, fn(ptr<ui_radio_group_ui_t>):void f):bool {
    var group = self.begin()
    f(&group)
    return self.end(&group)
}

// RadioGroup::children up to the items, for declaring them without a closure; end closes it.
pub fn ui_radio_group_t.begin(self):ui_radio_group_ui_t {
    var ui = self.ui
    var t = &ui.theme
    var style = style_column().with_gap(t.spacing)
    if self.is_horizontal { style = style_row().flex_wrap().with_gap(t.spacing * 2.0) }
    var node = (*ui).open_plain(style)
    var id = (*ui).next_id(UI_KIND_CONTAINER)
    return ui_radio_group_ui_t{ui: ui, value: self.value, node: node, id: id, items: ui.ctx.access.len()}
}

pub fn ui_radio_group_t.end(self, ptr<ui_radio_group_ui_t> group):bool {
    var ui = self.ui
    ui.tree.close()
    // The radios are its parts, so that a field names the whole.
    var i = group.items
    for i < ui.ctx.access.len() {
        var a = &ui.ctx.access[i]
        if !a.has_owner { a.set_owner(group.id) }
        i += 1
    }
    var access = (*ui).describe(group.id, group.node, ACCESS_ROLE_RADIO_GROUP)
    if self.has_label { access.label = self.label }
    if self.has_description { access.description = self.description }
    return group.changed
}

// RadioGroupUi::item: a radio of the group's value.
pub fn ui_radio_group_ui_t.item(*self, int value, string text):ui_radio_t {
    var r = (*self.ui).radio(self.value, value, text)
    r.group_changed = &self.changed
    return r
}
