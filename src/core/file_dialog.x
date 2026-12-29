mod core

import allocator as ac

// Port of crates/cpui/src/file_dialog.rs: dialog description values,
// builders, the Linux-only default title rule, the stable dialog id and the
// pure result/outcome matching done by Ui::file_dialog_outcome.
//
// Native dialog presentation is a platform hook and remains out of scope.

pub const FILE_DIALOG_OPEN_FILE = 0
pub const FILE_DIALOG_OPEN_FILES = 1
pub const FILE_DIALOG_OPEN_FOLDER = 2
pub const FILE_DIALOG_SAVE_FILE = 3

pub const FILE_DIALOG_OUTCOME_NONE = 0
pub const FILE_DIALOG_OUTCOME_CHOSEN = 1
pub const FILE_DIALOG_OUTCOME_CANCELLED = 2
pub const FILE_DIALOG_OUTCOME_UNAVAILABLE = 3

pub type file_filter_t = struct {
    string name
    vec<string> extensions
}

fn file_filter_t.deinit(*self):void {
    self.name.deinit()
    for i in 0..self.extensions.len() { self.extensions[i].deinit() }
    self.extensions.deinit()
}

pub fn file_filter_new(string name):file_filter_t {
    return file_filter_t{name: name, extensions: vec<string>.alloc(&ac.heap, '', 0)}
}

pub type file_dialog_t = struct {
    int kind
    bool has_title
    string title
    bool has_directory
    string directory
    bool has_file_name
    string file_name
    vec<file_filter_t> filters
}

fn file_dialog_new(int kind):file_dialog_t {
    return file_dialog_t{
        kind: kind,
        filters: vec<file_filter_t>.alloc(&ac.heap, file_filter_t{}, 0),
    }
}

pub fn file_dialog_open_file():file_dialog_t { return file_dialog_new(FILE_DIALOG_OPEN_FILE) }
pub fn file_dialog_open_files():file_dialog_t { return file_dialog_new(FILE_DIALOG_OPEN_FILES) }
pub fn file_dialog_open_folder():file_dialog_t { return file_dialog_new(FILE_DIALOG_OPEN_FOLDER) }
pub fn file_dialog_save_file():file_dialog_t { return file_dialog_new(FILE_DIALOG_SAVE_FILE) }

// Rust: FileDialog::title(mut self, title). Nax refuses a method named like
// the `title` field, so the builders carry the `with_` prefix.
pub fn file_dialog_t.with_title(self, string title):file_dialog_t { var d = self; d.has_title = true; d.title = title; return d }

pub fn file_dialog_t.with_directory(self, string directory):file_dialog_t { var d = self; d.has_directory = true; d.directory = directory; return d }

pub fn file_dialog_t.with_file_name(self, string name):file_dialog_t { var d = self; d.has_file_name = true; d.file_name = name; return d }

// The dialog copies the name and the extensions, as Rust's does.
pub fn file_dialog_t.with_filter(self, string name, vec<string> extensions):file_dialog_t {
    var d = self
    var filter = file_filter_new(string.alloc(&ac.heap, name.ref(), name.len()))
    for i in 0..extensions.len() { filter.extensions.push(string.alloc(&ac.heap, extensions[i].ref(), extensions[i].len())) }
    d.filters.push(filter)
    return d
}

// Frees the filters; the title, the directory and the file's name stay the application's.
pub fn file_dialog_t.deinit(*self):void {
    for i in 0..self.filters.len() { self.filters[i].deinit() }
    self.filters.deinit()
}

// Rust cfg!(all(unix, not(any(target_vendor = "apple", target_os = "android"))))
// decides whether the locale supplies the title. This port takes that
// predicate as a parameter so both branches can be exercised.
pub fn file_dialog_default_title(file_dialog_t dialog, locale_t locale, bool linux_like):string {
    if dialog.has_title { return dialog.title }
    if !linux_like { return '' }
    if dialog.kind == FILE_DIALOG_OPEN_FOLDER { return locale.open_folder }
    if dialog.kind == FILE_DIALOG_SAVE_FILE { return locale.save_file }
    return locale.open_file
}

// What Ui::show_file_dialog leaves in Context: the keyed id and the dialog.
pub type file_dialog_pending_t = struct {
    bool has
    u64 id
    file_dialog_t dialog
}

pub fn file_dialog_pending_new(u64 id, file_dialog_t dialog, locale_t locale, bool linux_like):file_dialog_pending_t {
    var d = dialog
    if linux_like && !d.has_title {
        d.has_title = true
        d.title = file_dialog_default_title(dialog, locale, linux_like)
    }
    return file_dialog_pending_t{has: true, id: id, dialog: d}
}

// FxHasher seeding of Id::ROOT with ("file dialog", key), as Id::with does.
// A str hashes its bytes then 0xff separately.
fn file_dialog_hash_str(u64 id, string s):u64 {
    var h = id
    var n = s.len()
    var i = 0
    for i + 8 <= n {
        u64 word = 0
        for var j = 0; j < 8; j += 1 {
            word = word | ((s[i + j] as u64) << ((j * 8) as u64))
        }
        h = id_add(h, word)
        i += 8
    }
    for i < n {
        h = id_add(h, s[i] as u64)
        i += 1
    }
    return id_add(h, 255 as u64)
}

fn file_dialog_id_base():u64 {
    return file_dialog_hash_str(id_root(), 'file dialog')
}

pub fn file_dialog_id_str(string key):u64 {
    return file_dialog_hash_str(file_dialog_id_base(), key)
}

pub fn file_dialog_id_u64(u64 key):u64 {
    return id_add(file_dialog_id_base(), key)
}

// The two Ui::file_dialog_result inputs, flattened from Option fields.
pub type file_dialog_input_t = struct {
    bool has_unavailable
    u64 unavailable_id
    bool has_closed
    u64 closed_id
    vec<string> paths
}

pub type file_dialog_outcome_t = struct {
    int kind
    vec<string> paths
}

pub fn file_dialog_outcome_for(u64 id, file_dialog_input_t input):file_dialog_outcome_t {
    var empty = vec<string>.alloc(&ac.heap, '', 0)
    if input.has_unavailable && input.unavailable_id == id {
        return file_dialog_outcome_t{kind: FILE_DIALOG_OUTCOME_UNAVAILABLE, paths: empty}
    }
    if input.has_closed && input.closed_id == id {
        if input.paths.len() == 0 {
            return file_dialog_outcome_t{kind: FILE_DIALOG_OUTCOME_CANCELLED, paths: empty}
        }
        return file_dialog_outcome_t{kind: FILE_DIALOG_OUTCOME_CHOSEN, paths: input.paths}
    }
    return file_dialog_outcome_t{kind: FILE_DIALOG_OUTCOME_NONE, paths: empty}
}

// Ui::file_dialog_result: Some(paths) only for Chosen(paths).
pub fn file_dialog_result_for(u64 id, file_dialog_input_t input):(bool, vec<string>) {
    var o = file_dialog_outcome_for(id, input)
    if o.kind == FILE_DIALOG_OUTCOME_CHOSEN { return (true, o.paths) }
    return (false, o.paths)
}

// cfg!(all(unix, not(any(target_vendor = "apple", target_os = "android")))): Linux dialogs have no
// title of their own. Linux builds take the platform layer without a native backend.
pub fn file_dialog_linux_like():bool {
    var backend = platform_native_backend_name()
    return backend != 'appkit-dynamic' && backend != 'win32-user32'
}

// ---- impl Ui (file_dialog.rs) ----

// Ui::show_file_dialog: shows `dialog` after this frame; its outcome comes back by `key` in a
// later frame, through file_dialog_result or file_dialog_outcome. One dialog per window at a time. The dialog stays the
// application's, which may free it (file_dialog_t.deinit) once it closed.
pub fn ui_core_t.show_file_dialog(*self, string key, file_dialog_t dialog):void {
    self.ctx.window_state.file_dialog = file_dialog_pending_new(file_dialog_id_str(key), dialog, *self.locale, file_dialog_linux_like())
}

// Ui::file_dialog_outcome: how the dialog shown with `key` closed this frame
// (FILE_DIALOG_OUTCOME_*), with the chosen paths; FILE_DIALOG_OUTCOME_NONE until then.
pub fn ui_core_t.file_dialog_outcome(*self, string key):file_dialog_outcome_t {
    var input = &self.ctx.input
    // Most frames no dialog closed: nothing to match.
    if !input.has_file_dialog_unavailable && !input.has_file_dialog {
        return file_dialog_outcome_t{kind: FILE_DIALOG_OUTCOME_NONE}
    }
    var from = file_dialog_input_t{
        has_unavailable: input.has_file_dialog_unavailable,
        unavailable_id: input.file_dialog_unavailable,
        has_closed: input.has_file_dialog,
        closed_id: input.file_dialog_id,
        paths: input.file_dialog_paths,
    }
    return file_dialog_outcome_for(file_dialog_id_str(key), from)
}

// Ui::file_dialog_result: the paths chosen in the dialog shown with `key`, in the frame it closed
// with a choice. They last until another dialog closes: copy what is kept.
pub fn ui_core_t.file_dialog_result(*self, string key):(bool, vec<string>) {
    var outcome = self.file_dialog_outcome(key)
    return (outcome.kind == FILE_DIALOG_OUTCOME_CHOSEN, outcome.paths)
}
