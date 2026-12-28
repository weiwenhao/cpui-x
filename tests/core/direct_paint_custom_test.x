import cpui.src.core
import cpui.src.render as r

int passed = 0
int failed = 0

fn check(bool cond, string label) {
    if cond {
        passed = passed + 1
    } else {
        println('FAIL:', label)
        failed = failed + 1
    }
}

// ---------------------------------------------------------------------------
// 1. Multi-dirty-rect partial redraw
// ---------------------------------------------------------------------------

type multi_rect_app_t:core.app_t = struct {
    r.color_t top_color
    r.color_t bottom_color
}

pub fn multi_rect_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().p(12.0 as f32).gap(80.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().w_px(80.0 as f32).h_px(24.0 as f32).bg(self.top_color).children(fn(ptr<core.ui_core_t> ui) {})
        ui.row().w_px(80.0 as f32).h_px(24.0 as f32).bg(r.color_hex(0x00aa00)).children(fn(ptr<core.ui_core_t> ui) {})
        ui.row().w_px(80.0 as f32).h_px(24.0 as f32).bg(self.bottom_color).children(fn(ptr<core.ui_core_t> ui) {})
    })
}

fn test_multi_dirty_rect_redraw() {
    var app = multi_rect_app_t{
        top_color: r.color_hex(0xff0000),
        bottom_color: r.color_hex(0x0000ff),
    }
    var target = core.offscreen_new(200.0 as f32, 300.0 as f32, 1.0 as f32)
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 200.0 as f32, 300.0 as f32)
    runner.start()

    target.frame(&runner, 0.0)
    check(!target.target.last_skipped, 'initial multi-rect frame paints')
    check(target.target.pixel_at(30, 20) == 0xffff0000, 'top box initial red')
    check(target.target.pixel_at(30, 124) == 0xff00aa00, 'middle box initial green')
    check(target.target.pixel_at(30, 228) == 0xff0000ff, 'bottom box initial blue')

    // Idle frame skips
    target.frame(&runner, 0.016)
    check(target.target.last_skipped, 'multi-rect idle frame skips')

    // Change BOTH top and bottom disjoint boxes at once
    app.top_color = r.color_hex(0x112233)
    app.bottom_color = r.color_hex(0x445566)
    target.frame(&runner, 0.032)
    check(target.target.last_partial, 'disjoint change uses partial redraw')
    check(target.target.last_dirty_count == 2, 'disjoint change paints 2 separate dirty rects')
    check(target.target.pixel_at(30, 20) == 0xff112233, 'top box updated via multi-rect partial')
    check(target.target.pixel_at(30, 124) == 0xff00aa00, 'middle box untouched between dirty rects')
    check(target.target.pixel_at(30, 228) == 0xff445566, 'bottom box updated via multi-rect partial')

    // Compare partial pixels byte-for-byte with a forced full redraw
    var partial_copy = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.048)
    var same = true
    var pi = 0
    for pi < partial_copy.pixels.len() {
        if partial_copy.pixels[pi] != target.target.pixels[pi] {
            same = false
            break
        }
        pi += 1
    }
    check(same, 'multi-rect partial pixels match forced full redraw byte-for-byte')
    partial_copy.pixels.deinit()
    target.target.pixels.deinit()
}

// ---------------------------------------------------------------------------
// 2. Canvas / Painter (UI_CORE_CONTENT_DRAWING) & CustomArea (UI_CORE_CONTENT_CUSTOM)
// ---------------------------------------------------------------------------

type drawing_custom_app_t:core.app_paint_t = struct {
    r.color_t bar_color
    r.color_t custom_color
    u64 custom_rev
    bool use_custom_rev
    int custom_paint_calls
    u32 last_tag
}

pub fn drawing_custom_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().p(10.0 as f32).gap(10.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.canvas(core.sizing_fixed(80.0 as f32), core.sizing_fixed(30.0 as f32)).paint(fn(ptr<core.painter_t> p) {
            p.rect(r.rect_new(0.0 as f32, 0.0 as f32, 80.0 as f32, 30.0 as f32), self.bar_color)
            p.rounded(r.rect_new(34.0 as f32, 9.0 as f32, 12.0 as f32, 12.0 as f32), 6.0 as f32, r.color_hex(0xffffff))
        })
        if self.use_custom_rev {
            ui.custom_area(77 as u32, core.sizing_fixed(80.0 as f32), core.sizing_fixed(30.0 as f32)).revision(self.custom_rev).show()
        } else {
            ui.custom_area(77 as u32, core.sizing_fixed(80.0 as f32), core.sizing_fixed(30.0 as f32)).show()
        }
    })
}

pub fn drawing_custom_app_t.paint(*self, u32 tag, ptr<r.frame_t> frame, r.rect_t rect):void {
    self.custom_paint_calls += 1
    self.last_tag = tag
    frame.rect(rect, self.custom_color)
}

fn test_drawing_and_custom_dispatch() {
    var app = drawing_custom_app_t{
        bar_color: r.color_hex(0x2266cc),
        custom_color: r.color_hex(0xcc6622),
        custom_rev: 1 as u64,
        use_custom_rev: true,
    }
    var target = core.offscreen_new(160.0 as f32, 120.0 as f32, 1.0 as f32)
    var runner = core.app_runner_new(core.app_runner_app_with_paint(&app), 160.0 as f32, 120.0 as f32)
    runner.start()

    target.frame(&runner, 0.0)
    check(app.custom_paint_calls == 1 && app.last_tag == 77 as u32, 'custom_area invokes App::paint with tag 77')
    check(target.target.pixel_at(15, 20) == 0xff2266cc, 'canvas painter draws rect pixels')
    check(target.target.pixel_at(50, 25) == 0xffffffff, 'canvas painter draws fill_circle pixels')
    check(target.target.pixel_at(20, 60) == 0xffcc6622, 'custom_area App::paint draws rect pixels')

    // Unchanged canvas cmds + unchanged custom revision -> idle skip!
    target.frame(&runner, 0.016)
    check(target.target.last_skipped, 'unchanged canvas and revisioned custom_area skip idle frame')
    check(app.custom_paint_calls == 1, 'skipped frame does not call App::paint')

    // Change canvas command color -> partial redraw updates canvas only
    app.bar_color = r.color_hex(0x008844)
    target.frame(&runner, 0.032)
    check(target.target.last_partial, 'canvas command change triggers partial redraw')
    check(target.target.pixel_at(15, 20) == 0xff008844, 'canvas command change updates pixels')
    check(target.target.pixel_at(20, 60) == 0xffcc6622, 'custom_area pixels preserved')

    // Bump custom_area revision -> partial redraw calls App::paint and updates pixels
    app.custom_color = r.color_hex(0x9933cc)
    app.custom_rev = 2 as u64
    target.frame(&runner, 0.048)
    check(target.target.last_partial, 'custom_area revision change triggers partial redraw')
    check(app.custom_paint_calls >= 2, 'custom_area revision change invokes App::paint')
    check(target.target.pixel_at(20, 60) == 0xff9933cc, 'custom_area updates pixels')

    // Without explicit revision, custom_area repaints every frame (CPUI parity)
    app.use_custom_rev = false
    app.custom_color = r.color_hex(0x555555)
    target.frame(&runner, 0.064)
    check(!target.target.last_skipped, 'unrevisioned custom_area does not skip')
    check(target.target.pixel_at(20, 60) == 0xff555555, 'unrevisioned custom_area repaints')
    var prev_calls = app.custom_paint_calls
    target.frame(&runner, 0.080)
    check(!target.target.last_skipped && app.custom_paint_calls > prev_calls, 'unrevisioned custom_area repaints every frame')

    target.target.pixels.deinit()
}

fn main() {
    test_multi_dirty_rect_redraw()
    test_drawing_and_custom_dispatch()
    println(passed, 'passed,', failed, 'failed')
}
