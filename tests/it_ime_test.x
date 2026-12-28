import cpui.core as core
import cpui.testkit as tk

// tests/integration/ime.rs: the test not ported in ui_canvas_test / ui_text_input_test (#463).

type scrolled_t:core.app_t = struct {
    string value
    f32 scroll
}

pub fn scrolled_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // A viewport 60 logical pixels tall over content that is far taller, so an offset can move
    // the input out of view.
    var result = ui.scroll().w_px(380.0).h_px(60.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        ui.field('Name').children(fn(ptr<core.ui_core_t> ui) {
            ui.text_input(&self.value).show()
        })
        ui.row().h_px(400.0).children(fn(ptr<core.ui_core_t> ui) {
        })
    })
    if self.scroll != 0.0 {
        ui.set_scroll_offset(result.id, self.scroll)
    }
}

fn ime_area_is_none_when_caret_scrolls_out_of_view() {
    var app = scrolled_t{value: ''}
    var h = tk.window(core.app_runner_app_for(&app))
    // Focus the input while it is visible.
    h.click(core.ACCESS_ROLE_TEXT_INPUT, 'Name')
    var out = h.frame()
    tk.check(out.ime, 'ime_area_is_none_when_caret_scrolls_out_of_view: IME enabled once focused')
    tk.check(out.has_ime_area, 'ime_area_is_none_when_caret_scrolls_out_of_view: caret in view before scrolling')

    // app.scroll is read inside ui(), so: frame N reads scroll=300 and calls set_scroll_offset
    // (queued); frame N+1 layout applies the offset (nodes move); frame N+1's after_layout
    // computes ime_area with the new positions.
    app.scroll = 300.0
    h.frame() // set_scroll_offset is called; offset queued
    h.frame() // layout applies the queued offset; caret rect updated
    out = h.frame() // ime_area reflects the new caret position
    tk.check(out.ime, 'ime_area_is_none_when_caret_scrolls_out_of_view: IME stays enabled even when scrolled out of view')
    tk.check(!out.has_ime_area, 'ime_area_is_none_when_caret_scrolls_out_of_view: ime_area must be None when the caret is clipped out')
}

fn main() {
    ime_area_is_none_when_caret_scrolls_out_of_view()
    tk.report('it_ime')
}
