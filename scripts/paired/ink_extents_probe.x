import cpui.render as r
import allocator as ac
import libc

fn bits(f32 v):u32 {
    var x = v
    var p = &x as anyptr
    return *(p as ptr<u32>)
}

fn run(string path, int index, int k, r.font_coords_t coords) {
    var file = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    libc.fseek(file, 0 as i64, libc.SEEK_END)
    var length = libc.ftell(file) as int
    libc.fseek(file, 0 as i64, libc.SEEK_SET)
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, length)
    libc.fread(&bytes[0] as anyptr, 1 as u64, length as u64, file)
    libc.fclose(file)
    var f = r.font_sfnt_open(&bytes[0] as anyptr, length, index as u32)
    var g = 0
    for g < f.num_glyphs {
        var top = r.font_bounds_top(f, g as u16, coords)
        var adv = r.font_bounds_advance(f, g as u16, coords)
        println(k, '|', g, '|', bits(top), '|', bits(adv))
        g += 1
    }
}

fn main() {
    var c = r.font_coords_t{}
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/Skia.ttf|0|0|')
    run('/System/Library/Fonts/Supplemental/Skia.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (6063) as i16
    c.count = 2
    println('I|/System/Library/Fonts/Supplemental/Skia.ttf|0|1|6062 6063')
    run('/System/Library/Fonts/Supplemental/Skia.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9830) as i16
    c.count = 2
    println('I|/System/Library/Fonts/Supplemental/Skia.ttf|0|2|-9830 -9830')
    run('/System/Library/Fonts/Supplemental/Skia.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (16384) as i16
    c.count = 2
    println('I|/System/Library/Fonts/Supplemental/Skia.ttf|0|3|16384 16384')
    run('/System/Library/Fonts/Supplemental/Skia.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/NewYork.ttf|0|0|')
    run('/System/Library/Fonts/NewYork.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (6062) as i16
    c.v[2] = (6062) as i16
    c.count = 3
    println('I|/System/Library/Fonts/NewYork.ttf|0|1|0 6062 6062')
    run('/System/Library/Fonts/NewYork.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-6467) as i16
    c.v[1] = (14746) as i16
    c.v[2] = (14746) as i16
    c.count = 3
    println('I|/System/Library/Fonts/NewYork.ttf|0|2|-6467 14746 14746')
    run('/System/Library/Fonts/NewYork.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (16384) as i16
    c.v[2] = (16384) as i16
    c.count = 3
    println('I|/System/Library/Fonts/NewYork.ttf|0|3|0 16384 16384')
    run('/System/Library/Fonts/NewYork.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/SFNS.ttf|0|0|')
    run('/System/Library/Fonts/SFNS.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (6062) as i16
    c.v[2] = (6062) as i16
    c.v[3] = (6062) as i16
    c.count = 4
    println('I|/System/Library/Fonts/SFNS.ttf|0|1|6062 6062 6062 6062')
    run('/System/Library/Fonts/SFNS.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9175) as i16
    c.v[2] = (14746) as i16
    c.v[3] = (-9830) as i16
    c.count = 4
    println('I|/System/Library/Fonts/SFNS.ttf|0|2|-9830 -9175 14746 -9830')
    run('/System/Library/Fonts/SFNS.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (16384) as i16
    c.v[2] = (16384) as i16
    c.v[3] = (16384) as i16
    c.count = 4
    println('I|/System/Library/Fonts/SFNS.ttf|0|3|16384 16384 16384 16384')
    run('/System/Library/Fonts/SFNS.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/SFNSMono.ttf|0|0|')
    run('/System/Library/Fonts/SFNSMono.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (6062) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFNSMono.ttf|0|1|6062 6062')
    run('/System/Library/Fonts/SFNSMono.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (14746) as i16
    c.v[1] = (14746) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFNSMono.ttf|0|2|14746 14746')
    run('/System/Library/Fonts/SFNSMono.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (16384) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFNSMono.ttf|0|3|16384 16384')
    run('/System/Library/Fonts/SFNSMono.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/ThonburiUI.ttc|0|0|')
    run('/System/Library/Fonts/ThonburiUI.ttc', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.count = 1
    println('I|/System/Library/Fonts/ThonburiUI.ttc|0|1|6062')
    run('/System/Library/Fonts/ThonburiUI.ttc', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.count = 1
    println('I|/System/Library/Fonts/ThonburiUI.ttc|0|2|-9830')
    run('/System/Library/Fonts/ThonburiUI.ttc', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.count = 1
    println('I|/System/Library/Fonts/ThonburiUI.ttc|0|3|16384')
    run('/System/Library/Fonts/ThonburiUI.ttc', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/ADTNumeric.ttc|1|0|')
    run('/System/Library/Fonts/ADTNumeric.ttc', 1, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (0) as i16
    c.v[2] = (6062) as i16
    c.v[3] = (6062) as i16
    c.count = 4
    println('I|/System/Library/Fonts/ADTNumeric.ttc|1|1|6062 0 6062 6062')
    run('/System/Library/Fonts/ADTNumeric.ttc', 1, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (14746) as i16
    c.v[1] = (-9830) as i16
    c.v[2] = (-9830) as i16
    c.v[3] = (14746) as i16
    c.count = 4
    println('I|/System/Library/Fonts/ADTNumeric.ttc|1|2|14746 -9830 -9830 14746')
    run('/System/Library/Fonts/ADTNumeric.ttc', 1, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (0) as i16
    c.v[2] = (16384) as i16
    c.v[3] = (16384) as i16
    c.count = 4
    println('I|/System/Library/Fonts/ADTNumeric.ttc|1|3|16384 0 16384 16384')
    run('/System/Library/Fonts/ADTNumeric.ttc', 1, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/STIXTwoText.ttf|0|0|')
    run('/System/Library/Fonts/Supplemental/STIXTwoText.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (5743) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/STIXTwoText.ttf|0|1|5743')
    run('/System/Library/Fonts/Supplemental/STIXTwoText.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (14573) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/STIXTwoText.ttf|0|2|14573')
    run('/System/Library/Fonts/Supplemental/STIXTwoText.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/STIXTwoText.ttf|0|3|16384')
    run('/System/Library/Fonts/Supplemental/STIXTwoText.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/KefaIII.ttf|0|0|')
    run('/System/Library/Fonts/Supplemental/KefaIII.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (4619) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/KefaIII.ttf|0|1|4619')
    run('/System/Library/Fonts/Supplemental/KefaIII.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/KefaIII.ttf|0|2|-9830')
    run('/System/Library/Fonts/Supplemental/KefaIII.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/KefaIII.ttf|0|3|16384')
    run('/System/Library/Fonts/Supplemental/KefaIII.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/SFCompact.ttf|0|0|')
    run('/System/Library/Fonts/SFCompact.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (6062) as i16
    c.v[2] = (0) as i16
    c.count = 3
    println('I|/System/Library/Fonts/SFCompact.ttf|0|1|6062 6062 0')
    run('/System/Library/Fonts/SFCompact.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (14746) as i16
    c.v[1] = (14746) as i16
    c.v[2] = (-9830) as i16
    c.count = 3
    println('I|/System/Library/Fonts/SFCompact.ttf|0|2|14746 14746 -9830')
    run('/System/Library/Fonts/SFCompact.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (16384) as i16
    c.v[2] = (0) as i16
    c.count = 3
    println('I|/System/Library/Fonts/SFCompact.ttf|0|3|16384 16384 0')
    run('/System/Library/Fonts/SFCompact.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf|0|0|')
    run('/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf|0|1|6062')
    run('/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf|0|2|-9830')
    run('/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.count = 1
    println('I|/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf|0|3|16384')
    run('/System/Library/Fonts/Supplemental/NotoSansSyriac-Regular.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/SFArabic.ttf|0|0|')
    run('/System/Library/Fonts/SFArabic.ttf', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (6062) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFArabic.ttf|0|1|6062 6062')
    run('/System/Library/Fonts/SFArabic.ttf', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9830) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFArabic.ttf|0|2|-9830 -9830')
    run('/System/Library/Fonts/SFArabic.ttf', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (16384) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFArabic.ttf|0|3|16384 16384')
    run('/System/Library/Fonts/SFArabic.ttf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/CJKSymbolsFallback.ttc|0|0|')
    run('/System/Library/Fonts/CJKSymbolsFallback.ttc', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (6062) as i16
    c.v[1] = (0) as i16
    c.count = 2
    println('I|/System/Library/Fonts/CJKSymbolsFallback.ttc|0|1|6062 0')
    run('/System/Library/Fonts/CJKSymbolsFallback.ttc', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9830) as i16
    c.count = 2
    println('I|/System/Library/Fonts/CJKSymbolsFallback.ttc|0|2|-9830 -9830')
    run('/System/Library/Fonts/CJKSymbolsFallback.ttc', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (16384) as i16
    c.v[1] = (0) as i16
    c.count = 2
    println('I|/System/Library/Fonts/CJKSymbolsFallback.ttc|0|3|16384 0')
    run('/System/Library/Fonts/CJKSymbolsFallback.ttc', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/KohinoorGujarati.ttc|0|0|')
    run('/System/Library/Fonts/KohinoorGujarati.ttc', 0, 0, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/KohinoorGujarati.ttc|0|1|')
    run('/System/Library/Fonts/KohinoorGujarati.ttc', 0, 1, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/KohinoorGujarati.ttc|0|2|')
    run('/System/Library/Fonts/KohinoorGujarati.ttc', 0, 2, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/KohinoorGujarati.ttc|0|3|')
    run('/System/Library/Fonts/KohinoorGujarati.ttc', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf|0|0|')
    run('/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf', 0, 0, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf|0|1|')
    run('/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf', 0, 1, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf|0|2|')
    run('/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf', 0, 2, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf|0|3|')
    run('/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/Charter.ttc|0|0|')
    run('/System/Library/Fonts/Supplemental/Charter.ttc', 0, 0, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/Charter.ttc|0|1|')
    run('/System/Library/Fonts/Supplemental/Charter.ttc', 0, 1, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/Charter.ttc|0|2|')
    run('/System/Library/Fonts/Supplemental/Charter.ttc', 0, 2, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Supplemental/Charter.ttc|0|3|')
    run('/System/Library/Fonts/Supplemental/Charter.ttc', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Courier.ttc|0|0|')
    run('/System/Library/Fonts/Courier.ttc', 0, 0, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Courier.ttc|0|1|')
    run('/System/Library/Fonts/Courier.ttc', 0, 1, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Courier.ttc|0|2|')
    run('/System/Library/Fonts/Courier.ttc', 0, 2, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/Courier.ttc|0|3|')
    run('/System/Library/Fonts/Courier.ttc', 0, 3, c)
}
