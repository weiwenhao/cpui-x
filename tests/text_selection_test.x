import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of cpui's tests/integration/selection.rs: selecting and copying labels (Context::select_text),
// and double-click word selection in inputs. Frames draw offscreen through the platform's fonts, so
// that text is measured and presses land on characters. Not ported: tracked_labels_wrap_and_copy_
// from_the_visible_line, which needs Element::letter_spacing on text.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0

pub type page_t:core.app_t = struct {
    string name
    render.rect_t input
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('hello world 你好').selectable().show()
        ui.text('不可选中的文字').show()
        self.input = ui.text_input(&self.name).response().rect()
    })
}

type harness_t = struct {
    core.offscreen_t target
    core.app_runner_t runner
}

fn page(ptr<page_t> app):harness_t {
    var runner = core.app_runner_new(core.app_runner_app_for(app), 800.0, 600.0)
    var h = harness_t{target: core.offscreen_new(800.0, 600.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    frame(&h)
    return h
}

fn frame(ptr<harness_t> h):core.frame_output_t {
    g_now += 0.016
    return h.target.frame(&h.runner, g_now)
}

fn press_at(ptr<harness_t> h, f32 x, f32 y) {
    var input = &h.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    input.pressed = true
    input.down = true
    frame(h)
}

fn move_to(ptr<harness_t> h, f32 x, f32 y) {
    var input = &h.runner.ui.ctx.input
    input.pointer_x = x
    input.pointer_y = y
    frame(h)
}

fn release(ptr<harness_t> h) {
    var input = &h.runner.ui.ctx.input
    input.released = true
    input.down = false
    frame(h)
}

// The clipboard the copy key leaves, '' for none.
fn copied(ptr<harness_t> h):(bool, string) {
    h.runner.ui.ctx.input.push_key(core.KEY_COPY)
    var out = frame(h)
    return (out.has_clipboard, out.clipboard)
}

fn test_dragging_across_a_selectable_label_selects_its_text() {
    var app = page_t{name: 'alpha beta'}
    var h = page(&app)
    press_at(&h, 20.0, 28.0)
    move_to(&h, 370.0, 28.0)
    release(&h)
    var c = copied(&h)
    check(c[0] && c[1] == 'hello world 你好', 'a drag across the label copies all of it')
    press_at(&h, 200.0, 250.0)
    release(&h)
    c = copied(&h)
    check(!c[0], 'a press elsewhere drops the selection')
}

fn test_double_click_selects_a_word_and_triple_click_everything() {
    var app = page_t{name: 'alpha beta'}
    var h = page(&app)
    var i = 0
    for i < 2 {
        press_at(&h, 30.0, 28.0)
        release(&h)
        i += 1
    }
    var c = copied(&h)
    check(c[0] && c[1] == 'hello', 'a double click selects the word')
    press_at(&h, 30.0, 28.0)
    release(&h)
    c = copied(&h)
    check(c[0] && c[1] == 'hello world 你好', 'a triple click selects everything')
}

fn test_plain_labels_are_not_selectable() {
    var app = page_t{name: 'alpha beta'}
    var h = page(&app)
    press_at(&h, 20.0, 55.0)
    move_to(&h, 200.0, 55.0)
    release(&h)
    var c = copied(&h)
    check(!c[0], 'a plain label is not selected')
}

fn test_double_click_in_a_text_input_keeps_the_whole_word() {
    var app = page_t{name: 'alpha beta'}
    var h = page(&app)
    var x = app.input.x + 16.0
    var y = app.input.y + app.input.h / 2.0
    var i = 0
    for i < 2 {
        press_at(&h, x, y)
        release(&h)
        i += 1
    }
    var c = copied(&h)
    check(c[0] && c[1] == 'alpha', 'a double click in an input selects the word')
}

// Paint draws the selection's band under a label, and damage sees it change.
fn test_a_selected_label_draws_its_band() {
    var app = page_t{name: 'alpha beta'}
    var h = page(&app)
    var w = h.target.snapshot_width() as int
    // A point right of the first word, under the text's middle.
    var before = h.target.target.pixels[30 * w + 24] & 0x00ffffff
    var i = 0
    for i < 3 {
        press_at(&h, 30.0, 28.0)
        release(&h)
        i += 1
    }
    var label = core.ui_core_range_t{}
    var n = 0
    while_selected(&h, &label, &n)
    check(n == 1 && label.end > label.start, 'the element holds the selection')
    var after = h.target.target.pixels[30 * w + 24] & 0x00ffffff
    var sel = h.runner.ui.theme.selection
    check(before == 0xffffff && after != before, 'the band is painted where nothing was')
    frame(&h)
    frame(&h)
    check((h.target.target.pixels[30 * w + 24] & 0x00ffffff) == after, 'the band stays while nothing changes')
    press_at(&h, 200.0, 250.0)
    release(&h)
    check((h.target.target.pixels[30 * w + 24] & 0x00ffffff) == before, 'the band goes with the selection')
}

fn while_selected(ptr<harness_t> h, ptr<core.ui_core_range_t> out, ptr<int> n) {
    var i = 0
    for i < h.runner.ui.elements.len() {
        var el = &h.runner.ui.elements[i]
        if el.kind == core.UI_CORE_CONTENT_TEXT && el.selection.end > el.selection.start {
            *out = el.selection
            *n += 1
        }
        i += 1
    }
}

fn main() {
    test_dragging_across_a_selectable_label_selects_its_text()
    test_double_click_selects_a_word_and_triple_click_everything()
    test_plain_labels_are_not_selectable()
    test_double_click_in_a_text_input_keeps_the_whole_word()
    test_a_selected_label_draws_its_band()
    println('text_selection tests:', g_pass, 'passed,', g_fail, 'failed')
}
