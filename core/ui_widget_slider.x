mod core

import libc
import cpui.render as render

// Port of crates/cpui/src/ui/slider.rs numeric state: slider/range_slider
// bounds, stepping, keyboard nudge, pointer value snapping, range clamping,
// thumb/track paint geometry and progress bar sweep/fill rectangles.
// The generic Rust Num is represented as f64 with an integer flag.

fn ui_widget_round64(f64 v):f64 {
    if v >= 0.0 { return ((v + 0.5) as i64) as f64 }
    return ((v - 0.5) as i64) as f64
}

fn ui_widget_floor64(f64 v):f64 {
    var i = v as i64
    if (i as f64) > v { i -= 1 }
    return i as f64
}

pub fn ui_slider_bounds(bool is_integer, f64 a, f64 b):(f64, f64) {
    if is_integer {
        if a <= b { return (a, b) }
        return (b, a)
    }
    if a != a && b != b { return (0.0, 0.0) }
    if a != a { return (b, b) }
    if b != b { return (a, a) }
    if a <= b { return (a, b) }
    return (b, a)
}

pub fn ui_slider_clamp(f64 value, f64 lo, f64 hi, bool is_integer):f64 {
    if value != value { return lo }
    var v = value
    if v < lo { v = lo }
    if v > hi { v = hi }
    if is_integer { return ui_widget_round64(v) }
    return v
}

pub fn ui_slider_step_for(bool is_integer, bool has_step, f64 step):(bool, f64) {
    if has_step && step > 0.0 { return (true, step) }
    if is_integer { return (true, 1.0) }
    return (false, 0.0)
}

// Num::interpolate: snap to step multiples from lo, with the final shorter
// interval getting its own midpoint before hi.
pub fn ui_slider_interpolate(f64 lo, f64 hi, f64 at, bool is_integer, bool has_step, f64 step):f64 {
    if is_integer {
        var ilo = lo as i64
        var ihi = hi as i64
        var istep = 1
        if has_step && step >= 1.0 { istep = step as i64 }
        var span = ihi - ilo
        var raw = at * (span as f64)
        var tail = span % istep
        if raw >= (span as f64) - (tail as f64) * 0.5 { return hi }
        var k = ui_widget_round64(raw / (istep as f64))
        if k < 0.0 { k = 0.0 }
        var offset = k * (istep as f64)
        if offset > (span as f64) { offset = span as f64 }
        return (ilo as f64) + offset
    }
    var span2 = hi - lo
    var offset2 = at * span2
    if !has_step || step <= 0.0 {
        return ui_slider_clamp(lo + offset2, lo, hi, false)
    }
    var tail2 = span2 - ui_widget_floor64(span2 / step) * step
    if offset2 >= span2 - tail2 * 0.5 { return hi }
    var snapped = ui_widget_round64(offset2 / step) * step
    return ui_slider_clamp(lo + snapped, lo, hi, false)
}

// One widget key applied to a slider value. Left/Down decrease, Right/Up
// increase, Home/End jump to the bounds; other keys leave it unchanged.
pub fn ui_slider_nudge(int key, f64 value, f64 lo, f64 hi, bool is_integer, bool has_step, f64 step):f64 {
    if key == KEY_HOME { return lo }
    if key == KEY_END { return hi }
    var up = false
    if key == KEY_RIGHT || key == KEY_UP {
        up = true
    } else if key == KEY_LEFT || key == KEY_DOWN {
        up = false
    } else {
        return value
    }
    var next = value
    if has_step && step > 0.0 {
        if up { next = value + step } else { next = value - step }
    } else {
        var delta = (hi - lo) / 100.0
        if up { next = value + delta } else { next = value - delta }
    }
    return ui_slider_clamp(next, lo, hi, is_integer)
}

pub fn ui_slider_nudge_keys(vec<int> keys, f64 value, f64 lo, f64 hi, bool is_integer, bool has_step, f64 step):f64 {
    var v = value
    var i = 0
    for i < keys.len() {
        v = ui_slider_nudge(keys[i], v, lo, hi, is_integer, has_step, step)
        i += 1
    }
    return v
}

pub fn ui_slider_value_at(f32 x, render.rect_t rect, f64 lo, f64 hi, bool is_integer, bool has_step, f64 step):f64 {
    var at = ui_slider_position_at(x, rect)
    if at <= 0.0 { return lo }
    if at >= 1.0 { return hi }
    return ui_slider_interpolate(lo, hi, at as f64, is_integer, has_step, step)
}

// RangeSlider reads reversed targets in ascending order.
pub fn ui_range_slider_order(f64 low, f64 high):(f64, f64) {
    if low > high { return (high, low) }
    return (low, high)
}

// A pointer press grabs the nearer thumb; when both coincide, the pointer's
// side decides.
pub fn ui_range_slider_grab_high(f32 at, f32 low, f32 high):bool {
    var to_low = libc.fabsf(at - low)
    var to_high = libc.fabsf(high - at)
    if to_high < to_low { return true }
    if to_high == to_low && at > high { return true }
    return false
}

pub type range_slider_values_t = struct {
    f64 low
    f64 high
}

pub fn ui_range_slider_drag(bool grab_high, f64 value, f64 low, f64 high, f64 lo, f64 hi, bool is_integer):range_slider_values_t {
    if grab_high {
        return range_slider_values_t{low: low, high: ui_slider_clamp(value, low, hi, is_integer)}
    }
    return range_slider_values_t{low: ui_slider_clamp(value, lo, high, is_integer), high: high}
}

// ---------------- Paint geometry ----------------

pub fn ui_slider_track_rect(f32 w, f32 h):render.rect_t {
    return render.rect_new(0.0, (h - (6.0 as f32)) / (2.0 as f32), w, 6.0)
}

pub fn ui_slider_accent_color(theme_t t, bool disabled):render.color_t {
    if disabled { return t.border_strong }
    return t.accent
}

pub fn ui_slider_thumb_rect(f32 x, f32 h):render.rect_t {
    return render.rect_new(x - (8.0 as f32), (h - (16.0 as f32)) / (2.0 as f32), 16.0, 16.0)
}

pub fn ui_slider_halo_rect(f32 x, f32 h):render.rect_t {
    return render.rect_new(x - (11.0 as f32), (h - (16.0 as f32)) / (2.0 as f32) - (3.0 as f32), 22.0, 22.0)
}

pub fn ui_slider_core_inset(f32 hover):f32 {
    return 3.0 - hover
}

pub fn ui_slider_core_rect(f32 x, f32 h, f32 hover):render.rect_t {
    var inner = ui_slider_core_inset(hover)
    var side = (16.0 as f32) - (2.0 as f32) * inner
    return render.rect_new(x - (8.0 as f32) + inner, (h - (16.0 as f32)) / (2.0 as f32) + inner, side, side)
}

// ---------------- Progress ----------------

pub fn ui_progress_clamp_fraction(f64 fraction):f64 {
    if fraction != fraction { return 0.0 }
    var f = fraction
    if f < 0.0 { f = 0.0 }
    if f > 1.0 { f = 1.0 }
    return f
}

// The moving part while the length is unknown: 40% of the bar crossing in 1.5s.
pub fn ui_progress_sweep(f64 elapsed):(f32, f32) {
    var turns = elapsed / 1.5
    var fract = turns - ui_widget_floor64(turns)
    var start = fract * 1.4 - 0.4
    if start < 0.0 { start = 0.0 }
    var end = fract * 1.4
    if end > 1.0 { end = 1.0 }
    return (start as f32, end as f32)
}

pub type progress_fill_t = struct {
    bool has_fill
    render.rect_t rect
}

// Progress::show bar fill: no narrower than its round ends and within the bar.
pub fn ui_progress_fill(f32 w, f32 h, f32 start, f32 end):progress_fill_t {
    if end <= start { return progress_fill_t{} }
    var fill = w * (end - start)
    if fill < h { fill = h }
    var x = w * start
    if x > w - fill { x = w - fill }
    if x < 0.0 { x = 0.0 }
    return progress_fill_t{has_fill: true, rect: render.rect_new(x, 0.0, fill, h)}
}
