import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// tests/i18n.rs: translations in Fluent files: lookup, fallback, checks, and the language switch
// that the framework's own text follows.
//
// the_example_translations_are_complete is not ported: it checks Rust's
// examples/locales/{en-US,zh-CN}/app.ftl, and CPUI-X has no example translations.

const EN = 'title = Notes\nsave = Save\n    .tooltip = Save the note\nfiles = { $count ->\n    [one] One file\n   *[other] { $count } files\n}\nonly-english = Only in English\n'

const ZH = 'title = 笔记\nsave = 保存\n    .tooltip = 保存笔记\nfiles = { $count } 个文件\n'

// Rust's install() takes the system's preferred languages; nax has no sys_locale, so the
// preference is given, here none: the source language, which every test switches from anyway.
fn install() {
    core.translations_new().add('en-US', EN).add('zh-CN', ZH).install(vec<string>.alloc(&ac.heap, '', 0))
}

fn count(int n):vec<core.i18n_arg_t> {
    var args = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    args.push(core.i18n_arg_number('count', n as i64))
    return args
}

fn language_is(string tag):bool {
    var lang = core.i18n_language()
    return lang[0] && lang[1] == tag
}

fn messages_follow_the_language() {
    install()
    tk.check(core.i18n_set_language('en-US'), 'en-US is installed')
    tk.check(core.i18n_t('title') == 'Notes', 'title in English')
    tk.check(core.i18n_t('save.tooltip') == 'Save the note', 'an attribute in English')
    tk.check(core.i18n_t_args('files', count(1)) == 'One file', 'one file')
    tk.check(core.i18n_t_args('files', count(4)) == '4 files', 'four files')
    tk.check(core.i18n_set_language('zh-Hans-CN'), 'zh-Hans-CN matches')
    tk.check(language_is('zh-CN'), 'zh-Hans-CN switches to zh-CN')
    tk.check(core.i18n_t_args('files', count(4)) == '4 个文件', 'four files in Chinese')
    // Missing in Chinese: the source language; missing everywhere: the id.
    tk.check(core.i18n_t('only-english') == 'Only in English', 'missing in Chinese: the source language')
    tk.check(core.i18n_t('no-such-message') == 'no-such-message', 'missing everywhere: the id')
    // No such language: the current one stays.
    tk.check(!core.i18n_set_language('fr-FR'), 'fr-FR is not installed')
    tk.check(language_is('zh-CN'), 'the current language stays')
    var all = core.i18n_languages()
    tk.check(all.len() == 2 && all[0] == 'en-US' && all[1] == 'zh-CN', 'the languages, the source first')
    // Message: looked up when displayed, so one made before a switch reads in the new language.
    var title = core.message_new('title')
    var files = core.message_new('files').arg_number('count', 4)
    tk.check(title.to_string() == '笔记' && files.to_string() == '4 个文件', 'a message in Chinese')
    tk.check(core.i18n_set_language('en-US'), 'back to en-US')
    tk.check(title.to_string() == 'Notes' && files.to_string() == '4 files', 'the same message in English')
}

fn has(vec<string> problems, string want):bool {
    var i = 0
    for i < problems.len() {
        if problems[i] == want { return true }
        i += 1
    }
    return false
}

fn starts_with(string s, string prefix):bool {
    if s.len() < prefix.len() { return false }
    var i = 0
    for i < prefix.len() {
        if s[i] != prefix[i] { return false }
        i += 1
    }
    return true
}

fn print_all(vec<string> problems) {
    var i = 0
    for i < problems.len() {
        println('  problem', problems[i])
        i += 1
    }
}

fn check_reports_what_does_not_match() {
    var problems = core.translations_new().add('en-US', 'save = Save\nopen = Open { $name }\nbroken').add('zh-CN', 'save = 保存\nopen = 打开 { $path }\nextra = 多余').check()
    tk.check(problems.len() == 3, 'three problems')
    tk.check(problems.len() > 0 && starts_with(problems[0], 'en-US: line 3: '), 'the parse error first')
    tk.check(has(problems, 'zh-CN: extra is not in en-US'), 'an extra message')
    tk.check(has(problems, 'zh-CN: open uses $path, en-US uses $name'), 'a variable mismatch')
    if problems.len() != 3 { print_all(problems) }
    var missing = core.translations_new().add('en-US', EN).add('zh-CN', ZH).check()
    tk.check(missing.len() == 1 && missing[0] == 'zh-CN: only-english is missing', 'one message missing')
    if missing.len() != 1 { print_all(missing) }
}

// An alert dialog, whose buttons are the framework's text, and a translated title.
type dialog_t:core.app_t = struct {
    bool has_switch
    string switch_to
}

pub fn dialog_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has_switch {
        self.has_switch = false
        ui.set_language(self.switch_to)
    }
    ui.heading(core.i18n_t('title'))
    ui.open_dialog('discard')
    ui.alert_dialog('discard', core.i18n_t('save')).confirmed()
}

// The labels of every node with `role`, sorted.
fn labels(ptr<tk.harness_t> h, int role):vec<string> {
    var all = h.all(role)
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < all.len() {
        if all[i].has_name() { out.push(all[i].name()) }
        i += 1
    }
    // Insertion sort by bytes.
    var a = 1
    for a < out.len() {
        var b = a
        for b > 0 && tk_less(out[b], out[b - 1]) {
            var t = out[b]
            out[b] = out[b - 1]
            out[b - 1] = t
            b -= 1
        }
        a += 1
    }
    return out
}

fn tk_less(string a, string b):bool {
    var i = 0
    for i < a.len() && i < b.len() {
        if a[i] != b[i] { return a[i] < b[i] }
        i += 1
    }
    return a.len() < b.len()
}

fn labels_are(ptr<tk.harness_t> h, string a, string b, string name) {
    var got = labels(h, core.ACCESS_ROLE_BUTTON)
    var ok = got.len() == 2 && got[0] == a && got[1] == b
    if !ok { print_all(got) }
    tk.check(ok, name)
}

fn the_framework_text_switches_with_the_language() {
    install()
    var app = dialog_t{has_switch: true, switch_to: 'en-US'}
    // The harness draws the first frame; Rust's test draws two.
    var h = tk.harness_with(tk.setup_new().size(500.0, 300.0), core.app_runner_app_for(&app))
    h.frame()
    labels_are(&h, 'Cancel', 'OK', 'English buttons')
    app.has_switch = true
    app.switch_to = 'zh-CN'
    h.frame()
    h.frame()
    labels_are(&h, '取消', '确定', 'Chinese buttons')
    tk.check(h.ctx().locale().eq(core.locale_zh_cn()), 'the locale is zh-CN')
    // Installing again, as at startup, also sets the framework's text.
    core.translations_new().add('zh-CN', ZH).install(vec<string>.alloc(&ac.heap, '', 0))
    h.ctx().set_locale(core.locale_en())
    h.frame()
    h.frame()
    tk.check(h.ctx().locale().eq(core.locale_zh_cn()), 'installing again sets the locale')
}

fn main() {
    messages_follow_the_language()
    check_reports_what_does_not_match()
    the_framework_text_switches_with_the_language()
    tk.report('it_i18n_test')
}
