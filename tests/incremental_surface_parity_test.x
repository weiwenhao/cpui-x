import cpui.core as core
import cpui.render as r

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

fn buffers_equal(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

// ---------------------------------------------------------------------------
// 1. Fixed overlay declared BEFORE a scrolling container (overlapping clip)
// ---------------------------------------------------------------------------

type overlay_scroll_app_t:core.app_t = struct {
    bool overlay_over_scroll
    int highlight
}

fn overlay_scroll_row(ptr<core.ui_core_t> ui, int i):void {
    var bg = ui.theme.background
    if (i % 2) == 1 { bg = r.color_hex(0xf1f5f9) }
    ui.row().w_fill().h_px(28.0 as f32).px(12.0 as f32).items_center().bg(bg).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Scroll row item').show()
    })
}

pub fn overlay_scroll_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // Declare a fixed floating overlay BEFORE the scroll container!
    var ov_y = 110.0 as f32
    if !self.overlay_over_scroll { ov_y = 4.0 as f32 }
    var ov_style = core.style_row().p(8.0 as f32).bg(r.color_hex(0x2563eb)).rounded(6.0 as f32)
    ui.overlay(core.place_at(120.0 as f32, ov_y)).style(ov_style).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Fixed Overlay').text_color(r.color_hex(0xffffff)).show()
    })

    ui.column().w_fill().h_fill().p(16.0 as f32).gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().w_fill().h_px(36.0 as f32).items_center().children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Header').show()
        })
        ui.list(200).row_height(28.0 as f32).fill().scrollbar(core.SCROLLBAR_NEVER).show(fn(ptr<core.ui_core_t> ui, int i) {
            overlay_scroll_row(ui, i)
        })
    })
}

fn test_fixed_overlay_over_scrolled_area() {
    var app = overlay_scroll_app_t{overlay_over_scroll: true, highlight: 0}
    var target = core.offscreen_new(400.0 as f32, 320.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 400.0 as f32, 320.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    check(runner.last_build_ok, 'overlay-over-scroll initial frame builds')

    // Force scroll-copy candidate evaluation on wheel scroll
    runner.ui.ctx.damage.force_move = true
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = 200.0 as f32
    runner.ui.ctx.input.pointer_y = 180.0 as f32
    runner.ui.ctx.input.scroll = 42.0 as f32
    target.frame(&runner, 0.016)
    check(!target.target.last_had_move, 'earlier-declared overlay covering scroll clip blocks scroll pixel move')

    var inc = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.032)
    check(buffers_equal(inc.pixels, target.target.pixels), 'scroll under earlier-declared fixed overlay matches forced full redraw byte-for-byte')
    inc.pixels.deinit()

    // Move overlay OUTSIDE scroll clip -> the rows move (context_damage_shift.x) and match full redraw.
    app.overlay_over_scroll = false
    target.frame(&runner, 0.048)
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = 200.0 as f32
    runner.ui.ctx.input.pointer_y = 180.0 as f32
    runner.ui.ctx.input.scroll = 28.0 as f32
    target.frame(&runner, 0.064)
    // damage.rs moved_area gives up with any overlay (a layer above 0); here only one that lies over the rows counts.
    check(target.target.last_had_move, 'an overlay outside the scroll clip leaves the rows to be moved')
    var inc2 = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.080)
    check(buffers_equal(inc2.pixels, target.target.pixels), 'scroll with non-overlapping overlay matches forced full redraw byte-for-byte')
    inc2.pixels.deinit()
    target.target.pixels.deinit()
}

// ---------------------------------------------------------------------------
// 2. Transparent surface with translucent panels + incremental partial redraw
// ---------------------------------------------------------------------------

type transparent_app_t:core.app_t = struct {
    int step
}

pub fn transparent_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().h_fill().p(20.0 as f32).gap(12.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var bg1 = r.color_hex(0x2563eb).alpha(0.55 as f32)
        if (self.step % 2) == 1 { bg1 = r.color_hex(0x16a34a).alpha(0.65 as f32) }
        ui.row().w_px(220.0 as f32).h_px(44.0 as f32).p(10.0 as f32).bg(bg1).rounded(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Translucent card').text_color(r.color_hex(0xffffff)).show()
        })
        ui.row().w_px(180.0 as f32).h_px(36.0 as f32).p(8.0 as f32).bg(r.color_hex(0x18181b).alpha(0.8 as f32)).rounded(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Steady pill').text_color(r.color_hex(0xfafafa)).show()
        })
    })
}

fn test_transparent_surface_incremental_parity() {
    var app = transparent_app_t{step: 0}
    var target = core.offscreen_new_transparent(320.0 as f32, 200.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 320.0 as f32, 200.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    // Corner pixel (0, 0) outside padded cards must be completely transparent 0x00000000.
    check(target.target.pixel_at(0, 0) == (0 as u32), 'transparent surface clears untouched corners to alpha 0')

    // Mutate only the top translucent card -> partial redraw must clear dirty rect to transparent before blending!
    app.step = 1
    target.frame(&runner, 0.016)
    check(target.target.last_partial && !target.target.last_skipped, 'transparent surface update uses partial redraw')
    check(target.target.pixel_at(0, 0) == (0 as u32), 'transparent corner stays alpha 0 after partial redraw')
    var inc = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.032)
    check(buffers_equal(inc.pixels, target.target.pixels), 'transparent surface partial redraw matches forced full redraw byte-for-byte')
    inc.pixels.deinit()
    target.target.pixels.deinit()
}

// ---------------------------------------------------------------------------
// 3. Rotating triple buffers (buffer age = 3) across sequential partial edits
// ---------------------------------------------------------------------------

type triple_buf_app_t:core.app_t = struct {
    int active_slot
}

pub fn triple_buf_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().h_fill().p(16.0 as f32).gap(10.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < 4 {
            var bg = r.color_hex(0xe4e4e7)
            if i == self.active_slot { bg = r.color_hex(0x2563eb) }
            ui.row().w_px(200.0 as f32).h_px(32.0 as f32).px(10.0 as f32).items_center().bg(bg).rounded(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                ui.text('Slot row').show()
            })
            i += 1
        }
    })
}

fn test_rotating_triple_buffer_parity() {
    var app = triple_buf_app_t{active_slot: 0}
    var target = core.offscreen_new(300.0 as f32, 220.0 as f32, 2.0 as f32).with_buffers(3)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 300.0 as f32, 220.0 as f32, theme)
    runner.start()

    // Reference single-buffer target invalidated every frame for exact ground truth.
    var ref_app = triple_buf_app_t{active_slot: 0}
    var ref_target = core.offscreen_new(300.0 as f32, 220.0 as f32, 2.0 as f32)
    var ref_runner = core.app_runner_new_theme(core.app_runner_app_for(&ref_app), 300.0 as f32, 220.0 as f32, theme)
    ref_runner.start()

    var saw_partial_rotated = false
    var all_match = true
    var step = 0
    for step < 8 {
        var slot = step % 4
        app.active_slot = slot
        ref_app.active_slot = slot
        var t = (step as f64) * 0.016
        target.frame(&runner, t)
        ref_target.invalidate()
        ref_target.frame(&ref_runner, t)
        if step >= 3 && target.target.last_partial { saw_partial_rotated = true }
        if !buffers_equal(target.target.pixels, ref_target.target.pixels) {
            all_match = false
        }
        step += 1
    }
    check(saw_partial_rotated, 'triple-buffered swap chain uses age-3 partial redraw after warmup')
    check(all_match, 'every rotated buffer across 8 frames matches full redraw byte-for-byte')

    target.target.pixels.deinit()
    ref_target.target.pixels.deinit()
}

// ---------------------------------------------------------------------------
// 4. Multi-line text under a small change: lines outside the damage are skipped
// ---------------------------------------------------------------------------

type paragraph_app_t:core.app_t = struct {
    int step
}

pub fn paragraph_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // The marker leaves the paragraph at step 1: the lines it covered show again and are drawn,
    // the others are not reached by the damage.
    var x = 60.0 as f32
    var y = 64.0 as f32
    if (self.step % 2) == 1 {
        x = 260.0 as f32
        y = 200.0 as f32
    }
    ui.overlay(core.place_at(x, y)).style(core.style_row().p(2.0 as f32).bg(r.color_hex(0x2563eb))).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('m').text_color(r.color_hex(0xffffff)).show()
    })
    ui.column().w_fill().h_fill().p(16.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('The quick brown fox jumps over the lazy dog, and then it runs back across the field to jump over the dog once more, many times over, until the evening comes and every line of this paragraph is drawn.').wrap(true).width(core.sizing_fixed(220.0 as f32)).show()
    })
}

fn test_partial_paragraph_parity() {
    var app = paragraph_app_t{step: 0}
    var target = core.offscreen_new(300.0 as f32, 240.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 300.0 as f32, 240.0 as f32, theme)
    runner.start()
    target.frame(&runner, 0.0)
    check(runner.last_build_ok, 'paragraph initial frame builds')
    app.step = 1
    target.frame(&runner, 0.016)
    check(target.target.last_partial, 'marker leaving a paragraph redraws partially')
    var inc = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.032)
    check(buffers_equal(inc.pixels, target.target.pixels), 'paragraph lines outside the damage skipped: partial redraw matches full redraw')
    inc.pixels.deinit()
    target.target.pixels.deinit()
}

fn main() {
    test_partial_paragraph_parity()
    test_fixed_overlay_over_scrolled_area()
    test_transparent_surface_incremental_parity()
    test_rotating_triple_buffer_parity()
    println(passed, 'passed,', failed, 'failed')
}
