mod testkit

import allocator as ac

// Port of cpui-render/src/text/test_font.rs: minimal TrueType fonts for tests, with chosen names,
// weight and style. Characters are code points (Rust `char`); a glyph is
// (char, advance, [x0, y0, x1, y1]) in 1000-unit em space (ascent 800, descent -200), the
// rectangle optional.

pub type test_font_glyph_t = struct {
    int c
    int advance
    bool rect
    int x0
    int y0
    int x1
    int y1
}

// (char, char, value): a kerning pair.
pub type test_font_pair_t = struct {
    int a
    int b
    int value
}

// Names: the legacy family of up to four styles, and the typographic names of the whole family,
// which some fonts omit ('' for None).
pub type test_font_names_t = struct {
    string family
    string subfamily
    bool has_typographic_family
    string typographic_family
    bool has_typographic_subfamily
    string typographic_subfamily
}

// (family, subfamily, weight, italic): one face of a collection.
pub type test_font_face_t = struct {
    string family
    string subfamily
    int weight
    bool italic
}

type test_font_table_t = struct {
    string tag
    vec<u8> data
}

pub fn test_font_glyph(int c, int advance, int x0, int y0, int x1, int y1):test_font_glyph_t {
    return test_font_glyph_t{c: c, advance: advance, rect: true, x0: x0, y0: y0, x1: x1, y1: y1}
}

pub fn test_font_blank(int c, int advance):test_font_glyph_t {
    return test_font_glyph_t{c: c, advance: advance}
}

pub fn test_font_pair(int a, int b, int value):test_font_pair_t {
    return test_font_pair_t{a: a, b: b, value: value}
}

// The code points of UTF-8 `text`.
pub fn test_font_chars(string text):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < text.len() {
        var b = text[i] as int
        var cp = b
        var n = 1
        if b >= 0xf0 {
            cp = b & 7
            n = 4
        } else if b >= 0xe0 {
            cp = b & 15
            n = 3
        } else if b >= 0xc0 {
            cp = b & 31
            n = 2
        }
        var k = 1
        for k < n && i + k < text.len() {
            cp = (cp << 6) | (text[i + k] as int & 63)
            k += 1
        }
        out.push(cp)
        i += n
    }
    return out
}

// ---- Public builders ----

// A minimal TrueType font without characters, whose typographic names equal the legacy ones.
pub fn test_font_font(string family, string subfamily, int weight, bool italic):vec<u8> {
    return test_font_font_covering(family, subfamily, weight, italic, vec<int>.alloc(&ac.heap, 0, 0))
}

// Like test_font_font, mapping each of `chars` to a blank glyph.
pub fn test_font_font_covering(string family, string subfamily, int weight, bool italic, vec<int> chars):vec<u8> {
    var names = test_font_names_full(family, subfamily)
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < chars.len() {
        glyphs.push(test_font_blank(chars[i], 500))
        i += 1
    }
    return test_font_build(names, weight, italic, glyphs, test_font_no_pairs())
}

// A test font of `weight` and style with the given glyph rectangles, a face of `family`.
pub fn test_font_font_styled_glyphs(string family, string subfamily, int weight, bool italic, vec<test_font_glyph_t> glyphs):vec<u8> {
    return test_font_build(test_font_names_full(family, subfamily), weight, italic, glyphs, test_font_no_pairs())
}

// A regular test font with the given glyph rectangles.
pub fn test_font_font_with_glyphs(string family, vec<test_font_glyph_t> glyphs):vec<u8> {
    return test_font_build(test_font_names_full(family, 'Regular'), 400, false, glyphs, test_font_no_pairs())
}

// A regular test font with the given glyphs and a GSUB single substitution for `feature`
// replacing `from` with `to`.
pub fn test_font_font_with_substitution(string family, vec<test_font_glyph_t> glyphs, string feature, int from, int to):vec<u8> {
    var names = test_font_names_full(family, 'Regular')
    var sorted = test_font_sorted(glyphs)
    var tables = test_font_tables(names, 400, false, sorted, test_font_no_pairs())
    tables.push(test_font_table_t{tag: 'GSUB', data: test_font_gsub(feature, test_font_id(sorted, from), test_font_id(sorted, to))})
    return test_font_pack(tables)
}

// A 500-unit font with signed kerning adjustments for the given pairs.
pub fn test_font_font_with_kerning(string family, string chars, vec<test_font_pair_t> pairs):vec<u8> {
    var names = test_font_names_full(family, 'Regular')
    var cps = test_font_chars(chars)
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < cps.len() {
        if cps[i] == 32 {
            glyphs.push(test_font_blank(32, 500))
        } else {
            glyphs.push(test_font_glyph(cps[i], 500, 0, 0, 450, 700))
        }
        i += 1
    }
    return test_font_build(names, 400, false, glyphs, pairs)
}

// A font whose A is drawn in color from two layers, as COLR version 0 lists them: the rectangle of
// B in opaque red, then that of C over it in half transparent blue.
pub fn test_font_color_font():vec<u8> {
    var colr = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&colr, 0)
    test_font_be16(&colr, 1)
    test_font_be32(&colr, 14)
    test_font_be32(&colr, 20)
    test_font_be16(&colr, 2)
    test_font_be16(&colr, 1)
    test_font_be16(&colr, 0)
    test_font_be16(&colr, 2)
    test_font_be16(&colr, 2)
    test_font_be16(&colr, 0)
    test_font_be16(&colr, 3)
    test_font_be16(&colr, 1)
    return test_font_color_tables(colr)
}

// A font whose A is COLR version 1: the rectangle of B, 600 units wide, painted with a linear
// gradient from opaque red at its left edge to half transparent blue at its right.
pub fn test_font_gradient_font():vec<u8> {
    var graph = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    // PaintGlyph of B, whose paint follows it.
    graph.push(10)
    test_font_be24(&graph, 6)
    test_font_be16(&graph, 2)
    // PaintLinearGradient from (0, 0) to (600, 0), its color line 16 bytes in.
    graph.push(4)
    test_font_be24(&graph, 16)
    test_font_be16(&graph, 0)
    test_font_be16(&graph, 0)
    test_font_be16(&graph, 600)
    test_font_be16(&graph, 0)
    test_font_be16(&graph, 0)
    test_font_be16(&graph, 600)
    // Pad, two stops: red at 0, blue at 1 (F2Dot14, 16384 is 1).
    graph.push(0)
    test_font_color_stops(&graph)
    return test_font_color_tables(test_font_colr_v1(graph))
}

// A font whose A is COLR version 1: the rectangle of B in opaque red, composited with SrcIn by
// that of C in half transparent blue, which leaves the blue where both are.
pub fn test_font_composite_font():vec<u8> {
    var graph = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    // PaintComposite: source 8 bytes in, mode SrcIn (5), backdrop 19 bytes in.
    graph.push(32)
    test_font_be24(&graph, 8)
    graph.push(5)
    test_font_be24(&graph, 19)
    var k = 0
    for k < 2 {
        var glyph = 3
        var palette = 1
        if k == 1 {
            glyph = 2
            palette = 0
        }
        // PaintGlyph, then the PaintSolid it fills with.
        graph.push(10)
        test_font_be24(&graph, 6)
        test_font_be16(&graph, glyph)
        graph.push(2)
        test_font_be16(&graph, palette)
        test_font_be16(&graph, 16384)
        k += 1
    }
    return test_font_color_tables(test_font_colr_v1(graph))
}

// A font whose A is COLR version 1: the rectangle of B painted with a sweep gradient around its
// center, one full turn counterclockwise from the right, from opaque red to half transparent blue.
pub fn test_font_sweep_font():vec<u8> {
    var graph = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    // PaintGlyph of B, then PaintSweepGradient around (300, 300), its color line 12 bytes in. The
    // angles are in half turns from the left (F2Dot14): -1 is the right-hand direction, 1 a full
    // turn on.
    graph.push(10)
    test_font_be24(&graph, 6)
    test_font_be16(&graph, 2)
    graph.push(8)
    test_font_be24(&graph, 12)
    test_font_be16(&graph, 300)
    test_font_be16(&graph, 300)
    test_font_be16(&graph, 0x10000 - 16384)
    test_font_be16(&graph, 16384)
    graph.push(0)
    test_font_color_stops(&graph)
    return test_font_color_tables(test_font_colr_v1(graph))
}

// A font mapping each of `chars` to a blank glyph, with an empty COLR table when `colored`.
pub fn test_font_emoji_font(string family, vec<int> chars, bool colored):vec<u8> {
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < chars.len() {
        glyphs.push(test_font_blank(chars[i], 500))
        i += 1
    }
    return test_font_pack(test_font_emoji_tables(family, test_font_sorted(glyphs), colored))
}

// The private use character whose glyph is the flag of test_font_flag_font.
pub const TEST_FONT_FLAG = 0xf0000

// A color emoji font like test_font_emoji_font that draws the two regional indicators `flag0`,
// `flag1`, which must be among `chars`, as one glyph 900 units wide, the way emoji fonts compose a
// flag: a ccmp rule replaces the pair with the glyph of TEST_FONT_FLAG.
pub fn test_font_flag_font(string family, vec<int> chars, int flag0, int flag1):vec<u8> {
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < chars.len() {
        glyphs.push(test_font_blank(chars[i], 500))
        i += 1
    }
    glyphs.push(test_font_blank(TEST_FONT_FLAG, 900))
    var sorted = test_font_sorted(glyphs)
    var tables = test_font_emoji_tables(family, sorted, true)
    tables.push(test_font_table_t{tag: 'GSUB', data: test_font_ligature(test_font_id(sorted, flag0), test_font_id(sorted, flag1), test_font_id(sorted, TEST_FONT_FLAG))})
    return test_font_pack(tables)
}

// A regular 500-unit font of `chars` whose ccmp rule draws `first` followed by `second` as one
// glyph 900 units wide (that of TEST_FONT_FLAG), as Inter draws `->` as one arrow.
pub fn test_font_joined_font(string family, vec<int> chars, int first, int second):vec<u8> {
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < chars.len() {
        glyphs.push(test_font_glyph(chars[i], 500, 0, 0, 450, 700))
        i += 1
    }
    glyphs.push(test_font_glyph(TEST_FONT_FLAG, 900, 0, 0, 850, 700))
    var sorted = test_font_sorted(glyphs)
    var tables = test_font_tables(test_font_names_full(family, 'Regular'), 400, false, sorted, test_font_no_pairs())
    tables.push(test_font_table_t{tag: 'GSUB', data: test_font_ligature(test_font_id(sorted, first), test_font_id(sorted, second), test_font_id(sorted, TEST_FONT_FLAG))})
    return test_font_pack(tables)
}

// A GSUB table whose one rule, the ccmp feature of every script, replaces glyph `first` followed
// by glyph `second` with `joined`.
fn test_font_ligature(int first, int second, int joined):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    // Version 1.0, then the lists of scripts, features and lookups.
    test_font_be32(&out, 0x00010000)
    test_font_be16(&out, 10)
    test_font_be16(&out, 30)
    test_font_be16(&out, 44)
    // One script, DFLT: no languages but the default, whose only feature is the first.
    test_font_be16(&out, 1)
    test_font_tag(&out, 'DFLT')
    test_font_words(&out, '8 4 0 0 65535 1 0')
    // One feature, ccmp, of the first lookup.
    test_font_be16(&out, 1)
    test_font_tag(&out, 'ccmp')
    test_font_words(&out, '8 0 1 0')
    // One lookup of ligatures (type 4) with one subtable.
    test_font_words(&out, '1 4 4 0 1 8')
    // The subtable: its coverage 18 bytes in, and one set of one ligature of two glyphs.
    test_font_be16(&out, 1)
    test_font_be16(&out, 18)
    test_font_be16(&out, 1)
    test_font_be16(&out, 8)
    test_font_be16(&out, 1)
    test_font_be16(&out, 4)
    test_font_be16(&out, joined)
    test_font_be16(&out, 2)
    test_font_be16(&out, second)
    // The coverage: the glyph a ligature starts with.
    test_font_be16(&out, 1)
    test_font_be16(&out, 1)
    test_font_be16(&out, first)
    return out
}

// Space-separated decimal words, each written as be16.
fn test_font_words(ptr<vec<u8>> out, string values) {
    var v = 0
    var seen = false
    var i = 0
    for i <= values.len() {
        if i == values.len() || values[i] == 32 {
            if seen { test_font_be16(out, v) }
            v = 0
            seen = false
        } else {
            v = v * 10 + ((values[i] as int) - 48)
            seen = true
        }
        i += 1
    }
}

// A 500-unit font of 0 and A whose opsz axis (10 to 40, default 20) widens both by 200 units at
// its maximum (HVAR), with an avar map putting the midpoint between the default and maximum at a
// quarter of their distance, and the right corners of A moved by the same 200 units (gvar).
pub fn test_font_optical_font():vec<u8> {
    var names = test_font_names_t{family: 'CpuiOptical', subfamily: 'Regular', typographic_family: '', typographic_subfamily: ''}
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    glyphs.push(test_font_glyph(48, 500, 0, 0, 450, 700))
    glyphs.push(test_font_glyph(65, 500, 0, 0, 450, 700))
    var tables = test_font_tables(names, 400, false, test_font_sorted(glyphs), test_font_no_pairs())

    var fvar = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_words(&fvar, '1 0 16 2 1 20 0 8')
    test_font_tag(&fvar, 'opsz')
    test_font_be32(&fvar, 10 << 16)
    test_font_be32(&fvar, 20 << 16)
    test_font_be32(&fvar, 40 << 16)
    test_font_be16(&fvar, 0)
    test_font_be16(&fvar, 256)

    var hvar = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&hvar, 1)
    test_font_be16(&hvar, 0)
    test_font_be32(&hvar, 20)
    test_font_be32(&hvar, 0)
    test_font_be32(&hvar, 0)
    test_font_be32(&hvar, 0)
    // One variation region, from the default to the maximum on the opsz axis.
    test_font_be16(&hvar, 1)
    test_font_be32(&hvar, 12)
    test_font_be16(&hvar, 1)
    test_font_be32(&hvar, 22)
    test_font_words(&hvar, '1 1 0 16384 16384')
    // Item deltas for .notdef, 0 and A, in glyph ID order.
    test_font_words(&hvar, '3 1 1 0 0 200 200')

    // Map the midpoint between the default and maximum to one quarter of their distance.
    var avar = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_words(&avar, '1 0 0 1 4 49152 49152 0 0 8192 4096 16384 16384')

    var gvar = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_words(&gvar, '1 0 1 0')
    test_font_be32(&gvar, 28)
    test_font_be16(&gvar, 3)
    test_font_be16(&gvar, 0)
    test_font_be32(&gvar, 28)
    // Short offsets, in two-byte units. Only glyph 2 (A) has variation data.
    test_font_words(&gvar, '0 0 0 15')
    // One tuple with an embedded peak at maximum optical size.
    test_font_words(&gvar, '1 10 19 40960 16384')
    gvar.push(0)
    // Move the two right corners of A rightward by 200 units, keeping all y positions.
    gvar.push(0x47)
    test_font_words(&gvar, '0 0 200 200 0 0 0 0')
    gvar.push(0x87)
    gvar.push(0)

    tables.push(test_font_table_t{tag: 'fvar', data: fvar})
    tables.push(test_font_table_t{tag: 'avar', data: avar})
    tables.push(test_font_table_t{tag: 'HVAR', data: hvar})
    tables.push(test_font_table_t{tag: 'gvar', data: gvar})
    return test_font_pack(tables)
}

// A 500-unit font with a trak table adding 40 units to every character at any size, and the STAT
// table that has shaping apply it.
pub fn test_font_tracked_font(string family, string chars):vec<u8> {
    var names = test_font_names_t{family: family, subfamily: 'Regular', typographic_family: '', typographic_subfamily: ''}
    var cps = test_font_chars(chars)
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < cps.len() {
        if cps[i] == 32 {
            glyphs.push(test_font_blank(32, 500))
        } else {
            glyphs.push(test_font_glyph(cps[i], 500, 0, 0, 450, 700))
        }
        i += 1
    }
    var tables = test_font_tables(names, 400, false, test_font_sorted(glyphs), test_font_no_pairs())
    var trak = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    // Version 1.0, format 0, the horizontal data at 12 and none vertical.
    test_font_be16(&trak, 1)
    test_font_be16(&trak, 0)
    test_font_be16(&trak, 0)
    test_font_be16(&trak, 12)
    test_font_be16(&trak, 0)
    test_font_be16(&trak, 0)
    // One track of one size: the sizes follow its entry, and its value follows them.
    test_font_be16(&trak, 1)
    test_font_be16(&trak, 1)
    test_font_be32(&trak, 28)
    test_font_be32(&trak, 0)
    test_font_be16(&trak, 256)
    test_font_be16(&trak, 32)
    test_font_be32(&trak, 12 << 16)
    test_font_be16(&trak, 40)
    var stat = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&stat, 1)
    test_font_be16(&stat, 2)
    test_font_be16(&stat, 8)
    test_font_be16(&stat, 0)
    test_font_be32(&stat, 0)
    test_font_be16(&stat, 0)
    test_font_be32(&stat, 0)
    test_font_be16(&stat, 2)
    tables.push(test_font_table_t{tag: 'STAT', data: stat})
    tables.push(test_font_table_t{tag: 'trak', data: trak})
    return test_font_pack(tables)
}

// A minimal TrueType font named by `names`, without characters.
pub fn test_font_named(test_font_names_t names, int weight, bool italic):vec<u8> {
    return test_font_build(names, weight, italic, vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0), test_font_no_pairs())
}

// A minimal TrueType collection.
pub fn test_font_collection(vec<test_font_face_t> faces):vec<u8> {
    var fonts = vec<vec<u8>>.alloc(&ac.heap, vec<u8>.alloc(&ac.heap, 0 as u8, 0), 0)
    var i = 0
    for i < faces.len() {
        fonts.push(test_font_font(faces[i].family, faces[i].subfamily, faces[i].weight, faces[i].italic))
        i += 1
    }
    var header = 12 + 4 * fonts.len()
    var offsets = vec<int>.alloc(&ac.heap, 0, 0)
    var start = header
    i = 0
    for i < fonts.len() {
        offsets.push(start)
        start += fonts[i].len()
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_tag(&out, 'ttcf')
    test_font_be32(&out, 0x00010000)
    test_font_be32(&out, fonts.len())
    i = 0
    for i < offsets.len() {
        test_font_be32(&out, offsets[i])
        i += 1
    }
    i = 0
    for i < fonts.len() {
        var font = fonts[i]
        // Table offsets in a collection are from the start of the file.
        var count = ((font[4] as int) << 8) | (font[5] as int)
        var index = 0
        for index < count {
            var at = 12 + 16 * index + 8
            var offset = ((font[at] as int) << 24) | ((font[at + 1] as int) << 16) | ((font[at + 2] as int) << 8) | (font[at + 3] as int)
            var moved = offsets[i] + offset
            font[at] = ((moved >> 24) & 255) as u8
            font[at + 1] = ((moved >> 16) & 255) as u8
            font[at + 2] = ((moved >> 8) & 255) as u8
            font[at + 3] = (moved & 255) as u8
            index += 1
        }
        var j = 0
        for j < font.len() {
            out.push(font[j])
            j += 1
        }
        i += 1
    }
    return out
}

// font/tests.rs bare_font: a table directory listing `tags` (4 bytes each, concatenated), every
// table empty.
pub fn test_font_bare_font(string tags):vec<u8> {
    var count = tags.len() / 4
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&data, 0x00010000)
    test_font_be16(&data, count)
    var z = 0
    for z < 6 {
        data.push(0)
        z += 1
    }
    var end = 12 + 16 * count
    var i = 0
    for i < count {
        var k = 0
        for k < 4 {
            data.push(tags[i * 4 + k])
            k += 1
        }
        test_font_be32(&data, 0)
        test_font_be32(&data, end)
        test_font_be32(&data, 0)
        i += 1
    }
    return data
}

// ---- Tables ----

fn test_font_names_full(string family, string subfamily):test_font_names_t {
    return test_font_names_t{family: family, subfamily: subfamily, has_typographic_family: true, typographic_family: family, has_typographic_subfamily: true, typographic_subfamily: subfamily}
}

fn test_font_no_pairs():vec<test_font_pair_t> {
    return vec<test_font_pair_t>.alloc(&ac.heap, test_font_pair_t{}, 0)
}

// Glyphs in code point order (sort_unstable_by_key on the char).
fn test_font_sorted(vec<test_font_glyph_t> glyphs):vec<test_font_glyph_t> {
    var out = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    var i = 0
    for i < glyphs.len() {
        out.push(glyphs[i])
        var j = out.len() - 1
        for j > 0 && out[j - 1].c > out[j].c {
            var t = out[j - 1]
            out[j - 1] = out[j]
            out[j] = t
            j -= 1
        }
        i += 1
    }
    return out
}

// The glyph of `c` in a sorted list: glyphs follow .notdef in character order.
fn test_font_id(vec<test_font_glyph_t> sorted, int c):int {
    var i = 0
    for i < sorted.len() {
        if sorted[i].c == c { return i + 1 }
        i += 1
    }
    return 0
}

fn test_font_build(test_font_names_t names, int weight, bool italic, vec<test_font_glyph_t> glyphs, vec<test_font_pair_t> pairs):vec<u8> {
    return test_font_pack(test_font_tables(names, weight, italic, test_font_sorted(glyphs), pairs))
}

// `sorted` must be in code point order.
fn test_font_tables(test_font_names_t names, int weight, bool italic, vec<test_font_glyph_t> sorted, vec<test_font_pair_t> pairs):vec<test_font_table_t> {
    var bold = weight >= 600
    // .notdef, then one glyph per character in codepoint order.
    var count = sorted.len() + 1
    var gl = test_font_glyf_and_loca(sorted)
    var max_advance = 500
    var outlines = false
    var i = 0
    for i < sorted.len() {
        if sorted[i].advance > max_advance { max_advance = sorted[i].advance }
        if sorted[i].rect { outlines = true }
        i += 1
    }
    var tables = vec<test_font_table_t>.alloc(&ac.heap, test_font_table_t{}, 0)
    tables.push(test_font_table_t{tag: 'OS/2', data: test_font_os2(weight, bold, italic)})
    tables.push(test_font_table_t{tag: 'cmap', data: test_font_cmap(sorted)})
    tables.push(test_font_table_t{tag: 'glyf', data: gl[0]})
    tables.push(test_font_table_t{tag: 'head', data: test_font_head(bold, italic)})
    tables.push(test_font_table_t{tag: 'hhea', data: test_font_hhea(count, max_advance)})
    tables.push(test_font_table_t{tag: 'hmtx', data: test_font_hmtx(sorted)})
    tables.push(test_font_table_t{tag: 'loca', data: gl[1]})
    tables.push(test_font_table_t{tag: 'maxp', data: test_font_maxp(count, outlines)})
    tables.push(test_font_table_t{tag: 'name', data: test_font_name(names)})
    tables.push(test_font_table_t{tag: 'post', data: test_font_post()})
    if pairs.len() > 0 {
        tables.push(test_font_table_t{tag: 'kern', data: test_font_kern(sorted, pairs)})
    }
    return tables
}

fn test_font_tag_less(string a, string b):bool {
    var i = 0
    for i < 4 {
        if a[i] != b[i] { return a[i] < b[i] }
        i += 1
    }
    return false
}

fn test_font_pack(vec<test_font_table_t> tables_in):vec<u8> {
    var tables = vec<test_font_table_t>.alloc(&ac.heap, test_font_table_t{}, 0)
    var i = 0
    for i < tables_in.len() {
        tables.push(tables_in[i])
        var j = tables.len() - 1
        for j > 0 && test_font_tag_less(tables[j].tag, tables[j - 1].tag) {
            var t = tables[j - 1]
            tables[j - 1] = tables[j]
            tables[j] = t
            j -= 1
        }
        i += 1
    }
    var count = tables.len()
    var power = 1
    var log = 0
    for power * 2 <= count {
        power *= 2
        log += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&out, 0x00010000)
    test_font_be16(&out, count)
    test_font_be16(&out, power * 16)
    test_font_be16(&out, log)
    test_font_be16(&out, count * 16 - power * 16)
    var offset = 12 + 16 * count
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    i = 0
    for i < tables.len() {
        var data = tables[i].data
        test_font_tag(&out, tables[i].tag)
        test_font_be32(&out, test_font_checksum(data))
        test_font_be32(&out, offset)
        test_font_be32(&out, data.len())
        var j = 0
        for j < data.len() {
            body.push(data[j])
            j += 1
        }
        var padded = (data.len() + 3) & (-4)
        var p = data.len()
        for p < padded {
            body.push(0)
            p += 1
        }
        offset += padded
        i += 1
    }
    i = 0
    for i < body.len() {
        out.push(body[i])
        i += 1
    }
    return out
}

fn test_font_color_stops(ptr<vec<u8>> graph) {
    test_font_be16(graph, 2)
    test_font_be16(graph, 0)
    test_font_be16(graph, 0)
    test_font_be16(graph, 16384)
    test_font_be16(graph, 16384)
    test_font_be16(graph, 1)
    test_font_be16(graph, 16384)
}

// A COLR version 1 table whose only base glyph, A (glyph 1), is painted by `graph`.
fn test_font_colr_v1(vec<u8> graph):vec<u8> {
    var colr = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&colr, 1)
    // No version 0 records; the list of base glyphs follows the 34 bytes of header.
    var k = 0
    for k < 6 {
        test_font_be16(&colr, 0)
        k += 1
    }
    test_font_be32(&colr, 34)
    k = 0
    for k < 4 {
        test_font_be32(&colr, 0)
        k += 1
    }
    // One base glyph, A, painted by what follows the list.
    test_font_be32(&colr, 1)
    test_font_be16(&colr, 1)
    test_font_be32(&colr, 10)
    var i = 0
    for i < graph.len() {
        colr.push(graph[i])
        i += 1
    }
    return colr
}

// The tables of the color fonts around their COLR: A, drawn in color, and B and C, two
// rectangles; a palette of opaque red and half transparent blue.
fn test_font_color_tables(vec<u8> colr):vec<u8> {
    var names = test_font_names_t{family: 'CpuiColor', subfamily: 'Regular', typographic_family: '', typographic_subfamily: ''}
    var glyphs = vec<test_font_glyph_t>.alloc(&ac.heap, test_font_glyph_t{}, 0)
    glyphs.push(test_font_blank(65, 1000))
    glyphs.push(test_font_glyph(66, 1000, 0, 0, 600, 600))
    glyphs.push(test_font_glyph(67, 1000, 300, 300, 900, 900))
    var tables = test_font_tables(names, 400, false, glyphs, test_font_no_pairs())
    // Glyphs follow .notdef in character order: A is 1, B 2 and C 3.
    var cpal = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&cpal, 0)
    test_font_be16(&cpal, 2)
    test_font_be16(&cpal, 1)
    test_font_be16(&cpal, 2)
    test_font_be32(&cpal, 14)
    test_font_be16(&cpal, 0)
    // Blue, green, red and alpha.
    cpal.push(0)
    cpal.push(0)
    cpal.push(255)
    cpal.push(255)
    cpal.push(255)
    cpal.push(0)
    cpal.push(0)
    cpal.push(128)
    tables.push(test_font_table_t{tag: 'COLR', data: colr})
    tables.push(test_font_table_t{tag: 'CPAL', data: cpal})
    return test_font_pack(tables)
}

fn test_font_emoji_tables(string family, vec<test_font_glyph_t> sorted, bool colored):vec<test_font_table_t> {
    var tables = test_font_tables(test_font_names_full(family, 'Regular'), 400, false, sorted, test_font_no_pairs())
    if colored {
        // Version 0 without base glyphs or layers.
        var colr = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
        test_font_be16(&colr, 0)
        test_font_be16(&colr, 0)
        test_font_be32(&colr, 14)
        test_font_be32(&colr, 14)
        test_font_be16(&colr, 0)
        tables.push(test_font_table_t{tag: 'COLR', data: colr})
    }
    return tables
}

// A GSUB table with one single-substitution lookup for `feature`.
fn test_font_gsub(string feature, int from, int to):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&out, 0x00010000)
    test_font_be16(&out, 10)
    test_font_be16(&out, 30)
    test_font_be16(&out, 44)
    // ScriptList: DFLT script whose default language uses feature 0.
    test_font_be16(&out, 1)
    test_font_tag(&out, 'DFLT')
    test_font_be16(&out, 8)
    test_font_be16(&out, 4)
    test_font_be16(&out, 0)
    test_font_be16(&out, 0)
    test_font_be16(&out, 0xffff)
    test_font_be16(&out, 1)
    test_font_be16(&out, 0)
    // FeatureList
    test_font_be16(&out, 1)
    test_font_tag(&out, feature)
    test_font_be16(&out, 8)
    test_font_be16(&out, 0)
    test_font_be16(&out, 1)
    test_font_be16(&out, 0)
    // LookupList: one single-substitution lookup, format 1.
    test_font_be16(&out, 1)
    test_font_be16(&out, 4)
    test_font_be16(&out, 1)
    test_font_be16(&out, 0)
    test_font_be16(&out, 1)
    test_font_be16(&out, 8)
    test_font_be16(&out, 1)
    test_font_be16(&out, 6)
    test_font_be16(&out, (to - from) & 0xffff)
    test_font_be16(&out, 1)
    test_font_be16(&out, 1)
    test_font_be16(&out, from)
    return out
}

// A horizontal format 0 kern subtable.
fn test_font_kern(vec<test_font_glyph_t> sorted, vec<test_font_pair_t> pairs_in):vec<u8> {
    // (left id, right id, value), sorted.
    var pairs = vec<test_font_pair_t>.alloc(&ac.heap, test_font_pair_t{}, 0)
    var i = 0
    for i < pairs_in.len() {
        pairs.push(test_font_pair_t{a: test_font_id(sorted, pairs_in[i].a), b: test_font_id(sorted, pairs_in[i].b), value: pairs_in[i].value})
        var j = pairs.len() - 1
        for j > 0 && (pairs[j - 1].a > pairs[j].a || (pairs[j - 1].a == pairs[j].a && pairs[j - 1].b > pairs[j].b)) {
            var t = pairs[j - 1]
            pairs[j - 1] = pairs[j]
            pairs[j] = t
            j -= 1
        }
        i += 1
    }
    var count = pairs.len()
    var selector = 0
    for (2 << selector) <= count {
        selector += 1
    }
    var search = 6 << selector
    var table = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&table, 0)
    test_font_be16(&table, 1)
    test_font_be16(&table, 0)
    test_font_be16(&table, 14 + 6 * count)
    test_font_be16(&table, 1)
    test_font_be16(&table, count)
    test_font_be16(&table, search)
    test_font_be16(&table, selector)
    test_font_be16(&table, (6 * count - search) & 0xffff)
    i = 0
    for i < pairs.len() {
        test_font_be16(&table, pairs[i].a)
        test_font_be16(&table, pairs[i].b)
        test_font_be16(&table, pairs[i].value & 0xffff)
        i += 1
    }
    return table
}

fn test_font_checksum(vec<u8> data):int {
    var sum = 0
    var i = 0
    for i < data.len() {
        var word = 0
        var j = 0
        for j < 4 {
            word = word << 8
            if i + j < data.len() { word = word | (data[i + j] as int) }
            j += 1
        }
        sum = (sum + word) & 0xffffffff
        i += 4
    }
    return sum
}

fn test_font_be16(ptr<vec<u8>> out, int value) {
    (*out).push(((value >> 8) & 255) as u8)
    (*out).push((value & 255) as u8)
}

fn test_font_be24(ptr<vec<u8>> out, int value) {
    (*out).push(((value >> 16) & 255) as u8)
    (*out).push(((value >> 8) & 255) as u8)
    (*out).push((value & 255) as u8)
}

fn test_font_be32(ptr<vec<u8>> out, int value) {
    (*out).push(((value >> 24) & 255) as u8)
    (*out).push(((value >> 16) & 255) as u8)
    (*out).push(((value >> 8) & 255) as u8)
    (*out).push((value & 255) as u8)
}

fn test_font_tag(ptr<vec<u8>> out, string tag) {
    var i = 0
    for i < 4 {
        (*out).push(tag[i])
        i += 1
    }
}

fn test_font_zeros(ptr<vec<u8>> out, int n) {
    var i = 0
    for i < n {
        (*out).push(0)
        i += 1
    }
}

// head table. Style only sets macStyle; fontconfig mainly reads OS/2.
fn test_font_head(bool bold, bool italic):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&out, 0x00010000)
    test_font_be32(&out, 0x00010000)
    test_font_be32(&out, 0)
    test_font_be32(&out, 0x5F0F3CF5)
    test_font_be16(&out, 3)
    test_font_be16(&out, 1000)
    test_font_zeros(&out, 16)
    test_font_be16(&out, 0)
    test_font_be16(&out, 0)
    test_font_be16(&out, 1000)
    test_font_be16(&out, 1000)
    var style = 0
    if bold { style = style | 1 }
    if italic { style = style | 2 }
    test_font_be16(&out, style)
    test_font_be16(&out, 8)
    test_font_be16(&out, 2)
    test_font_be16(&out, 0)
    test_font_be16(&out, 0)
    return out
}

fn test_font_hhea(int glyphs, int max_advance):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&out, 0x00010000)
    test_font_be16(&out, 800)
    test_font_be16(&out, 0x10000 - 200)
    test_font_be16(&out, 0)
    test_font_be16(&out, max_advance)
    test_font_be16(&out, 0)
    test_font_be16(&out, 0)
    test_font_be16(&out, max_advance)
    test_font_be16(&out, 1)
    test_font_be16(&out, 0)
    test_font_be16(&out, 0)
    test_font_zeros(&out, 8)
    test_font_be16(&out, 0)
    test_font_be16(&out, glyphs)
    return out
}

fn test_font_maxp(int glyphs, bool has_outlines):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&out, 0x00010000)
    test_font_be16(&out, glyphs)
    if has_outlines {
        test_font_be16(&out, 4)
        test_font_be16(&out, 1)
    } else {
        test_font_be16(&out, 0)
        test_font_be16(&out, 0)
    }
    test_font_zeros(&out, 22)
    return out
}

fn test_font_hmtx(vec<test_font_glyph_t> sorted):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&out, 500)
    test_font_be16(&out, 0)
    var i = 0
    for i < sorted.len() {
        test_font_be16(&out, sorted[i].advance)
        var lsb = 0
        if sorted[i].rect { lsb = sorted[i].x0 }
        test_font_be16(&out, lsb & 0xffff)
        i += 1
    }
    return out
}

// (glyf, loca) in short loca format for .notdef followed by the glyphs.
fn test_font_glyf_and_loca(vec<test_font_glyph_t> sorted):(vec<u8>, vec<u8>) {
    var glyf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var loca = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    // .notdef is empty.
    test_font_be16(&loca, 0)
    test_font_be16(&loca, 0)
    var i = 0
    for i < sorted.len() {
        var g = sorted[i]
        if g.rect {
            test_font_be16(&glyf, 1)
            test_font_be16(&glyf, g.x0 & 0xffff)
            test_font_be16(&glyf, g.y0 & 0xffff)
            test_font_be16(&glyf, g.x1 & 0xffff)
            test_font_be16(&glyf, g.y1 & 0xffff)
            test_font_be16(&glyf, 3)
            test_font_be16(&glyf, 0)
            glyf.push(1)
            glyf.push(1)
            glyf.push(1)
            glyf.push(1)
            test_font_be16(&glyf, g.x0 & 0xffff)
            test_font_be16(&glyf, 0)
            test_font_be16(&glyf, (g.x1 - g.x0) & 0xffff)
            test_font_be16(&glyf, 0)
            test_font_be16(&glyf, g.y0 & 0xffff)
            test_font_be16(&glyf, (g.y1 - g.y0) & 0xffff)
            test_font_be16(&glyf, 0)
            test_font_be16(&glyf, (g.y0 - g.y1) & 0xffff)
        }
        test_font_be16(&loca, glyf.len() / 2)
        i += 1
    }
    return (glyf, loca)
}

// cmap: one format 4 Windows BMP subtable mapping the characters to glyphs 1 onward, and with
// characters past the BMP a format 12 subtable of all of them.
fn test_font_cmap(vec<test_font_glyph_t> sorted):vec<u8> {
    // Glyphs are in code point order, so those of the BMP come first.
    var bmp = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < sorted.len() {
        if sorted[i].c <= 0xffff { bmp.push(sorted[i].c) }
        i += 1
    }
    // One segment per character, then the required 0xFFFF segment.
    var segments = bmp.len() + 1
    var floor = 0
    for (2 << floor) <= segments {
        floor += 1
    }
    var search = 2 * (1 << floor)
    var table = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&table, 4)
    test_font_be16(&table, (16 + 8 * segments) & 0xffff)
    test_font_be16(&table, 0)
    test_font_be16(&table, 2 * segments)
    test_font_be16(&table, search)
    test_font_be16(&table, floor)
    test_font_be16(&table, (2 * segments - search) & 0xffff)
    i = 0
    for i < bmp.len() {
        test_font_be16(&table, bmp[i])
        i += 1
    }
    test_font_be16(&table, 0xffff)
    test_font_be16(&table, 0)
    i = 0
    for i < bmp.len() {
        test_font_be16(&table, bmp[i])
        i += 1
    }
    test_font_be16(&table, 0xffff)
    i = 0
    for i < bmp.len() {
        test_font_be16(&table, (i + 1 - bmp[i]) & 0xffff)
        i += 1
    }
    test_font_be16(&table, 1)
    i = 0
    for i < segments {
        test_font_be16(&table, 0)
        i += 1
    }
    var full = sorted.len() > bmp.len()
    var records = 1
    if full { records = 2 }
    var start = 4 + 8 * records
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&out, 0)
    test_font_be16(&out, records)
    test_font_be16(&out, 3)
    test_font_be16(&out, 1)
    test_font_be32(&out, start)
    if full {
        // Windows, full Unicode.
        test_font_be16(&out, 3)
        test_font_be16(&out, 10)
        test_font_be32(&out, start + table.len())
    }
    i = 0
    for i < table.len() {
        out.push(table[i])
        i += 1
    }
    if full {
        // Format 12: one group per character.
        test_font_be16(&out, 12)
        test_font_be16(&out, 0)
        test_font_be32(&out, 16 + 12 * sorted.len())
        test_font_be32(&out, 0)
        test_font_be32(&out, sorted.len())
        i = 0
        for i < sorted.len() {
            test_font_be32(&out, sorted[i].c)
            test_font_be32(&out, sorted[i].c)
            test_font_be32(&out, i + 1)
            i += 1
        }
    }
    return out
}

// UTF-16 big-endian bytes of UTF-8 `value`.
fn test_font_utf16(string value):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var cps = test_font_chars(value)
    var i = 0
    for i < cps.len() {
        var c = cps[i]
        if c >= 0x10000 {
            var v = c - 0x10000
            test_font_be16(&out, 0xd800 + (v >> 10))
            test_font_be16(&out, 0xdc00 + (v & 0x3ff))
        } else {
            test_font_be16(&out, c)
        }
        i += 1
    }
    return out
}

fn test_font_ascii_alnum(u8 c):bool {
    return (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
}

// name table with Windows Unicode records.
fn test_font_name(test_font_names_t names):vec<u8> {
    var full_len = names.family.len() + 1 + names.subfamily.len()
    var full = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < names.family.len() {
        full.push(names.family[i])
        i += 1
    }
    full.push(32)
    i = 0
    for i < names.subfamily.len() {
        full.push(names.subfamily[i])
        i += 1
    }
    var ps = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    i = 0
    for i < names.family.len() {
        if test_font_ascii_alnum(names.family[i]) { ps.push(names.family[i]) }
        i += 1
    }
    ps.push(45)
    i = 0
    for i < names.subfamily.len() {
        ps.push(names.subfamily[i])
        i += 1
    }
    var full_s = string.alloc(&ac.heap, &full[0] as anyptr, full_len)
    var ps_s = string.alloc(&ac.heap, &ps[0] as anyptr, ps.len())
    var ids = vec<int>.alloc(&ac.heap, 0, 0)
    var values = vec<string>.alloc(&ac.heap, '', 0)
    ids.push(1)
    values.push(names.family)
    ids.push(2)
    values.push(names.subfamily)
    ids.push(4)
    values.push(full_s)
    ids.push(6)
    values.push(ps_s)
    if names.has_typographic_family {
        ids.push(16)
        values.push(names.typographic_family)
    }
    if names.has_typographic_subfamily {
        ids.push(17)
        values.push(names.typographic_subfamily)
    }
    var records = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var storage = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var offset = 0
    i = 0
    for i < ids.len() {
        var bytes = test_font_utf16(values[i])
        test_font_be16(&records, 3)
        test_font_be16(&records, 1)
        test_font_be16(&records, 0x0409)
        test_font_be16(&records, ids[i])
        test_font_be16(&records, bytes.len())
        test_font_be16(&records, offset)
        offset += bytes.len()
        var j = 0
        for j < bytes.len() {
            storage.push(bytes[j])
            j += 1
        }
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&out, 0)
    test_font_be16(&out, ids.len())
    test_font_be16(&out, 6 + 12 * ids.len())
    i = 0
    for i < records.len() {
        out.push(records[i])
        i += 1
    }
    i = 0
    for i < storage.len() {
        out.push(storage[i])
        i += 1
    }
    return out
}

// OS/2 table, where fontconfig reads weight and slant.
fn test_font_os2(int weight, bool bold, bool italic):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be16(&out, 4)
    test_font_be16(&out, 500)
    test_font_be16(&out, weight)
    test_font_be16(&out, 5)
    test_font_be16(&out, 0)
    test_font_be16(&out, 650)
    test_font_be16(&out, 600)
    test_font_be16(&out, 0)
    test_font_be16(&out, 75)
    test_font_be16(&out, 650)
    test_font_be16(&out, 600)
    test_font_be16(&out, 0)
    test_font_be16(&out, 350)
    test_font_be16(&out, 50)
    test_font_be16(&out, 250)
    test_font_be16(&out, 0)
    test_font_zeros(&out, 10)
    test_font_zeros(&out, 16)
    test_font_tag(&out, 'CPUI')
    var selection = 0
    if bold { selection = 0x20 }
    if italic { selection = selection | 0x01 }
    if !bold && !italic { selection = selection | 0x40 }
    test_font_be16(&out, selection)
    test_font_be16(&out, 0xffff)
    test_font_be16(&out, 0)
    test_font_be16(&out, 800)
    test_font_be16(&out, 0x10000 - 200)
    test_font_be16(&out, 0)
    test_font_be16(&out, 800)
    test_font_be16(&out, 200)
    test_font_be32(&out, 1)
    test_font_be32(&out, 0)
    test_font_be16(&out, 500)
    test_font_be16(&out, 700)
    test_font_be16(&out, 0)
    test_font_be16(&out, 32)
    test_font_be16(&out, 1)
    return out
}

// post table, version 3 (no glyph names).
fn test_font_post():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    test_font_be32(&out, 0x00030000)
    test_font_be32(&out, 0)
    test_font_be16(&out, 0x10000 - 100)
    test_font_be16(&out, 50)
    test_font_be32(&out, 0)
    var k = 0
    for k < 4 {
        test_font_be32(&out, 0)
        k += 1
    }
    return out
}

// The UTF-8 text of code points `chars`.
pub fn test_font_text(vec<int> chars):string {
    var b = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < chars.len() {
        var c = chars[i]
        if c < 0x80 {
            b.push(c as u8)
        } else if c < 0x800 {
            b.push((0xc0 | (c >> 6)) as u8)
            b.push((0x80 | (c & 63)) as u8)
        } else if c < 0x10000 {
            b.push((0xe0 | (c >> 12)) as u8)
            b.push((0x80 | ((c >> 6) & 63)) as u8)
            b.push((0x80 | (c & 63)) as u8)
        } else {
            b.push((0xf0 | (c >> 18)) as u8)
            b.push((0x80 | ((c >> 12) & 63)) as u8)
            b.push((0x80 | ((c >> 6) & 63)) as u8)
            b.push((0x80 | (c & 63)) as u8)
        }
        i += 1
    }
    if b.len() == 0 { return '' }
    return string.alloc(&ac.heap, &b[0] as anyptr, b.len())
}
