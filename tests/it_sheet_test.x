import cpui.core as core
import cpui.render as r
import cpui.testkit as tk

// tests/integration/sheet.rs: sheets: a modal panel along an edge of the window, opened and closed
// as a dialog is. a_spacer_pushes_the_buttons_to_the_bottom is in ui_dialog_test.x.

type page_t:core.app_t = struct {
    int side
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('Open').clicked() {
            ui.open_dialog('panel')
        }
        ui.sheet('panel').title('Panel').side(self.side).size(200.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.spacer()
            if ui.button('Done').clicked() {
                ui.close_dialog('panel')
            }
        })
    })
}

fn open(ptr<page_t> app):tk.harness_t {
    var h = tk.sized(core.app_runner_app_for(app), 600.0, 400.0)
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    h.frame()
    return h
}

fn is_open(ptr<tk.harness_t> h):bool {
    return h.all(core.ACCESS_ROLE_DIALOG).len() > 0
}

fn placed(int side, f32 x, f32 y, f32 w, f32 h):bool {
    var app = page_t{side: side}
    var harness = open(&app)
    var b = harness.only(core.ACCESS_ROLE_DIALOG).rect()
    return b.x == x && b.y == y && b.w == w && b.h == h
}

fn a_sheet_floats_beside_its_edge() {
    // In a 600 × 400 window, a sheet 200 deep keeps 8 off every edge of the window.
    var w = 600.0 as f32
    var h = 400.0 as f32
    var size = 200.0 as f32
    var gap = 8.0 as f32
    tk.check(placed(core.SIDE_RIGHT, w - size - gap, gap, size, h - 2.0 * gap), 'sheet: on the right')
    tk.check(placed(core.SIDE_LEFT, gap, gap, size, h - 2.0 * gap), 'sheet: on the left')
    tk.check(placed(core.SIDE_TOP, gap, gap, w - 2.0 * gap, size), 'sheet: at the top')
    tk.check(placed(core.SIDE_BOTTOM, gap, h - size - gap, w - 2.0 * gap, size), 'sheet: at the bottom')
}

fn escape_the_scrim_and_its_own_button_close_it() {
    var app = page_t{side: core.SIDE_RIGHT}
    var h = open(&app)
    tk.check(is_open(&h), 'close: open')
    var dialog = h.only(core.ACCESS_ROLE_DIALOG).node
    tk.check(dialog.has_label && dialog.label == 'Panel', 'close: named by its title')
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(!is_open(&h), 'close: Escape')

    var app2 = page_t{side: core.SIDE_RIGHT}
    var h2 = open(&app2)
    // Outside the sheet, on the scrim.
    h2.click_at(100.0, 300.0)
    h2.frame()
    tk.check(!is_open(&h2), 'close: a click on the scrim')

    var app3 = page_t{side: core.SIDE_RIGHT}
    var h3 = open(&app3)
    h3.click(core.ACCESS_ROLE_BUTTON, 'Done')
    h3.frame()
    tk.check(!is_open(&h3), 'close: its own button')
}

fn what_is_under_an_open_sheet_takes_no_clicks() {
    var app = page_t{side: core.SIDE_RIGHT}
    var h = tk.sized(core.app_runner_app_for(&app), 600.0, 400.0)
    var trigger = h.get(core.ACCESS_ROLE_BUTTON, 'Open').center()
    h.click_at(trigger[0], trigger[1])
    h.frame()
    tk.check(is_open(&h), 'under: open')
    // The button that opened it is under the scrim: the click closes the sheet, and does not
    // open it again. It comes after the double click that would have opened it, so that it
    // stands on its own.
    h.advance(0.6)
    h.click_at(trigger[0], trigger[1])
    h.frame()
    tk.check(!is_open(&h), 'under: the click on the scrim closes it and opens nothing')
}

fn focused_on(ptr<tk.harness_t> h, string name):bool {
    var f = h.focused()
    return f[0] && f[1].id == h.get(core.ACCESS_ROLE_BUTTON, name).id
}

fn closing_returns_focus_to_the_button_that_opened_it() {
    var app = page_t{side: core.SIDE_RIGHT}
    var h = open(&app)
    h.click(core.ACCESS_ROLE_BUTTON, 'Done')
    h.frame()
    tk.check(focused_on(&h, 'Open'), 'focus return: its own button')

    var app2 = page_t{side: core.SIDE_RIGHT}
    var h2 = open(&app2)
    h2.key(core.KEY_ESCAPE)
    h2.frame()
    tk.check(focused_on(&h2, 'Open'), 'focus return: Escape')
}

fn main() {
    a_sheet_floats_beside_its_edge()
    escape_the_scrim_and_its_own_button_close_it()
    what_is_under_an_open_sheet_takes_no_clicks()
    closing_returns_focus_to_the_button_that_opened_it()
    tk.report('it_sheet')
}
