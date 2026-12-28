#!target windows
mod core

#linkid QueryPerformanceCounter
fn core_performance_counter(ptr<i64> ticks):i32

#linkid QueryPerformanceFrequency
fn core_performance_frequency(ptr<i64> frequency):i32

pub fn monotonic_now_ns():u64 {
    var ticks = 0 as i64
    var frequency = 0 as i64
    if core_performance_frequency(&frequency) == 0 || frequency <= 0 { return 0 }
    if core_performance_counter(&ticks) == 0 || ticks < 0 { return 0 }
    var seconds = ticks / frequency
    var remainder = ticks % frequency
    return (seconds * 1000000000 + remainder * 1000000000 / frequency) as u64
}
