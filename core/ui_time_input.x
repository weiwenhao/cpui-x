mod core

import cpui.icons as icons

// Port of cpui/src/ui/time_input.rs: a time of day, typed or stepped in the segments of one field.

pub const UI_TIME_SEGMENT_HOUR = 0
pub const UI_TIME_SEGMENT_MINUTE = 1
pub const UI_TIME_SEGMENT_PERIOD = 2

// TimeInput: a time field being set up; `value` is the app's time, not valid for None.
pub type ui_time_input_t = struct {
    ptr<ui_core_t> ui
    ptr<time_t> value
    time_t min_time
    time_t max_time
    int step_minutes
    bool has_width
    sizing_t width
    int size
    bool steppers
    ui_element_t el
}

// Entry: what the segments show, which may be part of a time: the app's exists only once both
// the hour and the minute do.
pub type ui_time_entry_t = struct {
    // On the 24-hour clock; set with set_hour, which keeps `afternoon` true to it.
    bool has_hour
    int hour
    bool has_minute
    int minute
    // The half of the day, also before there is an hour.
    bool afternoon
    // A digit typed that a second may follow, and where.
    bool has_first
    int first_segment
    int first_digit
    // The app's time as last seen, to take up one it sets.
    time_t seen
    // The segment last focused, which the buttons step, and whether one of them has the keyboard
    // now.
    int current
    bool stepping
}

// TimeInput's KEYS.
fn ui_time_input_keys():u64 {
    return input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_BACKSPACE) | input_keyset_of(KEY_DELETE) | input_keyset_of(KEY_ENTER)
}

fn ui_time_input_bit(bool b):int {
    if b { return 1 }
    return 0
}

// Ui::time_input: a field for a time of day: the hour and the minute, and the morning or
// afternoon where the locale counts to 12. Each is a Tab stop of its own. Type its digits, or
// step it with Up and Down or with the buttons beside the field, which step the one last
// focused; Left and Right move between them, and Backspace empties one. `value` is not valid
// until both the hour and the minute are given.
pub fn ui_core_t.time_input(*self, ptr<time_t> value):ui_time_input_t {
    return ui_time_input_t{ui: self, value: value, step_minutes: 1, size: UI_SIZE_MEDIUM, steppers: true}
}

// The earliest time: one typed or stepped before it becomes it. A range does not reach over
// midnight.
pub fn ui_time_input_t.min(self, time_t time):ui_time_input_t {
    var b = self
    b.min_time = time
    return b
}

// The latest time: one typed or stepped after it becomes it.
pub fn ui_time_input_t.max(self, time_t time):ui_time_input_t {
    var b = self
    b.max_time = time
    return b
}

// The minutes Up and Down go by, from the full hour. Any minute can still be typed.
pub fn ui_time_input_t.step(self, int minutes):ui_time_input_t {
    var b = self
    var m = minutes
    if m < 1 { m = 1 }
    if m > 59 { m = 59 }
    b.step_minutes = m
    return b
}

// The field's width, which is otherwise the segments'; the buttons stay beside it.
pub fn ui_time_input_t.w(self, sizing_t width):ui_time_input_t {
    var b = self
    b.has_width = true
    b.width = width
    return b
}

pub fn ui_time_input_t.w_fill(self):ui_time_input_t {
    return self.w(sizing_fill())
}

pub fn ui_time_input_t.small(self):ui_time_input_t {
    var b = self
    b.size = UI_SIZE_SMALL
    return b
}

pub fn ui_time_input_t.large(self):ui_time_input_t {
    var b = self
    b.size = UI_SIZE_LARGE
    return b
}

// Omits the − and + buttons beside the field; the keyboard still types and steps the segments.
pub fn ui_time_input_t.no_steppers(self):ui_time_input_t {
    var b = self
    b.steppers = false
    return b
}

@ui_element(ui_time_input_t, self, time_input_show)

// ---------------------------------------------------------------------------
// Entry
// ---------------------------------------------------------------------------

pub fn ui_time_entry_of(time_t time):ui_time_entry_t {
    var e = ui_time_entry_t{current: UI_TIME_SEGMENT_HOUR, seen: time}
    if time.valid {
        e.has_hour = true
        e.hour = time.hour
        e.has_minute = true
        e.minute = time.minute
        e.afternoon = time.hour >= 12
    }
    return e
}

// The time, once both the hour and the minute are given.
pub fn ui_time_entry_t.time(*self):time_t {
    if !self.has_hour || !self.has_minute { return time_t{} }
    return time_new(self.hour, self.minute)
}

pub fn ui_time_entry_t.set_hour(*self, int hour):void {
    self.has_hour = true
    self.hour = hour
    self.afternoon = hour >= 12
}

pub fn ui_time_entry_t.set_afternoon(*self, bool afternoon):void {
    self.afternoon = afternoon
    if self.has_hour { self.hour = self.hour % 12 + 12 * ui_time_input_bit(afternoon) }
}

// Steps `segment`, round from its end to its start.
pub fn ui_time_entry_t.step(*self, int segment, bool up, int minutes, bool twelve):void {
    if segment == UI_TIME_SEGMENT_HOUR {
        // The 12-hour clock goes round within the morning or the afternoon.
        var base = 0
        var count = 24
        if twelve {
            base = 12 * ui_time_input_bit(self.afternoon)
            count = 12
        }
        var at = 0
        if self.has_hour {
            var by = count - 1
            if up { by = 1 }
            at = (self.hour - base + by) % count
        } else if up {
            // From empty to the first the segment shows, 1 or 0, or the last.
            at = ui_time_input_bit(twelve)
        } else if twelve {
            at = 0
        } else {
            at = 23
        }
        self.set_hour(base + at)
        return
    }
    if segment == UI_TIME_SEGMENT_MINUTE {
        var last = 59 / minutes * minutes
        var next = 0
        if self.has_minute {
            var m = self.minute
            if up {
                next = (m / minutes + 1) * minutes
                if next >= 60 { next = 0 }
            } else if m == 0 {
                next = last
            } else {
                next = (m - 1) / minutes * minutes
            }
        } else if !up {
            next = last
        }
        self.has_minute = true
        self.minute = next
        return
    }
    self.set_afternoon(!self.afternoon)
}

// Takes a digit typed in `segment`, and returns whether no other can follow it.
pub fn ui_time_entry_t.digit(*self, int segment, int digit, bool twelve):bool {
    var most = 59
    if segment == UI_TIME_SEGMENT_HOUR {
        most = 23
        if twelve { most = 12 }
    }
    var number = digit
    var full = digit * 10 > most
    if self.has_first && self.first_segment == segment && self.first_digit * 10 + digit <= most {
        number = self.first_digit * 10 + digit
        full = true
    }
    self.has_first = false
    if !full {
        self.has_first = true
        self.first_segment = segment
        self.first_digit = digit
    }
    if segment == UI_TIME_SEGMENT_HOUR {
        // There is no hour 0 on the 12-hour clock: it only leads to one.
        if twelve {
            if number > 0 { self.set_hour(number % 12 + 12 * ui_time_input_bit(self.afternoon)) }
        } else {
            self.set_hour(number)
        }
    } else {
        self.has_minute = true
        self.minute = number
    }
    return full
}

// `text.trim().parse::<u8>()`: -1 if it is not one.
fn ui_time_input_parse_u8(string text):int {
    var n = text.len()
    var i = 0
    for i < n && (text[i] == 32 || (text[i] >= 9 && text[i] <= 13)) {
        i += 1
    }
    for n > i && (text[n - 1] == 32 || (text[n - 1] >= 9 && text[n - 1] <= 13)) {
        n -= 1
    }
    if i < n && text[i] == 43 { i += 1 }
    if i >= n { return -1 }
    var number = 0
    for i < n {
        var c = text[i] as int
        if c < 48 || c > 57 { return -1 }
        number = number * 10 + c - 48
        if number > 255 { return -1 }
        i += 1
    }
    return number
}

// `{number:02}`
fn ui_core_t.ui_time_input_push_two(*self, int number):ui_core_range_t {
    var start = self.text_mark()
    [u8; 2] bytes = []
    bytes[0] = (48 + number / 10 % 10) as u8
    bytes[1] = (48 + number % 10) as u8
    self.write_bytes(&bytes[0] as anyptr, 2)
    return ui_core_range_t{start: start, end: self.text_mark()}
}

// ---------------------------------------------------------------------------
// TimeInput::show
// ---------------------------------------------------------------------------

// TimeInput::show, inside Element::place.
fn ui_core_t.time_input_show(*self, ptr<ui_time_input_t> b):ui_core_response_t {
    self.ctx.composite = true
    var id = self.next_id(UI_KIND_NUMBER)
    var t = &self.theme
    var locale = &self.locale
    var disabled = self.disabled
    var response = self.respond(id, !disabled)
    var twelve = locale.twelve_hour_clock
    var step = b.step_minutes
    [int; 3] segments = []
    var count = 2
    segments[0] = UI_TIME_SEGMENT_HOUR
    segments[1] = UI_TIME_SEGMENT_MINUTE
    if twelve {
        count = 3
        if locale.day_period_first {
            segments[0] = UI_TIME_SEGMENT_PERIOD
            segments[1] = UI_TIME_SEGMENT_HOUR
            segments[2] = UI_TIME_SEGMENT_MINUTE
        } else {
            segments[2] = UI_TIME_SEGMENT_PERIOD
        }
    }
    // The hour stands for the widget, whichever segment comes first, and takes a press on the
    // field.
    var hour_part = id_add(id, UI_TIME_SEGMENT_HOUR as u64)
    if !disabled { self.ctx.add_part(id, hour_part) }
    var pressed = self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == id
    if !disabled && pressed {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = hour_part
        self.ctx.focus_claimed = true
        self.ctx.focus.focus_visible = false
    }
    var before = *b.value
    var at = -1
    if !disabled && self.ctx.focus.focus_set {
        var s = 0
        for s < count {
            if self.ctx.focus.focus == id_add(id, segments[s] as u64) {
                at = s
                break
            }
            s += 1
        }
    }
    var kept = self.local_mut_pair(id, 'entry', ui_time_entry_of(before))
    var entry = *kept
    // A time the app set shows, as does the one kept within the limits once the field is left;
    // part of a time stays.
    if !entry.seen.same(before) || (at < 0 && before.valid) {
        var fresh = ui_time_entry_of(before)
        fresh.current = entry.current
        fresh.stepping = entry.stepping
        entry = fresh
    }
    var edited = false
    // Assistive technology may set a segment that has not the keyboard.
    var a = 0
    for a < count {
        var segment = segments[a]
        a += 1
        var given = self.ctx.take_access_value(id_add(id, segment as u64))
        if !given[0] { continue }
        var number = ui_time_input_parse_u8(given[1])
        if number < 0 { continue }
        if segment == UI_TIME_SEGMENT_HOUR && twelve && number >= 1 && number <= 12 {
            // As the segment reads: on the 12-hour clock, of the morning or afternoon.
            entry.set_hour(number % 12 + 12 * ui_time_input_bit(entry.afternoon))
        } else if segment == UI_TIME_SEGMENT_HOUR && !twelve && number < 24 {
            entry.set_hour(number)
        } else if segment == UI_TIME_SEGMENT_MINUTE && number < 60 {
            entry.has_minute = true
            entry.minute = number
        } else {
            continue
        }
        edited = true
    }
    if at >= 0 {
        var from = at
        var to = from
        if entry.has_first && entry.first_segment != segments[to] { entry.has_first = false }
        var last = count - 1
        var keys = self.ctx.input.widget_keys()
        var k = 0
        for k < keys.len() {
            var key = keys[k]
            k += 1
            if key == KEY_UP || key == KEY_DOWN {
                entry.step(segments[to], key == KEY_UP, step, twelve)
                edited = true
            } else if key == KEY_LEFT {
                if to > 0 { to -= 1 }
            } else if key == KEY_RIGHT {
                if to < last { to += 1 }
            } else if key == KEY_BACKSPACE || key == KEY_DELETE {
                var segment = segments[to]
                if segment == UI_TIME_SEGMENT_HOUR {
                    entry.has_hour = false
                } else if segment == UI_TIME_SEGMENT_MINUTE {
                    entry.has_minute = false
                } else {
                    continue
                }
                edited = true
            } else if key == KEY_ENTER {
                response.submitted = true
                continue
            } else {
                continue
            }
            entry.has_first = false
        }
        var text = self.ctx.input.widget_text()
        var i = 0
        for i < text.len() {
            var decoded = ui_utf8_at(text, i)
            var c = decoded[0]
            i = decoded[1]
            var segment = segments[to]
            if segment == UI_TIME_SEGMENT_PERIOD {
                var afternoon = ui_time_afternoon_of(c, locale.am, locale.pm)
                if afternoon >= 0 {
                    entry.set_afternoon(afternoon == 1)
                    edited = true
                }
                continue
            }
            var digit = ui_time_digit_of(c)
            if digit >= 0 {
                edited = true
                if entry.digit(segment, digit, twelve) && to < last { to += 1 }
            } else if c == 58 || c == 0xff1a || c == 32 {
                if to < last { to += 1 }
                entry.has_first = false
            }
        }
        if to != from {
            self.ctx.focus.focus = id_add(id, segments[to] as u64)
            at = to
        }
    }
    if at >= 0 { entry.current = segments[at] }
    // The segments lie over the field, which is hovered with them, as for its tooltip.
    var hot = self.ctx.hovered()
    if !disabled && hot[0] {
        var h = 0
        for h < count {
            if hot[1] == id_add(id, segments[h] as u64) { response.hovered = true }
            h += 1
        }
    }
    var hover_to = 0.0 as f32
    if response.hovered { hover_to = 1.0 }
    var hover = self.animate(id, 0, hover_to)
    var ring_to = 0.0 as f32
    if at >= 0 { ring_to = 1.0 }
    var ring = self.animate(id, 1, ring_to)
    var font = ui_size_font(b.size, *t)
    var height = ui_size_height(b.size, *t)
    // A growing width goes to the whole and the field fills it; any other to the field.
    var outer = sizing_fit()
    var has_inner = b.has_width
    var inner = b.width
    if b.has_width && (b.width.kind == SIZING_GROW || b.width.kind == SIZING_PERCENT) {
        outer = b.width
        inner = sizing_fill()
    }
    var whole = self.open_plain(style_row().with_gap(t.spacing / 2.0).w(outer))
    var style = style_row().h_px(height).px(ui_size_padding(b.size, *t) * 12.0 / 14.0 - 1.0).items_center().bg(t.surface).rounded(t.radius).field_frame(*t, hover, ring, ring, self.invalid).dimmed(*t, disabled)
    if has_inner { style = style.w(inner) }
    var node = self.open_box(&style, false)
    if !disabled { self.widget_add(id, node) }
    var digits = self.measure(self.push_text('00'), font)
    var keyset = ui_time_input_keys()
    self.nested_enter(id)
    var n = 0
    for n < count {
        var segment = segments[n]
        if n > 0 {
            if segment == UI_TIME_SEGMENT_MINUTE {
                self.text_leaf_range(self.push_text(':'), font, t.muted_foreground, false)
            } else {
                self.leaf_plain(style_default().w_px(2.0))
            }
        }
        n += 1
        var sid = id_add(id, segment as u64)
        var focused = self.take_focus(sid, keyset)[0]
        // Marked too while a button steps it.
        var marked = focused || (entry.stepping && entry.current == segment)
        var shade = 0.0 as f32
        if marked { shade = 0.18 }
        var cell_style = style_row().h_px(height - 8.0).px(1.0).center().rounded(t.radius_sm).bg(t.accent.alpha(shade))
        if segment != UI_TIME_SEGMENT_PERIOD { cell_style.min_width = digits + 2.0 }
        var cell = self.open_box(&cell_style, false)
        self.interactive(sid, cell)
        // What the segment shows, and whether that is a value.
        var has_shown = false
        var shown = 0
        if segment == UI_TIME_SEGMENT_MINUTE {
            has_shown = entry.has_minute
            shown = entry.minute
        } else {
            has_shown = entry.has_hour
            shown = entry.hour
            if segment == UI_TIME_SEGMENT_HOUR && twelve { shown = (shown + 11) % 12 + 1 }
        }
        var color = t.muted_foreground
        if has_shown { color = t.foreground }
        var text = ui_core_range_t{}
        if segment == UI_TIME_SEGMENT_PERIOD {
            if entry.afternoon {
                text = self.push_text(locale.pm)
            } else {
                text = self.push_text(locale.am)
            }
        } else if has_shown {
            text = self.ui_time_input_push_two(shown)
        } else {
            text = self.push_text('--')
        }
        self.text_leaf_range(text, font, color, false)
        self.tree.close()
        // Typed digits come as text; Nax has no Context::ime to bring up a phone's keyboard.
        var name = locale.day_period
        var least = 0.0 as f64
        var most = 0.0 as f64
        if segment == UI_TIME_SEGMENT_HOUR {
            name = locale.hour
            most = 23.0
            if twelve {
                least = 1.0
                most = 12.0
            }
        } else if segment == UI_TIME_SEGMENT_MINUTE {
            name = locale.minute
            most = 59.0
        }
        var label = self.push_text(name)
        var access = self.describe(sid, cell, ACCESS_ROLE_SPIN_BUTTON)
        access.label = label
        access.set_owner(id)
        access.disabled = self.disabled
        // An empty segment has no value to read out.
        if has_shown || segment == UI_TIME_SEGMENT_PERIOD { access.value = text }
        if segment != UI_TIME_SEGMENT_PERIOD && has_shown { access.set_numeric(shown as f64, least, most) }
    }
    self.nested_leave()
    self.tree.close()
    var stepping = false
    if b.steppers {
        // As a number input's: they step as they are held, and stop at the limits.
        var shown_time = entry.time()
        self.nested_enter(id)
        var u = 0
        for u < 2 {
            var up = u == 1
            u += 1
            var label = locale.decrease
            var icon = icons.ICON_MINUS
            var limit = b.min_time
            if up {
                label = locale.increase
                icon = icons.ICON_PLUS
                limit = b.max_time
            }
            var at_end = false
            if shown_time.valid && limit.valid {
                if up {
                    at_end = shown_time.key() >= limit.key()
                } else {
                    at_end = shown_time.key() <= limit.key()
                }
            }
            var button = self.button(label).icon(icon_named(icon)).icon_only().tooltip(label).control_size(b.size).disabled(at_end).response()
            stepping = stepping || button.focused
            if self.stepper_steps(button) {
                entry.has_first = false
                edited = true
                entry.step(entry.current, up, step, twelve)
                self.ctx.relayout = true
            }
        }
        self.nested_leave()
    }
    self.tree.close()
    // After its parts, so that what is said of the widget goes to the whole.
    var group = self.describe(id, whole, ACCESS_ROLE_GROUP)
    group.disabled = self.disabled
    // Written only as the user changes it, so a time outside the limits stays until then.
    var time = before
    if edited {
        time = entry.time()
        if time.valid && b.min_time.valid && time.key() < b.min_time.key() { time = b.min_time }
        if time.valid && b.max_time.valid && time.key() > b.max_time.key() { time = b.max_time }
    }
    response.changed = !time.same(before)
    if response.changed { *b.value = time }
    entry.seen = time
    entry.stepping = stepping
    *kept = entry
    return response
}
