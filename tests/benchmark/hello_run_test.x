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

fn supported_scene(int scene):bool {
    return scene >= 0 && scene <= 13
}

fn main() {
    var results = vec<bench.bench_result_t>.alloc(&ac.heap, bench.bench_result_unmeasured(''), 0)
    var measured_count = 0
    var i = 0
    for i < bench.bench_scene_count() {
        var m = bench.bench_runner_measure_scene(i)
        results.push(m.result)
        if supported_scene(i) {
            if m.result.measured {
                measured_count += 1
                println('scene', i, 'p50_ms=', m.result.p50_ms, 'p95_ms=', m.result.p95_ms, 'budget_ms=', bench.bench_scene_budget(i), 'total=', m.total_frames, 'timed=', m.timed_frames, 'scroll=', m.scroll_offset, 'rows=', m.first_row, '..', m.end_row, 'input_len=', m.input_len)
            }
            check(m.result.measured && m.result.reason.len() == 0, 'supported scene measured with real loop')
            check(m.total_frames == bench.BENCH_WARMUP + bench.BENCH_FRAMES && m.timed_frames == bench.BENCH_FRAMES, 'supported scene used same warmup/timed counts')
            check(m.drew_pixels && m.ui_calls >= m.total_frames, 'supported scene built Ui and painted pixels')
            check(m.result.p95_ms >= m.result.p50_ms && m.result.p95_ms > 0.0, 'supported scene p50/p95 real and ordered')
            if i == 5 {
                check(m.width == 1600 && m.height == 1200 && m.scroll_offset > 0.0 as f32 && m.end_row > m.first_row, 'list 800 scroll metadata')
            }
            if i == 9 || i == 10 || i == 11 {
                check(m.width == 5528 && m.height == 3320 && m.scroll_offset > 0.0 as f32 && m.end_row > m.first_row, 'list 6K scene metadata')
            }
            if i == 2 {
                check(m.input_len > 0, 'typing scene edited real input')
            }
            if i == 8 {
                check(m.input_len > 0 && m.end_row > m.first_row && m.width == 1600 && m.height == 1200, 'Notes textarea scene metadata')
            }
            if i == 7 {
                check(m.popup_open && m.selected_index == 0, 'select scene opened 1000 options')
            }
            if i == 12 {
                check(m.scroll_offset > 0.0 as f32 && m.width == 1600 && m.height == 1200, 'cards 800 scroll metadata')
            }
            if i == 13 {
                check(m.scroll_offset > 0.0 as f32 && m.width == 5528 && m.height == 3320, 'cards 6K scroll metadata')
            }
            if i == 6 {
                check(m.scroll_offset > 0.0 as f32 && m.end_row > m.first_row && m.end_row - m.first_row < 100, 'tree 10k culled scroll metadata')
            }
            if i == 1 {
                check(m.saw_hover, 'hover scene reached hot state')
            }
        } else {
            check(!m.result.measured && m.total_frames == 0 && m.result.reason.len() > 0, 'unsupported scene stays explicit unmeasured')
        }
        i += 1
    }
    println(bench.bench_format_frame_table(results))
    println()
    println('hello runner: measured_scenes=', measured_count, 'supported=', 14)
    check(measured_count == 14, 'exactly fourteen wired scenes measured')
    println('bench_hello_run tests:', g_pass, 'passed,', g_fail, 'failed')
}
