import allocator as ac
import cpui.src.font.{
    GENERIC_MONOSPACE, GENERIC_SANS_SERIF, GENERIC_SERIF, GENERIC_SYSTEM_UI, font_spec_bytes, font_spec_generic,
    font_spec_name, font_spec_t, generic_from_name, outline_cache_max_lookups, outline_font_bold, outline_font_italic,
    outline_font_of, outline_font_with_weight, outline_fonts_new, outline_glyph_t,
}
import cpui.src.testkit as tk

// Port of cpui-render/src/text/outline/tests.rs: outline fonts (font/outline_fonts.x). Generic
// families map to system fonts; bold, italic, fallback and system-picked fonts all give
// outlines; built-in fonts work as the others do.
//
// Rust builds in Inter Regular and SemiBold; CPUI-X ships no fonts, so two generated faces of
// one family stand in for them: the semibold one wider, both with `A`, `a` and `l`.

vec<vec<u8>> g_fonts = []
bool g_ready = false
font_spec_t g_inter = font_spec_t{}
font_spec_t g_inter_semibold = font_spec_t{}

fn keep(vec<u8> bytes):font_spec_t {
    g_fonts.push(bytes)
    return font_spec_bytes(&bytes[0] as anyptr, bytes.len())
}

fn inter_glyphs(int a_advance):vec<tk.test_font_glyph_t> {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    glyphs.push(tk.test_font_blank(32, 250))
    glyphs.push(tk.test_font_glyph(65, a_advance, 20, 0, a_advance - 20, 700))
    glyphs.push(tk.test_font_glyph(97, 550, 40, 0, 500, 520))
    glyphs.push(tk.test_font_glyph(108, 250, 60, 0, 190, 740))
    return glyphs
}

fn fonts_ready() {
    if g_ready { return }
    g_fonts = vec<vec<u8>>.alloc(&ac.heap, vec<u8>.alloc(&ac.heap, 0 as u8, 0), 0)
    g_inter = keep(tk.test_font_font_styled_glyphs('CpuiInter', 'Regular', 400, false, inter_glyphs(640)))
    g_inter_semibold = keep(tk.test_font_font_styled_glyphs('CpuiInter', 'SemiBold', 600, false, inter_glyphs(680)))
    g_ready = true
}

fn specs1(font_spec_t a):vec<font_spec_t> {
    var out = vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0)
    out.push(a)
    return out
}

fn specs2(font_spec_t a, font_spec_t b):vec<font_spec_t> {
    var out = specs1(a)
    out.push(b)
    return out
}

fn system_fonts_give_outlines_bold_italic_and_fallbacks() {
    if !tk.is_apple() { return }
    var fonts = outline_fonts_new()
    var sans = outline_font_of(specs1(font_spec_generic(GENERIC_SANS_SERIF)))
    var a = fonts.glyph(sans, 65)
    tk.check(a.ok, 'Helvetica has A')
    if !a.ok { return }
    tk.check(a.value.advance > 0.5 && a.value.advance < 0.8, 'A is about two thirds of an em')
    tk.check(a.value.outline.len() > 0, 'A has an outline')
    // Bold is never narrower.
    var bold = fonts.glyph(outline_font_bold(sans), 65)
    tk.check(bold.ok && bold.value.advance >= a.value.advance, 'bold is never narrower')
    tk.check(fonts.glyph(outline_font_italic(sans), 65).ok, 'italic gives an outline')
    // Chinese missing from the font comes from a fallback.
    var helvetica = outline_font_of(specs1(font_spec_name('Helvetica')))
    tk.check(fonts.glyph(helvetica, 0x4e2d).ok, 'Chinese comes from a fallback')
    // Devanagari, which no fallback has, comes from the font the system picks.
    tk.check(fonts.glyph(helvetica, 0x915).ok, 'Devanagari comes from the system pick')
    // An unknown family is covered by the fallbacks.
    var unknown = outline_font_of(specs1(font_spec_name('绝不存在的字体')))
    tk.check(fonts.glyph(unknown, 120).ok, 'an unknown family is covered by the fallbacks')
    // The interface font, which the system does not return by name.
    var system = outline_font_of(specs1(font_spec_generic(GENERIC_SYSTEM_UI)))
    tk.check(fonts.glyph(outline_font_bold(system), 65).ok, 'the interface font in bold')
    var m = fonts.metrics(sans)
    tk.check(m.ascent > 0.6 && m.descent > 0.1, 'Helvetica metrics')
}

fn same_outline(outline_glyph_t a, outline_glyph_t b):bool {
    if a.outline.len() != b.outline.len() { return false }
    var i = 0
    for i < a.outline.len() {
        var p = a.outline[i]
        var q = b.outline[i]
        if p.kind != q.kind || p.x0 != q.x0 || p.y0 != q.y0 || p.x1 != q.x1 || p.y1 != q.y1 || p.x2 != q.x2 || p.y2 != q.y2 { return false }
        i += 1
    }
    return true
}

// A font given as bytes gives outlines; its bold is the heavier font given so, and its italic is
// slanted, as it has none.
fn built_in_fonts_give_outlines_at_their_own_weights() {
    fonts_ready()
    var fonts = outline_fonts_new()
    var inter = outline_font_of(specs2(g_inter, g_inter_semibold))
    var regular = fonts.glyph(inter, 65)
    var bold = fonts.glyph(outline_font_bold(inter), 65)
    tk.check(regular.ok, 'Inter has A')
    tk.check(bold.ok, 'Inter SemiBold has A')
    if regular.ok && bold.ok {
        tk.check(bold.value.advance > regular.value.advance, 'bold takes the heavier font given')
    }
    var italic = fonts.glyph(outline_font_italic(inter), 108)
    var upright = fonts.glyph(inter, 108)
    tk.check(italic.ok && upright.ok, 'Inter has l')
    if italic.ok && upright.ok {
        tk.check(italic.value.advance == upright.value.advance, 'a slanted l is as wide')
        tk.check(!same_outline(italic.value, upright.value), 'the italic l is slanted')
    }
    var m = fonts.metrics(inter)
    tk.check(m.ascent > 0.6 && m.x_height > 0.4, 'built-in font metrics')
}

// Weights are rounded to a hundred, so nearby ones share a face.
fn nearby_weights_share_a_face() {
    fonts_ready()
    var fonts = outline_fonts_new()
    var inter = outline_font_of(specs1(g_inter))
    var ok = true
    var weight = 380
    for weight <= 420 {
        if !fonts.glyph(outline_font_with_weight(inter, weight as u16), 97).ok { ok = false }
        weight += 1
    }
    tk.check(ok, 'every nearby weight has a')
    tk.check(fonts.lookups() == 1 && fonts.face_count() == 1, tk.cat3('one lookup and one face: ', tk.itoa(fonts.lookups()), tk.cat(' ', tk.itoa(fonts.face_count()))))
}

// Names come from untrusted files: past the limit everything is cleared, and outlines still come.
fn lookups_stay_bounded() {
    fonts_ready()
    var fonts = outline_fonts_new()
    var limit = outline_cache_max_lookups()
    var ok = true
    var bounded = true
    var i = 0
    for i < limit * 3 {
        var families = specs2(font_spec_name(tk.cat('cpui-no-such-family-', tk.itoa(i))), g_inter)
        if !fonts.glyph(outline_font_of(families), 97).ok { ok = false }
        if fonts.lookups() > limit || fonts.face_count() > limit { bounded = false }
        i += 1
    }
    tk.check(ok, 'outlines still come past the limit')
    tk.check(bounded, 'lookups and faces stay bounded')
}

fn generic_families_parse_from_their_names() {
    tk.check(generic_from_name(' Sans-Serif ') == GENERIC_SANS_SERIF, 'sans-serif, trimmed and in any case')
    tk.check(generic_from_name('ui-monospace') == GENERIC_MONOSPACE, 'ui-monospace')
    tk.check(generic_from_name('system-ui') == GENERIC_SYSTEM_UI, 'system-ui')
    tk.check(generic_from_name('Helvetica') == -1, 'a family is not generic')
    // Each resolves through the interface fonts as any other request does.
    if tk.is_apple() {
        tk.check(font_spec_generic(GENERIC_SERIF).check()[0], 'serif resolves')
        tk.check(font_spec_generic(GENERIC_SYSTEM_UI).check()[0], 'system-ui resolves')
    }
}

fn main() {
    system_fonts_give_outlines_bold_italic_and_fallbacks()
    built_in_fonts_give_outlines_at_their_own_weights()
    nearby_weights_share_a_face()
    lookups_stay_bounded()
    generic_families_parse_from_their_names()
    tk.report('u_text_outline')
}
