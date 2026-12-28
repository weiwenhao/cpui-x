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
    check(bench.bench_timer_smoke_ok(), 'high-resolution clock smoke')
    var a = bench.bench_clock_now_ns()
    var b = a
    var guard = 0
    for guard < 200000 && b == a {
        b = bench.bench_clock_now_ns()
        guard += 1
    }
    check(a != 0 as u64 && b >= a && b > a, 'clock advances between two reads')
    check(bench.bench_elapsed_ms(0 as u64, 1000000 as u64) == 1.0, 'elapsed ns to ms')
    check(bench.bench_elapsed_ms(100 as u64, 100 as u64) == 0.0, 'elapsed equal is zero')
    check(bench.bench_elapsed_ms(200 as u64, 100 as u64) == 0.0, 'elapsed backwards clamps zero')

    // Wired scenes have no blocker; every remaining scene returns explicit unmeasured.
    check(bench.bench_runner_scene_blocker(0) == '' && bench.bench_runner_scene_blocker(1) == '' && bench.bench_runner_scene_blocker(2) == '' && bench.bench_runner_scene_blocker(3) == '', 'Hello scenes 0..3 have no blocker')
    check(bench.bench_runner_scene_blocker(5) == '' && bench.bench_runner_scene_blocker(9) == '' && bench.bench_runner_scene_blocker(10) == '' && bench.bench_runner_scene_blocker(11) == '', 'List scenes have no blocker')
    check(bench.bench_runner_scene_blocker(4) == '' && bench.bench_runner_scene_blocker(7) == '' && bench.bench_runner_scene_blocker(12) == '' && bench.bench_runner_scene_blocker(13) == '', 'Arabic/select/cards scenes have no blocker')
    check(bench.bench_runner_scene_blocker(6) == '', 'tree scroll scene 6 wired')
    var i = 0
    var blockers_ok = true
    for i < bench.bench_scene_count() {
        if supported_scene(i) {
            if bench.bench_runner_scene_blocker(i).len() != 0 {
                blockers_ok = false
            }
        } else {
            if bench.bench_runner_scene_blocker(i).len() == 0 {
                blockers_ok = false
            }
            var blocked = bench.bench_runner_measure_scene_with(i, 0, 1)
            if blocked.result.measured || blocked.total_frames != 0 || blocked.timed_frames != 0 {
                blockers_ok = false
            }
        }
        i += 1
    }
    check(blockers_ok, 'unsupported scenes return explicit unmeasured blockers')
    check(bench.bench_runner_scene_blocker(99).len() > 0, 'unknown scene has blocker')

    // Tiny real Hello measurement (1 warmup + 3 timed frames, 800x600 at 2x).
    var m = bench.bench_runner_measure_hello(1, 3)
    check(m.timer_ok, 'hello runner timer available')
    check(m.total_frames == 4 && m.timed_frames == 3, 'hello runner runs requested warmup+timed frames')
    check(m.ui_calls >= 4 && m.width == 1600 && m.height == 1200, 'hello runner built Ui at 2x offscreen size')
    check(m.drew_pixels, 'hello runner painted non-background software pixels')
    check(m.font_path.len() > 0, 'hello runner recorded its primary UI font')
    check(m.result.measured && m.result.reason.len() == 0, 'hello measurement marked measured only after real loop')
    check(m.result.p50_ms >= 0.0 && m.result.p95_ms >= m.result.p50_ms && m.result.p95_ms > 0.0, 'hello timing samples are real positive ms and statistics ordered')
    check(m.failure.len() == 0, 'successful hello measurement has no failure reason')

    var bad = bench.bench_runner_measure_hello(-1, 3)
    check(!bad.result.measured && bad.result.reason.len() > 0 && bad.timer_ok == false, 'invalid warmup is explicitly unmeasured')
    var zero = bench.bench_runner_measure_hello(1, 0)
    check(!zero.result.measured && zero.total_frames == 0, 'zero timed frames is explicitly unmeasured')

    // Hello hover scene really drives pointer hover over the buttons.
    var hover = bench.bench_runner_measure_scene_with(1, 1, 3)
    check(hover.result.measured && hover.total_frames == 4 && hover.timed_frames == 3, 'hover scene measured on real loop')
    check(hover.saw_hover && hover.drew_pixels && hover.width == 1600 && hover.height == 1200, 'hover scene reached real hot state and painted')

    // Hello typing scene drives press/release and text input into ui.text_input.
    var typing = bench.bench_runner_measure_scene_with(2, 3, 5)
    check(typing.result.measured && typing.total_frames == 8 && typing.timed_frames == 5, 'typing scene measured on real loop')
    check(typing.input_len > 0, 'typing scene inserted text into the real input widget')

    // Hello full redraw scene invalidates the renderer before every frame.
    var full = bench.bench_runner_measure_scene_with(3, 1, 2)
    check(full.result.measured && full.total_frames == 3 && full.timed_frames == 2 && full.drew_pixels, 'full frame scene measured with invalidate')

    // List scene 5: 100,000-row ui.list plus real ui_core wheel scroll.
    var list = bench.bench_runner_measure_scene_with(5, 1, 3)
    check(list.result.measured && list.total_frames == 4 && list.timed_frames == 3, 'list scroll scene measured on real loop')
    check(list.width == 1600 && list.height == 1200 && list.ui_calls >= 4 && list.drew_pixels, 'list built real Ui and software pixels at 2x')
    check(list.scroll_offset > 0.0 as f32 && list.end_row > list.first_row, 'ui_core wheel scroll advanced real List offset/window')

    // Notes scene 8: ui.textarea with 10,000 lines and real typing.
    var notes = bench.bench_runner_measure_scene_with(8, 3, 5)
    check(notes.result.measured && notes.total_frames == 8 && notes.timed_frames == 5, 'notes textarea scene measured on real loop')
    check(notes.input_len > 0 && notes.drew_pixels && notes.width == 1600 && notes.height == 1200, 'notes typed into 10,000-line real text area and painted')
    check(notes.end_row > notes.first_row && notes.scroll_offset >= 0.0 as f32, 'notes virtual visible lines metadata')

    // Arabic scene 4 through FontSystem/text_system_draw.
    var arabic = bench.bench_runner_measure_scene_with(4, 0, 1)
    check(arabic.result.measured && arabic.total_frames == 1 && arabic.timed_frames == 1, 'Arabic full frame measured through FontSystem')
    check(arabic.drew_pixels && arabic.width == 1600 && arabic.height == 1200 && arabic.result.p95_ms > 0.0, 'Arabic painted real pixels')

    // Choices scene 7: click opens 1000-option Ui::select, pointer then moves.
    var sel = bench.bench_runner_measure_scene_with(7, 2, 4)
    check(sel.result.measured && sel.total_frames == 6 && sel.timed_frames == 4, 'select scene measured on real loop')
    check(sel.popup_open && sel.selected_index == 0 && sel.drew_pixels && sel.width == 1600 && sel.height == 1200, 'select opened 1000 options by pointer click')

    // Cards scene 12: 200 cards with shadows, real wheel scroll.
    var cards = bench.bench_runner_measure_scene_with(12, 2, 4)
    check(cards.result.measured && cards.total_frames == 6 && cards.timed_frames == 4, 'cards 800 scene measured on real loop')
    check(cards.scroll_offset > 0.0 as f32 && cards.drew_pixels && cards.ui_calls >= 6, 'cards 800 wheel scrolled and painted')

    // Tree scene 6: a tree of 10,100 items in a scroll area with real wheel scroll.
    var tree = bench.bench_runner_measure_scene_with(6, 2, 4)
    check(tree.result.measured && tree.total_frames == 6 && tree.timed_frames == 4, 'tree scroll 10k measured on real loop')
    check(tree.width == 1600 && tree.height == 1200 && tree.drew_pixels && tree.ui_calls >= 6, 'tree built real Ui and software pixels')
    check(tree.scroll_offset > 0.0 as f32 && tree.end_row > tree.first_row && tree.end_row - tree.first_row < 100, 'tree culled real visible row window after wheel scroll')

    println('bench_runner tests:', g_pass, 'passed,', g_fail, 'failed')
}
