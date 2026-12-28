mod core

import allocator as ac
import libc
import reflect.{vec_t}

const LOCALE_NONE = 0
const LOCALE_EN = 1
const LOCALE_ZH_CN = 2
const LOCALE_ZH_TW = 3
const LOCALE_JA = 4
const LOCALE_KO = 5

// Port of cpui/src/locale.rs Locale fields and built-in en / zh_cn text.
pub type locale_t = struct {
    // The texts come first, LOCALE_TEXTS of them: locale_fill goes through them as one array.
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
    string previous_month
    string next_month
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
    bool week_starts_on_sunday
    bool twelve_hour_clock
    bool day_period_first
}

// #[derive(PartialEq)] for Locale: every entry the same.
pub fn locale_t.eq(self, locale_t o):bool {
    var mine = &self as anyptr as int
    var other = &o as anyptr as int
    var i = 0
    for i < LOCALE_TEXTS {
        var at = i * @sizeof(string)
        if *((mine + at) as anyptr as ptr<string>) != *((other + at) as anyptr as ptr<string>) { return false }
        i += 1
    }
    return self.week_starts_on_sunday == o.week_starts_on_sunday && self.twelve_hour_clock == o.twelve_hour_clock && self.day_period_first == o.day_period_first
}

// The texts of a language in the order of locale_t, each with a zero after it as every string has: written as fields, they
// would be thousands of instructions for each language.
const LOCALE_TEXTS = 61

fn locale_texts(int which):string {
    if which == LOCALE_EN { return 'OK\0Cancel\0Cut\0Copy\0Paste\0Select All\0Decrease\0Increase\0Clear\0Close\0Show password\0Hide password\0Search…\0No results\0Create “{text}”\0January\0February\0March\0April\0May\0June\0July\0August\0September\0October\0November\0December\0Mo\0Tu\0We\0Th\0Fr\0Sa\0Su\0{month} {year}\0Previous month\0Next month\0AM\0PM\0Hour\0Minute\0AM/PM\0Pagination\0Previous page\0Next page\0Page {page}\0Page {page}, current\0Breadcrumb\0Steps\0{step}, done\0{step}, failed\0Pick a date\0Pick a date range\0Minimum\0Maximum\0Saturation and brightness\0Hue\0Opacity\0Open File\0Open Folder\0Save File\0' }
    if which == LOCALE_ZH_CN { return '确定\0取消\0剪切\0拷贝\0粘贴\0全选\0减少\0增加\0清除\0关闭\0显示密码\0隐藏密码\0搜索…\0没有匹配的选项\0创建“{text}”\01月\02月\03月\04月\05月\06月\07月\08月\09月\010月\011月\012月\0一\0二\0三\0四\0五\0六\0日\0{year}年{month}\0上个月\0下个月\0上午\0下午\0小时\0分钟\0上午/下午\0分页\0上一页\0下一页\0第 {page} 页\0第 {page} 页，当前页\0面包屑导航\0步骤\0{step}，已完成\0{step}，失败\0选择日期\0选择日期范围\0最小值\0最大值\0饱和度和亮度\0色相\0不透明度\0打开文件\0打开文件夹\0保存文件\0' }
    if which == LOCALE_ZH_TW { return '確定\0取消\0剪下\0拷貝\0貼上\0全選\0減少\0增加\0清除\0關閉\0顯示密碼\0隱藏密碼\0搜尋…\0沒有符合的選項\0建立「{text}」\01月\02月\03月\04月\05月\06月\07月\08月\09月\010月\011月\012月\0一\0二\0三\0四\0五\0六\0日\0{year}年{month}\0上個月\0下個月\0上午\0下午\0小時\0分鐘\0上午/下午\0分頁\0上一頁\0下一頁\0第 {page} 頁\0第 {page} 頁，目前頁\0麵包屑導覽\0步驟\0{step}，已完成\0{step}，失敗\0選擇日期\0選擇日期範圍\0最小值\0最大值\0飽和度與亮度\0色相\0不透明度\0開啟檔案\0開啟資料夾\0儲存檔案\0' }
    if which == LOCALE_JA { return 'OK\0キャンセル\0カット\0コピー\0ペースト\0すべてを選択\0減らす\0増やす\0消去\0閉じる\0パスワードを表示\0パスワードを隠す\0検索…\0一致する項目はありません\0「{text}」を作成\01月\02月\03月\04月\05月\06月\07月\08月\09月\010月\011月\012月\0月\0火\0水\0木\0金\0土\0日\0{year}年{month}\0前の月\0次の月\0午前\0午後\0時\0分\0午前/午後\0ページネーション\0前のページ\0次のページ\0{page} ページ\0{page} ページ（現在）\0パンくずリスト\0ステップ\0{step}（完了）\0{step}（失敗）\0日付を選択\0期間を選択\0最小値\0最大値\0彩度と明度\0色相\0不透明度\0ファイルを開く\0フォルダを開く\0ファイルを保存\0' }
    return '확인\0취소\0오려두기\0복사하기\0붙여넣기\0모두 선택\0줄이기\0늘리기\0지우기\0닫기\0암호 보기\0암호 숨기기\0검색…\0일치하는 항목 없음\0“{text}” 만들기\01월\02월\03월\04월\05월\06월\07월\08월\09월\010월\011월\012월\0월\0화\0수\0목\0금\0토\0일\0{year}년 {month}\0이전 달\0다음 달\0오전\0오후\0시\0분\0오전/오후\0페이지네이션\0이전 페이지\0다음 페이지\0{page} 페이지\0{page} 페이지(현재)\0이동 경로\0단계\0{step}(완료)\0{step}(실패)\0날짜 선택\0기간 선택\0최솟값\0최댓값\0채도 및 밝기\0색상\0불투명도\0파일 열기\0폴더 열기\0파일 저장\0'
}

fn locale_fill(int which, ptr<locale_t> out):void {
    // A literal has nothing to free, and so have its parts.
    var text = locale_texts(which)
    var header = &text as anyptr as ptr<vec_t>
    var at = header.data as int
    var to = out as anyptr as int
    var i = 0
    for i < LOCALE_TEXTS {
        var end = at
        for *(end as anyptr as ptr<u8>) != 0 {
            end += 1
        }
        header.data = at as anyptr
        header.length = end - at
        header.capacity = end - at
        *((to + i * @sizeof(string)) as anyptr as ptr<string>) = text
        at = end + 1
        i += 1
    }
    out.week_starts_on_sunday = which != LOCALE_ZH_CN
    out.twelve_hour_clock = which != LOCALE_ZH_CN && which != LOCALE_JA
    out.day_period_first = which != LOCALE_EN
}

fn locale_of(int which):locale_t {
    var out = locale_t{}
    locale_fill(which, &out)
    return out
}

pub fn locale_en():locale_t { return locale_of(LOCALE_EN) }
pub fn locale_zh_cn():locale_t { return locale_of(LOCALE_ZH_CN) }
pub fn locale_zh_tw():locale_t { return locale_of(LOCALE_ZH_TW) }
pub fn locale_ja():locale_t { return locale_of(LOCALE_JA) }
pub fn locale_ko():locale_t { return locale_of(LOCALE_KO) }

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
    var out = locale_option_t{}
    var which = locale_which(tag)
    if which == LOCALE_NONE { return out }
    out.some = true
    locale_fill(which, &out.locale)
    return out
}

fn locale_which(string tag):int {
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
    var which = LOCALE_NONE
    if locale_eq_span(taglow, 0, lang_end, 'en') { which = LOCALE_EN }
    if locale_eq_span(taglow, 0, lang_end, 'ja') { which = LOCALE_JA }
    if locale_eq_span(taglow, 0, lang_end, 'ko') { which = LOCALE_KO }
    if locale_eq_span(taglow, 0, lang_end, 'zh') {
        which = LOCALE_ZH_CN
        var at = lang_end
        for at < end {
            if taglow[at] == 45 || taglow[at] == 95 {
                at += 1
                continue
            }
            var next = at
            for next < end {
                if taglow[next] == 45 || taglow[next] == 95 { break }
                next += 1
            }
            if locale_eq_span(taglow, at, next, 'hans') {
                which = LOCALE_ZH_CN
                break
            }
            if locale_eq_span(taglow, at, next, 'hant') || locale_eq_span(taglow, at, next, 'tw') || locale_eq_span(taglow, at, next, 'hk') || locale_eq_span(taglow, at, next, 'mo') { which = LOCALE_ZH_TW }
            at = next
        }
    }
    taglow.deinit()
    return which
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
