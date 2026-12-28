import cpui.src.core
import libc

// A window of 800 x 600 points as an application opens it, the same as cpui/src/bin/window.rs: window.py measures how long
// it takes to be on the screen and what it holds then. ZH=1 has its texts in Chinese.

type hello_t:core.app_t = struct {
    bool zh
    int count
    bool agree
    string name
    int sent
}

fn hello_t.text(*self, string en, string zh):string {
    if self.zh { return zh }
    return en
}

pub fn hello_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().p(24.0).gap(14.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading(self.text('Hello, CPUI', '你好，CPUI')).show()
        ui.text(self.text('An immediate-mode UI framework rendered on the CPU: no GPU context, less resident memory.', '在 CPU 上渲染的即时模式界面库：不需要显卡，占用的内存更少。')).muted().show()
        ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            if ui.button(self.text('Click', '点击')).primary().clicked() { self.count += 1 }
            ui.checkbox_mut(&self.agree, self.text('Got it', '知道了')).show()
        })
        ui.row().w_fill().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.text_input(&self.name).placeholder(self.text('Type here; input methods work', '在这里输入，支持输入法')).show()
            if ui.button(self.text('Send', '发送')).clicked() { self.sent += 1 }
        })
        ui.text(self.text('Text: (not sent)', '文字：（还没有发送）')).muted().show()
    })
}

fn main() {
    var app = hello_t{name: '', zh: libc.getenv('ZH'.to_cstr()) as anyptr != null}
    core.app_run(core.options_new('Hello CPUI').size(800.0, 600.0), core.app_runner_app_for(&app))
}
