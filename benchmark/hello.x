import cpui.src.core

// The smallest program with a window, the same as cpui/src/bin/hello.rs: how large it is.

type hello_t:core.app_t = struct {}

pub fn hello_t.ui(*self, ptr<core.ui_core_t> ui):void { ui.text('Hello').show() }

fn main() {
    var app = hello_t{}
    core.app_run(core.options_new('Hello').size(320.0, 240.0), core.app_runner_app_for(&app))
}
