mod bench

import cpui.core as core
import cpui.render as render

// Port of cpui-bench's Hello app (the same widget tree as main.rs::Hello) onto
// the current cpui-x Ui: column.p(24).gap(14), heading, muted body, row with
// primary button + other button + checkbox, row w(420) with text_input +
// send button, muted content text. The state mirrors Hello's fields and is
// driven by bench_runner for the idle, hover, typing and full-redraw scenes.

pub type bench_hello_state_t:core.app_t = struct {
    int count
    bool agree
    int heading_node
    render.rect_t button0
    render.rect_t button1
    string name
    render.rect_t input
    f64 now
    bool is_apple
    int ui_calls
}

pub fn bench_hello_state_new():bench_hello_state_t {
    var s = bench_hello_state_t{}
    s.name = ''
    s.is_apple = true
    return s
}

pub fn bench_hello_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    ui.column().w_fill().p(24.0 as f32).gap(14.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading(bench_hello_heading()).show()
        self.heading_node = ui.tree.nodes.len() - 1
        ui.text(bench_hello_body()).muted().show()

        ui.row().gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            // ui.button(format_args!("点击 {}", self.count)).primary()
            var label = ui.text_mark()
            ui.write_str('点击 ')
            ui.write_int(self.count)
            var r = ui.button_written(label).primary().response()
            self.button0 = r.rect()
            if r.clicked { self.count += 1 }
            self.button1 = ui.button(bench_hello_other_button()).response().rect()
            ui.checkbox_mut(&self.agree, bench_hello_agree_label()).show()
        })

        ui.row().w_px(420.0 as f32).gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            var input = ui.text_input(&self.name).placeholder(bench_hello_placeholder())
            self.input = input.response().rect()
            ui.button(bench_hello_send_label()).show()
        })

        // ui.text(format_args!("内容：{}", self.name)).muted()
        var content = ui.text_mark()
        ui.write_str('内容：')
        ui.write_str(self.name)
        ui.text_written(content).muted().show()
    })
}

pub fn bench_hello_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_hello_state_t>
    s.ui(ui)
}
