mod core

import libc

// Port of crates/cpui/src/app/touch.rs: finger events become taps, drag scrolls and long presses.
// Instant is f64 seconds, as the frame clock; Options are has_* flags.
//
// The window feeds it: start, moved and end for each touch event, and poll each time the event
// loop waits (app/view.rs). AppKit gives a Mac no touch screen, so no native window of nax feeds
// it yet; a backend that reports fingers calls these as view.rs does.

// A press held this long is a secondary press, and its release is not a click.
pub const APP_TOUCH_LONG_PRESS = 0.5

// How long a finger rests without moving before the widget under it looks pressed, and how long
// a widget looks pressed after a tap. The press itself arrives when the finger lifts as a tap.
pub const APP_TOUCH_TAP_TIME = 0.1

// input.rs TOUCH_SLOP.
const APP_TOUCH_SLOP = 8.0

type app_touch_finger_t = struct {
    u64 id
    f32 start_x
    f32 start_y
    bool has_target
    u64 target
    f32 last_x
    f32 last_y
    f64 since
    bool dragging
    // On a widget that handles drags: press arrives on touch down, with no scrolling or long
    // press.
    bool grabbed
    // Long press fired.
    bool held
    // Touch down stopped an active fling: lifting without dragging is not a tap.
    bool caught
    // A second finger came down: the two pinch, and it no longer taps, scrolls or presses.
    bool pinched
}

fn app_touch_finger_t.past_slop(*self, f32 x, f32 y):bool {
    var dx = x - self.start_x
    var dy = y - self.start_y
    return libc.sqrtf(dx * dx + dy * dy) > (APP_TOUCH_SLOP as f32)
}

// Touch: the first two fingers are tracked: one taps, scrolls and presses, two pinch.
pub type app_touch_t = struct {
    bool has_finger
    app_touch_finger_t finger
    // The second finger, while it pinches with the first, and where it is.
    bool has_second
    u64 second
    f32 second_x
    f32 second_y
    // Until when a tapped widget looks pressed.
    bool has_tapped
    f64 tapped
}

fn app_touch_apart(f32 ax, f32 ay, f32 bx, f32 by):f32 {
    var dx = ax - bx
    var dy = ay - by
    return libc.sqrtf(dx * dx + dy * dy)
}

// Touch::start.
pub fn app_touch_t.start(*self, u64 id, f32 x, f32 y, f64 now, ptr<context_core_t> ctx):void {
    if self.has_finger {
        if !self.has_second && !self.finger.pinched {
            self.finger.pinched = true
            self.has_second = true
            self.second = id
            self.second_x = x
            self.second_y = y
            ctx.input.cancel = true
        }
        return
    }
    if self.has_tapped {
        self.has_tapped = false
        ctx.has_touched = false
        ctx.touched = 0
    }
    ctx.input.has_pointer = true
    ctx.input.pointer_x = x
    ctx.input.pointer_y = y
    var hit = ctx.pointer_hit(x, y)
    var grabbed = false
    if hit.has_widget {
        var i = 0
        for i < ctx.grabbers.len() {
            if ctx.grabbers[i] == hit.widget {
                grabbed = true
                break
            }
            i += 1
        }
    }
    var caught = ctx.catch_fling()
    var input = &ctx.input
    input.down = true
    // Drag-grabbing widgets (sliders, scrollbar thumbs, selection handles) receive the press
    // on touch down; other widgets receive it on lift once a tap is distinguished from a
    // scroll drag or long press, so scrolling from an input never focuses it.
    if grabbed { input.pressed = true }
    self.has_finger = true
    self.finger = app_touch_finger_t{
        id: id,
        start_x: x,
        start_y: y,
        has_target: hit.has_widget,
        target: hit.widget,
        last_x: x,
        last_y: y,
        since: now,
        grabbed: grabbed,
        caught: caught,
    }
}

// Touch::moved: beyond TOUCH_SLOP the press is cancelled and movement scrolls.
pub fn app_touch_t.moved(*self, u64 id, f32 x, f32 y, ptr<input_frame_t> input):void {
    if !self.has_finger { return }
    var finger = &self.finger
    if finger.pinched {
        // The two fingers zoom by how much further apart they are, about their middle.
        if !self.has_second { return }
        var ax = finger.last_x
        var ay = finger.last_y
        var bx = self.second_x
        var by = self.second_y
        if id == finger.id {
            finger.last_x = x
            finger.last_y = y
        } else if id == self.second {
            self.second_x = x
            self.second_y = y
        } else {
            return
        }
        var cx = finger.last_x
        var cy = finger.last_y
        var center_x = (cx + self.second_x) / (2.0 as f32)
        var center_y = (cy + self.second_y) / (2.0 as f32)
        var before = app_touch_apart(ax, ay, bx, by)
        if before > (0.0 as f32) {
            input.pinch_by(app_touch_apart(cx, cy, self.second_x, self.second_y) / before, center_x, center_y)
        }
        input.has_pointer = true
        input.pointer_x = center_x
        input.pointer_y = center_y
        return
    }
    if finger.id != id { return }
    var past_slop = finger.past_slop(x, y)
    if !finger.dragging && !finger.grabbed && !finger.held && past_slop {
        finger.dragging = true
        input.cancel = true
    }
    // A grabbed widget dragged past the slop is no longer a caught tap: its lift is not
    // cancelled.
    if finger.grabbed && past_slop { finger.caught = false }
    if finger.dragging {
        input.scroll_x += finger.last_x - x
        input.scroll += finger.last_y - y
        input.touch_scroll = true
    }
    finger.last_x = x
    finger.last_y = y
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

// Touch::end: handles lift and cancel. Returns whether this was the tracked finger.
pub fn app_touch_t.end(*self, u64 id, f32 x, f32 y, bool cancelled, f64 now, ptr<context_core_t> ctx):bool {
    if self.has_second && self.second == id {
        self.has_second = false
        return false
    }
    if !self.has_finger || self.finger.id != id { return false }
    var finger = self.finger
    // A tap is delivered on lift, but cannot move its press to a different control.
    var missed = false
    if !finger.grabbed && !finger.held {
        if finger.past_slop(x, y) {
            missed = true
        } else {
            var hit = ctx.pointer_hit(x, y)
            missed = hit.has_widget != finger.has_target || (hit.has_widget && hit.widget != finger.target)
        }
    }
    var cancel = cancelled || finger.dragging || finger.caught || finger.pinched || missed
    if !(cancel || finger.grabbed || finger.held) {
        ctx.input.pressed = true
        ctx.has_touched = finger.has_target
        ctx.touched = finger.target
        self.has_tapped = true
        self.tapped = now + APP_TOUCH_TAP_TIME
    }
    var input = &ctx.input
    // A long press cancelled its press already; lifting from it drops what it dragged.
    input.cancel = input.cancel || cancel
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    input.released = true
    input.down = false
    self.has_finger = false
    return true
}

// Touch::poll: shows a resting finger's widget pressed, fires a long press, and ends the pressed
// look of a tap, when due. Returns whether to draw a frame, and when to check again, if at all
// (has, time).
pub fn app_touch_t.poll(*self, f64 now, ptr<context_core_t> ctx):(bool, bool, f64) {
    var changed = false
    var has_next = false
    var next = 0.0
    if self.has_tapped {
        if now < self.tapped {
            has_next = true
            next = self.tapped
        } else {
            self.has_tapped = false
            ctx.has_touched = false
            ctx.touched = 0
            changed = true
        }
    }
    if !self.has_finger { return (changed, has_next, next) }
    var finger = &self.finger
    if finger.dragging || finger.grabbed || finger.held || finger.caught || finger.pinched {
        return (changed, has_next, next)
    }
    var rested = finger.since + APP_TOUCH_TAP_TIME
    if now < rested {
        if !has_next || rested < next { next = rested }
        has_next = true
        return (changed, has_next, next)
    }
    var hit = ctx.pointer_hit(finger.last_x, finger.last_y)
    var on_target = hit.has_widget == finger.has_target && (!hit.has_widget || hit.widget == finger.target)
    var pressed = finger.has_target && on_target
    if ctx.has_touched != pressed || (pressed && ctx.touched != finger.target) { changed = true }
    ctx.has_touched = pressed
    if pressed {
        ctx.touched = finger.target
    } else {
        ctx.touched = 0
    }
    var due = finger.since + APP_TOUCH_LONG_PRESS
    if now < due {
        if !has_next || due < next { next = due }
        has_next = true
    } else if on_target {
        finger.held = true
        ctx.input.secondary = true
        ctx.input.cancel = true
        changed = true
    }
    return (changed, has_next, next)
}
