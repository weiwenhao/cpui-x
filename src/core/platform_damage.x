#!target darwin, windows
mod core

// These systems are given a whole frame: see core/platform_native.x.
const PLATFORM_NATIVE_DAMAGE = false

fn platform_native_present_damage(platform_native_handle_t h, i32 x, i32 y, i32 width, i32 height):void {}
