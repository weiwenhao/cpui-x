mod font

// Port of face.rs select, find, has_table, open_font and Face::open / Face::open_at, over the
// font catalog: a face opened here is the slot font_system_open_at makes (font_system.x), from a
// catalog the opened files are loaded into (font_load.x), shared by every face opened so.

// GLYPH_TABLES: glyph tables drawn here. Fonts with only other formats shape fine but render
// blank.
pub fn font_face_glyph_table(int i):string {
    if i == 0 { return 'glyf' }
    if i == 1 { return 'CFF ' }
    if i == 2 { return 'CFF2' }
    if i == 3 { return 'sbix' }
    return 'CBDT'
}

pub const FONT_FACE_GLYPH_TABLES = 5

// The table directory of font `index` of `data` (FontRef::from_index): its offset, or -1 when
// `data` is neither a font nor a collection with that many fonts, or the directory is cut short.
fn font_face_directory(anyptr data, int len, u32 index):int {
    if data == null || len < 12 { return -1 }
    var magic = font_sfnt_u32(data, len, 0)
    var at = 0
    if magic == 0x74746366 {
        if (index as int) >= font_sfnt_face_count(data, len) { return -1 }
        at = font_sfnt_u32(data, len, 12 + 4 * (index as int))
        if at < 0 || at + 12 > len { return -1 }
        magic = font_sfnt_u32(data, len, at)
    } else if index != 0 {
        return -1
    }
    if !font_sfnt_magic_ok(magic) { return -1 }
    var count = font_sfnt_u16(data, len, at + 4)
    if count < 0 || at + 12 + 16 * count > len { return -1 }
    return at
}

// open_font: whether font `index` of `data` opens.
pub fn font_face_opens(anyptr data, int len, u32 index):bool {
    return font_face_directory(data, len, index) >= 0
}

// has_table: whether the font at `index` of `data` has the table `tag` within `data`.
pub fn font_face_has_table(anyptr data, int len, u32 index, string tag):bool {
    var at = font_face_directory(data, len, index)
    if at < 0 { return false }
    var count = font_sfnt_u16(data, len, at + 4)
    var i = 0
    for i < count {
        var record = at + 12 + 16 * i
        if font_sfnt_tag_is(data, len, record, tag) {
            var offset = font_sfnt_u32(data, len, record + 8)
            var length = font_sfnt_u32(data, len, record + 12)
            return offset >= 0 && length >= 0 && offset + length <= len
        }
        i += 1
    }
    return false
}

// Selected: the chosen font's index, the named instance when the requested PostScript name is
// one (else -1), and whether the system draws its glyphs (`hvgl` of a version not read here).
pub type font_selected_t = struct {
    bool ok
    u32 index
    int instance
    bool system
}

// find: the font of `data` with the PostScript name `postscript`, else one with a named instance
// of that name. The names are read with the font's sfnt, so a font this renderer does not open
// is not found by name.
fn font_face_find(anyptr data, int len, string postscript):font_selected_t {
    var count = font_sfnt_face_count(data, len)
    var index = 0
    for index < count {
        var font = font_sfnt_open(data, len, index as u32)
        var name = font_sfnt_postscript_name(font)
        if name.has && name.value == postscript { return font_selected_t{ok: true, index: index as u32, instance: -1} }
        index += 1
    }
    index = 0
    for index < count {
        var font = font_sfnt_open(data, len, index as u32)
        var instance = font_catalog_named_instance(font, postscript)
        if instance >= 0 { return font_selected_t{ok: true, index: index as u32, instance: instance} }
        index += 1
    }
    return font_selected_t{instance: -1}
}

// select: the font in `data` that `file` names: by PostScript name (named instances of variable
// fonts too), else at its collection index, else the first. Not ok when the data cannot be
// parsed or the font has no drawable glyphs; `hvgl` of another version qualifies only on Apple platforms.
pub fn font_face_select(anyptr data, int len, font_file_t file):font_selected_t {
    var selected = font_selected_t{instance: -1}
    if file.has_postscript { selected = font_face_find(data, len, file.postscript) }
    if !selected.ok {
        if file.has_index && font_face_opens(data, len, file.index) {
            selected = font_selected_t{ok: true, index: file.index, instance: -1}
        } else if font_face_opens(data, len, 0 as u32) {
            selected = font_selected_t{ok: true, index: 0 as u32, instance: -1}
        } else {
            return font_selected_t{instance: -1}
        }
    }
    var i = 0
    for i < FONT_FACE_GLYPH_TABLES {
        if font_face_has_table(data, len, selected.index, font_face_glyph_table(i)) { return selected }
        i += 1
    }
    if font_hvgl_in(data, len, selected.index) { return selected }
    if system_outline_supported() && font_face_has_table(data, len, selected.index, 'hvgl') {
        selected.system = true
        return selected
    }
    return font_selected_t{instance: -1}
}

// The catalog faces are opened from: one for the process, never copied.
var font_face_opened = font_catalog_t{}
bool font_face_opened_ready = false

fn font_face_catalog():ptr<font_catalog_t> {
    if !font_face_opened_ready {
        font_face_opened = font_catalog_new()
        font_face_opened_ready = true
    }
    return &font_face_opened
}

// Face::open: the font `file` names (by PostScript name or index in a collection). has_loaded is
// false when it cannot be opened, mapped or parsed, or has no drawable glyphs.
pub fn font_face_open(font_file_t file):font_system_slot_t {
    return font_face_open_at(file, 0 as i16)
}

// Face::open_at: like font_face_open, `shift` weight units heavier (lighter when negative).
// Strokes are only widened, so lightening stops where the font does.
pub fn font_face_open_at(font_file_t file, i16 shift):font_system_slot_t {
    var none = font_system_slot_t{files: font_system_files_new(), shift: shift, optical_axis: -1}
    var catalog = font_face_catalog()
    catalog.load_file(file.path)
    var first = font_catalog_find_path(*catalog, file.path)
    if first < 0 { return none }
    var sfnt = catalog.entries[first].sfnt
    var selected = font_face_select(sfnt.data, sfnt.len, file)
    if !selected.ok { return none }
    var at = font_catalog_find_file(*catalog, file)
    if at < 0 { return none }
    var instance = font_catalog_file_instance(*catalog, at, file)
    var name = ''
    if file.has_postscript { name = file.postscript }
    return font_system_open_at(catalog, at, instance, name, shift)
}

// weight_range: the `wght` axis's (min, max); ok false without one.
pub fn font_face_weight_range(font_sfnt_t font):(bool, f32, f32) {
    var axis = font_var_axis_index(font, 'wght')
    if axis < 0 { return (false, 0.0 as f32, 0.0 as f32) }
    var range = font_var_axis_range(font, axis)
    return (true, range[0], range[1])
}
