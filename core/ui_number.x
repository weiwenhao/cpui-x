mod core

import libc
import allocator as ac
import cpui.icons as icons

// Port of crates/cpui/src/ui/number.rs: Ui::number_input, its NumberInput element and
// stepper_steps. Rust's Num (any integer, f32 or f64) is an f64 with an is_integer flag, as in
// Ui::slider; the numeric helpers it shares with the slider are in ui_widget_input.number.x and
// ui_widget_slider.x.

// number.rs Steppers: where the − and + buttons sit.
pub const NUMBER_STEPPERS_START = 0
pub const NUMBER_STEPPERS_END = 1
// − before the field and + after it.
pub const NUMBER_STEPPERS_AROUND = 2
// Neither button is shown.
pub const NUMBER_STEPPERS_NONE = 3

const UI_NUMBER_TEXT_CAP = 64

// ---------------------------------------------------------------------------
// Num: bounds, clamp_to, offset, same; decimals; the held-stepper beat
// ---------------------------------------------------------------------------

pub const UI_NUMBER_REPEAT_AFTER_MS = 400.0
pub const UI_NUMBER_REPEAT_EVERY_MS = 80.0

pub type ui_number_parse_t = struct {
    bool ok
    f64 value
}

pub type ui_number_repeat_t = struct {
    bool steps
    bool has_next
    f64 next
    bool wake
}

fn ui_number_slice(string text, int a, int b):string {
    if b <= a { return text_edit_empty() }
    return string.alloc(&ac.heap, (text.ref() as int + a) as anyptr, b - a)
}

// str::trim of ASCII whitespace.
pub fn ui_number_trim(string text):string {
    var a = 0
    var b = text.len()
    for a < b {
        var c = text[a] as int
        if c != 32 && c != 9 && c != 10 && c != 13 { break }
        a += 1
    }
    for b > a {
        var c2 = text[b - 1] as int
        if c2 != 32 && c2 != 9 && c2 != 10 && c2 != 13 { break }
        b -= 1
    }
    return ui_number_slice(text, a, b)
}

// Num::same: two NaNs count as the same, or a widget bound to NaN would report a change every
// frame.
pub fn ui_number_same(f64 a, f64 b):bool {
    if a != a && b != b { return true }
    return a == b
}

// The decimals of NumberInput::show: integers 0; explicit decimals win; without them a whole
// step shows 0 places and any other float step shows 2.
pub fn ui_number_decimals(bool is_integer, bool has_decimals, int decimals, f64 step):int {
    if is_integer { return 0 }
    if has_decimals { return decimals }
    if step - libc.floor(step) == 0.0 { return 0 }
    return 2
}

// stepper_steps' beat: a mouse button steps on press and repeats while held; a finger steps
// once as it lifts (clicked).
pub fn ui_number_stepper_step(bool touch, bool pressed, bool clicked, bool hovered, bool has_next, f64 next, f64 now):ui_number_repeat_t {
    if touch {
        return ui_number_repeat_t{steps: clicked, has_next: has_next, next: next}
    }
    var out = ui_number_repeat_t{has_next: has_next, next: next}
    if pressed {
        if !has_next {
            out.steps = true
            out.has_next = true
            out.next = now + UI_NUMBER_REPEAT_AFTER_MS / 1000.0
        } else if hovered && now >= next {
            // On the beat, or from now on if it fell behind: no burst to catch up.
            out.steps = true
            var beat = next + UI_NUMBER_REPEAT_EVERY_MS / 1000.0
            if beat > now { out.next = beat } else { out.next = now + UI_NUMBER_REPEAT_EVERY_MS / 1000.0 }
            out.has_next = true
        }
    } else {
        // The click that ends a press it stepped on is that press.
        out.steps = clicked && !has_next
        out.has_next = false
        out.next = 0.0
    }
    if out.has_next && hovered { out.wake = true }
    return out
}

// ---------------------------------------------------------------------------
// Num::write_to and Num::parse
// ---------------------------------------------------------------------------

// The text of a Num, written on the stack (Rust writes into the edit's String): integers as
// `{self}`, floats as `{self:.decimals$}`.
pub type ui_number_text_t = struct {
    [u8; 64] bytes
    int len
}

fn ui_number_text_t.push(*self, u8 b):void {
    if self.len < UI_NUMBER_TEXT_CAP {
        self.bytes[self.len] = b
        self.len += 1
    }
}

// The decimal digits of `v`, at least `width` of them (zeros before).
fn ui_number_text_t.push_digits(*self, u64 v, int width):void {
    [u8; 24] digits = []
    var at = 24
    var n = v
    var ten = 10 as u64
    for true {
        at -= 1
        digits[at] = ((48 as u64) + n % ten) as u8
        n = n / ten
        if n == (0 as u64) && 24 - at >= width { break }
    }
    for at < 24 {
        self.push(digits[at])
        at += 1
    }
}

fn ui_number_text_t.push_ascii(*self, string s):void {
    var i = 0
    for i < s.len() {
        self.push(s[i])
        i += 1
    }
}

// The text as a borrowed string: valid while `self` is.
fn ui_number_text_t.same_as(*self, string text):bool {
    if text.len() != self.len { return false }
    if self.len == 0 { return true }
    return libc.memcmp(text.ref(), &self.bytes[0] as anyptr, self.len as u64) == 0
}

pub fn ui_number_text_t.to_string(*self):string {
    if self.len == 0 { return text_edit_empty() }
    return string.alloc(&ac.heap, &self.bytes[0] as anyptr, self.len)
}

// 2^53: below it a float's fraction is exact as `v - floor(v)`.
const UI_NUMBER_EXACT = 9007199254740992.0
// 2^64.
const UI_NUMBER_U64_END = 18446744073709551616.0

// Num::write_to of `value`. Integers are whole (from_f64 rounds); floats keep `decimals`
// places, rounding the exact value half to even as Rust's float formatting does.
pub fn ui_number_write(ptr<ui_number_text_t> out, bool is_integer, f64 value, int decimals):void {
    out.len = 0
    if is_integer {
        var r = libc.round(value)
        // Float-to-integer `as` saturates; NaN is 0.
        if r != r { r = 0.0 }
        if r < 0.0 {
            out.push(45 as u8)
            r = -r
        }
        if r >= UI_NUMBER_U64_END {
            out.push_digits(18446744073709551615 as u64, 1)
        } else {
            out.push_digits(r as u64, 1)
        }
        return
    }
    if value != value {
        out.push_ascii('NaN')
        return
    }
    var negative = value < 0.0 || (value == 0.0 && 1.0 / value < 0.0)
    if negative { out.push(45 as u8) }
    var av = value
    if negative { av = -value }
    if av > 1.7976931348623157e308 {
        out.push_ascii('inf')
        return
    }
    var d = decimals
    if d < 0 { d = 0 }
    // Places past 17 are written as zeros: beyond f64's precision, and beyond this buffer's.
    var places = d
    if places > 17 { places = 17 }
    if av >= UI_NUMBER_EXACT {
        // Whole: no fraction to round.
        if av >= UI_NUMBER_U64_END {
            ui_number_push_huge(out, av)
        } else {
            out.push_digits(av as u64, 1)
        }
    } else {
        var whole = libc.floor(av)
        var fraction = av - whole
        var ip = whole as u64
        var fp = 0 as u64
        var scale = ui_number_pow10(places)
        // fraction * scale, rounded half to even on its exact value: fma gives the exact
        // remainder over the floor of the rounded product.
        var n = libc.floor(fraction * scale)
        var rest = libc.fma(fraction, scale, -n)
        if rest < 0.0 {
            n -= 1.0
            rest += 1.0
        } else if rest >= 1.0 {
            n += 1.0
            rest -= 1.0
        }
        if rest > 0.5 || (rest == 0.5 && libc.fmod(n, 2.0) != 0.0) { n += 1.0 }
        if n >= scale {
            n -= scale
            ip += 1
        }
        fp = n as u64
        out.push_digits(ip, 1)
        if places > 0 {
            out.push(46 as u8)
            out.push_digits(fp, places)
        }
    }
    if d > places {
        if places == 0 { out.push(46 as u8) }
        var k = places
        for k < d {
            out.push(48 as u8)
            k += 1
        }
    }
}

fn ui_number_pow10(int n):f64 {
    var v = 1.0
    var i = 0
    for i < n {
        v = v * 10.0
        i += 1
    }
    return v
}

// The digits of a whole float of 2^64 or more, from its top 19 digits.
fn ui_number_push_huge(ptr<ui_number_text_t> out, f64 av):void {
    var exponent = libc.floor(libc.log10(av))
    var top = av / libc.pow(10.0, exponent - 18.0)
    out.push_digits(libc.round(top) as u64, 1)
    var k = 18.0
    for k < exponent {
        out.push(48 as u8)
        k += 1.0
    }
}

// Num::parse for floats: Rust's `str::parse::<f64>` grammar, finite only. The value is read with
// strtod, which rounds correctly as Rust does.
pub fn ui_number_parse_float(string text):ui_number_parse_t {
    var n = text.len()
    if n == 0 || n > 255 { return ui_number_parse_t{ok: false} }
    var i = 0
    if text[0] == 43 || text[0] == 45 { i = 1 }
    var digits = 0
    for i < n && text[i] >= 48 && text[i] <= 57 {
        digits += 1
        i += 1
    }
    if i < n && text[i] == 46 {
        i += 1
        for i < n && text[i] >= 48 && text[i] <= 57 {
            digits += 1
            i += 1
        }
    }
    if digits == 0 { return ui_number_parse_t{ok: false} }
    if i < n && (text[i] == 101 || text[i] == 69) {
        i += 1
        if i < n && (text[i] == 43 || text[i] == 45) { i += 1 }
        var exp_digits = 0
        for i < n && text[i] >= 48 && text[i] <= 57 {
            exp_digits += 1
            i += 1
        }
        if exp_digits == 0 { return ui_number_parse_t{ok: false} }
    }
    if i != n { return ui_number_parse_t{ok: false} }
    [u8; 256] buf = []
    libc.memmove(&buf[0] as anyptr, text.ref(), n as u64)
    buf[n] = 0 as u8
    var value = libc.strtod(&buf[0] as anyptr as libc.cstr, 0 as anyptr)
    if value != value || value > 1.7976931348623157e308 || value < -1.7976931348623157e308 {
        return ui_number_parse_t{ok: false}
    }
    return ui_number_parse_t{ok: true, value: value}
}

// ---------------------------------------------------------------------------
// Ui::number_input
// ---------------------------------------------------------------------------

// number.rs NumberInput, with Element's own settings.
pub type ui_number_input_t = struct {
    ptr<ui_core_t> ui
    // The N bound, of type `store` (UI_NUM_*); the values are Nums of type `ty`, which differs
    // only for an f64 bound as an integer (number_input's is_integer).
    anyptr value
    int store
    int ty
    // The range as given; a reversed range means the same as its ends swapped.
    ui_num_t start
    ui_num_t end
    // Positive step of the arrow keys and buttons.
    ui_num_t step_value
    bool has_decimals
    int decimals_value
    sizing_t width
    int size
    int steppers
    ui_element_t el
}

// Ui::number_input: a number input for `*value` within start..=end, changed by typing, the up
// and down arrows, or the − and + buttons, which step as pressed and again and again while held;
// a finger steps once, as it lifts. It fills the remaining width by default. The − button is
// disabled at the start of the range, and the + button at its end. `*value` is written only on
// user changes. `is_integer` makes it an integer input (Rust's integer Num types).
pub fn ui_core_t.number_input(*self, ptr<f64> value, f64 start, f64 end, bool is_integer):ui_number_input_t {
    var ty = UI_NUM_F64
    if is_integer { ty = UI_NUM_I64 }
    return self.number_input_typed(value as anyptr, UI_NUM_F64, ty, ui_num_from_f64(ty, start), ui_num_from_f64(ty, end))
}

// Ui::number_input for a value of any Num type N, as Rust's generic one: integers stay exact past
// 2^53, and step and saturate as their type does.
pub fn ui_core_t.number_input_num<N>(*self, ptr<N> value, N start, N end):ui_number_input_t {
    var ty = ui_num_type_of(start)
    return self.number_input_typed(value as anyptr, ty, ty, ui_num_of(start), ui_num_of(end))
}

fn ui_core_t.number_input_typed(*self, anyptr value, int store, int ty, ui_num_t start, ui_num_t end):ui_number_input_t {
    return ui_number_input_t{
        ui: self,
        value: value,
        store: store,
        ty: ty,
        start: start,
        end: end,
        step_value: ui_num_from_f64(ty, 1.0),
        width: sizing_fill(),
        size: UI_SIZE_MEDIUM,
        steppers: NUMBER_STEPPERS_END,
    }
}

// The value bound, as a Num of the input's type.
fn ui_number_input_t.read(*self):ui_num_t {
    var stored = ui_num_read(self.value, self.store)
    if self.store == self.ty { return stored }
    return ui_num_from_f64(self.ty, stored.to_f64())
}

// Writes `value` to what is bound.
fn ui_number_input_t.write(*self, ui_num_t value):void {
    if self.store == self.ty {
        ui_num_write_at(self.value, value)
        return
    }
    ui_num_write_at(self.value, ui_num_from_f64(self.store, value.to_f64()))
}

// The step of the arrow keys and buttons, by default 1. Non-positive steps are ignored.
pub fn ui_number_input_t.step(self, f64 step):ui_number_input_t {
    var n = self
    var s = ui_num_from_f64(n.ty, step)
    if ui_num_from_f64(n.ty, 0.0).less(s) { n.step_value = s }
    return n
}

// Decimal places for floats, by default 0 with a whole step and 2 otherwise.
pub fn ui_number_input_t.decimals(self, int decimals):ui_number_input_t {
    var n = self
    n.has_decimals = true
    n.decimals_value = decimals
    return n
}

// Puts the − and + buttons before the field.
pub fn ui_number_input_t.steppers_start(self):ui_number_input_t {
    var n = self
    n.steppers = NUMBER_STEPPERS_START
    return n
}

// Puts the − and + buttons after the field. This is the default.
pub fn ui_number_input_t.steppers_end(self):ui_number_input_t {
    var n = self
    n.steppers = NUMBER_STEPPERS_END
    return n
}

// Puts the − button before the field and the + button after it.
pub fn ui_number_input_t.steppers_around(self):ui_number_input_t {
    var n = self
    n.steppers = NUMBER_STEPPERS_AROUND
    return n
}

// Omits the − and + buttons; Up and Down still step the value.
pub fn ui_number_input_t.no_steppers(self):ui_number_input_t {
    var n = self
    n.steppers = NUMBER_STEPPERS_NONE
    return n
}

pub fn ui_number_input_t.small(self):ui_number_input_t {
    var n = self
    n.size = UI_SIZE_SMALL
    return n
}

pub fn ui_number_input_t.large(self):ui_number_input_t {
    var n = self
    n.size = UI_SIZE_LARGE
    return n
}

// The width. A fixed width or fit sizes the value field; other rules size the whole widget, the
// field taking the space beside the buttons.
pub fn ui_number_input_t.w(self, sizing_t width):ui_number_input_t {
    var n = self
    n.width = width
    return n
}

// Takes the remaining width. This is the default.
pub fn ui_number_input_t.w_fill(self):ui_number_input_t {
    return self.w(sizing_fill())
}

@ui_element(ui_number_input_t, self, number_input_show)

// NumberInput::show.
fn ui_core_t.number_input_show(*self, ptr<ui_number_input_t> n):ui_core_response_t {
    self.ctx.composite = true
    var is_integer = ui_num_integer(n.ty)
    var bounds = ui_num_bounds(n.start, n.end)
    var lo = bounds[0]
    var hi = bounds[1]
    var step = n.step_value
    var decimals = ui_number_decimals(is_integer, n.has_decimals, n.decimals_value, step.to_f64())
    var before = n.read()
    var value = before
    var id = self.next_id(UI_KIND_NUMBER)
    // The edit text persists: half-typed input may not be a valid number.
    var text = ''
    if !self.edit_take(id, &text) { text = text_edit_clone('') }
    var gap = self.theme.spacing / 2.0
    // Room for the widest value, up to about ten digits, so that the field stays readable in a
    // row sized to its content. A fixed width is kept as given.
    var font = ui_size_font(n.size, self.theme)
    var widest = 0.0 as f32
    if n.width.kind != SIZING_FIXED {
        var low_end = ui_number_text_t{}
        var high_end = ui_number_text_t{}
        lo.write_to(&low_end, decimals)
        hi.write_to(&high_end, decimals)
        widest = self.widest_ends(id, &low_end, &high_end, font)
        var cap = font * 6.0
        if widest > cap { widest = cap }
    }
    var outer = n.width
    var inner = sizing_fill()
    if n.width.kind == SIZING_FIXED || n.width.kind == SIZING_FIT {
        outer = sizing_fit()
        inner = n.width
    }
    self.open_plain(style_row().with_gap(gap).w(outer))
    // Ui::nested(id)
    self.nested_enter(id)
    var enabled = !self.disabled
    var field = self.peek_id(UI_KIND_INPUT)
    var focused = enabled && self.ctx.focus.focus_set && self.ctx.focus.focus == field
    var stepped = false
    if focused {
        // widget_keys_mut().retain: Up and Down step, and are taken from the field.
        var keys = self.ctx.input.widget_keys_mut()
        var left = 0
        var k = 0
        for k < keys.len() {
            var key = (*keys)[k]
            if key == KEY_UP || key == KEY_DOWN {
                value = value.offset(step, key == KEY_UP).clamp_to(lo, hi)
                stepped = true
            } else {
                (*keys)[left] = key
                left += 1
            }
            k += 1
        }
        frame_vec_truncate(keys, left)
    }
    if !focused || stepped { ui_num_set_text(&text, value, decimals) }
    // In the order they are laid out: 0 the field, 1 the − button, 2 the + button. A button
    // declared before the field changes the text the field then shows.
    var input = ui_core_response_t{}
    var count = 3
    if n.steppers == NUMBER_STEPPERS_NONE { count = 1 }
    var at = 0
    for at < count {
        var part = ui_number_part(n.steppers, at)
        at += 1
        if part == 0 {
            var typed = self.text_input(&text).w(inner).control_size(n.size).min_text_width(widest).response()
            if typed.changed {
                var trimmed = ui_number_trim(text)
                var parsed = ui_num_parse(n.ty, trimmed)
                trimmed.deinit()
                if parsed[0] { value = parsed[1].clamp_to(lo, hi) }
            }
            input = typed
            continue
        }
        var up = part == 2
        // Icons, because font minus and plus glyphs differ in height and weight.
        var label = self.locale.decrease
        var icon = icons.ICON_MINUS
        if up {
            label = self.locale.increase
            icon = icons.ICON_PLUS
        }
        // Off at the end it steps toward; also past it, where a step would jump back.
        var at_end = ui_num_at_or_before(value, lo)
        if up { at_end = ui_num_at_or_before(hi, value) }
        var button = self.button(label).icon(icon_named(icon)).icon_only().tooltip(label)
        button = button.control_size(n.size).disabled(at_end)
        if self.stepper_steps(button.response()) {
            value = value.offset(step, up).clamp_to(lo, hi)
            ui_num_set_text(&text, value, decimals)
        }
    }
    // Assistive technology sees the whole widget as one spin button.
    var i = self.ctx.access.len() - 1
    for i >= 0 {
        if self.ctx.access[i].id == field {
            var access = &self.ctx.access[i]
            access.role = ACCESS_ROLE_SPIN_BUTTON
            access.set_numeric_step(value.to_f64(), lo.to_f64(), hi.to_f64(), step.to_f64())
            break
        }
        i -= 1
    }
    self.nested_leave()
    self.tree.close()
    self.edit_put(id, text)
    // Written only on user changes, so large integers and out-of-range values stay exact.
    input.changed = !value.same(before)
    if input.changed { n.write(value) }
    return input
}

// The part at `at` in layout order for `steppers`: 0 the field, 1 the − button, 2 the + button.
fn ui_number_part(int steppers, int at):int {
    if steppers == NUMBER_STEPPERS_START {
        if at == 2 { return 0 }
        return at + 1
    }
    if steppers == NUMBER_STEPPERS_AROUND {
        if at == 0 { return 1 }
        if at == 1 { return 0 }
        return 2
    }
    return at
}

// When a held stepper next steps: local (button.id, "next"), None while not held.
type ui_number_next_t = struct {
    bool has
    f64 at
}

// stepper_steps: whether the stepper `button` steps this frame: as a press starts, then again
// and again while it is held, as the system's steppers do; and on a click from the keyboard. A
// finger steps as it lifts, as it may be starting a scroll.
pub fn ui_core_t.stepper_steps(*self, ui_core_response_t button):bool {
    if self.ctx.input.touch { return button.clicked }
    var kept = self.local_mut_pair(button.id, 'next', ui_number_next_t{})
    var r = ui_number_stepper_step(false, button.pressed, button.clicked, button.hovered, kept.has, kept.at, self.ctx.last_time)
    if r.has_next && button.hovered { self.ctx.wake_at(r.next) }
    kept.has = r.has_next
    kept.at = r.next
    return r.steps
}
