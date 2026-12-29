mod render

import allocator as ac
import libc
import cpui.src.font.{
    OT_SCRIPT_COMMON, RASTER_GRAYSCALE, TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL, char_is_alphanumeric, font_feature_t,
    font_parts_t, font_quantize, font_sfnt_glyph, font_system_is_control, font_system_t, font_t,
    glyph_char_is_whitespace, shaper_glyph_info_t, shaper_settings_t, text_script_of, text_utf8_at,
}

// Port of cpui-render/src/draw/frame/cells.rs: drawing in monospaced cells, single characters,
// shaped clusters, emoji sequences and ligature runs, each kept on its cells so that columns stay
// aligned. With it the parts of glyphs.rs it needs: GlyphCache::lookup_styled (with
// feature_glyph_of), GlyphCache::get for one key and glyph/ligature.rs GlyphCache::ligatures.

// The most a glyph is narrowed to fit a cell before it is scaled down, in sixteenths: to 11/16.
pub const CELL_MAX_SQUEEZE = 5

// CellSpan: how many cells a glyph owns and how many empty cells to its right it may borrow when
// wider than its own cells.
//
// A glyph that fits in `cells` ignores `spare` and stays centered in its own cells, so narrow
// icons never shift right when adjacent to a space. A wider glyph extends into up to
// `cells + spare` cells at full size, anchored to its first cell, and only narrows or scales down
// when its ink still exceeds `cells + spare`.
pub type cell_span_t = struct {
    int cells
    int spare
}

// CellSpan::new: `cells` cells with no spare cells to borrow.
pub fn cell_span_new(int cells):cell_span_t {
    return cell_span_t{cells: cells, spare: 0}
}

// CellSpan::with_spare: allows an oversized glyph to extend into up to `spare` empty cells to its
// right.
pub fn cell_span_t.with_spare(self, int spare):cell_span_t {
    return cell_span_t{cells: self.cells, spare: spare}
}

// Whether `c` is a letter or digit that stays itself when narrowed. East Asian wide characters
// and enclosed ones, whose circles would turn into ovals, are scaled down instead.
pub fn cell_narrowable(int c):bool {
    if !char_is_alphanumeric(c) || frame_text_full_width(c) { return false }
    if c >= 0x2460 && c <= 0x24ff { return false }
    if c >= 0x2776 && c <= 0x2793 { return false }
    if c >= 0x1f100 && c <= 0x1f1ff { return false }
    return true
}

// Box drawing, block elements, powerline symbols and legacy computing: lines and blocks that
// meet their neighbors.
pub fn cell_joins_neighbors(int c):bool {
    if c >= 0x2500 && c <= 0x257f { return true }
    if c >= 0x2580 && c <= 0x259f { return true }
    if c >= 0xe0a0 && c <= 0xe0d7 { return true }
    return c >= 0x1fb00 && c <= 0x1fbff
}

// ---------------------------------------------------------------------------
// GlyphCache::lookup_styled
// ---------------------------------------------------------------------------

// Glyphs the OpenType features of a family give characters alone: (slot, optical, family, char)
// to the glyph, 0 when they substitute none (feature_glyphs).
glyph_numbers_t g_cell_feature_glyphs = glyph_numbers_t{}
bool g_cell_feature_glyphs_ready = false
u64 g_cell_feature_glyphs_revision = 0

// glyphs.rs lookup_styled: the slot, glyph and advance of `c` at the size of `parts`.
//
// Other weights use the font's own (resolve_weighted); when the font cannot get heavier, strokes
// are widened and so is the advance.
pub fn font_system_t.lookup_styled(*self, font_parts_t parts, int c):resolved_glyph_t {
    var slot = 0 as u8
    var glyph = 0 as u16
    var widen = 0 as u8
    if parts.step != 0 {
        var weighted = self.resolve_weighted(parts.kind, parts.custom_index, parts.step, parts.italic, c)
        slot = weighted.slot
        glyph = weighted.glyph
        widen = weighted.widen as u8
    } else {
        var found = self.resolve_at(parts.kind, parts.custom_index, parts.italic, c, parts.size)
        slot = found.slot
        glyph = found.glyph
    }
    glyph = self.feature_glyph_of(parts.kind, parts.custom_index, parts.size, c, slot, glyph)
    // At the size in quarter pixels.
    var size = font_quantize(parts.size)[1]
    var font_advance = text_system_char_advance(self, slot, glyph, size)
    var advance = font_advance
    if !glyph_char_is_whitespace(c) { advance = font_advance + size * glyph_widening(widen) }
    return resolved_glyph_t{slot: slot, glyph: glyph, advance: advance, font_advance: font_advance, widen: widen}
}

// glyphs.rs feature_glyph_of: `glyph` resolved through the OpenType features of the family, if
// they substitute a glyph for `c` alone.
fn font_system_t.feature_glyph_of(*self, int kind, int custom_index, f32 size, int c, u8 slot, u16 glyph):u16 {
    var features = self.features_of(kind, custom_index)
    if features.len() == 0 { return glyph }
    if !g_cell_feature_glyphs_ready || g_cell_feature_glyphs_revision != self.revision {
        g_cell_feature_glyphs.clear()
        g_cell_feature_glyphs_ready = true
        g_cell_feature_glyphs_revision = self.revision
    }
    var optical = self.optical_at(slot, size)
    var family = self.family_index(kind, custom_index)
    var key = ((1 as u64) << 63) | (((family & 0xff) as u64) << 45) | (((optical as u16) as u64) << 29) | ((slot as u64) << 21) | ((c & 0x1fffff) as u64)
    var (ok, shaped) = g_cell_feature_glyphs.lookup(key)
    if !ok {
        shaped = self.shape_single(slot, optical, features, c) as int
        g_cell_feature_glyphs.store(key, shaped)
    }
    if shaped == 0 { return glyph }
    return shaped as u16
}

// glyphs.rs shape_single: the glyph `c` is shaped to when the features replace it with a single
// glyph, 0 when they do not.
fn font_system_t.shape_single(*self, u8 slot, i16 optical, vec<font_feature_t> features, int c):u16 {
    var sid = slot as int
    if sid >= self.slots.len() || !self.slots[sid].has_loaded { return 0 }
    var sfnt = self.slots[sid].sfnt
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    infos.push(shaper_glyph_info_t{id: font_sfnt_glyph(sfnt, c), codepoint: c, cluster: 0 as u32})
    var settings = shaper_settings_t{slot: slot, optical: optical, script: text_script_of(c) as int, rtl: false, ligatures: false, tabular: false, kerning: false, features: features}
    var shaped = self.shape_infos(settings, infos)
    infos.deinit()
    var glyph = 0 as u16
    var count = 0
    if shaped.ok {
        for var k = 0; k < shaped.infos.len(); k += 1 {
            if !text_char_default_ignorable(shaped.infos[k].codepoint) {
                if count == 0 { glyph = shaped.infos[k].id }
                count += 1
            }
        }
    }
    shaped.infos.deinit()
    shaped.positions.deinit()
    if count == 1 && glyph != (0 as u16) { return glyph }
    return 0
}

// ---------------------------------------------------------------------------
// glyph/ligature.rs GlyphCache::ligatures
// ---------------------------------------------------------------------------

// One glyph of a ligated run: the index of its character in the run, its ID and its offsets in
// units of the font size.
pub type ligated_glyph_t = struct {
    int at
    u16 glyph
    f32 dx
    f32 dy
}

// Ligated: a run shaped with ligatures by the font of `slot`.
pub type ligated_t = struct {
    u8 slot
    vec<ligated_glyph_t> glyphs
}

// Shaped: a run as shaped with the font of `slot` at an optical size, kept also when the font
// substitutes nothing (ok false), so finding it again does not shape it again.
type ligated_entry_t = struct {
    u64 hash
    u8 slot
    i16 optical
    int family
    string run
    bool ok
    ligated_t value
}

vec<ligated_entry_t> g_ligated = []
vec<ligated_entry_t> g_ligated_old = []
bool g_ligated_ready = false
u64 g_ligated_revision = 0

fn ligated_free(ptr<vec<ligated_entry_t>> list):void {
    for var i = 0; i < list.len(); i += 1 {
        var e = &(*list)[i]
        e.run.deinit()
        e.value.glyphs.deinit()
    }
    list.deinit()
}

fn ligated_reset():void {
    ligated_free(&g_ligated)
    ligated_free(&g_ligated_old)
    g_ligated = vec<ligated_entry_t>.alloc(&ac.heap, ligated_entry_t{}, 0)
    g_ligated_old = vec<ligated_entry_t>.alloc(&ac.heap, ligated_entry_t{}, 0)
    g_ligated_ready = true
}

fn ligated_find(ptr<vec<ligated_entry_t>> list, u64 hash, u8 slot, i16 optical, int family, string run):int {
    for var i = 0; i < list.len(); i += 1 {
        var e = &(*list)[i]
        if e.hash == hash && e.slot == slot && e.optical == optical && e.family == family && e.run.len() == run.len() && e.run == run { return i }
    }
    return -1
}

// GlyphCache::ligatures: `run` in the family of `kind` shaped with ligatures, cached; false, to
// draw per character, unless one font draws every character and substitutes some glyph.
pub fn font_system_t.ligatures(*self, int kind, int custom_index, bool italic, f32 size, string run):(bool, ligated_t) {
    var none = ligated_t{}
    var slot = -1
    var i = 0
    for i < run.len() {
        var cp = text_utf8_at(run, i)
        var found = self.resolve(kind, custom_index, italic, cp[0])
        if found.glyph == (0 as u16) || (slot >= 0 && slot != found.slot as int) { return (false, none) }
        slot = found.slot as int
        i = cp[1]
    }
    if slot < 0 || !self.has_face(slot) { return (false, none) }
    var s = slot as u8
    var optical = self.optical_at(s, size)
    var family = self.family_index(kind, custom_index)
    if !g_ligated_ready || g_ligated_revision != self.revision {
        ligated_reset()
        g_ligated_revision = self.revision
    }
    var hash = text_cache_hash_string(((family as u64) << 24) | (((optical as u16) as u64) << 8) | (s as u64), run)
    var at = ligated_find(&g_ligated, hash, s, optical, family, run)
    if at >= 0 {
        var hit = &g_ligated[at]
        return (hit.ok, hit.value)
    }
    if g_ligated.len() >= glyph_sequence_entries() {
        ligated_free(&g_ligated_old)
        g_ligated_old = g_ligated
        g_ligated = vec<ligated_entry_t>.alloc(&ac.heap, ligated_entry_t{}, 0)
    }
    var entry = ligated_entry_t{hash: hash, slot: s, optical: optical, family: family}
    var old = ligated_find(&g_ligated_old, hash, s, optical, family, run)
    if old >= 0 {
        // It moves, with what it owns.
        entry = g_ligated_old[old]
        g_ligated_old[old] = ligated_entry_t{}
    } else {
        entry.run = string.alloc(&ac.heap, run.ref(), run.len())
        var plain = vec<u16>.alloc(&ac.heap, 0 as u16, 0)
        i = 0
        for i < run.len() {
            var cp2 = text_utf8_at(run, i)
            plain.push(self.resolve(kind, custom_index, italic, cp2[0]).glyph)
            i = cp2[1]
        }
        var ligated = text_system_ligate(self, s, optical, self.features_of(kind, custom_index), run, plain)
        entry.ok = ligated[0]
        entry.value = ligated[1]
        plain.deinit()
    }
    g_ligated.push(entry)
    return (entry.ok, entry.value)
}

// ligature.rs ligate: `run` shaped with the font of `slot`, its contextual alternates and
// ligatures on (programming fonts implement theirs with `calt` and `liga`); false when it gives
// the per-character glyphs `plain`.
fn text_system_ligate(ptr<font_system_t> system, u8 slot, i16 optical, vec<font_feature_t> features, string run, vec<u16> plain):(bool, ligated_t) {
    var out = ligated_t{slot: slot, glyphs: vec<ligated_glyph_t>.alloc(&ac.heap, ligated_glyph_t{}, 0)}
    var sfnt = system.slots[slot as int].sfnt
    if sfnt.units_per_em <= 0 { return (false, out) }
    // Clusters give byte offsets; glyphs keep character indices.
    var starts = vec<int>.alloc(&ac.heap, 0, 0)
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    var i = 0
    for i < run.len() {
        var cp = text_utf8_at(run, i)
        starts.push(i)
        infos.push(shaper_glyph_info_t{id: font_sfnt_glyph(sfnt, cp[0]), codepoint: cp[0], cluster: i as u32})
        i = cp[1]
    }
    var settings = shaper_settings_t{slot: slot, optical: optical, script: OT_SCRIPT_COMMON, rtl: false, ligatures: true, tabular: false, kerning: true, features: features}
    var shaped = system.shape_infos(settings, infos)
    infos.deinit()
    if shaped.ok && shaped.infos.len() == shaped.positions.len() {
        var factor = (1.0 as f32) / ((sfnt.units_per_em as f32) * (64.0 as f32))
        for var k = 0; k < shaped.infos.len(); k += 1 {
            var info = shaped.infos[k]
            // REMOVE_DEFAULT_IGNORABLES: a selector or joiner draws nothing of its own.
            if !text_char_default_ignorable(info.codepoint) {
                var pos = shaped.positions[k]
                // starts.partition_point(|&start| start < cluster)
                var at = 0
                for at < starts.len() && starts[at] < (info.cluster as int) {
                    at += 1
                }
                out.glyphs.push(ligated_glyph_t{at: at, glyph: info.id, dx: (pos.x_offset as f32) * factor, dy: (pos.y_offset as f32) * factor})
            }
        }
    }
    shaped.infos.deinit()
    shaped.positions.deinit()
    starts.deinit()
    var same = out.glyphs.len() == plain.len()
    var g = 0
    for same && g < plain.len() {
        if out.glyphs[g].glyph != plain[g] { same = false }
        g += 1
    }
    return (!same && out.glyphs.len() > 0, out)
}

// ---------------------------------------------------------------------------
// Frame glyph drawing at a size (frame.rs draw_glyph_at_size, paint_glyph, GlyphCache::get)
// ---------------------------------------------------------------------------

// frame.rs hinted: whether glyphs of `slot` at `quarters` (physical pixels × 4) are drawn
// hinted, for measuring them as they are drawn.
fn frame_t.cell_hinted(*self, u8 slot, u32 quarters):bool {
    return self.glyphs.raster(slot, quarters, self.antialias, self.opaque).hinted
}

// GlyphCache::get: the glyph of `key`, rasterized from the frame's fonts if not cached, at
// `size_px` physical pixels and the optical size of `optical_size` logical pixels; null when it
// has no visible pixels. Read it before the cache changes again.
fn frame_t.cell_glyph(*self, glyph_key_t key, f32 size_px, f32 optical_size):ptr<glyph_kept_t> {
    var optical = 0 as i16
    if self.fonts != null {
        optical = self.fonts.optical_at(key.slot, optical_size)
        if !self.glyphs.glyph_cached(key, optical) { text_system_rasterize_key(self.glyphs, self.fonts, key, optical, size_px, 4) }
    }
    var sprite = self.glyphs.glyphs.lookup_sprite(key, optical)
    if sprite == null || sprite.width == 0 || sprite.height == 0 { return null }
    return sprite
}

// frame.rs paint_glyph: rasterizes and blends the glyph `key` at the already snapped pixel
// `snapped` and `baseline_px`, with `color` faded and `clip` in physical pixels.
fn frame_t.paint_cell_glyph(*self, glyph_key_t key, f32 size_px, f32 optical_size, f32 snapped, i32 baseline_px, color_t color, irect_t clip) {
    var sprite = self.cell_glyph(key, size_px, optical_size)
    if sprite == null || sprite.size == 0 { return }
    var area = irect_new(pixel(snapped) + (sprite.left as i32) + self.shift_x, baseline_px - (sprite.top as i32) + self.shift_y, sprite.width as i32, sprite.height as i32)
    if area.x1 <= clip.x0 || area.x0 >= clip.x1 || area.y1 <= clip.y0 || area.y0 >= clip.y1 { return }
    self.draw_sprite(sprite, area, color.argb(), color.a, clip)
}

// frame.rs draw_glyph_at_size: draws `c`, resolved to `slot` and `glyph`, slanted and widened as
// `oblique` and `widen` say, narrowed by `squeeze` sixteenths or stretched until its advance is
// `fit` pixels, scaled to `size` and designed for `optical_size`; skips whitespace, controls and
// clear colors. A fitted glyph sits on a whole pixel, so that neighbors meet exactly.
pub fn frame_t.draw_glyph_at_size(*self, bool oblique, u8 widen, u8 squeeze, u16 fit, f32 size, f32 optical_size, f32 x, f32 baseline, int c, u8 slot, u16 glyph, color_t color_in, rect_t clip) {
    if !self.has_glyphs { return }
    var color = self.faded(color_in)
    if color.a <= 0.0 || glyph_char_is_whitespace(c) || font_system_is_control(c) { return }
    var scale = self.scale
    var quarters = frame_text_size_quarters(size, scale)
    var size_px = (quarters as f32) / 4.0
    // Quarter-pixel positions; full-width characters and emoji snap to whole pixels.
    var whole = fit > (0 as u16) || frame_text_full_width(c) || (self.fonts != null && self.fonts.is_emoji_slot(slot))
    var qx = frame_text_quarters_at(whole, x, scale)
    var snapped = libc.floorf(qx / 4.0)
    var key = frame_text_positioned_key(slot, glyph, quarters, qx, snapped, self.opaque, text_is_light_ink(color), self.antialias, oblique, widen, self.glyphs)
    key.squeeze = squeeze
    key.fit = fit
    self.paint_cell_glyph(key, size_px, optical_size, snapped, pixel_round(baseline * scale), color, self.clip(clip))
}

// frame.rs draw_shaped: the glyphs of a shaped emoji sequence at `size`, designed for
// `optical_size`, from `x`; `base` is the first character of the sequence.
pub fn frame_t.draw_shaped(*self, f32 size, f32 optical_size, f32 x, f32 baseline, shaped_glyphs_t shaped, int base, color_t color, rect_t clip) {
    var pen = x
    for var i = 0; i < shaped.glyphs.len(); i += 1 {
        var g = shaped.glyphs[i]
        self.draw_glyph_at_size(false, 0 as u8, 0 as u8, 0 as u16, size, optical_size, pen + g.dx * size, baseline - g.dy * size, base, shaped.slot, g.id, color, clip)
        pen += g.advance * size
    }
}

// ---------------------------------------------------------------------------
// Cells
// ---------------------------------------------------------------------------

// Frame::cell_char: draws `c` in `cells` cells of `cell` logical pixels from `x`.
//
// A narrower glyph is centered in its cells. One whose advance exceeds them is kept inside them,
// shifting its ink to the center when it fits and shrinking it otherwise. A letter or digit is
// first narrowed, by up to a third, so that it keeps its height; one that still does not fit, and
// any symbol, is scaled down. Shrunk letters and digits keep the baseline, while shrunk symbols
// keep the vertical center of their ink. Box drawing and block elements keep their full size so
// lines join; when one is as wide as its cell it is also stretched to the whole pixels of the
// cell, so that neighbors meet with no seam.
pub fn frame_t.cell_char(*self, font_t font, f32 x, f32 baseline, f32 cell, int cells, int c, color_t color, rect_t clip) {
    self.cell_char_in(font, x, baseline, cell, cell_span_new(cells), c, color, clip)
}

// Frame::cell_char_in: draws `c` in `span`, allowing an oversized glyph to borrow up to
// `span.spare` empty cells to its right before narrowing or scaling down. A glyph whose advance
// fits in `span.cells` ignores `span.spare`; box drawing and block elements also keep their own
// `span.cells` width.
pub fn frame_t.cell_char_in(*self, font_t font, f32 x, f32 baseline, f32 cell, cell_span_t span, int c, color_t color, rect_t clip) {
    if self.fonts == null { return }
    var parts = font.parts()
    var size = parts.size
    var width = cell * (span.cells as f32)
    var max_width = cell * ((span.cells + span.spare) as f32)
    var resolved = self.fonts.lookup_styled(parts, c)
    var oblique = self.slanted(parts.italic, resolved.slot)
    var widen = resolved.widen
    var joins = cell_joins_neighbors(c)
    // A line or block as wide as its cell is stretched to the pixels of the cell, so that
    // neighbors meet with no seam; one wider, such as a two-cell block in one cell, keeps its
    // size and reaches into the next cell.
    var off = resolved.font_advance - width
    if off < 0.0 { off = -off }
    if joins && off <= width / 10.0 {
        var whole = libc.roundf(width * self.scale)
        if whole < 1.0 { whole = 1.0 }
        if whole > 65535.0 { whole = 65535.0 }
        self.draw_glyph_at_size(oblique, widen, 0 as u8, whole as u16, size, size, x, baseline, c, resolved.slot, resolved.glyph, color, clip)
        return
    }
    // Synthesized bold widens the advance, so a glyph filling its cell is judged without it.
    if resolved.font_advance <= width {
        var offset = (width - resolved.advance) / 2.0
        if offset < 0.0 { offset = 0.0 }
        self.draw_glyph_at_size(oblique, widen, 0 as u8, 0 as u16, size, size, x + offset, baseline, c, resolved.slot, resolved.glyph, color, clip)
    } else if joins {
        self.draw_glyph_at_size(oblique, widen, 0 as u8, 0 as u16, size, size, x, baseline, c, resolved.slot, resolved.glyph, color, clip)
    } else {
        self.draw_wide_cell_char(oblique, widen, size, x, baseline, max_width, span.spare > 0, c, resolved.slot, resolved.glyph, color, clip)
    }
}

// Frame::cell_ascii_run: draws `run` one character per cell of `cell` logical pixels from `x`.
//
// `(x, baseline)` is the left end of the first cell on the baseline. Each character, including
// spaces and controls, takes one cell and is drawn as cell_char draws it in one cell. The color,
// clip, size and baseline are set up once for the run, and the raster of a slot while the slot
// stays the same. Characters outside ASCII are drawn with cell_char.
pub fn frame_t.cell_ascii_run(*self, font_t font, f32 x, f32 baseline, f32 cell, string run, color_t color, rect_t clip) {
    if run.len() == 0 || self.fonts == null || !self.has_glyphs { return }
    var faded = self.faded(color)
    if faded.a <= 0.0 { return }
    var parts = font.parts()
    var size = parts.size
    var scale = self.scale
    // glyph_run: the values the glyphs of the run share.
    var pixels = self.clip(clip)
    var baseline_px = pixel_round(baseline * scale)
    var quarters = frame_text_size_quarters(size, scale)
    var size_px = (quarters as f32) / 4.0
    var dark = text_is_light_ink(faded)
    var cached_slot = -1
    var key = glyph_key_t{}
    var whole = false
    var column = 0
    var i = 0
    for i < run.len() {
        var cp = text_utf8_at(run, i)
        var c = cp[0]
        i = cp[1]
        var at = x + (column as f32) * cell
        column += 1
        if c >= 128 {
            self.cell_char(font, at, baseline, cell, 1, c, color, clip)
            continue
        }
        if glyph_char_is_whitespace(c) || font_system_is_control(c) { continue }
        var resolved = self.fonts.lookup_styled(parts, c)
        if cached_slot != resolved.slot as int {
            var oblique = self.slanted(parts.italic, resolved.slot)
            key = frame_text_positioned_key(resolved.slot, resolved.glyph, quarters, 0.0, 0.0, self.opaque, dark, self.antialias, oblique, resolved.widen, self.glyphs)
            whole = self.fonts.is_emoji_slot(resolved.slot)
            cached_slot = resolved.slot as int
        }
        if resolved.font_advance <= cell {
            var offset = (cell - resolved.advance) / 2.0
            if offset < 0.0 { offset = 0.0 }
            var qx = frame_text_quarters_at(whole, at + offset, scale)
            var snapped = libc.floorf(qx / 4.0)
            key.glyph = resolved.glyph
            key.widen = resolved.widen
            key.subpixel = (qx - snapped * 4.0) as u8
            self.paint_cell_glyph(key, size_px, size, snapped, baseline_px, faded, pixels)
        } else {
            self.draw_wide_cell_char(key.oblique, resolved.widen, size, at, baseline, cell, false, c, resolved.slot, resolved.glyph, color, clip)
        }
    }
}

// Frame::draw_wide_cell_char: fits a glyph whose advance exceeds its cells inside
// `x..x + width`, centering its ink when it fits, then narrowing a letter or digit, then scaling
// down. Shrunk letters and digits keep the baseline, while shrunk symbols keep the vertical center
// of their ink.
fn frame_t.draw_wide_cell_char(*self, bool oblique, u8 widen, f32 size, f32 x, f32 baseline, f32 width, bool borrowed, int c, u8 slot, u16 glyph, color_t color, rect_t clip) {
    if !self.has_glyphs { return }
    if self.faded(color).a <= 0.0 || glyph_char_is_whitespace(c) || font_system_is_control(c) { return }
    var s = self.scale
    var cell_x0 = pixel_round(x * s)
    // The width of the cells in whole pixels, the same wherever they fall: measured between
    // rounded edges it is a pixel apart from one cell to the next, and a repeated character would
    // be fitted to different sizes and wobble.
    var room = libc.roundf(width * s) as i32
    if room <= 0 { return }
    var oq = font_quantize(size)
    var orig_q = oq[0]
    var logical = oq[1]
    var pq = font_quantize(logical * s)
    var size_px = pq[1]
    var key = glyph_key_t{}
    key.slot = slot
    key.glyph = glyph
    key.size = pq[0]
    key.oblique = oblique
    key.widen = widen
    key.dark = text_is_light_ink(color)
    // Ink is measured the same however text is antialiased.
    key.raster = RASTER_GRAYSCALE as u8
    key.hinted = self.cell_hinted(slot, pq[0])
    var measured = self.cell_glyph(key, size_px, size)
    if measured == null { return }
    var left = measured.left as i32
    var width_px = measured.width as i32
    var draw_size = size
    var orig_center = (measured.top as f32) - (measured.height as f32) / 2.0
    var ink_x0 = pixel(libc.floorf(x * s)) + left
    var ink_x1 = pixel(libc.ceilf(x * s)) + left + width_px
    var at_x = x
    var at_baseline = baseline
    if !(ink_x0 >= cell_x0 && ink_x1 <= cell_x0 + room) {
        var draw_baseline = baseline
        if width_px > room && cell_narrowable(c) {
            // The width says how much to take off, but not what slant and soft edges add.
            key.squeeze = glyph_squeeze_for(room, width_px)
            for true {
                var narrowed = self.cell_glyph(key, size_px, size)
                if narrowed == null { return }
                left = narrowed.left as i32
                width_px = narrowed.width as i32
                if width_px <= room || key.squeeze as int == CELL_MAX_SQUEEZE { break }
                key.squeeze = (key.squeeze as int + 1) as u8
            }
        }
        if width_px > room {
            var scaled_center = orig_center
            var q = font_quantize(logical * (room as f32) / (width_px as f32))[0]
            var cap = 0 as u32
            if orig_q > (0 as u32) { cap = orig_q - (1 as u32) }
            if q > cap { q = cap }
            if q < (1 as u32) { q = 1 as u32 }
            for var step = 0; step < 3; step += 1 {
                draw_size = (q as f32) / 4.0
                var dq = font_quantize(draw_size * s)
                key.size = dq[0]
                key.hinted = self.cell_hinted(slot, dq[0])
                var scaled = self.cell_glyph(key, dq[1], size)
                if scaled == null { return }
                left = scaled.left as i32
                width_px = scaled.width as i32
                scaled_center = (scaled.top as f32) - (scaled.height as f32) / 2.0
                if width_px <= room || q == (1 as u32) || step == 2 { break }
                q = q - (1 as u32)
            }
            if !char_is_alphanumeric(c) {
                // Keep scaled symbols vertically centered on their original ink, while letters
                // and digits stay on the baseline.
                var shift = pixel_round(scaled_center - orig_center)
                draw_baseline = ((pixel_round(baseline * s) + shift) as f32) / s
            }
        }
        var target = 0 as i32
        if borrowed && width_px <= room && key.squeeze == (0 as u8) && draw_size == size {
            // Keep a borrowed full-size glyph anchored to its first cell instead of centering it
            // across the borrowed trailing cells.
            target = ink_x0
            if target < cell_x0 { target = cell_x0 }
            if target > cell_x0 + room - width_px { target = cell_x0 + room - width_px }
        } else {
            target = cell_x0 + (room - width_px) / 2
        }
        // A whole physical pixel pen position snaps to subpixel 0 in draw_glyph_at_size, which
        // reuses the measured cache entry for grayscale text.
        at_x = ((target - left) as f32) / s
        at_baseline = draw_baseline
    }
    self.draw_glyph_at_size(oblique, widen, key.squeeze, 0 as u16, draw_size, size, at_x, at_baseline, c, slot, glyph, color, clip)
}

// Frame::cell_text: draws `text`, shaped, in `cells` cells of `cell` logical pixels from `x`,
// centered when narrower.
//
// For what one character cannot say: a letter with its marks, an Indic conjunct, or any cluster
// clusters gives. Scripts whose letters join read best when a whole word is drawn at once in the
// cells its width needs.
pub fn frame_t.cell_text(*self, font_t font, f32 x, f32 baseline, f32 cell, int cells, string text, color_t color, rect_t clip) {
    if self.fonts == null || !self.has_glyphs { return }
    var plain = font
    plain.letter_spacing = 0.0
    var dir = TEXT_DIRECTION_LTR
    if text_pipeline_paragraph_direction(text) == TEXT_DIRECTION_RTL { dir = TEXT_DIRECTION_RTL }
    var layout = text_system_layout_font(self.fonts, plain, text, dir)
    if layout.status != 1 { return }
    var offset = (cell * (cells as f32) - layout.line.width) / 2.0
    if offset < 0.0 { offset = 0.0 }
    frame_text_draw_system_layout(self, self.fonts, layout, x + offset, baseline, color, clip, 4)
}

// Frame::cell_sequence: draws the emoji sequence `unit` in `cells` cells of `cell` logical pixels
// from `x`, and returns whether it was drawn.
//
// The emoji font composes it. A narrower picture is centered in the cells it needs, a wider one
// scaled down to fit. Returns false, to draw per character, for sequences with text presentation
// or without an emoji font.
pub fn frame_t.cell_sequence(*self, f32 size, f32 x, f32 baseline, f32 cell, int cells, string unit, color_t color, rect_t clip):bool {
    if self.fonts == null { return false }
    var found = self.fonts.sequence(size, unit)
    if !found[0] { return false }
    var shaped = found[1]
    var n = cells
    if n < 1 { n = 1 }
    var room = cell * (n as f32)
    var advance = shaped.advance() * size
    var draw_size = size
    if advance > room { draw_size = size * room / advance }
    if advance > room { advance = room }
    // A joined sequence may take more cells than its picture: center it in those it needs.
    var used = libc.ceilf(advance / cell)
    if used < 1.0 { used = 1.0 }
    used = used * cell
    if used > room { used = room }
    var base = 32
    if unit.len() > 0 { base = text_utf8_at(unit, 0)[0] }
    self.draw_shaped(draw_size, size, x + (used - advance) / 2.0, baseline, shaped, base, color, clip)
    return true
}

// Frame::cell_ligatures: draws the symbol run `run` with the font's ligatures, one character per
// cell of `cell` logical pixels, and returns whether it was drawn.
//
// `(x, baseline)` is the left end of the first cell on the baseline. Ligature glyphs sit on their
// characters' cells, so columns stay put. Returns false, to draw per character, when the font has
// no ligature for the run or a character needs a fallback font.
pub fn frame_t.cell_ligatures(*self, font_t font, f32 x, f32 baseline, f32 cell, string run, color_t color, rect_t clip):bool {
    if self.fonts == null { return false }
    var parts = font.parts()
    var size = parts.size
    var found = self.fonts.ligatures(parts.kind, parts.custom_index, parts.italic, size, run)
    if !found[0] { return false }
    var ligated = found[1]
    var oblique = self.slanted(parts.italic, ligated.slot)
    for var i = 0; i < ligated.glyphs.len(); i += 1 {
        var g = ligated.glyphs[i]
        // A run is a few symbols long.
        var base = 32
        var k = 0
        var b = 0
        for b < run.len() {
            var cp = text_utf8_at(run, b)
            if k == g.at {
                base = cp[0]
                break
            }
            k += 1
            b = cp[1]
        }
        self.draw_glyph_at_size(oblique, 0 as u8, 0 as u8, 0 as u16, size, size, x + (g.at as f32) * cell + g.dx * size, baseline - g.dy * size, base, ligated.slot, g.glyph, color, clip)
    }
    return true
}
