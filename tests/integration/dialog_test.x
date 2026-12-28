import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/dialog.rs: file dialogs: requests leave in the frame output, results return
// in a later frame's input.

type page_t:core.app_t = struct {
    r.rect_t open
    vec<string> opened
    int other
    // How the dialogs that chose nothing closed (FILE_DIALOG_OUTCOME_*).
    vec<int> empty
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var open = ui.button('打开').response()
    self.open = open.rect()
    if open.clicked {
        var extensions = vec<string>.alloc(&ac.heap, '', 0)
        extensions.push('txt')
        var dialog = core.file_dialog_open_files().with_filter('文本', extensions)
        ui.show_file_dialog('open', dialog)
    }
    var paths = ui.file_dialog_result('open')
    if paths[0] {
        var i = 0
        for i < paths[1].len() {
            self.opened.push(paths[1][i])
            i += 1
        }
    }
    var outcome = ui.file_dialog_outcome('open')
    if outcome.kind == core.FILE_DIALOG_OUTCOME_CANCELLED || outcome.kind == core.FILE_DIALOG_OUTCOME_UNAVAILABLE {
        self.empty.push(outcome.kind)
    }
    if ui.file_dialog_result('save')[0] { self.other += 1 }
}

fn same_paths(vec<string> a, vec<string> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn a_click_requests_the_dialog_once_and_the_result_comes_back_by_key() {
    var app = page_t{opened: vec<string>.alloc(&ac.heap, '', 0), empty: vec<int>.alloc(&ac.heap, 0, 0)}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    var x = app.open.x + 4.0
    var y = app.open.y + 4.0
    tk.check(!h.press_at(x, y).has_file_dialog, 'file dialog: not on the press')
    var output = h.release_at(x, y)
    tk.check(output.has_file_dialog, 'file dialog: asked for on the click')
    var id = output.file_dialog_id
    var dialog = output.file_dialog
    tk.check(dialog.kind == core.FILE_DIALOG_OPEN_FILES, 'file dialog: open files')
    tk.check(dialog.filters.len() == 1 && dialog.filters[0].extensions.len() == 1 && dialog.filters[0].extensions[0] == 'txt', 'file dialog: the filter')
    // Linux dialogs have no titles of their own.
    var linux = core.file_dialog_linux_like()
    tk.check(dialog.has_title == linux && (!linux || dialog.title == 'Open File'), 'file dialog: the title')
    tk.check(!h.frame().has_file_dialog, 'file dialog: asked for once')

    var paths = vec<string>.alloc(&ac.heap, '', 0)
    paths.push('/a.txt')
    paths.push('/b.txt')
    var input = h.input()
    input.has_file_dialog = true
    input.file_dialog_id = id
    input.file_dialog_paths = paths
    h.frame()
    h.frame()
    tk.check(same_paths(app.opened, paths), 'file dialog: the result goes only to the same key, and only once')
    tk.check(app.other == 0, 'file dialog: not to another key')

    // A cancel comes with no paths, and a dialog the system could not show apart.
    input = h.input()
    input.has_file_dialog = true
    input.file_dialog_id = id
    input.file_dialog_paths = vec<string>.alloc(&ac.heap, '', 0)
    h.frame()
    input = h.input()
    input.has_file_dialog_unavailable = true
    input.file_dialog_unavailable = id
    h.frame()
    tk.check(app.empty.len() == 2 && app.empty[0] == core.FILE_DIALOG_OUTCOME_CANCELLED && app.empty[1] == core.FILE_DIALOG_OUTCOME_UNAVAILABLE, 'file dialog: cancelled, then unavailable')
    tk.check(same_paths(app.opened, paths), 'file dialog: nothing more opened')
}

fn main() {
    a_click_requests_the_dialog_once_and_the_result_comes_back_by_key()
    tk.report('it_dialog')
}
