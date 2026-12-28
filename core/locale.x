mod core

import allocator as ac

// Port of cpui/src/locale.rs Locale fields and built-in en / zh_cn text.
pub type locale_t = struct {
    string ok
    string cancel
    string cut
    string copy
    string paste
    string select_all
    string decrease
    string increase
    string clear
    string close
    string show_password
    string hide_password
    string search
    string no_results
    string create
    [string; 12] months
    [string; 7] weekdays
    string month_heading
    bool week_starts_on_sunday
    string previous_month
    string next_month
    bool twelve_hour_clock
    bool day_period_first
    string am
    string pm
    string hour
    string minute
    string day_period
    string pagination
    string previous_page
    string next_page
    string page
    string current_page
    string breadcrumb
    string steps
    string step_done
    string step_failed
    string pick_date
    string pick_date_range
    string minimum
    string maximum
    string saturation_brightness
    string hue
    string opacity
    string open_file
    string open_folder
    string save_file
}
// #[derive(PartialEq)] for Locale: every entry the same.
pub fn locale_t.eq(self, locale_t o):bool {
    if self.ok != o.ok { return false }
    if self.cancel != o.cancel { return false }
    if self.cut != o.cut { return false }
    if self.copy != o.copy { return false }
    if self.paste != o.paste { return false }
    if self.select_all != o.select_all { return false }
    if self.decrease != o.decrease { return false }
    if self.increase != o.increase { return false }
    if self.clear != o.clear { return false }
    if self.close != o.close { return false }
    if self.show_password != o.show_password { return false }
    if self.hide_password != o.hide_password { return false }
    if self.search != o.search { return false }
    if self.no_results != o.no_results { return false }
    if self.create != o.create { return false }
    var months_i = 0
    for months_i < 12 {
        if self.months[months_i] != o.months[months_i] { return false }
        months_i += 1
    }
    var weekdays_i = 0
    for weekdays_i < 7 {
        if self.weekdays[weekdays_i] != o.weekdays[weekdays_i] { return false }
        weekdays_i += 1
    }
    if self.month_heading != o.month_heading { return false }
    if self.week_starts_on_sunday != o.week_starts_on_sunday { return false }
    if self.previous_month != o.previous_month { return false }
    if self.next_month != o.next_month { return false }
    if self.twelve_hour_clock != o.twelve_hour_clock { return false }
    if self.day_period_first != o.day_period_first { return false }
    if self.am != o.am { return false }
    if self.pm != o.pm { return false }
    if self.hour != o.hour { return false }
    if self.minute != o.minute { return false }
    if self.day_period != o.day_period { return false }
    if self.pagination != o.pagination { return false }
    if self.previous_page != o.previous_page { return false }
    if self.next_page != o.next_page { return false }
    if self.page != o.page { return false }
    if self.current_page != o.current_page { return false }
    if self.breadcrumb != o.breadcrumb { return false }
    if self.steps != o.steps { return false }
    if self.step_done != o.step_done { return false }
    if self.step_failed != o.step_failed { return false }
    if self.pick_date != o.pick_date { return false }
    if self.pick_date_range != o.pick_date_range { return false }
    if self.minimum != o.minimum { return false }
    if self.maximum != o.maximum { return false }
    if self.saturation_brightness != o.saturation_brightness { return false }
    if self.hue != o.hue { return false }
    if self.opacity != o.opacity { return false }
    if self.open_file != o.open_file { return false }
    if self.open_folder != o.open_folder { return false }
    if self.save_file != o.save_file { return false }
    return true
}
pub fn locale_en():locale_t {
    return locale_t{
        ok: 'OK',
        cancel: 'Cancel',
        cut: 'Cut',
        copy: 'Copy',
        paste: 'Paste',
        select_all: 'Select All',
        decrease: 'Decrease',
        increase: 'Increase',
        clear: 'Clear',
        close: 'Close',
        show_password: 'Show password',
        hide_password: 'Hide password',
        search: 'Search…',
        no_results: 'No results',
        create: 'Create “{text}”',
        months: ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
        weekdays: ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'],
        month_heading: '{month} {year}',
        week_starts_on_sunday: true,
        previous_month: 'Previous month',
        next_month: 'Next month',
        twelve_hour_clock: true,
        day_period_first: false,
        am: 'AM',
        pm: 'PM',
        hour: 'Hour',
        minute: 'Minute',
        day_period: 'AM/PM',
        pagination: 'Pagination',
        previous_page: 'Previous page',
        next_page: 'Next page',
        page: 'Page {page}',
        current_page: 'Page {page}, current',
        breadcrumb: 'Breadcrumb',
        steps: 'Steps',
        step_done: '{step}, done',
        step_failed: '{step}, failed',
        pick_date: 'Pick a date',
        pick_date_range: 'Pick a date range',
        minimum: 'Minimum',
        maximum: 'Maximum',
        saturation_brightness: 'Saturation and brightness',
        hue: 'Hue',
        opacity: 'Opacity',
        open_file: 'Open File',
        open_folder: 'Open Folder',
        save_file: 'Save File',
    }
}
pub fn locale_zh_cn():locale_t {
    return locale_t{
        ok: '确定',
        cancel: '取消',
        cut: '剪切',
        copy: '拷贝',
        paste: '粘贴',
        select_all: '全选',
        decrease: '减少',
        increase: '增加',
        clear: '清除',
        close: '关闭',
        show_password: '显示密码',
        hide_password: '隐藏密码',
        search: '搜索…',
        no_results: '没有匹配的选项',
        create: '创建“{text}”',
        months: ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月'],
        weekdays: ['一', '二', '三', '四', '五', '六', '日'],
        month_heading: '{year}年{month}',
        week_starts_on_sunday: false,
        previous_month: '上个月',
        next_month: '下个月',
        twelve_hour_clock: false,
        day_period_first: true,
        am: '上午',
        pm: '下午',
        hour: '小时',
        minute: '分钟',
        day_period: '上午/下午',
        pagination: '分页',
        previous_page: '上一页',
        next_page: '下一页',
        page: '第 {page} 页',
        current_page: '第 {page} 页，当前页',
        breadcrumb: '面包屑导航',
        steps: '步骤',
        step_done: '{step}，已完成',
        step_failed: '{step}，失败',
        pick_date: '选择日期',
        pick_date_range: '选择日期范围',
        minimum: '最小值',
        maximum: '最大值',
        saturation_brightness: '饱和度和亮度',
        hue: '色相',
        opacity: '不透明度',
        open_file: '打开文件',
        open_folder: '打开文件夹',
        save_file: '保存文件',
    }
}
pub fn locale_zh_tw():locale_t {
    return locale_t{
        ok: '確定',
        cancel: '取消',
        cut: '剪下',
        copy: '拷貝',
        paste: '貼上',
        select_all: '全選',
        decrease: '減少',
        increase: '增加',
        clear: '清除',
        close: '關閉',
        show_password: '顯示密碼',
        hide_password: '隱藏密碼',
        search: '搜尋…',
        no_results: '沒有符合的選項',
        create: '建立「{text}」',
        months: ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月'],
        weekdays: ['一', '二', '三', '四', '五', '六', '日'],
        month_heading: '{year}年{month}',
        week_starts_on_sunday: true,
        previous_month: '上個月',
        next_month: '下個月',
        twelve_hour_clock: true,
        day_period_first: true,
        am: '上午',
        pm: '下午',
        hour: '小時',
        minute: '分鐘',
        day_period: '上午/下午',
        pagination: '分頁',
        previous_page: '上一頁',
        next_page: '下一頁',
        page: '第 {page} 頁',
        current_page: '第 {page} 頁，目前頁',
        breadcrumb: '麵包屑導覽',
        steps: '步驟',
        step_done: '{step}，已完成',
        step_failed: '{step}，失敗',
        pick_date: '選擇日期',
        pick_date_range: '選擇日期範圍',
        minimum: '最小值',
        maximum: '最大值',
        saturation_brightness: '飽和度與亮度',
        hue: '色相',
        opacity: '不透明度',
        open_file: '開啟檔案',
        open_folder: '開啟資料夾',
        save_file: '儲存檔案',
    }
}
pub fn locale_ja():locale_t {
    return locale_t{
        ok: 'OK',
        cancel: 'キャンセル',
        cut: 'カット',
        copy: 'コピー',
        paste: 'ペースト',
        select_all: 'すべてを選択',
        decrease: '減らす',
        increase: '増やす',
        clear: '消去',
        close: '閉じる',
        show_password: 'パスワードを表示',
        hide_password: 'パスワードを隠す',
        search: '検索…',
        no_results: '一致する項目はありません',
        create: '「{text}」を作成',
        months: ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月'],
        weekdays: ['月', '火', '水', '木', '金', '土', '日'],
        month_heading: '{year}年{month}',
        week_starts_on_sunday: true,
        previous_month: '前の月',
        next_month: '次の月',
        twelve_hour_clock: false,
        day_period_first: true,
        am: '午前',
        pm: '午後',
        hour: '時',
        minute: '分',
        day_period: '午前/午後',
        pagination: 'ページネーション',
        previous_page: '前のページ',
        next_page: '次のページ',
        page: '{page} ページ',
        current_page: '{page} ページ（現在）',
        breadcrumb: 'パンくずリスト',
        steps: 'ステップ',
        step_done: '{step}（完了）',
        step_failed: '{step}（失敗）',
        pick_date: '日付を選択',
        pick_date_range: '期間を選択',
        minimum: '最小値',
        maximum: '最大値',
        saturation_brightness: '彩度と明度',
        hue: '色相',
        opacity: '不透明度',
        open_file: 'ファイルを開く',
        open_folder: 'フォルダを開く',
        save_file: 'ファイルを保存',
    }
}
pub fn locale_ko():locale_t {
    return locale_t{
        ok: '확인',
        cancel: '취소',
        cut: '오려두기',
        copy: '복사하기',
        paste: '붙여넣기',
        select_all: '모두 선택',
        decrease: '줄이기',
        increase: '늘리기',
        clear: '지우기',
        close: '닫기',
        show_password: '암호 보기',
        hide_password: '암호 숨기기',
        search: '검색…',
        no_results: '일치하는 항목 없음',
        create: '“{text}” 만들기',
        months: ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'],
        weekdays: ['월', '화', '수', '목', '금', '토', '일'],
        month_heading: '{year}년 {month}',
        week_starts_on_sunday: true,
        previous_month: '이전 달',
        next_month: '다음 달',
        twelve_hour_clock: true,
        day_period_first: true,
        am: '오전',
        pm: '오후',
        hour: '시',
        minute: '분',
        day_period: '오전/오후',
        pagination: '페이지네이션',
        previous_page: '이전 페이지',
        next_page: '다음 페이지',
        page: '{page} 페이지',
        current_page: '{page} 페이지(현재)',
        breadcrumb: '이동 경로',
        steps: '단계',
        step_done: '{step}(완료)',
        step_failed: '{step}(실패)',
        pick_date: '날짜 선택',
        pick_date_range: '기간 선택',
        minimum: '최솟값',
        maximum: '최댓값',
        saturation_brightness: '채도 및 밝기',
        hue: '색상',
        opacity: '불투명도',
        open_file: '파일 열기',
        open_folder: '폴더 열기',
        save_file: '파일 저장',
    }
}

fn locale_ascii_lower(string s, int a, int b):string {
    // Nax strings are immutable: lowercase into a temporary byte vec, then allocate.
    if s.len() == 0 { return '' }
    var buf = vec<u8>.alloc(&ac.heap, 0, s.len())
    var i = 0
    for i < s.len() {
        buf[i] = s[i]
        i += 1
    }
    i = a
    for i < b {
        var c = buf[i] as int
        if c >= 65 && c <= 90 { buf[i] = (c + 32) as u8 }
        i += 1
    }
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, s.len())
    buf.deinit()
    return out
}
fn locale_eq_span(string s, int a, int b, string low):bool {
    if b - a != low.len() { return false }
    var i = 0
    for i < low.len() {
        if s[a + i] != low[i] { return false }
        i += 1
    }
    return true
}
pub type locale_option_t = struct {
    bool some
    locale_t locale
}
pub fn locale_for_language(string tag):locale_option_t {
    var end = tag.len()
    var i = 0
    for i < tag.len() {
        var c = tag[i]
        if c == 46 || c == 64 { end = i; break }
        i += 1
    }
    // Normalize ASCII letters to lowercase in the tag part.
    var taglow = locale_ascii_lower(tag, 0, end)
    var lang_end = end
    i = 0
    for i < end {
        if taglow[i] == 45 || taglow[i] == 95 { lang_end = i; break }
        i += 1
    }
    var out = locale_option_t{}
    if locale_eq_span(taglow, 0, lang_end, 'en') { out.some = true; out.locale = locale_en() } else if locale_eq_span(taglow, 0, lang_end, 'ja') { out.some = true; out.locale = locale_ja() } else if locale_eq_span(taglow, 0, lang_end, 'ko') { out.some = true; out.locale = locale_ko() } else if locale_eq_span(taglow, 0, lang_end, 'zh') {
        var traditional = false
        var at = lang_end
        for at < end {
            var sep = taglow[at]
            if sep == 45 || sep == 95 {
                at += 1
                continue
            }
            var next = at
            for next < end {
                if taglow[next] == 45 || taglow[next] == 95 { break }
                next += 1
            }
            if locale_eq_span(taglow, at, next, 'hans') { out.some = true; out.locale = locale_zh_cn(); taglow.deinit(); return out } else if locale_eq_span(taglow, at, next, 'hant') || locale_eq_span(taglow, at, next, 'tw') || locale_eq_span(taglow, at, next, 'hk') || locale_eq_span(taglow, at, next, 'mo') { traditional = true }
            at = next
        }
        out.some = true
        if traditional { out.locale = locale_zh_tw() } else { out.locale = locale_zh_cn() }
    }
    taglow.deinit()
    return out
}
// Locale::system simplified to an explicit preferred-language list: first
// recognized wins, otherwise English.
pub fn locale_for_preferred(vec<string> tags):locale_t {
    var i = 0
    for i < tags.len() {
        var r = locale_for_language(tags[i])
        if r.some { return r.locale }
        i += 1
    }
    return locale_en()
}
