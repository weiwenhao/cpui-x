import cpui.src.core

// A list of 100,000 rows. Only the rows in view are made, so it scrolls as fast as a short one.

pub type rows_t:core.app_t = struct {}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.list(100000).row_height(32.0).fill().show(fn(ptr<core.ui_core_t> ui, int i) {
        ui.row().w_fill().h_fill().px(16.0).gap(12.0).items_center().children(fn(ptr<core.ui_core_t> ui) {
            var number = ui.text_mark()
            ui.write_int(i + 1)
            ui.text_written(number).muted().mono().w(core.sizing_fixed(64.0)).show()
            ui.text('A row of the list').show()
        })
    })
}

fn main() {
    var app = rows_t{}
    core.app_run(core.options_new('List').size(420.0, 560.0), core.app_runner_app_for(&app))
}
