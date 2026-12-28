import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/menu_bar.rs: the highlight of a menu bar's menus. The other tests of
// menu_bar.rs are in widgets/menu_test.x.

type editor_t:core.app_t = struct {
    vec<string> open
    bool has_chosen
    string chosen
}

fn editor_t.menu(*self, ptr<core.ui_core_t> ui, string menu, string first, string second) {
    var shown = ui.menu(menu).children(fn(ptr<core.ui_core_t> ui) {
        if ui.menu_item(first).clicked() {
            self.has_chosen = true
            self.chosen = first
        }
        if ui.menu_item(second).clicked() {
            self.has_chosen = true
            self.chosen = second
        }
    })
    if shown {
        self.open.push(menu)
    }
}

pub fn editor_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.open = vec<string>.alloc(&ac.heap, '', 0)
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        self.menu(ui, 'File', 'New', 'Open')
        self.menu(ui, 'Edit', 'Undo', 'Redo')
        self.menu(ui, 'Help', 'About', 'Docs')
    })
    ui.column().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Document').show()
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

fn switching_menus_snaps_the_highlight_to_the_new_one() {
    var app = editor_t{open: vec<string>.alloc(&ac.heap, '', 0), chosen: ''}
    var h = tk.harness_with(tk.setup_new().size(500.0, 300.0).motion(true), core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_MENU_ITEM, 'File')
    h.settle()
    h.key(core.KEY_DOWN)
    var item = h.get(core.ACCESS_ROLE_MENU_ITEM, 'New').rect()
    var file = h.only(core.ACCESS_ROLE_MENU).rect()
    tk.check(spans(&h, item.x + 5.0, file, item), 'switching: the highlight on New')
    h.key(core.KEY_RIGHT)
    h.settle()
    h.key(core.KEY_DOWN)
    var undo = h.get(core.ACCESS_ROLE_MENU_ITEM, 'Undo').rect()
    var edit = h.only(core.ACCESS_ROLE_MENU).rect()
    tk.check(spans(&h, undo.x + 5.0, edit, undo), 'switching: the highlight starts on the new menu\'s first item at once')
}

fn main() {
    switching_menus_snaps_the_highlight_to_the_new_one()
    tk.report('it_menu_bar')
}
