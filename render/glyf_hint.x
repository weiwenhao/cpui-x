mod render

// The TrueType interpreter, a port of skrifa 0.50's outline/glyf/hint: the font and control
// value programs run once per size (HintInstance::reconfigure), and each glyph's program moves
// its points (HintInstance::hint). Values are FreeType's 26.6 and 16.16 fixed point, held in
// `int` and wrapped to 32 bits wherever Rust's i32 arithmetic wraps.

// Programs (read-fonts bytecode::Program).
pub const TTH_FONT = 0
pub const TTH_CONTROL_VALUE = 1
pub const TTH_GLYPH = 2

// PointMarker bits beside the on-curve (0x1) and cubic (0x80) bits of a point's flags.
const TTH_TOUCHED_X = 0x10
const TTH_TOUCHED_Y = 0x20
const TTH_TOUCHED = 0x30

// CoordAxis.
const TTH_BOTH = 0
const TTH_X = 1
const TTH_Y = 2

// RoundMode.
const TTH_ROUND_GRID = 0
const TTH_ROUND_HALF_GRID = 1
const TTH_ROUND_DOUBLE_GRID = 2
const TTH_ROUND_DOWN = 3
const TTH_ROUND_UP = 4
const TTH_ROUND_OFF = 5
const TTH_ROUND_SUPER = 6
const TTH_ROUND_SUPER45 = 7

// HintErrorKind, as numbers: 0 is no error.
const TTH_ERR_UNEXPECTED_END = 1
const TTH_ERR_STACK_OVERFLOW = 2
const TTH_ERR_STACK_UNDERFLOW = 3
const TTH_ERR_CALL_OVERFLOW = 4
const TTH_ERR_CALL_UNDERFLOW = 5
const TTH_ERR_INVALID_DEFINITION = 6
const TTH_ERR_TOO_MANY_DEFINITIONS = 7
const TTH_ERR_DEFINITION_IN_GLYPH = 8
const TTH_ERR_NESTED_DEFINITION = 9
const TTH_ERR_DEFINITION_TOO_LARGE = 10
const TTH_ERR_INVALID_POINT = 11
const TTH_ERR_INVALID_POINT_RANGE = 12
const TTH_ERR_INVALID_CONTOUR = 13
const TTH_ERR_INVALID_CVT = 14
const TTH_ERR_INVALID_STORAGE = 15
const TTH_ERR_INVALID_ZONE = 16
const TTH_ERR_INVALID_JUMP = 17
const TTH_ERR_DIVIDE_BY_ZERO = 18
const TTH_ERR_NEGATIVE_LOOP = 19
const TTH_ERR_INVALID_STACK_VALUE = 20
const TTH_ERR_BUDGET = 21
const TTH_ERR_UNHANDLED_OPCODE = 22

const TTH_MAX_RUN_INSTRUCTIONS = 1000000
const TTH_MAX_CALL_DEPTH = 32
const TTH_MAX_DEFINITION_SIZE = 65535

pub type tth_point_t = struct {
    int x
    int y
}

// ---------------------------------------------------------------------------
// math.rs
// ---------------------------------------------------------------------------

fn tth_floor(int x):int { return cff_wrap(x) & ~63 }
fn tth_round(int x):int { return tth_floor(cff_wrap(x + 32)) }
fn tth_ceil(int x):int { return tth_floor(cff_wrap(x + 63)) }
fn tth_round_pad(int x, int n):int { return cff_wrap(x + n / 2) & ~(n - 1) }

// Fixed multiplication, division and the rounded and unrounded a * b / c.
fn tth_mul(int a, int b):int { return cff_mul(a, b) }
fn tth_div(int a, int b):int { return cff_div(a, b) }
fn tth_mul_div(int a, int b, int c):int { return cff_mul_div(a, b, c) }

fn tth_mul_div_no_round(int a, int b, int c):int {
    var sign = 1
    var au = a
    var bu = b
    var cu = c
    if a < 0 {
        au = -a
        sign = -1
    }
    if b < 0 {
        bu = -b
        sign = -sign
    }
    if c < 0 {
        cu = -c
        sign = -sign
    }
    var result = 0x7FFFFFFF
    if cu > 0 { result = (au * bu) / cu }
    result = cff_wrap(result)
    if sign < 0 { return cff_wrap(-result) }
    return result
}

// a * b in 2.14, rounded half away from zero.
fn tth_mul14(int a, int b):int {
    var v = a * b
    var adjust = 0x2000
    if v < 0 { adjust = 0x1FFF }
    return cff_wrap((v + adjust) >> 14)
}

// The dot product of two vectors, one in 2.14.
fn tth_dot14(int ax, int ay, int bx, int by):int {
    var v = ax * bx + ay * by
    var adjust = 0x2000
    if v < 0 { adjust = 0x1FFF }
    return cff_wrap((v + adjust) >> 14)
}

fn tth_u32(int v):int { return v & 0xFFFFFFFF }

fn tth_clz32(int v):int {
    var n = 0
    var bit = 0x80000000
    for n < 32 && (v & bit) == 0 {
        n += 1
        bit = bit >> 1
    }
    return n
}

// FreeType's FT_Vector_NormLen: the unit vector of (x, y) in 2.14.
fn tth_normalize14(int x, int y):tth_point_t {
    var sx = 1
    var sy = 1
    var ux = tth_u32(x)
    var uy = tth_u32(y)
    var result = tth_point_t{}
    if x < 0 {
        ux = tth_u32(-x)
        sx = -1
    }
    if y < 0 {
        uy = tth_u32(-y)
        sy = -1
    }
    if ux == 0 {
        result.x = x / 4
        if uy > 0 { result.y = sy * 0x10000 / 4 }
        return result
    }
    if uy == 0 {
        result.y = y / 4
        if ux > 0 { result.x = sx * 0x10000 / 4 }
        return result
    }
    var len = 0
    if ux > uy { len = tth_u32(ux + (uy >> 1)) } else { len = tth_u32(uy + (ux >> 1)) }
    var shift = tth_clz32(len)
    var extra = 0
    if len >= (0xAAAAAAAA >> shift) { extra = 1 }
    shift = shift - (15 + extra)
    if shift > 0 {
        ux = tth_u32(ux << shift)
        uy = tth_u32(uy << shift)
        if ux > uy { len = tth_u32(ux + (uy >> 1)) } else { len = tth_u32(uy + (ux >> 1)) }
    } else {
        var s = -shift
        ux = ux >> s
        uy = uy >> s
        len = len >> s
    }
    var b = cff_wrap(0x10000 - cff_wrap(len))
    var xs = cff_wrap(ux)
    var ys = cff_wrap(uy)
    var u = 0
    var v = 0
    for true {
        u = tth_u32(cff_wrap(xs + (cff_wrap(xs * b) >> 16)))
        v = tth_u32(cff_wrap(ys + (cff_wrap(ys * b) >> 16)))
        var z = cff_wrap(-cff_wrap(tth_u32(u * u + v * v))) / 0x200
        z = cff_wrap(z * ((cff_wrap(0x10000 + b)) >> 8)) / 0x10000
        b = cff_wrap(b + z)
        if z <= 0 { break }
    }
    return tth_point_t{x: cff_wrap(cff_wrap(u) * sx) / 4, y: cff_wrap(cff_wrap(v) * sy) / 4}
}

// ---------------------------------------------------------------------------
// round.rs
// ---------------------------------------------------------------------------

pub type tth_round_state_t = struct {
    int mode
    int threshold
    int phase
    int period
}

fn tth_round_state_default():tth_round_state_t {
    return tth_round_state_t{mode: TTH_ROUND_GRID, threshold: 0, phase: 0, period: 64}
}

fn tth_round_state_t.round(self, int distance):int {
    var round_bias = cff_wrap(self.threshold - self.phase)
    var neg = cff_wrap(-distance)
    var m = self.mode
    if m == TTH_ROUND_HALF_GRID {
        if distance >= 0 {
            var r = cff_wrap(tth_floor(distance) + 32)
            if r < 0 { r = 0 }
            return r
        }
        var r = cff_wrap(-cff_wrap(tth_floor(neg) + 32))
        if r > 0 { r = 0 }
        return r
    }
    if m == TTH_ROUND_GRID {
        if distance >= 0 {
            var r = tth_round(distance)
            if r < 0 { r = 0 }
            return r
        }
        var r = cff_wrap(-tth_round(neg))
        if r > 0 { r = 0 }
        return r
    }
    if m == TTH_ROUND_DOUBLE_GRID {
        if distance >= 0 {
            var r = tth_round_pad(distance, 32)
            if r < 0 { r = 0 }
            return r
        }
        var r = cff_wrap(-tth_round_pad(neg, 32))
        if r > 0 { r = 0 }
        return r
    }
    if m == TTH_ROUND_DOWN {
        if distance >= 0 {
            var r = tth_floor(distance)
            if r < 0 { r = 0 }
            return r
        }
        var r = cff_wrap(-tth_floor(neg))
        if r > 0 { r = 0 }
        return r
    }
    if m == TTH_ROUND_UP {
        if distance >= 0 {
            var r = tth_ceil(distance)
            if r < 0 { r = 0 }
            return r
        }
        var r = cff_wrap(-tth_ceil(neg))
        if r > 0 { r = 0 }
        return r
    }
    if m == TTH_ROUND_SUPER {
        if distance >= 0 {
            var val = cff_wrap((cff_wrap(distance + round_bias) & cff_wrap(-self.period)) + self.phase)
            if val < 0 { return self.phase }
            return val
        }
        var val = cff_wrap(cff_wrap(-(cff_wrap(round_bias - distance) & cff_wrap(-self.period))) - self.phase)
        if val > 0 { return cff_wrap(-self.phase) }
        return val
    }
    if m == TTH_ROUND_SUPER45 {
        if self.period == 0 { return distance }
        if distance >= 0 {
            var val = cff_wrap(cff_wrap(cff_wrap(distance + round_bias) / self.period * self.period) + self.phase)
            if val < 0 { return self.phase }
            return val
        }
        var val = cff_wrap(cff_wrap(-cff_wrap(cff_wrap(round_bias - distance) / self.period * self.period)) - self.phase)
        if val > 0 { return cff_wrap(-self.phase) }
        return val
    }
    return distance
}

// ---------------------------------------------------------------------------
// outline::Target, cleartype.rs
// ---------------------------------------------------------------------------

// SmoothMode of a smooth target.
pub const TTH_SMOOTH_NORMAL = 0
pub const TTH_SMOOTH_LIGHT = 1
pub const TTH_SMOOTH_LCD = 2
pub const TTH_SMOOTH_VERTICAL_LCD = 3

pub type tth_target_t = struct {
    bool mono
    int mode
    bool symmetric_rendering
    bool preserve_linear_metrics
}

fn tth_target_t.is_smooth(self):bool { return !self.mono }
fn tth_target_t.is_grayscale_cleartype(self):bool { return !self.mono && (self.mode == TTH_SMOOTH_NORMAL || self.mode == TTH_SMOOTH_LIGHT) }
fn tth_target_t.is_vertical_lcd(self):bool { return !self.mono && self.mode == TTH_SMOOTH_VERTICAL_LCD }
fn tth_target_t.symmetric(self):bool { return !self.mono && self.symmetric_rendering }
fn tth_target_t.preserve_linear(self):bool { return !self.mono && self.preserve_linear_metrics }

// RasterPolicy: what the gasp table (or its absence) asks for at a size.
pub type tth_raster_policy_t = struct {
    bool symmetric_smoothing
    bool grid_fit
}

// ClearTypeState.
pub type tth_cleartype_t = struct {
    bool enhanced
    bool is_hint_reliant
    tth_raster_policy_t policy
}

fn tth_cleartype_new(bool enhanced, bool is_hint_reliant, tth_raster_policy_t policy):tth_cleartype_t {
    if !enhanced {
        return tth_cleartype_t{enhanced: false, is_hint_reliant: is_hint_reliant, policy: tth_raster_policy_t{symmetric_smoothing: true, grid_fit: true}}
    }
    return tth_cleartype_t{enhanced: true, is_hint_reliant: is_hint_reliant, policy: policy}
}

fn tth_cleartype_t.is_native_enhanced(self):bool { return self.enhanced && !self.is_hint_reliant }
fn tth_cleartype_t.symmetric_smoothing(self):bool { return !self.enhanced || self.policy.symmetric_smoothing }

// ---------------------------------------------------------------------------
// graphics.rs: the state kept between programs (RetainedGraphicsState).
// ---------------------------------------------------------------------------

pub type tth_retained_t = struct {
    bool auto_flip
    int control_value_cutin
    int delta_base
    int delta_shift
    int instruct_control
    int min_distance
    int single_width_cutin
    int single_width
    tth_target_t target
    int scale
    int ppem
    bool is_rotated
    bool is_stretched
}

fn tth_retained_new(int scale, int ppem, tth_target_t target):tth_retained_t {
    return tth_retained_t{auto_flip: true, control_value_cutin: 68, delta_base: 9, delta_shift: 3, min_distance: 64, target: target, scale: scale, ppem: ppem}
}

// ---------------------------------------------------------------------------
// zone.rs
// ---------------------------------------------------------------------------

// A zone's points: `unscaled` in font units (empty for the twilight zone), `original` before
// hinting and `points` as hinting leaves them, all in 26.6.
pub type tth_zone_t = struct {
    vec<tth_point_t> unscaled
    vec<tth_point_t> original
    vec<tth_point_t> points
    vec<u8> flags
    vec<int> contours
}

fn tth_zone_t.has(*self, int i):bool { return i >= 0 && i < self.points.len() }
fn tth_zone_t.has_original(*self, int i):bool { return i >= 0 && i < self.original.len() }

fn tth_zone_t.unscaled_at(*self, int i):tth_point_t {
    if i < 0 || i >= self.unscaled.len() { return tth_point_t{} }
    return self.unscaled[i]
}

fn tth_axis_marker(int axis):int {
    if axis == TTH_X { return TTH_TOUCHED_X }
    if axis == TTH_Y { return TTH_TOUCHED_Y }
    return TTH_TOUCHED
}

fn tth_zone_t.touch(*self, int i, int axis):bool {
    if i < 0 || i >= self.flags.len() { return false }
    self.flags[i] = ((self.flags[i] as int) | tth_axis_marker(axis)) as u8
    return true
}

fn tth_zone_t.untouch(*self, int i, int axis):bool {
    if i < 0 || i >= self.flags.len() { return false }
    self.flags[i] = ((self.flags[i] as int) & ~tth_axis_marker(axis)) as u8
    return true
}

fn tth_zone_t.is_touched(*self, int i, int axis):bool {
    return ((self.flags[i] as int) & tth_axis_marker(axis)) != 0
}

fn tth_zone_t.coord(*self, int i, int axis):int {
    if axis == TTH_X { return self.points[i].x }
    return self.points[i].y
}

fn tth_zone_t.set_coord(*self, int i, int axis, int v) {
    if axis == TTH_X { self.points[i].x = cff_wrap(v) } else { self.points[i].y = cff_wrap(v) }
}

fn tth_zone_t.original_coord(*self, int i, int axis):int {
    if axis == TTH_X { return self.original[i].x }
    return self.original[i].y
}

fn tth_zone_t.unscaled_coord(*self, int i, int axis):int {
    var p = self.unscaled_at(i)
    if axis == TTH_X { return p.x }
    return p.y
}

// Zone::iup: interpolates the untouched points of each contour along `axis`. Returns false on
// a bad contour or point.
fn tth_zone_t.iup(*self, int axis):bool {
    var point = 0
    var i = 0
    for i < self.contours.len() {
        var end_point = self.contours[i]
        var first_point = point
        if end_point >= self.points.len() {
            end_point = self.points.len() - 1
            if end_point < 0 { end_point = 0 }
        }
        for point <= end_point {
            if point >= self.flags.len() { return false }
            if self.is_touched(point, axis) { break }
            point += 1
        }
        if point <= end_point {
            var first_touched = point
            var cur_touched = point
            point += 1
            for point <= end_point {
                if point >= self.flags.len() { return false }
                if self.is_touched(point, axis) {
                    if !self.iup_interpolate(axis, cur_touched + 1, point - 1, cur_touched, point) { return false }
                    cur_touched = point
                }
                point += 1
            }
            if cur_touched == first_touched {
                if !self.iup_shift(axis, first_point, end_point, cur_touched) { return false }
            } else {
                if !self.iup_interpolate(axis, cur_touched + 1, end_point, cur_touched, first_touched) { return false }
                if first_touched > 0 {
                    if !self.iup_interpolate(axis, first_point, first_touched - 1, cur_touched, first_touched) { return false }
                }
            }
        }
        i += 1
    }
    return true
}

fn tth_zone_t.iup_shift(*self, int axis, int p1, int p2, int p):bool {
    if p1 > p2 || p1 > p || p > p2 { return true }
    if !self.has(p) || !self.has_original(p) { return false }
    var delta = cff_wrap(self.coord(p, axis) - self.original_coord(p, axis))
    if delta == 0 { return true }
    if p2 >= self.points.len() { return false }
    var i = p1
    for i <= p2 {
        if i != p { self.set_coord(i, axis, self.coord(i, axis) + delta) }
        i += 1
    }
    return true
}

fn tth_zone_t.iup_interpolate(*self, int axis, int p1, int p2, int ref1_in, int ref2_in):bool {
    if p1 > p2 { return true }
    var max_points = self.points.len()
    if ref1_in >= max_points || ref2_in >= max_points { return true }
    var ref1 = ref1_in
    var ref2 = ref2_in
    var orus1 = self.unscaled_coord(ref1, axis)
    var orus2 = self.unscaled_coord(ref2, axis)
    if orus1 > orus2 {
        var t = orus1
        orus1 = orus2
        orus2 = t
        var r = ref1
        ref1 = ref2
        ref2 = r
    }
    if !self.has_original(ref1) || !self.has_original(ref2) { return false }
    var org1 = self.original_coord(ref1, axis)
    var org2 = self.original_coord(ref2, axis)
    var cur1 = self.coord(ref1, axis)
    var cur2 = self.coord(ref2, axis)
    var delta1 = cff_wrap(cur1 - org1)
    var delta2 = cff_wrap(cur2 - org2)
    if p2 >= self.original.len() || p2 >= self.unscaled.len() || p2 >= self.points.len() { return false }
    var i = p1
    if cur1 == cur2 || orus1 == orus2 {
        for i <= p2 {
            var a = self.original_coord(i, axis)
            if a <= org1 {
                self.set_coord(i, axis, a + delta1)
            } else if a >= org2 {
                self.set_coord(i, axis, a + delta2)
            } else {
                self.set_coord(i, axis, cur1)
            }
            i += 1
        }
        return true
    }
    var scale = tth_div(cff_wrap(cur2 - cur1), cff_wrap(orus2 - orus1))
    for i <= p2 {
        var a = self.original_coord(i, axis)
        if a <= org1 {
            self.set_coord(i, axis, a + delta1)
        } else if a >= org2 {
            self.set_coord(i, axis, a + delta2)
        } else {
            self.set_coord(i, axis, cur1 + tth_mul(cff_wrap(self.unscaled_coord(i, axis) - orus1), scale))
        }
        i += 1
    }
    return true
}

// ---------------------------------------------------------------------------
// cow_slice.rs: the control value table and storage of a glyph program are the instance's until
// the program writes one.
// ---------------------------------------------------------------------------

pub type tth_cow_t = struct {
    vec<int> data
    vec<int> data_mut
    bool use_mut
}

fn tth_cow_t.len(*self):int {
    if self.use_mut { return self.data_mut.len() }
    return self.data.len()
}

fn tth_cow_t.has(*self, int i):bool { return i >= 0 && i < self.len() }

// The address of the first value.
fn tth_cow_t.at(*self):int {
    if self.use_mut { return &self.data_mut[0] as anyptr as int }
    return &self.data[0] as anyptr as int
}

fn tth_cow_t.get(*self, int i):int {
    if self.use_mut { return self.data_mut[i] }
    return self.data[i]
}

fn tth_cow_t.set(*self, int i, int v):bool {
    if !self.use_mut {
        var k = 0
        for k < self.data.len() {
            self.data_mut[k] = self.data[k]
            k += 1
        }
        self.use_mut = true
    }
    if i < 0 || i >= self.data_mut.len() { return false }
    self.data_mut[i] = cff_wrap(v)
    return true
}

// ---------------------------------------------------------------------------
// definition.rs
// ---------------------------------------------------------------------------

pub type tth_def_t = struct {
    int start
    int end
    int key
    int program
    bool active
}

// DefinitionMap::allocate: the slot for `key`, cleared. Returns -1 when every slot is taken.
fn tth_def_allocate(vec<tth_def_t> defs, int key):int {
    var ix = -1
    if key >= 0 && key < defs.len() && (!defs[key].active || defs[key].key == key) {
        ix = key
    } else {
        var last_inactive = -1
        var i = defs.len() - 1
        for i >= 0 {
            if defs[i].active {
                if defs[i].key == key {
                    last_inactive = i
                    break
                }
            } else if last_inactive < 0 {
                last_inactive = i
            }
            i -= 1
        }
        ix = last_inactive
    }
    if ix < 0 { return -1 }
    defs[ix] = tth_def_t{start: 0, end: 0, key: key, program: TTH_FONT, active: true}
    return ix
}

// DefinitionMap::get: the slot of `key`, or -1.
fn tth_def_get(vec<tth_def_t> defs, int key):int {
    if key >= 0 && key < defs.len() && defs[key].active && defs[key].key == key { return key }
    var i = defs.len() - 1
    for i >= 0 {
        if defs[i].active && defs[i].key == key { return i }
        i -= 1
    }
    return -1
}

fn tth_def_reset(vec<tth_def_t> defs) {
    var i = 0
    for i < defs.len() {
        defs[i] = tth_def_t{}
        i += 1
    }
}

// call_stack.rs CallRecord.
pub type tth_call_t = struct {
    int caller_program
    int return_pc
    int current_count
    tth_def_t definition
}
