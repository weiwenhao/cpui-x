import allocator as ac
import cpui.src.image.{png_extent}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var v = vec<u8>.alloc(&ac.heap, 0, 0)
    [u8; 8] sig = [137,80,78,71,13,10,26,10]
    var i = 0
    for i < 8 {
        v.push(sig[i] as u8)
        i += 1
    }
    v.push(((13 >> 24) & 255) as u8); v.push(((13 >> 16) & 255) as u8); v.push(((13 >> 8) & 255) as u8); v.push(((13) & 255) as u8)
    v.push(73); v.push(72); v.push(68); v.push(82)
    v.push(((2 >> 24) & 255) as u8); v.push(((2 >> 16) & 255) as u8); v.push(((2 >> 8) & 255) as u8); v.push(((2) & 255) as u8)
    v.push(((3 >> 24) & 255) as u8); v.push(((3 >> 16) & 255) as u8); v.push(((3 >> 8) & 255) as u8); v.push(((3) & 255) as u8)
    v.push(8); v.push(6); v.push(0); v.push(0); v.push(0)
    v.push(((0 >> 24) & 255) as u8); v.push(((0 >> 16) & 255) as u8); v.push(((0 >> 8) & 255) as u8); v.push(((0) & 255) as u8)
    v.push(((0 >> 24) & 255) as u8); v.push(((0 >> 16) & 255) as u8); v.push(((0 >> 8) & 255) as u8); v.push(((0) & 255) as u8)
    v.push(73); v.push(69); v.push(78); v.push(68)
    v.push(((0 >> 24) & 255) as u8); v.push(((0 >> 16) & 255) as u8); v.push(((0 >> 8) & 255) as u8); v.push(((0) & 255) as u8)
    var e = png_extent(&v[0] as anyptr, v.len())
    check(e[0] && e[1] == 2 && e[2] == 3 && e[3] == v.len(), 'extent IHDR/IEND length')
    var bad = png_extent(&v[0] as anyptr, 4)
    check(!bad[0], 'extent cut signature')
    var cut = png_extent(&v[0] as anyptr, v.len() - 1)
    check(!cut[0], 'extent cut IEND')
    var wrong = vec<u8>.alloc(&ac.heap, 0, 0)
    wrong.push(1); wrong.push(2); wrong.push(3)
    check(!png_extent(&wrong[0] as anyptr, 3)[0], 'extent not PNG')
    v.deinit(); wrong.deinit()
    println('png_extent tests:', g_pass, 'passed,', g_fail, 'failed')
}
