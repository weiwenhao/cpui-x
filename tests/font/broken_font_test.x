import allocator as ac
import libc
import cpui.src.font.{FONT_KIND_UI, text_bidi_base_direction, TEXT_DIRECTION_RTL}
import cpui.src.render as r
import cpui.src.testkit as tk

// Fonts and texts with wrong bytes: found by tests/fuzz.

// Where a table is named in the directory of the font.
fn entry_of(vec<u8> font, u8 a, u8 b, u8 c, u8 d):int {
    var i = 12
    for i + 16 <= font.len() {
        if font[i] == a && font[i + 1] == b && font[i + 2] == c && font[i + 3] == d { return i }
        i += 16
    }
    return -1
}

fn table_at(vec<u8> font, u8 a, u8 b, u8 c, u8 d):int {
    var i = entry_of(font, a, b, c, d)
    if i < 0 { return -1 }
    return font[i + 8] as int * 16777216 + font[i + 9] as int * 65536 + font[i + 10] as int * 256 + font[i + 11] as int
}

fn draw(vec<u8> font, string text) {
    var system = tk.font_system_of(&font[0] as anyptr, font.len())
    var target = r.renderer_software_new(100.0, 40.0, 1.0, r.color_hex(0xffffff))
    var frame = target.begin()
    var layout = r.text_system_layout_ref(&system, FONT_KIND_UI, 0, 14.0, text)
    r.frame_text_draw_system_layout(&frame, &system, layout, 2.0, 20.0, r.color_hex(0), frame.bounds_rect(), 4)
    target.end(true)
}

// A charmap that says it has 4 billion groups ends where the file does.
fn test_charmap_with_too_many_groups() {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_blank(0x20, 500), 0)
    glyphs.push(tk.test_font_glyph(0x41, 600, 0, 0, 500, 700))
    glyphs.push(tk.test_font_glyph(0x1F600, 600, 0, 0, 500, 700))
    var font = tk.test_font_font_with_glyphs('Groups', glyphs)
    var at = table_at(font, 99, 109, 97, 112)
    var found = false
    for at >= 0 && at + 16 < font.len() && !found {
        found = font[at] == 0 && font[at + 1] == 12 && font[at + 2] == 0 && font[at + 3] == 0
        if !found { at += 2 }
    }
    tk.check(found, 'the test font has a charmap of format 12')
    if !found { return }
    font[at + 12] = 127
    font[at + 13] = 255
    draw(font, 'A')
    tk.check(true, 'a charmap with too many groups is read to its end')
}

fn file_bytes(string path):vec<u8> {
    var file = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    libc.fseek(file, 0, 2)
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, libc.ftell(file) as int)
    libc.fseek(file, 0, 0)
    libc.fread(&bytes[0] as anyptr, 1, bytes.len() as u64, file)
    libc.fclose(file)
    return bytes
}

fn put(ptr<vec<u8>> font, int value) {
    (*font).push((value / 256) as u8)
    (*font).push((value % 256) as u8)
}

// A script with 65535 languages that are one and the same, and this one with 65530 features: 4 thousand million entries
// for the walk that gives the glyphs their styles for hinting, from a table of 400 KB. Without an end of its own the walk
// goes on until scripts/test.sh stops the test.
fn test_languages_without_end() {
    var font = file_bytes('assets/fonts/Inter-Regular.ttf')
    // The automatic hinter draws it once it has no instructions: fpgm and prep are renamed, and maxp says that no glyph has any.
    font[entry_of(font, 102, 112, 103, 109) + 3] = 0
    font[entry_of(font, 112, 114, 101, 112) + 3] = 0
    var limits = table_at(font, 109, 97, 120, 112)
    font[limits + 26] = 0
    font[limits + 27] = 0
    var entry = entry_of(font, 71, 83, 85, 66)
    for font.len() % 4 != 0 { font.push(0) }
    var at = font.len()
    // GSUB 1.0 and where its scripts, features and lookups are; one script, latn; one feature, liga, of the lookup 0; one
    // lookup, which substitutes nothing.
    [int; 21] words = [1, 0, 10, 18, 32, 1, 0x6C61, 0x746E, 32, 1, 0x6C69, 0x6761, 8, 0, 1, 0, 1, 4, 1, 0, 0]
    for i in 0..21 { put(&font, words[i]) }
    // latn, without a language for the others. A language is its tag, here 0, and where it is, which is at the start of one of
    // these: read as a language it has as many features as that number says, 0 two times out of three.
    put(&font, 0)
    put(&font, 65535)
    for i in 0..65535 {
        put(&font, 0)
        put(&font, 0)
        put(&font, 65530)
    }
    var size = font.len() - at
    for i in 0..4 {
        var shift = 24 - i * 8
        font[entry + 8 + i] = ((at >> shift) & 255) as u8
        font[entry + 12 + i] = ((size >> shift) & 255) as u8
    }
    draw(font, 'A')
    tk.check(true, 'a font with languages without end is drawn')
}

// A text that begins in the middle of a character, U+00A0 as Latin-1 has it.
fn test_text_that_begins_inside_a_character() {
    [u8; 5] bytes = [160, 215, 144, 215, 145]
    var text = string.alloc(&ac.heap, &bytes[0] as anyptr, 5)
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_blank(0x20, 500), 0)
    glyphs.push(tk.test_font_glyph(0x5D0, 600, 0, 0, 500, 700))
    draw(tk.test_font_font_with_glyphs('Hebrew', glyphs), text)
    tk.check(text_bidi_base_direction(text) == TEXT_DIRECTION_RTL, 'the direction is of the letters after it')
}

fn main() {
    test_charmap_with_too_many_groups()
    test_languages_without_end()
    test_text_that_begins_inside_a_character()
    tk.report('broken_font')
}
