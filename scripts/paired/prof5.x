import cpui.bench as bench

// Profiling driver: repeats `list scroll 800×600` (scene 5) so that `sample` can attribute time.
fn main() {
    var k = 0
    var last = 0.0
    for k < 150 {
        var m = bench.bench_runner_measure_scene_with(5, 20, 240)
        last = m.result.p50_ms
        k += 1
    }
    println('scene5 p50', last)
}
