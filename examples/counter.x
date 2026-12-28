import cpui.src.core

// A window with a button that counts and a text input.

type counter_t:core.app_t = struct {
    int count
    string name
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(24.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Counter').show()
        if ui.button('Click').primary().clicked() { self.count += 1 }
        ui.text_input(&self.name).placeholder('Name').show()
        ui.progress(self.count as f64 / 10.0).w(core.sizing_fixed(200.0)).show()
    })
}

fn main() {
    var app = counter_t{name: ''}
    core.app_run(core.options_new('Counter').size(320.0, 240.0), core.app_runner_app_for(&app))
}
