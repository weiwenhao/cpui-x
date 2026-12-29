import cpui.src.core
import cpui.src.render

// For scripts/test-wayland.sh: a window that says which screens there are, and which one it is on, at first and when that changes.

fn say(core.platform_native_handle_t window):void {
    var all = core.platform_native_monitors(window)
    defer all.deinit()
    for m in all {
        println('screen', m.physical.x as int, m.physical.y as int, m.physical.w as int, m.physical.h as int, 'scale', m.scale)
    }
    var (on, at) = core.platform_native_window_current_monitor(window)
    if on { println('on the one at', at.x as int, at.y as int) }
}

fn main() {
    var window = core.platform_native_window_create_styled(200, 100, false, false, false).handle
    core.platform_native_window_show(window)
    core.platform_native_watch_screens()
    say(window)
    for true {
        core.platform_native_wait_events(5000)
        core.platform_native_pump()
        for true {
            var ev = core.platform_native_poll_event()
            if ev.kind == core.PLATFORM_NATIVE_EVENT_NONE { break }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_CLOSE { return }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_SCREENS {
                println('changed')
                say(window)
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_PAINT {
                var to = core.platform_native_present_begin(window, 200, 100)
                core.platform_native_present_damage(window, 0, 0, 200, 100)
                core.platform_native_present_end(window, to.index)
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN { say(window) }
        }
    }
}
