mod core

import libc
import cpui.render as render

// Port of crates/cpui/src/ui/slider.rs: Slider (Ui::slider), RangeSlider (Ui::range_slider) and
// Progress (Ui::progress). Slider moves its value as a Num of its own type (core/ui_number_num.x:
// bounds, offset, interpolate, fraction), so integers are exact across the whole i64 and u64
// ranges as Rust's i128 arithmetic is. RangeSlider is still an f64 with an integer flag; its
// numeric rules are in core/ui_widget_slider.x. The geometry (position_at, thumb_x) is in
// core/ui_helpers.x.

// The keys a focused thumb claims; see ui_slider_nudge_keys.
fn ui_slider_keyset():u64 {
    var one = 1 as u64
    return (one << (KEY_LEFT as u64)) | (one << (KEY_RIGHT as u64)) | (one << (KEY_UP as u64)) | (one << (KEY_DOWN as u64)) | (one << (KEY_HOME as u64)) | (one << (KEY_END as u64))
}

// Element::step for Slider and RangeSlider: Some(step) when above 0. An integer step is a whole
// number in Rust.
fn ui_slider_step_of(bool is_integer, f64 step):(bool, f64) {
    var v = step
    if is_integer { v = libc.round(v) }
    if v > 0.0 { return (true, v) }
    return (false, 0.0)
}

// ---------------------------------------------------------------------------
// Slider
// ---------------------------------------------------------------------------

pub type ui_core_slider_t = struct {
    ptr<ui_core_t> ui
    // The value bound: an N of type `store` (UI_NUM_*) at `target`. The slider's values are Nums of
    // type `ty`, which differs only for an f64 slider as an integer (slider's is_integer), read as
    // an i64 and written back as an f64. Without a target (Ui::slider with the value given) the
    // value is `given`.
    anyptr target
    int store
    int ty
    f64 given
    // The range as given; a reversed range means the same as its ends swapped.
    ui_num_t lo
    ui_num_t hi
    // Greater than 0.
    bool has_step
    ui_num_t step_value
    sizing_t width
    f32 height
    ui_element_t el
}

fn ui_core_t.slider_typed(*self, anyptr target, int store, int ty, ui_num_t lo, ui_num_t hi):ui_core_slider_t {
    var s = ui_core_slider_t{}
    s.ui = self
    s.target = target
    s.store = store
    s.ty = ty
    s.lo = lo
    s.hi = hi
    s.width = sizing_fill()
    s.height = 16.0
    return s
}

// The UI_NUM_* of an f64 slider: an i64 for integers (Rust's integer Num types).
fn ui_slider_f64_type(bool is_integer):int {
    if is_integer { return UI_NUM_I64 }
    return UI_NUM_F64
}

// Ui::slider with the value read and returned (slider_place(..).value); slider_mut writes it back
// as Rust's `&mut value` does.
pub fn ui_core_t.slider(*self, f64 value, f64 lo, f64 hi, bool is_integer):ui_core_slider_t {
    var ty = ui_slider_f64_type(is_integer)
    var s = self.slider_typed(null, UI_NUM_F64, ty, ui_num_from_f64(ty, lo), ui_num_from_f64(ty, hi))
    s.given = value
    return s
}

// Ui::slider: a slider setting `value` within lo..=hi. While focused, arrows change the value by
// the step, and Home and End go to the ends. Without a step, integers move by 1 and other values
// by 1% of the range. The width fills by default. Only user changes are written; a reversed
// range means the same range in order.
pub fn ui_core_t.slider_mut(*self, ptr<f64> value, f64 lo, f64 hi, bool is_integer):ui_core_slider_t {
    var ty = ui_slider_f64_type(is_integer)
    return self.slider_typed(value as anyptr, UI_NUM_F64, ty, ui_num_from_f64(ty, lo), ui_num_from_f64(ty, hi))
}

// Ui::slider for a value of any Num type N, as Rust's generic one: the value moves as N does, so
// an integer range near the limits of i64 or u64 places and snaps exactly, as Rust's i128 does.
pub fn ui_core_t.slider_num<N>(*self, ptr<N> value, N lo, N hi):ui_core_slider_t {
    var ty = ui_num_type_of(lo)
    return self.slider_typed(value as anyptr, ty, ty, ui_num_of(lo), ui_num_of(hi))
}

// Snaps to multiples of `step` from the range's start. Both endpoints are reachable. Steps that
// are not above 0 are ignored.
pub fn ui_core_slider_t.step(self, f64 step):ui_core_slider_t {
    return self.step_of(ui_num_from_f64(self.ty, step))
}

// Element::step with a step of the slider's own type N (slider_num), exact for any integer.
pub fn ui_core_slider_t.step_num<N>(self, N step):ui_core_slider_t {
    return self.step_of(ui_num_of(step))
}

// (step > N::from_f64(0.0)).then_some(step)
fn ui_core_slider_t.step_of(self, ui_num_t step):ui_core_slider_t {
    var s = self
    s.has_step = ui_num_from_f64(s.ty, 0.0).less(step)
    s.step_value = ui_num_t{ty: s.ty}
    if s.has_step { s.step_value = step }
    return s
}

pub fn ui_core_slider_t.w(self, sizing_t width):ui_core_slider_t {
    var s = self
    s.width = width
    return s
}

pub fn ui_core_slider_t.w_fill(self):ui_core_slider_t {
    return self.w(sizing_fill())
}

// The minimum layout and pointer-target height; the track and thumb stay centered. Heights below
// the thumb (16), or not finite, use the default.
pub fn ui_core_slider_t.min_h(self, f32 height):ui_core_slider_t {
    var s = self
    s.height = ui_slider_height(height)
    return s
}

@ui_element(ui_core_slider_t, self, slider_el_show)

// For callers that hold the value themselves (Rust binds &mut f64, as slider_mut does): places
// `sl` and gives its new value.
pub type ui_core_slider_result_t = struct {
    f64 value
    ui_core_response_t response
}
pub fn ui_core_t.slider_place(*self, ui_core_slider_t sl):ui_core_slider_result_t {
    var value = sl.given
    if sl.target == null {
        sl.target = &value as anyptr
        sl.store = UI_NUM_F64
    }
    var response = sl.response()
    return ui_core_slider_result_t{value: *(sl.target as ptr<f64>), response: response}
}

// The value bound, as a Num of the slider's type.
fn ui_core_slider_t.read(*self):ui_num_t {
    if self.target == null { return ui_num_from_f64(self.ty, self.given) }
    var stored = ui_num_read(self.target, self.store)
    if self.store == self.ty { return stored }
    return ui_num_from_f64(self.ty, stored.to_f64())
}

// Writes `value` to what is bound.
fn ui_core_slider_t.write(*self, ui_num_t value):void {
    if self.target == null { return }
    if self.store == self.ty {
        ui_num_write_at(self.target, value)
        return
    }
    ui_num_write_at(self.target, ui_num_from_f64(self.store, value.to_f64()))
}

// Slider::show: the value it is bound to takes a change.
fn ui_core_t.slider_el_show(*self, ptr<ui_core_slider_t> sl):ui_core_response_t {
    var value = sl.read()
    var response = self.slider_show(sl, &value)
    if response.changed { sl.write(value) }
    return response
}

// The value after key presses (slider.rs nudged). Arrows move by the step, or 1% of the range
// without one; Home and End go to the ends.
fn ui_slider_nudged(vec<int> keys, ui_num_t value_in, ui_num_t lo, ui_num_t hi, bool has_step, ui_num_t step):ui_num_t {
    var value = value_in
    var span = hi.to_f64() - lo.to_f64()
    var i = 0
    for i < keys.len() {
        var key = keys[i]
        i += 1
        var up = false
        if key == KEY_LEFT || key == KEY_DOWN {
            up = false
        } else if key == KEY_RIGHT || key == KEY_UP {
            up = true
        } else if key == KEY_HOME {
            value = lo
            continue
        } else if key == KEY_END {
            value = hi
            continue
        } else {
            continue
        }
        if has_step {
            value = value.offset(step, up)
        } else {
            var delta = -span / 100.0
            if up { delta = span / 100.0 }
            value = ui_num_from_f64(value.ty, value.to_f64() + delta)
        }
        value = value.clamp_to(lo, hi)
    }
    return value
}

// slider.rs value_at: the value at pointer `x` on the slider `rect`, snapped to the step.
fn ui_slider_num_value_at(f32 x, render.rect_t rect, ui_num_t lo, ui_num_t hi, bool has_step, ui_num_t step):ui_num_t {
    var at = ui_slider_position_at(x, rect)
    if at <= 0.0 { return lo }
    if at >= 1.0 { return hi }
    return ui_num_interpolate(lo, hi, at as f64, has_step, step)
}

// slider.rs fraction_of: the position (0–1) of `value`; 0 for an empty or unbounded range.
fn ui_slider_num_fraction_of(ui_num_t value, ui_num_t lo, ui_num_t hi):f32 {
    var fraction = value.fraction(lo, hi)
    if fraction != fraction { return 0.0 as f32 }
    if fraction > 1.7976931348623157e308 || fraction < -1.7976931348623157e308 { return 0.0 as f32 }
    if fraction < 0.0 { fraction = 0.0 }
    if fraction > 1.0 { fraction = 1.0 }
    return fraction as f32
}

// Slider::show.
fn ui_core_t.slider_show(*self, ptr<ui_core_slider_t> sl, ptr<ui_num_t> target):ui_core_response_t {
    var disabled = self.disabled
    var bounds = ui_num_bounds(sl.lo, sl.hi)
    var lo = bounds[0]
    var hi = bounds[1]
    // step.or_else(|| N::INTEGER.then(|| N::from_f64(1.0)))
    var has_step = sl.has_step
    var step = sl.step_value
    if !has_step && ui_num_integer(sl.ty) {
        has_step = true
        step = ui_num_from_f64(sl.ty, 1.0)
    }
    var start = lo.to_f64()
    var previous = *target
    var value = previous
    // The id and last rectangle are known before drawing, so the pointer can set the value now.
    var id = self.peek_id(UI_KIND_CANVAS)
    var before = self.respond(id, !disabled)
    var fr = self.take_focus(id, ui_slider_keyset())
    var focused = fr[0]
    var ring = fr[1]
    if !disabled { self.grab(before) }
    if focused {
        value = ui_slider_nudged(self.ctx.input.widget_keys(), value, lo, hi, has_step, step)
    }
    var local = self.ctx.local_pointer_for(id)
    if before.pressed && local[0] {
        var rect = self.ctx.local_rect_or(id, before.last_rect)
        value = ui_slider_num_value_at(local[1], rect, lo, hi, has_step, step)
    }
    var t = ui_slider_num_fraction_of(value, lo, hi)
    var hover = self.fade(id, 0, before.hovered || before.pressed, 1.0)
    var response = self.ui_slider_canvas(sl.width, sl.height).paint(fn(ptr<painter_t> p) {
        var track = ui_slider_paint_track(p, disabled)
        var x = ui_slider_thumb_x(t, track.rect.w)
        p.rounded(render.rect_new(track.rect.x, track.rect.y, x, track.rect.h), 3.0, track.accent)
        ui_slider_paint_thumb(p, x, track.accent, ring, hover)
    })
    var node = self.widgets[self.widgets.len() - 1].node
    self.focus_order(id, node)
    var access = self.describe(id, node, ACCESS_ROLE_SLIDER)
    ui_slider_numeric(access, value.to_f64(), start, hi.to_f64(), has_step, step.to_f64())
    access.disabled = disabled
    // Compared as the stored type, so holding still reports no change.
    response.changed = !value.same(previous)
    if response.changed { *target = value }
    return response
}

// ---------------------------------------------------------------------------
// RangeSlider
// ---------------------------------------------------------------------------

pub type ui_range_slider_t = struct {
    ptr<ui_core_t> ui
    ptr<f64> low
    ptr<f64> high
    f64 start
    f64 end
    bool is_integer
    bool has_step
    f64 step_value
    sizing_t width
    f32 height
    ui_element_t el
}

// Ui::range_slider: a two-thumb slider setting `low` and `high` within start..=end. `low` never
// exceeds `high`. A track press moves the nearer thumb. Thumbs focus separately, use the keys of
// Ui::slider and stop at each other. The width fills by default. The values are written only when
// the user changes them.
pub fn ui_core_t.range_slider(*self, ptr<f64> low, ptr<f64> high, f64 start, f64 end, bool is_integer):ui_range_slider_t {
    var s = ui_range_slider_t{}
    s.ui = self
    s.low = low
    s.high = high
    s.start = start
    s.end = end
    s.is_integer = is_integer
    s.width = sizing_fill()
    s.height = 16.0
    return s
}

pub fn ui_range_slider_t.step(self, f64 step):ui_range_slider_t {
    var s = self
    var st = ui_slider_step_of(s.is_integer, step)
    s.has_step = st[0]
    s.step_value = st[1]
    return s
}

pub fn ui_range_slider_t.w(self, sizing_t width):ui_range_slider_t {
    var s = self
    s.width = width
    return s
}

pub fn ui_range_slider_t.w_fill(self):ui_range_slider_t {
    return self.w(sizing_fill())
}

pub fn ui_range_slider_t.min_h(self, f32 height):ui_range_slider_t {
    var s = self
    s.height = ui_slider_height(height)
    return s
}

@ui_element(ui_range_slider_t, self, range_slider_show)

// RangeSlider::show.
fn ui_core_t.range_slider_show(*self, ptr<ui_range_slider_t> rs):ui_core_response_t {
    self.ctx.composite = true
    var disabled = self.disabled
    var is_integer = rs.is_integer
    var bounds = ui_slider_bounds(is_integer, rs.start, rs.end)
    var lo = bounds[0]
    var hi = bounds[1]
    var st = ui_slider_step_for(is_integer, rs.has_step, rs.step_value)
    var has_step = st[0]
    var step = st[1]
    // Reversed values are read in ascending order, and written back so only on a user change.
    var ordered = ui_range_slider_order(*rs.low, *rs.high)
    var previous_low = ordered[0]
    var previous_high = ordered[1]
    var low = previous_low
    var high = previous_high
    // The low thumb uses the canvas id and the high one its own, so each takes focus.
    var id = self.peek_id(UI_KIND_CANVAS)
    var upper = ui_core_with_str(id, 'high')
    // For assistive technology, the two as one: the low thumb has the widget's own id.
    var whole = ui_core_with_str(id, 'whole')
    var before = self.respond(id, !disabled)
    // Grab the nearer thumb; if they coincide, choose by the pointer's side.
    var pressing = !disabled && self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == id
    var pointer = self.ctx.local_pointer_for(id)
    var has_pointer = pointer[0]
    var x = pointer[1]
    var rect = self.ctx.local_rect_or(id, before.last_rect)
    var grabbed = self.local_mut_pair(id, 'grabbed', false)
    if pressing && has_pointer {
        var at = ui_slider_position_at(x, rect)
        *grabbed = ui_range_slider_grab_high(at, ui_slider_fraction_of(low, lo, hi), ui_slider_fraction_of(high, lo, hi))
    }
    var grab_high = *grabbed
    var fr_low = self.take_focus(id, ui_slider_keyset())
    if pressing && grab_high {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = upper
    }
    var fr_high = self.take_focus(upper, ui_slider_keyset())
    if !disabled { self.grab(before) }
    var ring_low = fr_low[1]
    var ring_high = fr_high[1]
    var has_focus = !disabled && self.ctx.focus.focus_set
    var on_low = has_focus && self.ctx.focus.focus == id
    var on_high = has_focus && self.ctx.focus.focus == upper
    if on_low {
        low = ui_slider_nudge_keys(self.ctx.input.widget_keys(), low, lo, high, is_integer, has_step, step)
    }
    if on_high {
        high = ui_slider_nudge_keys(self.ctx.input.widget_keys(), high, low, hi, is_integer, has_step, step)
    }
    if before.pressed && has_pointer {
        var value = ui_slider_value_at(x, rect, lo, hi, is_integer, has_step, step)
        var dragged = ui_range_slider_drag(grab_high, value, low, high, lo, hi, is_integer)
        low = dragged.low
        high = dragged.high
    }
    var t_low = ui_slider_fraction_of(low, lo, hi)
    var t_high = ui_slider_fraction_of(high, lo, hi)
    var held = before.hovered || before.pressed
    var hover_low = self.fade(id, 0, held && !grab_high, 1.0)
    var hover_high = self.fade(upper, 0, held && grab_high, 1.0)
    var around = self.open_plain(style_column().w(rs.width).h_px(rs.height))
    var response = self.ui_slider_canvas(rs.width, rs.height).paint(fn(ptr<painter_t> p) {
        var track = ui_slider_paint_track(p, disabled)
        var x_low = ui_slider_thumb_x(t_low, track.rect.w)
        var x_high = ui_slider_thumb_x(t_high, track.rect.w)
        p.rect(render.rect_new(x_low, track.rect.y, x_high - x_low, 6.0), track.accent)
        // The grabbed thumb is drawn last, over the other.
        if grab_high {
            ui_slider_paint_thumb(p, x_low, track.accent, ring_low, hover_low)
            ui_slider_paint_thumb(p, x_high, track.accent, ring_high, hover_high)
        } else {
            ui_slider_paint_thumb(p, x_high, track.accent, ring_high, hover_high)
            ui_slider_paint_thumb(p, x_low, track.accent, ring_low, hover_low)
        }
    })
    var node = self.widgets[self.widgets.len() - 1].node
    self.focus_order(id, node)
    self.focus_order(upper, node)
    var low_name = self.push_text(self.locale.minimum)
    var a_low = self.describe(id, node, ACCESS_ROLE_SLIDER)
    a_low.label = low_name
    a_low.set_owner(whole)
    ui_slider_numeric(a_low, low, lo, high, has_step, step)
    a_low.disabled = disabled
    var high_name = self.push_text(self.locale.maximum)
    var a_high = self.describe(upper, node, ACCESS_ROLE_SLIDER)
    a_high.label = high_name
    a_high.set_owner(whole)
    ui_slider_numeric(a_high, high, low, hi, has_step, step)
    a_high.disabled = disabled
    self.tree.close()
    // After its thumbs, so that what is said of the widget goes to the whole.
    var group = self.describe(whole, around, ACCESS_ROLE_GROUP)
    group.set_owner(id)
    group.disabled = disabled
    response.changed = !ui_number_same(low, previous_low) || !ui_number_same(high, previous_high)
    if response.changed {
        *rs.low = low
        *rs.high = high
    }
    return response
}

fn ui_slider_numeric(ptr<access_t> a, f64 value, f64 min, f64 max, bool has_step, f64 step):void {
    if has_step {
        a.set_numeric_step(value, min, max, step)
    } else {
        a.set_numeric(value, min, max)
    }
}

// ---------------------------------------------------------------------------
// Progress
// ---------------------------------------------------------------------------

pub type ui_progress_t = struct {
    ptr<ui_core_t> ui
    // false while the length of the work is unknown (Rust's None).
    bool has_fraction
    f64 fraction
    sizing_t width
    ui_element_t el
}

// Ui::progress: a bar filled to `fraction` (0–1), taking the remaining width by default. It eases
// to a new value, and a press on it goes to what it is in, such as a clickable row.
pub fn ui_core_t.progress(*self, f64 fraction):ui_progress_t {
    return ui_progress_t{ui: self, has_fraction: true, fraction: ui_progress_clamp_fraction(fraction), width: sizing_fill()}
}

// Ui::progress(None): for work whose length is not known yet, a part of the bar moves along it,
// redrawing continuously, until there is a fraction to fill it to.
pub fn ui_core_t.progress_unknown(*self):ui_progress_t {
    return ui_progress_t{ui: self, width: sizing_fill()}
}

pub fn ui_progress_t.w(self, sizing_t width):ui_progress_t {
    var p = self
    p.width = width
    return p
}

pub fn ui_progress_t.w_fill(self):ui_progress_t {
    return self.w(sizing_fill())
}

@ui_element(ui_progress_t, self, progress_show)

// Progress::show.
fn ui_core_t.progress_show(*self, ptr<ui_progress_t> pr):ui_core_response_t {
    var has_fraction = pr.has_fraction
    var fraction = pr.fraction
    var target = 0.0 as f32
    if has_fraction { target = fraction as f32 }
    // Eases to a new value, from nothing once the length is known.
    var filled = self.animate(self.peek_id(UI_KIND_CANVAS), 0, target)
    // Where the moving part starts and ends, as shares of the bar.
    var start = 0.0 as f32
    var end = filled
    if !has_fraction {
        var elapsed = self.ctx.last_time - self.ctx.epoch
        if elapsed < 0.0 { elapsed = 0.0 }
        var sweep = ui_progress_sweep(elapsed)
        start = sweep[0]
        end = sweep[1]
        self.ctx.repaint = true
    }
    var response = self.canvas(pr.width, sizing_fixed(6.0)).decoration().paint(fn(ptr<painter_t> p) {
        var size = p.size()
        var w = size[0]
        var h = size[1]
        var theme = p.theme()
        p.rounded(render.rect_new(0.0, 0.0, w, h), h / 2.0, theme.muted)
        var fill = ui_progress_fill(w, h, start, end)
        if fill.has_fill { p.rounded(fill.rect, h / 2.0, theme.accent) }
    })
    var last = self.widgets[self.widgets.len() - 1]
    var access = self.describe(last.id, last.node, ACCESS_ROLE_PROGRESS_INDICATOR)
    if has_fraction { access.set_numeric(fraction, 0.0, 1.0) }
    return response
}

// ---------------------------------------------------------------------------
// Shared parts
// ---------------------------------------------------------------------------

// A disabled slider still draws and has bounds, but must not take presses from its parent.
fn ui_core_t.ui_slider_canvas(*self, sizing_t width, f32 height):ui_core_canvas_t {
    var canvas = self.canvas(width, sizing_fixed(height))
    if self.disabled { canvas = canvas.pointer_events_none() }
    return canvas
}

type ui_slider_track_t = struct {
    render.rect_t rect
    render.color_t accent
}

// slider_track: the muted track across the middle, and the color of what fills it.
fn ui_slider_paint_track(ptr<painter_t> p, bool disabled):ui_slider_track_t {
    var theme = p.theme()
    var track = ui_slider_track_rect(p.width, p.height)
    p.rounded(track, 3.0, theme.muted)
    return ui_slider_track_t{rect: track, accent: ui_slider_accent_color(*theme, disabled)}
}

// A thumb at `x`, its rim thinner as `hover` goes from 0 to 1.
fn ui_slider_paint_thumb(ptr<painter_t> p, f32 x, render.color_t accent, f32 ring, f32 hover):void {
    var h = p.height
    var theme = p.theme()
    if ring > 0.0 {
        p.rounded(ui_slider_halo_rect(x, h), 11.0, theme.ring.alpha(theme.ring.a * ring))
    }
    p.rounded(ui_slider_thumb_rect(x, h), 8.0, accent)
    var core = ui_slider_core_rect(x, h, hover)
    p.rounded(core, core.w / 2.0, theme.surface)
}
