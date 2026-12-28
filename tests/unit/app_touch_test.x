import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui/src/app/touch/tests.rs: finger events become taps, drag scrolls, long presses and
// pinches (core/app_touch.x), alone on a context and then driving whole frames.

const LONG_PRESS = 0.5
const TAP_TIME = 0.1

fn a_tap_presses_on_lift_without_cancelling() {
    var touch = core.app_touch_t{}
    var ctx = core.context_core_new()
    var now = 1.0
    touch.start(1, 10.0, 10.0, now, &ctx)
    tk.check(!ctx.input.pressed && ctx.input.down, 'tap: no press on touch down')
    touch.moved(1, 12.0, 13.0, &ctx.input)
    tk.check(!ctx.input.pressed, 'tap: no press on a small move')
    tk.check(touch.end(1, 12.0, 13.0, false, now, &ctx), 'tap: the tracked finger lifts')
    var input = &ctx.input
    tk.check(input.pressed && input.released && !input.down && !input.cancel, 'tap: pressed and released on lift')
    tk.check(input.scroll == 0.0 && input.scroll_x == 0.0, 'tap: no scroll')
}

fn moving_past_the_slop_scrolls_without_pressing() {
    var touch = core.app_touch_t{}
    var ctx = core.context_core_new()
    var now = 1.0
    touch.start(1, 100.0, 100.0, now, &ctx)
    tk.check(!ctx.input.pressed, 'slop: no press on touch down')
    touch.moved(1, 100.0, 80.0, &ctx.input)
    touch.moved(1, 90.0, 60.0, &ctx.input)
    var input = &ctx.input
    tk.check(!input.pressed && input.cancel && input.touch_scroll, 'slop: cancelled and scrolling')
    // Moving up and left scrolls the content down and right, including the cancelling move.
    tk.check(input.scroll == 40.0 && input.scroll_x == 10.0, 'slop: scrolled by the whole move')
    var polled = touch.poll(now + LONG_PRESS, &ctx)
    tk.check(!polled[0] && !polled[1], 'slop: a scrolling finger never long-presses')
    ctx.input.end_frame()
    tk.check(touch.end(1, 90.0, 60.0, false, now, &ctx), 'slop: the tracked finger lifts')
    tk.check(!ctx.input.pressed && ctx.input.released && ctx.input.cancel, 'slop: the lift is cancelled')
}

fn holding_still_becomes_a_secondary_press() {
    var touch = core.app_touch_t{}
    var ctx = core.context_core_new()
    var now = 1.0
    touch.start(1, 50.0, 50.0, now, &ctx)
    var polled = touch.poll(now, &ctx)
    tk.check(!polled[0] && polled[1] && polled[2] == now + TAP_TIME, 'hold: check again once rested')
    // Without a control under the finger, there is nothing to draw as pressed.
    polled = touch.poll(now + TAP_TIME, &ctx)
    tk.check(!polled[0] && polled[1] && polled[2] == now + LONG_PRESS, 'hold: check again at the long press')
    polled = touch.poll(now + LONG_PRESS, &ctx)
    tk.check(polled[0] && !polled[1], 'hold: the long press fires')
    tk.check(!ctx.input.pressed && ctx.input.secondary && ctx.input.cancel, 'hold: a secondary press')
    // Fires once; later movement does not scroll, and the lift is not a click but a release
    // that drops what the long press started dragging.
    ctx.input.end_frame()
    polled = touch.poll(now + 2.0 * LONG_PRESS, &ctx)
    tk.check(!polled[0] && !polled[1], 'hold: fires once')
    touch.moved(1, 50.0, 90.0, &ctx.input)
    tk.check(ctx.input.scroll == 0.0, 'hold: no scroll after the long press')
    touch.end(1, 50.0, 90.0, false, now, &ctx)
    var input = &ctx.input
    tk.check(!input.pressed && input.released && !input.cancel && !input.secondary, 'hold: a plain release')
}

fn two_fingers_pinch_and_neither_taps_or_scrolls() {
    var touch = core.app_touch_t{}
    var ctx = core.context_core_new()
    var now = 1.0
    touch.start(1, 100.0, 100.0, now, &ctx)
    ctx.input.end_frame()
    touch.start(2, 140.0, 100.0, now, &ctx)
    tk.check(ctx.input.cancel && !ctx.input.pressed, 'pinch: a second finger cancels')
    // Twice as far apart, about their middle; a third finger is ignored.
    touch.moved(2, 180.0, 100.0, &ctx.input)
    touch.moved(3, 0.0, 0.0, &ctx.input)
    tk.check(ctx.input.has_pinch, 'pinch: a pinch')
    var pinch = ctx.input.pinch
    tk.check(pinch.factor == 2.0 && pinch.center_x == 140.0 && pinch.center_y == 100.0, 'pinch: twice, about the middle')
    tk.check(ctx.input.scroll == 0.0 && !ctx.input.touch_scroll, 'pinch: no scroll')
    ctx.input.end_frame()
    tk.check(!touch.end(2, 180.0, 100.0, false, now, &ctx), 'pinch: the second finger is not the tracked one')
    tk.check(touch.end(1, 100.0, 100.0, false, now, &ctx), 'pinch: the first finger is')
    tk.check(!ctx.input.pressed && ctx.input.cancel, 'pinch: no tap')
}

type mobile_form_t:core.app_t = struct {
    string text
    f64 slider
    int clicks
    bool pressed
    bool hovered
    // How many times `ui` ran.
    int passes
    r.rect_t input_rect
    r.rect_t slider_rect
    r.rect_t button_rect
    f32 first_item_y
}

pub fn mobile_form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.passes += 1
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(16.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
            var first = ui.text('Top').response()
            self.first_item_y = first.rect().y
            var i = 0
            for i < 5 {
                ui.text(tk.cat('Intro ', tk.itoa(i))).show()
                i += 1
            }
            self.input_rect = ui.text_input(&self.text).w_fill().response().rect()
            self.slider_rect = ui.slider_mut(&self.slider, 0.0, 100.0, false).w_fill().response().rect()
            var btn = ui.button('Save').response()
            self.button_rect = btn.rect()
            if btn.clicked { self.clicks += 1 }
            self.pressed = btn.pressed
            self.hovered = btn.hovered
            i = 0
            for i < 30 {
                ui.text(tk.cat('Row ', tk.itoa(i))).show()
                i += 1
            }
        })
    })
}

fn mobile_form():mobile_form_t {
    return mobile_form_t{text: 'hello world', slider: 20.0}
}

// TouchDriver: frames offscreen, 360 × 480, with fingers.
type driver_t = struct {
    core.offscreen_t target
    core.app_runner_t runner
    core.app_touch_t touch
    f64 now
}

fn driver_with(core.app_runner_app_t app):driver_t {
    var d = driver_t{
        target: core.offscreen_new(360.0, 480.0, 1.0),
        runner: core.app_runner_new_theme(app, 360.0, 480.0, tk.theme_light()),
        now: 1.0,
    }
    d.runner.start()
    d.frame(0.016)
    d.frame(0.016)
    return d
}

fn driver_t.ctx(*self):ptr<core.context_core_t> {
    return &self.runner.ui.ctx
}

fn driver_t.frame(*self, f64 dt):core.frame_output_t {
    self.now += dt
    return self.target.frame(&self.runner, self.now)
}

fn driver_t.start(*self, u64 id, (f32, f32) at):core.frame_output_t {
    self.runner.ui.ctx.input.touch = true
    self.touch.start(id, at[0], at[1], self.now, &self.runner.ui.ctx)
    return self.frame(0.016)
}

fn driver_t.move_to(*self, u64 id, (f32, f32) at):core.frame_output_t {
    self.runner.ui.ctx.input.touch = true
    self.touch.moved(id, at[0], at[1], &self.runner.ui.ctx.input)
    return self.frame(0.016)
}

fn driver_t.end(*self, u64 id, (f32, f32) at):core.frame_output_t {
    self.runner.ui.ctx.input.touch = true
    var lifted = self.touch.end(id, at[0], at[1], false, self.now, &self.runner.ui.ctx)
    var out = self.frame(0.016)
    if lifted { self.runner.ui.ctx.input.has_pointer = false }
    return out
}

// Lets `seconds` pass with the finger where it is, then draws.
fn driver_t.wait(*self, f64 seconds):core.frame_output_t {
    self.now += seconds
    self.touch.poll(self.now, &self.runner.ui.ctx)
    return self.frame(0.0)
}

fn driver_t.menu_button(*self, string label):(f32, f32) {
    var tree = self.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == core.ACCESS_ROLE_BUTTON && n.has_label && n.label == label {
            return (n.bounds.x + n.bounds.w / 2.0, n.bounds.y + n.bounds.h / 2.0)
        }
        i += 1
    }
    tk.fail('no button in the edit menu named', label)
    return (0.0 as f32, 0.0 as f32)
}

fn center(r.rect_t rect):(f32, f32) {
    return (rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

fn abs(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn scrolling_from_a_text_input_does_not_focus_it_or_open_ime() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var start_y = app.button_rect.y
    var at = center(app.input_rect)

    // Dragging vertically starting on the input scrolls without ever focusing or opening IME.
    var out = d.start(1, at)
    tk.check(!out.ime, 'touch down on input must not open IME')
    out = d.move_to(1, (at[0], at[1] - 4.0))
    tk.check(!out.ime, 'small jitter within slop must not open IME')
    out = d.move_to(1, (at[0], at[1] - 30.0))
    tk.check(!out.ime, 'scrolling from the input: no IME at 30')
    out = d.move_to(1, (at[0], at[1] - 70.0))
    tk.check(!out.ime, 'scrolling from the input: no IME at 70')
    out = d.end(1, (at[0], at[1] - 110.0))
    tk.check(!out.ime, 'ending a scroll drag must not focus the input')
    tk.check(app.button_rect.y < start_y - 50.0, 'the page scrolled')
    tk.check(out.repaint, 'fast drag launches a fling')

    // Catching the active fling on the button or input stops the fling without clicking/focusing.
    var btn_at = center(app.button_rect)
    out = d.start(2, btn_at)
    tk.check(!out.ime, 'catching the fling: no IME on touch down')
    var caught_y = app.button_rect.y
    out = d.end(2, btn_at)
    tk.check(!out.ime, 'catching the fling: no IME on lift')
    tk.check(app.clicks == 0, 'catching a fling must not click')
    d.frame(0.016)
    tk.check(abs(app.button_rect.y - caught_y) < 0.5, 'fling stopped')
}

fn tapping_a_text_input_focuses_it_on_lift_and_scrolling_elsewhere_keeps_focus() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var at = center(app.input_rect)

    // Tap focuses on lift, not on touch down.
    var down = d.start(1, at)
    tk.check(!down.ime, 'tap on the input: no IME on touch down')
    var up = d.end(1, (at[0] + 2.0, at[1] + 1.0))
    tk.check(up.ime, 'tap lift focuses the input')

    d.runner.ui.ctx.input.push_text('!')
    d.frame(0.016)
    tk.check(app.text == 'hello world!', 'the focused input takes text')

    // Starting a scroll outside the focused input keeps focus instead of flickering it off.
    var outside = (200.0 as f32, 350.0 as f32)
    var out = d.start(2, outside)
    tk.check(out.ime, 'touch down outside must not blur before disambiguation')
    out = d.move_to(2, (outside[0], outside[1] - 40.0))
    tk.check(out.ime, 'scrolling outside keeps the IME')
    out = d.end(2, (outside[0], outside[1] - 80.0))
    tk.check(out.ime, 'scrolling does not blur the focused input')

    // Tapping outside blurs the input and closes IME.
    d.start(3, outside)
    out = d.end(3, outside)
    tk.check(!out.ime, 'tapping outside blurs the input')
}

fn grabbed_slider_responds_immediately_on_touch_down() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var slider = app.slider_rect
    var start_at = (slider.x + slider.w * 0.2, slider.y + slider.h / 2.0)
    var end_at = (slider.x + slider.w * 0.8, slider.y + slider.h / 2.0)
    var start_y = app.first_item_y

    d.start(1, start_at)
    tk.check(d.runner.ui.ctx.has_active, 'grabbed slider activates on touch down')
    d.move_to(1, end_at)
    d.end(1, end_at)
    tk.check(app.slider > 70.0, 'the slider moved with the finger')
    tk.check(app.first_item_y == start_y, 'dragging slider did not scroll')
}

fn long_press_edit_menu_works_with_deferred_touch_press() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var input = app.input_rect
    var at = (input.x + 16.0, input.y + input.h / 2.0)

    d.start(1, at)
    d.now += LONG_PRESS
    var polled = d.touch.poll(d.now, &d.runner.ui.ctx)
    tk.check(polled[0], 'the long press fires')
    d.frame(0.016)
    d.end(1, at)
    d.frame(0.016)

    // Tapping "Select All" and "Cut" across separate down/up frames keeps the menu visible on down.
    var select_all = d.menu_button('Select All')
    d.start(2, select_all)
    tk.check(d.runner.ui.ctx.touch.menu.len() > 0, 'menu stays open while finger is down on a menu button')
    d.end(2, select_all)
    d.frame(0.016)

    var cut = d.menu_button('Cut')
    d.start(3, cut)
    d.end(3, cut)
    d.frame(0.016)
    tk.check(app.text == '', 'select all and cut empty the input')
}

fn a_widget_looks_pressed_while_a_finger_rests_on_it_and_after_a_tap() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var at = center(app.button_rect)
    d.start(1, at)
    tk.check(!app.pressed, 'not before the finger rests')
    d.wait(0.1)
    tk.check(app.pressed, 'resting')
    d.move_to(1, (at[0], at[1] - 30.0))
    tk.check(!app.pressed, 'scrolling')
    d.end(1, (at[0], at[1] - 30.0))
    tk.check(app.clicks == 0, 'a scroll is no click')

    // A quick tap clicks at once and looks pressed for a moment.
    var app2 = mobile_form()
    var d2 = driver_with(core.app_runner_app_for(&app2))
    at = center(app2.button_rect)
    d2.start(1, at)
    d2.end(1, at)
    tk.check(app2.clicks == 1 && app2.pressed, 'a tap clicks and looks pressed')
    d2.wait(0.1)
    tk.check(!app2.pressed, 'then no longer')
}

fn a_tap_cannot_switch_controls_before_lift() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var button = app.button_rect
    var x = center(button)[0]
    var inside = (x, button.y + 2.0)
    var outside = (x, button.y - 2.0)
    var k = 0
    for k < 2 {
        var start = outside
        var end = inside
        if k == 1 {
            start = inside
            end = outside
        }
        d.start(1, start)
        d.end(1, end)
        tk.check(app.clicks == 0, 'a tap must not cross the control boundary')

        d.start(1, start)
        d.move_to(1, end)
        d.touch.poll(d.now + LONG_PRESS, &d.runner.ui.ctx)
        tk.check(!d.runner.ui.ctx.input.secondary, 'crossing: no long press')
        tk.check(!d.runner.ui.ctx.has_touched, 'crossing: nothing looks pressed')
        d.end(1, end)
        k += 1
    }

    // Movement entirely within a control is still a tap.
    d.start(1, inside)
    d.end(1, (x + 4.0, inside[1]))
    tk.check(app.clicks == 1, 'movement within a control is still a tap')
}

fn a_scrolling_finger_hovers_nothing_and_builds_once_per_frame() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var at = center(app.button_rect)
    d.start(1, at)
    d.move_to(1, (at[0], at[1] - 10.0))
    // Each move of the scrolling finger draws one pass, as does a frame while it rests.
    [f32; 3] tos = [20.0, -1.0, 30.0]
    var k = 0
    for k < 3 {
        var passes = app.passes
        if tos[k] < 0.0 {
            d.frame(0.016)
        } else {
            d.move_to(1, (at[0], at[1] - tos[k]))
        }
        tk.check(app.passes == passes + 1 && !app.hovered, tk.cat('one pass, no hover, step ', tk.itoa(k)))
        k += 1
    }
}

fn a_finger_touches_without_hovering() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    var at = center(app.button_rect)
    d.start(1, at)
    tk.check(!app.hovered, 'touch down')
    d.wait(0.1)
    tk.check(app.pressed && !app.hovered, 'resting')
    d.end(1, at)

    // A mouse over the same place hovers it.
    var input = &d.runner.ui.ctx.input
    input.touch = false
    input.has_pointer = true
    input.pointer_x = at[0]
    input.pointer_y = at[1]
    d.frame(0.016)
    tk.check(app.hovered, 'a mouse hovers')
}

fn dragging_a_grabbed_widget_that_caught_a_fling_is_not_cancelled() {
    var app = mobile_form()
    var d = driver_with(core.app_runner_app_for(&app))
    // Fling the page, then catch it on the slider and drag that.
    var at = center(app.input_rect)
    d.start(1, at)
    d.move_to(1, (at[0], at[1] - 30.0))
    d.move_to(1, (at[0], at[1] - 70.0))
    tk.check(d.end(1, (at[0], at[1] - 110.0)).repaint, 'the page flings')
    at = center(app.slider_rect)
    d.start(2, at)
    d.move_to(2, (at[0] + 40.0, at[1]))
    tk.check(d.touch.end(2, at[0] + 40.0, at[1], false, d.now, &d.runner.ui.ctx), 'the slider finger lifts')
    tk.check(!d.runner.ui.ctx.input.cancel, 'the drag of the slider is not cancelled')
}

// A card to drag onto a bin, above rows that make the page scroll.
type board_t:core.app_t = struct {
    r.rect_t card
    r.rect_t bin
    bool has_dropped
    u32 dropped
}

pub fn board_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(16.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
            var card = ui.button('Card').response()
            ui.drag_source(&card, fn():u32 {
                return 7 as u32
            })
            var bin = ui.button('Bin').response()
            var target = ui.drop_target<u32>(&bin)
            var v = target.drop<u32>()
            if !self.has_dropped && v != null {
                self.has_dropped = true
                self.dropped = *v
            }
            self.card = card.rect()
            self.bin = bin.rect()
            var i = 0
            for i < 30 {
                ui.text(tk.cat('Row ', tk.itoa(i))).show()
                i += 1
            }
        })
    })
}

fn a_finger_drags_after_a_long_press_and_scrolls_without_one() {
    var app = board_t{}
    var d = driver_with(core.app_runner_app_for(&app))
    var card = center(app.card)
    var top = app.card.y
    d.start(1, card)
    d.move_to(1, (card[0], card[1] - 4.0))
    d.move_to(1, (card[0], card[1] - 30.0))
    d.end(1, (card[0], card[1] - 30.0))
    tk.check(app.card.y < top, 'moved at once, the finger scrolls')
    tk.check(!app.has_dropped, 'a scroll drops nothing')
    card = center(app.card)
    var bin = center(app.bin)
    d.start(1, card)
    d.wait(LONG_PRESS)
    d.move_to(1, bin)
    d.end(1, bin)
    tk.check(app.has_dropped && app.dropped == 7, 'after a long press, it drags and drops')
}

// A list, and a button outside it.
type list_above_t:core.app_t = struct {
    r.rect_t list
    r.rect_t button
    // The first row the list shows.
    int first
    int clicks
    int menus
}

pub fn list_above_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().fill().p(16.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        self.first = 1 << 62
        var list = ui.list(200).row_height(28.0).h(core.sizing_fixed(160.0)).show(fn(ptr<core.ui_core_t> ui, int row) {
            if row < self.first { self.first = row }
            ui.text(tk.cat('Row ', tk.itoa(row))).show()
        })
        var button = ui.button('Outside').response()
        self.list = list.response.rect()
        self.button = button.rect()
        if button.clicked { self.clicks += 1 }
        if button.secondary_clicked { self.menus += 1 }
    })
}

fn fling(ptr<driver_t> d, ptr<list_above_t> app) {
    var at = center(app.list)
    d.start(1, at)
    d.move_to(1, (at[0], at[1] - 30.0))
    d.move_to(1, (at[0], at[1] - 80.0))
    d.end(1, (at[0], at[1] - 130.0))
}

fn a_press_outside_a_flinging_list_reaches_its_widget_and_the_fling_goes_on() {
    var app = list_above_t{}
    var d = driver_with(core.app_runner_app_for(&app))
    var button = center(app.button)
    fling(&d, &app)
    d.start(2, button)
    d.end(2, button)
    var first = app.first
    d.frame(0.016)
    tk.check(app.first > first, 'the fling goes on after a tap outside')
    fling(&d, &app)
    d.start(3, button)
    d.wait(LONG_PRESS)
    d.end(3, button)
    tk.check(app.clicks == 1 && app.menus == 1, 'the tap and the long press arrive')
}

fn main() {
    a_tap_presses_on_lift_without_cancelling()
    moving_past_the_slop_scrolls_without_pressing()
    holding_still_becomes_a_secondary_press()
    two_fingers_pinch_and_neither_taps_or_scrolls()
    scrolling_from_a_text_input_does_not_focus_it_or_open_ime()
    tapping_a_text_input_focuses_it_on_lift_and_scrolling_elsewhere_keeps_focus()
    grabbed_slider_responds_immediately_on_touch_down()
    long_press_edit_menu_works_with_deferred_touch_press()
    a_widget_looks_pressed_while_a_finger_rests_on_it_and_after_a_tap()
    a_tap_cannot_switch_controls_before_lift()
    a_scrolling_finger_hovers_nothing_and_builds_once_per_frame()
    a_finger_touches_without_hovering()
    dragging_a_grabbed_widget_that_caught_a_fling_is_not_cancelled()
    a_finger_drags_after_a_long_press_and_scrolls_without_one()
    a_press_outside_a_flinging_list_reaches_its_widget_and_the_fling_goes_on()
    tk.report('u_app_touch')
}
