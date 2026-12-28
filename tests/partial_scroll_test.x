import cpui.core as core
import cpui.render as r

// The scrolling tests of tests/integration/partial.rs that the lists and areas both ways reach:
// frames drawn in part match frames drawn whole, and scrolling copies what it can.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// partial.rs Twins: the same app drawn in part (with `buffers` buffers) and whole.
type twins_t = struct {
    core.app_runner_t partial
    core.offscreen_t partial_screen
    core.app_runner_t full
    core.offscreen_t full_screen
    f64 start
    int ms
}

fn twins(core.app_runner_app_t a, core.app_runner_app_t b, f32 w, f32 h, f32 scale, int buffers):twins_t {
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var t = twins_t{
        partial: core.app_runner_new_theme(a, w, h, theme),
        partial_screen: core.offscreen_new(w, h, scale).with_buffers(buffers),
        full: core.app_runner_new_theme(b, w, h, theme),
        full_screen: core.offscreen_new(w, h, scale),
        start: 1.0,
    }
    t.partial.start()
    t.full.start()
    return t
}

fn twins_t.input(*self, f32 x, f32 y, f32 dx, f32 dy) {
    var p = &self.partial.ui.ctx.input
    var f = &self.full.ui.ctx.input
    p.has_pointer = true
    p.pointer_x = x
    p.pointer_y = y
    p.scroll_x = dx
    p.scroll = dy
    f.has_pointer = true
    f.pointer_x = x
    f.pointer_y = y
    f.scroll_x = dx
    f.scroll = dy
}

// Draws both 16 ms after the last frame, and checks that they match.
fn twins_t.step(*self, string name):core.frame_output_t {
    self.ms += 16
    var now = self.start + (self.ms as f64) / 1000.0
    var out = self.partial_screen.frame(&self.partial, now)
    self.full_screen.invalidate()
    self.full_screen.frame(&self.full, now)
    var a = &self.partial_screen.target.pixels
    var b = &self.full_screen.target.pixels
    var differ = 0
    var i = 0
    var n = a.len()
    if b.len() != n { differ = 1 }
    for i < n && differ == 0 {
        if (*a)[i] != (*b)[i] { differ += 1 }
        i += 1
    }
    check(differ == 0, name)
    return out
}

fn twins_t.deinit(*self) {
    self.partial_screen.target.pixels.deinit()
    self.full_screen.target.pixels.deinit()
}

// ---------------------------------------------------------------------------
// A virtual list keeps copying across rows.
// ---------------------------------------------------------------------------

type rows_t:core.app_t = struct {
    int unused
}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().w_fill().h_px(32.0).px(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Header').show()
    })
    var shadow = ui.theme.shadow
    var surface = ui.theme.surface
    ui.list(1000).row_height(28.7).fill().show(fn(ptr<core.ui_core_t> ui, int i) {
        var style = core.style_row().fill().px(12.0).bg(surface).with_shadow(4.0, 1.0, shadow)
        ui.row().style(style).children(fn(ptr<core.ui_core_t> ui) {
            var start = ui.text_mark()
            ui.write_str('第 ')
            ui.write_int(i)
            ui.write_str(' 行 Row')
            ui.text_written(start).show()
        })
    })
    ui.row().w_fill().h_px(24.0).px(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Footer').show()
    })
}

fn a_virtual_list_keeps_copying_across_rows() {
    var w = 480.0 as f32
    var h = 360.0 as f32
    var buffers = 1
    for buffers <= 3 {
        var a = rows_t{}
        var b = rows_t{}
        var t = twins(core.app_runner_app_for(&a), core.app_runner_app_for(&b), w, h, 2.0, buffers)
        var k = 0
        for k <= buffers {
            t.step('list: the first frames match')
            k += 1
        }
        // Far down, the rows lay out below a spacer of many rows. Each crossing of a row adds and
        // drops rows at the ends, and moves the others by rounding error.
        t.input(240.0, 180.0, 0.0, 700.0)
        t.step('list: scrolled far down, the frames match')
        [f32; 9] steps = [7.0, 7.0, 7.0, 7.0, 14.0, 35.0, -7.0, -28.0, -14.0]
        var s = 0
        for s < 9 {
            t.input(240.0, 180.0, 0.0, steps[s])
            var out = t.step('list: scrolled, the frames match')
            check(out.damaged < w * h * 0.45, 'list: scrolling copies the rows it keeps')
            s += 1
        }
        t.deinit()
        buffers += 1
    }
}

// ---------------------------------------------------------------------------
// An area scrolling both ways copies diagonally.
// ---------------------------------------------------------------------------

type grid_t:core.app_t = struct {
    int unused
}

pub fn grid_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var shadow = ui.theme.shadow
    var surface = ui.theme.surface
    ui.scroll().both_axes().fill().p(8.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var row = 0
        for row < 30 {
            ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
                var column = 0
                for column < 12 {
                    var style = core.style_row().w_px(90.0).h_px(40.0).bg(surface).with_shadow(4.0, 1.0, shadow)
                    style.padding = core.edges_all(6.0)
                    ui.row().style(style).children(fn(ptr<core.ui_core_t> ui) {
                        var start = ui.text_mark()
                        ui.write_int(row)
                        ui.write_str(':')
                        ui.write_int(column)
                        ui.text_written(start).show()
                    })
                    column += 1
                }
            })
            row += 1
        }
    })
}

fn an_area_scrolling_both_ways_copies_diagonally() {
    var w = 360.0 as f32
    var h = 280.0 as f32
    [f32; 3] scales = [1.0, 2.0, 1.5]
    var k = 0
    for k < 3 {
        var a = grid_t{}
        var b = grid_t{}
        var t = twins(core.app_runner_app_for(&a), core.app_runner_app_for(&b), w, h, scales[k], 2)
        var f = 0
        for f <= 2 {
            t.step('grid: the first frames match')
            f += 1
        }
        [f32; 4] dxs = [13.0, -5.0, 40.0, 7.5]
        [f32; 4] dys = [7.0, 21.0, -9.0, 7.5]
        var s = 0
        for s < 4 {
            t.input(180.0, 140.0, dxs[s], dys[s])
            var out = t.step('grid: scrolled both ways, the frames match')
            check(out.damaged < w * h / 2.0, 'grid: scrolling both ways copies diagonally')
            s += 1
        }
        t.deinit()
        k += 1
    }
}

fn main() {
    a_virtual_list_keeps_copying_across_rows()
    an_area_scrolling_both_ways_copies_diagonally()
    println('partial_scroll tests:', g_pass, 'passed,', g_fail, 'failed')
}
