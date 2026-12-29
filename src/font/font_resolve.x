mod font

import allocator as ac
import libc

// Port of text/font.rs Fonts::{resolve, system_fallback, system_font_for, ensure_loaded,
// italic_of, load_italic, fill_ascii, emoji_face}, italic_candidates and first_color_emoji, and
// of font/weight.rs Fonts::resolve_weighted: which font shows a character.
//
// A family tries, in order, the color fonts for characters with default emoji presentation (the
// configured one before the platform's), its own italic when asked for one, its chain, then the
// font the system names for the character. Slots are mapped on first use: the catalog's fonts,
// else the files the platform loader adds to the catalog of fonts opened on demand
// (font_system_set_loader). The caches are shared by the copies of a system (`resolving`).

// Fonts::system_font_for's lookups of the system, for tests of the fallback caches
// (SYSTEM_LOOKUPS).
pub int g_font_system_lookups = 0

// Font files the system has named that could not be opened, after which the list is cleared.
pub const FONT_SYSTEM_UNOPENABLE_FILES = 16

// weight.rs BOLD_HUNDREDS: bold is three hundred units heavier.
pub const FONT_SYSTEM_BOLD_HUNDREDS = 3

// FastMap<u64, u64>, open addressed; a key is never 0 (bit 63 is set), which marks a free entry.
pub type font_resolved_map_t = struct {
    vec<u64> keys
    vec<u64> values
    int count
}

fn font_resolved_map_new():font_resolved_map_t {
    return font_resolved_map_t{keys: vec<u64>.alloc(&ac.heap, 0 as u64, 0), values: vec<u64>.alloc(&ac.heap, 0 as u64, 0)}
}

fn font_resolved_index(u64 key, int mask):int {
    return (((key * (0x9e3779b97f4a7c15 as u64)) >> 32) as int) & mask
}

// The value of `key`; (false, 0) without one.
pub fn font_resolved_map_t.find(*self, u64 key):(bool, u64) {
    if self.count == 0 { return (false, 0 as u64) }
    var mask = self.keys.len() - 1
    var i = font_resolved_index(key, mask)
    for true {
        var k = self.keys[i]
        if k == key { return (true, self.values[i]) }
        if k == 0 as u64 { return (false, 0 as u64) }
        i = (i + 1) & mask
    }
    return (false, 0 as u64)
}

fn font_resolved_map_t.put(*self, u64 key, u64 value):void {
    var mask = self.keys.len() - 1
    var i = font_resolved_index(key, mask)
    for self.keys[i] != 0 as u64 && self.keys[i] != key {
        i = (i + 1) & mask
    }
    if self.keys[i] == 0 as u64 { self.count += 1 }
    self.keys[i] = key
    self.values[i] = value
}

pub fn font_resolved_map_t.insert(*self, u64 key, u64 value):void {
    if (self.count + 1) * 2 > self.keys.len() {
        var size = self.keys.len() * 2
        if size < 64 { size = 64 }
        var keys = self.keys
        var values = self.values
        self.keys = vec<u64>.alloc(&ac.heap, 0 as u64, size)
        self.values = vec<u64>.alloc(&ac.heap, 0 as u64, size)
        self.count = 0
        for var i = 0; i < keys.len(); i += 1 {
            if keys[i] != 0 as u64 { self.put(keys[i], values[i]) }
        }
        keys.deinit()
        values.deinit()
    }
    self.put(key, value)
}

pub fn font_resolved_map_t.clear(*self):void {
    for var i = 0; i < self.keys.len(); i += 1 {
        self.keys[i] = 0 as u64
    }
    self.count = 0
}

// Fonts::ascii, ascii_bold, resolved and resolved_weighted. The ASCII tables hold 128 entries a
// variant (family * 2 + italic), 0 for None: `ascii` (1 << 24) | slot << 16 | glyph, and
// `ascii_bold` (1 << 40) | slot << 24 | glyph << 8 | widening.
pub type font_resolved_t = struct {
    vec<u32> ascii
    vec<u64> ascii_bold
    font_resolved_map_t resolved
    font_resolved_map_t resolved_weighted
    // How many hold the system (font_system_t.hold).
    int holders
}

pub fn font_resolved_new():ptr<font_resolved_t> {
    var cell = vec<font_resolved_t>.alloc(&ac.heap, font_resolved_t{
        ascii: vec<u32>.alloc(&ac.heap, 0 as u32, 0),
        ascii_bold: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        resolved: font_resolved_map_new(),
        resolved_weighted: font_resolved_map_new(),
        holders: 1,
    }, 1)
    return &cell[0]
}

fn font_resolved_t.deinit(*self):void {
    self.ascii.deinit()
    self.ascii_bold.deinit()
    self.resolved.keys.deinit()
    self.resolved.values.deinit()
    self.resolved_weighted.keys.deinit()
    self.resolved_weighted.values.deinit()
}

// Room in the ASCII tables for `count` more variants.
pub fn font_resolved_t.add_variants(*self, int count):void {
    for var i = 0; i < count * 128; i += 1 {
        self.ascii.push(0 as u32)
        self.ascii_bold.push(0 as u64)
    }
}

fn font_resolved_glyph(u8 slot, u16 glyph):font_system_resolved_glyph_t {
    return font_system_resolved_glyph_t{found: glyph != 0, slot: slot, glyph: glyph}
}

fn font_resolved_unpack(u64 value):font_system_resolved_glyph_t {
    return font_resolved_glyph(((value >> 16) & (0xff as u64)) as u8, (value & (0xffff as u64)) as u16)
}

fn font_resolved_pack(font_system_resolved_glyph_t got):u64 {
    return ((got.slot as u64) << 16) | (got.glyph as u64)
}

fn font_resolved_unpack_weighted(u64 value):font_system_weighted_glyph_t {
    return font_system_weighted_glyph_t{slot: ((value >> 24) & (0xff as u64)) as u8, glyph: ((value >> 8) & (0xffff as u64)) as u16, widen: (value & (0xff as u64)) as int}
}

fn font_resolved_pack_weighted(font_system_weighted_glyph_t got):u64 {
    return ((got.slot as u64) << 24) | ((got.glyph as u64) << 8) | ((got.widen & 0xff) as u64)
}

// ---------------------------------------------------------------------------
// Mapping slots (Fonts::ensure_loaded, Choices::open, first_color_emoji)
// ---------------------------------------------------------------------------

// Choices::open: the face of the first of `files` with `probe` (the first that opens without
// one or when none has it), opened at weight `shift`, with what it was opened from; has_loaded
// false when none opens. Files the catalog lacks are loaded on demand.
fn font_system_t.open_file(*self, vec<font_file_t> files, bool has_probe, int probe, i16 shift):font_system_slot_t {
    var catalog_ptr = &self.catalog
    var picked = false
    var at = self.catalog.slot_index(files, has_probe, probe)
    if at < 0 && font_system_loader != null {
        var load = font_system_loader as font_system_loader_fn_t
        var into = font_system_picked_catalog()
        for var i = 0; i < files.len(); i += 1 {
            if font_catalog_find_file(*into, files[i]) < 0 { load(into, files[i].path) }
        }
        var copy = *into
        at = copy.slot_index(files, has_probe, probe)
        if at >= 0 {
            catalog_ptr = into
            picked = true
        }
    }
    if at < 0 { return font_system_slot_t{} }
    var catalog = *catalog_ptr
    var file = font_system_selected_file(catalog, files, at)
    var instance = font_catalog_file_instance(catalog, at, file)
    var name = file.postscript
    if !file.has_postscript { name = '' }
    var face = font_system_open_at(catalog_ptr, at, instance, name, shift)
    face.origin = at + 1
    face.instance = instance
    face.request = name
    face.opened = file
    face.picked = picked
    return face
}

// face.rs is_color_emoji: catalog entry `at` has color glyphs (`COLR`, `CBDT` or `sbix`) and
// draws a smiley or a regional indicator.
fn font_system_is_color_emoji(font_catalog_t catalog, int at):bool {
    var face = catalog.entries[at].sfnt
    if !face.ok { return false }
    var colored = font_sfnt_table_bounds(face, 'COLR')[0] >= 0 || font_sfnt_table_bounds(face, 'CBDT')[0] >= 0 || font_sfnt_table_bounds(face, 'sbix')[0] >= 0
    return colored && (font_sfnt_glyph(face, 0x1f600) != 0 || font_sfnt_glyph(face, 0x1f1e6) != 0)
}

// first_color_emoji: the first of `files` that is a color emoji font and opens at weight `shift`.
fn font_system_t.first_color_emoji(*self, vec<font_file_t> files, i16 shift):font_system_slot_t {
    for var i = 0; i < files.len(); i += 1 {
        var at = font_catalog_find_file(self.catalog, files[i])
        if at >= 0 && font_system_is_color_emoji(self.catalog, at) {
            var one = font_system_files_new()
            one.push(files[i])
            var face = self.open_file(one, false, 0, shift)
            one.deinit()
            if face.has_loaded { return face }
        }
    }
    return font_system_slot_t{}
}

// Fonts::ensure_loaded: maps a slot not mapped yet, which then holds its face or is missing.
pub fn font_system_t.ensure_loaded(*self, int sid):void {
    if sid < 0 || sid >= self.slots.len() { return }
    if self.slots[sid].has_loaded || self.slots[sid].missing { return }
    if self.slots[sid].by_language && self.slots[sid].files.len() == 0 { self.slots[sid].files = font_candidates_by_language_files(self.slots[sid].cut as int) }
    var files = self.slots[sid].files
    if self.native { files = font_candidates_native(files, self.slots[sid].cut as int) }
    defer { if self.native { files.deinit() } }
    var shift = self.slots[sid].shift
    var face = font_system_slot_t{}
    if self.slots[sid].colored {
        face = self.first_color_emoji(files, shift)
    } else {
        face = self.open_file(files, self.slots[sid].has_probe, self.slots[sid].probe, shift)
        if self.slots[sid].cut == FONT_CUT_SYMBOLS as u8 && face.has_loaded { self.as_instance(&face) }
    }
    if !face.has_loaded {
        self.slots[sid].missing = true
        return
    }
    self.slots[sid].take_face(face)
    if self.advances.len() > 0 {
        var advances = &self.advances[0]
        advances.clear()
    }
}

// The font for marks as its instance `Regular`, whose weight is not 400. The system draws it at every size as at 20 points,
// which the instance says too.
fn font_system_t.as_instance(*self, ptr<font_system_slot_t> face):void {
    var catalog = &self.catalog
    if face.picked { catalog = font_system_picked_catalog() }
    var named = font_catalog_named_instance(face.sfnt, face.request)
    if named >= 0 {
        var one = font_system_open_at(catalog, face.origin - 1, named, face.request, face.shift)
        face.coords = one.coords
        face.gained = one.gained
        face.embolden = one.embolden
        face.instance = named
    }
    face.optical_axis = -1
}

// Fonts::face: whether `slot` holds a face.
pub fn font_system_t.has_face(*self, int sid):bool {
    return sid >= 0 && sid < self.slots.len() && self.slots[sid].has_loaded && self.slots[sid].sfnt.ok
}

// The glyph of `c` in the face of `slot`, mapping it first; 0 without one.
fn font_system_t.glyph_in(*self, u8 slot, int c):u16 {
    var sid = slot as int
    self.ensure_loaded(sid)
    for self.has_face(sid) {
        var glyph = font_sfnt_glyph(self.slots[sid].sfnt, c)
        if glyph == 0 || self.slots[sid].system == null || system_outline_ready(self.slots[sid].system) { return glyph }
        self.reopen(sid)
    }
    return 0 as u16
}

// Opens the slot again when the system has refused its outlines: Face::open fails there, so the
// next of the slot's files is taken. The catalog knows the refusal, so each file fails once.
fn font_system_t.reopen(*self, int sid):void {
    self.slots[sid].has_loaded = false
    self.slots[sid].system = null
    self.ensure_loaded(sid)
}

// ---------------------------------------------------------------------------
// Italics (Fonts::italic_of, load_italic, italic_candidates)
// ---------------------------------------------------------------------------

// italic_candidates: the italic candidates of `file`, opened as `face`, by priority.
//
// Common names next to the file come first: `X-Regular.ttf` to `X-Italic.ttf`, `X[wght].ttf` to
// `X-Italic[wght].ttf`, `consola.ttf` to `consolai.ttf`, and `Menlo-Regular` to `Menlo-Italic`
// in a `.ttc` collection. Without one the italic of the family is looked up by name
// (font_path::resolve_face; here among the fonts of `catalog`).
pub fn font_italic_candidates(font_file_t file, font_sfnt_t face, font_catalog_t catalog):vec<font_file_t> {
    var out = font_system_files_new()
    var path = file.path
    var base = 0
    for var i = 0; i < path.len(); i += 1 {
        if path[i] == 47 { base = i + 1 }
    }
    // Path::extension: after the last dot of the name, not a leading one.
    var dot = -1
    for var i = base + 1; i < path.len(); i += 1 {
        if path[i] == 46 { dot = i }
    }
    if dot < 0 { return out }
    var stem = font_str_slice(path, base, dot)
    var ext = font_str_slice(path, dot + 1, path.len())
    var dir = font_str_slice(path, 0, base)
    defer {
        stem.deinit()
        ext.deinit()
        dir.deinit()
    }
    if font_normalize_equal(ext, 'ttc') {
        var named = font_sfnt_name_t{has: true, value: file.postscript}
        if !file.has_postscript { named = font_sfnt_postscript_name(face) }
        if named.has { out.push(font_file_t{path: path, has_postscript: true, postscript: font_match_italic_postscript(named.value)}) }
        if !file.has_postscript { named.value.deinit() }
    } else {
        var names = vec<string>.alloc(&ac.heap, '', 0)
        var regular = font_match_italic_regular_stem(stem)
        if regular.len() > 0 { names.push(regular) }
        var axes = font_match_italic_axes_stem(stem)
        if axes.len() > 0 { names.push(axes) }
        for var k = 0; k < 4; k += 1 {
            names.push(font_match_italic_suffix_stem(stem, k))
        }
        for var k = 0; k < names.len(); k += 1 {
            var name = font_str_concat3(names[k], '.', ext)
            var candidate = font_str_concat(dir, name)
            name.deinit()
            names[k].deinit()
            if libc.access(candidate.to_cstr(), 0 as i32) == 0 { out.push(font_file_first(candidate)) } else { candidate.deinit() }
        }
        names.deinit()
    }
    if out.len() == 0 {
        var family = font_sfnt_name(face, 1)
        if family.has {
            var at = font_catalog_find_styled(catalog, family.value, false, true)
            if at >= 0 && catalog.entries[at].sfnt.italic { out.push(catalog.entries[at].file) }
            family.value.deinit()
        }
    }
    return out
}

// Fonts::italic_of: the slot of the own italic of the font in `slot`, not mapped unless a family
// asked before; none when no candidate is found.
pub fn font_system_t.italic_of(*self, u8 slot):(bool, u8) {
    for var i = 0; i < self.italics.len(); i += 1 {
        if self.italics[i].upright == slot { return (true, self.italics[i].italic) }
    }
    var sid = slot as int
    if !self.has_face(sid) || self.slots[sid].origin <= 0 { return (false, 0 as u8) }
    var candidates = font_italic_candidates(self.slots[sid].opened, self.slots[sid].sfnt, self.catalog)
    if candidates.len() == 0 || self.slots.len() >= FONT_SYSTEM_SLOT_LIMIT { return (false, 0 as u8) }
    var italic = self.slots.len() as u8
    self.slots.push(ac.new(font_system_slot_t{files: candidates, shift: self.slots[sid].shift}))
    self.counted()
    self.italics.push(font_system_italic_t{italic: italic, upright: slot})
    return (true, italic)
}

// Fonts::fill_ascii: the ASCII fast path of a variant from its font, if mapped: the italic, else
// the primary.
pub fn font_system_t.fill_ascii(*self, int family, bool italic):void {
    var entry = self.families[family]
    var slot = entry.primary
    if italic && entry.has_italic { slot = entry.italic }
    var sid = slot as int
    if !self.has_face(sid) { return }
    var state = self.resolving
    var variant = family * 2
    if italic { variant += 1 }
    var have = state.ascii.len() / 128
    if have <= variant { state.add_variants(variant + 1 - have) }
    var face = self.slots[sid].sfnt
    for var c = 0; c < 128; c += 1 {
        var glyph = font_sfnt_glyph(face, c)
        var value = 0 as u32
        if glyph != 0 { value = ((1 as u32) << 24) | ((slot as u32) << 16) | (glyph as u32) }
        state.ascii[variant * 128 + c] = value
    }
}

// The advance of '0' over the units per em (load_italic's width).
fn font_system_zero_width(font_sfnt_t face):f32 {
    if face.units_per_em <= 0 { return 0.0 }
    return (font_sfnt_advance(face, font_sfnt_glyph(face, 48)) as f32) / (face.units_per_em as f32)
}

// Fonts::load_italic: maps the italic of `family` on first use and returns whether it has one.
// An italic whose advances differ from the upright ones is dropped, so that characters stay in
// their cells; the upright glyphs are slanted instead.
pub fn font_system_t.load_italic(*self, int family):bool {
    if family < 0 || family >= self.families.len() { return false }
    var entry = self.families[family]
    if !entry.has_italic || entry.italic_checked { return entry.has_italic }
    var upright = entry.primary as int
    var italic = entry.italic as int
    self.ensure_loaded(italic)
    var kept = false
    if self.has_face(upright) && self.has_face(italic) {
        var d = font_system_zero_width(self.slots[upright].sfnt) - font_system_zero_width(self.slots[italic].sfnt)
        if d < 0.0 { d = -d }
        kept = d <= (0.005 as f32)
    }
    self.families[family].italic_checked = true
    if !kept {
        self.families[family].has_italic = false
        return false
    }
    self.fill_ascii(family, true)
    return true
}

// ---------------------------------------------------------------------------
// Resolving (Fonts::resolve, system_fallback, system_font_for, emoji_face)
// ---------------------------------------------------------------------------

// char::is_control: general category Cc.
pub fn font_system_is_control(int c):bool {
    return (c >= 0 && c < 0x20) || (c >= 0x7f && c < 0xa0)
}

// Whether the font of `slot` is the monospaced one the system has.
fn font_system_t.is_mono_file(*self, u8 slot):bool {
    var mono = self.families[FONT_SYSTEM_MONO_FAMILY].primary
    if self.slots[slot as int].fallback || self.slots[mono as int].fallback { return false }
    return font_candidates_file_equal(self.slots[slot as int].files[0], self.slots[mono as int].files[0])
}

// The font of the script of `c`, when one of the platform's fallbacks is for that (its probe is in the same block): the
// fallback's own, or the one the system names. Text of the interface has it before a monospaced font, which may have Hebrew
// too: fontconfig's sans-serif, which CPUI asks, has all the others first; the known files are only the best of each kind.
fn font_system_t.script_font(*self, int family, int c):font_system_resolved_glyph_t {
    var chain = self.families[family].chain
    for var i = 0; i < chain.len(); i += 1 {
        var slot = self.slots[chain[i] as int]
        if slot.fallback && slot.has_probe && slot.probe >> 8 == c >> 8 {
            var glyph = self.glyph_in(chain[i], c)
            if glyph != 0 { return font_resolved_glyph(chain[i], glyph) }
            return self.system_fallback(family, c)
        }
    }
    return font_system_resolved_glyph_t{}
}

// Fonts::resolve: the (slot, glyph ID) that shows `c`, mapping fonts as needed.
//
// `italic` asks for the font's own italic, which monospaced kinds have when its advances match;
// characters it lacks, and all others, come upright and are slanted by the caller.
//
// Order: the family's chain, then system fonts. Every font is at the family's weight, so a
// missing character never shows at another weight. Characters with default emoji presentation
// try the color fonts first, the configured one before the platform's. Returns (primary slot,
// 0), the `.notdef` glyph, if none has it.
pub fn font_system_t.resolve(*self, int kind, int custom_index, bool italic, int c):font_system_resolved_glyph_t {
    self.adopt_slots()
    if self.families.len() == 0 { return font_system_resolved_glyph_t{} }
    var family = self.family_index(kind, custom_index)
    var own_italic = italic && self.load_italic(family)
    var variant = family * 2
    if own_italic { variant += 1 }
    var state = self.resolving
    if c >= 0 && c < 128 && variant * 128 + c < state.ascii.len() {
        var hit = state.ascii[variant * 128 + c]
        if hit != (0 as u32) { return font_resolved_unpack(hit as u64) }
    }
    var key = ((1 as u64) << 63) | ((variant as u64) << 32) | (c as u64)
    var known = state.resolved.find(key)
    if known[0] { return font_resolved_unpack(known[1]) }

    var entry = self.families[family]
    var result = font_resolved_glyph(entry.primary, 0 as u16)
    if state.resolved.count >= FONT_SYSTEM_RESOLVED_ENTRIES { state.resolved.clear() }
    var done = false
    // Earlier fonts often carry a monochrome glyph for the same emoji.
    if emoji_presentation(c) {
        if self.has_configured_emoji {
            var glyph = self.glyph_in(self.configured_emoji, c)
            if glyph != 0 {
                result = font_resolved_glyph(self.configured_emoji, glyph)
                done = true
            }
        }
        if !done {
            var glyph = self.glyph_in(self.emoji, c)
            if glyph != 0 {
                result = font_resolved_glyph(self.emoji, glyph)
                done = true
            }
        }
    }
    if !done && own_italic && entry.has_italic {
        var glyph = self.glyph_in(entry.italic, c)
        if glyph != 0 {
            result = font_resolved_glyph(entry.italic, glyph)
            done = true
        }
    }
    if !done && self.native && font_system_is_mark(c) {
        var found = self.mark_font(entry.shift, c)
        if found.found {
            result = found
            done = true
        }
    }
    var i = 0
    for !done && i < entry.chain.len() {
        if self.picks.platform == FONT_PLATFORM_UNIX && i > 0 && !entry.monospaced && self.is_mono_file(entry.chain[i]) {
            var found = self.script_font(family, c)
            if found.found {
                result = found
                done = true
                break
            }
        }
        var glyph = self.glyph_in(entry.chain[i], c)
        if glyph != 0 {
            result = font_resolved_glyph(entry.chain[i], glyph)
            done = true
        }
        i += 1
    }
    if !done {
        var found = self.system_fallback(family, c)
        if found.found { result = found }
    }
    state.resolved.insert(key, font_resolved_pack(result))
    return result
}

// The size from which the system's own text has the larger cut of PingFang.
const FONT_LARGE_SIZE = 20

// resolve for text of `size` points: the glyphs of the two cuts have the same numbers.
pub fn font_system_t.resolve_at(*self, int kind, int custom_index, bool italic, int c, f32 size):font_system_resolved_glyph_t {
    var got = self.resolve(kind, custom_index, italic, c)
    if size < (FONT_LARGE_SIZE as f32) || !got.found { return got }
    var large = self.slots[got.slot as int].large
    if large == 0 { return got }
    if self.glyph_in(large, c) == got.glyph { got.slot = large }
    return got
}

// Whether the system may show `c` with its font for marks although the first font has it, or PingFang.
fn font_system_is_mark(int c):bool {
    return c == 0xb7 || c == 0x201a || (c >= 0x201c && c <= 0x201e) || (c >= 0x2460 && c <= 0x2468) || font_system_is_kana(c)
}

// Kana, and marks beside them.
fn font_system_is_kana(int c):bool {
    return (c >= 0x3005 && c <= 0x3007) || c == 0x3012 || c == 0x3013 || (c >= 0x3041 && c <= 0x30fe)
}

fn font_system_t.ask_user(*self):void {
    if self.picks.has_user { return }
    var (first, parts) = font_candidates_of_user()
    self.picks.first_han = first
    self.picks.parts_han = parts
    self.picks.has_user = true
}

// Whether the system leaves room between Han and Latin letters for this user.
pub fn font_system_t.parts_han(*self):bool {
    self.ask_user()
    return self.picks.parts_han
}

// The glyph of the mark `c` in that font: kana for all, double quotes for those whose first language is simplified Chinese,
// the others for Chinese of any form and Japanese.
fn font_system_t.mark_font(*self, i16 shift, int c):font_system_resolved_glyph_t {
    var none = font_system_resolved_glyph_t{}
    if !font_system_is_kana(c) {
        self.ask_user()
        var han = self.picks.first_han
        if han < 0 || han == FONT_HAN_KOREAN { return none }
        if han != FONT_HAN_SIMPLIFIED && c >= 0x201c && c <= 0x201e { return none }
    }
    for i in 0..self.fallback_sets.len() {
        if self.fallback_sets[i].shift != shift || i >= self.symbols.len() || self.symbols[i] == 0 { continue }
        var glyph = self.glyph_in(self.symbols[i], c)
        if glyph == 0 { return none }
        return font_resolved_glyph(self.symbols[i], glyph)
    }
    return none
}

// The table of the ASCII characters resolve reads for these, 0 for those it looks for; null without one.
pub fn font_system_t.ascii_table(*self, int kind, int custom_index, bool italic):ptr<u32> {
    self.adopt_slots()
    if self.families.len() == 0 { return null }
    var family = self.family_index(kind, custom_index)
    var variant = family * 2
    if italic && self.load_italic(family) { variant += 1 }
    if variant * 128 + 128 > self.resolving.ascii.len() { return null }
    return &self.resolving.ascii[variant * 128]
}

// Fonts::system_fallback: asks the system for a font showing `c`, at the weight of `family`.
// Each font takes one slot.
fn font_system_t.system_fallback(*self, int family, int c):font_system_resolved_glyph_t {
    var none = font_system_resolved_glyph_t{}
    var picks = self.picks
    var block = c >> 8
    var at = -1
    var misses = 0
    for var i = 0; i < picks.miss_blocks.len(); i += 1 {
        if picks.miss_blocks[i] == block {
            at = i
            misses = picks.miss_counts[i]
        }
    }
    if !font_system_system_fallback_allowed(misses, font_system_is_control(c)) { return none }
    var found = self.system_font_for(self.families[family].shift, c)
    if !found.found {
        if at < 0 {
            picks.miss_blocks.push(block)
            picks.miss_counts.push(1)
        } else {
            picks.miss_counts[at] = misses + 1
        }
    }
    return found
}

// Fonts::system_font_for: a face already open may show `c`; the system is asked only when none
// does, and each font it names is opened once at weight `shift`.
pub fn font_system_t.system_font_for(*self, i16 shift, int c):font_system_resolved_glyph_t {
    var none = font_system_resolved_glyph_t{}
    var picks = self.picks
    for var i = 0; i < picks.fonts.len(); i += 1 {
        var open = picks.fonts[i]
        if open.shift == shift && self.has_face(open.slot as int) {
            var glyph = font_sfnt_glyph(self.slots[open.slot as int].sfnt, c)
            if glyph != 0 { return font_resolved_glyph(open.slot, glyph) }
        }
    }
    g_font_system_lookups += 1
    var file = font_candidates_own_for_char(picks.platform, c, picks.windows_dir)
    // Its names stay with what opens it.
    var taken = false
    defer {
        if !taken {
            file.path.deinit()
            file.postscript.deinit()
        }
    }
    if file.path.len() == 0 || font_candidates_file_in(picks.unopenable, file) { return none }
    for var i = 0; i < picks.fonts.len(); i += 1 {
        var known = picks.fonts[i]
        if known.shift == shift && font_candidates_file_equal(known.file, file) {
            if !self.has_face(known.slot as int) { return none }
            var glyph = font_sfnt_glyph(self.slots[known.slot as int].sfnt, c)
            if glyph == 0 { return none }
            return font_resolved_glyph(known.slot, glyph)
        }
    }
    var room = self.slots.len() < FONT_SYSTEM_SLOT_LIMIT && self.slots.len() < self.slots.cap()
    if picks.fonts.len() >= FONT_SYSTEM_SYSTEM_FALLBACKS || !room { return none }
    taken = true
    var one = font_system_files_new()
    one.push(file)
    var face = self.open_file(one, false, 0, shift)
    if !face.has_loaded || (face.system != null && !system_outline_ready(face.system)) {
        if picks.unopenable.len() >= FONT_SYSTEM_UNOPENABLE_FILES {
            picks.unopenable.deinit()
            picks.unopenable = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
        }
        picks.unopenable.push(file)
        one.deinit()
        return none
    }
    var glyph = font_sfnt_glyph(face.sfnt, c)
    if glyph == 0 {
        one.deinit()
        return none
    }
    face.files = one
    face.shift = shift
    self.slots.push(ac.new(face))
    self.counted()
    var slot = (self.slots.len() - 1) as u8
    picks.fonts.push(font_system_placed_t{file: file, shift: shift, slot: slot})
    return font_resolved_glyph(slot, glyph)
}

// Fonts::emoji_face: the slot of the color emoji font that draws the sequence `unit`, mapping
// fonts as needed: the configured one when it has every character of `unit` that is drawn, else
// the platform's, which may lack them too; false when that has no face.
pub fn font_system_t.emoji_face(*self, string unit):(bool, u8) {
    var slot = self.emoji
    if self.has_configured_emoji {
        var configured = self.configured_emoji
        self.ensure_loaded(configured as int)
        if self.has_face(configured as int) {
            var face = self.slots[configured as int].sfnt
            var all = true
            var i = 0
            for i < unit.len() {
                var cp = text_utf8_at(unit, i)
                if !emoji_ignorable(cp[0]) && font_sfnt_glyph(face, cp[0]) == 0 { all = false }
                i = cp[1]
            }
            if all { slot = configured }
        }
    }
    self.ensure_loaded(slot as int)
    return (self.has_face(slot as int), slot)
}

// weight.rs Fonts::resolve_weighted: the (slot, glyph ID, widening) that shows `c` at `step`
// hundreds of weight units from regular, `step` not zero; see weight_glyph.
pub fn font_system_t.resolve_weighted(*self, int kind, int custom_index, int step, bool italic, int c):font_system_weighted_glyph_t {
    self.adopt_slots()
    if self.families.len() == 0 { return font_system_weighted_glyph_t{} }
    var family = self.family_index(kind, custom_index)
    var variant = family * 2
    if italic && self.load_italic(family) { variant += 1 }
    var state = self.resolving
    // Bold is by far the commonest weight: it alone has the table.
    var bold = step == FONT_SYSTEM_BOLD_HUNDREDS
    var ascii = bold && c >= 0 && c < 128 && variant * 128 + c < state.ascii_bold.len()
    if ascii {
        var hit = state.ascii_bold[variant * 128 + c]
        if hit != (0 as u64) { return font_resolved_unpack_weighted(hit) }
    }
    var key = ((1 as u64) << 63) | ((variant as u64) << 40) | ((((step + 8) & 0xff) as u64) << 32) | (c as u64)
    var known = state.resolved_weighted.find(key)
    if known[0] { return font_resolved_unpack_weighted(known[1]) }
    var got = self.resolve(kind, custom_index, italic, c)
    var result = self.weight_glyph(got.slot, got.glyph, step, c)
    if ascii {
        state.ascii_bold[variant * 128 + c] = ((1 as u64) << 40) | font_resolved_pack_weighted(result)
    } else {
        if state.resolved_weighted.count >= FONT_SYSTEM_RESOLVED_ENTRIES { state.resolved_weighted.clear() }
        state.resolved_weighted.insert(key, font_resolved_pack_weighted(result))
    }
    return result
}
