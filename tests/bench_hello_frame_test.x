import cpui.bench as bench
import cpui.core as core

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn main() {
    var before = bench.bench_clock_now_ns()
    var scene = 0
    for scene < 4 {
        var path = ''
        if core.platform_native_backend_name() == 'appkit-dynamic' {
            if scene == 0 { path = 'build/hello-idle.png' }
            if scene == 2 { path = 'build/hello-typing.png' }
        }
        var result = bench.bench_runner_hello_frames(scene, 3, 5, path)
        if path.len() > 0 { check(result.snapshot_written, 'saved final Hello frame') }
        if scene == 0 {
            println('button 0', result.first_button.x, result.first_button.y, result.first_button.w, result.first_button.h)
            println('button 1', result.second_button.x, result.second_button.y, result.second_button.w, result.second_button.h)
            println('input', result.input_rect.x, result.input_rect.y, result.input_rect.w, result.input_rect.h)
        }
        println('Hello', scene, 'full', result.full_frames, 'partial', result.partial_frames, 'skip', result.skipped_frames, 'heading', result.heading_pixels, result.failure)
        check(result.result.measured && result.timed_frames == 5 && result.total_frames == 8, 'short Hello frame sequence completed')
        check(result.layout_scale == 2.0 && result.width == 1600 && result.height == 1200, 'Hello uses the same scale for layout and painting')
        check(result.chinese_pixels > 0 && result.heading_pixels > result.chinese_pixels && result.font_path.len() > 0, 'Hello renders Chinese and Latin heading glyphs')
        check(result.full_frames + result.partial_frames + result.skipped_frames == 8, 'each frame has one rendering decision')
        if scene == 0 {
            check(result.full_frames == 1 && result.skipped_frames == 7, 'idle skips every frame after the first')
            // The first frame lays out twice: the window size differs from the (absent) last pass's.
            check(result.ui_calls == result.total_frames + 1, 'idle rebuilds the application UI on every frame')
        }
        if scene == 1 { check(result.saw_hover && result.partial_frames > 0, 'hover changes button pixels through partial redraw') }
        if scene == 2 { check(result.input_len == 9 && result.partial_frames > 0, 'typing inserts three UTF-8 characters and repaints') }
        if scene == 3 { check(result.full_frames == 8, 'invalidated frames always repaint in full') }
        scene += 1
    }
    check(before > 0 && bench.bench_clock_now_ns() > before, 'monotonic clock advances')
    println('bench_hello_frame tests:', g_pass, 'passed,', g_fail, 'failed')
}
