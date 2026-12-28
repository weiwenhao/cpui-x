mod render

// Port of cpui-render/src/png.rs extent(): PNG signature + IHDR dimensions and
// total length up to and including IEND. No CRC/compression is checked here,
// matching CPUI; decode/encode follow.

fn png_u32be(anyptr p, int at):int {
    var a = *( (p as int + at) as anyptr as ptr<u8> )
    var b = *( (p as int + at + 1) as anyptr as ptr<u8> )
    var c = *( (p as int + at + 2) as anyptr as ptr<u8> )
    var d = *( (p as int + at + 3) as anyptr as ptr<u8> )
    return ((a as int) << 24) | ((b as int) << 16) | ((c as int) << 8) | (d as int)
}

fn png_kind_is(anyptr p, int at, string kind):bool {
    var i = 0
    for i < 4 {
        if *( (p as int + at + i) as anyptr as ptr<u8> ) != kind[i] { return false }
        i += 1
    }
    return true
}

pub fn png_extent(anyptr data, int len):(bool, u32, u32, int) {
    [u8; 8] sig = [137,80,78,71,13,10,26,10]
    if len < 8 { return (false, 0, 0, 0) }
    var i = 0
    for i < 8 {
        if *( (data as int + i) as anyptr as ptr<u8> ) != sig[i] as u8 { return (false, 0, 0, 0) }
        i += 1
    }
    var at = 8
    if at + 25 > len { return (false, 0, 0, 0) }
    if !png_kind_is(data, at + 4, 'IHDR') { return (false, 0, 0, 0) }
    var width = png_u32be(data, at + 8)
    var height = png_u32be(data, at + 12)
    var ended = false
    for at + 8 <= len {
        var length = png_u32be(data, at)
        if length < 0 || at + 12 + length > len { break }
        var end = at + 12 + length
        if png_kind_is(data, at + 4, 'IEND') { ended = true; at = end; break }
        at = end
    }
    if !ended || width <= 0 || height <= 0 { return (false, 0, 0, 0) }
    return (true, width as u32, height as u32, at)
}
