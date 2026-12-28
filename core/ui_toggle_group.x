mod core

// Port of crates/cpui/src/ui/toggle_group.rs: ToggleGroup (Ui::toggle_group and
// Ui::multi_toggle_group) and its items, and toggle.rs Face, which draws each toggle.
//
// Rust's V: PartialEq is an int: Option<V> is a toggle_choice_t, Vec<V> a vec<int>.

// ---------------------------------------------------------------------------
// toggle.rs Face
// ---------------------------------------------------------------------------

pub type toggle_face_t = struct {
    ui_core_range_t text
    icon_source_t icon
    // size, outline, has_icon, icon_only, and inside: in a group's border, as high as it and
    // less rounded.
    toggle_state_t state
    bool tab_stop
}

// Face::show up to its `press`: the id, the response with `changed` set by a click, Space or
// Enter, and the focus ring. The caller works out whether it is pressed, then calls
// toggle_face_end.
pub type toggle_face_begin_t = struct {
    u64 id
    bool disabled
    ui_core_response_t response
    f32 ring
}

pub fn ui_core_t.toggle_face_begin(*self):toggle_face_begin_t {
    var id = self.next_id(UI_KIND_BUTTON)
    var disabled = self.disabled
    var response = self.respond(id, !disabled)
    var fr = self.take_focus(id, keyset_activate())
    response.changed = response.clicked || self.activated(fr[0])
    return toggle_face_begin_t{id: id, disabled: disabled, response: response, ring: fr[1]}
}

// Face::show after its `press`: clear at rest, a light fill under the pointer, and the secondary
// fill while pressed.
pub fn ui_core_t.toggle_face_end(*self, ptr<toggle_face_t> face, ptr<toggle_face_begin_t> b, bool pressed):void {
    var t = &self.theme
    var id = b.id
    var on_target = 0.0 as f32
    if pressed { on_target = 1.0 }
    var hover_target = 0.0 as f32
    if b.response.hovered { hover_target = 1.0 }
    var on = self.animate(id, 0, on_target)
    var hover = self.animate(id, 1, hover_target)
    var rest = t.muted.alpha(hover)
    var background = rest.mix(t.secondary, on)
    var lit = hover
    if on > lit { lit = on }
    var color = t.muted_foreground.mix(t.foreground, lit)
    var font = ui_size_font(face.state.size, *t)
    var icon_only = ui_toggle_icon_only(face.state)
    var style = ui_toggle_style(face.state, *t, false, 0.0, b.ring, b.disabled).bg(background)
    var node = self.open_plain(style)
    if !b.disabled { self.widget_add(id, node) }
    self.radio_focus_item(id, node, face.tab_stop)
    if face.state.has_icon { self.icon_slot(&face.icon, font + 2.0, color) }
    if !icon_only { self.text_leaf_range(face.text, font, color, false) }
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_BUTTON)
    access.label = face.text
    access.set_toggled(pressed)
    access.disabled = b.disabled
}

// ---------------------------------------------------------------------------
// ToggleGroup
// ---------------------------------------------------------------------------

// Option<V> of Ui::toggle_group: `has` false is None.
pub type toggle_choice_t = struct {
    bool has
    int value
}

// toggle_group.rs Roving: one Tab stop for the group, kept across frames.
type toggle_roving_t = struct {
    radio_ids_t last
    radio_ids_t items
    bool has_was_pressed
    u64 was_pressed
    bool has_pressed
    u64 pressed
    bool has_stop
    u64 stop
}

pub type ui_toggle_group_t = struct {
    ptr<ui_core_t> ui
    // Chosen::One, else Chosen::Many.
    ptr<toggle_choice_t> one
    ptr<vec<int>> many
    bool is_outline
    int size
    bool has_label
    ui_core_range_t label
    bool has_description
    ui_core_range_t description
}

// ToggleGroupUi: where the toggles of a group are declared.
pub type ui_toggle_group_ui_t = struct {
    ptr<ui_core_t> ui
    ptr<toggle_choice_t> one
    ptr<vec<int>> many
    bool outline
    int size
    bool changed
    ptr<toggle_roving_t> roving
    // Set by begin, for end.
    u32 node
    u64 id
    int items
}

// Ui::toggle_group: toggles for at most one choice. Pressing one sets `value` to it, and pressing
// it again clears it. Arrows move focus among them without pressing; Space and Enter press.
pub fn ui_core_t.toggle_group(*self, ptr<toggle_choice_t> value):ui_toggle_group_t {
    return ui_toggle_group_t{ui: self, one: value, size: UI_SIZE_MEDIUM}
}

// Ui::multi_toggle_group: toggles for any number of choices, each pressed while in `values`.
// Pressing one adds it to the end, or takes it out.
pub fn ui_core_t.multi_toggle_group(*self, ptr<vec<int>> values):ui_toggle_group_t {
    return ui_toggle_group_t{ui: self, many: values, size: UI_SIZE_MEDIUM}
}

// A border around the toggles, which sit inside it.
pub fn ui_toggle_group_t.outline(self):ui_toggle_group_t {
    var g = self
    g.is_outline = true
    return g
}

pub fn ui_toggle_group_t.small(self):ui_toggle_group_t {
    var g = self
    g.size = UI_SIZE_SMALL
    return g
}

pub fn ui_toggle_group_t.large(self):ui_toggle_group_t {
    var g = self
    g.size = UI_SIZE_LARGE
    return g
}

pub fn ui_toggle_group_t.aria_label(self, string text):ui_toggle_group_t {
    var g = self
    g.has_label = true
    g.label = (*g.ui).push_text(text)
    return g
}

pub fn ui_toggle_group_t.aria_description(self, string text):ui_toggle_group_t {
    var g = self
    g.has_description = true
    g.description = (*g.ui).push_text(text)
    return g
}

// Declares the toggles; returns whether the user pressed one.
pub fn ui_toggle_group_t.children(self, fn(ptr<ui_toggle_group_ui_t>):void f):bool {
    var group = self.begin()
    f(&group)
    return self.end(&group)
}

// ToggleGroup::children up to the toggles, for declaring them without a closure.
pub fn ui_toggle_group_t.begin(self):ui_toggle_group_ui_t {
    var ui = self.ui
    var t = &ui.theme
    var height = ui_size_height(self.size, *t)
    // With a border the toggles sit inside it; without, they stand side by side.
    var style = style_row().with_gap(2.0)
    if self.is_outline {
        style = style_row().h_px(height).p(ui_toggle_inset()).with_gap(2.0).items_stretch().border(1.0, t.border_strong).rounded(t.radius)
    }
    var node = (*ui).open_plain(style)
    var id = (*ui).next_id(UI_KIND_CONTAINER)
    var roving = (*ui).local_box(ui_core_with_str(id, 'roving'), toggle_roving_t{})
    roving.last = roving.items
    roving.items.len = 0
    roving.has_was_pressed = roving.has_pressed
    roving.was_pressed = roving.pressed
    roving.has_pressed = false
    // As in Radix: arrows move focus only, and pressing stays with Space and Enter, so that a
    // single choice can still be released.
    (*ui).roving_focus(&roving.last, true)
    // Entering the group lands on the focused toggle, else the first pressed one, else the first.
    var focus = ui.ctx.focus
    if focus.focus_set && roving.last.contains(focus.focus) {
        roving.has_stop = true
        roving.stop = focus.focus
    } else if roving.has_was_pressed {
        roving.has_stop = true
        roving.stop = roving.was_pressed
    } else if roving.last.len > 0 {
        roving.has_stop = true
        roving.stop = roving.last.ids[0]
    } else {
        roving.has_stop = false
    }
    return ui_toggle_group_ui_t{
        ui: ui,
        one: self.one,
        many: self.many,
        outline: self.is_outline,
        size: self.size,
        roving: roving,
        node: node,
        id: id,
        items: ui.ctx.access.len(),
    }
}

pub fn ui_toggle_group_t.end(self, ptr<ui_toggle_group_ui_t> group):bool {
    var ui = self.ui
    ui.tree.close()
    // The toggles are its parts, so that a field names the whole.
    var i = group.items
    for i < ui.ctx.access.len() {
        var a = &ui.ctx.access[i]
        if !a.has_owner { a.set_owner(group.id) }
        i += 1
    }
    var access = (*ui).describe(group.id, group.node, ACCESS_ROLE_GROUP)
    if self.has_label { access.label = self.label }
    if self.has_description { access.description = self.description }
    return group.changed
}

pub type ui_toggle_item_t = struct {
    ptr<ui_core_t> ui
    ptr<ui_toggle_group_ui_t> group
    int value
    toggle_face_t face
    ui_element_t el
}

// ToggleGroupUi::item: a toggle for `value`.
pub fn ui_toggle_group_ui_t.item(*self, int value, string text):ui_toggle_item_t {
    var state = toggle_state_t{size: self.size, inside: self.outline}
    var face = toggle_face_t{text: (*self.ui).push_text(text), state: state, tab_stop: true}
    return ui_toggle_item_t{ui: self.ui, group: self, value: value, face: face}
}

// An icon before the text: icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_toggle_item_t.icon(self, icon_source_t icon):ui_toggle_item_t {
    var item = self
    item.face.state.has_icon = true
    item.face.icon = icon
    return item
}

// Only the icon, the text kept for assistive technology. Needs a tooltip.
pub fn ui_toggle_item_t.icon_only(self):ui_toggle_item_t {
    var item = self
    item.face.state.icon_only = true
    return item
}

@ui_element(ui_toggle_item_t, self, toggle_item_show)

// ToggleItem::show.
fn ui_core_t.toggle_item_show(*self, ptr<ui_toggle_item_t> item):ui_core_response_t {
    var group = item.group
    var roving = group.roving
    // One Tab stop for the group: the focused item, else the first pressed one of last frame,
    // else the first.
    var id = self.peek_id(UI_KIND_BUTTON)
    var first = !roving.has_stop && roving.items.len == 0
    var focused_now = self.ctx.focus.focus_set && self.ctx.focus.focus == id
    item.face.tab_stop = focused_now || (roving.has_stop && roving.stop == id) || first
    var b = self.toggle_face_begin()
    var clicked = b.response.changed
    if clicked { group.changed = true }
    var value = item.value
    var pressed = false
    if group.one != null {
        var one = group.one
        var was = one.has && one.value == value
        if clicked {
            if was {
                one.has = false
            } else {
                one.has = true
                one.value = value
            }
        }
        pressed = was != clicked
    } else {
        var values = group.many
        var at = -1
        var i = 0
        for i < values.len() {
            if (*values)[i] == value {
                at = i
                break
            }
            i += 1
        }
        if clicked {
            if at >= 0 {
                var j = at
                for j + 1 < values.len() {
                    (*values)[j] = (*values)[j + 1]
                    j += 1
                }
                frame_vec_truncate(values, values.len() - 1)
            } else {
                values.push(value)
            }
        }
        pressed = (at >= 0) != clicked
    }
    self.toggle_face_end(&item.face, &b, pressed)
    if self.disabled { return b.response }
    roving.items.push(id)
    if pressed && !roving.has_pressed {
        roving.has_pressed = true
        roving.pressed = id
    }
    return b.response
}
