import allocator as ac
import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_KIND_UI, FONT_PLATFORM_WEB, font_catalog_new, font_feature_off, font_feature_on,
    font_feature_t, font_set_default, font_sfnt_make_tag, font_spec_path, font_system_load_catalog, font_system_t,
    shaper_glyph_info_t, shaper_settings_t, text_utf8_at,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of the tests of cpui-render/src/text/shaper.rs. Shaper::shape(font, settings, extra, text)
// is font_system_t.shape_infos over the face of a font system holding only the test font
// (glyph ids from its cmap, clusters at byte offsets), with the app's features in
// Settings::features. A default ignorable is tested through the line the font system shapes
// (text_system_layout), where nax drops what harfrust's REMOVE_DEFAULT_IGNORABLES removes.

fn system(vec<u8> bytes):font_system_t {
    var cat = font_catalog_new()
    cat.add_face('/fonts/TestShaper.ttf', &bytes[0] as anyptr, bytes.len(), 0 as u32)
    var fset = font_set_default()
    fset.ui.push(font_spec_path('/fonts/TestShaper.ttf'))
    return font_system_load_catalog(fset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
}

fn settings():shaper_settings_t {
    return shaper_settings_t{slot: 0, optical: 0, script: font_sfnt_make_tag('latn') as int, rtl: false, ligatures: true, tabular: false, kerning: true}
}

// The glyph ids `text` shapes to with `extra`.
fn shaped(ptr<font_system_t> sys, string text, vec<font_feature_t> extra):vec<int> {
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    var at = 0
    for at < text.len() {
        var next = text_utf8_at(text, at)
        var g = sys.glyph_for(FONT_KIND_UI, 0, false, false, next[0])
        infos.push(shaper_glyph_info_t{id: g.glyph, cluster: at as u32, codepoint: next[0]})
        at = next[1]
    }
    var s = settings()
    s.features = extra
    var out = sys.shape_infos(s, infos)
    var ids = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < out.infos.len() {
        ids.push(out.infos[i].id as int)
        i += 1
    }
    return ids
}

fn one(vec<int> ids, int id):bool {
    return ids.len() == 1 && ids[0] == id
}

fn open_type_features_shape_text_and_can_override_built_ins() {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    glyphs.push(tk.test_font_glyph(97, 500, 0, 0, 500, 700))
    glyphs.push(tk.test_font_glyph(98, 700, 0, 0, 700, 700))
    var sys = system(tk.test_font_font_with_substitution('Test', glyphs, 'ss01', 97, 98))
    tk.check(sys.ok, 'the test font opens')
    var none = vec<font_feature_t>.alloc(&ac.heap, font_feature_t{}, 0)
    tk.check(one(shaped(&sys, 'a', none), 1), 'without features a is itself')
    var on = vec<font_feature_t>.alloc(&ac.heap, font_feature_t{}, 0)
    on.push(font_feature_on('ss01'))
    tk.check(one(shaped(&sys, 'a', on), 2), 'ss01 turns a into b')
    var both = vec<font_feature_t>.alloc(&ac.heap, font_feature_t{}, 0)
    both.push(font_feature_on('ss01'))
    both.push(font_feature_off('ss01'))
    tk.check(one(shaped(&sys, 'a', both), 1), 'a later feature overrides an earlier one')
}

// Shapes `text` in a font drawing a and a space, at 20 pixels per em: (advance, glyph ids).
fn shape_line(ptr<font_system_t> sys, string text):(f32, vec<int>) {
    var layout = r.text_system_layout(*sys, FONT_KIND_UI, 0, 20.0, text)
    var ids = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < layout.line.glyphs.len() {
        ids.push(layout.line.glyphs[i].id as int)
        i += 1
    }
    return (layout.width, ids)
}

fn same(vec<int> a, vec<int> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn a_default_ignorable_the_font_lacks_shows_nothing() {
    var glyphs = vec<tk.test_font_glyph_t>.alloc(&ac.heap, tk.test_font_glyph_t{}, 0)
    glyphs.push(tk.test_font_glyph(97, 500, 0, 0, 500, 700))
    glyphs.push(tk.test_font_glyph(32, 250, 0, 0, 0, 0))
    var sys = system(tk.test_font_font_with_glyphs('Test', glyphs))
    var plain = shape_line(&sys, 'a')
    tk.check(one(plain[1], 2), 'one letter, its glyph after the space the font also maps')
    // 500 units of 1000 at 20 pixels per em.
    tk.check(tk.near(plain[0], 10.0), 'the letter takes its advance')
    // Neither a variation selector nor a joiner is drawn in the space the font has for one.
    var ignorables = vec<int>.alloc(&ac.heap, 0, 0)
    ignorables.push(0xfe0f)
    ignorables.push(0xfe0e)
    ignorables.push(0x200d)
    ignorables.push(0x200b)
    var i = 0
    for i < ignorables.len() {
        var chars = vec<int>.alloc(&ac.heap, 0, 0)
        chars.push(97)
        chars.push(ignorables[i])
        var marked = shape_line(&sys, tk.test_font_text(chars))
        tk.check(same(marked[1], plain[1]), tk.cat(tk.itoa(ignorables[i]), ' takes no glyph'))
        tk.check(marked[0] == plain[0], tk.cat(tk.itoa(ignorables[i]), ' takes no room'))
        i += 1
    }
}

fn main() {
    open_type_features_shape_text_and_can_override_built_ins()
    a_default_ignorable_the_font_lacks_shows_nothing()
    tk.report('u_text_shaper')
}
