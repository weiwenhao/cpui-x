import cpui.core as core
import allocator as ac
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var en = core.locale_en()
    check(en.ok == 'OK' && en.cancel == 'Cancel' && en.select_all == 'Select All', 'Locale::en buttons')
    check(en.months[0] == 'January' && en.months[11] == 'December' && en.weekdays[0] == 'Mo' && en.weekdays[6] == 'Su', 'Locale::en months/weekdays')
    check(en.week_starts_on_sunday && en.twelve_hour_clock && !en.day_period_first && en.am == 'AM' && en.pm == 'PM', 'Locale::en clock flags')
    check(en.page == 'Page {page}' && en.current_page == 'Page {page}, current' && en.create == 'Create “{text}”', 'Locale::en templates')
    var zh = core.locale_zh_cn()
    check(zh.ok == '确定' && zh.cancel == '取消' && zh.select_all == '全选', 'Locale::zh_cn buttons')
    check(zh.months[0] == '1月' && zh.weekdays[6] == '日' && !zh.twelve_hour_clock && zh.day_period_first && zh.am == '上午', 'Locale::zh_cn month/weekdays/clock')
    check(zh.page == '第 {page} 页' && zh.step_done == '{step}，已完成', 'Locale::zh_cn templates')
    var tw = core.locale_zh_tw(); var ja = core.locale_ja(); var ko = core.locale_ko()
    check(tw.ok != '' && tw.cancel != '' && tw.months[11] != '', 'Locale::zh_tw data present')
    check(ja.ok == 'OK' && ja.hour != '' && ko.ok != '' && ko.months[0] != '', 'Locale::ja/ko data present')
    var r = core.locale_for_language('zh-Hant-HK')
    check(r.some && r.locale.cancel == core.locale_zh_tw().cancel, 'for_language zh-Hant-HK -> zh_tw')
    check(core.locale_for_language('zh-Hans-CN').locale.cancel == '取消', 'for_language zh-Hans-CN -> zh_cn')
    check(core.locale_for_language('ko-KR').locale.ok == core.locale_ko().ok, 'for_language ko-KR -> ko')
    check(core.locale_for_language('en_US.UTF-8').locale.ok == 'OK', 'for_language POSIX encoding and underscore')
    check(!core.locale_for_language('fr-FR').some, 'for_language unsupported -> none')
    check(core.locale_for_language('ZH-TW@euro').locale.cancel == core.locale_zh_tw().cancel, 'for_language modifier/case-insensitive')
    var tags = vec<string>.alloc(&ac.heap, '', 0); tags.push('fr-FR'); tags.push('ja-JP')
    check(core.locale_for_preferred(tags).ok == core.locale_ja().ok, 'preferred list picks first recognized')
    tags.deinit()
    println('core_locale tests:', g_pass, 'passed,', g_fail, 'failed')
}
