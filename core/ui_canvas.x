mod core

import cpui.render as render

// Port of crates/cpui/src/ui/canvas.rs: Ui::canvas, recorded draw commands (core/ui_painter.x), and
// Ui::custom_area, drawn by App::paint. Also the text a canvas or custom area takes (Ime); Ui::ime_on,
// Ui::set_ime_caret and Ui::key_pressed_on, which read it and the keys it takes, are in ui_ui_input.x.
//
//   var dot = ui.canvas(sizing_fixed(12.0), sizing_fixed(12.0)).paint(fn(ptr<painter_t> p) {
//       var color = p.theme().border_strong
//       if p.response().hovered { color = p.theme().accent }
//       p.rounded(render.rect_new(0.0, 0.0, 12.0, 12.0), 6.0, color)
//   })
//
// Each canvas is a node with Content::Drawing (UI_CORE_CONTENT_DRAWING): its commands, the size they
// were drawn at, and their hash (draw_hash), so that it is not redrawn while the commands match the
// previous frame's. A canvas drawn at a size other than its laid-out one asks for another pass
// (publish_layout), as Context::after_layout does.

// ---------------------------------------------------------------------------
// Canvas: ui.canvas(w, h)....paint(fn(ptr<painter_t> p) { ... })
// ---------------------------------------------------------------------------

pub type ui_core_canvas_t = struct {
    ptr<ui_core_t> ui
    sizing_t width
    sizing_t height
    bool is_focusable
    // Taken from the rest of the window while it has focus.
    u64 taken_keys
    // Takes text through the keyboard and the input method while it has focus.
    bool takes_text
    f32 radius
    // The pointer passes through it (Canvas::pointer_events_none).
    bool is_passive
    // Asks for a frame on every move of the pointer in it (Canvas::track_pointer).
    bool tracks_pointer
    // Only shows something: presses go to the widget around it (Canvas::decoration).
    bool is_decoration
    // How it is described to assistive technology; not at all unless one of these is set.
    bool has_role
    int role
    bool has_label
    ui_core_range_t label
    bool has_description
    ui_core_range_t description
    bool has_value
    ui_core_range_t value
    bool has_range
    f64 range_value
    f64 range_min
    f64 range_max
}

// A canvas `width` by `height`, drawn with paint. sizing_fixed(n) is a fixed size.
pub fn ui_core_t.canvas(*self, sizing_t width, sizing_t height):ui_core_canvas_t {
    return ui_core_canvas_t{ui: self, width: width, height: height}
}

// Takes keyboard focus: it is a Tab stop, a press focuses it, and while focused from the keyboard it
// shows the theme's focus ring around its box. The response's `focused` tells whether it has focus.
// Disabled, it takes none.
pub fn ui_core_canvas_t.focusable(self):ui_core_canvas_t {
    var c = self
    c.is_focusable = true
    return c
}

// The `count` keys (KEY_*) at `keys` the canvas handles while it has focus, read with ui.key_pressed_on; the rest of the
// window no longer sees them then. Also makes it focusable.
pub fn ui_core_canvas_t.keys(self, ptr<int> keys, int count):ui_core_canvas_t {
    var c = self
    c.is_focusable = true
    c.taken_keys = keyset_union(c.taken_keys, ui_canvas_keyset(keys, count))
    return c
}

// Takes text while it has focus: typed, pasted and composed with an input method, read with
// ui.ime_on or, while drawing, painter.ime. The canvas draws the text and the composition itself,
// and tells the input method where the caret is with painter.ime_caret.
//
// Also takes the editing keys of a text input, such as Backspace, Enter and the arrows, read with
// ui.key_pressed_on, and makes it focusable.
pub fn ui_core_canvas_t.ime(self):ui_core_canvas_t {
    var c = self
    c.takes_text = true
    c.is_focusable = true
    c.taken_keys = keyset_union(c.taken_keys, keyset_editing())
    return c
}

// What assistive technology is told the canvas is (an ACCESS_ROLE_*): a slider, a meter, a button.
// Without one, a canvas given a name or a value is an image.
pub fn ui_core_canvas_t.aria_role(self, int role):ui_core_canvas_t {
    var c = self
    c.has_role = true
    c.role = role
    return c
}

// The name assistive technology reads.
pub fn ui_core_canvas_t.aria_label(self, string text):ui_core_canvas_t {
    var c = self
    c.has_label = true
    c.label = (*self.ui).push_text(text)
    return c
}

// Tells assistive technology more than the name does, without drawing anything.
pub fn ui_core_canvas_t.aria_description(self, string text):ui_core_canvas_t {
    var c = self
    c.has_description = true
    c.description = (*self.ui).push_text(text)
    return c
}

// The value assistive technology reads, as text: "3 of 5 stars".
pub fn ui_core_canvas_t.aria_value(self, string text):ui_core_canvas_t {
    var c = self
    c.has_value = true
    c.value = (*self.ui).push_text(text)
    return c
}

// A numeric value between `min` and `max`, for a slider, meter or progress. Assistive technology
// steps a slider with the arrow keys, so take those with keys.
pub fn ui_core_canvas_t.aria_range(self, f64 value, f64 min, f64 max):ui_core_canvas_t {
    var c = self
    c.has_range = true
    c.range_value = value
    c.range_min = min
    c.range_max = max
    return c
}

// The corner radius of the box, which its focus ring follows.
pub fn ui_core_canvas_t.rounded(self, f32 radius):ui_core_canvas_t {
    var c = self
    c.radius = radius
    if !(c.radius > 0.0) { c.radius = 0.0 }
    return c
}

// Lets the pointer pass through to what is under the canvas, such as the row it is drawn in: presses
// and hover go there, and the canvas reports neither. Keyboard focus is unchanged.
pub fn ui_core_canvas_t.pointer_events_none(self):ui_core_canvas_t {
    var c = self
    c.is_passive = true
    return c
}

// Asks for a frame on every move of the pointer over the canvas, where normally a frame follows only
// a change of the hovered widget, a drag or a touch. For anything drawn from the pointer's position,
// read with ui.pointer and ui.set_cursor.
pub fn ui_core_canvas_t.track_pointer(self):ui_core_canvas_t {
    var c = self
    c.tracks_pointer = true
    return c
}

// Crate-private in Rust: only shows something, as an icon does; in a widget that takes presses they
// go to that widget, while it is still hovered for a tooltip.
pub fn ui_core_canvas_t.decoration(self):ui_core_canvas_t {
    var c = self
    c.is_decoration = true
    return c
}

// Places the canvas and returns its interaction result. `body` runs immediately and records drawing
// commands with a painter, which are drawn at the canvas's position after layout. The canvas is not
// redrawn while the recorded commands match the previous frame's.
pub fn ui_core_canvas_t.paint(self, fn(ptr<painter_t>):void body):ui_core_response_t {
    var p = painter_t{}
    self.paint_begin(&p)
    body(&p)
    self.paint_end(&p)
    return p.resp
}

// What paint does before and after `body`, apart from it, as a program has one paint for each closure.
#inline never
fn ui_core_canvas_t.paint_begin(*self, ptr<painter_t> p) {
    var ui = self.ui
    var id = (*ui).next_id(UI_KIND_CANVAS)
    var response = (*ui).respond(id, !ui.disabled)
    if self.tracks_pointer && response.hovered {
        ui.ctx.pointer_tracked = true
    }
    if self.is_focusable {
        var taken = (*ui).take_focus(id, self.taken_keys)
        response.focused = taken[0]
        response.ring = taken[1]
    }
    var size = ui.ctx.local_rect_or(id, response.last_rect)
    p.ui = ui
    p.start = ui.draw_cmds.len() as u32
    p.width = size.w
    p.height = size.h
    p.resp = response
    p.hasher = render.fx_hasher_new()
    p.takes_text = self.takes_text && response.focused
}

#inline never
fn ui_core_canvas_t.paint_end(*self, ptr<painter_t> p) {
    var ui = self.ui
    var id = p.resp.id
    var style = ui_canvas_style(ui, self.width, self.height, self.radius, p.resp.ring)
    var content = ui_core_content_t{}
    content.kind = UI_CORE_CONTENT_DRAWING
    content.draw_sized = true
    content.draw_start = p.start
    content.draw_end = ui.draw_cmds.len() as u32
    content.draw_hash = p.hasher.finish()
    content.draw_w = p.width
    content.draw_h = p.height
    var node = ui.leaf_at(&style, 0.0, 0.0, &content)
    if self.is_decoration {
        (*ui).widget_add(id, node)
        ui.ctx.register_decoration(id, node)
    } else {
        (*ui).widget(id, node, self.is_passive)
    }
    if self.is_focusable {
        (*ui).focus_order(id, node)
    }
    if p.takes_text {
        // Without a caret, candidates open at the canvas.
        var caret = render.rect_new(0.0, 0.0, p.width, p.height)
        if p.has_caret { caret = p.caret }
        ui_canvas_take_text(ui, id, node, caret)
    }
    if self.has_role || self.has_label || self.has_description || self.has_value || self.has_range {
        var role = ACCESS_ROLE_IMAGE
        if self.has_role { role = self.role }
        var disabled = ui.disabled
        var access = (*ui).describe(id, node, role)
        access.label = self.label
        access.description = self.description
        access.value = self.value
        if self.has_range { access.set_numeric(self.range_value, self.range_min, self.range_max) }
        access.disabled = disabled
    }
    if p.is_opaque {
        ui.ctx.damage_mark_opaque(node)
    }
}

// The style of a canvas or custom area: Style::default().w(width).h(height).rounded(radius).focus_ring(theme, ring).
fn ui_canvas_style(ptr<ui_core_t> ui, sizing_t width, sizing_t height, f32 radius, f32 ring):style_t {
    var style = style_default()
    style.width = width
    style.height = height
    if radius > 0.0 { style.radius = render.corners_all(radius) }
    if ring > 0.0 {
        style.has_ring = true
        style.ring_width = 3.0
        style.ring_color = ui.theme.ring.alpha(ui.theme.ring.a * ring)
    }
    return style
}

// KeySet::of(keys): the `count` keys at `keys`.
fn ui_canvas_keyset(ptr<int> keys, int count):u64 {
    var bits = 0 as u64
    var i = 0
    for i < count {
        var key = (keys as anyptr as int + i * @sizeof(int)) as anyptr as ptr<int>
        bits = bits | input_keyset_of(*key)
        i += 1
    }
    return bits
}

// ctx.ime = Some(ImeTarget { id, node, caret }): the widget the input method and soft keyboard serve
// this frame, its caret in its own coordinates.
fn ui_canvas_take_text(ptr<ui_core_t> ui, u64 id, u32 node, render.rect_t caret) {
    var st = &ui.ctx.text_inputs
    st.ime_set = true
    st.ime_id = id
    st.ime_node = node
    st.ime_caret = caret
}

// ---------------------------------------------------------------------------
// CustomArea: ui.custom_area(tag, w, h).revision(rev).response(), drawn by App::paint
// ---------------------------------------------------------------------------

pub type ui_core_custom_area_t = struct {
    ptr<ui_core_t> ui
    u32 tag
    sizing_t width
    sizing_t height
    bool is_opaque
    bool has_rev
    u64 rev
    bool is_focusable
    // Taken from the rest of the window while it has focus.
    u64 taken_keys
    // Takes text through the keyboard and the input method while it has focus.
    bool takes_text
    f32 radius
    bool is_passive
    // Asks for a frame on every move of the pointer in it (CustomArea::track_pointer).
    bool tracks_pointer
    ui_element_t el
}

// An area that App::paint draws directly with a render.frame_t. Use it when an area needs the full
// drawing API or has a lot of content. `tag` is passed back when painting to tell the areas apart.
//
// It is redrawn every frame by default. With a revision it is redrawn only when the revision or its
// position changes, or something else redraws part of it. Like a canvas, it can also take keyboard
// focus, keys and text.
pub fn ui_core_t.custom_area(*self, u32 tag, sizing_t width, sizing_t height):ui_core_custom_area_t {
    return ui_core_custom_area_t{ui: self, tag: tag, width: width, height: height}
}

// Declares that painting fills the whole area opaquely, so the background fill is skipped.
pub fn ui_core_custom_area_t.opaque(self):ui_core_custom_area_t {
    var c = self
    c.is_opaque = true
    return c
}

// The content revision: the area is redrawn only when it or the area's position changes, or something
// else redraws part of it. Without one, it is redrawn every frame.
pub fn ui_core_custom_area_t.revision(self, u64 rev):ui_core_custom_area_t {
    var c = self
    c.has_rev = true
    c.rev = rev
    return c
}

// Takes keyboard focus: it is a Tab stop, a press focuses it, and while focused from the keyboard it
// shows the theme's focus ring around its box. Disabled, it takes none.
pub fn ui_core_custom_area_t.focusable(self):ui_core_custom_area_t {
    var c = self
    c.is_focusable = true
    return c
}

// The `count` keys (KEY_*) at `keys` the area handles while it has focus, read with ui.key_pressed_on; the rest of the
// window no longer sees them then. Also makes it focusable.
pub fn ui_core_custom_area_t.keys(self, ptr<int> keys, int count):ui_core_custom_area_t {
    var c = self
    c.is_focusable = true
    c.taken_keys = keyset_union(c.taken_keys, ui_canvas_keyset(keys, count))
    return c
}

// Takes text while it has focus: typed, pasted and composed with an input method, read with
// ui.ime_on. The area draws the text and the composition itself, and tells the input method where
// the caret is with ui.set_ime_caret. Also takes the editing keys of a text input and makes it
// focusable. With a revision, change it when the text or the composition changes.
pub fn ui_core_custom_area_t.ime(self):ui_core_custom_area_t {
    var c = self
    c.takes_text = true
    c.is_focusable = true
    c.taken_keys = keyset_union(c.taken_keys, keyset_editing())
    return c
}

// The corner radius of the box, which its focus ring follows.
pub fn ui_core_custom_area_t.rounded(self, f32 radius):ui_core_custom_area_t {
    var c = self
    c.radius = radius
    if !(c.radius > 0.0) { c.radius = 0.0 }
    return c
}

// Lets the pointer pass through to what is under the area: presses and hover go there, and the area
// reports neither. Keyboard focus is unchanged.
pub fn ui_core_custom_area_t.pointer_events_none(self):ui_core_custom_area_t {
    var c = self
    c.is_passive = true
    return c
}

// Asks for a frame on every move of the pointer over the area, for anything drawn from the pointer's
// position, read with ui.pointer and ui.set_cursor.
pub fn ui_core_custom_area_t.track_pointer(self):ui_core_custom_area_t {
    var c = self
    c.tracks_pointer = true
    return c
}

// Widget::show for CustomArea; Element places it (ui_element_own).
fn ui_core_custom_area_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = (*ui).next_id(UI_KIND_CUSTOM)
    var response = (*ui).respond(id, !ui.disabled)
    if self.tracks_pointer && response.hovered {
        ui.ctx.pointer_tracked = true
    }
    if self.is_focusable {
        var taken = (*ui).take_focus(id, self.taken_keys)
        response.focused = taken[0]
        response.ring = taken[1]
    }
    var style = ui_canvas_style(ui, self.width, self.height, self.radius, response.ring)
    var node = ui.tree.open_style(&style)
    var content = frame_vec_append_zero(&ui.elements)
    content.kind = UI_CORE_CONTENT_CUSTOM
    content.custom_tag = self.tag
    content.custom_rev = self.rev
    content.custom_has_rev = self.has_rev
    ui.tree.close()
    (*ui).widget(id, node, self.is_passive)
    if self.is_focusable {
        (*ui).focus_order(id, node)
    }
    if self.takes_text && response.focused {
        // Until ui.set_ime_caret, candidates open at the area.
        var area = ui.ctx.local_rect_or(id, response.last_rect)
        ui_canvas_take_text(ui, id, node, render.rect_new(0.0, 0.0, area.w, area.h))
    }
    if self.is_opaque {
        ui.ctx.damage_mark_opaque(node)
    }
    return response
}

@ui_element_own(ui_core_custom_area_t, self)

// ---------------------------------------------------------------------------
// Ime: the text a canvas or custom area that takes text receives while it has focus
// ---------------------------------------------------------------------------

pub type ui_ime_t = struct {
    ptr<input_frame_t> input
}

// Text typed, pasted or committed by the input method this frame: insert it at the caret, replacing
// the selection. Enter and Backspace arrive as keys, not as text.
pub fn ui_ime_t.text(self):string {
    return self.input.widget_text()
}

// The user pasted with the keyboard this frame, whether or not the clipboard held text, which arrives
// in text. Read an image it held with ui.clipboard_image.
pub fn ui_ime_t.pasted(self):bool {
    return self.input.widget_pasted()
}

// Text the input method is composing, not committed yet: draw it at the caret, usually underlined,
// without adding it to the text. Empty when not composing.
pub fn ui_ime_t.preedit(self):string {
    return self.input.preedit
}

// The input method's cursor in preedit, a byte range (start, end): empty for a caret, otherwise the
// segment being converted. `false` places the caret at the end.
pub fn ui_ime_t.preedit_cursor(self):(bool, int, int) {
    var input = self.input
    if !input.has_preedit_cursor { return (false, 0, 0) }
    var start = input.preedit_start
    var end = input.preedit_end
    var preedit = input.preedit
    var valid = start <= end && ui_canvas_char_boundary(preedit, start) && ui_canvas_char_boundary(preedit, end)
    if !valid { return (false, 0, 0) }
    return (true, start, end)
}

// str::is_char_boundary.
fn ui_canvas_char_boundary(string s, int at):bool {
    if at == 0 { return true }
    if at < 0 || at > s.len() { return false }
    if at == s.len() { return true }
    return ((s[at] as int) & 0xc0) != 0x80
}
