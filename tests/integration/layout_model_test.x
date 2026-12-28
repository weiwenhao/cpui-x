import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/layout_model.rs: stacks, which draw later children over earlier ones, baseline
// alignment, self alignment and aspect ratios. The other tests of the file are in
// tests/ui_element_test.x.

type page_t:core.app_t = struct {
    r.rect_t avatar
    r.rect_t badge
    r.rect_t video
    r.rect_t input
    r.rect_t left
    r.rect_t right
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w(core.sizing_fixed(320.0)).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.stack().children(fn(ptr<core.ui_core_t> ui) {
            self.avatar = ui.row().size(core.sizing_fixed(40.0), core.sizing_fixed(40.0)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).rect()
            self.badge = ui.badge('3').self_start().justify_self_end().response().rect()
        })
        self.video = ui.row().w_fill().aspect_ratio((16.0 as f32) / (9.0 as f32)).children_with_response(fn(ptr<core.ui_core_t> ui) {}).rect()
        ui.row().items_baseline().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.title('Total').show()
            ui.text('items').text_sm().show()
            var value = '42'
            self.input = ui.text_input(&value).w(core.sizing_fixed(80.0)).response().rect()
        })
        self.left = ui.button('Left').response().rect()
        self.right = ui.button('Right').self_end().response().rect()
    })
}

fn text_of_different_sizes_shares_a_baseline() {
    var app = page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    // Text takes no pointer, so read positions from the accessibility tree.
    var title = h.get(core.ACCESS_ROLE_HEADING, 'Total').rect()
    var note = h.get(core.ACCESS_ROLE_LABEL, 'items').rect()
    // Aligned by baseline, not by bottom.
    tk.check(note.y > title.y, 'baseline: the small text starts lower')
    tk.check(note.y + note.h < title.y + title.h, 'baseline: aligned by baseline, not by bottom')
    var input = app.input
    tk.check(input.y < note.y && input.y + input.h > note.y + note.h, 'baseline: the input spans the small text')
    h.only(core.ACCESS_ROLE_TEXT_INPUT)
}

// A resizable column choosing its direction from the available width.
type adaptive_t:core.app_t = struct {
    f32 width
    f32 seen
    int builds
    r.rect_t first
    r.rect_t second
}

pub fn adaptive_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.builds += 1
    ui.column().w(core.sizing_fixed(self.width)).p(10.0).children(fn(ptr<core.ui_core_t> ui) {
        self.seen = ui.available_width()
        var style = core.style_column()
        if self.seen >= 300.0 { style = core.style_row() }
        ui.container(style.with_gap(8.0)).children(fn(ptr<core.ui_core_t> ui) {
            self.first = ui.button('First').response().rect()
            self.second = ui.button('Second').response().rect()
        })
    })
}

fn the_available_width_is_that_of_the_container_in_the_frame_shown() {
    var app = adaptive_t{width: 200.0}
    var h = tk.window(core.app_runner_app_for(&app))
    // The first frame already uses the container's inner width, not the window's.
    tk.check(app.seen == 180.0, 'available width: the first frame uses the inner width')
    h.frame()
    tk.check(app.first.x == app.second.x, 'available width: stacked vertically')
    tk.check(app.second.y > app.first.y, 'available width: the second below the first')
    var builds = app.builds
    h.frame()
    tk.check(app.builds == builds + 1, 'available width: one build when nothing changes')
    app.width = 360.0
    h.frame()
    tk.check(app.seen == 340.0, 'available width: a new width within the frame')
    h.frame()
    tk.check(app.first.y == app.second.y, 'available width: laid out in a row')
    tk.check(app.second.x > app.first.x, 'available width: the second beside the first')
}

type shadowed_t:core.app_t = struct {
    core.style_t style
}

pub fn shadowed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(40.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.container(self.style).children(fn(ptr<core.ui_core_t> ui) {})
    })
}

fn an_outer_shadow_follows_its_own_geometry() {
    var base = core.style_row().size(core.sizing_fixed(80.0), core.sizing_fixed(40.0))
    var black = r.color_hex(0)
    var expanded = base.box_shadow(core.box_shadow_new(0.0, black).with_offset(8.0, 6.0).with_spread(4.0))
    var app = shadowed_t{style: expanded}
    var h = tk.window(core.app_runner_app_for(&app))
    var page = h.pixel(1.0, 1.0)
    tk.check(h.pixel(80.0, 60.0) == page, 'shadow: no ink inside the empty box')
    tk.check(h.pixel(131.0, 89.0) == 0, 'shadow: a sharp corner stays sharp')
    tk.check(h.pixel(39.0, 60.0) == page, 'shadow: no ink on the opposite side')

    app.style = base.box_shadow(core.box_shadow_new(0.0, black).with_offset(-12.0, -8.0).with_spread(-4.0))
    h.frame()
    tk.check(h.pixel(34.0, 55.0) == 0, 'shadow: negative x shifts left')
    tk.check(h.pixel(80.0, 38.0) == 0, 'shadow: negative y shifts up')
    tk.check(h.pixel(30.0, 55.0) == page, 'shadow: negative spread shrinks')

    app.style = expanded.with_shadow(0.0, 10.0, black)
    h.frame()
    tk.check(h.pixel(80.0, 85.0) == 0, 'shadow: legacy vertical offset')
    tk.check(h.pixel(122.0, 60.0) == page, 'shadow: legacy replaces it')

    app.style = base.box_shadow(core.box_shadow_new(6.0, black).with_offset(36.0, 40.0).with_spread(-20.0))
    h.frame()
    tk.check(h.pixel(100.0, 100.0) == page, 'shadow: collapsed caster')

    app.style = base
    h.frame()
    [core.box_shadow_t; 2] shadows = [core.box_shadow_new(6.0, black.alpha(0.0)), core.box_shadow_new(0.0, black).with_spread(-2.0)]
    var k = 0
    for k < 2 {
        app.style = base.box_shadow(shadows[k])
        tk.check(h.frame().damaged == 0.0, 'shadow: no ink means no redraw')
        k += 1
    }
}

type tables_t:core.app_t = struct {
    vec<core.table_column_t> columns
}

pub fn tables_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w(core.sizing_fixed(300.0)).gap(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.table(self.columns, 3).show(fn(ptr<core.ui_table_row_t> row, int i) {
            var start = row.ui.text_mark()
            row.ui.write_int(i)
            row.text_written(start).show()
        })
        ui.table(self.columns, 100).show(fn(ptr<core.ui_table_row_t> row, int i) {
            var start = row.ui.text_mark()
            row.ui.write_int(i)
            row.text_written(start).show()
        })
    })
}

fn a_table_is_as_tall_as_its_rows_up_to_a_limit() {
    var app = tables_t{columns: vec<core.table_column_t>.alloc(&ac.heap, core.table_column_new('Name'), 1)}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var tables = h.all(core.ACCESS_ROLE_TABLE)
    var row = h.ctx().theme().row_height
    tk.check(tables.len() == 2, 'table: two tables')
    if tables.len() == 2 {
        tk.check(tables[0].rect().h == 4.0 * row + 3.0, 'table: as tall as its rows')
        tk.check(tables[1].rect().h == 240.0, 'table: up to a limit')
    }
}

u32 RED = 0xdc3d3d
u32 BLUE = 0x337aeb

type overlap_t:core.app_t = struct {
    int unused
}

pub fn overlap_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().children(fn(ptr<core.ui_core_t> ui) {
        // Over a rounded box, which is not a base rect.
        ui.stack().size(core.sizing_fixed(120.0), core.sizing_fixed(120.0)).children(fn(ptr<core.ui_core_t> ui) {
            ui.container(core.style_default().size(core.sizing_fixed(100.0), core.sizing_fixed(100.0)).rounded(12.0).bg(r.color_hex(RED))).show()
            ui.container(core.style_default().size(core.sizing_fixed(80.0), core.sizing_fixed(80.0)).offset(20.0, 20.0).bg(r.color_hex(BLUE))).show()
        })
        // Over text, drawn after the base rects.
        ui.stack().size(core.sizing_fixed(120.0), core.sizing_fixed(60.0)).children(fn(ptr<core.ui_core_t> ui) {
            ui.container(core.style_column().size(core.sizing_fixed(120.0), core.sizing_fixed(60.0)).bg(r.color_hex(RED))).children(fn(ptr<core.ui_core_t> ui) {
                ui.text('Covered').show()
            })
            ui.container(core.style_default().size(core.sizing_fixed(120.0), core.sizing_fixed(60.0)).bg(r.color_hex(BLUE))).show()
        })
    })
}

fn a_stack_draws_a_plain_box_over_what_comes_before_it() {
    var app = overlap_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 200.0, 200.0)
    tk.check(h.pixel(50.0, 50.0) == BLUE, 'stack: a plain box over a rounded one')
    var all = true
    var y = 120
    for y < 180 {
        var x = 0
        for x < 120 {
            if h.pixel(x as f32, y as f32) != BLUE { all = false }
            x += 1
        }
        y += 1
    }
    tk.check(all, 'stack: a plain box over text')
}

type labels_t:core.app_t = struct {
    string first
    int width
    u32 clamp
    bool swap
}

pub fn labels_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().gap(4.0).children(fn(ptr<core.ui_core_t> ui) {
        [string; 2] texts = [self.first, 'AV kerning and trailing spaces  ']
        if self.swap {
            var t = texts[0]
            texts[0] = texts[1]
            texts[1] = t
        }
        ui.text(texts[0]).w(core.sizing_fixed(self.width as f32)).show()
        ui.text(texts[1]).text_sm().w(core.sizing_fixed((self.width + 15) as f32)).line_clamp(self.clamp).show()
        // The same label at another width, in fewer lines.
        ui.text(self.first).w(core.sizing_fixed((self.width + 80) as f32)).show()
    })
}

fn kept_label_layouts_match_fresh_ones_as_labels_change() {
    var labels = labels_t{}
    var kept = core.app_runner_new_theme(core.app_runner_app_for(&labels), 240.0, 200.0, tk.theme_light())
    kept.start()
    var out = core.offscreen_new(240.0, 200.0, 1.0)
    var fresh = core.offscreen_new(240.0, 200.0, 1.0)
    // Each step changes one thing: the text, the width, the line clamp, the order.
    [string; 5] firsts = ['第一段中文说明文字，换行', '第二段中文说明文字，换行', '第二段中文说明文字，换行', '第二段中文说明文字，换行', '第二段中文说明文字，换行']
    [int; 5] widths = [62, 62, 110, 110, 110]
    [u32; 5] clamps = [3, 3, 3, 1, 1]
    [bool; 5] swaps = [false, false, false, false, true]
    var k = 0
    for k < 5 {
        labels.first = firsts[k]
        labels.width = widths[k]
        labels.clamp = clamps[k]
        labels.swap = swaps[k]
        var now = 1.0 + (k as f64) / 60.0
        out.frame(&kept, now)
        var copy = labels
        var once = core.app_runner_new_theme(core.app_runner_app_for(&copy), 240.0, 200.0, tk.theme_light())
        once.start()
        fresh.frame(&once, now)
        var case_name = tk.cat('kept labels: case ', tk.itoa(k))
        var a = out.snapshot().pixels
        var b = fresh.snapshot().pixels
        var same = a.len() == b.len()
        var i = 0
        for same && i < a.len() {
            if a[i] != b[i] { same = false }
            i += 1
        }
        tk.check(same, case_name)
        var tree = kept.ui.accessibility()
        var heights = vec<f32>.alloc(&ac.heap, 0.0, 0)
        var n = 0
        for n < tree.nodes.len() {
            var node = tree.nodes[n]
            if node.has_value && node.value == labels.first { heights.push(node.bounds.h) }
            n += 1
        }
        if !labels.swap {
            tk.check(heights.len() >= 2 && heights[0] > heights[1], tk.cat(case_name, ': fewer lines when wider'))
        }
        k += 1
    }
}

fn main() {
    text_of_different_sizes_shares_a_baseline()
    the_available_width_is_that_of_the_container_in_the_frame_shown()
    an_outer_shadow_follows_its_own_geometry()
    a_table_is_as_tall_as_its_rows_up_to_a_limit()
    a_stack_draws_a_plain_box_over_what_comes_before_it()
    kept_label_layouts_match_fresh_ones_as_labels_change()
    tk.report('layout_model')
}
