import cpui.src.font.{font_weight_name_prefix, font_weight_named_file, font_weight_parent, font_weight_prefix, font_weight_sibling_named}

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
    var n = font_weight_name_prefix('JetBrainsMono-Regular.ttf', &buf[0] as anyptr, 16)
    check(n == 14 && eq(&buf[0] as anyptr, 'jetbrainsmono-'), 'name prefix dash family')
    var m = font_weight_name_prefix('/x/YaHei.ttf', &buf[0] as anyptr, 16)
    check(m == 3 && eq(&buf[0] as anyptr, 'yah'), 'name prefix first 3')
    check(font_weight_name_prefix('ab', &buf[0] as anyptr, 16) == -1, 'name too short')
    check(font_weight_name_prefix('x/a-b.ttf', &buf[0] as anyptr, 16) == 3, 'short mid prefix uses first may')
    // Characters, not bytes: the decomposed (as on disk) Hiragino name gives ヒラキ.
    var hira = font_weight_name_prefix('/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc', &buf[0] as anyptr, 16)
    check(hira == 9 && eq(&buf[0] as anyptr, 'ヒラキ'), 'name prefix counts characters')
    check(font_weight_prefix('/a/AppleSDGothicNeo.ttc') == 'app', 'prefix string')
    check(font_weight_prefix('ab') == '', 'prefix string too short')
    check(font_weight_parent('/System/Library/Fonts/x.ttc') == '/System/Library/Fonts', 'parent dir')
    check(font_weight_parent('x.ttc') == '', 'parent without dir')
    check(font_weight_sibling_named('ヒラギノ角ゴシック W6.ttc', 'ヒラキ'), 'sibling by prefix')
    check(font_weight_sibling_named('/d/AppleSDGothicNeo.TTC', 'app') && font_weight_sibling_named('Apple Symbols.ttf', 'app'), 'sibling extension any case')
    check(!font_weight_sibling_named('SFNS.ttf', 'app') && !font_weight_sibling_named('apple.txt', 'app') && !font_weight_sibling_named('apple.ttfx', 'app'), 'not a sibling')
    check(font_weight_sibling_named('x/JetBrainsMono-Bold.otf', 'jetbrainsmono-') && !font_weight_sibling_named('JetBrainsMonoNL-Bold.otf', 'jetbrainsmono-'), 'sibling dash family')
    check(font_weight_named_file('/f/a-b/NotoSans-Regular.ttf', 600.0 as f32) == '/f/a-b/NotoSans-SemiBold.ttf', 'file named after the weight')
    check(font_weight_named_file('Some-Sans-Bold.otf', 100.0 as f32) == 'Some-Sans-Thin.otf', 'name after the last dash')
    check(font_weight_named_file('/f/NotoSans-Regular.ttf', 650.0 as f32) == '' && font_weight_named_file('/f/NotoSans-Regular.ttf', 1000.0 as f32) == '', 'no name for the weight')
    check(font_weight_named_file('/f/NotoSans-Italic.ttf', 600.0 as f32) == '' && font_weight_named_file('/a-Regular/arial.ttf', 600.0 as f32) == '' && font_weight_named_file('/f/x-Regular', 600.0 as f32) == '', 'own name is not one of a weight')
    println('text_weight tests:', g_pass, 'passed,', g_fail, 'failed')
}
