mod render

import libc
import allocator as ac
import reflect.{vec_t}

// Port of cpui-render/src/vector.rs.
//
// Paths and what is recorded of them. zeno_raster.x and zeno_stroke.x fill and stroke them, and
// renderer_stroke.x draws the strokes of icons.

// How many dashes a path is stroked with: same cap as MAX_DASHES in vector.rs.
f32 VECTOR_MAX_DASHES = 100000.0

// Strokes reaching no further than this from where they start are dots.
f32 VECTOR_DOT = 0.05

f32 VECTOR_TAU = 6.2831855
fn vector_frac_pi_2():f32 { return 1.5707964 }

// zeno::Verb discriminants, matching the order of zeno's Verb enum. vector.rs
// hashes `verb as u8`, so these values are part of PathList's hash input.
pub const PATH_VERB_MOVE_TO = 0
pub const PATH_VERB_LINE_TO = 1
pub const PATH_VERB_CURVE_TO = 2
pub const PATH_VERB_QUAD_TO = 3
pub const PATH_VERB_CLOSE = 4

// fill_rule_t: FillRule non-zero winding / even-odd.
pub type fill_rule_t = int
pub const FILL_RULE_NON_ZERO = 0
pub const FILL_RULE_EVEN_ODD = 1

// line_cap_t: LineCap butt / round / square.
pub type line_cap_t = int
pub const LINE_CAP_BUTT = 0
pub const LINE_CAP_ROUND = 1
pub const LINE_CAP_SQUARE = 2

// line_join_t: LineJoin miter / round / bevel.
pub type line_join_t = int
pub const LINE_JOIN_MITER = 0
pub const LINE_JOIN_ROUND = 1
pub const LINE_JOIN_BEVEL = 2

pub type vpoint_t = struct {
    f32 x
    f32 y
}

pub fn vpoint_new(f32 x, f32 y):vpoint_t {
    return vpoint_t{x: x, y: y}
}

// StrokeStyle: width, caps, joins, miter limit and dash pattern. `stroke_width`
// is stored under a different name because Nax resolves `style.width()`
// against a same-named field first; the public method remains `width()`.
pub type stroke_style_t = struct {
    f32 stroke_width
    int cap_kind
    int join_kind
    f32 miter
    ptr<f32> dashes
    int dash_count
    f32 dash_offset
}

pub fn stroke_style_new(f32 width):stroke_style_t {
    return stroke_style_t{
        stroke_width: width,
        cap_kind: LINE_CAP_BUTT,
        join_kind: LINE_JOIN_MITER,
        miter: 4.0,
        dashes: null,
        dash_count: 0,
        dash_offset: 0.0,
    }
}

pub fn stroke_style_default():stroke_style_t {
    return stroke_style_new(1.0)
}

pub fn stroke_style_t.cap(self, int cap):stroke_style_t {
    var style = self
    style.cap_kind = cap
    return style
}

pub fn stroke_style_t.join(self, int join):stroke_style_t {
    var style = self
    style.join_kind = join
    return style
}

pub fn stroke_style_t.miter_limit(self, f32 limit):stroke_style_t {
    var style = self
    style.miter = limit
    return style
}

pub fn stroke_style_t.dash(self, ptr<f32> dashes, int count, f32 offset):stroke_style_t {
    var style = self
    style.dashes = dashes
    style.dash_count = count
    style.dash_offset = offset
    return style
}

pub fn stroke_style_t.width(self):f32 {
    return self.stroke_width
}

fn vector_dash_at(ptr<f32> dashes, int i):f32 {
    var p = (dashes as anyptr as int + i * @sizeof(f32)) as anyptr as ptr<f32>
    return *p
}

fn vector_stop_at(ptr<color_stop_t> stops, int i):color_stop_t {
    var p = (stops as anyptr as int + i * @sizeof(color_stop_t)) as anyptr as ptr<color_stop_t>
    return *p
}

fn vector_point_at(ptr<vpoint_t> points, int i):vpoint_t {
    var p = (points as anyptr as int + i * @sizeof(vpoint_t)) as anyptr as ptr<vpoint_t>
    return *p
}

fn vector_verb_at(ptr<u8> verbs, int i):u8 {
    var p = (verbs as anyptr as int + i * @sizeof(u8)) as anyptr as ptr<u8>
    return *p
}

fn vector_f32_bits(f32 v):u32 {
    var p = &v as anyptr as ptr<u32>
    return *p
}

fn vector_f32_finite(f32 v):bool {
    var bits = vector_f32_bits(v)
    return (bits & 0x7f800000) != 0x7f800000
}

fn vector_fabs(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn vector_clamp(f32 v, f32 low, f32 high):f32 {
    if v < low { return low }
    if v > high { return high }
    return v
}

fn vector_min(f32 a, f32 b):f32 {
    if a < b { return a }
    return b
}

fn vector_max(f32 a, f32 b):f32 {
    if a > b { return a }
    return b
}

// f32::rem_euclid for a positive modulus, then `% TAU` as in push_arc.
fn vector_rem_euclid(f32 v, f32 rhs):f32 {
    var q = libc.floorf(v / rhs)
    var r = v - q * rhs
    if r < 0.0 { r = r + rhs }
    return r
}

// StrokeStyle::to_zeno's decision about dashes: whether the path is dashed, and then
// `scaled_dashes` holds dashes * scale.
pub fn stroke_style_t.dash_plan(self, f32 scale, ptr<vpoint_t> points, int point_count, ptr<vec<f32>> scaled_dashes):bool {
    f32 period = 0.0
    var d = 0
    for d < self.dash_count {
        period = period + vector_dash_at(self.dashes, d)
        d += 1
    }
    f32 length = 0.0
    var i = 0
    for i + 1 < point_count {
        var a = vector_point_at(points, i)
        var b = vector_point_at(points, i + 1)
        length = length + libc.hypotf(b.x - a.x, b.y - a.y)
        i += 1
    }
    if self.dash_count == 0 { return false }
    if length / period <= VECTOR_MAX_DASHES {
        vector_vec_empty(scaled_dashes as anyptr)
        var k = 0
        for k < self.dash_count {
            scaled_dashes.push(vector_dash_at(self.dashes, k) * scale)
            k += 1
        }
        return true
    }
    return false
}

pub type path_t = struct {
    vec<u8> verbs
    vec<vpoint_t> points
    bool open
}

pub fn path_new():path_t {
    return path_t{
        verbs: vec<u8>.alloc(&ac.heap, 0, 0),
        points: vec<vpoint_t>.alloc(&ac.heap, vpoint_t{}, 0),
        open: false,
    }
}

// Path::clear: empties the path, keeping its buffers.
pub fn path_t.clear(*self) {
    vector_vec_empty(&self.verbs as anyptr)
    vector_vec_empty(&self.points as anyptr)
    self.open = false
}

// Vec::clear: no elements, the buffer kept.
fn vector_vec_empty(anyptr v) {
    var header = v as ptr<vec_t>
    header.length = 0
}

pub fn path_t.is_empty(self):bool {
    return self.verbs.len() == 0
}

pub fn path_t.move_to(*self, f32 x, f32 y) {
    self.verbs.push(PATH_VERB_MOVE_TO)
    self.points.push(vpoint_new(x, y))
    self.open = true
}

pub fn path_t.line_to(*self, f32 x, f32 y) {
    if !self.open {
        self.move_to(x, y)
        return
    }
    self.verbs.push(PATH_VERB_LINE_TO)
    self.points.push(vpoint_new(x, y))
}

pub fn path_t.quad_to(*self, f32 cx, f32 cy, f32 x, f32 y) {
    if !self.open {
        self.move_to(cx, cy)
    }
    self.verbs.push(PATH_VERB_QUAD_TO)
    self.points.push(vpoint_new(cx, cy))
    self.points.push(vpoint_new(x, y))
}

pub fn path_t.cubic_to(*self, f32 c1x, f32 c1y, f32 c2x, f32 c2y, f32 x, f32 y) {
    if !self.open {
        self.move_to(c1x, c1y)
    }
    self.verbs.push(PATH_VERB_CURVE_TO)
    self.points.push(vpoint_new(c1x, c1y))
    self.points.push(vpoint_new(c2x, c2y))
    self.points.push(vpoint_new(x, y))
}

// Appends a circular arc approximated with at most 4 cubic Bezier segments
// (max 90 degrees each), exactly as vector.rs::push_arc.
fn vector_push_arc(ptr<vec<u8>> verbs, ptr<vec<vpoint_t>> points, f32 cx, f32 cy, f32 radius, f32 from, f32 to, bool connect, bool close_full) {
    if !vector_f32_finite(radius) || radius < 0.0 || !vector_f32_finite(from) || !vector_f32_finite(to) {
        return
    }
    if radius == 0.0 {
        var p = vpoint_new(cx, cy)
        if connect {
            verbs.push(PATH_VERB_LINE_TO)
            points.push(p)
        } else {
            verbs.push(PATH_VERB_MOVE_TO)
            points.push(p)
            verbs.push(PATH_VERB_LINE_TO)
            points.push(p)
        }
        return
    }
    var span = to - from
    var from_mod = vector_rem_euclid(vector_rem_euclid(from, VECTOR_TAU), VECTOR_TAU)
    var full = vector_fabs(span) >= VECTOR_TAU - 0.0001
    if full {
        if span >= 0.0 { span = VECTOR_TAU } else { span = -VECTOR_TAU }
    }
    var sc0 = sin_cos(from_mod)
    var s0 = sc0[0]
    var c0 = sc0[1]
    var start = vpoint_new(cx + radius * c0, cy + radius * s0)
    if connect {
        verbs.push(PATH_VERB_LINE_TO)
    } else {
        verbs.push(PATH_VERB_MOVE_TO)
    }
    points.push(start)

    if span == 0.0 {
        if !connect {
            verbs.push(PATH_VERB_LINE_TO)
            points.push(start)
        }
        return
    }

    // ceil of a positive value; the expression is positive here.
    var fseg = vector_fabs(span) / vector_frac_pi_2() - 0.0001
    var cseg = libc.ceilf(fseg) as int
    if cseg < 1 { cseg = 1 }
    var segments = cseg
    var step = span / (segments as f32)
    f32 k = (4.0 / 3.0) * libc.tanf(step / 4.0)

    var sin0 = s0
    var cos0 = c0
    var p0 = start
    var i = 0
    for i < segments {
        var last = i + 1 == segments
        var a1 = from_mod + ((i + 1) as f32) * step
        var sin1 = s0
        var cos1 = c0
        if !(full && last) {
            var sc1 = sin_cos(a1)
            sin1 = sc1[0]
            cos1 = sc1[1]
        }
        var p3 = vpoint_new(cx + radius * cos1, cy + radius * sin1)
        if full && last {
            p3 = start
        }
        var cp1 = vpoint_new(p0.x - k * radius * sin0, p0.y + k * radius * cos0)
        var cp2 = vpoint_new(p3.x + k * radius * sin1, p3.y - k * radius * cos1)
        verbs.push(PATH_VERB_CURVE_TO)
        points.push(cp1)
        points.push(cp2)
        points.push(p3)
        sin0 = sin1
        cos0 = cos1
        p0 = p3
        i += 1
    }
    if full && close_full {
        verbs.push(PATH_VERB_CLOSE)
    }
}

pub fn path_t.arc(*self, f32 cx, f32 cy, f32 radius, f32 from, f32 to) {
    var len = self.verbs.len()
    vector_push_arc(&self.verbs, &self.points, cx, cy, radius, from, to, self.open, false)
    if self.verbs.len() > len {
        self.open = true
    }
}

pub fn path_t.close(*self) {
    if self.open {
        self.verbs.push(PATH_VERB_CLOSE)
        self.open = false
    }
}

// Appends the outline of a rounded rect, each corner capped at half the short
// side, as one closed subpath starting where the top left corner ends.
pub fn vector_push_rounded_rect(rect_t rect, corners_t radius, ptr<vec<u8>> verbs, ptr<vec<vpoint_t>> points) {
    var limit = vector_max(vector_min(rect.w, rect.h) / 2.0, 0.0)
    var tl = vector_clamp(radius.top_left, 0.0, limit)
    var tr = vector_clamp(radius.top_right, 0.0, limit)
    var br = vector_clamp(radius.bottom_right, 0.0, limit)
    var bl = vector_clamp(radius.bottom_left, 0.0, limit)
    var x0 = rect.x
    var y0 = rect.y
    var x1 = rect.right()
    var y1 = rect.bottom()
    f32 quarter = vector_frac_pi_2()
    verbs.push(PATH_VERB_MOVE_TO)
    points.push(vpoint_new(x0 + tl, y0))

    // (radius, center x, center y, from, corner x, corner y)
    [f32; 4] rs = [tr, br, bl, tl]
    [f32; 4] cxs = [x1 - tr, x1 - br, x0 + bl, x0 + tl]
    [f32; 4] cys = [y0 + tr, y1 - br, y1 - bl, y0 + tl]
    [f32; 4] froms = [-quarter, quarter - quarter, quarter, quarter + quarter]
    [f32; 4] xs = [x1 - tr, x1, x0 + bl, x0]
    [f32; 4] ys = [y0, y1 - br, y1, y0 + tl]
    var i = 0
    for i < 4 {
        verbs.push(PATH_VERB_LINE_TO)
        points.push(vpoint_new(xs[i], ys[i]))
        if rs[i] > 0.0 {
            vector_push_arc(verbs, points, cxs[i], cys[i], rs[i], froms[i], froms[i] + quarter, true, false)
        }
        i += 1
    }
    verbs.push(PATH_VERB_CLOSE)
}

pub fn path_t.rounded_rect(*self, rect_t rect, corners_t radius) {
    vector_push_rounded_rect(rect, radius, &self.verbs, &self.points)
    self.open = false
}

// Paint: how a path is painted.
pub const PAINT_FILL = 0
pub const PAINT_STROKE = 1

pub type paint_t = struct {
    int kind
    int fill_rule
    stroke_style_t stroke
}

fn paint_fill(int rule):paint_t {
    return paint_t{kind: PAINT_FILL, fill_rule: rule}
}

fn paint_stroke(stroke_style_t style):paint_t {
    return paint_t{kind: PAINT_STROKE, fill_rule: FILL_RULE_NON_ZERO, stroke: style}
}

fn stroke_style_without_dashes(stroke_style_t style):stroke_style_t {
    return stroke_style_t{
        stroke_width: style.stroke_width,
        cap_kind: style.cap_kind,
        join_kind: style.join_kind,
        miter: style.miter,
        dashes: null,
        dash_count: 0,
        dash_offset: style.dash_offset,
    }
}

// What a recorded path is painted with.
pub const TONE_SOLID = 0
pub const TONE_GRADIENT = 1

pub type tone_t = struct {
    int kind
    color_t color
    gradient_shape_t shape
    rect_t area
    int from_stop
    int to_stop
}

fn tone_solid(color_t color):tone_t {
    return tone_t{kind: TONE_SOLID, color: color}
}

pub type path_op_t = struct {
    u32 verb_end
    u32 point_end
    u32 dash_end
    paint_t paint
    tone_t tone
}

// Paths copied as a canvas paints them, drawn when its frame is.
pub type path_list_t = struct {
    vec<u8> verbs
    vec<vpoint_t> points
    vec<f32> dashes
    vec<color_stop_t> stops
    vec<path_op_t> ops
}

pub fn path_list_new():path_list_t {
    return path_list_t{
        verbs: vec<u8>.alloc(&ac.heap, 0, 0),
        points: vec<vpoint_t>.alloc(&ac.heap, vpoint_t{}, 0),
        dashes: vec<f32>.alloc(&ac.heap, 0.0, 0),
        stops: vec<color_stop_t>.alloc(&ac.heap, color_stop_t{}, 0),
        ops: vec<path_op_t>.alloc(&ac.heap, path_op_t{}, 0),
    }
}

// PathList::clear: forgets the paths, keeping the buffers.
pub fn path_list_t.clear(*self) {
    vector_vec_empty(&self.verbs as anyptr)
    vector_vec_empty(&self.points as anyptr)
    vector_vec_empty(&self.dashes as anyptr)
    vector_vec_empty(&self.stops as anyptr)
    vector_vec_empty(&self.ops as anyptr)
}

fn path_list_t.copy_path(*self, path_t path) {
    var i = 0
    for i < path.verbs.len() {
        self.verbs.push(path.verbs[i])
        i += 1
    }
    i = 0
    for i < path.points.len() {
        self.points.push(path.points[i])
        i += 1
    }
}

fn vector_hash_f32(ptr<fx_hasher_t> h, f32 v) {
    h.write_u32(vector_f32_bits(v))
}

fn vector_hash_color(ptr<fx_hasher_t> h, color_t color) {
    vector_hash_f32(h, color.r)
    vector_hash_f32(h, color.g)
    vector_hash_f32(h, color.b)
    vector_hash_f32(h, color.a)
}

// Port of PathList::push after a caller has appended the outline geometry.
fn path_list_t.finish_push(*self, int verbs_start, int points_start, paint_t paint, ptr<f32> dashes, int dash_count, tone_t tone):(u32, u64) {
    var h = fx_hasher_new()
    var i = verbs_start
    for i < self.verbs.len() {
        h.write_u8(self.verbs[i])
        i += 1
    }
    i = points_start
    for i < self.points.len() {
        var p = self.points[i]
        vector_hash_f32(&h, p.x)
        vector_hash_f32(&h, p.y)
        i += 1
    }
    i = 0
    for i < dash_count {
        vector_hash_f32(&h, vector_dash_at(dashes, i))
        i += 1
    }

    if tone.kind == TONE_SOLID {
        vector_hash_color(&h, tone.color)
    } else {
        // color = [0.0; 4]
        vector_hash_f32(&h, 0.0)
        vector_hash_f32(&h, 0.0)
        vector_hash_f32(&h, 0.0)
        vector_hash_f32(&h, 0.0)
        if tone.shape.kind == GRADIENT_LINEAR {
            vector_hash_f32(&h, 1.0)
            vector_hash_f32(&h, tone.shape.angle)
        } else {
            vector_hash_f32(&h, 2.0)
            vector_hash_f32(&h, 0.0)
        }
        vector_hash_f32(&h, tone.area.x)
        vector_hash_f32(&h, tone.area.y)
        vector_hash_f32(&h, tone.area.w)
        vector_hash_f32(&h, tone.area.h)
        i = tone.from_stop
        for i < tone.to_stop {
            var s = self.stops[i]
            vector_hash_f32(&h, s.at)
            vector_hash_color(&h, s.color)
            i += 1
        }
    }

    if paint.kind == PAINT_FILL {
        h.write_usize(paint.fill_rule)
    } else {
        var s = paint.stroke
        h.write_usize(s.cap_kind)
        h.write_usize(s.join_kind)
        vector_hash_f32(&h, s.stroke_width)
        vector_hash_f32(&h, s.miter)
        vector_hash_f32(&h, s.dash_offset)
    }

    i = 0
    for i < dash_count {
        self.dashes.push(vector_dash_at(dashes, i))
        i += 1
    }
    var op = path_op_t{
        verb_end: self.verbs.len() as u32,
        point_end: self.points.len() as u32,
        dash_end: self.dashes.len() as u32,
        paint: paint,
        tone: tone,
    }
    self.ops.push(op)
    return ((self.ops.len() - 1) as u32, h.finish())
}

pub fn path_list_t.fill(*self, path_t path, int rule, color_t color):(u32, u64) {
    var verbs_start = self.verbs.len()
    var points_start = self.points.len()
    self.copy_path(path)
    return self.finish_push(verbs_start, points_start, paint_fill(rule), null, 0, tone_solid(color))
}

pub fn path_list_t.fill_rounded(*self, rect_t rect, corners_t radius, color_t color):(u32, u64) {
    var verbs_start = self.verbs.len()
    var points_start = self.points.len()
    vector_push_rounded_rect(rect, radius, &self.verbs, &self.points)
    return self.finish_push(verbs_start, points_start, paint_fill(FILL_RULE_NON_ZERO), null, 0, tone_solid(color))
}

fn path_list_t.gradient(*self, gradient_shape_t shape, ptr<color_stop_t> stops, int stop_count, rect_t area):tone_t {
    var start = self.stops.len()
    var i = 0
    for i < stop_count {
        self.stops.push(vector_stop_at(stops, i))
        i += 1
    }
    return tone_t{
        kind: TONE_GRADIENT,
        shape: shape,
        area: area,
        from_stop: start,
        to_stop: self.stops.len(),
    }
}

pub fn path_list_t.fill_gradient(*self, path_t path, int rule, gradient_shape_t shape, ptr<color_stop_t> stops, int stop_count, rect_t area):(u32, u64) {
    var tone = self.gradient(shape, stops, stop_count, area)
    var verbs_start = self.verbs.len()
    var points_start = self.points.len()
    self.copy_path(path)
    return self.finish_push(verbs_start, points_start, paint_fill(rule), null, 0, tone)
}

pub fn path_list_t.fill_rounded_gradient(*self, rect_t rect, corners_t radius, gradient_shape_t shape, ptr<color_stop_t> stops, int stop_count):(u32, u64) {
    var tone = self.gradient(shape, stops, stop_count, rect)
    var verbs_start = self.verbs.len()
    var points_start = self.points.len()
    vector_push_rounded_rect(rect, radius, &self.verbs, &self.points)
    return self.finish_push(verbs_start, points_start, paint_fill(FILL_RULE_NON_ZERO), null, 0, tone)
}

pub fn path_list_t.stroke(*self, path_t path, stroke_style_t style, color_t color):(u32, u64) {
    var paint = paint_stroke(stroke_style_without_dashes(style))
    var verbs_start = self.verbs.len()
    var points_start = self.points.len()
    self.copy_path(path)
    return self.finish_push(verbs_start, points_start, paint, style.dashes, style.dash_count, tone_solid(color))
}

// PathList::draw is in render/frame_path_draw.x, with Frame::draw_path.

// vector.rs VectorScratch: reusable zeno buffers owned by the renderer (render/frame_scratch.x)
// so vector rasterization stays allocation-free. zeno::Scratch is `stroke` and `raster` with the
// device path and outline they work on. Rust's raster_path takes `verbs` and `points` for a path
// with dots, which stroke_rounded has already taken; here the dots have buffers of their own.
pub type vector_scratch_t = struct {
    vec<u8> mask
    vec<u8> piece
    vec<u8> verbs
    vec<vpoint_t> points
    vec<f32> dashes
    vec<u8> dot_verbs
    vec<vpoint_t> dot_points
    path_t device
    path_t outline
    zeno_stroke_scratch_t stroke
    zeno_raster_t raster
    // One for each band of rows that threads draw at the same time (path_rows.x).
    vec<zeno_raster_t> lanes
}

pub fn vector_scratch_new():vector_scratch_t {
    return vector_scratch_t{
        mask: vec<u8>.alloc(&ac.heap, 0, 0),
        piece: vec<u8>.alloc(&ac.heap, 0, 0),
        verbs: vec<u8>.alloc(&ac.heap, 0, 0),
        points: vec<vpoint_t>.alloc(&ac.heap, vpoint_t{}, 0),
        dashes: vec<f32>.alloc(&ac.heap, 0.0, 0),
        dot_verbs: vec<u8>.alloc(&ac.heap, 0, 0),
        dot_points: vec<vpoint_t>.alloc(&ac.heap, vpoint_t{}, 0),
        device: path_new(),
        outline: path_new(),
        stroke: zeno_stroke_scratch_new(),
        raster: zeno_raster_scratch_new(),
        lanes: vec<zeno_raster_t>.alloc(&ac.heap, zeno_raster_t{}, 0),
    }
}

fn vector_push_dot(ptr<vec<u8>> verbs, ptr<vec<vpoint_t>> points, vpoint_t at) {
    verbs.push(PATH_VERB_MOVE_TO)
    verbs.push(PATH_VERB_CLOSE)
    points.push(at)
}

fn vector_subpath_point_count(u8 verb):int {
    if verb == PATH_VERB_MOVE_TO || verb == PATH_VERB_LINE_TO { return 1 }
    if verb == PATH_VERB_QUAD_TO { return 2 }
    if verb == PATH_VERB_CURVE_TO { return 3 }
    return 0
}

fn vector_near(vpoint_t a, vpoint_t b, f32 reach):bool {
    return vector_fabs(a.x - b.x) <= reach && vector_fabs(a.y - b.y) <= reach
}

// Whether a subpath (points[points_start..points_start+points_count],
// verbs[verbs_start..verbs_start+verbs_count]) draws something no more than
// `reach` across. Port of vector.rs::is_dot.
fn vector_subpath_is_dot(ptr<vpoint_t> points, int points_start, int points_count, ptr<u8> verbs, int verbs_start, int verbs_count, f32 reach):bool {
    if verbs_count <= 1 || points_count <= 0 { return false }
    var start = vector_point_at(points, points_start)
    var i = 0
    for i < points_count {
        var p = vector_point_at(points, points_start + i)
        if !vector_near(p, start, reach) { return false }
        i += 1
    }
    return true
}

// Port of vector.rs::with_dots (the `subpaths` iterator is expanded inline).
// Returns true when any subpath was a dot; in that case verbs_out/points_out
// are replaced with each dot as MoveTo+Close and the other subpaths unchanged.
pub fn vector_with_dots(ptr<vpoint_t> points_in, int point_count, ptr<u8> verbs_in, int verb_count, f32 scale, ptr<vec<u8>> verbs_out, ptr<vec<vpoint_t>> points_out):bool {
    var reach = VECTOR_DOT / scale
    var any_dot = false
    var verb_start = 0
    var point_cursor = 0
    for verb_start < verb_count {
        var own_end = verb_start + 1
        for own_end < verb_count {
            if vector_verb_at(verbs_in, own_end) == PATH_VERB_MOVE_TO { break }
            own_end += 1
        }
        var count = 0
        var j = verb_start
        for j < own_end {
            count = count + vector_subpath_point_count(vector_verb_at(verbs_in, j))
            j += 1
        }
        var own_points = count
        var remaining1 = point_count - point_cursor
        if remaining1 < 0 { remaining1 = 0 }
        if own_points > remaining1 {
            own_points = remaining1
        }
        if vector_subpath_is_dot(points_in, point_cursor, own_points, verbs_in, verb_start, own_end - verb_start, reach) {
            any_dot = true
        }
        point_cursor = point_cursor + own_points
        verb_start = own_end
    }
    if !any_dot { return false }

    vector_vec_empty(verbs_out as anyptr)
    vector_vec_empty(points_out as anyptr)
    verb_start = 0
    point_cursor = 0
    for verb_start < verb_count {
        var own_end = verb_start + 1
        for own_end < verb_count {
            if vector_verb_at(verbs_in, own_end) == PATH_VERB_MOVE_TO { break }
            own_end += 1
        }
        var count = 0
        var j = verb_start
        for j < own_end {
            count = count + vector_subpath_point_count(vector_verb_at(verbs_in, j))
            j += 1
        }
        var own_points = count
        var remaining2 = point_count - point_cursor
        if remaining2 < 0 { remaining2 = 0 }
        if own_points > remaining2 {
            own_points = remaining2
        }
        if vector_subpath_is_dot(points_in, point_cursor, own_points, verbs_in, verb_start, own_end - verb_start, reach) {
            vector_push_dot(verbs_out, points_out, vector_point_at(points_in, point_cursor))
        } else {
            j = verb_start
            for j < own_end {
                verbs_out.push(vector_verb_at(verbs_in, j))
                j += 1
            }
            j = 0
            for j < own_points {
                points_out.push(vector_point_at(points_in, point_cursor + j))
                j += 1
            }
        }
        point_cursor = point_cursor + own_points
        verb_start = own_end
    }
    return true
}
