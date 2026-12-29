mod font

import allocator as ac
import libc
import reflect.{vec_t}

// In-memory font catalog built from byte buffers. Parses each face with
// font/font_sfnt.x and resolves FontSpec names/paths/generic families against
// the catalog. This is the pure-Nax stand-in for CoreText/fontconfig/installed
// font files: callers register bytes (embedded/synthetic fonts, downloaded
// assets) and pass the catalog to font_system_load_catalog.

pub type font_catalog_entry_t = struct {
    string path
    vec<u8> bytes
    font_sfnt_t sfnt
    font_file_t file
    int index
    int face_count
    // CoreText outlines of an `hvgl`-only face (system_outline), which ask the
    // system at their first glyph: system_state 0 untried, 1 there, 2 unavailable.
    anyptr system
    int system_state
    // CoreText outlines of a named instance of this face (face.rs select:
    // a file named by an instance's PostScript name), by that name.
    anyptr named_system
    string named_postscript
}

pub type font_catalog_t = struct {
    vec<font_catalog_entry_t> entries
}

pub fn font_catalog_new():font_catalog_t {
    return font_catalog_t{entries: vec<font_catalog_entry_t>.alloc(&ac.heap, font_catalog_entry_t{}, 0)}
}

// Room for `more` faces at once: doubling to those of a large collection would leave the heap full of holes.
fn font_catalog_t.reserve(*self, int more):void {
    var entries = &self.entries as anyptr as ptr<vec_t>
    var need = self.entries.len() + more
    if entries.capacity >= need { return }
    var data = libc.realloc(entries.data, (need * @sizeof(font_catalog_entry_t)) as u64)
    if data == null { return }
    entries.data = data
    entries.capacity = need
}

pub fn font_catalog_t.add_vec(*self, string path, vec<u8> bytes, u32 index):int {
    if bytes.len() == 0 { return -1 }
    var sfnt = font_sfnt_open(&bytes[0] as anyptr, bytes.len(), index)
    if !sfnt.ok { return -1 }
    var count = font_sfnt_face_count(&bytes[0] as anyptr, bytes.len())
    var ps = font_sfnt_postscript_name(sfnt)
    var entry = font_catalog_entry_t{
        path: path,
        bytes: bytes,
        sfnt: sfnt,
        file: font_file_t{path: path, has_postscript: ps.has, postscript: ps.value, has_index: count > 1, index: index},
        index: index as int,
        face_count: count,
    }
    self.entries.push(entry)
    return self.entries.len() - 1
}

// Adds face `index` of a font file mapped at `data` (face.rs FontData::Mapped);
// the mapping stays for the process and the entry keeps no copy of the bytes.
pub fn font_catalog_t.add_mapped(*self, string path, anyptr data, int len, u32 index):int {
    if data == null || len <= 0 { return -1 }
    var sfnt = font_sfnt_open(data, len, index)
    if !sfnt.ok { return -1 }
    var count = font_sfnt_face_count(data, len)
    var ps = font_sfnt_postscript_name(sfnt)
    var entry = font_catalog_entry_t{
        path: path,
        bytes: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        sfnt: sfnt,
        file: font_file_t{path: path, has_postscript: ps.has, postscript: ps.value, has_index: count > 1, index: index},
        index: index as int,
        face_count: count,
    }
    self.entries.push(entry)
    return self.entries.len() - 1
}

pub fn font_catalog_t.add_face(*self, string path, anyptr data, int len, u32 index):int {
    if data == null || len <= 0 { return -1 }
    var bytes = vec<u8>.alloc(&ac.heap, 0, len)
    libc.memmove(&bytes[0] as anyptr, data, len as u64)
    var at = self.add_vec(path, bytes, index)
    if at < 0 { bytes.deinit() }
    return at
}

// Adds a font given as bytes, which stay the caller's.
pub fn font_catalog_t.add_bytes(*self, string path, anyptr data, int len):int {
    if data == null || len <= 0 { return -1 }
    var face = font_sfnt_open(data, len, 0)
    if !face.ok { return -1 }
    return self.add_vec(path, font_bytes_kept(data, len), 0)
}

// The copies of the fonts given as bytes: one of each for the process, which all catalogs read.
vec<vec<u8>> g_font_bytes = []
bool g_font_bytes_ready = false

fn font_bytes_kept(anyptr data, int len):vec<u8> {
    if !g_font_bytes_ready {
        g_font_bytes = vec<vec<u8>>.alloc(&ac.heap, vec<u8>.alloc(&ac.heap, 0 as u8, 0), 0)
        g_font_bytes_ready = true
    }
    for var i = 0; i < g_font_bytes.len(); i += 1 {
        if font_bytes_equal(g_font_bytes[i], data, len) { return g_font_bytes[i] }
    }
    var copy = vec<u8>.alloc(&ac.heap, 0 as u8, len)
    libc.memmove(&copy[0] as anyptr, data, len as u64)
    g_font_bytes.push(copy)
    return copy
}

fn font_bytes_equal(vec<u8> bytes, anyptr data, int len):bool {
    return bytes.len() == len && libc.memcmp(&bytes[0] as anyptr, data, len as u64) == 0
}

pub fn font_catalog_count(font_catalog_t catalog):int {
    return catalog.entries.len()
}

pub fn font_catalog_find_path(font_catalog_t catalog, string path):int {
    for var i = 0; i < catalog.entries.len(); i += 1 {
        if catalog.entries[i].file.path == path { return i }
    }
    return -1
}

// face.rs select: matches a FontFile by path plus its selector. A PostScript
// name picks the font of that name, else the font with a named instance of
// that name (find); without a match the collection index, else the first
// font of the file.
pub fn font_catalog_find_file(font_catalog_t catalog, font_file_t file):int {
    var fallback = -1
    var indexed = -1
    for var i = 0; i < catalog.entries.len(); i += 1 {
        var e = &catalog.entries[i]
        if e.file.path == file.path {
            if fallback < 0 { fallback = i }
            if file.has_postscript {
                if e.file.has_postscript && e.file.postscript == file.postscript { return i }
            } else if !file.has_index {
                return i
            }
            if file.has_index && indexed < 0 && e.index == (file.index as int) { indexed = i }
        }
    }
    if file.has_postscript {
        for var i = 0; i < catalog.entries.len(); i += 1 {
            var e = &catalog.entries[i]
            if e.file.path == file.path && font_catalog_named_instance(e.sfnt, file.postscript) >= 0 { return i }
        }
    }
    if indexed >= 0 { return indexed }
    return fallback
}

// The named instance of `face` whose PostScript name is `postscript`; -1
// without one.
pub fn font_catalog_named_instance(font_sfnt_t face, string postscript):int {
    if !face.ok { return -1 }
    var count = font_var_instance_count(face)
    for var n = 0; n < count; n += 1 {
        var id = font_var_instance_postscript_id(face, n)
        if id >= 0 {
            var name = font_sfnt_name(face, id)
            if name.has {
                var same = name.value == postscript
                if name.value.len() > 0 { name.value.deinit() }
                if same { return n }
            }
        }
    }
    return -1
}

// The named instance `file` selects in entry `at` (find): -1 when the entry
// is selected as a whole font.
pub fn font_catalog_file_instance(font_catalog_t catalog, int at, font_file_t file):int {
    if at < 0 || at >= catalog.entries.len() || !file.has_postscript { return -1 }
    var e = &catalog.entries[at]
    if e.file.has_postscript && e.file.postscript == file.postscript { return -1 }
    return font_catalog_named_instance(e.sfnt, file.postscript)
}

// Face::open's SystemOutlines::new for entry `at` named `postscript`: the
// entry's own outlines for its own name, else those of the named instance,
// created on first use.
pub fn font_catalog_system_named(font_catalog_t catalog, int at, string postscript):anyptr {
    if at < 0 || at >= catalog.entries.len() { return null }
    var e = &catalog.entries[at]
    if postscript.len() == 0 || (e.file.has_postscript && e.file.postscript == postscript) { return font_catalog_entry_system(catalog, at) }
    if e.named_system != null && e.named_postscript == postscript {
        if system_outline_refused(e.named_system) { return null }
        return e.named_system
    }
    if !font_sfnt_system(e.sfnt) { return null }
    var font = system_outline_new(e.path, postscript, e.sfnt)
    if font != null && e.named_system == null {
        e.named_system = font
        e.named_postscript = postscript
    }
    return font
}

pub fn font_catalog_has_file(font_catalog_t catalog, font_file_t file):bool {
    var at = font_catalog_find_file(catalog, file)
    if at < 0 { return false }
    return catalog.entries[at].sfnt.ok
}

// face.rs select: the glyphs live only in `hvgl`, so the system must provide
// the outlines.
pub fn font_sfnt_system(font_sfnt_t face):bool {
    return face.ok && !face.has_outlines && face.has_hvgl
}

// face.rs Face::open: the system outlines of an `hvgl`-only entry, kept with
// it; null when the system cannot provide them (the face does not open).
pub fn font_catalog_entry_system(font_catalog_t catalog, int at):anyptr {
    if at < 0 || at >= catalog.entries.len() { return null }
    var e = &catalog.entries[at]
    if e.system_state == 0 {
        e.system_state = 2
        if font_sfnt_system(e.sfnt) {
            var name = e.file.postscript
            if !e.file.has_postscript {
                var ps = font_sfnt_postscript_name(e.sfnt)
                name = ps.value
                if !ps.has { name = '' }
            }
            if name.len() > 0 {
                var font = system_outline_new(e.path, name, e.sfnt)
                if font != null {
                    e.system = font
                    e.system_state = 1
                }
            }
        }
    }
    if e.system_state == 1 && system_outline_refused(e.system) {
        e.system = null
        e.system_state = 2
    }
    return e.system
}

fn font_catalog_drawable_at(font_catalog_t catalog, int at):bool {
    var face = catalog.entries[at].sfnt
    if font_sfnt_system(face) { return font_catalog_entry_system(catalog, at) != null }
    return font_catalog_drawable(face)
}

fn font_catalog_drawable(font_sfnt_t face):bool {
    if !face.ok { return false }
    if face.glyf_off > 0 && face.loca_off > 0 { return true }
    if face.cff_off > 0 || face.cff2_off > 0 || face.hvgl_off > 0 { return true }
    var bitmap = font_sfnt_table_bounds(face, 'sbix')
    if bitmap[1] > 0 { return true }
    var cbdt = font_sfnt_table_bounds(face, 'CBDT')
    return cbdt[1] > 0
}

fn font_catalog_can_draw(font_catalog_t catalog, font_file_t file):bool {
    var index = font_catalog_find_file(catalog, file)
    return index >= 0 && font_catalog_drawable_at(catalog, index)
}

// Finds a family by normalized family name, PostScript name and full name.
pub fn font_catalog_find_name(font_catalog_t catalog, string name):int {
    var wanted = font_str_trim(name)
    defer wanted.deinit()
    if wanted.len() == 0 { return -1 }
    for var i = 0; i < catalog.entries.len(); i += 1 {
        var f = catalog.entries[i].sfnt
        if f.ok {
            var family = font_sfnt_family(f)
            defer family.deinit()
            if family.len() > 0 && font_normalize_equal(family, wanted) { return i }
            var ps = font_sfnt_postscript_name(f)
            defer ps.value.deinit()
            if ps.has && (ps.value == wanted || font_normalize_equal(ps.value, wanted)) { return i }
            var full = font_sfnt_name(f, 4)
            defer full.value.deinit()
            if full.has && (full.value == wanted || font_normalize_equal(full.value, wanted)) { return i }
        }
    }
    return -1
}

// Finds a face whose catalog-owned bytes equal the given buffer (FontSpec::Bytes).
pub fn font_catalog_find_bytes(font_catalog_t catalog, anyptr data, int len):int {
    if data == null || len <= 0 { return -1 }
    for var i = 0; i < catalog.entries.len(); i += 1 {
        if font_bytes_equal(catalog.entries[i].bytes, data, len) { return i }
    }
    return -1
}

// font_path::resolve_face's style pick among catalog entries of `family`:
// bold+italic, then bold alone, then italic alone, then regular.
pub fn font_catalog_find_styled(font_catalog_t catalog, string family, bool bold, bool italic):int {
    var wanted = font_str_trim(family)
    defer wanted.deinit()
    if wanted.len() == 0 { return -1 }
    var best = -1
    var best_score = -1
    for var i = 0; i < catalog.entries.len(); i += 1 {
        var f = catalog.entries[i].sfnt
        var named = font_sfnt_family(f)
        defer named.deinit()
        if f.ok && font_normalize_equal(named, wanted) {
            var flags = font_sfnt_style_flags(f)
            var score = 0
            if bold && italic {
                if flags.bold && flags.italic { score = 4 } else if flags.bold && !flags.italic { score = 3 } else if !flags.bold && flags.italic { score = 2 } else { score = 1 }
            } else if bold {
                if flags.bold && !flags.italic { score = 3 } else if flags.bold { score = 2 } else if !flags.italic { score = 1 }
            } else if italic {
                if !flags.bold && flags.italic { score = 3 } else if flags.italic { score = 2 } else if !flags.bold { score = 1 }
            } else {
                if !flags.bold && !flags.italic { score = 3 } else if !flags.italic { score = 2 } else if !flags.bold { score = 1 }
            }
            if score > best_score {
                best_score = score
                best = i
            }
        }
    }
    return best
}

// FontSpec::resolve against the catalog.
pub fn font_catalog_resolve_spec(font_catalog_t catalog, font_spec_t spec, int platform):font_file_t {
    if spec.kind == FONT_SPEC_PATH {
        var at = font_catalog_find_path(catalog, spec.name)
        if at >= 0 { return catalog.entries[at].file }
        return font_file_t{}
    }
    if spec.kind == FONT_SPEC_NAME {
        // FontSpec::resolve: the file the system names (CoreText resolves family, PostScript and
        // localized names), once the platform has loaded it; else the catalog's own names.
        var resolved = font_spec_resolve(spec)
        if resolved.path.len() > 0 && font_catalog_has_file(catalog, resolved) { return resolved }
        var at = font_catalog_find_name(catalog, spec.name)
        if at >= 0 { return catalog.entries[at].file }
        return font_file_t{}
    }
    if spec.kind == FONT_SPEC_GENERIC {
        var count = font_candidates_generic_count(platform, spec.generic)
        for var i = 0; i < count; i += 1 {
            var gname = font_candidates_generic_name(platform, spec.generic, i)
            if gname.len() == 0 { break }
            var at = font_catalog_find_name(catalog, gname)
            if at >= 0 { return catalog.entries[at].file }
        }
    }
    if spec.kind == FONT_SPEC_BYTES {
        var at = font_catalog_find_bytes(catalog, spec.bytes, spec.bytes_len)
        if at >= 0 { return catalog.entries[at].file }
    }
    return font_file_t{}
}

pub fn font_catalog_resolve_list(font_catalog_t catalog, vec<font_spec_t> specs, int platform):vec<font_file_t> {
    var out = font_system_files_new()
    var limit = specs.len()
    if limit > FONT_SYSTEM_LISTED_FONTS { limit = FONT_SYSTEM_LISTED_FONTS }
    for var i = 0; i < limit; i += 1 {
        var file = font_catalog_resolve_spec(catalog, specs[i], platform)
        if file.path.len() > 0 && !font_candidates_file_in(out, file) { out.push(file) }
    }
    return out
}

// Chooses the catalog face for a slot: first file that opens, preferring one
// that contains the fallback choice's probe character.
pub fn font_catalog_t.slot_index(self, vec<font_file_t> files, bool has_probe, int probe):int {
    var first_ok = -1
    for var i = 0; i < files.len(); i += 1 {
        var at = font_catalog_find_file(self, files[i])
        if at >= 0 && font_catalog_drawable_at(self, at) {
            if first_ok < 0 { first_ok = at }
            if !has_probe { return at }
            var gid = font_sfnt_glyph(self.entries[at].sfnt, probe)
            if gid != 0 { return at }
        }
    }
    return first_ok
}
