mod bench

import allocator as ac

// Backend-dependent hooks. Everything needed to launch and time a real run
// sits behind this boundary; the pure modules above never fabricate timings.
//
// bench/runner.x runs all 14 benchmark scenes offscreen: Hello 0..3, Arabic 4, List 5/9/10/11, tree 6, Choices
// select 7, Notes textarea 8, Cards 12/13.
//
// Window hook contract: spawn the bench binary as `--window <hello|list>` with
// CPUI_TRACE=1 capturing stderr; parse trace with trace.x
// (bench_disturbed_at_startup, bench_trace_shown_ms, bench_trace_line_count,
// bench_trace_idle, bench_trace_occluded), sample macOS `footprint -p PID -f
// bytes` five times at 1 s and `ps -o time= -p PID` before/after 5 s, then fill
// bench_window_stats_t and call bench_window_passes/verdict.
//
// Binary-size hook: read the `hello` example executable beside the benchmark
// binary (`examples/hello`), divide bytes by 1_048_576, and use
// bench_format_binary_line(true, mb). If it is not built, report not measured.

pub type bench_backend_status_t = struct {
    bool offscreen_ready
    bool window_ready
    bool binary_size_ready
}

pub type bench_size_t = struct {
    bool has_size
    f64 size_mb
}

pub fn bench_backend_status():bench_backend_status_t {
    return bench_backend_status_t{offscreen_ready: true, window_ready: false, binary_size_ready: false}
}

pub fn bench_backend_scene_supported(int scene):bool {
    return scene >= 0 && scene <= 13
}

pub fn bench_backend_offscreen_blocker():string {
    return 'offscreen runner supports all 14 scenes (0..13); unknown scenes return bench_runner_scene_blocker(scene)'
}

pub fn bench_backend_window_blocker():string {
    return 'needs cpui-x platform window/event/present layer (App::run, CPUI_TRACE emission) and child-process sampling'
}

pub fn bench_backend_binary_blocker():string {
    return 'needs hello example executable in examples/ next to the bench binary (run: cargo build --release -p cpui --example hello)'
}

pub fn bench_backend_prerequisites():string {
    var b = bench_buf_new()
    b.push_str('offscreen: ')
    b.push_str(bench_backend_offscreen_blocker())
    b.push_byte(10 as u8)
    b.push_str('window: ')
    b.push_str(bench_backend_window_blocker())
    b.push_byte(10 as u8)
    b.push_str('binary: ')
    b.push_str(bench_backend_binary_blocker())
    return b.finish()
}

// Offscreen measurement hook: scene 0 runs the real Hello loop in bench/runner.x;
// other scenes return their explicit blocker (never invented numbers).
pub fn bench_backend_measure_offscreen(int scene):bench_result_t {
    if bench_backend_scene_supported(scene) {
        return bench_runner_measure_scene(scene).result
    }
    return bench_result_unmeasured(bench_runner_scene_blocker(scene))
}

pub fn bench_backend_binary_size_mb():bench_size_t {
    return bench_size_t{has_size: false, size_mb: 0.0}
}

pub fn bench_run_offscreen_all():vec<bench_result_t> {
    return bench_runner_run_all()
}

pub fn bench_results_deinit(vec<bench_result_t> results):void {
    results.deinit()
}
