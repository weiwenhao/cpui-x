import cpui.bench as bench
import cpui.core as core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var st = bench.bench_tree_state_new(600.0 as f32)
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_build(800.0 as f32, 600.0 as f32)
    st.ui(&ui)
    var shown = bench.bench_tree_report(&ui)
    println('tree declared/built/window:', shown.declared, shown.built, shown.first_row, shown.end_row)
    check(shown.declared == 10100, 'bench tree declares 10100 items')
    check(shown.first_row == 0 && shown.end_row > 10 && shown.built < 60, 'bench tree first frame builds the rows near view')
    check(ui.end_build(), 'bench tree build ends')
    ui.deinit()
    bench.bench_tree_state_deinit(&st)
    println('probe done')
    check(bench.bench_runner_scene_blocker(6) == '', 'shared bench tree scene has no blocker')
    check(bench.bench_backend_scene_supported(6), 'bench backend supports tree scene')
    var m = bench.bench_runner_measure_scene_with(6, 2, 8)
    println('bench tree measured:', m.result.measured, 'frames:', m.total_frames, 'ui:', m.ui_calls, 'scroll:', m.scroll_offset, 'p50:', m.result.p50_ms, 'p95:', m.result.p95_ms, 'fail:', m.failure)
    check(m.result.measured && m.total_frames == 10 && m.timed_frames == 8, 'bench tree scene measured')
    check(m.drew_pixels && m.scroll_offset > 0.0, 'bench tree scene painted and scrolled')
    println('ui_widget_data_real_tree_bench tests:', g_pass, 'passed,', g_fail, 'failed')
}
