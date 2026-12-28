mod bench

import allocator as ac

// Frame-time statistics for the cpui-bench measure loop. CPUI records one
// millisecond f64 per timed frame (after WARMUP frames), sorts ascending and
// reads p50 = sorted[len / 2], p95 = sorted[len * 95 / 100]. median_ms, p50_ms
// and p99_ms here keep those exact CPUI index rules (upper median; p99 is
// sorted[len * 99 / 100]).

pub type bench_timing_t = struct {
    f64 p50_ms
    f64 p95_ms
}

pub type bench_timing_stats_t = struct {
    int count
    f64 min_ms
    f64 max_ms
    f64 mean_ms
    f64 p50_ms
    f64 median_ms
    f64 p95_ms
    f64 p99_ms
}

// A single frame-scene result. `measured=false` is the only result the current
// backend hook can produce; measured values must come from a real timing loop.
pub type bench_result_t = struct {
    bool measured
    f64 p50_ms
    f64 p95_ms
    string reason
}

pub fn bench_result_unmeasured(string reason):bench_result_t {
    return bench_result_t{measured: false, p50_ms: 0.0, p95_ms: 0.0, reason: reason}
}

pub fn bench_result_measured(f64 p50_ms, f64 p95_ms):bench_result_t {
    return bench_result_t{measured: true, p50_ms: p50_ms, p95_ms: p95_ms, reason: ''}
}

// Moves a[base + start] down the max-heap a[base..base + end].
fn bench_stats_sift(vec<f64> a, int base, int start, int end) {
    var root = start
    for true {
        var child = root * 2 + 1
        if child >= end { break }
        if child + 1 < end && a[base + child] < a[base + child + 1] { child += 1 }
        if a[base + root] >= a[base + child] { break }
        var t = a[base + root]
        a[base + root] = a[base + child]
        a[base + child] = t
        root = child
    }
}

fn bench_stats_heapsort(vec<f64> a, int lo, int hi) {
    var n = hi - lo
    var start = n / 2
    for start > 0 {
        start -= 1
        bench_stats_sift(a, lo, start, n)
    }
    var end = n
    for end > 1 {
        end -= 1
        var t = a[lo]
        a[lo] = a[lo + end]
        a[lo + end] = t
        bench_stats_sift(a, lo, 0, end)
    }
}

// Sorts a[lo..hi) ascending as cpui-bench's sort_by (driftsort) does: a quicksort that puts the values equal to the
// pivot aside, so frame times, which take the few values the timer's tick allows, sort in a pass per distinct value
// and not per halving; insertion sort below 16 values, heapsort past the depth limit.
fn bench_stats_sort(vec<f64> a, int lo0, int hi0, int depth0) {
    var lo = lo0
    var hi = hi0
    var depth = depth0
    for hi - lo > 16 {
        if depth == 0 {
            bench_stats_heapsort(a, lo, hi)
            return
        }
        depth -= 1
        var x = a[lo]
        var y = a[lo + (hi - lo) / 2]
        var z = a[hi - 1]
        var p = y
        if (x <= y && y <= z) || (z <= y && y <= x) {
            p = y
        } else if (y <= x && x <= z) || (z <= x && x <= y) {
            p = x
        } else {
            p = z
        }
        // [lo, lt) < p, [lt, i) == p, [gt, hi) > p
        var lt = lo
        var i = lo
        var gt = hi
        for i < gt {
            var v = a[i]
            if v < p {
                a[i] = a[lt]
                a[lt] = v
                lt += 1
                i += 1
            } else if v > p {
                gt -= 1
                a[i] = a[gt]
                a[gt] = v
            } else {
                i += 1
            }
        }
        if lt - lo < hi - gt {
            bench_stats_sort(a, lo, lt, depth)
            lo = gt
        } else {
            bench_stats_sort(a, gt, hi, depth)
            hi = lt
        }
    }
    var k = lo + 1
    for k < hi {
        var v = a[k]
        var j = k
        for j > lo && a[j - 1] > v {
            a[j] = a[j - 1]
            j -= 1
        }
        a[j] = v
        k += 1
    }
}

// The samples in ascending order, as cpui-bench sorts all frame times.
fn bench_stats_sorted_copy(vec<f64> samples):vec<f64> {
    var out = vec<f64>.alloc(&ac.heap, 0.0, samples.len())
    var n = samples.len()
    var i = 0
    for i < n {
        out[i] = samples[i]
        i += 1
    }
    var depth = 0
    var m = n
    for m > 0 {
        depth += 2
        m = m / 2
    }
    bench_stats_sort(out, 0, n, depth)
    return out
}

pub fn bench_timing_stats(vec<f64> samples):bench_timing_stats_t {
    var out = bench_timing_stats_t{count: 0, min_ms: 0.0, max_ms: 0.0, mean_ms: 0.0, p50_ms: 0.0, median_ms: 0.0, p95_ms: 0.0, p99_ms: 0.0}
    var n = samples.len()
    if n == 0 {
        return out
    }
    var sorted = bench_stats_sorted_copy(samples)
    var sum = 0.0
    var i = 0
    for i < n {
        sum = sum + sorted[i]
        i += 1
    }
    out.count = n
    out.min_ms = sorted[0]
    out.max_ms = sorted[n - 1]
    out.mean_ms = sum / (n as f64)
    out.p50_ms = sorted[n / 2]
    out.median_ms = sorted[n / 2]
    out.p95_ms = sorted[n * 95 / 100]
    out.p99_ms = sorted[n * 99 / 100]
    sorted.deinit()
    return out
}

// CPUI's Timing { p50, p95 } from measure().
pub fn bench_timing_from_samples(vec<f64> samples):bench_timing_t {
    var stats = bench_timing_stats(samples)
    return bench_timing_t{p50_ms: stats.p50_ms, p95_ms: stats.p95_ms}
}

// With PCTL set, prints the spread of the samples as the patched Rust bench's PCTL line does:
// p10, p25, p50, p75, p90, p95, the mean, and the means of the even and odd frames.
fn bench_print_spread(vec<f64> samples):void {
    if bench_frame_dump_env('PCTL').len() == 0 { return }
    var n = samples.len()
    if n == 0 { return }
    var even = 0.0
    var odd = 0.0
    var total = 0.0
    var i = 0
    for i < n {
        if i % 2 == 0 { even += samples[i] } else { odd += samples[i] }
        total += samples[i]
        i += 1
    }
    var s = bench_stats_sorted_copy(samples)
    var odd_n = n / 2
    if odd_n == 0 { odd_n = 1 }
    println('PCTL|', s[n / 10], s[n / 4], s[n / 2], s[n * 3 / 4], s[n * 9 / 10], s[n * 95 / 100], total / (n as f64), even / (((n + 1) / 2) as f64), odd / (odd_n as f64))
    s.deinit()
}

pub fn bench_result_from_samples(vec<f64> samples):bench_result_t {
    bench_print_spread(samples)
    var stats = bench_timing_stats(samples)
    if stats.count == 0 {
        return bench_result_unmeasured('no frame samples')
    }
    return bench_result_measured(stats.p50_ms, stats.p95_ms)
}

// frame indices [BENCH_WARMUP, BENCH_WARMUP + BENCH_FRAMES) are timed; the
// first BENCH_WARMUP frames fill the glyph cache and are not recorded.
pub fn bench_measure_total_frames():int {
    return BENCH_WARMUP + BENCH_FRAMES
}

pub fn bench_frame_is_timed(int frame):bool {
    return frame >= BENCH_WARMUP && frame < BENCH_WARMUP + BENCH_FRAMES
}

// ctx.input.time = first + REFRESH * i in CPUI. This is the microsecond offset
// the backend hook adds for frame i (REFRESH is 16_667 us).
pub fn bench_frame_refresh_us(int frame):i64 {
    return (BENCH_REFRESH_US as i64) * (frame as i64)
}
