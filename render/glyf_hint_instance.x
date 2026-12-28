mod render

import allocator as ac

// The interpreter configured for one font at one size: skrifa 0.50's hint/instance.rs, the
// tables it reads (HintTables, scaler/truetype.rs hint_tables) and the gasp policy
// (cleartype.rs RasterPolicy::resolve).

// HintTables: the font's programs, its control values and the limits maxp sets.
pub type tth_tables_t = struct {
    anyptr fpgm
    int fpgm_len
    anyptr prep
    int prep_len
    // The control value table: its offset in the font and its count of FWORDs.
    int cvt_at
    int cvt_count
    int cvar_at
    int cvar_len
    int max_function_defs
    int max_instruction_defs
    int max_twilight_points
    int max_stack_elements
    int max_storage
    int max_size_of_instructions
    int axis_count
}

// A table of `f` by tag: its offset and length, (0, 0) without it.
pub fn font_sfnt_table_at(font_sfnt_t f, string tag):(int, int) {
    if !f.ok { return (0, 0) }
    var i = 0
    for i < f.num_tables {
        var rec = f.face_offset + 12 + 16 * i
        if font_sfnt_tag_is(f.data, f.len, rec, tag) {
            var off = font_sfnt_u32(f.data, f.len, rec + 8)
            var len = font_sfnt_u32(f.data, f.len, rec + 12)
            if off < 0 || len < 0 || off + len > f.len { return (0, 0) }
            return (off, len)
        }
        i += 1
    }
    return (0, 0)
}

fn tth_maxp_field(font_sfnt_t f, int at):int {
    if f.maxp_off <= 0 || font_sfnt_u32(f.data, f.len, f.maxp_off) != 0x00010000 { return 0 }
    var v = font_sfnt_u16(f.data, f.len, f.maxp_off + at)
    if v < 0 { return 0 }
    return v
}

pub fn tth_tables_of(font_sfnt_t f):tth_tables_t {
    var t = tth_tables_t{}
    var fpgm = font_sfnt_table_at(f, 'fpgm')
    if fpgm[1] > 0 {
        t.fpgm = (f.data as int + fpgm[0]) as anyptr
        t.fpgm_len = fpgm[1]
    }
    var prep = font_sfnt_table_at(f, 'prep')
    if prep[1] > 0 {
        t.prep = (f.data as int + prep[0]) as anyptr
        t.prep_len = prep[1]
    }
    var cvt = font_sfnt_table_at(f, 'cvt ')
    t.cvt_at = cvt[0]
    t.cvt_count = cvt[1] / 2
    var cvar = font_sfnt_table_at(f, 'cvar')
    t.cvar_at = cvar[0]
    t.cvar_len = cvar[1]
    t.max_function_defs = tth_maxp_field(f, 20)
    t.max_instruction_defs = tth_maxp_field(f, 22)
    // Four more for the phantom points, and thirty two more stack entries for buggy fonts, as
    // FreeType reserves.
    t.max_twilight_points = tth_maxp_field(f, 16) + 4
    if t.max_twilight_points > 0xFFFF { t.max_twilight_points = 0xFFFF }
    t.max_stack_elements = tth_maxp_field(f, 24) + 32
    if t.max_stack_elements > 0xFFFF { t.max_stack_elements = 0xFFFF }
    t.max_storage = tth_maxp_field(f, 18)
    t.max_size_of_instructions = tth_maxp_field(f, 26)
    t.axis_count = font_var_axis_count(f)
    return t
}

// prefer_interpreter: whether FreeType would run the interpreter rather than the automatic
// hinter: glyph instructions, or a font or control value program.
pub fn tth_prefer_interpreter(font_sfnt_t f):bool {
    var t = tth_tables_of(f)
    return !(t.max_size_of_instructions == 0 && t.fpgm_len == 0 && t.prep_len == 0)
}

// RasterPolicy::resolve: version 1 gasp ranges choose symmetric smoothing and grid fitting at
// `ppem`; without them, glyph instructions decide.
pub fn tth_raster_policy(font_sfnt_t f, int ppem):tth_raster_policy_t {
    var has_glyph_instructions = tth_maxp_field(f, 26) != 0
    var policy = tth_raster_policy_t{symmetric_smoothing: !has_glyph_instructions || ppem > 20, grid_fit: has_glyph_instructions}
    var gasp = font_sfnt_table_at(f, 'gasp')
    if gasp[1] >= 4 {
        var at = gasp[0]
        var version = font_sfnt_u16(f.data, f.len, at)
        var count = font_sfnt_u16(f.data, f.len, at + 2)
        if version >= 1 && count > 0 && 4 + count * 4 <= gasp[1] {
            var i = 0
            for i < count {
                var max = font_sfnt_u16(f.data, f.len, at + 4 + 4 * i)
                var behavior = font_sfnt_u16(f.data, f.len, at + 6 + 4 * i)
                if ppem <= max {
                    policy.symmetric_smoothing = (behavior & 0x8) != 0
                    policy.grid_fit = (behavior & 0x4) != 0
                    break
                }
                i += 1
            }
        }
    }
    return policy
}

// Cvar::deltas: the 16.16 delta of each control value at `coords`.
fn tth_cvar_deltas(font_sfnt_t f, tth_tables_t t, font_coords_t coords, vec<int> deltas) {
    var c = t.cvar_at
    if c <= 0 || t.cvar_len < 8 { return }
    var end = c + t.cvar_len
    var axes = t.axis_count
    var count_word = fv_u16(f, c + 4)
    var tuples = count_word & 0x0FFF
    var data = c + fv_u16(f, c + 6)
    var header = c + 8
    var shared_points = vec<int>.alloc(&ac.heap, 0, 0)
    var has_shared = (count_word & 0x8000) != 0
    var shared_n = 0
    if has_shared {
        var sp = fv_packed_points(f, data, &shared_points)
        shared_n = sp[0]
        data = sp[1]
    }
    var own = vec<int>.alloc(&ac.heap, 0, 0)
    var values = vec<int>.alloc(&ac.heap, 0, 0)
    var k = 0
    for k < tuples {
        k += 1
        if header + 4 > end { break }
        var size = fv_u16(f, header)
        var index = fv_u16(f, header + 2)
        var hlen = 4
        var peak_at = -1
        if (index & 0x8000) != 0 {
            peak_at = header + 4
            hlen += axes * 2
        }
        var start_at = -1
        var end_at = -1
        if (index & 0x4000) != 0 {
            start_at = header + hlen
            end_at = start_at + axes * 2
            hlen += axes * 4
        }
        var body = data
        data += size
        header += hlen
        // A cvar tuple has no shared peaks to name.
        if peak_at < 0 { continue }
        var scalar = fv_tuple_scalar(f, axes, peak_at, start_at, end_at, coords)
        if scalar == 0 { continue }
        var at = body
        var listed = shared_points
        var listed_n = shared_n
        if (index & 0x2000) != 0 {
            own.deinit()
            own = vec<int>.alloc(&ac.heap, 0, 0)
            var pp = fv_packed_points(f, body, &own)
            listed = own
            listed_n = pp[0]
            at = pp[1]
        }
        values.deinit()
        values = vec<int>.alloc(&ac.heap, 0, 0)
        if listed_n == 0 {
            tth_packed_deltas_until(f, at, body + size, &values)
            var i = 0
            for i < values.len() {
                if i < deltas.len() { deltas[i] = cff_wrap(deltas[i] + cff_mul(values[i] << 16, scalar)) }
                i += 1
            }
        } else {
            fv_packed_deltas(f, at, listed.len(), &values)
            var i = 0
            for i < listed.len() && i < values.len() {
                var ix = listed[i]
                if ix >= 0 && ix < deltas.len() { deltas[ix] = cff_wrap(deltas[ix] + cff_mul(values[i] << 16, scalar)) }
                i += 1
            }
        }
    }
    shared_points.deinit()
    own.deinit()
    values.deinit()
}

// PackedDeltas::consume_all: every packed delta from `at` to `end`.
fn tth_packed_deltas_until(font_sfnt_t f, int at, int end, ptr<vec<int>> out) {
    var pos = at
    for pos < end {
        var control = font_sfnt_u8(f.data, f.len, pos)
        if control < 0 { return }
        pos += 1
        var run = (control & 0x3F) + 1
        var size = 1
        if (control & 0xC0) == 0x80 { size = 0 }
        if (control & 0xC0) == 0x40 { size = 2 }
        if (control & 0xC0) == 0xC0 { size = 4 }
        if pos + run * size > end { return }
        var r = 0
        for r < run {
            var v = 0
            if size == 1 { v = fv_i8(f, pos) }
            if size == 2 { v = fv_i16(f, pos) }
            if size == 4 { v = fv_i32(f, pos) }
            pos += size
            (*out).push(v)
            r += 1
        }
    }
}

// HintInstance: the definitions, control values, storage, twilight zone and graphics state the
// font and control value programs leave for each glyph program.
pub type tth_instance_t = struct {
    vec<tth_def_t> functions
    vec<tth_def_t> instructions
    vec<int> cvt
    vec<int> storage
    tth_retained_t graphics
    vec<tth_point_t> twilight_scaled
    vec<tth_point_t> twilight_original_scaled
    vec<u8> twilight_flags
    int axis_count
    int max_stack
    tth_cleartype_t cleartype
}

pub fn tth_instance_t.release(*self) {
    self.functions.deinit()
    self.instructions.deinit()
    self.cvt.deinit()
    self.storage.deinit()
    self.twilight_scaled.deinit()
    self.twilight_original_scaled.deinit()
    self.twilight_flags.deinit()
}

// HintInstance::setup: fresh definitions, the control values scaled (varied by cvar), cleared
// storage and twilight zone.
fn tth_instance_t.setup(*self, font_sfnt_t f, tth_tables_t t, int scale, font_coords_t coords) {
    self.release()
    self.functions = vec<tth_def_t>.alloc(&ac.heap, tth_def_t{}, t.max_function_defs)
    self.instructions = vec<tth_def_t>.alloc(&ac.heap, tth_def_t{}, t.max_instruction_defs)
    self.cvt = vec<int>.alloc(&ac.heap, 0, t.cvt_count)
    if t.cvar_at > 0 {
        tth_cvar_deltas(f, t, coords, self.cvt)
        var i = 0
        for i < t.cvt_count {
            var delta = cff_wrap(self.cvt[i] + 0x200) >> 10
            self.cvt[i] = cff_wrap(fv_i16(f, t.cvt_at + 2 * i) * 64 + delta)
            i += 1
        }
    } else {
        var i = 0
        for i < t.cvt_count {
            self.cvt[i] = fv_i16(f, t.cvt_at + 2 * i) * 64
            i += 1
        }
    }
    var s = scale >> 6
    var i = 0
    for i < self.cvt.len() {
        self.cvt[i] = cff_mul(self.cvt[i], s)
        i += 1
    }
    self.storage = vec<int>.alloc(&ac.heap, 0, t.max_storage)
    self.twilight_scaled = vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, t.max_twilight_points)
    self.twilight_original_scaled = vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, t.max_twilight_points)
    self.twilight_flags = vec<u8>.alloc(&ac.heap, 0 as u8, t.max_twilight_points)
    self.axis_count = t.axis_count
    self.max_stack = t.max_stack_elements
    self.graphics = tth_retained_t{auto_flip: true, control_value_cutin: 68, delta_base: 9, delta_shift: 3, min_distance: 64}
}

// HintInstance::reconfigure: runs the font and control value programs at `scale` (16.16) and
// `ppem`. Returns false when either fails.
pub fn tth_instance_t.reconfigure(*self, font_sfnt_t f, tth_tables_t t, int scale, int ppem, tth_target_t target, font_coords_t coords, tth_cleartype_t cleartype):bool {
    self.setup(f, t, scale, coords)
    self.cleartype = cleartype
    var e = tth_engine_new(t.cvt_count, 0)
    e.code0 = t.fpgm
    e.len0 = t.fpgm_len
    e.code1 = t.prep
    e.len1 = t.prep_len
    e.gs = tth_retained_new(scale, ppem, target)
    var tw_contours = vec<int>.alloc(&ac.heap, self.twilight_scaled.len(), 1)
    e.twilight = tth_zone_t{
        unscaled: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, 0),
        original: self.twilight_original_scaled,
        points: self.twilight_scaled,
        flags: self.twilight_flags,
        contours: tw_contours,
    }
    var empty_points = vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, 0)
    var empty_flags = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var empty_contours = vec<int>.alloc(&ac.heap, 0, 0)
    e.glyph = tth_zone_t{unscaled: empty_points, original: empty_points, points: empty_points, flags: empty_flags, contours: empty_contours}
    e.stack = vec<int>.alloc(&ac.heap, 0, self.max_stack)
    e.functions = self.functions
    e.instructions = self.instructions
    e.defs_mut = true
    e.cvt = tth_cow_t{data_mut: self.cvt, use_mut: true}
    e.storage = tth_cow_t{data_mut: self.storage, use_mut: true}
    e.axis_count = self.axis_count
    e.coords = coords
    e.cleartype = cleartype
    var ok = e.run_program(TTH_FONT, false)
    if ok { ok = e.run_program(TTH_CONTROL_VALUE, false) }
    if ok { self.graphics = e.gs }
    e.stack.deinit()
    e.calls.deinit()
    e.twilight.unscaled.deinit()
    tw_contours.deinit()
    empty_points.deinit()
    empty_flags.deinit()
    empty_contours.deinit()
    return ok
}

pub fn tth_instance_t.is_disabled_by_program(*self):bool { return (self.graphics.instruct_control & 1) != 0 }

pub fn tth_instance_t.is_enabled(*self):bool {
    if self.is_disabled_by_program() { return false }
    if self.cleartype.is_native_enhanced() && self.graphics.target.is_smooth() && !self.cleartype.policy.grid_fit { return false }
    return true
}

pub fn tth_instance_t.round_composite_x_offset(*self):bool {
    return self.cleartype.enhanced && (!self.graphics.target.is_smooth() || self.cleartype.is_hint_reliant)
}

pub fn tth_instance_t.backward_compatibility(*self):bool {
    if self.cleartype.is_hint_reliant { return false }
    if self.graphics.target.preserve_linear() { return true }
    if self.graphics.target.is_smooth() { return (self.graphics.instruct_control & 4) == 0 }
    return false
}

// The working memory of a glyph program beyond its outline (scaler/truetype.rs HintScratch),
// kept with the hinter and reused.
pub type tth_scratch_t = struct {
    vec<int> stack
    vec<int> cvt
    vec<int> storage
    vec<tth_point_t> twilight_scaled
    vec<tth_point_t> twilight_original_scaled
    vec<u8> twilight_flags
    vec<int> twilight_contours
}

pub fn tth_scratch_t.release(*self) {
    self.stack.deinit()
    self.cvt.deinit()
    self.storage.deinit()
    self.twilight_scaled.deinit()
    self.twilight_original_scaled.deinit()
    self.twilight_flags.deinit()
    self.twilight_contours.deinit()
}

pub fn tth_scratch_for(ptr<tth_instance_t> instance):tth_scratch_t {
    return tth_scratch_t{
        stack: vec<int>.alloc(&ac.heap, 0, instance.max_stack),
        cvt: vec<int>.alloc(&ac.heap, 0, instance.cvt.len()),
        storage: vec<int>.alloc(&ac.heap, 0, instance.storage.len()),
        twilight_scaled: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, instance.twilight_scaled.len()),
        twilight_original_scaled: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, instance.twilight_scaled.len()),
        twilight_flags: vec<u8>.alloc(&ac.heap, 0 as u8, instance.twilight_scaled.len()),
        twilight_contours: vec<int>.alloc(&ac.heap, instance.twilight_scaled.len(), 1),
    }
}

// HintInstance::hint: runs the glyph program of `glyph` over its zone. `phantom` takes the
// hinted phantom points outside backward compatibility mode. Returns false only for a failing
// program when pedantic.
pub fn tth_instance_t.hint(*self, tth_tables_t t, ptr<tth_scratch_t> scratch, tth_zone_t glyph, anyptr bytecode, int bytecode_len, bool is_composite, font_coords_t coords, bool is_pedantic, ptr<[int; 8]> phantom):bool {
    var k = 0
    for k < self.twilight_scaled.len() {
        scratch.twilight_original_scaled[k] = self.twilight_original_scaled[k]
        scratch.twilight_scaled[k] = self.twilight_scaled[k]
        scratch.twilight_flags[k] = self.twilight_flags[k]
        k += 1
    }
    var e = tth_engine_new(t.cvt_count, glyph.points.len())
    e.code0 = t.fpgm
    e.len0 = t.fpgm_len
    e.code1 = t.prep
    e.len1 = t.prep_len
    e.code2 = bytecode
    e.len2 = bytecode_len
    e.gs = self.graphics
    e.twilight = tth_zone_t{
        unscaled: vec<tth_point_t>.alloc(&ac.heap, tth_point_t{}, 0),
        original: scratch.twilight_original_scaled,
        points: scratch.twilight_scaled,
        flags: scratch.twilight_flags,
        contours: scratch.twilight_contours,
    }
    e.glyph = glyph
    e.is_composite = is_composite
    e.stack = scratch.stack
    e.functions = self.functions
    e.instructions = self.instructions
    e.defs_mut = false
    e.cvt = tth_cow_t{data: self.cvt, data_mut: scratch.cvt}
    e.storage = tth_cow_t{data: self.storage, data_mut: scratch.storage}
    e.axis_count = self.axis_count
    e.coords = coords
    e.cleartype = self.cleartype
    var ok = e.run_program(TTH_GLYPH, is_pedantic)
    e.calls.deinit()
    e.twilight.unscaled.deinit()
    if !ok && is_pedantic { return false }
    if !e.backward_compatibility {
        var n = glyph.points.len()
        var i = 0
        for i < 4 {
            (*phantom)[2 * i] = glyph.points[n - 4 + i].x
            (*phantom)[2 * i + 1] = glyph.points[n - 4 + i].y
            i += 1
        }
    }
    return true
}
