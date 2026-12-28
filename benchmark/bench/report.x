mod bench

// Reference-compatible line formatting from tools/cpui-bench/src/main.rs.
// Measured frame/window rows match the Rust println! layouts exactly (column
// widths, precision, verdict order and blank-line structure). Added helpers
// format unmeasured rows explicitly instead of printing fake numbers.

pub fn bench_frame_passes(f64 p95_ms, f64 budget_ms):bool {
    return p95_ms <= budget_ms
}

pub fn bench_frame_verdict(f64 p95_ms, f64 budget_ms):string {
    if bench_frame_passes(p95_ms, budget_ms) {
        return 'pass'
    }
    return 'over'
}

pub fn bench_format_frame_header():string {
    var b = bench_buf_new()
    b.pad_right('frame time (2× scale)', 26)
    b.push_byte(32 as u8)
    b.pad_left('p50 ms', 9)
    b.push_byte(32 as u8)
    b.pad_left('p95 ms', 9)
    b.push_byte(32 as u8)
    b.pad_left('budget', 9)
    b.push_str('  result')
    return b.finish()
}

// "{name:<26} {:>9.3} {:>9.3} {budget:>9.2}  {verdict}"
pub fn bench_format_frame_row(string name, f64 p50_ms, f64 p95_ms, f64 budget_ms):string {
    var b = bench_buf_new()
    b.pad_right(name, 26)
    b.push_byte(32 as u8)
    b.push_fixed_width(p50_ms, 3, 9)
    b.push_byte(32 as u8)
    b.push_fixed_width(p95_ms, 3, 9)
    b.push_byte(32 as u8)
    b.push_fixed_width(budget_ms, 2, 9)
    b.push_str('  ')
    b.push_str(bench_frame_verdict(p95_ms, budget_ms))
    return b.finish()
}

// Harness extension: no numeric columns at all when a scene was not measured.
pub fn bench_format_frame_unmeasured_row(string name, string reason):string {
    var b = bench_buf_new()
    b.pad_right(name, 26)
    b.push_str(' not measured: ')
    b.push_str(reason)
    return b.finish()
}

pub fn bench_format_frame_result(int scene, bench_result_t result):string {
    var name = bench_scene_name(scene)
    if result.measured {
        return bench_format_frame_row(name, result.p50_ms, result.p95_ms, bench_scene_budget(scene))
    }
    if result.reason.len() == 0 {
        return bench_format_frame_unmeasured_row(name, 'not measured')
    }
    return bench_format_frame_unmeasured_row(name, result.reason)
}

pub fn bench_format_frame_table(vec<bench_result_t> results):string {
    var b = bench_buf_new()
    b.push_str(bench_format_frame_header())
    var i = 0
    for i < bench_scene_count() {
        b.push_byte(10 as u8)
        var row = ''
        if i < results.len() {
            row = bench_format_frame_result(i, results[i])
        } else {
            var name = bench_scene_name(i)
            row = bench_format_frame_unmeasured_row(name, 'missing result')
        }
        b.push_str(row)
        row.deinit()
        i += 1
    }
    return b.finish()
}

pub fn bench_format_window_header():string {
    var b = bench_buf_new()
    b.pad_right('window (real window)', 26)
    b.push_byte(32 as u8)
    b.pad_left('shown ms', 9)
    b.push_byte(32 as u8)
    b.pad_left('startup peak MB', 15)
    b.push_byte(32 as u8)
    b.pad_left('idle MB', 9)
    b.push_byte(32 as u8)
    b.pad_left('idle CPU ms', 12)
    b.push_byte(32 as u8)
    b.pad_left('idle frames', 11)
    b.push_str('  result')
    return b.finish()
}

// "{name:<26} {shown:>9} {:>15.1} {:>9.1} {:>12.0} {:>11}  {verdict}"
// where shown is zero decimals or the em dash, and verdict follows
// bench_window_verdict (over/disturbed/pass (occluded)/pass).
pub fn bench_format_window_row(string name, bench_window_stats_t s):string {
    var b = bench_buf_new()
    b.pad_right(name, 26)
    b.push_byte(32 as u8)
    if s.has_shown {
        var shown = bench_text_fixed(s.shown_ms, 0)
        b.pad_left(shown, 9)
        shown.deinit()
    } else {
        b.pad_left('—', 9)
    }
    b.push_byte(32 as u8)
    b.push_fixed_width(s.startup_peak_mb, 1, 15)
    b.push_byte(32 as u8)
    b.push_fixed_width(s.idle_mb, 1, 9)
    b.push_byte(32 as u8)
    b.push_fixed_width(s.cpu_ms, 0, 12)
    b.push_byte(32 as u8)
    b.push_int_width(s.frames, 11)
    b.push_str('  ')
    b.push_str(bench_window_verdict(s))
    return b.finish()
}

pub fn bench_format_window_unmeasurable(string name):string {
    var b = bench_buf_new()
    b.pad_right(name, 26)
    b.push_str(' not measurable')
    return b.finish()
}

pub fn bench_format_window_budgets():string {
    var b = bench_buf_new()
    b.push_str('budgets: shown ≤ ')
    b.push_fixed(BENCH_BUDGET_SHOWN_MS, 0)
    b.push_str(' ms, startup peak ≤ ')
    b.push_fixed(BENCH_BUDGET_STARTUP_MB, 0)
    b.push_str(' MB, idle memory ≤ ')
    b.push_fixed(BENCH_BUDGET_IDLE_MB, 0)
    b.push_str(' MB, CPU over 5 idle seconds ≤ ')
    b.push_fixed(BENCH_BUDGET_IDLE_CPU_MS, 0)
    b.push_str(' ms with no draws')
    return b.finish()
}

pub fn bench_format_window_note_startup_disturbed():string {
    return '  pointer or keyboard events arrived during startup; the startup peak is not judged'
}

pub fn bench_format_window_note_occluded():string {
    return '  the window was occluded, so memory is not that of a visible window; bring it to the front and rerun'
}

// "  events while idle: {name}×{count}, ..." in first-seen event order.
pub fn bench_format_window_events_line(bench_window_stats_t s):string {
    var b = bench_buf_new()
    b.push_str('  events while idle: ')
    var i = 0
    for i < s.events.len() {
        if i > 0 {
            b.push_str(', ')
        }
        b.push_str(s.events[i].name)
        b.push_str('×')
        b.push_int(s.events[i].count)
        i += 1
    }
    return b.finish()
}

pub fn bench_format_binary_line(bool has_size, f64 size_mb):string {
    var b = bench_buf_new()
    if !has_size {
        b.push_str('binary (hello example) not measured: run cargo build --release -p cpui --example hello first')
        return b.finish()
    }
    b.push_str('binary (hello example) ')
    b.push_fixed(size_mb, 2)
    b.push_str(' MB, budget ')
    b.push_fixed(BENCH_BUDGET_BINARY_MB, 2)
    b.push_str(' MB  ')
    if bench_binary_passes(size_mb) {
        b.push_str('pass')
    } else {
        b.push_str('over')
    }
    return b.finish()
}
