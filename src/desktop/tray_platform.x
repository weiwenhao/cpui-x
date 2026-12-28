#!target linux, windows
mod desktop

import allocator as ac
import cpui.src.core

// tray/platform.rs elsewhere than macOS: not ported (Windows, Linux), unavailable.

fn tray_backend_new(string app_id, core.bitmap_t icon):desktop_error_t {
    return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'no tray on this system'}
}

fn tray_backend_set_icon(core.bitmap_t icon):void {
}

fn tray_backend_set_tooltip(string tooltip):void {
}

fn tray_backend_set_menu(tray_menu_t menu):void {
}

fn tray_backend_wake_with(core.waker_t waker):void {
}

fn tray_backend_take():vec<tray_event_t> {
    return vec<tray_event_t>.alloc(&ac.heap, tray_event_t{}, 0)
}

fn tray_backend_drop():void {
}
