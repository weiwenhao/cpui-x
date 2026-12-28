mod render

import allocator as ac

// skrifa 0.50's outline/autohint/metrics/mod.rs: the unscaled and scaled
// metrics of a style, Scale and its flags, and the fixed point helpers.

// MAX_WIDTHS.
pub const AH_MAX_WIDTHS = 16

// Dimension.
pub const AH_DIM_HORIZONTAL = 0
pub const AH_DIM_VERTICAL = 1

// ScaleFlags.
pub const AH_SCALE_HORIZONTAL_SNAP = 1
pub const AH_SCALE_VERTICAL_SNAP = 2
pub const AH_SCALE_STEM_ADJUST = 4
pub const AH_SCALE_MONO = 8
pub const AH_SCALE_NO_HORIZONTAL = 16
pub const AH_SCALE_NO_VERTICAL = 32
pub const AH_SCALE_NO_ADVANCE = 64

// ScriptGroup.
pub const AH_GROUP_DEFAULT = 0
pub const AH_GROUP_CJK = 1
pub const AH_GROUP_INDIC = 2

pub type ah_width_metrics_t = struct {
    int edge_distance_threshold
    int standard_width
    bool is_extra_light
}

pub type ah_scaled_width_t = struct {
    int scaled
    int fitted
}

// UnscaledBlue.
pub type ah_blue_t = struct {
    int position
    int overshoot
    int ascender
    int descender
    int zones
}

// ScaledBlue.
pub type ah_scaled_blue_t = struct {
    ah_scaled_width_t position
    ah_scaled_width_t overshoot
    int zones
    bool is_active
}

pub type ah_unscaled_axis_t = struct {
    int dim
    vec<int> widths
    ah_width_metrics_t width_metrics
    vec<ah_blue_t> blues
}

pub type ah_scaled_axis_t = struct {
    int dim
    int scale
    int delta
    vec<ah_scaled_width_t> widths
    ah_width_metrics_t width_metrics
    vec<ah_scaled_blue_t> blues
}

pub type ah_style_metrics_t = struct {
    int class_ix
    bool digits_have_same_width
    ah_unscaled_axis_t h
    ah_unscaled_axis_t v
}

pub type ah_scaled_style_metrics_t = struct {
    ah_scale_t scale
    ah_scaled_axis_t h
    ah_scaled_axis_t v
}

pub type ah_scale_t = struct {
    int flags
    int x_scale
    int y_scale
    int x_delta
    int y_delta
    f32 size
    int units_per_em
}

pub fn ah_unscaled_axis_new(int dim):ah_unscaled_axis_t {
    return ah_unscaled_axis_t{dim: dim, widths: vec<int>.alloc(&ac.heap, 0, 0), blues: vec<ah_blue_t>.alloc(&ac.heap, ah_blue_t{}, 0)}
}

pub fn ah_unscaled_axis_t.release(*self) {
    self.widths.deinit()
    self.blues.deinit()
}

pub fn ah_unscaled_axis_t.max_width(*self):(bool, int) {
    if self.widths.len() == 0 { return (false, 0) }
    return (true, self.widths[self.widths.len() - 1])
}

fn ah_scaled_axis_new(int dim):ah_scaled_axis_t {
    return ah_scaled_axis_t{dim: dim, widths: vec<ah_scaled_width_t>.alloc(&ac.heap, ah_scaled_width_t{}, 0), blues: vec<ah_scaled_blue_t>.alloc(&ac.heap, ah_scaled_blue_t{}, 0)}
}

pub fn ah_scaled_axis_t.release(*self) {
    self.widths.deinit()
    self.blues.deinit()
}

pub fn ah_style_metrics_t.release(*self) {
    self.h.release()
    self.v.release()
}

pub fn ah_style_metrics_t.axis(*self, int dim):ptr<ah_unscaled_axis_t> {
    if dim == AH_DIM_HORIZONTAL { return &self.h }
    return &self.v
}

pub fn ah_scaled_style_metrics_t.release(*self) {
    self.h.release()
    self.v.release()
}

pub fn ah_scaled_style_metrics_t.axis(*self, int dim):ptr<ah_scaled_axis_t> {
    if dim == AH_DIM_HORIZONTAL { return &self.h }
    return &self.v
}

// UnscaledStyleMetrics::style_class().script.
pub fn ah_style_metrics_t.script(*self):int { return ah_style_script[self.class_ix] as int }

// Scale::new.
pub fn ah_scale_new(f32 size, int units_per_em, bool is_italic, tth_target_t target, int group):ah_scale_t {
    var scale = cff_div((size * (64.0 as f32)) as int, units_per_em)
    var flags = 0
    var is_mono = target.mono
    var is_lcd = !target.mono && target.mode == TTH_SMOOTH_LCD
    var is_vertical_lcd = !target.mono && target.mode == TTH_SMOOTH_VERTICAL_LCD
    var is_light = (!target.mono && target.mode == TTH_SMOOTH_LIGHT) || (!target.mono && target.preserve_linear_metrics)
    if is_mono || is_lcd { flags = flags | AH_SCALE_HORIZONTAL_SNAP }
    if is_mono || is_vertical_lcd { flags = flags | AH_SCALE_VERTICAL_SNAP }
    if !(is_lcd || is_light) { flags = flags | AH_SCALE_STEM_ADJUST }
    if is_mono { flags = flags | AH_SCALE_MONO }
    if group == AH_GROUP_DEFAULT {
        if is_lcd || is_light || is_italic { flags = flags | AH_SCALE_NO_HORIZONTAL }
    } else {
        flags = flags | AH_SCALE_NO_ADVANCE
    }
    return ah_scale_t{x_scale: scale, y_scale: scale, size: size, units_per_em: units_per_em, flags: flags}
}

// sort_and_quantize_widths.
pub fn ah_sort_and_quantize_widths(ptr<vec<int>> widths_ptr, int threshold) {
    var table = *widths_ptr
    var len = table.len()
    if len <= 1 { return }
    // sort_unstable: insertion sort (the widths number at most MAX_WIDTHS).
    var i = 1
    for i < len {
        var x = table[i]
        var j = i
        for j > 0 && table[j - 1] > x {
            table[j] = table[j - 1]
            j -= 1
        }
        table[j] = x
        i += 1
    }
    var cur_ix = 0
    var cur_val = table[cur_ix]
    var last_ix = len - 1
    var ix = 1
    for ix < len {
        if (table[ix] - cur_val) > threshold || ix == last_ix {
            var sum = 0
            if (table[ix] - cur_val <= threshold) && ix == last_ix { ix += 1 }
            var k = cur_ix
            for k < ix {
                sum += table[k]
                table[k] = 0
                k += 1
            }
            table[cur_ix] = sum / ix
            if ix < last_ix {
                cur_ix = ix + 1
                cur_val = table[cur_ix]
            }
        }
        ix += 1
    }
    cur_ix = 1
    ix = 1
    for ix < len {
        if table[ix] != 0 {
            table[cur_ix] = table[ix]
            cur_ix += 1
        }
        ix += 1
    }
    frame_vec_truncate_ot(widths_ptr, cur_ix)
}

pub fn ah_fixed_mul(int a, int b):int { return cff_mul(a, b) }
pub fn ah_fixed_div(int a, int b):int { return cff_div(a, b) }
pub fn ah_fixed_mul_div(int a, int b, int c):int { return cff_mul_div(a, b, c) }
pub fn ah_pix_round(int a):int { return cff_wrap(a + 32) & -64 }
pub fn ah_pix_floor(int a):int { return a & -64 }

// derived_constant (autohint/mod.rs).
pub fn ah_derived_constant(int units_per_em, int value):int { return cff_wrap(value * units_per_em) / 2048 }
