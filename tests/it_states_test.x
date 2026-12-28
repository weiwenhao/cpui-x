import cpui.core as core
import cpui.render as r
import cpui.icons as icons
import cpui.testkit as tk

// tests/integration/states.rs: hover, press and focus-within looks with motion, and clickable
// containers.

u32 BASE = 0xffffff
u32 HOVER = 0x102030
u32 ACTIVE = 0x405060

type card_t:core.app_t = struct {
    string text
    core.ui_core_response_t card
    int card_clicks
    int button_clicks
    // An icon, a progress bar and a spinner in the card, with whether each is hovered; and an
    // icon on its own.
    [r.rect_t; 3] shows
    [bool; 3] hovered
    r.rect_t alone
    int alone_clicks
}

pub fn card_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var card = ui.column().w_px(200.0).h_px(120.0).p(10.0).gap(10.0).bg(r.color_hex(BASE)).hover(fn(core.style_t s):core.style_t {
        return s.bg(r.color_hex(HOVER))
    }).active(fn(core.style_t s):core.style_t {
        return s.bg(r.color_hex(ACTIVE))
    }).focus_within(fn(core.style_t s):core.style_t {
        return s.border(4.0, r.color_hex(0xff0000))
    }).children_with_response(fn(ptr<core.ui_core_t> ui) {
        if ui.button('按钮').clicked() { self.button_clicks += 1 }
        ui.text_input(&self.text).show()
        ui.row().gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            var icon = ui.icon(icons.ICON_FOLDER).response()
            var progress = ui.progress(0.5).w(core.sizing_fixed(40.0)).response()
            var spinner = ui.spinner().response()
            self.shows[0] = icon.rect()
            self.hovered[0] = icon.hovered
            self.shows[1] = progress.rect()
            self.hovered[1] = progress.hovered
            self.shows[2] = spinner.rect()
            self.hovered[2] = spinner.hovered
        })
    })
    if card.clicked { self.card_clicks += 1 }
    self.card = card
    var alone = ui.icon(icons.ICON_FOLDER).response()
    self.alone = alone.rect()
    if alone.clicked { self.alone_clicks += 1 }
}

fn card(ptr<card_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 300.0, 200.0)
}

// Inside the bottom right corner: the plain card background.
f32 CORNER_X = 190.0
f32 CORNER_Y = 110.0

fn color(ptr<tk.harness_t> h):u32 {
    return h.pixel(CORNER_X, CORNER_Y)
}

// The border at the top left.
fn edge(ptr<tk.harness_t> h):u32 {
    return h.pixel(1.0, 1.0)
}

fn hover_and_press_change_the_look_and_reach_ancestors() {
    var app = card_t{}
    var h = card(&app)
    tk.check(color(&h) == BASE, 'hover: the base look')
    h.move_to(CORNER_X, CORNER_Y)
    tk.check(color(&h) == HOVER, 'hover: the hover look')
    tk.check(app.card.hovered, 'hover: the card is hovered')
    // Over its button the card is still hovered.
    var button = h.get(core.ACCESS_ROLE_BUTTON, '按钮').center()
    h.move_to(button[0], button[1])
    tk.check(color(&h) == HOVER, 'hover: still the hover look over the button')
    tk.check(app.card.hovered, 'hover: the card is hovered over its button')
    h.press_at(button[0], button[1])
    tk.check(color(&h) == ACTIVE, 'hover: a press on the button reaches the card')
    h.release_at(button[0], button[1])
    tk.check(color(&h) == HOVER, 'hover: back to hover once let go')
    h.move_to(290.0, 190.0)
    tk.check(color(&h) == BASE, 'hover: the base look once the pointer leaves')
}

fn clicks_on_a_control_inside_belong_to_it_and_on_a_decoration_to_the_card() {
    var app = card_t{}
    var h = card(&app)
    h.click_at(CORNER_X, CORNER_Y)
    tk.check(app.card_clicks == 1, 'clicks: a click on the card\'s empty area')
    h.click(core.ACCESS_ROLE_BUTTON, '按钮')
    tk.check(app.button_clicks == 1, 'clicks: the button takes its click')
    tk.check(app.card_clicks == 1, 'clicks: a click on the button goes to the button')
    // What only shows something: the card takes its click, and it is hovered for a tooltip.
    var i = 0
    for i < 3 {
        var shown = tk.rect_center(app.shows[i])
        h.move_to(shown[0], shown[1])
        tk.check(app.hovered[i] && app.card.hovered, 'clicks: what only shows something is hovered with the card')
        h.press_at(shown[0], shown[1])
        tk.check(color(&h) == ACTIVE, 'clicks: a press on a decoration presses the card')
        h.release_at(shown[0], shown[1])
        tk.check(app.card_clicks == i + 2, 'clicks: the card takes a decoration\'s click')
        i += 1
    }
    var alone = tk.rect_center(app.alone)
    h.click_at(alone[0], alone[1])
    tk.check(app.alone_clicks == 1, 'clicks: an icon in no card takes its own click')
}

// A canvas in a card and art drawn over a button, both letting the pointer through.
type drawn_t:core.app_t = struct {
    core.ui_core_response_t card
    int card_clicks
    r.rect_t canvas
    int button_clicks
}

pub fn drawn_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var card = ui.row().p(10.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        self.canvas = ui.canvas(core.sizing_fixed(20.0), core.sizing_fixed(20.0)).pointer_events_none().paint(fn(ptr<core.painter_t> p) {
        }).rect()
    })
    if card.clicked { self.card_clicks += 1 }
    self.card = card
    ui.row().children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('Open').clicked() { self.button_clicks += 1 }
        ui.custom_area(0 as u32, core.sizing_fill(), core.sizing_fill()).absolute().inset(0.0).pointer_events_none().show()
    })
}

fn drawings_the_pointer_passes_through_leave_their_clicks_to_what_is_under_them() {
    var app = drawn_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    var at = tk.rect_center(app.canvas)
    h.click_at(at[0], at[1])
    tk.check(app.card.hovered, 'drawn: the card under the canvas is hovered')
    tk.check(app.card_clicks == 1, 'drawn: the card takes the click through the canvas')
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    tk.check(app.button_clicks == 1, 'drawn: the button takes the click through the art')
}

fn focus_inside_changes_the_look() {
    var app = card_t{}
    var h = card(&app)
    tk.check(edge(&h) == BASE, 'focus within: no border before')
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(input[0], input[1])
    h.move_to(290.0, 190.0)
    tk.check(edge(&h) == 0xff0000, 'focus within: the input holds focus')
}

fn state_changes_ease_over_the_motion_duration() {
    var app = card_t{}
    var h = tk.harness_with(tk.setup_new().size(300.0, 200.0).motion(true), core.app_runner_app_for(&app))
    h.move_to(CORNER_X, CORNER_Y)
    h.advance(0.016)
    var midway = color(&h)
    tk.check(midway != BASE && midway != HOVER, 'ease: mid transition')
    // The spinner in the card never rests, so the clock moves past the transition instead.
    h.advance(0.2)
    tk.check(color(&h) == HOVER, 'ease: the hover look at the end')
}

fn turning_off_scroll_motion_keeps_hover_and_focus_fading() {
    var app = card_t{}
    var theme = tk.theme_light().with_motion_effect(core.MOTION_EFFECT_SCROLL, false)
    var h = tk.harness_with(tk.setup_new().size(300.0, 200.0).theme(theme).motion(true), core.app_runner_app_for(&app))
    h.move_to(CORNER_X, CORNER_Y)
    h.advance(0.016)
    var midway = color(&h)
    tk.check(midway != BASE && midway != HOVER, 'scroll off: hover still fades')
    h.advance(0.2)
    tk.check(color(&h) == HOVER, 'scroll off: the hover look at the end')
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(input[0], input[1])
    h.move_to(290.0, 190.0)
    h.advance(0.016)
    var edge_mid = edge(&h)
    tk.check(edge_mid != BASE && edge_mid != 0xff0000, 'scroll off: focus still fades')
    h.advance(0.2)
    tk.check(edge(&h) == 0xff0000, 'scroll off: the focus look at the end')
}

type one_button_t:core.app_t = struct {
    int unused
}

pub fn one_button_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Button').show()
}

fn turning_off_feedback_motion_settles_controls_and_stops_repainting() {
    var app = one_button_t{}
    var h = tk.harness_with(tk.setup_new().size(300.0, 200.0).motion(true), core.app_runner_app_for(&app))
    tk.check(h.hover(core.ACCESS_ROLE_BUTTON, 'Button').repaint, 'feedback: hover fades')
    h.runner.ui.ctx.settings.theme = tk.theme_light().with_motion_effect(core.MOTION_EFFECT_FEEDBACK, false)
    tk.check(!h.frame().repaint, 'feedback: hover settles at once')
    // Turning it back on restores the fade.
    h.runner.ui.ctx.settings.theme = tk.theme_light()
    tk.check(h.leave().repaint, 'feedback: hover fades out again')
}

fn main() {
    hover_and_press_change_the_look_and_reach_ancestors()
    clicks_on_a_control_inside_belong_to_it_and_on_a_decoration_to_the_card()
    drawings_the_pointer_passes_through_leave_their_clicks_to_what_is_under_them()
    focus_inside_changes_the_look()
    state_changes_ease_over_the_motion_duration()
    turning_off_scroll_motion_keeps_hover_and_focus_fading()
    turning_off_feedback_motion_settles_controls_and_stops_repainting()
    tk.report('states')
}
