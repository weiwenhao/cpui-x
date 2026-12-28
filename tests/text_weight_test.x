import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn eq(anyptr out, string expect):bool {
    var i = 0
    for i < expect.len() {
        var p = (out as int + i) as anyptr as ptr<u8>
        if *p != expect[i] as u8 { return false }
        i += 1
    }
    return true
}
fn main() {
    [u8; 16] buf = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    var n = r.font_weight_name_prefix('JetBrainsMono-Regular.ttf', &buf[0] as anyptr, 16)
    check(n == 14 && eq(&buf[0] as anyptr, 'jetbrainsmono-'), 'name prefix dash family')
    var m = r.font_weight_name_prefix('/x/YaHei.ttf', &buf[0] as anyptr, 16)
    check(m == 3 && eq(&buf[0] as anyptr, 'yah'), 'name prefix first 3')
    check(r.font_weight_name_prefix('ab', &buf[0] as anyptr, 16) == -1, 'name too short')
    check(r.font_weight_name_prefix('x/a-b.ttf', &buf[0] as anyptr, 16) == 3, 'short mid prefix uses first may')
    // Characters, not bytes: the decomposed (as on disk) Hiragino name gives ヒラキ.
    var hira = r.font_weight_name_prefix('/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc', &buf[0] as anyptr, 16)
    check(hira == 9 && eq(&buf[0] as anyptr, 'ヒラキ'), 'name prefix counts characters')
    check(r.font_weight_prefix('/a/AppleSDGothicNeo.ttc') == 'app', 'prefix string')
    check(r.font_weight_prefix('ab') == '', 'prefix string too short')
    check(r.font_weight_parent('/System/Library/Fonts/x.ttc') == '/System/Library/Fonts', 'parent dir')
    check(r.font_weight_parent('x.ttc') == '', 'parent without dir')
    check(r.font_weight_sibling_named('ヒラギノ角ゴシック W6.ttc', 'ヒラキ'), 'sibling by prefix')
    check(r.font_weight_sibling_named('/d/AppleSDGothicNeo.TTC', 'app') && r.font_weight_sibling_named('Apple Symbols.ttf', 'app'), 'sibling extension any case')
    check(!r.font_weight_sibling_named('SFNS.ttf', 'app') && !r.font_weight_sibling_named('apple.txt', 'app') && !r.font_weight_sibling_named('apple.ttfx', 'app'), 'not a sibling')
    check(r.font_weight_sibling_named('x/JetBrainsMono-Bold.otf', 'jetbrainsmono-') && !r.font_weight_sibling_named('JetBrainsMonoNL-Bold.otf', 'jetbrainsmono-'), 'sibling dash family')
    println('text_weight tests:', g_pass, 'passed,', g_fail, 'failed')
}
