mod core

import libc
import cpui.src.font.{font_t, font_ui, font_weight_medium}
import cpui.src.render

// Port of crates/cpui/src/ui/form.rs: Field (Ui::field), a label over (or, in a form, beside) a
// control with its description and error, and Form (Ui::form), which lines the labels of its
// fields up in one column.
//
// Ui::form is ui.has_form / form_width / form_widest (core/ui_core.x), Context::first_control is
// ctx.has_first_control / first_control (core/context_core.x); Context::forms is a local per form.

fn form_star_gap():f32 {
    return 2.0 as f32
}

// ---------------------------------------------------------------------------
// Field
// ---------------------------------------------------------------------------

pub type ui_field_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t label
    bool has_description
    ui_core_range_t description_text
    bool has_error
    ui_core_range_t error_text
    bool frames_error
    bool is_required
}

// What Field::children keeps between declaring the label and the control, and after.
pub type ui_field_scope_t = struct {
    bool clicked
    int focusables
    int accesses
    bool invalid
}

// Ui::field: `label` over the control declared in `children`, or beside it in a form. A press on
// the label focuses the control, and the label names it for assistive technology.
pub fn ui_core_t.field(*self, string label):ui_field_t {
    return ui_field_t{ui: self, label: self.push_text(label), frames_error: true}
}

// Help under the control, in muted small text, and its description for assistive technology.
pub fn ui_field_t.description(self, string text):ui_field_t {
    var f = self
    f.has_description = true
    f.description_text = (*f.ui).push_text(text)
    return f
}

// An error under the control, in the danger color; the control shows an error frame and is
// marked invalid.
pub fn ui_field_t.error(self, string text):ui_field_t {
    var f = self
    f.has_error = true
    f.error_text = (*f.ui).push_text(text)
    return f
}

// Whether an error also frames the control in the danger color (the default).
pub fn ui_field_t.error_frame(self, bool on):ui_field_t {
    var f = self
    f.frames_error = on
    return f
}

// A star after the label, and the control marked required.
pub fn ui_field_t.required(self):ui_field_t {
    var f = self
    f.is_required = true
    return f
}

// Field::when: applies `f` when `condition` is true, as Element::when does.
pub fn ui_field_t.when(self, bool condition, fn(ui_field_t):ui_field_t f):ui_field_t {
    if condition { return f(self) }
    return self
}

// Field::when_some: applies `f` to the value when there is one (Option<T> as has + value), as
// Element::when_some does.
pub fn ui_field_t.when_some<V>(self, bool has, V value, fn(ui_field_t, V):ui_field_t f):ui_field_t {
    if has { return f(self, value) }
    return self
}

pub fn ui_field_t.children(self, fn(ptr<ui_core_t>):void body):void {
    var scope = self.begin()
    body(self.ui)
    self.end(&scope)
}

// Field::children up to the control, for declaring it without a closure; end closes it.
pub fn ui_field_t.begin(self):ui_field_scope_t {
    var ui = self.ui
    var t = &ui.theme
    var id = (*ui).next_id(UI_KIND_FIELD)
    var size = t.font_size
    if ui.has_text_size { size = ui.text_size }
    var gap = t.spacing * 0.75
    var outer = style_column().w_fill().with_gap(gap)
    if ui.has_form { outer = style_row().w_fill().with_gap(t.spacing * 1.5).items_start() }
    (*ui).open_plain(outer)
    (*ui).nested_enter(id)
    // Clicking the label focuses the control.
    var label_id = (*ui).next_id(UI_KIND_TEXT)
    var clicked = (*ui).respond(label_id, !ui.disabled).clicked
    var label_node = 0 as u32
    if ui.has_form {
        var measured = (*ui).label_width(self.label, size)
        if self.is_required {
            var star = (*ui).measure_text(form_label_font(size), '*')
            if star.status == 1 { measured += form_star_gap() + libc.ceilf(star.width) } else { measured += form_star_gap() }
        }
        if measured > ui.form_widest { ui.form_widest = measured }
        // Align the label with the control's first line of text.
        var top = (t.control_height - (*ui).glyph_height(size)) / 2.0
        if top < 0.0 { top = 0.0 }
        var width = ui.form_width
        if measured > width { width = measured }
        (*ui).open_plain(style_row().w_px(width).justify_end().pt(top))
        label_node = (*ui).field_label(self.label, size, self.is_required)
        ui.tree.close()
    } else {
        label_node = (*ui).field_label(self.label, size, self.is_required)
    }
    (*ui).widget_add(label_id, label_node)
    (*ui).open_plain(style_column().w_fill().with_gap(gap))
    var scope = ui_field_scope_t{clicked: clicked, focusables: ui.focusables.len(), accesses: ui.ctx.access.len(), invalid: ui.invalid}
    ui.ctx.has_first_control = false
    ui.invalid = self.has_error && self.frames_error
    return scope
}

pub fn ui_field_t.end(self, ptr<ui_field_scope_t> scope):void {
    var ui = self.ui
    var t = &ui.theme
    ui.invalid = scope.invalid
    // The first Tab stop among the control's.
    var has_stop = false
    var stop = 0 as u64
    var i = scope.focusables
    for i < ui.focusables.len() {
        var fid = ui.focusables[i].id
        if !context_core_vec_has_u64(ui.ctx.tab_skipped, fid) {
            has_stop = true
            stop = fid
            break
        }
        i += 1
    }
    var has_first = ui.ctx.has_first_control
    var first = ui.ctx.first_control
    if self.has_description { (*ui).text_from(self.description_text).text_sm().text_color(t.muted_foreground).show() }
    if self.has_error { (*ui).text_from(self.error_text).text_sm().text_color(t.danger).show() }
    ui.tree.close()
    // Label, description and error belong to the field's first control, enabled or not. Among
    // choices, such as radios, the one Tab reaches stands for them.
    var from = scope.accesses
    var at_first = form_find(ui, from, has_first, first)
    var at_stop = form_find(ui, from, has_stop, stop)
    var at = at_first
    if at_first >= 0 && at_stop >= 0 {
        if form_alike(&ui.ctx.access[at_first], &ui.ctx.access[at_stop]) { at = at_stop }
    } else if at_first < 0 {
        at = at_stop
    }
    // A press on the label focuses that control, if it can be used.
    var has_target = has_stop
    var target = stop
    if at >= 0 {
        has_target = true
        target = ui.ctx.access[at].id
    }
    if scope.clicked && (at < 0 || !ui.ctx.access[at].disabled) && has_target {
        var usable = false
        var k = scope.focusables
        for k < ui.focusables.len() {
            if ui.focusables[k].id == target {
                usable = true
                break
            }
            k += 1
        }
        if usable {
            ui.ctx.focus.focus_set = true
            ui.ctx.focus.focus = target
            ui.ctx.focus.focus_visible = true
        }
    }
    if at >= 0 {
        // A control made of named parts, as a time input, takes the label as a whole.
        var named = at
        if ui.ctx.access[at].has_owner {
            var whole = form_find(ui, from, true, ui.ctx.access[at].owner)
            if whole >= 0 { named = whole }
        }
        var n = &ui.ctx.access[named]
        if n.label.start >= n.label.end { n.label = self.label }
        var access = &ui.ctx.access[at]
        // An error is heard before what the control says of itself.
        if self.has_error {
            access.description = self.error_text
        } else if self.has_description && access.description.start >= access.description.end {
            access.description = self.description_text
        }
        access.invalid = self.has_error
        access.required = self.is_required
    }
    (*ui).nested_leave()
    ui.tree.close()
}

// The index of the record of `id` declared since `from`, or -1.
fn form_find(ptr<ui_core_t> ui, int from, bool has, u64 id):int {
    if !has { return -1 }
    var i = from
    for i < ui.ctx.access.len() {
        if ui.ctx.access[i].id == id { return i }
        i += 1
    }
    return -1
}

// Whether `b` is one of the choices `a` is: parts of one owner, or radios.
fn form_alike(ptr<access_t> a, ptr<access_t> b):bool {
    if a.has_owner { return b.has_owner && b.owner == a.owner }
    return a.role == ACCESS_ROLE_RADIO_BUTTON && b.role == a.role
}

// Ui::label_width: `text` in the label font, rounded up.
pub fn ui_core_t.label_width(*self, ui_core_range_t text, f32 size):f32 {
    var m = self.measure_range(form_label_font(size), text)
    if m.status != 1 { return 0.0 }
    return libc.ceilf(m.width)
}

// Ui::glyph_height: the height of a line of glyphs at `size`, the ascent and descent of the UI
// font, rounded up; the size itself, rounded up, without a font system, as text without one is
// sized.
pub fn ui_core_t.glyph_height(*self, f32 size):f32 {
    if self.has_measure {
        var mm = ui_core_measure_metrics_ref(&self.measure_model, font_ui(size))
        if mm[0] { return libc.ceilf(mm[1].ascent + mm[1].descent) }
    }
    return libc.ceilf(size)
}

fn ui_core_t.field_label(*self, ui_core_range_t text, f32 size, bool required):u32 {
    if !required { return self.label_leaf(text, size) }
    var danger = self.theme.danger
    self.open_plain(style_row().with_gap(form_star_gap()))
    var node = self.label_leaf(text, size)
    var star = self.push_text('*')
    self.label_text(star, size, danger, false)
    self.tree.close()
    return node
}

fn ui_core_t.label_leaf(*self, ui_core_range_t text, f32 size):u32 {
    var color = self.theme.foreground
    if self.has_text_color { color = self.text_color }
    return self.label_text(text, size, color, false)
}

// Ui::label_text: text in the label font, a medium weight of the UI font.
pub fn ui_core_t.label_text(*self, ui_core_range_t text, f32 size, render.color_t color, bool wrap):u32 {
    var leaf = ui_core_text_t{}
    leaf.spec.text = text
    leaf.spec.font = form_label_font(size)
    leaf.spec.color = color
    leaf.spec.wrap = wrap
    leaf.spec.align = ALIGN_START
    leaf.spec.width = sizing_fit()
    var line = line_box_t{}
    var node = self.text_node(&leaf.spec, &line)
    self.append_text(&leaf)
    self.elements[node].text_line_box = line
    self.elements[node].text_overflow = line.overflow()
    return node
}

fn form_label_font(f32 size):font_t {
    var f = font_ui(size)
    f.weight = font_weight_medium()
    return f
}

// ---------------------------------------------------------------------------
// Form
// ---------------------------------------------------------------------------

pub type ui_form_t = struct {
    ptr<ui_core_t> ui
}

// What Form::children keeps between its fields and its end.
pub type ui_form_scope_t = struct {
    u64 id
    f32 width
    bool outer
    f32 outer_width
    f32 outer_widest
}

// Ui::form: fields with their labels in one column beside their controls, as wide as the widest
// label.
pub fn ui_core_t.form(*self):ui_form_t {
    return ui_form_t{ui: self}
}

pub fn ui_form_t.children(self, fn(ptr<ui_core_t>):void body):void {
    var scope = self.begin()
    body(self.ui)
    self.end(&scope)
}

pub fn ui_form_t.begin(self):ui_form_scope_t {
    var ui = self.ui
    var gap = ui.theme.spacing * 1.5
    var id = (*ui).next_id(UI_KIND_CONTAINER)
    // Context::forms: the label column width of the last build.
    var width = *(*ui).local_box(ui_core_with_str(id, 'form'), 0.0 as f32)
    (*ui).open_plain(style_column().w_fill().with_gap(gap))
    var scope = ui_form_scope_t{id: id, width: width, outer: ui.has_form, outer_width: ui.form_width, outer_widest: ui.form_widest}
    ui.has_form = true
    ui.form_width = width
    ui.form_widest = 0.0
    (*ui).nested_enter(id)
    return scope
}

pub fn ui_form_t.end(self, ptr<ui_form_scope_t> scope):void {
    var ui = self.ui
    (*ui).nested_leave()
    // Build again if the label column width changed.
    var widest = ui.form_widest
    ui.has_form = scope.outer
    ui.form_width = scope.outer_width
    ui.form_widest = scope.outer_widest
    if widest != scope.width { ui.ctx.relayout = true }
    *(*ui).local_box(ui_core_with_str(scope.id, 'form'), 0.0 as f32) = widest
    ui.tree.close()
}
