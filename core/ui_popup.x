mod core

import allocator as ac
import cpui.render as render

// Port of the machinery crates/cpui/src/ui/popup.rs shares among its popups, with the floating
// layers of ui.rs (Ui::float_layer, Ui::panel_layer, OverlayPlace) and the Context state they keep
// (context.rs popups, overlay_anchors, visible_anchor):
//
//   - Context::popups: the open popups by trigger id and the pass last seen (popup_toggle,
//     popup_dismissed, popup_is_open / popup_insert / popup_remove for ctx.popups.*);
//   - dismissal: dismissed (topmost Escape, or a press outside the panel, its popups and the
//     anchor), menu_toggle / menu_released_on (a menu opened by the press);
//   - float_shown / dialog_shown fades, inert_unless (inert_begin / inert_end), panel_style;
//   - float_layer and panel_layer (begin / end pairs, and closures), Place::following /
//     Place::at_pointer, the overlay anchors that ask for another layout when they move;
//   - Tooltip and Ui::tooltip_layer.
//
// Nax has no Drop and no closures returning values, so what Rust runs in a closure is a
// *_begin / *_end pair here, the state between them kept by the caller in the returned struct.
// The Ui fields popup.rs and menu.rs use (Ui::menu, chosen, menu_icons, popover, tooltip_pending,
// in_modal) live in ui_core_t.popup with the Context ones, since ui_core_t is both here.

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

// Context::popups: a popup open from the widget `id`, and the pass it was last declared in.
pub type ui_popup_entry_t = struct {
    u64 id
    u64 seen
}

// Context::overlay_anchors: the geometry an overlay used, so that a change asks for another
// layout pass: the widget, whether its visible rect was asked for, and the rect it had.
pub type ui_overlay_anchor_t = struct {
    u64 id
    render.rect_t rect
    bool visible
    bool has_rect
}

pub type ui_popup_state_t = struct {
    // Context side.
    vec<ui_popup_entry_t> popups
    vec<ui_overlay_anchor_t> overlay_anchors
    // Context::menus: the context menus open, where and the pass last seen (core/ui_popup_menu.x).
    vec<ui_context_menu_entry_t> menus
    // Context::context_menu_targets: the targets given a context menu this build.
    vec<u64> context_menu_targets
    // Context::text_menu: the edit menu of the text a right click was on (core/ui_text_menu.x).
    bool has_text_menu
    text_menu_t text_menu
    // Ui side, set up anew for every build (Ui::new).
    menu_scope_t menu
    bool has_menu
    // An item was chosen in the menu panel being declared.
    bool chosen
    // Ui::menu_icons: whether the rows of the panel keep room for an icon, and whether one has one.
    bool menu_icons_reserve
    bool menu_icons_seen
    bool has_popover
    u64 popover
    bool tooltip_pending
    bool in_modal
    // Ui::menu_bar: the menu bar being declared (core/ui_menu_bar.x).
    bool has_menu_bar
    ui_menu_bar_scope_t menu_bar
    // Ui::entry_target (Option<Option<Id>>): set while a dialog builds the first time after it
    // opens, to the widget nominated by focus_on_open once one is.
    bool has_entry_target
    bool entry_target_set
    u64 entry_target
}

pub fn ui_popup_state_new():ui_popup_state_t {
    var s = ui_popup_state_t{}
    s.popups = vec<ui_popup_entry_t>.alloc(&ac.heap, ui_popup_entry_t{}, 0)
    s.overlay_anchors = vec<ui_overlay_anchor_t>.alloc(&ac.heap, ui_overlay_anchor_t{}, 0)
    s.menus = vec<ui_context_menu_entry_t>.alloc(&ac.heap, ui_context_menu_entry_t{}, 0)
    s.context_menu_targets = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
    return s
}

pub fn ui_popup_state_t.deinit(*self):void {
    self.popups.deinit()
    self.overlay_anchors.deinit()
    self.menus.deinit()
    self.context_menu_targets.deinit()
}

// Context::build clears the overlay anchors; Ui::new starts without a menu scope or a choice.
pub fn ui_popup_state_t.clear_build(*self):void {
    frame_vec_clear(&self.overlay_anchors)
    frame_vec_clear(&self.context_menu_targets)
    self.has_menu = false
    self.menu = menu_scope_t{}
    self.chosen = false
    self.menu_icons_reserve = false
    self.menu_icons_seen = false
    self.has_popover = false
    self.popover = 0
    self.tooltip_pending = false
    self.in_modal = false
    self.has_menu_bar = false
    self.menu_bar = ui_menu_bar_scope_t{}
    self.has_entry_target = false
    self.entry_target_set = false
    self.entry_target = 0
}

// ---------------------------------------------------------------------------
// Context::popups
// ---------------------------------------------------------------------------

fn ui_core_t.popup_find(*self, u64 id):int {
    var i = 0
    var n = self.popup.popups.len()
    for i < n {
        if self.popup.popups[i].id == id { return i }
        i += 1
    }
    return -1
}

// ctx.popups.contains_key(&id)
pub fn ui_core_t.popup_is_open(*self, u64 id):bool {
    return self.popup_find(id) >= 0
}

// ctx.popups.insert(id, frames)
pub fn ui_core_t.popup_insert(*self, u64 id):void {
    var at = self.popup_find(id)
    if at >= 0 {
        self.popup.popups[at].seen = self.frame
        return
    }
    self.popup.popups.push(ui_popup_entry_t{id: id, seen: self.frame})
}

// ctx.popups.remove(&id).is_some()
pub fn ui_core_t.popup_remove(*self, u64 id):bool {
    var at = self.popup_find(id)
    if at < 0 { return false }
    var last = self.popup.popups.len() - 1
    if at != last { self.popup.popups[at] = self.popup.popups[last] }
    frame_vec_truncate(&self.popup.popups, last)
    return true
}

// Ui::popup_toggle: shows or hides the popup `id` when `toggle`, and keeps it for this pass: a
// popup whose trigger is no longer declared closes. Returns whether it is open, and whether it
// opened this pass.
pub fn ui_core_t.popup_toggle(*self, u64 id, bool toggle):(bool, bool) {
    var opened = toggle && !self.popup_remove(id)
    if opened { self.popup.popups.push(ui_popup_entry_t{id: id, seen: self.frame}) }
    var at = self.popup_find(id)
    var open = at >= 0
    if open { self.popup.popups[at].seen = self.frame }
    return (open, opened)
}

// Context::after_layout's share: popups not declared this pass close, and an overlay anchor that
// moved asks for another layout.
fn ui_core_t.popup_after_layout(*self):void {
    var kept = 0
    var i = 0
    var n = self.popup.popups.len()
    for i < n {
        if self.popup.popups[i].seen == self.frame {
            if kept != i { self.popup.popups[kept] = self.popup.popups[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.popup.popups, kept)
    // ctx.menus.retain(|_, (_, seen)| seen == frame)
    kept = 0
    i = 0
    n = self.popup.menus.len()
    for i < n {
        if self.popup.menus[i].seen == self.frame {
            if kept != i { self.popup.menus[kept] = self.popup.menus[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.popup.menus, kept)
    if self.ctx.relayout { return }
    i = 0
    for i < self.popup.overlay_anchors.len() {
        var a = self.popup.overlay_anchors[i]
        var now = render.rect_t{}
        var has = false
        if a.visible {
            var v = self.visible_anchor_rect(a.id)
            has = v[0]
            now = v[1]
        } else {
            var at = self.ctx.rect_at(a.id)
            if at >= 0 {
                has = true
                now = self.ctx.rects[at].full
            }
        }
        if has != a.has_rect || (has && !ui_popup_rect_eq(now, a.rect)) {
            self.ctx.relayout = true
            return
        }
        i += 1
    }
}

fn ui_popup_rect_eq(render.rect_t a, render.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

// ---------------------------------------------------------------------------
// Places and floating layers (ui.rs OverlayPlace, Ui::float_layer, Ui::panel_layer)
// ---------------------------------------------------------------------------

// ui.rs OverlayPlace: geometry, the widget it came from when known, and whether it is a point
// such as the pointer.
pub type ui_overlay_place_t = struct {
    place_t place
    u64 widget
    bool has_widget
    bool at_pointer
}

// impl From<Place> for OverlayPlace
pub fn ui_overlay_place(place_t place):ui_overlay_place_t {
    return ui_overlay_place_t{place: place}
}

// Place::following: geometry that follows `widget`, whose move or resize asks for another layout.
pub fn place_t.following(self, u64 widget):ui_overlay_place_t {
    return ui_overlay_place_t{place: self, widget: widget, has_widget: true}
}

// Place::at_pointer: a PLACE_AT that is a point such as the pointer, which a float opens away
// from when down or right runs short.
pub fn place_t.at_pointer(self):ui_overlay_place_t {
    return ui_overlay_place_t{place: self, at_pointer: true}
}

// The window's size in logical pixels at this build (Renderer::logical_size): the root's size.
pub fn ui_core_t.logical_size(*self):(f32, f32) {
    if self.tree.nodes.len() == 0 { return (0.0 as f32, 0.0 as f32) }
    var root = &self.tree.nodes[0]
    return (root.style.width.value, root.style.height.value)
}

// Context::track_overlay_anchor: keeps the geometry an overlay used so that a change can request
// another layout pass.
fn ui_core_t.track_overlay_anchor(*self, place_t place, bool has_widget, u64 widget):void {
    if self.ctx.relayout { return }
    if has_widget {
        // A tooltip can already be tracking the same anchor with a visibility check.
        var n = self.popup.overlay_anchors.len()
        if n > 0 && self.popup.overlay_anchors[n - 1].id == widget { return }
        var at = self.ctx.rect_at(widget)
        var anchor = ui_overlay_anchor_t{id: widget}
        if at >= 0 {
            anchor.has_rect = true
            anchor.rect = self.ctx.rects[at].full
        }
        self.popup.overlay_anchors.push(anchor)
        return
    }
    if place.kind != PLACE_ANCHORED && place.kind != PLACE_BELOW { return }
    var r = place.anchor
    if !(r.w > 0.0 && r.h > 0.0) { return }
    // Legacy rect-only placement has no id: match only exact previous full bounds.
    var i = 0
    for i < self.ctx.rects.len() {
        var e = &self.ctx.rects[i]
        if ui_popup_rect_eq(e.full, r) {
            self.popup.overlay_anchors.push(ui_overlay_anchor_t{id: e.id, rect: e.full, has_rect: true})
        }
        i += 1
    }
}

// Context::visible_anchor: the full bounds of `id` if any of it showed in the window last layout,
// tracked when `track` so that a change rebuilds.
pub fn ui_core_t.visible_anchor(*self, u64 id, bool track):(bool, render.rect_t) {
    var v = self.visible_anchor_rect(id)
    if track && !self.ctx.relayout {
        self.popup.overlay_anchors.push(ui_overlay_anchor_t{id: id, rect: v[1], visible: true, has_rect: v[0]})
    }
    return v
}

fn ui_core_t.visible_anchor_rect(*self, u64 id):(bool, render.rect_t) {
    var at = self.ctx.rect_at(id)
    if at < 0 { return (false, render.rect_t{}) }
    var size = self.logical_size()
    var visible = self.ctx.rects[at].visible.intersect(render.rect_new(0.0, 0.0, size[0], size[1]))
    if visible.w > 0.0 && visible.h > 0.0 { return (true, self.ctx.rects[at].full) }
    return (false, render.rect_t{})
}

// A floating layer being declared: its id and node.
pub type ui_float_layer_t = struct {
    u64 id
    u32 node
}

// Ui::float_layer, up to `f`: opens a floating layer at `place`. An `interactive` layer takes the
// pointer, others let it through. Text styles and list rows' single-line text are not inherited.
// Declare its content, then float_layer_end.
pub fn ui_core_t.float_layer_begin(*self, ui_overlay_place_t place, style_t style, bool interactive):ui_float_layer_t {
    var id = self.next_id(UI_KIND_OVERLAY)
    self.track_overlay_anchor(place.place, place.has_widget, place.widget)
    var node = 0 as u32
    if place.at_pointer {
        node = self.tree.open_pointer_float(style, place.place)
    } else {
        node = self.tree.open_float(style, place.place)
    }
    var content = frame_vec_append_zero(&self.elements)
    content.kind = UI_CORE_CONTENT_BOX
    if interactive { self.widget_add(id, node) }
    // Ui::nested(id), which also keeps the inherited text state that the layer drops.
    self.push_scope(id, UI_CORE_SCOPE_NESTED)
    self.subtree_factor = 1.0
    self.has_text_color = false
    self.has_text_size = false
    self.has_line_height = false
    self.tabular_nums = false
    self.has_font_weight = false
    self.has_font_italic = false
    self.has_font_kind = false
    self.single_line = false
    return ui_float_layer_t{id: id, node: node}
}

// Ui::float_layer after `f`: the outer scope and its text state come back and the layer closes.
pub fn ui_core_t.float_layer_end(*self):void {
    self.pop_scope()
    self.tree.close()
}

pub fn ui_core_t.float_layer(*self, ui_overlay_place_t place, style_t style, bool interactive, fn(ptr<ui_core_t>):void body):ui_float_layer_t {
    var layer = self.float_layer_begin(place, style, interactive)
    body(self)
    self.float_layer_end()
    return layer
}

// Ui::panel_layer, up to `f`: a floating panel with a scrolling body, at least `margin` from the
// window's edges and the anchor, taking at most the room on the roomier side of its anchor.
// Padding goes inside the scroll area, whose clip would otherwise cut focus rings.
pub fn ui_core_t.panel_layer_begin(*self, ui_overlay_place_t place, style_t style, f32 margin):ui_float_layer_t {
    var size = self.logical_size()
    var window = render.rect_new(0.0, 0.0, size[0], size[1])
    var room = layout_float_room(place.place, window)
    var border = 0.0 as f32
    if style.has_border { border = style.border_width }
    var tall = room - 2.0 * margin - 2.0 * border
    if tall < 0.0 { tall = 0.0 }
    var body = style_column().w_fill().with_gap(style.gap).with_padding_edges(style.padding).max_h(tall)
    var panel = style
    panel.gap = 0.0
    panel.padding = edges_t{}
    var layer = self.float_layer_begin(place, panel, true)
    // Ui::scroll_area(body, false, ScrollSetup::default(), f)
    var area = self.scroll()
    area.style_value = body
    self.container_begin_at(&area)
    return layer
}

pub fn ui_core_t.panel_layer_end(*self):void {
    self.container_end()
    self.float_layer_end()
}

// ---------------------------------------------------------------------------
// Shared helpers of ui/popup.rs
// ---------------------------------------------------------------------------

// Ui::panel_style: the look of a floating panel, `padding` inside.
pub fn ui_core_t.panel_style(*self, f32 padding):style_t {
    var t = &self.theme
    return style_column().p(padding).with_gap(t.spacing).bg(t.surface).border(1.0, t.border).rounded(t.radius_lg).with_shadow(16.0, 4.0, t.shadow)
}

fn ui_popup_escape_pressed(ptr<input_frame_t> input):bool {
    var i = 0
    for i < input.keys.len() {
        if input.keys[i] == KEY_ESCAPE { return true }
        i += 1
    }
    return false
}

// Ui::dismissed: whether to close `panel`: topmost Escape, or a press outside it, its popups and
// `anchor`.
pub fn ui_core_t.dismissed(*self, u64 panel, render.rect_t anchor):bool {
    if self.ctx.escape_closes(panel) { return true }
    var input = &self.ctx.input
    // Also the release of a press that opened a menu, where the pointer was taken off it.
    var held = input.released && self.ctx.has_menu_held
    if !input.has_pointer || !(input.pressed || held) { return false }
    var x = input.pointer_x
    var y = input.pointer_y
    return !self.ctx.pointer_inside(panel) && !anchor.contains(x, y)
}

// Ui::menu_toggle: whether a menu's trigger toggles its menu now. The press of the mouse's
// primary button does, so that the button can stay down while the pointer moves to a row and
// lets go on it (menu_released_on); the click that follows is not a second toggle. A touch, an
// assistive technology and the keyboard (`activated`) toggle by click.
pub fn ui_core_t.menu_toggle(*self, ui_core_response_t trigger, bool activated):bool {
    if trigger.press_started {
        self.ctx.has_menu_held = true
        self.ctx.menu_held = trigger.id
        return true
    }
    if trigger.clicked {
        return !(self.ctx.has_menu_held && self.ctx.menu_held == trigger.id)
    }
    return activated
}

// Ui::menu_released_on: whether the primary button, pressed on a menu's trigger, is let go on
// `row` after the pointer moved: the row is chosen, as when it is pressed and released.
pub fn ui_core_t.menu_released_on(*self, ui_core_response_t row):bool {
    return self.ctx.has_menu_held && self.ctx.input.released && row.hovered && self.ctx.moved_from_press()
}

// Ui::popup_dismissed: closes the popup `id` of the trigger at `anchor` when dismissed, and on
// Escape returns focus to the trigger. Returns whether it closed.
pub fn ui_core_t.popup_dismissed(*self, u64 id, render.rect_t anchor):bool {
    if !self.dismissed(self.peek_id(UI_KIND_OVERLAY), anchor) { return false }
    // A press outside lets focus follow the pointer.
    if ui_popup_escape_pressed(&self.ctx.input) {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = id
    }
    self.popup_remove(id)
    return true
}

// Ui::float_shown: how far the floating panel of `key` is shown, from 0 to 1: it fades in as it
// opens and out once closed. At 0 it is not drawn.
pub fn ui_core_t.float_shown(*self, u64 key, bool open):f32 {
    return self.fade_effect(ui_core_with_str(key, 'shown'), 0, open, 1.0, MOTION_EFFECT_POPUP)
}

// Ui::dialog_shown: how far the dialog `id` is shown, from 0 to 1.
pub fn ui_core_t.dialog_shown(*self, u64 id, bool open):f32 {
    return self.fade_effect(id, 0, open, ui_collapsible_reveal(), MOTION_EFFECT_POPUP)
}

// What Ui::inert_unless_with keeps across its `f`.
pub type ui_inert_t = struct {
    u64 focus
    int widgets
    int focusables
    int ctx_focusables
    int access
    bool open
    bool had_focus
    bool inert
}

// Ui::inert_unless_with, up to `f`: declare a panel, then inert_end. Once closed, while it fades
// out, nothing in it takes input or focus or is told to assistive technology, and focus left in it
// is gone.
pub fn ui_core_t.inert_begin(*self, bool open):ui_inert_t {
    var s = ui_inert_t{
        open: open,
        widgets: self.widgets.len(),
        focusables: self.focusables.len(),
        ctx_focusables: self.ctx.focus.focusables.len(),
        access: self.ctx.access.len(),
        had_focus: self.ctx.focus.focus_set,
        focus: self.ctx.focus.focus,
        inert: self.inert,
    }
    if !open {
        self.ctx.focus.focus_set = false
        self.ctx.focus.focus = 0
    }
    self.inert = self.inert || !open
    return s
}

// Ui::inert_unless_with after `f`: returns whether focus was inside the closed subtree and was
// cleared.
pub fn ui_core_t.inert_end(*self, ptr<ui_inert_t> s):bool {
    self.inert = s.inert
    if s.open { return false }
    var inside = false
    if s.had_focus {
        var i = s.widgets
        for i < self.widgets.len() {
            if self.widgets[i].id == s.focus {
                inside = true
                break
            }
            i += 1
        }
    }
    frame_vec_truncate(&self.widgets, s.widgets)
    var p = self.passive.len()
    for p > 0 && self.passive[p - 1] >= s.widgets {
        p -= 1
    }
    frame_vec_truncate(&self.passive, p)
    frame_vec_truncate(&self.focusables, s.focusables)
    frame_vec_truncate(&self.ctx.focus.focusables, s.ctx_focusables)
    frame_vec_truncate(&self.ctx.access, s.access)
    if inside {
        self.ctx.focus.focus_set = false
        self.ctx.focus.focus = 0
        return true
    }
    self.ctx.focus.focus_set = s.had_focus
    self.ctx.focus.focus = s.focus
    return false
}

// Ui::inert_unless
pub fn ui_core_t.inert_unless(*self, bool open, fn(ptr<ui_core_t>):void body):bool {
    var s = self.inert_begin(open)
    body(self)
    return self.inert_end(&s)
}

// ---------------------------------------------------------------------------
// Tooltip (ui/popup.rs Tooltip, Ui::tooltip_layer)
// ---------------------------------------------------------------------------

// A tooltip being set up by Ui::tooltip_with, shown by .show() (Rust: when dropped) or by
// .children(...), after its settings are chained.
pub type ui_tooltip_t = struct {
    ptr<ui_core_t> ui
    ui_core_response_t target
    ui_core_response_t trigger
    ui_core_range_t text
    f64 delay_value
    shortcut_t key
    int side_value
    int align_value
    bool has_trigger
    bool has_delay
    bool has_key
}

fn ui_tooltip_new(ptr<ui_core_t> ui, ui_core_response_t target, ui_core_range_t text):ui_tooltip_t {
    return ui_tooltip_t{ui: ui, target: target, text: text, side_value: SIDE_BOTTOM, align_value: ALIGN_START}
}

// Ui::tooltip: shows `text` beside `response` while the pointer rests on it or the keyboard
// focuses it.
pub fn ui_core_t.tooltip(*self, ui_core_response_t response, string text):void {
    var range = self.push_text(text)
    var shortcut = shortcut_t{}
    self.tooltip_range(response, range, false, shortcut)
}

// Ui::tooltip_with: a tooltip whose side, alignment, delay or focus trigger is chained before
// .show() or .children(...).
pub fn ui_core_t.tooltip_with(*self, ui_core_response_t response, string text):ui_tooltip_t {
    var range = self.push_text(text)
    return ui_tooltip_new(self, response, range)
}

// Ui::tooltip_range: the tooltip of an Element, with the key of its shortcut if it has one.
pub fn ui_core_t.tooltip_range(*self, ui_core_response_t target, ui_core_range_t text, bool has_key, shortcut_t key):void {
    var tooltip = ui_tooltip_new(self, target, text)
    tooltip.has_key = has_key
    tooltip.key = key
    tooltip.show()
}

// The side of the widget to appear on, below by default. Without room there, it appears on the
// opposite side.
pub fn ui_tooltip_t.side(self, int side):ui_tooltip_t {
    var t = self
    t.side_value = side
    return t
}

// Where along that side: ALIGN_START (the default), ALIGN_CENTER or ALIGN_END.
pub fn ui_tooltip_t.align(self, int align):ui_tooltip_t {
    var t = self
    t.align_value = align
    return t
}

// How long the pointer rests on the widget before the tooltip shows, in seconds, 0.1 by default.
// A set delay applies to every showing; only the default keeps the quicker repeat after another
// tooltip.
pub fn ui_tooltip_t.delay(self, f64 seconds):ui_tooltip_t {
    var t = self
    t.has_delay = true
    t.delay_value = seconds
    return t
}

// Uses a separate control's keyboard focus to show the tooltip at its original anchor. The
// anchor still triggers on hover. The tooltip text describes the control for assistive
// technology, unless it already has an explicit description. Declare both widgets first.
pub fn ui_tooltip_t.focus_trigger(self, ui_core_response_t control):ui_tooltip_t {
    var t = self
    t.has_trigger = control.id != self.target.id
    if t.has_trigger { t.trigger = control }
    return t
}

// Drop for Tooltip: the text, and the key of the shortcut after it, in a row.
pub fn ui_tooltip_t.show(self):void {
    var t = self
    var ui = t.ui
    var layer = (*ui).tooltip_layer_begin(&t, style_row().with_gap(8.0))
    if !layer.shown { return }
    var fg = ui.theme.tooltip_foreground
    (*ui).text_from(t.text).text_sm().text_color(fg).show()
    if t.has_key {
        // ui.widget_text(key)
        var label = access_shortcut_string(t.key, ui.is_apple)
        var key = (*ui).push_text(label)
        label.deinit()
        (*ui).text_from(key).text_sm().text_color(fg.alpha(0.6)).show()
    }
    (*ui).tooltip_layer_end(&layer)
}

// Tooltip::children, up to `f`: when the returned layer is .shown, declare the content shown
// instead of the text, then call ui.tooltip_children_end(&layer). Inside, text is small, the
// theme's grays are those of the tooltip and controls are disabled. The text stays what assistive
// technology reads.
pub fn ui_tooltip_t.children_begin(self):ui_tooltip_layer_t {
    var t = self
    var ui = t.ui
    var layer = (*ui).tooltip_layer_begin(&t, style_column().with_gap(2.0))
    if !layer.shown { return layer }
    // ui.with_theme(theme.on_tooltip(), ...)
    layer.themed = true
    layer.theme_scope = (*ui).with_theme_begin(ui.theme.on_tooltip())
    ui.has_text_size = true
    ui.text_size = ui.theme.font_size_sm
    layer.outer_disabled = ui.disabled
    ui.disabled = true
    return layer
}

pub fn ui_core_t.tooltip_children_end(*self, ptr<ui_tooltip_layer_t> layer):void {
    self.tooltip_layer_end(layer)
}

// Tooltip::children: returns whether the tooltip showed and `body` ran.
pub fn ui_tooltip_t.children(self, fn(ptr<ui_core_t>):void body):bool {
    var ui = self.ui
    var layer = self.children_begin()
    if !layer.shown { return false }
    body(ui)
    (*ui).tooltip_layer_end(&layer)
    return true
}

// Ui::tooltip_layer between its start and `f`: whether the tooltip shows, and what its end needs.
pub type ui_tooltip_layer_t = struct {
    ui_theme_scope_t theme_scope
    u64 closer
    ui_float_layer_t layer
    bool shown
    bool open
    bool themed
    bool outer_disabled
}

// Ui::tooltip_layer up to `f`: the tooltip of `t.target`, described to assistive technology by
// its text, laid out by `style` around what the caller declares while .shown.
pub fn ui_core_t.tooltip_layer_begin(*self, ptr<ui_tooltip_t> t, style_t style):ui_tooltip_layer_t {
    var out = ui_tooltip_layer_t{}
    var has_trigger = t.has_trigger
    if self.inert && has_trigger { return out }
    var target = t.target
    var control = target
    if has_trigger { control = t.trigger }
    if has_trigger && !self.disabled && !self.ui_popup_has_widget(target.id) {
        var label = self.ui_popup_label_node(target.id)
        if label[0] { self.ctx.add_tooltip_label(target.id, label[1]) }
    }
    self.ui_popup_set_tooltip(control.id, t.text)
    var ctx = &self.ctx
    var now = 0.0 as f64
    if ctx.has_last_time { now = ctx.last_time }
    var closer = ui_core_with_str(target.id, 'tooltip')
    if has_trigger { closer = id_add(ui_core_with_str(target.id, 'tooltip focus'), control.id) }
    var keyboard = ctx.focus.focus_visible && ctx.has_focus(control.id)
    if keyboard && has_trigger { keyboard = ctx.focus_target_full(control.id)[0] }
    var hovered = target.hovered || (ctx.has_hot_tooltip && ctx.hot_tooltip == target.id)
    if ctx.has_tooltip_hidden && ctx.tooltip_hidden == closer && !hovered && !keyboard {
        ctx.has_tooltip_hidden = false
        ctx.tooltip_hidden = 0
    }
    var escaped = ctx.has_escape_target && ctx.escape_target == closer && ui_popup_escape_pressed(&ctx.input)
    // ctx.keyboard_activation == ctx.focus
    var same = ctx.has_keyboard_activation == ctx.focus.focus_set && (!ctx.focus.focus_set || ctx.keyboard_activation == ctx.focus.focus)
    var activated = has_trigger && keyboard && same
    if escaped || target.clicked || control.clicked || activated {
        ctx.has_tooltip_hidden = true
        ctx.tooltip_hidden = closer
    }
    var hidden = ctx.has_tooltip_hidden && ctx.tooltip_hidden == closer
    var resting = hovered && !ctx.input.down && !ctx.tooltip_pressed
    var wait = UI_TOOLTIP_DELAY as f64
    if t.has_delay { wait = t.delay_value }
    var rested = false
    if resting && ctx.has_hot_since {
        // A delay too long for the clock never comes due.
        var at = ctx.hot_since + wait
        var at_ok = at < 1.0e300
        // Moving along a toolbar after another tooltip skips the default wait.
        var warm = !t.has_delay && ctx.has_tooltip_at && now < ctx.tooltip_at + (UI_TOOLTIP_WARM as f64)
        var due = at_ok && now >= at
        if at_ok && now < at && !warm { ctx.wake_at(at) }
        rested = due || warm
    }
    var has_anchor = true
    var anchor = target.last_rect
    if has_trigger {
        var visible = self.visible_anchor(target.id, keyboard || rested)
        has_anchor = visible[0]
        anchor = visible[1]
    }
    var open = !hidden && has_anchor && (keyboard || rested)
    if open {
        self.ctx.has_tooltip_at = true
        self.ctx.tooltip_at = now
    }
    var shown = self.float_shown(closer, open)
    if shown <= 0.0 { return out }
    if !has_anchor { return out }
    var th = &self.theme
    var panel = style.max_w(th.wider(UI_TOOLTIP_WIDTH as f32)).with_padding_edges(edges_xy(8.0, 4.0)).bg(th.tooltip).rounded(th.radius_sm).with_opacity(shown)
    var place = place_anchored(anchor, t.side_value, t.align_value).following(target.id)
    out.layer = self.float_layer_begin(place, panel, false)
    out.shown = true
    out.open = open
    out.closer = closer
    return out
}

// Ui::tooltip_layer after `f`.
pub fn ui_core_t.tooltip_layer_end(*self, ptr<ui_tooltip_layer_t> layer):void {
    if layer.themed {
        self.disabled = layer.outer_disabled
        self.with_theme_end(layer.theme_scope)
    }
    self.float_layer_end()
    if layer.open {
        // Over everything, it takes Escape first, as in a dialog.
        self.ctx.register_closer_at(layer.closer, layer.layer.node)
        self.describe(layer.layer.id, layer.layer.node, ACCESS_ROLE_TOOLTIP)
    }
}

fn ui_core_t.ui_popup_has_widget(*self, u64 id):bool {
    var i = 0
    var n = self.widgets.len()
    for i < n {
        if self.widgets[i].id == id { return true }
        i += 1
    }
    return false
}

// The node of the last Label or Heading record of `id` (ctx.access.iter().rev().find(..)).
fn ui_core_t.ui_popup_label_node(*self, u64 id):(bool, u32) {
    var i = self.ctx.access.len() - 1
    for i >= 0 {
        var a = &self.ctx.access[i]
        if a.id == id && (a.role == ACCESS_ROLE_LABEL || a.role == ACCESS_ROLE_HEADING) { return (true, a.node) }
        i -= 1
    }
    return (false, 0 as u32)
}

// The tooltip text goes in the last record that is of `id` (Access::is_of).
fn ui_core_t.ui_popup_set_tooltip(*self, u64 id, ui_core_range_t text):void {
    var i = self.ctx.access.len() - 1
    for i >= 0 {
        var a = &self.ctx.access[i]
        if a.is_of(id) {
            a.tooltip = text
            return
        }
        i -= 1
    }
}

// ---------------------------------------------------------------------------
// Ui::local with a (key, part) key
// ---------------------------------------------------------------------------

// Ui::local_mut((key, part), init): ui_ui.x's local_mut hashes a single u64 key; Rust's popup
// and menu state is keyed by a (key, &str) pair, which hashes the part after the key.
pub fn ui_core_t.local_mut_pair<T>(*self, u64 key, string part, T init):ptr<T> {
    return self.local_box(ui_popup_local_id(self.parent, key, part), init)
}

// local_mut_pair for a value that owns memory: `drop` frees what it owns when the local goes.
pub fn ui_core_t.local_mut_pair_drop<T>(*self, u64 key, string part, T init, ui_core_local_drop_t drop):ptr<T> {
    return self.local_box_drop(ui_popup_local_id(self.parent, key, part), init, drop)
}

// The id of Ui::local((key, part)) under `parent`: parent.with(("local", (key, part))).
pub fn ui_popup_local_id(u64 parent, u64 key, string part):u64 {
    return ui_core_with_str(id_add(ui_core_with_str(parent, 'local'), key), part)
}
