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
    println('I|/System/Library/Fonts/SFIndia.ttc|0|0|')
    run('/System/Library/Fonts/SFIndia.ttc', 0, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (6062) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|0|1|0 6062')
    run('/System/Library/Fonts/SFIndia.ttc', 0, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9830) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|0|2|-9830 -9830')
    run('/System/Library/Fonts/SFIndia.ttc', 0, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (16384) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|0|3|0 16384')
    run('/System/Library/Fonts/SFIndia.ttc', 0, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/SFIndia.ttc|4|0|')
    run('/System/Library/Fonts/SFIndia.ttc', 4, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (6062) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|4|1|0 6062')
    run('/System/Library/Fonts/SFIndia.ttc', 4, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9830) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|4|2|-9830 -9830')
    run('/System/Library/Fonts/SFIndia.ttc', 4, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (16384) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|4|3|0 16384')
    run('/System/Library/Fonts/SFIndia.ttc', 4, 3, c)
    c = r.font_coords_t{}
    c.count = 0
    println('I|/System/Library/Fonts/SFIndia.ttc|8|0|')
    run('/System/Library/Fonts/SFIndia.ttc', 8, 0, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (6062) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|8|1|0 6062')
    run('/System/Library/Fonts/SFIndia.ttc', 8, 1, c)
    c = r.font_coords_t{}
    c.v[0] = (-9830) as i16
    c.v[1] = (-9830) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|8|2|-9830 -9830')
    run('/System/Library/Fonts/SFIndia.ttc', 8, 2, c)
    c = r.font_coords_t{}
    c.v[0] = (0) as i16
    c.v[1] = (16384) as i16
    c.count = 2
    println('I|/System/Library/Fonts/SFIndia.ttc|8|3|0 16384')
    run('/System/Library/Fonts/SFIndia.ttc', 8, 3, c)
}
