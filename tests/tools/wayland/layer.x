import cpui.src.core
import cpui.src.render
import libc

// For scripts/test-wayland.sh: a window over all others. It leaves when it loses the keyboard and comes back larger; Space moves
// it, makes it larger and has it give the keyboard back and get it again; a click at its left edge ends the program. Says what comes.

core.platform_native_handle_t window = core.platform_native_handle_t{}

fn draw():void {
    var size = core.platform_native_window_rect(window)
    var to = core.platform_native_present_begin(window, size.width, size.height)
    if !to.ok { return }
    var count = to.stride * (size.height as int)
    for i in 0..count { *((to.base as int + i * 4) as anyptr as ptr<u32>) = 0x80400000 }
    core.platform_native_present_damage(window, 0, 0, size.width, size.height)
    core.platform_native_present_end(window, to.index)
}

fn main() {
    core.platform_native_set_app_id('cpui-layer')
    window = core.platform_native_window_create_styled(200, 100, false, false, false).handle
    core.platform_native_window_set_transparent(window, true)
    core.platform_native_window_set_always_on_top(window, true)
    core.platform_native_window_set_position(window, core.PLATFORM_CENTERED, 40)
    [core.platform_native_blur_t; core.PLATFORM_NATIVE_BLURS] blur = []
    blur[0] = core.platform_native_blur_t{area: render.rect_new(0.0, 0.0, 200.0, 100.0), radius: 8.0}
    core.platform_native_window_set_blur(window, &blur, 1)
    core.platform_native_window_show_focused(window, true)
    [i32; 2] ends = []
    libc.pipe(&ends[0] as anyptr)
    libc.write(ends[1], 'x'.ref(), 1)
    core.platform_native_watch_fd(ends[0])
    var woken = false
    for true {
        core.platform_native_wait_events(5000)
        core.platform_native_pump()
        if core.platform_native_events_pending() == 0 && !woken {
            woken = true
            println('woken')
            core.platform_native_watch_fd(-1)
        }
        for true {
            var ev = core.platform_native_poll_event()
            if ev.kind == core.PLATFORM_NATIVE_EVENT_NONE { break }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_PAINT { draw() }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_FOCUS { println('focus') }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_BLUR {
                println('blur')
                core.platform_native_window_hide(window)
                core.platform_native_window_resize(window, 200, 150)
                core.platform_native_window_show_focused(window, true)
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_SHORTCUT {
                core.platform_native_window_resize(window, 200, 180)
                core.platform_native_window_set_position(window, 10, 20)
                draw()
                core.platform_native_window_show_focused(window, false)
                core.platform_native_window_show_focused(window, true)
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN {
                println('click', ev.a, ev.b)
                if ev.a == 0 { return }
            }
        }
    }
}
