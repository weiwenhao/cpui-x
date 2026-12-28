#!target darwin

import allocator as ac
import libc
import cpui.src.font.{
    FONT_DATA_MAPPED, FONT_DATA_OWNED, FONT_FACE_GLYPH_TABLES, font_coords_t, font_data_release, font_data_t,
    font_face_glyph_table, font_face_has_table, font_face_open, font_face_open_at, font_face_select,
    font_face_weight_range, font_file_first, font_file_t, font_is_modifiable, font_load, font_loaded_live,
    font_match_bold_ratio, font_outline_at, font_sfnt_glyph, font_sfnt_name, font_sfnt_open, font_sfnt_postscript_name, font_sfnt_t, font_spec_name,
    font_spec_resolve, font_system_slot_t, font_var_advance, font_var_instance_coords, font_var_instance_count,
    font_var_instance_postscript_id, system_fonts_apple, system_outline_advance, system_outline_commands,
    system_outline_new,
}

// cpui-render/src/text/font/face/tests.rs: font selection, weights, and file loading and sharing.
// Face::open / open_at are font_face_open / font_face_open_at (font_face.x), whose face is the
// slot font_system_open_at makes; select is font_face_select; load is font_load (font_load.x).
//
// Left out: bold_files_next_to_the_regular_one_are_used, which runs on Linux only (DejaVu and Noto
// files beside their bold ones under /usr/share/fonts).

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', name)
    }
}

fn near(f32 a, f32 b, f32 tolerance):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < tolerance
}

fn itoa(int v):string {
    [u8; 24] buf = []
    var n = v
    var i = 24
    if n == 0 {
        i -= 1
        buf[i] = 48
    }
    for n > 0 {
        i -= 1
        buf[i] = (48 + n % 10) as u8
        n = n / 10
    }
    return string.alloc(&ac.heap, &buf[i] as anyptr, 24 - i)
}

// ---------------------------------------------------------------------------
// Fonts for tests (font/tests.rs bare_font, test_font.rs font and collection).

fn be16(ptr<vec<u8>> out, int v) {
    (*out).push(((v >> 8) & 255) as u8)
    (*out).push((v & 255) as u8)
}

fn be32(ptr<vec<u8>> out, int v) {
    (*out).push(((v >> 24) & 255) as u8)
    (*out).push(((v >> 16) & 255) as u8)
    (*out).push(((v >> 8) & 255) as u8)
    (*out).push((v & 255) as u8)
}

fn bytes(ptr<vec<u8>> out, string s) {
    var i = 0
    for i < s.len() {
        (*out).push(s[i])
        i += 1
    }
}

fn zeros(ptr<vec<u8>> out, int n) {
    var i = 0
    for i < n {
        (*out).push(0)
        i += 1
    }
}

fn new_bytes():vec<u8> {
    return vec<u8>.alloc(&ac.heap, 0 as u8, 0)
}

// bare_font: a font directory listing `tags`, every table empty.
fn bare_font(vec<string> tags):vec<u8> {
    var data = new_bytes()
    var count = tags.len()
    be32(&data, 0x00010000)
    be16(&data, count)
    zeros(&data, 6)
    var end = 12 + 16 * count
    var i = 0
    for i < count {
        bytes(&data, tags[i])
        be32(&data, 0)
        be32(&data, end)
        be32(&data, 0)
        i += 1
    }
    return data
}

fn tags2(string a, string b):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push(a)
    out.push(b)
    return out
}

type table_t = struct {
    string tag
    vec<u8> data
}

fn checksum(vec<u8> data):int {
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

fn head(bool bold, bool italic):vec<u8> {
    var out = new_bytes()
    be32(&out, 0x00010000)
    be32(&out, 0x00010000)
    be32(&out, 0)
    be32(&out, 0x5F0F3CF5)
    be16(&out, 3)
    be16(&out, 1000)
    zeros(&out, 16)
    be16(&out, 0)
    be16(&out, 0)
    be16(&out, 1000)
    be16(&out, 1000)
    var style = 0
    if bold { style = style | 1 }
    if italic { style = style | 2 }
    be16(&out, style)
    be16(&out, 8)
    be16(&out, 2)
    be16(&out, 0)
    be16(&out, 0)
    return out
}

fn hhea(int glyphs, int max_advance):vec<u8> {
    var out = new_bytes()
    be32(&out, 0x00010000)
    be16(&out, 800)
    be16(&out, 0xffff - 199)
    be16(&out, 0)
    be16(&out, max_advance)
    be16(&out, 0)
    be16(&out, 0)
    be16(&out, max_advance)
    be16(&out, 1)
    be16(&out, 0)
    be16(&out, 0)
    zeros(&out, 8)
    be16(&out, 0)
    be16(&out, glyphs)
    return out
}

fn maxp(int glyphs):vec<u8> {
    var out = new_bytes()
    be32(&out, 0x00010000)
    be16(&out, glyphs)
    be16(&out, 0)
    be16(&out, 0)
    zeros(&out, 22)
    return out
}

// cmap without characters: the required 0xFFFF segment only.
fn cmap():vec<u8> {
    var out = new_bytes()
    be16(&out, 0)
    be16(&out, 1)
    be16(&out, 3)
    be16(&out, 1)
    be32(&out, 12)
    be16(&out, 4)
    be16(&out, 24)
    be16(&out, 0)
    be16(&out, 2)
    be16(&out, 2)
    be16(&out, 0)
    be16(&out, 0)
    be16(&out, 0xffff)
    be16(&out, 0)
    be16(&out, 0xffff)
    be16(&out, 1)
    be16(&out, 0)
    return out
}

type entry_t = struct {
    int id
    string value
}

fn name_table(string family, string subfamily, string typo_family, string typo_subfamily):vec<u8> {
    // The PostScript name: the family's ASCII letters and digits, a hyphen, the subfamily.
    var ps = new_bytes()
    var i = 0
    for i < family.len() {
        var c = family[i]
        if (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) { ps.push(c) }
        i += 1
    }
    ps.push(45)
    bytes(&ps, subfamily)
    var full = new_bytes()
    bytes(&full, family)
    full.push(32)
    bytes(&full, subfamily)
    var entries = vec<entry_t>.alloc(&ac.heap, entry_t{}, 0)
    entries.push(entry_t{id: 1, value: family})
    entries.push(entry_t{id: 2, value: subfamily})
    entries.push(entry_t{id: 4, value: string.alloc(&ac.heap, &full[0] as anyptr, full.len())})
    entries.push(entry_t{id: 6, value: string.alloc(&ac.heap, &ps[0] as anyptr, ps.len())})
    if typo_family.len() > 0 { entries.push(entry_t{id: 16, value: typo_family}) }
    if typo_subfamily.len() > 0 { entries.push(entry_t{id: 17, value: typo_subfamily}) }
    var records = new_bytes()
    var storage = new_bytes()
    var offset = 0
    i = 0
    for i < entries.len() {
        var value = entries[i].value
        // ASCII as UTF-16BE.
        var n = 2 * value.len()
        be16(&records, 3)
        be16(&records, 1)
        be16(&records, 0x0409)
        be16(&records, entries[i].id)
        be16(&records, n)
        be16(&records, offset)
        offset += n
        var k = 0
        for k < value.len() {
            be16(&storage, value[k] as int)
            k += 1
        }
        i += 1
    }
    var out = new_bytes()
    be16(&out, 0)
    be16(&out, entries.len())
    be16(&out, 6 + 12 * entries.len())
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

fn os2(int weight, bool bold, bool italic):vec<u8> {
    var out = new_bytes()
    be16(&out, 4)
    be16(&out, 500)
    be16(&out, weight)
    be16(&out, 5)
    be16(&out, 0)
    be16(&out, 650)
    be16(&out, 600)
    be16(&out, 0)
    be16(&out, 75)
    be16(&out, 650)
    be16(&out, 600)
    be16(&out, 0)
    be16(&out, 350)
    be16(&out, 50)
    be16(&out, 250)
    be16(&out, 0)
    zeros(&out, 26)
    bytes(&out, 'CPUI')
    var selection = 0
    if bold { selection = 0x20 }
    if italic { selection = selection | 1 }
    if !bold && !italic { selection = selection | 0x40 }
    be16(&out, selection)
    be16(&out, 0xffff)
    be16(&out, 0)
    be16(&out, 800)
    be16(&out, 0xffff - 199)
    be16(&out, 0)
    be16(&out, 800)
    be16(&out, 200)
    be32(&out, 1)
    be32(&out, 0)
    be16(&out, 500)
    be16(&out, 700)
    be16(&out, 0)
    be16(&out, 32)
    be16(&out, 1)
    return out
}

fn post():vec<u8> {
    var out = new_bytes()
    be32(&out, 0x00030000)
    be32(&out, 0)
    be16(&out, 0xffff - 99)
    be16(&out, 50)
    be32(&out, 0)
    zeros(&out, 16)
    return out
}

// test_font.rs build without characters: .notdef alone.
fn build(string family, string subfamily, string typo_family, string typo_subfamily, int weight, bool italic):vec<u8> {
    var bold = weight >= 600
    var hmtx = new_bytes()
    be16(&hmtx, 500)
    be16(&hmtx, 0)
    var loca = new_bytes()
    be16(&loca, 0)
    be16(&loca, 0)
    var tables = vec<table_t>.alloc(&ac.heap, table_t{}, 0)
    // Sorted by tag.
    tables.push(table_t{tag: 'OS/2', data: os2(weight, bold, italic)})
    tables.push(table_t{tag: 'cmap', data: cmap()})
    tables.push(table_t{tag: 'glyf', data: new_bytes()})
    tables.push(table_t{tag: 'head', data: head(bold, italic)})
    tables.push(table_t{tag: 'hhea', data: hhea(1, 500)})
    tables.push(table_t{tag: 'hmtx', data: hmtx})
    tables.push(table_t{tag: 'loca', data: loca})
    tables.push(table_t{tag: 'maxp', data: maxp(1)})
    tables.push(table_t{tag: 'name', data: name_table(family, subfamily, typo_family, typo_subfamily)})
    tables.push(table_t{tag: 'post', data: post()})
    var count = tables.len()
    var power = 1
    var shift = 0
    for power * 2 <= count {
        power *= 2
        shift += 1
    }
    var out = new_bytes()
    be32(&out, 0x00010000)
    be16(&out, count)
    be16(&out, power * 16)
    be16(&out, shift)
    be16(&out, count * 16 - power * 16)
    var offset = 12 + 16 * count
    var body = new_bytes()
    var i = 0
    for i < count {
        var data = tables[i].data
        bytes(&out, tables[i].tag)
        be32(&out, checksum(data))
        be32(&out, offset)
        be32(&out, data.len())
        var k = 0
        for k < data.len() {
            body.push(data[k])
            k += 1
        }
        var padded = (data.len() + 3) & ~3
        zeros(&body, padded - data.len())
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

// test_font.rs font: typographic names equal to the legacy ones.
fn font(string family, string subfamily, int weight, bool italic):vec<u8> {
    return build(family, subfamily, family, subfamily, weight, italic)
}

// test_font.rs collection of two fonts.
fn collection(vec<u8> a, vec<u8> b):vec<u8> {
    var fonts = vec<vec<u8>>.alloc(&ac.heap, new_bytes(), 0)
    fonts.push(a)
    fonts.push(b)
    var header = 12 + 4 * fonts.len()
    var out = new_bytes()
    bytes(&out, 'ttcf')
    be32(&out, 0x00010000)
    be32(&out, fonts.len())
    var start = header
    var i = 0
    for i < fonts.len() {
        be32(&out, start)
        start += fonts[i].len()
        i += 1
    }
    start = header
    i = 0
    for i < fonts.len() {
        var font = fonts[i]
        // Table offsets in a collection are from the start of the file.
        var count = ((font[4] as int) << 8) | (font[5] as int)
        var k = 0
        for k < font.len() {
            var byte = font[k] as int
            var record = k - 12
            if k >= 12 && record < 16 * count && record % 16 >= 8 && record % 16 < 12 {
                var at = k - (record % 16 - 8)
                var value = ((font[at] as int) << 24) | ((font[at + 1] as int) << 16) | ((font[at + 2] as int) << 8) | (font[at + 3] as int)
                value += start
                byte = (value >> (8 * (3 - (record % 16 - 8)))) & 255
            }
            out.push(byte as u8)
            k += 1
        }
        start += font.len()
        i += 1
    }
    return out
}

// ---------------------------------------------------------------------------
// Files.

fn temp(string name):string {
    var out = new_bytes()
    bytes(&out, '/tmp/cpui-')
    bytes(&out, name)
    out.push(45)
    bytes(&out, itoa(libc.getpid() as int))
    bytes(&out, '.ttf')
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn write(string path, string contents) {
    var file = libc.fopen(path.to_cstr(), 'wb'.to_cstr())
    if contents.len() > 0 { libc.fwrite(contents.ref(), 1 as u64, contents.len() as u64, file) }
    libc.fclose(file)
}

fn data_is(ptr<font_data_t> data, string want):bool {
    if data == null || data.len != want.len() { return false }
    var i = 0
    for i < want.len() {
        var p = (data.bytes as int + i) as anyptr as ptr<u8>
        if *p != want[i] { return false }
        i += 1
    }
    return true
}

fn postscript(font_system_slot_t face):string {
    var name = font_sfnt_postscript_name(face.sfnt)
    check(name.has, 'every system font has a PostScript name')
    return name.value
}

fn coords_equal(font_coords_t a, font_coords_t b):bool {
    if a.count != b.count { return false }
    var i = 0
    for i < a.count {
        if a.v[i] != b.v[i] { return false }
        i += 1
    }
    return true
}

fn file_named(string path, string ps):font_file_t {
    return font_file_t{path: path, has_postscript: true, postscript: ps}
}

// ---------------------------------------------------------------------------
// Tests.

// cpui runs this on Linux with its fontconfig test fonts; the collection here is the same one,
// built by test_font.rs collection, so it runs everywhere.
fn a_collection_can_be_selected_by_index() {
    var data = collection(font('Cpui Collection', 'Regular', 400, false), font('Cpui Collection', 'Bold', 700, false))
    var at0 = font_file_t{path: 'x.ttc', has_index: true, index: 0 as u32}
    var regular = font_face_select(&data[0] as anyptr, data.len(), at0)
    check(regular.ok, 'collection: index 0 is selected')
    var font = font_sfnt_open(&data[0] as anyptr, data.len(), regular.index)
    check(font_sfnt_postscript_name(font).value == 'CpuiCollection-Regular', 'collection: index 0 is CpuiCollection-Regular')
    var at1 = font_file_t{path: 'x.ttc', has_index: true, index: 1 as u32}
    var bold = font_face_select(&data[0] as anyptr, data.len(), at1)
    check(bold.ok, 'collection: index 1 is selected')
    font = font_sfnt_open(&data[0] as anyptr, data.len(), bold.index)
    check(font_sfnt_postscript_name(font).value == 'CpuiCollection-Bold', 'collection: index 1 is CpuiCollection-Bold')
}

// select(...).map(|s| s.system): 0 none, 1 Some(false), 2 Some(true).
fn system_of(vec<string> tags):int {
    var data = bare_font(tags)
    var selected = font_face_select(&data[0] as anyptr, data.len(), font_file_first('bare.ttf'))
    if !selected.ok { return 0 }
    if selected.system { return 2 }
    return 1
}

fn only_fonts_with_drawable_glyphs_are_selected() {
    // Any table drawn here qualifies; an `hvgl` not read here only on Apple platforms.
    var i = 0
    for i < FONT_FACE_GLYPH_TABLES {
        var tag = font_face_glyph_table(i)
        check(system_of(tags2('cmap', tag)) == 1, tag)
        i += 1
    }
    var tags = tags2('cmap', 'hmtx')
    tags.push('hvgl')
    var want = 0
    if system_fonts_apple() { want = 2 }
    check(system_of(tags) == want, 'an hvgl of an unknown version is drawn by the system on Apple platforms only')
    check(system_of(tags2('cmap', 'hmtx')) == 0, 'without glyph tables nothing is selected')
}

fn named_instances_of_variable_fonts_are_selected_by_postscript_name() {
    // Since macOS 15 `PingFangSC-Regular` is only a named instance of `PingFangSC-Medium`.
    var file = font_spec_resolve(font_spec_name('苹方-简'))
    check(file.path.len() > 0, 'PingFang ships with macOS')
    var face = font_face_open(file)
    check(face.has_loaded, 'PingFang opens')
    var font = face.sfnt
    var count = font_var_instance_count(font)
    if count == 0 {
        return // Older PingFang is static, one font per weight.
    }
    var semibold = false
    var regular = -1
    var i = 0
    for i < count {
        var id = font_var_instance_postscript_id(font, i)
        if id >= 0 {
            var name = font_sfnt_name(font, id)
            if name.has && name.value == 'PingFangSC-Semibold' { semibold = true }
            if name.has && name.value == 'PingFangSC-Regular' && regular < 0 { regular = i }
        }
        i += 1
    }
    check(semibold, 'the named instances include PingFangSC-Semibold')
    check(regular >= 0, 'named instances include regular')
    if regular >= 0 { check(coords_equal(face.coords, font_var_instance_coords(font, regular)), 'the face is at the regular instance') }
}

fn pingfang_is_drawn_here_and_by_the_system_alike() {
    var file = font_spec_resolve(font_spec_name('苹方-简'))
    var face = font_face_open(file)
    check(face.has_loaded, 'PingFang opens')
    var font = face.sfnt
    check(face.system == null && font.has_outlines, 'PingFang is read here')
    if font.hvgl_off <= 0 { return } // `glyf` before macOS 15, `CFF ` on 27.
    var system = system_outline_new(file.path, 'PingFangSC-Regular', font)
    check(system != null, 'the system opens PingFang too')
    // CoreText adds the same `trak` tracking to every glyph, so the difference from the font's
    // own advances must be constant; a wrong instance differs between Latin and Han.
    [int; 4] chars = [0x4e2d, 0x61, 0x30, 0x3002]
    [f32; 4] gaps = [0.0, 0.0, 0.0, 0.0]
    var i = 0
    for i < 4 {
        var glyph = font_sfnt_glyph(font, chars[i])
        check(glyph != 0, 'PingFang has the character')
        var ours = font_var_advance(font, glyph, face.coords) * (1000.0 as f32) / (font.units_per_em as f32)
        gaps[i] = system_outline_advance(system, glyph, 1000.0) - ours
        i += 1
    }
    i = 0
    for i < 4 {
        check(near(gaps[i], gaps[0], 0.5), 'the system advances differ from the font by one constant')
        i += 1
    }
    check(near(gaps[0], 0.0, 10.0), 'the constant is small')
    // Every 97th glyph, and two of the text above.
    var glyph = 0
    var drawn = 0
    var worst = 0.0 as f32
    for glyph < font.num_glyphs {
        var gap = outline_gap(font, system, glyph as u16, face.coords)
        if gap > worst { worst = gap }
        if gap >= 0.0 as f32 { drawn += 1 }
        glyph += 97
    }
    check(drawn > 300, 'the glyphs have the same commands')
    check(outline_gap(font, system, font_sfnt_glyph(font, 0x4e2d), face.coords) >= 0.0 as f32, 'and so has 中')
    check(worst < 0.01 as f32, 'the points are where the system has them')
    var space = font_outline_at(font, font_sfnt_glyph(font, 32), face.coords, 0.0 as f32)
    check(space.ok && space.value.outline.len() == 0, 'a space has no outline')
}

// How far apart the outline read from the font and that of the system are, in font units; -1 when their commands differ.
fn outline_gap(font_sfnt_t font, anyptr system, u16 glyph, font_coords_t coords):f32 {
    var upem = font.units_per_em as f32
    var ours = font_outline_at(font, glyph, coords, 0.0 as f32)
    var b = system_outline_commands(system, glyph, upem)
    if !ours.ok { return -1.0 }
    var a = ours.value.outline
    if a.len() != b.len() { return -1.0 }
    var worst = 0.0 as f32
    var i = 0
    for i < a.len() {
        if a[i].kind != b[i].kind { return -1.0 }
        // Ours is in em, y down.
        [f32; 4] gaps = [a[i].x0 * upem - b[i].x0, a[i].y0 * upem + b[i].y0, a[i].x1 * upem - b[i].x1, a[i].y1 * upem + b[i].y1]
        for k in 0..4 {
            var gap = gaps[k]
            if gap < 0.0 as f32 { gap = -gap }
            if gap > worst { worst = gap }
        }
        i += 1
    }
    a.deinit()
    b.deinit()
    return worst
}

fn a_collection_opens_the_face_named_by_its_postscript_name() {
    var path = '/System/Library/Fonts/Menlo.ttc'
    var face = font_face_open(file_named(path, 'Menlo-Bold'))
    check(face.has_loaded, 'Menlo ships with macOS')
    check(postscript(face) == 'Menlo-Bold', 'the PostScript name picks Menlo-Bold')

    // Without a PostScript name, or with an unknown one, the first font is used.
    var first = font_face_open(font_file_first(path))
    check(postscript(first) == 'Menlo-Regular', 'without a name the first font')
    var unknown = font_face_open(file_named(path, 'Menlo-Nothing'))
    check(postscript(unknown) == 'Menlo-Regular', 'with an unknown name the first font')
}

fn weight_follows_the_axis_and_the_rest_is_emboldened() {
    var ratio = font_match_bold_ratio()

    // With a weight axis only the coordinates change.
    var sf = font_file_first('/System/Library/Fonts/SFNSMono.ttf')
    var regular = font_face_open(sf)
    check(regular.has_loaded, 'SF Mono ships with macOS')
    var range = font_face_weight_range(regular.sfnt)
    check(range[0], 'SF Mono has a weight axis')
    var max = range[2]
    var bold = font_face_open_at(sf, 300 as i16)
    check(!coords_equal(bold.coords, regular.coords), 'bold moves the coordinates')
    check(regular.embolden == 0.0 && bold.embolden == 0.0, 'nothing is widened along the axis')
    check(coords_equal(font_face_open_at(sf, 0 as i16).coords, regular.coords), 'no shift is the regular')
    // Past the axis, the rest is widened.
    var past = font_face_open_at(sf, ((max - 400.0) as int + 150) as i16)
    check(near(past.embolden, ratio / 2.0, 0.000001), 'past the axis the rest is widened')

    // Menlo has no axis and a bold (700) in the same file: +300 takes the bold; +200 keeps the
    // regular and +450 the bold, widening the difference.
    var menlo = font_file_first('/System/Library/Fonts/Menlo.ttc')
    var menlo_bold = font_face_open_at(menlo, 300 as i16)
    check(postscript(menlo_bold) == 'Menlo-Bold' && menlo_bold.embolden == 0.0, 'Menlo +300 is Menlo-Bold')
    var medium = font_face_open_at(menlo, 200 as i16)
    check(postscript(medium) == 'Menlo-Regular', 'Menlo +200 keeps the regular')
    check(near(medium.embolden, ratio * 2.0 / 3.0, 0.000001), 'Menlo +200 is widened by two thirds')
    var black = font_face_open_at(menlo, 450 as i16)
    check(postscript(black) == 'Menlo-Bold', 'Menlo +450 is Menlo-Bold')
    check(near(black.embolden, ratio / 2.0, 0.000001), 'Menlo +450 widens the rest')
    // Italics look among italics only.
    var italic = file_named('/System/Library/Fonts/Menlo.ttc', 'Menlo-Italic')
    check(postscript(font_face_open_at(italic, 300 as i16)) == 'Menlo-BoldItalic', 'Menlo-Italic +300 is Menlo-BoldItalic')
    // Lighter weights take a lighter sibling.
    var heavy = file_named('/System/Library/Fonts/Menlo.ttc', 'Menlo-Bold')
    check(postscript(font_face_open_at(heavy, -300 as i16)) == 'Menlo-Regular', 'Menlo-Bold -300 is Menlo-Regular')

    // Monaco has no siblings: heavier is widened, lighter is left alone.
    var monaco = font_file_first('/System/Library/Fonts/Monaco.ttf')
    check(font_face_open_at(monaco, 300 as i16).embolden == ratio, 'Monaco +300 is widened')
    check(font_face_open_at(monaco, -100 as i16).embolden == 0.0, 'Monaco -100 is left alone')
}

// Fonts the current user can modify are read into memory; root's are mapped.
fn only_files_users_cannot_change_are_mapped() {
    var path = temp('font')
    write(path, 'not really a font')
    var data = font_load(path)
    check(data != null, 'the file loads')
    check(data_is(data, 'not really a font'), 'the contents are the file')
    // As root (e.g. in a container) the test file is mapped too, and truncating it is unsafe.
    var root = libc.geteuid() == 0
    check((data.kind == FONT_DATA_OWNED) == !root, 'the user file is read into memory')
    if !root {
        // Truncation leaves the loaded contents intact.
        write(path, '')
        check(data_is(data, 'not really a font'), 'truncation leaves the loaded contents intact')
    }
    font_data_release(data)
    libc.remove(path.to_cstr())
    // Files of root are still mapped.
    var system = font_load('/etc/hosts')
    check(system != null && system.kind == FONT_DATA_MAPPED, 'files of root are mapped')
    font_data_release(system)
}

// Read-only files of other accounts, such as system services, count as unmodifiable.
fn files_of_other_accounts_are_not_modifiable() {
    var user = 501 as u32
    var service = 242 as u32
    // The current user's file.
    check(font_is_modifiable(user, 0x1a4 as u32, user), 'the user file is modifiable')
    // Files of root and of another account.
    check(!font_is_modifiable(0 as u32, 0x1a4 as u32, user), 'a root file is not')
    check(!font_is_modifiable(service, 0x1a4 as u32, user), 'a service file is not')
    // Group or other write access makes any file modifiable.
    check(font_is_modifiable(service, 0x1b4 as u32, user), 'group write makes it modifiable')
    check(font_is_modifiable(0 as u32, 0x1a6 as u32, user), 'other write makes it modifiable')
    // As root, root's files are mapped but other accounts' files may change.
    check(!font_is_modifiable(0 as u32, 0x1a4 as u32, 0 as u32), 'root files are stable for root')
    check(font_is_modifiable(user, 0x1a4 as u32, 0 as u32), 'user files are not stable for root')
}

// One file is loaded once, reread after replacement and freed when unused.
fn faces_of_one_file_share_its_content() {
    var path = temp('shared')
    write(path, 'first')
    var first = font_load(path)
    var again = font_load(path)
    check(first != null && first == again, 'an unchanged file in use yields the same copy')
    font_data_release(again)
    // New contents load anew; the loaded copy is unchanged.
    write(path, 'second, longer')
    var second = font_load(path)
    check(data_is(second, 'second, longer'), 'the new contents load')
    check(first != second, 'the new contents are another copy')
    check(data_is(first, 'first'), 'the loaded copy is unchanged')
    font_data_release(first)
    check(font_loaded_live(path) == 1, 'one copy in use')
    font_data_release(second)
    check(font_loaded_live(path) == 0, 'none in use')
    libc.remove(path.to_cstr())
}

fn main() {
    a_collection_can_be_selected_by_index()
    only_fonts_with_drawable_glyphs_are_selected()
    named_instances_of_variable_fonts_are_selected_by_postscript_name()
    pingfang_is_drawn_here_and_by_the_system_alike()
    a_collection_opens_the_face_named_by_its_postscript_name()
    weight_follows_the_axis_and_the_rest_is_emboldened()
    only_files_users_cannot_change_are_mapped()
    files_of_other_accounts_are_not_modifiable()
    faces_of_one_file_share_its_content()
    println('u_font_face tests:', g_pass, 'passed,', g_fail, 'failed')
}
