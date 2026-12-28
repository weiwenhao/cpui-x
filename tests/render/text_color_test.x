import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var dark = r.color_hex(0x000000)
    var light = r.color_hex(0xffffff)
    check(!r.text_is_light_ink(dark) && r.text_is_light_ink(light), 'text is_light_ink luminance')
    check(r.text_is_light_ink(r.color_hex(0x808080)) && !r.text_is_light_ink(r.color_hex(0xff0000)), 'is_light_ink threshold')
    var gd = r.text_gamma_table_dark(true)
    var gl = r.text_gamma_table_dark(false)
    check(gd.len() == 256 && gd[0] == 0 && gd[255] == 255 && gl[128] <= gd[128], 'text gamma coverage table')
    check(gd[128] > 128, 'light ink gamma thickens coverage')
    println('text_color tests:', g_pass, 'passed,', g_fail, 'failed')
}
