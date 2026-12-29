mod render

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{
    RASTER_MONOCHROME, RASTER_SUBPIXEL, TEXT_ANTIALIAS_SYSTEM, antialias_threshold, desktop_text_settings_default,
    desktop_text_settings_t, font_quantize, font_sfnt_table_at, font_system_t, glyph_desktop_settings_eq,
    glyph_scalers_new, glyph_scalers_t, outline_glyph_option_t, outline_glyph_t, raster_t, rendering_default,
    rendering_desktop, rendering_t, scaler_hinting_use, system_outline_fill, text_antialias_t,
}

// Port of the stateful half of cpui-render/src/text/glyphs.rs: the glyphs a renderer keeps.
//
//  - the two-generation sprite cache with byte budgets (2 MiB soft per generation, 4x hard rotation), keyed by
//    GlyphKey and optical size;
//  - optical-size, gasp grid-fit and desktop-rendering caches;
//  - store_outline_glyph: outlines are filled by outline_raster.x with the zeno kernel (render/zeno_raster.x), slanted,
//    narrowed and fitted, mono thresholded, put through CPUI's gamma table (by key.dark) and kept as
//    GLYPH_FORMAT_COVERAGE. Bold ones are stroked too (render/zeno_stroke.x: miter join, miter 4, butt caps) and the two
//    masks are merged. RASTER_SUBPIXEL keys give subpixel sprites;
//  - colour glyphs (COLR, sbix, CBDT) come from render/color_glyph.x as GLYPH_FORMAT_COLOR, without gamma. EBLC and SVG
//    ones are not drawn.

// ---------------------------------------------------------------------------
// Glyph bitmap (glyphs.rs Glyph)
// ---------------------------------------------------------------------------
// Physical pixels like width/height/left/top. `format` is GLYPH_FORMAT_* from
// render/glyphs_data.x. `data` is the coverage/RGBA bytes (empty for a cached
// rasterization failure).
pub type glyph_sprite_t = struct {
    u16 width
    u16 height
    i16 left
    i16 top
    int format
    vec<u8> data
}

// One in the cache, with the memory of its bytes: thousands of them are kept when a view is zoomed.
pub type glyph_kept_t = struct {
    u16 width
    u16 height
    i16 left
    i16 top
    u32 size
    u8 format
    anyptr data
}

fn glyph_kept_of(glyph_sprite_t sprite):glyph_kept_t {
    var bytes = &sprite.data as anyptr as ptr<vec_t>
    var kept = glyph_kept_t{width: sprite.width, height: sprite.height, left: sprite.left, top: sprite.top, size: bytes.length as u32, format: sprite.format as u8}
    if bytes.length > 0 { kept.data = bytes.data as anyptr } else { sprite.data.deinit() }
    return kept
}

pub type glyph_sprite_option_t = struct {
    bool ok
    glyph_kept_t value
}

// The bytes of a key and the optical size as numbers, to be hashed and compared at once.
type glyph_words_t = struct {
    u64 a
    u64 b
    u32 c
}

fn glyph_words_of(ptr<glyph_key_t> key, i16 optical):glyph_words_t {
    var at = key as anyptr as int
    var tail = *((at + 16) as anyptr as ptr<u16>)
    return glyph_words_t{a: *(at as anyptr as ptr<u64>), b: *((at + 8) as anyptr as ptr<u64>), c: (tail as u32) | (((optical as u16) as u32) << 16)}
}

// The same for another glyph at another part of a pixel: the glyphs of a line differ in nothing else.
fn glyph_words_t.other(self, u16 glyph, int subpixel):glyph_words_t {
    var glyph_at = (@offsetof(glyph_key_t, glyph) * 8) as u64
    var subpixel_at = ((@offsetof(glyph_key_t, subpixel) - 8) * 8) as u64
    var a = (self.a & ~((0xffff as u64) << glyph_at)) | ((glyph as u64) << glyph_at)
    var b = (self.b & ~((0xff as u64) << subpixel_at)) | ((subpixel as u64) << subpixel_at)
    return glyph_words_t{a: a, b: b, c: self.c}
}

fn glyph_words_t.hash(self):u64 {
    var h = (self.a ^ ((self.c as u64) << 40)) * 0x517cc1b727220a95
    h = ((h ^ (h >> 32)) ^ self.b) * 0x517cc1b727220a95
    return h ^ (h >> 32)
}

fn glyph_hash_u64(u64 key):u64 {
    var h = fx_hasher_new()
    h.write_u64(key)
    return h.finish()
}

// A number for each key that is not 0: linear probing in a table that doubles as it fills, emptied at GLYPH_NUMBERS.
const GLYPH_NUMBERS = 65536

type glyph_number_t = struct {
    // 0 at a free place.
    u64 key
    int value
}

type glyph_numbers_t = struct {
    vec<glyph_number_t> entries
    int count
}

fn glyph_numbers_t.clear(*self) {
    self.entries.deinit()
    self.entries = vec<glyph_number_t>.alloc(&ac.heap, glyph_number_t{}, 0)
    self.count = 0
}

// The place of `key`, or the free one where it goes.
fn glyph_numbers_t.place(*self, u64 key):ptr<glyph_number_t> {
    var mask = self.entries.len() - 1
    var i = (glyph_hash_u64(key) & (mask as u64)) as int
    for self.entries[i].key != (0 as u64) && self.entries[i].key != key { i = (i + 1) & mask }
    return &self.entries[i]
}

fn glyph_numbers_t.lookup(*self, u64 key):(bool, int) {
    if self.count == 0 { return (false, 0) }
    var at = self.place(key)
    return (at.key == key, at.value)
}

// Keeps `value` for a `key` that lookup did not find.
fn glyph_numbers_t.store(*self, u64 key, int value) {
    if self.count >= GLYPH_NUMBERS { self.clear() }
    if (self.count + 1) * 4 > self.entries.len() * 3 {
        var old = self.entries
        var cap = old.len() * 2
        if cap < 64 { cap = 64 }
        self.entries = vec<glyph_number_t>.alloc(&ac.heap, glyph_number_t{}, cap)
        for e in old {
            if e.key != (0 as u64) { *self.place(e.key) = e }
        }
        old.deinit()
    }
    *self.place(key) = glyph_number_t{key: key, value: value}
    self.count += 1
}

// ---------------------------------------------------------------------------
// Marks and placement helpers
// ---------------------------------------------------------------------------
pub type glyph_mark_t = struct {
    u8 slot
    u16 glyph
    f32 width
}
pub type glyph_mark_option_t = struct {
    bool ok
    glyph_mark_t value
}

pub fn glyph_mark_for(u8 slot, u16 glyph, f32 advance, int c):glyph_mark_option_t {
    if !squeeze_candidate(c) { return glyph_mark_option_t{} }
    return glyph_mark_option_t{ok: true, value: glyph_mark_t{slot: slot, glyph: glyph, width: advance}}
}

pub type glyph_optical_entry_t = struct {
    u8 slot
    u32 quarters
    i16 optical
}

pub type glyph_grid_fit_entry_t = struct {
    u8 slot
    u32 ppem
    bool fits
}

// ---------------------------------------------------------------------------
// GlyphCache state
// ---------------------------------------------------------------------------
// Field-for-field equivalent of glyphs.rs GlyphCache where the backend allows:
// fonts/scalers/last_text contents are represented by their caches and opaque
// font identities supplied by the caller. `revision` changes on every set_fonts
// (Rust also uses a global atomic so two systems never share one).
pub type glyph_cache_t = struct {
    u64 revision
    bool hinting
    glyph_generations_t glyphs
    vec<glyph_optical_entry_t> opticals
    vec<glyph_grid_fit_entry_t> grid_fits
    bool has_last_grid_fit
    u8 last_grid_fit_slot
    u32 last_grid_fit_ppem
    bool last_grid_fit_value
    desktop_text_settings_t desktop
    // Scratch for frame_t.try_cached_line: the sprites of a line, kept here so each call neither builds nor copies one.
    vec<visible_glyph_t> visible
    // Lines already drawn (line_strip.x), null until a renderer draws with this cache.
    ptr<line_strips_t> strips
    // Bytes they may take.
    int strip_bytes
    // The glyphs a frame queued (frame_pending.x) point into the sprites here: blended before a sprite may go.
    ptr<frame_pending_t> pending
    // GlyphCache::contrast: the ClearType contrast its coverage tables follow (none: the
    // defaults), and those tables, dark ink then light ink (renderer.rs gammas_for).
    bool has_contrast
    u16 contrast
    vec<u8> gamma
    // FontSystem::revision of the fonts its glyphs are of, 0 before a frame drew with fonts
    // (sync_fonts).
    u64 fonts_revision
    // GlyphCache::fonts: the fonts of the last frame (sync_fonts), whose gasp tables raster reads.
    ptr<font_system_t> fonts
    // GlyphCache::scalers: outline scalers, hinted ones kept for their programs.
    glyph_scalers_t scalers
    // Null outside of a frame, and in one that draws no glyph anew.
    ptr<glyph_outlines_t> outlines
    // GlyphCache::glyph_cap: the glyph generations' byte limit, raised with the display scale.
    int glyph_cap
}

// GlyphCache::set_contrast: sets the text contrast override (1000..=2200, or none for the
// default); returns whether it changed, and then drops the glyphs, whose coverage it maps.
pub fn glyph_cache_t.set_contrast(*self, bool has, u16 value):bool {
    var contrast = 0 as u16
    if has {
        contrast = value
        if contrast < (1000 as u16) { contrast = 1000 as u16 }
        if contrast > (2200 as u16) { contrast = 2200 as u16 }
    }
    if has == self.has_contrast && contrast == self.contrast { return false }
    if self.pending != null { self.pending.flush() }
    self.has_contrast = has
    self.contrast = contrast
    self.glyphs.new_gen.free()
    self.glyphs.old_gen.free()
    self.glyphs = glyph_generations_new()
    var kept = &self.glyphs
    kept.set_cap(self.glyph_cap)
    if has {
        self.gamma.deinit()
        self.gamma = text_gamma_tables_for(true, contrast)
    }
    return true
}

pub fn glyph_cache_t.deinit(*self):void {
    self.free_outlines()
    self.glyphs.new_gen.free()
    self.glyphs.old_gen.free()
    self.opticals.deinit()
    self.grid_fits.deinit()
    self.visible.deinit()
    self.gamma.deinit()
    if self.strips != null { self.strips.deinit() }
    self.scalers.clear()
}

// Maps coverage through the table of GlyphKey.dark for the contrast of this cache, as
// GlyphCache::get maps a glyph it inserts.
pub fn glyph_cache_t.gamma_apply(*self, bool dark, anyptr data, int len) {
    if !self.has_contrast {
        text_gamma_apply(dark, data, len)
        return
    }
    text_gamma_apply_tables(&self.gamma[0] as anyptr, dark, data, len)
}

// The fonts of a frame about to be drawn: in Rust the glyph cache is the font system's own, so
// renderers sharing fonts share it. Here each renderer keeps its glyphs, and takes up what the
// fonts changed since its last frame: other fonts drop the glyphs, as does another contrast, and
// the desktop's settings follow. Returns whether the frame must redraw everything.
pub fn glyph_cache_t.sync_fonts(*self, ptr<font_system_t> fonts):bool {
    self.fonts = fonts
    var stale = false
    if fonts.revision != self.fonts_revision {
        if self.fonts_revision != (0 as u64) {
            self.set_fonts()
            stale = true
        }
        self.fonts_revision = fonts.revision
    }
    if self.set_contrast(fonts.has_contrast, fonts.contrast) { stale = true }
    var desktop = desktop_text_settings_default()
    if fonts.has_desktop { desktop = fonts.desktop }
    self.set_desktop(desktop)
    return stale
}

// How many glyphs are cached (glyphs/tests.rs GlyphCache::cached).
pub fn glyph_cache_t.cached(*self):int {
    return glyph_generation_live(&self.glyphs.new_gen) + glyph_generation_live(&self.glyphs.old_gen)
}

// The entries of `generation` not taken out of it.
fn glyph_generation_live(ptr<glyph_generation_t> generation):int {
    var n = 0
    for var i = 0; i < generation.entries.len(); i += 1 {
        if !generation.entries[i].gone { n += 1 }
    }
    return n
}

// GlyphCache::raster for `slot` at `quarters` (physical pixels × 4): how glyphs are rasterized
// with `antialias` onto an `opaque` background or not, and whether hinted. Text following the
// system takes the desktop's settings.
pub fn glyph_cache_t.raster(*self, u8 slot, u32 quarters, text_antialias_t antialias, bool opaque):glyph_raster_decision_t {
    // grid_fits: the gasp table of the font in `slot`; fitting everywhere without one.
    var gasp = null as anyptr
    var gasp_len = 0
    var sid = slot as int
    if self.hinting && self.fonts != null && sid < self.fonts.slots.len() && self.fonts.slots[sid].has_loaded {
        var face = self.fonts.slots[sid].sfnt
        var table = font_sfnt_table_at(face, 'gasp')
        if table[1] > 0 {
            gasp = (face.data as int + table[0]) as anyptr
            gasp_len = table[1]
        }
    }
    return self.raster_decide(slot, quarters, antialias, opaque, rendering_desktop(self.desktop), gasp, gasp_len)
}

// Grows frame_t.try_cached_line's scratch to hold the sprites of n glyphs.
pub fn glyph_cache_t.visible_room(*self, int n) {
    var room = self.visible.len() * 2
    if room < FRAME_TEXT_VISIBLE { room = FRAME_TEXT_VISIBLE }
    if room < n { room = n }
    self.visible.deinit()
    self.visible = vec<visible_glyph_t>.alloc(&ac.heap, visible_glyph_t{}, room)
}

pub fn glyph_cache_new(bool hinting):glyph_cache_t {
    var cache = glyph_cache_unhinted()
    if hinting { cache.use_hinting() }
    return cache
}

pub fn glyph_cache_t.use_hinting(*self) {
    self.hinting = true
    scaler_hinting_use()
}

// A cache that does not hint, before use_hinting.
pub fn glyph_cache_unhinted():glyph_cache_t {
    return glyph_cache_t{
        visible: vec<visible_glyph_t>.alloc(&ac.heap, visible_glyph_t{}, 0),
        revision: 1 as u64,
        glyphs: glyph_generations_new(),
        opticals: vec<glyph_optical_entry_t>.alloc(&ac.heap, glyph_optical_entry_t{}, 0),
        grid_fits: vec<glyph_grid_fit_entry_t>.alloc(&ac.heap, glyph_grid_fit_entry_t{}, 0),
        desktop: desktop_text_settings_default(),
        scalers: glyph_scalers_new(),
        glyph_cap: glyph_cache_bytes(),
    }
}

// GlyphCache::set_fonts: replaces the fonts and drops everything cached for the
// old ones. The Fonts table itself is a backend object; callers drop/recreate it.
pub fn glyph_cache_t.set_fonts(*self):void {
    if self.pending != null { self.pending.flush() }
    self.revision = self.revision + (1 as u64)
    var rotation = self.glyphs.rotation + 1
    self.glyphs.new_gen.free()
    self.glyphs.old_gen.free()
    self.glyphs = glyph_generations_new()
    self.glyphs.rotation = rotation
    var kept = &self.glyphs
    kept.set_cap(self.glyph_cap)
    self.opticals.deinit()
    self.grid_fits.deinit()
    self.opticals = vec<glyph_optical_entry_t>.alloc(&ac.heap, glyph_optical_entry_t{}, 0)
    self.grid_fits = vec<glyph_grid_fit_entry_t>.alloc(&ac.heap, glyph_grid_fit_entry_t{}, 0)
    self.has_last_grid_fit = false
    var scalers = &self.scalers
    scalers.clear()
    self.free_outlines()
}

// Starts a frame: rotates the glyph generations, the word cache and the line cache if due (TextCache::new_frame).
pub fn glyph_cache_t.new_frame(*self):void {
    if self.pending != null { self.pending.flush() }
    var gens = self.glyphs
    gens.new_frame()
    self.glyphs = gens
    if self.strips != null { self.strips.new_frame(self.strip_bytes) }
    text_word_cache_new_frame()
    text_layout_cache_new_frame()
}

// GlyphCache::optical: the optical-size coordinate of the face in `slot` at `size` logical pixels,
// computed once per slot and quarter pixel; 0 without that axis.
pub fn glyph_cache_t.optical(*self, ptr<font_system_t> system, u8 slot, f32 size):i16 {
    var sid = slot as int
    if sid < 0 || sid >= system.slots.len() || !system.slots[sid].has_loaded || system.slots[sid].optical_axis < 0 { return 0 as i16 }
    var quarters = font_quantize(size)[0]
    for var i = 0; i < self.opticals.len(); i += 1 {
        if self.opticals[i].slot == slot && self.opticals[i].quarters == quarters { return self.opticals[i].optical }
    }
    if self.opticals.len() >= glyph_optical_entries() {
        self.opticals.deinit()
        self.opticals = vec<glyph_optical_entry_t>.alloc(&ac.heap, glyph_optical_entry_t{}, 0)
    }
    var computed = system.optical_at(slot, size)
    self.opticals.push(glyph_optical_entry_t{slot: slot, quarters: quarters, optical: computed})
    return computed
}

// The optical-size coordinate rasterizing recorded for `slot` at `quarters` logical quarter pixels
// (GlyphCache::optical); 0 when none was, as for faces without the axis. Glyph sprites are kept
// per coordinate, so the same pixel size at another logical size is not taken for it.
pub fn glyph_cache_t.optical_of(*self, u8 slot, u32 quarters):i16 {
    for var i = 0; i < self.opticals.len(); i += 1 {
        if self.opticals[i].slot == slot && self.opticals[i].quarters == quarters { return self.opticals[i].optical }
    }
    return 0 as i16
}

// gasp grid-fit cache: (slot, ppem); last lookup remembered. Max 1024 entries.
// Uses the existing pure glyph_grid_fits_at parser over the raw gasp bytes.
pub fn glyph_cache_t.grid_fits_for(*self, u8 slot, u32 ppem, anyptr gasp, int gasp_len):bool {
    if self.has_last_grid_fit && self.last_grid_fit_slot == slot && self.last_grid_fit_ppem == ppem {
        return self.last_grid_fit_value
    }
    for var i = 0; i < self.grid_fits.len(); i += 1 {
        if self.grid_fits[i].slot == slot && self.grid_fits[i].ppem == ppem {
            var known = self.grid_fits[i].fits
            self.has_last_grid_fit = true
            self.last_grid_fit_slot = slot
            self.last_grid_fit_ppem = ppem
            self.last_grid_fit_value = known
            return known
        }
    }
    if self.grid_fits.len() >= 1024 {
        self.grid_fits.deinit()
        self.grid_fits = vec<glyph_grid_fit_entry_t>.alloc(&ac.heap, glyph_grid_fit_entry_t{}, 0)
    }
    var fits = true
    if gasp_len >= 4 { fits = glyph_grid_fits_at(gasp, gasp_len, ppem) }
    self.grid_fits.push(glyph_grid_fit_entry_t{slot: slot, ppem: ppem, fits: fits})
    self.has_last_grid_fit = true
    self.last_grid_fit_slot = slot
    self.last_grid_fit_ppem = ppem
    self.last_grid_fit_value = fits
    return fits
}

// Port of GlyphCache::set_desktop: returns whether they changed and clears
// the cached system renderings.
pub fn glyph_cache_t.set_desktop(*self, desktop_text_settings_t settings):bool {
    if glyph_desktop_settings_eq(self.desktop, settings) { return false }
    self.desktop = settings
    if self.pending != null { self.pending.flush() }
    if self.strips != null { self.strips.clear() }
    return true
}

pub type glyph_raster_decision_t = struct {
    raster_t raster
    bool hinted
}

// Port of GlyphCache::raster: choose the rasterisation form for a glyph at
// `quarters` physical pixels (only for antialias kind System does the system
// rendering apply), and whether instructions run: hinting enabled, system
// asks for it, a whole pixel size, and the font's gasp table fits there.
// `system` is what the desktop asks for: rendering_desktop, or the platform's default.
pub fn glyph_cache_t.raster_decide(*self, u8 slot, u32 quarters, text_antialias_t antialias, bool opaque, rendering_t system, anyptr gasp, int gasp_len):glyph_raster_decision_t {
    var used = rendering_default()
    if antialias.kind == TEXT_ANTIALIAS_SYSTEM { used = system }
    var whole = (quarters % (4 as u32)) == (0 as u32)
    var hinted = false
    if self.hinting && used.hinting && whole {
        hinted = self.grid_fits_for(slot, quarters / (4 as u32), gasp, gasp_len)
    }
    var r = antialias.raster(used, opaque)
    return glyph_raster_decision_t{raster: r, hinted: hinted}
}

// ---------------------------------------------------------------------------
// Glyph sprite generations (glyphs.rs Generations<(GlyphKey, i16), Glyph>)
// ---------------------------------------------------------------------------
pub type glyph_sprite_entry_t = struct {
    glyph_key_t key
    i16 optical
    // Moved to the new generation, with its bytes: an old one no longer finds it.
    bool gone
    glyph_kept_t sprite
}

fn glyph_sprite_entry_t.cost(*self):int { return self.sprite.size as int + @sizeof(glyph_sprite_entry_t) }

pub type glyph_generation_t = struct {
    vec<glyph_sprite_entry_t> entries
    int bytes
    // Open-addressed index: entries[i] lives at buckets[pos] = i + 1 (0 empty).
    vec<u32> buckets
    int bucket_mask
}

// What was drawn with its sprites is done: nothing that waits to be drawn points to them.
fn glyph_generation_t.free(*self):void {
    for i in 0..self.entries.len() {
        if !self.entries[i].gone { libc.free(self.entries[i].sprite.data) }
    }
    self.entries.deinit()
    self.buckets.deinit()
}

pub type glyph_generations_t = struct {
    glyph_generation_t new_gen
    glyph_generation_t old_gen
    int cap
    int hard
    // Counts the times sprites were dropped.
    u64 rotation
}

fn glyph_generation_new():glyph_generation_t {
    var g = glyph_generation_t{entries: vec<glyph_sprite_entry_t>.alloc(&ac.heap, glyph_sprite_entry_t{}, 0), bytes: 0, buckets: vec<u32>.alloc(&ac.heap, 0, 64), bucket_mask: 63}
    return g
}

// Generations::set_cap: another soft byte limit, the mid-frame slack factor kept.
fn glyph_generations_t.set_cap(*self, int cap) {
    var c = self.cap
    if c < 1 { c = 1 }
    var slack = self.hard / c
    if slack < 1 { slack = 1 }
    self.cap = cap
    self.hard = cap * slack
}

// GlyphCache::note_scale: the glyph budget grows with the display scale (area as scale²),
// capped at MAX_GLYPH_CACHE_BYTES (4 MiB).
pub fn glyph_cache_t.note_scale(*self, f32 scale) {
    var factor = scale * scale
    if factor < (1.0 as f32) { factor = 1.0 as f32 }
    if factor > (4.0 as f32) { factor = 4.0 as f32 }
    if !(factor == factor) { factor = 1.0 as f32 }
    var target = ((glyph_cache_bytes() as f32) * factor) as int
    if target > 4194304 { target = 4194304 }
    if target > self.glyph_cap {
        self.glyph_cap = target
        var g = &self.glyphs
        g.set_cap(target)
    }
}

pub fn glyph_generations_new():glyph_generations_t {
    var cap = glyph_cache_bytes()
    return glyph_generations_t{new_gen: glyph_generation_new(), old_gen: glyph_generation_new(), cap: cap, hard: cap * 4}
}

fn glyph_generation_t.bucket_insert(*self, int idx):void {
    var h = glyph_words_of(&self.entries[idx].key, self.entries[idx].optical).hash()
    var mask = self.bucket_mask
    var pos = (h & (mask as u64)) as int
    for self.buckets[pos] != 0 {
        pos = (pos + 1) & mask
    }
    self.buckets[pos] = (idx + 1) as u32
}

fn glyph_generation_t.add_entry(*self, glyph_sprite_entry_t entry):void {
    if (self.entries.len() + 1) * 2 > self.bucket_mask + 1 {
        self.buckets.deinit()
        self.buckets = vec<u32>.alloc(&ac.heap, 0, (self.bucket_mask + 1) * 2)
        self.bucket_mask = (self.bucket_mask * 2) + 1
        for var k = 0; k < self.entries.len(); k += 1 {
            self.bucket_insert(k)
        }
    }
    var idx = self.entries.len()
    self.entries.push(entry)
    self.bucket_insert(idx)
}

fn glyph_generation_t.find(*self, glyph_key_t key, i16 optical):int {
    return self.find_words(glyph_words_of(&key, optical))
}

fn glyph_generation_t.find_words(*self, glyph_words_t want):int {
    if self.entries.len() == 0 { return -1 }
    var entries = &self.entries[0] as anyptr as int
    var buckets = &self.buckets[0] as anyptr as int
    var mask = self.bucket_mask
    var pos = (want.hash() as int) & mask
    // The table is never more than half full.
    for true {
        var idx = (*((buckets + pos * 4) as anyptr as ptr<u32>) as int) - 1
        if idx < 0 { break }
        var e = (entries + idx * @sizeof(glyph_sprite_entry_t)) as anyptr as ptr<glyph_sprite_entry_t>
        var has = glyph_words_of(&e.key, e.optical)
        if has.a == want.a && has.b == want.b && has.c == want.c && !e.gone { return idx }
        pos = (pos + 1) & mask
    }
    return -1
}

// Takes entry `at` out of the old generation, as HashMap::remove does, without rebuilding its index.
fn glyph_generation_t.take_at(*self, int at):glyph_sprite_entry_t {
    var e = self.entries[at]
    self.entries[at].gone = true
    e.gone = false
    return e
}

fn glyph_generations_t.rotate_generations(*self):void {
    self.rotation += 1
    self.old_gen.free()
    self.old_gen = self.new_gen
    self.new_gen = glyph_generation_new()
}

// Generations::new_frame: rotate if the new generation exceeded its cap.
pub fn glyph_generations_t.new_frame(*self):void {
    if self.new_gen.bytes > self.cap { self.rotate_generations() }
}

// The sprite of a key in the new generation only, which stays where it is while sprites are looked up: an old
// one moves when found (see lookup_sprite), so a caller holding several pointers treats it as missing.
fn glyph_generations_t.lookup_new(*self, glyph_words_t want):ptr<glyph_kept_t> {
    var at = self.new_gen.find_words(want)
    if at >= 0 { return &self.new_gen.entries[at].sprite }
    return null
}

// Generations::get_or_insert_with finding the key: one in the old generation moves back to the new one, so what
// is still drawn survives the next rotation.
pub fn glyph_generations_t.lookup_sprite(*self, glyph_key_t key, i16 optical):ptr<glyph_kept_t> {
    var at = self.new_gen.find(key, optical)
    if at >= 0 { return &self.new_gen.entries[at].sprite }
    at = self.old_gen.find(key, optical)
    if at < 0 { return null }
    var e = self.old_gen.take_at(at)
    self.new_gen.add_entry(e)
    self.new_gen.bytes += e.cost()
    return &self.new_gen.entries[self.new_gen.entries.len() - 1].sprite
}

pub fn glyph_generations_t.contains(*self, glyph_key_t key, i16 optical):bool {
    return self.lookup_sprite(key, optical) != null
}

// Generations::get_or_insert_with semantics: rotate first when the new
// generation is over the 4x hard limit; an existing new entry stays; an old
// entry is promoted into the new generation; otherwise the new glyph is
// inserted, with the memory of its bytes, and its cost (data bytes + entry size) accounted.
pub fn glyph_generations_t.store_sprite(*self, glyph_key_t key, i16 optical, glyph_sprite_t sprite):void {
    if self.new_gen.bytes > self.hard { self.rotate_generations() }
    var at = self.new_gen.find(key, optical)
    if at >= 0 { return }
    var old_at = self.old_gen.find(key, optical)
    if old_at >= 0 {
        var e = self.old_gen.take_at(old_at)
        self.new_gen.add_entry(e)
        self.new_gen.bytes += e.cost()
        return
    }
    var made = glyph_sprite_entry_t{key: key, optical: optical, sprite: glyph_kept_of(sprite)}
    self.new_gen.add_entry(made)
    self.new_gen.bytes += made.cost()
}

// GlyphCache::get: returns the cached glyph only when it has visible pixels
// (width > 0 and height > 0); cached failures and empty glyphs return false.
pub fn glyph_cache_t.lookup_glyph(*self, glyph_key_t key, i16 optical):glyph_sprite_option_t {
    var found = self.glyphs.lookup_sprite(key, optical)
    if found == null || found.width == 0 || found.height == 0 { return glyph_sprite_option_t{} }
    return glyph_sprite_option_t{ok: true, value: *found}
}

// Whether any cache entry exists for the key, including visible-empty ones.
pub fn glyph_cache_t.glyph_cached(*self, glyph_key_t key, i16 optical):bool {
    return self.glyphs.contains(key, optical)
}

// Caches the rasterizer's result for the key (the caller rasterizes through the
// native backend; failed rasterization is cached as an empty sprite, as Rust does).
pub fn glyph_cache_t.store_glyph(*self, glyph_key_t key, i16 optical, glyph_sprite_t sprite):void {
    if self.pending != null { self.pending.flush() }
    self.glyphs.store_sprite(key, optical, sprite)
}

// Rasterizes a glyph outline through outline_raster.x and caches the resulting
// GLYPH_FORMAT_COVERAGE or GLYPH_FORMAT_SUBPIXEL sprite under the GlyphKey +
// optical size. This joins the outline path (outline.rs OutlineGlyph, em y
// down) to GlyphCache::get's raster slot the way
// glyphs.rs rasterize_mask builds the mask and rasterize() thresholds
// monochrome coverage. `size_px` is the physical pixel size; `advance_px` is
// the unscaled glyph advance in pixels (used only when key.fit != 0).
// Monochrome keys threshold at 128. An empty/failed rasterization is cached
// as a zero-size sprite, so repeated misses do not retry every frame.
// Returns the visible cached sprite (ok=false for a cached failure).
pub fn glyph_cache_t.store_outline_glyph(*self, glyph_key_t key, i16 optical, outline_glyph_t glyph, f32 size_px, f32 advance_px, int supersample):glyph_sprite_option_t {
    return self.store_outline_glyph_bold(key, optical, glyph, size_px, advance_px, supersample, 0.0 as f32)
}

// store_outline_glyph for a face that widens its strokes by `embolden` of the
// size (Face::embolden) on top of the key's widening.
pub fn glyph_cache_t.store_outline_glyph_bold(*self, glyph_key_t key, i16 optical, outline_glyph_t glyph, f32 size_px, f32 advance_px, int supersample, f32 embolden):glyph_sprite_option_t {
    if self.glyph_cached(key, optical) { return self.lookup_glyph(key, optical) }
    var params = outline_raster_params_for_key(key, size_px, advance_px)
    params.supersample = supersample
    params.embolden = embolden
    var native = self.fonts != null && self.fonts.native
    if native { params.grow = font_smoothing(key.dark, size_px) }
    var rr = outline_raster_result_t{}
    if key.raster == RASTER_SUBPIXEL {
        rr = outline_rasterize_subpixel(glyph, params, key.raster_order as int, key.raster_filter as int)
    } else {
        rr = outline_rasterize(glyph, params)
    }
    var sprite = rr.sprite
    if rr.status == OUTLINE_RASTER_OK {
        if key.raster == RASTER_MONOCHROME && sprite.format == GLYPH_FORMAT_COVERAGE && sprite.data.len() > 0 {
            antialias_threshold(&sprite.data[0] as anyptr, sprite.data.len())
        }
        // CPUI GlyphCache::get maps every coverage byte through the renderer
        // gamma table (1.1 light / 1.25 dark) when inserting a rasterized
        // glyph; GlyphKey.dark selects the table. Colors are excluded; both
        // GLYPH_FORMAT_COVERAGE and GLYPH_FORMAT_SUBPIXEL (3 bytes/pixel) are
        // mapped. Done once at cache insertion so drawing uses the final byte.
        // With the system's smoothing the coverage is what the system draws.
        if !native && sprite.format != GLYPH_FORMAT_COLOR && sprite.data.len() > 0 {
            self.gamma_apply(key.dark, &sprite.data[0] as anyptr, sprite.data.len())
        }
    }
    self.store_glyph(key, optical, sprite)
    return self.lookup_glyph(key, optical)
}

pub fn glyph_cache_t.store_system_glyph_bold(*self, glyph_key_t key, i16 optical, anyptr system, f32 size_px, f32 advance_px, f32 embolden):glyph_sprite_option_t {
    if self.glyph_cached(key, optical) { return self.lookup_glyph(key, optical) }
    var params = outline_raster_params_for_key(key, size_px, advance_px)
    params.embolden = embolden
    var affine = outline_raster_affine(params)
    var widen = outline_raster_widen_px(params)
    var mask = system_outline_fill(system, key.glyph, size_px, affine.dx, affine.slant, affine.squeeze, widen)
    var sprite = glyph_sprite_t{width: 0, height: 0, left: 0, top: 0, format: GLYPH_FORMAT_COVERAGE, data: vec<u8>.alloc(&ac.heap, 0, 0)}
    if mask.ok {
        sprite = glyph_sprite_t{width: mask.width as u16, height: mask.height as u16, left: mask.left as i16, top: mask.top as i16, format: GLYPH_FORMAT_COVERAGE, data: mask.data}
        if key.raster == RASTER_MONOCHROME && sprite.data.len() > 0 {
            antialias_threshold(&sprite.data[0] as anyptr, sprite.data.len())
        }
        if sprite.data.len() > 0 { self.gamma_apply(key.dark, &sprite.data[0] as anyptr, sprite.data.len()) }
    }
    self.store_glyph(key, optical, sprite)
    return self.lookup_glyph(key, optical)
}

// Copies a shaped line's vectors so a returned cache entry cannot alias the
// cache storage (Rust hands out Rc<ShapedLine>, immutable and cheap to clone).
pub fn shaped_line_clone(shaped_line_t line):shaped_line_t {
    var out = shaped_line_new(line.dir)
    out.width = line.width
    out.rtl = line.rtl
    for var i = 0; i < line.glyphs.len(); i += 1 {
        out.glyphs.push(line.glyphs[i])
    }
    for var i = 0; i < line.clusters.len(); i += 1 {
        out.clusters.push(line.clusters[i])
    }
    return out
}

// rasterize_mask's outline: the font's own outline of `key`'s glyph at `size_px`, hinted as
// `key` says, through the scaler kept for it; in em where it cannot be drawn so. The caller
// frees it.
fn glyph_cache_t.outline_drawn(*self, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px):outline_glyph_option_t {
    var px = self.outline_scaled(system, key, optical, size_px)
    if px.ok { return px }
    return system.outline_for_glyph_at(key.slot, key.glyph, optical, 0.0 as f32)
}

fn glyph_cache_t.outline_scaled(*self, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px):outline_glyph_option_t {
    var none = outline_glyph_option_t{}
    var sid = key.slot as int
    if sid < 0 || sid >= system.slots.len() || !system.slots[sid].has_loaded || system.slots[sid].system != null { return none }
    if size_px <= (0.0 as f32) { return none }
    var sfnt = system.slots[sid].sfnt
    // hvgl has no instructions and draws the same at every size.
    if sfnt.hvgl_off > 0 { return none }
    sfnt.layout = &system.slots[sid].layout
    var coords = system.coords_at(key.slot, optical)
    var scalers = &self.scalers
    var scaler = scalers.get(sfnt, coords, key.slot, optical, size_px, key.hinted)
    return scaler.outline_px(key.glyph)
}
