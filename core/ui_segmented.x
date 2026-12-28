mod core

// Port of crates/cpui/src/ui/segmented.rs: a choice of exactly one among a few (Ui::segmented),
// shown side by side on a track along which a card slides to the chosen segment.
//
// Rust's V: PartialEq is an int. tabs::slide and tabs::card are core/ui_tabs.x's tabs_slide and
// ui_tabs_card_style.

// segmented.rs Segments: the segments of one control, across frames.
type segmented_state_t = struct {
    radio_ids_t items
    radio_ids_t last
    bool has_selected
    u64 selected
    bool has_was_selected
    u64 was_selected
    bool has_target
    u64 target
}

pub type ui_segmented_t = struct {
    ptr<ui_core_t> ui
    ptr<int> value
    int size
    bool fill
    bool has_label
    ui_core_range_t label
    bool has_description
    ui_core_range_t description
}

// SegmentedUi: where the segments are declared.
pub type ui_segmented_ui_t = struct {
    ptr<ui_core_t> ui
    ptr<int> value
    int size
    bool fill
    // The card slides to the chosen segment; until then that segment draws it itself.
    bool slides
    // The whole control is disabled, so a segment is not dimmed again.
    bool dimmed
    // The largest share shown of a segment before this one: the gap it keeps before it.
    f32 before
    bool changed
    ptr<segmented_state_t> segments
    // Set by begin, for end.
    u32 node
    u64 id
    int items
}

// Ui::segmented: a choice of exactly one `value` among a few side by side. A click, Space or
// Enter chooses; arrows choose the next, wrapping, and Home and End the first and last. Tab stops
// once, on the chosen one.
pub fn ui_core_t.segmented(*self, ptr<int> value):ui_segmented_t {
    return ui_segmented_t{ui: self, value: value, size: UI_SIZE_MEDIUM}
}

pub fn ui_segmented_t.small(self):ui_segmented_t {
    var s = self
    s.size = UI_SIZE_SMALL
    return s
}

pub fn ui_segmented_t.large(self):ui_segmented_t {
    var s = self
    s.size = UI_SIZE_LARGE
    return s
}

// Takes the width of its container, the segments sharing it.
pub fn ui_segmented_t.w_fill(self):ui_segmented_t {
    var s = self
    s.fill = true
    return s
}

pub fn ui_segmented_t.aria_label(self, string text):ui_segmented_t {
    var s = self
    s.has_label = true
    s.label = (*s.ui).push_text(text)
    return s
}

pub fn ui_segmented_t.aria_description(self, string text):ui_segmented_t {
    var s = self
    s.has_description = true
    s.description = (*s.ui).push_text(text)
    return s
}

// Declares the segments; returns whether the user chose another.
pub fn ui_segmented_t.children(self, fn(ptr<ui_segmented_ui_t>):void f):bool {
    var group = self.begin()
    f(&group)
    return self.end(&group)
}

// Segmented::children up to the segments, for declaring them without a closure.
pub fn ui_segmented_t.begin(self):ui_segmented_ui_t {
    var ui = self.ui
    var t = &ui.theme
    var id = (*ui).next_id(UI_KIND_CONTAINER)
    var segments = (*ui).local_box(ui_core_with_str(id, 'segments'), segmented_state_t{})
    segments.last = segments.items
    segments.items.len = 0
    segments.has_was_selected = segments.has_selected
    segments.was_selected = segments.selected
    segments.has_selected = false
    var moved = (*ui).roving_focus(&segments.last, true)
    segments.has_target = moved[0]
    segments.target = moved[1]
    var style = style_stack().h_px(ui_size_height(self.size, *t)).p(ui_toggle_inset()).bg(t.muted).rounded(t.radius).dimmed(*t, ui.disabled)
    if self.fill { style = style.w_fill() }
    var node = (*ui).open_plain(style)
    // Laid out as a widget, for where the card goes; it takes no input itself.
    (*ui).widget_add(id, node)
    var slides = false
    if segments.has_was_selected {
        var at = (*ui).tabs_slide(id, segments.was_selected, ui_toggle_inset(), 0.0)
        if at[0] {
            slides = true
            (*ui).leaf_plain(ui_tabs_card_mark_style(*t, at[2], at[3]).offset(at[1], 0.0))
        }
    }
    var items = ui.ctx.access.len()
    // Each segment keeps the gap before it, so that one hiding takes its gap along.
    var row = style_row().h_fill().items_stretch()
    if self.fill { row = row.w_fill() }
    (*ui).open_plain(row)
    return ui_segmented_ui_t{
        ui: ui,
        value: self.value,
        size: self.size,
        fill: self.fill,
        slides: slides,
        dimmed: ui.disabled,
        segments: segments,
        node: node,
        id: id,
        items: items,
    }
}

pub fn ui_segmented_t.end(self, ptr<ui_segmented_ui_t> group):bool {
    var ui = self.ui
    ui.tree.close()
    ui.tree.close()
    // The segments are its parts, so that a field names the whole.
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

pub type ui_segmented_item_t = struct {
    ptr<ui_core_t> ui
    ptr<ui_segmented_ui_t> group
    int choice
    ui_core_range_t text
    bool has_icon
    icon_source_t icon_id
    bool is_icon_only
    ui_core_range_t badge_text
    bool is_hidden
    ui_element_t el
}

// SegmentedUi::item: the segment for `value`.
pub fn ui_segmented_ui_t.item(*self, int value, string text):ui_segmented_item_t {
    return ui_segmented_item_t{ui: self.ui, group: self, choice: value, text: (*self.ui).push_text(text)}
}

// An icon before the text: icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_segmented_item_t.icon(self, icon_source_t icon):ui_segmented_item_t {
    var s = self
    s.has_icon = true
    s.icon_id = icon
    return s
}

// Only the icon, the text kept for assistive technology. Needs a tooltip.
pub fn ui_segmented_item_t.icon_only(self):ui_segmented_item_t {
    var s = self
    s.is_icon_only = true
    return s
}

// A small note after the text, such as a count or "new", told as its description.
pub fn ui_segmented_item_t.badge(self, string text):ui_segmented_item_t {
    var s = self
    s.badge_text = (*s.group.ui).push_text(text)
    return s
}

// Hides the segment, narrowing it away; it can no longer be chosen or focused, and assistive
// technology skips it.
pub fn ui_segmented_item_t.hidden(self, bool hidden):ui_segmented_item_t {
    var s = self
    s.is_hidden = hidden
    return s
}

@ui_element(ui_segmented_item_t, self, segmented_item_show)

// SegmentedItem::show.
fn ui_core_t.segmented_item_show(*self, ptr<ui_segmented_item_t> item):ui_core_response_t {
    var group = item.group
    var segments = group.segments
    var id = self.next_id(UI_KIND_BUTTON)
    var response = self.respond(id, !self.disabled)
    // How much of the segment shows, as it hides or shows again.
    var shown_target = 1.0 as f32
    if item.is_hidden { shown_target = 0.0 }
    var shown = self.animate_slower(id, 2, shown_target, ui_collapsible_reveal())
    if shown <= 0.0 { return response }
    var hidden = item.is_hidden
    var disabled = self.disabled || hidden
    var focused = false
    var ring = 0.0 as f32
    if !hidden {
        var fr = self.take_focus(id, keyset_activate())
        focused = fr[0]
        ring = fr[1]
    }
    var selected = *group.value == item.choice
    var chosen = response.clicked || self.activated(focused) || (segments.has_target && segments.target == id)
    if chosen && !selected && !disabled {
        *group.value = item.choice
        selected = true
        response.changed = true
        group.changed = true
    }
    var t = &self.theme
    var on_target = 0.0 as f32
    if selected { on_target = 1.0 }
    var hover_target = 0.0 as f32
    if response.hovered { hover_target = 1.0 }
    var on = self.animate(id, 0, on_target)
    var hover = self.animate(id, 1, hover_target)
    var height = ui_size_height(group.size, *t)
    var font = ui_size_font(group.size, *t)
    var icon_only = item.is_icon_only && item.has_icon
    var px = ui_size_padding(group.size, *t) * 10.0 / 14.0
    var gap = t.spacing * 0.75
    var faded = 1.0 as f32
    if self.disabled && !group.dimmed { faded = t.disabled_opacity }
    var style = style_row().px(px).with_gap(gap).center().rounded(t.radius_sm).focus_ring(*t, ring).with_opacity(faded * shown)
    var before = group.before
    if shown < before { before = shown }
    var space = ui_toggle_inset() * before
    if space > 0.0 { self.leaf_plain(style_default().w_px(space)) }
    if shown > group.before { group.before = shown }
    var has_badge = item.badge_text.end > item.badge_text.start
    // A square, unless a badge follows the icon.
    var square = icon_only && !has_badge
    var side = height - 2.0 * ui_toggle_inset()
    if square { style = style.w_px(side).p(0.0) }
    if group.fill { style = style.w(sizing_grow(shown)) }
    if shown < 1.0 {
        // Narrowed from its full width, which its content gives.
        if !group.fill {
            var full = side
            if !square {
                var icon = 0.0 as f32
                if item.has_icon { icon = font + 2.0 }
                var label = 0.0 as f32
                if !icon_only { label = self.measure(item.text, font) }
                var mark = 0.0 as f32
                if has_badge { mark = self.measure(item.badge_text, t.font_size_sm) }
                var parts = 0
                if icon > 0.0 { parts += 1 }
                if label > 0.0 { parts += 1 }
                if mark > 0.0 { parts += 1 }
                var gaps = 0.0 as f32
                if parts > 1 { gaps = gap * ((parts - 1) as f32) }
                full = 2.0 * px + icon + label + mark + gaps
            }
            style = style.w_px(full * shown)
        }
        style = style.overflow_hidden()
    }
    // Until the card slides, before the first layout, the chosen segment draws it itself.
    if !group.slides && on > 0.0 {
        style = style.bg(t.surface.alpha(on)).with_shadow(4.0, 1.0, t.shadow.alpha(t.shadow.a * on))
    }
    var node = self.open_plain(style)
    if selected {
        segments.has_selected = true
        segments.selected = id
    }
    if !disabled {
        self.widget_add(id, node)
        // One Tab stop: the chosen segment, else the first, of those that can take focus.
        var has_stop = false
        var stop = 0 as u64
        if segments.has_was_selected && segments.last.contains(segments.was_selected) {
            has_stop = true
            stop = segments.was_selected
        } else if segments.last.len > 0 {
            has_stop = true
            stop = segments.last.ids[0]
        }
        var first = !has_stop && segments.items.len == 0
        self.radio_focus_item(id, node, focused || (has_stop && stop == id) || first)
        segments.items.push(id)
    } else if !hidden {
        self.focus_order(id, node)
    }
    var lit = hover
    if on > lit { lit = on }
    var color = t.muted_foreground.mix(t.foreground, lit)
    if item.has_icon { self.icon_slot(&item.icon_id, font + 2.0, color) }
    if !icon_only { self.text_leaf_range(item.text, font, color, false) }
    if has_badge { self.text_leaf_range(item.badge_text, t.font_size_sm, t.muted_foreground, false) }
    self.tree.close()
    if hidden { return response }
    var access = self.describe(id, node, ACCESS_ROLE_RADIO_BUTTON)
    access.label = item.text
    access.set_toggled(selected)
    access.description = item.badge_text
    access.disabled = disabled
    return response
}

