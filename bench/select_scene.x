mod bench

import allocator as ac
import cpui.core as core
import cpui.render as render

// Port of cpui-bench's Choices app (`tools/cpui-bench/src/main.rs::Choices`): a select of
// 1,000 options, (i, "选项 {i}"), 240 wide in a column with 24 of padding.

pub type bench_select_state_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
    render.rect_t field
    int ui_calls
}

pub fn bench_select_state_new():bench_select_state_t {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    var i = 0
    for i < BENCH_CHOICE_COUNT {
        options.push(core.select_option(i, bench_choice_label(i)))
        i += 1
    }
    return bench_select_state_t{value: 0, options: options, field: render.rect_t{}, ui_calls: 0}
}

pub fn bench_select_state_deinit(ptr<bench_select_state_t> s):void {
    var i = 0
    for i < s.options.len() {
        var label = s.options[i].label
        label.deinit()
        i += 1
    }
    s.options.deinit()
}

pub fn bench_select_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    ui.column().p(24.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var field = ui.select_box(&self.value, self.options).w(core.sizing_fixed(BENCH_CHOICE_FIELD_WIDTH as f32))
        self.field = field.response().rect()
    })
}

pub fn bench_select_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_select_state_t>
    s.ui(ui)
}

// Whether the select's list is open, as assistive technology hears it: an expanded combo box.
pub fn bench_select_open(ptr<core.app_runner_t> runner):bool {
    var i = 0
    var n = runner.ui.ctx.access.len()
    for i < n {
        var a = &runner.ui.ctx.access[i]
        if a.role == core.ACCESS_ROLE_COMBO_BOX && a.has_expanded && a.expanded { return true }
        i += 1
    }
    return false
}
