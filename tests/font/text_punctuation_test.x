import cpui.src.font.{
    punctuation_contextual, punctuation_is_cjk, punctuation_letter_or_digit, punctuation_line_break,
    unicode_in_cjk_block,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(punctuation_contextual(0x201C) && punctuation_contextual(0xBF) && !punctuation_contextual(0x41), 'contextual codepoints')
    check(punctuation_line_break(10) && punctuation_line_break(0x2028) && !punctuation_line_break(32), 'line breaks')
    check(unicode_in_cjk_block(0x3002) && unicode_in_cjk_block(0x31C0) && !unicode_in_cjk_block(65), 'in_cjk_block ranges')
    check(punctuation_is_cjk(0x4E2D) && punctuation_is_cjk(0x3042) && punctuation_is_cjk(0x30A2) && punctuation_is_cjk(0xD55C), 'is_cjk Han/kana/Hangul')
    check(punctuation_is_cjk(0xFF01) && punctuation_is_cjk(0xFFE5) && !punctuation_is_cjk(0x41), 'is_cjk fullwidth')
    // harfrust script edges: Bopomofo tone marks, Hangul jamo/compat, CJK Ext I; unassigned gaps are not CJK.
    check(punctuation_is_cjk(0x2EA) && punctuation_is_cjk(0x3131) && punctuation_is_cjk(0xA960) && punctuation_is_cjk(0xFFA0) && punctuation_is_cjk(0x1B000) && punctuation_is_cjk(0x2EBF0), 'is_cjk script ranges')
    check(!punctuation_is_cjk(0x3100) && !punctuation_is_cjk(0xD7A4) && !punctuation_is_cjk(0xFADA) && !punctuation_is_cjk(0x2FA1E) && !punctuation_is_cjk(0x3134B), 'is_cjk unassigned gaps')
    check(punctuation_letter_or_digit(0x61) && punctuation_letter_or_digit(0x5A) && punctuation_letter_or_digit(0x35), 'letter_or_digit ASCII')
    check(!punctuation_letter_or_digit(0x27) && !punctuation_letter_or_digit(0x5F), 'letter_or_digit ASCII punctuation')
    check(punctuation_letter_or_digit(0xE9) && punctuation_letter_or_digit(0x4E2D) && punctuation_letter_or_digit(0x0660) && punctuation_letter_or_digit(0x02B0), 'letter_or_digit L* and Nd')
    check(!punctuation_letter_or_digit(0x2019) && !punctuation_letter_or_digit(0x0301) && !punctuation_letter_or_digit(0xB2) && !punctuation_letter_or_digit(0x2160), 'letter_or_digit excludes marks, No and Nl')
    println('text_punctuation tests:', g_pass, 'passed,', g_fail, 'failed')
}
