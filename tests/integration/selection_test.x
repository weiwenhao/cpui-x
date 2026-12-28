import libc
import cpui.src.core
import cpui.src.font.{font_ui}
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/selection.rs: the test not ported in text_selection_test.

const TEXT = 'AA AA'
f32 SPACING = 14.0

type label_t:core.app_t = struct {
    f32 spacing
    bool has_clamp
    u32 clamp
    f32 first_edge
}

pub fn label_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var font = font_ui(18.0)
    var fonts = ui.font_system()
    var pair = fonts.measure(font, 'AA') + SPACING
    var ellipsis = fonts.measure(font, '…')
    var width = 0.0 as f32
    if self.has_clamp {
        width = libc.ceilf(pair + ellipsis) + 2.0
    } else {
        // Both words would fit if the gap between the break units were dropped.
        width = fonts.measure(font, TEXT) + 3.5 * SPACING
    }
    self.first_edge = (width - ellipsis) / 2.0
    var label = ui.text(TEXT).text_size(18.0).letter_spacing(self.spacing).line_height(24.0).text_align(core.ALIGN_CENTER).w(core.sizing_fixed(width)).selectable()
    if self.has_clamp { label = label.line_clamp(self.clamp) }
    label.show()
}

fn rect(ptr<tk.harness_t> h):r.rect_t {
    return h.get(core.ACCESS_ROLE_LABEL, TEXT).rect()
}

fn tracked_labels_wrap_and_copy_from_the_visible_line() {
    var app = label_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(rect(&h).h == 24.0, 'tracked_labels_wrap_and_copy_from_the_visible_line: one line')
    app.spacing = SPACING
    h.frame()
    tk.check(rect(&h).h == 48.0, 'tracked_labels_wrap_and_copy_from_the_visible_line: spacing wraps the second word')
    app.has_clamp = true
    app.clamp = 1
    h.frame()
    var rr = rect(&h)
    tk.check(rr.h == 24.0, 'tracked_labels_wrap_and_copy_from_the_visible_line: clamped to one line')
    // Begin at the first caret boundary and drag past the visible end, over the ellipsis.
    h.press_at(rr.x + app.first_edge, rr.y + 12.0)
    h.move_to(rr.x + rr.w - 1.0, rr.y + 12.0)
    h.release()
    var out = h.key(core.KEY_COPY)
    tk.check(out.has_clipboard && out.clipboard == 'A', tk.cat('tracked_labels_wrap_and_copy_from_the_visible_line: copied ', out.clipboard))
}

fn main() {
    tracked_labels_wrap_and_copy_from_the_visible_line()
    tk.report('it_selection')
}
