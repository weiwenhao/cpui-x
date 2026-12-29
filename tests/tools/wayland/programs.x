import cpui.src.core

// For scripts/test-wayland.sh: a window that says which windows other programs have while it watches them. A click starts that, the next
// one brings the first window to the front, closes the last and presses Ctrl+Shift+V twice, and the next one ends it.

fn say():void {
    var all = core.platform_native_toplevels()
    for i in 0..all.len() { println(all[i].app_id, all[i].active) }
    println(all.len(), 'windows')
}

fn main() {
    var window = core.platform_native_window_create_styled(200, 100, false, false, false).handle
    core.platform_native_window_show(window)
    var clicks = 0
    for true {
        core.platform_native_wait_events(5000)
        core.platform_native_pump()
        for true {
            var ev = core.platform_native_poll_event()
            if ev.kind == core.PLATFORM_NATIVE_EVENT_NONE { break }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_CLOSE { return }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_PAINT {
                var to = core.platform_native_present_begin(window, 200, 100)
                core.platform_native_present_damage(window, 0, 0, 200, 100)
                core.platform_native_present_end(window, to.index)
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_TOPLEVELS { say() }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN {
                clicks += 1
                if clicks == 1 {
                    println('told', core.platform_native_watch_toplevels(true))
                    say()
                } else if clicks == 2 {
                    var all = core.platform_native_toplevels()
                    if all.len() > 0 {
                        core.platform_native_toplevel_activate(all[0].id)
                        core.platform_native_toplevel_close(all[all.len() - 1].id)
                    }
                    for i in 0..2 { println('pressed', core.platform_native_press_key('v', 47, core.PLATFORM_MOD_CTRL | core.PLATFORM_MOD_SHIFT)) }
                } else { core.platform_native_watch_toplevels(false) }
            }
        }
    }
}
