import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.emoji_modifier(0x1f3fb) && r.emoji_modifier(0x1f3ff) && !r.emoji_modifier(0x1f3fa), 'modifier range')
    check(r.emoji_regional(0x1f1e6) && !r.emoji_regional(0x1f1e5), 'regional range')
    check(r.emoji_keycap_base(53) && r.emoji_keycap_base(35) && r.emoji_keycap_base(42) && !r.emoji_keycap_base(65), 'keycap base')
    check(r.emoji_ignorable(r.CHAR_VS16) && r.emoji_ignorable(r.CHAR_ZWJ) && !r.emoji_ignorable(65), 'ignorable')
    check(r.emoji_may_join(65, r.CHAR_VS16) && r.emoji_may_join(r.CHAR_ZWJ, 0x1f600), 'may join')
    check(r.emoji_may_join(0x1f1e6, 0x1f1e7) && !r.emoji_may_join(65, 66), 'regional may join')
    check(r.emoji_presents_as_emoji('😀') && !r.emoji_presents_as_emoji('a'), 'presents_as_emoji non-ascii/plain ascii')
    check(r.emoji_presents_as_emoji('1️⃣') && !r.emoji_presents_as_emoji('a'), 'presents_as_emoji keycap')
    check(!r.emoji_presents_as_emoji('☺︎'), 'presents_as_emoji VS15 text')
    println('text_emoji tests:', g_pass, 'passed,', g_fail, 'failed')
}
