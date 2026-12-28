import allocator as ac
import libc
import cpui.src.core
import cpui.src.image.{png_encode}
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/requests.rs: app requests: focus, the clipboard and timed redraws. The test
// of requests.rs not here, focus_moves_to_the_widget_within_the_same_frame, is in core/input_flow_test.x.

type search_t:core.app_t = struct {
    string query
    string other
    bool search_disabled
    // Last frame's search box.
    bool has_search
    core.ui_core_response_t search
    int copied
}

pub fn search_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.shortcut_pressed(tk.command(102), ui.is_apple) && self.has_search {
        ui.focus(self.search)
    }
    ui.text_input(&self.other).show()
    self.search = ui.text_input(&self.query).disabled(self.search_disabled).response()
    self.has_search = true
    if ui.shortcut_pressed(tk.command(107), ui.is_apple) {
        ui.copy_text(tk.cat('copied ', tk.itoa(self.copied)))
        self.copied += 1
    }
}

fn copy_text_reaches_the_frame_output() {
    var app = search_t{query: '', other: ''}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    var output = h.frame()
    tk.check(!output.has_clipboard, 'copy: nothing copied yet')
    // Command + K.
    output = h.shortcut(tk.command(107))
    tk.check(output.has_clipboard && output.clipboard == 'copied 0', 'copy: the copied text is in the output')
    output = h.frame()
    tk.check(!output.has_clipboard, 'copy: written only once')
}

type clock_t:core.app_t = struct {
    int unused
}

pub fn clock_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.request_repaint_after(60.0)
    ui.request_repaint_after(1.0)
}

fn a_timed_redraw_waits_for_the_earliest_request() {
    var app = clock_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    var output = h.frame()
    var now = h.now
    tk.check(output.has_wake && output.wake == now + 1.0, 'timed redraw: the earliest request')
    tk.check(!output.repaint, 'timed redraw: no frame before it')
}

// ---- The clipboard ----

// ClipboardImage::clone: its own copy of the PNG bytes.
fn clone_image(core.clipboard_image_t image):core.clipboard_image_t {
    var png = vec<u8>.alloc(&ac.heap, 0, image.png_data.len())
    if png.len() > 0 { libc.memmove(&png[0] as anyptr, &image.png_data[0] as anyptr, png.len() as u64) }
    return core.clipboard_image_t{width: image.width, height: image.height, png_data: png}
}

fn same_image(core.clipboard_image_t a, core.clipboard_image_t b):bool {
    if a.width != b.width || a.height != b.height || a.png_data.len() != b.png_data.len() { return false }
    var i = 0
    for i < a.png_data.len() {
        if a.png_data[i] != b.png_data[i] { return false }
        i += 1
    }
    return true
}

// Copies text, then an image when it has one, and reads both back.
type copy_t:core.app_t = struct {
    bool has_image
    core.clipboard_image_t image
    bool read_has_text
    string read_text
    bool read_has_image
    core.clipboard_image_t read_image
}

pub fn copy_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.copy_text('first\nsecond')
    if self.has_image {
        ui.copy_image(clone_image(self.image))
    }
    var text = ui.clipboard_text()
    var image = ui.clipboard_image()
    self.read_has_text = text[0]
    self.read_text = text[1]
    self.read_has_image = image[0]
    self.read_image = image[1]
}

fn the_clipboard_returns_what_was_copied_earlier_in_the_frame() {
    [u8; 4] rgba = [37, 99, 235, 255]
    var png = png_encode(1, 1, &rgba[0] as anyptr, 4)
    var image = core.clipboard_image_from_png(png).image

    var app = copy_t{read_text: ''}
    var h = tk.sized(core.app_runner_app_for(&app), 100.0, 100.0)
    var output = h.frame()
    tk.check(app.read_has_text && app.read_text == 'first\nsecond', 'clipboard: the text copied this frame')
    tk.check(output.has_clipboard && output.clipboard == 'first\nsecond', 'clipboard: the text in the output')
    // The image copied after the text takes its place.
    app.has_image = true
    app.image = clone_image(image)
    output = h.frame()
    tk.check(!app.read_has_text && app.read_has_image && same_image(app.read_image, image), 'clipboard: the image read back, no text')
    tk.check(!output.has_clipboard && output.has_clipboard_image && same_image(output.clipboard_image, image), 'clipboard: the image in the output, no text')
}

// ---- Revealing the focused input ----

type long_t:core.app_t = struct {
    vec<string> values
    vec<r.rect_t> inputs
    // Input to focus next frame.
    bool has_focus
    int focus
    vec<core.ui_core_response_t> responses
    vec<core.ui_core_response_t> building
}

pub fn long_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.values.len() == 0 {
        var i = 0
        for i < 20 {
            self.values.push('')
            i += 1
        }
    }
    if self.has_focus {
        self.has_focus = false
        if self.focus < self.responses.len() {
            ui.focus(self.responses[self.focus])
        }
    }
    self.building = vec<core.ui_core_response_t>.alloc(&ac.heap, core.ui_core_response_t{}, 0)
    ui.scroll().w_fill().fill().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < self.values.len() {
            self.building.push(ui.text_input(&self.values[i]).response())
            i += 1
        }
    })
    self.inputs = vec<r.rect_t>.alloc(&ac.heap, r.rect_t{}, 0)
    var j = 0
    for j < self.building.len() {
        self.inputs.push(self.building[j].rect())
        j += 1
    }
    self.responses = self.building
}

fn long_new():long_t {
    return long_t{
        values: vec<string>.alloc(&ac.heap, '', 0),
        inputs: vec<r.rect_t>.alloc(&ac.heap, r.rect_t{}, 0),
        responses: vec<core.ui_core_response_t>.alloc(&ac.heap, core.ui_core_response_t{}, 0),
        building: vec<core.ui_core_response_t>.alloc(&ac.heap, core.ui_core_response_t{}, 0),
    }
}

fn long(ptr<long_t> app):tk.harness_t {
    var h = tk.sized(core.app_runner_app_for(app), 300.0, 300.0)
    h.frame()
    return h
}

// `covered` is the height hidden at the bottom of the 300 px scroll area.
fn visible(r.rect_t item, f32 covered):bool {
    return item.y >= 0.0 && item.y + item.h <= 300.0 - covered
}

fn focusing_a_widget_scrolls_it_into_view() {
    var app = long_new()
    var h = long(&app)
    tk.check(!visible(app.inputs[15], 0.0), 'focus reveal: out of view at first')
    app.has_focus = true
    app.focus = 15
    h.frame()
    h.frame()
    tk.check(visible(app.inputs[15], 0.0), 'focus reveal: scrolled into view')
}

fn a_shrinking_window_keeps_the_focused_input_in_view() {
    var app = long_new()
    var h = long(&app)
    app.has_focus = true
    app.focus = 6
    h.frame()
    h.frame()
    tk.check(visible(app.inputs[6], 0.0), 'shrinking: in view')
    tk.check(!visible(app.inputs[6], 200.0), 'shrinking: under where the keyboard will be')
    // The keyboard covers the bottom 200 px.
    h.ctx().set_insets(core.edges_t{bottom: 200.0})
    h.frame()
    h.frame()
    tk.check(visible(app.inputs[6], 200.0), 'shrinking: above the keyboard')
}

fn a_pointer_press_does_not_scroll() {
    var app = long_new()
    var h = long(&app)
    // Click the top edge of the partly visible input.
    var i = 0
    for i < app.inputs.len() && app.inputs[i].y + app.inputs[i].h <= 300.0 {
        i += 1
    }
    tk.check(i < app.inputs.len(), 'press: an input is partly visible')
    var before = app.inputs[i]
    h.move_to(before.x + 10.0, before.y + 4.0)
    h.press()
    h.release()
    h.frame()
    var after = app.inputs[i]
    tk.check(after.x == before.x && after.y == before.y && after.w == before.w && after.h == before.h, 'press: no scrolling when focus comes from the pointer')
}

fn main() {
    copy_text_reaches_the_frame_output()
    a_timed_redraw_waits_for_the_earliest_request()
    the_clipboard_returns_what_was_copied_earlier_in_the_frame()
    focusing_a_widget_scrolls_it_into_view()
    a_shrinking_window_keeps_the_focused_input_in_view()
    a_pointer_press_does_not_scroll()
    tk.report('it_requests')
}
