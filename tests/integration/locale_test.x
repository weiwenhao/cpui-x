import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// tests/integration/locale.rs: built-in text: English by default, replaceable by preset or entry.

type confirm_t:core.app_t = struct {
    bool has_locale
    core.locale_t locale
}

pub fn confirm_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has_locale {
        self.has_locale = false
        ui.set_locale(self.locale)
    }
    ui.open_dialog('discard')
    ui.alert_dialog('discard', 'Discard?').confirmed()
}

// Byte order, as Rust's str Ord.
fn less(string a, string b):bool {
    var i = 0
    for i < a.len() && i < b.len() {
        if a[i] != b[i] { return a[i] < b[i] }
        i += 1
    }
    return a.len() < b.len()
}

// The names of the buttons shown, sorted.
fn buttons(ptr<tk.harness_t> h):vec<string> {
    var all = h.all(core.ACCESS_ROLE_BUTTON)
    var labels = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < all.len() {
        if all[i].has_name() { labels.push(all[i].name()) }
        i += 1
    }
    // Insertion sort.
    i = 1
    for i < labels.len() {
        var j = i
        for j > 0 && less(labels[j], labels[j - 1]) {
            var t = labels[j]
            labels[j] = labels[j - 1]
            labels[j - 1] = t
            j -= 1
        }
        i += 1
    }
    return labels
}

fn are(vec<string> got, string a, string b):bool {
    return got.len() == 2 && got[0] == a && got[1] == b
}

fn alert_dialog_buttons_follow_the_locale() {
    var app = confirm_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 500.0, 300.0)
    h.frame()
    tk.check(are(buttons(&h), 'Cancel', 'OK'), 'alert_dialog_buttons_follow_the_locale: English')
    app.has_locale = true
    app.locale = core.locale_zh_cn()
    h.frame()
    h.frame()
    tk.check(are(buttons(&h), '取消', '确定'), 'alert_dialog_buttons_follow_the_locale: Chinese')
    tk.check(h.ctx().locale().eq(core.locale_zh_cn()), 'alert_dialog_buttons_follow_the_locale: the context keeps it')
}

fn single_texts_can_be_replaced() {
    var locale = core.locale_zh_cn()
    locale.ok = '好'
    var app = confirm_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 500.0, 300.0)
    h.ctx().set_locale(locale)
    h.frame()
    tk.check(are(buttons(&h), '取消', '好'), 'single_texts_can_be_replaced')
}

type saved_t:core.app_t = struct {
    bool unused
}

pub fn saved_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.toast('已保存').persistent().show()
}

fn the_toast_close_button_is_named_by_the_locale() {
    var app = saved_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 500.0, 300.0)
    var got = buttons(&h)
    tk.check(got.len() == 1 && got[0] == 'Close', 'the_toast_close_button_is_named_by_the_locale: English')
    h.ctx().set_locale(core.locale_zh_cn())
    h.frame()
    got = buttons(&h)
    tk.check(got.len() == 1 && got[0] == '关闭', 'the_toast_close_button_is_named_by_the_locale: Chinese')
}

fn language_case(string tag, bool some, core.locale_t locale) {
    var got = core.locale_for_language(tag)
    var ok = got.some == some
    if ok && some { ok = got.locale.eq(locale) }
    tk.check(ok, tk.cat('language_tags_choose_a_built_in_locale: ', tag))
}

fn language_tags_choose_a_built_in_locale() {
    language_case('en', true, core.locale_en())
    language_case('en-GB', true, core.locale_en())
    language_case('zh', true, core.locale_zh_cn())
    language_case('zh-CN', true, core.locale_zh_cn())
    language_case('zh-Hans-HK', true, core.locale_zh_cn())
    language_case('zh-Hant', true, core.locale_zh_tw())
    language_case('zh-TW', true, core.locale_zh_tw())
    language_case('zh_HK.UTF-8', true, core.locale_zh_tw())
    language_case('ja-JP', true, core.locale_ja())
    language_case('KO-kr', true, core.locale_ko())
    language_case('fr-FR', false, core.locale_t{})
    language_case('', false, core.locale_t{})
}

fn contains(string s, string part):bool {
    var i = 0
    for i + part.len() <= s.len() {
        var j = 0
        for j < part.len() && s[i + j] == part[j] {
            j += 1
        }
        if j == part.len() { return true }
        i += 1
    }
    return false
}

fn every_built_in_locale_keeps_the_placeholders_of_its_patterns() {
    var locales = vec<core.locale_t>.alloc(&ac.heap, core.locale_t{}, 0)
    locales.push(core.locale_en())
    locales.push(core.locale_zh_cn())
    locales.push(core.locale_zh_tw())
    locales.push(core.locale_ja())
    locales.push(core.locale_ko())
    var i = 0
    for i < locales.len() {
        var locale = locales[i]
        tk.check(contains(locale.month_heading, '{month}') && contains(locale.month_heading, '{year}'), tk.cat('every_built_in_locale_keeps_the_placeholders_of_its_patterns: month_heading ', tk.itoa(i)))
        tk.check(contains(locale.create, '{text}'), tk.cat('every_built_in_locale_keeps_the_placeholders_of_its_patterns: create ', tk.itoa(i)))
        i += 1
    }
}

fn main() {
    alert_dialog_buttons_follow_the_locale()
    single_texts_can_be_replaced()
    the_toast_close_button_is_named_by_the_locale()
    language_tags_choose_a_built_in_locale()
    every_built_in_locale_keeps_the_placeholders_of_its_patterns()
    tk.report('it_locale')
}
