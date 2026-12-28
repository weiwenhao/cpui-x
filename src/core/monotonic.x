#!target linux
mod core

import libc

#linkid clock_gettime
fn core_clock_gettime(i32 clock_id, ptr<libc.timespec> time):i32

pub fn monotonic_now_ns():u64 {
    var time = libc.timespec{}
    var clock_monotonic = 1 as i32
    if core_clock_gettime(clock_monotonic, &time) != 0 { return 0 }
    return (time.tv_sec as u64) * (1000000000 as u64) + (time.tv_nsec as u64)
}
