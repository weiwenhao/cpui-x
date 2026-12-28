import cpui.benchmark.bench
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

fn count_color_pixels(ptr<r.renderer_software_t> rr, u32 argb):int {
    var count = 0
    var i = 0
    for i < rr.pixels.len() {
        if rr.pixels[i] == argb { count += 1 }
        i += 1
    }
    return count
}

fn test_list_virtualization_and_custom_bars() {
    var state = bench.bench_list_state_new(550.0 as f32)
    var target = core.offscreen_new(800.0 as f32, 600.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_with_paint(&state), 800.0 as f32, 600.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    check(runner.last_build_ok && runner.ui.layout_scale == 2.0, 'list builds at synced 2x scale')
    check(state.first_row == 0 && state.end_row > 10 && state.end_row < 40, '100k list virtualizes visible window only')
    check(state.paint_calls >= 10, 'list custom_area bars invoke App::paint per visible row')
    var blue_bars = count_color_pixels(&target.target, 0xff3574f0)
    var alt_rows = count_color_pixels(&target.target, 0xfff6f8fa)
    check(blue_bars > 1000, 'list paints blue 0x3574f0 rounded bars via custom_area')
    check(alt_rows > 10000, 'list paints alternating 0xf6f8fa row backgrounds')

    // Frame 1 settles list viewport height (window minus header); frame 2 is steady-state idle and skips.
    target.frame(&runner, 0.016)
    target.frame(&runner, 0.032)
    check(target.target.last_skipped, 'list idle frame skips cleanly')

    // The pointer comes over the list: its scrollbar fades in (Scrollbar::Hover), and the frames
    // settle once it shows.
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = 400.0 as f32
    runner.ui.ctx.input.pointer_y = 300.0 as f32
    var now = 0.048
    var k = 0
    for k < 12 {
        target.frame(&runner, now)
        now += 0.016
        k += 1
    }
    target.frame(&runner, now)
    now += 0.016
    check(target.target.last_skipped, 'list frames settle once the hovered scrollbar shows')

    // Positive wheel scroll advances offset and visible window, and matches forced full redraw.
    runner.ui.ctx.input.scroll = 140.0 as f32
    target.frame(&runner, now)
    now += 0.016
    check(!target.target.last_skipped && state.last_offset > 0.0 as f32, 'list wheel scroll advances offset')
    check(state.first_row > 0 && state.end_row > state.first_row, 'list visible window shifts on scroll')

    var inc_copy = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, now)
    var exact = true
    var pi = 0
    for pi < inc_copy.pixels.len() {
        if inc_copy.pixels[pi] != target.target.pixels[pi] {
            exact = false
            break
        }
        pi += 1
    }
    check(exact, 'list scrolled incremental pixels match forced full redraw byte-for-byte')
    inc_copy.pixels.deinit()
    target.target.pixels.deinit()
}

fn test_list_cards_arabic_shared_runner() {
    var list_scroll = bench.bench_runner_measure_scene_with(5, 1, 3)
    check(list_scroll.result.measured && list_scroll.layout_scale == 2.0 && list_scroll.drew_pixels, 'List scene 5 runs on shared offscreen path at 2x')
    check(list_scroll.scroll_offset > 0.0 as f32 && list_scroll.end_row > list_scroll.first_row, 'List scene 5 scrolls visible window')

    var list_subpixel = bench.bench_runner_measure_scene_with(11, 1, 2)
    check(bench.bench_scene(11).subpixel && list_subpixel.result.measured && list_subpixel.layout_scale == 2.0 && list_subpixel.drew_pixels && list_subpixel.full_frames == 3, 'List subpixel scene 11 runs on shared offscreen path')

    var cards = bench.bench_runner_measure_scene_with(12, 2, 3)
    check(cards.result.measured && cards.layout_scale == 2.0 && cards.drew_pixels && cards.scroll_offset > 0.0 as f32, 'Cards scene 12 runs on shared offscreen path at 2x')

    var arabic = bench.bench_runner_measure_scene_with(4, 0, 1)
    check(arabic.result.measured && arabic.layout_scale == 2.0 && arabic.drew_pixels, 'Arabic scene 4 runs on shared offscreen path at 2x')
}

fn main() {
    test_list_virtualization_and_custom_bars()
    test_list_cards_arabic_shared_runner()
    println(passed, 'passed,', failed, 'failed')
}
