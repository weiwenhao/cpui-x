mod core

import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{text_view}
import cpui.src.render

// Port of crates/cpui/src/i18n.rs translation registry without Fluent/ICU:
//
// * Translations builder: add files per language tag (case-insensitive tag
//   merging), attach a framework Locale, check missing/extra ids and variable
//   mismatches against the source language.
// * install: parses every file into one entry list per language, chooses the
//   first preferred language that matches (lookup negotiation), sets the source
//   language as default and bumps the revision.
// * Catalog lookup: current language, then source language, then the id.
// * Revision and settled watcher set: CPUI has one process-global CATALOG /
//   CURRENT / REVISION pair and each Context tracks `translations_seen`; the
//   port keeps a value-typed catalog plus a watcher table. sync_watcher is the
//   port of locale_since(&mut seen): it reports whether the revision moved and
//   updates the watcher's seen revision and framework locale. settled_set()
//   is the set of watchers whose seen revision equals the catalog revision.

pub type i18n_source_t = struct {
    string tag
    vec<string> files
    bool has_locale
    locale_t locale_value
}

pub type translations_t = struct {
    vec<i18n_source_t> sources
}

pub fn translations_new():translations_t {
    return translations_t{sources: vec<i18n_source_t>.alloc(&ac.heap, i18n_source_t{}, 0)}
}

fn i18n_tag_eq_ci(string a, string b):bool {
    if a.len() != b.len() { return false }
    for var i = 0; i < a.len(); i += 1 {
        var x = a[i]
        var y = b[i]
        if x >= 65 && x <= 90 { x = (x + 32) as u8 }
        if y >= 65 && y <= 90 { y = (y + 32) as u8 }
        if x != y { return false }
    }
    return true
}

fn i18n_find_source(translations_t self, string tag):int {
    for var i = 0; i < self.sources.len(); i += 1 {
        if i18n_tag_eq_ci(self.sources[i].tag, tag) { return i }
    }
    return -1
}

// Frees the lists of languages and files; the tags and the files stay the caller's. The installed catalog keeps nothing of the lists.
pub fn translations_t.deinit(*self):void {
    for i in 0..self.sources.len() { self.sources[i].files.deinit() }
    self.sources.deinit()
}

// Adds a Fluent file for language `tag`. A language may have several files;
// messages are combined and later files override earlier ones.
pub fn translations_t.add(self, string tag, string file):translations_t {
    var at = i18n_find_source(self, tag)
    if at < 0 {
        self.sources.push(i18n_source_t{tag: tag, files: vec<string>.alloc(&ac.heap, '', 0)})
        at = self.sources.len() - 1
    }
    self.sources[at].files.push(file)
    return self
}

// Sets the framework's own Locale for `tag` (for languages without a built-in
// Locale). Built-in languages need nothing.
pub fn translations_t.locale(self, string tag, locale_t value):translations_t {
    var at = i18n_find_source(self, tag)
    if at >= 0 {
        self.sources[at].has_locale = true
        self.sources[at].locale_value = value
    }
    return self
}

// Merges parsed resources into one message list: a later message/term with
// the same id replaces the whole earlier entry (value and attributes), like
// FluentBundle::add_resource_overriding.
fn i18n_merge_resource(ptr<vec<fluent_message_t>> out, vec<fluent_message_t> parsed):void {
    for var k = 0; k < parsed.len(); k += 1 {
        var e = parsed[k]
        var found = -1
        for var j = 0; j < (*out).len(); j += 1 {
            if (*out)[j].id == e.id && (*out)[j].is_term == e.is_term {
                found = j
                break
            }
        }
        if found >= 0 {
            (*out)[found].deinit()
            (*out)[found] = e
        } else {
            (*out).push(e)
        }
    }
}

fn i18n_collect_language_messages(i18n_source_t source):vec<fluent_message_t> {
    var out = vec<fluent_message_t>.alloc(&ac.heap, fluent_message_t{}, 0)
    for var fi = 0; fi < source.files.len(); fi += 1 {
        var parsed = fluent_parse(source.files[fi])
        i18n_merge_resource(&out, parsed.messages)
        parsed.messages.deinit()
        parsed.errors.deinit()
    }
    return out
}

pub type i18n_vars_t = struct {
    string id
    vec<string> variables
}

pub type i18n_messages_t = struct {
    vec<string> ids
    vec<i18n_vars_t> variables
}

fn i18n_ids_insert(ptr<vec<string>> ids, string id):void {
    for var i = 0; i < (*ids).len(); i += 1 {
        var c = fluent_str_cmp((*ids)[i], id)
        if c == 0 { return }
        if c > 0 {
            var next = vec<string>.alloc(&ac.heap, '', 0)
            for var j = 0; j < i; j += 1 {
                next.push((*ids)[j])
            }
            next.push(id)
            for var j = i; j < (*ids).len(); j += 1 {
                next.push((*ids)[j])
            }
            (*ids).deinit()
            *ids = next
            return
        }
    }
    (*ids).push(id)
}

fn i18n_ids_has(vec<string> ids, string id):bool {
    for var i = 0; i < ids.len(); i += 1 {
        if ids[i] == id { return true }
    }
    return false
}

fn i18n_vars_find(vec<i18n_vars_t> variables, string id):int {
    for var i = 0; i < variables.len(); i += 1 {
        if variables[i].id == id { return i }
    }
    return -1
}

fn i18n_messages_t.deinit(*self):void {
    i18n_strings_deinit(self.ids)
    // Their ids are those of the list above.
    for i in 0..self.variables.len() { i18n_strings_deinit(self.variables[i].variables) }
    self.variables.deinit()
}

// The start of a line about the language `tag`, which i18n_problem_push ends.
fn i18n_problem_new(string tag):vec<u8> {
    var line = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    i18n_problem_add(&line, tag)
    i18n_problem_add(&line, ': ')
    return line
}

fn i18n_problem_add(ptr<vec<u8>> line, string text):void { fluent_buf_append(line, text, 0, text.len()) }

fn i18n_problem_push(ptr<vec<string>> problems, vec<u8> line):void {
    (*problems).push(fluent_bytes_string(line))
    line.deinit()
}

fn i18n_problem_add_vars(ptr<vec<u8>> line, vec<string> variables):void {
    if variables.len() == 0 { i18n_problem_add(line, 'no variables') }
    for var i = 0; i < variables.len(); i += 1 {
        if i > 0 { i18n_problem_add(line, ', ') }
        i18n_problem_add(line, '$')
        i18n_problem_add(line, variables[i])
    }
}

// Records the message or attribute `id`, taking the text over, and the variables of its pattern.
fn i18n_messages_t.record(*self, string id, string pattern):void {
    var vars = fluent_pattern_vars(pattern)
    var at = i18n_vars_find(self.variables, id)
    if at >= 0 {
        i18n_strings_deinit(self.variables[at].variables)
        self.variables[at].variables = vars
        id.deinit()
        return
    }
    self.variables.push(i18n_vars_t{id: id, variables: vars})
    i18n_ids_insert(&self.ids, id)
}

fn i18n_collect_messages(i18n_source_t source, ptr<vec<string>> problems):i18n_messages_t {
    var out = i18n_messages_t{
        ids: vec<string>.alloc(&ac.heap, '', 0),
        variables: vec<i18n_vars_t>.alloc(&ac.heap, i18n_vars_t{}, 0),
    }
    for var fi = 0; fi < source.files.len(); fi += 1 {
        var parsed = fluent_parse(source.files[fi])
        for var ei = 0; ei < parsed.errors.len(); ei += 1 {
            var err = parsed.errors[ei]
            var line = i18n_problem_new(source.tag)
            var number = i18n_i64_str(err.line as i64)
            i18n_problem_add(&line, 'line ')
            i18n_problem_add(&line, number)
            i18n_problem_add(&line, ': ')
            i18n_problem_add(&line, err.message)
            number.deinit()
            i18n_problem_push(problems, line)
        }
        for var k = 0; k < parsed.messages.len(); k += 1 {
            var m = parsed.messages[k]
            if !m.is_term {
                for var ai = 0; ai < m.attributes.len(); ai += 1 {
                    var a = m.attributes[ai]
                    out.record(i18n_concat3(m.id, '.', a.id), a.pattern)
                }
                if m.has_value { out.record(i18n_slice(m.id, 0, m.id.len()), m.value) }
            }
        }
        fluent_messages_deinit(parsed.messages)
        parsed.errors.deinit()
    }
    return out
}

// Returns the problems in the translations, one line each, or none: file
// parse errors, ids and attributes a language lacks or has extra, and messages
// whose variables differ from the source language's. The lines and their list are the caller's to free.
pub fn translations_t.check(self):vec<string> {
    var problems = vec<string>.alloc(&ac.heap, '', 0)
    if self.sources.len() == 0 { return problems }
    var all = vec<i18n_messages_t>.alloc(&ac.heap, i18n_messages_t{}, 0)
    for var si = 0; si < self.sources.len(); si += 1 {
        all.push(i18n_collect_messages(self.sources[si], &problems))
    }
    var first = all[0]
    for var li = 1; li < all.len(); li += 1 {
        var tag = self.sources[li].tag
        var source = self.sources[0].tag
        var found = all[li]
        for var i = 0; i < first.ids.len(); i += 1 {
            var id = first.ids[i]
            if !i18n_ids_has(found.ids, id) {
                var line = i18n_problem_new(tag)
                i18n_problem_add(&line, id)
                i18n_problem_add(&line, ' is missing')
                i18n_problem_push(&problems, line)
            }
        }
        for var i = 0; i < found.ids.len(); i += 1 {
            var id = found.ids[i]
            if !i18n_ids_has(first.ids, id) {
                var line = i18n_problem_new(tag)
                i18n_problem_add(&line, id)
                i18n_problem_add(&line, ' is not in ')
                i18n_problem_add(&line, source)
                i18n_problem_push(&problems, line)
            }
        }
        for var i = 0; i < found.variables.len(); i += 1 {
            var fv = found.variables[i]
            var at = i18n_vars_find(first.variables, fv.id)
            if at >= 0 && !fluent_vars_equal(fv.variables, first.variables[at].variables) {
                var line = i18n_problem_new(tag)
                i18n_problem_add(&line, fv.id)
                i18n_problem_add(&line, ' uses ')
                i18n_problem_add_vars(&line, fv.variables)
                i18n_problem_add(&line, ', ')
                i18n_problem_add(&line, source)
                i18n_problem_add(&line, ' uses ')
                i18n_problem_add_vars(&line, first.variables[at].variables)
                i18n_problem_push(&problems, line)
            }
        }
    }
    for i in 0..all.len() { all[i].deinit() }
    all.deinit()
    return problems
}

// ---- Language negotiation (exact fluent_langneg 0.13.1 Lookup) ----

pub fn i18n_normalize_tag(string tag):string {
    var end = tag.len()
    for var i = 0; i < tag.len(); i += 1 {
        var c = tag[i]
        if c == 46 || c == 64 {
            end = i
            break
        }
    }
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < end; i += 1 {
        var c = tag[i]
        if c >= 65 && c <= 90 { c = (c + 32) as u8 }
        if c == 95 { c = 45 }
        buf.push(c)
    }
    var out = ''
    if buf.len() > 0 { out = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    return out
}

// Index of the available language that best matches requested (in requested
// order), or -1. Mirrors negotiate_languages(..., Lookup): truncate each
// requested tag from the right until an exact available tag or an available
// tag whose prefix matches.
pub fn i18n_choose(vec<string> available_tags, vec<string> requested):int {
    // CPUI choose(): available tags parse with unwrap_or_default() (invalid ->
    // "und"), requested tags parse with filter_map(ok) (invalid skipped), then
    // exact fluent-langneg Lookup negotiation (mock likely-subtags table).
    var avail = vec<langid_t>.alloc(&ac.heap, langid_t{}, 0)
    for var ai = 0; ai < available_tags.len(); ai += 1 {
        var pa = i18n_lang_parse(available_tags[ai])
        if pa[0] { avail.push(pa[1]) } else { avail.push(langid_t{}) }
    }
    var req = vec<langid_t>.alloc(&ac.heap, langid_t{}, 0)
    for var ri = 0; ri < requested.len(); ri += 1 {
        var pr = i18n_lang_parse(requested[ri])
        if pr[0] { req.push(pr[1]) }
    }
    var chosen = i18n_lang_negotiate_lookup(avail, req)
    for var i = 0; i < avail.len(); i += 1 { i18n_lang_deinit(avail[i]) }
    for var i = 0; i < req.len(); i += 1 { i18n_lang_deinit(req[i]) }
    avail.deinit()
    req.deinit()
    return chosen
}

// ---- Installed catalog ----

pub type i18n_language_t = struct {
    string tag
    vec<fluent_message_t> messages
    bool has_locale
    locale_t locale_value
}

pub type i18n_watcher_t = struct {
    u64 id
    u64 seen
    bool has_locale
    locale_t locale_value
}

pub type i18n_locale_option_t = struct {
    bool some
    locale_t locale
}

pub type i18n_locale_since_t = struct {
    bool changed
    bool has_locale
    locale_t locale
    u64 revision
}

pub type i18n_catalog_t = struct {
    vec<i18n_language_t> langs
    // How many hold `langs`, which copies of a catalog share: the installed one and each i18n_ui_t.
    ptr<int> holders
    int current
    u64 revision
    vec<i18n_watcher_t> watchers
}

pub fn i18n_catalog_empty():i18n_catalog_t {
    return i18n_catalog_t{
        langs: vec<i18n_language_t>.alloc(&ac.heap, i18n_language_t{}, 0),
        current: 0,
        revision: 0,
        watchers: vec<i18n_watcher_t>.alloc(&ac.heap, i18n_watcher_t{}, 0),
    }
}

fn i18n_catalog_t.hold(*self):void { if self.holders != null { *self.holders += 1 } }

// Lets go of the languages, whose messages go with the last that holds them.
fn i18n_catalog_t.release(*self):void {
    if self.holders == null { return }
    *self.holders -= 1
    if *self.holders > 0 { return }
    ac.free(self.holders)
    for i in 0..self.langs.len() { fluent_messages_deinit(self.langs[i].messages) }
    self.langs.deinit()
}

// Makes these the translations of the whole process model, replacing any
// installed before, and chooses the first of `preferred` that they include, or
// the source language (index 0). Problems do not stop installation.
// The catalog returned reads the messages installed: it is good until the next install, which frees them.
pub fn translations_t.install(self, vec<string> preferred):i18n_catalog_t {
    var out = i18n_catalog_empty()
    for var si = 0; si < self.sources.len(); si += 1 {
        var source = self.sources[si]
        var lang = i18n_language_t{tag: source.tag, messages: i18n_collect_language_messages(source), has_locale: source.has_locale, locale_value: source.locale_value}
        out.langs.push(lang)
    }
    var tags = vec<string>.alloc(&ac.heap, '', 0)
    for var si = 0; si < out.langs.len(); si += 1 {
        tags.push(out.langs[si].tag)
    }
    var chosen = i18n_choose(tags, preferred)
    if chosen < 0 { chosen = 0 }
    out.current = chosen
    out.revision = 1
    tags.deinit()
    // Translations::install: the process's CATALOG and CURRENT are replaced and REVISION moves,
    // for every window to follow. The catalog returned is a copy for the value-typed adapter
    // (i18n_ui_t); it shares the parsed languages, which nothing changes.
    out.holders = ac.new(1)
    if i18n_installed { i18n_installed_catalog.release() }
    i18n_installed_catalog = out
    i18n_installed_catalog.watchers = vec<i18n_watcher_t>.alloc(&ac.heap, i18n_watcher_t{}, 0)
    i18n_installed = true
    i18n_revision += 1
    return out
}

// ---- The installed translations of the process (i18n.rs CATALOG, CURRENT, REVISION) ----

// Whether Translations::install ran (CATALOG is Some).
bool i18n_installed = false
// The installed catalog; its `current` is CURRENT.
var i18n_installed_catalog = i18n_catalog_t{}
// REVISION: changes with every installation and change of language, for windows to follow.
u64 i18n_revision = 0

// i18n::language: the current language's tag; false before install.
pub fn i18n_language():(bool, string) {
    if !i18n_installed || !i18n_installed_catalog.has_language() { return (false, '') }
    return (true, i18n_installed_catalog.language())
}

// i18n::languages: the tags of the installed languages, the source language first.
pub fn i18n_languages():vec<string> {
    if !i18n_installed { return vec<string>.alloc(&ac.heap, '', 0) }
    return i18n_installed_catalog.languages()
}

// i18n::set_language: switches to the installed language that best matches `tag`, and returns
// whether one did. Ui.set_language also switches the framework's text.
pub fn i18n_set_language(string tag):bool {
    if !i18n_installed { return false }
    var before = i18n_installed_catalog.current
    if !i18n_installed_catalog.set_language(tag) { return false }
    if i18n_installed_catalog.current != before { i18n_revision += 1 }
    return true
}

// i18n::locale_since: the framework's text for the current language, if translations are
// installed and changed since `seen`.
pub fn i18n_locale_since(ptr<u64> seen):i18n_locale_option_t {
    if i18n_revision == *seen { return i18n_locale_option_t{} }
    *seen = i18n_revision
    return i18n_current_locale()
}

// i18n::current_locale: the framework's text for the current language.
pub fn i18n_current_locale():i18n_locale_option_t {
    if !i18n_installed { return i18n_locale_option_t{} }
    return i18n_installed_catalog.current_locale()
}

// t!(id): the message `id` in the current language, else the source language, else the id.
// A message without arguments reads the same until the language or the translations change, so
// it is formatted once per revision and kept: drawing it every frame allocates nothing, as
// Message's Display writes into the frame's text in Rust. The text is the cache's; do not free it.
pub fn i18n_t(string id):string {
    if !i18n_installed { return id }
    return i18n_text_cached(id)
}

type i18n_text_t = struct {
    u64 hash
    string id
    string text
}

// The texts of the current revision, and those of the one before, which a frame drawn before
// the change may still show.
vec<i18n_text_t> i18n_texts = []
vec<i18n_text_t> i18n_texts_before = []
bool i18n_texts_ready = false
u64 i18n_texts_revision = 0

fn i18n_texts_free(ptr<vec<i18n_text_t>> texts):void {
    for var i = 0; i < (*texts).len(); i += 1 {
        var t = (*texts)[i]
        if t.text.ref() != t.id.ref() { t.text.deinit() }
        t.id.deinit()
    }
    frame_vec_clear(texts)
}

fn i18n_text_cached(string id):string {
    if !i18n_texts_ready {
        i18n_texts = vec<i18n_text_t>.alloc(&ac.heap, i18n_text_t{}, 0)
        i18n_texts_before = vec<i18n_text_t>.alloc(&ac.heap, i18n_text_t{}, 0)
        i18n_texts_ready = true
        i18n_texts_revision = i18n_revision
    }
    if i18n_texts_revision != i18n_revision {
        i18n_texts_free(&i18n_texts_before)
        var older = i18n_texts_before
        i18n_texts_before = i18n_texts
        i18n_texts = older
        i18n_texts_revision = i18n_revision
    }
    var hash = render.fx_hash_str(0 as u64, id.ref(), id.len())
    for var i = 0; i < i18n_texts.len(); i += 1 {
        if i18n_texts[i].hash == hash && i18n_texts[i].id == id { return i18n_texts[i].text }
    }
    var owned = string.alloc(&ac.heap, id.ref(), id.len())
    var text = i18n_installed_catalog.lookup_text(id)
    // A message found nowhere reads as its id, which the caller owns.
    if text.ref() == id.ref() { text = owned }
    i18n_texts.push(i18n_text_t{hash: hash, id: owned, text: text})
    return text
}

// t!(id, name = value, ...): the message with its arguments, a new text for the caller to free. A
// message found nowhere reads as `id` itself, which must not be freed in its place.
pub fn i18n_t_args(string id, vec<i18n_arg_t> args):string {
    if !i18n_installed { return id }
    return i18n_installed_catalog.lookup(id, args)
}

// i18n.rs Message: a message to display, looked up when displayed (to_string) in the current
// language, so one made before a change of language reads in the new one. `"message.attribute"`
// selects an attribute.
pub type i18n_message_t = struct {
    string id
    bool has_args
    vec<i18n_arg_t> args
}

// Message::new.
pub fn message_new(string id):i18n_message_t {
    return i18n_message_t{id: id}
}

// Frees the list of the arguments; the names and texts in it stay the caller's.
pub fn i18n_message_t.deinit(*self):void {
    self.args.deinit()
}

// Message::arg: adds the argument `$name`, text or a number (which also selects plural forms).
pub fn i18n_message_t.arg(self, i18n_arg_t value):i18n_message_t {
    var m = self
    if !m.has_args {
        m.has_args = true
        m.args = vec<i18n_arg_t>.alloc(&ac.heap, i18n_arg_t{}, 0)
    }
    m.args.push(value)
    return m
}
pub fn i18n_message_t.arg_text(self, string name, string text):i18n_message_t { return self.arg(i18n_arg_text(name, text)) }
pub fn i18n_message_t.arg_number(self, string name, i64 number):i18n_message_t { return self.arg(i18n_arg_number(name, number)) }
pub fn i18n_message_t.arg_f64(self, string name, f64 number):i18n_message_t { return self.arg(i18n_arg_f64(name, number)) }

// Display for Message: the current language, then the source language, else the id. Without
// arguments the text is i18n_t's, not to be freed; with arguments it is i18n_t_args'.
pub fn i18n_message_t.to_string(self):string {
    if !self.has_args { return i18n_t(self.id) }
    return i18n_t_args(self.id, self.args)
}

pub fn i18n_catalog_t.has_language(self):bool {
    return self.langs.len() > 0 && self.current >= 0 && self.current < self.langs.len()
}

// Current language tag, or '' before install.
pub fn i18n_catalog_t.language(self):string {
    if !self.has_language() { return '' }
    return self.langs[self.current].tag
}

// Tags of the installed languages, source first.
pub fn i18n_catalog_t.languages(self):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    for var i = 0; i < self.langs.len(); i += 1 {
        out.push(self.langs[i].tag)
    }
    return out
}

// Switches to the installed language that best matches `tag`; true when one
// matched. The revision changes only when the current language changes.
pub fn i18n_catalog_t.set_language(*self, string tag):bool {
    if self.langs.len() == 0 { return false }
    var tags = vec<string>.alloc(&ac.heap, '', 0)
    for var i = 0; i < self.langs.len(); i += 1 {
        tags.push(self.langs[i].tag)
    }
    var req = vec<string>.alloc(&ac.heap, '', 0)
    req.push(tag)
    var chosen = i18n_choose(tags, req)
    tags.deinit()
    req.deinit()
    if chosen < 0 { return false }
    if chosen != self.current {
        self.current = chosen
        self.revision += 1
    }
    return true
}

// The framework's text for `lang`.
fn i18n_language_locale(ptr<i18n_language_t> lang, ptr<locale_t> out):void {
    if lang.has_locale {
        *out = lang.locale_value
        return
    }
    var which = locale_which(lang.tag)
    if which == LOCALE_NONE { which = LOCALE_EN }
    locale_fill(which, out)
}

// The framework's text for the current language (CPUI current_locale()).
pub fn i18n_catalog_t.current_locale(self):i18n_locale_option_t {
    var out = i18n_locale_option_t{}
    if !self.has_language() { return out }
    out.some = true
    i18n_language_locale(&self.langs[self.current], &out.locale)
    return out
}

// The framework's text for the current language, if the revision moved since
// `seen` (CPUI locale_since(&mut seen): None when unchanged).
pub fn i18n_catalog_t.locale_since(self, u64 seen):i18n_locale_since_t {
    var out = i18n_locale_since_t{}
    if self.revision == seen { return out }
    out.changed = true
    out.revision = self.revision
    if self.has_language() {
        var loc = self.current_locale()
        out.has_locale = loc.some
        out.locale = loc.locale
    }
    return out
}

// Looks up `id` in the current language, then the source language; a missing
// id or pattern yields the id itself. `id.attribute` selects an attribute.
fn i18n_catalog_t.find_pattern(vec<fluent_message_t> messages, string name, bool has_attr, string attr):(bool, string) {
    var at = -1
    for var i = 0; i < messages.len(); i += 1 {
        if messages[i].id == name && !messages[i].is_term { at = i; break }
    }
    if at < 0 { return (false, '') }
    if has_attr {
        for var j = 0; j < messages[at].attributes.len(); j += 1 {
            if messages[at].attributes[j].id == attr { return (true, messages[at].attributes[j].pattern) }
        }
        return (false, '')
    }
    if !messages[at].has_value { return (false, '') }
    return (true, messages[at].value)
}

// The text is new, for the caller to free, or `id` itself if nothing is found.
pub fn i18n_catalog_t.lookup(self, string id, vec<i18n_arg_t> args):string {
    if self.langs.len() == 0 { return id }
    var dot = -1
    for var di = 0; di < id.len(); di += 1 {
        if id[di] == 46 { dot = di; break }
    }
    var name = id
    var has_attr = false
    var attr = ''
    // The name and attribute borrowed from the id, as split_once borrows them.
    var name_header = vec_t{}
    var attr_header = vec_t{}
    if dot >= 0 {
        name = text_view(&name_header, id.ref(), dot)
        attr = text_view(&attr_header, (id.ref() as int + dot + 1) as anyptr, id.len() - dot - 1)
        has_attr = true
    }
    var attempts = 2
    if self.current == 0 { attempts = 1 }
    for var step = 0; step < attempts; step += 1 {
        var li = self.current
        if step == 1 { li = 0 }
        if li >= 0 && li < self.langs.len() {
            var found = self.find_pattern(self.langs[li].messages, name, has_attr, attr)
            if found[0] { return fluent_format_lang(self.langs[li].messages, found[1], args, self.langs[li].tag) }
        }
    }
    return id
}

pub fn i18n_catalog_t.lookup_text(self, string id):string {
    var args = vec<i18n_arg_t>.alloc(&ac.heap, i18n_arg_t{}, 0)
    return self.lookup(id, args)
}

// ---- Revision watchers and the settled set ----

fn i18n_watcher_find(vec<i18n_watcher_t> watchers, u64 id):int {
    for var i = 0; i < watchers.len(); i += 1 {
        if watchers[i].id == id { return i }
    }
    return -1
}

// Registers a context watcher if absent, starting at seen revision 0 like a
// fresh Context.translations_seen.
pub fn i18n_catalog_t.watch(*self, u64 id):void {
    if i18n_watcher_find(self.watchers, id) >= 0 { return }
    self.watchers.push(i18n_watcher_t{id: id})
}

// locale_since per watcher: true when the catalog revision moved since this
// watcher last synced. Updates its seen revision and resolved framework locale.
pub fn i18n_catalog_t.sync_watcher(*self, u64 id):i18n_locale_since_t {
    var at = i18n_watcher_find(self.watchers, id)
    if at < 0 {
        self.watch(id)
        at = i18n_watcher_find(self.watchers, id)
    }
    var out = i18n_locale_since_t{}
    if self.watchers[at].seen == self.revision { return out }
    self.watchers[at].seen = self.revision
    out.changed = true
    out.revision = self.revision
    if self.has_language() {
        var loc = self.current_locale()
        out.has_locale = loc.some
        out.locale = loc.locale
        self.watchers[at].has_locale = loc.some
        self.watchers[at].locale_value = loc.locale
    }
    return out
}

// Watchers whose seen revision equals the catalog revision.
pub fn i18n_catalog_t.settled_set(self):vec<u64> {
    var out = vec<u64>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < self.watchers.len(); i += 1 {
        if self.watchers[i].seen == self.revision { out.push(self.watchers[i].id) }
    }
    return out
}

// Watchers whose seen revision is behind the catalog revision.
pub fn i18n_catalog_t.unsettled_set(self):vec<u64> {
    var out = vec<u64>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < self.watchers.len(); i += 1 {
        if self.watchers[i].seen != self.revision { out.push(self.watchers[i].id) }
    }
    return out
}

pub fn i18n_catalog_t.all_settled(self):bool {
    for var i = 0; i < self.watchers.len(); i += 1 {
        if self.watchers[i].seen != self.revision { return false }
    }
    return true
}

pub fn i18n_catalog_t.watcher_locale(self, u64 id):i18n_locale_option_t {
    var out = i18n_locale_option_t{}
    var at = i18n_watcher_find(self.watchers, id)
    if at >= 0 && self.watchers[at].has_locale {
        out.some = true
        out.locale = self.watchers[at].locale_value
    }
    return out
}
