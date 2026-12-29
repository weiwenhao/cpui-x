import allocator as ac
import cpui.src.core
import libc

// For scripts/test-wayland.sh: shows file dialogs one after the other, and says how each closed and what the desktop is like. With LAYER
// in the environment the window is over all others.

type dialogs_t:core.app_t = struct {
    int shown
    f32 text
}

fn extensions(string a, string b):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push(a)
    out.push(b)
    return out
}

fn dialog_at(int i):core.file_dialog_t {
    if i == 1 { return core.file_dialog_open_files().with_title('图 b').with_directory('/tmp/图').with_filter('Pictures', extensions('png', 'jp2')) }
    if i == 2 { return core.file_dialog_open_folder().with_title('folder') }
    if i == 3 { return core.file_dialog_save_file().with_file_name('a.txt') }
    return core.file_dialog_open_file().with_title('fail')
}

pub fn dialogs_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var outcome = ui.file_dialog_outcome('dialog')
    if outcome.kind != core.FILE_DIALOG_OUTCOME_NONE {
        println('dialog', self.shown, 'outcome', outcome.kind, 'paths', outcome.paths.len())
        for i in 0..outcome.paths.len() { println('path', outcome.paths[i]) }
    }
    var settings = &ui.ctx.settings
    if settings.system_text_scale != self.text {
        self.text = settings.system_text_scale
        println('dark', settings.system_dark, 'text', self.text)
    }
    if self.shown == 0 || (outcome.kind != core.FILE_DIALOG_OUTCOME_NONE && self.shown < 4) {
        self.shown += 1
        ui.show_file_dialog('dialog', dialog_at(self.shown))
    }
    ui.text('Dialogs').show()
}

fn main() {
    var app = dialogs_t{}
    var layer = libc.getenv('LAYER'.to_cstr()) as anyptr != null
    core.app_run(core.options_new('Dialogs').size(320.0, 240.0).with_decorations(!layer).with_always_on_top(layer), core.app_runner_app_for(&app))
}
