import cpui.bench as bench

// Profiling driver: runs only `subpixel list frame 6K` (scene 11) long enough
// for `sample` to attribute time to functions.
fn main() {
    var m = bench.bench_runner_measure_scene_with(11, 20, 1500)
    println('scene11', m.result.measured, m.result.p50_ms, m.result.p95_ms)
}
