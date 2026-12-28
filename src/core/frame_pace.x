mod core

import cpui.src.render

// How much of the time goes into frames. An animation at 60 frames a second that needs a millisecond for each is not seen
// any sooner with four threads, and those cost more than they save: they are for frames that come one right after the
// other, or take so long that the next one waits. All windows of the program count together, as they share the threads.
type frame_pace_t = struct {
    // When the last frame began and ended, in nanoseconds; 0 before the first.
    u64 began
    u64 ended
    // What the last frames took and what was between them, each frame counting for a quarter less with every one after it.
    u64 busy
    u64 idle
    bool calm
}

frame_pace_t g_frame_pace = frame_pace_t{}

// Frames are calm once they take less than a twelfth of the time between them, and until they take a quarter of it: with one
// thread they take up to three times as long.
const FRAME_PACE_ENTER = 12
const FRAME_PACE_STAY = 4
// A longer time without a frame says no more than this, in nanoseconds: what comes after it may be busy.
const FRAME_PACE_IDLE = 33000000

fn frame_pace_begin():void {
    var p = &g_frame_pace
    var now = monotonic_now_ns()
    if p.ended != 0 {
        var gap = now - p.ended
        if gap > FRAME_PACE_IDLE as u64 { gap = FRAME_PACE_IDLE as u64 }
        p.busy = p.busy - p.busy / 4 + (p.ended - p.began)
        p.idle = p.idle - p.idle / 4 + gap
        var share = FRAME_PACE_ENTER as u64
        if p.calm { share = FRAME_PACE_STAY as u64 }
        p.calm = p.busy * share < p.idle
    }
    p.began = now
    render.parallel_calm(p.calm)
}

fn frame_pace_end():void {
    g_frame_pace.ended = monotonic_now_ns()
    render.parallel_calm(false)
}
