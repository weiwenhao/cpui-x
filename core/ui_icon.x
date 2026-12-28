mod core

import allocator as ac
import cpui.render as render
import cpui.icons as icons

// Port of crates/cpui/src/ui/icon.rs: icons from the cpui-icons set (the `icons` module), drawn as
// strokes.
//
//   ui.icon(icons.ICON_FOLDER).show()
//   ui.icon(icons.ICON_WARNING).size(20.0).text_color(danger).show()
//
// IconName is an icons.ICON_* id and IconCategory an icons.CATEGORY_* id. An icon is a
// Content::Drawing of one Cmd::Icon (UI_DRAW_ICON in ui.draw_cmds, its name in `text.start`), which
// the painter replays through ui_icon_paint as paint.rs replays Cmd::Icon: snapped to physical
// pixels, its strokes placed by Shapes::of.

// Cmd::Icon among the drawing commands of core/ui_painter.x.
pub const UI_DRAW_ICON = 8

pub const ICON_SOURCE_NAMED = 0
pub const ICON_SOURCE_BITMAP = 1

// IconSource: what the icon of a button, menu item, input or other widget shows: one of the
// built-in icons (Named), drawn in the widget's text color, or a bitmap (Bitmap), as an icon loaded
// while the app runs, drawn as it is. Setters take one from icon_named (From<IconName>) or
// icon_bitmap (From<&Bitmap>).
//
// A bitmap keeps its aspect ratio within the icon's square, and dims with a disabled widget; give it
// at least as many pixels as the square has physical pixels, so that it stays sharp.
pub type icon_source_t = struct {
    int kind
    // IconSource::Named: an icons.ICON_* id.
    int name
    // IconSource::Bitmap: the bitmap, its pixels shared as Bitmap's clone shares them.
    bitmap_t bitmap
}

// From<IconName> for IconSource.
pub fn icon_named(int name):icon_source_t {
    return icon_source_t{kind: ICON_SOURCE_NAMED, name: name}
}

// From<&Bitmap> for IconSource.
pub fn icon_bitmap(bitmap_t bitmap):icon_source_t {
    return icon_source_t{kind: ICON_SOURCE_BITMAP, bitmap: bitmap}
}

// PartialEq for IconSource.
pub fn icon_source_t.eq(*self, icon_source_t other):bool {
    if self.kind != other.kind { return false }
    if self.kind == ICON_SOURCE_NAMED { return self.name == other.name }
    return self.bitmap.equals(other.bitmap)
}

// Icon: an icon declared with Ui::icon and set up through Element (size, text_color); `show` or
// `response` places it (Widget::show).
pub type ui_core_icon_t = struct {
    ptr<ui_core_t> ui
    int name
    f32 side
    render.color_t color_value
    ui_element_t el
}

// Ui::icon: an icon in the text color, 2 logical pixels larger than the font size. Color and size
// follow the settings of its containers.
//
// For its straight lines to be sharp, it may be drawn up to half a physical pixel off its place and
// up to 2% larger or smaller, a pixel at most, its shape unchanged.
pub fn ui_core_t.icon(*self, int name):ui_core_icon_t {
    var size = self.theme.font_size
    if self.has_text_size { size = self.text_size }
    var color = self.theme.foreground
    if self.has_text_color { color = self.text_color }
    return ui_core_icon_t{ui: self, name: name, side: size + 2.0, color_value: color}
}

// Element<Icon>::size: the side length in logical pixels.
pub fn ui_core_icon_t.size(self, f32 size):ui_core_icon_t {
    var i = self
    i.side = size
    return i
}

// Element<Icon>::text_color: the color.
pub fn ui_core_icon_t.text_color(self, render.color_t color):ui_core_icon_t {
    var i = self
    i.color_value = color
    return i
}

// Widget::show for Icon: an Icon-kind id, the icon node, registered as a decoration: it reports the
// pointer, for tooltips, and its presses go to the widget around it.
fn ui_core_icon_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_ICON)
    var response = ui.respond(id, !ui.disabled)
    var node = ui.icon_leaf(self.name, self.side, self.color_value)
    // Ui::decoration
    ui.widget_add(id, node)
    ui.ctx.register_decoration(id, node)
    return response
}

@ui_element_own(ui_core_icon_t, self)

// Ui::icon_slot: the node of an icon slot, `size` square, which ignores the pointer: a built-in
// icon in `color`, or a bitmap fitted inside.
pub fn ui_core_t.icon_slot(*self, ptr<icon_source_t> icon, f32 size, render.color_t color):u32 {
    if icon.kind == ICON_SOURCE_NAMED {
        return self.icon_leaf(icon.name, size, color)
    }
    var bw = icon.bitmap.width
    var bh = icon.bitmap.height
    var most = bw
    if bh > most { most = bh }
    if most < 1 as u32 { most = 1 as u32 }
    var fit = size / (most as f32)
    var w = (bw as f32) * fit
    var h = (bh as f32) * fit
    var style = style_default().w_px(w).h_px(h).mx((size - w) / 2.0).my((size - h) / 2.0)
    return self.image_leaf(&style, 0.0, 0.0, &icon.bitmap, '')
}

// Ui::icon_leaf: an icon node that ignores the pointer: a drawing of one Cmd::Icon filling it.
pub fn ui_core_t.icon_leaf(*self, int name, f32 size, render.color_t color):u32 {
    var start = self.draw_cmds.len() as u32
    var rect = render.rect_new(0.0, 0.0, size, size)
    self.draw_cmds.push(ui_draw_cmd_t{kind: UI_DRAW_ICON, rect: rect, color: color, text: ui_core_range_t{start: name as u32}})
    var end = self.draw_cmds.len() as u32
    // context/damage.rs hash_cmd of Cmd::Icon: its tag, name, rect and color.
    var h = render.fx_hasher_new()
    h.write_u8(UI_DRAW_ICON as u8)
    h.write_u64(name as u64)
    h.write_u32(context_damage_f32_bits(rect.x))
    h.write_u32(context_damage_f32_bits(rect.y))
    h.write_u32(context_damage_f32_bits(rect.w))
    h.write_u32(context_damage_f32_bits(rect.h))
    context_damage_hash_color(&h, color)
    var content = ui_core_content_t{}
    content.kind = UI_CORE_CONTENT_DRAWING
    content.draw_start = start
    content.draw_end = end
    content.draw_hash = h.finish()
    content.draw_w = size
    content.draw_h = size
    return self.leaf(style_default().w_px(size).h_px(size), 0.0, 0.0, content)
}

// ---------------------------------------------------------------------------
// Painting: Shapes and the placement cache
// ---------------------------------------------------------------------------

// The most shapes an icon is made of.
pub const UI_ICON_MOST = 40
// How many placements are kept before all are forgotten.
const UI_ICON_REMEMBERED = 512
// How many painted icons are kept before all are forgotten.
const UI_ICON_SPOTS = 1024

// Shapes: an icon's strokes in logical pixels, for the painter.
pub type ui_icon_shapes_t = struct {
    [render.stroke_t; 40] items
    int len
    // The stroke width in logical pixels.
    f32 width
}

type ui_icon_known_t = struct {
    u64 key
    icons.icon_placement_t place
}

// An icon painted before: its strokes are the same with these, wherever else it was.
type ui_icon_spot_t = struct {
    u64 key
    f32 x
    f32 y
    f32 w
    f32 scale
    render.stroke_placed_t placed
}

// The thread_local KNOWN placements of `placement`, and the shapes Shapes::of reads `name.shapes()`
// into, kept so that painting an icon allocates nothing once warm. Painting runs on one thread.
type ui_icon_cache_t = struct {
    bool ready
    vec<icons.icon_shape_t> source
    vec<ui_icon_known_t> known
    id_index_t index
    vec<ui_icon_spot_t> spots
    id_index_t spot_index
}

ui_icon_cache_t g_ui_icon_cache = ui_icon_cache_t{}

fn ui_icon_cache():ptr<ui_icon_cache_t> {
    var c = &g_ui_icon_cache
    if !c.ready {
        c.source = vec<icons.icon_shape_t>.alloc(&ac.heap, icons.icon_shape_t{}, 0)
        c.known = vec<ui_icon_known_t>.alloc(&ac.heap, ui_icon_known_t{}, 0)
        c.index = id_index_new()
        c.spots = vec<ui_icon_spot_t>.alloc(&ac.heap, ui_icon_spot_t{}, 0)
        c.spot_index = id_index_new()
        c.ready = true
    }
    return c
}

// IconName::placement of `name` at `side` physical pixels, kept from the frame before: it is the
// same in every frame, and takes several times as long to find as the strokes take to place.
pub fn ui_icon_placement(int name, f32 side):icons.icon_placement_t {
    var cache = ui_icon_cache()
    var key = ((name as u64) << 32) | (context_damage_f32_bits(side) as u64)
    var at = cache.index.find(key)
    if at >= 0 { return cache.known[at].place }
    var place = icons.icon_placement_t{}
    icons.icon_placement(name, side, icons.ICON_STROKE_WIDTH * side / icons.ICON_GRID, &place)
    if cache.known.len() >= UI_ICON_REMEMBERED {
        frame_vec_clear(&cache.known)
        cache.index.clear()
    }
    cache.index.insert(key, cache.known.len())
    cache.known.push(ui_icon_known_t{key: key, place: place})
    return place
}

// Shapes::of: the strokes of `name` in `rect`, whose corner is on a physical pixel at `scale`,
// placed as IconName::placement says.
pub fn ui_icon_shapes_of(int name, render.rect_t rect, f32 scale, ptr<ui_icon_shapes_t> out):void {
    var cache = ui_icon_cache()
    frame_vec_clear(&cache.source)
    icons.icon_shapes_into(name, &cache.source)
    var place = ui_icon_placement(name, rect.w * scale)
    var unit = place.side / scale / icons.ICON_GRID
    var ox = rect.x + place.offset_x / scale
    var oy = rect.y + place.offset_y / scale
    out.len = 0
    // Every icon of a size is drawn with strokes of one width.
    out.width = icons.ICON_STROKE_WIDTH * rect.w / icons.ICON_GRID
    var n = cache.source.len()
    if n > UI_ICON_MOST { n = UI_ICON_MOST }
    f32 degree = 0.017453292519943295
    var i = 0
    for i < n {
        var s = cache.source[i]
        if s.kind == icons.ICON_SHAPE_LINE {
            out.items[i] = render.stroke_line(ox + s.ax * unit, oy + s.ay * unit, ox + s.bx * unit, oy + s.by * unit)
        } else if s.kind == icons.ICON_SHAPE_CIRCLE {
            out.items[i] = render.stroke_circle(ox + s.ax * unit, oy + s.ay * unit, s.radius * unit)
        } else {
            out.items[i] = render.stroke_arc(ox + s.ax * unit, oy + s.ay * unit, s.radius * unit, s.start * degree, s.end * degree)
        }
        out.len += 1
        i += 1
    }
}

// paint.rs replay of Cmd::Icon, offset by the drawing's origin (ox, oy).
pub fn ui_icon_paint(ptr<render.frame_t> f, ptr<ui_draw_cmd_t> cmd, f32 ox, f32 oy, render.rect_t clip):void {
    // Snap to physical pixels: sharper lines and one shared mask per icon.
    var scale = f.scale
    var name = cmd.text.start as int
    var spot = ui_icon_spot_t{
        x: paint_round_half_up((cmd.rect.x + ox) * scale) / scale,
        y: paint_round_half_up((cmd.rect.y + oy) * scale) / scale,
        w: cmd.rect.w,
        scale: scale,
    }
    // Painted there before, it is drawn from its mask without its shapes.
    var h = render.fx_hasher_new()
    h.write_u64(name as u64)
    h.write_u32(context_damage_f32_bits(spot.x))
    h.write_u32(context_damage_f32_bits(spot.y))
    h.write_u32(context_damage_f32_bits(spot.w))
    h.write_u32(context_damage_f32_bits(scale))
    spot.key = h.finish()
    var cache = ui_icon_cache()
    var at = cache.spot_index.find(spot.key)
    if at >= 0 {
        var kept = &cache.spots[at]
        var same = kept.x == spot.x && kept.y == spot.y && kept.w == spot.w && kept.scale == scale
        if same && f.stroke_placed(&kept.placed, cmd.color, clip) { return }
    }
    var shapes = ui_icon_shapes_t{}
    ui_icon_shapes_of(name, render.rect_new(spot.x, spot.y, cmd.rect.w, cmd.rect.h), scale, &shapes)
    if shapes.len == 0 { return }
    f.stroke_place(&shapes.items[0], shapes.len, shapes.width, cmd.color, clip, &spot.placed)
    if at >= 0 {
        cache.spots[at] = spot
        return
    }
    if cache.spots.len() >= UI_ICON_SPOTS {
        frame_vec_clear(&cache.spots)
        cache.spot_index.clear()
    }
    cache.spot_index.insert(spot.key, cache.spots.len())
    cache.spots.push(spot)
}
