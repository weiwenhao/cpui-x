mod font

import allocator as ac
import libc

// Port of cpui-render/src/text/outline.rs OutlineFonts: glyph outlines, for text drawn as vector
// paths (such as text in SVG images).
//
// A request lists fonts as a FontSet does (outline_font_t.fonts); characters they lack go to the
// platform's fallback fonts in turn, then to the font the system picks for them. Files are mapped
// on demand and outlines cached by font and glyph.

// Where a face comes from (outline.rs Source and Wanted).
const OUTLINE_FROM_NAME = 0
const OUTLINE_FROM_PATH = 1
const OUTLINE_FROM_BYTES = 2
const OUTLINE_FROM_FALLBACK = 3
const OUTLINE_FROM_FILE = 4

type outline_wanted_t = struct {
    int kind
    // A family name, compared ignoring ASCII case, or a path.
    string name
    anyptr bytes
    int bytes_len
    // An index into the fallbacks.
    int index
    font_file_t file
}

// Each (source, weight, italic) asked for and its index into `faces`; -1 if not found.
type outline_lookup_t = struct {
    outline_wanted_t source
    u16 weight
    bool italic
    int found
}

// An opened font and how to take its outlines.
type outline_face_t = struct {
    font_system_slot_t face
    // Slants the outlines (by a shear of 0.25, about 14°) when the font has no italic.
    bool fake_italic
}

type outline_cached_t = struct {
    bool used
    int face
    u16 glyph
    // False if unreadable.
    bool ok
    outline_glyph_t value
}

type outline_system_char_t = struct {
    int c
    font_file_t file
}

// OutlineFonts: fonts for glyph outlines, caching files and outlines; one registry can serve
// every image.
pub type outline_fonts_t = struct {
    vec<outline_lookup_t> lookup
    vec<outline_face_t> faces
    // (face, glyph) to outline, open addressing; cleared past outline_cache_bytes_limit().
    vec<outline_cached_t> glyphs
    int glyph_count
    // Estimated size of `glyphs`.
    int bytes
    // The platform's fonts for characters the requested ones lack; listed on first use.
    bool has_fallbacks
    vec<font_file_t> fallbacks
    // The font the system picks for each character asked for that no other font has.
    vec<outline_system_char_t> system
    // The glyph the last lookup took.
    outline_glyph_option_t taken
}

pub fn outline_fonts_new():outline_fonts_t {
    return outline_fonts_t{
        lookup: vec<outline_lookup_t>.alloc(&ac.heap, outline_lookup_t{}, 0),
        faces: vec<outline_face_t>.alloc(&ac.heap, outline_face_t{}, 0),
        glyphs: vec<outline_cached_t>.alloc(&ac.heap, outline_cached_t{}, 0),
        fallbacks: vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0),
        system: vec<outline_system_char_t>.alloc(&ac.heap, outline_system_char_t{}, 0),
    }
}

// OutlineFont::new: upright text of regular weight in `fonts`.
pub fn outline_font_of(vec<font_spec_t> fonts):outline_font_t {
    var f = outline_font_new()
    f.fonts = fonts
    return f
}

// The lookups and faces kept, as the tests read Inner.
pub fn outline_fonts_t.lookups(*self):int { return self.lookup.len() }
pub fn outline_fonts_t.face_count(*self):int { return self.faces.len() }

fn outline_ascii_eq_ci(string a, string b):bool {
    if a.len() != b.len() { return false }
    for var i = 0; i < a.len(); i += 1 {
        var x = a[i]
        var y = b[i]
        if x >= (65 as u8) && x <= (90 as u8) { x = (x + 32) as u8 }
        if y >= (65 as u8) && y <= (90 as u8) { y = (y + 32) as u8 }
        if x != y { return false }
    }
    return true
}

// Source::is
fn outline_wanted_t.same_as(self, outline_wanted_t wanted):bool {
    if self.kind != wanted.kind { return false }
    if self.kind == OUTLINE_FROM_NAME { return outline_ascii_eq_ci(self.name, wanted.name) }
    if self.kind == OUTLINE_FROM_PATH { return self.name == wanted.name }
    if self.kind == OUTLINE_FROM_BYTES { return self.bytes == wanted.bytes }
    if self.kind == OUTLINE_FROM_FALLBACK { return self.index == wanted.index }
    return font_candidates_file_equal(self.file, wanted.file)
}

// face.rs built_in: registers a font given as bytes with the faces' catalog, under a name no file
// has, so that fonts given so find their other weights among each other; its file.
fn outline_built_in(anyptr bytes, int len):font_file_t {
    var catalog = font_face_catalog()
    var at = font_catalog_find_bytes(*catalog, bytes, len)
    if at < 0 {
        var number = font_path_decimal(catalog.entries.len())
        var key = font_str_concat('embedded:outline-', number)
        number.deinit()
        at = catalog.add_bytes(key, bytes, len)
        if at < 0 {
            key.deinit()
            return font_file_t{}
        }
    }
    return catalog.entries[at].file
}

// font::fallback_files: the interface fonts, then all fallbacks, of this platform.
fn outline_fallback_files():vec<font_file_t> {
    var locale = ''
    var names = vec<string>.alloc(&ac.heap, '', 0)
    names.push('LC_ALL')
    names.push('LC_CTYPE')
    names.push('LANG')
    for var i = 0; i < names.len() && locale.len() == 0; i += 1 {
        var raw = libc.getenv(names[i].to_cstr()) as anyptr
        if raw != (0 as anyptr) {
            var n = 0
            for (*((raw as int + n) as anyptr as ptr<u8>)) != 0 {
                n += 1
            }
            if n > 0 { locale = string.alloc(&ac.heap, raw, n) }
        }
    }
    var language = font_candidates_cjk_language(false, '', locale)
    var han = font_candidates_han_of(language)
    names.deinit()
    locale.deinit()
    if han < 0 { han = FONT_HAN_SIMPLIFIED }
    if font_path_platform() == FONT_PLATFORM_APPLE { han = font_candidates_han_of_user() }
    var empty = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
    var found = font_candidates_load(font_path_platform(), han, language, false, '', empty, empty)
    defer {
        found.deinit()
        language.deinit()
    }
    return font_candidates_fallback_files(found)
}

// OutlineFonts::glyph: the outline of `c` in `font`; ok false if no font has it.
//
// Takes the first of the fonts, then of the platform's fallbacks, then the font the system picks
// for the character, that has the character and a readable outline. The weight comes from the
// font's own weights: its weight axis, or the nearest font of its family. Strokes are not widened
// where it has none.
pub fn outline_fonts_t.glyph(*self, outline_font_t font, int c):outline_glyph_option_t {
    if self.first(font, true, c, true) < 0 { return outline_glyph_option_t{} }
    return self.taken
}

// OutlineFonts::metrics: the vertical metrics of the first font of `font` that opens. Without
// one: ascent 0.8, descent 0.2 and x-height 0.5, near common Latin fonts.
pub fn outline_fonts_t.metrics(*self, outline_font_t font):outline_metrics_t {
    var index = self.first(font, false, 0, false)
    if index < 0 { return outline_metrics_default() }
    return font_sfnt_outline_metrics(self.faces[index].face.sfnt)
}

// Inner::first's `take`: for a glyph, the face has `c` and a readable outline; for metrics, any
// face that opens.
fn outline_fonts_t.take(*self, int index, bool glyph, int c):bool {
    if !glyph { return true }
    var id = font_sfnt_glyph(self.faces[index].face.sfnt, c)
    // A font with the character but an unreadable outline yields to the next.
    if id == (0 as u16) { return false }
    self.taken = self.outline(index, id)
    return self.taken.ok
}

fn outline_fonts_t.try_one(*self, outline_wanted_t wanted, outline_font_t font, u16 weight, bool glyph, int c):int {
    var index = self.face(wanted, font.fonts, weight, font.italic)
    if index < 0 { return -1 }
    if !self.take(index, glyph, c) { return -1 }
    return index
}

// Inner::first: the face of `font` the first result comes from: its fonts in order, generic
// families as their platform fonts, the fallbacks, then the system's font for `c`.
fn outline_fonts_t.first(*self, outline_font_t font, bool has_c, int c, bool glyph):int {
    // Rounded: weights come from untrusted files, and each opens a face.
    var weight = outline_font_round_weight(font.weight)
    var k = 0
    for k < font.fonts.len() {
        var spec = font.fonts[k]
        k += 1
        var found = -1
        if spec.kind == FONT_SPEC_NAME {
            var name = font_str_trim(spec.name)
            found = self.try_one(outline_wanted_t{kind: OUTLINE_FROM_NAME, name: name}, font, weight, glyph, c)
            name.deinit()
        } else if spec.kind == FONT_SPEC_PATH {
            found = self.try_one(outline_wanted_t{kind: OUTLINE_FROM_PATH, name: spec.name}, font, weight, glyph, c)
        } else if spec.kind == FONT_SPEC_BYTES {
            found = self.try_one(outline_wanted_t{kind: OUTLINE_FROM_BYTES, bytes: spec.bytes, bytes_len: spec.bytes_len}, font, weight, glyph, c)
        } else if spec.kind == FONT_SPEC_GENERIC {
            var platform = font_path_platform()
            var count = font_candidates_generic_count(platform, spec.generic)
            var g = 0
            for g < count && found < 0 {
                var name = font_candidates_generic_name(platform, spec.generic, g)
                g += 1
                if name.len() == 0 { continue }
                found = self.try_one(outline_wanted_t{kind: OUTLINE_FROM_NAME, name: name}, font, weight, glyph, c)
            }
        }
        if found >= 0 { return found }
    }
    if !self.has_fallbacks {
        self.fallbacks = outline_fallback_files()
        self.has_fallbacks = true
    }
    for var f = 0; f < self.fallbacks.len(); f += 1 {
        var found2 = self.try_one(outline_wanted_t{kind: OUTLINE_FROM_FALLBACK, index: f}, font, weight, glyph, c)
        if found2 >= 0 { return found2 }
    }
    if !has_c { return -1 }
    var (ok, file) = self.system_font(c)
    if !ok { return -1 }
    return self.try_one(outline_wanted_t{kind: OUTLINE_FROM_FILE, file: file}, font, weight, glyph, c)
}

// Inner::system_font: the font the system picks for `c`, asking once per character.
fn outline_fonts_t.system_font(*self, int c):(bool, font_file_t) {
    // char::is_control
    if c < 0x20 || (c >= 0x7f && c < 0xa0) { return (false, font_file_t{}) }
    for var i = 0; i < self.system.len(); i += 1 {
        if self.system[i].c == c {
            var known = self.system[i].file
            return (known.path.len() > 0, known)
        }
    }
    if self.system.len() >= outline_cache_max_system_chars() {
        self.system.deinit()
        self.system = vec<outline_system_char_t>.alloc(&ac.heap, outline_system_char_t{}, 0)
    }
    var file = system_font_for_char(c)
    self.system.push(outline_system_char_t{c: c, file: file})
    return (file.path.len() > 0, file)
}

// Inner::face: the index into `faces` of `wanted` at `weight`, opening it on first use. `listed`
// are the fonts of the request.
fn outline_fonts_t.face(*self, outline_wanted_t wanted, vec<font_spec_t> listed, u16 weight, bool italic):int {
    for var i = 0; i < self.lookup.len(); i += 1 {
        var known = self.lookup[i]
        if known.weight == weight && known.italic == italic && known.source.same_as(wanted) { return known.found }
    }
    if self.lookup.len() >= outline_cache_max_lookups() {
        for i in 0..self.lookup.len() {
            var source = self.lookup[i].source
            if source.kind == OUTLINE_FROM_NAME || source.kind == OUTLINE_FROM_PATH { source.name.deinit() }
        }
        // Outline keys hold indices into `faces`, so they go too. An outline itself may still be in use.
        self.lookup.deinit()
        self.faces.deinit()
        self.glyphs.deinit()
        self.lookup = vec<outline_lookup_t>.alloc(&ac.heap, outline_lookup_t{}, 0)
        self.faces = vec<outline_face_t>.alloc(&ac.heap, outline_face_t{}, 0)
        self.glyphs = vec<outline_cached_t>.alloc(&ac.heap, outline_cached_t{}, 0)
        self.glyph_count = 0
        self.bytes = 0
    }
    // Fonts given as bytes find their other weights among those given so.
    for var k = 0; k < listed.len(); k += 1 {
        if listed[k].kind == FONT_SPEC_BYTES { outline_built_in(listed[k].bytes, listed[k].bytes_len) }
    }
    var (opened, face) = self.open(wanted, weight, italic)
    var found = -1
    if opened {
        self.faces.push(face)
        found = self.faces.len() - 1
    }
    var remembered = wanted
    if wanted.kind == OUTLINE_FROM_NAME || wanted.kind == OUTLINE_FROM_PATH { remembered.name = font_str_copy(wanted.name) }
    self.lookup.push(outline_lookup_t{source: remembered, weight: weight, italic: italic, found: found})
    return found
}

fn outline_face_opened(font_file_t file, i16 shift):(bool, font_system_slot_t) {
    if file.path.len() == 0 { return (false, font_system_slot_t{}) }
    var face = font_face_open_at(file, shift)
    if !face.has_loaded || !face.sfnt.ok { return (false, face) }
    return (true, face)
}

// Inner::open: the face of `wanted` nearest `weight`, italic if asked.
fn outline_fonts_t.open(*self, outline_wanted_t wanted, u16 weight, bool italic):(bool, outline_face_t) {
    var none = outline_face_t{}
    var file = font_file_t{}
    if wanted.kind == OUTLINE_FROM_NAME {
        // The system picks the family's bold and italic faces.
        var found = system_font_resolve_face(wanted.name, weight >= (600 as u16), italic)
        if found.ok {
            var base = 400
            if found.bold { base = 700 }
            var (ok, face) = outline_face_opened(found.file, ((weight as int) - base) as i16)
            if !ok { return (false, none) }
            return (true, outline_face_t{face: face, fake_italic: italic && !found.italic})
        }
        file = font_path_resolve_name(wanted.name)
    } else if wanted.kind == OUTLINE_FROM_PATH {
        if !font_path_is_file(wanted.name) { return (false, none) }
        file = font_file_first(wanted.name)
    } else if wanted.kind == OUTLINE_FROM_BYTES {
        file = outline_built_in(wanted.bytes, wanted.bytes_len)
    } else if wanted.kind == OUTLINE_FROM_FALLBACK {
        if !self.has_fallbacks || wanted.index < 0 || wanted.index >= self.fallbacks.len() { return (false, none) }
        file = self.fallbacks[wanted.index]
    } else {
        file = wanted.file
    }
    var shift = ((weight as int) - 400) as i16
    var (ok2, face2) = outline_face_opened(file, shift)
    if !ok2 { return (false, none) }
    // face.rs actual_style: the face's own italic.
    if !italic || face2.sfnt.italic { return (true, outline_face_t{face: face2}) }
    var candidates = font_italic_candidates(file, face2.sfnt, *font_face_catalog())
    for var c = 0; c < candidates.len(); c += 1 {
        var (ok3, own) = outline_face_opened(candidates[c], shift)
        if ok3 {
            candidates.deinit()
            return (true, outline_face_t{face: own})
        }
    }
    candidates.deinit()
    return (true, outline_face_t{face: face2, fake_italic: true})
}

fn outline_cache_slot(int face, u16 glyph, int mask):int {
    var h = ((face as u64) << 16 | (glyph as u64)) * (0x9e3779b97f4a7c15 as u64)
    return ((h >> 32) & (mask as u64)) as int
}

fn outline_fonts_t.cache_find(*self, int face, u16 glyph):int {
    var cap = self.glyphs.len()
    if cap == 0 { return -1 }
    var mask = cap - 1
    var i = outline_cache_slot(face, glyph, mask)
    for var probes = 0; probes < cap; probes += 1 {
        var e = &self.glyphs[i]
        if !e.used { return -1 }
        if e.face == face && e.glyph == glyph { return i }
        i = (i + 1) & mask
    }
    return -1
}

fn outline_fonts_t.cache_put(*self, outline_cached_t entry):void {
    if (self.glyph_count + 1) * 4 >= self.glyphs.len() * 3 {
        var old = self.glyphs
        var cap = old.len() * 2
        if cap < 64 { cap = 64 }
        self.glyphs = vec<outline_cached_t>.alloc(&ac.heap, outline_cached_t{}, cap)
        self.glyph_count = 0
        for var j = 0; j < old.len(); j += 1 {
            if old[j].used { self.cache_put(old[j]) }
        }
        old.deinit()
    }
    var mask = self.glyphs.len() - 1
    var i = outline_cache_slot(entry.face, entry.glyph, mask)
    for self.glyphs[i].used {
        i = (i + 1) & mask
    }
    self.glyphs[i] = entry
    self.glyph_count += 1
}

// Inner::outline: the outline of glyph `id` of face `index` in em, y down, cached; ok false if it
// cannot be read.
fn outline_fonts_t.outline(*self, int index, u16 id):outline_glyph_option_t {
    var at = self.cache_find(index, id)
    if at >= 0 {
        var cached = self.glyphs[at]
        return outline_glyph_option_t{ok: cached.ok, value: cached.value}
    }
    var face = self.faces[index].face
    var sfnt = face.sfnt
    // From font units, y up, to em, y down, slanted for a synthesized italic.
    var skew = 0.0 as f32
    if self.faces[index].fake_italic { skew = 0.25 as f32 }
    var glyph = outline_glyph_option_t{}
    if sfnt.units_per_em > 0 {
        var upem = sfnt.units_per_em as f32
        var advance = font_var_advance(sfnt, id, face.coords)
        if face.system != null {
            glyph = outline_glyph_of_units(system_outline_commands(face.system, id, upem), advance, upem, skew)
        } else {
            glyph = font_outline_at(sfnt, id, face.coords, skew)
        }
        if glyph.ok { glyph.value.advance = advance / upem }
    }
    var size = 48
    if glyph.ok { size += glyph.value.outline.len() * @sizeof(outline_command_t) }
    if self.bytes + size > outline_cache_bytes_limit() {
        self.glyphs.deinit()
        self.glyphs = vec<outline_cached_t>.alloc(&ac.heap, outline_cached_t{}, 0)
        self.glyph_count = 0
        self.bytes = 0
    }
    self.bytes += size
    self.cache_put(outline_cached_t{used: true, face: index, glyph: id, ok: glyph.ok, value: glyph.value})
    return glyph
}
