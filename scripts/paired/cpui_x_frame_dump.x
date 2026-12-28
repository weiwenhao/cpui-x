import cpui.bench as bench

// Pixel check against Rust, nax side: runs every bench scene through the bench runner, exactly as
// the bench does (same size, scale, theme, frame times and input steps), and writes the frames in
// DUMP_FRAMES (default "0,40") to DUMP_DIR as n_<scene>_<frame>_<w>x<h>.raw. The patched Rust
// bench writes the same frames as r_<...>.raw; scripts/paired/pixels/compare.py compares them.
// DUMP_ONLY=<scene> runs one scene.
fn main() {
    if !bench.bench_frame_dump_init() {
        println('set DUMP_DIR')
        return
    }
    var only = bench.bench_frame_dump_only()
    var i = 0
    var n = bench.bench_scene_count()
    for i < n {
        if only < 0 || only == i {
            var m = bench.bench_runner_measure_scene(i)
            println('SCENE|', i, '|', bench.bench_scene_name(i), '|', m.result.measured, '|', m.full_frames, '|', m.partial_frames, '|', m.skipped_frames, '|', m.scroll_offset, '|', m.failure)
        }
        i += 1
    }
}
