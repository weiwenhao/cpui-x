import cpui.bench as bench

// Profiling driver: runs only `Arabic full frame 800×600` (scene 4) long enough
// for `sample` to attribute time to functions.
fn main() {
    var m = bench.bench_runner_measure_scene_with(4, 20, 20000)
    println('scene4', m.result.measured, m.result.p50_ms, m.result.p95_ms)
}
