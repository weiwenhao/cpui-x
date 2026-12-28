mod bench

import allocator as ac

// Same-scenario comparison harness: baseline (CPUI reference measurements) and
// candidate (cpui-x measurements of the SAME scene ids and budgets) are joined
// by scene id. Values must be supplied from real runs; missing/unmeasured rows
// stay explicitly non-comparable.

pub type bench_compare_row_t = struct {
    int scene
    bool baseline_measured
    bool candidate_measured
    bool comparable
    f64 base_p50_ms
    f64 base_p95_ms
    f64 x_p50_ms
    f64 x_p95_ms
    f64 delta_p95_ms
    bool ratio_valid
    f64 ratio
    bool budget_pass
    string status
}

pub type bench_compare_summary_t = struct {
    int total
    int measured
    int passed
    int over
    int not_measured
    int no_baseline
    int unknown_scene
}

pub fn bench_compare_row(int scene, bench_result_t baseline, bench_result_t candidate):bench_compare_row_t {
    var row = bench_compare_row_t{scene: scene, baseline_measured: false, candidate_measured: false, comparable: false, base_p50_ms: 0.0, base_p95_ms: 0.0, x_p50_ms: 0.0, x_p95_ms: 0.0, delta_p95_ms: 0.0, ratio_valid: false, ratio: 0.0, budget_pass: false, status: ''}
    if !bench_scene_valid(scene) {
        row.status = 'unknown scene'
        return row
    }
    row.baseline_measured = baseline.measured
    row.candidate_measured = candidate.measured
    if baseline.measured {
        row.base_p50_ms = baseline.p50_ms
        row.base_p95_ms = baseline.p95_ms
    }
    if candidate.measured {
        row.x_p50_ms = candidate.p50_ms
        row.x_p95_ms = candidate.p95_ms
    }
    if baseline.measured && candidate.measured {
        row.comparable = true
        row.delta_p95_ms = candidate.p95_ms - baseline.p95_ms
        if baseline.p95_ms > 0.0 {
            row.ratio_valid = true
            row.ratio = candidate.p95_ms / baseline.p95_ms
        }
        // Set through a branch: Windows x64 setcc into a returned struct
        // field can clobber the hidden sret pointer in RAX.
        if bench_frame_passes(candidate.p95_ms, bench_scene_budget(scene)) {
            row.budget_pass = true
        }
        if row.budget_pass {
            row.status = 'pass'
        } else {
            row.status = 'over'
        }
    } else if baseline.measured {
        row.status = 'not measured'
    } else if candidate.measured {
        row.status = 'no baseline'
    } else {
        row.status = 'not measured'
    }
    return row
}

// Builds exactly bench_scene_count() rows in scenario order. Vectors shorter
// than the table mark the missing entries as unmeasured (never as zero-cost).
pub fn bench_compare_build(vec<bench_result_t> baseline, vec<bench_result_t> candidate):vec<bench_compare_row_t> {
    var default_result = bench_compare_row_t{scene: 0, baseline_measured: false, candidate_measured: false, comparable: false, base_p50_ms: 0.0, base_p95_ms: 0.0, x_p50_ms: 0.0, x_p95_ms: 0.0, delta_p95_ms: 0.0, ratio_valid: false, ratio: 0.0, budget_pass: false, status: ''}
    var rows = vec<bench_compare_row_t>.alloc(&ac.heap, default_result, 0)
    var i = 0
    for i < bench_scene_count() {
        var base = bench_result_unmeasured('missing baseline result')
        if i < baseline.len() {
            base = baseline[i]
        }
        var cand = bench_result_unmeasured('missing candidate result')
        if i < candidate.len() {
            cand = candidate[i]
        }
        rows.push(bench_compare_row(i, base, cand))
        i += 1
    }
    return rows
}

pub fn bench_compare_summary(vec<bench_compare_row_t> rows):bench_compare_summary_t {
    var s = bench_compare_summary_t{total: rows.len(), measured: 0, passed: 0, over: 0, not_measured: 0, no_baseline: 0, unknown_scene: 0}
    var i = 0
    for i < rows.len() {
        var row = rows[i]
        if row.comparable {
            s.measured += 1
            if row.budget_pass {
                s.passed += 1
            } else {
                s.over += 1
            }
        } else if row.status == 'no baseline' {
            s.no_baseline += 1
        } else if row.status == 'unknown scene' {
            s.unknown_scene += 1
        } else {
            s.not_measured += 1
        }
        i += 1
    }
    return s
}

pub fn bench_compare_all_measured(vec<bench_compare_row_t> rows):bool {
    if rows.len() != bench_scene_count() {
        return false
    }
    var i = 0
    for i < rows.len() {
        if !rows[i].comparable {
            return false
        }
        i += 1
    }
    return true
}

pub fn bench_compare_all_pass(vec<bench_compare_row_t> rows):bool {
    if !bench_compare_all_measured(rows) {
        return false
    }
    var i = 0
    for i < rows.len() {
        if !rows[i].budget_pass {
            return false
        }
        i += 1
    }
    return true
}

pub fn bench_format_compare_header():string {
    var b = bench_buf_new()
    b.pad_right('scene', 26)
    b.push_byte(32 as u8)
    b.pad_left('base p50', 10)
    b.push_byte(32 as u8)
    b.pad_left('base p95', 10)
    b.push_byte(32 as u8)
    b.pad_left('x p50', 10)
    b.push_byte(32 as u8)
    b.pad_left('x p95', 10)
    b.push_byte(32 as u8)
    b.pad_left('delta p95', 10)
    b.push_byte(32 as u8)
    b.pad_left('x/base', 8)
    b.push_byte(32 as u8)
    b.pad_left('budget', 9)
    b.push_str('  result')
    return b.finish()
}

// Row: scene, base p50, base p95, x p50, x p95, delta p95, x/base, budget, status.
pub fn bench_format_compare_row(bench_compare_row_t row):string {
    var b = bench_buf_new()
    var name = bench_scene_name(row.scene)
    b.pad_right(name, 26)
    b.push_byte(32 as u8)
    if row.baseline_measured {
        b.push_fixed_width(row.base_p50_ms, 3, 10)
        b.push_byte(32 as u8)
        b.push_fixed_width(row.base_p95_ms, 3, 10)
    } else {
        b.pad_left('—', 10)
        b.push_byte(32 as u8)
        b.pad_left('—', 10)
    }
    b.push_byte(32 as u8)
    if row.candidate_measured {
        b.push_fixed_width(row.x_p50_ms, 3, 10)
        b.push_byte(32 as u8)
        b.push_fixed_width(row.x_p95_ms, 3, 10)
    } else {
        b.pad_left('—', 10)
        b.push_byte(32 as u8)
        b.pad_left('—', 10)
    }
    b.push_byte(32 as u8)
    if row.comparable {
        b.push_fixed_width(row.delta_p95_ms, 3, 10)
        b.push_byte(32 as u8)
        if row.ratio_valid {
            b.push_fixed_width(row.ratio, 2, 8)
        } else {
            b.pad_left('—', 8)
        }
    } else {
        b.pad_left('—', 10)
        b.push_byte(32 as u8)
        b.pad_left('—', 8)
    }
    b.push_byte(32 as u8)
    var budget = bench_scene_budget(row.scene)
    b.push_fixed_width(budget, 2, 9)
    b.push_str('  ')
    b.push_str(row.status)
    return b.finish()
}

pub fn bench_format_compare_table(vec<bench_compare_row_t> rows):string {
    var b = bench_buf_new()
    b.push_str(bench_format_compare_header())
    var i = 0
    for i < rows.len() {
        b.push_byte(10 as u8)
        var row = bench_format_compare_row(rows[i])
        b.push_str(row)
        row.deinit()
        i += 1
    }
    return b.finish()
}

pub fn bench_format_compare_summary(vec<bench_compare_row_t> rows):string {
    var s = bench_compare_summary(rows)
    var b = bench_buf_new()
    b.push_str('comparison: ')
    b.push_int(s.total)
    b.push_str(' scenes, ')
    b.push_int(s.measured)
    b.push_str(' measured, ')
    b.push_int(s.passed)
    b.push_str(' pass, ')
    b.push_int(s.over)
    b.push_str(' over, ')
    b.push_int(s.not_measured)
    b.push_str(' not measured, ')
    b.push_int(s.no_baseline)
    b.push_str(' no baseline')
    return b.finish()
}
