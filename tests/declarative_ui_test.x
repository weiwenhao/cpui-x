import cpui.core as core
import cpui.render as r

int passed = 0
int failed = 0

fn check(bool cond, string label) {
    if cond {
        passed = passed + 1
    } else {
        println('FAIL:', label)
        failed = failed + 1
    }
}

type demo_app_t:core.app_t = struct {
    int clicks
    bool agree
    bool switched
    bool toggled
    int plan
    f64 slider_val
    bool want_quit
    bool scheduled_wake
    bool show_overlay
    string input
    r.rect_t button_rect
    r.rect_t check_rect
    r.rect_t switch_rect
    r.rect_t toggle_rect
    r.rect_t radio_rect
    r.rect_t input_rect
    r.rect_t card_rect
    bool card_hovered
    u64 keyed_button_a
    u64 keyed_button_b
    int overlay_children
}

pub fn demo_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().p(16.0 as f32).gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Declarative UI').show()
        ui.text('Muted subtitle').muted().show()

        ui.row().gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            var br = ui.button('Click me').primary().response()
            self.button_rect = br.rect()
            if br.clicked { self.clicks += 1 }

            var cr = ui.checkbox_mut(&self.agree, 'Agree').response()
            self.check_rect = cr.rect()

            var sr = ui.switch_mut(&self.switched, 'Switch').response()
            self.switch_rect = sr.rect()
        })

        ui.row().gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            var tr = ui.toggle_mut(&self.toggled, 'Toggle').outline().response()
            self.toggle_rect = tr.rect()

            var rr = ui.radio(&self.plan, 1, 'Choice').response()
            self.radio_rect = rr.rect()

            ui.slider_mut(&self.slider_val, 0.0, 100.0, false).w(core.sizing_fixed(120.0 as f32)).show()
        })

        ui.row().w_px(320.0 as f32).gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            self.input_rect = ui.text_input(&self.input).placeholder('Type here').response().rect()
            ui.button('Send').show()
        })

        var card_r = ui.column().w_px(180.0 as f32).p(8.0 as f32).bg(r.color_hex(0xf4f4f5)).hover(fn(core.style_t s):core.style_t {
            return s.bg(r.color_hex(0xe4e4e7))
        }).children_with_response(fn(ptr<core.ui_core_t> ui) {
            ui.text('Interactive card').show()
        })
        self.card_rect = card_r.rect()
        self.card_hovered = card_r.hovered

        ui.key(1 as u64, fn(ptr<core.ui_core_t> ui) {
            self.keyed_button_a = ui.button('Item').response().id
        })
        ui.key(2 as u64, fn(ptr<core.ui_core_t> ui) {
            self.keyed_button_b = ui.button('Item').response().id
        })
    })

    if self.show_overlay {
        ui.overlay(core.place_center()).children(fn(ptr<core.ui_core_t> ui) {
            self.overlay_children += 1
            ui.text('Overlay body').show()
        })
    }

    if !self.scheduled_wake {
        self.scheduled_wake = true
        ui.wake_at(50.0)
    }
    if self.want_quit {
        ui.quit()
    }
}

fn click_center(ptr<core.app_runner_t> runner, r.rect_t rect, f64 t0):void {
    var cx = rect.x + rect.w * (0.5 as f32)
    var cy = rect.y + rect.h * (0.5 as f32)
    runner.push_event(core.app_runner_event_pointer_move(cx, cy))
    runner.push_event(core.app_runner_event_pointer_down(cx, cy))
    runner.run_frame(t0)
    runner.push_event(core.app_runner_event_pointer_up(cx, cy))
    runner.run_frame(t0 + 0.016)
}

fn test_declarative_app_and_widgets() {
    var app = demo_app_t{
        input: '',
        slider_val: 25.0,
    }
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 640.0 as f32, 420.0 as f32)
    runner.start()

    var out0 = runner.run_frame(1.0)
    check(runner.last_build_ok, 'first declarative frame builds cleanly')
    check(out0.has_wake && out0.wake == 50.0, 'ui.wake_at propagates to FrameOutput')
    // Response::rect() returns the previous frame's laid-out rect (empty on frame 0).
    runner.run_frame(1.016)
    check(app.button_rect.w > 0.0 && app.button_rect.h > 0.0, 'button laid out via .response().rect()')
    check(app.check_rect.w > 0.0 && app.switch_rect.w > 0.0, 'checkbox_mut and switch_mut laid out')
    check(app.toggle_rect.w > 0.0 && app.radio_rect.w > 0.0, 'toggle_mut and radio laid out')
    check(app.input_rect.w > 0.0 && app.card_rect.w > 0.0, 'text_input and card laid out')
    check(app.keyed_button_a != 0 as u64 && app.keyed_button_a != app.keyed_button_b, 'ui.key scopes distinct ids')

    // Click primary button
    click_center(&runner, app.button_rect, 2.0)
    check(app.clicks == 1, 'clicking primary button increments clicks')

    // Click checkbox_mut, switch_mut, toggle_mut, radio
    click_center(&runner, app.check_rect, 3.0)
    check(app.agree, 'checkbox_mut writes back true on click')
    click_center(&runner, app.switch_rect, 4.0)
    check(app.switched, 'switch_mut writes back true on click')
    click_center(&runner, app.toggle_rect, 5.0)
    check(app.toggled, 'toggle_mut writes back true on click')
    click_center(&runner, app.radio_rect, 6.0)
    check(app.plan == 1, 'radio writes its value back on click')

    // Hover interactive card with closure hover look
    var card_x = app.card_rect.x + app.card_rect.w * (0.5 as f32)
    var card_y = app.card_rect.y + app.card_rect.h * (0.5 as f32)
    runner.push_event(core.app_runner_event_pointer_move(card_x, card_y))
    runner.run_frame(7.0)
    check(app.card_hovered, 'children_with_response + .hover(fn) reports hover')

    // Focus and type into text_input
    click_center(&runner, app.input_rect, 8.0)
    runner.push_event(core.app_runner_event_text('abc'))
    runner.run_frame(9.0)
    check(app.input == 'abc', 'ui.text_input(&self.input) writes back typed text')

    // Overlay closure
    app.show_overlay = true
    runner.run_frame(10.0)
    check(runner.last_build_ok && app.overlay_children > 0, 'ui.overlay(place).children(fn) runs and builds')

    // ui.quit()
    app.want_quit = true
    var qout = runner.run_frame(11.0)
    check(qout.quit && !runner.running, 'ui.quit() requests quit and stops runner')
}

fn main() {
    test_declarative_app_and_widgets()
    println(passed, 'passed,', failed, 'failed')
}
