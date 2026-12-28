mod bench

import cpui.core as core

pub fn bench_clock_now_ns():u64 {
    return core.monotonic_now_ns()
}

pub fn bench_elapsed_ms(u64 start_ns, u64 end_ns):f64 {
    if end_ns <= start_ns {
        return 0.0
    }
    return ((end_ns - start_ns) as f64) / 1000000.0
}

pub fn bench_timer_smoke_ok():bool {
    var a = bench_clock_now_ns()
    var b = bench_clock_now_ns()
    return a != 0 as u64 && b != 0 as u64 && b >= a
}
