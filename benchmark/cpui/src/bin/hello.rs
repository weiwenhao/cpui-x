//! The program of benchmark/hello.x.

use cpui::{App, Options, Ui};

struct Hello;

impl App for Hello {
    fn ui(&mut self, ui: &mut Ui<'_>) {
        ui.text("Hello");
    }
}

fn main() -> Result<(), cpui::Error> {
    cpui::run(Options::new("Hello").size(320.0, 240.0), Hello)
}
