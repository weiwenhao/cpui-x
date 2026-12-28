import cpui.src.core
import cpui.src.font.{TEXT_DIRECTION_LTR, font_t, font_ui}
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/custom_widgets.rs: what a widget made outside CPUI can do through the public
// API: take focus and keys, describe itself to assistive technology, chain its own settings, and
// show a tooltip that follows the pointer. The other tests of the file are in widgets/canvas_test.x.

// Stars from 0 to `max`, set with the arrow keys.
type stars_t:core.ui_widget_t = struct {
    ptr<u32> value
    u32 max
}

// StarsExt::max: Element::with on the widget being declared.
fn stars_max(core.ui_add_t<stars_t> element, u32 max):core.ui_add_t<stars_t> {
    return element.with(fn(ptr<stars_t> stars) {
        stars.max = max
    })
}

pub fn stars_t.show(*self, ptr<core.ui_core_t> ui):core.ui_core_response_t {
    var value = *self.value
    var max = self.max
    [int; 2] keys = [core.KEY_LEFT, core.KEY_RIGHT]
    // format!("{value} of {} stars", self.max)
    var start = ui.text_mark()
    ui.write_int(value as int)
    ui.write_str(' of ')
    ui.write_int(max as int)
    ui.write_str(' stars')
    var described = ui.text_slice(core.ui_core_range_t{start: start, end: ui.text_mark()})
    var response = ui.canvas(core.sizing_fixed(20.0 * (max as f32)), core.sizing_fixed(20.0))
        .keys(&keys[0], 2)
        .rounded(4.0)
        .aria_role(core.ACCESS_ROLE_SLIDER)
        .aria_range(value as f64, 0.0, max as f64)
        .aria_value(described)
        .paint(fn(ptr<core.painter_t> p) {
            var color = p.theme().accent
            p.rect(r.rect_new(0.0, 0.0, 20.0 * (value as f32), 20.0), color)
        })
    if ui.key_pressed_on(response, core.KEY_RIGHT) {
        var up = value + 1
        if up > max { up = max }
        *self.value = up
    }
    if ui.key_pressed_on(response, core.KEY_LEFT) {
        // value.saturating_sub(1)
        if value > 0 {
            *self.value = value - 1
        } else {
            *self.value = 0
        }
    }
    if *self.value != value {
        response.mark_changed()
    }
    return response
}

type page_t:core.app_t = struct {
    u32 quality
    u32 price
    // Seen by the rest of the window through `key_pressed`.
    bool window_right
    r.rect_t chart
    // Seen by the area drawn in `App::paint`.
    bool map_right
    bool map_off
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(12.0)).children(fn(ptr<core.ui_core_t> ui) {
        var quality = stars_t{value: &self.quality, max: 5}
        ui.add(quality).aria_label('Quality').show()
        var price = stars_t{value: &self.price, max: 5}
        stars_max(ui.add(price), 3).aria_label('Price').show()
        var chart = ui.canvas(core.sizing_fixed(200.0), core.sizing_fixed(40.0)).aria_label('Chart').paint(fn(ptr<core.painter_t> p) {
        })
        self.chart = chart.rect()
        var pointer = ui.pointer()
        if pointer[0] && chart.hovered {
            // ((x - chart.rect().x) / 20.0).floor()
            var q = (pointer[1] - chart.rect().x) / 20.0
            var at = q as int
            if (at as f32) > q { at -= 1 }
            var start = ui.text_mark()
            ui.write_str('Point ')
            ui.write_int(at)
            ui.tooltip(chart, ui.text_slice(core.ui_core_range_t{start: start, end: ui.text_mark()}))
        }
        [int; 1] keys = [core.KEY_RIGHT]
        var map = ui.custom_area(0, core.sizing_fixed(200.0), core.sizing_fixed(40.0)).keys(&keys[0], 1).aria_label('Map')
        var shown = map.disabled(self.map_off).response()
        if ui.key_pressed_on(shown, core.KEY_RIGHT) { self.map_right = true }
        // Any pass of the frame: keys are read in its first.
        if ui.key_pressed(core.KEY_RIGHT) { self.window_right = true }
    })
}

fn focused_id(ptr<tk.harness_t> h):u64 {
    var focused = h.focused()
    if !focused[0] { return 0 }
    return focused[1].id
}

fn a_custom_area_takes_focus_and_keys_unless_disabled() {
    var app = page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var map = h.get(core.ACCESS_ROLE_IMAGE, 'Map').id
    var i = 0
    for i < 3 {
        h.key(core.KEY_TAB)
        i += 1
    }
    tk.check(focused_id(&h) == map, 'custom area: the third Tab stop')
    app.window_right = false
    h.key(core.KEY_RIGHT)
    tk.check(app.map_right && !app.window_right, 'custom area: takes its key')

    var off = page_t{map_off: true}
    var k = tk.window(core.app_runner_app_for(&off))
    tk.check(k.get(core.ACCESS_ROLE_IMAGE, 'Map').node.disabled, 'custom area: disabled')
    i = 0
    for i < 3 {
        k.key(core.KEY_TAB)
        i += 1
    }
    tk.check(focused_id(&k) != map, 'custom area: not a Tab stop when disabled')
}

// The text of the last tooltip shown, '' with none.
fn tip(ptr<tk.harness_t> h):(bool, string) {
    var tips = h.all(core.ACCESS_ROLE_TOOLTIP)
    if tips.len() == 0 { return (false, '') }
    var tip = tips[tips.len() - 1]
    var texts = h.all(core.ACCESS_ROLE_LABEL)
    var i = 0
    for i < texts.len() {
        var j = 0
        for j < tip.node.children.len() {
            if tip.node.children[j] == texts[i].id {
                if !texts[i].has_name() { return (false, '') }
                return (true, texts[i].name())
            }
            j += 1
        }
        i += 1
    }
    return (false, '')
}

fn a_tooltip_can_follow_the_pointer() {
    var app = page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var chart = app.chart
    h.move_to(chart.x + 45.0, chart.y + 10.0)
    var before = tip(&h)
    tk.check(!before[0], 'tooltip: not before the delay')
    h.advance(0.3)
    var shown = tip(&h)
    tk.check(shown[0] && shown[1] == 'Point 2', 'tooltip: Point 2 after the delay')
    h.move_to(chart.x + 125.0, chart.y + 10.0)
    var moved = tip(&h)
    tk.check(moved[0] && moved[1] == 'Point 6', 'tooltip: follows the pointer to Point 6')
}

const TEXT = '中文——text'

// The part after "中文" (6 bytes), whose punctuation is measured in context.
const PART_START = 6

fn font():font_t {
    return font_ui(14.0)
}

// What an editor measures of its text.
type measures_t = struct {
    f32 scale
    f32 width
    f32 part
    f32 caret
    int index
    f32 ascent
    vec<r.text_span_t> spans
    vec<r.text_cluster_t> clusters
}

fn measures_t.same(*self, ptr<measures_t> other):bool {
    if self.scale != other.scale || self.width != other.width || self.part != other.part { return false }
    if self.caret != other.caret || self.index != other.index || self.ascent != other.ascent { return false }
    if self.spans.len() != other.spans.len() || self.clusters.len() != other.clusters.len() { return false }
    var i = 0
    for i < self.spans.len() {
        var a = self.spans[i]
        var b = other.spans[i]
        if a.x0 != b.x0 || a.x1 != b.x1 { return false }
        i += 1
    }
    i = 0
    for i < self.clusters.len() {
        var c = self.clusters[i]
        var d = other.clusters[i]
        if c.start != d.start || c.end != d.end || c.x != d.x || c.width != d.width || c.rtl != d.rtl { return false }
        i += 1
    }
    return true
}

// Measures its text while laying out, and again in the frame that draws it.
type editor_t:core.app_paint_t = struct {
    bool has_layout
    measures_t layout
    bool has_drawn
    measures_t drawn
}

pub fn editor_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var fonts = ui.font_system()
    if fonts != null {
        var caret = fonts.caret_x(font(), TEXT, TEXT_DIRECTION_LTR, PART_START)
        self.layout = measures_t{
            scale: ui.scale_factor(),
            width: fonts.measure(font(), TEXT),
            part: fonts.measure_in(font(), TEXT, PART_START, TEXT.len()),
            caret: caret,
            index: fonts.index_at(font(), TEXT, TEXT_DIRECTION_LTR, caret),
            ascent: fonts.metrics(font()).ascent,
            spans: fonts.selection_spans(font(), TEXT, TEXT_DIRECTION_LTR, PART_START, TEXT.len()),
            clusters: fonts.clusters(font(), TEXT, TEXT_DIRECTION_LTR),
        }
        self.has_layout = true
    }
    ui.custom_area(0, core.sizing_fill(), core.sizing_fixed(40.0)).show()
}

pub fn editor_t.paint(*self, u32 tag, ptr<r.frame_t> frame, r.rect_t rect):void {
    var caret = frame.caret_x(font(), TEXT, TEXT_DIRECTION_LTR, PART_START)
    self.drawn = measures_t{
        scale: frame.scale_factor(),
        width: frame.measure(font(), TEXT),
        part: frame.measure_in(font(), TEXT, PART_START, TEXT.len()),
        caret: caret,
        index: frame.index_at(font(), TEXT, TEXT_DIRECTION_LTR, caret),
        ascent: frame.metrics(font()).ascent,
        spans: frame.selection_spans(font(), TEXT, TEXT_DIRECTION_LTR, PART_START, TEXT.len()),
        clusters: frame.clusters(font(), TEXT, TEXT_DIRECTION_LTR),
    }
    self.has_drawn = true
}

fn layout_measures_text_as_the_frame_draws_it_at_any_scale() {
    var k = 0
    for k < 2 {
        f32 scale = 1.0
        if k == 1 { scale = 2.0 }
        var editor = editor_t{}
        var h = tk.harness_with(tk.setup_new().size(300.0, 120.0).scale(scale), core.app_runner_app_with_paint(&editor))
        tk.check(editor.has_layout && editor.has_drawn, 'measures: laid out and drawn')
        var layout = &editor.layout
        tk.check(layout.scale == scale, 'measures: the layout knows the scale')
        tk.check(layout.index == PART_START, 'measures: the caret maps back to its index')
        tk.check(0.0 < layout.part && layout.part < layout.width, 'measures: the part is narrower than the text')
        var n = layout.clusters.len()
        tk.check(n > 0 && layout.clusters[n - 1].end == TEXT.len(), 'measures: the clusters reach the end')
        tk.check(editor.layout.same(&editor.drawn), 'measures: layout measures as the frame draws')
        k += 1
    }
}

fn main() {
    a_custom_area_takes_focus_and_keys_unless_disabled()
    a_tooltip_can_follow_the_pointer()
    layout_measures_text_as_the_frame_draws_it_at_any_scale()
    tk.report('custom_widgets')
}
