#!target linux, windows
mod desktop

import allocator as ac
import cpui.src.core

// single_instance/platform.rs elsewhere than macOS: not ported (Windows, Linux), unsupported.

fn si_env(string name):string { return '' }

fn si_current_dir():string { return '' }

pub fn single_instance_paths(string id):(bool, string, string) { return (false, '', '') }

fn si_claim(string id):si_acquired_t {
    return si_failed(DESKTOP_ERROR_UNSUPPORTED, '')
}

fn si_forward(string id, vec<u8> message):(bool, desktop_error_t) {
    return (false, desktop_error_t{kind: DESKTOP_ERROR_UNSUPPORTED})
}

pub fn single_instance_t.wake_with(*self, core.waker_t waker):void {
}

pub fn single_instance_t.activations(*self):vec<activation_t> {
    return vec<activation_t>.alloc(&ac.heap, activation_t{args: vec<string>.alloc(&ac.heap, '', 0)}, 0)
}

pub fn single_instance_t.drop(*self):void {
}
