import allocator as ac
import cpui.benchmark.bench

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', name)
    }
}

fn near(f64 a, f64 b):bool {
    var d = a - b
    if d < 0.0 {
        d = -d
    }
    return d < 0.0001
}

fn line_count(string s):int {
    var n = 1
    var i = 0
    for i < s.len() {
        if s[i] == 10 {
            n += 1
        }
        i += 1
    }
    return n
}

fn main() {
    check(bench.bench_format_frame_header() == 'frame time (2× scale)         p50 ms    p95 ms    budget  result', 'frame header exact')
    check(bench.bench_format_frame_row('idle frame 800×600', 0.002, 0.003, 0.01) == 'idle frame 800×600             0.002     0.003      0.01  pass', 'idle frame row exact')
    check(bench.bench_format_frame_row('open select 1,000 options', 0.1, 0.2, 0.12) == 'open select 1,000 options      0.100     0.200      0.12  over', 'over frame row exact')
    check(bench.bench_format_frame_row('cards scroll 800×600', 0.35, 0.37, 0.75) == 'cards scroll 800×600           0.350     0.370      0.75  pass', 'UTF-8 × name padding exact')
    check(bench.bench_frame_passes(0.12, 0.12) && !bench.bench_frame_passes(0.1201, 0.12), 'frame budget inclusive')
    check(bench.bench_frame_verdict(0.01, 0.01) == 'pass' && bench.bench_frame_verdict(0.011, 0.01) == 'over', 'frame verdict')

    check(bench.bench_format_window_header() == 'window (real window)        shown ms startup peak MB   idle MB  idle CPU ms idle frames  result', 'window header exact')
    var good = bench.bench_window_stats_t{has_shown: true, shown_ms: 52.0, startup_peak_mb: 28.3, startup_disturbed: false, idle_mb: 28.0, cpu_ms: 0.0, frames: 0, events: bench.bench_events_empty(), occluded: false}
    check(bench.bench_format_window_row('hello', good) == 'hello                             52            28.3      28.0            0           0  pass', 'window row exact')
    var no_show = bench.bench_window_stats_t{has_shown: false, shown_ms: 0.0, startup_peak_mb: 40.0, startup_disturbed: false, idle_mb: 40.0, cpu_ms: 40.0, frames: 1, events: bench.bench_events_empty(), occluded: false}
    check(bench.bench_format_window_row('hello', no_show) == 'hello                              —            40.0      40.0           40           1  over', 'window row em dash/over exact')
    check(bench.bench_format_window_unmeasurable('hello') == 'hello                      not measurable', 'window not measurable row')
    check(bench.bench_format_window_budgets() == 'budgets: shown ≤ 100 ms, startup peak ≤ 30 MB, idle memory ≤ 30 MB, CPU over 5 idle seconds ≤ 30 ms with no draws', 'window budgets line exact')
    check(bench.bench_format_window_note_startup_disturbed() == '  pointer or keyboard events arrived during startup; the startup peak is not judged', 'startup note')
    check(bench.bench_format_window_note_occluded() == '  the window was occluded, so memory is not that of a visible window; bring it to the front and rerun', 'occluded note')
    var dist = bench.bench_window_stats_t{has_shown: true, shown_ms: 52.0, startup_peak_mb: 28.3, startup_disturbed: false, idle_mb: 28.0, cpu_ms: 0.0, frames: 0, events: bench.bench_events_empty(), occluded: false}
    dist.events.push(bench.bench_event_count_t{name: 'Focused true', count: 2})
    dist.events.push(bench.bench_event_count_t{name: 'CursorMoved', count: 1})
    check(bench.bench_format_window_events_line(dist) == '  events while idle: Focused true×2, CursorMoved×1', 'events while idle line')

    check(bench.bench_format_binary_line(true, 2.97) == 'binary (hello example) 2.97 MB, budget 3.00 MB  pass', 'binary row pass')
    check(bench.bench_format_binary_line(true, 3.01) == 'binary (hello example) 3.01 MB, budget 3.00 MB  over', 'binary row over')
    check(bench.bench_format_binary_line(false, 0.0) == 'binary (hello example) not measured: run cargo build --release -p cpui --example hello first', 'binary not measured line')

    // ---- backend boundary must report "not measured", never numbers ----
    var status = bench.bench_backend_status()
    check(status.offscreen_ready && !status.window_ready && !status.binary_size_ready, 'backend offscreen scene 0 ready, window/binary not')
    check(bench.bench_backend_scene_supported(0) && bench.bench_backend_scene_supported(1) && bench.bench_backend_scene_supported(5) && bench.bench_backend_scene_supported(4) && bench.bench_backend_scene_supported(13) && bench.bench_backend_scene_supported(6) && !bench.bench_backend_scene_supported(99), 'backend scene support gate all 14')
    check(bench.bench_text_contains(bench.bench_backend_offscreen_blocker(), 'all 14 scenes') && bench.bench_text_contains(bench.bench_backend_offscreen_blocker(), 'bench_runner_scene_blocker'), 'offscreen blocker names unknown scenes')
    check(bench.bench_backend_window_blocker().len() > 0 && bench.bench_text_contains(bench.bench_backend_window_blocker(), 'platform window'), 'window blocker names missing layer')
    check(bench.bench_text_contains(bench.bench_backend_binary_blocker(), 'hello example'), 'binary blocker names hello example')
    var prereq = bench.bench_backend_prerequisites()
    check(bench.bench_text_contains(prereq, 'offscreen:') && bench.bench_text_contains(prereq, 'window:') && bench.bench_text_contains(prereq, 'binary:'), 'prerequisites lists all three hooks')
    var no_binary = bench.bench_backend_binary_size_mb()
    check(!no_binary.has_size && no_binary.size_mb == 0.0, 'binary size hook not measured')
    var one = bench.bench_backend_measure_offscreen(99)
    check(!one.measured && one.reason == bench.bench_runner_scene_blocker(99), 'blocked unknown scene returns its exact blocker')
    var unavailable = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured('tests unmeasured'), 14)
    check(unavailable.len() == 14, 'all 14 scenes represented in unmeasured table fixture')
    var all_unmeasured = true
    var any_fake = false
    var i = 0
    for i < unavailable.len() {
        if unavailable[i].measured || unavailable[i].p50_ms != 0.0 || unavailable[i].p95_ms != 0.0 {
            any_fake = true
        }
        if unavailable[i].reason != 'tests unmeasured' {
            all_unmeasured = false
        }
        i += 1
    }
    check(all_unmeasured && !any_fake, 'backend hook yields explicit unmeasured results only')
    var table = bench.bench_format_frame_table(unavailable)
    check(line_count(table) == 15, 'unavailable table has header + 14 rows')
    check(bench.bench_text_contains(table, 'frame time (2× scale)'), 'unavailable table header')
    check(bench.bench_text_contains(table, 'idle frame 800×600') && bench.bench_text_contains(table, 'cards scroll 6K'), 'unavailable table scene rows')
    check(bench.bench_text_contains(table, 'not measured: tests unmeasured'), 'unavailable table carries blocker')
    check(!bench.bench_text_contains(table, '0.000') && !bench.bench_text_contains(table, '  pass') && !bench.bench_text_contains(table, '  over'), 'unavailable table has no fake numbers/verdicts')
    var empty_results = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured(''), 0)
    var missing_table = bench.bench_format_frame_table(empty_results)
    check(line_count(missing_table) == 15 && bench.bench_text_contains(missing_table, 'missing result'), 'short result vector shows missing rows')
    check(bench.bench_format_frame_result(0, bench.bench_result_measured(0.002, 0.003)) == 'idle frame 800×600             0.002     0.003      0.01  pass', 'frame result formatting measured')
    check(bench.bench_text_contains(bench.bench_format_frame_result(0, bench.bench_result_unmeasured('renderer missing')), 'not measured: renderer missing'), 'frame result formatting unmeasured')

    // ---- same-scenario comparison harness ----
    var baseline = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured(''), 14)
    var candidate = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured(''), 14)
    baseline[0] = bench.bench_result_measured(0.001, 0.002)
    candidate[0] = bench.bench_result_measured(0.001, 0.003)
    baseline[1] = bench.bench_result_measured(0.010, 0.020)
    candidate[1] = bench.bench_result_measured(0.020, 0.060)
    baseline[2] = bench.bench_result_measured(0.100, 0.150)
    candidate[2] = bench.bench_result_unmeasured('renderer missing')
    candidate[3] = bench.bench_result_measured(0.300, 0.400)
    var rows = bench.bench_compare_build(baseline, candidate)
    check(rows.len() == 14, 'compare builds one row per scene')
    var ids_ok = true
    i = 0
    for i < 14 {
        if rows[i].scene != i {
            ids_ok = false
        }
        i += 1
    }
    check(ids_ok, 'comparison joins by scene id in table order')
    check(rows[0].comparable && rows[0].baseline_measured && rows[0].candidate_measured, 'row 0 comparable')
    check(near(rows[0].base_p50_ms, 0.001) && near(rows[0].base_p95_ms, 0.002), 'row 0 baseline values')
    check(near(rows[0].x_p50_ms, 0.001) && near(rows[0].x_p95_ms, 0.003), 'row 0 candidate values')
    check(near(rows[0].delta_p95_ms, 0.001) && rows[0].ratio_valid && near(rows[0].ratio, 1.5), 'row 0 delta/ratio')
    check(rows[0].budget_pass && rows[0].status == 'pass', 'row 0 pass verdict')
    check(rows[1].comparable && !rows[1].budget_pass && rows[1].status == 'over' && near(rows[1].delta_p95_ms, 0.04) && near(rows[1].ratio, 3.0), 'row 1 over budget')
    check(!rows[2].comparable && rows[2].baseline_measured && !rows[2].candidate_measured && rows[2].status == 'not measured', 'missing candidate is not comparable')
    check(!rows[3].comparable && !rows[3].baseline_measured && rows[3].candidate_measured && rows[3].status == 'no baseline', 'missing baseline is marked')
    check(!rows[4].comparable && rows[4].status == 'not measured', 'both unmeasured is not comparable')
    var unknown = bench.bench_compare_row(99, bench.bench_result_measured(0.1, 0.2), bench.bench_result_measured(0.1, 0.2))
    check(!unknown.comparable && unknown.status == 'unknown scene', 'unknown scene rejected')
    var summary = bench.bench_compare_summary(rows)
    check(summary.total == 14 && summary.measured == 2 && summary.passed == 1 && summary.over == 1 && summary.not_measured == 11 && summary.no_baseline == 1 && summary.unknown_scene == 0, 'comparison summary counts')
    check(bench.bench_format_compare_summary(rows) == 'comparison: 14 scenes, 2 measured, 1 pass, 1 over, 11 not measured, 1 no baseline', 'comparison summary line')
    check(!bench.bench_compare_all_measured(rows) && !bench.bench_compare_all_pass(rows), 'incomplete comparison is not all measured/pass')
    check(bench.bench_format_compare_header() == 'scene                        base p50   base p95      x p50      x p95  delta p95   x/base    budget  result', 'compare header exact')
    var crow0 = bench.bench_format_compare_row(rows[0])
    check(crow0 == 'idle frame 800×600              0.001      0.002      0.001      0.003      0.001     1.50      0.01  pass', 'compare row pass exact')
    var crow2 = bench.bench_format_compare_row(rows[2])
    check(crow2 == 'typing 800×600                  0.100      0.150          —          —          —        —      0.20  not measured', 'compare row unmeasured exact')
    var ctable = bench.bench_format_compare_table(rows)
    check(line_count(ctable) == 15, 'compare table header + 14 rows')
    check(bench.bench_text_contains(ctable, 'cards scroll 6K') && bench.bench_text_contains(ctable, 'no baseline'), 'compare table includes all scenes/statuses')

    var baseline_ok = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_measured(0.001, 0.002), 14)
    var candidate_ok = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_measured(0.001, 0.002), 14)
    var rows_ok = bench.bench_compare_build(baseline_ok, candidate_ok)
    check(bench.bench_compare_all_measured(rows_ok) && bench.bench_compare_all_pass(rows_ok), 'complete under-budget comparison passes')
    var baseline_none = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured('no baseline'), 14)
    var candidate_none = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured('no result'), 14)
    var unavailable_cmp = bench.bench_compare_build(baseline_none, candidate_none)
    check(bench.bench_format_compare_summary(unavailable_cmp) == 'comparison: 14 scenes, 0 measured, 0 pass, 0 over, 14 not measured, 0 no baseline', 'comparison all unmeasured summary')

    println('bench_report tests:', g_pass, 'passed,', g_fail, 'failed')
}
