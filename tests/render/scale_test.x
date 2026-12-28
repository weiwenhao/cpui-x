import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    // 2x2 red/green/blue/white -> 1x1 average (straight alpha)
    [u8; 16] px = [255,0,0,255, 0,255,0,255, 0,0,255,255, 255,255,255,255]
    var out = r.scale_rgba(&px[0] as anyptr, 2, 0, 0, 2, 2, 1, 1)
    check(out.len() == 4, 'downscale output len')
    check(out[0] >= 127 && out[0] <= 128, 'downscale red average')
    check(out[1] >= 127 && out[1] <= 128 && out[2] >= 127 && out[2] <= 128, 'downscale g/b average')
    check(out[3] == 255, 'downscale alpha average')
    // upscale 1x1 -> 2x2 nearest neighbour
    [u8; 4] one = [10, 20, 30, 255]
    var up = r.scale_rgba(&one[0] as anyptr, 1, 0, 0, 1, 1, 2, 2)
    check(up.len() == 16 && up[0] == 10 && up[15] == 255, 'upscale nearest')
    // transparent source stays transparent
    [u8; 4] clear = [0, 0, 0, 0]
    var c = r.scale_rgba(&clear[0] as anyptr, 1, 0, 0, 1, 1, 1, 1)
    check(c.len() == 4 && c[3] == 0, 'clear stays clear')
    println('scale tests:', g_pass, 'passed,', g_fail, 'failed')
}
