import cpui.src.core
import cpui.src.render

// For scripts/test-wayland.sh: two windows, the second made at once when the first is asked to close. Each takes text at the
// same place. Says what comes for which.

fn main() {
    var window = open()
    var count = 1
    for count <= 2 {
        core.platform_native_wait_events(100)
        core.platform_native_pump()
        for true {
            var ev = core.platform_native_poll_event()
            if ev.kind == core.PLATFORM_NATIVE_EVENT_NONE { break }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_FOCUS { println('window', count, 'focus') }
            if ev.kind != core.PLATFORM_NATIVE_EVENT_CLOSE || ev.window != window.id { continue }
            println('window', count, 'close')
            core.platform_native_window_destroy(window)
            count += 1
            if count <= 2 { window = open() }
        }
    }
}

fn open():core.platform_native_handle_t {
    var window = core.platform_native_window_create(200, 100, true).handle
    core.platform_native_set_ime(window, true, true, render.rect_new(10.0, 20.0, 1.0, 16.0))
    core.platform_native_present_begin(window, 200, 100)
    core.platform_native_present_damage(window, 0, 0, 200, 100)
    core.platform_native_present_end(window, 0)
    return window
}
