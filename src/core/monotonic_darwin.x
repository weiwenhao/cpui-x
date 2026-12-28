#!target darwin
mod core

#linkid clock_gettime_nsec_np
fn core_clock_gettime_nsec_np(i32 clock_id):u64

// Instant::now on macOS: CLOCK_UPTIME_RAW, mach_absolute_time in nanoseconds. CLOCK_MONOTONIC
// counts in whole microseconds there, so a frame of a few microseconds would read as 3 or 4.
pub fn monotonic_now_ns():u64 {
    var clock_uptime_raw = 8 as i32
    return core_clock_gettime_nsec_np(clock_uptime_raw)
}
