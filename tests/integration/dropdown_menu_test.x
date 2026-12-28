import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/dropdown_menu.rs: the highlight of the active item. The other tests of
// dropdown_menu.rs are in widgets/menu_test.x.

type page_t:core.app_t = struct {
    int renamed
    int deleted
    bool bold
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        var more = ui.button('More').response()
        ui.dropdown_menu(more).children(fn(ptr<core.ui_core_t> ui) {
            if ui.menu_item('Rename').clicked() { self.renamed += 1 }
            if ui.menu_item('Delete').danger().clicked() { self.deleted += 1 }
            var bold = ui.menu_item('Bold').description('Heavier text').checked(self.bold)
            if bold.clicked() {
                self.bold = !self.bold
            }
            ui.menu_item('Paste').disabled(true).show()
        })
    })
}

// common.rs highlight: the vertical span of the active-row highlight drawn at `x` between `top`
// and `bottom`.
fn highlight(ptr<tk.harness_t> h, f32 x, f32 top, f32 bottom):(bool, f32, f32) {
    var image = h.snapshot()
    var width = image.width as int
    var y = top as int
    if (y as f32) < top { y += 1 }
    var end = bottom as int
    var first = -1
    var last = -1
    for y < end {
        if (image.pixels[y * width + (x as int)] & (0x00ffffff as u32)) == (0x00f4f4f5 as u32) {
            if first < 0 { first = y }
            last = y
        }
        y += 1
    }
    if first < 0 { return (false, 0.0, 0.0) }
    return (true, first as f32, (last + 1) as f32)
}

// common.rs row_span: the vertical span of `rect`, as highlight reports one.
fn spans(ptr<tk.harness_t> h, f32 x, r.rect_t panel, r.rect_t row):bool {
    var span = highlight(h, x, panel.y, panel.y + panel.h)
    return span[0] && span[1] == row.y && span[2] == row.y + row.h
}

fn the_highlight_follows_the_focused_item_and_enter_chooses_it_at_once() {
    var app = page_t{}
    var h = tk.harness_with(tk.setup_new().size(400.0, 300.0).motion(true), core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'More')
    h.settle()
    var rename = h.get(core.ACCESS_ROLE_MENU_ITEM, 'Rename').rect()
    var panel = h.only(core.ACCESS_ROLE_MENU).rect()
    var x = rename.x + 5.0
    tk.check(!highlight(&h, x, panel.y, panel.y + panel.h)[0], 'highlight: no item is active yet')
    h.key(core.KEY_DOWN)
    tk.check(spans(&h, x, panel, rename), 'highlight: the first item shows at once')
    h.key(core.KEY_DOWN)
    tk.check(spans(&h, x, panel, rename), 'highlight: no time has passed')
    h.key(core.KEY_ENTER)
    tk.check(app.renamed == 0 && app.deleted == 1, 'highlight: Enter chooses the focused item at once')
}

fn the_highlight_fits_rows_of_different_heights_without_motion() {
    var app = page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'More')
    h.frame()
    var rename = h.get(core.ACCESS_ROLE_MENU_ITEM, 'Rename').rect()
    var bold = h.get(core.ACCESS_ROLE_MENU_ITEM_CHECK_BOX, 'Bold').rect()
    tk.check(bold.h > rename.h, 'rows: a description makes its row taller')
    var panel = h.only(core.ACCESS_ROLE_MENU).rect()
    var x = rename.x + 5.0
    var i = 0
    for i < 3 {
        h.key(core.KEY_DOWN)
        i += 1
    }
    tk.check(spans(&h, x, panel, bold), 'rows: the highlight fits the taller row')
    h.key(core.KEY_UP)
    var removed = h.get(core.ACCESS_ROLE_MENU_ITEM, 'Delete').rect()
    tk.check(spans(&h, x, panel, removed), 'rows: and the shorter one')
}

fn main() {
    the_highlight_follows_the_focused_item_and_enter_chooses_it_at_once()
    the_highlight_fits_rows_of_different_heights_without_motion()
    tk.report('it_dropdown_menu')
}
