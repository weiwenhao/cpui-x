import cpui.src.font.{
    CHAR_VS16, CHAR_ZWJ, emoji_ignorable, emoji_keycap_base, emoji_may_join, emoji_modifier, emoji_presents_as_emoji,
    emoji_regional,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(emoji_modifier(0x1f3fb) && emoji_modifier(0x1f3ff) && !emoji_modifier(0x1f3fa), 'modifier range')
    check(emoji_regional(0x1f1e6) && !emoji_regional(0x1f1e5), 'regional range')
    check(emoji_keycap_base(53) && emoji_keycap_base(35) && emoji_keycap_base(42) && !emoji_keycap_base(65), 'keycap base')
    check(emoji_ignorable(CHAR_VS16) && emoji_ignorable(CHAR_ZWJ) && !emoji_ignorable(65), 'ignorable')
    check(emoji_may_join(65, CHAR_VS16) && emoji_may_join(CHAR_ZWJ, 0x1f600), 'may join')
    check(emoji_may_join(0x1f1e6, 0x1f1e7) && !emoji_may_join(65, 66), 'regional may join')
    check(emoji_presents_as_emoji('😀') && !emoji_presents_as_emoji('a'), 'presents_as_emoji non-ascii/plain ascii')
    check(emoji_presents_as_emoji('1️⃣') && !emoji_presents_as_emoji('a'), 'presents_as_emoji keycap')
    check(!emoji_presents_as_emoji('☺︎'), 'presents_as_emoji VS15 text')
    println('text_emoji tests:', g_pass, 'passed,', g_fail, 'failed')
}
