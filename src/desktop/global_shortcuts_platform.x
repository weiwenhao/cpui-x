#!target linux, windows
mod desktop

import allocator as ac
import cpui.src.core

// global_shortcuts/platform.rs elsewhere than macOS: not ported (Windows, Linux), unsupported.

pub fn gs_is_apple():bool { return false }

fn gs_backend_new(string app_id):desktop_error_t { return desktop_error_t{kind: DESKTOP_ERROR_UNSUPPORTED} }

fn gs_backend_register(gs_target_t target, string description):(desktop_error_t, u32, u64) {
    return (desktop_error_t{kind: DESKTOP_ERROR_UNSUPPORTED}, 0 as u32, 0 as u64)
}

fn gs_backend_unregister(u64 hot_key):void {
}

fn gs_backend_take():vec<u32> { return vec<u32>.alloc(&ac.heap, 0 as u32, 0) }

fn gs_backend_wake_with(core.waker_t waker):void {
}

fn gs_backend_drop():void {
}
