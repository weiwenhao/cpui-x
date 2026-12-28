import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.punctuation_contextual(0x201C) && r.punctuation_contextual(0xBF) && !r.punctuation_contextual(0x41), 'contextual codepoints')
    check(r.punctuation_line_break(10) && r.punctuation_line_break(0x2028) && !r.punctuation_line_break(32), 'line breaks')
    check(r.unicode_in_cjk_block(0x3002) && r.unicode_in_cjk_block(0x31C0) && !r.unicode_in_cjk_block(65), 'in_cjk_block ranges')
    check(r.punctuation_is_cjk(0x4E2D) && r.punctuation_is_cjk(0x3042) && r.punctuation_is_cjk(0x30A2) && r.punctuation_is_cjk(0xD55C), 'is_cjk Han/kana/Hangul')
    check(r.punctuation_is_cjk(0xFF01) && r.punctuation_is_cjk(0xFFE5) && !r.punctuation_is_cjk(0x41), 'is_cjk fullwidth')
    // harfrust script edges: Bopomofo tone marks, Hangul jamo/compat, CJK Ext I; unassigned gaps are not CJK.
    check(r.punctuation_is_cjk(0x2EA) && r.punctuation_is_cjk(0x3131) && r.punctuation_is_cjk(0xA960) && r.punctuation_is_cjk(0xFFA0) && r.punctuation_is_cjk(0x1B000) && r.punctuation_is_cjk(0x2EBF0), 'is_cjk script ranges')
    check(!r.punctuation_is_cjk(0x3100) && !r.punctuation_is_cjk(0xD7A4) && !r.punctuation_is_cjk(0xFADA) && !r.punctuation_is_cjk(0x2FA1E) && !r.punctuation_is_cjk(0x3134B), 'is_cjk unassigned gaps')
    check(r.punctuation_letter_or_digit(0x61) && r.punctuation_letter_or_digit(0x5A) && r.punctuation_letter_or_digit(0x35), 'letter_or_digit ASCII')
    check(!r.punctuation_letter_or_digit(0x27) && !r.punctuation_letter_or_digit(0x5F), 'letter_or_digit ASCII punctuation')
    check(r.punctuation_letter_or_digit(0xE9) && r.punctuation_letter_or_digit(0x4E2D) && r.punctuation_letter_or_digit(0x0660) && r.punctuation_letter_or_digit(0x02B0), 'letter_or_digit L* and Nd')
    check(!r.punctuation_letter_or_digit(0x2019) && !r.punctuation_letter_or_digit(0x0301) && !r.punctuation_letter_or_digit(0xB2) && !r.punctuation_letter_or_digit(0x2160), 'letter_or_digit excludes marks, No and Nl')
    println('text_punctuation tests:', g_pass, 'passed,', g_fail, 'failed')
}
