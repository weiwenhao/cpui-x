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

fn window_stats(bool has_shown, f64 shown_ms, f64 peak, bool startup_disturbed, f64 idle, f64 cpu, int frames, bool occluded):bench.bench_window_stats_t {
    return bench.bench_window_stats_t{has_shown: has_shown, shown_ms: shown_ms, startup_peak_mb: peak, startup_disturbed: startup_disturbed, idle_mb: idle, cpu_ms: cpu, frames: frames, events: bench.bench_events_empty(), occluded: occluded}
}

fn concat(string a, string b):string {
    var buf = bench.bench_buf_new()
    buf.push_str(a)
    buf.push_str(b)
    return buf.finish()
}

fn main() {
    // The reference tests.rs QUIET trace verbatim.
    var quiet = 'cpui: event loop running at 30.4 ms\ncpui: window created at 53.8 ms\ncpui: frame drawn=true damaged=480000 repaint=false\ncpui: window shown at 71.2 ms\ncpui: event Resized\ncpui: event ScaleFactorChanged\ncpui: event Focused true\ncpui: event Occluded false\ncpui: frame drawn=true damaged=0 repaint=false\n'
    check(!bench.bench_disturbed_at_startup(quiet), 'window-system startup events are quiet')
    check(bench.bench_disturbed_at_startup('cpui: event CursorMoved\n'), 'CursorMoved disturbs startup')
    check(bench.bench_disturbed_at_startup('cpui: event KeyboardInput\n'), 'KeyboardInput disturbs startup')
    check(bench.bench_disturbed_at_startup('cpui: event MouseWheel\n'), 'MouseWheel disturbs startup')
    check(bench.bench_disturbed_at_startup(concat(quiet, 'cpui: event CursorMoved\n')), 'appended pointer event disturbs')
    check(!bench.bench_disturbed_at_startup(concat(quiet, 'cpui: event Moved\ncpui: event Resized\ncpui: event Focused false\n')), 'known startup events remain quiet')
    check(!bench.bench_disturbed_at_startup('cpui: event loop running at 0.1 ms\n'), 'loop timing line ignored')
    check(!bench.bench_disturbed_at_startup('not an event\ncpui: window created at 1 ms\n'), 'non-event lines ignored')

    check(bench.bench_trace_line_count('') == 0, 'line count empty')
    check(bench.bench_trace_line_count('a') == 1, 'line count one without newline')
    check(bench.bench_trace_line_count('a\n') == 1, 'line count trailing newline not extra')
    check(bench.bench_trace_line_count('a\nb') == 2, 'line count two')
    check(bench.bench_trace_line_count('a\n\nb\n') == 3, 'line count blank line')
    check(bench.bench_trace_line_count(quiet) == 9, 'quiet trace line count')

    var shown = bench.bench_trace_shown_ms(quiet)
    check(shown.ok && near(shown.value, 71.2), 'shown ms 71.2')
    check(!bench.bench_trace_shown_ms('').ok, 'no shown line')
    var later = bench.bench_trace_shown_ms('cpui: window shown at nope ms\ncpui: window shown at 12.5 ms\n')
    check(later.ok && near(later.value, 12.5), 'skips unparsable shown line')
    check(!bench.bench_trace_shown_ms('cpui: window shown at 12.5\n').ok, 'shown line needs ms suffix')

    check(bench.bench_trace_frames(quiet) == 2, 'two frame lines')
    check(bench.bench_trace_frames('cpui: frame drawn=true\n') == 1 && bench.bench_trace_frames('  cpui: frame\n') == 0, 'frame line must start at column 0')

    var events = bench.bench_trace_events(quiet)
    check(events.len() == 5, 'quiet event kinds')
    check(events[0].name == 'loop running at 30.4 ms' && events[0].count == 1, 'loop event preserved by raw event scan')
    check(events[1].name == 'Resized' && events[2].name == 'ScaleFactorChanged', 'first-seen event order')
    check(events[3].name == 'Focused true' && events[4].name == 'Occluded false', 'event payload kept')
    bench.bench_events_deinit(events)

    var counted = bench.bench_trace_events('cpui: event Resized\ncpui: event Resized\ncpui: event Moved\n')
    check(counted.len() == 2 && counted[0].name == 'Resized' && counted[0].count == 2 && counted[1].name == 'Moved' && counted[1].count == 1, 'duplicate event counts')
    bench.bench_events_deinit(counted)

    check(!bench.bench_trace_occluded(quiet), 'quiet trace ends Occluded false')
    check(bench.bench_trace_occluded(concat(quiet, 'cpui: event Occluded true\n')), 'last Occluded true')
    check(!bench.bench_trace_occluded(concat(concat(quiet, 'cpui: event Occluded true\n'), 'cpui: event Occluded false\n')), 'last Occluded false wins')
    check(!bench.bench_trace_occluded(''), 'no Occluded is false')

    var tail = 'cpui: frame drawn=true damaged=0 repaint=false\ncpui: event Resized\ncpui: frame drawn=true damaged=0 repaint=false\n'
    var full_trace = concat(quiet, tail)
    var idle = bench.bench_trace_idle(full_trace, 9)
    check(idle.frames == 2, 'idle tail frame count')
    check(idle.events.len() == 1 && idle.events[0].name == 'Resized' && idle.events[0].count == 1, 'idle tail event counts')
    bench.bench_events_deinit(idle.events)
    var skipped = bench.bench_trace_idle(full_trace, 100)
    check(skipped.frames == 0 && skipped.events.len() == 0, 'skip beyond trace yields no idle lines')
    bench.bench_events_deinit(skipped.events)
    var all = bench.bench_trace_idle(full_trace, 0)
    check(all.frames == 4 && all.events.len() == 5, 'all lines include startup events')
    var resized_count = 0
    var ri = 0
    for ri < all.events.len() {
        if all.events[ri].name == 'Resized' {
            resized_count = all.events[ri].count
        }
        ri += 1
    }
    check(resized_count == 2, 'Resized merges startup and idle lines')
    bench.bench_events_deinit(all.events)

    // ---- window budget decisions ----
    var pass = window_stats(true, 52.0, 28.3, false, 28.0, 10.0, 0, false)
    check(bench.bench_window_started(pass) && bench.bench_window_within_idle(pass) && bench.bench_window_passes(pass), 'normal window passes')
    check(bench.bench_window_verdict(pass) == 'pass' && !bench.bench_window_disturbed(pass), 'normal pass verdict')
    var boundary = window_stats(true, 100.0, 30.0, false, 30.0, 30.0, 0, false)
    check(bench.bench_window_passes(boundary) && bench.bench_window_verdict(boundary) == 'pass', 'window budget boundaries inclusive')
    var slow = window_stats(true, 100.1, 28.0, false, 28.0, 0.0, 0, false)
    check(!bench.bench_window_started(slow) && !bench.bench_window_passes(slow) && bench.bench_window_verdict(slow) == 'over', 'shown over 100 ms')
    var no_shown = window_stats(false, 0.0, 28.0, false, 28.0, 0.0, 0, false)
    check(!bench.bench_window_started(no_shown) && bench.bench_window_verdict(no_shown) == 'over', 'missing shown time is over')
    var peak_over = window_stats(true, 52.0, 30.1, false, 28.0, 0.0, 0, false)
    check(!bench.bench_window_started(peak_over) && bench.bench_window_verdict(peak_over) == 'over', 'startup peak over budget')
    var idle_over = window_stats(true, 52.0, 28.0, false, 30.1, 0.0, 0, false)
    check(bench.bench_window_started(idle_over) && !bench.bench_window_within_idle(idle_over) && bench.bench_window_verdict(idle_over) == 'over', 'idle memory over budget')
    var cpu_over = window_stats(true, 52.0, 28.0, false, 28.0, 30.1, 0, false)
    check(!bench.bench_window_within_idle(cpu_over) && bench.bench_window_verdict(cpu_over) == 'over', 'idle CPU over budget')
    var frame_awake = window_stats(true, 52.0, 28.0, false, 28.0, 0.0, 1, false)
    check(!bench.bench_window_within_idle(frame_awake) && bench.bench_window_verdict(frame_awake) == 'over', 'idle frames must be zero')
    var startup_dist = window_stats(true, 52.0, 50.0, true, 28.0, 0.0, 0, false)
    check(bench.bench_window_started(startup_dist) && bench.bench_window_passes(startup_dist) && bench.bench_window_verdict(startup_dist) == 'disturbed', 'startup disturbance skips peak judgment')
    var startup_dist_bad_idle = window_stats(true, 52.0, 50.0, true, 40.0, 0.0, 0, false)
    check(bench.bench_window_passes(startup_dist_bad_idle) == false && bench.bench_window_verdict(startup_dist_bad_idle) == 'over', 'disturbed startup still needs idle budgets')
    var idle_dist = window_stats(true, 52.0, 28.0, false, 40.0, 0.0, 0, false)
    idle_dist.events.push(bench.bench_event_count_t{name: 'Focused true', count: 1})
    check(bench.bench_window_disturbed(idle_dist) && bench.bench_window_passes(idle_dist) && bench.bench_window_verdict(idle_dist) == 'disturbed', 'idle event makes window disturbed but pass')
    var occluded = window_stats(true, 52.0, 28.0, false, 28.0, 0.0, 0, true)
    check(bench.bench_window_verdict(occluded) == 'pass (occluded)', 'occluded pass verdict')
    var occluded_dist = window_stats(true, 52.0, 28.0, false, 28.0, 0.0, 0, true)
    occluded_dist.events.push(bench.bench_event_count_t{name: 'Moved', count: 1})
    check(bench.bench_window_verdict(occluded_dist) == 'disturbed', 'disturbed beats occluded verdict')
    var late_dist = window_stats(true, 120.0, 28.0, false, 28.0, 0.0, 0, false)
    late_dist.events.push(bench.bench_event_count_t{name: 'Moved', count: 1})
    check(bench.bench_window_verdict(late_dist) == 'over', 'idle disturbance does not excuse late startup')

    // ---- macOS footprint / ps output parsing ----
    var fp = bench.bench_parse_footprint('    phys_footprint: 29360128\n    phys_footprint_peak: 30146560\n')
    check(fp.ok && fp.current_mb == 28.0 && fp.peak_mb == 28.75, 'footprint bytes to MB')
    var fp_reorder = bench.bench_parse_footprint('\tphys_footprint_peak: 1048576\n  phys_footprint: 1048576\n')
    check(fp_reorder.ok && fp_reorder.current_mb == 1.0 && fp_reorder.peak_mb == 1.0, 'footprint key order/tabs')
    check(!bench.bench_parse_footprint('phys_footprint: 1048576\n').ok, 'footprint requires peak key')
    check(!bench.bench_parse_footprint('phys_footprint: nope\nphys_footprint_peak: 1048576\n').ok, 'malformed footprint value')
    check(!bench.bench_parse_footprint('').ok, 'empty footprint')

    var cpu = bench.bench_parse_cpu_ms('   0:00.03\n')
    check(cpu.ok && near(cpu.ms, 30.0), 'ps cpu 0:00.03 = 30 ms')
    var cpu2 = bench.bench_parse_cpu_ms('1:02.50')
    check(cpu2.ok && near(cpu2.ms, 62500.0), 'ps cpu minutes + seconds')
    check(!bench.bench_parse_cpu_ms('abc').ok && !bench.bench_parse_cpu_ms('0:xx').ok && !bench.bench_parse_cpu_ms('').ok, 'ps cpu rejects malformed')
    check(bench.bench_bytes_to_mb(1048576.0) == 1.0 && bench.bench_bytes_to_mb(30146560.0) == 28.75, 'bytes_to_mb')
    check(bench.bench_binary_passes(2.97) && bench.bench_binary_passes(3.0) && !bench.bench_binary_passes(3.01), 'binary size budget')

    println('bench_trace tests:', g_pass, 'passed,', g_fail, 'failed')
}
