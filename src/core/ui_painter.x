mod core

import cpui.src.font.{font_t}
import cpui.src.render

// Port of crates/cpui/src/ui/painter.rs: the painter of ui.canvas(w, h).paint(fn(ptr<painter_t> p) {..}).
//
// Commands are drawn after layout, in logical pixels from the canvas's top left. They are recorded
// in ui.draw_cmds (Context::cmds), their text in ui.strings and their paths in ui.draw_paths
// (Context::paths), all cleared each build; core/paint_software.x replays them as paint.rs replay
// does. Each command is hashed as it is recorded, as context/damage.rs hash_cmd hashes it, into the
// canvas's draw_hash, so a canvas whose commands match the previous frame's is not redrawn.
//
//   ui.canvas(sizing_fixed(160.0), sizing_fixed(80.0)).paint(fn(ptr<painter_t> p) {
//       var (w, h) = p.size()
//       p.rounded(render.rect_new(0.0, 0.0, w, h), 6.0, p.theme().accent.alpha(0.15))
//       p.line(8.0, h - 8.0, w - 8.0, 8.0, 2.0, p.theme().accent)
//   })

// element.rs Cmd: Rect (radius 0, or one radius: UI_DRAW_ROUNDED), Line, Circle, Text, Icon
// (UI_DRAW_ICON, core/ui_icon.x) and Path.
pub const UI_DRAW_RECT = 1
pub const UI_DRAW_ROUNDED = 2
pub const UI_DRAW_LINE = 3
pub const UI_DRAW_CIRCLE = 4
pub const UI_DRAW_TEXT = 7
// Cmd::Path: path `path` of ui.draw_paths.
pub const UI_DRAW_PATH = 9
// painter_t.dissolve; not in cpui.
pub const UI_DRAW_DISSOLVE = 10

pub type ui_draw_cmd_t = struct {
    int kind
    render.rect_t rect
    render.corners_t radius
    render.color_t color
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    f32 stroke_width
    font_t font
    ui_core_range_t text
    u32 path
}

pub type painter_t = struct {
    ptr<ui_core_t> ui
    // The first of the canvas's commands in Ui::draw_cmds.
    u32 start
    // The canvas size from last frame's layout.
    f32 width
    f32 height
    ui_core_response_t resp
    // The canvas's draw_hash, as its commands are recorded.
    render.fx_hasher_t hasher
    // Painter::opaque: the canvas fills itself opaquely.
    bool is_opaque
    // Painter::ime: the canvas takes text and has focus.
    bool takes_text
    // Painter::caret, set by ime_caret.
    bool has_caret
    render.rect_t caret
}

fn painter_hash_f32(ptr<render.fx_hasher_t> h, f32 v):void {
    h.write_u32(render.f32_bits(v))
}

fn painter_hash_rect(ptr<render.fx_hasher_t> h, render.rect_t r):void {
    painter_hash_f32(h, r.x)
    painter_hash_f32(h, r.y)
    painter_hash_f32(h, r.w)
    painter_hash_f32(h, r.h)
}

fn painter_hash_corners(ptr<render.fx_hasher_t> h, render.corners_t c):void {
    painter_hash_f32(h, c.top_left)
    painter_hash_f32(h, c.top_right)
    painter_hash_f32(h, c.bottom_right)
    painter_hash_f32(h, c.bottom_left)
}

// Returns the canvas size from last frame's layout, zero in the first frame. The canvas is redrawn
// when the size changes.
pub fn painter_t.size(*self):(f32, f32) {
    return (self.width, self.height)
}

// Returns the canvas's response this frame.
pub fn painter_t.response(*self):ui_core_response_t {
    return self.resp
}

// Returns the current theme.
pub fn painter_t.theme(*self):ptr<theme_t> {
    return &self.ui.theme
}

// Fills a rectangle.
pub fn painter_t.rect(*self, render.rect_t rect, render.color_t color):void {
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_RECT, rect: rect, color: color}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_RECT as u8)
    painter_hash_rect(&self.hasher, rect)
    context_damage_hash_color(&self.hasher, color)
}

// Not in cpui: what is drawn so far in `rect`, under the canvas too, turns into `into`, with `from` of itself left at the top of
// `rect` and `to` at its bottom. A list that scrolls under a bar dissolves at its edge this way, in a window with a clear
// background or with one that is clear in part.
pub fn painter_t.dissolve(*self, render.rect_t rect, f32 from, f32 to, render.color_t into):void {
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_DISSOLVE, rect: rect, x0: from, x1: to, color: into}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_DISSOLVE as u8)
    painter_hash_rect(&self.hasher, rect)
    painter_hash_f32(&self.hasher, from)
    painter_hash_f32(&self.hasher, to)
    context_damage_hash_color(&self.hasher, into)
}

// Fills a rectangle rounded by `radius`.
pub fn painter_t.rounded(*self, render.rect_t rect, f32 radius, render.color_t color):void {
    var corners = render.corners_all(radius)
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_ROUNDED, rect: rect, radius: corners, color: color}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_ROUNDED as u8)
    painter_hash_rect(&self.hasher, rect)
    painter_hash_corners(&self.hasher, corners)
    context_damage_hash_color(&self.hasher, color)
}

// Painter::rounded with Corners: one radius per corner. Corners all alike draw as one radius;
// otherwise the outline is a path.
pub fn painter_t.rounded_corners(*self, render.rect_t rect, render.corners_t radius, render.color_t color):void {
    var first = radius.top_left
    if radius.top_right == first && radius.bottom_right == first && radius.bottom_left == first {
        self.rounded(rect, first, color)
        return
    }
    var drawn = self.ui.draw_paths.fill_rounded(rect, radius, color)
    self.push_path(drawn[0], drawn[1])
}

// Fills a rectangle rounded by `radius` with a gradient of `stops` laid out over it as `shape`.
pub fn painter_t.fill_gradient(*self, render.rect_t rect, f32 radius, render.gradient_shape_t shape, ptr<render.color_stop_t> stops, int stop_count):void {
    self.fill_gradient_corners(rect, render.corners_all(radius), shape, stops, stop_count)
}

// Painter::fill_gradient with Corners: one radius per corner.
pub fn painter_t.fill_gradient_corners(*self, render.rect_t rect, render.corners_t radius, render.gradient_shape_t shape, ptr<render.color_stop_t> stops, int stop_count):void {
    var drawn = self.ui.draw_paths.fill_rounded_gradient(rect, radius, shape, stops, stop_count)
    self.push_path(drawn[0], drawn[1])
}

// Draws a line `width` wide with round ends.
pub fn painter_t.line(*self, f32 x0, f32 y0, f32 x1, f32 y1, f32 width, render.color_t color):void {
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_LINE, x0: x0, y0: y0, x1: x1, y1: y1, stroke_width: width, color: color}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_LINE as u8)
    painter_hash_f32(&self.hasher, x0)
    painter_hash_f32(&self.hasher, y0)
    painter_hash_f32(&self.hasher, x1)
    painter_hash_f32(&self.hasher, y1)
    painter_hash_f32(&self.hasher, width)
    context_damage_hash_color(&self.hasher, color)
}

// Draws a circle outline `width` wide.
pub fn painter_t.circle(*self, f32 cx, f32 cy, f32 radius, f32 width, render.color_t color):void {
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_CIRCLE, x0: cx, y0: cy, x1: radius, stroke_width: width, color: color}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_CIRCLE as u8)
    painter_hash_f32(&self.hasher, cx)
    painter_hash_f32(&self.hasher, cy)
    painter_hash_f32(&self.hasher, radius)
    painter_hash_f32(&self.hasher, width)
    context_damage_hash_color(&self.hasher, color)
}

// Fills `path` with `color`, inside by `rule` (render.FILL_RULE_*). Its coordinates are from the
// canvas's top left.
pub fn painter_t.fill_path(*self, render.path_t path, int rule, render.color_t color):void {
    var drawn = self.ui.draw_paths.fill(path, rule, color)
    self.push_path(drawn[0], drawn[1])
}

// Fills `path` using `rule` with a gradient of `stops` laid out over `area` as `shape`.
// Coordinates are from the canvas's top left.
pub fn painter_t.fill_path_gradient(*self, render.path_t path, int rule, render.gradient_shape_t shape, ptr<render.color_stop_t> stops, int stop_count, render.rect_t area):void {
    var drawn = self.ui.draw_paths.fill_gradient(path, rule, shape, stops, stop_count, area)
    self.push_path(drawn[0], drawn[1])
}

// Strokes `path` with `style` and `color`. Its coordinates are from the canvas's top left.
pub fn painter_t.stroke_path(*self, render.path_t path, render.stroke_style_t style, render.color_t color):void {
    var drawn = self.ui.draw_paths.stroke(path, style, color)
    self.push_path(drawn[0], drawn[1])
}

// Cmd::Path of path `index` of ui.draw_paths, hashed by what it draws.
fn painter_t.push_path(*self, u32 index, u64 hash):void {
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_PATH, path: index}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_PATH as u8)
    self.hasher.write_u32(hash as u32)
    self.hasher.write_u32((hash >> 32) as u32)
}

// Draws the icon `name` (an icons.ICON_* id) in a square at `rect` with the side `rect.w`.
pub fn painter_t.icon(*self, int name, render.rect_t rect_in, render.color_t color):void {
    var rect = render.rect_new(rect_in.x, rect_in.y, rect_in.w, rect_in.w)
    self.ui.draw_cmds.push(ui_draw_cmd_t{kind: UI_DRAW_ICON, rect: rect, color: color, text: ui_core_range_t{start: name as u32}})
    // context/damage.rs hash_cmd of Cmd::Icon: its tag, name, rect and color.
    self.hasher.write_u8(UI_DRAW_ICON as u8)
    self.hasher.write_u64(name as u64)
    painter_hash_rect(&self.hasher, rect)
    context_damage_hash_color(&self.hasher, color)
}

// Draws one line of text in `font`, with its top left at (x, y).
pub fn painter_t.text(*self, font_t font, f32 x, f32 y, string text, render.color_t color):void {
    var range = (*self.ui).push_text(text)
    var cmd = ui_draw_cmd_t{kind: UI_DRAW_TEXT, x0: x, y0: y, font: font, text: range, color: color}
    self.ui.draw_cmds.push(cmd)
    self.hasher.write_u8(UI_DRAW_TEXT as u8)
    painter_hash_f32(&self.hasher, x)
    painter_hash_f32(&self.hasher, y)
    // damage.rs hash_font: kind (a custom font with its index), size, weight, italic, tabular figures, and letter
    // spacing when not zero
    painter_hash_f32(&self.hasher, font.size)
    self.hasher.write_u64(font.kind as u64)
    self.hasher.write_u64(font.custom_index as u64)
    self.hasher.write_u64(font.weight as u64)
    self.hasher.write_u64(context_damage_bool_word(font.italic) | (context_damage_bool_word(font.tabular_nums) << 1))
    if font.letter_spacing != 0.0 as f32 { painter_hash_f32(&self.hasher, font.letter_spacing) }
    context_damage_hash_color(&self.hasher, color)
    if text.len() > 0 { self.hasher.hash = render.fx_hash_bytes(self.hasher.hash, text.ref(), text.len()) }
}

// Returns the width of `text` in `font`, in logical pixels.
pub fn painter_t.measure(*self, font_t font, string text):f32 {
    var measured = (*self.ui).measure_text(font, text)
    if measured.status != 1 { return 0.0 }
    return measured.width
}

// The text the canvas receives, while it takes text (Canvas::ime) and has focus; `false` otherwise.
// Use it to draw the input method's composition.
pub fn painter_t.ime(*self):(bool, ui_ime_t) {
    if !self.takes_text { return (false, ui_ime_t{}) }
    return (true, ui_ime_t{input: &self.ui.ctx.input})
}

// Tells the input method where the caret is, in canvas coordinates, for a canvas that takes text:
// its candidate window opens next to `rect` without covering it. It draws nothing. Without it,
// candidates open at the canvas.
pub fn painter_t.ime_caret(*self, render.rect_t rect):void {
    self.has_caret = true
    self.caret = rect
}

// Declares that the canvas is filled opaquely, so the background fill is skipped.
pub fn painter_t.opaque(*self):void {
    self.is_opaque = true
}

// The buffers of ui.draw_paths, freed with the Ui.
fn ui_painter_free_paths(ptr<render.path_list_t> paths):void {
    paths.verbs.deinit()
    paths.points.deinit()
    paths.dashes.deinit()
    paths.stops.deinit()
    paths.ops.deinit()
}
