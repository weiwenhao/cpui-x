mod core

pub fn context_profile_now_ns():u64 {
    return monotonic_now_ns()
}

pub type app_runner_profile_t = struct {
    u64 frames
    u64 passes
    u64 events
    u64 key_repeats
    u64 begin_ns
    u64 build_ns
    u64 layout_ns
    u64 finish_ns
    // The part of finish_ns that compares the frame with the one before.
    u64 damage_ns
    u64 frame_ns
    u64 hover_updates
    u64 scroll_routes
    u64 scroll_steps
}

pub fn app_runner_profile_now():u64 {
    return context_profile_now_ns()
}
