import allocator as ac
import cpui.core as core
import cpui.render as render

// Micro benchmark of the glyph coverage blend: 12x16 glyphs with text-like coverage, one call per row.
const GW = 12
const GH = 16
const STRIDE = 800
const GLYPHS = 20000

fn main() {
    var cov = vec<u8>.alloc(&ac.heap, 0 as u8, GW * GH)
    var seed = 12345 as u32
    var i = 0
    for i < GW * GH {
        seed = seed * 1103515245 as u32 + 12345 as u32
        var r = (seed >> 16) & 0xff as u32
        var v = 0 as u32
        if r >= 140 as u32 { v = (r - 140 as u32) * 2 as u32 }
        if r >= 230 as u32 { v = 255 as u32 }
        cov[i] = v as u8
        i += 1
    }
    var pix = vec<u32>.alloc(&ac.heap, 0xff202020 as u32, STRIDE * 64)
    var pbase = (&pix[0]) as anyptr as int
    var cbase = (&cov[0]) as anyptr as int
    var round = 0
    for round < 6 {
        var start = core.monotonic_now_ns()
        var g = 0
        var sink = 0
        for g < GLYPHS {
            var x = (g * 13) % 700
            var y = (g * 7) % 40
            var row = 0
            for row < GH {
                var dst = (pbase + ((y + row) * STRIDE + x) * 4) as anyptr
                var src = (cbase + row * GW) as anyptr
                sink += render.mix_coverage(dst, src, GW, 0xffe0e0e0 as u32, 0)
                row += 1
            }
            g += 1
        }
        var elapsed = core.monotonic_now_ns() - start
        println('nax ns/pixel', (elapsed as f64) / ((GLYPHS * GW * GH) as f64), sink)
        round += 1
    }
}
