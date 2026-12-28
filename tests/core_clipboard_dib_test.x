import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn u32le(anyptr p, int at):u32 {
    var b0 = *( (p as int + at) as anyptr as ptr<u8> )
    var b1 = *( (p as int + at + 1) as anyptr as ptr<u8> )
    var b2 = *( (p as int + at + 2) as anyptr as ptr<u8> )
    var b3 = *( (p as int + at + 3) as anyptr as ptr<u8> )
    return (b0 as u32) | ((b1 as u32) << 8) | ((b2 as u32) << 16) | ((b3 as u32) << 24)
}
fn main() {
    [u8; 8] rgba = [255,0,0,255, 0,0,255,128]
    var dib = core.clipboard_rgba_dib(2, 1, &rgba[0] as anyptr)
    check(dib.len() == 132, 'DIB len header 124 + 2 pixels')
    var p = &dib[0] as anyptr
    check(u32le(p, 0) == 124 && u32le(p, 4) == 2 && u32le(p, 8) == 1, 'BITMAPV5 size/width/height')
    check(u32le(p, 16) == 3 && u32le(p, 20) == 8, 'bitfields compression + image size')
    check(u32le(p, 40) == 0xff0000 && u32le(p, 52) == 0xff000000, 'mask RGBA')
    check(dib[124] == 0 && dib[125] == 0 && dib[126] == 255 && dib[127] == 255, 'pixel 0 BGRA')
    check(dib[128] == 255 && dib[130] == 0 && dib[131] == 128, 'pixel 1 blue + alpha')
    var dec = core.clipboard_dib_rgba(&dib[0] as anyptr, dib.len())
    check(dec.ok && dec.width == 2 && dec.height == 1 && dec.rgba.len() == 8, 'DIB roundtrip extent')
    check(dec.rgba[0] == 255 && dec.rgba[1] == 0 && dec.rgba[2] == 0 && dec.rgba[3] == 255, 'DIB roundtrip red')
    check(dec.rgba[4] == 0 && dec.rgba[6] == 255 && dec.rgba[7] == 128, 'DIB roundtrip blue alpha')
    var empty = core.clipboard_dib_rgba(&dib[0] as anyptr, 10)
    check(!empty.ok, 'DIB short rejected')
    // 2^31 - 1 by -2^31 pixels: their number and that of their bytes are more than 63 bits hold.
    [u8; 40] vast = [40,0,0,0, 255,255,255,127, 0,0,0,128, 1,0, 24,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0]
    check(!core.clipboard_dib_rgba(&vast[0] as anyptr, 40).ok, 'DIB of too many pixels rejected')
    dec.rgba.deinit()
    dib.deinit()
    println('core_clipboard_dib tests:', g_pass, 'passed,', g_fail, 'failed')
}
