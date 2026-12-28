import cpui.bench as bench

// Profiling driver: runs only `open select 1,000 options` (scene 7) long enough
// for `sample` to attribute time to functions.
fn main() {
    var m = bench.bench_runner_measure_scene_with(7, 20, 200000)
    println('scene7', m.result.measured, m.result.p50_ms, m.result.p95_ms, m.full_frames, m.partial_frames, m.skipped_frames)
}
