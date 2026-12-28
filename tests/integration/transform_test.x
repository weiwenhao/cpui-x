import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/transform.rs: subtree 2D scale and translate transforms. The other tests of the
// file are in tests/ui_transform_test.x.

type drag_app_t:core.app_t = struct {
    r.rect_t source
    r.rect_t target
    r.rect_t area
    // Option<u32>
    bool has_dropped
    u32 dropped
    int moves
}

pub fn drag_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.stack().fill().scale(0.5).translate(40.0, 20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().absolute().left(20.0).top(20.0).gap(40.0).children(fn(ptr<core.ui_core_t> ui) {
            var src = ui.button('Source').w(core.sizing_fixed(100.0)).response()
            self.source = src.rect()
            ui.drag_source(&src, fn():u32 {
                return 7 as u32
            })
            var dst = ui.button('Target').w(core.sizing_fixed(100.0)).response()
            self.target = dst.rect()
            var target = ui.drop_target<u32>(&dst)
            var v = target.drop<u32>()
            if v != null {
                self.has_dropped = true
                self.dropped = *v
            }
            var canvas = ui.canvas(core.sizing_fixed(100.0), core.sizing_fixed(40.0)).track_pointer().paint(fn(ptr<core.painter_t> p) {})
            self.area = canvas.rect()
            if canvas.hovered {
                self.moves += 1
                ui.set_cursor(core.CURSOR_CROSSHAIR)
            }
        })
    })
}

fn drag_and_drop_and_track_pointer_work_inside_transformed_subtree() {
    var app = drag_app_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var src = tk.rect_center(app.source)
    var dst = tk.rect_center(app.target)
    h.drag_at(src[0], src[1], dst[0], dst[1])
    tk.check(app.has_dropped && app.dropped == 7, 'transform: dropped on the scaled target')

    var area = app.area
    var out = h.move_to(area.x + 10.0, area.y + 10.0)
    tk.check(out.cursor == core.CURSOR_CROSSHAIR, 'transform: the canvas sets the cursor')
    var input = h.input()
    input.has_pointer = true
    input.pointer_x = area.x + 15.0
    input.pointer_y = area.y + 10.0
    // track_pointer inside a transformed canvas requests frames on motion.
    tk.check(h.ctx().pointer_moved(), 'transform: track_pointer asks for frames on motion')
}

type rich_custom_app_t:core.app_paint_t = struct {
    bool link_clicked
    r.rect_t custom_rect
    r.rect_t label_rect
}

pub fn rich_custom_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.stack().fill().scale(0.5).translate(40.0, 20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().absolute().left(20.0).top(20.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
            var clicked = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
                t.text('See ')
                t.link('docs', '1')
            }).clicked_key()
            if clicked.some && clicked.key == '1' { self.link_clicked = true }
            self.label_rect = ui.text('Copy me').selectable().response().rect()
            self.custom_rect = ui.custom_area(1 as u32, core.sizing_fixed(100.0), core.sizing_fixed(40.0)).response().rect()
        })
    })
}

pub fn rich_custom_app_t.paint(*self, u32 key, ptr<r.frame_t> frame, r.rect_t rect):void {
    if key == 1 { frame.rect(rect, r.color_hex(0x16a34a)) }
}

fn rich_text_links_selectable_text_and_custom_area_work_when_transformed() {
    var app = rich_custom_app_t{}
    var h = tk.window(core.app_runner_app_with_paint(&app))
    h.click(core.ACCESS_ROLE_LINK, 'docs')
    tk.check(app.link_clicked, 'transform: the link is clicked')

    // Custom area draws at its transformed window coordinates.
    var cr = app.custom_rect
    tk.check(cr.w == 50.0 && cr.h == 20.0, 'transform: the custom area is scaled')
    var c = tk.rect_center(cr)
    tk.check(h.pixel(c[0], c[1]) == 0x16a34a, 'transform: the custom area paints where it is')

    // Double-clicking selectable text inside the scaled subtree selects and copies the word.
    var lr = app.label_rect
    var x = lr.x + 4.0
    var y = lr.y + lr.h / 2.0
    h.click_at(x, y)
    h.click_at(x, y)
    var out = h.key(core.KEY_COPY)
    tk.check(out.has_clipboard && out.clipboard == 'Copy', 'transform: a double click selects the word')
}

type ignored_app_t:core.app_t = struct {
    int unused
}

pub fn ignored_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().w_px(200.0).h_px(100.0).scale(0.5).translate(80.0, 40.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('InsideScroll').w(core.sizing_fixed(100.0)).show()
    })
    ui.overlay(core.place_at(20.0, 140.0)).scale(0.5).translate(80.0, 40.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('InsideOverlay').w(core.sizing_fixed(100.0)).show()
    })
}

fn scroll_areas_and_overlays_ignore_scale_and_translate_on_themselves() {
    var app = ignored_app_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(h.get(core.ACCESS_ROLE_BUTTON, 'InsideScroll').rect().w == 100.0, 'transform: a scroll area ignores its own')
    tk.check(h.get(core.ACCESS_ROLE_BUTTON, 'InsideOverlay').rect().w == 100.0, 'transform: an overlay ignores its own')
}

fn main() {
    drag_and_drop_and_track_pointer_work_inside_transformed_subtree()
    rich_text_links_selectable_text_and_custom_area_work_when_transformed()
    scroll_areas_and_overlays_ignore_scale_and_translate_on_themselves()
    tk.report('transform')
}
