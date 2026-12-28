import cpui.core as core
import cpui.render as r
import cpui.testkit as tk

// slider.rs for a value of any integer Num: number.rs Sealed::interpolate and fraction compute in
// i128, so a range near the limits of i64 or u64 places its thumb and snaps exactly. The expected
// values are worked out from Rust's own formulas (copied into a Rust program and run with
// `at = f64::from(at_f32)`), not from the nax code under test.

const TWO_63 = 9223372036854775808
const U64_MAX = 18446744073709551615
const I64_MAX = 9223372036854775807

fn i64_min():i64 {
    return (-9223372036854775807 as i64) - 1
}

fn bits(f64 v):u64 {
    var p = &v as anyptr as ptr<u64>
    return *p
}

fn u(u64 v):core.ui_num_t {
    return core.ui_num_of(v)
}

fn s(i64 v):core.ui_num_t {
    return core.ui_num_of(v)
}

fn none():core.ui_num_t {
    return core.ui_num_t{}
}

fn interpolate_u64(u64 lo, u64 hi, f32 at, bool has_step, u64 step):u64 {
    return core.ui_num_interpolate(u(lo), u(hi), at as f64, has_step, u(step)).u
}

fn interpolate_i64(i64 lo, i64 hi, f32 at, bool has_step, i64 step):i64 {
    return core.ui_num_interpolate(s(lo), s(hi), at as f64, has_step, s(step)).i
}

fn interpolate_exact() {
    var two63 = TWO_63 as u64
    var umax = U64_MAX as u64
    var imax = I64_MAX as i64
    // 2^63 ± 1000 has no distinct f64 ends: f64 places everything at one point.
    tk.check(interpolate_u64(two63 - 1000, two63 + 1000, 0.25, false, 0) == 9223372036854775308 as u64, 'A: a quarter of 2^63 ± 1000')
    tk.check(interpolate_u64(two63 - 1000, two63 + 1000, 0.3, false, 0) == 9223372036854775408 as u64, 'B: 0.3 of 2^63 ± 1000')
    tk.check(interpolate_u64(two63 - 1000, two63 + 1000, 0.999, false, 0) == 9223372036854776806 as u64, 'C: near the top of 2^63 ± 1000')
    // The whole i64 range.
    tk.check(interpolate_i64(i64_min(), imax, 0.5, false, 0) == 0, 'D: the middle of i64 is 0')
    tk.check(interpolate_i64(i64_min(), imax, 0.75, false, 0) == 4611686018427387904 as i64, 'E: three quarters of i64')
    // raw / step goes through f64 as in Rust, so a step of 3 lands 512 below 0.
    tk.check(interpolate_i64(i64_min(), imax, 0.5, true, 3) == -512, 'F: step 3 in the middle of i64')
    tk.check(interpolate_i64(i64_min(), imax, 0.99999994, false, 0) == 9223370937343148032 as i64, 'G: the last f32 below 1')
    // A step past 2^63: the snapped offset needs more than 64 bits before the clamp.
    tk.check(interpolate_u64(0, umax, 0.7, true, two63 + 1) == two63 + 1, 'H: one step of 2^63 + 1')
    tk.check(interpolate_u64(0, umax, 0.76, true, two63 + 1) == umax, 'I: the shorter last interval goes to the end')
    tk.check(interpolate_u64(0, umax, 0.1, true, umax / 3 + 7) == 0, 'J: a third of u64 steps from 0')
    tk.check(interpolate_i64(-7, imax, 0.3, true, 1000000007) == 2767011721369081907 as i64, 'K: a billion-and-seven step')
    tk.check(interpolate_u64(umax - 10, umax, 0.66, true, 4) == 18446744073709551613 as u64, 'L: steps of 4 below u64::MAX')
    tk.check(interpolate_u64(umax - 10, umax, 0.9, true, 4) == 18446744073709551613 as u64, 'M: the last full step before the end')
    // Smaller types go the same way.
    var n = core.ui_num_interpolate(core.ui_num_of((-2147483647 as i32) - 1), core.ui_num_of(2147483647 as i32), (0.123 as f32) as f64, false, none())
    tk.check(n.i == -1619202656, 'N: 0.123 of i32')
    var o = core.ui_num_interpolate(core.ui_num_of(0 as u8), core.ui_num_of(10 as u8), (0.96 as f32) as f64, true, core.ui_num_of(3 as u8))
    tk.check(o.u == 10, 'O: past the last midpoint is the end')
    var p = core.ui_num_interpolate(core.ui_num_of(0 as u8), core.ui_num_of(10 as u8), (0.94 as f32) as f64, true, core.ui_num_of(3 as u8))
    tk.check(p.u == 9, 'P: before it, the last step')
}

fn fraction_exact() {
    var two63 = TWO_63 as u64
    var umax = U64_MAX as u64
    var imax = I64_MAX as i64
    tk.check(u(two63).fraction(u(two63 - 1000), u(two63 + 1000)) == 0.5, 'fa: 2^63 is the middle of 2^63 ± 1000')
    tk.check(s(-1).fraction(s(i64_min()), s(imax)) == 0.5, 'fb: -1 is the middle of i64')
    tk.check(u(5).fraction(u(10), u(20)) == -0.5, 'fc: below the range is negative')
    tk.check(bits(u(umax - 1).fraction(u(0), u(umax))) == 4607182418800017408 as u64, 'fd: u64::MAX - 1 rounds to 1')
    tk.check(bits(s(imax).fraction(s(i64_min() + 1), s(imax - 1))) == 4607182418800017408 as u64, 'fe: i64::MAX over i64')
    tk.check(bits(s(i64_min()).fraction(s(imax - 5), s(imax))) == 14107976192700815770 as u64, 'ff: far below a short range')
    tk.check(bits(u(two63 - 300).fraction(u(two63 - 1000), u(two63 + 1000))) == 4599976659396224614 as u64, 'fg: 0.35 of 2^63 ± 1000')
    var empty = u(two63).fraction(u(two63), u(two63))
    tk.check(empty != empty, 'an empty range is not finite')
}

// A slider of 216 (a 200 track between the thumb's halves) in a row, in a 260 × 80 window.
type big_t:core.app_t = struct {
    bool signed
    u64 value_u
    u64 lo_u
    u64 hi_u
    i64 value_i
    i64 lo_i
    i64 hi_i
    bool has_step
    u64 step_u
    int changes
}

pub fn big_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().w_fill().h_px(48.0).children(fn(ptr<core.ui_core_t> ui) {
        var changed = false
        if self.signed {
            changed = ui.slider_num(&self.value_i, self.lo_i, self.hi_i).w(core.sizing_fixed(216.0)).changed()
        } else {
            var sl = ui.slider_num(&self.value_u, self.lo_u, self.hi_u).w(core.sizing_fixed(216.0))
            if self.has_step { sl = sl.step_num(self.step_u) }
            changed = sl.changed()
        }
        if changed { self.changes += 1 }
    })
}

fn big(ptr<big_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 260.0, 80.0)
}

// The pointer x at `offset` along the track: position_at is (x - rect.x - 8) / 200.
fn track_x(ptr<tk.harness_t> h, f32 offset):(f32, f32) {
    var rect = h.only(core.ACCESS_ROLE_SLIDER).rect()
    return (rect.x + 8.0 + offset, rect.y + rect.h / 2.0)
}

fn a_slider_places_huge_integers_exactly() {
    var two63 = TWO_63 as u64
    var app = big_t{value_u: two63 - 1000, lo_u: two63 - 1000, hi_u: two63 + 1000}
    var h = big(&app)
    h.frame()
    tk.check(app.value_u == two63 - 1000 && app.changes == 0, 'untouched until changed')
    var at = track_x(&h, 50.0)
    h.click_at(at[0], at[1])
    tk.check(app.value_u == 9223372036854775308 as u64 && app.changes == 1, 'W1: a quarter of 2^63 ± 1000')
    // Arrows step by one exactly, and stop at the ends.
    h.key(core.KEY_RIGHT)
    tk.check(app.value_u == 9223372036854775309 as u64, 'Right adds one')
    h.key(core.KEY_LEFT)
    h.key(core.KEY_LEFT)
    tk.check(app.value_u == 9223372036854775307 as u64, 'Left takes one')
    h.key(core.KEY_END)
    tk.check(app.value_u == two63 + 1000, 'End goes to the top')
    h.key(core.KEY_RIGHT)
    tk.check(app.value_u == two63 + 1000, 'the top holds')
    h.key(core.KEY_HOME)
    tk.check(app.value_u == two63 - 1000, 'Home goes to the bottom')
    // Snapping to a step from the start, past 2^63.
    app.has_step = true
    app.step_u = 7
    h.frame()
    at = track_x(&h, 93.0)
    h.click_at(at[0], at[1])
    tk.check(app.value_u == 9223372036854775739 as u64, 'W3: snapped to a step of 7')
}

fn a_slider_spans_all_of_i64() {
    var app = big_t{signed: true, value_i: 0, lo_i: i64_min(), hi_i: I64_MAX as i64}
    var h = big(&app)
    var at = track_x(&h, 150.0)
    h.click_at(at[0], at[1])
    tk.check(app.value_i == 4611686018427387904 as i64, 'W2: three quarters of i64')
    h.key(core.KEY_LEFT)
    tk.check(app.value_i == 4611686018427387903 as i64, 'Left takes one from 2^62')
    h.key(core.KEY_HOME)
    tk.check(app.value_i == i64_min(), 'Home is i64::MIN')
    h.key(core.KEY_LEFT)
    tk.check(app.value_i == i64_min(), 'saturates at i64::MIN')
    h.key(core.KEY_END)
    tk.check(app.value_i == I64_MAX as i64, 'End is i64::MAX')
    h.key(core.KEY_RIGHT)
    tk.check(app.value_i == I64_MAX as i64, 'saturates at i64::MAX')
    // The thumb tells its value as an f64, and the range from its start.
    var e = h.only(core.ACCESS_ROLE_SLIDER)
    tk.check(e.node.numeric_value == 9223372036854775807.0 && e.node.numeric_min == -9223372036854775808.0, 'what assistive technology is told')
}

fn main() {
    interpolate_exact()
    fraction_exact()
    a_slider_places_huge_integers_exactly()
    a_slider_spans_all_of_i64()
    tk.report('ui_slider_num')
}
