mod render

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{
    OUTLINE_CMD_CLOSE, OUTLINE_CMD_CUBIC, OUTLINE_CMD_LINE, OUTLINE_CMD_MOVE, OUTLINE_CMD_QUAD,
    font_sfnt_glyph_commands, font_sfnt_t, font_sfnt_table_bounds,
}

// Port of read-fonts 0.47.0 model/glyph/color (color.rs ColorGlyph::paint, traversal.rs,
// instance.rs, decycler.rs: a COLR glyph's layers or paint graph as PaintSink calls, with what
// they read of the COLR and CPAL tables) and of cpui-render text/color.rs layered() and
// color/paint.rs (Painter: the sink that paints them into an image).
//
// Variation deltas are zero: cpui paints color glyphs at the font's default instance, where
// read-fonts' ColrInstance::var_deltas are zero.

const CP_MAX_DEPTH = 64
const CP_MAX_NODES = 16384
// paint.rs LAYERS: most layers open at once.
const CP_LAYERS = 8

// ResolvedPaint kinds.
const CPK_LAYERS = 1
const CPK_SOLID = 2
const CPK_LINEAR = 3
const CPK_RADIAL = 4
const CPK_SWEEP = 5
const CPK_GLYPH = 6
const CPK_COLR_GLYPH = 7
const CPK_TRANSFORM = 8
const CPK_TRANSLATE = 9
const CPK_SCALE = 10
const CPK_ROTATE = 11
const CPK_SKEW = 12
const CPK_COMPOSITE = 13

// MaybeBrush.
const CP_BRUSH_NONE = 0
const CP_BRUSH_SOME = 1
const CP_BRUSH_NON_RENDERING = 2

// Brush kinds.
const CPB_SOLID = 0
const CPB_LINEAR = 1
const CPB_RADIAL = 2
const CPB_SWEEP = 3

// f32::to_radians: times PI / 180 as an f32.
const CP_RADS_PER_DEG = 0.017453292519943295

// The COLR table of a font: where its parts are, -1 for those it lacks.
type cp_colr_t = struct {
    anyptr data
    int end
    // Version 0: base glyph and layer records.
    int base_glyphs
    int num_base_glyphs
    int layers
    int num_layers
    // Version 1: BaseGlyphList, LayerList and ClipList.
    int base_glyph_list
    int layer_list
    int clip_list
}

fn cp_colr_t.rd8(*self, int at):int {
    if at < 0 || at + 1 > self.end { return -1 }
    return *((self.data as int + at) as anyptr as ptr<u8>) as int
}

fn cp_colr_t.rd16(*self, int at):int {
    if at < 0 || at + 2 > self.end { return -1 }
    return (self.rd8(at) << 8) | self.rd8(at + 1)
}

fn cp_colr_t.rdi16(*self, int at):int {
    var v = self.rd16(at)
    if v >= 0x8000 { v -= 0x10000 }
    return v
}

fn cp_colr_t.rd24(*self, int at):int {
    if at < 0 || at + 3 > self.end { return -1 }
    return (self.rd8(at) << 16) | (self.rd8(at + 1) << 8) | self.rd8(at + 2)
}

fn cp_colr_t.rd32(*self, int at):int {
    if at < 0 || at + 4 > self.end { return -1 }
    return (self.rd8(at) << 24) | (self.rd8(at + 1) << 16) | (self.rd8(at + 2) << 8) | self.rd8(at + 3)
}

// F2Dot14::to_f32.
fn cp_colr_t.f2dot14(*self, int at):f32 {
    return (self.rdi16(at) as f32) * (0.00006103515625 as f32)
}

// Fixed::to_f32.
fn cp_colr_t.fixed(*self, int at):f32 {
    var v = self.rd32(at)
    if v >= 0x80000000 { v -= 0x100000000 }
    return (v as f32) * (0.0000152587890625 as f32)
}

// The table at `offset` (not null) from `base`, `min` bytes at least long: its start, or -1.
fn cp_colr_t.table(*self, int base, int offset, int min):int {
    if offset <= 0 || base < 0 { return -1 }
    var at = base + offset
    if at + min > self.end { return -1 }
    return at
}

// The table at a nullable offset: -1 for a null one or one that does not read.
fn cp_colr_t.nullable(*self, int base, int offset, int min):int {
    if offset <= 0 { return -1 }
    return self.table(base, offset, min)
}

// The size of the fixed fields of a paint of `format`; 0 for no paint.
fn cp_paint_size(int format):int {
    if format == 1 || format == 10 || format == 20 || format == 24 { return 6 }
    if format == 2 { return 5 }
    if format == 3 { return 9 }
    if format == 4 || format == 6 || format == 9 || format == 19 || format == 31 { return 16 }
    if format == 5 || format == 7 { return 20 }
    if format == 8 || format == 15 || format == 17 || format == 18 || format == 29 || format == 30 { return 12 }
    if format == 11 { return 3 }
    if format == 12 || format == 13 || format == 33 { return 7 }
    if format == 14 || format == 16 || format == 28 || format == 32 { return 8 }
    if format == 21 || format == 22 || format == 25 || format == 26 { return 10 }
    if format == 23 || format == 27 { return 14 }
    return 0
}

// FontRead for Paint: the paint at `at`, its format known and its fixed fields within the table.
fn cp_colr_t.paint_ok(*self, int at):bool {
    if at < 0 { return false }
    var size = cp_paint_size(self.rd8(at))
    return size > 0 && at + size <= self.end
}

// The paint an Offset24 at `field` of the paint at `paint` points to; -1 if it does not read.
fn cp_colr_t.child(*self, int paint, int field):int {
    var at = self.table(paint, self.rd24(paint + field), 1)
    if at < 0 || !self.paint_ok(at) { return -1 }
    return at
}

// TableProvider::colr and ColrTables::new for the COLR table of `sfnt`.
fn cp_colr_open(font_sfnt_t sfnt):(bool, cp_colr_t) {
    var c = cp_colr_t{data: sfnt.data, base_glyphs: -1, layers: -1, base_glyph_list: -1, layer_list: -1, clip_list: -1}
    var tb = font_sfnt_table_bounds(sfnt, 'COLR')
    var base = tb[0]
    if base < 0 || tb[1] < 14 { return (false, c) }
    c.end = base + tb[1]
    var version = c.rd16(base)
    // Arrays that do not fit read as none.
    c.num_base_glyphs = c.rd16(base + 2)
    var records = c.nullable(base, c.rd32(base + 4), 0)
    if records >= 0 && records + c.num_base_glyphs * 6 <= c.end { c.base_glyphs = records }
    c.num_layers = c.rd16(base + 12)
    var layers = c.nullable(base, c.rd32(base + 8), 0)
    if layers >= 0 && layers + c.num_layers * 4 <= c.end { c.layers = layers }
    if version >= 1 {
        c.base_glyph_list = c.nullable(base, c.rd32(base + 14), 4)
        c.layer_list = c.nullable(base, c.rd32(base + 18), 4)
        c.clip_list = c.nullable(base, c.rd32(base + 22), 5)
    }
    return (true, c)
}

// Colr::v0_base_glyph: the first and count of the layers of `glyph`.
fn cp_colr_t.v0_base_glyph(*self, int glyph):(bool, int, int) {
    if self.base_glyphs < 0 { return (false, 0, 0) }
    var lo = 0
    var hi = self.num_base_glyphs
    for lo < hi {
        var mid = (lo + hi) / 2
        var rec = self.base_glyphs + mid * 6
        var g = self.rd16(rec)
        if g == glyph { return (true, self.rd16(rec + 2), self.rd16(rec + 4)) }
        if g < glyph { lo = mid + 1 } else { hi = mid }
    }
    return (false, 0, 0)
}

// Colr::v0_layer: the glyph and palette index of layer record `index`.
fn cp_colr_t.v0_layer(*self, int index):(bool, int, int) {
    if self.layers < 0 || index < 0 || index >= self.num_layers { return (false, 0, 0) }
    var rec = self.layers + index * 4
    return (true, self.rd16(rec), self.rd16(rec + 2))
}

// Colr::v1_base_glyph: the root paint of `glyph`; its offset is its PaintId.
fn cp_colr_t.v1_base_glyph(*self, int glyph):int {
    var list = self.base_glyph_list
    if list < 0 || glyph < 0 || glyph > 0xffff { return -1 }
    var n = self.rd32(list)
    if n < 0 || list + 4 + n * 6 > self.end { return -1 }
    var lo = 0
    var hi = n
    for lo < hi {
        var mid = (lo + hi) / 2
        var rec = list + 4 + mid * 6
        var g = self.rd16(rec)
        if g == glyph {
            var at = self.table(list, self.rd32(rec + 2), 1)
            if at < 0 || !self.paint_ok(at) { return -1 }
            return at
        }
        if g < glyph { lo = mid + 1 } else { hi = mid }
    }
    return -1
}

// Colr::v1_layer: paint `index` of the LayerList.
fn cp_colr_t.v1_layer(*self, int index):int {
    var list = self.layer_list
    if list < 0 || index < 0 { return -1 }
    var n = self.rd32(list)
    if n < 0 || list + 4 + n * 4 > self.end || index >= n { return -1 }
    var at = self.table(list, self.rd32(list + 4 + index * 4), 1)
    if at < 0 || !self.paint_ok(at) { return -1 }
    return at
}

// Colr::v1_clip_box with resolve_clip_box: the clip box of `glyph` in font units.
fn cp_colr_t.clip_box(*self, int glyph):(bool, f32, f32, f32, f32) {
    var none = (false, 0.0 as f32, 0.0 as f32, 0.0 as f32, 0.0 as f32)
    var list = self.clip_list
    if list < 0 || glyph < 0 || glyph > 0xffff { return none }
    var n = self.rd32(list + 1)
    if n < 0 || list + 5 + n * 7 > self.end { return none }
    var lo = 0
    var hi = n
    for lo < hi {
        var mid = (lo + hi) / 2
        var rec = list + 5 + mid * 7
        if glyph < self.rd16(rec) {
            hi = mid
        } else if glyph > self.rd16(rec + 2) {
            lo = mid + 1
        } else {
            var at = self.table(list, self.rd24(rec + 4), 1)
            if at < 0 { return none }
            var format = self.rd8(at)
            if (format != 1 || at + 9 > self.end) && (format != 2 || at + 13 > self.end) { return none }
            return (true, self.rdi16(at + 1) as f32, self.rdi16(at + 3) as f32, self.rdi16(at + 5) as f32, self.rdi16(at + 7) as f32)
        }
    }
    return none
}

// A color stop: ColorStop of read-fonts.
type cp_stop_t = struct {
    f32 offset
    int palette_index
    f32 alpha
}

// ResolvedPaint.
type cp_resolved_t = struct {
    int kind
    // ColrLayers.
    int first
    int count
    // Solid.
    int palette_index
    f32 alpha
    // Gradients: their points, radii, center and angles.
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    f32 x2
    f32 y2
    f32 r0
    f32 r1
    int line
    bool var_line
    int extend
    // Glyph and ColrGlyph.
    int glyph
    // The paint below a glyph or a transformation; the source of a composite.
    int child
    int backdrop
    int mode
    // Transform, Translate, Scale, Rotate and Skew.
    cg_matrix_t m
    bool around
    f32 cx
    f32 cy
}

// What a traversal keeps: TraversalState.
type cp_state_t = struct {
    ptr<cp_colr_t> colr
    ptr<cp_painter_t> sink
    vec<cp_stop_t> stops
    int nodes_left
}

// Decycler<usize, MAX_RECURSION_DEPTH>.
type cp_decycler_t = struct {
    vec<int> ids
    int depth
}

fn cp_decycler_new():cp_decycler_t {
    return cp_decycler_t{ids: vec<int>.alloc(&ac.heap, 0, CP_MAX_DEPTH)}
}

fn cp_decycler_t.enter(*self, int id):bool {
    if self.depth >= CP_MAX_DEPTH { return false }
    if self.depth != 0 && self.ids[self.depth / 2] == id { return false }
    self.ids[self.depth] = id
    self.depth += 1
    return true
}

fn cp_decycler_t.leave(*self) {
    self.depth -= 1
}

// The color line of a gradient: its stops in out, from its offset at `field` of the paint.
fn cp_state_t.color_line(*self, int paint, int field, ptr<cp_resolved_t> out):bool {
    var c = self.colr
    var line = c.table(paint, c.rd24(paint + field), 3)
    if line < 0 { return false }
    out.line = line
    out.extend = c.rd8(line)
    return true
}

// instance.rs resolve_paint, after TraversalState::resolve_paint counts the node.
fn cp_state_t.resolve(*self, int paint, ptr<cp_resolved_t> out):bool {
    if self.nodes_left <= 0 { return false }
    self.nodes_left -= 1
    var c = self.colr
    *out = cp_resolved_t{m: cg_matrix_t{xx: 1.0, yy: 1.0}}
    var format = c.rd8(paint)
    if format == 1 {
        out.kind = CPK_LAYERS
        out.count = c.rd8(paint + 1)
        out.first = c.rd32(paint + 2)
        return true
    }
    if format == 2 || format == 3 {
        out.kind = CPK_SOLID
        out.palette_index = c.rd16(paint + 1)
        out.alpha = c.f2dot14(paint + 3)
        return true
    }
    if format == 4 || format == 5 {
        out.kind = CPK_LINEAR
        if !self.color_line(paint, 1, out) { return false }
        out.var_line = format == 5
        out.x0 = c.rdi16(paint + 4) as f32
        out.y0 = c.rdi16(paint + 6) as f32
        out.x1 = c.rdi16(paint + 8) as f32
        out.y1 = c.rdi16(paint + 10) as f32
        out.x2 = c.rdi16(paint + 12) as f32
        out.y2 = c.rdi16(paint + 14) as f32
        return true
    }
    if format == 6 || format == 7 {
        out.kind = CPK_RADIAL
        if !self.color_line(paint, 1, out) { return false }
        out.var_line = format == 7
        out.x0 = c.rdi16(paint + 4) as f32
        out.y0 = c.rdi16(paint + 6) as f32
        out.r0 = c.rd16(paint + 8) as f32
        out.x1 = c.rdi16(paint + 10) as f32
        out.y1 = c.rdi16(paint + 12) as f32
        out.r1 = c.rd16(paint + 14) as f32
        return true
    }
    if format == 8 || format == 9 {
        out.kind = CPK_SWEEP
        if !self.color_line(paint, 1, out) { return false }
        out.var_line = format == 9
        out.x0 = c.rdi16(paint + 4) as f32
        out.y0 = c.rdi16(paint + 6) as f32
        out.x1 = c.f2dot14(paint + 8)
        out.y1 = c.f2dot14(paint + 10)
        return true
    }
    if format == 10 || format == 33 {
        out.kind = CPK_GLYPH
        if format == 10 { out.glyph = c.rd16(paint + 4) } else { out.glyph = c.rd24(paint + 4) }
        out.child = c.child(paint, 1)
        return out.child >= 0
    }
    if format == 11 {
        out.kind = CPK_COLR_GLYPH
        out.glyph = c.rd16(paint + 1)
        return true
    }
    if format == 12 || format == 13 {
        out.kind = CPK_TRANSFORM
        var size = 24
        if format == 13 { size = 28 }
        var affine = c.table(paint, c.rd24(paint + 4), size)
        if affine < 0 { return false }
        out.child = c.child(paint, 1)
        if out.child < 0 { return false }
        out.m = cg_matrix_t{xx: c.fixed(affine), yx: c.fixed(affine + 4), xy: c.fixed(affine + 8), yy: c.fixed(affine + 12), dx: c.fixed(affine + 16), dy: c.fixed(affine + 20)}
        return true
    }
    out.child = c.child(paint, 1)
    if out.child < 0 && format != 32 { return false }
    if format == 14 || format == 15 {
        out.kind = CPK_TRANSLATE
        out.m.dx = c.rdi16(paint + 4) as f32
        out.m.dy = c.rdi16(paint + 6) as f32
        return true
    }
    if format >= 16 && format <= 23 {
        out.kind = CPK_SCALE
        var sx = c.f2dot14(paint + 4)
        var sy = sx
        var center = paint + 6
        if format <= 19 {
            sy = c.f2dot14(paint + 6)
            center = paint + 8
        }
        out.m.xx = sx
        out.m.yy = sy
        out.around = format == 18 || format == 19 || format == 22 || format == 23
        if out.around {
            out.cx = c.rdi16(center) as f32
            out.cy = c.rdi16(center + 2) as f32
        }
        return true
    }
    if format >= 24 && format <= 27 {
        out.kind = CPK_ROTATE
        out.x0 = c.f2dot14(paint + 4)
        out.around = format >= 26
        if out.around {
            out.cx = c.rdi16(paint + 6) as f32
            out.cy = c.rdi16(paint + 8) as f32
        }
        return true
    }
    if format >= 28 && format <= 31 {
        out.kind = CPK_SKEW
        out.x0 = c.f2dot14(paint + 4)
        out.y0 = c.f2dot14(paint + 6)
        out.around = format >= 30
        if out.around {
            out.cx = c.rdi16(paint + 8) as f32
            out.cy = c.rdi16(paint + 10) as f32
        }
        return true
    }
    if format == 32 {
        out.kind = CPK_COMPOSITE
        out.child = c.child(paint, 1)
        if out.child < 0 { return false }
        out.mode = c.rd8(paint + 4)
        out.backdrop = c.child(paint, 5)
        return out.backdrop >= 0
    }
    return false
}

// ResolvedPaint::as_transform: the matrix of a transformation, false for other paints.
fn cp_resolved_t.as_transform(*self):(bool, cg_matrix_t) {
    var m = self.m
    if self.kind == CPK_ROTATE {
        f32 radians = self.x0 * 180.0 * (CP_RADS_PER_DEG as f32)
        var sin_v = libc.sinf(radians)
        var cos_v = libc.cosf(radians)
        m = cg_matrix_t{xx: cos_v, xy: -sin_v, yx: sin_v, yy: cos_v}
        if self.around {
            m.dx = sin_v * self.cy + (1.0 - cos_v) * self.cx
            m.dy = -sin_v * self.cx + (1.0 - cos_v) * self.cy
        }
        return (true, m)
    }
    if self.kind == CPK_SCALE {
        if self.around {
            m.dx = self.cx - m.xx * self.cx
            m.dy = self.cy - m.yy * self.cy
        }
        return (true, m)
    }
    if self.kind == CPK_SKEW {
        var tan_x = libc.tanf(self.x0 * 180.0 * (CP_RADS_PER_DEG as f32))
        var tan_y = libc.tanf(self.y0 * 180.0 * (CP_RADS_PER_DEG as f32))
        m = cg_matrix_t{xx: 1.0, xy: -tan_x, yx: tan_y, yy: 1.0}
        if self.around {
            m.dx = tan_x * self.cy
            m.dy = -tan_y * self.cx
        }
        return (true, m)
    }
    if self.kind == CPK_TRANSFORM || self.kind == CPK_TRANSLATE { return (true, m) }
    return (false, m)
}

// Matrix * Matrix.
fn cp_multiply(cg_matrix_t a, cg_matrix_t t):cg_matrix_t {
    return cg_matrix_t{
        xx: a.xx * t.xx + a.xy * t.yx,
        yx: a.yx * t.xx + a.yy * t.yx,
        xy: a.xx * t.xy + a.xy * t.yy,
        yy: a.yx * t.xy + a.yy * t.yy,
        dx: a.xx * t.dx + a.xy * t.dy + a.dx,
        dy: a.yx * t.dx + a.yy * t.dy + a.dy,
    }
}

// make_sorted_resolved_stops: the stops of the paint's color line, sorted by offset (stable).
fn cp_state_t.sorted_stops(*self, ptr<cp_resolved_t> p) {
    var c = self.colr
    var stops = &self.stops
    vector_vec_empty(stops as anyptr)
    var n = c.rd16(p.line + 1)
    var size = 6
    if p.var_line { size = 10 }
    // An array that does not fit reads as empty.
    if n > 0 && p.line + 3 + n * size <= c.end {
        var i = 0
        for i < n {
            var at = p.line + 3 + i * size
            stops.push(cp_stop_t{offset: c.f2dot14(at), palette_index: c.rd16(at + 2), alpha: c.f2dot14(at + 4)})
            i += 1
        }
    }
    var k = 1
    for k < stops.len() {
        var key = (*stops)[k]
        var j = k
        for j > 0 && (*stops)[j - 1].offset > key.offset {
            (*stops)[j] = (*stops)[j - 1]
            j -= 1
        }
        (*stops)[j] = key
        k += 1
    }
}

// The stops after a first stop at `first` and range `range`: shifted and scaled to 0..1.
fn cp_state_t.normalize_stops(*self, f32 first, f32 range) {
    f32 scale = 1.0 / range
    var i = 0
    for i < self.stops.len() {
        self.stops[i].offset = (self.stops[i].offset - first) * scale
        i += 1
    }
}

// What a brush paints: Brush of read-fonts, its stops those of the state.
type cp_brush_t = struct {
    int kind
    int palette_index
    f32 alpha
    cg_point_t p0
    cg_point_t p1
    f32 r0
    f32 r1
    f32 start
    f32 end
    int extend
}

// ResolvedPaint::as_brush.
fn cp_state_t.as_brush(*self, ptr<cp_resolved_t> p, ptr<cp_brush_t> out):int {
    if p.kind == CPK_SOLID {
        *out = cp_brush_t{kind: CPB_SOLID, palette_index: p.palette_index, alpha: p.alpha}
        return CP_BRUSH_SOME
    }
    if p.kind == CPK_LINEAR {
        var p0 = cg_point_t{x: p.x0, y: p.y0}
        var p1 = cg_point_t{x: p.x1, y: p.y1}
        var p2 = cg_point_t{x: p.x2, y: p.y2}
        self.sorted_stops(p)
        f32 ax = p1.x - p0.x
        f32 ay = p1.y - p0.y
        f32 bx = p2.x - p0.x
        f32 by = p2.y - p0.y
        if (p1.x == p0.x && p1.y == p0.y) || (p2.x == p0.x && p2.y == p0.y) || ax * by - ay * bx == 0.0 {
            if self.stops.len() > 0 {
                *out = cp_brush_t{kind: CPB_SOLID, palette_index: self.stops[0].palette_index, alpha: self.stops[0].alpha}
                return CP_BRUSH_SOME
            }
            return CP_BRUSH_NON_RENDERING
        }
        // nanoemoji: p3 is the projection of p0p1 onto the line through p0 perpendicular to p0p2.
        f32 perp_x = by
        f32 perp_y = -bx
        var p3 = p0
        f32 length = libc.sqrtf(perp_x * perp_x + perp_y * perp_y)
        if length != 0.0 {
            f32 nx = perp_x / length
            f32 ny = perp_y / length
            f32 along = (ax * perp_x + ay * perp_y) / length
            p3 = cg_point_t{x: p0.x + nx * along, y: p0.y + ny * along}
        }
        if self.stops.len() == 0 { return CP_BRUSH_NON_RENDERING }
        var first = self.stops[0]
        var last = self.stops[self.stops.len() - 1]
        f32 range = last.offset - first.offset
        if range == 0.0 && p.extend != CG_EXTEND_PAD { return CP_BRUSH_NON_RENDERING }
        if range == 0.0 {
            var extra = last
            extra.offset += 1.0
            self.stops.push(extra)
            range = 1.0
        }
        if range != 1.0 || first.offset != 0.0 {
            f32 dx = p3.x - p0.x
            f32 dy = p3.y - p0.y
            p3 = cg_point_t{x: p0.x + dx * last.offset, y: p0.y + dy * last.offset}
            p0 = cg_point_t{x: p0.x + dx * first.offset, y: p0.y + dy * first.offset}
            self.normalize_stops(first.offset, range)
        }
        *out = cp_brush_t{kind: CPB_LINEAR, p0: p0, p1: p3, extend: p.extend}
        return CP_BRUSH_SOME
    }
    if p.kind == CPK_RADIAL {
        var c0 = cg_point_t{x: p.x0, y: p.y0}
        var c1 = cg_point_t{x: p.x1, y: p.y1}
        var r0 = p.r0
        var r1 = p.r1
        self.sorted_stops(p)
        if self.stops.len() == 0 { return CP_BRUSH_NON_RENDERING }
        var first = self.stops[0]
        var last = self.stops[self.stops.len() - 1]
        f32 range = last.offset - first.offset
        if range == 0.0 && p.extend != CG_EXTEND_PAD { return CP_BRUSH_NON_RENDERING }
        if range == 0.0 {
            var extra = last
            extra.offset += 1.0
            self.stops.push(extra)
            range = 1.0
        }
        if range != 1.0 || first.offset != 0.0 {
            f32 dx = c1.x - c0.x
            f32 dy = c1.y - c0.y
            f32 dr = r1 - r0
            c1 = cg_point_t{x: c0.x + dx * last.offset, y: c0.y + dy * last.offset}
            c0 = cg_point_t{x: c0.x + dx * first.offset, y: c0.y + dy * first.offset}
            r1 = r0 + dr * last.offset
            r0 = r0 + dr * first.offset
            self.normalize_stops(first.offset, range)
        }
        *out = cp_brush_t{kind: CPB_RADIAL, p0: c0, p1: c1, r0: r0, r1: r1, extend: p.extend}
        return CP_BRUSH_SOME
    }
    if p.kind == CPK_SWEEP {
        // OpenType 1.9.1 shifts the angles so that 0 to 360 degrees is easy to state.
        f32 start = p.x1 * 180.0 + 180.0
        f32 end = p.y1 * 180.0 + 180.0
        f32 sector = end - start
        self.sorted_stops(p)
        if self.stops.len() == 0 { return CP_BRUSH_NON_RENDERING }
        var first = self.stops[0]
        var last = self.stops[self.stops.len() - 1]
        f32 range = last.offset - first.offset
        f32 start_scaled = start + sector * first.offset
        f32 end_scaled = start + sector * last.offset
        if range == 0.0 && p.extend != CG_EXTEND_PAD { return CP_BRUSH_NON_RENDERING }
        if range == 0.0 {
            var extra = last
            extra.offset += 1.0
            self.stops.push(extra)
            range = 1.0
        }
        self.normalize_stops(first.offset, range)
        // Counterclockwise angles and stops to clockwise ones, unless already reversed.
        start_scaled = 360.0 - start_scaled
        end_scaled = 360.0 - end_scaled
        if start_scaled >= end_scaled {
            var swap = start_scaled
            start_scaled = end_scaled
            end_scaled = swap
            var n = self.stops.len()
            var i = 0
            for i < n / 2 {
                var t = self.stops[i]
                self.stops[i] = self.stops[n - 1 - i]
                self.stops[n - 1 - i] = t
                i += 1
            }
            i = 0
            for i < n {
                self.stops[i].offset = 1.0 - self.stops[i].offset
                i += 1
            }
        }
        if start_scaled == end_scaled && p.extend != CG_EXTEND_PAD { return CP_BRUSH_NON_RENDERING }
        *out = cp_brush_t{kind: CPB_SWEEP, p0: cg_point_t{x: p.x0, y: p.y0}, start: start_scaled, end: end_scaled, extend: p.extend}
        return CP_BRUSH_SOME
    }
    return CP_BRUSH_NONE
}

// traverse_unresolved_paint.
fn cp_state_t.traverse_paint(*self, int paint, ptr<cp_decycler_t> d, int depth):bool {
    var resolved = cp_resolved_t{}
    if !self.resolve(paint, &resolved) { return false }
    return self.traverse(&resolved, d, depth)
}

// traverse_with_callbacks.
fn cp_state_t.traverse(*self, ptr<cp_resolved_t> paint, ptr<cp_decycler_t> d, int depth):bool {
    if depth >= CP_MAX_DEPTH { return false }
    var sink = self.sink
    var c = self.colr
    var kind = paint.kind
    if kind == CPK_LAYERS {
        var i = paint.first
        for i < paint.first + paint.count {
            var layer = c.v1_layer(i)
            if layer < 0 { return false }
            if !d.enter(layer) { return false }
            if !self.traverse_paint(layer, d, depth + 1) { return false }
            d.leave()
            i += 1
        }
        return true
    }
    if kind == CPK_SOLID || kind == CPK_LINEAR || kind == CPK_RADIAL || kind == CPK_SWEEP {
        var brush = cp_brush_t{}
        if self.as_brush(paint, &brush) == CP_BRUSH_SOME { sink.fill(&brush, &self.stops) }
        return true
    }
    if kind == CPK_GLYPH {
        var glyph = paint.glyph
        // `(transform)* fill` as one fill_glyph.
        var next = cp_resolved_t{}
        if !self.resolve(paint.child, &next) { return false }
        var has_transform = false
        var transform = cg_matrix_t{}
        var t = next.as_transform()
        for t[0] {
            if has_transform { transform = cp_multiply(transform, t[1]) } else { transform = t[1] }
            has_transform = true
            var child = next.child
            if !self.resolve(child, &next) { return false }
            t = next.as_transform()
        }
        var brush = cp_brush_t{}
        var maybe = self.as_brush(&next, &brush)
        if maybe == CP_BRUSH_SOME {
            sink.push_clip_glyph(glyph)
            if has_transform { sink.push_transform(transform) }
            sink.fill(&brush, &self.stops)
            if has_transform { sink.pop_transform() }
            sink.pop_clip()
            return true
        }
        if maybe == CP_BRUSH_NON_RENDERING { return true }
        sink.push_clip_glyph(glyph)
        if has_transform { sink.push_transform(transform) }
        var ok = self.traverse(&next, d, depth + 1)
        if has_transform { sink.pop_transform() }
        sink.pop_clip()
        return ok
    }
    if kind == CPK_COLR_GLYPH {
        var root = c.v1_base_glyph(paint.glyph)
        if root < 0 { return false }
        if !d.enter(root) { return false }
        // PaintSink::paint_cached is not implemented by the painter.
        var clip = c.clip_box(paint.glyph)
        if clip[0] { sink.push_clip_box(clip[1], clip[2], clip[3], clip[4]) }
        var ok = self.traverse_paint(root, d, depth + 1)
        if clip[0] { sink.pop_clip() }
        d.leave()
        return ok
    }
    if kind == CPK_COMPOSITE {
        sink.push_layer(COMPOSITE_SRC_OVER)
        if !self.traverse_paint(paint.backdrop, d, depth + 1) {
            sink.pop_layer()
            return false
        }
        sink.push_layer(paint.mode)
        var ok = self.traverse_paint(paint.child, d, depth + 1)
        sink.pop_layer()
        sink.pop_layer()
        return ok
    }
    // Transform, Translate, Scale, Rotate and Skew.
    var m = paint.as_transform()
    if !m[0] { return false }
    sink.push_transform(m[1])
    var ok = self.traverse_paint(paint.child, d, depth + 1)
    sink.pop_transform()
    return ok
}

// ColorGlyph::paint of the glyph `glyph` of `c`: version 0 layers when `v0`, else the paint
// graph at `root`.
fn cp_paint(ptr<cp_colr_t> c, int glyph, bool v0, int first, int count, int root, ptr<cp_painter_t> sink):bool {
    if v0 {
        // traverse_v0_range: each layer a glyph filled with its palette color.
        var none = vec<cp_stop_t>.alloc(&ac.heap, cp_stop_t{}, 0)
        var i = first
        for i < first + count {
            var layer = c.v0_layer(i)
            if !layer[0] {
                none.deinit()
                return false
            }
            var brush = cp_brush_t{kind: CPB_SOLID, palette_index: layer[2], alpha: 1.0}
            sink.push_clip_glyph(layer[1])
            sink.fill(&brush, &none)
            sink.pop_clip()
            i += 1
        }
        none.deinit()
        return true
    }
    var clip = c.clip_box(glyph)
    if clip[0] { sink.push_clip_box(clip[1], clip[2], clip[3], clip[4]) }
    var d = cp_decycler_new()
    if !d.enter(root) {
        d.ids.deinit()
        return false
    }
    var state = cp_state_t{colr: c, sink: sink, stops: vec<cp_stop_t>.alloc(&ac.heap, cp_stop_t{}, 0), nodes_left: CP_MAX_NODES}
    var ok = state.traverse_paint(root, &d, 0)
    if clip[0] { sink.pop_clip() }
    state.stops.deinit()
    d.ids.deinit()
    return ok
}

// --- the painter: cpui-render text/color/paint.rs ---------------------------------------------

// The color of layers painted in the text's own color.
const CP_FOREGROUND = 0.5019608

// A block of pixels: `top` is the height of its top edge above the baseline.
type cp_area_t = struct {
    int left
    int top
    int width
    int height
}

fn cp_area_t.right(self):int { return self.left + self.width }
fn cp_area_t.bottom(self):int { return self.top - self.height }
fn cp_area_t.is_empty(self):bool { return self.width == 0 || self.height == 0 }

fn cp_area_t.joined(self, cp_area_t other):cp_area_t {
    var left = self.left
    if other.left < left { left = other.left }
    var top = self.top
    if other.top > top { top = other.top }
    var right = self.right()
    if other.right() > right { right = other.right() }
    var bottom = self.bottom()
    if other.bottom() < bottom { bottom = other.bottom() }
    return cp_area_t{left: left, top: top, width: right - left, height: top - bottom}
}

fn cp_area_t.intersection(self, cp_area_t other):(bool, cp_area_t) {
    var left = self.left
    if other.left > left { left = other.left }
    var top = self.top
    if other.top < top { top = other.top }
    var right = self.right()
    if other.right() < right { right = other.right() }
    var bottom = self.bottom()
    if other.bottom() > bottom { bottom = other.bottom() }
    if right > left && top > bottom { return (true, cp_area_t{left: left, top: top, width: right - left, height: top - bottom}) }
    return (false, cp_area_t{})
}

// What a clip lets through: coverage from 0 to 255 over an area.
type cp_clip_t = struct {
    cp_area_t area
    vec<u8> cover
}

fn cp_clip_empty():cp_clip_t {
    return cp_clip_t{cover: vec<u8>.alloc(&ac.heap, 0 as u8, 0)}
}

// Clip::of: `path`, in pixels, filled nonzero.
fn cp_clip_of(path_t path):cp_clip_t {
    var m = outline_rasterize_zeno_path(path, 1.0, 1.0)
    return cp_clip_t{area: cp_area_t{left: m.left, top: m.top, width: m.width, height: m.height}, cover: m.data}
}

// Clip::within: what both this and `parent` let through.
fn cp_clip_t.within(self, ptr<cp_clip_t> parent):cp_clip_t {
    var both = self.area.intersection(parent.area)
    if !both[0] { return cp_clip_empty() }
    var area = both[1]
    var cover = vec<u8>.alloc(&ac.heap, 0 as u8, area.width * area.height)
    var row = 0
    for row < area.height {
        var y = area.top - row
        var mine = (self.area.top - y) * self.area.width - self.area.left
        var theirs = (parent.area.top - y) * parent.area.width - parent.area.left
        var column = 0
        for column < area.width {
            var x = area.left + column
            var a = self.cover[mine + x] as int
            var b = parent.cover[theirs + x] as int
            cover[row * area.width + column] = ((a * b + 127) / 255) as u8
            column += 1
        }
        row += 1
    }
    return cp_clip_t{area: area, cover: cover}
}

// A layer of the image, premultiplied RGBA, and how it is put onto the one below when done.
type cp_layer_t = struct {
    int mode
    vec<rgba4_t> pixels
}

// Painter: receives what a color glyph paints. The first pass, with no image, only finds how
// large it is; the second paints it.
type cp_painter_t = struct {
    font_sfnt_t sfnt
    // Straight RGBA of each palette entry.
    vec<rgba4_t> palette
    // The current transformation, from font units to pixels, and those it was pushed over.
    cg_matrix_t transform
    vec<cg_matrix_t> saved
    vec<cp_clip_t> clips
    bool has_image
    cp_area_t image
    vec<cp_layer_t> layers
    // What the first pass found painted.
    bool has_extent
    cp_area_t extent
    // Size in pixels per em, which bounds what a font can ask for.
    f32 size
    // Whether every operation so far could be painted.
    bool supported
}

// Palettes::get(0): the colors of the first palette of CPAL, empty when there are none.
fn cp_palette(font_sfnt_t sfnt):vec<rgba4_t> {
    var colors = vec<rgba4_t>.alloc(&ac.heap, rgba4_t{}, 0)
    var tb = font_sfnt_table_bounds(sfnt, 'CPAL')
    var base = tb[0]
    if base < 0 || tb[1] < 12 { return colors }
    var c = cp_colr_t{data: sfnt.data, end: base + tb[1]}
    var entries = c.rd16(base + 2)
    var palettes = c.rd16(base + 4)
    var records = c.rd16(base + 6)
    var array = c.nullable(base, c.rd32(base + 8), 0)
    if palettes <= 0 || base + 12 + palettes * 2 > c.end || array < 0 || array + records * 4 > c.end { return colors }
    var start = c.rd16(base + 12)
    if start + entries > records { return colors }
    var i = 0
    for i < entries {
        var at = array + (start + i) * 4
        // ColorRecord: blue, green, red, alpha.
        colors.push(rgba4_t{r: (c.rd8(at + 2) as f32) / 255.0, g: (c.rd8(at + 1) as f32) / 255.0, b: (c.rd8(at) as f32) / 255.0, a: (c.rd8(at + 3) as f32) / 255.0})
        i += 1
    }
    return colors
}

// Painter::new: a painter for `sfnt` under `base`, which maps font units to pixels.
fn cp_painter_new(font_sfnt_t sfnt, cg_matrix_t base, f32 size, bool has_image, cp_area_t image):cp_painter_t {
    var p = cp_painter_t{
        sfnt: sfnt,
        palette: cp_palette(sfnt),
        transform: base,
        saved: vec<cg_matrix_t>.alloc(&ac.heap, cg_matrix_t{}, 0),
        clips: vec<cp_clip_t>.alloc(&ac.heap, cp_clip_t{}, 0),
        has_image: has_image,
        image: image,
        layers: vec<cp_layer_t>.alloc(&ac.heap, cp_layer_t{}, 0),
        size: size,
        supported: true,
    }
    if has_image {
        p.layers.push(cp_layer_t{mode: COMPOSITE_SRC_OVER, pixels: vec<rgba4_t>.alloc(&ac.heap, rgba4_t{}, image.width * image.height)})
    }
    return p
}

fn cp_painter_t.free(*self) {
    self.palette.deinit()
    self.saved.deinit()
    var i = 0
    for i < self.clips.len() {
        self.clips[i].cover.deinit()
        i += 1
    }
    self.clips.deinit()
    i = 0
    for i < self.layers.len() {
        self.layers[i].pixels.deinit()
        i += 1
    }
    self.layers.deinit()
}

// The point (`x`, `y`) under `m`.
fn cp_apply(cg_matrix_t m, f32 x, f32 y):vpoint_t {
    return vpoint_t{x: m.xx * x + m.xy * y + m.dx, y: m.yx * x + m.yy * y + m.dy}
}

fn cp_path_push(ptr<path_t> path, u8 verb, cg_matrix_t m, f32 x, f32 y) {
    path.verbs.push(verb)
    path.points.push(cp_apply(m, x, y))
}

// Painter::outline: the outline of `glyph` under the current transformation, as GlyphPath takes
// it through Transformed.
fn cp_painter_t.outline(*self, int glyph):(bool, path_t) {
    var path = path_new()
    if glyph < 0 || glyph > 0xffff { return (false, path) }
    var got = font_sfnt_glyph_commands(self.sfnt, glyph as u16)
    if !got.ok {
        got.commands.deinit()
        return (false, path)
    }
    var m = self.transform
    var i = 0
    for i < got.commands.len() {
        var c = got.commands[i]
        if c.kind == OUTLINE_CMD_MOVE {
            cp_path_push(&path, PATH_VERB_MOVE_TO, m, c.x0, c.y0)
        } else if c.kind == OUTLINE_CMD_LINE {
            cp_path_push(&path, PATH_VERB_LINE_TO, m, c.x0, c.y0)
        } else if c.kind == OUTLINE_CMD_QUAD {
            path.verbs.push(PATH_VERB_QUAD_TO)
            path.points.push(cp_apply(m, c.x0, c.y0))
            path.points.push(cp_apply(m, c.x1, c.y1))
        } else if c.kind == OUTLINE_CMD_CUBIC {
            path.verbs.push(PATH_VERB_CURVE_TO)
            path.points.push(cp_apply(m, c.x0, c.y0))
            path.points.push(cp_apply(m, c.x1, c.y1))
            path.points.push(cp_apply(m, c.x2, c.y2))
        } else if c.kind == OUTLINE_CMD_CLOSE {
            path.verbs.push(PATH_VERB_CLOSE)
        }
        i += 1
    }
    got.commands.deinit()
    return (true, path)
}

// Painter::color: straight RGBA of palette entry `index`, its alpha scaled by `alpha`.
fn cp_painter_t.color(*self, int index, f32 alpha):rgba4_t {
    var color = rgba4_t{r: CP_FOREGROUND as f32, g: CP_FOREGROUND as f32, b: CP_FOREGROUND as f32, a: 1.0}
    if index >= 0 && index < self.palette.len() { color = self.palette[index] }
    var a = alpha
    if a < 0.0 { a = 0.0 }
    if a > 1.0 { a = 1.0 }
    color.a = color.a * a
    return color
}

// Painter::clip_to: clips to `path`, in pixels, within the clip so far.
fn cp_painter_t.clip_to(*self, path_t path) {
    // A font that asks for something far larger than an em, or for no number at all, is not
    // given the memory.
    f32 limit = self.size * 2.0 + 64.0
    var far = false
    var i = 0
    for i < path.points.len() {
        var p = path.points[i]
        if !(libc.fabsf(p.x) <= limit && libc.fabsf(p.y) <= limit) {
            far = true
            break
        }
        i += 1
    }
    if far { self.supported = false }
    var clip = cp_clip_empty()
    if !far {
        clip.cover.deinit()
        clip = cp_clip_of(path)
    }
    var n = self.clips.len()
    if n > 0 {
        var within = clip.within(&self.clips[n - 1])
        clip.cover.deinit()
        clip = within
    }
    self.clips.push(clip)
}

fn cp_painter_t.push_transform(*self, cg_matrix_t t) {
    self.saved.push(self.transform)
    self.transform = cp_multiply(self.transform, t)
}

fn cp_painter_t.pop_transform(*self) {
    var n = self.saved.len()
    if n == 0 { return }
    self.transform = self.saved[n - 1]
    vector_vec_pop_len(&self.saved as anyptr)
}

fn cp_painter_t.push_clip_glyph(*self, int glyph) {
    var got = self.outline(glyph)
    var path = got[1]
    if got[0] {
        self.clip_to(path)
    } else {
        self.supported = false
        self.clips.push(cp_clip_empty())
    }
    path.verbs.deinit()
    path.points.deinit()
}

fn cp_painter_t.push_clip_box(*self, f32 x_min, f32 y_min, f32 x_max, f32 y_max) {
    var path = path_new()
    var m = self.transform
    cp_path_push(&path, PATH_VERB_MOVE_TO, m, x_min, y_min)
    cp_path_push(&path, PATH_VERB_LINE_TO, m, x_max, y_min)
    cp_path_push(&path, PATH_VERB_LINE_TO, m, x_max, y_max)
    cp_path_push(&path, PATH_VERB_LINE_TO, m, x_min, y_max)
    path.verbs.push(PATH_VERB_CLOSE)
    self.clip_to(path)
    path.verbs.deinit()
    path.points.deinit()
}

fn cp_painter_t.pop_clip(*self) {
    var n = self.clips.len()
    if n == 0 { return }
    self.clips[n - 1].cover.deinit()
    vector_vec_pop_len(&self.clips as anyptr)
}

// Painter::fill.
fn cp_painter_t.fill(*self, ptr<cp_brush_t> brush, ptr<vec<cp_stop_t>> stops) {
    var n = self.clips.len()
    if n == 0 {
        // Nothing bounds the fill.
        self.supported = false
        return
    }
    var area = self.clips[n - 1].area
    if area.is_empty() { return }
    if !self.has_image {
        if self.has_extent { self.extent = self.extent.joined(area) } else { self.extent = area }
        self.has_extent = true
        return
    }
    var image = self.image
    var t = self.transform
    f32 determinant = t.xx * t.yy - t.xy * t.yx
    if libc.fabsf(determinant) < (0.000000000001 as f32) { return }
    var inverse = cg_matrix_t{
        xx: t.yy / determinant,
        yx: -t.yx / determinant,
        xy: -t.xy / determinant,
        yy: t.xx / determinant,
        dx: (t.xy * t.dy - t.yy * t.dx) / determinant,
        dy: (t.yx * t.dx - t.xx * t.dy) / determinant,
    }
    var solid = brush.kind == CPB_SOLID
    var color = rgba4_t{}
    var gradient = cg_gradient_t{}
    if solid {
        var c = self.color(brush.palette_index, brush.alpha)
        color = rgba4_t{r: c.r * c.a, g: c.g * c.a, b: c.b * c.a, a: c.a}
    } else {
        var kind = CG_LINEAR
        if brush.kind == CPB_RADIAL { kind = CG_RADIAL }
        if brush.kind == CPB_SWEEP { kind = CG_SWEEP }
        gradient = cg_gradient_new(kind)
        gradient.from = brush.p0
        gradient.to = brush.p1
        gradient.c0 = brush.p0
        gradient.c1 = brush.p1
        gradient.r0 = brush.r0
        gradient.r1 = brush.r1
        gradient.center = brush.p0
        gradient.start = brush.start
        gradient.end = brush.end
        gradient.extend = brush.extend
        gradient.inverse = inverse
        var i = 0
        for i < stops.len() {
            var s = (*stops)[i]
            var c2 = self.color(s.palette_index, s.alpha)
            gradient.add_stop(s.offset, rgba4_t{r: c2.r * c2.a, g: c2.g * c2.a, b: c2.b * c2.a, a: c2.a})
            i += 1
        }
    }
    var layer = &self.layers[self.layers.len() - 1]
    var cover = &self.clips[n - 1].cover
    var row = 0
    for row < area.height {
        f32 y = ((area.top - row) as f32) - 0.5
        var line = image.top - area.top + row
        var column = 0
        for column < area.width {
            var share_byte = (*cover)[row * area.width + column]
            if share_byte != 0 {
                f32 x = ((area.left + column) as f32) + 0.5
                var source = color
                if !solid { source = cg_at(gradient, x, y) }
                f32 share = (share_byte as f32) / 255.0
                var at = line * image.width + (area.left - image.left) + column
                var under = layer.pixels[at]
                layer.pixels[at] = composite(COMPOSITE_SRC_OVER, rgba4_t{r: source.r * share, g: source.g * share, b: source.b * share, a: source.a * share}, under)
            }
            column += 1
        }
        row += 1
    }
    if !solid { gradient.stops.deinit() }
}

fn cp_painter_t.push_layer(*self, int mode) {
    if mode < 0 || mode > COMPOSITE_HSL_LUMINOSITY || self.layers.len() >= CP_LAYERS { self.supported = false }
    if self.has_image && self.supported {
        self.layers.push(cp_layer_t{mode: mode, pixels: vec<rgba4_t>.alloc(&ac.heap, rgba4_t{}, self.image.width * self.image.height)})
    }
}

fn cp_painter_t.pop_layer(*self) {
    // The first layer is the image itself.
    var n = self.layers.len()
    if n < 2 { return }
    var top = self.layers[n - 1]
    var below = &self.layers[n - 2]
    var i = 0
    for i < below.pixels.len() {
        below.pixels[i] = composite(top.mode, top.pixels[i], below.pixels[i])
        i += 1
    }
    top.pixels.deinit()
    vector_vec_pop_len(&self.layers as anyptr)
}

// Vec::pop of an element the caller has taken: one fewer.
fn vector_vec_pop_len(anyptr v) {
    var header = v as ptr<vec_t>
    header.length = header.length - 1
}

// color.rs straight: straight 8-bit RGBA of a premultiplied color.
fn cp_straight_push(ptr<vec<u8>> out, rgba4_t c) {
    var a = c.a
    if a <= 0.0 {
        var k = 0
        for k < 4 {
            out.push(0 as u8)
            k += 1
        }
        return
    }
    out.push(cp_byte(c.r / a))
    out.push(cp_byte(c.g / a))
    out.push(cp_byte(c.b / a))
    out.push(cp_byte(a))
}

fn cp_byte(f32 value):u8 {
    f32 v = libc.roundf(value * 255.0)
    if v < 0.0 { v = 0.0 }
    if v > 255.0 { v = 255.0 }
    return v as u8
}

// color.rs layered: paints a COLR glyph, version 0 layers first, else its version 1 paint graph,
// at `size` pixels per em, moved right by `dx` pixels and slanted by `slant`. ok=false if the
// glyph is not one, or paints something this cannot.
fn color_paint_layered(font_sfnt_t sfnt, u16 glyph, f32 size, f32 dx, f32 slant):color_glyph_option_t {
    var none = color_glyph_option_t{}
    var opened = cp_colr_open(sfnt)
    if !opened[0] { return none }
    var colr = opened[1]
    var gid = glyph as int
    var v0 = colr.v0_base_glyph(gid)
    var root = -1
    if !v0[0] {
        root = colr.v1_base_glyph(gid)
        if root < 0 { return none }
    }
    f32 scale = size / (sfnt.units_per_em as f32)
    var base = cg_matrix_t{xx: scale, yx: 0.0, xy: scale * slant, yy: scale, dx: dx, dy: 0.0}
    // The first pass finds how large the image is, the second paints it.
    var measure = cp_painter_new(sfnt, base, size, false, cp_area_t{})
    var ok = cp_paint(&colr, gid, v0[0], v0[1], v0[2], root, &measure)
    var area = measure.extent
    var found = ok && measure.has_extent && measure.supported
    measure.free()
    if !found { return none }
    // An image is about an em across: one that claims far more, as a font that is not to be
    // trusted may, is not given the memory. Each layer of it takes 16 bytes a pixel.
    f32 mostf = size * 2.0
    if !(mostf >= 1.0) { mostf = 1.0 }
    var most = 9223372036854775807
    if mostf < 9223372036854775807.0 { most = mostf as int }
    if area.width > most || area.height > most { return none }
    var painter = cp_painter_new(sfnt, base, size, true, area)
    ok = cp_paint(&colr, gid, v0[0], v0[1], v0[2], root, &painter)
    if !ok || !painter.supported || painter.layers.len() != 1 {
        painter.free()
        return none
    }
    var pixels = painter.layers[0].pixels
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < pixels.len() {
        cp_straight_push(&data, pixels[i])
        i += 1
    }
    painter.free()
    return color_glyph_option_t{ok: true, value: glyph_sprite_t{width: area.width as u16, height: area.height as u16, left: area.left as i16, top: area.top as i16, format: GLYPH_FORMAT_COLOR, data: data}}
}
