mod core

import cpui.render as render

// Pure helper functions from cpui ui widgets: slider geometry, text_input
// moves_caret, time_input digit_of, drag is_outside.
pub fn ui_slider_thumb():f32 { return 16.0 as f32 }
pub fn ui_slider_height(f32 height):f32 {
    if height == height && height <= (3.4028235e38 as f32) && height >= -(3.4028235e38 as f32) {
        if height < ui_slider_thumb() { return ui_slider_thumb() }
        return height
    }
    return ui_slider_thumb()
}
pub fn ui_slider_position_at(f32 x, render.rect_t rect):f32 {
    var denom = rect.w - ui_slider_thumb()
    if denom < (1.0 as f32) { denom = 1.0 as f32 }
    var v = (x - rect.x - ui_slider_thumb() / (2.0 as f32)) / denom
    if v < (0.0 as f32) { v = 0.0 as f32 }
    if v > (1.0 as f32) { v = 1.0 as f32 }
    return v
}
pub fn ui_slider_fraction_of(f64 value, f64 lo, f64 hi):f32 {
    if hi == lo { return 0.0 as f32 }
    var f = (value - lo) / (hi - lo)
    if f != f { return 0.0 as f32 }
    var big = 1.7976931348623157e308
    if f > big || f < -big { return 0.0 as f32 }
    if f < 0.0 { f = 0.0 }
    if f > 1.0 { f = 1.0 }
    return f as f32
}
pub fn ui_slider_thumb_x(f32 fraction, f32 width):f32 {
    return fraction * (width - ui_slider_thumb()) + ui_slider_thumb() / (2.0 as f32)
}
pub fn ui_time_digit_of(int c):int {
    if c >= 48 && c <= 57 { return c - 48 }
    if c >= 0xff10 && c <= 0xff19 { return c - 0xff10 }
    return -1
}
pub fn ui_drag_is_outside(bool has_pointer, f32 x, f32 y, f32 w, f32 h):bool {
    if !has_pointer { return true }
    return x < (0.0 as f32) || y < (0.0 as f32) || x > w || y > h
}

fn ui_utf8_at(string s, int i):(int, int) {
    var b = s[i] as int
    if b < 128 { return (b, i + 1) }
    if (b & 224) == 192 && i + 1 < s.len() { return (((b & 31) << 6) | (s[i + 1] as int & 63), i + 2) }
    if (b & 240) == 224 && i + 2 < s.len() { return (((b & 15) << 12) | ((s[i + 1] as int & 63) << 6) | (s[i + 2] as int & 63), i + 3) }
    if (b & 248) == 240 && i + 3 < s.len() { return (((b & 7) << 18) | ((s[i + 1] as int & 63) << 12) | ((s[i + 2] as int & 63) << 6) | (s[i + 3] as int & 63), i + 4) }
    return (b, i + 1)
}

// calendar.rs mask(weekdays): a bit per weekday (Monday = bit 0), ignoring >= 7.
pub fn ui_calendar_weekday_mask(vec<int> weekdays):u8 {
    var bits = 0
    var i = 0
    for i < weekdays.len() {
        var d = weekdays[i]
        if d >= 0 && d < 7 { bits = bits | (1 << d) }
        i += 1
    }
    return bits as u8
}

// combobox.rs is_han + han_anchor: first run of CJK Unified Ideographs.
pub fn ui_combobox_is_han(int c):bool { return c >= 0x4e00 && c <= 0x9fff }
fn ui_string_contains_cp(string text, int c):bool {
    var i = 0
    for i < text.len() {
        var cp = ui_utf8_at(text, i)
        if cp[0] == c { return true }
        i = cp[1]
    }
    return false
}
// time_input.rs afternoon_of(c, locale): -1 None, 0 morning (am only), 1 afternoon (pm only).
pub fn ui_time_afternoon_of(int c, string am, string pm):int {
    var up = c
    if c >= 97 && c <= 122 { up = c - 32 }
    var is_am = ui_string_contains_cp(am, up)
    var is_pm = ui_string_contains_cp(pm, up)
    if is_am && !is_pm { return 0 }
    if !is_am && is_pm { return 1 }
    return -1
}
