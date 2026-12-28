#!target darwin

import objc
import cpui.src.core
import cpui.src.testkit as tk

// An NSEvent and what is asked of it are lent by the system: each turn of the loop gives them back.

#linkid getpid
fn own_pid():i32

#linkid proc_pid_rusage
fn usage_of(i32 pid, i32 flavor, ptr<[u64; 60]> out):i32

// What the system counts as the memory of this process: ri_phys_footprint of rusage_info_v4.
fn footprint():int {
    [u64; 60] usage = []
    usage_of(own_pid(), 4, &usage)
    return usage[9] as int
}

fn turns(int n) {
    var i = 0
    for i < n {
        // The system makes the events of a program, inside the loop. These are ours.
        var pool = objc.pool_open()
        core.platform_native_test_post_mouse_move((i % 300) as i32, 100)
        core.platform_native_test_post_mouse_move(100, (i % 200) as i32)
        objc.pool_close(pool)
        core.platform_native_wait_events(0)
        core.platform_native_pump()
        for core.platform_native_poll_event().kind != core.PLATFORM_NATIVE_EVENT_NONE {}
        i += 1
    }
}

fn main() {
    var window = core.platform_native_window_create(300, 200, false)
    // AppKit takes some megabytes with the first events.
    turns(2000)
    var before = footprint()
    turns(4000)
    var grown = (footprint() - before) / 1024
    tk.check(grown < 1024, tk.cat('events keep no memory, kB: ', tk.itoa(grown)))
    core.platform_native_window_destroy(window.handle)
    tk.report('event_memory')
}
