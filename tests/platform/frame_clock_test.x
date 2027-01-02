import cpui.src.core
import cpui.src.testkit as tk

// An interface that asks for another frame with each one draws as often as the screen shows one, not as often as it can. Without a
// screen 60 a second.

type count_t:core.app_t = struct {
    int frames
}

pub fn count_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.frames += 1
    ui.text(tk.itoa(self.frames)).show()
    ui.request_repaint()
}

fn seconds():f64 { return core.monotonic_now_ns() as f64 / 1000000000.0 }

fn main() {
    var count = count_t{}
    var windows = core.app_windows_new(core.options_new('Frame clock').size(200.0, 100.0), core.app_runner_app_for(&count), true, true)
    windows.resumed()
    windows.redraw_all()
    var began = seconds()
    for seconds() - began < 1.0 {
        windows.turn(seconds())
        core.platform_native_wait_events(1)
    }
    // Screens go up to 240.
    tk.check(count.frames > 20 && count.frames < 250, tk.cat('frames in a second: ', tk.itoa(count.frames)))
    for windows.views.len() > 0 { windows.remove(0) }
    tk.report('frame_clock')
}
