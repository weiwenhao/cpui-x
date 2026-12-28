mod core

import cpui.render as render

// Port of crates/cpui/src/ui/widget.rs Element: what every widget is declared through, its 48
// methods and Element::place.
//
// A builder (ui_core_button_t, ui_core_text_t, ...) is the widget spec and its element in one
// struct, placed by .response(), .show() or a reader such as .clicked(). Rust places an element
// when it is dropped; nax has no drop, so a builder is placed only by one of those calls, the one
// difference the language forces. One never placed is simply not declared, as in a Rust program
// that leaks it with mem::forget.
//
// The element's settings other than `disabled` live in a slot of the build's side table
// ui.element_sets, taken by the first setter; the builder holds only the slot's number. Rust's
// `&mut Ui` borrow means one element is declared at a time, so the slot is never shared. Placing
// frees the slot when it is the last one; the table is cleared with the build, so a builder that
// is never placed holds its slot until the build ends and touches no other element's.
//
// Each builder gets the methods from one line, `@ui_element(T, self, show_fn)`: thin wrappers
// around the shared, non-generic implementations below. `show_fn` is the widget's
// Widget::show, `fn ui_core_t.show_fn(*self, ptr<T> b):ui_core_response_t`, which reads
// ui.disabled as Rust's widgets do.
//
// nax keeps every non-generic method in the binary, called or not, so the shared
// implementations and each builder's `placed` are #noinline: a wrapper stays a copy of the
// builder and a call, and the readers do not each take a copy of response. The methods Rust
// declares with `impl Length` are generic over L:numeric, so only those called are emitted.

// The part of Element kept in the builder.
pub type ui_element_t = struct {
    // 0 when no setting beyond `disabled` was made; else 1 + its slot in ui.element_sets.
    u32 at
    bool disabled
}

// The rest of Element's fields (widget.rs Element), each set only when asked.
pub type ui_element_set_t = struct {
    // Tab passes over it.
    bool skip_tab
    // The window's maximize button.
    bool maximize
    bool has_tooltip
    // A range of `strings`.
    ui_core_range_t tooltip
    // The shortcut shown after the tooltip.
    shortcut_option_t tooltip_key
    // Accessible name, description, role, value and range.
    access_element_t access
    bool has_align_self
    u8 align_self
    bool has_justify_self
    u8 justify_self
    bool has_layout_priority
    f32 layout_priority
    bool has_col_span
    u32 col_span
    bool has_offset
    f32 offset_x
    f32 offset_y
    edges_t margin
    bool absolute
    inset_t inset
}

// What Element::place keeps across widget.show.
pub type ui_element_mark_t = struct {
    int described
    int first
    int focusables
    int parts
    bool disabled
    bool disabled_by_parent
    bool tooltip_pending
    bool around
    // layout_tree_t.late of the element around it, for as long as no node is opened.
    bool late
}

// Whether the settings change the widget's box, which is written before they are applied.
fn ui_element_set_t.on_box(*self):bool {
    if self.has_align_self || self.has_justify_self || self.has_layout_priority || self.has_col_span || self.has_offset || self.absolute { return true }
    var m = &self.margin
    if m.left != 0.0 || m.right != 0.0 || m.top != 0.0 || m.bottom != 0.0 { return true }
    var ins = &self.inset
    return ins.has_left || ins.has_right || ins.has_top || ins.has_bottom
}

// The element's settings, in a slot taken on first use.
pub fn ui_core_t.element_set(*self, ptr<ui_element_t> e):ptr<ui_element_set_t> {
    if e.at == 0 {
        frame_vec_append_zero(&self.element_sets)
        e.at = self.element_sets.len() as u32
    }
    return &self.element_sets[(e.at - 1) as int]
}

// ---------------------------------------------------------------------------
// The setters, shared by every builder
// ---------------------------------------------------------------------------

// Element::tab_stop
#inline never
pub fn ui_core_t.element_tab_stop(*self, ptr<ui_element_t> e, bool tab_stop):void {
    self.element_set(e).skip_tab = !tab_stop
}

// Element::maximize_button
#inline never
pub fn ui_core_t.element_maximize_button(*self, ptr<ui_element_t> e):void {
    self.element_set(e).maximize = true
}

// Element::tooltip: the text, without a shortcut.
#inline never
pub fn ui_core_t.element_tooltip(*self, ptr<ui_element_t> e, string text):void {
    var range = self.push_text(text)
    self.element_tooltip_range(e, range)
}

#inline never
pub fn ui_core_t.element_tooltip_range(*self, ptr<ui_element_t> e, ui_core_range_t text):void {
    var s = self.element_set(e)
    s.has_tooltip = true
    s.tooltip = text
    s.tooltip_key = shortcut_option_t{}
}

// Element::tooltip_key (pub(super)): the shortcut shown after the tooltip.
#inline never
pub fn ui_core_t.element_tooltip_key(*self, ptr<ui_element_t> e, shortcut_option_t key):void {
    self.element_set(e).tooltip_key = key
}

// Whether a tooltip was set: Button::action gives the button its text as one only without.
#inline never
pub fn ui_core_t.element_has_tooltip(*self, ptr<ui_element_t> e):bool {
    if e.at == 0 { return false }
    return self.element_sets[(e.at - 1) as int].has_tooltip
}

// Element::aria_label
#inline never
pub fn ui_core_t.element_aria_label(*self, ptr<ui_element_t> e, string text):void {
    var range = self.push_text(text)
    var s = self.element_set(e)
    s.access.has_label = true
    s.access.label = range
}

// Element::aria_description
#inline never
pub fn ui_core_t.element_aria_description(*self, ptr<ui_element_t> e, string text):void {
    var range = self.push_text(text)
    var s = self.element_set(e)
    s.access.has_description = true
    s.access.description = range
}

// Element::aria_role: an ACCESS_ROLE_*.
#inline never
pub fn ui_core_t.element_aria_role(*self, ptr<ui_element_t> e, int role):void {
    var s = self.element_set(e)
    s.access.has_role = true
    s.access.role = role
}

// Element::aria_value
#inline never
pub fn ui_core_t.element_aria_value(*self, ptr<ui_element_t> e, string text):void {
    var range = self.push_text(text)
    var s = self.element_set(e)
    s.access.has_value = true
    s.access.value = range
}

// Element::aria_range
#inline never
pub fn ui_core_t.element_aria_range(*self, ptr<ui_element_t> e, f64 value, f64 min, f64 max):void {
    var s = self.element_set(e)
    s.access.has_range = true
    s.access.range_value = value
    s.access.range_min = min
    s.access.range_max = max
}

// Element::self_start / self_center / self_end / self_stretch: an ALIGN_*.
#inline never
pub fn ui_core_t.element_align_self(*self, ptr<ui_element_t> e, int align):void {
    var s = self.element_set(e)
    s.has_align_self = true
    s.align_self = align as u8
}

// Element::justify_self_start / center / end
#inline never
pub fn ui_core_t.element_justify_self(*self, ptr<ui_element_t> e, int align):void {
    var s = self.element_set(e)
    s.has_justify_self = true
    s.justify_self = align as u8
}

// Element::layout_priority
#inline never
pub fn ui_core_t.element_layout_priority(*self, ptr<ui_element_t> e, f32 priority):void {
    var s = self.element_set(e)
    s.has_layout_priority = true
    s.layout_priority = priority
}

// Element::col_span: at least 1.
#inline never
pub fn ui_core_t.element_col_span(*self, ptr<ui_element_t> e, u32 columns):void {
    var s = self.element_set(e)
    s.has_col_span = true
    if columns < 1 { s.col_span = 1 } else { s.col_span = columns }
}

// Element::offset
#inline never
pub fn ui_core_t.element_offset(*self, ptr<ui_element_t> e, f32 x, f32 y):void {
    var s = self.element_set(e)
    s.has_offset = true
    s.offset_x = x
    s.offset_y = y
}

pub const UI_ELEMENT_LEFT = 1
pub const UI_ELEMENT_RIGHT = 2
pub const UI_ELEMENT_TOP = 4
pub const UI_ELEMENT_BOTTOM = 8

// placed! m / mx / my / mt / mr / mb / ml: Style's margin setters on the sides in `sides`.
#inline never
pub fn ui_core_t.element_margin(*self, ptr<ui_element_t> e, int sides, f32 margin):void {
    var s = self.element_set(e)
    if (sides & UI_ELEMENT_LEFT) != 0 { s.margin.left = margin }
    if (sides & UI_ELEMENT_RIGHT) != 0 { s.margin.right = margin }
    if (sides & UI_ELEMENT_TOP) != 0 { s.margin.top = margin }
    if (sides & UI_ELEMENT_BOTTOM) != 0 { s.margin.bottom = margin }
}

// placed! absolute
#inline never
pub fn ui_core_t.element_absolute(*self, ptr<ui_element_t> e):void {
    self.element_set(e).absolute = true
}

// placed! top / right / bottom / left / inset / inset_x / inset_y: Style's inset setters.
#inline never
pub fn ui_core_t.element_inset(*self, ptr<ui_element_t> e, int sides, f32 distance):void {
    var s = self.element_set(e)
    if (sides & UI_ELEMENT_LEFT) != 0 {
        s.inset.has_left = true
        s.inset.left = distance
    }
    if (sides & UI_ELEMENT_RIGHT) != 0 {
        s.inset.has_right = true
        s.inset.right = distance
    }
    if (sides & UI_ELEMENT_TOP) != 0 {
        s.inset.has_top = true
        s.inset.top = distance
    }
    if (sides & UI_ELEMENT_BOTTOM) != 0 {
        s.inset.has_bottom = true
        s.inset.bottom = distance
    }
}

// ---------------------------------------------------------------------------
// Element::place
// ---------------------------------------------------------------------------

// Element::place up to widget.show: the element's own disabled state joins the Ui's, its
// tooltip is pending for its parts, and where its records start is kept.
pub fn ui_core_t.element_begin(*self, ptr<ui_element_t> e):ui_element_mark_t {
    var mark = ui_element_mark_t{
        described: self.ctx.access.len(),
        first: self.tree.nodes.len(),
        focusables: self.focusables.len(),
        parts: self.widgets.len(),
        disabled: self.disabled,
        disabled_by_parent: self.disabled_by_parent,
        tooltip_pending: self.popup.tooltip_pending,
        around: self.ctx.composite,
        late: self.tree.late,
    }
    self.disabled_by_parent = self.disabled
    self.disabled = self.disabled || e.disabled
    // A widget's inner elements may carry its tooltip, as an icon-only button in a custom
    // widget does.
    if e.at != 0 {
        var set = &self.element_sets[(e.at - 1) as int]
        if set.has_tooltip { self.popup.tooltip_pending = true }
        if set.on_box() { self.tree.late = true }
    }
    self.ctx.composite = false
    return mark
}

// Element::place after widget.show: the outer state comes back, a composite widget takes what
// its parts have, and the settings go to the widget's box, its description and its tooltip.
pub fn ui_core_t.element_end(*self, ptr<ui_element_t> e, ptr<ui_element_mark_t> mark, ptr<ui_core_response_t> response):void {
    self.disabled = mark.disabled
    self.disabled_by_parent = mark.disabled_by_parent
    self.popup.tooltip_pending = mark.tooltip_pending
    var composite = self.ctx.composite
    self.ctx.composite = mark.around
    if self.tree.nodes.len() == mark.first { self.tree.late = mark.late }
    if composite { self.take_from_parts(response, mark.parts, mark.focusables, e.disabled) }
    if e.at == 0 { return }
    self.element_apply(e, mark, response)
}

// The settings of a slot. Read into a local, as the tooltip declares elements of its own, then
// the slot is freed when it is the last one.
#inline never
fn ui_core_t.element_apply(*self, ptr<ui_element_t> e, ptr<ui_element_mark_t> mark, ptr<ui_core_response_t> response):void {
    var at = e.at as int
    var s = self.element_sets[at - 1]
    if at == self.element_sets.len() { frame_vec_truncate(&self.element_sets, at - 1) }
    e.at = 0
    var id = response.id
    if s.skip_tab {
        var i = mark.focusables
        for i < self.focusables.len() {
            self.ctx.tab_skipped.push(self.focusables[i].id)
            i += 1
        }
    }
    // The first node is the widget's box in the container, so layout settings go there.
    if mark.first < self.tree.nodes.len() {
        var st = &self.tree.nodes[mark.first].style
        if s.has_align_self {
            st.has_align_self = true
            st.align_self = s.align_self
        }
        if s.has_justify_self {
            st.has_justify_self = true
            st.justify_self = s.justify_self
        }
        if s.has_layout_priority { st.layout_priority = s.layout_priority }
        if s.has_col_span { st.col_span = s.col_span }
        if s.has_offset {
            st.offset_x = s.offset_x
            st.offset_y = s.offset_y
        }
        var m = s.margin
        if m.left != 0.0 || m.right != 0.0 || m.top != 0.0 || m.bottom != 0.0 { st.margin = m }
        if s.absolute { st.absolute = true }
        var ins = s.inset
        if ins.has_left || ins.has_right || ins.has_top || ins.has_bottom { st.inset = ins }
    }
    if s.maximize {
        self.ctx.has_maximize_button = true
        self.ctx.maximize_button = id
    }
    // Element::describe
    var access = s.access
    access.disabled = e.disabled
    self.describe_element(id, mark.described, mark.first, access)
    if !s.has_tooltip { return }
    // What only shows something, as plain text does, is not under the pointer by itself. It
    // goes under its own parts, as the links of a paragraph.
    var hit = false
    var i = mark.parts
    for i < self.widgets.len() {
        if self.widgets[i].id == id {
            hit = true
            break
        }
        i += 1
    }
    if !hit {
        self.element_insert_widget(mark.parts, id, mark.first as u32)
        self.ctx.register_decoration(id, mark.first as u32)
    }
    self.tooltip_range(*response, s.tooltip, s.tooltip_key.ok, s.tooltip_key.value)
}

// ctx.widgets.insert(at, (id, node)): the passive indices after it move along.
#inline never
fn ui_core_t.element_insert_widget(*self, int at, u64 id, u32 node):void {
    self.widgets.push(ui_core_widget_t{})
    var i = self.widgets.len() - 1
    for i > at {
        self.widgets[i] = self.widgets[i - 1]
        i -= 1
    }
    self.widgets[at] = ui_core_widget_t{id: id, node: node}
    var p = self.passive.len() - 1
    for p >= 0 && self.passive[p] >= at {
        self.passive[p] += 1
        p -= 1
    }
}

// Context::maximize_button: where the widget marked as the window's maximize button is shown,
// by the last layout.
pub fn ui_core_t.maximize_button(*self):(bool, render.rect_t) {
    if !self.ctx.has_maximize_button { return (false, render.rect_t{}) }
    var at = self.ctx.rect_at(self.ctx.maximize_button)
    if at < 0 { return (false, render.rect_t{}) }
    return (true, self.ctx.rects[at].visible)
}

// ---------------------------------------------------------------------------
// The methods of every element
// ---------------------------------------------------------------------------

// The methods that need only the builder's `ui` and `el` fields and its `response()`.
macro ui_element_methods(ty T, ident me) -> quote {
    // Element::disabled: once disabled, a later .disabled(false) does not enable it again.
    pub fn $T.disabled($me, bool disabled):$T {
        var b = $me
        b.el.disabled = b.el.disabled || disabled
        return b
    }
    pub fn $T.tab_stop($me, bool tab_stop):$T {
        var b = $me
        b.ui.element_tab_stop(&b.el, tab_stop)
        return b
    }
    pub fn $T.maximize_button($me):$T {
        var b = $me
        b.ui.element_maximize_button(&b.el)
        return b
    }
    pub fn $T.tooltip($me, string text):$T {
        var b = $me
        b.ui.element_tooltip(&b.el, text)
        return b
    }
    pub fn $T.aria_label($me, string text):$T {
        var b = $me
        b.ui.element_aria_label(&b.el, text)
        return b
    }
    pub fn $T.aria_description($me, string text):$T {
        var b = $me
        b.ui.element_aria_description(&b.el, text)
        return b
    }
    pub fn $T.aria_role($me, int role):$T {
        var b = $me
        b.ui.element_aria_role(&b.el, role)
        return b
    }
    pub fn $T.aria_value($me, string text):$T {
        var b = $me
        b.ui.element_aria_value(&b.el, text)
        return b
    }
    pub fn $T.aria_range($me, f64 value, f64 min, f64 max):$T {
        var b = $me
        b.ui.element_aria_range(&b.el, value, min, max)
        return b
    }
    pub fn $T.self_start($me):$T {
        var b = $me
        b.ui.element_align_self(&b.el, ALIGN_START)
        return b
    }
    pub fn $T.self_center($me):$T {
        var b = $me
        b.ui.element_align_self(&b.el, ALIGN_CENTER)
        return b
    }
    pub fn $T.self_end($me):$T {
        var b = $me
        b.ui.element_align_self(&b.el, ALIGN_END)
        return b
    }
    pub fn $T.self_stretch($me):$T {
        var b = $me
        b.ui.element_align_self(&b.el, ALIGN_STRETCH)
        return b
    }
    pub fn $T.justify_self_start($me):$T {
        var b = $me
        b.ui.element_justify_self(&b.el, ALIGN_START)
        return b
    }
    pub fn $T.justify_self_center($me):$T {
        var b = $me
        b.ui.element_justify_self(&b.el, ALIGN_CENTER)
        return b
    }
    pub fn $T.justify_self_end($me):$T {
        var b = $me
        b.ui.element_justify_self(&b.el, ALIGN_END)
        return b
    }
    pub fn $T.layout_priority($me, f32 priority):$T {
        var b = $me
        b.ui.element_layout_priority(&b.el, priority)
        return b
    }
    pub fn $T.col_span($me, u32 columns):$T {
        var b = $me
        b.ui.element_col_span(&b.el, columns)
        return b
    }
    #where X:numeric,Y:numeric
    pub fn $T.offset<X,Y>($me, X x, Y y):$T {
        var b = $me
        b.ui.element_offset(&b.el, x as f32, y as f32)
        return b
    }
    #where L:numeric
    pub fn $T.m<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 15, margin as f32)
        return b
    }
    #where L:numeric
    pub fn $T.mx<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 3, margin as f32)
        return b
    }
    #where L:numeric
    pub fn $T.my<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 12, margin as f32)
        return b
    }
    #where L:numeric
    pub fn $T.mt<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 4, margin as f32)
        return b
    }
    #where L:numeric
    pub fn $T.mr<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 2, margin as f32)
        return b
    }
    #where L:numeric
    pub fn $T.mb<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 8, margin as f32)
        return b
    }
    #where L:numeric
    pub fn $T.ml<L>($me, L margin):$T {
        var b = $me
        b.ui.element_margin(&b.el, 1, margin as f32)
        return b
    }
    pub fn $T.absolute($me):$T {
        var b = $me
        b.ui.element_absolute(&b.el)
        return b
    }
    #where L:numeric
    pub fn $T.top<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 4, distance as f32)
        return b
    }
    #where L:numeric
    pub fn $T.right<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 2, distance as f32)
        return b
    }
    #where L:numeric
    pub fn $T.bottom<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 8, distance as f32)
        return b
    }
    #where L:numeric
    pub fn $T.left<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 1, distance as f32)
        return b
    }
    #where L:numeric
    pub fn $T.inset<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 15, distance as f32)
        return b
    }
    #where L:numeric
    pub fn $T.inset_x<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 3, distance as f32)
        return b
    }
    #where L:numeric
    pub fn $T.inset_y<L>($me, L distance):$T {
        var b = $me
        b.ui.element_inset(&b.el, 12, distance as f32)
        return b
    }
    // Element::when: applies `f` when `condition` is true.
    pub fn $T.when($me, bool condition, fn($T):$T f):$T {
        if condition { return f($me) }
        return $me
    }
    // Element::when_some: applies `f` to the value when there is one (Option<T> as has + value).
    pub fn $T.when_some<V>($me, bool has, V value, fn($T, V):$T f):$T {
        if has { return f($me, value) }
        return $me
    }
    // The readers place the widget, as Rust's do. The builder is the caller's: these only pass it on, so that it is
    // not copied.
    pub fn $T.response($me):ui_core_response_t {
        return $me.placed()
    }
    pub fn $T.clicked($me):bool {
        return $me.placed().clicked
    }
    pub fn $T.clicks($me):u32 {
        return $me.placed().clicks
    }
    pub fn $T.double_clicked($me):bool {
        return $me.placed().clicks == 2
    }
    pub fn $T.secondary_clicked($me):bool {
        return $me.placed().secondary_clicked
    }
    pub fn $T.middle_clicked($me):bool {
        return $me.placed().middle_clicked
    }
    pub fn $T.hovered($me):bool {
        return $me.placed().hovered
    }
    pub fn $T.lost_focus($me):bool {
        return $me.placed().lost_focus
    }
    pub fn $T.released($me):bool {
        return $me.placed().released
    }
    pub fn $T.changed($me):bool {
        return $me.placed().changed
    }
    pub fn $T.submitted($me):bool {
        return $me.placed().submitted
    }
}

// Every method of Element for builder T, whose widget shows through `show`.
macro ui_element(ty T, ident me, ident show) -> quote {
    @ui_element_shown($T, $me, $show)
    pub fn $T.show($me):void {
        $me.placed()
    }
}

// The same without `show`, which T has itself.
macro ui_element_shown(ty T, ident me, ident show) -> quote {
    @ui_element_methods($T, $me)
    // Element::with: changes the widget being declared, the builder itself here.
    pub fn $T.with($me, fn(ptr<$T>):void f):$T {
        var b = $me
        f(&b)
        return b
    }
    // Element::response: places the widget (Element::place around Widget::show).
    #inline never
    pub fn $T.placed(*$me):ui_core_response_t {
        var ui = $me.ui
        var mark = ui.element_begin(&$me.el)
        var response = ui.$show($me)
        ui.element_end(&$me.el, &mark, &response)
        return response
    }
}

// Every method of Element for builder T whose Widget::show is its own `widget_show` method.
macro ui_element_own(ty T, ident me) -> quote {
    @ui_element_methods($T, $me)
    pub fn $T.with($me, fn(ptr<$T>):void f):$T {
        var b = $me
        f(&b)
        return b
    }
    pub fn $T.show($me):void {
        $me.placed()
    }
    #inline never
    pub fn $T.placed(*$me):ui_core_response_t {
        var ui = $me.ui
        var mark = ui.element_begin(&$me.el)
        var response = $me.widget_show()
        ui.element_end(&$me.el, &mark, &response)
        return response
    }
}

// ---------------------------------------------------------------------------
// Ui::add: a widget defined outside, declared under its own id
// ---------------------------------------------------------------------------

// Widget: what Ui::add can place.
pub type ui_widget_t = interface {
    fn show(ptr<ui_core_t> ui):ui_core_response_t
}

// Element<W> for a widget of the app's own.
pub type ui_add_t<W> = struct {
    ptr<ui_core_t> ui
    W widget
    ui_element_t el
}

// Ui::add
#where W:ui_widget_t
pub fn ui_core_t.add<W>(*self, W widget):ui_add_t<W> {
    return ui_add_t<W>{ui: self, widget: widget}
}

// Element::with: changes the widget being declared.
pub fn ui_add_t<W>.with(self, fn(ptr<W>):void f):ui_add_t<W> {
    var b = self
    f(&b.widget)
    return b
}

// Element::place of a scoped element: ids and locals inside differ between instances.
pub fn ui_add_t<W>.placed(*self):ui_core_response_t {
    var ui = self.ui
    var mark = ui.element_begin(&self.el)
    var id = ui.next_id(UI_KIND_WIDGET)
    ui.nested_enter(id)
    var response = self.widget.show(ui)
    ui.nested_leave()
    ui.element_end(&self.el, &mark, &response)
    return response
}

pub fn ui_add_t<W>.show(self):void {
    self.placed()
}

@ui_element_methods(ui_add_t<W>, self)
