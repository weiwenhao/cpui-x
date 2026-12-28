import cpui.bench as bench

// Profiling driver: runs only scene 1 long enough for `sample` to attribute
// time to functions.
fn main() {
    var m = bench.bench_runner_measure_scene_with(1, 20, 800000)
    println('scene1', m.result.measured, m.result.p50_ms, m.result.p95_ms, m.full_frames, m.partial_frames, m.skipped_frames)
}
