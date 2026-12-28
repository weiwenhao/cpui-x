import cpui.src.core
import cpui.src.font.{font_ui}
import cpui.src.render as r

// Lines of text on a canvas that keeps its alpha, over an opaque, a half clear and a clear ground: as the renderer draws
// them, glyph by glyph where they stand, as kept lines and with threads, they give what their glyphs give when each is
// blended by itself with what is there. Most of the glyphs are narrower than the eight pixels the blending works in.

int g_pass = 0
int g_fail = 0

fn check(bool cond, string label):void {
    if cond {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', label)
    }
}

const WIDTH = 330
const HEIGHT = 400
const LINES = 5
const FRAMES = 6

// The glyphs of the last one touch, so that pixels between them are covered twice.
fn line(int i):string {
    [string; 5] all = ['il.i:l!|.,\'i', 'Wave AV fi, il', '1:1.1 ill jilt', 'The quick brown fox jumps over it', '____ مرحبا ____']
    return all[i]
}

// Where the opaque ground ends, and the half clear one: the rest of a row is clear.
const OPAQUE_END = 110.0
const HALF_END = 220.0

fn draw(ptr<core.offscreen_t> o, r.color_t ink, bool plain):void {
    // As a window draws: lines are kept and threads are given work only there, not between begin and end.
    var fonts = o.fonts()
    o.target.glyphs.sync_fonts(fonts)
    o.target.state.invalidate()
    if o.target.begin_planned() == 0 { return }
    var f = o.target.frame_for_rect(0)
    f.fonts = fonts
    f.rect(r.rect_new(0.0, 0.0, OPAQUE_END, HEIGHT as f32), r.color_hex(0x1e293b))
    f.rect(r.rect_new(OPAQUE_END, 0.0, HALF_END - OPAQUE_END, HEIGHT as f32), r.color_hex(0x3574f0).alpha(0.5 as f32))
    if plain {
        // Nothing is known of the ground, so no line is taken to stand over one color.
        f.canvas.surface.touch(r.irect_new(0, 0, o.target.width, o.target.height))
        f.canvas.surface = null
        o.target.glyphs.strips.set_off(true)
    }
    var i = 0
    for i < LINES * 6 {
        // Within each ground and over the edges between them.
        var x = 4.0 + ((i % 6) as f32) * 54.3
        var size = 9.0 + ((i / 6) as f32) * 2.5
        f.text(font_ui(size), x, 12.0 + (i as f32) * 12.9, line(i / 6), ink, f.bounds)
        i += 1
    }
    o.end()
}

fn compare(f32 scale, r.color_t ink, string name):void {
    var plain = core.offscreen_new(WIDTH as f32, HEIGHT as f32, scale).with_threads(1)
    var one = core.offscreen_new(WIDTH as f32, HEIGHT as f32, scale).with_threads(1)
    var four = core.offscreen_new(WIDTH as f32, HEIGHT as f32, scale).with_threads(4)
    plain.target.state.set_transparent(true)
    one.target.state.set_transparent(true)
    four.target.state.set_transparent(true)
    var bad = 0
    var frame = 0
    for frame < FRAMES {
        draw(&plain, ink, true)
        draw(&one, ink, false)
        draw(&four, ink, false)
        var i = 0
        for i < plain.target.pixels.len() {
            var want = plain.target.pixels[i]
            if one.target.pixels[i] != want || four.target.pixels[i] != want { bad += 1 }
            i += 1
        }
        frame += 1
    }
    check(bad == 0, name)
    check(one.target.glyphs.strips.kept() > 0, 'lines are kept')
    // What holds whichever way it is drawn: an opaque ground stays opaque, and white over nothing has its coverage in
    // all four channels.
    var clear = 0
    var uneven = 0
    var part = 0
    var row = one.target.width as int
    var opaque_end = (OPAQUE_END * scale) as int
    var half_end = (HALF_END * scale) as int
    var k = 0
    for k < one.target.pixels.len() {
        var p = one.target.pixels[k]
        var x = k % row
        k += 1
        if x < opaque_end {
            if (p >> 24) != 255 { clear += 1 }
        } else if x >= half_end {
            if (p >> 24) != 0 && (p >> 24) != 255 { part += 1 }
            if ink.r == 1.0 && ink.g == 1.0 && ink.b == 1.0 && p != (p >> 24) * 0x01010101 { uneven += 1 }
        }
    }
    check(clear == 0, 'an opaque ground stays opaque')
    check(uneven == 0, 'white over nothing is its coverage')
    check(part > 200, 'there are pixels partly covered over nothing')
}

fn main() {
    compare(1.0, r.color_hex(0xffffff), 'opaque text is drawn the same in every way')
    compare(2.0, r.color_hex(0xffffff), 'and at twice the size')
    compare(1.0, r.color_hex(0xffcc00).alpha(0.6 as f32), 'so is text that lets the ground through')
    println('text_alpha tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
