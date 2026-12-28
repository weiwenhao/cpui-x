import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/widgets.rs: the tests not yet ported (the rest are in ui_canvas_test,
// ui_tabs_test and ui_widget_test).

type controls_t:core.app_t = struct {
    f64 value
    r.rect_t slider
    int changed
    int tab
    r.rect_t tabs
    int tab_changes
    f64 progress
    bool unknown
    r.rect_t bar
}

pub fn controls_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(16.0).w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        var slider = ui.slider_mut(&self.value, 0.0, 10.0, false).step(1.0).response()
        self.slider = slider.rect()
        if slider.changed { self.changed += 1 }
        var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
        tabs.push(core.ui_tab(0, '概览'))
        tabs.push(core.ui_tab(1, '设置'))
        tabs.push(core.ui_tab(2, '关于'))
        var t = ui.tabs(&self.tab, tabs).response()
        self.tabs = t.rect()
        if t.changed { self.tab_changes += 1 }
        if self.unknown {
            self.bar = ui.progress_unknown().response().rect()
        } else {
            self.bar = ui.progress(self.progress).response().rect()
        }
    })
}

fn sliders_follow_the_pointer_and_snap_to_steps() {
    var app = controls_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var s = app.slider
    h.press_at(s.x + s.w - 1.0, s.y + 8.0)
    h.frame()
    tk.check(app.value == 10.0, 'slider: a press at the end')
    h.move_to(s.x + 8.0 + (s.w - 16.0) * 0.43, s.y + 8.0)
    tk.check(app.value == 4.0, 'slider: follows the pointer to the nearest step')
    h.release()
    h.move_to(s.x + 1.0, s.y + 8.0)
    tk.check(app.value == 4.0, 'slider: let go, it stays')
    tk.check(app.changed == 2, 'slider: two changes')
}

fn progress_fills_its_fraction() {
    var app = controls_t{progress: 0.5}
    var h = tk.window(core.app_runner_app_for(&app))
    var bar = app.bar
    var y = bar.y + bar.h / 2.0
    var start = h.pixel(bar.x + 10.0, y)
    var end = h.pixel(bar.x + bar.w - 10.0, y)
    tk.check(start != end, 'progress: the filled part and the track differ')
    tk.check(h.pixel(bar.x + bar.w * 0.45, y) == start, 'progress: filled to the middle')
    tk.check(h.pixel(bar.x + bar.w * 0.55, y) == end, 'progress: the track after the middle')
}

fn progress_of_unknown_length_moves_until_it_has_a_fraction() {
    var app = controls_t{unknown: true}
    var h = tk.window(core.app_runner_app_for(&app))
    var out = h.advance(0.3)
    tk.check(out.damaged > 0.0 && out.repaint, 'unknown progress: a part of it keeps moving')
    tk.check(!h.only(core.ACCESS_ROLE_PROGRESS_INDICATOR).node.has_numeric, 'unknown progress: it tells no value')
    app.unknown = false
    h.frame()
    tk.check(!h.frame().repaint, 'unknown progress: with a fraction, it comes to rest')
}

// ---- Board: a bitmap drawn smaller in a scroll area ----

type board_t:core.app_t = struct {
    core.bitmap_t bitmap
    r.rect_t rect
}

pub fn board_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().w_px(40.0).h_px(60.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().pt(7.0).h_px(400.0).children(fn(ptr<core.ui_core_t> ui) {
            self.rect = ui.image(self.bitmap).size(core.sizing_fixed(3.0), core.sizing_fixed(3.0)).response().rect()
        })
    })
}

fn checker(int side):core.bitmap_t {
    var n = side * side
    var bytes = vec<u8>.alloc(&ac.heap, 0, n * 4)
    var i = 0
    for i < n {
        var v = 0 as u8
        if (i + i / side) % 2 == 0 { v = 255 }
        bytes[i * 4] = v
        bytes[i * 4 + 1] = v
        bytes[i * 4 + 2] = v
        bytes[i * 4 + 3] = 255
        i += 1
    }
    return core.bitmap_from_rgba(side as u32, side as u32, &bytes[0] as anyptr, n * 4).bitmap
}

fn bitmaps_drawn_smaller_stay_averaged_as_they_scroll() {
    var app = board_t{bitmap: checker(6)}
    var h = tk.harness_with(tk.setup_new().size(40.0, 60.0).scale(1.5), core.app_runner_app_for(&app))
    var averaged = true
    var step = 0
    for step < 24 {
        var input = h.input()
        input.has_pointer = true
        input.pointer_x = 20.0
        input.pointer_y = 30.0
        input.scroll = 0.25
        input.touch_scroll = true
        input.down = true
        h.frame()
        var image = h.snapshot()
        var rect = app.rect
        var x0 = ((rect.x * 1.5) as u32) + 1
        var x1 = ((( rect.x + rect.w) * 1.5) as u32) - 1
        var y0 = ((rect.y * 1.5) as u32) + 1
        var y1 = (((rect.y + rect.h) * 1.5) as u32) - 1
        var y = y0
        for y < y1 {
            var x = x0
            for x < x1 {
                var p = image.pixel(x, y) & (0xffffff as u32)
                if p == 0 || p == 0xffffff { averaged = false }
                x += 1
            }
            y += 1
        }
        step += 1
    }
    tk.check(averaged, 'scrolled bitmap: every pixel stays averaged')
}

// ---- Service: a bitmap icon in a button ----

type service_t:core.app_t = struct {
    core.bitmap_t bitmap
}

pub fn service_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Service').icon(core.icon_bitmap(self.bitmap)).show()
}

fn a_bitmap_icon_is_scaled_into_the_icon_square_without_stretching() {
    var n = 64 * 32
    var bytes = vec<u8>.alloc(&ac.heap, 0, n * 4)
    var i = 0
    for i < n {
        bytes[i * 4] = 255
        bytes[i * 4 + 3] = 255
        i += 1
    }
    var app = service_t{bitmap: core.bitmap_from_rgba(64, 32, &bytes[0] as anyptr, n * 4).bitmap}
    var h = tk.sized(core.app_runner_app_for(&app), 200.0, 60.0)
    var image = h.snapshot()
    var min_x = 100000 as u32
    var max_x = 0 as u32
    var min_y = 100000 as u32
    var max_y = 0 as u32
    var found = false
    var y = 0 as u32
    for y < image.height {
        var x = 0 as u32
        for x < image.width {
            if (image.pixel(x, y) & (0xffffff as u32)) == 0xff0000 {
                found = true
                if x < min_x { min_x = x }
                if x > max_x { max_x = x }
                if y < min_y { min_y = y }
                if y > max_y { max_y = y }
            }
            x += 1
        }
        y += 1
    }
    var side = (tk.theme_light().font_size as int) + 2
    var w = (max_x - min_x + 1) as int
    var hh = (max_y - min_y + 1) as int
    var d = hh - side / 2
    if d < 0 { d = -d }
    tk.check(found && w == side && d <= 1, 'bitmap icon: fills the icon square across, half as high')
}

fn main() {
    sliders_follow_the_pointer_and_snap_to_steps()
    progress_fills_its_fraction()
    progress_of_unknown_length_moves_until_it_has_a_fraction()
    bitmaps_drawn_smaller_stay_averaged_as_they_scroll()
    a_bitmap_icon_is_scaled_into_the_icon_square_without_stretching()
    tk.report('widgets')
}
