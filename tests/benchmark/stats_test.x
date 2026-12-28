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

fn main() {
    var empty = bench.bench_timing_stats(vec<f64>.alloc(&ac.heap, 0.0, 0))
    check(empty.count == 0 && empty.median_ms == 0.0 && empty.p95_ms == 0.0, 'empty stats are zero')
    var no_result = bench.bench_result_from_samples(vec<f64>.alloc(&ac.heap, 0.0, 0))
    check(!no_result.measured && no_result.reason == 'no frame samples' && no_result.p50_ms == 0.0 && no_result.p95_ms == 0.0, 'no samples is explicitly unmeasured')

    // CPUI index rules: p50 = sorted[n/2], p95 = sorted[n*95/100], p99 = sorted[n*99/100].
    var hundred = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var i = 100
    for i > 0 {
        hundred.push(i as f64)
        i -= 1
    }
    var s = bench.bench_timing_stats(hundred)
    check(s.count == 100, 'count')
    check(s.min_ms == 1.0 && s.max_ms == 100.0, 'min/max')
    check(s.mean_ms == 50.5, 'mean')
    check(s.p50_ms == 51.0 && s.median_ms == 51.0, 'upper median index n/2')
    check(s.p95_ms == 96.0, 'p95 index n*95/100')
    check(s.p99_ms == 100.0, 'p99 index n*99/100')
    check(hundred[0] == 100.0 && hundred[99] == 1.0, 'stats sorts a copy and leaves input order intact')
    var timing = bench.bench_timing_from_samples(hundred)
    check(timing.p50_ms == 51.0 && timing.p95_ms == 96.0, 'CPUI Timing p50/p95')
    var measured = bench.bench_result_from_samples(hundred)
    check(measured.measured && measured.p50_ms == 51.0 && measured.p95_ms == 96.0, 'result_from_samples')
    hundred.deinit()

    var five = vec<f64>.alloc(&ac.heap, 0.0, 0)
    five.push(5.0)
    five.push(1.0)
    five.push(4.0)
    five.push(2.0)
    five.push(3.0)
    var s5 = bench.bench_timing_stats(five)
    check(s5.count == 5 && s5.min_ms == 1.0 && s5.max_ms == 5.0 && s5.mean_ms == 3.0, 'five basic stats')
    check(s5.median_ms == 3.0 && s5.p95_ms == 5.0, 'five median/p95')
    five.deinit()

    var one = vec<f64>.alloc(&ac.heap, 0.0, 0)
    one.push(0.125)
    var s1 = bench.bench_timing_stats(one)
    check(s1.p50_ms == 0.125 && s1.p95_ms == 0.125 && s1.p99_ms == 0.125, 'single sample all indices 0')
    one.deinit()

    // many samples of few values (a timer tick), and many distinct ones: the quantiles of a full ascending sort
    var ticks = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var mixed = vec<f64>.alloc(&ac.heap, 0.0, 0)
    u64 seed = 12345
    var k = 0
    for k < 5000 {
        seed = seed * 6364136223846793005 + 1442695040888963407
        ticks.push(((seed >> 40) % 7) as f64 * 0.5)
        mixed.push(((seed >> 20) % 100000) as f64)
        k += 1
    }
    var st = bench.bench_timing_stats(ticks)
    var counts = vec<int>.alloc(&ac.heap, 0, 7)
    k = 0
    for k < 5000 {
        var c = (ticks[k] * 2.0) as int
        counts[c] += 1
        k += 1
    }
    var below = 0
    var at50 = -1
    var at95 = -1
    k = 0
    for k < 7 {
        below += counts[k]
        if at50 < 0 && below > 2500 { at50 = k }
        if at95 < 0 && below > 4750 { at95 = k }
        k += 1
    }
    check(st.p50_ms == at50 as f64 * 0.5 && st.p95_ms == at95 as f64 * 0.5, 'quantiles of repeated values')
    var sm = bench.bench_timing_stats(mixed)
    var less50 = 0
    var less95 = 0
    var eq50 = 0
    var eq95 = 0
    k = 0
    for k < 5000 {
        if mixed[k] < sm.p50_ms { less50 += 1 }
        if mixed[k] == sm.p50_ms { eq50 += 1 }
        if mixed[k] < sm.p95_ms { less95 += 1 }
        if mixed[k] == sm.p95_ms { eq95 += 1 }
        k += 1
    }
    check(less50 <= 2500 && 2500 < less50 + eq50 && less95 <= 4750 && 4750 < less95 + eq95, 'quantiles of distinct values')
    check(sm.min_ms <= sm.p50_ms && sm.p95_ms <= sm.max_ms, 'min and max bound the quantiles')
    ticks.deinit()
    mixed.deinit()
    counts.deinit()

    check(bench.bench_measure_total_frames() == 260, 'total frames WARMUP+FRAMES')
    check(!bench.bench_frame_is_timed(19) && bench.bench_frame_is_timed(20), 'timed window starts after warmup')
    check(bench.bench_frame_is_timed(259) && !bench.bench_frame_is_timed(260), 'timed window ends after 240 frames')
    check(bench.bench_frame_refresh_us(0) == 0 && bench.bench_frame_refresh_us(3) == 50001, 'REFRESH microsecond offsets')
    check(bench.bench_frame_refresh_us(259) == 4316753, 'last REFRESH offset')

    println('bench_stats tests:', g_pass, 'passed,', g_fail, 'failed')
}
