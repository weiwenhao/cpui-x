#!target darwin

import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// A window that closes gives back the memory of its interface and of its picture.

type malloc_statistics_t = struct {
    u32 blocks_in_use
    u64 size_in_use
    u64 max_size_in_use
    u64 size_allocated
}

#linkid malloc_zone_statistics
fn zone_statistics(anyptr zone, ptr<malloc_statistics_t> out)

fn kb_in_use():int {
    var s = malloc_statistics_t{}
    zone_statistics(0 as anyptr, &s)
    return s.size_in_use as int / 1024
}

type memory_test_t = struct {
    bool open
    bool close
}

fn memory_test_t.ui(*self, ptr<core.ui_core_t> ui) {
    if ui.window().same(core.window_main()) {
        if self.open { ui.open_window(core.window_named('second'), core.options_new('Second').size(800.0, 600.0)) }
        self.open = false
        return
    }
    if self.close { ui.close_window() }
    self.close = false
    ui.column().children(fn(ptr<core.ui_core_t> ui) {
        for i in 0..20 {
            var mark = ui.text_mark()
            ui.write_str('row 窗口 ')
            ui.write_int(i)
            ui.text_written(mark).show()
        }
        ui.button('Close').show()
    })
}

fn draw(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    (state as ptr<memory_test_t>).ui(ui)
}

fn turns(ptr<core.app_windows_t> windows, ptr<f64> now) {
    for i in 0..3 {
        for j in 0..windows.views.len() { windows.views[j].ask_redraw() }
        windows.turn(*now)
        *now += 0.016
    }
}

fn windows_opened(ptr<core.app_windows_t> windows, ptr<memory_test_t> state, ptr<f64> now, int times) {
    for i in 0..times {
        state.open = true
        turns(windows, now)
        tk.check(windows.views.len() == 2, 'the second window opens')
        state.close = true
        turns(windows, now)
        tk.check(windows.views.len() == 1, 'the second window closes')
    }
}

fn main() {
    var state = ac.new(memory_test_t{})
    var app = core.app_runner_app_new(state as anyptr, draw as core.app_runner_ui_fn_t)
    var windows = core.app_windows_new(core.options_new('Main').size(300.0, 200.0), app, true, false)
    var now = 1.0
    windows.resumed()

    // What is made once, and the caches.
    windows_opened(&windows, state, &now, 5)
    var before = kb_in_use()
    windows_opened(&windows, state, &now, 10)
    var grown = kb_in_use() - before
    tk.check(grown < 512, tk.cat('10 windows give back what they took, kB: ', tk.itoa(grown)))
    tk.report('window_memory')
}
