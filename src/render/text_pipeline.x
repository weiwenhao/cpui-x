mod render

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{
    CHAR_KEYCAP, CHAR_VS16, FONT_KIND_UI, OT_GC_CF, OT_GC_MC, OT_GC_ME, OT_GC_MN, OT_SCRIPT_COMMON, OT_SCRIPT_CYRILLIC,
    OT_SCRIPT_GREEK, OT_SCRIPT_HAN, OT_SCRIPT_HIRAGANA, OT_SCRIPT_KATAKANA, OT_SCRIPT_LATIN, TEXT_DIRECTION_LTR,
    TEXT_DIRECTION_RTL, emoji_ignorable, emoji_may_join, emoji_presents_as_emoji, emoji_sequence_len, finite_spacing,
    font_feature_t, font_quantize, font_sfnt_glyph, font_sfnt_t, font_style_t, font_system_t,
    font_t, font_var_advance, font_weight_step, glyph_char_is_whitespace, ot_gc, ot_gc_is_mark, ot_script_is_complex,
    ot_script_is_shared, outline_command_t, outline_glyph_make, punctuation_context_new, punctuation_contextual,
    punctuation_is_cjk, shaper_glyph_info_t, shaper_glyph_position_t, shaper_settings_t,
    system_outline_ink_x, text_bidi_base_direction, text_direction_of, text_metrics_t, text_script_of, text_utf8_at,
    text_utf8_len, text_view,
}

// A line of text from the string to the pixels:
//
//   text_system_layout*      -> text_pipeline_layout_t: each slot/script piece shaped with the harfrust engine
//                               (ot_run.x), reordered by bidi, its full-width punctuation squeezed. Newlines and bidi
//                               format controls are skipped (single line).
//   text_system_rasterize    -> the sprites of its glyphs, kept in the frame's glyph cache. A glyph without an outline
//                               is kept as an empty sprite, so that repeated frames do not try again.
//   frame_text_draw_system_layout (frame_text.x) -> pixels.

// A line laid out. `status` is 1 for a usable layout, 0 without a font or at a size that is not positive.
pub type text_pipeline_layout_t = struct {
    int status
    shaped_line_t line
    f32 width
    f32 ascent
    f32 descent
    f32 size
    int glyph_count
    int missing
}

// Combining marks (general categories Mn, Mc and Me), which attach to the
// preceding base cluster.
pub fn text_pipeline_is_mark(int c):bool {
    if c < 0x300 { return false }
    return ot_gc_is_mark(ot_gc(c))
}

// ---------------------------------------------------------------------------
// Bidi: classes, paragraph direction and reordering
// ---------------------------------------------------------------------------
// The Unicode Bidirectional Algorithm is text_bidi.x, a port of unicode-bidi. A line is shaped run by run in visual
// order, as line.rs shape_line does.

// Paragraph base direction (Direction::of): the first strong L/R/AL scalar
// outside isolates; default LTR.
pub fn text_pipeline_paragraph_direction(string text):int {
    return text_bidi_base_direction(text)
}

// ---------------------------------------------------------------------------
// Bounded global shaped-layout cache (performance phase)
// ---------------------------------------------------------------------------
// A layout depends on nothing but the fonts, the size, the text and the flags. Ui asks for the one of every text node on
// every frame, to measure and again to paint, so the lines are kept.
// Two generations, as line.rs LineCache keeps them: lines go into the new one,
// which rotates to old at a frame start once it holds more than
// text_line_entries() lines, or at once past text_line_hard_limit(); a line
// found in the old one moves back. Returned layouts share cluster/glyph
// vectors with the cache: whoever gets one only reads it.

// A line kept: its glyphs, its clusters and its text (UI text slices are freed by the painter) come right after it.
pub type text_layout_cache_entry_t = struct {
    int mode
    u64 font_id
    int data_len
    int units
    int glyphs
    int slot
    int kind
    int custom_index
    u32 quarters
    int text_len
    anyptr text
    // Rows (mode 3): the punctuation the paragraph chose for the row (text_context_digest), 0 when
    // the row has none and so holds wherever its text recurs (line.rs ShapedLine::context).
    u64 chosen
    text_pipeline_layout_t layout
}

// A lookup that takes an entry whatever punctuation it chose.
const TEXT_CHOSEN_ANY = -1

pub type text_layout_cache_t = struct {
    text_kept_t lines
    text_kept_t old
    // The generation rotated out of old, freed two frames later: a layout returned from it may still be in use until then.
    text_kept_t retired
    int retired_frames
}

text_layout_cache_t g_text_layout_cache = text_layout_cache_t{}
int g_text_layout_cache_clears = 0
int g_text_layout_cache_hits = 0
int g_text_layout_cache_misses = 0
// The lines of empty text, one per direction: nothing is shaped, so they stay empty.
shaped_line_t g_text_blank_ltr = shaped_line_t{}
shaped_line_t g_text_blank_rtl = shaped_line_t{}
bool g_text_blank_ready = false

fn text_cache_mix(u64 h, u64 v):u64 {
    return (h ^ v) * (1099511628211 as u64)
}

// FxHasher over the bytes, as the Rust line cache hashes its str keys.
pub fn text_cache_hash_string(u64 h, string text):u64 {
    return fx_hash_str(h, text.ref(), text.len())
}

// Copies a line and what comes after it into the new generation.
fn text_layout_cache_keep(u64 hash, ptr<text_layout_cache_entry_t> from):ptr<text_layout_cache_entry_t> {
    var lines = &g_text_layout_cache.lines
    var head = @sizeof(text_layout_cache_entry_t)
    var glyphs = from.layout.line.glyphs.len() * @sizeof(line_glyph_t)
    var clusters = from.layout.line.clusters.len() * @sizeof(line_cluster_t)
    var line = lines.room(head + glyphs + clusters + from.text_len) as ptr<text_layout_cache_entry_t>
    *line = *from
    var at = line as anyptr as int + head
    text_vec_to(&line.layout.line.glyphs as anyptr as ptr<vec_t>, at as anyptr, glyphs)
    text_vec_to(&line.layout.line.clusters as anyptr as ptr<vec_t>, (at + glyphs) as anyptr, clusters)
    line.text = (at + glyphs + clusters) as anyptr
    libc.memcpy(line.text, from.text, from.text_len as u64)
    lines.put(hash, line as anyptr)
    return line
}

// Copies the `bytes` that `v` holds to `to`, which it is a view of from now on.
fn text_vec_to(ptr<vec_t> v, anyptr to, int bytes):void {
    if bytes > 0 { libc.memcpy(to, v.data, bytes as u64) }
    v.data = to
    v.capacity = v.length
}

// The place of the line in a generation, null for none.
fn text_layout_cache_find(ptr<text_kept_t> lines, u64 hash, int mode, u64 font_id, int data_len, int units, int glyphs, int slot, int kind, int custom_index, u32 quarters, string text, u64 chosen):ptr<text_kept_place_t> {
    var p = lines.find(hash, null)
    for p != null {
        var e = p.at as ptr<text_layout_cache_entry_t>
        if e.mode == mode && e.font_id == font_id && e.data_len == data_len && e.units == units && e.glyphs == glyphs && e.slot == slot && e.kind == kind && e.custom_index == custom_index && e.quarters == quarters && (e.chosen == chosen || chosen == (TEXT_CHOSEN_ANY as u64)) && e.text_len == text.len() && libc.memcmp(e.text, text.ref(), text.len() as u64) == 0 {
            return p
        }
        p = lines.find(hash, p)
    }
    return null
}

// LineCache::rotate: the new generation becomes the old one, and that one is dropped two frames later. The one dropped before
// it gives its memory to the next: more lines in a frame than a generation holds make a rotation in every frame.
fn text_layout_cache_rotate():void {
    var c = &g_text_layout_cache
    var next = c.retired
    next.empty()
    c.retired = c.old
    c.retired_frames = 2
    c.old = c.lines
    c.lines = next
    g_text_layout_cache_clears += 1
}

// Long lines take kilobytes: a generation of them goes before it has text_line_entries().
const TEXT_LINE_BYTES = 524288

// LineCache::new_frame: rotates once the new generation holds more than text_line_entries() lines, or TEXT_LINE_BYTES.
pub fn text_layout_cache_new_frame():void {
    var c = &g_text_layout_cache
    if c.retired_frames > 0 {
        c.retired_frames -= 1
        if c.retired_frames == 0 {
            c.retired.free()
            c.lines.free_spare()
        }
    }
    if c.lines.count > text_line_entries() || c.lines.bytes > TEXT_LINE_BYTES { text_layout_cache_rotate() }
}

// LineCache::line_in finding a line: in the new generation, else, after the rotation a frame past
// text_line_hard_limit() lines makes, in the old one, from which it moves back. Null for none.
fn text_layout_cache_lookup(u64 hash, int mode, u64 font_id, int data_len, int units, int glyphs, int slot, int kind, int custom_index, u32 quarters, string text):ptr<text_layout_cache_entry_t> {
    return text_layout_cache_lookup_chosen(hash, mode, font_id, data_len, units, glyphs, slot, kind, custom_index, quarters, text, 0)
}

fn text_layout_cache_lookup_chosen(u64 hash, int mode, u64 font_id, int data_len, int units, int glyphs, int slot, int kind, int custom_index, u32 quarters, string text, u64 chosen):ptr<text_layout_cache_entry_t> {
    var c = &g_text_layout_cache
    var found = text_layout_cache_find(&c.lines, hash, mode, font_id, data_len, units, glyphs, slot, kind, custom_index, quarters, text, chosen)
    if found != null { return found.at as ptr<text_layout_cache_entry_t> }
    if c.lines.count >= text_line_hard_limit() { text_layout_cache_rotate() }
    found = text_layout_cache_find(&c.old, hash, mode, font_id, data_len, units, glyphs, slot, kind, custom_index, quarters, text, chosen)
    if found == null { return null }
    var line = found.at as ptr<text_layout_cache_entry_t>
    found.at = null
    return text_layout_cache_keep(hash, line)
}

// Keeps a line that text_layout_cache_lookup did not find, and frees `layout`: what is returned takes its place.
fn text_layout_cache_insert(u64 hash, int mode, u64 font_id, int data_len, int units, int glyphs, int slot, int kind, int custom_index, u32 quarters, string text, text_pipeline_layout_t layout):text_pipeline_layout_t {
    return text_layout_cache_insert_chosen(hash, mode, font_id, data_len, units, glyphs, slot, kind, custom_index, quarters, text, layout, 0)
}

fn text_layout_cache_insert_chosen(u64 hash, int mode, u64 font_id, int data_len, int units, int glyphs, int slot, int kind, int custom_index, u32 quarters, string text, text_pipeline_layout_t layout, u64 chosen):text_pipeline_layout_t {
    var entry = text_layout_cache_entry_t{mode: mode, font_id: font_id, data_len: data_len, units: units, glyphs: glyphs, slot: slot, kind: kind, custom_index: custom_index, quarters: quarters, text_len: text.len(), text: text.ref(), chosen: chosen, layout: layout}
    var line = text_layout_cache_add(hash, &entry)
    layout.line.glyphs.deinit()
    layout.line.clusters.deinit()
    return line.layout
}

// Keeps a copy of the line `entry`, which is another one from here on.
fn text_layout_cache_add(u64 hash, ptr<text_layout_cache_entry_t> entry):ptr<text_layout_cache_entry_t> {
    entry.layout.line.id = shaped_line_id()
    return text_layout_cache_keep(hash, entry)
}

fn text_system_font_id(ptr<font_system_t> system, int kind, int custom_index):u64 {
    var h = 1469598103934665603 as u64
    h = text_cache_mix(h, system.slots.len() as u64)
    h = text_cache_mix(h, system.families.len() as u64)
    // Faces change only where the revision does; derived weights add slots.
    if system.revision != 0 {
        h = text_cache_mix(h, system.revision)
    } else {
        for i in 0..system.slots.len() {
            var slot = system.slots[i]
            if !slot.has_loaded { continue }
            h = text_cache_mix(h, i as u64)
            h = text_cache_mix(h, slot.sfnt.data as u64)
        }
    }
    h = text_cache_mix(h, kind as u64)
    h = text_cache_mix(h, custom_index as u64)
    h = text_cache_mix(h, system.primary_slot_ref(kind, custom_index) as u64)
    return h
}

fn text_system_cache_hash_dir(u64 font_id, u32 quarters, int dir_override, string text):u64 {
    var h = text_cache_mix(font_id, 2)
    h = text_cache_mix(h, quarters as u64)
    if dir_override >= 0 { h = text_cache_mix(h, (dir_override + 17) as u64) }
    h = text_cache_hash_string(h, text)
    return h
}

// The hash of the line of the text that hashes to `text_hash` in the fonts `font_id`.
fn text_system_cache_hash(u64 font_id, u32 quarters, int step, int style, int dir_override, u64 text_hash):u64 {
    var h = text_cache_mix(font_id, 2)
    h = text_cache_mix(h, quarters as u64)
    h = text_cache_mix(h, (step + 64) as u64)
    h = text_cache_mix(h, style as u64)
    h = text_cache_mix(h, (dir_override + 17) as u64)
    return text_cache_mix(h ^ (h >> 32), text_hash)
}

// The weight step is kept in the entry's `units`, 0 for regular. The rest of the style (text_system_style_code: slant and
// letter spacing) is kept in the entry's `glyphs`, 0 for upright text without spacing: FontStyle is part of the line's
// key.
fn text_system_cache_find(ptr<font_system_t> system, u64 font_id, int kind, int custom_index, int step, int style, u32 quarters, int dir_override, string text, u64 text_hash):ptr<text_layout_cache_entry_t> {
    var h = text_system_cache_hash(font_id, quarters, step, style, dir_override, text_hash)
    return text_layout_cache_lookup(h, 2, font_id, system.slots.len(), step, style, dir_override, kind, custom_index, quarters, text)
}

// Lays out a line that text_system_cache_find did not find, and keeps it.
fn text_system_cache_make(ptr<font_system_t> system, u64 font_id_before, font_t font, int step, int style, u32 quarters, int dir_override, string text, u64 text_hash):text_pipeline_layout_t {
    g_text_layout_cache_misses += 1
    var font_id = font_id_before
    var slots = system.slots.len()
    var kind = font.kind
    var custom_index = font.custom_index
    var spacing = finite_spacing(font.letter_spacing)
    var out = text_pipeline_layout_t{}
    var known = spacing == (0.0 as f32) && !font.tabular_nums && (dir_override < 0 || dir_override == TEXT_DIRECTION_LTR) && text_known_line(system, font_id, kind, custom_index, step, font.italic, font.size, text, &out)
    if !known {
        out = text_system_layout_style(system, kind, custom_index, step, font.italic, font.tabular_nums, spacing, font.size, text, true, true, true, dir_override)
        if out.status != 1 { return out }
    }
    if system.native {
        out.line.track(system, text, out.size)
        out.width = out.line.width
    }
    // Faces may have been opened for it.
    if system.slots.len() != slots { font_id = text_system_font_id(system, kind, custom_index) }
    var h = text_system_cache_hash(font_id, quarters, step, style, dir_override, text_hash)
    var entry = text_layout_cache_entry_t{mode: 2, font_id: font_id, data_len: system.slots.len(), units: step, glyphs: style, slot: dir_override, kind: kind, custom_index: custom_index, quarters: quarters, text_len: text.len(), text: text.ref(), layout: out}
    var line = text_layout_cache_add(h, &entry)
    if !known {
        out.line.glyphs.deinit()
        out.line.clusters.deinit()
    }
    return line.layout
}

pub fn text_layout_cache_hits_total():int { return g_text_layout_cache_hits }

pub fn text_layout_cache_misses_total():int { return g_text_layout_cache_misses }

pub fn text_layout_cache_entries():int { return g_text_layout_cache.lines.count }

pub fn text_layout_cache_clears_total():int { return g_text_layout_cache_clears }

pub fn text_layout_cache_clear():void {
    g_text_layout_cache.retired.free()
    g_text_layout_cache.old.free()
    g_text_layout_cache.lines.free()
    g_text_layout_cache_hits = 0
    g_text_layout_cache_misses = 0
}

pub fn text_pipeline_layout_empty():text_pipeline_layout_t {
    return text_pipeline_layout_t{status: 0, line: shaped_line_new(TEXT_DIRECTION_LTR)}
}

// The kind of blank (SQUEEZE_BLANK_*) of a glyph, by face revision, slot and glyph.
glyph_numbers_t g_text_blanks = glyph_numbers_t{}
bool g_text_blanks_ready = false

// squeeze.rs GlyphCache::blank: which half of `glyph` of `slot` is blank, from its ink extent.
pub fn text_system_blank(ptr<font_system_t> system, u8 slot, u16 glyph):int {
    if !g_text_blanks_ready {
        g_text_blanks.clear()
        g_text_blanks_ready = true
    }
    var key = ((system.revision & (0xffffff as u64)) << 40) | ((slot as u64) << 32) | (1 as u64 << 16) | (glyph as u64)
    var (ok, known) = g_text_blanks.lookup(key)
    if ok { return known }
    var found = SQUEEZE_BLANK_NEITHER
    var sid = slot as int
    if sid >= 0 && sid < system.slots.len() && system.slots[sid].has_loaded {
        var sfnt = system.slots[sid].sfnt
        if system.slots[sid].system != null {
            var ink = system_outline_ink_x(system.slots[sid].system, glyph)
            if ink.ok && sfnt.units_per_em > 0 {
                var advance = font_var_advance(sfnt, glyph, system.slots[sid].coords) / (sfnt.units_per_em as f32)
                found = squeeze_blank_of(ink.left, ink.right, advance)
            }
        } else {
            var outline = system.outline_for_glyph(slot, glyph, 0.0 as f32)
            if outline.ok {
                var b = outline_ink_x_bounds(outline.value)
                if b[1] > b[0] { found = squeeze_blank_of(b[0], b[1], outline.value.advance) }
                outline.value.outline.deinit()
            }
        }
    }
    g_text_blanks.store(key, found)
    return found
}

// Squeeze between two marks (squeeze.rs GlyphCache::trim): both have to be of full width.
fn text_squeeze_trim(ptr<font_system_t> system, f32 size, glyph_mark_option_t a, glyph_mark_option_t b):squeeze_trim_option_t {
    if !a.ok || !b.ok || a.value.width < size * 0.9 || b.value.width < size * 0.9 { return squeeze_trim_option_t{} }
    return squeeze_trim(size, a.value.width, b.value.width, text_system_blank(system, a.value.slot, a.value.glyph), text_system_blank(system, b.value.slot, b.value.glyph))
}

// line.rs Placement: a line is squeezed as it is laid out, with the blank half of each mark judged from its outline in
// the font (squeeze.rs GlyphCache::blank), so that measuring, carets and drawing agree.
//   - trim.first (the first mark has a right blank): the previous cluster shrinks, and the current and all after it move left;
//   - otherwise (the second mark's left blank): the caret boundary and the current cluster's x stay, while its glyphs and
//     everything after move left, and it shrinks.
// Clusters of more than one glyph stay as they are.
fn text_system_squeeze(ptr<font_system_t> system, ptr<text_pipeline_layout_t> layout, f32 size) {
    if (*layout).status != 1 { return }
    var line = (*layout).line
    var n = line.clusters.len()
    if n < 2 { return }
    // Fast path: squeeze candidates are full-width punctuation only. Almost
    // all text (Latin/Arabic/Hebrew UI strings) has none, so return without
    // allocating the per-cluster width array.
    var has_candidate = false
    for var si = 0; si < n; si += 1 {
        var sc = line.clusters[si]
        var sg0 = sc.glyph as int
        var sg1 = line.glyphs.len()
        if si + 1 < n { sg1 = line.clusters[si + 1].glyph as int }
        if sg1 - sg0 == 1 && !sc.rtl {
            var sgl = line.glyphs[sg0]
            if squeeze_candidate(sgl.base) {
                has_candidate = true
                break
            }
        }
    }
    if !has_candidate { return }
    var orig = vec<f32>.alloc(&ac.heap, 0.0 as f32, n)
    for var i = 0; i < n; i += 1 {
        orig[i] = line.clusters[i].w
    }
    var delta = 0.0 as f32
    var prev_ok = false
    var prev_mark = glyph_mark_option_t{}
    for var i = 0; i < n; i += 1 {
        var c = line.clusters[i]
        var g0 = c.glyph as int
        var g1 = line.glyphs.len()
        if i + 1 < n { g1 = line.clusters[i + 1].glyph as int }
        var old_pen = c.pen
        var cur_x = c.x + delta
        var cur_pen = c.pen + delta
        var cur_w = orig[i]
        if prev_ok && i > 0 && !c.rtl {
            if g1 - g0 == 1 {
                var gl = line.glyphs[g0]
                var cur_mark = glyph_mark_for(gl.slot, gl.id, orig[i], gl.base)
                if cur_mark.ok {
                    var trim = text_squeeze_trim(system, size, prev_mark, cur_mark)
                    if trim.ok {
                        var tw = trim.value.width
                        if trim.value.first {
                            var pi = i - 1
                            var pc = line.clusters[pi]
                            pc.w = pc.w - tw
                            line.clusters[pi] = pc
                            delta = delta - tw
                            cur_x = cur_x - tw
                            cur_pen = cur_pen - tw
                        } else {
                            delta = delta - tw
                            cur_pen = cur_pen - tw
                            cur_w = orig[i] - tw
                        }
                    }
                }
            }
        }
        c.x = cur_x
        c.pen = cur_pen
        c.w = cur_w
        line.clusters[i] = c
        var pen_shift = cur_pen - old_pen
        for var gi = g0; gi < g1; gi += 1 {
            var glyph = line.glyphs[gi]
            glyph.x = glyph.x + pen_shift
            line.glyphs[gi] = glyph
        }
        prev_ok = false
        if g1 - g0 == 1 && !c.rtl {
            var only = line.glyphs[g0]
            prev_mark = glyph_mark_for(only.slot, only.id, orig[i], only.base)
            prev_ok = prev_mark.ok
        }
    }
    orig.deinit()
    line.width = line.width + delta
    (*layout).line = line
    (*layout).width = line.width
}

// ---------------------------------------------------------------------------
// Measurement result for Ui (width/ascent/descent + LineBox metrics)
// ---------------------------------------------------------------------------
// `metrics` are the font's at the requested size, `width` is that of the line at the size in quarter pixels. `line_height` is ascent + descent. status==1 valid.
pub type text_pipeline_measure_t = struct {
    int status
    f32 width
    f32 ascent
    f32 descent
    f32 line_height
    text_metrics_t metrics
}

// FontSystem shaping-enabled layout (line.rs shape_line). Resolves each
// scalar through glyph_for (fallback slots), groups base+combining marks into
// logical clusters, splits each bidi run (text_bidi_line_runs) into pieces by
// slot and script (unicode::script, shared scripts inherited from same-slot
// neighbours in the run), then shapes the pieces of the runs in visual order,
// reversed in right-to-left runs, with Shaper::shape (ot_run.x, the harfrust
// engine).
// Output infos/positions are scaled from 64ths of font units. Missing
// scalars keep glyph 0 and hmtx notdef advance while being counted in
// `missing`. If shaping fails for a run, glyphs fall back to hmtx advances.
// Clusters and glyphs of a system layout as pass 2 produces them, in visual
// order: each cluster's bytes and the direction of its bidi run.
type text_system_out_t = struct {
    vec<int> c_start
    vec<int> c_end
    vec<bool> c_rtl
    vec<u8> c_slot
    vec<u8> c_widen
    vec<int> c_gstart
    vec<u16> g_id
    vec<f32> g_dx
    vec<f32> g_dy
    vec<f32> g_adv
}

// The working vectors of text_system_layout_style, kept from one call to the
// next (emptied, not freed), so a layout allocates only the line it returns.
// A nested call while they are in use takes fresh ones (`busy`).
type text_layout_scratch_t = struct {
    bool ready
    bool busy
    vec<int> c_start
    vec<int> c_end
    vec<u8> c_slot
    vec<u32> c_script
    vec<int> c_gstart
    vec<int> c_widen
    vec<shaper_glyph_info_t> input
    vec<int> run_starts
    vec<int> c_run
    vec<bool> c_follow
    vec<int> piece_at
    vec<shaper_glyph_info_t> infos
    text_system_out_t outs
}

text_layout_scratch_t g_text_layout_scratch = text_layout_scratch_t{}

// Whether the scratch was free and is now taken.
fn text_layout_scratch_take():bool {
    var s = &g_text_layout_scratch
    if s.busy { return false }
    if !s.ready {
        s.c_start = vec<int>.alloc(&ac.heap, 0, 0)
        s.c_end = vec<int>.alloc(&ac.heap, 0, 0)
        s.c_slot = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
        s.c_script = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
        s.c_gstart = vec<int>.alloc(&ac.heap, 0, 0)
        s.c_widen = vec<int>.alloc(&ac.heap, 0, 0)
        s.input = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
        s.run_starts = vec<int>.alloc(&ac.heap, 0, 0)
        s.c_run = vec<int>.alloc(&ac.heap, 0, 0)
        s.c_follow = vec<bool>.alloc(&ac.heap, false, 0)
        s.piece_at = vec<int>.alloc(&ac.heap, 0, 0)
        s.infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
        s.outs = text_system_out_new()
        s.ready = true
    }
    s.busy = true
    return true
}

// `kept` emptied when the scratch is taken, else a new vector.
fn text_layout_take<T>(bool shared, ptr<vec<T>> kept, T zero):vec<T> {
    if shared {
        var header = kept as anyptr as ptr<vec_t>
        header.length = 0
        return *kept
    }
    return vec<T>.alloc(&ac.heap, zero, 0)
}

fn text_layout_outs(bool shared):text_system_out_t {
    if !shared { return text_system_out_new() }
    var o = &g_text_layout_scratch.outs
    return text_system_out_t{
        c_start: text_layout_take(true, &o.c_start, 0),
        c_end: text_layout_take(true, &o.c_end, 0),
        c_rtl: text_layout_take(true, &o.c_rtl, false),
        c_slot: text_layout_take(true, &o.c_slot, 0 as u8),
        c_widen: text_layout_take(true, &o.c_widen, 0 as u8),
        c_gstart: text_layout_take(true, &o.c_gstart, 0),
        g_id: text_layout_take(true, &o.g_id, 0 as u16),
        g_dx: text_layout_take(true, &o.g_dx, 0.0 as f32),
        g_dy: text_layout_take(true, &o.g_dy, 0.0 as f32),
        g_adv: text_layout_take(true, &o.g_adv, 0.0 as f32),
    }
}

fn text_system_out_new():text_system_out_t {
    return text_system_out_t{
        c_start: vec<int>.alloc(&ac.heap, 0, 0),
        c_end: vec<int>.alloc(&ac.heap, 0, 0),
        c_rtl: vec<bool>.alloc(&ac.heap, false, 0),
        c_slot: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        c_widen: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
        c_gstart: vec<int>.alloc(&ac.heap, 0, 0),
        g_id: vec<u16>.alloc(&ac.heap, 0 as u16, 0),
        g_dx: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        g_dy: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        g_adv: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
    }
}

// line.rs needs_line, for text laid out without letter spacing or tabular
// digits: an LTR text without letters, complex scripts or tabs is measured
// and drawn character by character.
fn text_system_plain(string text, int dir_override):bool {
    var dir = dir_override
    if dir < 0 { dir = TEXT_DIRECTION_LTR }
    return !text_needs_line(text, font_style_t{tabular: g_text_tabular}, dir)
}

// Face::advance: `glyph`'s advance in `slot` at the face's optical size for
// `size` logical pixels, unrounded (font units times size over the em).
pub fn text_system_char_advance(ptr<font_system_t> system, u8 slot, u16 glyph, f32 size):f32 {
    var sid = slot as int
    if sid >= system.slots.len() || !system.slots[sid].has_loaded { return 0.0 as f32 }
    if system.slots[sid].sfnt.units_per_em <= 0 { return 0.0 as f32 }
    // Cached per (slot, glyph, size).
    if system.advances.len() == 0 { return text_system_char_advance_of(system, slot, glyph, size) }
    var cache = &system.advances[0]
    var key = ((f32_bits(size) as u64) << 24) | ((glyph as u64) << 8) | (slot as u64) | (1 as u64 << 63)
    var at = cache.find(key)
    if at >= 0 { return cache.values[at] }
    var advance = text_system_char_advance_of(system, slot, glyph, size)
    cache.store(key, advance)
    return advance
}

fn text_system_char_advance_of(ptr<font_system_t> system, u8 slot, u16 glyph, f32 size):f32 {
    var sfnt = system.slots[slot as int].sfnt
    sfnt.layout = &system.slots[slot as int].layout
    var coords = system.coords_at(slot, system.optical_at(slot, size))
    return font_var_advance(sfnt, glyph, coords) * size / (sfnt.units_per_em as f32)
}

// glyphs.rs lookup_styled(.., '0').advance: the advance of `0` at the weight
// `step`, widened as the weight needs.
fn text_system_digit(ptr<font_system_t> system, int kind, int custom_index, int step, f32 size):f32 {
    var got = (*system).glyph_for(kind, custom_index, false, false, 48)
    var slot = got.slot
    var glyph = got.glyph
    var widen = 0 as u8
    if step != 0 && glyph != 0 && !system.is_emoji_slot(slot) {
        var own = system.weighted(slot, step)
        var other = 0 as u16
        if own >= 0 { other = font_sfnt_glyph(system.slots[own].sfnt, 48) }
        if other != 0 {
            slot = own as u8
            glyph = other
        } else if step > 0 {
            widen = step as u8
        }
    }
    var advance = text_system_char_advance(system, slot, glyph, size)
    if widen > 0 { advance += size * glyph_widening(widen) }
    return advance
}

// line.rs words: a word ends at a space or tab, which is a word of its own.
fn text_system_word_break(int c):bool {
    return c == 32 || c == 9
}

// The first of the `n` ascending `values` not below `x`.
fn text_lower_bound(vec<int> values, int n, int x):int {
    var lo = 0
    var hi = n
    for lo < hi {
        var mid = lo + (hi - lo) / 2
        if values[mid] < x {
            lo = mid + 1
        } else {
            hi = mid
        }
    }
    return lo
}

// line.rs needs_shaping for bytes `start..end` of `text`, digits too when tabular.
fn text_range_needs_shaping(string text, int start, int end):bool {
    var i = start
    for i < end && i < text.len() {
        var cp = text_utf8_at(text, i)
        var c = cp[0]
        if text_line_ascii_alpha(c) || c == 9 { return true }
        if g_text_tabular && c >= 48 && c <= 57 { return true }
        if c >= 0x80 && text_line_complex_char(c) { return true }
        i = cp[1]
    }
    return false
}

// unicode::attaches (marks and format characters, which shaping joins to the
// character before) in non-ASCII bytes `start..end` of `text`.
fn text_range_attaches(string text, int start, int end):bool {
    var i = start
    for i < end && i < text.len() {
        var cp = text_utf8_at(text, i)
        if text_char_attaches(cp[0]) { return true }
        i = cp[1]
    }
    return false
}

// unicode::attaches: general category Mn, Me, Mc or Cf.
fn text_char_attaches(int c):bool {
    if c < 0xad { return false }
    var gc = ot_gc(c)
    return gc == OT_GC_MN || gc == OT_GC_ME || gc == OT_GC_MC || gc == OT_GC_CF
}

// unicode::is_complex
fn text_script_is_complex(u32 script):bool { return ot_script_is_complex(script) }

// The alphabets code is written in, and text shared between scripts.
fn text_script_is_literal(u32 script):bool {
    return script == (OT_SCRIPT_LATIN as u32) || script == (OT_SCRIPT_GREEK as u32) || script == (OT_SCRIPT_CYRILLIC as u32) || script == (0 as u32) || ot_script_is_shared(script)
}

// hb-unicode is_default_ignorable: characters shaping hides (U+115F, U+1160,
// U+3164, U+FFA0 and U+1BCA0..1BCA3 excepted, as HarfBuzz does).
pub fn text_char_default_ignorable(int c):bool {
    if c < 0xad { return false }
    if c == 0xad || c == 0x34f || c == 0x61c || c == 0xfeff { return true }
    if (c >= 0x17b4 && c <= 0x17b5) || (c >= 0x180b && c <= 0x180f) { return true }
    if (c >= 0x200b && c <= 0x200f) || (c >= 0x202a && c <= 0x202e) || (c >= 0x2060 && c <= 0x206f) { return true }
    if (c >= 0xfe00 && c <= 0xfe0f) || (c >= 0xfff0 && c <= 0xfff8) { return true }
    return (c >= 0x1d173 && c <= 0x1d17a) || (c >= 0xe0000 && c <= 0xe0fff)
}

// Whether HarfBuzz joins `c` to the cluster before (hb_set_unicode_props
// continuations: marks, ZWJ, halfwidth sound marks and tags); other format
// characters such as bidi controls are clusters of their own.
fn text_char_continues(int c):bool {
    if text_pipeline_is_mark(c) { return true }
    return c == 0x200d || (c >= 0xff9e && c <= 0xff9f) || (c >= 0xe0020 && c <= 0xe007f)
}

// line.rs shape_clusters: shapes `infos` (one piece or word, logical order,
// ending at byte `end`) in `slot` at its optical size for `size` with
// Shaper::shape in direction `rtl`, and appends its clusters from left to
// right, each ending where the next in the text starts. A character the
// pieces joined to the cluster before keeps its own byte offset for the
// shaper, as push_str gives it. Without a shaping result, one cluster per
// input cluster with the font's advances.
fn text_system_shape_append(ptr<font_system_t> system, ptr<text_system_out_t> out, u8 slot, f32 size, u8 widen, vec<shaper_glyph_info_t> infos, int end, bool rtl, bool ligatures, bool kerning, bool marks, u32 script):void {
    var optical = system.optical_at(slot, size)
    text_system_shape_append_at(system, out, slot, optical, text_system_slot_scale(system, slot, size), widen, infos, end, rtl, ligatures, kerning, marks, script)
}

// shape_clusters' scale: `size` over the units per em, 1 at size 0 (font units).
fn text_system_slot_scale(ptr<font_system_t> system, u8 slot, f32 size):f32 {
    var sid = slot as int
    if size == (0.0 as f32) || sid >= system.slots.len() || !system.slots[sid].has_loaded { return 1.0 as f32 }
    var upem = system.slots[sid].sfnt.units_per_em
    if upem <= 0 { return 1.0 as f32 }
    return size / (upem as f32)
}

// What text_system_shape_append_at works in, kept from one word to the next.
type text_shape_scratch_t = struct {
    bool ready
    vec<int> cps
    vec<u32> clusters
    vec<shaper_glyph_info_t> infos
    vec<shaper_glyph_position_t> positions
    vec<f32> dx
    vec<f32> dy
    vec<f32> adv
    vec<int> starts
}

text_shape_scratch_t g_text_shape = text_shape_scratch_t{}

fn text_shape_scratch():ptr<text_shape_scratch_t> {
    var s = &g_text_shape
    if !s.ready {
        s.cps = vec<int>.alloc(&ac.heap, 0, 0)
        s.clusters = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
        s.infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
        s.positions = vec<shaper_glyph_position_t>.alloc(&ac.heap, shaper_glyph_position_t{}, 0)
        s.dx = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        s.dy = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        s.adv = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        s.starts = vec<int>.alloc(&ac.heap, 0, 0)
        s.ready = true
    }
    return s
}

fn text_shape_scratch_t.empty(*self):void {
    (&self.cps as anyptr as ptr<vec_t>).length = 0
    (&self.clusters as anyptr as ptr<vec_t>).length = 0
    (&self.infos as anyptr as ptr<vec_t>).length = 0
    (&self.positions as anyptr as ptr<vec_t>).length = 0
    (&self.dx as anyptr as ptr<vec_t>).length = 0
    (&self.dy as anyptr as ptr<vec_t>).length = 0
    (&self.adv as anyptr as ptr<vec_t>).length = 0
    (&self.starts as anyptr as ptr<vec_t>).length = 0
}

// text_system_shape_append at the optical size `optical`, positions times `scale`.
fn text_system_shape_append_at(ptr<font_system_t> system, ptr<text_system_out_t> out, u8 slot, i16 optical, f32 scale, u8 widen, vec<shaper_glyph_info_t> infos, int end, bool rtl, bool ligatures, bool kerning, bool marks, u32 script):void {
    var n = infos.len()
    if n == 0 { return }
    var sid = slot as int
    var sfnt = font_sfnt_t{}
    var loaded = sid < system.slots.len() && system.slots[sid].has_loaded
    if loaded { sfnt = system.slots[sid].sfnt }
    var s = text_shape_scratch()
    s.empty()
    for var k = 0; k < n; k += 1 {
        s.cps.push(infos[k].codepoint)
        s.clusters.push(infos[k].cluster)
        if k > 0 && infos[k].cluster == infos[k - 1].cluster { s.clusters[k] = s.clusters[k - 1] + (text_utf8_len(infos[k - 1].codepoint) as u32) }
    }
    var settings = shaper_settings_t{slot: slot, optical: optical, script: script as int, rtl: rtl, ligatures: ligatures, tabular: g_text_tabular, kerning: kerning, features: g_text_features}
    if (*system).shape_text_into(settings, s.cps, s.clusters, &s.infos, &s.positions) {
        var pos_factor = scale / (64.0 as f32)
        for var oi = 0; oi < s.infos.len(); oi += 1 {
            var pos = s.positions[oi]
            s.dx.push((pos.x_offset as f32) * pos_factor)
            s.dy.push((pos.y_offset as f32) * pos_factor)
            s.adv.push((pos.advance as f32) * pos_factor)
        }
    } else if loaded {
        var coords = system.coords_at(slot, optical)
        for var fi = 0; fi < n; fi += 1 {
            var at = fi
            if rtl { at = n - 1 - fi }
            s.infos.push(infos[at])
            s.dx.push(0.0 as f32)
            s.dy.push(0.0 as f32)
            s.adv.push(font_var_advance(sfnt, infos[at].id, coords) * scale)
        }
    }
    // Clusters of adjacent glyphs; one ends where the next in the text starts:
    // to the left right to left, the last at `end`.
    var on = s.infos.len()
    for var gi = 0; gi < on; gi += 1 {
        var last = s.starts.len() - 1
        if last < 0 || s.infos[s.starts[last]].cluster != s.infos[gi].cluster { s.starts.push(gi) }
    }
    var cn = s.starts.len()
    for var c = 0; c < cn; c += 1 {
        var cstart = s.infos[s.starts[c]].cluster as int
        var cend = end
        if rtl {
            if c > 0 { cend = s.infos[s.starts[c - 1]].cluster as int }
        } else if c + 1 < cn {
            cend = s.infos[s.starts[c + 1]].cluster as int
        }
        out.c_start.push(cstart)
        out.c_end.push(cend)
        out.c_rtl.push(rtl)
        out.c_slot.push(slot)
        out.c_widen.push(widen)
        out.c_gstart.push(out.g_id.len())
        var gend = on
        if c + 1 < cn { gend = s.starts[c + 1] }
        for var g = s.starts[c]; g < gend; g += 1 {
            out.g_id.push(s.infos[g].id)
            out.g_dx.push(s.dx[g])
            out.g_dy.push(s.dy[g])
            out.g_adv.push(s.adv[g])
        }
    }
}

// line.rs WordCache: the shape of a left-to-right word, kept so that a word met again, such as each
// Han character of every line, is not shaped again. An entry is keyed by the fonts (font_id, as the
// layout cache is), the slot, size, widening, features and script, and the word's characters and
// glyphs with their clusters taken from the word's start; it holds what text_system_shape_append
// appends for the word, clusters again from the word's start.
type text_word_cluster_t = struct {
    u16 start
    u16 end
    u16 glyphs
}

type text_word_glyph_t = struct {
    u16 id
    f32 dx
    f32 dy
    f32 adv
}

// What tells the word: its characters with the font's glyphs for them.
type text_word_char_t = struct {
    u32 codepoint
    u16 id
    u16 cluster
}

// Its glyphs, characters and clusters come right after it.
type text_word_entry_t = struct {
    u64 font_id
    u32 optical_key
    u32 script
    u8 slot
    u8 flags
    u16 end
    u16 glyphs
    u16 chars
    u16 clusters
}

// cache.rs Generations, as line.rs WordCache uses them: words go into the new generation, which rotates to old at a
// frame start once it holds more than text_word_cache_bytes(), or at once past four times that; a word found in
// the old one moves back.
type text_word_cache_t = struct {
    text_kept_t words
    text_kept_t old
    // The bytes of the words in the new generation.
    int bytes
}

text_word_cache_t g_text_word_cache = text_word_cache_t{}
int g_text_word_cache_hits = 0
// Goes up when words may have been freed: a word found before holds no longer (text_known.x).
u32 g_text_word_cache_era = 1
// Frames begun by the program.
int g_text_frames = 0

// line.rs MAX_CACHED_WORD_BYTES: longer words are shaped each time.
const TEXT_WORD_MAX_BYTES = 256
// A font may make many of each character; the counts have 16 bits.
const TEXT_WORD_MAX_GLYPHS = 65535

fn text_word_entry_t.glyph(*self, int i):ptr<text_word_glyph_t> {
    return (self as anyptr as int + @sizeof(text_word_entry_t) + i * @sizeof(text_word_glyph_t)) as anyptr as ptr<text_word_glyph_t>
}

fn text_word_entry_t.char_at(*self, int i):ptr<text_word_char_t> {
    return (self.glyph(self.glyphs as int) as anyptr as int + i * @sizeof(text_word_char_t)) as anyptr as ptr<text_word_char_t>
}

fn text_word_entry_t.cluster(*self, int i):ptr<text_word_cluster_t> {
    return (self.char_at(self.chars as int) as anyptr as int + i * @sizeof(text_word_cluster_t)) as anyptr as ptr<text_word_cluster_t>
}

pub fn text_word_cache_clear():void {
    g_text_word_cache_era += 1
    g_text_word_cache.words.free()
    g_text_word_cache.old.free()
    g_text_word_cache.bytes = 0
}

// Generations::swap: the new generation becomes the old one, whose words are dropped.
pub fn text_word_cache_rotate():void {
    g_text_word_cache_era += 1
    g_text_word_cache.old.free()
    g_text_word_cache.old = g_text_word_cache.words
    g_text_word_cache.words = text_kept_t{}
    g_text_word_cache.bytes = 0
}

// Generations::new_frame: rotates once the new generation holds more than text_word_cache_bytes().
pub fn text_word_cache_new_frame():void {
    g_text_frames += 1
    if g_text_word_cache.bytes > text_word_cache_bytes() { text_word_cache_rotate() }
}

// Bytes counted in the new generation.
pub fn text_word_cache_used():int { return g_text_word_cache.bytes }
// The words kept in both generations (line.rs WordCache, Generations::len).
pub fn text_word_cache_words():int { return g_text_word_cache.words.count + g_text_word_cache.old.count }

pub fn text_word_cache_hits_total():int { return g_text_word_cache_hits }

// Room in the new generation for a word like `head`, whose parts the caller writes.
fn text_word_cache_room(u64 hash, ptr<text_word_entry_t> head):ptr<text_word_entry_t> {
    var c = &g_text_word_cache
    var bytes = head.cluster(head.clusters as int) as anyptr as int - (head as anyptr as int)
    var e = c.words.room(bytes) as ptr<text_word_entry_t>
    *e = *head
    c.words.put(hash, e as anyptr)
    c.bytes += bytes
    return e
}

// The word at `p` of the old generation, moved back to the new one.
fn text_word_cache_back(u64 hash, ptr<text_kept_place_t> p):ptr<text_word_entry_t> {
    var from = p.at as ptr<text_word_entry_t>
    p.at = null
    var e = text_word_cache_room(hash, from)
    libc.memcpy(e as anyptr, from as anyptr, (from.cluster(from.clusters as int) as anyptr as int - (from as anyptr as int)) as u64)
    return e
}

// The place of the word in a generation, null for none.
fn text_word_find(ptr<text_kept_t> words, u64 hash, u64 font_id, u8 slot, u32 optical_key, u8 flags, u32 script, int end, vec<shaper_glyph_info_t> infos, int from, int to, u32 base):ptr<text_kept_place_t> {
    var p = words.find(hash, null)
    for p != null {
        if text_word_entry_matches(p.at as ptr<text_word_entry_t>, font_id, slot, optical_key, flags, script, end, infos, from, to, base) { return p }
        p = words.find(hash, p)
    }
    return null
}

// Generations::get_or_insert_with finding a word: past the hard limit the generations rotate first; a word of the
// old generation moves back to the new one. Null for none.
fn text_word_cache_lookup(u64 hash, u64 font_id, u8 slot, u32 optical_key, u8 flags, u32 script, int end, vec<shaper_glyph_info_t> infos, int from, int to, u32 base):ptr<text_word_entry_t> {
    var c = &g_text_word_cache
    if c.bytes > text_word_cache_bytes() * 4 { text_word_cache_rotate() }
    var p = text_word_find(&c.words, hash, font_id, slot, optical_key, flags, script, end, infos, from, to, base)
    if p != null { return p.at as ptr<text_word_entry_t> }
    p = text_word_find(&c.old, hash, font_id, slot, optical_key, flags, script, end, infos, from, to, base)
    if p == null { return null }
    return text_word_cache_back(hash, p)
}

fn text_word_cache_hash(u64 font_id, u8 slot, u32 optical_key, u8 flags, u32 script, int end, vec<shaper_glyph_info_t> infos, int from, int to, u32 base):u64 {
    var h = text_cache_mix(font_id, slot as u64)
    h = text_cache_mix(h, optical_key as u64)
    h = text_cache_mix(h, flags as u64)
    h = text_cache_mix(h, script as u64)
    h = text_cache_mix(h, end as u64)
    for var i = from; i < to; i += 1 {
        h = text_cache_mix(h, infos[i].codepoint as u64)
        h = text_cache_mix(h, ((infos[i].id as u64) << 32) | ((infos[i].cluster - base) as u64))
    }
    return h
}

fn text_word_entry_matches(ptr<text_word_entry_t> e, u64 font_id, u8 slot, u32 optical_key, u8 flags, u32 script, int end, vec<shaper_glyph_info_t> infos, int from, int to, u32 base):bool {
    if e.font_id != font_id || e.slot != slot || e.optical_key != optical_key || e.flags != flags || e.script != script || e.end as int != end { return false }
    if e.chars as int != to - from { return false }
    for var i = 0; i < to - from; i += 1 {
        var a = e.char_at(i)
        var b = &infos[from + i]
        if a.codepoint as int != b.codepoint || a.id != b.id || a.cluster as u32 != b.cluster - base { return false }
    }
    return true
}

// text_system_shape_append for the left-to-right word infos[from..to] ending at `end`, from the
// word cache when the word was shaped before.
fn text_system_shape_word(ptr<font_system_t> system, ptr<text_system_out_t> out, u64 font_id, u8 slot, f32 size, u8 widen, vec<shaper_glyph_info_t> infos, int from, int to, int end, bool ligatures, bool kerning, bool marks, u32 script):void {
    if to <= from { return }
    var base = infos[from].cluster
    var i = from + 1
    for i < to {
        if infos[i].cluster < base { base = infos[i].cluster }
        i += 1
    }
    var rel_end = end - (base as int)
    var cacheable = rel_end >= 0 && rel_end <= TEXT_WORD_MAX_BYTES
    var flags = 0 as u8
    if ligatures { flags = flags | (1 as u8) }
    if kerning { flags = flags | (2 as u8) }
    if marks { flags = flags | (4 as u8) }
    if g_text_tabular { flags = flags | (8 as u8) }
    // line.rs WordCache: words in font units, keyed by the Settings (the optical size, not the
    // size; widening is added where they are placed) and the text.
    var optical = system.optical_at(slot, size)
    var optical_key = (optical as u16) as u32
    var scale = text_system_slot_scale(system, slot, size)
    var hash = 0 as u64
    if cacheable {
        hash = text_word_cache_hash(font_id, slot, optical_key, flags, script, rel_end, infos, from, to, base)
        var e = text_word_cache_lookup(hash, font_id, slot, optical_key, flags, script, rel_end, infos, from, to, base)
        if e != null {
            g_text_word_cache_hits += 1
            var gi = 0
            for var c = 0; c < e.clusters as int; c += 1 {
                var cl = e.cluster(c)
                out.c_start.push(cl.start as int + (base as int))
                out.c_end.push(cl.end as int + (base as int))
                out.c_rtl.push(false)
                out.c_slot.push(slot)
                out.c_widen.push(widen)
                out.c_gstart.push(out.g_id.len())
                for var k = 0; k < cl.glyphs as int; k += 1 {
                    var g = e.glyph(gi)
                    out.g_id.push(g.id)
                    out.g_dx.push(g.dx * scale)
                    out.g_dy.push(g.dy * scale)
                    out.g_adv.push(g.adv * scale)
                    gi += 1
                }
            }
            return
        }
    }
    var c0 = out.c_start.len()
    var g0 = out.g_id.len()
    var words = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    i = from
    for i < to {
        words.push(infos[i])
        i += 1
    }
    text_system_shape_append_at(system, out, slot, optical, 1.0 as f32, widen, words, end, false, ligatures, kerning, marks, script)
    words.deinit()
    if cacheable && out.g_id.len() - g0 <= TEXT_WORD_MAX_GLYPHS { text_word_cache_store(out, hash, font_id, slot, optical_key, flags, script, rel_end, infos, from, to, base, c0, g0) }
    // Placed at the size.
    for var gk = g0; gk < out.g_id.len(); gk += 1 {
        out.g_dx[gk] = out.g_dx[gk] * scale
        out.g_dy[gk] = out.g_dy[gk] * scale
        out.g_adv[gk] = out.g_adv[gk] * scale
    }
}

// Keeps the word just appended to `out` (clusters from c0, glyphs from g0, in font units).
fn text_word_cache_store(ptr<text_system_out_t> out, u64 hash, u64 font_id, u8 slot, u32 optical_key, u8 flags, u32 script, int rel_end, vec<shaper_glyph_info_t> infos, int from, int to, u32 base, int c0, int g0):ptr<text_word_entry_t> {
    var cn = out.c_start.len()
    var gn = out.g_id.len()
    var head = text_word_entry_t{font_id: font_id, optical_key: optical_key, script: script, slot: slot, flags: flags, end: rel_end as u16, glyphs: (gn - g0) as u16, chars: (to - from) as u16, clusters: (cn - c0) as u16}
    var e = text_word_cache_room(hash, &head)
    for var i = from; i < to; i += 1 {
        var info = &infos[i]
        *e.char_at(i - from) = text_word_char_t{codepoint: info.codepoint as u32, id: info.id, cluster: (info.cluster - base) as u16}
    }
    for var c2 = c0; c2 < cn; c2 += 1 {
        var ge = gn
        if c2 + 1 < cn { ge = out.c_gstart[c2 + 1] }
        *e.cluster(c2 - c0) = text_word_cluster_t{start: (out.c_start[c2] - (base as int)) as u16, end: (out.c_end[c2] - (base as int)) as u16, glyphs: (ge - out.c_gstart[c2]) as u16}
    }
    for var g2 = g0; g2 < gn; g2 += 1 {
        *e.glyph(g2 - g0) = text_word_glyph_t{id: out.g_id[g2], dx: out.g_dx[g2], dy: out.g_dy[g2], adv: out.g_adv[g2]}
    }
    return e
}

// The OpenType features of the kind being laid out (line.rs shape: Fonts::feature_id(kind)), for
// text_system_shape_append.
vec<font_feature_t> g_text_features = []
// FontStyle::tabular of the text being laid out: digits shape with `tnum` (line.rs shape's
// Settings::tabular), which makes them shaped words (needs_shaping).
bool g_text_tabular = false

pub fn text_system_layout_style(ptr<font_system_t> system, int kind, int custom_index, int step, bool italic, bool tabular, f32 spacing, f32 size, string text, bool ligatures, bool kerning, bool marks, int dir_override):text_pipeline_layout_t {
    var features = g_text_features
    var was_tabular = g_text_tabular
    g_text_features = system.features_of(kind, custom_index)
    g_text_tabular = tabular
    var out = text_system_layout_features(system, kind, custom_index, step, italic, spacing, size, text, ligatures, kerning, marks, dir_override)
    g_text_features = features
    g_text_tabular = was_tabular
    return out
}

// line.rs Segment::Emoji: the script of a cluster that is an emoji sequence the emoji font
// composes ('Zsye'), shaped alone and placed whole; no text script takes it.
const TEXT_SEQUENCE_SCRIPT = 0x5a737965
// The widening a sequence's cluster carries between pass 2 and pass 3, which no weight reaches.
const TEXT_SEQUENCE_WIDEN = 255

// GlyphCache::sequences: units shaped by their emoji font, kept per set of opened faces.
type text_sequence_entry_t = struct {
    u64 hash
    string unit
    i16 optical
    bool ok
    shaped_glyphs_t value
}

vec<text_sequence_entry_t> g_text_sequences = []
vec<text_sequence_entry_t> g_text_sequences_old = []
bool g_text_sequences_ready = false
u64 g_text_sequences_revision = 0

fn text_sequences_free(ptr<vec<text_sequence_entry_t>> list):void {
    for var i = 0; i < list.len(); i += 1 {
        var e = &(*list)[i]
        e.unit.deinit()
        e.value.glyphs.deinit()
    }
    list.deinit()
}

fn text_sequences_reset():void {
    text_sequences_free(&g_text_sequences)
    text_sequences_free(&g_text_sequences_old)
    g_text_sequences = vec<text_sequence_entry_t>.alloc(&ac.heap, text_sequence_entry_t{}, 0)
    g_text_sequences_old = vec<text_sequence_entry_t>.alloc(&ac.heap, text_sequence_entry_t{}, 0)
    g_text_sequences_ready = true
}

fn text_sequences_find(ptr<vec<text_sequence_entry_t>> list, u64 hash, i16 optical, string unit):int {
    for var i = 0; i < list.len(); i += 1 {
        var e = &(*list)[i]
        if e.hash == hash && e.optical == optical && e.unit.len() == unit.len() && e.unit == unit { return i }
    }
    return -1
}

// glyphs.rs GlyphCache::shaped: the sequence `unit` shaped by its emoji font (emoji_face), in
// units of the font size, cached; false to draw it per character, when it has text
// presentation (emoji_presents_as_emoji), there is no emoji font or it lacks the first
// character. Without a composed glyph the result has several glyphs side by side.
pub fn font_system_t.sequence(*self, f32 size, string unit):(bool, shaped_glyphs_t) {
    var emoji = self.emoji_face(unit)
    var optical = 0 as i16
    if emoji[0] { optical = self.optical_at(emoji[1], size) }
    if !g_text_sequences_ready || g_text_sequences_revision != self.revision {
        text_sequences_reset()
        g_text_sequences_revision = self.revision
    }
    var hash = text_cache_hash_string(0x5a737965 as u64, unit)
    var at = text_sequences_find(&g_text_sequences, hash, optical, unit)
    if at >= 0 {
        var hit = &g_text_sequences[at]
        return (hit.ok, hit.value)
    }
    if g_text_sequences.len() >= glyph_sequence_entries() {
        text_sequences_free(&g_text_sequences_old)
        g_text_sequences_old = g_text_sequences
        g_text_sequences = vec<text_sequence_entry_t>.alloc(&ac.heap, text_sequence_entry_t{}, 0)
    }
    var entry = text_sequence_entry_t{hash: hash, optical: optical}
    var old = text_sequences_find(&g_text_sequences_old, hash, optical, unit)
    if old >= 0 {
        // It moves, with what it owns.
        entry = g_text_sequences_old[old]
        g_text_sequences_old[old] = text_sequence_entry_t{}
    } else {
        entry.unit = string.alloc(&ac.heap, unit.ref(), unit.len())
        if emoji_presents_as_emoji(unit) {
            var shaped = text_system_shape_sequence(self, unit, optical)
            entry.ok = shaped[0]
            entry.value = shaped[1]
        }
    }
    g_text_sequences.push(entry)
    return (entry.ok, entry.value)
}

// GlyphCache::shape: shapes `unit` with its emoji face at `optical`, in the common script
// with ligatures and kerning and none of the app's features.
fn text_system_shape_sequence(ptr<font_system_t> system, string unit, i16 optical):(bool, shaped_glyphs_t) {
    var none = shaped_glyphs_t{}
    var emoji = system.emoji_face(unit)
    if !emoji[0] || unit.len() == 0 { return (false, none) }
    var slot = emoji[1]
    var sfnt = system.slots[slot as int].sfnt
    if font_sfnt_glyph(sfnt, text_utf8_at(unit, 0)[0]) == 0 { return (false, none) }
    var keycap = false
    var selector = false
    var i = 0
    for i < unit.len() {
        var cp = text_utf8_at(unit, i)
        if cp[0] == CHAR_KEYCAP { keycap = true }
        if cp[0] == CHAR_VS16 { selector = true }
        i = cp[1]
    }
    // Keycap rules vary: some fonts reject the variation selector, others require it. Try
    // without, then with, and keep the result with fewer glyphs.
    var both = keycap && selector
    var glyphs = text_system_shape_unit(system, slot, optical, unit, both)
    if both && glyphs.len() > 1 {
        var full = text_system_shape_unit(system, slot, optical, unit, false)
        if full.len() > 0 && full.len() < glyphs.len() {
            glyphs.deinit()
            glyphs = full
        } else {
            full.deinit()
        }
    }
    if glyphs.len() == 0 { return (false, none) }
    return (true, shaped_glyphs_t{slot: slot, glyphs: glyphs})
}

// Shaper::shape of a sequence, VS16 left out when `bare`: the glyphs in units of the font size.
// Default ignorables left on their own are taken out (REMOVE_DEFAULT_IGNORABLES), and so are
// empty zero-width glyphs some fonts leave for selectors and joiners.
fn text_system_shape_unit(ptr<font_system_t> system, u8 slot, i16 optical, string unit, bool bare):vec<shaped_glyph_pos_t> {
    var out = vec<shaped_glyph_pos_t>.alloc(&ac.heap, shaped_glyph_pos_t{}, 0)
    var sfnt = system.slots[slot as int].sfnt
    if sfnt.units_per_em <= 0 { return out }
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    var i = 0
    for i < unit.len() {
        var cp = text_utf8_at(unit, i)
        if !(bare && cp[0] == CHAR_VS16) { infos.push(shaper_glyph_info_t{id: font_sfnt_glyph(sfnt, cp[0]), codepoint: cp[0], cluster: i as u32}) }
        i = cp[1]
    }
    var settings = shaper_settings_t{slot: slot, optical: optical, script: OT_SCRIPT_COMMON, rtl: false, ligatures: true, tabular: false, kerning: true, features: vec<font_feature_t>.alloc(&ac.heap, font_feature_t{}, 0)}
    var shaped = (*system).shape_infos(settings, infos)
    infos.deinit()
    if shaped.ok && shaped.infos.len() == shaped.positions.len() {
        var factor = (1.0 as f32) / ((sfnt.units_per_em as f32) * (64.0 as f32))
        for var k = 0; k < shaped.infos.len(); k += 1 {
            var info = shaped.infos[k]
            var pos = shaped.positions[k]
            var advance = (pos.advance as f32) * factor
            var hidden = text_char_default_ignorable(info.codepoint)
            if !hidden && (info.id != 0 || advance > (0.0 as f32)) {
                out.push(shaped_glyph_pos_t{id: info.id, dx: (pos.x_offset as f32) * factor, dy: (pos.y_offset as f32) * factor, advance: advance})
            }
        }
    }
    shaped.infos.deinit()
    shaped.positions.deinit()
    return out
}

// The cluster of the emoji sequence at bytes start..end of `text`, its
// glyphs at their offsets, as wide as the sequence's right edge, which a glyph drawn back over
// another (layers) leaves short of the advances' sum.
fn text_system_place_sequence(ptr<font_system_t> system, ptr<text_system_out_t> out, string text, int start, int end, bool rtl, f32 size):void {
    var header = vec_t{}
    var unit = text_view(&header, (text.ref() as int + start) as anyptr, end - start)
    var seq = system.sequence(size, unit)
    var shaped = seq[1]
    out.c_start.push(start)
    out.c_end.push(end)
    out.c_rtl.push(rtl)
    out.c_slot.push(shaped.slot)
    out.c_widen.push(TEXT_SEQUENCE_WIDEN as u8)
    out.c_gstart.push(out.g_id.len())
    if !seq[0] { return }
    var sum = 0.0 as f32
    for var k = 0; k < shaped.glyphs.len(); k += 1 {
        var g = shaped.glyphs[k]
        out.g_id.push(g.id)
        out.g_dx.push(g.dx * size)
        out.g_dy.push(g.dy * size)
        out.g_adv.push(g.advance * size)
        sum += g.advance * size
    }
    var last = out.g_adv.len() - 1
    if last >= 0 { out.g_adv[last] = out.g_adv[last] + shaped.advance() * size - sum }
}

fn text_system_layout_features(ptr<font_system_t> system, int kind, int custom_index, int step, bool italic, f32 spacing, f32 size, string text, bool ligatures, bool kerning, bool marks, int dir_override):text_pipeline_layout_t {
    // The fonts' id for the word cache, worked out on the first word shaped from it.
    var word_font_id = 0 as u64
    var has_word_font_id = false
    var out = text_pipeline_layout_empty()
    if !system.ok || size <= (0.0 as f32) || size != size { return out }
    if spacing == (0.0 as f32) && text_simple_layout(system, kind, custom_index, step, italic, size, text, ligatures, kerning, marks, dir_override, &out) { return out }
    var qz = font_quantize(size)
    var logical = qz[1]
    var missing = 0
    // Pass 1: scalar -> logical clusters (base+marks share cluster start/bytes)
    // and flattened glyph ids in input order.
    var shared = text_layout_scratch_take()
    var scratch = &g_text_layout_scratch
    var in_c_start = text_layout_take(shared, &scratch.c_start, 0)
    var in_c_end = text_layout_take(shared, &scratch.c_end, 0)
    var in_c_slot = text_layout_take(shared, &scratch.c_slot, 0 as u8)
    var in_c_script = text_layout_take(shared, &scratch.c_script, 0 as u32)
    var in_c_gstart = text_layout_take(shared, &scratch.c_gstart, 0)
    // line.rs Piece::widen: the widening of contextual punctuation weighted
    // on its own (-1 for none); such a piece never merges with the others.
    var in_c_widen = text_layout_take(shared, &scratch.c_widen, 0)
    var input = text_layout_take(shared, &scratch.input, shaper_glyph_info_t{})
    // The script of the current piece (0 while only shared characters) and
    // whether it is CJK.
    var piece_script = 0 as u32
    var piece_cjk = false
    // Monospaced text keeps its own punctuation, as per-character layout does.
    var mono = (*system).is_monospaced(kind, custom_index)
    var context = punctuation_context_new(text)
    // A row of a paragraph chooses its punctuation in the whole paragraph (line.rs line_in).
    var context_at = 0
    if g_text_row_on {
        context = punctuation_context_new(g_text_row_context)
        context_at = g_text_row_start
    }
    // line.rs shape_line shapes the line bidi run by run, so pieces never span
    // runs: the logical starts of the runs, each cluster's run, and whether a
    // cluster is a format character in the piece of the one before. A row of
    // a paragraph takes its share of the paragraph's runs (text_layout_runs).
    var runs = text_layout_runs(text, dir_override)
    var run_starts = text_layout_take(shared, &scratch.run_starts, 0)
    for var rk = 0; rk < runs.starts.len(); rk += 1 {
        var rpos = run_starts.len()
        run_starts.push(runs.starts[rk])
        for rpos > 0 && run_starts[rpos - 1] > runs.starts[rk] {
            run_starts[rpos] = run_starts[rpos - 1]
            rpos -= 1
        }
        run_starts[rpos] = runs.starts[rk]
    }
    var in_c_run = text_layout_take(shared, &scratch.c_run, 0)
    var in_c_follow = text_layout_take(shared, &scratch.c_follow, false)
    var run_at = 0
    var floor = 0
    var i = 0
    for i < text.len() {
        var cp = text_utf8_at(text, i)
        var c = cp[0]
        var next = cp[1]
        for run_at + 1 < run_starts.len() && run_starts[run_at + 1] <= i {
            run_at += 1
            floor = in_c_start.len()
        }
        if c == 10 || c == 13 {
            i = next
            continue
        }
        // line.rs segments: an emoji sequence its emoji font composes is a cluster of its own,
        // shaped alone (GlyphCache::shaped); what follows starts a piece afresh. A character
        // after which another may join is at least U+200D, whose UTF-8 starts at 0xe2.
        if next < text.len() && text[next] >= (0xe2 as u8) && emoji_may_join(c, text_utf8_at(text, next)[0]) {
            var slen = emoji_sequence_len(text, i)
            if slen > 1 {
                var send = next
                for var sk = 1; sk < slen && send < text.len(); sk += 1 {
                    send = text_utf8_at(text, send)[1]
                }
                var sheader = vec_t{}
                var sunit = text_view(&sheader, (text.ref() as int + i) as anyptr, send - i)
                var seq = system.sequence(logical, sunit)
                if seq[0] {
                    in_c_start.push(i)
                    in_c_end.push(send)
                    in_c_slot.push(seq[1].slot)
                    in_c_script.push(TEXT_SEQUENCE_SCRIPT as u32)
                    in_c_gstart.push(input.len())
                    in_c_widen.push(-1)
                    in_c_run.push(run_at)
                    in_c_follow.push(false)
                    input.push(shaper_glyph_info_t{id: 0, codepoint: c, cluster: i as u32})
                    floor = in_c_start.len()
                    piece_script = 0 as u32
                    piece_cjk = false
                    i = send
                    continue
                }
            }
        }
        var got = system.resolve_at(kind, custom_index, italic, c, logical)
        // Shaping hides default ignorables such as bidi controls.
        if !got.found && !text_char_default_ignorable(c) { missing += 1 }
        var cwiden = -1
        var contextual = punctuation_contextual(c) && !mono && !system.native
        if contextual {
            // Ambiguous-width punctuation takes the font of its CJK
            // neighbours (PunctuationContext); at another weight it is
            // weighted on its own (resolve_weighted) and keeps its piece.
            var selected = context.glyph(system, kind, custom_index, italic, step, context_at + i, c)
            if selected.ok {
                got.found = true
                got.slot = selected.slot
                got.glyph = selected.glyph
                if step != 0 { cwiden = selected.widen }
            } else if step != 0 {
                var weighted = system.weight_glyph(got.slot, got.glyph, step, c)
                got.slot = weighted.slot
                got.glyph = weighted.glyph
                cwiden = weighted.widen
            }
        }
        // unicode::script; Common and Inherited (shared) are 0 here.
        var cscript = text_script_of(c)
        if ot_script_is_shared(cscript) { cscript = 0 as u32 }
        var common = cscript == (0 as u32)
        // line.rs pieces: marks and format characters follow the character
        // before, in its font. Other script-neutral characters stay in the
        // current piece if its font has them, in a script whose shaping spans
        // them, and ASCII ones in the word of another script's letters,
        // except CJK's.
        var attach = false
        if in_c_start.len() > floor {
            var last = in_c_slot[in_c_start.len() - 1]
            var keep = false
            if text_char_attaches(c) {
                keep = true
                attach = true
            } else if common && !contextual && !piece_cjk && in_c_widen[in_c_start.len() - 1] < 0 && !system.is_emoji_slot(last) && (text_script_is_complex(piece_script) || (c < 0x80 && piece_script != (0 as u32))) && !(c < 0x80 && i > 0 && text[i - 1] == 32) {
                keep = true
            }
            if keep && last != got.slot {
                var own = font_sfnt_glyph(system.slots[last as int].sfnt, c)
                if own != 0 || attach {
                    got.slot = last
                    got.glyph = own
                }
            }
            if attach && in_c_slot[in_c_start.len() - 1] != got.slot { attach = false }
            if attach { cwiden = in_c_widen[in_c_start.len() - 1] }
            if !attach && got.slot != last {
                piece_script = cscript
                piece_cjk = c >= 0x80 && punctuation_is_cjk(c)
            } else if !keep && !common {
                piece_script = cscript
                piece_cjk = c >= 0x80 && punctuation_is_cjk(c)
            } else if !keep && piece_script == (0 as u32) && !piece_cjk && c >= 0x80 {
                piece_cjk = punctuation_is_cjk(c)
            }
        } else {
            piece_script = cscript
            piece_cjk = c >= 0x80 && punctuation_is_cjk(c)
        }
        // Marks and joiners join the cluster before (HarfBuzz continuations);
        // other format characters are clusters of their own in its piece.
        if attach && text_char_continues(c) {
            var li = in_c_start.len() - 1
            in_c_end[li] = next
        } else {
            in_c_start.push(i)
            in_c_end.push(next)
            in_c_slot.push(got.slot)
            in_c_script.push(cscript)
            in_c_gstart.push(input.len())
            in_c_widen.push(cwiden)
            in_c_run.push(run_at)
            in_c_follow.push(attach)
        }
        input.push(shaper_glyph_info_t{id: got.glyph, codepoint: c, cluster: in_c_start[in_c_start.len() - 1] as u32})
        i = next
    }
    // Common-script clusters inherit their script from a same-slot neighbour
    // in their bidi run, else DFLT (spaces/punctuation stay inside
    // surrounding script runs); format characters keep the piece before.
    var nc = in_c_start.len()
    for var ci = 0; ci < nc; ci += 1 {
        if in_c_follow[ci] {
            in_c_script[ci] = in_c_script[ci - 1]
        } else if in_c_script[ci] == (0 as u32) {
            var tag = 0 as u32
            var j = ci - 1
            for j >= 0 && in_c_run[j] == in_c_run[ci] {
                if in_c_slot[j] == in_c_slot[ci] && in_c_script[j] != (0 as u32) && in_c_script[j] != (TEXT_SEQUENCE_SCRIPT as u32) {
                    tag = in_c_script[j]
                    break
                }
                j -= 1
            }
            if tag == (0 as u32) {
                j = ci + 1
                for j < nc && in_c_run[j] == in_c_run[ci] {
                    if in_c_slot[j] == in_c_slot[ci] && in_c_script[j] != (0 as u32) && in_c_script[j] != (TEXT_SEQUENCE_SCRIPT as u32) {
                        tag = in_c_script[j]
                        break
                    }
                    j += 1
                }
            }
            if tag == (0 as u32) { tag = OT_SCRIPT_COMMON as u32 }
            in_c_script[ci] = tag
        }
    }
    // Pass 2: glyphs per cluster. Text that needs no line (glyphs.rs
    // measure/draw without one: no letters, complex scripts or tabs) takes
    // each character's own advance; otherwise each same-slot/same-script run
    // is shaped as line.rs shape_piece does.
    var outs = text_layout_outs(shared)
    // line.rs needs_line: letter spacing lays the text out as a line.
    var plain = !system.native && text_system_plain(text, dir_override) && spacing == (0.0 as f32)
    if plain {
        for var cp2 = 0; cp2 < nc; cp2 += 1 {
            if in_c_script[cp2] == (TEXT_SEQUENCE_SCRIPT as u32) {
                text_system_place_sequence(system, &outs, text, in_c_start[cp2], in_c_end[cp2], false, logical)
                continue
            }
            var cslot = in_c_slot[cp2]
            var g0p = in_c_gstart[cp2]
            var g1p = input.len()
            if cp2 + 1 < nc { g1p = in_c_gstart[cp2 + 1] }
            var first = input[g0p]
            var glyph = first.id
            // Fonts::resolve_weighted / weight_glyph, per character.
            var cwiden = 0 as u8
            if in_c_widen[cp2] >= 0 {
                cwiden = in_c_widen[cp2] as u8
            } else if step != 0 && glyph != 0 && !system.is_emoji_slot(cslot) {
                var own = system.weighted(cslot, step)
                var other = 0 as u16
                if own >= 0 { other = font_sfnt_glyph(system.slots[own].sfnt, first.codepoint) }
                if other != 0 {
                    cslot = own as u8
                    glyph = other
                } else if step > 0 {
                    cwiden = step as u8
                }
            }
            outs.c_start.push(in_c_start[cp2])
            outs.c_end.push(in_c_end[cp2])
            outs.c_rtl.push(false)
            outs.c_slot.push(cslot)
            outs.c_widen.push(cwiden)
            outs.c_gstart.push(outs.g_id.len())
            for var gp = g0p; gp < g1p; gp += 1 {
                var id = input[gp].id
                if gp == g0p { id = glyph }
                outs.g_id.push(id)
                outs.g_dx.push(0.0 as f32)
                outs.g_dy.push(0.0 as f32)
                outs.g_adv.push(text_system_char_advance(system, cslot, id, logical))
            }
        }
    }
    var literal_mono = !plain && (*system).is_monospaced(kind, custom_index)
    // line.rs shape_line: the bidi runs in visual order, each split into
    // same-slot/same-script pieces, placed in reverse in a right-to-left run.
    for var rv = 0; rv < runs.starts.len() && !plain; rv += 1 {
        var run_rtl = runs.rtl(rv)
        var lo = text_lower_bound(in_c_start, nc, runs.starts[rv])
        var hi = text_lower_bound(in_c_start, nc, runs.ends[rv])
        var piece_at = text_layout_take(shared, &scratch.piece_at, 0)
        for var pk = lo; pk < hi; pk += 1 {
            if pk == lo || in_c_slot[pk] != in_c_slot[pk - 1] || in_c_script[pk] != in_c_script[pk - 1] || in_c_widen[pk] != in_c_widen[pk - 1] || in_c_script[pk] == (TEXT_SEQUENCE_SCRIPT as u32) { piece_at.push(pk) }
        }
        piece_at.push(hi)
        var pn = piece_at.len() - 1
        var pi = 0
        for pi < pn {
            var pj = pi
            if run_rtl { pj = pn - 1 - pi }
            pi += 1
            var rs = piece_at[pj]
            var re = piece_at[pj + 1]
            var slot = in_c_slot[rs]
            var script = in_c_script[rs]
            if script == (TEXT_SEQUENCE_SCRIPT as u32) {
                text_system_place_sequence(system, &outs, text, in_c_start[rs], in_c_end[rs], run_rtl, logical)
                continue
            }
            var piece_widen = in_c_widen[rs]
            var infos = text_layout_take(shared, &scratch.infos, shaper_glyph_info_t{})
            for var ck = rs; ck < re; ck += 1 {
                var g0 = in_c_gstart[ck]
                var g1 = input.len()
                if ck + 1 < nc { g1 = in_c_gstart[ck + 1] }
                for var gk = g0; gk < g1; gk += 1 {
                    infos.push(input[gk])
                }
            }
            var widen = 0 as u8
            if piece_widen >= 0 {
                widen = piece_widen as u8
            } else if step != 0 && !system.is_emoji_slot(slot) {
                var own = system.weighted(slot, step)
                if own >= 0 && system.covers(slot, own as u8, text, in_c_start[rs], in_c_end[re - 1]) {
                    // Shaped with the derived face: its own glyphs for the text.
                    var heavier = system.slots[own].sfnt
                    for var k = 0; k < infos.len(); k += 1 {
                        infos[k].id = font_sfnt_glyph(heavier, infos[k].codepoint)
                    }
                    slot = own as u8
                } else if step > 0 {
                    widen = step as u8
                }
            }
            // No ligatures in monospaced text in the alphabets code is written in.
            var run_ligatures = ligatures && !((literal_mono || spacing != (0.0 as f32)) && text_script_is_literal(script))
            if run_rtl || text_script_is_complex(script) || text_range_attaches(text, in_c_start[rs], in_c_end[re - 1]) {
                // Right-to-left runs, complex scripts and combining marks
                // shape with their neighbours.
                text_system_shape_append(system, &outs, slot, logical, widen, infos, in_c_end[re - 1], run_rtl, run_ligatures, kerning, marks, script)
            } else {
                // Other letters word by word (Han and kana one by one); a
                // word that would not be shaped alone, such as a number,
                // without ligatures or kerning.
                var individual = script == (OT_SCRIPT_HAN as u32) || script == (OT_SCRIPT_HIRAGANA as u32) || script == (OT_SCRIPT_KATAKANA as u32)
                var w0 = rs
                for w0 < re {
                    var w1 = w0 + 1
                    if !individual && !text_system_word_break(input[in_c_gstart[w0]].codepoint) {
                        for w1 < re && !text_system_word_break(input[in_c_gstart[w1]].codepoint) {
                            w1 += 1
                        }
                    }
                    var wg = in_c_gstart[w0] - in_c_gstart[rs]
                    var wend = infos.len()
                    if w1 < re { wend = in_c_gstart[w1] - in_c_gstart[rs] }
                    var shaped_word = system.native || text_range_needs_shaping(text, in_c_start[w0], in_c_end[w1 - 1])
                    if !has_word_font_id {
                        word_font_id = text_system_font_id(system, kind, custom_index)
                        has_word_font_id = true
                    }
                    text_system_shape_word(system, &outs, word_font_id, slot, logical, widen, infos, wg, wend, in_c_end[w1 - 1], run_ligatures && shaped_word, kerning && shaped_word, marks, script)
                    w0 = w1
                }
            }
            if shared { scratch.infos = infos } else { infos.deinit() }
        }
        if shared { scratch.piece_at = piece_at } else { piece_at.deinit() }
    }
    var out_c_start = outs.c_start
    var out_c_slot = outs.c_slot
    var out_c_widen = outs.c_widen
    var out_c_gstart = outs.c_gstart
    var out_g_id = outs.g_id
    var out_g_dx = outs.g_dx
    var out_g_dy = outs.g_dy
    var out_g_adv = outs.g_adv
    if !shared {
        input.deinit()
        in_c_run.deinit()
        in_c_follow.deinit()
        run_starts.deinit()
    }
    // Pass 3: shaped_line_t in visual order.
    var line = shaped_line_new(runs.dir)
    var on = out_c_start.len()
    // line.rs shape_line: tab stops go by the advance of `0`.
    var digit = 0.0 as f32
    if text_line_has_tab(text) { digit = text_system_digit(system, kind, custom_index, step, logical) }
    var pen = 0.0 as f32
    var any_rtl = false
    for var cj = 0; cj < on; cj += 1 {
        var sbyte = out_c_start[cj]
        var cend = outs.c_end[cj]
        if cend <= sbyte { cend = sbyte + 1 }
        if cend > text.len() { cend = text.len() }
        var g0 = out_c_gstart[cj]
        var g1 = out_g_id.len()
        if cj + 1 < on { g1 = out_c_gstart[cj + 1] }
        var basec = 32
        if sbyte < text.len() {
            var bcp = text_utf8_at(text, sbyte)
            basec = bcp[0]
        }
        // A composed emoji sequence is placed as shaped, upright.
        var cwiden = out_c_widen[cj]
        var sequence = cwiden == (TEXT_SEQUENCE_WIDEN as u8)
        if sequence { cwiden = 0 as u8 }
        // An emoji sequence's joiner or selector that the font has no glyph
        // for (RawCluster::marked) draws nothing.
        var marked = false
        for var zi = g0; zi < g1 && !marked && !sequence; zi += 1 {
            if out_g_id[zi] == (0 as u16) {
                var mi = sbyte
                for mi < cend {
                    var mcp = text_utf8_at(text, mi)
                    if emoji_ignorable(mcp[0]) { marked = true }
                    mi = mcp[1]
                }
                zi = g1
            }
        }
        var cur = pen
        var first_glyph = line.glyphs.len()
        for var gi = g0; gi < g1; gi += 1 {
            if !(marked && out_g_id[gi] == (0 as u16)) {
                line.glyphs.push(line_glyph_t{slot: out_c_slot[cj], widen: cwiden, oblique: italic && !sequence && system.slanted_slot(out_c_slot[cj]), id: out_g_id[gi], x: cur + out_g_dx[gi], y: out_g_dy[gi], base: basec})
                cur += out_g_adv[gi]
            }
        }
        // Wider after every cluster but whitespace.
        if cwiden > 0 && !glyph_char_is_whitespace(basec) { cur += logical * glyph_widening(cwiden) }
        if basec == 9 { cur = text_tab_stop(pen, digit) }
        var crtl = outs.c_rtl[cj]
        if crtl { any_rtl = true }
        line.clusters.push(line_cluster_t{start: sbyte as u32, end: cend as u32, x: pen, w: cur - pen, rtl: crtl, pen: pen, glyph: first_glyph as u32})
        pen = cur
    }
    line.width = pen
    line.dir = runs.dir
    line.rtl = any_rtl
    if spacing != (0.0 as f32) {
        if digit == (0.0 as f32) { digit = text_system_digit(system, kind, custom_index, step, logical) }
        line.apply_spacing(text, spacing, digit)
    }
    runs.free()
    if shared {
        scratch.c_start = in_c_start
        scratch.c_end = in_c_end
        scratch.c_slot = in_c_slot
        scratch.c_script = in_c_script
        scratch.c_gstart = in_c_gstart
        scratch.c_widen = in_c_widen
        scratch.input = input
        scratch.run_starts = run_starts
        scratch.c_run = in_c_run
        scratch.c_follow = in_c_follow
        scratch.outs = outs
        scratch.busy = false
    } else {
        outs.c_end.deinit()
        outs.c_rtl.deinit()
    }
    out.status = 1
    out.line = line
    out.width = line.width
    out.size = logical
    text_system_squeeze(system, &out, logical)
    out.glyph_count = out.line.glyphs.len()
    out.missing = missing
    var m = system.metrics_loaded_ref(kind, custom_index, logical)
    out.ascent = m.ascent
    out.descent = m.descent
    return out
}

// Default system layout: shaping enabled (ligatures, kerning, marks/Arabic forms).
// Results are cached globally per system font fingerprint, kind, size, text.
pub fn text_system_layout(font_system_t system, int kind, int custom_index, f32 size, string text):text_pipeline_layout_t {
    return text_system_layout_ref(&system, kind, custom_index, size, text)
}

pub fn text_system_layout_ref(ptr<font_system_t> system, int kind, int custom_index, f32 size, string text):text_pipeline_layout_t {
    return text_system_layout_ref_dir(system, kind, custom_index, size, text, -1)
}

pub fn text_system_layout_ref_dir(ptr<font_system_t> system, int kind, int custom_index, f32 size, string text, int dir_override):text_pipeline_layout_t {
    return text_system_layout_ref_step(system, kind, custom_index, 0, size, text, dir_override)
}

// Empty text has nothing to shape: glyphs.rs measures it and places its caret without a line.
// This is the layout text_system_layout_style gives it, without its scratch, bidi runs and
// allocations: no glyphs or clusters, a zero width and the font's metrics.
fn text_system_layout_blank(ptr<font_system_t> system, int kind, int custom_index, f32 size, int dir_override):text_pipeline_layout_t {
    g_text_layout_cache_misses += 1
    if !system.ok || size <= (0.0 as f32) || size != size { return text_pipeline_layout_empty() }
    if !g_text_blank_ready {
        g_text_blank_ltr = shaped_line_new(TEXT_DIRECTION_LTR)
        g_text_blank_rtl = shaped_line_new(TEXT_DIRECTION_RTL)
        g_text_blank_ready = true
    }
    var qz = font_quantize(size)
    var out = text_pipeline_layout_t{status: 1, line: g_text_blank_ltr, size: qz[1]}
    if dir_override == TEXT_DIRECTION_RTL { out.line = g_text_blank_rtl }
    var m = system.metrics_loaded_ref(kind, custom_index, qz[1])
    out.ascent = m.ascent
    out.descent = m.descent
    return out
}

// The cached layout at the weight `step`.
pub fn text_system_layout_ref_step(ptr<font_system_t> system, int kind, int custom_index, int step, f32 size, string text, int dir_override):text_pipeline_layout_t {
    var font = font_t{kind: kind, custom_index: custom_index, size: size}
    return text_system_layout_cached(system, font, step, 0, text, dir_override)
}

// The cached layout of `text` in `font` at the weight `step` and with the rest of its style, of which `style` is the code.
fn text_system_layout_cached(ptr<font_system_t> system, font_t font, int step, int style, string text, int dir_override):text_pipeline_layout_t {
    var kind = font.kind
    var custom_index = font.custom_index
    if text.len() == 0 { return text_system_layout_blank(system, kind, custom_index, font.size, dir_override) }
    var quarters = font_quantize(font.size)[0]
    var font_id = text_system_font_id(system, kind, custom_index)
    var text_hash = text_cache_hash_string(0, text)
    var dir = dir_override
    if dir >= 0 && style == 0 {
        // A text is measured before it is drawn, with the direction it has of itself: where that is the one asked for,
        // the line is the same and is not shaped a second time.
        var own = text_system_cache_find(system, font_id, kind, custom_index, step, style, quarters, -1, text, text_hash)
        if own != null && own.layout.line.dir == dir {
            g_text_layout_cache_hits += 1
            return own.layout
        }
        // Nor does one that is drawn before it is measured.
        if own == null && !g_text_row_levels_on && text_direction_of(text) == dir { return text_system_cache_make(system, font_id, font, step, style, quarters, -1, text, text_hash) }
    }
    var hit = text_system_cache_find(system, font_id, kind, custom_index, step, style, quarters, dir, text, text_hash)
    if hit != null {
        g_text_layout_cache_hits += 1
        return hit.layout
    }
    return text_system_cache_make(system, font_id, font, step, style, quarters, dir, text, text_hash)
}

// FontStyle's slant and letter spacing as a cache key; 0 for upright text without spacing.
fn text_system_style_code(font_t font):int {
    var spacing = finite_spacing(font.letter_spacing)
    if !font.italic && !font.tabular_nums && spacing == (0.0 as f32) { return 0 }
    var code = (f32_bits(spacing) as int) * 4 + 4
    if font.italic { code += 1 }
    if font.tabular_nums { code += 2 }
    return code
}

// The cached layout of `text` in `font`, in its whole style: weight, slant and letter spacing
// (glyphs.rs Glyphs::line, keyed by kind, style and size).
pub fn text_system_layout_font(ptr<font_system_t> system, font_t font, string text, int dir_override):text_pipeline_layout_t {
    return text_system_layout_cached(system, font, font_weight_step(font.weight), text_system_style_code(font), text, dir_override)
}

// FontSystem::measure: the width of `text` in `font`, in its whole style, with the metrics of
// its kind and size.
pub fn text_system_measure_font(ptr<font_system_t> system, font_t font, string text):text_pipeline_measure_t {
    if text_system_style_code(font) == 0 {
        return text_system_measure_step(system, font.kind, font.custom_index, font_weight_step(font.weight), font.size, text)
    }
    var out = text_pipeline_measure_t{}
    if text.len() == 0 { return text_system_measure_step(system, font.kind, font.custom_index, font_weight_step(font.weight), font.size, text) }
    var layout = text_system_layout_font(system, font, text, -1)
    if layout.status != 1 { return out }
    out.width = layout.width
    var m = system.metrics_loaded_ref(font.kind, font.custom_index, font.size)
    out.status = 1
    out.metrics = m
    out.ascent = m.ascent
    out.descent = m.descent
    out.line_height = m.ascent + m.descent
    return out
}

pub fn text_system_measure(font_system_t system, int kind, int custom_index, f32 size, string text):text_pipeline_measure_t {
    return text_system_measure_ref(&system, kind, custom_index, size, text)
}

pub fn text_system_measure_ref(ptr<font_system_t> system, int kind, int custom_index, f32 size, string text):text_pipeline_measure_t {
    return text_system_measure_step(system, kind, custom_index, 0, size, text)
}

pub fn text_system_measure_step(ptr<font_system_t> system, int kind, int custom_index, int step, f32 size, string text):text_pipeline_measure_t {
    var out = text_pipeline_measure_t{}
    if text.len() == 0 {
        // Nothing to shape: zero wide (text_system_layout_blank).
        g_text_layout_cache_misses += 1
        if !system.ok || size <= (0.0 as f32) || size != size { return out }
    } else {
        var layout = text_system_layout_ref_step(system, kind, custom_index, step, size, text, -1)
        if layout.status != 1 { return out }
        out.width = layout.width
    }
    var m = system.metrics_loaded_ref(kind, custom_index, size)
    out.status = 1
    out.metrics = m
    out.ascent = m.ascent
    out.descent = m.descent
    out.line_height = m.ascent + m.descent
    return out
}

pub fn font_system_t.measure_text(self, int kind, int custom_index, f32 size, string text):text_pipeline_measure_t {
    return text_system_measure(self, kind, custom_index, size, text)
}

pub fn font_system_t.measure_ui_text(self, f32 size, string text):text_pipeline_measure_t {
    return text_system_measure(self, FONT_KIND_UI, 0, size, text)
}

// Rasterizes the glyphs of a line into the frame's glyph cache, those it does not hold yet.
pub fn text_system_rasterize(ptr<frame_t> frame, ptr<font_system_t> system, text_pipeline_layout_t layout, f32 origin_x, int supersample):int {
    if layout.status != 1 { return 0 }
    if !(*frame).has_glyphs { return 0 }
    var cache_ptr = (*frame).glyphs
    var qs = font_quantize(layout.size * (*frame).scale)
    var size_px = qs[1]
    var created = 0
    var optical_slot = -1
    var optical = 0 as i16
    for var i = 0; i < layout.line.glyphs.len(); i += 1 {
        var g = layout.line.glyphs[i]
        if g.base >= 32 && !glyph_char_is_whitespace(g.base) {
            // Full-width characters and emoji at whole pixels, as draw_glyph_at_size places them.
            var whole = frame_text_full_width(g.base) || system.is_emoji_slot(g.slot)
            var key = frame_text_glyph_key_at(whole, g.slot, g.id, layout.size, origin_x + g.x, (*frame).scale, (*frame).opaque, (*frame).dark, (*frame).antialias, g.oblique, g.widen, cache_ptr)
            // glyphs.rs get: masks are kept per optical-size coordinate of the logical size.
            if optical_slot != g.slot as int {
                optical = (*cache_ptr).optical(system, g.slot, layout.size)
                optical_slot = g.slot as int
            }
            if !(*cache_ptr).glyph_cached(key, optical) {
                text_system_rasterize_key(cache_ptr, system, key, optical, size_px, supersample)
                created += 1
            }
        }
    }
    return created
}

// glyphs.rs GlyphCache::get's rasterizing of `key` from its FontSystem slot at the optical-size
// coordinate `optical` and `size_px` physical pixels: CoreText outlines, color glyphs or the
// font's own outlines, squeezed or fitted as the key says. A failure is cached as empty.
pub fn text_system_rasterize_key(ptr<glyph_cache_t> cache_ptr, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px, int supersample) {
    if (g_glyphs_noting || g_glyphs_early != null) && glyph_take_early(cache_ptr, key, optical, size_px) { return }
    text_system_make_key(cache_ptr, system, key, optical, size_px, supersample)
}

fn text_system_make_key(ptr<glyph_cache_t> cache_ptr, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px, int supersample) {
    var col = color_glyph_option_t{}
    var csid = key.slot as int
    var outlines = null as anyptr
    var embolden = 0.0 as f32
    // rasterize_mask: a fitted glyph is stretched from its advance at the pixel size.
    var advance_px = 0.0 as f32
    if csid >= 0 && csid < (*system).slots.len() && (*system).slots[csid].has_loaded {
        outlines = (*system).slots[csid].system
        embolden = (*system).slots[csid].embolden
        var face = (*system).slots[csid].sfnt
        if key.fit != (0 as u16) && face.units_per_em > 0 { advance_px = font_var_advance(face, key.glyph, system.coords_at(key.slot, optical)) * size_px / (face.units_per_em as f32) }
        if outlines == null { col = color_glyph_rasterize(face, key.glyph, size_px, key.subpixel, key.oblique) }
    }
    if outlines != null {
        (*cache_ptr).store_system_glyph_bold(key, optical, outlines, size_px, advance_px, embolden)
    } else if col.ok {
        (*cache_ptr).store_glyph(key, optical, col.value)
    } else {
        var outline = (*cache_ptr).outline_of(system, key, optical, size_px)
        if outline.ok {
            (*cache_ptr).store_outline_glyph_bold(key, optical, outline.value, size_px, advance_px, supersample, embolden)
        } else {
            var empty_cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
            var empty_outline = outline_glyph_make(empty_cmds, 0.0 as f32)
            (*cache_ptr).store_outline_glyph(key, optical, empty_outline, size_px, 0.0 as f32, supersample)
        }
    }
}

// Draws a FontSystem-backed LTR run into the frame: system layout (fallback
// slots, kerning) -> system rasterize with FontSystem outline wiring ->
// punctuation squeeze -> frame_t.draw_shaped_line. Returns pen x.
pub fn text_system_draw(ptr<frame_t> frame, ptr<font_system_t> system, int kind, int custom_index, f32 size, f32 x, f32 baseline, string text, color_t color, rect_t clip, int supersample):f32 {
    if !(*frame).has_glyphs { return x }
    var layout = text_system_layout(*system, kind, custom_index, size, text)
    if layout.status != 1 { return x }
    // Squeezed as it was laid out.
    return frame_text_draw_system_layout(frame, system, layout, x, baseline, color, clip, supersample)
}

// Draw with a loaded FontSystem (fallback chains + per-slot outlines/advances).
pub fn frame_t.draw_text_system(*self, ptr<font_system_t> system, int kind, int custom_index, f32 size, f32 x, f32 baseline, string text, color_t color, rect_t clip, int supersample):f32 {
    return text_system_draw(self, system, kind, custom_index, size, x, baseline, text, color, clip, supersample)
}
