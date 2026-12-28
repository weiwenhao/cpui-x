import cpui.core as core
import cpui.render as render
import cpui.testkit as tk

// Port of crates/cpui/src/platform/badge_icon/tests.rs.

const FILL = 0xdc2626
const INK = 0xffffff

fn icon(string text):vec<u32> {
    var (ok, pixels) = core.badge_icon_draw(text, 32 as u32, render.color_hex(FILL as u32), render.color_hex(INK as u32))
    tk.check(ok, tk.cat('drawn: ', text))
    return pixels
}

fn at(vec<u32> pixels, int x, int y):u32 {
    return pixels[y * 32 + x]
}

fn the_badge_is_an_opaque_disc_on_a_clear_square() {
    var pixels = icon('')
    tk.check(pixels.len() == 32 * 32, 'disc: 32 × 32 pixels')
    tk.check((at(pixels, 0, 0) >> 24) == 0, 'disc: top left corner clear')
    tk.check((at(pixels, 31, 0) >> 24) == 0, 'disc: top right corner clear')
    tk.check((at(pixels, 0, 31) >> 24) == 0, 'disc: bottom left corner clear')
    tk.check((at(pixels, 31, 31) >> 24) == 0, 'disc: bottom right corner clear')
    tk.check(at(pixels, 16, 16) == ((0xff000000 as u32) | (FILL as u32)), 'disc: the middle is the opaque fill')
    // The edge is smoothed: partly covered pixels between clear and opaque.
    var partial = false
    var i = 0
    for i < pixels.len() {
        var a = pixels[i] >> 24
        if a >= (1 as u32) && a < (255 as u32) { partial = true }
        i += 1
    }
    tk.check(partial, 'disc: the edge is smoothed')
}

fn the_text_is_drawn_in_the_ink_color_inside_the_disc() {
    var pixels = icon('8')
    var ink = 0
    var i = 0
    for i < pixels.len() {
        var p = pixels[i]
        if (p & (0x00ffffff as u32)) == (INK as u32) && (p >> 24) == (255 as u32) { ink += 1 }
        i += 1
    }
    tk.check(ink > 10, tk.cat3('ink: ', tk.itoa(ink), ' ink pixels'))
    // Left and right of a narrow digit stay the fill color.
    tk.check(at(pixels, 6, 16) == ((0xff000000 as u32) | (FILL as u32)), 'ink: left of the digit is the fill')
    tk.check(at(pixels, 25, 16) == ((0xff000000 as u32) | (FILL as u32)), 'ink: right of the digit is the fill')
}

fn inked(vec<u32> pixels, int x):bool {
    var y = 0
    for y < 32 {
        if (at(pixels, x, y) & (0x00ffffff as u32)) == (INK as u32) { return true }
        y += 1
    }
    return false
}

fn wide_text_shrinks_to_stay_on_the_disc() {
    var pixels = icon('999+')
    var middle = false
    var x = 8
    for x < 24 {
        if inked(pixels, x) { middle = true }
        x += 1
    }
    tk.check(middle, 'wide: text in the middle columns')
    // Nothing outside the inscribed square: the outer columns show no text.
    var outer = false
    x = 0
    for x < 32 {
        if (x < 3 || x >= 29) && inked(pixels, x) { outer = true }
        x += 1
    }
    tk.check(!outer, 'wide: the outer columns show no text')
}

fn main() {
    the_badge_is_an_opaque_disc_on_a_clear_square()
    the_text_is_drawn_in_the_ink_color_inside_the_disc()
    wide_text_shrinks_to_stay_on_the_disc()
    tk.report('badge_icon')
}
