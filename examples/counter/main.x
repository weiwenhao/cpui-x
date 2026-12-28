import cpui.core as core

// A window with a button that counts.

pub type counter_t:core.app_t = struct {
    int count
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().p(24.0).gap(14.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Counter').show()
        var label = ui.text_mark()
        ui.write_str('Clicked ')
        ui.write_int(self.count)
        if ui.button_written(label).primary().response().clicked { self.count += 1 }
    })
}

fn main() {
    var app = counter_t{}
    core.app_run(core.options_new('Counter').size(320.0, 200.0), core.app_runner_app_for(&app))
}
