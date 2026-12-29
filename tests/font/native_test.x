#!target darwin
import cpui.src.core
import cpui.src.font.{font_set_default}
import cpui.src.testkit as tk

// The fonts of macOS that text takes when it is asked to look like the system's (font_set_t.native).

fn resolved(ptr<core.offscreen_t> o, int c, f32 size):(string, int) {
    var got = o.font_system.resolve_at(0, 0, false, c, size)
    return (o.font_system.slots[got.slot as int].request, got.glyph as int)
}

fn main() {
    var fonts = font_set_default()
    fonts.native = true
    var o = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    var small = resolved(&o, 0x547d, 19.0)
    var large = resolved(&o, 0x547d, 20.0)
    // Others for a user who reads Japanese.
    if small[0] == '.PingFangUITextSC-Regular' || small[0] == '.PingFangUITextTC-Regular' || small[0] == '.PingFangUITextHK-Regular' {
        tk.check(large[0] == '.PingFangUIDisplaySC-Regular' || large[0] == '.PingFangUIDisplayTC-Regular' || large[0] == '.PingFangUIDisplayHK-Regular', 'Han has the larger cut from 20 points')
        tk.check(small[1] == large[1] && small[1] != 0, 'the cuts have the same glyphs')
        var kana = resolved(&o, 0x306e, 13.0)
        tk.check(kana[0] == '.CJKSymbolsFallbackSC-Regular' || kana[0] == '.CJKSymbolsFallbackTC-Regular' || kana[0] == '.CJKSymbolsFallbackHK-Regular', 'kana has the font for marks')
    }
    o.font_system.picks.has_user = true
    o.font_system.picks.first_han = -1
    tk.check(resolved(&o, 0xb7, 13.0)[0] == resolved(&o, 97, 13.0)[0], 'marks have the font of letters for a first language without Han')
    tk.check(resolved(&o, 97, 13.0)[0] == resolved(&o, 97, 20.0)[0], 'letters have one font')
    fonts.native = false
    var other = core.offscreen_with_fonts(100.0, 40.0, 1.0, fonts)
    tk.check(resolved(&other, 0x547d, 20.0)[0] == resolved(&other, 0x547d, 13.0)[0], 'one cut without being asked')
    tk.report('font_native')
}
