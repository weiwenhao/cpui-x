mod bench

import cpui.core as core
import cpui.render as render

// Port of cpui-bench's List app (`tools/cpui-bench/src/main.rs::List`):
//   header row "100000 行"
//   ui.list(100_000).row_height(28).fill().show(|ui, i| {
//       alternating row bg (0xf6f8fa vs theme.background),
//       muted row number (i + 1), row text, spacer,
//       custom_area(0, Fixed(60), Fixed(10)).revision(i as u64)
//   })
//   App::paint draws frame.rounded(rect, 3.0, Color::hex(0x3574f0)).

pub type bench_list_state_t:core.app_paint_t = struct {
    f32 last_offset
    int first_row
    int end_row
    int ui_calls
    int paint_calls
}

pub fn bench_list_state_new(f32 viewport_height):bench_list_state_t {
    return bench_list_state_t{}
}

pub fn bench_list_state_deinit(ptr<bench_list_state_t> s):void {
}

fn bench_list_row(ptr<core.ui_core_t> ui, int i):void {
    var bg = ui.theme.background
    if i % 2 == 1 { bg = render.color_hex(0xf6f8fa) }
    var row_idx = i
    var row_ptr = &row_idx
    ui.row().fill().px(16.0 as f32).gap(12.0 as f32).bg(bg).children(fn(ptr<core.ui_core_t> ui) {
        var idx = *row_ptr
        var number = ui.text_mark()
        ui.write_int(idx + 1)
        ui.text_written(number).muted().show()
        var line = ui.text_mark()
        ui.write_str('第 ')
        ui.write_int(idx + 1)
        ui.write_str(' 行：CPU 合成，只画看得见的部分')
        ui.text_written(line).show()
        ui.spacer()
        ui.custom_area(0 as u32, core.sizing_fixed(60.0 as f32), core.sizing_fixed(10.0 as f32)).revision(idx as u64).show()
    })
}

pub fn bench_list_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    ui.row().w_fill().px(16.0 as f32).py(10.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading(bench_list_heading()).show()
    })
    var out = ui.list(BENCH_LIST_ROWS).row_height(BENCH_LIST_ROW_HEIGHT as f32).fill().show(fn(ptr<core.ui_core_t> ui, int i) {
        bench_list_row(ui, i)
    })
    self.last_offset = out.offset
    self.first_row = out.first_row
    self.end_row = out.end_row
}

pub fn bench_list_state_t.paint(*self, u32 tag, ptr<render.frame_t> frame, render.rect_t rect):void {
    self.paint_calls += 1
    frame.rounded(rect, 3.0 as f32, render.color_hex(0x3574f0))
}

pub fn bench_list_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_list_state_t>
    s.ui(ui)
}
