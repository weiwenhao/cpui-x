//! The window of benchmark/window.x.

use cpui::{App, Options, Ui};

#[derive(Default)]
struct Hello {
    zh: bool,
    count: u32,
    agree: bool,
    name: String,
    sent: u32,
}

impl App for Hello {
    fn ui(&mut self, ui: &mut Ui<'_>) {
        let zh = self.zh;
        let text = move |en: &'static str, other: &'static str| if zh { other } else { en };
        ui.column().w_fill().p(24).gap(14).children(|ui| {
            ui.heading(text("Hello, CPUI", "你好，CPUI"));
            ui.text(text("An immediate-mode UI framework rendered on the CPU: no GPU context, less resident memory.", "在 CPU 上渲染的即时模式界面库：不需要显卡，占用的内存更少。")).muted();
            ui.row().gap(8).children(|ui| {
                if ui.button(text("Click", "点击")).primary().clicked() {
                    self.count += 1;
                }
                ui.checkbox(&mut self.agree, text("Got it", "知道了"));
            });
            ui.row().w_fill().gap(8).children(|ui| {
                ui.text_input(&mut self.name).placeholder(text("Type here; input methods work", "在这里输入，支持输入法"));
                if ui.button(text("Send", "发送")).clicked() {
                    self.sent += 1;
                }
            });
            ui.text(text("Text: (not sent)", "文字：（还没有发送）")).muted();
        });
    }
}

fn main() -> Result<(), cpui::Error> {
    cpui::run(Options::new("Hello CPUI").size(800.0, 600.0), Hello { zh: std::env::var_os("ZH").is_some(), ..Hello::default() })
}
