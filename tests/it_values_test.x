import cpui.core as core
import cpui.render as r
import cpui.testkit as tk

// tests/integration/values.rs: value widgets with odd ranges and large integers, and change
// reporting. Rust's Numbers<N> is one app here holding a value of each type the tests use: i32,
// f64 or u64 (`kind`). The other tests of the file are in ui_number_test.x and ui_slider_test.x.

const KIND_I32 = 0
const KIND_F64 = 1
const KIND_U64 = 2

type numbers_t:core.app_t = struct {
    int kind
    i32 value_i
    i32 start_i
    i32 end_i
    f64 value_f
    f64 start_f
    f64 end_f
    u64 value_u
    u64 start_u
    u64 end_u
    bool slider
    int changes
}

pub fn numbers_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(10.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        var changed = false
        if self.slider {
            if self.kind == KIND_I32 {
                changed = ui.slider_num(&self.value_i, self.start_i, self.end_i).changed()
            } else if self.kind == KIND_F64 {
                changed = ui.slider_num(&self.value_f, self.start_f, self.end_f).changed()
            } else {
                changed = ui.slider_num(&self.value_u, self.start_u, self.end_u).changed()
            }
        } else {
            if self.kind == KIND_I32 {
                changed = ui.number_input_num(&self.value_i, self.start_i, self.end_i).aria_label('Value').changed()
            } else if self.kind == KIND_F64 {
                changed = ui.number_input_num(&self.value_f, self.start_f, self.end_f).aria_label('Value').changed()
            } else {
                changed = ui.number_input_num(&self.value_u, self.start_u, self.end_u).aria_label('Value').changed()
            }
        }
        if changed { self.changes += 1 }
    })
}

fn numbers(ptr<numbers_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 320.0, 100.0)
}

fn numbers_i32(i32 value, i32 start, i32 end, bool slider):numbers_t {
    return numbers_t{kind: KIND_I32, value_i: value, start_i: start, end_i: end, slider: slider}
}

fn numbers_f64(f64 value, f64 start, f64 end, bool slider):numbers_t {
    return numbers_t{kind: KIND_F64, value_f: value, start_f: start, end_f: end, slider: slider}
}

fn numbers_u64(u64 value, u64 start, u64 end, bool slider):numbers_t {
    return numbers_t{kind: KIND_U64, value_u: value, start_u: start, end_u: end, slider: slider}
}

const U64_MAX = 18446744073709551615

// Sets the value of the spin button as assistive technology does, with a number.
fn set_number(ptr<tk.harness_t> h, f64 value):bool {
    var target = h.get(core.ACCESS_ROLE_SPIN_BUTTON, 'Value').id
    var accepted = h.ctx().accessibility_action(target, core.ACCESS_ACTION_SET_VALUE, core.ACCESS_DATA_NUMERIC, '', value)
    h.frame()
    return accepted
}

fn assistive_numeric_values_update_number_inputs() {
    var app = numbers_i32(3, 0, 10, false)
    var h = numbers(&app)
    tk.check(set_number(&h, 7.0), 'assistive: 7 is accepted')
    tk.check(app.value_i == 7 && app.changes == 1, 'assistive: the value is 7, one change')
    tk.check(set_number(&h, 12.0), 'assistive: 12 is accepted')
    tk.check(app.value_i == 10, 'assistive: 12 is clamped to 10')
    f64 zero = 0.0
    tk.check(!set_number(&h, zero / zero), 'assistive: NaN is refused')
    tk.check(app.changes == 2, 'assistive: NaN changes nothing')

    var floats = numbers_f64(0.0, 0.0, 10.0, false)
    var hf = numbers(&floats)
    tk.check(set_number(&hf, 2.75), 'assistive: 2.75 is accepted')
    tk.check(floats.value_f == 2.75, 'assistive: a float takes 2.75')

    var big = numbers_u64(0, 0, U64_MAX as u64, false)
    var hb = numbers(&big)
    var value = (1 as u64) << 60
    tk.check(set_number(&hb, value as f64), 'assistive: 2^60 is accepted')
    tk.check(big.value_u == value, 'assistive: a u64 takes 2^60 exactly')
}

fn large_integers_are_left_untouched_until_the_user_changes_them() {
    // 2^53 + 1 has no exact f64.
    var big = 9007199254740993 as u64
    var k = 0
    for k < 2 {
        var app = numbers_u64(big, 0, U64_MAX as u64, k == 1)
        var h = numbers(&app)
        h.frame()
        h.frame()
        tk.check(app.value_u == big && app.changes == 0, 'large: untouched until changed')
        k += 1
    }
    // Stepping adds an integer, not a float.
    var app = numbers_u64(big, 0, U64_MAX as u64, false)
    var h = numbers(&app)
    var at = h.only(core.ACCESS_ROLE_SPIN_BUTTON).center()
    h.click_at(at[0], at[1])
    h.key(core.KEY_UP)
    tk.check(app.value_u == big + 1, 'large: Up adds one exactly')
    app.value_u = U64_MAX as u64
    h.key(core.KEY_UP)
    tk.check(app.value_u == U64_MAX as u64, 'large: Up saturates at the top')
}

fn a_value_outside_the_range_is_kept_until_edited() {
    var app = numbers_i32(50, 0, 10, false)
    var h = numbers(&app)
    h.frame()
    tk.check(app.value_i == 50 && app.changes == 0, 'outside: kept until edited')
}

fn main() {
    assistive_numeric_values_update_number_inputs()
    large_integers_are_left_untouched_until_the_user_changes_them()
    a_value_outside_the_range_is_kept_until_edited()
    tk.report('values')
}
