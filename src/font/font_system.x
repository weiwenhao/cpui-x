mod font

import allocator as ac
import libc
import reflect.{vec_t}

// Port of cpui-render/src/text/font.rs (Fonts::load, Family and the slots) and of the metrics of text/glyphs.rs
// (GlyphCache::compute_metrics): the candidates of each family in order and without repeats, the families of the UI,
// mono, math and custom fonts with their weight shifts, the slots their files are loaded into, the fallback slots with
// one emoji slot for all, and the slots derived for other weights. font_system_load_catalog loads one from the fonts of
// a catalog (font_catalog.x), whose files the platform has found; font_sfnt.x reads the faces.

pub const FONT_SYSTEM_SLOT_LIMIT = 255
pub const FONT_SYSTEM_LISTED_FONTS = 16
pub const FONT_SYSTEM_MAX_STACKS = 8
pub const FONT_SYSTEM_SYSTEM_FALLBACKS = 32
pub const FONT_SYSTEM_BLOCK_MISSES = 4
pub const FONT_SYSTEM_RESOLVED_ENTRIES = 65536
pub const FONT_SYSTEM_MONO_FAMILY = 0
pub const FONT_SYSTEM_UI_FAMILY = 1
pub const FONT_SYSTEM_MATH_FAMILY = 2
pub const FONT_SYSTEM_FIRST_STACK = 3
pub const FONT_SYSTEM_UI_SLOT = 0
pub const FONT_SYSTEM_MAX_SLOTS = 256

// weight::sibling lists the directory of a font: the platform adds to `into`
// the font files of `dir` that font_weight_sibling_named accepts for `prefix`
// and `known` does not hold (font_system_set_siblings). Without it only the
// catalog is looked in.
pub type font_system_siblings_fn_t = fn(ptr<font_catalog_t>, ptr<font_catalog_t>, string, string):void

// The files listed so: one catalog for the process, never copied, since a vec
// header copy would keep the elements a later push moves.
var font_system_listed = font_catalog_t{}
bool font_system_listed_ready = false

fn font_system_listed_catalog():ptr<font_catalog_t> {
    if !font_system_listed_ready {
        font_system_listed = font_catalog_new()
        font_system_listed_ready = true
    }
    return &font_system_listed
}

// Where the listing function is kept (a function as anyptr is the address of
// the function value, so the value lives on the heap).
anyptr font_system_siblings = null

pub fn font_system_set_siblings(font_system_siblings_fn_t list):void {
    libc.free(font_system_siblings)
    var cell = vec<font_system_siblings_fn_t>.alloc(&ac.heap, list, 1)
    font_system_siblings = &cell[0] as anyptr
}

// Face::open_at's load for the fonts the system picks for characters (see
// system_fallback): the platform adds the faces of the font file at `path`
// to the catalog (font_system_set_loader). Without it nothing is picked.
pub type font_system_loader_fn_t = fn(ptr<font_catalog_t>, string):void

anyptr font_system_loader = null

pub fn font_system_set_loader(font_system_loader_fn_t load):void {
    libc.free(font_system_loader)
    var cell = vec<font_system_loader_fn_t>.alloc(&ac.heap, load, 1)
    font_system_loader = &cell[0] as anyptr
}

// The fonts the system picked: one catalog for the process, never copied (as
// the listed one).
var font_system_picked = font_catalog_t{}
bool font_system_picked_ready = false

fn font_system_picked_catalog():ptr<font_catalog_t> {
    if !font_system_picked_ready {
        font_system_picked = font_catalog_new()
        font_system_picked_ready = true
    }
    return &font_system_picked
}

// What Fonts keeps of the system fallback, shared by the copies of a system:
// the platform asked, Fonts::system (each font picked, the weight shift it was
// opened at and its slot), Fonts::unopenable and Fonts::block_misses (misses
// per block of 256 code points, as parallel vecs).
pub type font_system_picks_t = struct {
    int platform
    string windows_dir
    vec<font_system_placed_t> fonts
    vec<font_file_t> unopenable
    // font_candidates_of_user, once asked.
    bool has_user
    int first_han
    bool parts_han
    vec<int> miss_blocks
    vec<int> miss_counts
}

fn font_system_picks_new(int platform, string windows_dir):ptr<font_system_picks_t> {
    var cell = vec<font_system_picks_t>.alloc(&ac.heap, font_system_picks_t{
        platform: platform,
        windows_dir: windows_dir,
        fonts: vec<font_system_placed_t>.alloc(&ac.heap, font_system_placed_t{}, 0),
        unopenable: vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0),
        miss_blocks: vec<int>.alloc(&ac.heap, 0, 0),
        miss_counts: vec<int>.alloc(&ac.heap, 0, 0),
    }, 1)
    return &cell[0]
}

// Sizes the metrics and the optical size coordinate of a face are kept for: a power of two.
const FONT_SIZES_KEPT = 32

pub type font_system_slot_t = struct {
    vec<font_file_t> files
    i16 shift
    bool fallback
    bool missing
    bool has_probe
    int probe
    // `files` are found when the slot is opened (font_choices_t.by_language).
    bool by_language
    // FONT_CUT_*, and the slot of the FONT_CUT_LARGE of the same files, 0 without one.
    u8 cut
    u8 large
    bool has_loaded
    font_sfnt_t sfnt
    font_system_face_metrics_t face_metrics
    font_layout_t layout
    // face.rs Face::system: CoreText outlines when the glyphs live only in
    // `hvgl` (system_outline); null when they are read from the sfnt.
    anyptr system
    // face.rs Face::coords: the variation coordinates of the face (`wght` at
    // 400 plus `shift`), and the optical-size axis set per size by `at`
    // (-1 without one; system outlines have none).
    font_coords_t coords
    int optical_axis
    // Weight units the font reached of `shift` (Face::gained).
    f32 gained
    // Stroke widening relative to the size for weight the font cannot reach
    // (Face::embolden).
    f32 embolden
    // The catalog entry the face was opened from, plus one (Loaded::origin);
    // 0 for a derived weight, which is never derived from further.
    int origin
    // The named instance the face was selected as (-1 for a whole font), and
    // the PostScript name its file asked for (FontFile::postscript).
    int instance
    string request
    bool derived
    // Loaded::origin's file: the file the face was opened from.
    font_file_t opened
    // `origin` counts in the catalog of the fonts opened on demand (the
    // system's picks and italics, font_system_picked_catalog) rather than the
    // system's own.
    bool picked
    // Loaded::slanted: derived from an italic slot, so italic and never
    // slanted again.
    bool slanted
    // Slot::Colored: not opened yet; `files` are the configured fonts, of
    // which the first color emoji font is taken.
    bool colored
    // Loaded::derived: per weight step -3..=5, 0 when not yet asked, -1 when
    // the font has no weight that way, else the derived slot plus one.
    [i16; 9] steps
    // Made when a size is asked for of a face that varies with it: null for most.
    ptr<font_sizes_kept_t> sizes
}

// What a face was asked for at the last sizes, by turns; 0 is no size. As many as a page that zooms goes through.
type font_sizes_kept_t = struct {
    // Its metrics (glyphs.rs metrics cache).
    [f32; 32] metric_sizes
    [text_metrics_t; 32] metrics
    int metric_turn
    // optical_at: quarters of a pixel plus one.
    [u32; 32] optical_sizes
    [i16; 32] opticals
    int optical_turn
}

fn font_system_slot_t.kept_sizes(*self):ptr<font_sizes_kept_t> {
    if self.sizes == null { self.sizes = ac.new(font_sizes_kept_t{}) }
    return self.sizes
}

pub type font_system_placed_t = struct {
    font_file_t file
    i16 shift
    u8 slot
}

pub type font_system_family_t = struct {
    u8 primary
    vec<u8> chain
    i16 shift
    bool monospaced
    bool has_italic
    u8 italic
    bool italic_checked
    // Fonts::feature_list: the OpenType features the family's text is shaped with (null for
    // none).
    vec<font_feature_t> features
}

pub type font_system_fbset_t = struct {
    i16 shift
    vec<u8> slots
}

pub type font_system_italic_t = struct {
    u8 italic
    u8 upright
}

pub type font_system_t = struct {
    bool ok
    vec<string> tried
    // Each on its own: a slot never moves, and the copies of this system share them.
    vec<ptr<font_system_slot_t>> slots
    vec<font_system_placed_t> placed
    vec<font_system_family_t> families
    vec<font_choices_t> fallbacks
    int emoji_choice
    u8 emoji
    vec<font_system_fbset_t> fallback_sets
    vec<font_system_italic_t> italics
    vec<ot_shaper_t> shaper
    // One advance cache shared by the copies of this system (like `shaper`).
    vec<font_advance_cache_t> advances
    // The catalog the slots were opened from, for weights derived on demand.
    font_catalog_t catalog
    // How many slots there are, shared by the copies of this system: the
    // slots are (reserved, never moved), but each copy's vec has its own
    // length, so a copy first takes up the slots another derived (adopt).
    ptr<int> slot_count
    // glyphs.rs `revision`: its own for each set of opened faces, so that what
    // was laid out with other faces is never taken for theirs.
    u64 revision
    // Fonts::configured_emoji: the slot of the configured color emoji font,
    // tried ahead of `emoji` for the characters it has.
    bool has_configured_emoji
    u8 configured_emoji
    // GlyphCache::contrast and GlyphCache::desktop, which renderers drawing with these fonts take
    // up on their next frame (glyph_cache_t.sync_fonts).
    bool has_contrast
    u16 contrast
    bool has_desktop
    desktop_text_settings_t desktop
    // Fonts::system, unopenable and block_misses, shared by the copies.
    ptr<font_system_picks_t> picks
    // Fonts::ascii, ascii_bold, resolved and resolved_weighted, shared by the
    // copies (font_resolve.x).
    ptr<font_resolved_t> resolving
    // font_set_t.native.
    bool native
    // The slots of FONT_CUT_SYMBOLS, one for each of `fallback_sets`.
    vec<u8> symbols
}

// Arc's clone and drop. The copies of a system share what it has, and whoever loaded it holds it: a copy that is to last on its
// own holds it too. The last release frees it, with the list of the catalog it was loaded from. The fonts themselves are kept
// for the process, with their paths and the outlines the system gave (load_file, font_bytes_kept, system_outline_new).
pub fn font_system_t.hold(*self):void {
    if self.resolving != null { self.resolving.holders += 1 }
}

pub fn font_system_t.release(*self):void {
    if self.resolving == null { return }
    self.resolving.holders -= 1
    if self.resolving.holders > 0 { return }
    self.adopt_slots()
    for i in 0..self.slots.len() {
        // Those of a fallback are the ones of `fallbacks`, but for the languages'.
        if !self.slots[i].fallback || self.slots[i].by_language { self.slots[i].files.deinit() }
        ac.free(self.slots[i].sizes)
        self.slots[i].layout.deinit()
        ac.free(self.slots[i])
    }
    for i in 0..self.families.len() { self.families[i].chain.deinit() }
    for i in 0..self.fallbacks.len() { self.fallbacks[i].files.deinit() }
    for i in 0..self.fallback_sets.len() { self.fallback_sets[i].slots.deinit() }
    for i in 0..self.shaper.len() { self.shaper[i].deinit() }
    for i in 0..self.advances.len() {
        self.advances[i].keys.deinit()
        self.advances[i].values.deinit()
    }
    self.tried.deinit()
    self.slots.deinit()
    self.placed.deinit()
    self.families.deinit()
    self.fallbacks.deinit()
    self.fallback_sets.deinit()
    self.symbols.deinit()
    self.italics.deinit()
    self.shaper.deinit()
    self.advances.deinit()
    for i in 0..self.catalog.entries.len() {
        var entry = &self.catalog.entries[i]
        if !font_str_starts_with(entry.path, 'embedded:') { continue }
        entry.path.deinit()
        entry.file.postscript.deinit()
    }
    self.catalog.entries.deinit()
    ac.free(self.slot_count)
    self.picks.fonts.deinit()
    self.picks.unopenable.deinit()
    self.picks.miss_blocks.deinit()
    self.picks.miss_counts.deinit()
    ac.free(self.picks)
    self.resolving.deinit()
    ac.free(self.resolving)
    *self = font_system_t{}
}

u64 g_font_system_revision = 0

// glyphs.rs next_revision.
fn font_system_next_revision():u64 {
    g_font_system_revision += 1
    return g_font_system_revision
}

// GlyphCache::advances (glyphs.rs): FastMap<(slot, glyph, size), advance>,
// open addressed. A key is never 0 (bit 63 is set), which marks a free slot.
// When three quarters full it gets twice the slots, and is cleared when it has FONT_ADVANCE_SLOTS. Cleared too when a
// slot takes another face.
pub const FONT_ADVANCE_SLOTS = 8192
const FONT_ADVANCE_FIRST = 1024

pub type font_advance_cache_t = struct {
    vec<u64> keys
    vec<f32> values
    int count
}

pub fn font_advance_cache_new():font_advance_cache_t {
    return font_advance_cache_t{keys: vec<u64>.alloc(&ac.heap, 0 as u64, 0), values: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)}
}

// The first slot looked at, before the mask.
fn font_advance_first(u64 key):int {
    return ((key * (0x9e3779b97f4a7c15 as u64)) >> 51) as int
}

// The slot holding `key`, or -1.
pub fn font_advance_cache_t.find(*self, u64 key):int {
    if self.count == 0 { return -1 }
    var mask = self.keys.len() - 1
    var i = font_advance_first(key) & mask
    for var probes = 0; probes <= mask; probes += 1 {
        var k = self.keys[i]
        if k == key { return i }
        if k == 0 as u64 { return -1 }
        i = (i + 1) & mask
    }
    return -1
}

pub fn font_advance_cache_t.store(*self, u64 key, f32 value):void {
    if self.count * 4 >= self.keys.len() * 3 {
        if self.keys.len() < FONT_ADVANCE_SLOTS { self.grow() } else { self.clear() }
    }
    var mask = self.keys.len() - 1
    var i = font_advance_first(key) & mask
    for self.keys[i] != 0 as u64 && self.keys[i] != key {
        i = (i + 1) & mask
    }
    if self.keys[i] == 0 as u64 { self.count += 1 }
    self.keys[i] = key
    self.values[i] = value
}

fn font_advance_cache_t.grow(*self):void {
    var keys = self.keys
    var values = self.values
    var slots = keys.len() * 2
    if slots == 0 { slots = FONT_ADVANCE_FIRST }
    self.keys = vec<u64>.alloc(&ac.heap, 0 as u64, slots)
    self.values = vec<f32>.alloc(&ac.heap, 0.0 as f32, slots)
    if keys.len() == 0 { return }
    self.count = 0
    for var i = 0; i < keys.len(); i += 1 {
        if keys[i] != 0 as u64 { self.store(keys[i], values[i]) }
    }
    libc.free(&keys[0] as anyptr)
    libc.free(&values[0] as anyptr)
}

pub fn font_advance_cache_t.clear(*self):void {
    if self.count == 0 { return }
    for var i = 0; i < self.keys.len(); i += 1 {
        self.keys[i] = 0 as u64
    }
    self.count = 0
}

fn font_system_files_new():vec<font_file_t> {
    return vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
}

fn font_system_u8_new():vec<u8> {
    return vec<u8>.alloc(&ac.heap, 0, 0)
}

fn font_system_dup_u8(vec<u8> src):vec<u8> {
    var out = font_system_u8_new()
    for var i = 0; i < src.len(); i += 1 {
        out.push(src[i])
    }
    return out
}

fn font_system_files_dup(vec<font_file_t> src):vec<font_file_t> {
    var out = font_system_files_new()
    for var i = 0; i < src.len(); i += 1 {
        out.push(src[i])
    }
    return out
}

fn font_system_files_concat(vec<font_file_t> a, vec<font_file_t> b):vec<font_file_t> {
    var out = font_system_files_new()
    for var i = 0; i < a.len(); i += 1 {
        out.push(a[i])
    }
    for var i = 0; i < b.len(); i += 1 {
        out.push(b[i])
    }
    return out
}

pub fn font_system_new():font_system_t {
    return font_system_t{
        ok: false,
        tried: vec<string>.alloc(&ac.heap, '', 0),
        slots: vec<ptr<font_system_slot_t>>.alloc(&ac.heap, null, 0),
        placed: vec<font_system_placed_t>.alloc(&ac.heap, font_system_placed_t{}, 0),
        families: vec<font_system_family_t>.alloc(&ac.heap, font_system_family_t{}, 0),
        fallbacks: vec<font_choices_t>.alloc(&ac.heap, font_choices_t{}, 0),
        emoji_choice: 0,
        emoji: 0,
        fallback_sets: vec<font_system_fbset_t>.alloc(&ac.heap, font_system_fbset_t{}, 0),
        symbols: font_system_u8_new(),
        italics: vec<font_system_italic_t>.alloc(&ac.heap, font_system_italic_t{}, 0),
        shaper: vec<ot_shaper_t>.alloc(&ac.heap, ot_shaper_new(), 1),
        advances: vec<font_advance_cache_t>.alloc(&ac.heap, font_advance_cache_new(), 1),
        revision: font_system_next_revision(),
        picks: font_system_picks_new(FONT_PLATFORM_WEB, ''),
        resolving: font_resolved_new(),
    }
}

// Records a slot pushed after loading in the count the copies share (see
// adopt_slots).
fn font_system_t.counted(*self):void {
    if self.slot_count != null { *self.slot_count = self.slots.len() }
}

// Opens a slot (ui or mono primary) and records its placed identity.
pub fn font_system_t.place(*self, font_file_t file, i16 shift):int {
    if self.slots.len() >= FONT_SYSTEM_SLOT_LIMIT { return -1 }
    var files = font_system_files_new()
    files.push(file)
    var id = self.slots.len() as u8
    self.slots.push(ac.new(font_system_slot_t{files: files, shift: shift, fallback: false, missing: false}))
    self.placed.push(font_system_placed_t{file: file, shift: shift, slot: id})
    return id as int
}

// Slot of `file` at `shift`, reusing a placed identity; new pending unless known.
pub fn font_system_t.slot_for(*self, font_file_t file, i16 shift):int {
    for var i = 0; i < self.placed.len(); i += 1 {
        var known = self.placed[i]
        if known.shift == shift && font_candidates_file_equal(known.file, file) { return known.slot as int }
    }
    if self.slots.len() >= FONT_SYSTEM_SLOT_LIMIT { return -1 }
    var files = font_system_files_new()
    files.push(file)
    var id = self.slots.len() as u8
    self.slots.push(ac.new(font_system_slot_t{files: files, shift: shift, fallback: false, missing: false}))
    self.placed.push(font_system_placed_t{file: file, shift: shift, slot: id})
    self.counted()
    return id as int
}

// Returns platform fallback slots at `shift`; the emoji slot is shared by every
// weight set (and created by the first set).
pub fn font_system_t.fallback_slot_ids(*self, i16 shift):vec<u8> {
    for var s = 0; s < self.fallback_sets.len(); s += 1 {
        if self.fallback_sets[s].shift == shift { return font_system_dup_u8(self.fallback_sets[s].slots) }
    }
    var first = self.fallback_sets.len() == 0
    var ids = font_system_u8_new()
    for var i = 0; i < self.fallbacks.len(); i += 1 {
        if i == self.emoji_choice && !first {
            ids.push(self.emoji)
        } else if self.slots.len() < FONT_SYSTEM_SLOT_LIMIT {
            var id = self.slots.len() as u8
            var files = self.fallbacks[i].files
            self.slots.push(ac.new(font_system_slot_t{files: files, shift: shift, fallback: true, missing: false, has_probe: self.fallbacks[i].has_probe, probe: self.fallbacks[i].probe, by_language: self.fallbacks[i].by_language}))
            self.counted()
            ids.push(id)
            if self.native && (self.fallbacks[i].by_language || (files.len() > 0 && files[0].has_postscript)) && self.slots.len() < FONT_SYSTEM_SLOT_LIMIT {
                self.slots[id as int].large = self.slots.len() as u8
                self.slots.push(ac.new(font_system_slot_t{files: files, shift: shift, fallback: true, by_language: self.fallbacks[i].by_language, cut: FONT_CUT_LARGE as u8}))
                self.counted()
            }
        }
    }
    if self.native {
        var id = 0 as u8
        if self.slots.len() < FONT_SYSTEM_SLOT_LIMIT {
            id = self.slots.len() as u8
            self.slots.push(ac.new(font_system_slot_t{shift: shift, fallback: true, by_language: true, cut: FONT_CUT_SYMBOLS as u8}))
            self.counted()
        }
        self.symbols.push(id)
    }
    if first {
        if self.emoji_choice < ids.len() {
            self.emoji = ids[self.emoji_choice]
        } else {
            self.emoji = 0
        }
    }
    var stored = font_system_dup_u8(ids)
    self.fallback_sets.push(font_system_fbset_t{shift: shift, slots: stored})
    return ids
}

fn font_system_chain_contains(vec<u8> chain, int slot):bool {
    for var i = 0; i < chain.len(); i += 1 {
        if (chain[i] as int) == slot { return true }
    }
    return false
}

// Fonts::add_family: a file opens when the catalog has a parsed face for it.
pub fn font_system_t.add_family_catalog(*self, vec<font_file_t> own, vec<font_file_t> after_files, vec<font_file_t> last_files, i16 shift, bool monospaced, font_catalog_t catalog):void {
    var files = font_system_files_concat(own, after_files)
    defer files.deinit()
    var primary = 0
    var have_primary = false
    for var i = 0; i < files.len(); i += 1 {
        var file = files[i]
        var sid = self.slot_for(file, shift)
        if sid >= 0 && !self.slots[sid].missing {
            if font_catalog_can_draw(catalog, file) {
                primary = sid
                have_primary = true
                break
            }
            self.slots[sid].missing = true
        }
    }
    if !have_primary { primary = FONT_SYSTEM_UI_SLOT }

    var chain = font_system_u8_new()
    chain.push(primary as u8)
    for var i = 0; i < files.len(); i += 1 {
        var file = files[i]
        var sid = self.slot_for(file, shift)
        if sid >= 0 && !self.slots[sid].missing && !font_system_chain_contains(chain, sid) { chain.push(sid as u8) }
    }
    var fallback_ids = self.fallback_slot_ids(shift)
    for var i = 0; i < fallback_ids.len(); i += 1 {
        chain.push(fallback_ids[i])
    }
    fallback_ids.deinit()
    for var i = 0; i < last_files.len(); i += 1 {
        var sid = self.slot_for(last_files[i], shift)
        if sid >= 0 && !font_system_chain_contains(chain, sid) { chain.push(sid as u8) }
    }
    // Mapped now: metrics need the primary, and a monospaced family its own
    // italic (italic_of).
    self.ensure_loaded(primary)
    var italic = (false, 0 as u8)
    if monospaced { italic = self.italic_of(primary as u8) }
    self.families.push(font_system_family_t{
        primary: primary as u8,
        chain: chain,
        shift: shift,
        monospaced: monospaced,
        has_italic: italic[0],
        italic: italic[1],
        italic_checked: false,
    })
    // Two variants per family: upright and italic.
    self.resolving.add_variants(2)
    self.fill_ascii(self.families.len() - 1, false)
}

// FontKind -> family index: Mono, Ui, Math, then custom stacks; missing stack -> Ui.
pub fn font_system_kind_family(int kind, int custom_index, int family_count):int {
    if kind == FONT_KIND_MONO { return FONT_SYSTEM_MONO_FAMILY }
    if kind == FONT_KIND_UI { return FONT_SYSTEM_UI_FAMILY }
    if kind == FONT_KIND_MATH { return FONT_SYSTEM_MATH_FAMILY }
    if kind == FONT_KIND_CUSTOM {
        var index = FONT_SYSTEM_FIRST_STACK + custom_index
        if index < family_count { return index }
    }
    return FONT_SYSTEM_UI_FAMILY
}

pub fn font_system_t.family_index(*self, int kind, int custom_index):int {
    return font_system_kind_family(kind, custom_index, self.families.len())
}

pub fn font_system_t.primary_slot(*self, int kind, int custom_index):int {
    return self.primary_slot_ref(kind, custom_index)
}

pub fn font_system_t.primary_slot_ref(*self, int kind, int custom_index):int {
    var index = font_system_kind_family(kind, custom_index, self.families.len())
    if index < 0 || index >= self.families.len() { return FONT_SYSTEM_UI_SLOT }
    return self.families[index].primary as int
}

// Fonts::feature_list(feature_id(kind)): the features text of `kind` is shaped with.
pub fn font_system_t.features_of(*self, int kind, int custom_index):vec<font_feature_t> {
    var index = self.family_index(kind, custom_index)
    if index < 0 || index >= self.families.len() {
        var none = font_system_family_t{}
        return none.features
    }
    return self.families[index].features
}

// The features of the family added last.
fn font_system_t.set_last_features(*self, vec<font_feature_t> features):void {
    if self.families.len() == 0 || (features as anyptr) == null || features.len() == 0 { return }
    self.families[self.families.len() - 1].features = features
}

pub fn font_system_t.is_monospaced(*self, int kind, int custom_index):bool {
    var index = self.family_index(kind, custom_index)
    if index < 0 || index >= self.families.len() { return false }
    return self.families[index].monospaced
}

// Order in which slots are asked for a character: color emoji first for emoji
// presentation, then a monospaced family's own italic, then its chain.
pub fn font_system_t.resolve_order(*self, int kind, int custom_index, bool italic, bool emoji_presentation):vec<u8> {
    var out = font_system_u8_new()
    if self.families.len() == 0 { return out }
    var index = self.family_index(kind, custom_index)
    if index < 0 || index >= self.families.len() { index = FONT_SYSTEM_UI_FAMILY }
    if index >= self.families.len() { return out }
    var family = self.families[index]
    if emoji_presentation { out.push(self.emoji) }
    if italic && family.monospaced && family.has_italic { out.push(family.italic) }
    for var i = 0; i < family.chain.len(); i += 1 {
        out.push(family.chain[i])
    }
    return out
}

// ---------------------------------------------------------------------------
// FontSpec resolution and Fonts::load plan.

fn font_system_ordered(bool has_first, font_file_t first, vec<font_file_t> rest):vec<font_file_t> {
    var out = font_system_files_new()
    if has_first { out.push(first) }
    for var i = 0; i < rest.len(); i += 1 {
        if !(has_first && font_candidates_file_equal(rest[i], first)) { out.push(rest[i]) }
    }
    return out
}

pub type font_system_after_t = struct {
    vec<font_file_t> based_files
    vec<font_file_t> tail_files
}

fn font_system_after_t.deinit(*self):void {
    self.based_files.deinit()
    self.tail_files.deinit()
}

// What a family continues with after its own fonts: fonts of the kind it is
// based on, then the other kind's; configured other-kind fonts stay last.
fn font_system_make_after(bool monospaced, vec<font_file_t> mono_files, vec<font_file_t> ui_files, bool mono_configured, bool ui_configured):font_system_after_t {
    var based = ui_files
    var other = mono_files
    var other_configured = mono_configured
    if monospaced {
        based = mono_files
        other = ui_files
        other_configured = ui_configured
    }
    var out = font_system_after_t{based_files: font_system_files_new(), tail_files: font_system_files_new()}
    if other_configured {
        out.based_files = font_system_files_dup(based)
        out.tail_files = font_system_files_dup(other)
    } else {
        out.based_files = font_system_files_concat(based, other)
        out.tail_files = font_system_files_new()
    }
    return out
}

fn font_system_catalog_first_open(vec<font_file_t> files, font_catalog_t catalog):font_file_t {
    for var i = 0; i < files.len(); i += 1 {
        if font_catalog_can_draw(catalog, files[i]) { return files[i] }
    }
    return font_file_t{}
}

// Fonts::load: finds the names, paths and generic families of `fonts` in the catalog, and loads the families' faces.
pub fn font_system_load_catalog(font_set_t fonts, font_catalog_t catalog, int platform, int han, string language, bool fontconfig_available, string windows_fonts_dir):font_system_t {
    var plan = font_system_new()
    plan.reserve_slots()
    plan.catalog = catalog
    plan.picks.platform = platform
    plan.native = fonts.native
    plan.picks.windows_dir = windows_fonts_dir
    var listed_mono = font_catalog_resolve_list(catalog, fonts.mono, platform)
    var listed_ui = font_catalog_resolve_list(catalog, fonts.ui, platform)
    defer {
        listed_mono.deinit()
        listed_ui.deinit()
    }
    var count = fonts.stacks.len()
    if count > FONT_SYSTEM_MAX_STACKS { count = FONT_SYSTEM_MAX_STACKS }
    var stack_files = vec<vec<font_file_t>>.alloc(&ac.heap, font_system_files_new(), 0)
    for var i = 0; i < count; i += 1 {
        stack_files.push(font_catalog_resolve_list(catalog, fonts.stacks[i].fonts, platform))
    }
    defer {
        for i in 0..stack_files.len() { stack_files[i].deinit() }
        stack_files.deinit()
    }
    // Every configured font: the interface's, the monospaced, then those of
    // the stacks.
    var configured = font_system_files_new()
    var lists = vec<vec<font_file_t>>.alloc(&ac.heap, font_system_files_new(), 0)
    lists.push(listed_ui)
    lists.push(listed_mono)
    for var i = 0; i < stack_files.len(); i += 1 {
        lists.push(stack_files[i])
    }
    for var i = 0; i < lists.len(); i += 1 {
        for var k = 0; k < lists[i].len(); k += 1 {
            if !font_candidates_file_in(configured, lists[i][k]) { configured.push(lists[i][k]) }
        }
    }
    lists.deinit()
    var cand = font_candidates_load(platform, han, language, fontconfig_available, windows_fonts_dir, listed_mono, listed_ui)
    defer cand.free_lists()
    var shift = font_match_weight_shift(fonts.weights.ui)
    var mono_shift = font_match_weight_shift(fonts.weights.mono)

    var mono_file = font_system_catalog_first_open(cand.mono, catalog)
    var has_mono = mono_file.path.len() > 0
    var ui_file = font_system_catalog_first_open(cand.ui, catalog)
    if ui_file.path.len() == 0 { ui_file = font_system_catalog_first_open(cand.mono, catalog) }
    if ui_file.path.len() == 0 {
        plan.ok = false
        for var t = 0; t < cand.ui.len(); t += 1 {
            plan.tried.push(cand.ui[t].path)
        }
        for var t = 0; t < cand.mono.len(); t += 1 {
            plan.tried.push(cand.mono[t].path)
        }
        return plan
    }

    plan.ok = true
    plan.fallbacks = cand.fallbacks
    plan.emoji_choice = cand.emoji
    var mono_configured = has_mono && font_candidates_file_in(listed_mono, mono_file)
    var ui_configured = font_candidates_file_in(listed_ui, ui_file)
    var mono_rest = listed_mono
    var ui_rest = listed_ui
    if mono_rest.len() == 0 { mono_rest = cand.mono_rest }
    if ui_rest.len() == 0 { ui_rest = cand.ui_rest }
    var mono_files = font_system_ordered(has_mono, mono_file, mono_rest)
    var ui_files = font_system_ordered(true, ui_file, ui_rest)
    defer {
        mono_files.deinit()
        ui_files.deinit()
    }

    plan.place(ui_file, shift)
    if has_mono { plan.place(mono_file, mono_shift) }
    // The interface weight first: its set holds the emoji slot the others share.
    var first_fallbacks = plan.fallback_slot_ids(shift)
    first_fallbacks.deinit()
    if configured.len() > 0 && plan.slots.len() < FONT_SYSTEM_SLOT_LIMIT {
        plan.has_configured_emoji = true
        plan.configured_emoji = plan.slots.len() as u8
        plan.slots.push(ac.new(font_system_slot_t{files: configured, shift: shift, colored: true}))
    }

    var no_files = font_system_files_new()
    var after_mono = font_system_make_after(true, mono_files, ui_files, mono_configured, ui_configured)
    var after_ui = font_system_make_after(false, mono_files, ui_files, mono_configured, ui_configured)
    plan.add_family_catalog(no_files, after_mono.based_files, after_mono.tail_files, mono_shift, true, catalog)
    plan.set_last_features(fonts.features.mono)
    plan.add_family_catalog(no_files, after_ui.based_files, after_ui.tail_files, shift, false, catalog)
    plan.set_last_features(fonts.features.ui)
    plan.add_family_catalog(cand.math, after_ui.based_files, after_ui.tail_files, shift, false, catalog)
    plan.set_last_features(fonts.features.ui)
    after_mono.deinit()
    after_ui.deinit()

    for var i = 0; i < count; i += 1 {
        var stack = fonts.stacks[i]
        var base = shift
        if stack.monospaced { base = mono_shift }
        var stack_shift = base
        if stack.has_weight { stack_shift = font_match_weight_shift(stack.weight) }
        var own = stack_files[i]
        var after = font_system_make_after(stack.monospaced, mono_files, ui_files, mono_configured, ui_configured)
        plan.add_family_catalog(own, after.based_files, after.tail_files, stack_shift, stack.monospaced, catalog)
        plan.set_last_features(stack.features)
        after.deinit()
    }
    plan.load_catalog_slots(catalog)
    return plan
}

// Opens the first catalog face of every pending slot. Those of the platform's fallbacks, for scripts most windows never
// show, wait for the first character that no font before them has (ensure_loaded).
pub fn font_system_t.load_catalog_slots(*self, font_catalog_t catalog):void {
    self.catalog = catalog
    for var i = 0; i < self.slots.len(); i += 1 {
        if !self.slots[i].has_loaded && !self.slots[i].missing && !self.slots[i].colored && !self.slots[i].fallback {
            var at = catalog.slot_index(self.slots[i].files, self.slots[i].has_probe, self.slots[i].probe)
            if at >= 0 { self.ensure_loaded(i) }
        }
    }
    var count = vec<int>.alloc(&ac.heap, self.slots.len(), 1)
    self.slot_count = &count[0]
    // The slots took their faces.
    self.revision = font_system_next_revision()
}

// Slot numbers are u8: room for 256 slots, reserved at first so that deriving one never moves the list, which the copies of
// this system share.
fn font_system_t.reserve_slots(*self):void {
    var data = libc.malloc((FONT_SYSTEM_MAX_SLOTS * @sizeof(anyptr)) as u64)
    if data == null { return }
    var slots = &self.slots as anyptr as ptr<vec_t>
    slots.data = data
    slots.capacity = FONT_SYSTEM_MAX_SLOTS
}

// Takes up the slots that other copies of this system derived since this
// copy's vec was last extended (see slot_count).
fn font_system_t.adopt_slots(*self):void {
    if self.slot_count == null { return }
    var total = *self.slot_count
    if total > self.slots.cap() { total = self.slots.cap() }
    for self.slots.len() < total {
        var base = &self.slots[0] as anyptr
        var p = (base + (self.slots.len() * @sizeof(anyptr)) as anyptr) as ptr<ptr<font_system_slot_t>>
        self.slots.push(*p)
    }
}

// The file of `files` that selected catalog entry `at` (slot_index).
fn font_system_selected_file(font_catalog_t catalog, vec<font_file_t> files, int at):font_file_t {
    for var i = 0; i < files.len(); i += 1 {
        if font_catalog_find_file(catalog, files[i]) == at { return files[i] }
    }
    return font_file_t{}
}

// Puts the opened `face` in the slot, keeping what selected it.
fn font_system_slot_t.take_face(*self, font_system_slot_t face):void {
    self.sfnt = face.sfnt
    self.system = face.system
    self.has_loaded = face.has_loaded
    self.coords = face.coords
    self.optical_axis = face.optical_axis
    self.gained = face.gained
    self.embolden = face.embolden
    self.face_metrics = face.face_metrics
    if self.sizes != null { *self.sizes = font_sizes_kept_t{} }
    self.origin = face.origin
    self.instance = face.instance
    self.request = face.request
    self.opened = face.opened
    self.picked = face.picked
}

// Face::optical_size: the normalized optical-size coordinate of `slot` for a
// logical font size; 0 without the axis.
pub fn font_system_t.optical_at(*self, u8 slot, f32 size):i16 {
    var sid = slot as int
    if sid < 0 || sid >= self.slots.len() || !self.slots[sid].has_loaded { return 0 }
    var axis = self.slots[sid].optical_axis
    if axis < 0 { return 0 }
    var q = font_quantize(size)
    var kept = self.slots[sid].kept_sizes()
    for var i = 0; i < FONT_SIZES_KEPT; i += 1 {
        if kept.optical_sizes[i] == q[0] + 1 { return kept.opticals[i] }
    }
    var optical = font_var_normalized(self.slots[sid].sfnt, axis, q[1])
    kept.optical_sizes[kept.optical_turn & (FONT_SIZES_KEPT - 1)] = q[0] + 1
    kept.opticals[kept.optical_turn & (FONT_SIZES_KEPT - 1)] = optical
    kept.optical_turn += 1
    return optical
}

// Face::at: the coordinates of `slot` at the optical-size coordinate `optical`.
pub fn font_system_t.coords_at(*self, u8 slot, i16 optical):font_coords_t {
    var sid = slot as int
    if sid < 0 || sid >= self.slots.len() { return font_coords_t{} }
    var coords = self.slots[sid].coords
    var axis = self.slots[sid].optical_axis
    if axis >= 0 { coords.set(self.slots[sid].sfnt, axis, optical) }
    return coords
}

// ---------------------------------------------------------------------------
// Weights derived on demand (font/weight.rs, face.rs Face::open_at)
// ---------------------------------------------------------------------------

pub fn font_system_t.is_emoji_slot(*self, u8 slot):bool {
    return slot == self.emoji || (self.has_configured_emoji && slot == self.configured_emoji)
}

// Fonts::is_derived_slot: `slot` holds a derived weight, never widened further.
pub fn font_system_t.is_derived_slot(*self, u8 slot):bool {
    var sid = slot as int
    return sid < self.slots.len() && self.slots[sid].derived
}

// face.rs Face::open_at: catalog entry `at`, as the named instance
// `instance` (-1 for the whole font) that the PostScript name `name` selected,
// `shift` weight units heavier (lighter when negative). Strokes are only
// widened, so lightening stops where the font does.
//
// System outlines cannot follow the axis: a nonzero shift takes the named
// instance of the family nearer the weight (weight::system_instance); else
// the outlines of `name`, with its instance's coordinates and no optical
// axis. Other fonts pin `wght` within its range: from their instance's weight,
// else from 400. A font without a `wght` axis takes the file of its family
// nearer the weight (weight::sibling).
fn font_system_open_at(ptr<font_catalog_t> catalog_ptr, int at, int instance, string name, i16 shift):font_system_slot_t {
    var out = font_system_slot_t{files: font_system_files_new(), shift: shift, optical_axis: -1}
    if at < 0 || at >= (*catalog_ptr).entries.len() { return out }
    var entry = (*catalog_ptr).entries[at]
    var sfnt = entry.sfnt
    if !sfnt.ok { return out }
    var wanted = shift as f32
    var system = font_sfnt_system(sfnt)
    // Without a weight axis: a sibling of the family nearer the weight.
    if wanted != (0.0 as f32) && !system && font_var_axis_index(sfnt, 'wght') < 0 {
        var found = font_system_sibling(catalog_ptr, at, wanted)
        if found.at >= 0 {
            var from = catalog_ptr
            if found.listed { from = font_system_listed_catalog() }
            var face = font_system_open_at(from, found.at, -1, found.postscript, 0 as i16)
            if face.has_loaded {
                face.shift = shift
                face.embolden = font_match_embolden(wanted, found.reached)
                face.gained = found.reached
                return face
            }
        }
    }
    var catalog = *catalog_ptr
    var postscript = name
    if postscript.len() == 0 && entry.file.has_postscript { postscript = entry.file.postscript }
    if postscript.len() == 0 {
        var ps = font_sfnt_postscript_name(sfnt)
        if ps.has { postscript = ps.value }
    }
    var wght = font_var_axis_index(sfnt, 'wght')
    var own = 400.0 as f32
    if instance >= 0 && wght >= 0 { own = font_var_instance_value(sfnt, instance, wght) }
    if wanted != (0.0 as f32) && system && postscript.len() > 0 {
        var found = font_system_instance(catalog, entry.path, postscript, own, wanted)
        if found[0] >= 0 {
            var face = catalog.entries[found[0]].sfnt
            var named = font_var_instance_postscript_id(face, found[1])
            var instance_name = font_sfnt_name(face, named)
            var outlines = system_outline_new(entry.path, instance_name.value, face)
            if outlines == null {
                instance_name.value.deinit()
                return out
            }
            var gained = font_var_instance_value(face, found[1], font_var_axis_index(face, 'wght')) - own
            out.sfnt = face
            out.system = outlines
            out.has_loaded = true
            out.coords = font_var_instance_coords(face, found[1])
            out.gained = gained
            out.embolden = font_match_embolden(wanted, gained)
            out.face_metrics = font_sfnt_face_metrics(face)
            return out
        }
    }
    var reached = 0.0 as f32
    if instance >= 0 { out.coords = font_var_instance_coords(sfnt, instance) }
    if system {
        out.system = font_catalog_system_named(catalog, at, postscript)
        if out.system == null { return out }
    } else if wght >= 0 {
        var range = font_var_axis_range(sfnt, wght)
        if instance >= 0 {
            if wanted != (0.0 as f32) {
                // Instance::shifted: the weight moved within the axis, other axes kept.
                var weight = own + wanted
                if weight < range[0] { weight = range[0] }
                if weight > range[1] { weight = range[1] }
                out.coords.set(sfnt, wght, font_var_normalized(sfnt, wght, weight))
                reached = weight - own
            }
        } else {
            var regular = 400.0 as f32
            if regular < range[0] { regular = range[0] }
            if regular > range[1] { regular = range[1] }
            var weight = (400.0 as f32) + wanted
            if weight < range[0] { weight = range[0] }
            if weight > range[1] { weight = range[1] }
            out.coords.set(sfnt, wght, font_var_normalized(sfnt, wght, weight))
            reached = weight - regular
        }
    }
    if !system { out.optical_axis = font_var_axis_index(sfnt, 'opsz') }
    out.sfnt = sfnt
    out.has_loaded = true
    out.gained = reached
    out.embolden = font_match_embolden(wanted, reached)
    out.face_metrics = font_sfnt_face_metrics(sfnt)
    return out
}

// skrifa Attributes, as weight::sibling compares them: the OS/2 weight,
// width class (clamped to 1..=9) and style (italic, or oblique with the post
// italic angle), else head's macStyle.
type font_system_attrs_t = struct {
    f32 weight
    int stretch
    // 0 normal, 1 italic, 2 oblique
    int style
    bool has_angle
    int angle
}

fn font_system_attrs(font_sfnt_t f):font_system_attrs_t {
    var out = font_system_attrs_t{weight: 400.0 as f32, stretch: 5}
    if f.os2_off > 0 && f.os2_len >= 78 {
        out.weight = font_sfnt_u16(f.data, f.len, f.os2_off + 4) as f32
        var width = font_sfnt_u16(f.data, f.len, f.os2_off + 6)
        if width < 1 { width = 1 }
        if width > 9 { width = 9 }
        out.stretch = width
        var selection = font_sfnt_u16(f.data, f.len, f.os2_off + 62)
        if (selection & 1) != 0 {
            out.style = 1
        } else if (selection & 0x200) != 0 {
            out.style = 2
            if f.post_off > 0 && f.post_len >= 32 {
                out.has_angle = true
                out.angle = font_sfnt_u32(f.data, f.len, f.post_off + 4)
            }
        }
        return out
    }
    if f.head_off > 0 {
        var mac = font_sfnt_u16(f.data, f.len, f.head_off + 44)
        if (mac & 1) != 0 { out.weight = 700.0 as f32 }
        if (mac & 2) != 0 { out.style = 1 }
    }
    return out
}

fn font_system_attrs_shape_equal(font_system_attrs_t a, font_system_attrs_t b):bool {
    if a.stretch != b.stretch || a.style != b.style { return false }
    if a.style != 2 { return true }
    return a.has_angle == b.has_angle && (!a.has_angle || a.angle == b.angle)
}

// face::family: the typographic family name, else the family name.
fn font_system_family_name(font_sfnt_t f):font_sfnt_name_t {
    var typographic = font_sfnt_name(f, 16)
    if typographic.has { return typographic }
    return font_sfnt_name(f, 1)
}

type font_system_sibling_t = struct {
    int at
    // In the listed catalog rather than the system's.
    bool listed
    string postscript
    f32 reached
}

// weight::sibling: the catalog entry of a font of the same family, width and
// style as entry `at`, without a weight axis, whose weight lies between its
// own and that plus `shift`, nearest the latter; with the weight difference
// reached. It looks in the files of the font's directory whose names share
// name_prefix with its own (the catalog's, then those the platform lists),
// or, for a font given as bytes, in the others given so.
fn font_system_sibling(ptr<font_catalog_t> catalog_ptr, int at, f32 shift):font_system_sibling_t {
    var none = font_system_sibling_t{at: -1, postscript: ''}
    var entry = (*catalog_ptr).entries[at]
    var font = entry.sfnt
    var family = font_system_family_name(font)
    defer family.value.deinit()
    if !family.has { return none }
    var embedded = font_str_starts_with(entry.path, 'embedded:')
    var prefix = ''
    var dir = ''
    defer {
        prefix.deinit()
        dir.deinit()
    }
    var listed = font_system_listed_catalog()
    if !embedded {
        prefix = font_weight_prefix(entry.path)
        if prefix.len() == 0 { return none }
        dir = font_weight_parent(entry.path)
        if dir.len() == 0 { return none }
    }
    var attributes = font_system_attrs(font)
    var own = attributes.weight
    var wanted = own + shift
    var low = own
    var high = wanted
    if wanted < own {
        low = wanted
        high = own
    }
    var best = none
    // What the catalog has, then the file that is named after the weight, then all files of the directory: until one has
    // just that weight.
    for var pass = 0; pass < 3 && !(best.at >= 0 && best.reached == shift); pass += 1 {
        var catalog = *catalog_ptr
        if pass > 0 {
            if embedded || font_system_siblings == null { break }
            if pass == 1 {
                var named = font_weight_named_file(entry.path, wanted)
                if named.len() == 0 {
                    pass += 1
                } else if font_catalog_find_path(catalog, named) < 0 {
                    listed.load_file(named)
                } else {
                    named.deinit()
                }
            }
            if pass == 2 {
                var list = font_system_siblings as font_system_siblings_fn_t
                list(listed, catalog_ptr, dir, prefix)
            }
            catalog = *listed
        }
        for var k = 0; k < catalog.entries.len(); k += 1 {
            var other_entry = catalog.entries[k]
            var other = other_entry.sfnt
            var candidate = false
            if other.ok {
                if embedded {
                    candidate = font_str_starts_with(other_entry.path, 'embedded:')
                } else {
                    var beside = font_weight_parent(other_entry.path)
                    candidate = beside == dir && font_weight_sibling_named(other_entry.path, prefix)
                    beside.deinit()
                }
            }
            if candidate {
                var other_attributes = font_system_attrs(other)
                var weight = other_attributes.weight
                var between = weight != own && weight >= low && weight <= high
                var closer = best.at < 0 || font_match_absf(wanted - weight) < font_match_absf(shift - best.reached)
                if between && closer && font_system_attrs_shape_equal(other_attributes, attributes) && font_var_axis_index(other, 'wght') < 0 {
                    var other_family = font_system_family_name(other)
                    if other_family.has && other_family.value == family.value {
                        best.postscript.deinit()
                        best = font_system_sibling_t{at: k, listed: pass > 0, postscript: font_sfnt_postscript_name(other).value, reached: weight - own}
                    }
                    other_family.value.deinit()
                }
            }
        }
    }
    // The other files were opened for their names and weights only.
    for var k = 0; k < listed.entries.len(); k += 1 {
        var looked = &listed.entries[k]
        if looked.index == 0 && !(best.listed && looked.path == listed.entries[best.at].path) { font_load_forget(looked.sfnt.data) }
    }
    return best
}

// weight::system_instance: the (entry, instance) of a named instance of the
// family of `postscript` (its name up to the first `-`) among the fonts of the
// file at `path`, whose weight lies between `own` and `own` plus `shift`,
// nearest the latter; (-1, -1) without one. Fonts without `wght` are skipped.
fn font_system_instance(font_catalog_t catalog, string path, string postscript, f32 own, f32 shift):(int, int) {
    var best = -1
    var best_instance = -1
    var best_gained = 0.0 as f32
    for var k = 0; k < catalog.entries.len(); k += 1 {
        var face = catalog.entries[k].sfnt
        if face.ok && catalog.entries[k].path == path {
            var axis = font_var_axis_index(face, 'wght')
            var count = 0
            if axis >= 0 { count = font_var_instance_count(face) }
            for var n = 0; n < count; n += 1 {
                var id = font_var_instance_postscript_id(face, n)
                if id >= 0 {
                    var named = font_sfnt_name(face, id)
                    var weight = font_var_instance_value(face, n, axis)
                    if named.has && font_match_instance_consider(own, shift, postscript, named.value, true, weight, best >= 0, best_gained) {
                        best = k
                        best_instance = n
                        best_gained = weight - own
                    }
                    named.value.deinit()
                }
            }
        }
    }
    return (best, best_instance)
}

// Fonts::weighted: the slot of `slot`'s font `step` hundreds of weight units
// from it, opened on first use; -1 when the font has no weight that way. It
// is used only if the font itself changes weight; what a heavier one falls
// short by is widened (embolden).
pub fn font_system_t.weighted(*self, u8 slot, int step):int {
    self.adopt_slots()
    var sid = slot as int
    if step == 0 || step < -3 || step > 5 || sid >= self.slots.len() || !self.slots[sid].has_loaded { return -1 }
    var known = self.slots[sid].steps[step + 3] as int
    if known > 0 { return known - 1 }
    if known < 0 { return -1 }
    var derived = -1
    // Slot numbers are u8, and the slots never move (see load_catalog_slots).
    var room = self.slots.len() < FONT_SYSTEM_MAX_SLOTS && self.slots.len() < self.slots.cap()
    var origin = self.slots[sid].origin
    var slanted = self.slots[sid].slanted || self.is_italic_slot(slot)
    if room && origin > 0 && !self.is_emoji_slot(slot) {
        var shift = font_system_shift_add(self.slots[sid].shift, (step * 100) as i16)
        var catalog = &self.catalog
        if self.slots[sid].picked { catalog = font_system_picked_catalog() }
        var face = font_system_open_at(catalog, origin - 1, self.slots[sid].instance, self.slots[sid].request, shift)
        var drawn = face.system == null || system_outline_ready(face.system)
        if face.has_loaded && drawn && (face.gained - self.slots[sid].gained) * font_system_step_toward(step) > (0.0 as f32) {
            face.derived = true
            if self.slots[sid].cut == FONT_CUT_SYMBOLS as u8 { face.optical_axis = -1 }
            face.slanted = slanted
            self.slots.push(ac.new(face))
            derived = self.slots.len() - 1
            self.counted()
        }
    }
    if derived >= 0 {
        self.slots[sid].steps[step + 3] = (derived + 1) as i16
    } else {
        self.slots[sid].steps[step + 3] = -1 as i16
    }
    return derived
}

pub type font_system_weighted_glyph_t = struct {
    u8 slot
    u16 glyph
    int widen
}

// Fonts::weight_glyph: the (slot, glyph, widening) that shows `c`, found as
// `glyph` in `slot`, at `step` hundreds of weight units from regular. Color
// emoji and missing glyphs are not widened.
pub fn font_system_t.weight_glyph(*self, u8 slot, u16 glyph, int step, int c):font_system_weighted_glyph_t {
    if glyph == 0 || self.is_emoji_slot(slot) { return font_system_weighted_glyph_t{slot: slot, glyph: glyph, widen: 0} }
    var other = self.weighted(slot, step)
    if other >= 0 {
        var other_glyph = font_sfnt_glyph(self.slots[other].sfnt, c)
        if other_glyph != 0 { return font_system_weighted_glyph_t{slot: other as u8, glyph: other_glyph, widen: 0} }
    }
    var widen = step
    if widen < 0 { widen = 0 }
    return font_system_weighted_glyph_t{slot: slot, glyph: glyph, widen: widen}
}

// Fonts::covers: the derived weight `other` has every character of the bytes
// `start..end` of `text` that `slot` has.
pub fn font_system_t.covers(*self, u8 slot, u8 other, string text, int start, int end):bool {
    var a = slot as int
    var b = other as int
    if a >= self.slots.len() || b >= self.slots.len() || !self.slots[a].has_loaded || !self.slots[b].has_loaded { return false }
    var regular = self.slots[a].sfnt
    var heavier = self.slots[b].sfnt
    var i = start
    for i < end && i < text.len() {
        var cp = text_utf8_at(text, i)
        if font_sfnt_glyph(regular, cp[0]) != 0 && font_sfnt_glyph(heavier, cp[0]) == 0 { return false }
        i = cp[1]
    }
    return true
}

pub type font_system_resolved_glyph_t = struct {
    bool found
    u8 slot
    u16 glyph
}

// Resolves a Unicode scalar through the real cmap of loaded slot faces, in
// resolve_order (emoji font first when requested, own italic, then chain).
pub fn font_system_t.glyph_for(*self, int kind, int custom_index, bool italic, bool emoji_presentation, int cp):font_system_resolved_glyph_t {
    var order = self.resolve_order(kind, custom_index, italic, emoji_presentation)
    var result = self.glyph_in_order(kind, custom_index, order, cp)
    order.deinit()
    return result
}

fn font_system_t.glyph_in_order(*self, int kind, int custom_index, vec<u8> order, int cp):font_system_resolved_glyph_t {
    for var i = 0; i < order.len(); i += 1 {
        var sid = order[i] as int
        if sid >= 0 && sid < self.slots.len() {
            self.ensure_loaded(sid)
            var slot = self.slots[sid]
            if slot.has_loaded && slot.sfnt.ok {
                var gid = font_sfnt_glyph(slot.sfnt, cp)
                if gid != 0 && (slot.system == null || system_outline_ready(slot.system)) { return font_system_resolved_glyph_t{found: true, slot: order[i], glyph: gid} }
            }
        }
    }
    return font_system_resolved_glyph_t{found: false, slot: self.primary_slot_ref(kind, custom_index) as u8, glyph: 0}
}

pub fn font_system_t.metrics_loaded_ref(*self, int kind, int custom_index, f32 size):text_metrics_t {
    var slot = self.primary_slot_ref(kind, custom_index)
    if slot < 0 || slot >= self.slots.len() || !self.slots[slot].has_loaded { slot = FONT_SYSTEM_UI_SLOT }
    if slot < 0 || slot >= self.slots.len() || !self.slots[slot].has_loaded { return text_metrics_t{} }
    var metrics = self.slots[slot].face_metrics
    if metrics.units_per_em <= 0.0 { return font_sfnt_metrics(self.slots[slot].sfnt, size) }
    var face = self.slots[slot]
    if face.coords.count == 0 && face.optical_axis < 0 { return font_system_metrics_from_face(metrics, size) }
    var kept = face.kept_sizes()
    for var i = 0; i < FONT_SIZES_KEPT; i += 1 {
        if kept.metric_sizes[i] == size && size > (0.0 as f32) { return kept.metrics[i] }
    }
    // glyphs.rs compute_metrics: the face at its optical size for `size`.
    var coords = self.coords_at(slot as u8, self.optical_at(slot as u8, size))
    var out = font_system_metrics_from_face(font_face_metrics_at(face.sfnt, metrics, coords), size)
    kept.metric_sizes[kept.metric_turn & (FONT_SIZES_KEPT - 1)] = size
    kept.metrics[kept.metric_turn & (FONT_SIZES_KEPT - 1)] = out
    kept.metric_turn += 1
    return out
}

// Real glyf outline of an already-resolved slot/glyph as the existing
// OutlineGlyph (em, y down, advance in em), ready for outline_raster_*.
pub fn font_system_t.outline_for_glyph(self, u8 slot, u16 glyph, f32 skew):outline_glyph_option_t {
    return self.outline_for_glyph_at(slot, glyph, 0 as i16, skew)
}

// The outline of `glyph` in the face of `slot` at the optical-size coordinate
// `optical` (glyphs.rs rasterize_mask: `face.at(optical)`).
pub fn font_system_t.outline_for_glyph_at(self, u8 slot, u16 glyph, i16 optical, f32 skew):outline_glyph_option_t {
    var sid = slot as int
    if sid < 0 || sid >= self.slots.len() || !self.slots[sid].has_loaded { return outline_glyph_option_t{} }
    var sfnt = self.slots[sid].sfnt
    // outline.rs: system outlines in font units, y up, then the same mapping.
    if self.slots[sid].system != null && sfnt.units_per_em > 0 {
        var upem = sfnt.units_per_em as f32
        var commands = system_outline_commands(self.slots[sid].system, glyph, upem)
        return outline_glyph_of_units(commands, font_var_advance(sfnt, glyph, self.slots[sid].coords), upem, skew)
    }
    return font_outline_at(sfnt, glyph, self.coords_at(slot, optical), skew)
}

// The outline drawn for `glyph` at `size_px` pixels per em. cpui's scalers
// load glyf and CFF outlines through 26.6 at that size, so those come in
// pixels; system outlines stay `outline` (em).
pub fn font_system_t.outline_drawn(self, u8 slot, u16 glyph, i16 optical, f32 size_px, outline_glyph_t outline):outline_glyph_t {
    var sid = slot as int
    if sid < 0 || sid >= self.slots.len() || !self.slots[sid].has_loaded || self.slots[sid].system != null { return outline }
    var sfnt = self.slots[sid].sfnt
    var px = outline_glyph_option_t{}
    if sfnt.glyf_off > 0 && sfnt.loca_off > 0 {
        px = font_var_outline_px(sfnt, glyph, self.coords_at(slot, optical), size_px)
    } else if sfnt.cff_off > 0 || sfnt.cff2_off > 0 {
        px = font_cff_outline_px_at(sfnt, glyph, self.coords_at(slot, optical), size_px)
    }
    if !px.ok { return outline }
    outline.outline.deinit()
    return px.value
}

pub type font_system_shaping_t = struct {
    bool ok
    vec<shaper_glyph_info_t> infos
    vec<shaper_glyph_position_t> positions
}

// ---------------------------------------------------------------------------
// Metrics selection (glyphs.rs::compute_metrics / heights).

pub type font_system_face_metrics_t = struct {
    f32 units_per_em
    f32 ascender
    f32 descender
    f32 zero_advance
    bool has_x_height
    f32 x_height
    bool has_cap_height
    f32 cap_height
    bool has_x_ink
    f32 x_ink_top
    bool has_cap_ink
    f32 cap_ink_top
    // The lines Metrics::h_line chooses from, in font units, so that it can
    // choose again with a location's MVAR deltas (font_bounds.x).
    bool has_hhea
    int hhea_ascender
    int hhea_descender
    bool has_os2
    bool use_typo
    int typo_ascender
    int typo_descender
    int win_ascent
    int win_descent
}

// Metrics of one face at `size` logical pixels. `ascender`/`descender` are the
// line Metrics::h_line picks, in font units (0/0 without one), `zero_advance`
// is the advance of '0'. x-height/cap-height use the OS/2 values when present
// and positive, else the ink top of 'x'/'H'.
pub fn font_system_metrics_from_face(font_system_face_metrics_t face, f32 size):text_metrics_t {
    if face.units_per_em <= 0.0 { return text_metrics_t{} }
    var scale = size / face.units_per_em
    var x_height = (0.0 as f32)
    if face.has_x_height && face.x_height > 0.0 {
        x_height = face.x_height * scale
    } else if face.has_x_ink {
        x_height = face.x_ink_top * scale
    }
    var cap_height = (0.0 as f32)
    if face.has_cap_height && face.cap_height > 0.0 {
        cap_height = face.cap_height * scale
    } else if face.has_cap_ink {
        cap_height = face.cap_ink_top * scale
    }
    return text_metrics_t{
        ascent: face.ascender * scale,
        descent: -face.descender * scale,
        cell: face.zero_advance * scale,
        x_height: x_height,
        cap_height: cap_height,
    }
}

// ---------------------------------------------------------------------------
// Weight / style resolution helpers (font/weight.rs, font/face.rs).

pub fn font_system_step_toward(int step):f32 {
    if step > 0 { return 1.0 }
    if step < 0 { return -1.0 }
    return 0.0
}

// Saturating i16 add for origin shift + step*100.
pub fn font_system_shift_add(i16 a, i16 b):i16 {
    var v = (a as int) + (b as int)
    if v > 32767 { v = 32767 }
    if v < -32768 { v = -32768 }
    return v as i16
}

pub fn font_system_system_fallback_allowed(int block_misses, bool is_control):bool {
    if is_control { return false }
    if block_misses >= FONT_SYSTEM_BLOCK_MISSES { return false }
    return true
}

// FontSystem::set_text_contrast: sets the text contrast override (1000..=2200, matching Windows
// ClearType, default 1400; none restores the renderer default). Returns whether it changed;
// renderers sharing these fonts pick up the updated coverage table on their next frame.
pub fn font_system_t.set_text_contrast(*self, bool has, u16 value):bool {
    var contrast = 0 as u16
    if has {
        contrast = value
        if contrast < (1000 as u16) { contrast = 1000 as u16 }
        if contrast > (2200 as u16) { contrast = 2200 as u16 }
    }
    if has == self.has_contrast && contrast == self.contrast { return false }
    self.has_contrast = has
    self.contrast = contrast
    return true
}

// FontSystem::set_desktop_settings: the desktop's text settings, which text following the system
// takes as defaults. Returns whether they changed; renderers drawing with these fonts then need
// invalidating.
pub fn font_system_t.set_desktop_settings(*self, desktop_text_settings_t settings):bool {
    var known = desktop_text_settings_default()
    if self.has_desktop { known = self.desktop }
    if glyph_desktop_settings_eq(known, settings) { return false }
    self.has_desktop = true
    self.desktop = settings
    return true
}
