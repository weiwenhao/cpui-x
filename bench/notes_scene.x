mod bench

import cpui.core as core
import cpui.render as render

// Port of cpui-bench's Notes app (`tools/cpui-bench/src/main.rs::Notes`): a multiline input of
// 10,000 lines in column().p(24). The scroll fields are read back from the context after each
// build for the report.

pub type bench_notes_state_t:core.app_t = struct {
    string text
    render.rect_t input
    f64 now
    bool is_apple
    int ui_calls
    f32 last_scroll
    int first_line
    int visible_lines
    int total_lines
}

pub fn bench_notes_state_new():bench_notes_state_t {
    return bench_notes_state_t{
        text: bench_notes_text(BENCH_NOTE_LINES),
        input: render.rect_t{},
        now: 0.0,
        is_apple: false,
        ui_calls: 0,
        last_scroll: 0.0 as f32,
        first_line: 0,
        visible_lines: BENCH_NOTE_TEXTAREA_LINES,
        total_lines: BENCH_NOTE_LINES,
    }
}

pub fn bench_notes_state_deinit(ptr<bench_notes_state_t> s):void {
    s.text.deinit()
}

pub fn bench_notes_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    ui.column().p(24.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var r = ui.textarea(&self.text).multiline(BENCH_NOTE_TEXTAREA_LINES).response()
        self.input = r.rect()
        var scroll = ui.ctx.scroll_state_of(r.id)
        self.last_scroll = scroll.offset
        var advance = ui.theme.font_size * (1.5 as f32)
        if advance > (0.0 as f32) { self.first_line = (scroll.offset / advance) as int }
    })
}

pub fn bench_notes_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_notes_state_t>
    s.ui(ui)
}
