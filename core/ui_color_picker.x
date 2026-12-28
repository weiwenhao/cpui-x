mod core

import libc
import allocator as ac
import cpui.render as render

// Port of cpui/src/ui/color_picker.rs: a button showing the color, and a panel to choose another.

const UI_COLOR_PICKER_AREA_W = 224.0
const UI_COLOR_PICKER_AREA_H = 140.0
const UI_COLOR_PICKER_BAR = 10.0
const UI_COLOR_PICKER_KNOB = 8.0
const UI_COLOR_PICKER_SWATCH = 20.0

// What a bar shows along its length: the hues, or a color from clear to solid.
const UI_COLOR_PICKER_HUES = 0
const UI_COLOR_PICKER_OPACITY = 1

// ColorPicker: a color picker being set up; `value` is the app's color.
pub type ui_color_picker_t = struct {
    ptr<ui_core_t> ui
    ptr<render.color_t> value
    bool has_alpha
    vec<render.color_t> preset_colors
    bool has_presets
    ui_element_t el
}

// Hsv: hue, saturation and brightness kept beside the color they were taken from, so that a gray
// keeps the hue it was given.
pub type ui_color_picker_hsv_t = struct {
    u32 key
    f32 h
    f32 s
    f32 v
}

// What `parse` reads: a color, and the opacity of an eight-digit code.
pub type ui_color_picker_parsed_t = struct {
    bool ok
    render.color_t color
    bool has_opacity
    f32 opacity
}

// ui.canvas(w, h).paint(..), opened: the painter and where its drawing starts.
type ui_color_picker_canvas_t = struct {
    painter_t p
    u32 start
    f32 w
    f32 h
}

fn ui_color_picker_area_keys():u64 {
    return input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN)
}

fn ui_color_picker_bar_keys():u64 {
    return ui_color_picker_area_keys() | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END)
}

// Ui::color_picker: a button showing `value` and its hex code. Clicking it opens a panel: an area
// for saturation and brightness, a bar for the hue, a field for the hex code, and any presets.
// `value` changes as they are used.
pub fn ui_core_t.color_picker(*self, ptr<render.color_t> value):ui_color_picker_t {
    return ui_color_picker_t{ui: self, value: value}
}

// Adds a bar for opacity, and shows it in the hex code.
pub fn ui_color_picker_t.alpha(self):ui_color_picker_t {
    var c = self
    c.has_alpha = true
    return c
}

// Colors to choose with one click, under the hex code.
pub fn ui_color_picker_t.presets(self, vec<render.color_t> colors):ui_color_picker_t {
    var c = self
    c.preset_colors = colors
    c.has_presets = true
    return c
}

@ui_element(ui_color_picker_t, self, color_picker_show)

// ---------------------------------------------------------------------------
// Colors
// ---------------------------------------------------------------------------

fn ui_color_picker_rem_euclid(f32 x, f32 m):f32 {
    var r = x - libc.floorf(x / m) * m
    if r < 0.0 { r += m }
    if r >= m { r -= m }
    return r
}

fn ui_color_picker_clamp01(f32 v):f32 {
    if v < 0.0 { return 0.0 }
    if v > 1.0 { return 1.0 }
    return v
}

// hsv(): the color of a hue in degrees, a saturation and a brightness.
pub fn ui_color_picker_hsv(f32 h, f32 s, f32 v):render.color_t {
    var c = v * s
    var x = c * (1.0 - libc.fabsf(ui_color_picker_rem_euclid(h / 60.0, 2.0) - 1.0))
    var sector = (ui_color_picker_rem_euclid(h, 360.0) / 60.0) as u32
    var r = c
    var g = x
    var b = 0.0 as f32
    if sector == 1 {
        r = x
        g = c
    } else if sector == 2 {
        r = 0.0
        g = c
        b = x
    } else if sector == 3 {
        r = 0.0
        g = x
        b = c
    } else if sector == 4 {
        g = 0.0
        r = x
        b = c
    } else if sector >= 5 {
        g = 0.0
        b = x
    }
    var m = v - c
    return render.color_t{r: r + m, g: g + m, b: b + m, a: 1.0}
}

// byte(): a channel as 0 to 255.
pub fn ui_color_picker_byte(f32 channel):u32 {
    return libc.roundf(ui_color_picker_clamp01(channel) * 255.0) as u32
}

// key(): the color's RGB as one number, 0xRRGGBB.
pub fn ui_color_picker_key(render.color_t color):u32 {
    return (ui_color_picker_byte(color.r) << 16) | (ui_color_picker_byte(color.g) << 8) | ui_color_picker_byte(color.b)
}

// Hsv::of
pub fn ui_color_picker_hsv_of(render.color_t color):ui_color_picker_hsv_t {
    var r = color.r
    var g = color.g
    var b = color.b
    var max = r
    if g > max { max = g }
    if b > max { max = b }
    var min = r
    if g < min { min = g }
    if b < min { min = b }
    var delta = max - min
    var h = 0.0 as f32
    if delta <= 0.0 {
        h = 0.0
    } else if max == r {
        h = 60.0 * ui_color_picker_rem_euclid((g - b) / delta, 6.0)
    } else if max == g {
        h = 60.0 * ((b - r) / delta + 2.0)
    } else {
        h = 60.0 * ((r - g) / delta + 4.0)
    }
    var s = 0.0 as f32
    if max > 0.0 { s = delta / max }
    return ui_color_picker_hsv_t{key: ui_color_picker_key(color), h: h, s: s, v: max}
}

// Hsv::color
pub fn ui_color_picker_hsv_t.color(*self):render.color_t {
    return ui_color_picker_hsv(self.h, self.s, self.v)
}

fn ui_color_picker_hex_value(int c):int {
    if c >= 48 && c <= 57 { return c - 48 }
    if c >= 65 && c <= 70 { return c - 55 }
    if c >= 97 && c <= 102 { return c - 87 }
    return -1
}

// parse(): a hex code of three, six or eight digits, with or without its `#`.
pub fn ui_color_picker_parse(string text):ui_color_picker_parsed_t {
    var a = 0
    var b = text.len()
    for a < b && (text[a] == 32 || (text[a] >= 9 && text[a] <= 13)) {
        a += 1
    }
    for b > a && (text[b - 1] == 32 || (text[b - 1] >= 9 && text[b - 1] <= 13)) {
        b -= 1
    }
    for a < b && text[a] == 35 {
        a += 1
    }
    var n = b - a
    if n != 3 && n != 6 && n != 8 { return ui_color_picker_parsed_t{} }
    u32 value = 0
    var i = a
    for i < b {
        var d = ui_color_picker_hex_value(text[i] as int)
        if d < 0 { return ui_color_picker_parsed_t{} }
        value = (value << 4) | (d as u32)
        i += 1
    }
    var out = ui_color_picker_parsed_t{ok: true}
    if n == 3 {
        var rgb = (((value >> 8) & 15) * 17) << 16 | (((value >> 4) & 15) * 17) << 8 | (value & 15) * 17
        out.color = render.color_hex(rgb)
    } else if n == 6 {
        out.color = render.color_hex(value)
    } else {
        out.color = render.color_hex(value >> 8)
        out.has_opacity = true
        out.opacity = ((value & 255) as f32) / 255.0
    }
    return out
}

fn ui_color_picker_nibble(u32 v):u8 {
    var d = (v & 15) as int
    if d < 10 { return (48 + d) as u8 }
    return (55 + d) as u8
}

// Hex's Display, `#RRGGBB` and the opacity's `AA` when it has one: its bytes at `out`, and how many.
fn ui_color_picker_hex(render.color_t color, bool has_opacity, f32 opacity, ptr<u8> out):int {
    var rgb = ui_color_picker_key(color)
    var b = out as anyptr as int
    *(b as anyptr as ptr<u8>) = 35 as u8
    var i = 0
    for i < 6 {
        *((b + 1 + i) as anyptr as ptr<u8>) = ui_color_picker_nibble(rgb >> ((20 - 4 * i) as u32))
        i += 1
    }
    if !has_opacity { return 7 }
    var a = ui_color_picker_byte(opacity)
    *((b + 7) as anyptr as ptr<u8>) = ui_color_picker_nibble(a >> 4)
    *((b + 8) as anyptr as ptr<u8>) = ui_color_picker_nibble(a)
    return 9
}

fn ui_core_t.ui_color_picker_push_hex(*self, render.color_t color, bool has_opacity, f32 opacity):ui_core_range_t {
    var start = self.text_mark()
    [u8; 9] bytes = []
    var n = ui_color_picker_hex(color, has_opacity, opacity, &bytes[0])
    self.write_bytes(&bytes[0] as anyptr, n)
    return ui_core_range_t{start: start, end: self.text_mark()}
}

fn ui_color_picker_same(render.color_t a, render.color_t b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}

// ---------------------------------------------------------------------------
// Drawing
// ---------------------------------------------------------------------------

// Ui::canvas(w, h).paint, opened: its response and a painter; draw, then canvas_end.
fn ui_core_t.ui_color_picker_canvas_begin(*self, f32 w, f32 h):ui_color_picker_canvas_t {
    var id = self.next_id(UI_KIND_CANVAS)
    var resp = self.respond(id, false)
    var p = painter_t{ui: self, width: resp.last_rect.w, height: resp.last_rect.h, resp: resp, hasher: render.fx_hasher_new()}
    return ui_color_picker_canvas_t{p: p, start: self.draw_cmds.len() as u32, w: w, h: h}
}

// The rest of Canvas::paint: the drawing's node, after what was drawn. Returns its node.
fn ui_core_t.ui_color_picker_canvas_end(*self, ptr<ui_color_picker_canvas_t> c):u32 {
    var end = self.draw_cmds.len() as u32
    var hash = c.p.hasher.finish()
    var style = style_default().w_px(c.w).h_px(c.h)
    var content = ui_core_content_t{}
    content.kind = UI_CORE_CONTENT_DRAWING
    content.draw_sized = true
    content.draw_start = c.start
    content.draw_end = end
    content.draw_hash = hash
    content.draw_w = c.p.width
    content.draw_h = c.p.height
    var node = self.leaf_at(&style, 0.0, 0.0, &content)
    self.widget_add(c.p.resp.id, node)
    return node
}

// knob(): a white disc with a faint shadow, the color in its middle.
fn ui_color_picker_knob(ptr<painter_t> p, f32 x, f32 y, render.color_t color) {
    var k = UI_COLOR_PICKER_KNOB as f32
    var r = k + 1.0
    p.rounded(render.rect_new(x - r, y - r, 2.0 * r, 2.0 * r), r, render.color_hex(0x000000).alpha(0.18))
    p.rounded(render.rect_new(x - k, y - k, 2.0 * k, 2.0 * k), k, render.color_hex(0xffffff))
    r = k - 3.0
    p.rounded(render.rect_new(x - r, y - r, 2.0 * r, 2.0 * r), r, color.alpha(1.0))
}

// round_corners(): rounds a rectangle drawn in rows and columns by drawing `around` over its
// corners, in rows half a pixel tall.
fn ui_color_picker_round_corners(ptr<painter_t> p, render.rect_t rect, f32 radius, render.color_t around) {
    var step = 0.5 as f32
    var rows = libc.ceilf(radius / step) as int
    var row = 0
    for row < rows {
        var y = (row as f32) * step
        row += 1
        // How far in the arc is at the middle of this row.
        var up = radius - y - step / 2.0
        var inside = radius * radius - up * up
        if inside < 0.0 { inside = 0.0 }
        var cut = radius - libc.sqrtf(inside)
        if cut <= 0.0 { continue }
        var top = rect.y + y
        var bottom = rect.y + rect.h - y - step
        var right = rect.x + rect.w - cut
        p.rect(render.rect_new(rect.x, top, cut, step), around)
        p.rect(render.rect_new(right, top, cut, step), around)
        p.rect(render.rect_new(rect.x, bottom, cut, step), around)
        p.rect(render.rect_new(right, bottom, cut, step), around)
    }
}

// A strip of a gradient: `last` + 1 steps, the i-th rectangle w × h at (x + i·step_x,
// y + i·step_y), in from + delta · (i / last), as Color::mix makes it.
pub type ui_color_picker_strip_t = struct {
    f32 x
    f32 y
    f32 step_x
    f32 step_y
    f32 w
    f32 h
    f32 last
    render.color_t from
    render.color_t delta
}

// Painter::rect for each rectangle of a strip, straight into the drawing's commands: `cmds` are
// `count` zeroed commands, and `hash` the painter's hash, which is returned after them, each
// rectangle hashed as Painter::rect hashes it (its kind, its rect's bits, its color's bits).
asm ui_color_picker_strip_asm(anyptr cmds, i64 count, anyptr strip, u64 hash):u64 {
    u64 seed = 0x517cc1b727220a95
    f32 x0 = LD [strip + @offsetof(ui_color_picker_strip_t, x)]
    f32 y0 = LD [strip + @offsetof(ui_color_picker_strip_t, y)]
    f32 sx = LD [strip + @offsetof(ui_color_picker_strip_t, step_x)]
    f32 sy = LD [strip + @offsetof(ui_color_picker_strip_t, step_y)]
    f32 w = LD [strip + @offsetof(ui_color_picker_strip_t, w)]
    f32 h = LD [strip + @offsetof(ui_color_picker_strip_t, h)]
    f32 last = LD [strip + @offsetof(ui_color_picker_strip_t, last)]
    anyptr from = ADD strip, @offsetof(ui_color_picker_strip_t, from)
    anyptr delta = ADD strip, @offsetof(ui_color_picker_strip_t, delta)
    f32 fr = LD [from]
    f32 fg = LD [from + 4]
    f32 fb = LD [from + 8]
    f32 fa = LD [from + 12]
    f32 dr = LD [delta]
    f32 dg = LD [delta + 4]
    f32 db = LD [delta + 8]
    f32 da = LD [delta + 12]
    i64 kind = 1
    i64 i = 0
    anyptr out = cmds
    anyptr rect = ADD cmds, @offsetof(ui_draw_cmd_t, rect)
    anyptr color = ADD cmds, @offsetof(ui_draw_cmd_t, color)
next_rect:
    BGE i, count, done
    f32 fi = SITOF i
    f32 t = FDIV fi, last
    f32 x = FMUL fi, sx
    x = FADD x0, x
    f32 y = FMUL fi, sy
    y = FADD y0, y
    f32 r = FMUL dr, t
    r = FADD fr, r
    f32 g = FMUL dg, t
    g = FADD fg, g
    f32 b = FMUL db, t
    b = FADD fb, b
    f32 a = FMUL da, t
    a = FADD fa, a
    [out + @offsetof(ui_draw_cmd_t, kind)] = ST kind
    [rect] = ST x
    [rect + 4] = ST y
    [rect + 8] = ST w
    [rect + 12] = ST h
    [color] = ST r
    [color + 4] = ST g
    [color + 8] = ST b
    [color + 12] = ST a
    hash = render.ROTL64 hash, 5
    hash = XOR hash, 1
    hash = MUL hash, seed
    u32 bits = LD [rect]
    u64 word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [rect + 4]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [rect + 8]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [rect + 12]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [color]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [color + 4]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [color + 8]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    bits = LD [color + 12]
    word = UEXT bits
    hash = render.ROTL64 hash, 5
    hash = XOR hash, word
    hash = MUL hash, seed
    out = ADD out, @sizeof(ui_draw_cmd_t)
    rect = ADD rect, @sizeof(ui_draw_cmd_t)
    color = ADD color, @sizeof(ui_draw_cmd_t)
    i = ADD i, 1
    JMP next_rect
done:
    RET hash
}

// Draws `count` rectangles of `strip` as that many Painter::rect calls would.
pub fn ui_color_picker_paint_strip(ptr<painter_t> p, int count, ui_color_picker_strip_t strip):void {
    if count <= 0 { return }
    var ui = p.ui
    var start = ui.draw_cmds.len()
    var i = 0
    for i < count {
        frame_vec_append_zero(&ui.draw_cmds)
        i += 1
    }
    p.hasher.hash = ui_color_picker_strip_asm(&ui.draw_cmds[start] as anyptr, count as i64, &strip as anyptr, p.hasher.hash)
}

// The color of a bar `t` along it.
fn ui_color_picker_column(int kind, render.color_t solid, f32 t):render.color_t {
    if kind == UI_COLOR_PICKER_HUES { return ui_color_picker_hsv(t * 360.0, 1.0, 1.0) }
    return solid.alpha(t)
}

// ---------------------------------------------------------------------------
// The area and the bars: sliders moved by the pointer and the arrows
// ---------------------------------------------------------------------------

// Ui::nudged: where the arrow keys move a point of the area, or of a bar along x, a step of
// `steps` to the whole, ten with Shift. `moved` is false when they leave it where it was.
fn ui_core_t.ui_color_picker_nudged(*self, f32 at_x, f32 at_y, f32 steps, bool bar):(bool, f32, f32) {
    var step = (1.0 as f32) / steps
    if self.ctx.input.shift { step = (10.0 as f32) / steps }
    var x = at_x
    var y = at_y
    var keys = self.ctx.input.widget_keys()
    var i = 0
    for i < keys.len() {
        var key = keys[i]
        i += 1
        if key == KEY_LEFT {
            x -= step
        } else if key == KEY_RIGHT {
            x += step
        } else if key == KEY_DOWN && bar {
            x -= step
        } else if key == KEY_UP && bar {
            x += step
        } else if key == KEY_DOWN {
            y -= step
        } else if key == KEY_UP {
            y += step
        } else if key == KEY_HOME && bar {
            x = 0.0
        } else if key == KEY_END && bar {
            x = 1.0
        }
    }
    x = ui_color_picker_clamp01(x)
    y = ui_color_picker_clamp01(y)
    return (x != at_x || y != at_y, x, y)
}

// Ui::color_slider: describes the drawing just placed, `node`, as a slider named `label`.
fn ui_core_t.ui_color_picker_slider(*self, u64 id, u32 node, string label, f32 value, f32 max):ptr<access_t> {
    var disabled = self.disabled
    self.focus_order(id, node)
    var name = self.push_text(label)
    var access = self.describe(id, node, ACCESS_ROLE_SLIDER)
    access.label = name
    access.disabled = disabled
    access.set_numeric_step(value as f64, 0.0, max as f64, 1.0)
    return access
}

// Ui::color_bar: a bar of `kind` with its knob `at` along it, over a checkerboard when `checked`.
// Returns where the pointer or the keys moved it.
fn ui_core_t.ui_color_picker_bar(*self, f32 at_in, int kind, render.color_t solid, bool checked, string label, f32 max):(bool, f32) {
    var t = &self.theme
    var surface = t.surface
    var id = self.peek_id(UI_KIND_CANVAS)
    var before = self.respond(id, !self.disabled)
    var focus = self.take_focus(id, ui_color_picker_bar_keys())
    var moved = false
    var at = at_in
    if focus[0] {
        var nudged = self.ui_color_picker_nudged(at_in, 0.0, max, true)
        if nudged[0] {
            moved = true
            at = nudged[1]
        }
    }
    var rect = before.last_rect
    if before.pressed && rect.w > 0.0 && self.ctx.input.has_pointer {
        moved = true
        at = ui_color_picker_clamp01((self.ctx.input.pointer_x - rect.x) / rect.w)
    }
    var knob = UI_COLOR_PICKER_KNOB as f32
    // The ring goes around the whole bar, knob included, as a drawing cannot draw past its edges.
    var around = style_default().rounded(knob).focus_ring(*t, focus[1])
    self.open_box(&around, false)
    var canvas = self.ui_color_picker_canvas_begin(UI_COLOR_PICKER_AREA_W as f32, 2.0 * knob)
    var p = &canvas.p
    var w = p.width
    var full = p.height
    // The bar, in the middle of the knob's height.
    var h = UI_COLOR_PICKER_BAR as f32
    var top = (full - h) / 2.0
    if checked {
        // What shows through a translucent color.
        var light = render.color_hex(0xffffff)
        var dark = render.color_hex(0xd4d4d8)
        var cell = h / 2.0
        var x = 0.0 as f32
        var odd = false
        for x < w {
            var width = cell
            if w - x < width { width = w - x }
            var upper = light
            var lower = dark
            if odd {
                upper = dark
                lower = light
            }
            p.rect(render.rect_new(x, top, width, cell), upper)
            p.rect(render.rect_new(x, top + cell, width, cell), lower)
            x += cell
            odd = !odd
        }
    }
    var columns = libc.ceilf(w) as int
    if columns < 1 { columns = 1 }
    var last = columns - 1
    if last < 1 { last = 1 }
    if kind == UI_COLOR_PICKER_OPACITY {
        // solid.alpha(t): the color, its alpha t.
        var clear = solid.alpha(0.0)
        ui_color_picker_paint_strip(p, columns, ui_color_picker_strip_t{y: top, step_x: 1.0, w: 1.0, h: h, last: last as f32, from: clear, delta: render.color_t{a: 1.0}})
    } else {
        var i = 0
        for i < columns {
            var along = (i as f32) / (last as f32)
            p.rect(render.rect_new(i as f32, top, 1.0, h), ui_color_picker_column(kind, solid, along))
            i += 1
        }
    }
    ui_color_picker_round_corners(p, render.rect_new(0.0, top, w, h), h / 2.0, surface)
    var room = w - knob
    if room < knob { room = knob }
    var kx = at * w
    if kx < knob { kx = knob }
    if kx > room { kx = room }
    ui_color_picker_knob(p, kx, full / 2.0, ui_color_picker_column(kind, solid, at))
    var node = self.ui_color_picker_canvas_end(&canvas)
    self.tree.close()
    self.ui_color_picker_slider(id, node, label, at * max, max)
    return (moved, at)
}

// ---------------------------------------------------------------------------
// ColorPicker::show
// ---------------------------------------------------------------------------

// The panel: the area, the bars, the hex code and the presets. Returns whether the user chose a
// color, and which.
fn ui_core_t.ui_color_picker_panel(*self, ptr<ui_color_picker_t> c, u64 button, render.color_t color):(bool, render.color_t) {
    var t = &self.theme
    var locale = &self.locale
    var has_alpha = c.has_alpha
    var kept = self.local_mut_str('hsv', ui_color_picker_hsv_of(color))
    var state = *kept
    // Changed from outside: start again from the new color.
    if state.key != ui_color_picker_key(color) { state = ui_color_picker_hsv_of(color) }
    var opacity = color.a
    var touched = false

    // Saturation across, brightness down.
    var id = self.peek_id(UI_KIND_CANVAS)
    var area = self.respond(id, !self.disabled)
    var focus = self.take_focus(id, ui_color_picker_area_keys())
    if focus[0] {
        var nudged = self.ui_color_picker_nudged(state.s, state.v, 100.0, false)
        if nudged[0] {
            state.s = nudged[1]
            state.v = nudged[2]
            touched = true
        }
    }
    var rect = area.last_rect
    if area.pressed && rect.w > 0.0 && rect.h > 0.0 && self.ctx.input.has_pointer {
        state.s = ui_color_picker_clamp01((self.ctx.input.pointer_x - rect.x) / rect.w)
        state.v = 1.0 - ui_color_picker_clamp01((self.ctx.input.pointer_y - rect.y) / rect.h)
        touched = true
    }
    var pure = ui_color_picker_hsv(state.h, 1.0, 1.0)
    var hue = state.h
    var s = state.s
    var v = state.v
    var around = style_default().rounded(t.radius).focus_ring(*t, focus[1])
    self.open_box(&around, false)
    var canvas = self.ui_color_picker_canvas_begin(UI_COLOR_PICKER_AREA_W as f32, UI_COLOR_PICKER_AREA_H as f32)
    var p = &canvas.p
    var w = p.width
    var h = p.height
    var white = render.color_hex(0xffffff)
    var columns = libc.ceilf(w) as int
    if columns < 1 { columns = 1 }
    var last = columns - 1
    if last < 1 { last = 1 }
    var to = pure
    ui_color_picker_paint_strip(p, columns, ui_color_picker_strip_t{step_x: 1.0, w: 1.0, h: h, last: last as f32, from: white, delta: render.color_t{r: to.r - white.r, g: to.g - white.g, b: to.b - white.b, a: to.a - white.a}})
    var rows = libc.ceilf(h) as int
    if rows < 1 { rows = 1 }
    last = rows - 1
    if last < 1 { last = 1 }
    // Color::hex(0).alpha(t): black, its alpha t.
    ui_color_picker_paint_strip(p, rows, ui_color_picker_strip_t{step_y: 1.0, w: w, h: 1.0, last: last as f32, delta: render.color_t{a: 1.0}})
    ui_color_picker_round_corners(p, render.rect_new(0.0, 0.0, w, h), t.radius, t.surface)
    var knob = UI_COLOR_PICKER_KNOB as f32
    var right = w - knob
    if right < knob { right = knob }
    var bottom = h - knob
    if bottom < knob { bottom = knob }
    var kx = s * w
    if kx < knob { kx = knob }
    if kx > right { kx = right }
    var ky = ((1.0 as f32) - v) * h
    if ky < knob { ky = knob }
    if ky > bottom { ky = bottom }
    ui_color_picker_knob(p, kx, ky, ui_color_picker_hsv(hue, s, v))
    var area_node = self.ui_color_picker_canvas_end(&canvas)
    self.tree.close()
    // Increment and Decrement press Up and Down, so the number is the brightness; the text gives
    // both, in the order of the name.
    var both_start = self.text_mark()
    self.write_int(libc.rintf(s * 100.0) as int)
    self.write_str('%, ')
    self.write_int(libc.rintf(v * 100.0) as int)
    self.write_str('%')
    var both = ui_core_range_t{start: both_start, end: self.text_mark()}
    var access = self.ui_color_picker_slider(id, area_node, locale.saturation_brightness, v * 100.0, 100.0)
    access.value = both

    var hues = self.ui_color_picker_bar(state.h / 360.0, UI_COLOR_PICKER_HUES, render.color_t{}, false, locale.hue, 360.0)
    if hues[0] {
        state.h = hues[1] * 360.0
        touched = true
    }
    if has_alpha {
        var solid = state.color()
        var opaque = self.ui_color_picker_bar(opacity, UI_COLOR_PICKER_OPACITY, solid, true, locale.opacity, 100.0)
        if opaque[0] {
            opacity = opaque[1]
            touched = true
        }
    }

    // The color chosen, beside its hex code. Half-typed text is kept, as it may not be a color yet.
    var edit = ui_core_with_str(button, 'hex')
    var text = ''
    if !self.edit_take(edit, &text) { text = text_edit_clone('') }
    var shown = state.color()
    var row = style_row().w_px(UI_COLOR_PICKER_AREA_W as f32).with_gap(8.0)
    self.open_box(&row, false)
    var preview = style_default().w_px(t.control_height_sm).h_px(t.control_height_sm).rounded(t.radius).bg(shown.alpha(opacity)).border(1.0, t.border)
    self.leaf_plain(preview)
    var field = self.peek_id(UI_KIND_INPUT)
    var on_field = self.ctx.focus.focus_set && self.ctx.focus.focus == field
    if !on_field || touched {
        [u8; 9] code = []
        var n = ui_color_picker_hex(shown, has_alpha, opacity, &code[0])
        var same = text.len() == n
        var k = 0
        for same && k < n {
            if text[k] != code[k] { same = false }
            k += 1
        }
        if !same {
            text.deinit()
            text = string.alloc(&ac.heap, &code[0] as anyptr, n)
        }
    }
    var typed = ui_color_picker_parsed_t{}
    if self.text_input(&text).w_fill().small().changed() { typed = ui_color_picker_parse(text) }
    self.tree.close()
    if typed.ok {
        state = ui_color_picker_hsv_of(typed.color)
        if typed.has_opacity && has_alpha { opacity = typed.opacity }
        touched = true
    }
    self.edit_put(edit, text)

    if c.has_presets && c.preset_colors.len() > 0 {
        var flow = style_row().flex_wrap().w_px(UI_COLOR_PICKER_AREA_W as f32).with_gap(6.0)
        self.open_box(&flow, false)
        var side = UI_COLOR_PICKER_SWATCH as f32
        var whole = render.rect_new(0.0, 0.0, side, side)
        var n = 0
        for n < c.preset_colors.len() {
            var preset = c.preset_colors[n]
            n += 1
            var current = ui_color_picker_key(preset) == state.key
            var sid = self.peek_id(UI_KIND_CANVAS)
            var sfocus = self.take_focus(sid, keyset_activate())
            var chosen = self.activated(sfocus[0])
            var ring = style_default().rounded(t.radius_sm).focus_ring(*t, sfocus[1])
            self.open_box(&ring, false)
            var swatch = self.ui_color_picker_canvas_begin(side, side)
            var sp = &swatch.p
            if current {
                // A ring around it, a gap apart.
                sp.rounded(whole, t.radius_sm + 1.0, t.foreground)
                sp.rounded(whole.inset(1.5, 1.5), t.radius_sm, t.surface)
                sp.rounded(whole.inset(3.0, 3.0), t.radius_sm - 1.0, preset)
            } else {
                sp.rounded(whole, t.radius_sm, t.border)
                sp.rounded(whole.inset(1.0, 1.0), t.radius_sm - 1.0, preset)
            }
            var clicked = swatch.p.resp.clicked
            var node = self.ui_color_picker_canvas_end(&swatch)
            self.tree.close()
            self.focus_order(sid, node)
            var name = self.ui_color_picker_push_hex(preset, has_alpha, preset.a)
            var button_access = self.describe(sid, node, ACCESS_ROLE_BUTTON)
            button_access.label = name
            if clicked || chosen {
                state = ui_color_picker_hsv_of(preset)
                if has_alpha { opacity = preset.a }
                touched = true
            }
        }
        self.tree.close()
    }

    var picked = render.color_t{}
    if touched {
        picked = state.color().alpha(opacity)
        state.key = ui_color_picker_key(picked)
    }
    *kept = state
    return (touched, picked)
}

// ColorPicker::show, inside Element::place.
fn ui_core_t.color_picker_show(*self, ptr<ui_color_picker_t> c):ui_core_response_t {
    self.ctx.composite = true
    var t = &self.theme
    var before = *c.value
    var color = before
    // What the user did this frame, if anything.
    var chosen = false
    var picked = render.color_t{}
    var button = self.popup_button(keyset_activate(), false)
    var code = self.ui_color_picker_push_hex(color, c.has_alpha, color.a)
    var node = self.popup_button_box_begin(&button, popup_button_box_t{width: sizing_fit(), height: t.control_height, px: 8.0, gap: 8.0})
    var swatch = style_default().w_px(16.0).h_px(16.0).rounded(t.radius_sm).bg(color).border(1.0, t.border)
    self.leaf_plain(swatch)
    self.text_from(code).mono().text_sm().show()
    self.popup_button_box_end()
    self.popup_dismiss(&button, true)
    var open = button.open
    var shown = self.float_shown(button.id, open)
    if shown > 0.0 {
        var anchor = button.response.last_rect
        var style = self.panel_style(t.spacing * 1.5).with_gap(t.spacing * 1.5).with_opacity(shown)
        var inert = self.inert_begin(open)
        var place = place_below(anchor).following(button.response.id)
        self.panel_layer_begin(place, style, layout_float_gap())
        var result = self.ui_color_picker_panel(c, button.id, color)
        chosen = result[0]
        picked = result[1]
        self.panel_layer_end()
        self.inert_end(&inert)
    }
    if chosen && open { color = picked }
    self.popup_describe(&button, node, code, false, ui_core_range_t{})
    // Written only when chosen, so a color the picker cannot show exactly stays as it is.
    button.response.changed = chosen && !ui_color_picker_same(color, before)
    if button.response.changed { *c.value = color }
    var response = button.response
    return response
}
