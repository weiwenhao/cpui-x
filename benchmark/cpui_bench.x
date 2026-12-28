import libc
import cpui.benchmark.bench

// Runs only scene ONLY (an index), as the Rust bench's ONLY does, so each scene is timed in its own process. FRAMES
// times that many frames instead of the scene's own number, for a profiler to look at.
fn env_int([u8; 7] name):int {
    var raw = libc.getenv(&name[0] as anyptr as libc.cstr)
    if raw as anyptr == (0 as anyptr) {
        return -1
    }
    var base = raw as anyptr as int
    var v = 0
    var i = 0
    for true {
        var c = *((base + i) as anyptr as ptr<u8>) as int
        if c < 48 || c > 57 {
            break
        }
        v = v * 10 + (c - 48)
        i += 1
    }
    if i == 0 {
        return -1
    }
    return v
}

fn main() {
    [u8; 7] only_name = [79, 78, 76, 89, 0, 0, 0]
    var only = env_int(only_name)
    [u8; 7] frames_name = [70, 82, 65, 77, 69, 83, 0]
    var frames = env_int(frames_name)
    var n = bench.bench_scene_count()
    var i = 0
    for i < n {
        if only < 0 || only == i {
            var name = bench.bench_scene_name(i)
            var budget = bench.bench_scene_budget(i)
            var m = bench.bench_hello_measurement_t{}
            if frames > 0 {
                m = bench.bench_runner_measure_scene_with(i, 20, frames)
            } else {
                m = bench.bench_runner_measure_scene(i)
            }
            println('SCENE|', i, '|', name, '|', m.result.measured, '|', m.result.p50_ms, '|', m.result.p95_ms, '|', budget, '|', m.full_frames, '|', m.partial_frames, '|', m.skipped_frames, '|', m.font_path)
        }
        i += 1
    }
}
