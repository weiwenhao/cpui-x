mod core

// Phase 6 adapter: localized strings for built-in ui_core widgets and the
// revision watcher a window uses to follow installed translations.
//
// i18n_ui_t owns an installed i18n_catalog_t, registers one watcher id
// and resolves the framework Locale. Widget helpers push the translated text
// into ui_core's string arena and return the normal widget builder (button /
// checkbox / switch / text / heading / title), so the rest of the Ui API is
// unchanged. With no installed translations, lookup returns the message id.

pub type i18n_ui_t = struct {
    i18n_catalog_t catalog
    u64 watcher_id
    bool has_locale
    locale_t locale_value
}

// Installs `translations`, registers `watcher_id`, and syncs it immediately.
pub fn i18n_ui_new(translations_t tr, vec<string> preferred, u64 watcher_id):i18n_ui_t {
    var st = i18n_ui_t{}
    st.catalog = tr.install(preferred)
    st.catalog.hold()
    st.watcher_id = watcher_id
    st.catalog.watch(watcher_id)
    var r = st.catalog.sync_watcher(watcher_id)
    if r.has_locale {
        st.has_locale = true
        st.locale_value = r.locale
    }
    return st
}

// Lets go of the translations, which stay installed until others are.
pub fn i18n_ui_t.deinit(*self):void {
    self.catalog.release()
    self.catalog.watchers.deinit()
}

// Syncs the window watcher with the catalog revision; returns whether the
// revision moved and the new framework locale.
pub fn i18n_ui_t.sync(*self):i18n_locale_since_t {
    var r = self.catalog.sync_watcher(self.watcher_id)
    if r.has_locale {
        self.has_locale = true
        self.locale_value = r.locale
    }
    return r
}

// Switches the catalog language and syncs this window; returns whether the
// language matched. Revision changes only on an actual language change.
pub fn i18n_ui_t.set_language(*self, string tag):bool {
    var ok = self.catalog.set_language(tag)
    self.sync()
    return ok
}

pub fn i18n_ui_t.language(self):string {
    return self.catalog.language()
}

pub fn i18n_ui_t.languages(self):vec<string> {
    return self.catalog.languages()
}

// Current framework Locale (built-in locale_for_language or explicit override,
// English default).
pub fn i18n_ui_t.locale(self):locale_t {
    if self.has_locale { return self.locale_value }
    var loc = self.catalog.current_locale()
    if loc.some { return loc.locale }
    return locale_en()
}

// The message `id`, here and in text_args: a new text for the caller to free, or `id` itself if it
// is found nowhere.
pub fn i18n_ui_t.text(self, string id):string {
    return self.catalog.lookup_text(id)
}

pub fn i18n_ui_t.text_args(self, string id, vec<i18n_arg_t> args):string {
    return self.catalog.lookup(id, args)
}

// Frees a text looked up for `id`; a message found nowhere is `id` itself, the caller's.
fn i18n_ui_text_free(string text, string id):void {
    if text.ref() != id.ref() { text.deinit() }
}

// Pushes the translated message into ui's string arena for any widget whose
// builder accepts a string.
pub fn i18n_ui_t.i18n_ui_push_text(*self, ptr<ui_core_t> ui, string id):ui_core_range_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).push_text(text)
}

// ---- Built-in widget wrappers (translated string by message id) ----

pub fn i18n_ui_t.i18n_ui_button(*self, ptr<ui_core_t> ui, string id):ui_core_button_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).button(text)
}

pub fn i18n_ui_t.i18n_ui_button_args(*self, ptr<ui_core_t> ui, string id, vec<i18n_arg_t> args):ui_core_button_t {
    var text = self.catalog.lookup(id, args)
    defer i18n_ui_text_free(text, id)
    return (*ui).button(text)
}

pub fn i18n_ui_t.i18n_ui_checkbox(*self, ptr<ui_core_t> ui, bool checked, string id):ui_core_checkbox_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).checkbox(checked, text)
}

pub fn i18n_ui_t.i18n_ui_switch(*self, ptr<ui_core_t> ui, bool on, string id):ui_core_switch_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).switch(on, text)
}

pub fn i18n_ui_t.i18n_ui_text(*self, ptr<ui_core_t> ui, string id):ui_core_text_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).text(text)
}

pub fn i18n_ui_t.i18n_ui_text_args(*self, ptr<ui_core_t> ui, string id, vec<i18n_arg_t> args):ui_core_text_t {
    var text = self.catalog.lookup(id, args)
    defer i18n_ui_text_free(text, id)
    return (*ui).text(text)
}

pub fn i18n_ui_t.i18n_ui_heading(*self, ptr<ui_core_t> ui, string id):ui_core_text_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).heading(text)
}

pub fn i18n_ui_t.i18n_ui_title(*self, ptr<ui_core_t> ui, string id):ui_core_text_t {
    var text = self.text(id)
    defer i18n_ui_text_free(text, id)
    return (*ui).title(text)
}

// ---- Framework Locale strings (built-in widget label helpers) ----

pub fn i18n_ui_t.i18n_ui_ok(self):string { var l = self.locale(); return l.ok }
pub fn i18n_ui_t.i18n_ui_cancel(self):string { var l = self.locale(); return l.cancel }
pub fn i18n_ui_t.i18n_ui_close(self):string { var l = self.locale(); return l.close }
pub fn i18n_ui_t.i18n_ui_clear(self):string { var l = self.locale(); return l.clear }
pub fn i18n_ui_t.i18n_ui_search(self):string { var l = self.locale(); return l.search }
pub fn i18n_ui_t.i18n_ui_no_results(self):string { var l = self.locale(); return l.no_results }
pub fn i18n_ui_t.i18n_ui_copy(self):string { var l = self.locale(); return l.copy }
pub fn i18n_ui_t.i18n_ui_cut(self):string { var l = self.locale(); return l.cut }
pub fn i18n_ui_t.i18n_ui_paste(self):string { var l = self.locale(); return l.paste }
pub fn i18n_ui_t.i18n_ui_select_all(self):string { var l = self.locale(); return l.select_all }

// ---- Built-in framework Locale label widgets ----

pub fn i18n_ui_t.i18n_ui_ok_button(*self, ptr<ui_core_t> ui):ui_core_button_t {
    return (*ui).button(self.i18n_ui_ok())
}
pub fn i18n_ui_t.i18n_ui_cancel_button(*self, ptr<ui_core_t> ui):ui_core_button_t {
    return (*ui).button(self.i18n_ui_cancel())
}
pub fn i18n_ui_t.i18n_ui_close_button(*self, ptr<ui_core_t> ui):ui_core_button_t {
    return (*ui).button(self.i18n_ui_close())
}
pub fn i18n_ui_t.i18n_ui_clear_button(*self, ptr<ui_core_t> ui):ui_core_button_t {
    return (*ui).button(self.i18n_ui_clear())
}
pub fn i18n_ui_t.i18n_ui_search_button(*self, ptr<ui_core_t> ui):ui_core_button_t {
    return (*ui).button(self.i18n_ui_search())
}
pub fn i18n_ui_t.i18n_ui_no_results_text(*self, ptr<ui_core_t> ui):ui_core_text_t {
    return (*ui).text(self.i18n_ui_no_results())
}
pub fn i18n_ui_t.i18n_ui_search_text(*self, ptr<ui_core_t> ui):ui_core_text_t {
    return (*ui).text(self.i18n_ui_search())
}
