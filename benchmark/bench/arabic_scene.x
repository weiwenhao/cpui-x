mod bench

import cpui.src.core

// cpui-bench Arabic app: heading + three alternating Arabic/Hebrew paragraphs
// at column p24 gap14. Rendered through FontSystem + text_system_draw so the
// script-aware shaper sees the full Arabic/Hebrew strings from benchmark/bench/data.x.

pub type bench_arabic_state_t:core.app_t = struct {
    int ui_calls
}

pub fn bench_arabic_state_new():bench_arabic_state_t {
    return bench_arabic_state_t{ui_calls: 0}
}

pub fn bench_arabic_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    ui.column().w_fill().p(24.0 as f32).gap(14.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading(bench_arabic_heading()).show()
        var i = 0
        for i < 3 {
            var paragraph = bench_arabic_paragraph()
            ui.text(paragraph).show()
            paragraph.deinit()
            var hebrew = bench_arabic_hebrew()
            ui.text(hebrew).muted().show()
            hebrew.deinit()
            i += 1
        }
    })
}

pub fn bench_arabic_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_arabic_state_t>
    s.ui(ui)
}
