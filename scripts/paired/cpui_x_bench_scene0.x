import cpui.bench as bench

// Profiling driver: runs only scene 0 long enough for `sample` to attribute
// time to functions.
fn main() {
    var m = bench.bench_runner_measure_scene_with(0, 20, 2000000)
    println('scene0', m.result.measured, m.result.p50_ms, m.result.p95_ms, m.full_frames, m.partial_frames, m.skipped_frames)
}
