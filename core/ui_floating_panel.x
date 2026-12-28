mod core

import cpui.render as render
import cpui.icons as icons

// Port of crates/cpui/src/ui/floating_panel.rs: panels that float over the window, which the user
// moves by the title bar and resizes by the edges.
//
// Rust's &mut (f32, f32) for where the panel is and how large are ptr<layout_point_t> (x, y and
// w, h).

// How deep the grab area along each edge of a resizable panel reaches inside it.
pub const UI_FLOATING_PANEL_EDGE = 4.0
// How long the grab area of each corner is along both edges.
pub const UI_FLOATING_PANEL_CORNER = 12.0
// The width of a panel that is given none, at a text scale of 1.
pub const UI_FLOATING_PANEL_WIDTH = 280.0
// The size below which the user cannot resize a panel, at a text scale of 1.
pub const UI_FLOATING_PANEL_MIN_W = 160.0
pub const UI_FLOATING_PANEL_MIN_H = 96.0

// HANDLES: the sides and corners a panel is resized by, -1 for the start of an axis, 1 for its end,
// 0 between, and the cursor over each.
fn ui_floating_handle(int i):(string, int, int, int) {
    if i == 0 { return ('n', 0, -1, CURSOR_RESIZE_VERTICAL) }
    if i == 1 { return ('s', 0, 1, CURSOR_RESIZE_VERTICAL) }
    if i == 2 { return ('w', -1, 0, CURSOR_RESIZE_HORIZONTAL) }
    if i == 3 { return ('e', 1, 0, CURSOR_RESIZE_HORIZONTAL) }
    if i == 4 { return ('nw', -1, -1, CURSOR_RESIZE_NWSE) }
    if i == 5 { return ('se', 1, 1, CURSOR_RESIZE_NWSE) }
    if i == 6 { return ('ne', 1, -1, CURSOR_RESIZE_NESW) }
    return ('sw', -1, 1, CURSOR_RESIZE_NESW)
}

// A panel that floats over the window, created by Ui::floating_panel.
pub type ui_floating_panel_t = struct {
    ptr<ui_core_t> ui
    ptr<layout_point_t> at
    bool has_title
    ui_core_range_t title_text
    bool has_width
    f32 width_px
    // Resizable: the size the app keeps (w, h), or null.
    ptr<layout_point_t> size
    bool has_min_size
    f32 min_w
    f32 min_h
    bool can_close
}

// Where a panel is and how large, which the user's input this frame may change.
type ui_floating_placed_t = struct {
    f32 x
    f32 y
    bool has_size
    f32 w
    f32 h
    // Where the panel was last frame, if it was there.
    bool has_whole
    render.rect_t whole
    f32 window_w
    f32 window_h
    f32 min_w
    f32 min_h
}

// Ui::floating_panel: a panel over the window with its top left corner at `at`, in logical pixels
// from the window's, which the user moves by its title bar.
pub fn ui_core_t.floating_panel(*self, ptr<layout_point_t> at):ui_floating_panel_t {
    return ui_floating_panel_t{ui: self, at: at, size: null}
}

// The title shown in the title bar, which also names the panel for assistive technology.
pub fn ui_floating_panel_t.title(self, string title):ui_floating_panel_t {
    var p = self
    p.has_title = true
    p.title_text = p.ui.push_text(title)
    return p
}

// Adds a close button to the title bar; the response's `closed` tells when it is pressed.
pub fn ui_floating_panel_t.closable(self):ui_floating_panel_t {
    var p = self
    p.can_close = true
    return p
}

// The width, 280 by default; the height is that of the content, up to the window's.
pub fn ui_floating_panel_t.w(self, f32 width):ui_floating_panel_t {
    var p = self
    p.has_width = true
    p.width_px = width
    return p
}

// Lets the user resize the panel by its edges and corners. The app keeps `size` (w, h).
pub fn ui_floating_panel_t.resizable(self, ptr<layout_point_t> size):ui_floating_panel_t {
    var p = self
    p.size = size
    return p
}

// The smallest width and height the user can resize the panel to, 160 by 96 by default.
pub fn ui_floating_panel_t.min_size(self, f32 width, f32 height):ui_floating_panel_t {
    var p = self
    p.has_min_size = true
    p.min_w = width
    p.min_h = height
    return p
}

// Declares the content with `f`, a column that scrolls where it does not fit.
pub fn ui_floating_panel_t.children(self, fn(ptr<ui_core_t>):void f):void {
    self.children_with_response(f)
}

// Declares the content with `f` and passes it the clipped viewport of the scrolling body, as of
// the latest layout (has = false before it is measured).
pub fn ui_floating_panel_t.children_with_viewport(self, fn(ptr<ui_core_t>, bool, render.rect_t):void f):ui_core_response_t {
    var owner = self.ui.peek_id(UI_KIND_OVERLAY)
    return self.children_with_response(fn(ptr<ui_core_t> ui) {
        var viewport = ui.read_scroll_viewport(ui.parent, owner)
        f(ui, viewport[0], viewport[1])
    })
}

// Placed::inside: `at` for a panel `extent` large, where the layout keeps it inside the window.
fn ui_floating_along(f32 at, f32 extent, f32 window):f32 {
    var gap = layout_float_gap()
    var v = at
    if window - gap - extent < v { v = window - gap - extent }
    if v < gap { v = gap }
    return v
}

// stretch: the start and length along one axis of a panel at `from` and `length` once its `side`
// (-1 start, 1 end) is moved by `delta`, at least `min` long and inside a window `window` long.
fn ui_floating_stretch(int side, f32 from, f32 length, f32 delta, f32 min, f32 window):(f32, f32) {
    var gap = layout_float_gap()
    if side == 1 {
        var hi = window - gap - from
        if hi < min { hi = min }
        var l = length + delta
        if l < min { l = min }
        if l > hi { l = hi }
        return (from, l)
    }
    if side == -1 {
        var end = from + length
        var hi = end - min
        if hi < gap { hi = gap }
        var start = from + delta
        if start < gap { start = gap }
        if start > hi { start = hi }
        return (start, end - start)
    }
    return (from, length)
}

// Ui::panel_moved: moves the panel with a press held on its title bar, or with the arrow keys
// while `focused`, which with Shift resize it.
fn ui_core_t.panel_moved(*self, u64 id, u64 title_id, bool focused, ptr<ui_floating_placed_t> placed):void {
    var response = self.respond(title_id, !self.disabled)
    if !placed.has_whole { return }
    var ew = placed.whole.w
    var eh = placed.whole.h
    if self.ctx.input.has_pointer {
        var x = self.ctx.input.pointer_x
        var y = self.ctx.input.pointer_y
        // Where on the bar it was taken, so that the panel does not jump to the pointer.
        if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == title_id {
            var grab = layout_point_t{x: x - placed.whole.x, y: y - placed.whole.y}
            var kept = self.local_mut_pair(id, 'grab', grab)
            *kept = grab
        }
        if response.pressed {
            var g = self.local_mut_pair(id, 'grab', layout_point_t{})
            placed.x = ui_floating_along(x - g.x, ew, placed.window_w)
            placed.y = ui_floating_along(y - g.y, eh, placed.window_h)
        }
    }
    if !focused { return }
    var shift = self.ctx.input.shift
    var step = UI_RESIZABLE_STEP as f32
    var keys = self.ctx.input.widget_keys()
    var k = 0
    for k < keys.len() {
        var key = keys[k]
        k += 1
        var dx = 0.0 as f32
        var dy = 0.0 as f32
        if key == KEY_LEFT {
            dx = -step
        } else if key == KEY_RIGHT {
            dx = step
        } else if key == KEY_UP {
            dy = -step
        } else if key == KEY_DOWN {
            dy = step
        } else {
            continue
        }
        if placed.has_size && shift {
            var sw = ui_floating_stretch(1, placed.x, placed.w, dx, placed.min_w, placed.window_w)
            var sh = ui_floating_stretch(1, placed.y, placed.h, dy, placed.min_h, placed.window_h)
            placed.w = sw[1]
            placed.h = sh[1]
        } else {
            var nx = placed.x + dx
            var ny = placed.y + dy
            placed.x = ui_floating_along(nx, ew, placed.window_w)
            placed.y = ui_floating_along(ny, eh, placed.window_h)
        }
    }
}

// Ui::panel_resized: resizes the panel with a press held on one of its edges or corners.
fn ui_core_t.panel_resized(*self, u64 id, ptr<ui_floating_placed_t> placed):void {
    var i = 0
    for i < 8 {
        var h = ui_floating_handle(i)
        i += 1
        var handle = ui_core_with_str(id, h[0])
        var response = self.respond(handle, !self.disabled)
        if response.hovered || response.pressed { self.ctx.cursor = h[3] }
        if !self.ctx.input.has_pointer || !placed.has_whole { continue }
        var x = self.ctx.input.pointer_x
        var y = self.ctx.input.pointer_y
        var whole = placed.whole
        if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == handle {
            var start = render.rect_t{x: whole.x, y: whole.y, w: whole.w, h: whole.h}
            var kept = self.local_mut_pair(id, 'start', ui_floating_start_t{rect: start, from_x: x, from_y: y})
            *kept = ui_floating_start_t{rect: start, from_x: x, from_y: y}
        }
        if !response.pressed { continue }
        var sp = self.local_mut_pair(id, 'start', ui_floating_start_t{})
        var s = *sp
        var dx = x - s.from_x
        var dy = y - s.from_y
        // The edge the pointer takes moves to it, and the one opposite stays where it is.
        var sx = ui_floating_stretch(h[1], s.rect.x, s.rect.w, dx, placed.min_w, placed.window_w)
        var sy = ui_floating_stretch(h[2], s.rect.y, s.rect.h, dy, placed.min_h, placed.window_h)
        placed.x = sx[0]
        placed.y = sy[0]
        placed.has_size = true
        placed.w = sx[1]
        placed.h = sy[1]
    }
}

// The kept start of a resize: the panel's rect and the pointer where it was pressed ([f32; 6]).
type ui_floating_start_t = struct {
    render.rect_t rect
    f32 from_x
    f32 from_y
}

// Ui::panel_title: the title bar of a panel, its title, and the close button where it has one.
// Returns whether that was pressed.
fn ui_core_t.panel_title(*self, u64 id, bool has_title, ui_core_range_t title, bool closable, f32 ring):bool {
    var t = &self.theme
    var style = style_row().w_fill().h_px(t.control_height).pl(t.spacing * 1.5).pr(t.spacing / 2.0).with_gap(t.spacing).rounded_t(t.radius_lg).focus_ring(*t, ring)
    var node = self.open_plain(style)
    self.interactive(id, node)
    if !self.disabled { self.ctx.grabbers.push(id) }
    if has_title {
        self.text_from(title).font_weight(600).truncate().width(sizing_fill()).show()
    } else {
        self.spacer()
    }
    var closed = false
    if closable {
        var close = self.locale.close
        self.nested_enter(ui_core_with_str(id, 'close'))
        var button = self.button(close).icon(icon_named(icons.ICON_CLOSE)).icon_only()
        closed = button.ghost().small().tooltip(close).clicked()
        self.nested_leave()
    }
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_TITLE_BAR)
    if has_title { access.label = title }
    return closed
}

// Ui::panel_handles: the areas along the edges and at the corners of a panel that resize it, over
// the content.
fn ui_core_t.panel_handles(*self, u64 id):void {
    if self.disabled { return }
    var corner_len = UI_FLOATING_PANEL_CORNER as f32
    var edge_len = UI_FLOATING_PANEL_EDGE as f32
    var i = 0
    for i < 8 {
        var h = ui_floating_handle(i)
        i += 1
        var handle = ui_core_with_str(id, h[0])
        var sx = h[1]
        var sy = h[2]
        // A side lies between the corners, a corner reaches along both edges.
        var style = style_default().set_absolute()
        if sx == -1 {
            style = style.left(0.0)
        } else if sx == 1 {
            style = style.right(0.0)
        } else {
            style = style.left(corner_len).right(corner_len)
        }
        if sy == -1 {
            style = style.top(0.0)
        } else if sy == 1 {
            style = style.bottom(0.0)
        } else {
            style = style.top(corner_len).bottom(corner_len)
        }
        var corner = sx != 0 && sy != 0
        var len = edge_len
        if corner { len = corner_len }
        if sx != 0 { style = style.w_px(len) }
        if sy != 0 { style = style.h_px(len) }
        var node = self.open_plain(style)
        self.widget_add(handle, node)
        self.tree.close()
    }
}

fn ui_floating_room(f32 length):f32 {
    var r = length - (2.0 as f32) * layout_float_gap()
    if r < (0.0 as f32) { r = 0.0 as f32 }
    return r
}

// FloatingPanel::children_with_response: declares the content with `f`, and returns the panel's
// response: `closed` when the close button is pressed, `pressed` while a press that began in the
// panel is held, for bringing it to the front.
pub fn ui_floating_panel_t.children_with_response(self, fn(ptr<ui_core_t>):void f):ui_core_response_t {
    var ui = self.ui
    var t = &ui.theme
    var id = ui.peek_id(UI_KIND_OVERLAY)
    var window = ui.logical_size()
    var min_w = t.wider(UI_FLOATING_PANEL_MIN_W as f32)
    var min_h = t.wider(UI_FLOATING_PANEL_MIN_H as f32)
    if self.has_min_size {
        min_w = self.min_w
        min_h = self.min_h
    }
    var whole = ui.ctx.full_rect_of(id)
    var placed = ui_floating_placed_t{x: self.at.x, y: self.at.y, has_whole: whole[0], whole: whole[1], window_w: window[0], window_h: window[1], min_w: min_w, min_h: min_h}
    if self.size != null {
        placed.has_size = true
        placed.w = self.size.x
        placed.h = self.size.y
    }
    var title_id = ui_core_with_str(id, 'title')
    var keys = input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN)
    var tf = ui.take_focus(title_id, keys)
    var focused = tf[0]
    var ring = tf[1]
    ui.panel_moved(id, title_id, focused, &placed)
    if placed.has_size { ui.panel_resized(id, &placed) }
    // Only what the user did is written: fitting a smaller window is for display.
    self.at.x = placed.x
    self.at.y = placed.y
    if self.size != null && placed.has_size {
        self.size.x = placed.w
        self.size.y = placed.h
    }

    // The border takes no room of its own, so the padding keeps the content off it.
    var style = ui.panel_style(1.0).with_gap(0.0)
    if placed.has_size {
        var w = placed.w
        var room_w = ui_floating_room(window[0])
        if room_w < w { w = room_w }
        var h = placed.h
        var room_h = ui_floating_room(window[1])
        if room_h < h { h = room_h }
        style = style.w_px(w).h_px(h)
    } else {
        var w = t.wider(UI_FLOATING_PANEL_WIDTH as f32)
        if self.has_width { w = self.width_px }
        var room_w = ui_floating_room(window[0])
        if room_w < w { w = room_w }
        style = style.w_px(w)
    }
    var fixed = placed.has_size
    // What the panel has besides its body: the title bar, the separator and the border.
    var chrome = t.control_height + (3.0 as f32)
    var widgets = ui.widgets.len()
    var layer = ui.float_layer_begin(ui_overlay_place(place_at(placed.x, placed.y)), style, true)
    var closed = ui.panel_title(title_id, self.has_title, self.title_text, self.can_close, ring)
    ui.separator()
    var body = style_column().w_fill().p(t.spacing * (2.0 as f32)).with_gap(t.spacing)
    if fixed {
        body = body.h_fill()
    } else {
        // A panel taller than the window scrolls.
        var tall = ui_floating_room(window[1]) - chrome
        if tall < (0.0 as f32) { tall = 0.0 as f32 }
        body = body.max_h(tall)
    }
    // Ui::scroll_area(body, false, ScrollSetup::default(), f)
    var area = ui.scroll()
    area.style_value = body
    ui.container_begin_at(&area)
    f(ui)
    ui.container_end()
    if fixed { ui.panel_handles(id) }
    ui.float_layer_end()
    var panel = layer.id
    var response = ui.respond(panel, !ui.disabled)
    response.pressed = ui.ctx.has_active && ui.within(panel, widgets, ui_core_opt_id_t{has: true, id: ui.ctx.active})
    var hv = ui.ctx.hovered()
    response.hovered = ui.within(panel, widgets, ui_core_opt_id_t{has: hv[0], id: hv[1]})
    response.closed = closed
    var access = ui.describe(panel, layer.node, ACCESS_ROLE_DIALOG)
    if self.has_title { access.label = self.title_text }
    return response
}
