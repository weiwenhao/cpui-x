import cpui.core as core
import cpui.render as r
import cpui.icons as icons
import cpui.testkit as tk
import allocator as ac

// tests/integration/icons.rs: the tests not ported in ui_icon_test.

type page_t:core.app_t = struct {
    r.rect_t icon
    bool hovered
    r.rect_t button
    int clicks
    r.rect_t text_button
    r.rect_t square
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var icon = ui.icon(icons.ICON_FOLDER).text_color(r.color_hex(0xff0000)).response()
        self.icon = icon.rect()
        self.hovered = icon.hovered
        var button = ui.button('新建').icon(core.icon_named(icons.ICON_PLUS)).response()
        self.button = button.rect()
        if button.clicked { self.clicks += 1 }
        self.text_button = ui.button('文字').response().rect()
        var square = ui.button('刷新').icon(core.icon_named(icons.ICON_REFRESH)).icon_only()
        self.square = square.tooltip('刷新').response().rect()
    })
}

fn page(ptr<page_t> app):tk.harness_t {
    var h = tk.sized(core.app_runner_app_for(app), 400.0, 100.0)
    h.frame()
    return h
}

fn clicking_the_icon_inside_a_button_clicks_the_button() {
    var app = page_t{}
    var h = page(&app)
    var rr = app.button
    // The icon follows the button's left padding.
    h.press_at(rr.x + 14.0 + 8.0, rr.y + rr.h / 2.0)
    h.release()
    tk.check(app.clicks == 1, 'clicking_the_icon_inside_a_button_clicks_the_button')
}

fn an_icon_only_button_is_square_and_keeps_its_name() {
    var app = page_t{}
    var h = page(&app)
    var square = app.square
    var text = app.text_button
    tk.check(square.w == square.h, 'an_icon_only_button_is_square_and_keeps_its_name: square')
    tk.check(square.h == text.h, 'an_icon_only_button_is_square_and_keeps_its_name: as tall as a text button')
    var buttons = h.all(core.ACCESS_ROLE_BUTTON)
    var names = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < buttons.len() {
        if buttons[i].has_name() { names.push(buttons[i].name()) }
        i += 1
    }
    tk.check(names.len() == 3 && names[0] == '新建' && names[1] == '文字' && names[2] == '刷新', 'an_icon_only_button_is_square_and_keeps_its_name: names')
}

fn an_icon_reports_hover_for_tooltips() {
    var app = page_t{}
    var h = page(&app)
    var rr = app.icon
    h.move_to(rr.x + 8.0, rr.y + 8.0)
    tk.check(app.hovered, 'an_icon_reports_hover_for_tooltips')
}

fn main() {
    an_icon_reports_hover_for_tooltips()
    clicking_the_icon_inside_a_button_clicks_the_button()
    an_icon_only_button_is_square_and_keeps_its_name()
    tk.report('it_icons')
}
