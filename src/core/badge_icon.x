mod core

import allocator as ac
import cpui.src.font.{font_ui}
import cpui.src.render

// Port of crates/cpui/src/platform/badge_icon.rs: the badge drawn as an icon, for systems that
// show the application badge as an image over its taskbar button (Windows). macOS shows the
// badge as the Dock tile's label instead (apple/dock.rs set_badge, platform_native_set_badge).

// Smallest text, in pixels, before the text is cut instead.
const BADGE_ICON_MIN_TEXT = 6.0

// White on black gives each pixel's coverage in any channel.
fn badge_icon_coverage(ptr<offscreen_t> o):vec<f32> {
    var image = o.snapshot()
    var out = vec<f32>.alloc(&ac.heap, 0.0 as f32, image.pixels.len())
    var i = 0
    for i < image.pixels.len() {
        out[i] = (image.pixels[i] & (0xff as u32)) as f32 / 255.0
        i += 1
    }
    return out
}

fn badge_icon_channel(f32 from, f32 to, f32 t):u32 {
    var v = (from + (to - from) * t) * 255.0
    return (v + 0.5) as u32
}

// badge_icon::draw: `text` centered on a disc of `fill` in a `size` × `size` pixel square, in
// `ink`, bold, as straight-alpha ARGB pixels from the top left. Text too wide for the disc is
// made smaller. False if no pixels could be drawn.
pub fn badge_icon_draw(string text, u32 size, render.color_t fill, render.color_t ink):(bool, vec<u32>) {
    var side = size as f32
    var o = offscreen_new(side, side, 1.0).background(render.color_hex(0 as u32))
    var white = render.color_hex(0xffffff as u32)
    var f = o.begin()
    f.rounded(render.rect_new(0.0, 0.0, side, side), side / 2.0, white)
    o.end()
    var disc = badge_icon_coverage(&o)
    o.invalidate()
    var g = o.begin()
    var bounds = g.bounds
    g.rect(bounds, render.color_hex(0 as u32))
    // Inside the disc's inscribed square, so corners of wide text stay on it.
    var room = side * 0.8
    var font = font_ui(side * 0.7).bold()
    var width = g.measure(font, text)
    if width > room {
        var smaller = font.size * room / width
        if smaller < BADGE_ICON_MIN_TEXT { smaller = BADGE_ICON_MIN_TEXT }
        font.size = smaller
    }
    width = g.measure(font, text)
    if width > room { width = room }
    var baseline = (side + g.metrics(font).cap_height) / 2.0
    g.text(font, (side - width) / 2.0, baseline, text, white, bounds)
    o.end()
    var glyphs = badge_icon_coverage(&o)
    var n = disc.len()
    if n == 0 || glyphs.len() != n { return (false, vec<u32>.alloc(&ac.heap, 0 as u32, 0)) }
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var i = 0
    for i < n {
        var t = glyphs[i]
        var a = (disc[i] * 255.0 + 0.5) as u32
        var r = badge_icon_channel(fill.r, ink.r, t)
        var gr = badge_icon_channel(fill.g, ink.g, t)
        var b = badge_icon_channel(fill.b, ink.b, t)
        pixels[i] = (a << 24) | (r << 16) | (gr << 8) | b
        i += 1
    }
    return (true, pixels)
}
