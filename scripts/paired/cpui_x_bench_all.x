import cpui.bench as bench

fn main() {
    var i = 0
    var n = bench.bench_scene_count()
    for i < n {
        var name = bench.bench_scene_name(i)
        var budget = bench.bench_scene_budget(i)
        var m = bench.bench_runner_measure_scene(i)
        println('SCENE|', i, '|', name, '|', m.result.measured, '|', m.result.p50_ms, '|', m.result.p95_ms, '|', budget, '|', m.full_frames, '|', m.partial_frames, '|', m.skipped_frames, '|', m.font_path)
        i += 1
    }
}
