import cpui.core as core
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn strings2(string a, string b):vec<string> {
    var v = vec<string>.alloc(&ac.heap, '', 2)
    v[0] = a
    v[1] = b
    return v
}

fn paths1(string a):vec<string> {
    var v = vec<string>.alloc(&ac.heap, '', 1)
    v[0] = a
    return v
}

fn main() {
    // Dialog kinds / constructors.
    check(core.file_dialog_open_file().kind == core.FILE_DIALOG_OPEN_FILE, 'open_file kind')
    check(core.file_dialog_open_files().kind == core.FILE_DIALOG_OPEN_FILES, 'open_files kind')
    check(core.file_dialog_open_folder().kind == core.FILE_DIALOG_OPEN_FOLDER, 'open_folder kind')
    check(core.file_dialog_save_file().kind == core.FILE_DIALOG_SAVE_FILE, 'save_file kind')
    var d = core.file_dialog_open_files()
    check(!d.has_title && !d.has_directory && !d.has_file_name && d.filters.len() == 0, 'new dialog empty options')

    // Builders (with_ names due to Nax field/method name clash).
    var exts = strings2('png', 'jpg')
    var docs = paths1('pdf')
    var d2 = d.with_title('Choose images').with_directory('/tmp').with_file_name('Untitled.txt').with_filter('Images', exts).with_filter('Documents', docs)
    check(d2.has_title && d2.title == 'Choose images', 'title builder')
    check(d2.has_directory && d2.directory == '/tmp', 'directory builder')
    check(d2.has_file_name && d2.file_name == 'Untitled.txt', 'file_name builder')
    check(d2.filters.len() == 2, 'two filters')
    check(d2.filters[0].name == 'Images' && d2.filters[0].extensions.len() == 2, 'filter 0 name/extensions')
    check(d2.filters[0].extensions[0] == 'png' && d2.filters[0].extensions[1] == 'jpg', 'filter 0 extension values')
    check(d2.filters[1].name == 'Documents' && d2.filters[1].extensions[0] == 'pdf', 'filter 1 values')
    check(!d.has_title && d.filters.len() == 0, 'builders copy dialog, original unchanged')

    // Linux-like locale title default; non-Linux leaves it unset.
    var en = core.locale_en()
    check(core.file_dialog_default_title(core.file_dialog_open_file(), en, true) == en.open_file, 'linux open_file default title')
    check(core.file_dialog_default_title(core.file_dialog_save_file(), en, true) == en.save_file, 'linux save_file default title')
    check(core.file_dialog_default_title(core.file_dialog_open_folder(), en, true) == en.open_folder, 'linux open_folder default title')
    check(core.file_dialog_default_title(core.file_dialog_open_files(), en, true) == en.open_file, 'linux open_files uses open title')
    check(core.file_dialog_default_title(d2, en, true) == 'Choose images', 'explicit title not replaced')
    check(core.file_dialog_default_title(core.file_dialog_open_file(), en, false) == '', 'non-linux no default title')
    var zh = core.locale_zh_cn()
    check(core.file_dialog_default_title(core.file_dialog_save_file(), zh, true) == zh.save_file, 'locale supplies localized title')

    // Pending request built by show_file_dialog.
    var p = core.file_dialog_pending_new(42 as u64, core.file_dialog_open_folder(), en, true)
    check(p.has && p.id == 42 as u64, 'pending id/has')
    check(p.dialog.has_title && p.dialog.title == en.open_folder, 'pending resolves linux title')
    var pn = core.file_dialog_pending_new(43 as u64, core.file_dialog_open_folder(), en, false)
    check(pn.has && !pn.dialog.has_title, 'pending keeps title unset off linux')
    var pt = core.file_dialog_pending_new(44 as u64, core.file_dialog_open_file().with_title('Mine'), en, true)
    check(pt.dialog.title == 'Mine', 'pending keeps explicit title')

    // Stable ids derived from Id::ROOT.with(("file dialog", key)).
    var a = core.file_dialog_id_str('open')
    var b = core.file_dialog_id_str('photos')
    check(a == core.file_dialog_id_str('open'), 'same key same id')
    check(a != b && a != core.file_dialog_id_str('open '), 'different keys different ids')
    check(core.file_dialog_id_u64(1 as u64) != core.file_dialog_id_u64(2 as u64), 'u64 keys differ')
    check(core.file_dialog_id_u64(1 as u64) != a, 'u64 and str keys differ')
    check(a != core.id_root(), 'dialog id not root')

    // Outcome matching: Unavailable first, then closed matching id.
    var id = core.file_dialog_id_str('open')
    var other = core.file_dialog_id_str('other')
    var chosen_paths = paths1('/tmp/a.txt')
    var inp = core.file_dialog_input_t{has_closed: true, closed_id: id, paths: chosen_paths}
    var oc = core.file_dialog_outcome_for(id, inp)
    check(oc.kind == core.FILE_DIALOG_OUTCOME_CHOSEN && oc.paths.len() == 1 && oc.paths[0] == '/tmp/a.txt', 'chosen outcome')
    var res = core.file_dialog_result_for(id, inp)
    check(res[0] && res[1].len() == 1, 'result bool + paths for chosen')
    check(core.file_dialog_outcome_for(other, inp).kind == core.FILE_DIALOG_OUTCOME_NONE, 'wrong id none')
    var cancelled = core.file_dialog_input_t{has_closed: true, closed_id: id}
    check(core.file_dialog_outcome_for(id, cancelled).kind == core.FILE_DIALOG_OUTCOME_CANCELLED, 'closed with empty paths cancelled')
    var cres = core.file_dialog_result_for(id, cancelled)
    check(!cres[0], 'result false for cancelled')
    var unavailable = core.file_dialog_input_t{has_unavailable: true, unavailable_id: id, has_closed: true, closed_id: id, paths: chosen_paths}
    check(core.file_dialog_outcome_for(id, unavailable).kind == core.FILE_DIALOG_OUTCOME_UNAVAILABLE, 'unavailable takes precedence')
    var unother = core.file_dialog_input_t{has_unavailable: true, unavailable_id: other}
    check(core.file_dialog_outcome_for(id, unother).kind == core.FILE_DIALOG_OUTCOME_NONE, 'unavailable other id none')
    var empty_in = core.file_dialog_input_t{}
    check(core.file_dialog_outcome_for(id, empty_in).kind == core.FILE_DIALOG_OUTCOME_NONE, 'no result none')

    println('file_dialog tests:', g_pass, 'passed,', g_fail, 'failed')
}
