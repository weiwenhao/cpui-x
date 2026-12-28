import cpui.src.image.{png_encode, png_extent}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    [u8; 8] rgba = [255,0,0,255, 0,255,0,128]
    var p = png_encode(2, 1, &rgba[0] as anyptr, 8)
    var e = png_extent(&p[0] as anyptr, p.len())
    check(e[0] && e[1] == 2 && e[2] == 1 && e[3] == p.len(), 'encoded PNG extent')
    check(p.len() > 60 && p[0] == 137 && p[1] == 80, 'PNG signature')
    // IHDR color type at 8+8+8+9 = 33 => RGBA (6), bit depth 8 at 32
    check(p[24] == 8 && p[25] == 6, 'IHDR 8-bit RGBA when alpha')
    var opaque = png_encode(1, 1, &rgba[0] as anyptr, 4)
    check(opaque[25] == 2, 'IHDR RGB when opaque')
    var bad = png_encode(2, 2, &rgba[0] as anyptr, 8)
    check(bad.len() == 0, 'png_encode rejects mismatched rgba length')
    p.deinit(); opaque.deinit(); bad.deinit()
    println('png_encode tests:', g_pass, 'passed,', g_fail, 'failed')
}
